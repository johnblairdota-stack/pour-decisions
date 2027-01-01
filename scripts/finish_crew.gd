## The concreters share the finishing (John, 30 Nov 2026: "all the concreters
## should do all the steps together in a logical method that mimics the real
## world"). Every concreter on the deck can do every step, in the real order:
##
##   1 POKE        the poker, in the raw concrete till the bubbles stop
##   2 SCREED      the board, struck off level behind the pokers
##   3 BULL FLOAT  straight after the screed, before the bleed water comes up (John, 28 Dec)
##   4 BROOM       once the floated concrete's lost its shine and firmed up: a fine non-slip texture
##
## The concrete shows what each patch wants next, so nobody has to be told:
## purple dots to poke, green bands to screed, blue hatching to float, orange
## lines to broom, each with its word over the patch that's waited longest
## (colour, pattern and word: never colour alone). A concreter on the deck
## changes tool with B, round the four in that order. There's one screed
## board: take it off a bot and the bot does the other steps; swap it off and
## the screeder bot picks it back up.
##
## Pay follows the work (the PAY RULE): only concrete that really needed the
## step pays. Leave the float too long and it won't close up.
##
## The float and the broom each take one held input and the line under the
## blade or the bristles (_work_float, _work_broom), so a motion input can
## drive them later without a rewrite.
extends Node

const F := preload("res://scripts/factory.gd")
const Trades := preload("res://scripts/trades.gd")

const STEPS := ["poke", "screed", "float", "broom"]
const TOOL := {"poke": "poker", "screed": "screed", "float": "float", "broom": "broom"}
const STEP_OF := {"poker": "poke", "screed": "screed", "float": "float", "broom": "broom"}
## What the tag over a patch says, numbered in the real order.
const TAG := {"poke": "1 POKE", "screed": "2 SCREED", "float": "3 BULL FLOAT", "broom": "4 BROOM"}
## The tool's name on a button.
const TOOL_NAME := {"poker": "poker", "screed": "screed board", "float": "bull float", "broom": "broom"}
## The marks' colours on the slab (concrete.gdshader draws the same).
const COL := {"poke": Color("b48cff"), "screed": Color("3ddb85"), "float": Color("4dadff"), "broom": Color("f58c29")}
## A patch has to be this many cells (a third of a metre each) to get its word.
const TAG_MIN := 6
## Two words are never closer than this (m), so they don't stack.
const TAG_GAP := 4.5

const FLOAT_REACH := 4.4    # m out from the hands to the float's blade
const FLOAT_W := 1.2        # blade length, m
const BROOM_REACH := 2.6    # m out from the hands to the broom head (a long-handled broom)
const BROOM_W := 0.9        # broom head width, m
const BROOM_K := 0.75       # walking speed pulling the broom (a person)
const FLOAT_K := 0.8        # walking speed working the float (a person)

var game
var pour
var _tags := {}             # step -> Label3D
var _need := {}             # step -> [cells, pour-local spot]
var _need_t := 0.0
var _props := {}            # person instance id -> the tool in their hands
var _st := {}               # person instance id -> {slide, told, gold}
var _bot := {}              # bot instance id -> {step, at, t, quiet}
var views_on := false       # a concreter's on the deck: the slab shows what it wants
var missed := Vector2.ZERO  # the last slab: share the bull float (x) and the broom (y) missed
var crew_done := 0          # the last slab: cells the crew floated and broomed after the last load
var _free_t := 0.0          # s the screed board's lain free with screeding waiting
const BOARD_FREE_T := 4.0   # then a concreter bot with nothing urgent picks it up
const BOARD_WORK := 30      # cells waiting for the screed that make it worth picking up

func build(owner_game) -> void:
	game = owner_game
	pour = game.pour
	for step in STEPS:
		var l: Label3D = F.label3d(TAG[step], 64, COL[step])
		l.pixel_size = 0.012
		l.outline_size = 18
		l.visible = false
		# (no longer over the boom's name or a pop: world_labels.gd. They kept clear of each
		# other, not of the rest.)
		l.set_meta("dc_pri", 58)
		l.set_meta("dc_mode", "hide")
		l.add_to_group("tv_words")
		pour.add_child(l)
		_tags[step] = l

## Is `p` a concreter today (the poker hand, the screeder or the truck hand on a pour day)?
func concreter(p) -> bool:
	return Trades.of_role(String(p.role)) == "concreter"

