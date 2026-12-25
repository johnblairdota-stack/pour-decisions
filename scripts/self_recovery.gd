## Getting your own ute unstuck off the clock (explore.gd), with the gear from the 4x4 shop
## (models: tools/blender/recovery_gear.py, fitted by ute_kit.gd).
##
##   boards       Bogged in the mud or sand: hop out, dig the front wheels clear, wedge a board hard
##                in under each, get back in, low range, easy on the throttle, and it walks out. Boot
##                it and the wheels spin and spit the boards out: dig and lay them again. Then go back
##                and pull the boards out by their leashes. That's the real order (the board makers'
##                own steps: clear round the tyres, wedge them in, low first, no wheelspin, fetch them).
##   compressor   Lets the tyres down twice as quick (four deflators) and pumps them up anywhere.
##   recoverykit  On the winch: a tree trunk protector round the tree, a rated shackle, a dampener
##                over the rope, an extension strap for a tree further off, and when it's dug in deep
##                the rope doubled back through the snatch block (half the speed, twice the pull).
##                With no winch, the mate uses your strap and there's no carton owing.
##
## The digging, wedging and pulling are Motion moves (motion.gd): SHOVEL, PUSH and HAUL, quicker each
## time, full length again after a botch. Holding A does them too. Nothing here pays.
extends RefCounted

const UteKit := preload("res://scripts/ute_kit.gd")
const F := preload("res://scripts/factory.gd")

const SOFT := ["mud", "sand"]        # what the boards are for (never on rock or road)
const BOARD_MU := 0.95               # what the tyres bite on, up on the studs
const BOARD_L := 1.10
const DIG_T := 4.5                   # s of held A to dig one wheel clear
const SCOOP := 0.24                  # how much of it one shovelful is
const WEDGE_T := 1.8
const FETCH_T := 1.8
const NEAR := 1.5                    # m from the job to work on it
const EASY := 0.6                    # throttle past this out of low range spins the wheels
const RUN := 8.5                     # m from where it was bogged that the boards and its run carry it
const EXTENSION := 9.0               # m the extension strap adds to the winch's reach
const WHEELS := ["FL", "FR"]
const SIDE := ["front left", "front right"]

var m                                # explore.gd
var prompt := ""                     # what the TV asks for on foot ("" for nothing), and its button
var prompt_key := "A"
var asking := false                  # a Motion move's wanted now (the right stick isn't the camera)
var _work := ""                      # the job in hand this frame: "dig", "wedge", "fetch"
var _phase := 0.0
var _shovel: Node3D
var _rig: Array = []                 # what's hung on the winch rope
var _rope2: MeshInstance3D
var _double := false
var _tree_r := 0.0
var _pump: Node3D

func _init(explore) -> void:
	m = explore

# ------------------------------------------------------------------ what's aboard

func has_kit(c: Dictionary) -> bool:
	return "recoverykit" in (c["kit"] as Array)

## The boards are on the ute (not left behind in a bog).
func has_boards(c: Dictionary) -> bool:
	return "boards" in (c["kit"] as Array) and not (c.get("sr", {}) as Dictionary).get("out", false)

## Stuck in the soft stuff, with boards aboard to get out with.
func bogged(c: Dictionary) -> bool:
	if not has_boards(c) or m._dead(c) or c["rb"] or (c["v"] as Vector2).length() > 0.8:
		return false
	return c.has("bog_at") and (c["bog_at"] as Vector2).distance_to(c["pos"]) < 1.5

## Everything put away (back to work, or the utes swapped).
func clear() -> void:
	hands_off()
	unrig()
	_drop(_pump)
	_pump = null
	for c in m.utes:
		if c.has("sr"):
			_free_job(c)

func _free_job(c: Dictionary) -> void:
	for w in c["sr"]["w"]:
		_drop(w["node"])
		_drop(w["heap"])
	c.erase("sr")
	_stowed(c, true)

func _drop(n) -> void:
	if n != null and is_instance_valid(n):
		(n as Node).queue_free()

func _stowed(c: Dictionary, on: bool) -> void:
	var b = (c["node"] as Node3D).get_node_or_null("Body/boards")
	if b != null:
		(b as Node3D).visible = on

# ------------------------------------------------------------------ on foot: dig, wedge, fetch

func out_says(c: Dictionary) -> String:
	return "Get out and use the boards" if bogged(c) else "Get out"

## Out of the ute: if it's bogged and the boards are aboard, there's a job to do.
func got_out(c: Dictionary) -> void:
	air(c, true)
	if bogged(c) and not c.has("sr"):
		c["sr"] = {"from": c["pos"], "out": false, "ran": false, "spin": 0.0, "w": [_wheel(), _wheel()]}

