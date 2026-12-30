extends RefCounted

## Tag lines on the Spire's crane lifts (John's pick, 30 Dec: "Tag lines and clamp hand-over").
## The co-op critic, round 4: on the install and climb days "the crane lifts for most of the clip
## with every player idle". On a real site the crew not on the lift take the tag lines: a rope off
## each end of a hanging load, held from the deck, to stop it turning in the wind on its way in.
##
## While a load's hanging, two tag lines hang off its ends. Anyone on the deck with nothing to do
## walks to a line's spot (TAG LINE over it) and presses A to take it, then keeps it steady hand
## over hand (or holds A). B lets go. A load nobody's steadying turns on the hook and the crane
## flies it in slower; with both lines held it comes in straight and at full speed. A bot takes a
## line nobody's taken after BOT_WAIT, and gives it up to a person who comes for it.
## Pay: only for time on a line while the load's hanging (the PAY RULE: it's helping the lift).
##
## Used by mast_erect.gd (install day) and mast_climb.gd (climb day): each makes one with itself as
## `host` (the ropes and signs hang under it), calls update() every frame with the load that's
## hanging (or null), handle() for each person, bot() for each idle bot, and speed_k() on the crane.

const F := preload("res://scripts/factory.gd")

const KEYS := ["tag", "tag2"]   # p.busy on a line (player.gd's name tag reads LINE 1 / LINE 2)
const TAG_LEN := 14.0       # m of rope: further from the load than this and it can't reach the deck
const GRAB := 1.4           # m from a line's spot to take it
const SPREAD := 3.6         # m either side of the load's path the two spots are
const SWING := 0.32         # rad the load turns either way with nobody on the lines
const SLOW := 0.35          # how much slower the crane flies a load nobody's steadying
const BOT_WAIT := 5.0       # s a free line hangs before a bot takes it
const TIGHT_T := 0.7        # s a hand-over-hand pull keeps the line working
const PAY := 4              # $ for a lift steadied (half the time it hung, or more)
const ROPE := Color("d9c27a")

var game
var host: Node3D
var zone := "deck"
var load: Node3D = null     # what's hanging now
var hands := [null, null]   # who's on each line
var spots := [Vector3.INF, Vector3.INF]
var spin := 0.0             # rad the load's turned off its own heading
var _base_y := 0.0
var _ends := [Vector3.ZERO, Vector3.ZERO]   # the load's two ends (its own space): where the lines tie on
var _t := 0.0
var _hang_t := 0.0          # s this load's been hanging
var _free_t := [0.0, 0.0]   # s each line's hung with nobody on it
var _tight := [0.0, 0.0]    # s left of the last pull on each line
var _held := {}             # person -> s on a line, this lift
var _told := false
var _ropes: Array[MeshInstance3D] = []
var _signs: Array[Label3D] = []


func _init(g, owner_node: Node3D, work_zone := "deck") -> void:
	game = g
	host = owner_node
	zone = work_zone
	for n in 2:
		var r := F.cylinder(0.02, 1.0, F.color_mat(ROPE), Vector3.ZERO, 5)
		r.visible = false
		host.add_child(r)
		_ropes.append(r)
		var s := F.label3d("TAG LINE %d" % (n + 1), 30, ROPE)
		s.no_depth_test = true
		s.visible = false
		host.add_child(s)
		_signs.append(s)


## Each frame. `hanging`: the load on the hook and off the ground (null when there's none);
## `to`: where it's going (the spots go either side of the middle of its way); `deck_spot`:
## the host's nearest-walkable-spot finder; `settle`: it's being called down onto its seat, so the
## crew line it up and it stops turning.
func update(delta: float, hanging: Node3D, to: Vector3, deck_spot: Callable, settle := false) -> void:
	if hanging != load:
		_end_lift()
		if hanging != null and is_instance_valid(hanging):
			_start(hanging, to, deck_spot)
	if load == null:
		return
	if not is_instance_valid(load):
		load = null
		_end_lift()
		return
	_t += delta
	_hang_t += delta
	var held_n := 0
	for n in 2:
		var h = hands[n]
		if h != null and (not is_instance_valid(h) or h.busy != KEYS[n]):
			hands[n] = null
			h = null
		_tight[n] = maxf(0.0, float(_tight[n]) - delta)
		if h != null and float(_tight[n]) > 0.0:
			held_n += 1
			_held[h] = float(_held.get(h, 0.0)) + delta
		_free_t[n] = 0.0 if h != null else float(_free_t[n]) + delta
	# Turning: free, it swings either way on the hook; each line held takes half of it out
	var free_k := 1.0 - 0.5 * held_n
	var want := (SWING * sin(_t * 0.8) + SWING * 0.35 * sin(_t * 2.1 + 1.3)) * free_k
	if settle:
		want = 0.0
	spin = lerpf(spin, want, clampf(delta * (2.5 if held_n > 0 or settle else 0.8), 0.0, 1.0))
	load.rotation.y = _base_y + spin
	if not _told and held_n == 0 and absf(spin) > SWING * 0.6 and _hang_t > 4.0:
		_told = true
		game.hud.toast("Radio · Dogger: \"She's turning, get a tag line on her\"", 2.0)
	_draw()