## The finishing step `p` is equipped for ("" if none).
func step_of(p) -> String:
	return String(STEP_OF.get(String(p.tool), ""))

## Can `p` swap tools right now: a concreter on the deck in the pour, not in
## the middle of a plunge or a pull.
func can_swap(p) -> bool:
	if game.phase != "pour" or p.zone != "deck" or not concreter(p) or p.held != null:
		return false
	if not (p.busy in ["", "plunge"]):
		return false
	match String(p.tool):
		"poker":
			return String(game.poker._state(p)["state"]) == ""
		"screed":
			return not game.screed._working
		"float", "broom":
			return not p.action_held()
		"":
			return true
	return false

## The tool B gives `p` next, round the steps in order. The board's skipped
## while another person has it.
func next_tool(p) -> String:
	var cur: String = step_of(p)
	var i: int = STEPS.find(cur)
	if i < 0 and String(p.role) == "screed":
		# (empty-handed, the screeder's own board comes first)
		i = STEPS.find("poke")
	for k in range(1, STEPS.size() + 1):
		var step: String = STEPS[(i + k) % STEPS.size()] if i >= 0 else STEPS[k - 1]
		var t: String = TOOL[step]
		if t == "screed":
			var h = game.screed.holder
			if h != null and is_instance_valid(h) and h != p and not h.bot_hands():
				continue
		return t
	return ""

## Puts down whatever finishing tool `p` has (the board's left on the slab).
func drop(p) -> void:
	match String(p.tool):
		"poker":
			game.poker.put_down(p)
		"screed":
			game.screed.release(p)
		"float", "broom":
			_put_away(p)
	p.tool = ""
	p.busy = ""

## Gives `p` the tool `t` ("poker", "screed", "float", "broom"), putting down what they had.
func set_tool(p, t: String) -> void:
	if String(p.tool) == t:
		return
	drop(p)
	match t:
		"poker":
			game.poker.pick_up(p)
		"screed":
			var was = game.screed.holder
			game.screed.pick_up(p)
			if was != null and is_instance_valid(was) and was != p and was.bot:
				was.bark("All yours!")
		"float", "broom":
			p.tool = t
			_hold_prop(p, t)
			game.sfx.hit("clank")
			p.bounce()

func _hold_prop(p, t: String) -> void:
	_put_away(p)
	var prop: Node3D
	if t == "float":
		prop = _bull_float()
	else:
		prop = _broom()
	game.add_child(prop)
	_props[p.get_instance_id()] = prop

func _put_away(p) -> void:
	var id: int = p.get_instance_id()
	if _props.has(id):
		var n: Node = _props[id]
		if is_instance_valid(n):
			n.queue_free()
		_props.erase(id)

## The bull float: the blade with its long pole back to the hands. (props.glb keeps the
## blade and the pole as separate meshes: the blade alone sat sunk in the concrete 4.4 m off,
## with nothing joining it to the person, so on the TV nobody could see who was floating.)
## The pole is drawn a bit fatter than life so it reads from the couch.
func _bull_float() -> Node3D:
	var root := Node3D.new()
	root.name = "BullFloat"
	var head: Node3D = F.prop("BullFloatHead")
	head.position = Vector3(0, 0.07, 0)   # (the blade rides on top of the concrete, not in it)
	root.add_child(head)
	var pole: Node3D = F.prop("BullFloatPole")
	pole.name = "BullFloatPole"
	pole.position = Vector3(0, 0.1, 0)
	pole.scale = Vector3(1.8, 1.8, 1.0)
	root.add_child(pole)
	return root

## The finishing broom: a wide stiff-bristled head on a long handle.
func _broom() -> Node3D:
	var root := Node3D.new()
	root.name = "Broom"
	root.add_child(F.prop("BroomHead"))
	var handle := F.cylinder(0.022, 1.0, F.color_mat(Color("c8a36a"), true), Vector3.ZERO, 8)   # (fatter than life: it reads from the couch)
	handle.name = "Handle"
	root.add_child(handle)
	return root

# ------------------------------------------------------------------ people

