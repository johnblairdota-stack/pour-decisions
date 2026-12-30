extends RefCounted

## Signing the slab, moved out of main.gd: after the screed the crew write in
## the wet concrete from their phones, with a hand on the TV following each
## line, and the slab is sealed with it. `game` is the game (main.gd).

const Main := preload("res://scripts/main.gd")
const F := preload("res://scripts/factory.gd")
## The top slab's last wet corner, before it goes off: everyone signs it. A
## square each, one per job: people draw on their phone (or with the stick and
## A on a keyboard or pad, X when done), bots and anyone who doesn't draw leave
## a handprint, and each square gets its name pressed in under it. It stays in
## the roof for the fly-past and the skyline view.
const INK_PX := Vector2i(768, 512)
const INK_BOTS := 3.0                      # s for an all-bot crew
const INK_R := 7                           # px, the groove's radius
const INK_ADMIRE := 6.0                   # s on the finished signatures before the report

var game: Main
var _ink_rim: Image                        # the light edge each groove throws up
var _ink_cut: Image                        # the groove itself
var _ink_img: Image
var _ink_tex: ImageTexture
var _ink_dirty := false
var _ink_last := {}                        # player -> last point (cell 0..1), or absent
var _ink_drew := {}                        # player -> they've drawn something
var _ink_cursor := {}                      # player -> cursor for stick drawing (cell 0..1)
var _ink_marks := {}                       # player -> MeshInstance3D, the stick cursor
var _ink_saved := []                       # [cam_pitch, cam_yaw] before the close-up


func _init(main: Main) -> void:
	game = main


func ink_centre() -> Vector3:
	# (the front corner away from the boom tower, clear of the end hose
	# where the boom rests)
	return Vector3(game.SC.x - game.BW * 0.5 + Main.INK_SIZE.x * 0.5 + 2.0, game.level_y(game.floors()) + 0.07, game.SC.z + game.BD * 0.5 - Main.INK_SIZE.y * 0.5 - 1.0)


func ink_left() -> float:
	return maxf(0.0, (INK_BOTS if game.crew.humans().is_empty() else Main.INK_TIME) - game.phase_t) if game.phase == "sign" and game._ink_sealed < 0.0 else 0.0


## Each signer's square: up to three to a row, as big as fits, rows centred
## (one person gets one big square in the middle).
func _ink_cell(p) -> Rect2i:
	var i := game._ink_signers.find(p)
	var n := maxi(1, game._ink_signers.size())
	var cols := mini(n, 3)
	var rows := (n + 2) / 3
	var sz := mini(INK_PX.x / cols, INK_PX.y / rows)
	var in_row := cols if i / 3 < rows - 1 else n - (rows - 1) * 3
	var x0 := (INK_PX.x - sz * in_row) / 2
	var y0 := (INK_PX.y - sz * rows) / 2
	return Rect2i(x0 + (i % 3) * sz, y0 + (i / 3) * sz, sz, sz)


## Dev: a test run with no people still signs (the boom bot draws a star) when it takes screenshots
## or films a set scene (tools/replay/scenes.txt), so the moment can be seen.
func _stand_in() -> bool:
	if not game.autotest:
		return false
	var rec = game.get("replay")
	return game.shot_dir != "" or (rec != null and rec.has_method("taking") and rec.taking())


func start_sign() -> void:
	# Only the people playing sign it. No one playing, no signing.
	game._ink_signers = []
	for p in game.humans():
		if not p.bot:
			game._ink_signers.append(p)
	if game._ink_signers.is_empty() and _stand_in():
		game._ink_signers = [game.crew.crew["boom"]]   # (dev: a stand-in, so a screenshot shows a drawing)
	if game._ink_signers.is_empty():
		game._finish_screed()
		return
	game._ink_sealed = -1.0
	_ink_rim = Image.create(INK_PX.x, INK_PX.y, false, Image.FORMAT_RGBA8)
	_ink_cut = Image.create(INK_PX.x, INK_PX.y, false, Image.FORMAT_RGBA8)
	_ink_img = Image.create(INK_PX.x, INK_PX.y, false, Image.FORMAT_RGBA8)
	_ink_tex = ImageTexture.create_from_image(_ink_img)
	game._ink_node = Node3D.new()
	game._ink_node.position = ink_centre()
	game.building.add_child(game._ink_node)
	var q := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Main.INK_SIZE
	q.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_texture = _ink_tex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 1.0
	q.material_override = m
	game._ink_node.add_child(q)
	# Each square's name, pressed in along its bottom edge
	for p in game._ink_signers:
		var cell := _ink_cell(p)
		var lab := Label3D.new()
		lab.text = String(p.char_name).to_upper()
		lab.font_size = 64 if cell.size.x <= 256 else 96
		lab.pixel_size = 0.004
		lab.modulate = Color("5f5a52")
		lab.outline_size = 0
		lab.rotation_degrees = Vector3(-90, 0, 0)
		var cx := (cell.position.x + cell.size.x * 0.5) / float(INK_PX.x) - 0.5
		var cz := (cell.position.y + cell.size.y * 0.9) / float(INK_PX.y) - 0.5
		lab.position = Vector3(cx * Main.INK_SIZE.x, 0.01, cz * Main.INK_SIZE.y)
		game._ink_node.add_child(lab)
	_ink_last = {}
	_ink_drew = {}
	game._ink_done = {}
	_ink_cursor = {}
	for p in game.players:
		if p.bot:
			game._ink_done[p] = true
	_ink_saved = [game.cam_pitch, game.cam_yaw]
	# (the slab report comes up once it's signed)
	game.hud.card_away = true
	game.hud.toast("Sign the slab! Draw on your phone (keyboard: stick and A, X when done)", 4.0)
	game.sfx.hit("chime")
	game._set_phase("sign")


