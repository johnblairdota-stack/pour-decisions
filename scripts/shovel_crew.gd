## The pumpies shovel the extra (John, 2 Dec 2026: "pumpies can shovel around
## extra concrete when excess has been poured but the concreters always do the
## finishing... pouring extra should take longer to spread with other methods.
## the pump can always stop to let them spread it and not cause an overpour").
##
## Concrete poured on top of full-depth slab doesn't run off by itself much
## (pour.gd EXTRA_SEEP_K: it creeps over full deck a lot slower than it fills a
## low spot). A pumpy on the deck with free hands (the hose hand who's let go of
## the hose with B, the boom op off the remote) presses B for a shovel and holds
## A in front of the heap: a shovelful at a time comes off the top and goes
## into the lowest spot within a throw. It's slow, on purpose: the pump stops
## while a pumpy's shovelling a heap near the hose (bots.gd "spread"), so it
## doesn't keep piling up. The concreters' finishing (finish_crew.gd) isn't a
## pumpy's job.
##
## A word over the biggest heap, SPREAD IT, in the pumpies' orange (word and
## colour, the mound itself the shape) while a person pumpy's on the deck.
##
## PAY RULE: a shovelful pays only when it went from a heap into a spot that was
## short of full depth. Nothing else pays.
##
## One held input (A) and one press (B), so a motion input can drive it later.
extends Node

const F := preload("res://scripts/factory.gd")
const Trades := preload("res://scripts/trades.gd")

const EXTRA := 0.07          # m over slab level that counts as a heap worth shovelling
const HEAP_MIN := 4          # heap cells before it's worth a shovel (and the word)
const BLADE := 0.85          # m out in front of the feet to the shovel's blade
const BLADE_R := 0.55        # m round the blade it scoops from
const THROW_R := 3.0         # m it throws a shovelful
const SCOOP := 0.035         # m³ a shovelful
const SCOOP_T := 0.75        # s a shovelful (scoop, swing, throw)
const NEAR_HOSE := 5.0       # m from where the concrete's landing that a heap stops the pump
const COL := Color("ff7a1a")

var game
var pour
var _tag: Label3D
var _props := {}            # person instance id -> the shovel in their hands
var _st := {}               # person instance id -> {t, swing}
var _bot := {}              # bot instance id -> {at, t}
var heap_n := 0             # heap cells on the slab right now
var heap_at := Vector3(INF, 0, 0)   # pour-local: the middle of the biggest heap
var _scan_t := 0.0
var _dead: Array = []       # [pour-local spot, s left]: heaps with nowhere low in reach (the screed's)
var _ok_t := {}             # person instance id -> s since their last shovelful landed
var _hold_t := 0.0          # s the pump's been held for a spread, this stretch
var _rest_t := 0.0          # s the pump runs again before the next hold
const HOLD_MAX := 8.0       # s the pump waits for the shovels at a time...
const REST_T := 10.0        # ...then runs this long (a pour doesn't stop for a shovel for good)
var moved := 0.0            # m³ shovelled this slab
var shovels := 0            # shovelfuls this slab

func build(owner_game) -> void:
	game = owner_game
	pour = game.pour
	_tag = F.label3d("SPREAD IT", 64, COL)
	_tag.pixel_size = 0.012
	_tag.outline_size = 18
	_tag.visible = false
	pour.add_child(_tag)

## Is `p` a pumpy today (boom op, hose hand, pump op on a pour day)?
func pumpy(p) -> bool:
	return Trades.of_role(String(p.role)) == "pumpy"

## Free to take up a shovel: a pumpy on the deck in the pour with nothing in hand.
func _free(p) -> bool:
	return game.phase == "pour" and p.zone == "deck" and pumpy(p) and p.held == null and p.busy == "" and String(p.tool) == ""

## Somebody's shovelling a heap near `local` (pour-local), so the pump should wait.
func spreading_near(local: Vector3) -> bool:
	if _rest_t > 0.0:
		return false
	return _spreading(local)

