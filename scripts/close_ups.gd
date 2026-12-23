extends RefCounted

## The close-ups, moved out of main.gd: the band of close-up views along the
## screen, the inset cameras on each job, and the pump's gauge popping up
## beside the work. `game` is the game (main.gd).

const Main := preload("res://scripts/main.gd")
const UI := preload("res://scripts/ui.gd")
const CueBadge := preload("res://scripts/cue_badge.gd")
const SlumpGuide := preload("res://scripts/slump_guide.gd")
const BAND_FRAC := 0.38       # share of the screen height the band takes
## Two picture-in-picture cameras, bottom right, each framed in the colour of
## the job it's watching, with a small name chip.
const INSET := Vector2(352, 198)
## The gauge close-up: a small camera on the pump's pressure gauge that pops
## up half a second before a spike, over the pump wherever it is on screen
## (kept inside its own half of a split screen and clear of the other pop-ups),
## with the A to kill it.
const GAUGE_POP := Vector2(250, 180)

var game: Main
var _band_d := 20.0
var band_edge: ColorRect
var band_chip: PanelContainer
var band_chip_label: Label
var band_focus := Vector3(20, 0, 6)
var _mid_marks: Array = []
var gauge_pop: SubViewportContainer
var _gauge_cam: Camera3D
var _gauge_badge
var _gauge_label: Label
var _gauge_frame: StyleBoxFlat


func _init(main: Main) -> void:
	game = main


## Which height a person is working at: "deck", "street" or "mid" (partway
## up the ladder, or riding the hoist).
func height_group(p) -> String:
	match p.zone:
		"deck":
			return "deck"
		"ground":
			return "street"
		"ladder", "hoist":
			if p.position.y > game.work_y - 2.5:
				return "deck"
			if p.position.y < 2.0:
				return "street"
	return "mid"


func build_band() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1
	game.add_child(layer)
	game.band_box = SubViewportContainer.new()
	# (not stretched: the view keeps its full size and the box slides up
	# over it. Stretched, the view was made again at a new size every frame
	# the band was opening or closing, which is dear)
	game.band_box.stretch = false
	game.band_box.clip_contents = true
	game.band_box.anchor_left = 0.0
	game.band_box.anchor_right = 1.0
	game.band_box.anchor_top = 1.0
	game.band_box.anchor_bottom = 1.0
	game.band_box.offset_top = 0
	game.band_box.offset_bottom = 0
	game.band_box.visible = false
	layer.add_child(game.band_box)
	game.band_view = SubViewport.new()
	game.band_view.add_to_group("views")      # (far_off.gd)
	game.band_view.world_3d = game.get_viewport().world_3d
	# (off till its frame's shown: the container turns it on and off with its
	# own visibility from then on, but not for a view added while it's hidden,
	# which would otherwise draw the whole scene every frame unseen)
	game.band_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	game.band_box.add_child(game.band_view)
	game.band_cam = Camera3D.new()
	game.band_cam.fov = 34.0
	game.band_cam.far = 400.0
	game.band_cam.cull_mask = 0xFFFFF & ~Main.CLOSE_ONLY
	game.band_view.add_child(game.band_cam)
	band_edge = ColorRect.new()
	band_edge.anchor_right = 1.0
	band_edge.offset_bottom = 4
	band_edge.color = UI.ROLE["pump"]
	game.band_box.add_child(band_edge)
	band_chip = PanelContainer.new()
	var csb := StyleBoxFlat.new()
	csb.bg_color = UI.ROLE["pump"]
	csb.corner_radius_top_left = 10
	csb.corner_radius_bottom_right = 12
	csb.content_margin_left = 10
	csb.content_margin_right = 12
	csb.content_margin_top = 4
	csb.content_margin_bottom = 4
	band_chip.add_theme_stylebox_override("panel", csb)
	band_chip.position = Vector2(0, 4)
	game.band_box.add_child(band_chip)
	band_chip_label = Label.new()
	band_chip_label.add_theme_font_size_override("font_size", 14)
	band_chip_label.add_theme_color_override("font_color", UI.INK)
	band_chip.add_child(band_chip_label)
	# Markers for anyone partway up the ladder, sitting on the line between
	for i in 4:
		var m := PanelContainer.new()
		var msb := StyleBoxFlat.new()
		msb.bg_color = Color.WHITE
		msb.set_corner_radius_all(10)
		msb.content_margin_left = 10
		msb.content_margin_right = 10
		msb.content_margin_top = 3
		msb.content_margin_bottom = 4
		m.add_theme_stylebox_override("panel", msb)
		var ml := Label.new()
		ml.add_theme_font_size_override("font_size", 15)
		ml.add_theme_color_override("font_color", UI.INK)
		m.add_child(ml)
		m.visible = false
		layer.add_child(m)
		_mid_marks.append({"panel": m, "label": ml, "style": msb})