## A person's (or bot's) frame with a finishing tool, before the poker's and
## the screed's own handling. True when it's dealt with them this frame.
func handle_player(p, delta: float) -> bool:
	var t: String = String(p.tool)
	if t in ["float", "broom"] and (game.phase != "pour" or p.zone != "deck"):
		drop(p)
		return false
	# B: the next tool round the steps (a person; the bots pick theirs)
	if not p.bot_hands() and can_swap(p):
		var nt: String = next_tool(p)
		if nt != "" and nt != t and (t != "" or _on_slab(p)):
			if p.leave_pressed():
				set_tool(p, nt)
				game.hud.toast("P%d's on the %s" % [p.index, TOOL_NAME[nt]], 1.2)
				return true
			# (the button's offered when it helps: nothing left for this
			# tool and something waiting for another. B works any time)
			if t == "":
				p.cue("leave", "grab the " + TOOL_NAME[nt])
			elif t in ["poker", "screed"] and _idle_tool(p) and _other_work(p):
				p.cue("leave", TOOL_NAME[nt])
	match t:
		"float":
			_float(p, delta)
			return true
		"broom":
			_broom_work(p, delta)
			return true
	return false

## Nothing on the slab wants `p`'s tool's step right now.
func _idle_tool(p) -> bool:
	return int((_need.get(step_of(p), [0]) as Array)[0]) < TAG_MIN

## Something on the slab wants a step other than `p`'s tool's.
func _other_work(p) -> bool:
	var mine: String = step_of(p)
	for st in STEPS:
		if st != mine and int((_need.get(st, [0]) as Array)[0]) >= TAG_MIN:
			return true
	return false

func _on_slab(p) -> bool:
	var l: Vector3 = p.global_position - pour.global_position
	return absf(l.x) < pour.bw * 0.5 + 1.5 and absf(l.z) < pour.bd * 0.5 + 1.5

func _state(p) -> Dictionary:
	var id: int = p.get_instance_id()
	if not _st.has(id):
		_st[id] = {"slide": 0.0, "told": 0.0, "gold": 0.0}
	return _st[id]

## The blade's line (pour-local a, b) `reach` m out in front of `p`, `w` wide.
func _head(p, reach: float, w: float) -> Array:
	var fwd := Vector3(sin(p.model.rotation.y), 0, cos(p.model.rotation.y))
	var right := fwd.cross(Vector3.UP)
	var head: Vector3 = p.global_position + fwd * reach
	var local: Vector3 = head - pour.global_position
	local.y = 0.0
	return [local - right * w * 0.5, local + right * w * 0.5, head, fwd]

## The bull float: hold A and the blade's pushed out and drawn back over the
## freshly screeded concrete under it.
func _float(p, delta: float) -> void:
	var st := _state(p)
	# (hold A, or work the right stick up and down / swipe the phone's pad: motion.gd)
	var hold: bool = Motion.held(p, Motion.SWEEP)
	st["slide"] = float(st["slide"]) + delta * 3.0 if hold else 0.0
	var out: float = 0.5 * sin(float(st["slide"]))
	if Motion.pad_of(p) >= 0 and not p.action_held():
		out = 0.5 * Motion.reach(p)   # (on a pad, the blade goes where the stick puts it)
	var reach: float = FLOAT_REACH + (out if hold else 0.0)
	var hd: Array = _head(p, reach, FLOAT_W)
	var head: Vector3 = hd[2]
	var fwd: Vector3 = hd[3]
	var prop: Node3D = _props.get(p.get_instance_id())
	var surf: float = maxf(pour.height_at(head - pour.global_position), 0.0)
	if prop:
		prop.global_position = Vector3(head.x, pour.global_position.y + surf + 0.01, head.z)
		prop.global_rotation = Vector3(0, atan2(fwd.x, fwd.z), 0)
		var pole: Node3D = prop.find_child("BullFloatPole", true, false) as Node3D
		if pole:
			var rise: float = p.global_position.y + 1.22 - prop.global_position.y
			pole.rotation.x = asin(clampf(rise / 4.8, -0.9, 0.9))
	p.pose_arms(Vector3(-1.2, 0, -0.25), Vector3(-1.0, 0, 0.25))
	p.lean(0.12, 0.8)     # (weight forward on the pole)
	var on_slab: bool = pour.height_at(head - pour.global_position) > pour.SLAB * 0.6
	var r := _work_float(p, hd[0], hd[1], hold and on_slab, delta)
	if hold and on_slab and fmod(float(st["slide"]), 1.1) < delta * 3.0:
		game.sfx.hit("scrape")
		# (the float draws the cream up: a glossy smear that dulls off behind it)
		if prop != null:
			game.impact.mark(prop.global_position, Vector2(1.1, 0.5), Color(0.82, 0.83, 0.84, 0.35), 3.0, false, p.model.rotation.y)
	st["gold"] = maxf(0.0, float(st["gold"]) - delta)
	if r.x > 0:
		st["gold"] = 0.35
	var ready_here: bool = pour.float_ready_n > 0 and _wants(hd[0], hd[1], "float")
	Motion.ask(p, Motion.SWEEP)
	p.cue("action", ("keep floating" if hold else "float") + Motion.how(p, Motion.SWEEP), -1.0, on_slab and ready_here)
	p.gold(not p.bot and (float(st["gold"]) > 0.0 or (not hold and ready_here)))

