## Crew bots: they work whichever jobs no person has taken, through the same
## stick and buttons a person uses. Each looks after its own job first, runs
## when its hand sign goes red, and helps out where a real crew would (the
## pump operator kills the pump on a spike and climbs up to fix the line).
extends Node

const HoseBot := preload("res://scripts/hose_bot.gd")

var game
var _boom_goal := Vector3.ZERO
var _boom_goal_t := 0.0
var _reach_t := 0.0     # (how long the tip's sat short of a goal it can't get to)
var _reach_at := Vector3.ZERO
var _heap_t := 0.0
var _boom_ok := true    # the boom bot's own say on pumping now
var _knocktest: bool = OS.get_cmdline_user_args().has("--knocktest")   # (dev: read once, not every frame of a guide)
var _tap_y := -1.0
var _scr := {"mode": "seek", "x": 0.0, "dir": 1.0, "end": 0.0, "t": 0.0}
var _spot_tries := {}   # patch -> {n, at, p}: spot pulls tried on it
var _strip_runs := {}   # strip x -> {n, at}: pulls down that strip lately
const STRIP_AGAIN := 2     # pulls down one strip before it's left a while
const STRIP_REST := 25.0   # s a well-worked strip is left before going back
## A person on the poker gets this much room (m): the screeder bot keeps its
## board out of it, so there's no fresh finish right under them that they'd
## have to walk across to get to the next purple. (A real screed crew works
## a couple of metres back from the vibrators, not under their feet.)
const POKER_ROOM := 3.2
var _barked := {}
var _naive_dog := OS.get_cmdline_user_args().has("--naive-dog")
var _pk_target := Vector3(INF, 0, 0)
var _pk_spam := OS.get_cmdline_user_args().has("--pokerspam")
var _pk_urgent := false
var _pk_stuck := 0.0     # s spent pressing at one target without the poker going in
const URGENT_PK := 0.55   # how close to going off before the poker bot drops what it's doing
const PACE := [0.75, 0.88, 1.0]   # bronze, silver, gold
const READ_T := [2.4, 1.4, 0.6]   # s to make the call on a tested load
const REACT_T := [1.3, 0.8, 0.45] # s to kill the pump on a pressure spike

func setup(owner_game) -> void:
	game = owner_game

func _tap() -> bool:
	return fmod(game.phase_t, 0.2) < 0.1

func _clear(p) -> void:
	p.ai_move = Vector2.ZERO
	p.ai_action = false
	p.ai_alt = false
	p.ai_slow = false
	p.ai_leave = false

func _bark_once(p, key: String, text: String) -> void:
	if not _barked.has(key):
		_barked[key] = true
		p.bark(text)

func forget(key: String) -> void:
	_barked.erase(key)

## Called every frame after the crew have been handled: sets each bot's
## inputs for the next frame.
## Bots aren't perfect: at bronze pace each one switches off for a few
## seconds a couple of times a pour (a phone call, a chat with a truck
## driver), at silver once, at gold never. It's the gap a person on the job
## can do better than.
const SLIPS := [2, 1, 0]
const SLIP_T := 6.0
const SLIP_LINES := ["Hang on, phone!", "Back in a sec!", "Just checking something…", "Where's my water?"]
var _slips := {}       # role -> fill fractions still to come
var _slip_t := {}      # role -> seconds left switched off
var _slips_for := -1   # the level the slips were planned for

func _plan_slips() -> void:
	_slips.clear()
	_slip_t.clear()
	_slips_for = game.k
	if OS.get_cmdline_user_args().has("--noslips"):
		return
	var n: int = SLIPS[game.score.bot_tier]
	for role in game.crew.crew:
		var at: Array = []
		for i in n:
			at.append(randf_range(0.15, 0.85))
		at.sort()
		_slips[role] = at

## True while this bot's switched off (and it says why, once).
func _slipping(p, role: String, delta: float) -> bool:
	if game.phase != "pour" or not game.ops.primed or p.covering:
		return false
	# A pressure spike snaps the pump operator out of it: the alarm's loud
	if role == "pump" and game.line.spike_on:
		_slip_t[role] = 0.0
		return false
	var left: float = _slip_t.get(role, 0.0)
	if left > 0.0:
		_slip_t[role] = left - delta
		return true
	var at: Array = _slips.get(role, [])
	if not at.is_empty() and game._filled_ratio() >= float(at[0]):
		at.pop_front()
		# (never in the middle of something that can't wait)
		if p.busy in ["", "boom"] and p.zone in ["deck", "ground"]:
			_slip_t[role] = SLIP_T
			p.bark(SLIP_LINES[randi() % SLIP_LINES.size()], 1.6)
			if game.get("run_stats") != null:
				game.run_stats.slip()
			return true
	return false

func tick(delta: float) -> void:
	var crew: Dictionary = game.crew.crew
	game.climb.dog_bot = null
	if game.phase == "pour" and _slips_for != game.k:
		_plan_slips()
	for role in crew:
		var p = crew[role]
		if not p.bot_hands():
			continue
		_clear(p)
		# How sharp the bots are working matches the people playing: bronze to
		# start, up a step each time the crew beats it (score.bot_tier)
		var tier: int = game.score.bot_tier
		p.pace = PACE[tier]
		p.hurry = int(game.urgent.get(role, 0)) >= (2 if tier == 0 else 1)
		if p.zone == "hoist" or game.phase in ["select", "roles"]:
			continue
		if not p.covering and not p.autoplay and _slipping(p, role, delta):
			continue
		if game.phase == "mastclimb" and game.mast != null and game.mast.bot(p, role, delta):
			continue
		if game.climb.active and p.busy == "dogman" and not p.bot:
			# A person on the dogman's radio, whatever their pour job: Macca covering them (or a test's
			# --play seat) calls the crane through their stick and A, as they would. Only the boom op's
			# bot could dog before, so a covered end hose hand on the radio froze the L7 climb
			# (sweep, 6 Dec)
			_dog_like_a_person(p)
			continue
		# (called to bring the clamp kit to a swap: off the racking and up the haul rope. clamp_mate.gd)
		if game.line != null and game.line.get("clamp_mate") != null and game.line.clamp_mate.bot(p, self):
			continue
		match role:
			"boom": _boom(p, delta)
			"line": _line(p, delta)
			"pump": _pump(p, delta)
			"poker":
				# (the poker hand on the board a person left lying: finish_crew.gd)
				if p.tool == "screed":
					_screed(p, delta)
				else:
					_poker(p, delta)
			"screed": _screed(p, delta)
			"hose": _hose(p, delta)
		_clear_reversing(p)

## A truck reversing onto the hopper stops dead while anyone's within 1.8 m of its rear (line.gd).
## A bot standing there steps out of the way, whatever its job had it doing, so a truck is never left
## stopped behind a bot that's waiting for that truck to arrive (the hopper ran dry for 60-90 s).
func _clear_reversing(p) -> void:
	if p.zone != "ground" or game.line == null:
		return
	for t in game.line.trucks:
		if t["state"] != "back":
			continue
		var rear: Vector3 = (t["node"] as Node3D).global_transform * Vector3(-5.6, 0, 0)
		var away := Vector2(p.position.x - rear.x, p.position.z - rear.z)
		if away.length() < 2.6:
			var dir := away.normalized() if away.length() > 0.05 else Vector2(-1, 0)
			var local := Vector3(dir.x, 0, dir.y).rotated(Vector3.UP, -game.cam_yaw)
			p.ai_move = Vector2(local.x, local.z)
			p.ai_action = false
			return

# ------------------------------------------------------------------ getting about

## Steers toward a point on the bot's own level. True once it's there.
## Anything in the way (the pump, trucks, the tower, the deck's edges and the
## walkway out to the boom) is routed round by a grid search over whatever
## the level's walkable area is, so it keeps working if the site changes.
func walk(p, to: Vector3, tol := 0.35) -> bool:
	var at: Vector3 = p.position
	var goal := to
	var z: String = p.zone
	# (a deck target just past the walkable edge is steered at directly: the
	# bot slides along the formwork to it, as it always has)
	if (z == "ground" or (z == "deck" and game._walkable(to, z, p))) and not _open_line(at, to, z, p):
		goal = _route(p, at, to)
	var d := goal - at
	d.y = 0.0
	if d.length() < tol and goal == to:
		p.ai_move = Vector2.ZERO
		_stuck.erase(p.get_instance_id())
		return true
	var local := d.normalized().rotated(Vector3.UP, -game.cam_yaw)
	var k := 1.0 if goal != to else clampf(d.length() / 0.6, 0.35, 1.0)
	p.ai_move = Vector2(local.x, local.z) * k
	_unstick(p)
	return false

## Watchdog: a bot pushing the stick but going nowhere (wedged on a corner, a
## truck pulled in front of it) sidesteps for a moment and re-plans its route.
var _stuck := {}   # id -> {pos, t, side_t, sign}
func _unstick(p) -> void:
	var id: int = p.get_instance_id()
	var e: Dictionary = _stuck.get(id, {"pos": p.position, "t": 0.0, "side_t": 0.0, "sign": 1.0})
	var dt: float = get_process_delta_time()
	if float(e["side_t"]) > 0.0:
		e["side_t"] = float(e["side_t"]) - dt
		var mv: Vector2 = p.ai_move
		p.ai_move = Vector2(-mv.y, mv.x) * float(e["sign"]) + mv * 0.3
	elif (p.position - (e["pos"] as Vector3)).length() < 0.04 and p.ai_move.length() > 0.3:
		e["t"] = float(e["t"]) + dt
		if float(e["t"]) > 0.8:
			e["t"] = 0.0
			e["side_t"] = 0.5
			e["sign"] = -float(e["sign"])
			_routes.erase(id)
	else:
		e["t"] = 0.0
	e["pos"] = p.position
	_stuck[id] = e