## The top of the ground you see at `p`: in the bog and the sand traps what's walked and driven on is
## the firm bottom, well under the churned top.
func top(p: Vector2) -> float:
	if m.park != null and m.park.surface(p) in SOFT:
		return maxf(m.floor_y(p), m.Terrain.y(p) + 0.09)
	return m.floor_y(p)

func _wheel() -> Dictionary:
	return {"dug": 0.0, "laid": 0.0, "got": 0.0, "node": null, "heap": null}

## Back in the ute, or off home: nothing in hand.
func hands_off() -> void:
	prompt = ""
	_work = ""
	if _shovel != null and is_instance_valid(_shovel):
		_shovel.visible = false
	if asking:
		asking = false
		var p = m._who
		if p != null and is_instance_valid(p):
			p.cues.clear()

func _fwd(c: Dictionary) -> Vector2:
	return Vector2(sin(float(c["yaw"])), cos(float(c["yaw"])))

## The ground just in front of front wheel `i`.
func _wheel_at(c: Dictionary, i: int) -> Vector2:
	var w := ((c["node"] as Node3D).get_node(WHEELS[i]) as Node3D).position
	var f := _fwd(c)
	return (c["pos"] as Vector2) + f * w.z + Vector2(f.y, -f.x) * w.x

## Each frame on foot, before the walking: finds the job in reach and works it.
func on_foot(dt: float, inp: Dictionary) -> void:
	var at := Vector2(m.me.position.x, m.me.position.z)
	var was := asking
	prompt = ""
	prompt_key = "A"
	_work = ""
	asking = false
	for c in m.utes:
		if c.has("sr") and not m._swim:
			if c["sr"]["out"]:
				_fetch(c, at, dt, inp)
			else:
				_set_up(c, at, dt, inp)
		if prompt != "":
			break
	if was and not asking and m._who != null:
		(m._who.cues as Array).clear()
	if asking:
		inp["jump"] = false
	if _shovel != null and is_instance_valid(_shovel):
		_shovel.visible = _work == "dig"

## Digging the front wheels clear and wedging a board in under each.
func _set_up(c: Dictionary, at: Vector2, dt: float, inp: Dictionary) -> void:
	var sr: Dictionary = c["sr"]
	if (c["pos"] as Vector2).distance_to(sr["from"]) > 2.0:
		# (winched or snatched out in the meantime: any boards that went in still want fetching)
		_moved_off(c)
		return
	if at.distance_to(c["pos"]) > 6.0:
		return
	var f := _fwd(c)
	var best := -1
	var bd := NEAR
	var left := 0
	for i in 2:
		if float(sr["w"][i]["laid"]) >= 1.0:
			continue
		left += 1
		var d := at.distance_to(_wheel_at(c, i) + f * 0.75)
		if d < bd:
			bd = d
			best = i
	if left == 0:
		prompt = "Boards are in. Hop in: %s, easy on the throttle" % ("MUD mode" if c["name"] == "Shark" else "4L")
		prompt_key = "X" if not m._near_ute().is_empty() else ""
		return
	if best < 0:
		prompt = "Round to the front wheels: dig them clear, then wedge the boards in" if left == 2 else "One board's in. Round to the other front wheel"
		prompt_key = ""
		return
	var w: Dictionary = sr["w"][best]
	var wp := _wheel_at(c, best)
	if float(w["dug"]) < 1.0:
		var k := _do("dig", Motion.SHOVEL, "Dig out the %s tyre" % SIDE[best], float(w["dug"]), DIG_T, dt, inp, wp)
		w["dug"] = minf(1.0, float(w["dug"]) + k)
		_heap(c, best)
		if float(w["dug"]) >= 1.0:
			_done(c, "The %s tyre's clear. Now wedge a board in under it." % SIDE[best])
	else:
		if w["node"] == null:
			w["node"] = UteKit.gear("Board")
			m.add_child(w["node"])
			_stowed(c, false)
		var k := _do("wedge", Motion.PUSH, "Wedge the board in under the %s tyre" % SIDE[best], float(w["laid"]), WEDGE_T, dt, inp, wp)
		w["laid"] = minf(1.0, float(w["laid"]) + k)
		if float(w["laid"]) >= 1.0:
			_done(c, "In tight. Same again on the other side." if left == 2 else "Both boards in. Hop in, low range, and ease it out.")
	_place_boards(c)