func _spreading(local: Vector3) -> bool:
	if heap_n < HEAP_MIN:
		return false
	# (not with the wet edge about to go off: a cold joint's worse than a heap the screed takes)
	if pour.edge_left < pour.open_time * 0.6:
		return false
	# (only a person: a pumpy bot shovels while the pump's stopped for its own reasons and
	# never holds it up. Spire L31, 2 Dec: the hose bot's shovelling held the boom off for
	# 3-12 s of every 15 and the slab went cold)
	for p in game.players:
		if String(p.tool) != "shovel" or p.bot_hands() or float(_ok_t.get(p.get_instance_id(), 0.0)) > 3.0:
			continue
		var l: Vector3 = p.global_position - pour.global_position
		if Vector2(l.x - local.x, l.z - local.z).length() < NEAR_HOSE + 2.0:
			if _heap_near(l, NEAR_HOSE) > 0:
				return true
	return false

# ------------------------------------------------------------------ people

## A person's (or bot's) frame: B for a shovel with heaps about, A to shovel,
## B to put it down. True when it's dealt with them this frame.
func handle_player(p, delta: float) -> bool:
	var t: String = String(p.tool)
	if t == "shovel":
		if game.phase != "pour" or p.zone != "deck" or p.leave_pressed():
			drop(p)
			return true
		_work(p, delta)
		return true
	if not p.bot_hands() and _free(p) and heap_n >= HEAP_MIN:
		p.cue("leave", "grab a shovel")
		if p.leave_pressed():
			take(p)
			game.hud.toast("P%d's on the shovel: hold A at the heap" % p.index, 1.4)
			return true
	return false

func take(p) -> void:
	p.tool = "shovel"
	var prop: Node3D = F.prop("Shovel")
	game.add_child(prop)
	_props[p.get_instance_id()] = prop
	game.sfx.hit("clank")
	p.bounce()

func drop(p) -> void:
	var id: int = p.get_instance_id()
	if _props.has(id):
		var n: Node = _props[id]
		if is_instance_valid(n):
			n.queue_free()
		_props.erase(id)
	_st.erase(id)
	_ok_t.erase(id)
	if String(p.tool) == "shovel":
		p.tool = ""

## Hold A with the blade at a heap: a shovelful every SCOOP_T into the lowest
## spot in reach.
func _work(p, delta: float) -> void:
	var id: int = p.get_instance_id()
	if not _st.has(id):
		_st[id] = {"t": 0.0}
	var st: Dictionary = _st[id]
	var fwd := Vector3(sin(p.model.rotation.y), 0, cos(p.model.rotation.y))
	var blade: Vector3 = p.global_position + fwd * BLADE
	var bl: Vector3 = blade - pour.global_position
	bl.y = 0.0
	# A shovelful is dig in, then throw (Motion SHOVEL on the phone's pad or the stick):
	# each one goes straight to the throw. Holding A still digs and throws at the old pace
	var dug: int = Motion.scoops(p) if not p.bot_hands() else 0
	if not p.bot_hands():
		Motion.ask(p, Motion.SHOVEL)
	var hold: bool = p.action_held() or dug > 0
	if dug > 0:
		st["t"] = maxf(float(st["t"]), SCOOP_T - delta)
	if hold:
		_ok_t[id] = float(_ok_t.get(id, 0.0)) + delta
	var at_heap: bool = _heap_near(bl, BLADE_R) > 0
	if hold:
		st["t"] = float(st["t"]) + delta
	else:
		st["t"] = 0.0
	var u: float = clampf(float(st["t"]) / SCOOP_T, 0.0, 1.0)
	# The shovel: blade down at the heap, swung up and over on the throw
	var prop: Node3D = _props.get(id)
	if prop:
		var lift: float = sin(u * PI) * 0.9
		var surf: float = maxf(pour.height_at(bl), 0.0)
		prop.global_position = Vector3(blade.x, pour.global_position.y + surf + 0.05 + lift, blade.z) - fwd * (0.25 * u)
		prop.global_rotation = Vector3(-0.5 - u * 0.9, atan2(fwd.x, fwd.z), 0)
	p.pose_arms(Vector3(-0.9 - u * 0.6, 0, -0.25), Vector3(-0.7 - u * 0.6, 0, 0.25))
	p.lean(0.32 * (1.0 - u) + 0.05, 0.8)     # (bent into the heap, up on the throw)
	p.crouch(0.1 * (1.0 - u))
	if hold and float(st["t"]) >= SCOOP_T:
		st["t"] = 0.0
		var r: Vector2 = scoop(bl, fwd)
		if r.x > 0.0:
			_ok_t[id] = 0.0
			game.sfx.hit("shovel_scrape")
			shovels += 1
			moved += r.x
			if r.y > 0.0:
				# (pay only for concrete that went where the slab was short)
				game.score.trickle(p, r.y * 120.0, "Spreading the extra")
		elif not p.bot and at_heap:
			game.hud.toast("Nowhere low in reach: the screed takes the rest", 1.4)
	p.cue("action", ("keep shovelling" if hold else "shovel") + Motion.how(p, Motion.SHOVEL), u if hold else -1.0, at_heap and not hold)
	p.gold(not p.bot and at_heap)