## Can we walk straight there? Elbow room along the way, but the end point
## only has to be walkable (jobs right by the formwork, a truck's tailgate).
## On the deck, plain walkable is enough all the way: it's open slab.
func _open_line(a: Vector3, b: Vector3, zone := "ground", who = null) -> bool:
	var n := int(ceil(a.distance_to(b) / 0.4))
	for i in range(1, n + 1):
		var q := a.lerp(b, float(i) / n)
		if i == n or zone == "deck":
			if not game._walkable(q, zone, who):
				return false
		elif not _roomy(q, zone, who):
			return false
	return true

## Walkable with a bit of elbow room, so routes don't hug the edges.
## Elbow room round a route point. On a deck it's 0.25 m, not 0.35: the boom operator's scaffold
## walkway leaves a strip only 0.75 m wide where a 0.35 m margin fits, narrower than the 0.8 m route
## grid, so whether any grid point landed in it came down to where the slab sat. On Spire none did,
## and a boom operator off the remote could never route back (the pour stalled with trucks queued).
func _roomy(q: Vector3, zone := "ground", who = null) -> bool:
	var m := 0.25 if zone == "deck" else 0.35
	for o in [Vector3.ZERO, Vector3(m, 0, 0), Vector3(-m, 0, 0), Vector3(0, 0, m), Vector3(0, 0, -m)]:
		if not game._walkable(q + o, zone, who):
			return false
	return true

const CELL := 0.8
var _routes := {}   # bot -> {t, to, path}

func _route(p, at: Vector3, to: Vector3) -> Vector3:
	var key: int = p.get_instance_id()
	var r: Dictionary = _routes.get(key, {})
	if r.is_empty() or game.phase_t - float(r["t"]) > 0.5 or (r["to"] as Vector3).distance_to(to) > 0.5 or game.phase_t < float(r["t"]) or r.get("zone", "") != p.zone:
		r = {"t": game.phase_t, "to": to, "zone": p.zone, "path": _bfs(at, to, p.zone, p)}
		_routes[key] = r
	var path: Array = r["path"]
	# Head for the furthest waypoint we can walk straight to
	var best := to
	for i in range(path.size() - 1, -1, -1):
		var w: Vector3 = path[i]
		if _open_line(at, w, p.zone, p):
			return w
	return best if path.is_empty() else path[0]

func _bfs(a: Vector3, b: Vector3, zone := "ground", who = null) -> Array:
	var box: Rect2 = game.walk_bounds(zone)
	var x0 := box.position.x
	var z0 := box.position.y
	var nx := int(ceil(box.size.x / CELL))
	var nz := int(ceil(box.size.y / CELL))
	var ca := Vector2i(clampi(int((a.x - x0) / CELL), 0, nx - 1), clampi(int((a.z - z0) / CELL), 0, nz - 1))
	var cb := Vector2i(clampi(int((b.x - x0) / CELL), 0, nx - 1), clampi(int((b.z - z0) / CELL), 0, nz - 1))
	var prev := {ca: ca}
	var frontier: Array = [ca]
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
	var found := false
	while not frontier.is_empty() and not found:
		var next: Array = []
		for c in frontier:
			for d in dirs:
				var n: Vector2i = c + d
				if n.x < 0 or n.y < 0 or n.x >= nx or n.y >= nz or prev.has(n):
					continue
				var w := Vector3(x0 + (n.x + 0.5) * CELL, a.y, z0 + (n.y + 0.5) * CELL)
				if n != cb and not _roomy(w, zone, who):
					continue
				prev[n] = c
				if n == cb:
					found = true
					break
				next.append(n)
			if found:
				break
		frontier = next
	if not found:
		return []
	var out: Array = [b]
	var c2: Vector2i = prev[cb]
	while c2 != ca:
		out.push_front(Vector3(x0 + (c2.x + 0.5) * CELL, a.y, z0 + (c2.y + 0.5) * CELL))
		c2 = prev[c2]
	return out

## Where things are, read off the site's own stations, so nothing's pinned to
## one building's layout.
func _deck(key: String) -> Vector3:
	var v: Vector3 = game.deck_pos(key)
	return Vector3(v.x, game.work_y, v.z)

func _gnd(key: String) -> Vector3:
	return (game.stations[key]["node"] as Node3D).position

## Gets to `zone` (deck or ground) by the ladder or the hoist, then to `pos`.
func go(p, zone: String, pos: Vector3, tol := 0.4) -> bool:
	var tower: bool = game.kit == "tower"
	var wy: float = game.work_y
	if p.zone == "ladder":
		return _ladder_to(p, wy if zone == "deck" else 0.0, true)
	if p.zone == "hoist":
		return false
	if p.zone == zone:
		return walk(p, pos, tol)
	# Riverlight: outside the pour (arriving, climb days, smoko, knock-off) the crew walk the scaffold
	# stairs, by whichever tower makes the shorter trip; mid-pour, when the trip's for the job, it's the
	# boom tower's ladder (John's pick, 3 Dec). The pumpies always keep the ladder: the pump, the riser
	# and its clamps are their work, and the pump can't start while its operator's on the stairs
	var st = null if p.role in ["pump", "line"] or game.phase == "pour" else _stairs_for(p, pos)
	if st != null:
		var way: Vector3 = st.foot() if p.zone == "ground" else Vector3(st.top().x, wy, st.top().z)
		if walk(p, way, 0.5):
			p.ai_action = _tap()
		return false
	if p.zone == "deck":
		var at: Vector3 = _deck("ladder") if tower else _deck("hoist")
		if walk(p, at, 0.5):
			p.ai_action = _tap()
	elif p.zone == "ground":
		var at2: Vector3 = _gnd("ladder_g") if tower else _gnd("hoist_g")
		if walk(p, at2, 0.5):
			p.ai_action = _tap()
	return false

## The stair tower for a trip from where `p` is to `to` on the other level (null: none built here).
func _stairs_for(p, to: Vector3):
	var best = null
	var best_d := INF
	for st in game.stair_towers:
		if not st.visible:
			continue
		var on: Vector3 = st.foot() if p.zone == "ground" else st.top()
		var off: Vector3 = st.top() if p.zone == "ground" else st.foot()
		var d := Vector2(p.position.x - on.x, p.position.z - on.z).length() + Vector2(to.x - off.x, to.z - off.z).length()
		if d < best_d:
			best_d = d
			best = st
	return best

func _ladder_to(p, want_y: float, step_off: bool) -> bool:
	var top: float = maxf(0.0, game.line.riser_top - 1.6)
	if game.kit == "tower" and game.deck_open():
		top = maxf(top, game.work_y)
	want_y = clampf(want_y, 0.0, top)
	var dy: float = want_y - p.position.y
	# (one frame's climb at the push we'd give: up Spire's 107 m riser at 15 fps that's 0.75 m, so a
	# rung 0.3 m off was overshot both ways for ever and the climb hung at "feet in", 30 Nov critics)
	var push: float = clampf(absf(dy) * 4.0, 0.35, 1.0)
	var stride: float = game.line.CLIMB_SPEED * game.line.tall_k() * push * get_process_delta_time()
	if absf(dy) > 0.06 and absf(dy) < maxf(0.3, stride * 1.05) and p.zone == "ladder":
		# (the last hand's breadth, they just step to the rung: at a low frame rate or up a tall ladder
		# one frame's climb is longer than this, and they'd hunt up and down past it for ever)
		p.position.y = want_y
		dy = 0.0
	if absf(dy) > 0.06:
		# (never under 0.35: the ladder only counts a push past 0.3 as climbing)
		p.ai_move = Vector2(0, -signf(dy) * push)
		return false
	if step_off:
		p.ai_leave = _tap()
		return false
	return true

func _station(key: String) -> Vector3:
	var n: Node3D = game.stations[key]["node"]
	return n.global_position

# ------------------------------------------------------------------ boom operator