## Going back for the boards once the ute's out.
func _fetch(c: Dictionary, at: Vector2, dt: float, inp: Dictionary) -> void:
	var sr: Dictionary = c["sr"]
	var left := 0
	for w in sr["w"]:
		if w["node"] != null:
			left += 1
	for w in sr["w"]:
		if w["node"] == null:
			continue
		var bp := Vector2((w["node"] as Node3D).position.x, (w["node"] as Node3D).position.z)
		if at.distance_to(bp) > NEAR + 0.3:
			continue
		var k := _do("fetch", Motion.HAUL, "Pull the board out by its leash", float(w["got"]), FETCH_T, dt, inp, bp)
		w["got"] = minf(1.0, float(w["got"]) + k)
		(w["node"] as Node3D).position.y = float(w["y"]) + float(w["got"]) * 0.25
		if float(w["got"]) >= 1.0:
			_drop(w["node"])
			_drop(w["heap"])
			w["node"] = null
			w["heap"] = null
			_done(c, "Got one. There's another." if left == 2 else "Both boards shaken off and strapped back on the ute.")
			if left == 1:
				_free_job(c)
		return
	if left > 0 and at.distance_to(sr["from"]) < 14.0:
		prompt = "Go back for your boards (%d left)" % left
		prompt_key = ""

## One frame of a job: asks for the move on the phone and pad, shows it on the TV, and says how much
## of it got done.
func _do(job: String, kind: String, verb: String, done: float, t: float, dt: float, inp: Dictionary, face: Vector2) -> float:
	asking = true
	_work = job
	var p = m._who
	var real: bool = p != null and is_instance_valid(p) and not m._demo
	var got := 0.0
	if real:
		Motion.ask(p, kind)
		got = Motion.work(p, kind, dt, t)
		if kind == Motion.SHOVEL and Motion.scoops(p) > 0:
			var share := SCOOP * WorkPace.repeat_k(p, kind)
			WorkPace.worked(p, kind, share)
			got += share
		(p.cues as Array).clear()
		p.cue("action", verb, done)
		p.gold(true)
	elif inp["hold_a"]:
		got = dt / t
	prompt = verb + (Motion.how(p, kind) if real else "")
	if done > 0.0:
		prompt += " · %d%%" % roundi(done * 100.0)
	if got > 0.0:
		var to := face - Vector2(m.me.position.x, m.me.position.z)
		m._yaw = lerp_angle(m._yaw, atan2(to.x, to.y), minf(1.0, dt * 8.0))
		var was := _phase
		_phase += dt * (5.5 if job == "dig" else 4.0) if inp["hold_a"] else 1.1
		if job == "dig" and floorf(was / TAU) != floorf(_phase / TAU):
			var mud: bool = m.park != null and m.park.surface(face) == "mud"
			for i in 3:
				m._puff(Vector3(face.x, top(face) + 0.1 + 0.1 * i, face.y), Color("5b4330") if mud else Color("d8bf8e"), 0.10, 0.5)
			if m.game.sfx != null:
				m.game.sfx.hit("shovel_scrape")
	return got

func _done(_c: Dictionary, text: String) -> void:
	m._toast_msg(text)
	if m._who != null:
		m.game.haptic(m._who, "30,30,50")

## Bent over the job, the shovel in hand when it's digging.
func pose() -> void:
	if m.model == null:
		return
	m.model.position = Vector3(0, -m.HIP, 0)
	if _work == "":
		return
	var s := sin(_phase)
	# (down on the haunches, leaning in from the hips)
	var bend := 0.38 if _work == "dig" else 0.5
	m.model.position += Vector3(0, -0.10 if _work == "dig" else -0.30, -0.25)
	m.model.rotation.x = bend + s * 0.08
	for l in ["LegL", "LegR"]:
		(m.model.get_node(l) as Node3D).rotation = Vector3(-bend, 0, 0)
	(m.model.get_node("ArmL") as Node3D).rotation = Vector3(-1.05 - s * 0.35, 0, 0.12)
	(m.model.get_node("ArmR") as Node3D).rotation = Vector3(-0.75 - s * 0.35, 0, -0.12)
	if _work != "dig":
		return
	if _shovel == null or not is_instance_valid(_shovel):
		_shovel = UteKit.gear("Shovel")
		m.model.add_child(_shovel)
	_shovel.visible = true
	_shovel.position = Vector3(0.0, 1.26 + s * 0.05, 0.40)
	_shovel.rotation = Vector3(-1.05 - s * 0.45, 0, 0)

