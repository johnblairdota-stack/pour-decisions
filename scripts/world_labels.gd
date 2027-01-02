extends RefCounted

## The words over the world, moved out of main.gd: pop-up words over the
## work, the size of every world label for the TV, and moving labels apart
## so none hides another. `m` is the game (main.gd).

const Main := preload("res://scripts/main.gd")
const Settings := preload("res://scripts/settings.gd")
const F := preload("res://scripts/factory.gd")

var m: Main
## Floating words in other scripts that join the declutter (join()).
const GROUP := "tv_words"

var _pops: Array[Label3D] = []


func _init(main: Main) -> void:
	m = main


## Name tags and station labels grow with the camera's distance, so they stay
## readable on a TV across the room when the camera pulls back for a big crew,
## times the "Names & labels" setting. Street labels go by the street band's
## camera while the screen is split.
func scale_world_labels() -> void:
	var wt := float(Settings.value("world_text"))
	for p in m.players:
		if p.tag:
			p.tag.scale = Vector3.ONE * _label_k(p.tag.global_position) * wt
	for key in m.stations:
		var l: Label3D = m.stations[key]["label"]
		if l and l.is_inside_tree():
			l.scale = Vector3.ONE * _label_k(l.global_position) * wt
	if m.ops and m.ops.tank_label:
		m.ops.tank_label.scale = Vector3.ONE * _label_k(m.ops.tank_label.global_position) * wt
	# The pressure reading over the pump's gauge: by the street band's camera
	# while the screen is split, a touch bigger than a station name
	if m.line and m.line.gauge_label:
		var gc: Camera3D = m.band_cam if m._split > 0.5 and m.band_cam else m.camera
		m.line.gauge_label.scale = Vector3.ONE * clampf(gc.global_position.distance_to(m.line.gauge_label.global_position) / 20.0, 1.0, 2.8) * wt
	# A truck's age and docket shrink when the camera comes in close, so they keep about the size
	# they had from the old, further-back view (clip review round 4: from 14 m a "48 MIN" was the
	# biggest thing on the screen, bigger than the job card)
	if m.line:
		for t in m.line.trucks:
			var tn := t["node"] as Node3D
			if tn == null or not tn.is_inside_tree():
				continue
			for nm in ["Age", "Docket"]:
				var tl := tn.get_node_or_null(nm) as Label3D
				if tl != null:
					tl.scale = Vector3.ONE * clampf(m.view_cam(tl.global_position).global_position.distance_to(tl.global_position) / CLOSE_D, 0.45, 1.0) * wt


const CLOSE_D := 27.0   # m: how far off the camera sat when the trucks' age labels were sized

func _label_k(at: Vector3) -> float:
	var cam: Camera3D = m.camera
	if m._split > 0.5 and at.y < 2.5 and m.band_cam:
		cam = m.band_cam
	return clampf(cam.global_position.distance_to(at) / 24.0, 1.0, 2.2)


## A word that pops up where something just got done, rises and fades.
## `big` above 1 makes a pop larger and stay up longer: for the moments that matter (a spike killed)
func pop(text: String, at: Vector3, col := Color("7cd992"), big := 1.0) -> void:
	var l: Label3D = null
	for c in _pops:
		if not c.visible:
			l = c
			break
	if l == null:
		l = F.label3d("", 48, Color.WHITE)
		l.layers = 2
		m.add_child(l)
		_pops.append(l)
	l.text = text
	l.modulate = col
	l.position = at + Vector3(0, 0.6, 0)
	# (not on top of a pop that's still up: the same words again just restart it, others stack above
	# it. Round 6, 10 Dec: five pops piled over the pump truck couldn't be read)
	# (judged on screen, not in the world: pops a few metres apart still piled up from the camera.
	# Round 6 check)
	var cam := m.view_cam(l.position)
	var vs: Vector2 = m.get_viewport().get_visible_rect().size
	var px := vs.y / 720.0
	for _pass in 5:
		var moved := false
		for c in _pops:
			if c == l or not c.visible:
				continue
			var cl := c as Label3D
			var close: bool = cl.position.distance_to(l.position) < 1.2
			if not close and not cam.is_position_behind(cl.position) and not cam.is_position_behind(l.position):
				var d := cam.unproject_position(cl.position) - cam.unproject_position(l.position)
				close = absf(d.x) < 170.0 * px and absf(d.y) < 34.0 * px
			if not close:
				continue
			if cl.text == text:
				l.visible = false
				c.set_meta("t", 0.0)
				return
			# (stack it above: a step that's about a line of text at this distance)
			var step := 0.9 * clampf(cam.global_position.distance_to(cl.position) / 15.0, 0.5, 3.0)
			if l.position.y >= cl.position.y + step - 0.01:
				continue    # (already stacked above this one)
			l.position.y = cl.position.y + step
			moved = true
		if not moved:
			break
	l.visible = true
	l.scale = Vector3.ONE * 0.3
	l.set_meta("t", 0.0)
	l.set_meta("big", big)