func _boom(p, delta: float) -> void:
	var g = game
	var wy: float = g.work_y
	if g.climb.active:
		# Dogman: stand where the load and the crane driver can both be seen
		if go(p, "deck", _deck("dogman"), 0.5):
			if _naive_dog:
				_dog_like_a_person(p)
			else:
				g.climb.dog_bot = p
		return
	if g.phase != "pour":
		if p.busy == "":
			go(p, "deck", _deck("boom"))
		return
	if p.busy != "boom":
		var st := _station("boom")
		if go(p, "deck", Vector3(st.x, wy, st.z), 0.5):
			p.ai_action = _tap()
		return
	var line = g.line
	var pour = g.pour
	# The truck boom: up in an A before the start, folded after the wash back (ops.boom_step)
	if g.ops.role() == "boom" and not g.ops.wants_bin():
		p.ai_action = true
		return
	# Start-up and washout: the slurry and the last of the line into the bin
	# (and before it's called for: the tip's over the bin and waiting by the time the slurry's up)
	if g.ops.bin_soon():
		var bl: Vector3 = g._pour_local(g.ops.bin_world())
		var tb: Vector3 = bl - g._pour_local(g.tip_target)
		tb.y = 0.0
		if tb.length() > 0.08:
			var lb := (tb.normalized() * minf(1.0, tb.length() / 1.2)).rotated(Vector3.UP, -g.cam_yaw)
			p.ai_move = Vector2(lb.x, lb.z)
		p.ai_action = g.ops.wants_bin() and g.ops.over_bin(g.discharge())
		return
	if not g.ops.primed or g.ops.busy():
		return
	# Aim at the lowest spot in the bay being poured
	if _boom_goal_t <= 0.0:
		_boom_goal = pour.next_face_point(pour.cur_bay, g._pour_local(g.discharge()))
		# Keep the hose off the edge forms, so nothing goes over them
		var em: float = maxf(0.75, pour.aim_margin)
		_boom_goal.x = clampf(_boom_goal.x, -pour.bw * 0.5 + em, pour.bw * 0.5 - em)
		_boom_goal.z = clampf(_boom_goal.z, -pour.bd * 0.5 + em, pour.bd * 0.5 - em)
		if pour.round_r > 0.0:
			var fl := Vector2(_boom_goal.x, _boom_goal.z).limit_length(pour.round_r - 1.0)
			_boom_goal = Vector3(fl.x, _boom_goal.y, fl.y)
		_boom_goal_t = 0.5
		# A concreter calling "boom over here" gets the hose
		if g.call_t > 0.0 and g.call_marker.visible:
			_boom_goal = g._pour_local(g.call_marker.global_position)
			_boom_goal.y = 0.0
	_boom_goal_t -= delta
	var to: Vector3 = _boom_goal - g._pour_local(g.tip_target)
	to.y = 0.0
	if to.length() > 0.1:
		var local := (to.normalized() * minf(1.0, to.length() / 1.2)).rotated(Vector3.UP, -g.cam_yaw)
		p.ai_move = Vector2(local.x, local.z)
	# Keep the hopper from running dry: drop to low between trucks
	var info: Dictionary = line.hud_info()
	var feeding: bool = info["bay"] == "discharging"
	# (high or low output is the pump operator's now)
	var ok: bool = line.hopper > 0.25 or feeding and line.hopper > 0.08
	var why := "" if ok else "hopper"
	if g.climb.wind_gust >= g.BOOM_WIND or line.line_down() or line.blocked:
		ok = false
		why = "line"
	if line.hopper < 0.08 and not feeding:
		_bark_once(p, "hopper", "Hopper's empty!")
	elif line.hopper > 1.0:
		forget("hopper")
	# A weeping clamp: stop pumping so the line hand can swap it
	if line.swap_due() and not g.let_burst:
		ok = false
		why = "clamp"
	# Don't pile it up: off the trigger while the hose moves on from a full spot,
	# or while it's still swinging over to the face
	var dl: Vector3 = g._pour_local(g.discharge())
	var under: float = pour.height_at(dl)
	if not pour.poly.is_empty() and pour.aim_margin > 0.8:
		# (a slab cut round a core has dead ends a heap can't slump away into: judge the heap by
		# the deepest of what the splash is landing on, not only the middle of it. Not on the last
		# pass along the forms, where the low spots sit right beside full deck)
		for a8 in 8:
			var off: Vector3 = Vector3(cos(a8 * TAU / 8.0), 0, sin(a8 * TAU / 8.0)) * pour.splash_r * 0.8
			if pour.on_slab(dl + off):
				under = maxf(under, pour.height_at(dl + off))
	if to.length() > 2.5 and under > pour.SLAB * 1.3:
		ok = false
		why = "pile"
	# (a pumpy's shovelling a heap near where it lands: stop and let them spread it, shovel_crew.gd)
	var _shv = g.get("shovel")
	if _shv != null and _shv.spreading_near(dl):
		ok = false
		why = "spread"
	# (a goal the boom can't get the tip to: round the jump form from a mast
	# outside the core, say. Once the tip's stopped short of it, give it up)
	var tt: Vector3 = g.tip_target
	if to.length() > 1.5:
		_reach_t += delta
		if tt.distance_to(_reach_at) > 0.6:
			# (still getting there)
			_reach_t = 0.0
			_reach_at = tt
		elif _reach_t > 2.5:
			_reach_t = 0.0
			pour.skip_near(_boom_goal, 1.5, 25.0)
			_boom_goal_t = 0.0
	else:
		_reach_t = 0.0
		_reach_at = tt
	# (on a big slab's wide splash, never stand building a heap: wait for the
	# hose to move on to fresh deck)
	if pour.vol_k > 1.0 and under > pour.SLAB * 1.5:
		ok = false
		why = "heap"
		# (a goal that only heaps up beside it: give up on it for a while)
		_heap_t += delta
		if _heap_t > 1.5:
			_heap_t = 0.0
			pour.skip_near(_boom_goal, 1.2, 25.0)
			_boom_goal_t = 0.0
	else:
		_heap_t = 0.0
	# Never ahead of the bay being poured (swinging across from the bin, or
	# the hose hand still catching up)
	# (a hose that's stopped moving is as far as the boom reaches: pump there)
	var hv: float = Vector2(dl.x - _last_dl.x, dl.z - _last_dl.z).length() / maxf(delta, 0.001)
	_last_dl = dl
	var swinging := hv > 0.4
	if swinging and (pour.bay_of_x(dl.x) > pour.cur_bay or to.length() > 3.5):
		ok = false
		why = "swing"
	if why != "" and game.autotest:
		stop_t[why] = float(stop_t.get(why, 0.0)) + delta
	_boom_ok = ok
	p.ai_action = ok

# ------------------------------------------------------------------ hose hand

var hose_bot := HoseBot.new()
var scr_t := {}          # the screeder bot's seconds in each mode (autotest)
var _scr_log := 0.0
var _hose_goal := Vector3.INF
var stop_t := {}     # (test) s the boom bot held off pumping, by reason
var _pump_idle_t := 0.0  # s the pump's been stopped (the hose bot's shovel)
var hose_stop_t := {}   # (test) the same for the hose bot's own call
var _last_dl := Vector3.ZERO
var _hose_goal_t := 0.0

## The hose hand: take the end hose from under the boom, walk it to the bin for
## the slurry and the washout, and on the pour put it where the boom can't
## quite: the low spots in the leading strip, right out to the forms and into
## the corners.
## Fixing a defect falls to the hose hand (or the poker hand, if the hose hand's
## a person too) when the screeder's a person and slow. (Not the boom op: they
## work off the scaffold and can't step onto the pad.)
func _cover_defect(p) -> bool:
	var g = game
	if g.phase != "inspect" or g.defect_fixed or g.crew.is_bot("screed") or g.phase_t <= 6.0:
		return false
	if p.role == "poker" and g.crew.is_bot("hose"):
		return false
	if go(p, "deck", Vector3(g.defect.position.x, g.work_y, g.defect.position.z), 0.6):
		p.ai_action = true
	return true