## A point of someone's drawing, 0..1 across their square (as the phone's
## square), into the part of it above the name.
func _ink_map(at: Vector2) -> Vector2:
	return Vector2(0.04 + clampf(at.x, 0.0, 1.0) * 0.92, 0.04 + clampf(at.y, 0.0, 1.0) * 0.8)


## A point of someone's drawing, `at` 0..1 across their square.
func ink_point(p, at: Vector2) -> void:
	if game.phase != "sign" or p == null or game._ink_done.get(p, false) or not game._ink_signers.has(p):
		return
	var cell := _ink_cell(p)
	at = _ink_map(at)
	var px := Vector2(cell.position) + at * Vector2(cell.size)
	var last = _ink_last.get(p)
	if last == null:
		_ink_stamp(px)
	else:
		var a: Vector2 = Vector2(cell.position) + (last as Vector2) * Vector2(cell.size)
		var n := maxi(1, int(a.distance_to(px) / 2.0))
		for i in n:
			_ink_stamp(a.lerp(px, float(i + 1) / n))
	_ink_last[p] = at
	_ink_drew[p] = true


func ink_up(p) -> void:
	_ink_last.erase(p)


func ink_clear(p) -> void:
	if game.phase != "sign" or p == null or game._ink_done.get(p, false) or not game._ink_signers.has(p):
		return
	var cell := _ink_cell(p)
	_ink_rim.fill_rect(cell, Color(0, 0, 0, 0))
	_ink_cut.fill_rect(cell, Color(0, 0, 0, 0))
	_ink_last.erase(p)
	_ink_drew.erase(p)
	_ink_dirty = true


func ink_done(p) -> void:
	if game.phase == "sign" and p != null:
		game._ink_done[p] = true
		_ink_last.erase(p)


## One dab of the groove: a light rim thrown up down-right, the cut darker.
func _ink_stamp(c: Vector2) -> void:
	var r := INK_R
	for dy in range(-r - 2, r + 3):
		for dx in range(-r - 2, r + 3):
			var x := int(c.x) + dx
			var y := int(c.y) + dy
			if x < 0 or y < 0 or x >= INK_PX.x or y >= INK_PX.y:
				continue
			var d := Vector2(dx, dy).length()
			if d <= r - 1:
				_ink_cut.set_pixel(x, y, Color(0.36, 0.34, 0.31, 0.92))
			var dr := Vector2(dx - 2, dy - 2).length()
			if dr <= r:
				_ink_rim.set_pixel(x, y, Color(0.80, 0.78, 0.74, 0.85))
	_ink_dirty = true


## A handprint in the middle of someone's square.
func _ink_hand(p) -> void:
	var cell := _ink_cell(p)
	var c := Vector2(cell.position) + Vector2(cell.size) * Vector2(0.5, 0.5)
	var rot := randf_range(-0.4, 0.4)
	var parts := [[Vector2(0, 18), Vector2(34, 40)], [Vector2(-34, -38), Vector2(8, 22)], [Vector2(-13, -52), Vector2(8, 24)],
		[Vector2(10, -53), Vector2(8, 24)], [Vector2(31, -42), Vector2(7, 20)], [Vector2(48, 8), Vector2(7, 18)]]
	for part in parts:
		var at: Vector2 = c + (part[0] as Vector2).rotated(rot)
		var rr: Vector2 = part[1]
		var step := 6.0
		var y := -rr.y
		while y <= rr.y:
			var x := -rr.x
			while x <= rr.x:
				if (x * x) / (rr.x * rr.x) + (y * y) / (rr.y * rr.y) <= 1.0:
					_ink_stamp(at + Vector2(x, y).rotated(rot))
				x += step
			y += step