## One frame of the bull float over the blade's line a..b (pour-local), if
## `working`. Pays for the screeded concrete it closes up. Vector3i(good, early (always 0 now), late).
func _work_float(p, a: Vector3, b: Vector3, working: bool, delta: float) -> Vector3i:
	if not working:
		return Vector3i.ZERO
	var st := _state(p)
	st["told"] = maxf(0.0, float(st["told"]) - delta)
	var r: Vector3i = pour.float_line(a, b, p.bot_hands())
	if r.x > 0:
		game.score.trickle(p, float(r.x) * 0.35, "Bull floating")
	if not p.bot and float(st["told"]) <= 0.0:
		var at: Vector3 = pour.global_position + (a + b) * 0.5 + Vector3(0, 1.2, 0)
		if r.y > 2:
			st["told"] = 4.0
			game.pop("Still shiny: dragged the water up", at, Color("6fa8dc"))
			game.score.award(p, -3, "Floated too early")
		elif r.z > 2:
			st["told"] = 4.0
			game.hud.toast("Gone too far: it won't close up now", 1.6)
	return r

## The broom: hold A and pull it back toward you across the floated concrete.
func _broom_work(p, delta: float) -> void:
	var st := _state(p)
	# (hold A, or pull the right stick back / drag down on the phone's pad: motion.gd)
	var hold: bool = Motion.held(p, Motion.PULL)
	var moving: bool = p.move_input().length() > 0.2
	var hd: Array = _head(p, BROOM_REACH, BROOM_W)
	var head: Vector3 = hd[2]
	var fwd: Vector3 = hd[3]
	var prop: Node3D = _props.get(p.get_instance_id())
	if prop:
		var surf: float = maxf(pour.height_at(head - pour.global_position), 0.0)
		var wob := 0.06 * sin(game.phase_t * 9.0) if hold and moving else 0.0
		prop.global_position = Vector3(head.x, pour.global_position.y + surf + 0.01, head.z) + fwd.cross(Vector3.UP) * wob
		prop.global_rotation = Vector3(0, atan2(fwd.x, fwd.z), 0)
		var hnd: Node3D = prop.get_node_or_null("Handle")
		if hnd:
			# The handle runs from the head back up to the hands
			var hands: Vector3 = p.global_position + Vector3(0, 1.06, 0) + fwd * 0.45
			var a: Vector3 = prop.global_position + Vector3(0, 0.12, 0)
			var d: Vector3 = hands - a
			var ln: float = d.length()
			if ln > 0.05:
				var dir: Vector3 = d / ln
				var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
				hnd.global_transform = Transform3D(Basis.looking_at(dir, up) * Basis(Vector3.RIGHT, -PI * 0.5), (a + hands) * 0.5)
				hnd.scale = Vector3(1, ln, 1)
	p.pose_arms(Vector3(-0.9, 0, -0.2), Vector3(-0.8 + (0.15 * sin(game.phase_t * 9.0) if hold and moving else 0.0), 0, 0.2))
	p.lean(0.18 + (0.05 * sin(game.phase_t * 9.0) if hold and moving else 0.0), 0.6)     # (pushing the broom)
	var r := _work_broom(p, hd[0], hd[1], hold and (moving or p.bot), delta)
	if hold and moving and fmod(game.phase_t, 0.45) < delta:
		game.sfx.hit("scrape")
	st["gold"] = maxf(0.0, float(st["gold"]) - delta)
	if r.x > 0:
		st["gold"] = 0.35
	var ready_here: bool = pour.broom_ready_n > 0 and _wants(hd[0], hd[1], "broom")
	Motion.ask(p, Motion.PULL)
	p.cue("action", ("keep pulling" if hold else "broom") + Motion.how(p, Motion.PULL), -1.0, ready_here)
	p.gold(not p.bot and (float(st["gold"]) > 0.0 or (not hold and ready_here)))