func _hose(p, delta: float) -> void:
	var g = game
	var pour = g.pour
	if _cover_defect(p):
		return
	if g.climb.active:
		# The second tag line: same as the poker hand's, off the other corner
		if p.busy == "tag2":
			return   # (walking it in and working the line is the climb's own)
		if go(p, "deck", g.climb.tag_spot(1), 0.45):
			p.ai_action = g.climb.tag_ready(1) and g.climb.tag_hand2 == null and _tap()
		return
	if g.phase != "pour":
		if p.busy == "" and g.phase != "pour":
			go(p, "deck", _deck("poker") + Vector3(-2.0, 0, -2.0), 0.6)
		return
	# A clamp or a pipe to swap: the line hand puts the hose down and climbs to it (John, 11 Dec)
	if repair_goer() == "hose" and not (g.trade_swap != null and g.trade_swap.claimed_by("repair") != null and g.trade_swap.claimed_by("repair") != p):
		if p.busy == "hose":
			g.drop_hose()
			_bark_once(p, "go%d" % g.line.stats.get("jobs", 0), "I'll get that clamp.")
			return
		if p.tool == "shovel" and g.get("shovel") != null:
			g.shovel.bot_stop(p)
		if _repair(p, delta):
			return
	if p.zone != "deck":
		go(p, "deck", g.hose_anchor(), 0.6)
		return
	# The pump's stopped and there's a heap by the hose: down with the hose, up with a shovel
	# (shovel_crew.gd), and back on the hose once it's spread
	_pump_idle_t = 0.0 if g.line.pumping else _pump_idle_t + delta
	var shv = g.get("shovel")
	if shv != null and not g.ops.bin_soon() and g.ops.role() != "hose":
		if p.tool == "shovel" and shv.concrete_ready():
			shv.bot_stop(p)   # (concrete's ready: back on the hose, the heap can wait)
		elif p.tool == "shovel" or (p.busy == "hose" and shv.bot_should(p, _pump_idle_t)):
			if p.busy == "hose":
				g.drop_hose()
				p.bark("I'll spread that heap")
			if shv.bot_work(p, delta, self):
				return
	if p.busy != "hose":
		if g.hose_holder == null and walk(p, g.hose_anchor(), 0.6):
			p.ai_action = _tap()
		return
	# On the radio
	if g.ops.role() == "hose":
		p.ai_action = _tap()
		return
	var anchor: Vector3 = g.hose_anchor()
	var tgt := anchor
	if g.ops.bin_soon():
		# (the slurry's next: stood at the bin with the hose over it, not off to the pour and back)
		tgt = g.ops.bin_world()
	else:
		# (hose_bot.gd: fill a spot to level, step to the next, under the form's edge first)
		_hose_goal_t -= delta
		if _hose_goal_t <= 0.0 or _hose_goal.x == INF:
			_hose_goal_t = 0.2
			_hose_goal = hose_bot.spot(g, anchor, g.discharge(), 0.2)
		tgt = _hose_goal
	# Stand so the nozzle (just in front) is over the spot
	var here: Vector3 = p.position
	var d := Vector3(tgt.x - here.x, 0, tgt.z - here.z)
	if d.length() > 0.7:
		walk(p, Vector3(tgt.x, g.work_y, tgt.z) - d.normalized() * 0.5, 0.25)
	else:
		p.face(Vector3(tgt.x, here.y, tgt.z))
	if g.ops.bin_soon():
		return   # (the slurry and the washout: the boom pumps into the bin)
	# Call the pump on (hold A) when it's worth it, the way the boom bot did
	# before the call was the hose hand's: not into an empty hopper, a weeping
	# clamp or a blocked line, not in a gust, not while walking off
	# a spot that's full, and never ahead of the bay being poured
	var line = g.line
	var feeding: bool = line.hud_info()["bay"] == "discharging"
	var ok: bool = line.hopper > 0.25 or feeding and line.hopper > 0.08
	var why := "" if ok else "hopper"
	if g.climb.wind_gust >= g.BOOM_WIND or line.line_down() or line.blocked or line.tripped:
		ok = false
		why = "line"
	if line.swap_due() and not g.let_burst:
		ok = false
		why = "clamp"
	# Don't pile it up while the boom's still swinging over to its next spot
	# (as the boom bot judged it when the trigger was its own)
	var dl: Vector3 = g._pour_local(g.discharge())
	var op = g._boom_operator()
	if op != null and op.bot:
		# (the boom bot still judges the swing, the pile-ups and, on a big
		# slab, the heaps: it moves on from them, the hose hand holds off)
		if ok and not _boom_ok:
			why = "boom"
		ok = ok and _boom_ok
	elif pour.vol_k > 1.0 and pour.height_at(dl) > pour.SLAB * 1.5:
		ok = false
		why = "heap"
	var _shv = g.get("shovel")
	if _shv != null and _shv.spreading_near(dl):
		ok = false
		why = "spread"
	# (a nozzle's width over the line doesn't count: with the bay's last low spot right by it, the
	# hose hand stood just across the line, never called the pump on, and the bay never finished:
	# the pump sat idle on a full hopper for good)
	if pour.bay_of_x(dl.x) > pour.cur_bay and pour.bay_of_x(dl.x - 0.9) > pour.cur_bay:
		ok = false
		why = "ahead"
	if op == null and not pour.on_slab(dl):
		why = "off slab"
		ok = false        # (nobody on the boom and the hose off the slab: don't pump it over the edge)
	# (never onto concrete that's already up over level; and a person on the boom gets whistled over
	# to the next low spot once there's nothing left under the tip)
	if ok and not hose_bot.may_pump(g, dl, delta):
		ok = false
		why = "full"
	if why != "" and g.autotest:
		hose_stop_t[why] = float(hose_stop_t.get(why, 0.0)) + delta
	if op != null and not op.bot_hands():
		hose_bot.call_boom(g, p, delta)
	p.ai_action = ok

# ------------------------------------------------------------------ truck hand and repairs

## What part the pump operator needs in hand for the repair ahead, or "".
func part_needed() -> String:
	var line = game.line
	if game.phase != "pour":
		return ""
	var step: String = line._step_name()
	if line.job_kind in ["clamp", "burst"] and step in ["depress", "open", "clean", "kit"]:
		return "clamp"
	if line.job_kind == "" and line.fail_i >= 0:
		return "clamp"
	if line.job_kind == "block" and step in ["depress", "open", "lower", "pipe"]:
		return "pipe"
	return ""

func _line(p, delta: float) -> void:
	var g = game
	var line = g.line
	# Climb days: sling the next section on the laydown for the crane (unless
	# the rigger's stood waiting on pins: they go up first), and send the pins up
	if g.climb.active:
		if p.zone != "ground":
			go(p, "ground", _gnd("sling"))
			return
		if g.climb.liftoff_wanted() and p.held == null:
			# (tag line 1 off the street while the crane takes it up, from out past the drop zone:
			# then it's the deck's)
			if walk(p, g.climb.liftoff_spot(), 0.4):
				p.ai_action = g.climb.liftoff_clear(p)
			return
		var pins_first: bool = g.climb.needs_pins() and g.climb.stage in ["roll", "pin"] and (p.held_kind == "pins" or not g.climb.pins_coming())
		if g.climb.needs_sling() and not pins_first and not g.climb.gear_out:
			# The lifting gear off the racking first, once a climb day
			if p.held_kind == "gear":
				walk(p, _gnd("sling"), 0.5)
			elif p.held != null:
				p.ai_leave = _tap()
			elif walk(p, _gnd("pins"), 0.5):
				p.ai_action = _tap()
			return
		if g.climb.needs_check() and not pins_first and p.held == null:
			# (the walk-round first, corner by corner, while the hook comes back)
			if walk(p, g.climb.check_spot(), 0.35):
				p.ai_action = true
			return
		if g.climb.needs_sling() and not pins_first:
			if walk(p, _gnd("sling"), 0.5):
				p.ai_action = g.climb.hook_ready()
			return
		if g.climb.needs_pins():
			if p.held_kind == "pins":
				if walk(p, _gnd("haul"), 0.5):
					p.ai_action = _tap()
				return
			if not g.climb.pins_coming() and p.held == null:
				if walk(p, _gnd("pins"), 0.5):
					p.ai_action = _tap()
				return
		walk(p, _gnd("sling") + Vector3(1.2, 0, 0.8), 0.6)
		return
	if p.zone != "ground":
		go(p, "ground", _gnd("bay") + line.rot(line.BAY_WAIT))
		return
	if p.held != null:
		p.ai_leave = _tap()
	elif g.phase == "pour":
		_bay(p, false)
	else:
		walk(p, _gnd("bay") + line.rot(line.BAY_WAIT), 0.6)

## Who climbs the riser to swap a clamp or a pipe: the line hand (the end hose), as on site
## (John, 11 Dec). The boom op stays parked on the remote and the pump op stays at the pump.
## The pump op goes only when there's no line hand to send: none in the crew, or a person on the
## hose who hasn't started on it after GOER_LIMIT s.
const GOER_LIMIT := 60.0     # s a person on the hose has to get going before the pump op goes
var _goer := ""
var _goer_job := -1
var _goer_t := 0.0

func repair_goer() -> String:
	var g = game
	var line = g.line
	# (the other crew's view of the game, spire_b_view.gd, has no line to mend)
	if line == null or line.get("fix_i") == null or g.get("crew") == null:
		return "pump"
	if g.phase != "pour" or g.kit != "tower" or g.climb.active or not (line.fail_i >= 0 or line.fix_i >= 0 or (line.blocked and not line.block_found)):
		_goer_job = -1
		return "pump"
	var job: int = int(line.stats.get("jobs", 0)) * 100 + maxi(line.fail_i, line.fix_i)
	if job != _goer_job:
		_goer_job = job
		_goer_t = g.phase_t
		var ho = g.crew.crew.get("hose")
		_goer = "hose" if ho != null else "pump"
		if g.autotest and _goer == "hose":
			print("[autotest]   clamp %d: the line hand climbs" % (maxi(line.fail_i, line.fix_i) + 1))
	if _goer == "hose":
		var ho = g.crew.crew.get("hose")
		var started: bool = line.get("_worker") != null and is_instance_valid(line._worker)
		if ho == null or (not ho.bot and not started and g.phase_t - _goer_t > GOER_LIMIT):
			_goer = "pump"
	return _goer