## One shovelful off the heap round `bl` (pour-local), thrown to the lowest
## fresh spot within THROW_R, toward where they're facing if it's a tie.
## Vector2(m³ moved, m³ of it that went into a spot short of full depth).
func scoop(bl: Vector3, fwd: Vector3) -> Vector2:
	var area: float = pour.dx * pour.dx
	var cells: PackedInt32Array = pour._cells_in(bl, BLADE_R)
	var avail := 0.0
	for i in cells:
		if pour.mask[i] == 1 and pour.set_h[i] < 0.0 and pour.h[i] > pour.SLAB + 0.02:
			avail += (pour.h[i] - pour.SLAB - 0.02) * area
	if avail <= 0.0005:
		return Vector2.ZERO
	# Where it goes: the lowest workable spot within a throw (never ahead of
	# the bay being poured, never onto concrete that's gone off)
	var best := -1
	var best_v := 1e9
	for i in pour._cells_in(bl, THROW_R):
		if pour.mask[i] == 0 or pour.set_h[i] >= 0.0:
			continue
		var c: Vector3 = pour.cell_center(i)
		if pour.bay_of_x(c.x) > pour.cur_bay:
			continue
		if pour.h[i] >= pour.SLAB - 0.02:
			continue
		var d: Vector3 = c - bl
		var v: float = pour.h[i] + d.length() * 0.01 - maxf(0.0, d.normalized().dot(fwd)) * 0.01
		if v < best_v:
			best_v = v
			best = i
	if best < 0:
		return Vector2.ZERO
	var take: float = minf(SCOOP, avail)
	var k: float = take / avail
	for i in cells:
		if pour.mask[i] == 1 and pour.set_h[i] < 0.0 and pour.h[i] > pour.SLAB + 0.02:
			pour.h[i] -= (pour.h[i] - pour.SLAB - 0.02) * k
	var short: float = (pour.SLAB - pour.h[best]) * area * 3.0
	pour.deposit(pour.cell_center(best), take, false)
	return Vector2(take, minf(take, short))

## Heap cells within `r` of `local` (pour-local).
func _heap_near(local: Vector3, r: float) -> int:
	var n := 0
	for i in pour._cells_in(local, r):
		if pour.mask[i] == 1 and pour.set_h[i] < 0.0 and pour.h[i] > pour.SLAB + EXTRA:
			n += 1
	return n

## Speed with a shovel in hand (a person): a bit slower, it's heavy.
func speed_k(p) -> float:
	return 0.85 if String(p.tool) == "shovel" and not p.bot else 1.0

# ------------------------------------------------------------------ the bots

## A pumpy bot on the deck with the pump stopped and a heap in reach shovels
## it (`bots` is bots.gd for walk()). True while it's on it.
func bot_work(p, delta: float, bots) -> bool:
	if game.phase != "pour" or p.zone != "deck" or heap_n < HEAP_MIN or heap_at.x == INF:
		bot_stop(p)
		return false
	var id: int = p.get_instance_id()
	var b: Dictionary = _bot.get(id, {"at": heap_at, "t": 0.0})
	_bot[id] = b
	b["t"] = float(b["t"]) + delta
	if float(b["t"]) > 2.0:
		b["t"] = 0.0
		b["at"] = heap_at
	var at: Vector3 = b["at"]
	if String(p.tool) != "shovel":
		if p.busy != "" or p.held != null:
			return false
		take(p)
	# (nowhere low within a throw of this heap: leave it for the screed)
	if float(_ok_t.get(id, 0.0)) > 4.0:
		_dead.append([at, 30.0])
		heap_at = Vector3(INF, 0, 0)
		_scan_t = 0.0
		bot_stop(p)
		return false
	var local: Vector3 = p.global_position - pour.global_position
	local.y = 0.0
	var dir: Vector3 = at - local
	dir.y = 0.0
	if dir.length() < 0.2:
		dir = Vector3(0, 0, 1)
	dir = dir.normalized()
	var to: Vector3 = pour.global_position + at - dir * BLADE
	to.y = p.global_position.y
	if bots.walk(p, to, 0.4):
		p.ai_move = Vector2.ZERO
		p.face(pour.global_position + at)
		p.ai_action = true
	return true