func update_pops(delta: float) -> void:
	for l in _pops:
		if not l.visible:
			continue
		var t: float = l.get_meta("t") + delta
		l.set_meta("t", t)
		var big: float = l.get_meta("big", 1.0)
		var life := 1.6 + (big - 1.0)
		l.position.y += delta * 0.9
		var cam := m.view_cam(l.global_position)
		var k := clampf(cam.global_position.distance_to(l.global_position) / 15.0 * (Main.BAND_CUE_K if cam == m.band_cam else 1.0), 0.5, 3.0)
		l.scale = Vector3.ONE * k * big * (0.3 + 0.9 * minf(1.0, t * 6.0) - 0.2 * minf(1.0, t * 3.0))
		l.modulate.a = clampf(life - t, 0.0, 1.0)
		# (the outline fades with the words: it stayed solid, so a fading pop read as dark words
		# on the ground, "Rejected", "Pump stopped". Critics 28 Dec)
		l.outline_modulate.a = l.modulate.a
		if t > life:
			l.visible = false


## Screen-space tidy-up of the floating labels, so nothing prints over
## anything else: the hand signs win, people's name tags step up out of each
## other's way, and station and truck labels give way (they come back when
## there's room).
func declutter_labels() -> void:
	if m.camera == null or not m.is_inside_tree():
		return
	var items: Array = []   # [Label3D, priority, "fixed"/"nudge"/"hide"]
	if m.signs:
		for k in m.signs._signs:
			var e: Dictionary = m.signs._signs[k]
			if (e["root"] as Node3D).visible:
				items.append([e["cap"], 100, "fixed"])
	for p in m.players:
		if p.tag and p.tag.visible:
			p.tag.offset = Vector2.ZERO
			items.append([p.tag, 80 if not p.bot else 70, "nudge"])
		if p.prompt:
			p.prompt.visible = true   # (back again whenever there's room)
			if p.prompt.text != "":
				items.append([p.prompt, 60, "hide"])
	for key in m.stations:
		var l: Label3D = m.stations[key]["label"]
		if l.visible and l.is_inside_tree() and (m.stations[key]["node"] as Node3D).visible:
			items.append([l, 50, "hide"])
	if m.line:
		for t in m.line.trucks:
			var dl: Label3D = (t["node"] as Node3D).get_node_or_null("Docket")
			if dl:
				dl.visible = true
				if dl.text != "":
					items.append([dl, 40, "hide"])
	# The quick "Good load" pop-ups say what just happened: they win over
	# the docket and the station names
	for pl in _pops:
		if pl.visible:
			pl.offset.y = 0.0
			items.append([pl, 85, "nudge"])
	# Other floating words join by a group (join() below), so their owners need no hook here.
	# One that loses is taken off the views by its layers, not `visible`, so its owner can keep
	# setting `visible` as it likes.
	for n in m.get_tree().get_nodes_in_group(GROUP):
		var gl := n as Label3D
		if gl == null or not gl.is_inside_tree():
			continue
		if not gl.has_meta("dc_layers"):
			gl.set_meta("dc_layers", gl.layers)
		gl.layers = int(gl.get_meta("dc_layers"))
		if not gl.is_visible_in_tree() or gl.text == "":
			continue
		var mode := String(gl.get_meta("dc_mode", "hide"))
		if mode == "nudge":
			gl.offset.y = 0.0
		elif mode == "left":
			gl.offset = Vector2.ZERO
		items.append([gl, int(gl.get_meta("dc_pri", 45)), mode])
	items.sort_custom(func(a, b): return a[1] > b[1])
	var placed: Array = []
	# (the HUD's cards and panels count as taken: a station name, a docket or a truck's age that would
	# print through one gives way. People's prompts and tags and the pops step round them instead)
	var hud_rects: Array = m.hud.keep_out_rects() if m.hud != null and m.hud.has_method("keep_out_rects") else []
	# (and a label that would be cut by the screen's edge, "48 MIN" shown as "IN", waits till it's all in)
	var screen := m.get_viewport().get_visible_rect().grow(-4.0)
	# (and short of the kit up the right side: it's drawn in lines, so no box of it is in keep_out_rects,
	# and a truck's docket ran on under it, "Riverligh". Clip review round 8, rl_startup)
	if m.hud != null and m.hud.assembly_on and m.hud.assembly != null and m.hud.assembly.is_visible_in_tree():
		screen.end.x = minf(screen.end.x, m.hud.assembly.rail_x())
	for it in items:
		var l: Label3D = it[0]
		var shown := true
		# (behind whichever camera shows it: _label_rect checks the right one)
		var r := _label_rect(l)
		if r.size.x <= 0.0:
			continue
		if it[2] == "fixed":
			# (a hand sign is its caption plus the hand and icon above it)
			r = Rect2(r.position.x, r.position.y - r.size.y * 2.8, r.size.x, r.size.y * 3.8)
		# (a person's name tag that runs under a HUD card on its right slides left, clear of it: the climb
		# day's job card cut "P1 · Nev" to "P1 · Ne". Clip review round 8, sp_climb_pipe)
		if it[1] >= 70 and it[2] == "nudge" and l.offset.x == 0.0:
			for h in hud_rects:
				var hr: Rect2 = h
				if r.intersects(hr) and r.position.x < hr.position.x:
					var over := r.end.x - (hr.position.x - 8.0)
					var th := l.font_size * 1.25 * float(l.text.count("\n") + 1)   # (the tag's height, in its own px)
					l.offset.x = -over * th / maxf(1.0, r.size.y)
					r.position.x -= over
					break
		# (with a margin: the width is an estimate, and a word's end showed past a card's edge. PC round 8)
		var under_hud: bool = it[2] == "hide" and int(it[1]) < 60 and (_hits(r.grow_individual(r.size.x * 0.1, 6.0, r.size.x * 0.1, 6.0), hud_rects) or not screen.encloses(r))
		# ("left": a turn word over a person, WAITING ON TASH. It slides left, clear of the day's step
		# tracker, instead of running under it: hud.words_edge)
		if it[2] == "left" and m.hud != null:
			var edge: float = m.hud.words_edge(r.position.y, r.end.y)
			if r.end.x > edge:
				var over := r.end.x - edge
				var lh := l.font_size * 1.25 * float(l.text.count("\n") + 1)   # (the label's height, in its own px)
				l.offset.x = -over * lh / maxf(1.0, r.size.y)
				r.position.x -= over
		if under_hud or _hits(r, placed):
			if it[2] == "hide":
				shown = false
				if l.is_in_group(GROUP):
					l.layers = 0
				else:
					l.visible = false
			elif it[2] == "nudge" or it[2] == "left":
				# Step a name tag up a line or two (or down, if up would put it
				# behind the HUD along the top), whichever's clear first
				var r0 := r
				var done := false
				for dir in [1.0, -1.0]:
					for k in range(1, 3):
						var rr := Rect2(r0.position - Vector2(0, r0.size.y * 1.05 * k * dir), r0.size)
						if rr.position.y < 110.0 or _hits(rr, placed):
							continue
						l.offset.y = l.font_size * 1.05 * k * dir
						r = rr
						done = true
						break
					if done:
						break
		if shown:
			placed.append(r)