## Up the riser to a broken joint (the line hand, or the pump op when there is none): grab the
## part, climb to the joint and fix it. True while there's a repair.
func _repair(p, delta: float) -> bool:
	var g = game
	var line = g.line
	# (a weeping clamp waits for the changeover: John, 10 Dec)
	if g.phase != "pour" or not ((line.fail_i >= 0 and line.swap_due()) or line.fix_i >= 0 or (line.blocked and not line.block_found)):
		return false
	if g.let_burst and line.fail_i >= 0 and not line.burst:
		return false
	var part := part_needed()
	var coming: bool = part != "" and line.part_coming(part, p)
	# They grab their own part on the way to the joint (anyone can still send
	# one up the haul rope)
	var need_fetch: bool = part != "" and p.held_kind != part and not coming
	var target_j: int = line.fix_i if line.fix_i >= 0 else line.fail_i
	_bark_once(p, "job%d" % line.stats.get("jobs", 0), "On it!")
	match p.zone:
		"deck":
			# (a clamp kit hangs at the ladder head: line.gd hands it over as they step on)
			if g.kit == "tower" and (not need_fetch or part == "clamp"):
				if walk(p, _deck("ladder"), 0.5):
					p.ai_action = _tap()
			else:
				go(p, "ground", _gnd("ladder_g") + Vector3(0.2, 0, 1.9))
		"ground":
			if need_fetch:
				if p.held != null:
					p.ai_leave = _tap()
					return true
				var st: Vector3 = g.GROUND_STATIONS["spares"]["pos"]
				if walk(p, st, 0.5):
					p.ai_action = _tap()
			elif g.kit == "tower":
				if walk(p, _gnd("ladder_g"), 0.5):
					p.ai_action = _tap()
			else:
				if line.blocked and not line.block_found and line.fix_i < 0:
					target_j = int(g.phase_t / 1.5) % (line._fault_top() + 1)
				var jp: Vector3 = line.clamps[maxi(0, target_j)]["pos"]
				if walk(p, Vector3(jp.x, 0, jp.z - 1.5), 0.4):
					_fix(p)
		"ladder":
			var want_y := 0.0
			if need_fetch:
				want_y = 0.0
			elif line.blocked and not line.block_found and line.job_kind == "":
				# Knock the riser a pipe at a time from the bottom up: dull,
				# dull, till one rings
				want_y = line.tap_stop(line.tap_next())
				if absf(p.position.y - clampf(want_y, 0.0, maxf(0.0, line.riser_top - 1.6))) < 0.1:
					p.ai_action = fmod(g.phase_t, 0.7) < 0.1
			elif p.held == null and part != "" and line.hook["kind"] == part and line.hook["state"] == "up" and line._step_name() in ["kit", "pipe"]:
				# (the part's come up the haul rope to another height: climb to the hook and take it)
				want_y = float(line.hook["y"]) - 1.0
				if absf(p.position.y - clampf(want_y, 0.0, maxf(0.0, line.riser_top - 1.6))) < 0.3:
					p.ai_action = _tap()
			else:
				_tap_y = -1.0
				want_y = line.clamps[maxi(0, target_j)]["pos"].y - 1.0
			want_y = clampf(want_y, 0.0, maxf(0.0, line.riser_top - 1.6))
			# (_ladder_to steps them onto the rung: up Spire's riser at 15 fps the old 0.3 m window was
			# smaller than one frame's climb, and a pump op hunted past a blocked joint for ever)
			if not _ladder_to(p, want_y, false):
				pass
			elif not need_fetch and line.joint_near(p) >= 0:
				_fix(p)
			elif need_fetch:
				p.ai_leave = _tap()
	return true

func _fix(p) -> void:
	var line = game.line
	if line.job_kind == "":
		p.ai_action = _tap()
		return
	if line._step_name() == "depress":
		# Hold A: it's the reverse, and every gap lets the pressure creep back (daily clips 12 Dec: a
		# tapping bot never got L10's riser under 6 bar). Only a part right here is taken first, with
		# a press: the one on the rope when it's at this height
		var reach: bool = p.held == null and part_needed() != "" and line.hook["kind"] == part_needed() \
				and line.hook["state"] == "up" and absf(float(line.hook["y"]) - (p.position.y + 1.0)) < 1.6
		p.ai_action = _tap() if reach else true
		return
	if p.held == null and part_needed() != "" and line.hook["kind"] == part_needed() and line.hook["state"] == "up":
		# The part's come up on the haul rope: take it off the hook (a press, not a hold). Holding A
		# for "pressure off" never pressed it, and the joint sat stuck for 80 s till the leading hand
		# finished it (round 5, 8 Dec: C7 on L4 with a person on the boom)
		p.ai_action = _tap()
		return
	match line._step_name():
		"depress", "open", "close", "lower":
			p.ai_action = true
		"clean", "kit", "pipe":
			p.ai_action = _tap()
		"pin":
			p.ai_action = true

## Rigger on climb days: through the same buttons, jack, roll in, sit it down,
## then the bolting passes (_bolt_up).
func _rigger(p) -> void:
	var c = game.climb
	if p.busy != "rigger":
		if go(p, "deck", _deck("rigger"), 0.5):
			p.ai_action = _tap()
		return
	var prev: bool = p._ai_prev["action"]
	match c.stage:
		"jack":
			p.ai_action = c.ram_state == "ready" and not prev
		"roll":
			p.ai_action = true
		"pin":
			_bolt_up(p)

## Bolting a tower section on (the rigger, or whoever's bolting alongside):
## sit it down, podger, bolt in, nut on, torque into the green, paint mark.
func _bolt_up(p) -> void:
	var c = game.climb
	var j: Dictionary = c.bolts.job_of(p)
	var prev: bool = p._ai_prev["action"]
	match String(j.get("sub", "")):
		"align":
			if absf(c.hole_off) > 0.012:
				p.ai_move = Vector2(0, signf(c.hole_off) * clampf(absf(c.hole_off) / 0.04, 0.35, 1.0))
			else:
				p.ai_action = not prev
		"podger", "bolt":
			p.ai_action = not prev and float(j.get("cool", 0.0)) <= 0.0
		"nut", "mark":
			p.ai_action = true
		"torque":
			if j.get("winding", false):
				p.ai_action = float(j.get("power", 0.0)) < c.SWEET + 0.06
			else:
				p.ai_action = not prev and float(j.get("cool", 0.0)) <= 0.0 and float(j.get("click", 0.0)) <= 0.0

# ------------------------------------------------------------------ pump operator

func _pump(p, delta: float) -> void:
	var g = game
	var line = g.line
	# Start-up and washout jobs at the panel come first, and the release
	# valve to blow the washout water back
	if g.phase == "pour" and g.ops.role() == "pump":
		if go(p, "ground", _gnd("panel"), 0.5):
			p.ai_action = true
		return
	# Climb days: rigger on the climbing frame
	if g.climb.active:
		_rigger(p)
		return
	# Eyes on the gauge. A spike: kill it (A), as quick as this tier of bot
	# reacts, wherever they are
	if g.phase == "pour" and line.spike_on:
		if line.spike_t >= REACT_T[g.score.bot_tier]:
			p.ai_action = _tap()
		return
	# Something broken on the line: up the riser to fix it (unless a pumpy's
	# said "Mine!", or the call's still out for one: then mind the panel)
	if g.trade_swap != null and g.trade_swap.repair_held():
		if g.trade_swap.claimed_by("repair") != null:
			_bark_once(p, "held%d" % line.stats.get("jobs", 0), "I'll mind the panel.")
		if p.zone != "ground":
			go(p, "ground", _gnd("panel"))
		else:
			walk(p, g.GROUND_STATIONS["panel"]["pos"], 0.6)
		return
	if repair_goer() != "pump":
		# (the line hand climbs to it: the pump op stays at the pump. John, 11 Dec)
		_bark_once(p, "near%d" % line.stats.get("jobs", 0), "Line hand's on it. I'll mind the pump.")
		if p.zone != "ground":
			go(p, "ground", _gnd("panel"))
		else:
			walk(p, g.GROUND_STATIONS["panel"]["pos"], 0.6)
		return
	if _repair(p, delta):
		return
	_tap_y = -1.0
	if p.zone != "ground":
		go(p, "ground", _gnd("panel"))
		return
	if g.phase == "setup":
		for i in 4:
			if g.outriggers[i] < 1.0:
				# (inside the station's 1.25 m: the truck's body can keep a bot from getting closer)
				if walk(p, g.GROUND_STATIONS["rig%d" % i]["pos"], 1.0):
					p.ai_action = true
				return
		return
	# (the pump op's own checks between the calls: grease, water box, a rock on the grate. pump_checks.gd)
	if g.phase == "pour" and line.pump_checks != null and line.pump_checks.bot(p, self):
		return
	var panel: Vector3 = g.GROUND_STATIONS["panel"]["pos"]
	if p.held != null:
		p.ai_leave = _tap()
		return
	if g.phase != "pour":
		walk(p, panel + line.rot(line.PANEL_WAIT), 0.6)
		return
	# Tripped: back to the panel and hold A to restart
	if line.tripped:
		if walk(p, panel, 0.6):
			p.ai_action = true
		return
	if line.live and line.idle_t > line.SET_TIME * 0.5 and not line.line_down():
		if walk(p, panel, 0.6):
			p.ai_action = fmod(g.phase_t, 0.3) < 0.1
		return
	walk(p, panel + line.rot(line.PANEL_WAIT), 0.6)