## One frame of the broom over the line a..b (pour-local), if `working`. Pays
## for the floated, firm concrete it textures; too soon it only tears the
## cream (no pay), too late it skates over. Vector3i(good, early, late).
func _work_broom(p, a: Vector3, b: Vector3, working: bool, delta: float) -> Vector3i:
	if not working:
		return Vector3i.ZERO
	var st := _state(p)
	st["told"] = maxf(0.0, float(st["told"]) - delta)
	var r: Vector3i = pour.broom_line(a, b)
	if r.x > 0:
		game.score.trickle(p, float(r.x) * 0.3, "Broom finish")
	if not p.bot and float(st["told"]) <= 0.0:
		if r.y > 2:
			st["told"] = 4.0
			game.hud.toast("Too soft for the broom yet: let it firm up", 1.6)
		elif r.z > 2:
			st["told"] = 4.0
			game.hud.toast("Gone too hard: the broom skates over it", 1.6)
	return r

## Does any cell under the line a..b want `step`?
func _wants(a: Vector3, b: Vector3, step: String) -> bool:
	for k in 5:
		var c: Vector3 = a.lerp(b, float(k) / 4.0)
		var ix := clampi(int((c.x + pour.bw * 0.5) / pour.dx), 0, pour.NX - 1)
		var iz := clampi(int((c.z + pour.bd * 0.5) / pour.dx), 0, pour.NZ - 1)
		if pour.step_at(iz * pour.NX + ix) == step:
			return true
	return false

## Walking speed with a finishing tool in hand.
func speed_k(p) -> float:
	if p.bot:
		return 1.0
	match String(p.tool):
		"float":
			return FLOAT_K if Motion.held(p, Motion.SWEEP) else 1.0
		"broom":
			return BROOM_K if Motion.held(p, Motion.PULL) else 1.0
	return 1.0

# ------------------------------------------------------------------ the bots

## A concreter bot with nothing of its own to do (the screeder whose board a
## person's taken; the poker hand with no purple left) does the later steps:
## the bull float, then the broom. Returns true while it's on one.
## `bots` is bots.gd (its walk()).
func bot_work(p, delta: float, bots) -> bool:
	if game.phase != "pour" or p.zone != "deck":
		return false
	var id: int = p.get_instance_id()
	var b: Dictionary = _bot.get(id, {"step": "", "at": Vector3(INF, 0, 0), "t": 0.0})
	_bot[id] = b
	var local: Vector3 = p.global_position - pour.global_position
	local.y = 0.0
	b["t"] = float(b["t"]) + delta
	# A fresh target every couple of seconds, or when it's done
	var at: Vector3 = b["at"]
	var step: String = String(b["step"])
	if at.x == INF or float(b["t"]) > 2.5 or not _cell_wants(at, step):
		b["t"] = 0.0
		step = ""
		at = Vector3(INF, 0, 0)
		# (whichever has more waiting; the float on a tie, it goes off sooner)
		var order: Array = ["broom", "float"] if pour.broom_ready_n > pour.float_ready_n else ["float", "broom"]
		for s in order:
			if (s == "float" and pour.float_ready_n == 0) or (s == "broom" and pour.broom_ready_n == 0):
				continue
			var c: Vector3 = pour.nearest_step(s, local)
			if c.x != INF:
				step = s
				at = c
				break
		b["step"] = step
		b["at"] = at
	if step == "":
		return false
	if String(p.tool) != TOOL[step]:
		set_tool(p, TOOL[step])
	# Stand back from the patch, the tool's reach short of it, and work it
	var reach: float = FLOAT_REACH if step == "float" else BROOM_REACH
	var dir: Vector3 = at - local
	dir.y = 0.0
	if dir.length() < 0.2:
		dir = Vector3(0, 0, 1)
	dir = dir.normalized()
	var stand: Vector3 = at - dir * reach
	stand.x = clampf(stand.x, -pour.bw * 0.5 - 0.6, pour.bw * 0.5 + 0.6)
	stand.z = clampf(stand.z, -pour.bd * 0.5 - 0.6, pour.bd * 0.5 + 0.6)
	var to: Vector3 = pour.global_position + stand
	to.y = p.global_position.y
	if bots.walk(p, to, 0.45):
		p.ai_move = Vector2.ZERO
		p.face(pour.global_position + at)
		p.ai_action = true
	return true