## The boards where they've got to: sliding in, wedged up at an angle, then pressed flat.
func _place_boards(c: Dictionary) -> void:
	var sr: Dictionary = c["sr"]
	var f := _fwd(c)
	for i in 2:
		var w: Dictionary = sr["w"][i]
		if w["node"] == null or sr["out"]:
			continue
		var n := w["node"] as Node3D
		var from := _wheel_at(c, i) if not w.has("at") else (w["at"] as Vector2)
		if float(w["laid"]) >= 1.0 and not w.has("at"):
			w["at"] = from
		var run := ((c["pos"] as Vector2) - (sr["from"] as Vector2)).dot(f)
		var flat := clampf(run / 0.9, 0.0, 1.0)
		var p := from + f * (0.12 + BOARD_L * 0.5 + (1.0 - float(w["laid"])) * 0.7)
		# (the ramp end down in the hole under the tyre, the far end up on the lip)
		var tilt := lerpf(0.26, 0.04, flat)
		w["y"] = top(p) + lerpf(0.05, 0.015, flat)
		n.position = Vector3(p.x, w["y"], p.y)
		n.basis = Basis(Vector3.UP, float(c["yaw"]) if not w.has("yaw") else float(w["yaw"])) * Basis(Vector3.RIGHT, -tilt)
		if w.has("at") and not w.has("yaw"):
			w["yaw"] = c["yaw"]

## What's been dug out, in a heap to the side.
func _heap(c: Dictionary, i: int) -> void:
	var w: Dictionary = c["sr"]["w"][i]
	var f := _fwd(c)
	var p := _wheel_at(c, i) + f * 0.55 + Vector2(f.y, -f.x) * (0.55 if i == 0 else -0.55)
	if w["heap"] == null:
		var mud: bool = m.park != null and m.park.surface(c["pos"]) == "mud"
		w["heap"] = F.sphere(0.34, F.color_mat(Color("5b4330") if mud else Color("d8bf8e"), false))
		m.add_child(w["heap"])
	var k := sqrt(float(w["dug"]))
	(w["heap"] as Node3D).position = Vector3(p.x, top(p) - 0.03, p.y)
	(w["heap"] as Node3D).scale = Vector3(maxf(0.05, k), maxf(0.05, 0.45 * k), maxf(0.05, 1.2 * k))

func _moved_off(c: Dictionary) -> void:
	for w in c["sr"]["w"]:
		if w["node"] != null:
			w["laid"] = 1.0
			c["sr"]["out"] = true
	if not c["sr"]["out"]:
		_free_job(c)

# ------------------------------------------------------------------ driving out

## Each frame at the wheel, from explore.gd's _drive: true while the boards are giving the tyres
## something to bite on.
func on_boards(c: Dictionary, surf: String, gas: float, low: bool, vf: float, dt: float) -> bool:
	if surf in SOFT and (float(c["stuck"]) > 0.6 or float(c["dig"]) > 0.08) and absf(vf) < 1.0:
		c["bog_at"] = c["pos"]
	if not c.has("sr"):
		return false
	var sr: Dictionary = c["sr"]
	if sr["out"]:
		# (the run it's got up off the boards carries it on a bit)
		var run := (c["pos"] as Vector2).distance_to(sr["from"])
		return run < RUN and not sr["ran"] and gas > 0.0
	if (c["pos"] as Vector2).distance_to(sr["from"]) > 2.0 and not _both(sr):
		_moved_off(c)
		return false
	if not _both(sr):
		if gas > 0.3:
			m._hint(c, "boards", "Not yet: dig both front wheels clear and get a board under each.")
		return false
	if gas <= 0.0:
		sr["spin"] = maxf(0.0, float(sr["spin"]) - dt)
		return false
	if c["drive"] == "2H":
		m._hint(c, "boards2h", "The boards are under the front wheels: get it out of 2H so the fronts drive.")
		return false
	# boot it and they spin (low range is geared down so far it only walks)
	if gas > EASY and not low and vf < 1.5:
		sr["spin"] = float(sr["spin"]) + dt
		if float(sr["spin"]) > 0.4:
			_spat(c)
		return false
	_place_boards(c)
	c["dig"] = maxf(0.0, float(c["dig"]) - dt * 0.14)
	c["stuck"] = 0.0
	var gone := ((c["pos"] as Vector2) - (sr["from"] as Vector2)).dot(_fwd(c))
	if gone > float(m.Utes.SPEC[c["name"]]["wb"]) + 1.3:
		sr["out"] = true
		c.erase("bog_at")
		_done(c, "Out, all on your own! Stop on firm ground and go back for your boards.")
	return true