## The truck bay. With `urgent_only`, only acts if a truck needs something now.
func _bay(p, urgent_only: bool) -> bool:
	var line = game.line
	var t = line.needs_check()
	var bay: Vector3 = game.GROUND_STATIONS["bay"]["pos"]
	# Spotting the truck it waved in: wave it on, let go about on the mark
	for tr in line.trucks:
		if tr["state"] in ["called", "approach", "back"] and tr.get("spotter") == p:
			walk(p, bay, 0.6)
			if tr["state"] == "back":
				if not tr.has("bot_stop"):
					tr["bot_stop"] = 1.0 + randf_range(-1.0, 1.0) * [0.05, 0.03, 0.015][game.score.bot_tier]
				p.ai_action = float(tr.get("su", 0.0)) < float(tr["bot_stop"])
			return true
	if t != null:
		if _at_plate(p, t) or walk(p, bay, 0.6):
			if not t["checked"]:
				p.ai_action = true
			else:
				# Reads the docket (a moment), then makes the right call
				t["read_t"] = float(t.get("read_t", 0.0)) + get_process_delta_time()
				if float(t["read_t"]) < READ_T[game.score.bot_tier]:
					return true
				var call: String = line.right_call(t)
				if t.get("mix_wrong", "") != "" and call == "reject":
					# (a bot doesn't always spot the wrong mix on the docket)
					if not t.has("bot_saw"):
						t["bot_saw"] = randf() > [0.3, 0.15, 0.05][game.score.bot_tier]
					if not t["bot_saw"]:
						call = "use"
				match call:
					"use":
						p.ai_action = _tap()
					"water":
						p.ai_alt = _tap()
					_:
						p.ai_leave = _tap()
		return true
	if line.too_old_queued() != null:
		if walk(p, bay, 0.6):
			p.ai_leave = _tap()
		return true
	if line.can_wave_in():
		if walk(p, bay, 0.6):
			p.ai_action = _tap()
		return true
	if urgent_only:
		return false
	walk(p, bay, 0.8)
	return true

## At the slump plate the test holds the tester on their spot (slump.gd), so a bot walking on to
## the bay mark walked on the spot there through the whole test, legs going (sweep log check
## "wall", 6 Dec). Mid-test they stand still and just work.
func _at_plate(p, t) -> bool:
	if t == null or t.get("tester") != p or not (game.line.slump.step_of(t) in ["fill", "lift", "measure", "sheared"]):
		return false
	p.ai_move = Vector2.ZERO
	return true

# ------------------------------------------------------------------ poker hand

func _poker(p, _delta: float) -> void:
	var g = game
	var wy: float = g.work_y
	if g.climb.active:
		# The tag line: wait where the load comes in over the slab, grab the
		# line's end there, then the climb walks it in and works it
		if p.busy == "tag":
			return
		# (the opposite corners are the second rigger's, the screeder's seat today: the tag line
		# hand stays on the tag line. A person who's walked over to help keeps bolting)
		if p.busy == "mate":
			_bolt_up(p)
			return
		if go(p, "deck", g.climb.tag_spot(0), 0.45):
			p.ai_action = g.climb.tag_ready() and g.climb.tag_hand == null and _tap()
		return
	if _cover_defect(p):
		return
	if g.phase != "pour":
		if p.busy == "":
			go(p, "deck", _deck("poker") + Vector3(0.5, 0, -1.8))
		return
	if p.zone != "deck":
		go(p, "deck", _deck("poker") + Vector3(0.5, 0, -1.8))
		return
	var poker = g.poker
	var pour = g.pour
	# (finish_crew.gd: Spire's pour B crew runs these same bots without it)
	var _fin = g.get("finish")
	if _fin != null and String(p.tool) in ["float", "broom"]:
		# (on the later steps while there's no purple: back on the poker the moment there is)
		if pour.needs_vibrating(Vector3.ZERO).x != INF or not _fin.bot_work(p, _delta, self):
			_fin.set_tool(p, "poker")
		return
	if _fin != null and p.tool == "screed":
		_fin.drop(p)
		return
	# The board's been left lying with concrete waiting for it, and nothing's
	# close to going off raw: pick it up (and back to the poker when purple's urgent)
	if _fin != null and _fin.board_up_for_grabs() and p.tool in ["", "poker"] and (p.tool == "" or String(poker._state(p)["state"]) == ""):
		var hot0: Array = pour.raw_spots(1, 0.0)
		if hot0.is_empty() or float(hot0[0][1]) < 0.3:
			_fin.set_tool(p, "screed")
			p.bark("I'll grab the board!", 1.4)
			return
	if p.tool != "poker":
		var at: Vector3 = g.rig.position + poker.station_local()
		if walk(p, Vector3(at.x, wy, at.z), 0.6):
			p.ai_action = _tap()
		return
	var st: Dictionary = poker._state(p)
	if _pk_spam and g.pour_clock > 50.0:
		# (test: --pokerspam. The poker stops where it is and plunges the
		# same spot over and over, to show it earns nothing for it)
		p.ai_move = Vector2.ZERO
		if st["state"] == "in":
			p.ai_action = st["t"] < 0.8
		else:
			p.ai_action = fmod(g.phase_t, 0.3) < 0.15
		if fmod(g.pour_clock, 10.0) < get_process_delta_time():
			print("[pokerspam] t=%.0f poker pay $%d" % [g.pour_clock, int((g.score.role_rows.get("poker", {}) as Dictionary).get("Poker", 0))])
		return
	if st["state"] == "in":
		_pk_stuck = 0.0
		p.ai_action = pour.raw_count(st["spot"], poker.R) > 0
		return
	if st["state"] == "out":
		return
	var local: Vector3 = p.position - pour.position
	local.y = 0.0
	# Keep one target until it's done, so the bot doesn't chase its own tail.
	# But a patch that's about to go off comes first: otherwise, with fresh
	# loads landing right beside it, the bot never gets round to the far
	# corner and it goes off raw
	var urgent: Array = pour.raw_spots(1, 0.0)
	var hot: bool = urgent.size() > 0 and float(urgent[0][1]) > URGENT_PK
	if hot and not _pk_urgent:
		_pk_target = urgent[0][0]
		_pk_urgent = true
	elif _pk_target.x == INF or pour.raw_count(_pk_target, poker.R * 0.7) <= 2:
		if hot:
			_pk_target = urgent[0][0]
			_pk_urgent = true
		else:
			_pk_target = poker.next_spot(local)
			_pk_urgent = false
	# Square up to it: the poker goes in just in front of you
	var close: Vector3 = pour.position + _pk_target - p.position
	close.y = 0.0
	if _pk_target.x != INF and close.length() < 0.75 and st["state"] == "":
		p.face(pour.position + _pk_target)
	var tgt: Vector3 = _pk_target
	if tgt.x == INF:
		# Nothing left to vibrate: the poker hand helps with the float and the broom (finish_crew.gd)
		if _fin != null and st["state"] == "" and g.pour_clock > 30.0 and pour.needs_vibrating(local).x == INF:
			_fin.bot_work(p, _delta, self)
		return
	var to: Vector3 = pour.position + tgt
	to.y = wy
	var unit_w: Vector3 = g.rig.position + poker.unit_local
	if Vector2(to.x - unit_w.x, to.z - unit_w.z).length() > poker.HOSE_LEN - 0.8:
		p.ai_alt = true
	var appr: Vector3 = to - p.position
	appr.y = 0.0
	var stand: Vector3 = to - (appr.normalized() * 0.45 if appr.length() > 0.5 else Vector3(sin(p.model.rotation.y), 0, cos(p.model.rotation.y)) * 0.45)
	# (the poker goes in 0.45 m in front: if that point's bare or thin, at the
	# lip of a fresh heap, standing 0.75 m off never gets it in. Step right up)
	var tip: Vector3 = local + Vector3(sin(p.model.rotation.y), 0, cos(p.model.rotation.y)) * 0.45
	var close_enough: bool = appr.length() < 0.75 and pour.height_at(tip) >= 0.06
	if close_enough or walk(p, stand, 0.3):
		p.ai_move = Vector2.ZERO
		p.ai_action = true
		# (still not in after a while: that spot can't be reached, try the next)
		_pk_stuck += _delta
		if _pk_stuck > 2.0:
			_pk_stuck = 0.0
			_pk_target = poker.next_spot(local + (local - tgt).normalized() * 0.6) if (local - tgt).length() > 0.01 else Vector3(INF, 0, 0)
			_pk_urgent = false
	else:
		_pk_stuck = 0.0

# ------------------------------------------------------------------ screeder

func _screed(p, delta: float) -> void:
	_screed_inner(p, delta)
	# Never press A on the hoist landing: that'd send them down in the cage
	if p.zone == "deck" and Vector2(p.position.x - _deck("hoist").x, p.position.z - _deck("hoist").z).length() < 1.6:
		p.ai_action = false