## The screed board's lain free a while with screeding waiting (a person
## swapped it off and nobody's picked it up): a concreter bot with nothing
## urgent should take it.
func board_up_for_grabs() -> bool:
	return _free_t > BOARD_FREE_T

## Bot `p` is done with the later steps: back to its own tool.
func bot_stop(p) -> void:
	_bot.erase(p.get_instance_id())
	if String(p.tool) in ["float", "broom"]:
		drop(p)

func _cell_wants(at: Vector3, step: String) -> bool:
	if at.x == INF or step == "":
		return false
	var ix := clampi(int((at.x + pour.bw * 0.5) / pour.dx), 0, pour.NX - 1)
	var iz := clampi(int((at.z + pour.bd * 0.5) / pour.dx), 0, pour.NZ - 1)
	return pour.step_at(iz * pour.NX + ix) == step

# ------------------------------------------------------------------ the marks

## Every frame: the slab shows what it wants while a concreter's on the deck
## (the poker's purple and the board's green as before for whoever holds them).
func update(delta: float) -> void:
	var pouring: bool = game.phase == "pour"
	var see_p := false
	var see_s := false
	var on := false
	var float_gold := 0.0
	var me = null
	for h in game.humans():
		if h.tool == "poker":
			see_p = true
		if h.tool == "screed":
			see_s = true
		if h.zone == "deck" and concreter(h):
			on = true
			if me == null:
				me = h
		if h.tool == "float" and game.gold_level(h) > 0.06:
			float_gold = maxf(float_gold, clampf(game.gold_level(h), 0.0, 1.0))
	on = on and pouring
	views_on = on
	pour.set_views((see_p or on) and pouring, (see_s or on) and pouring, delta)
	pour.set_finish_views(on, on, delta)
	pour.set_float_view(float_gold if pouring else 0.0)
	if _test and game.autotest:
		_test_drive(delta)
	# The words over the patches, refreshed a couple of times a second
	_need_t -= delta
	if _need_t <= 0.0:
		_need_t = 0.5
		_need = pour.step_needs(Vector3.ZERO if me == null else me.global_position - pour.global_position) if pouring else {}
	# A board left lying with concrete waiting for it: a mate picks it up
	var bh = game.screed.holder
	if pouring and (bh == null or not is_instance_valid(bh)) and int((_need.get("screed", [0, null]) as Array)[0]) >= BOARD_WORK:
		_free_t += delta
	else:
		_free_t = 0.0
	# One word per patch: each step takes its most urgent patch that's clear
	# of the words already up (in the real order), so they never stack
	var placed: Array = []
	for step in STEPS:
		var l: Label3D = _tags[step]
		var n: Array = _need.get(step, [0, Vector3.ZERO, []])
		var spot := Vector3(INF, 0, 0)
		if on and int(n[0]) >= TAG_MIN:
			for c in (n[2] if n.size() > 2 else [n[1]]):
				var clear := true
				for q in placed:
					if Vector2(c.x - q.x, c.z - q.z).length() < TAG_GAP:
						clear = false
						break
				if clear:
					spot = c
					break
		var show: bool = spot.x != INF
		if show:
			placed.append(spot)
			var to: Vector3 = spot + Vector3(0, 1.1 + 0.08 * sin(game.phase_t * 3.0 + STEPS.find(step)), 0)
			to.y += maxf(0.0, pour.height_at(spot))
			# (not cut off at the screen's edge, not on someone's name tag: screen_fit.gd)
			var fit := ScreenFit.check(game, (l.get_parent() as Node3D).global_transform * to, 1.0)
			if fit == ScreenFit.HEAD:
				to.y += ScreenFit.LIFT
			if not l.visible or l.position.distance_to(to) > 6.0:
				l.position = to
			else:
				l.position = l.position.lerp(to, minf(1.0, delta * 3.0))
			show = fit != ScreenFit.OFF
		l.visible = show
	# Tools left in hand at the end of the pour go down
	if not pouring:
		for p in game.players:
			if String(p.tool) in ["float", "broom"]:
				drop(p)