## The fastest it goes up over the boards (m/s): a walk, till it's clear of them.
func top_speed(c: Dictionary) -> float:
	return 99.0 if (c.get("sr", {}) as Dictionary).get("out", false) else 1.5

func _both(sr: Dictionary) -> bool:
	return float(sr["w"][0]["laid"]) >= 1.0 and float(sr["w"][1]["laid"]) >= 1.0

## Too much throttle: the wheels spin on the boards, spit them out and dig in again.
func _spat(c: Dictionary) -> void:
	var sr: Dictionary = c["sr"]
	sr["spin"] = 0.0
	sr["from"] = c["pos"]
	for i in 2:
		var w: Dictionary = sr["w"][i]
		_drop(w["node"])
		_drop(w["heap"])
		sr["w"][i] = _wheel()
	_stowed(c, true)
	c["bog_at"] = c["pos"]
	c["dig"] = minf(0.28, float(c["dig"]) + 0.08)
	m._shake = maxf(m._shake, 0.2)
	m._thud = maxf(m._thud, 0.5)
	WorkPace.start_over(m._who, Motion.SHOVEL)
	WorkPace.start_over(m._who, Motion.PUSH)
	m._toast_msg("Too much boot! The wheels spun and spat the boards. Dig, lay them again, then %s and easy." % ("MUD mode" if c["name"] == "Shark" else "4L"))

# ------------------------------------------------------------------ air

func air_speed(c: Dictionary) -> float:
	return 2.0 if "compressor" in (c["kit"] as Array) else 1.0

## The compressor down on the dirt by the front wheel while it's running.
func air(c: Dictionary, stop := false) -> void:
	var on: bool = not stop and c.has("air_job") and "compressor" in (c["kit"] as Array)
	if on == (_pump != null):
		return
	var own = (c["node"] as Node3D).get_node_or_null("Body/compressor")
	if own != null:
		(own as Node3D).visible = not on
	if not on:
		_drop(_pump)
		_pump = null
		return
	_pump = UteKit.gear("Compressor")
	if _pump == null:
		return
	var f := _fwd(c)
	var out := Vector2(-f.y, f.x)
	var p := _wheel_at(c, 1) + out * 0.75 - f * 0.1
	m.add_child(_pump)
	_pump.position = Vector3(p.x, top(p) + 0.01, p.y)
	_pump.rotation.y = atan2(out.x, out.y)
	# (its hose run over to the valve)
	var r := F.box(Vector3(0.016, 0.016, 1.0), F.color_mat(Color("17181a")), Vector3.ZERO, false)
	_pump.add_child(r)
	m._rope(r, Vector3(-0.16, 0.09, 0.0), Vector3(0.0, 0.30, -0.56))

# ------------------------------------------------------------------ on the winch

func extra_reach(c: Dictionary) -> float:
	return EXTENSION if has_kit(c) else 0.0

func rigged() -> bool:
	return not _rig.is_empty()

func pull_speed() -> float:
	return 0.6 if _double else 1.0

func pull_force() -> float:
	return 2.0 if _double else 1.0

## Rigs the winch rope out of the recovery kit: `a` is what it's going to (explore.gd _winch_anchor).
func rig(c: Dictionary, rec: Dictionary, a: Dictionary) -> void:
	unrig()
	if not has_kit(c):
		return
	_double = float(c["dig"]) > 0.12 or float(c["belly"]) > 0.3
	_tree_r = maxf(0.12, _trunk(a, float(rec["y"]))) if a["tree"] else 0.0
	var names := ["Shackle", "Dampener"]
	if a["tree"]:
		names.append("TreeStrap")
	if _double:
		names.append("SnatchBlock")
		_rope2 = (rec["rope"] as MeshInstance3D).duplicate()
		m.add_child(_rope2)
	for nm in names:
		var n := UteKit.gear(nm)
		if n != null:
			m.add_child(n)
			_rig.append(n)

## How far out the drawn trunk comes at height `y`. (The one it's crashed into is
## slimmer, and a strap that size would sit inside the bark.)
func _trunk(a: Dictionary, y: float) -> float:
	var r := float(a.get("r", 0.0))
	var mm := a["it"].get("mm") as MultiMesh
	if mm == null or mm.mesh == null:
		return r
	var xf: Transform3D = a["it"]["xf"]
	var k := xf.basis.x.length()
	var h := (y - xf.origin.y) / xf.basis.y.length()
	var outs := []
	for s in mm.mesh.get_surface_count():
		var arr := mm.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var far := 0.0
		for i in ix.size():
			var p := v[ix[i]]
			var q := v[ix[i + 1 if i % 3 < 2 else i - 2]]
			if (p.y < h) != (q.y < h):
				var c := p.lerp(q, (h - p.y) / (q.y - p.y))
				far = maxf(far, Vector2(c.x, c.z).length())
		if far > 0.0:
			outs.append(far * k)
	# (bark patches stand a touch proud of the trunk, leaves hang well out past it)
	outs.sort()
	for o: float in outs:
		if o < outs[0] * 1.25:
			r = maxf(r, o)
	return minf(r, 1.6)