func _screed_inner(p, delta: float) -> void:
	var g = game
	var wy: float = g.work_y
	if g.phase == "inspect" and not g.defect_fixed:
		if go(p, "deck", Vector3(g.defect.position.x, wy, g.defect.position.z), 0.6):
			p.ai_action = true
		return
	if g.climb.active and g.climb.smoko.bot_step(p, self):
		return
	if g.climb.active:
		# The second rigger (the screeder's seat on a climb day): once a section's rolled in, up on
		# the frame to bolt the opposite corners alongside the rigger; between sections, by the frame
		_spot_tries.clear()
		_strip_runs.clear()
		_scr = {"mode": "seek", "x": 0.0, "dir": 1.0, "end": 0.0, "t": 0.0}
		if p.busy == "mate":
			_bolt_up(p)
			return
		if g.climb.stage == "pin" and g.climb.bolts.mate_wanted():
			if go(p, "deck", _deck("rigger"), 0.5):
				p.ai_action = _tap()
			return
		if p.busy == "":
			go(p, "deck", _deck("rigger") + Vector3(1.6, 0, 1.4), 0.6)
		return
	if g.phase != "pour":
		_spot_tries.clear()
		_strip_runs.clear()
		_scr = {"mode": "seek", "x": 0.0, "dir": 1.0, "end": 0.0, "t": 0.0}
		if p.busy == "":
			go(p, "deck", _deck("screed") + Vector3(3.2, 0, 8.2))
		return
	if p.zone != "deck":
		go(p, "deck", _deck("screed") + Vector3(3.2, 0, 8.2))
		return
	var scr = g.screed
	var pour = g.pour
	var _fin = g.get("finish")
	if _fin != null and p.role == "poker" and p.tool == "screed":
		# (the poker hand on a board a person left: purple close to going off
		# comes first, and it's left lying for them again)
		var hot: Array = pour.raw_spots(1, 0.0)
		if not hot.is_empty() and float(hot[0][1]) > 0.45:
			p.ai_action = false
			_fin.drop(p)
			return
	if p.tool != "screed" and _fin == null:
		return   # (the board's handed over automatically)
	if p.tool != "screed":
		# (the board's handed over automatically. While a concreter has it, the
		# screeder does the later steps: the bull float and the broom)
		var bh = scr.holder
		if bh == null or not is_instance_valid(bh):
			_fin.bot_stop(p)
			if p.tool != "":
				_fin.drop(p)
		elif not _fin.bot_work(p, delta, self):
			_fin.bot_stop(p)
			var wait: Vector3 = _deck("screed") + Vector3(3.2, 0, 8.2)
			walk(p, Vector3(wait.x, wy, wait.z), 0.8)
		return
	var local: Vector3 = p.position - pour.position
	local.y = 0.0
	var hose: Vector3 = g._pour_local(g.discharge())
	var half_d: float = pour.bd * 0.5 - 0.5
	if g.autotest:
		# (where the screeder's time goes, for the autotest's log)
		scr_t[_scr["mode"]] = float(scr_t.get(_scr["mode"], 0.0)) + delta
		_scr_log -= delta
		if _scr_log <= 0.0:
			_scr_log = 30.0
			print("[autotest]     screeder: %s | rough %d%%" % [str(scr_t), int(pour.rough_share() * 100.0) if pour.has_method("rough_share") else -1])
	match _scr["mode"]:
		"seek":
			var full: bool = g._filled_ratio() >= 1.0
			# (spots tried a few times without luck are left a while)
			var now: float = g.phase_t
			for k in _spot_tries.keys():
				if _spot_tries[k]["n"] >= 3 and now - float(_spot_tries[k]["at"]) > 20.0:
					_spot_tries.erase(k)
			var skip: Array = []
			for k in _spot_tries:
				if _spot_tries[k]["n"] >= 3:
					skip.append(_spot_tries[k]["p"])
			var room := _poker_room()
			var tgt: Vector3 = pour.needs_screed(local, hose, 0.0 if full else 2.4, skip, room, POKER_ROOM + 0.6)
			if tgt.x == INF:
				if g.autotest:
					scr_t["wait"] = float(scr_t.get("wait", 0.0)) + delta
				# Nothing ready: wait behind the pokers, out from under the boom
				var wait := Vector3(clampf(hose.x - 4.0, -pour.bw * 0.5 + 1.0, pour.bw * 0.5 - 1.0), 0, clampf(-hose.z * 0.5, -pour.bd * 0.5 + 1.5, pour.bd * 0.5 - 1.5))
				wait = _on_slab(_out_of_room(wait, room), 1.0)
				walk(p, pour.position + Vector3(wait.x, 0, wait.z) + Vector3(0, wy - pour.position.y, 0), 0.8)
				return
			var strip: float = scr.BOARD - 0.3
			# Whole strips first, the nearest one with a good run of work on it: that's what covers a
			# slab. (The oldest patch on its own had the board criss-crossing the deck for odd bits
			# while full strips sat waiting.)
			var sx := _best_strip(local, strip, half_d, room, hose, full)
			if sx > -INF:
				_scr = _strip_pull(sx, 1.0 if local.z < 0.0 else -1.0, half_d)
				return
			var x: float = clampf(roundf((tgt.x + pour.bw * 0.5 - strip * 0.5) / strip) * strip - pour.bw * 0.5 + strip * 0.5, -pour.bw * 0.5 + 1.2, pour.bw * 0.5 - 1.2)
			var dir := 1.0 if tgt.z < 0.0 else -1.0
			if pour.round_r > 0.0:
				x = clampf(x, -pour.round_r + 1.2, pour.round_r - 1.2)
			# (a strip with the poker on it is pulled from the far end, toward them,
			# and stops short of their room)
			if _strip_start_in_room(x, dir, half_d, room):
				dir = -dir
			if pour.strip_work(x - strip * 0.5, x + strip * 0.5) >= 14 and absf(tgt.x - x) < 1.3 and not _strip_worn(x) and not _strip_start_in_room(x, dir, half_d, room):
				_scr = _strip_pull(x, dir, half_d)
			else:
				# Odd bits (a corner, an edge, a patch a strip can't reach): stand
				# inside it, board on the patch, and pull it in toward the middle
				_scr = {"mode": "spot_go", "tgt": tgt, "t": 0.0}
		"spot_go":
			var tgt2: Vector3 = _scr["tgt"]
			var n := _inward(tgt2)
			# Second and third goes at the same patch come at it from an angle
			var key := "%d,%d" % [int(round(tgt2.x * 2.0)), int(round(tgt2.z * 2.0))]
			var tries: int = int(_spot_tries.get(key, {}).get("n", 0))
			if tries == 1:
				n = n.rotated(Vector3.UP, 0.7)
			elif tries >= 2:
				n = n.rotated(Vector3.UP, -0.7)
			var stand := _on_slab(tgt2 + n * 0.85, 0.45)
			_scr["t"] += delta
			p.ai_action = false
			# (a patch they can't walk to, behind the core or a box-out: don't stand pushing at it)
			var was_at: Vector3 = _scr.get("at", local)
			if local.distance_to(was_at) > 0.25:
				_scr["at"] = local
				_scr["still"] = 0.0
			else:
				_scr["at"] = was_at
				_scr["still"] = float(_scr.get("still", 0.0)) + delta
			var stuck: bool = float(_scr["still"]) > 1.2
			if stuck:
				tries = 2   # (and leave it a good while)
			if walk(p, pour.position + Vector3(stand.x, wy - pour.position.y, stand.z), 0.25) or stuck or _scr["t"] > 7.0 * sqrt(pour.vol_k):
				_spot_tries[key] = {"n": tries + 1, "at": g.phase_t, "p": tgt2}
				p.model.rotation.y = atan2(-n.x, -n.z)   # facing the patch
				_scr = {"mode": "spot_pull", "tgt": tgt2, "n": n, "from": stand, "t": 0.0}
		"spot_pull":
			var n2: Vector3 = _scr["n"]
			_scr["t"] += delta
			p.ai_action = true
			if _scr["t"] < 0.3:
				# Board down onto the patch first
				p.model.rotation.y = atan2(-n2.x, -n2.z)
				return
			var to_pt := _on_slab((_scr["from"] as Vector3) + n2 * 1.5, 0.45)
			if walk(p, pour.position + Vector3(to_pt.x, wy - pour.position.y, to_pt.z), 0.25) or _scr["t"] > 3.5 or _in_room(local + n2 * 0.9, _poker_room()):
				p.ai_action = false
				_scr = {"mode": "seek", "x": 0.0, "dir": 1.0, "end": 0.0, "t": 0.0}
		"approach":
			var dir: float = _scr["dir"]
			# Walking backwards, the board trails behind: start right at the form so
			# it's dragged in over the edge row, and finish at the far form
			var start := Vector3(_scr["x"], 0, float(_scr.get("start", -_half_at(float(_scr["x"]), half_d) * dir)))
			var at: Vector3 = pour.position + start
			at.y = wy
			_scr["t"] += delta
			# Stepping across to the next strip, the board stays down: it's
			# dragged along the form, finishing the edge and the corners
			# (only if there's concrete under the board, not bare deck)
			var room_a := _poker_room()
			p.ai_action = bool(_scr.get("hold", false)) and _under_board(p) and not _in_room(local, room_a)
			if _in_room(start, room_a):
				# (the poker's moved onto where this pull starts: find other work)
				p.ai_action = false
				_scr = {"mode": "seek", "x": 0.0, "dir": 1.0, "end": 0.0, "t": 0.0}
				return
			if walk(p, at, 0.35) or _scr["t"] > 6.0 * sqrt(pour.vol_k):
				if not p.ai_action:
					p.model.rotation.y = 0.0 if dir > 0.0 else PI
				_scr["mode"] = "sweep"
				_scr["t"] = 0.0
		"sweep":
			var dir2: float = _scr["dir"]
			var end: Vector3 = pour.position + Vector3(_scr["x"], 0, float(_scr["end"]))
			end.y = wy
			_scr["t"] += delta
			p.ai_action = _under_board(p) or scr.carry > 0.01
			var arrived := walk(p, end, 0.3)
			# Don't screed under the boom's hose
			var ahead: Vector3 = local + Vector3(0, 0, dir2 * 1.2)
			var under_hose: bool = g._filled_ratio() < 1.0 and Vector2(ahead.x - hose.x, ahead.z - hose.z).length() < 1.6
			# Nor right up behind a person on the poker: stop short of their room
			var room_s := _poker_room()
			var at_poker: bool = _in_room(ahead, room_s) or _in_room(local, room_s)
			if at_poker:
				arrived = false
			if arrived or _scr["t"] > 9.0 * sqrt(pour.vol_k) or under_hose or at_poker:
				p.ai_action = arrived
				# Down one strip and back up the next, the way a crew works a slab:
				# step across a board's width and pull it back the other way
				var strip: float = scr.BOARD - 0.3
				var nx := -INF
				if arrived:
					for cand in [float(_scr["x"]) + strip, float(_scr["x"]) - strip]:
						var lim: float = (pour.round_r if pour.round_r > 0.0 else pour.bw * 0.5) - 1.2
						var cx: float = clampf(cand, -lim, lim)
						if absf(cx - float(_scr["x"])) < 1.0:
							continue
						if pour.strip_work(cx - strip * 0.5, cx + strip * 0.5) >= 8 and not _strip_worn(cx):
							nx = cx
							break
				if nx > -INF:
					_scr = _strip_pull(nx, -dir2, half_d)
					_scr["hold"] = true
				else:
					p.ai_action = false
					_scr = {"mode": "seek", "x": 0.0, "dir": 1.0, "end": 0.0, "t": 0.0}