# ------------------------------------------------------------------ test

var _test: bool = OS.get_cmdline_user_args().has("--finishtest")
var _test_t := 0.0
var _test_log := 0.0
var _test_seen := {}

## Test only (`--autotest --finishtest --human=screed --nocover`): the idle
## test person works the slab through the same buttons a person has: B round
## the tools to whichever step has the most concrete waiting, then hold A over
## it. Prints what they've done every 30 s.
func _test_drive(delta: float) -> void:
	if game.phase != "pour":
		return
	var p = null
	for h in game.humans():
		if concreter(h) and h.zone == "deck":
			p = h
			break
	if p == null or not p.ai or p.covering:
		return
	p.ai_move = Vector2.ZERO
	p.ai_action = false
	p.ai_leave = false
	_test_t += delta
	var local: Vector3 = p.global_position - pour.global_position
	local.y = 0.0
	# (the later steps first, so the test person works every tool)
	var best := ""
	for st in ["broom", "float", "screed", "poke"]:
		var n: Array = _need.get(st, [0, Vector3.ZERO])
		if int(n[0]) >= TAG_MIN:
			best = st
			break
	if best == "":
		return
	_test_seen[String(p.tool)] = true
	if step_of(p) != best:
		# Round the tools with B (a press every few frames, so each one registers)
		if can_swap(p):
			p.ai_leave = fmod(_test_t, 0.3) < 0.15
		return
	var at: Vector3 = pour.nearest_step(best, local)
	if at.x == INF:
		return
	var reach: float = {"float": FLOAT_REACH, "broom": BROOM_REACH, "screed": 0.85, "poke": 0.45}[best]
	var dir: Vector3 = at - local
	if dir.length() < 0.2:
		dir = Vector3(0, 0, 1)
	dir = dir.normalized()
	var stand: Vector3 = pour.global_position + at - dir * reach
	stand.y = p.global_position.y
	var arrived: bool = game.bots.walk(p, stand, 0.5)
	if arrived:
		p.face(pour.global_position + at)
		p.ai_action = true
		if best == "broom":
			# (the broom's pulled: keep walking it over the patch)
			var mv: Vector3 = dir.rotated(Vector3.UP, -game.cam_yaw)
			p.ai_move = Vector2(mv.x, mv.z) * 0.5
	elif best == "screed":
		p.ai_action = true
	_test_log -= delta
	if _test_log <= 0.0:
		_test_log = 30.0
		var fs: Vector2 = pour.finish_shares()
		var rows: Dictionary = game.score.role_rows.get(String(p.role), {})
		print("[finishtest] t=%.0f P%d (%s) on the %s for %s | tools used %s | floated %d%% broomed %d%% | pay %s | board with %s" % [game.pour_clock, p.index, p.role, p.tool, best, str(_test_seen.keys()), int(fs.x * 100.0), int(fs.y * 100.0), str(rows), "nobody" if game.screed.holder == null else String(game.screed.holder.role) + (" (bot)" if game.screed.holder.bot else " (P)")])

## End of the pour: everything down, the marks off.
func clear() -> void:
	if _test and game.autotest:
		var fs: Vector2 = pour.finish_shares()
		print("[finishtest] slab done: floated %d%% broomed %d%% | tools used %s" % [int(fs.x * 100.0), int(fs.y * 100.0), str(_test_seen.keys())])
	for p in game.players:
		if String(p.tool) in ["float", "broom"]:
			drop(p)
	# What the float and the broom missed (it went too hard first) goes on the
	# report; the rest the crew finishes after the last load
	missed = pour.finish_missed()
	crew_done = pour.crew_finish()
	if game.autotest:
		print("[autotest]   finishing: missed the float on %d%%, the broom on %d%%; the crew finished %d cells after the last load" % [int(missed.x * 100.0), int(missed.y * 100.0), crew_done])
	_bot.clear()
	_need = {}
	for step in STEPS:
		(_tags[step] as Label3D).visible = false
	views_on = false
	pour.set_finish_views(false, false, 1.0)
	pour.set_views(false, false, 1.0)
	pour.set_float_view(0.0)