func rig_says(a: Dictionary) -> String:
	var to := "Tree protector, shackle and dampener on" if a["tree"] else "Anchor in, shackle and dampener on"
	return to + (". Rope doubled: half speed, twice the pull." if _double else ". Hold A.")

func unrig() -> void:
	for n in _rig:
		_drop(n)
	_rig.clear()
	_drop(_rope2)
	_rope2 = null
	_double = false

## The winch rope from the bar to its anchor, with whatever's rigged on it.
func rope_out(rec: Dictionary, bar: Vector3, hook: Vector3) -> void:
	if _rig.is_empty():
		m._rope(rec["rope"], bar, hook)
		return
	var back := bar - hook
	back.y = 0.0
	back = back.normalized()
	var face := Basis(Vector3.UP, atan2(back.x, back.z))
	var end := hook
	if _tree_r > 0.0:
		end = hook + back * _tree_r * 2.0 * 0.92
	var line := (bar - end).normalized()
	for n: Node3D in _rig:
		match String(n.name).rstrip("0123456789"):
			"TreeStrap":
				n.basis = face * Basis.from_scale(Vector3(_tree_r * 2.0, 1.0, _tree_r * 2.0))
				n.position = hook
			"Shackle":
				# (its pin through the strap's eyes, the bow towards the winch)
				n.basis = face * Basis(Vector3.RIGHT, PI * 0.5)
				n.position = end
			"SnatchBlock":
				n.basis = face * Basis(Vector3.UP, PI)
				n.position = end + line * 0.20
			"Dampener":
				n.basis = Basis.looking_at(-line, Vector3.UP)
				n.position = bar.lerp(end, 0.45)
	var tip := end + line * (0.20 if _double else 0.08)
	var side := Vector3.UP * 0.05
	m._rope(rec["rope"], bar, tip + (side if _double else Vector3.ZERO))
	if _rope2 != null:
		m._rope(_rope2, bar + Vector3.DOWN * 0.16, tip - side)

# ------------------------------------------------------------------ dev: --explore=live --bogged, --explore=boards

## A phone straight into a Hilux bogged in the middle of the bog, all the gear aboard.
func live() -> void:
	var kit := ["boards", "compressor", "recoverykit"]
	for u in m.utes:
		if u["name"] == "Hilux":
			m.Utes.apply_kit(u["node"], "hilux", kit)
			m._offroad(u, kit)
	m._demo_place(Vector2(-153.5, 166.2), Vector2(-195.0, 162.0))
	m.car["dig"] = 0.2
	m.car["bog_at"] = m.car["pos"]