## How fast the crane flies the load: full with both lines working, slower with it turning free.
func speed_k() -> float:
	if load == null:
		return 1.0
	var held_n := 0
	for n in 2:
		if hands[n] != null and float(_tight[n]) > 0.0:
			held_n += 1
	return 1.0 - SLOW * (1.0 - held_n / 2.0)


## Person `p` this frame: on a line, or taking one. True while it's theirs. `has_job`: the day's
## step is theirs now, so they let go of the line and get on with it.
func handle(p, delta: float, has_job := false) -> bool:
	var n: int = KEYS.find(p.busy)
	if n >= 0:
		if load == null or p.leave_pressed() or has_job:
			_let_go(p, n)
			return false
		hands[n] = p
		var corner := _corner(n)
		p.face(corner)
		var pulled: float = Motion.work(p, Motion.HAUL, delta, 1.0)
		if pulled > 0.0 or (p.bot and p.action_held()):
			_tight[n] = TIGHT_T
		var working: bool = float(_tight[n]) > 0.0
		p.set_arms(-1.5 if working else -1.1, -1.5 if working else -1.1)
		if working and p.has_method("lean"):
			p.call("lean", -0.18, 0.8)   # (leaning back on it: player.gd's pose, where it has one)
		if not p.bot:
			if working:
				p.cue("action", Motion.prompt(p, "keep it steady"), clampf(1.0 - absf(spin) / SWING, 0.0, 1.0), false)
			else:
				p.cue("action", Motion.prompt(p, "steady the load: it's turning"), -1.0, true)
		return true
	if load == null or p.busy != "" or p.zone != zone or has_job:
		return false
	for k in 2:
		var h = hands[k]
		if h != null and not h.bot:
			continue
		if not _near(p, k):
			continue
		if p.bot and h != null:
			continue
		p.cue("action", "take TAG LINE %d" % (k + 1), -1.0, true)
		if p.action_pressed() or (p.bot and p.action_held()):
			if h != null:
				_let_go(h, k)
			p.busy = KEYS[k]
			hands[k] = p
			_tight[k] = TIGHT_T
			game.sfx.hit("tink")
			if not p.bot:
				p.say("on the tag line")
			if game.autotest:
				print("[autotest]   tag line %d: %s took it (%s)" % [k + 1, p.char_name, "bot" if p.bot else "person"])
		return true
	return false


## A bot with nothing of its own right now: onto a line that's hung free a while. True if it's
## going for one (or on one).
func bot(p, b, has_job := false) -> bool:
	var n: int = KEYS.find(p.busy)
	if n >= 0:
		if has_job or load == null:
			_let_go(p, n)
			return false
		p.ai_action = true   # (hand over hand, steady)
		return true
	if load == null or p.busy != "" or p.zone != zone or has_job:
		return false
	for k in 2:
		# (a person's seat on the bot's brain, a test's --play seat or one being covered, goes straight away:
		# it's a person's own choice to make, and the crew's bots wait for them)
		var wait := 0.5 if not p.bot else BOT_WAIT
		if hands[k] != null or float(_free_t[k]) < wait or spots[k] == Vector3.INF:
			continue
		# (one bot a line: whoever's nearest goes)
		if _nearest_idle_bot(k) != p:
			continue
		if b.walk(p, spots[k], GRAB * 0.6):
			p.ai_action = b._tap()
		return true
	return false


## The two spots and the lines, for the camera and the HUD (Vector3.INF where none).
func spot(n: int) -> Vector3:
	return spots[n] if load != null else Vector3.INF


# ------------------------------------------------------------------ inside