## Concrete's ready to pump (a load in the hopper or one discharging): a pumpy bot
## on a shovel goes back to the hose rather than hold the pour up.
func concrete_ready() -> bool:
	var line = game.line
	return line.hopper > 0.3 or line.hud_info()["bay"] == "discharging"

## Bot `p` is done shovelling: the shovel goes down.
func bot_stop(p) -> void:
	_bot.erase(p.get_instance_id())
	if String(p.tool) == "shovel":
		drop(p)

## Should a pumpy bot put the hose down for a shovel: a heap near the hose and
## the pump stopped anyway (waiting on a truck, a pile-up, a line problem)?
func bot_should(p, pump_idle_t: float) -> bool:
	if heap_n < HEAP_MIN or heap_at.x == INF or pump_idle_t < 2.0 or concrete_ready():
		return false
	var l: Vector3 = p.global_position - pour.global_position
	return Vector2(heap_at.x - l.x, heap_at.z - l.z).length() < NEAR_HOSE

# ------------------------------------------------------------------ test

var _test: bool = OS.get_cmdline_user_args().has("--shoveltest")
var _test_dumped := 0
var _test_t := 0.0
var _test_log := 0.0

## Test only (`--autotest --shoveltest --human=hose --nocover`): a minute into
## the pour, a load's worth of extra lands on full slab by the hose; the idle
## test person (through B and A, like a person) shovels it into the low spots.
## Prints what's happened every 20 s.
func _test_drive(delta: float) -> void:
	if game.phase != "pour":
		return
	_test_t += delta
	if _test_dumped < 3 and game.pour_clock > 60.0 + 40.0 * _test_dumped:
		# (over full-depth slab next to the hose: the extra)
		var best := Vector3(INF, 0, 0)
		var a: Vector3 = game.hose_anchor() - pour.global_position
		for i in pour._cells_in(Vector3(a.x, 0, a.z), 4.0):
			if pour.mask[i] == 1 and pour.set_h[i] < 0.0 and pour.h[i] >= pour.SLAB * 0.97:
				best = pour.cell_center(i)
				break
		if best.x != INF:
			_test_dumped += 1
			for k in 10:
				pour.deposit(best, 0.12, false)
			print("[shoveltest] t=%.0f dumped 1.2 m³ of extra at %s" % [game.pour_clock, str(best)])
	var p = null
	for h in game.humans():
		if pumpy(h):
			p = h
			break
	if p == null or not p.ai or p.covering:
		return
	p.ai_move = Vector2.ZERO
	p.ai_action = false
	p.ai_leave = false
	if p.zone != "deck":
		game.bots.go(p, "deck", game.hose_anchor(), 0.6)
	elif heap_n >= HEAP_MIN and heap_at.x != INF:
		if String(p.tool) != "shovel":
			if p.busy != "" or _free(p):
				p.ai_leave = fmod(_test_t, 0.3) < 0.15
		else:
			var l: Vector3 = p.global_position - pour.global_position
			var dir: Vector3 = heap_at - Vector3(l.x, 0, l.z)
			if dir.length() < 0.2:
				dir = Vector3(0, 0, 1)
			var to: Vector3 = pour.global_position + heap_at - dir.normalized() * BLADE
			to.y = p.global_position.y
			if game.bots.walk(p, to, 0.4):
				p.face(pour.global_position + heap_at)
				p.ai_action = true
	_test_log -= delta
	if _test_log <= 0.0:
		_test_log = 20.0
		var rows: Dictionary = game.score.role_rows.get(String(p.role), {})
		print("[shoveltest] t=%.0f P%d (%s) zone=%s busy=%s tool=%s | heaps %d cells | %d shovelfuls %.2f m³ | pump %s | pay %s" % [game.pour_clock, p.index, p.role, p.zone, p.busy, p.tool, heap_n, shovels, moved, "on" if game.line.pumping else "off", str(rows)])

