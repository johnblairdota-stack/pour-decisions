extends RefCounted

## The stations, moved out of main.gd: each job's station (when it shows and
## who's near it), the site signs, and the extra people round the site.
## `game` is the game (main.gd).

const Main := preload("res://scripts/main.gd")
const SpireSite := preload("res://scripts/spire_site.gd")

var game: Main


func _init(main: Main) -> void:
	game = main


func _station_visible(key: String) -> bool:
	if game.handover != null:
		return false
	if game.phase == "mastclimb" and not key in ["ladder", "ladder_g"]:
		return false   # (the climb day's jobs are mast_climb.gd's)
	match key:
		"tag", "tag2":
			return game.climb.active and game.climb.stage in ["fly", "guide"]
		"boom":
			# (the same spot's the dogman's on a climb day; and its word's off while the boom truck's boom
			# is down for the tip clamp, where it piled up on the clamp's marker and the hose hand's pills)
			return not game.climb.active and not (game.line != null and game.line.boomclamp != null and game.line.boomclamp.down > 0.0)
		"dogman":
			return game.kit == "tower" and game.climb.active
		"rigger":
			return game.kit == "tower"
		"ladder", "ladder_g":
			return game.kit == "tower"
		"rig0", "rig1", "rig2", "rig3":
			return game.phase == "setup" and game.outriggers[int(key.substr(3))] < 1.0
		"poker":
			return game.phase == "pour"
		"screed":
			return false   # (the screeder always has the board)
		"haul":
			return game.kit == "tower" and (game.phase == "pour" or game.climb.active)
		"sling", "pins":
			return game.kit == "tower" and game.climb.active
		"pinsets":
			return false
		"hose":
			return game.phase == "pour" and game.hose_holder == null
		"bin":
			return game.phase == "pour" and game.ops.wants_bin()
		"rack":
			return false   # (one spot on the racking's pump side: "spares")
		"van":
			return game.climb.active and game.climb.smoko.stage == "run"
	return true


func station_near(p) -> String:
	var best := ""
	var best_d := 1.25
	for key in game.stations:
		var st: Dictionary = game.stations[key]
		if st["zone"] != p.zone or not _station_visible(key):
			continue
		var n: Node3D = st["node"]
		var d := Vector3(p.position.x, 0, p.position.z).distance_to(Vector3(n.global_position.x, 0, n.global_position.z))
		if d < best_d:
			best_d = d
			best = key
	return best


func update_signs(delta: float) -> void:
	var jobs := game.job_plan.jobs()
	game._jobs_now = jobs
	game.urgent = {}
	game.go_to = {}
	game._sign_count = jobs.size()
	game._sign_red = false
	for j in jobs:
		game.urgent[j["role"]] = maxi(int(game.urgent.get(j["role"], 0)), int(j["level"]))
		var g: Array = game.go_to.get(j["role"], [])
		if g.is_empty() or int(j["level"]) > int(g[2]):
			var pl := game.job_plan.place_name(j)
			game.go_to[j["role"]] = [pl[0], j["pos"], int(j["level"]), pl[1]]
		if int(j["level"]) >= 1:
			if not game._sign_red:
				game._sign_focus = j["pos"]
			game._sign_red = true
	# (the hand signs over the jobs are off, John 1 Nov: the button cues, the
	# phone tickets and the crew bar say where the work is. The job list
	# still steers the bots, the cover and the tickets)
	game.signs.show_jobs([], delta)