func update_band(delta: float, down: Array, mid: Array, split_e: float) -> void:
	if game.band_box == null:
		return
	var vs: Vector2 = game.get_viewport().get_visible_rect().size
	var h: float = vs.y * BAND_FRAC * split_e
	game.band_box.visible = h > 2.0
	game.band_box.offset_top = -h
	game._band_h = h
	# (the bottom of the HUD sits above the band, not under it)
	game.hud.set_bottom_inset(h if game.band_box.visible else 0.0)
	if game.band_box.visible:
		var bw := int(vs.x)
		var bh := int(maxf(8.0, vs.y * BAND_FRAC))
		if game.band_view.size != Vector2i(bw, bh):
			game.band_view.size = Vector2i(bw, bh)
		# Frame whoever's down there, with the pump and the truck bay in view
		var target := Vector3(20.5, 0.0, 7.0)
		var spread := 0.0
		if not down.is_empty():
			# (on a climb day, where each one's job wants them too: the pin
			# bags, the haul rope, the coffee van)
			var band_pts: Array = []
			for p in down:
				band_pts.append(p.position)
				if game.climb.active:
					var dest := game.job_plan.job_dest(p, 40.0)
					if dest.x != INF:
						band_pts.append(dest)
			var avg := Vector3.ZERO
			for q in band_pts:
				avg += q
			avg /= band_pts.size()
			for q in band_pts:
				spread = maxf(spread, (q - avg).length())
			target = target.lerp(Vector3(avg.x, 0.0, avg.z), 0.9)
		var d := minf(12.0 + spread * 0.8, 18.0 if not game.climb.active else 26.0)
		# Hands-on work down there (a slump test): the band moves in on it
		for p in down:
			var wf: Vector3 = game.work_focus(p)
			if wf.x != INF and down.size() == 1:
				target = Vector3(wf.x, 0.0, wf.z)
				d = 11.0
		band_focus = band_focus.lerp(target + Vector3(0, 1.4, 0), minf(1.0, delta * 2.5))
		_band_d = lerpf(_band_d, d, minf(1.0, delta * 2.5))
		d = _band_d
		var pitch := 0.48
		var off := Vector3(sin(game.cam_yaw) * cos(pitch), sin(pitch), cos(game.cam_yaw) * cos(pitch)) * d
		game.band_cam.position = band_focus + off
		game.band_cam.look_at(band_focus, Vector3.UP)
		var col: Color = UI.ROLE.get(down[0].role, UI.ROLE["pump"]) if not down.is_empty() else UI.ROLE["pump"]
		band_edge.color = col
		var chip_sb := band_chip.get_theme_stylebox("panel") as StyleBoxFlat
		if chip_sb.bg_color != col:
			chip_sb.bg_color = col
		var names := []
		for p in down:
			names.append(game.assembly.who(p))
		band_chip_label.text = "STREET  ·  " + ", ".join(names) if not names.is_empty() else "STREET"
	# Ladder markers on the dividing line (or the bottom edge when not split)
	var line_y: float = vs.y - h if game.band_box.visible else vs.y - 30.0
	for i in _mid_marks.size():
		var mk: Dictionary = _mid_marks[i]
		var panel: PanelContainer = mk["panel"]
		panel.visible = i < mid.size() and split_e > 0.5
		if not panel.visible:
			continue
		var p = mid[i]
		var sx: float = game.camera.unproject_position(p.global_position).x
		sx = clampf(sx, 80.0, vs.x - 260.0)
		var below: bool = p.global_position.y < game.work_y * 0.5
		(mk["label"] as Label).text = "%s %s  %d m" % ["▼" if below else "▲", game.assembly.who(p), int(round(p.global_position.y))]
		var mk_col: Color = UI.ROLE.get(p.role, Color.WHITE)
		if (mk["style"] as StyleBoxFlat).bg_color != mk_col:
			(mk["style"] as StyleBoxFlat).bg_color = mk_col
		panel.position = Vector2(sx - panel.size.x * 0.5, line_y - panel.size.y * 0.5)


