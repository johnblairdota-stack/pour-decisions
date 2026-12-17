extends RefCounted

## The equipment tour, moved out of main.gd: the camera's route round the
## kit before the first pour, and what it follows. `m` is the game (main.gd).

const Main := preload("res://scripts/main.gd")
const UI := preload("res://scripts/ui.gd")
const LineScript := preload("res://scripts/line.gd")
const Flight := preload("res://scripts/flight.gd")

var m: Main
var _tour_cap: CanvasLayer
static var _tour_seen := false      # this session's had the whole route


func _init(main: Main) -> void:
	m = main


func _tour_route() -> Array:
	var data: Dictionary = Flight.TOURS.get("spire" if m.spire else "riverlight", {})
	var out: Array = []
	for q in data.get("route", []):
		out.append([String(q[0]), Vector3(float(q[1]), float(q[2]), float(q[3]))])
	if not out.is_empty():
		return out
	# (no confirmed route for this tower yet: the places the level itself has)
	var gy := 0.0
	out.append(["truck", LineScript.BAY + Vector3(0, gy + 1.5, 0)])
	out.append(["hopper", LineScript.HOPPER + Vector3(0, gy + 1.0, 0)])
	out.append(["pump", LineScript.PUMP_POS + Vector3(0, gy + 1.0, 0)])
	var top := maxf(m.work_y, 3.0)
	var n := clampi(int(top / 12.0) + 1, 1, 5)
	if LineScript.PIPE_IN.is_finite():
		# (the line turns in through the podium and climbs inside, through the slab openings beside the
		# column. The camera stays outside the building's face and looks in at it: the see-through
		# circle (_update_see_through) opens the face, the slabs and the columns in front of the pipe.
		# Standing the camera in there with it put it inside the podium's walls.)
		var inp: Vector3 = LineScript.PIPE_IN
		out.append(["ground", Vector3(inp.x, 0.6, inp.z + 0.6)])
		var foot: Vector3 = LineScript.riser_at(0.6)
		out.append(["ground", foot, Vector3(foot.x, 0.6, inp.z + 0.6)])
		for i in n:
			var at: Vector3 = LineScript.riser_at(top * float(i + 1) / n)
			out.append(["up", at, Vector3(at.x, at.y, inp.z + 0.6)])
	else:
		out.append(["ground", LineScript.riser_at(0.6)])
		for i in n:
			out.append(["up", LineScript.riser_at(top * float(i + 1) / n)])
	if m.head != null:
		out.append(["column", m.head.global_position])
	# (the hose end isn't out over the deck until the boom's working: where the crew are)
	out.append(["hose", m.cam_focus])
	return out


func tour_begin() -> void:
	var args := OS.get_cmdline_user_args()
	var forced := args.has("--tour") or args.has("--tourfull")
	m._tour = {}
	if m.tutorial or m.kit == "truck" or m.line == null:
		return           # (the water tower's coach walks them round it)
	if not forced and (m.autotest or m.crew.humans().is_empty() or not m._tour_due):
		return
	m._tour_due = false       # (once, after the level's picked: not again before each pour that follows)
	m._tour = {"t": 0.0, "cue": -1, "short": _tour_seen and not args.has("--tourfull")}
	_tour_seen = true
	m.hud.brief.visible = false


func tour_end() -> void:
	m._tour = {}
	m.hud.brief.visible = true
	m.phase_t = 0.0
	if _tour_cap != null:
		_tour_cap.queue_free()
		_tour_cap = null


## The tour's camera: `fin` is where the game's own camera wants to be (it looks at cam_focus).
func tour_camera(delta: float, fin: Vector3) -> void:
	if not m._tour.has("keys"):
		var tr := Flight.tour(_tour_route(), fin - m.cam_focus, fin, m.cam_focus, bool(m._tour["short"]))
		if tr.is_empty():
			tour_end()
			return
		m._tour.merge(tr)
	if m._human_a and float(m._tour["t"]) > 0.4:
		m._tour["skip"] = true
	var total: float = m._tour["total"]
	m._tour["t"] = minf(float(m._tour["t"]) + minf(delta, 0.1) * (6.0 if m._tour.get("skip", false) else 1.0), total)
	var t: float = m._tour["t"]
	var keys: Array = m._tour["keys"]
	var last: Array = keys[keys.size() - 1]
	last[1] = fin
	last[2] = m.cam_focus
	m.camera.position = Flight.at(keys, t, 1)
	m.camera.look_at(Flight.at(keys, t, 2), Vector3.UP)
	m._tour["look"] = Flight.at(keys, t, 2)
	m._tour["look_d"] = m.camera.position.distance_to(Flight.at(keys, t, 2))
	# (what's going by, and whose job it is)
	var cues: Array = m._tour["cues"]
	var ci := -1
	for i in cues.size():
		if t >= float(cues[i][0]):
			ci = i
	if _tour_cap == null:
		_tour_cap = CanvasLayer.new()
		_tour_cap.layer = 6
		m.add_child(_tour_cap)
		var strip := UI.pill(Color(0.05, 0.06, 0.08, 0.85), Vector4(26, 10, 30, 10))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		row.add_child(UI.head("", 30, UI.GOLD))
		row.add_child(UI.head("", 34, Color("f4f2ec")))
		strip.add_child(row)
		_tour_cap.add_child(strip)
		UI.place(strip, Vector2(0, 1), Vector2(48, -64))
	if ci != int(m._tour["cue"]) and ci >= 0:
		m._tour["cue"] = ci
		var stop: Array = Flight.TOUR_STOPS[String(cues[ci][1])]
		var role := String(stop[3])
		var who := ""
		if role != "":
			who = UI.job_full(role).to_upper()
			var p = m.crew.crew.get(role)
			if p != null and not p.bot:
				who = "P%d · %s" % [p.index, who]
		var row := (_tour_cap.get_child(0) as Control).get_child(0)
		(row.get_child(0) as Label).text = who
		(row.get_child(0) as Label).add_theme_color_override("font_color", UI.ROLE.get(role, UI.GOLD))
		(row.get_child(0) as Label).visible = who != ""
		(row.get_child(1) as Label).text = String(stop[4])
		if m.autotest:
			print("[autotest]   tour %.1fs: %s" % [t, String(cues[ci][1])])
	(_tour_cap.get_child(0) as CanvasItem).modulate.a = smoothstep(0.0, 0.4, t) * (1.0 - smoothstep(total - Flight.TOUR_LAND_T, total - 0.5, t))
	if t >= total:
		tour_end()