func update_stations() -> void:
	var needed: Array = game.climb.needed()
	if game.phase == "pour":
		if game._boom_operator() == null:
			needed.append("boom")
		if game.line.fail_i >= 0 or game.line.fix_i >= 0 or game.line.blocked:
			needed.append("ladder")
			needed.append("ladder_g")
		var step: String = game.line._step_name()
		if step == "kit" or (game.line.fail_i >= 0 and game.line.job_kind == ""):
			needed.append("spares")
		if step == "pipe" or (game.line.blocked and game.line.block_found and step in ["", "open", "lower"]):
			needed.append("spares")
		if game.line.bay_truck == null and game.line._next_queued() != null or game.line.bay_truck != null and game.line.bay_truck["state"] in ["bay", "check", "docket"]:
			needed.append("bay")
		if game.pour.at_risk > 0.01:
			needed.append("poker")
	if game.phase == "setup":
		for i in 4:
			needed.append("rig%d" % i)
	if game.climb.needs_sling():
		needed.append("sling")
	if game.climb.needs_pins():
		needed.append("pins" if not game.climb.pins_coming() else "haul")
	if game.climb.needs_gear():
		needed.append("pins")
	# The poker pick-up spot follows its drive unit around the deck
	(game.stations["poker"]["node"] as Node3D).position = game.poker.station_local() + Vector3(0, 0, 0)
	(game.stations["screed"]["node"] as Node3D).position = game.screed.station_local()
	# The end hose hangs under the boom tip, wherever it is
	var ha := game.hose.hose_anchor() - game.rig.position
	(game.stations["hose"]["node"] as Node3D).position = Vector3(ha.x, 0, ha.z)
	# The tag lines are picked up where their ends hang, which moves with the load
	if game.climb.active:
		for n in 2:
			var ts: Vector3 = game.climb.tag_spot(n) - game.rig.position
			(game.stations[game.climb.TAG_KEYS[n]]["node"] as Node3D).position = Vector3(ts.x, 0, ts.z)
	if game.ops.wants_bin():
		needed.append("bin")
	if game.ops.stage == "valve":
		needed.append("panel")
	if game.phase == "pour" and game.hose_holder == null:
		needed.append("hose")
	var pulse := 1.0 + 0.18 * sin(game.phase_t * 6.0)
	var hs := game.humans()   # (once, not once per station)
	for key in game.stations:
		var st: Dictionary = game.stations[key]
		var n: Node3D = st["node"]
		n.visible = _station_visible(key)
		var ring: MeshInstance3D = st["ring"]
		var m: StandardMaterial3D = st["mat"]
		var col: Color = st["color"]
		if key.begins_with("ladder") and (game.line.fail_i >= 0 or game.line.burst):
			col = Color("ff4d4d")
		var on: bool = key in needed
		# The station's name only shows when it's wanted or someone's close
		# by: the hand signs say where the work is, so the site stays clean
		var near := false
		for h in hs:
			if h.zone == st["zone"] and Vector2(h.global_position.x - n.global_position.x, h.global_position.z - n.global_position.z).length() < 5.0:
				near = true
		(st["label"] as Node3D).visible = n.visible and (on or near)
		ring.scale = Vector3.ONE * (pulse if on else 1.0)
		# A spot right under the camera (the deck view zooms in on the bin for
		# the start-up, with the poker's spot beside it) fades out rather than
		# filling the screen; and the poker's spot is off till there's
		# concrete to vibrate
		var fade := clampf((game.camera.global_position.distance_to(ring.global_position) - 4.0) / 6.0, 0.0, 1.0)
		if key == "poker" and game.phase == "pour" and game.ops.busy():
			fade = 0.0
		ring.visible = fade > 0.01
		# (only when it changes: each set is a call into the renderer)
		var c := Color(col, (0.9 if on else 0.4) * fade)
		if m.albedo_color != c:
			m.albedo_color = c
		var xm: StandardMaterial3D = st["xmat"]
		var xc := Color(col, (0.35 if on else 0.15) * fade)
		if xm.albedo_color != xc:
			xm.albedo_color = xc
	# The same for the plant's own name tags and readings, now the kit round
	# the screen carries them: there for whoever's standing at it, or when
	# it's the thing that needs someone
	if game.hud.assembly_on:
		game.ops.tank_label.visible = game.ops.tank.visible and (game.ops.stage == "valve" or game.ops.wants_bin() or _human_near(game.ops.tank_label.global_position, 6.0, hs))
		# (not while the equipment tour flies past the pump: a metre from the lens the "0 bar" reading
		# filled a quarter of the screen, round 6 rl_tour)
		game.line.gauge_label.visible = not game.phase in ["changeover", "climb", "mastclimb"] and game._tour.is_empty() and (game.line.spike_on or game.line.spike_warn or game.line.tripped or _human_near(game.line.gauge_label.global_position, 7.0, hs))


func _human_near(at: Vector3, r: float, hs: Array) -> bool:
	for h in hs:
		if Vector2(h.global_position.x - at.x, h.global_position.z - at.z).length() < r:
			return true
	return false


func update_npcs(delta: float) -> void:
	var on := game.phase == "pour"
	# The crew's own concreters stand by between pours; on the pour the poker
	# hand does all the vibrating
	var helpers := 0   # (the poker hand does all of it now, person or bot)
	for i in game.npcs.size():
		var n := game.npcs[i]
		n.visible = (on and i < helpers) or game.phase in ["columns", "deck", "inspect", "screed"]
		if not n.visible:
			game.poker.npc_idle(n)
			continue
		if not on:
			# (standing by at the Ann St edge of the deck; on Spire that edge is further back)
			n.position = Vector3(-4.0 + i * 3.0, game.work_y, SpireSite.front_z(-4.0 + i * 3.0) - 2.5 if game.spire else 3.5)
			game.poker.npc_idle(n)
			continue
		var goal: Vector3 = n.get_meta("goal")
		var local := game._pour_local(n.position)
		local.y = 0.0
		var working: bool = n.get_meta("working", false)
		if not working and (goal.x == INF or local.distance_to(goal) < 0.3 or fmod(game.phase_t + i, 1.0) < delta):
			var g: Vector3 = game.pour.needs_vibrating(local + Vector3(i * 2.0 - 1.0, 0, 0))
			if g.x != INF:
				goal = g
				n.set_meta("goal", goal)
		var target: Vector3 = game.pour.position + goal
		target.y = game.work_y
		if goal.x == INF:
			target = Vector3(-6.0 + i * 2.0, game.work_y, -5.0)
		var d := target - n.position
		d.y = 0.0
		var moving: bool = d.length() > 0.35 and not working
		if moving:
			n.position += d.normalized() * minf(d.length(), 3.0 * delta)
			n.rotation.y = atan2(d.x, d.z)
		n.position.y = game.work_y
		n.get_node("LegL").rotation.x = sin(game.phase_t * 8.0 + i) * (0.5 if moving else 0.0)
		n.get_node("LegR").rotation.x = -sin(game.phase_t * 8.0 + i) * (0.5 if moving else 0.0)
		if game._dbg and fmod(game.phase_t, 3.0) < delta:
			print("[dbg] npc%d pos=%s goal=%s moving=%s working=%s st=%s raw=%d h=%.2f" % [i, str(local), str(goal), moving, working, game.poker._state(n)["state"], game.pour.raw_count(local, 1.2), game.pour.height_at(local)])
		if not moving and goal.x != INF:
			var busy_now: bool = game.poker.npc_work(n, local, delta)
			n.set_meta("working", busy_now)
		else:
			n.set_meta("working", false)
	if game.call_t > 0.0:
		game.call_t -= delta
		game.call_marker.visible = game.call_t > 0.0 and game.phase == "pour"
		if Vector2(game.tip_pos.x - game.call_marker.position.x, game.tip_pos.z - game.call_marker.position.z).length() < 1.2:
			game.call_t = 0.0
			game.call_marker.visible = false