func build_insets() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	game.add_child(layer)
	game._inset_layer = layer
	for i in 2:
		var box := SubViewportContainer.new()
		box.stretch = true
		box.custom_minimum_size = Vector2(64, 40)   # (sized each frame to the screen)
		box.size = INSET
		box.anchor_left = 1.0
		box.anchor_right = 1.0
		box.anchor_top = 1.0
		box.anchor_bottom = 1.0
		box.offset_left = -16 - INSET.x - i * (INSET.x + 14)
		box.offset_right = -16 - i * (INSET.x + 14)
		box.offset_top = -16 - INSET.y
		box.offset_bottom = -16
		box.visible = false
		layer.add_child(box)
		var view := SubViewport.new()
		view.add_to_group("views")
		view.size = Vector2i(int(INSET.x), int(INSET.y))
		view.world_3d = game.get_viewport().world_3d
		# (off till its frame's shown, as the street band's)
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		box.add_child(view)
		var cam := Camera3D.new()
		cam.fov = 55.0
		cam.far = 400.0
		view.add_child(cam)
		cam.cull_mask = 0xFFFFF
		# The frame, in the job's colour
		var frame := Panel.new()
		var fsb := StyleBoxFlat.new()
		fsb.draw_center = false
		fsb.set_border_width_all(4)
		fsb.border_color = Color.WHITE
		fsb.set_corner_radius_all(10)
		fsb.anti_aliasing = true
		frame.add_theme_stylebox_override("panel", fsb)
		frame.set_anchors_preset(Control.PRESET_FULL_RECT)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(frame)
		# Name chip, top left, on a tab of the same colour
		var chip := PanelContainer.new()
		var csb := StyleBoxFlat.new()
		csb.bg_color = Color.WHITE
		csb.corner_radius_top_left = 10
		csb.corner_radius_bottom_right = 12
		csb.content_margin_left = 10
		csb.content_margin_right = 12
		csb.content_margin_top = 3
		csb.content_margin_bottom = 4
		chip.add_theme_stylebox_override("panel", csb)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.position = Vector2(0, 0)
		box.add_child(chip)
		var chip_row := HBoxContainer.new()
		chip_row.add_theme_constant_override("separation", 5)
		chip.add_child(chip_row)
		var chip_icon := TextureRect.new()
		chip_icon.custom_minimum_size = Vector2(18, 18)
		chip_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		chip_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		chip_icon.modulate = Color("0f1b2d")
		chip_row.add_child(chip_icon)
		var lab := Label.new()
		lab.add_theme_font_override("font", UI.font("head"))
		lab.add_theme_font_size_override("font_size", 16)
		lab.add_theme_color_override("font_color", Color("111111"))
		chip_row.add_child(lab)
		var badge := CueBadge.new()
		badge.position = Vector2(6, INSET.y - 76)
		badge.visible = false
		box.add_child(badge)
		# The slump test's step guide, just above its close-up
		var guide := SlumpGuide.new()
		guide.visible = false
		layer.add_child(guide)
		game.insets.append({"box": box, "view": view, "cam": cam, "label": lab, "badge": badge, "frame": fsb, "chip": csb, "icon": chip_icon, "chip_node": chip, "guide": guide})
	_build_gauge_pop(layer)