## Put a floating word in with the rest, so it never lands on another: the higher `pri` wins
## (the hand signs 100, a person's name 80, a pop 85, a station name 50, a docket 40);
## "hide" drops it while it's covered, "nudge" steps it up or down a line.
static func join(l: Label3D, pri: int, mode := "hide") -> void:
	l.set_meta("dc_pri", pri)
	l.set_meta("dc_mode", mode)
	l.add_to_group(GROUP)


func _hits(r: Rect2, placed: Array) -> bool:
	for q in placed:
		if r.intersects(q):
			return true
	return false


## Roughly where a floating label lands on screen (in the street band, when
## it's open and the label's down on the street).
func _label_rect(l: Label3D) -> Rect2:
	var at := l.global_position
	var cam: Camera3D = m.camera
	var dy := 0.0
	var ky := 1.0
	var kx := 1.0
	# (which view it's in goes by what it hangs over, not the label's own height: a truck's docket
	# floats 4 m up, over the deck on the low floors, so two dockets piled up in the street band)
	var par := l.get_parent()
	# (a label can say it goes by its own height: the crane days' step words hang off the day's node,
	# which sits at the ground origin, so in split screen they were measured in the street band's view
	# and hid by the wrong rectangle. PC round 9, open_flyin_spire)
	var base: Vector3 = (par as Node3D).global_position if par is Node3D and par != m and not l.has_meta("dc_own_pos") else at
	if m._split > 0.5 and m.band_cam and street_label(base):
		cam = m.band_cam
		var vs: Vector2 = m.get_viewport().get_visible_rect().size
		var bv := Vector2(m.band_view.size)
		dy = vs.y - m._band_h
		kx = vs.x / maxf(1.0, bv.x)
		ky = m._band_h / maxf(1.0, bv.y)
	if cam.is_position_behind(at):
		return Rect2()
	var c := cam.unproject_position(at)
	var hw := l.font_size * l.pixel_size * l.global_transform.basis.get_scale().y
	var up := cam.global_transform.basis.y * hw
	var h := absf(cam.unproject_position(at + up).y - c.y) * ky
	c = Vector2(c.x * kx, c.y * ky + dy)
	if h < 1.0:
		return Rect2()
	# (a docket's two lines: as wide as the longer, as tall as both)
	var lines := l.text.split("\n")
	var longest := 1
	for ln in lines:
		longest = maxi(longest, ln.length())
	var w := h * 0.56 * float(longest)
	h *= lines.size()
	c.y -= l.offset.y / maxf(l.font_size, 1.0) * h / lines.size()
	return Rect2(c.x - w * 0.5, c.y - h * 0.5, w, h)


## A label down on the street (the truck bay, the pump), which the street
## band shows when the screen's split, rather than the deck view. (On the low
## floors the deck's barely above the street: it's how far out from the slab
## it is that tells them apart.)
func street_label(at: Vector3) -> bool:
	if at.y < m.work_y * 0.5 + 1.0:
		return true
	return at.y < m.work_y - 1.0 and Vector2(at.x - m.SC.x, at.z - m.SC.z).length() > 17.0