# ------------------------------------------------------------------ the heaps

## Every frame: find the heaps a few times a second, the word over the biggest.
func update(delta: float) -> void:
	var pouring: bool = game.phase == "pour"
	for d in _dead:
		d[1] = float(d[1]) - delta
	_dead = _dead.filter(func(d): return float(d[1]) > 0.0)
	_rest_t = maxf(0.0, _rest_t - delta)
	if pouring and _rest_t <= 0.0 and _spreading(game.discharge() - pour.global_position):
		_hold_t += delta
		if _hold_t > HOLD_MAX:
			_hold_t = 0.0
			_rest_t = REST_T
	else:
		_hold_t = 0.0
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t = 0.4
		_scan()
	var on := false
	if pouring:
		for h in game.humans():
			if h.zone == "deck" and pumpy(h):
				on = true
				break
	if _test and game.autotest:
		_test_drive(delta)
	# (not once the line's washed out: the word hung on through the washout and the finish, critics 28 Dec)
	var show: bool = on and game.line.live and heap_n >= HEAP_MIN and heap_at.x != INF
	if show:
		var to: Vector3 = heap_at + Vector3(0, 1.3 + maxf(0.0, pour.height_at(heap_at)) + 0.08 * sin(game.phase_t * 3.0), 0)
		# (not cut off at the screen's edge, not on someone's name tag: screen_fit.gd)
		var fit := ScreenFit.check(game, pour.global_transform * to, 1.2)
		if fit == ScreenFit.HEAD:
			to.y += ScreenFit.LIFT
		if not _tag.visible or _tag.position.distance_to(to) > 5.0:
			_tag.position = to
		else:
			_tag.position = _tag.position.lerp(to, minf(1.0, delta * 3.0))
		show = fit != ScreenFit.OFF
	_tag.visible = show
	if not pouring:
		for p in game.players:
			if String(p.tool) == "shovel":
				drop(p)

func _scan() -> void:
	heap_n = 0
	heap_at = Vector3(INF, 0, 0)
	if game.phase != "pour":
		return
	# (the heap's middle: the mass-weighted centre of the cells over level, in
	# 4 m blocks so two heaps at either end don't average into the gap)
	var blocks := {}
	for i in pour.h.size():
		if pour.mask[i] == 0 or pour.set_h[i] >= 0.0:
			continue
		var over: float = pour.h[i] - pour.SLAB - EXTRA
		if over <= 0.0:
			continue
		heap_n += 1
		var c: Vector3 = pour.cell_center(i)
		var key := Vector2i(int(floor(c.x / 4.0)), int(floor(c.z / 4.0)))
		var b: Array = blocks.get(key, [0.0, Vector3.ZERO, 0])
		b[0] = float(b[0]) + over
		b[1] = (b[1] as Vector3) + c * over
		b[2] = int(b[2]) + 1
		blocks[key] = b
	var best := 0.0
	for key in blocks:
		var b: Array = blocks[key]
		if int(b[2]) < HEAP_MIN or float(b[0]) <= best:
			continue
		var at: Vector3 = (b[1] as Vector3) / float(b[0])
		var dead := false
		for d in _dead:
			if (d[0] as Vector3).distance_to(at) < 2.5:
				dead = true
		if dead:
			heap_n -= int(b[2])
			continue
		best = float(b[0])
		heap_at = at

## End of the pour: shovels down, the word off.
func clear() -> void:
	for p in game.players:
		if String(p.tool) == "shovel":
			drop(p)
	if game.autotest:
		print("[autotest]   shovelling: %d shovelfuls, %.2f m³ of extra spread by the pumpies" % [shovels, moved])
	shovels = 0
	moved = 0.0
	_bot.clear()
	_dead.clear()
	_ok_t.clear()
	heap_n = 0
	heap_at = Vector3(INF, 0, 0)
	_tag.visible = false