func _build_gauge_pop(layer: CanvasLayer) -> void:
	gauge_pop = SubViewportContainer.new()
	gauge_pop.stretch = true
	gauge_pop.size = GAUGE_POP
	gauge_pop.visible = false
	gauge_pop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(gauge_pop)
	var view := SubViewport.new()
	view.add_to_group("views")
	view.size = Vector2i(int(GAUGE_POP.x), int(GAUGE_POP.y))
	view.world_3d = game.get_viewport().world_3d
	# (off till its frame's shown, as the street band's)
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	gauge_pop.add_child(view)
	_gauge_cam = Camera3D.new()
	_gauge_cam.fov = 34.0
	_gauge_cam.far = 60.0
	_gauge_cam.cull_mask = 1
	view.add_child(_gauge_cam)
	var frame := Panel.new()
	_gauge_frame = StyleBoxFlat.new()
	_gauge_frame.draw_center = false
	_gauge_frame.set_border_width_all(4)
	_gauge_frame.border_color = UI.ALARM
	_gauge_frame.set_corner_radius_all(10)
	_gauge_frame.anti_aliasing = true
	frame.add_theme_stylebox_override("panel", _gauge_frame)
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gauge_pop.add_child(frame)
	var chip := PanelContainer.new()
	var csb := StyleBoxFlat.new()
	csb.bg_color = UI.ROLE["pump"]
	csb.corner_radius_bottom_right = 8
	csb.content_margin_left = 8
	csb.content_margin_right = 10
	csb.content_margin_top = 2
	csb.content_margin_bottom = 3
	chip.add_theme_stylebox_override("panel", csb)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gauge_pop.add_child(chip)
	_gauge_label = Label.new()
	_gauge_label.add_theme_font_override("font", UI.font("head"))
	_gauge_label.add_theme_font_size_override("font_size", 17)
	_gauge_label.add_theme_color_override("font_color", Color("111111"))
	chip.add_child(_gauge_label)
	_gauge_badge = CueBadge.new()
	_gauge_badge.position = Vector2(6, GAUGE_POP.y - 76)
	gauge_pop.add_child(_gauge_badge)


## Where a spot in the world is on the screen, and the view it's in: the
## street band when the screen's split and it's down on the street, else the
## deck view. {pt, region, seen}: seen is false when it's off the screen (pt
## is then pulled inside the region).
func pop_spot(world: Vector3, street: bool) -> Dictionary:
	var vs: Vector2 = game.get_viewport().get_visible_rect().size
	var split_on: bool = game.band_box != null and game.band_box.visible and game._band_h > 120.0
	var use_band := split_on and street
	var band_h := game._band_h if game.band_box != null and game.band_box.visible else 0.0
	var region := _pop_region(vs, band_h)
	if use_band:
		region = Rect2(16, vs.y - game._band_h + 10, vs.x - 32, game._band_h - 20)
	var cam: Camera3D = game.band_cam if use_band else game.camera
	var pt := Vector2(region.get_center().x, region.end.y)
	var seen := false
	if cam != null and not cam.is_position_behind(world):
		pt = cam.unproject_position(world)
		if use_band:
			var bv := Vector2(game.band_view.size)
			pt = Vector2(pt.x * vs.x / maxf(1.0, bv.x), vs.y - game._band_h + pt.y * game._band_h / maxf(1.0, bv.y))
		seen = region.has_point(pt)
	pt = pt.clamp(region.position, region.end)
	return {"pt": pt, "region": region, "seen": seen}


## Where on the screen the close-ups can go: clear of the task bar, or of
## the kit drawn round the screen (the boom along the top, the tower down
## the right, the trucks and pump along the bottom).
func _pop_region(vs: Vector2, band_h: float) -> Rect2:
	if game.hud != null and game.hud.assembly_on:
		var s := vs.y / 900.0
		return Rect2(16, 128.0 * s, vs.x - 16 - 150.0 * s, vs.y - 128.0 * s - maxf(150.0 * s, band_h))
	return Rect2(16, 96, vs.x - 32, vs.y - 112 - band_h)


## A box of `sz` near `pt` (above it, beside it, then below), inside `region`,
## picked to cover as little as it can of the spot itself and of `taken`.
func place_pop(pt: Vector2, sz: Vector2, region: Rect2, taken: Array) -> Rect2:
	var gap := 28.0
	var tries := [Vector2(pt.x - sz.x * 0.5, pt.y - gap - sz.y), Vector2(pt.x + gap, pt.y - sz.y * 0.5),
			Vector2(pt.x - gap - sz.x, pt.y - sz.y * 0.5), Vector2(pt.x - sz.x * 0.5, pt.y + gap)]
	var at_pt := Rect2(pt - Vector2(30, 30), Vector2(60, 60))
	var best := Rect2(tries[0], sz)
	var best_cost := INF
	for i in tries.size():
		var c: Vector2 = tries[i]
		c.x = clampf(c.x, region.position.x, maxf(region.position.x, region.end.x - sz.x))
		c.y = clampf(c.y, region.position.y, maxf(region.position.y, region.end.y - sz.y))
		var r := Rect2(c, sz)
		var cost := float(i) * 50.0 + r.intersection(at_pt).get_area() * 4.0
		for o in taken:
			cost += r.intersection((o as Rect2).grow(10.0)).get_area()
		if cost < best_cost:
			best_cost = cost
			best = r
	return best