func update_sign(delta: float) -> void:
	# Close in over the square, looking down on it
	game.cam_pitch = lerpf(game.cam_pitch, 1.05, minf(1.0, delta * 2.0))
	# Pressed in: a few seconds to take it in before the report comes back
	if game._ink_sealed >= 0.0:
		var held := game.phase_t - game._ink_sealed
		if held > (INK_ADMIRE if not game.crew.humans().is_empty() else 1.0) or (game._human_a and held > 1.5):
			_end_sign()
		return
	if (game.autotest and game.shot_dir != "") or (_stand_in() and game._ink_signers.has(game.crew.crew["boom"])):
		# (dev: the boom bot "draws" a star, so a screenshot shows a drawing
		# beside the handprints)
		var pb = game.crew.crew["boom"]
		var u := clampf(game.phase_t / 2.0, 0.0, 1.0)
		var pts: Array = []
		for i in 6:
			var a := -PI * 0.5 + i * TAU * 2.0 / 5.0
			pts.append(Vector2(0.5, 0.5) + Vector2(cos(a), sin(a)) * 0.42)
		var at: float = u * 5.0
		var seg := mini(4, int(at))
		game._ink_done[pb] = false
		ink_point(pb, (pts[seg] as Vector2).lerp(pts[seg + 1], at - seg))
		game._ink_done[pb] = true
	# Stick drawing for everyone not on a phone
	for p in game.humans():
		if p.remote_id >= 0 or game._ink_done.get(p, false):
			if _ink_marks.has(p):
				(_ink_marks[p] as Node3D).visible = false
			continue
		var cur: Vector2 = _ink_cursor.get(p, Vector2(0.5, 0.5))
		var mv: Vector2 = p.move_input()
		cur = (cur + mv * delta * 0.6).clamp(Vector2.ZERO, Vector2.ONE)
		_ink_cursor[p] = cur
		if p.action_held():
			ink_point(p, cur)
		else:
			ink_up(p)
		if p.alt_pressed():
			ink_done(p)
		if not _ink_marks.has(p):
			var mk := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.09
			sm.height = 0.18
			mk.mesh = sm
			mk.material_override = F.color_mat(p.tag_color)
			game._ink_node.add_child(mk)
			_ink_marks[p] = mk
		var cell := _ink_cell(p)
		var uv := (Vector2(cell.position) + _ink_map(cur) * Vector2(cell.size)) / Vector2(INK_PX)
		(_ink_marks[p] as Node3D).visible = true
		(_ink_marks[p] as Node3D).position = Vector3((uv.x - 0.5) * Main.INK_SIZE.x, 0.08, (uv.y - 0.5) * Main.INK_SIZE.y)
		p.cue("A", "Draw", -1.0, false)
		p.cue("X", "Done", -1.0, false)
	var all_done := true
	for p in game.humans():
		if not game._ink_done.get(p, false):
			all_done = false
	if all_done and game.phase_t > (INK_BOTS if game.crew.humans().is_empty() else 1.0) or ink_left() <= 0.0:
		_seal_sign()
	if _ink_dirty:
		_ink_dirty = false
		_ink_img.copy_from(_ink_rim)
		_ink_img.blend_rect(_ink_cut, Rect2i(Vector2i.ZERO, INK_PX), Vector2i.ZERO)
		_ink_tex.update(_ink_img)


## Everyone's in (or time's up): a handprint for anyone who didn't draw,
## then it holds on the finished square for a moment.
func _seal_sign() -> void:
	for p in game._ink_signers:
		if not _ink_drew.get(p, false):
			_ink_hand(p)
		game._ink_done[p] = true
		_ink_last.erase(p)
	for p in _ink_marks:
		(_ink_marks[p] as Node3D).queue_free()
	_ink_marks = {}
	_ink_img.copy_from(_ink_rim)
	_ink_img.blend_rect(_ink_cut, Rect2i(Vector2i.ZERO, INK_PX), Vector2i.ZERO)
	_ink_tex.update(_ink_img)
	game._ink_sealed = game.phase_t
	game.sfx.hit("chime")
	game.hud.toast("Signed. That's up there as long as Riverlight stands.", INK_ADMIRE - 0.5)


func _end_sign() -> void:
	if not _ink_saved.is_empty():
		game.cam_pitch = _ink_saved[0]
	game.hud.card_away = false
	game.sfx.hit("ding")
	game._finish_screed()