## A stock-tyred Hilux with the boards and the compressor bogs itself, gets booted once in 4H (the
## boards spat), then gets out in 4L, goes back for the boards and pumps its tyres up; then one with a
## winch and the recovery kit winches out with the rope doubled. Prints what happened.
func demo(t: float) -> void:
	var bog := PackedVector2Array([Vector2(-126.0, 169.0), Vector2(-195.0, 162.0)])
	var dv: Dictionary = m._demo_dv
	var fk: Dictionary = m._fake
	var c: Dictionary = m.car
	if Engine.get_process_frames() % 30 == 0:
		print("[boards] %d t %.1f mode %s v %.1f prompt '%s' work %s" % [m._demo_step, t, m.mode, (c["v"] as Vector2).length() if not c.is_empty() else 0.0, prompt, _work])
	match int(m._demo_step):
		100, 110:
			dv.clear()
			var kit := ["boards", "compressor", "recoverykit"] if m._demo_step == 100 else ["bullbar", "winch", "recoverykit"]
			var nm := "Hilux" if m._demo_step == 100 else "Ranger"
			for u in m.utes:
				if u["name"] == nm:
					m.Utes.apply_kit(u["node"], nm.to_lower(), kit)
					m._offroad(u, kit)
			m._demo_place(bog[0], bog[1], nm)
			m.car["drive"] = "2H"
			dv["wp"] = 1
			m._next()
		101:
			if not bogged(c) or t < 1.0:
				m._demo_follow(bog, 14.0)
				if t > 45.0:
					_fail("never bogged")
			else:
				dv["ute"] = c
				print("[boards] bogged at %s, dig %.2f, says '%s'" % [c["pos"], c["dig"], out_says(c)])
				fk["use"] = true
				m._next()
		102, 104:
			# round to each front wheel, dig it out, wedge the board in; then back in
			var u: Dictionary = dv["ute"]
			if m.mode == "drive":
				if t > 2.0:
					_fail("still in the ute")
				return
			if not u.has("sr"):
				_fail("no job")
				return
			if _both(u["sr"]):
				if m._demo_step == 102 and _want("boards_laid"):
					_cam(u, 3.6, 2.0, -0.5)
					m._shot("boards_laid")
					return
				if m._shot_q.is_empty():
					dv.erase("cam")
					u["drive"] = "4H" if m._demo_step == 102 else "4L"
					m._get_in(u)
					m._next()
				return
			var i := 0 if float(u["sr"]["w"][0]["laid"]) < 1.0 else 1
			var to: Vector2 = _wheel_at(u, i) + _fwd(u) * 0.9 + Vector2(_fwd(u).y, -_fwd(u).x) * (0.75 if i == 0 else -0.75)
			_walk_to(to, u)
			fk["hold_a"] = asking
			if _work == "dig" and float(u["sr"]["w"][i]["dug"]) > 0.6 and i == 0 and m._demo_step == 102:
				_cam(u, 3.8, 1.5, -1.25)
				m._shot("boards_dig")
			elif m._shot_q.is_empty():
				dv.erase("cam")
			if t > 60.0:
				_fail("boards not laid")
		103:
			# booted in 4H: the boards get spat
			fk["gas"] = 1.0
			if not _both(c["sr"]):
				print("[boards] spat after %.1f s, dig %.2f" % [t, c["dig"]])
				dv["ute"] = c
				fk["gas"] = 0.0
				fk["use"] = true
				m._demo_step = 104
				m._demo_mark = m._demo_t
			elif t > 5.0:
				_fail("not spat")
		105:
			# out in 4L, foot flat (low range walks it)
			fk["gas"] = 0.8
			if c.has("sr") and not c["sr"]["out"] and ((c["pos"] as Vector2) - (c["sr"]["from"] as Vector2)).length() > 0.7:
				_cam(c, 4.0, 1.7, -0.8)
				m._shot("boards_drive")
			elif m._shot_q.is_empty():
				dv.erase("cam")
			if c.has("sr") and c["sr"]["out"] and (c["pos"] as Vector2).distance_to(c["sr"]["from"]) > 7.0:
				print("[boards] out after %.1f s, %.1f m on" % [t, (c["pos"] as Vector2).distance_to(c["sr"]["from"])])
				fk["gas"] = 0.0
				c["v"] = Vector2.ZERO
				fk["use"] = true
				m._demo_step = 106
				m._demo_mark = m._demo_t
			elif t > 25.0:
				_fail("didn't drive out")
		106:
			var u: Dictionary = dv["ute"]
			if m.mode == "drive":
				return
			if not u.has("sr"):
				print("[boards] boards back aboard after %.1f s, stowed %s" % [t, has_boards(u)])
				m._get_in(u)
				u["psi"] = 18.0
				m._start_air(u)
				m._demo_step = 107
				m._demo_mark = m._demo_t
				return
			for w in u["sr"]["w"]:
				if w["node"] != null:
					var n := w["node"] as Node3D
					_walk_to(Vector2(n.position.x, n.position.z) + _fwd(u) * 0.9, u)
					break
			fk["hold_a"] = asking
			if _work == "fetch" and _want("boards_fetch"):
				_cam_at(m.me.position, u, 4.0, 1.5, 0.9)
				m._shot("boards_fetch")
			elif m._shot_q.is_empty():
				dv.erase("cam")
			if t > 60.0:
				_fail("boards not fetched")
		107:
			if _pump != null and t > 1.0 and _want("boards_air"):
				var f := _fwd(c)
				dv["cam"] = [_pump.position + Vector3(-f.y * 2.6 + f.x * 1.2, 1.2, f.x * 2.6 + f.y * 1.2), _pump.position + Vector3(0, 0.3, 0)]
				m._shot("boards_air")
			if not c.has("air_job") and t > 1.5:
				print("[boards] pumped to %d psi in %.1f s, away from the gate" % [roundi(float(c["psi"])), t])
				dv.clear()
				m._demo_step = 110
				m._demo_mark = m._demo_t
		111, 112:
			if m._rec.is_empty() and not c.get("winched", false):
				m._demo_follow(bog, 14.0)
				if float(c["stuck"]) > 1.5:
					fk["hold_a"] = true
			elif not m._rec.is_empty():
				fk["hold_a"] = float(m._rec["t"]) < 7.0
				if float(m._rec["t"]) > 2.0 and _want("kit_winch"):
					dv["said"] = "%d on the rope, doubled %s" % [_rig.size(), _double]
					_cam(c, 6.0, 1.8, 0.7, 5.0)
					m._shot("kit_winch")
				elif m._demo_step == 112 and float(m._rec["t"]) > 3.0 and _want("kit_tree"):
					var a: Vector2 = m._rec["p"]
					var f := ((c["pos"] as Vector2) - a).normalized()
					var e := a + f * 5.5 + Vector2(-f.y, f.x) * 5.0
					dv["cam"] = [Vector3(e.x, float(m._rec["y"]) + 0.6, e.y), Vector3(a.x, float(m._rec["y"]), a.y) + Vector3(f.x, 0, f.y) * 0.5]
					m._shot("kit_tree")
			if (c.get("winched", false) and m._rec.is_empty()) or t > 45.0:
				print("[boards] kit winch: winched %s, %s" % [c.get("winched", false), dv.get("said", "-")])
				if m._demo_step == 111 and _to_tree(c):
					m._next()
					return
				print("[boards] demo done")
				m._quit_code = 0