## A person (not a bot) is on the pump.
func _pump_played() -> bool:
	return game.crew != null and game.crew.crew.has("pump") and not game.crew.crew["pump"].bot


func update_gauge_pop() -> void:
	if gauge_pop == null:
		return
	# (only for a person on the pump: with a bot there, it's its job, not theirs)
	gauge_pop.visible = game.phase == "pour" and game.line != null and game.line.gauge_popup() and not game.skyline and _pump_played()
	if not gauge_pop.visible:
		return
	var vs: Vector2 = game.get_viewport().get_visible_rect().size
	var target: Vector3 = game.line.gauge_target()
	_gauge_cam.position = game.line.gauge_eye()
	_gauge_cam.look_at(target, Vector3.UP)
	# Which view the pump's in: the street band when split, else the main one
	var split_on: bool = game.band_box != null and game.band_box.visible and game._band_h > GAUGE_POP.y * 0.6
	var region := _pop_region(vs, game._band_h) if not split_on else Rect2(16, vs.y - game._band_h + 10, vs.x - 32, game._band_h - 20)
	var cam: Camera3D = game.band_cam if split_on else game.camera
	var pt := Vector2(region.position.x + region.size.x * 0.5, region.end.y)
	if not cam.is_position_behind(target):
		pt = cam.unproject_position(target)
		if split_on:
			pt = Vector2(pt.x, vs.y - game._band_h + pt.y * game._band_h / maxf(1.0, float(game.band_view.size.y)))
	# (a short band: the close-up shrinks to fit inside it)
	var k := minf(1.0, region.size.y / GAUGE_POP.y)
	var sz := GAUGE_POP * k
	gauge_pop.size = sz
	gauge_pop.scale = Vector2.ONE
	# Over the pump: just above it if there's room, else just below
	var r := Rect2(Vector2(pt.x - sz.x * 0.5, pt.y - 40.0 - sz.y), sz)
	if r.position.y < region.position.y:
		r.position.y = pt.y + 40.0
	r.position.x = clampf(r.position.x, region.position.x, region.end.x - sz.x)
	r.position.y = clampf(r.position.y, region.position.y, region.end.y - sz.y)
	# Clear of the other pop-ups: slide sideways off any it would cover
	for inset in game.insets:
		var b: SubViewportContainer = inset["box"]
		if not b.visible:
			continue
		var other := b.get_global_rect().grow(10.0)
		var gd: Control = inset["guide"]
		if gd.visible:
			other = other.merge(gd.get_global_rect().grow(10.0))
		if r.intersects(other):
			var left_x := other.position.x - sz.x
			var right_x := other.end.x
			if left_x >= region.position.x and (absf(left_x - r.position.x) <= absf(right_x - r.position.x) or right_x + sz.x > region.end.x):
				r.position.x = left_x
			elif right_x + sz.x <= region.end.x:
				r.position.x = right_x
	gauge_pop.position = r.position
	var spike: bool = game.line.spike_on
	var gauge_col: Color = UI.ALARM if spike or game.line.spike_warn else UI.ROLE["pump"]
	if _gauge_frame.border_color != gauge_col:
		_gauge_frame.border_color = gauge_col
	_gauge_badge.dot_color = UI.ROLE["pump"]
	_gauge_label.text = "PUMP GAUGE" if spike or game.line.spike_warn else "PUMP OFF"
	var akey := "A"
	_gauge_badge.position = Vector2(6, sz.y - 76)
	_gauge_badge.show_cue([akey, "KILL THE PUMP", -1.0, true, Vector2(-1, -1), true, false, false] if spike else ([akey, "get ready", -1.0, true, Vector2(-1, -1), false, false, false] if game.line.spike_warn else []))