## The strip (its middle x, pour-local) most worth pulling now: plenty of concrete ready for the
## board, close to where the screeder stands, not worn out, not starting in a poker's room and not
## under the hose while the pour's still going. -INF if there's none.
func _best_strip(local: Vector3, strip: float, half_d: float, room: Array, hose: Vector3, full: bool) -> float:
	var pour = game.pour
	var lim: float = (pour.round_r if pour.round_r > 0.0 else pour.bw * 0.5) - 1.2
	var best := -INF
	var out := -INF
	var x := -lim
	while x <= lim:
		var work: int = pour.strip_work(x - strip * 0.5, x + strip * 0.5)
		if work >= 14 and not _strip_worn(x) and (full or absf(x - hose.x) > 2.4):
			var dir := 1.0 if local.z < 0.0 else -1.0
			if not _strip_start_in_room(x, dir, half_d, room):
				var score := float(work) - 4.0 * absf(x - local.x)
				if score > best:
					best = score
					out = x
		x += strip
	return out

## Where the people on the poker are (pour-local), when they're out on the
## slab during the pour: the screeder bot leaves them POKER_ROOM.
func _poker_room() -> Array:
	var out: Array = []
	var g = game
	if g.phase != "pour":
		return out
	for q in g.players:
		if not q.bot and q.role == "poker" and q.zone == "deck":
			var l: Vector3 = q.position - g.pour.position
			out.append(Vector3(l.x, 0, l.z))
	return out

func _in_room(local: Vector3, room: Array) -> bool:
	for c in room:
		if Vector2(local.x - c.x, local.z - c.z).length() < POKER_ROOM:
			return true
	return false

## `v` moved out of the poker's room (pour-local), if it's in it.
func _out_of_room(v: Vector3, room: Array) -> Vector3:
	var out := v
	for c in room:
		var d := Vector2(out.x - c.x, out.z - c.z)
		if d.length() < POKER_ROOM + 0.5:
			if d.length() < 0.1:
				d = Vector2(-1, 0)
			d = d.normalized() * (POKER_ROOM + 0.5)
			out = Vector3(c.x + d.x, 0, c.z + d.y)
	return out

## Does a pull down the strip at `x` in direction `dir` start in the room?
func _strip_start_in_room(x: float, dir: float, half_d: float, room: Array) -> bool:
	if room.is_empty():
		return false
	var half := _half_at(x, half_d)
	var band: Vector2 = game.pour.strip_band(x - (game.screed.BOARD - 0.3) * 0.5, x + (game.screed.BOARD - 0.3) * 0.5)
	var start := -half * dir
	if band.x != INF:
		start = maxf(-half, band.x - 1.5) if dir > 0.0 else minf(half, band.y + 1.5)
		if absf(start) > half - 2.0:
			start = -half * dir
	return _in_room(Vector3(x, 0, start), room)

## A pull down the strip at `x`, only as far as there's concrete wanting it:
## from the form (or just short of the first rough bit) to just past the last.
func _strip_pull(x: float, dir: float, half_d: float) -> Dictionary:
	var pour = game.pour
	var strip: float = game.screed.BOARD - 0.3
	var half := _half_at(x, half_d)
	var band: Vector2 = pour.strip_band(x - strip * 0.5, x + strip * 0.5)
	var start := -half * dir
	var end := half * dir
	if band.x != INF:
		if dir > 0.0:
			start = maxf(-half, band.x - 1.5)
			end = minf(half, band.y + 1.5)
		else:
			start = minf(half, band.y + 1.5)
			end = maxf(-half, band.x - 1.5)
	# (a start within a couple of metres of the form goes right to it, to catch the edge)
	if absf(start) > half - 2.0:
		start = -half * dir
	if absf(end) > half - 2.0:
		end = half * dir
	var key := int(roundf(x * 2.0))
	var run: Dictionary = _strip_runs.get(key, {"n": 0, "at": 0.0})
	_strip_runs[key] = {"n": int(run["n"]) + 1, "at": game.phase_t}
	return {"mode": "approach", "x": x, "dir": dir, "start": start, "end": end, "t": 0.0}

## A strip that's been pulled a couple of times lately: what's left on it is
## odd bits (low spots, fresh top-ups), better done as spot work or later.
func _strip_worn(x: float) -> bool:
	var key := int(roundf(x * 2.0))
	if not _strip_runs.has(key):
		return false
	var run: Dictionary = _strip_runs[key]
	if game.phase_t - float(run["at"]) > STRIP_REST:
		_strip_runs.erase(key)
		return false
	return int(run["n"]) >= STRIP_AGAIN

## Concrete in front of the screeder, where the board would land (or just
## inside it, so a pull that starts at the form still catches the edge row).
func _under_board(p) -> bool:
	var pour = game.pour
	var fwd := Vector3(sin(p.model.rotation.y), 0, cos(p.model.rotation.y))
	var c: Vector3 = p.global_position + fwd * 0.85 - pour.position
	return pour.height_at(c) > 0.05 or pour.height_at(c + fwd * 0.5) > 0.05 or pour.height_at(c - fwd * 0.6) > 0.05

## Pulls a pour-local point onto the slab, `margin` in from its edge.
func _on_slab(v: Vector3, margin: float) -> Vector3:
	var pour = game.pour
	var out := Vector3(v.x, 0, v.z)
	if pour.round_r > 0.0:
		var f := Vector2(out.x, out.z).limit_length(pour.round_r - margin - 0.4)
		return Vector3(f.x, 0, f.y)
	out.x = clampf(out.x, -pour.bw * 0.5 + margin, pour.bw * 0.5 - margin)
	out.z = clampf(out.z, -pour.bd * 0.5 + margin, pour.bd * 0.5 - margin)
	return out

## Which way is "in" from a spot on the slab: straight in from the nearest
## edge (or corner), or toward the middle of a round slab.
func _inward(v: Vector3) -> Vector3:
	var pour = game.pour
	if pour.round_r > 0.0:
		var f := Vector2(-v.x, -v.z)
		if f.length() < 0.5:
			f = Vector2(0, 1)
		f = f.normalized()
		return Vector3(f.x, 0, f.y)
	var n := Vector3.ZERO
	if absf(v.x) > pour.bw * 0.5 - 1.6:
		n.x = -signf(v.x)
	if absf(v.z) > pour.bd * 0.5 - 1.6:
		n.z = -signf(v.z)
	if n == Vector3.ZERO:
		n = Vector3(0, 0, -signf(v.z) if absf(v.z) > 0.1 else 1.0)
	return n.normalized()

## How far a screed strip at `x` runs from the middle: the whole depth of a
## square slab, or the chord of a round one.
func _half_at(x: float, half_d: float) -> float:
	var r: float = game.pour.round_r
	if r <= 0.0:
		return half_d
	return maxf(0.6, sqrt(maxf(0.0, (r - 0.55) * (r - 0.55) - x * x)))

## Test only (`--naive-dog`): dogs the way a first-timer would, through the
## buttons: push the stick toward the ghost, and hold A once it's over it.
func _dog_like_a_person(p) -> void:
	var c = game.climb
	if p.busy != "dogman":
		p.ai_action = c.stage in ["fly", "guide"] and _tap()
		return
	if c.stage != "guide" or c.load == null:
		return
	var lp: Vector3 = c.load.position
	var to := Vector3(c.LAT_X - lp.x, 0, c.RUNWAY_Z - lp.z)
	# Test only (`--knocktest`): steer it gently into the tower first
	if _knocktest and c.stage_t < 9.0:
		to = Vector3(c.LAT_X - lp.x, 0, 0.0 - lp.z)
		p.ai_slow = true
		var local0 := to.normalized().rotated(Vector3.UP, -game.cam_yaw)
		p.ai_move = Vector2(local0.x, local0.z)
		p.ai_action = c.stage_t > 1.0   # lower it as it drifts in
		return
	if to.length() > 0.35:
		var local := to.normalized().rotated(Vector3.UP, -game.cam_yaw)
		p.ai_move = Vector2(local.x, local.z)
	else:
		p.ai_action = true