## Puts the ute 14 m off a big tree, facing it and hung up, for the tree end of the winch.
func _to_tree(c: Dictionary) -> bool:
	for it in m.crash.near(Vector2(-126.0, 169.0), 60.0):
		if it["kind"] != "tree" or float(it["r"]) < 0.25:
			continue
		var at: Vector2 = it["p"] + Vector2(0.6, -0.8) * 14.0
		if m.park.surface(at) != "grass" or not m._car_block(c, at, 0.0, 0.0, Vector2.ZERO).is_empty():
			continue
		m._demo_place(at, it["p"], "Ranger")
		m.car["winched"] = false
		m.car["stuck"] = 9.0
		return true
	return false

## A picture that's still to be taken this run.
func _want(shot: String) -> bool:
	return m.game.shot_dir != "" and not m._shots.has(shot)

func _fail(why: String) -> void:
	push_error("[boards] FAILED at step %d: %s" % [m._demo_step, why])
	m._quit_code = 1

## Walks the demo's person to `to`, round the ute's nose rather than through it.
func _walk_to(to: Vector2, u: Dictionary) -> void:
	var at := Vector2(m.me.position.x, m.me.position.z)
	var f := _fwd(u)
	var l := Vector2(f.y, -f.x)
	var a := at - (u["pos"] as Vector2)
	var b := to - (u["pos"] as Vector2)
	var nose: float = float(m.Utes.SPEC[u["name"]]["L"]) * 0.5 + 0.9
	var aim := to
	if b.dot(f) < -nose:
		# (something behind it: down your own side past the tail first)
		if a.dot(f) > -nose:
			aim = (u["pos"] as Vector2) + l * signf(a.dot(l)) * 1.7 - f * (nose + 0.3)
	elif signf(a.dot(l)) != signf(b.dot(l)) and a.dot(f) < nose - 0.2:
		aim = (u["pos"] as Vector2) + l * signf(a.dot(l)) * 1.7 + f * (nose + 0.3)
	elif signf(a.dot(l)) != signf(b.dot(l)) and absf(b.dot(l)) > 0.3:
		aim = (u["pos"] as Vector2) + l * signf(b.dot(l)) * 1.7 + f * (nose + 0.3)
	var d := aim - at
	m._fake["move"] = Vector2.ZERO
	if d.length() > 0.25:
		var v := Vector3(d.x, 0, d.y).normalized().rotated(Vector3.UP, -float(m._cam_yaw))
		m._fake["move"] = Vector2(v.x, v.z) * clampf(d.length(), 0.25, 1.0)

func _cam(u: Dictionary, back: float, up: float, ang: float, ahead := 1.8) -> void:
	var f := _fwd(u)
	var p := (u["pos"] as Vector2) + f * ahead
	_cam_at(Vector3(p.x, m.floor_y(p), p.y), u, back, up, ang)

func _cam_at(p: Vector3, u: Dictionary, back: float, up: float, ang: float) -> void:
	var f := _fwd(u).rotated(ang)
	m._demo_dv["cam"] = [p + Vector3(f.x * back, up, f.y * back), p + Vector3(0, 0.35, 0)]