func _start(l: Node3D, to: Vector3, deck_spot: Callable) -> void:
	load = l
	_base_y = l.rotation.y
	spin = 0.0
	_t = randf() * 10.0
	_hang_t = 0.0
	_free_t = [0.0, 0.0]
	_tight = [0.0, 0.0]
	_held = {}
	_told = false
	_ends = _load_ends(l)
	# Either side of the middle of its way in, on the deck
	var from := l.global_position
	var mid := Vector3((from.x + to.x) * 0.5, 0, (from.z + to.z) * 0.5)
	var dir := Vector2(to.x - from.x, to.z - from.z)
	var side := Vector2(1, 0) if dir.length() < 0.5 else Vector2(-dir.y, dir.x).normalized()
	for n in 2:
		var k := 1.0 if n == 0 else -1.0
		spots[n] = deck_spot.call(mid + Vector3(side.x, 0, side.y) * SPREAD * k)
	if game.autotest:
		print("[autotest]   tag lines out on %s: spots %s / %s" % [l.name, str(spots[0]), str(spots[1])])


func _end_lift() -> void:
	if load != null and is_instance_valid(load):
		load.rotation.y = _base_y
	# (paid for helping: a good share of the time it hung, on a line)
	for p in _held:
		if is_instance_valid(p) and not p.bot and float(_held[p]) >= maxf(3.0, _hang_t * 0.5):
			game.score.award(p, PAY, "Tag line")
	for n in 2:
		var h = hands[n]
		if h != null and is_instance_valid(h) and h.busy == KEYS[n]:
			h.busy = ""
		hands[n] = null
		_ropes[n].visible = false
		_signs[n].visible = false
	load = null
	spin = 0.0
	_held = {}


func _let_go(p, n: int) -> void:
	if p.busy == KEYS[n]:
		p.busy = ""
	if hands[n] == p:
		hands[n] = null
	_tight[n] = 0.0


func _near(p, n: int) -> bool:
	var s: Vector3 = spots[n]
	return s != Vector3.INF and Vector2(p.global_position.x - s.x, p.global_position.z - s.z).length() < GRAB


func _nearest_idle_bot(n: int):
	var best = null
	var bd := INF
	for q in game.players:
		if not q.bot_hands() or q.busy != "" or q.zone != zone:
			continue
		# (a person's seat first, then the nearest bot)
		var d: float = q.global_position.distance_to(spots[n]) + (0.0 if not q.bot else 1000.0)
		if d < bd:
			bd = d
			best = q
	return best


## The load's two ends along its longest side, in its own space, a little under its middle.
func _load_ends(l: Node3D) -> Array:
	var box := AABB()
	var first := true
	for c in l.find_children("*", "VisualInstance3D", true, false):
		var vi := c as VisualInstance3D
		if vi == null or not vi.visible:
			continue
		var bb: AABB = l.global_transform.affine_inverse() * vi.global_transform * vi.get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	if first:
		return [Vector3(-0.8, 0, 0), Vector3(0.8, 0, 0)]
	var c := box.get_center()
	var y := box.position.y + box.size.y * 0.25
	if box.size.x >= box.size.z:
		return [Vector3(box.position.x, y, c.z), Vector3(box.end.x, y, c.z)]
	return [Vector3(c.x, y, box.position.z), Vector3(c.x, y, box.end.z)]


func _corner(n: int) -> Vector3:
	return load.global_transform * (_ends[n] as Vector3)


func _draw() -> void:
	for n in 2:
		var c := _corner(n)
		var h = hands[n]
		var r := _ropes[n]
		r.visible = true
		if h != null and is_instance_valid(h):
			F.stretch(r, c, h.global_position + Vector3(0, 1.0, 0))
		else:
			# (hanging off the end, down toward the deck: as long as the rope is)
			var s: Vector3 = spots[n]
			var floor_y: float = s.y if s != Vector3.INF else c.y - TAG_LEN
			F.stretch(r, c, Vector3(c.x, maxf(floor_y + 0.1, c.y - TAG_LEN), c.z))
		var sg := _signs[n]
		var mine: bool = h != null and not h.bot
		sg.visible = spots[n] != Vector3.INF and not mine
		if sg.visible:
			sg.text = "TAG LINE %d · A" % (n + 1) if h == null else "TAG LINE %d · %s (bot) · A to take" % [n + 1, String(h.char_name).to_upper()]
			sg.position = (spots[n] as Vector3) + Vector3(0, 1.9 + 0.06 * sin(_t * 3.0 + n), 0)
