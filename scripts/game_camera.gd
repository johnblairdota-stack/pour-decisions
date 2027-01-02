extends RefCounted

## The TV camera, moved out of main.gd: where it looks each frame in every
## phase and view, and the roof, mast and Spire shots for the tower cards.
## `game` is the game (main.gd).

const Main := preload("res://scripts/main.gd")
const UI := preload("res://scripts/ui.gd")
const Icons := preload("res://scripts/icons.gd")
const Settings := preload("res://scripts/settings.gd")
const LineScript := preload("res://scripts/line.gd")
const TOPOUT_PULL := 7.0   # s for the top-out shot to draw back from the roof to the whole tower
const TOPOUT_ORBIT := 0.07  # rad/s the top-out shot drifts round the tower
const SLUMP_BIG := 1.65   # the slump close-up against a normal one (1.2 before 1 Jan)
const OpenFilm := preload("res://scripts/open_film.gd")
const SpireSite := preload("res://scripts/spire_site.gd")
const JackClimb := preload("res://scripts/jack_climb.gd")
const DeckSection := preload("res://scripts/deck_section.gd")
const TowerHand := preload("res://scripts/tower_hand.gd")
const RoofSet := preload("res://scripts/roof_set.gd")
const CabSeat := preload("res://scripts/cab_seat.gd")
const MAST_VIEW_GAP := 24.0
## The street band: a wide strip along the bottom with its own camera on the
## truck bay and the pump, framed in the colour of whoever's working down
## there. It slides up as the split opens and away again when it closes.
const SPLIT_Y := 9.0          # deck height (m) above which the street gets its own band
const SPLIT_DIST := 12.0      # m between the deck crew and the street crew before the screen splits
const DIST_MAX := 30.0        # m: the main camera never pulls back further than this (people's view)
const PEOPLE_K := 0.55       # how far back the people view sits, as a share of the wheel distance
const TIGHT_MIN := 12.0      # m: the closest the mid-pour deck view comes in (15 until clip review round 3)

var game: Main
var _mast_view_was := false
var _yaw_before_mast := 0.0
var _pitch_before_mast := 0.0
var _yaw_before := 0.55
var _pitch_before := 0.62
var _menu_shift := 0.0
var _open_film = null         # the Brisbane fly-over behind the crew page (open_film.gd)
var _bot_badges := OS.get_cmdline_user_args().has("--botcues")   # dev: show bots' cues in the close-ups
var cam_clear := CamClear.new()   # keeps the camera out of the boom, its tower and the crane mast
var _roof_set: Node3D = null
var _spire_shot_i := -1
var _spire_shot_wait := 0
var _mast_shot_i := 0


func _init(main: Main) -> void:
	game = main


func update_camera(delta: float) -> void:
	_update_camera_views(delta)
	game._pace_views()
	if game._card_cam.size() >= 6:
		_card_shoot(delta)
	if game._spire_shots != "":
		_spire_shoot()


func _card_shoot(delta: float) -> void:
	if not is_instance_valid(game.selector):
		if not game.tutorial and not game.bowen:
			return
	elif game.phase == "roles":
		if game.phase_t > 0.5:
			game.selector.go_site()
			if game.bowen:
				game.selector.pick(3)
			elif game.tutorial:
				game.selector.pick(2)
			elif game._card_floor >= 0:
				game.selector.show_floor(game._card_floor)
		return
	else:
		game.selector.visible = false
	for n in game.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false          # (the HUD, the toolbox talk, anything else drawn over it)
	for n in game.find_children("*", "Label3D", true, false):
		(n as Label3D).visible = false              # (name tags and signs' floating words)
	game._card_t += delta
	game.camera.h_offset = 0.0
	game.camera.v_offset = 0.0
	game.camera.position = Vector3(game._card_cam[0], game._card_cam[1], game._card_cam[2])
	game.camera.look_at(Vector3(game._card_cam[3], game._card_cam[4], game._card_cam[5]), Vector3.UP)
	if game._card_cam.size() > 6:
		game.camera.fov = game._card_cam[6]
	if game._card_cam.size() > 7:
		game.camera.far = game._card_cam[7]         # (dev: a cut through the city, looking down: what stands above a height)
	if game._roof_file != "":
		_roof_shoot()
		return
	if game._card_view != "" and game._card_t > 9.0:
		var vimg := game.get_viewport().get_texture().get_image()
		vimg.convert(Image.FORMAT_RGB8)
		vimg.save_jpg(game._card_view, 0.9)
		print("[cardview] " + game._card_view)
		game._card_view = ""
		game.get_tree().quit()
		return
	if game._card_art != "" and game._card_t > 9.0:
		var img := game.get_viewport().get_texture().get_image()
		var w := img.get_width()
		var h := mini(img.get_height(), int(round(w * 176.0 / 268.0)))
		w = int(round(h * 268.0 / 176.0))
		img = img.get_region(Rect2i((img.get_width() - w) / 2, (img.get_height() - h) / 2, w, h))
		img.save_png(game._card_art)
		print("[cardart] " + game._card_art)
		game._card_art = ""
		game.get_tree().quit()


## [camera, look at, fov]: Spire over its pool to the Story Bridge's main span; Riverlight down
## Hamilton Reach; the water tower from its tank top over the reach.
func _roof_pose() -> Array:
	if game._roof_cam.size() >= 6:
		return [Vector3(game._roof_cam[0], game._roof_cam[1], game._roof_cam[2]), Vector3(game._roof_cam[3], game._roof_cam[4], game._roof_cam[5]), game._roof_cam[6] if game._roof_cam.size() > 6 else 50.0]
	if game.spire:
		var c := SpireSite.centroid(SpireSite.poly("plate"))
		var lv := SpireSite.levels()
		var roof := SpireSite.top_y(lv.size() - 1)
		var br := SpireSite.g([487.9, -73.6])        # (the main span's middle, layout.STORY_BRIDGE)
		# (aimed to the right of the bridge, so it sits left of centre over the pool's edge, as in the photo)
		return [Vector3(c.x, roof + RoofSet.EYE, c.y), Vector3(br.x + 108.0, 70.0, br.y - 74.0), 44.0]
	# (Hamilton: both look up the reach to the city's towers on the skyline, stood off to the side of
	# the hoist's mast; Riverlight from the rail at its roof's edge, the water tower off its tank top)
	var top := game.level_y(Main.TUT_LAST + 1) if game.tutorial else game.level_y(game.floors())
	if game.tutorial:
		return [Vector3(-21.0, top + RoofSet.EYE, -21.0), Vector3(418.0, 6.0, -440.0), 46.0]
	return [Vector3(game.SC.x - 14.6, top + RoofSet.EYE, game.SC.z - 14.3), Vector3(420.0, -18.0, -430.0), 50.0]


func _roof_shoot() -> void:
	var p := _roof_pose()
	game.camera.position = p[0]
	game.camera.look_at(p[1], Vector3.UP)
	game.camera.fov = p[2]
	if _roof_set == null:
		_roof_set = RoofSet.build(game, p[0], p[1], "pool" if game.spire else ("tank" if game.tutorial else "terrace"))
		print("[roofshot] cam=%s look=%s" % [str(p[0]), str(p[1])])
	if game._card_t > 9.0:
		var img := game.get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.save_jpg(game._roof_file, 0.9)
		print("[roofshot] " + game._roof_file)
		game._roof_file = ""
		game.get_tree().quit()


func _spire_views() -> Array:
	var c := SpireSite.centroid(SpireSite.poly("plate"))
	var dk := game.deck_top()
	var at := Vector3(c.x, dk, c.y)
	var bc: Vector3 = game._spire_b.crew_centre() if game._spire_b != null else at
	var mx := SpireSite.mast_xz()
	return [
		["column", Vector3(mx.x + 10.0, dk + 8.0, mx.y + 13.0), Vector3(mx.x, dk + 8.5, mx.y)],
		["air_ann", at + Vector3(10, 55, 62), at],
		["air_top", at + Vector3(0.1, 75, 3), at],
		["air_back", at + Vector3(-25, 45, -60), at],
		["air_east", at + Vector3(-70, 35, 20), at],
		["air_west", at + Vector3(70, 30, 25), at],
		["pump_far", Vector3(-4, 24, 46), Vector3(20, 1, 4)],
		["bay_low", Vector3(22, 3.2, 13), Vector3(21, 0.8, 4)],
		["pump_far2", Vector3(30, 30, 55), Vector3(20, 1, 4)],
		["street", Vector3(26, 12, 17), Vector3(10, 3, 0)],
		["street_low", Vector3(32, 2.5, 13), Vector3(6, 6, -2)],
		["zone", Vector3(16, 15, 16.5), Vector3(15, 0, 3)],
		["taper", Vector3(-27, 8, 14), Vector3(-8, 0, 4)],
		["bay", Vector3(30, 6, 13), Vector3(22, 1, 3)],
		["zone_w", Vector3(-34, 7, 12), Vector3(0, 1, 4)],
		["zone_e", Vector3(48, 8, 13), Vector3(18, 1, 3)],
		["gate", Vector3(11, 5, 12), Vector3(11, 1.5, 1)],
		["stairs", Vector3(24, 13, 12), Vector3(13, 9, -2)],
		["roof", Vector3(23, game.base_y + 7, 7), Vector3(13, game.base_y + 1.5, -3.5)],
		["road_w", Vector3(2, 4, 12), Vector3(-34, -1, 15)],
		["crane", at + Vector3(14, 95, 85), at + Vector3(10, 34, 0)],
		["hsw_far", at + Vector3(0, 30, 0), Vector3(SpireSite.g([560.0, -60.0]).x, -15.0, SpireSite.g([560.0, -60.0]).y)],
		["bridge_far", at + Vector3(0, 30, 0), Vector3(SpireSite.g([470.0, -200.0]).x, 0.0, SpireSite.g([470.0, -200.0]).y)],
		["street_e", Vector3(-22, 6, 14), Vector3(2, 6, -1)],
		["podium", Vector3(4, game.base_y * 0.5 + 4, 18), Vector3(4, game.base_y * 0.6, -4)],
		["deck_a", Vector3(4, dk + 16, SpireSite.front_z(4.0) + 16), Vector3(0, dk, SpireSite.front_z(0.0) - 8)],
		["deck_tower", Vector3(22, dk + 7, 6), Vector3(10, dk, -5)],
		["deck_hoist", Vector3(-14, dk + 6, 5), Vector3(-6, dk, -5)],
		["deck_b", at + Vector3(-18, 18, -32), at + Vector3(0, 0, -10)],
		["crew_b", bc + Vector3(-5, 6, -8), bc],
		["crew_b_high", bc + Vector3(-10, 14, -16), bc],
		["far", at + Vector3(120, 90, 190), at],
		# (the boom's column, its opening and the line coming up through the slabs to it)
		["mast", Vector3(SpireSite.mast_xz().x + 9, dk + 8, SpireSite.mast_xz().y + 13), Vector3(SpireSite.mast_xz().x, dk + 4, SpireSite.mast_xz().y)],
		["mast_deck", Vector3(SpireSite.mast_xz().x + 4, dk + 3, SpireSite.mast_xz().y + 5), Vector3(SpireSite.mast_xz().x + 0.5, dk + 0.5, SpireSite.mast_xz().y)],
		["stack", Vector3(SpireSite.mast_xz().x + 10, game.base_y * 0.6, 24), Vector3(SpireSite.mast_xz().x, game.base_y * 0.5, SpireSite.mast_xz().y)],
		["line_in", Vector3(LineScript.PIPE_IN.x + 9, 5, 11), Vector3(LineScript.PIPE_IN.x, 1, -3)],
		# (the placing boom itself: side on, and from above the pour)
		["boom", game.head.global_position + Vector3(34, 6, 12), game.head.global_position + Vector3(0, -2, 8)],
		["boom_west", game.head.global_position + Vector3(-30, 8, 20), game.head.global_position + Vector3(0, -2, 6)],
		["mast_b", Vector3(SpireSite.mast_xz(false).x - 12, dk + 9, SpireSite.mast_xz(false).y - 16), Vector3(SpireSite.mast_xz(false).x, dk + 4, SpireSite.mast_xz(false).y)],
		["mast_b_deck", Vector3(SpireSite.mast_xz(false).x - 5, dk + 3.5, SpireSite.mast_xz(false).y - 6), Vector3(SpireSite.mast_xz(false).x - 0.5, dk + 0.6, SpireSite.mast_xz(false).y)],
		["boom_head", game.head.global_position + Vector3(7, 5, -6), game.head.global_position + Vector3(0, 1.5, 2)],
	]


func _mast_shoot() -> void:
	RenderingServer.render_loop_enabled = true
	for c in game.get_children():
		if c is CanvasLayer:
			(c as CanvasLayer).visible = false
	var m := SpireSite.mast_xz()
	var foot: float = game.mast.foot0 + game.mast.lifted
	var mid: float = (foot + game.mast.from_head + game.mast.lifted) * 0.5
	var views := [
		["wide", Vector3(m.x + 16, mid + 6, m.y + 22), Vector3(m.x, mid, m.y)],
		["foot", Vector3(m.x + 4.5, foot + 2.5, m.y + 6), Vector3(m.x, foot + 0.5, m.y)],
		["top", Vector3(m.x + 7, game.work_y + 9, m.y + 9), Vector3(m.x, game.work_y + 2, m.y)],
	]
	var v: Array = views[_mast_shot_i / 4]
	game.camera.h_offset = 0.0
	game.camera.look_at_from_position(v[1], v[2], Vector3.UP)
	_mast_shot_i += 1
	if _mast_shot_i % 4 == 0:
		DirAccess.make_dir_recursive_absolute(game._spire_shots)
		game.get_viewport().get_texture().get_image().save_png(game._spire_shots.path_join("climb_%s_%s.png" % [game.mast_shot, v[0]]))
		if _mast_shot_i >= views.size() * 4:
			_mast_shot_i = 0
			game.mast_shot = ""


func _spire_shoot() -> void:
	if game.spire and game.phase == "mastclimb" and game.mast_shot != "":
		_mast_shoot()
		return
	if not game.spire or game.phase != "pour" or game._filled_ratio() < game._spire_shot_fill:
		RenderingServer.render_loop_enabled = false     # (no drawing till then: software GL is slow)
		return
	RenderingServer.render_loop_enabled = true
	var views := _spire_views()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--spireonly="):
			var want := arg.substr(12).split(",")
			views = views.filter(func(v): return want.has(v[0]))
	if _spire_shot_i < 0:
		_spire_shot_i = 0
		_spire_shot_wait = 0
	for c in game.get_children():
		if c is CanvasLayer:
			(c as CanvasLayer).visible = false
	if _spire_shot_i >= views.size():
		game.get_tree().quit()
		return
	var v: Array = views[_spire_shot_i]
	game.camera.h_offset = 0.0
	game.camera.look_at_from_position(v[1], v[2], Vector3.UP)
	_spire_shot_wait += 1
	if _spire_shot_wait >= 4:
		DirAccess.make_dir_recursive_absolute(game._spire_shots)
		game.get_viewport().get_texture().get_image().save_png(game._spire_shots.path_join("%s.png" % v[0]))
		_spire_shot_i += 1
		_spire_shot_wait = 0


func _update_camera_views(delta: float) -> void:
	# Who's up top and who's down on the street. While the deck's low, one
	# camera takes in everyone. Once it's up past SPLIT_Y with people at both
	# heights, the screen splits: the deck on top, a street band along the
	# bottom. Anyone partway up the ladder gets a marker on the line between
	# the two, and their own close-up while they work.
	var up: Array = []
	var down: Array = []
	var mid: Array = []
	var cab_p = CabSeat.holder(game)
	for p in game.humans():
		if p == cab_p:
			continue   # (up in the crane cab: the camera stays on the load, as the doggers see it)
		match game.close_ups.height_group(p):
			"deck": up.append(p)
			"street": down.append(p)
			_: mid.append(p)
	# Split when the deck and the street are far apart, by height (up the
	# building) or by distance (the truck bay's 20 m from the deck even on
	# level 1): one camera over both shrinks everyone to specks
	var apart := false
	if not up.is_empty() and not down.is_empty():
		var ua := Vector3.ZERO
		for p in up:
			ua += p.position
		ua /= up.size()
		var da := Vector3.ZERO
		for p in down:
			da += p.position
		da /= down.size()
		# (once it's split it stays split till they're well back together:
		# on the line, it used to open and close over and over)
		var slack := 0.8 if game._split > 0.0 else 1.0
		apart = game.work_y >= SPLIT_Y * slack or ua.distance_to(da) > SPLIT_DIST * slack
	# (and not while the slab report's up: it needs the whole screen)
	var split_on: bool = Settings.value("split")
	var want_split := split_on and apart and not game.skyline and not (game.phase in ["roles", "select", "topout", "screed", "sign", "cure"])
	game._split = move_toward(game._split, 1.0 if want_split else 0.0, delta * 1.4)
	var split_e := ease(game._split, -1.8)
	var main_follow: Array = []
	var away: Array = []
	if want_split or game._split > 0.5:
		main_follow = up
		away = mid
	else:
		# One camera for all: everyone in frame while it's low enough
		# (with the split turned off, one camera pulls back over everyone)
		main_follow = up + down if (not apart or not split_on) else up
		for p in game.humans():
			if not main_follow.has(p) and p != cab_p:
				away.append(p)
		if main_follow.is_empty() and not away.is_empty():
			main_follow = [away[0]]
			away.remove_at(0)
	var focus := Vector3(game.SC.x * 0.5, game.work_y + 3.0, game.SC.z * 0.5)
	var spread := 0.0
	# What the deck view has to keep in: the people up there, and the bin
	# while the boom's putting slurry or washout in it
	var pts: Array = []
	for p in main_follow:
		pts.append(p.position)
	if game.phase == "pour" and game.ops != null and game.ops.wants_bin() and not main_follow.is_empty() and main_follow[0].zone == "deck":
		pts.append(game.ops.bin_world())
	# A climb day: the camera's on the climb only when someone it follows is
	# working it (or nobody's playing). Anyone else (the screeder off on the
	# smoko run, the truck hand at the laydown and the pin bags) is followed
	# like any other day, with where their job wants them kept in the shot.
	var climb_frame := false
	if game.climb.active:
		climb_frame = main_follow.is_empty()
		for p in main_follow:
			if p.busy in ["rigger", "mate", "dogman"] or p.busy in game.climb.TAG_KEYS:
				climb_frame = true
		if not climb_frame:
			for p in main_follow:
				var dest := game.job_plan.job_dest(p, 30.0 if p.zone == "deck" else 45.0)
				if dest.x != INF:
					pts.append(dest)
				# (up on the deck, the section coming in stays in the shot too)
				if game.close_ups.height_group(p) == "deck" and game.climb.focus_point().distance_to(p.position) < 26.0:
					pts.append(game.climb.focus_point())
	# Mid-pour, the deck view's on the crew and the wet edge (where the hose
	# is putting it in), not the whole slab: the whole slab's for the start
	# and the end
	var tight: bool = game.phase == "pour" and game.ops != null and game.ops.primed and game._filled_ratio() < 1.0 and not game.ops.busy() \
			and not game.climb.active and not main_follow.is_empty() and main_follow[0].zone == "deck"
	game._tight = move_toward(game._tight, 1.0 if tight else 0.0, delta * 0.5)
	if tight:
		pts.append(game.hose.discharge())
	if pts.size() > 0:
		var avg := Vector3.ZERO
		for q in pts:
			avg += q
		avg /= pts.size()
		for q in pts:
			spread = maxf(spread, (q - avg).length())
		focus = focus.lerp(avg + Vector3(0, 2.5, 0), lerpf(0.72, 1.0, game._tight) if main_follow[0].zone == "deck" else 1.0)
	# Closer in on the people playing: one person gets a tighter shot, a few
	# get pulled back just enough to keep them all in
	# (0.55 of the wheel distance, not 0.82: further back, P1 was a few pixels tall on a TV and most of the
	# screen was empty ground. Clip review round 3, 31 Dec. What has to stay in the shot still pulls it back)
	var dist := maxf(game.cam_dist * PEOPLE_K, spread * 1.6 + 10.0) if pts.size() > 1 else game.cam_dist * PEOPLE_K
	# (tight: only as far back as the crew and the hose need, chibis big)
	var close_d := clampf(spread * 1.5 + 9.0, TIGHT_MIN * game.cam_dist / 32.0, game.cam_dist * 0.82)
	dist = lerpf(dist, minf(dist, close_d), ease(game._tight, -1.8))
	# (split, the deck view's only the top two-thirds of the screen: back off
	# a little so its near edge isn't lost behind the street band)
	dist *= 1.0 + 0.22 * ease(game._split, -1.8)
	# (never so far out that the crew are specks on a TV)
	dist = minf(dist, maxf(DIST_MAX if split_on else 70.0, game.cam_dist * 0.82))   # (the mouse wheel can still pull back)
	if climb_frame:
		focus = focus.lerp(game.climb.focus_point(), 0.65)
		dist = minf(game.cam_dist, 27.0)
	var mast_view := false
	if game.phase == "mastclimb" and game.mast != null and game.mast.active:
		# (Spire's climb day: on whatever's happening now: the crane's load, the job up on the column or
		# down the ladder, the column's foot while it's lifted; whoever's followed stays in the shot)
		var mf: Array = game.mast.focus()
		if main_follow.is_empty() and cab_p != null and game.mast.has_method("cab_focus"):
			mf = game.mast.cab_focus()   # (only the cab's person playing: the hook and the load, not the ladder)
		var gap: float = (focus - (mf[0] as Vector3)).length() if not main_follow.is_empty() else 0.0
		# (someone a long way from it, down on the street or halfway up the ladder, keeps their own
		# camera: half way between them and the job shows neither. John, 22 Nov)
		if mf.size() > 3 and bool(mf[3]) and main_follow.all(func(q): return q.position.y < game.work_y - 1.0):
			# (the install day's legs, pads and wedges on the floor below: right in on them, when everyone
			# followed is down there under the deck. Anyone up on the deck stays in the shot: a top rigger
			# or a dogger swapped in mid-job was left off screen, 28 Nov role swap test)
			focus = mf[0]
			dist = float(mf[1])
			mast_view = bool(mf[2])
		elif gap < MAST_VIEW_GAP:
			focus = focus.lerp(mf[0], 0.6 if not main_follow.is_empty() else 1.0)
			dist = clampf(maxf(float(mf[1]), gap * 1.1 + spread * 1.2 + 8.0), 12.0, 44.0)
			mast_view = bool(mf[2])
	if game.phase == "mastclimb" and game.spire and not main_follow.is_empty() and main_follow.all(func(q): return q.zone == "ground" and q.position.z < SpireSite.face_z(q.position.x) - 0.3):
		# (the bottom dogger down in the passage under the podium: in low from the street, under the
		# podium's first slab. From the usual height the camera looked down through three slabs' see-through
		# circles, a green haze over the whole screen for the climb. Clip review round 7, sp_mid_climb)
		mast_view = true
		dist = minf(dist, 10.0)
	if mast_view != _mast_view_was:
		# (jobs inside the building: round to look straight in along the section slot, and low, so
		# the floors over the job don't hide it)
		if mast_view:
			_yaw_before_mast = game.cam_yaw
			_pitch_before_mast = game.cam_pitch
		else:
			game.cam_yaw = _yaw_before_mast
			game.cam_pitch = _pitch_before_mast
		_mast_view_was = mast_view
	if mast_view:
		game.cam_yaw = lerp_angle(game.cam_yaw, 0.06, minf(1.0, delta * 2.0))
		game.cam_pitch = lerpf(game.cam_pitch, 0.2, minf(1.0, delta * 2.0))
	var guiding: bool = climb_frame and game.climb.stage == "guide"
	if guiding and not game._dog_view and game.climb.stage_t < 0.1:
		game._dog_view = true
		_yaw_before = game.cam_yaw
		_pitch_before = game.cam_pitch
	if game._dog_view:
		if guiding:
			# From the south-south-east: the load, the tower and the dogman
			# (and their hand signals) side by side, nothing in front of them
			game.cam_yaw = lerp_angle(game.cam_yaw, 0.3, minf(1.0, delta * 2.0))
			game.cam_pitch = lerpf(game.cam_pitch, 0.5, minf(1.0, delta * 2.0))
			# Framed on the dogman, the load and the landing together, and
			# back far enough that none of them ever leaves the shot
			var fr: Array = game.climb.guide_frame()
			focus = fr[0]
			dist = clampf(float(fr[1]) * 2.4 + 9.0, 18.0, 42.0)
		else:
			game.cam_yaw = _yaw_before
			game.cam_pitch = _pitch_before
			game._dog_view = false
	if game.phase == "select" or game.phase == "roles":
		focus = Vector3(4, 10, 0) + (Vector3(game.SC.x, 0, game.SC.z) if not game.tutorial else Vector3.ZERO) * 0.5
		dist = 60.0 if game.tutorial else 72.0
		if game._menu_yaw == INF:
			game._menu_yaw = game.cam_yaw
		var sel_ok: bool = is_instance_valid(game.selector)
		if game.phase == "roles" and sel_ok and game.selector.page == "tower":
			# The tower pick: a slow turn round the site, the card over the bottom left
			# a 3/4 view of the tower, its whole height in the right half of the screen, beside the card
			var tower := Vector3(game.SC.x, 0, game.SC.z)
			var high := 14.0
			if game.spire:
				var pc := SpireSite.centroid(SpireSite.poly("plate"))
				tower = Vector3(pc.x, 0, pc.y)
				high = game.level_y(0) + 14.0      # the podium, the deck and the core with its jump form
			dist = 60.0 + high * 1.7
			var look_y := high * 0.5
			var want_pitch := 0.3
			if game.spire:
				# (Spire's deck is down among taller neighbours: from above their roofs, 33 degrees down)
				dist = 150.0
				look_y = game.level_y(0)
				want_pitch = 0.58
			var right := Vector3(cos(game.cam_yaw), 0, -sin(game.cam_yaw))
			focus = tower + Vector3(0, look_y, 0) - right * dist * (0.3 if game.spire else 0.2)
			game.cam_pitch = lerpf(game.cam_pitch, want_pitch, minf(1.0, delta * 1.5))
			game.cam_yaw += delta * 0.05
		elif game.phase == "roles" and sel_ok:
			# The cold open: in from high over the river, then a slow turn
			# around the site behind the hat rack
			var e: float = game.selector.open_e
			dist = lerpf(190.0, dist, ease(clampf(game.selector.open_t / (game.selector.OPEN_T + 0.7), 0.0, 1.0), -2.2))
			focus.y = lerpf(18.0, focus.y, e)
			if not game.autotest:
				game.cam_yaw += delta * 0.045
		elif game.phase == "select" and sel_ok:
			# The site page: side on from the street, close on the deck of
			# the floor picked (the induction: back out over the whole site)
			var fp: int = game.selector.floor_pick()
			game.cam_yaw = lerp_angle(game.cam_yaw, 0.0 if fp >= 0 else game._menu_yaw, minf(1.0, delta * 2.5))
			if fp >= 0:
				focus = Vector3(1.6, game.menu_tower.menu_deck_y(fp) + 0.5, -4.0 + ((SpireSite.front_z(1.6) - 2.0) if game.spire else 0.0))
				dist = 21.0
	if game.phase == "sign":
		# (straight down onto the wet square they're signing)
		focus = game.slab_sign.ink_centre()
		dist = 9.0
	var pitch := game.cam_pitch
	if game.spire and not game.skyline:
		# (mid-pour, the section tilt: lower, looking in across the deck's section cut. DeckSection)
		pitch = DeckSection.pitch(game.cam_pitch, game._tight)
	if game.phase == "select" and is_instance_valid(game.selector) and game.selector.floor_pick() >= 0:
		# (side on, so the floors read one above the other)
		pitch = lerpf(game.cam_pitch, 0.07, ease(_menu_shift, -1.8))
	if game.skyline:
		var top := maxf(game.head.position.y, game.level_y(game.k + 1))
		# (the whole of Riverlight, both wings)
		focus = (Vector3.ZERO if game.tutorial else -Main.REAL_ORIGIN) + Vector3(0, top * 0.45, -8.0)
		dist = maxf(110.0, top * 2.4)
		if game.phase == "topout" and game.sky_zoom <= 1 and game.handover == null:
			# Topped out: start in close, the roof and the flag high in the shot over the card, draw back to the whole tower over
			# the first few seconds, and keep drifting round it (cloud critics 1 Jan: the old shot
			# sat still and far off for the whole card). A player's stick still turns it.
			var k := ease(clampf(game.phase_t / TOPOUT_PULL, 0.0, 1.0), -2.0)
			dist = lerpf(maxf(38.0, top * 1.2), dist, k)
			game.cam_yaw += delta * TOPOUT_ORBIT
		if game.handover != null and game.sky_zoom == 1:
			# The handover: round to the street side, over the forecourt
			# where the hardstand was, the tower behind it
			# (once the handover's done and the card is up, the shot drifts round slowly instead of holding still)
			if game.handover.active:
				game.cam_yaw = lerp_angle(game.cam_yaw, 0.32, minf(1.0, delta * 1.2))
			elif game.phase == "topout":
				game.cam_yaw += delta * TOPOUT_ORBIT * 0.5
			game.cam_pitch = lerpf(game.cam_pitch, 0.4, minf(1.0, delta * 1.2))
			pitch = game.cam_pitch
			focus = Vector3(18.0, top * 0.22, 2.0)
			dist = 62.0
		elif game.sky_zoom == 2:
			# the neighbourhood: the estate, the park, the golf course, the reach
			focus.y = top * 0.2
			dist = 420.0
			pitch = maxf(game.cam_pitch, 0.55)
		elif game.sky_zoom >= 3:
			# out over the river: Bulimba, the Gateway Bridge, the city up the river
			focus.y = 0.0
			dist = 1500.0
			pitch = maxf(game.cam_pitch, 0.75)
	game.cam_focus = game.cam_focus.lerp(focus, minf(1.0, delta * 2.5))
	if not game.skyline and game.phase in ["pour", "climb", "mastclimb", "columns", "deck", "inspect"]:
		# (never inside the boom, its tower or the crane's mast: in past them, or up over them. cam_clear.gd)
		var fit: Vector2 = cam_clear.fit(game, delta, game.cam_focus, game.cam_yaw, pitch, dist)
		dist *= fit.x
		pitch = minf(1.35, pitch + fit.y)
	var off := Vector3(sin(game.cam_yaw) * cos(pitch), sin(pitch), cos(game.cam_yaw) * cos(pitch)) * dist
	var want := game.cam_focus + off
	game.camera.position = game.camera.position.lerp(want, minf(1.0, delta * (8.0 if cam_clear.blocked_by != "" else 3.0))) if game._frames > 2 else want
	if not game._shot_cam.is_empty():
		game.cam_focus = game._shot_cam[0]
		game.camera.position = game.cam_focus + off.normalized() * float(game._shot_cam[1])
	game.camera.look_at(game.cam_focus, Vector3.UP)
	if game._fly_on and game._shot_cam.is_empty():
		game.flights.fly_camera()
	if not game._tour.is_empty() and game._shot_cam.is_empty():
		if game.phase == "inspect":
			game.tour.tour_camera(delta, want)
		else:
			game.tour.tour_end()
	game.flights.film_stay(delta, game.phase == "select" and game._shot_cam.is_empty())
	if game._shot_cam.is_empty() and (game.phase == "roles" or game.phase == "select") and is_instance_valid(game.selector):
		if not TowerHand.arrival.is_empty() and (game.selector.page == "arrive" or game.selector.arriving):
			game.flights.hand_veil_set(0.0)
			game.flights.arrive_camera(delta, want)
		elif game.selector.page == "tower" or (game.selector.page == "crew" and game.selector.wants_tower_page()):
			game.flights.hand_camera(delta)      # (the join, the jobs and the hand: up the river, no site yet)
		else:
			game.flights.hand_veil_set(0.0)
		# (the Brisbane fly-over behind the crew page, from when the high open's still eases off)
		var film_on: bool = game.selector.page == "crew" and game.selector.wants_tower_page() and TowerHand.arrival.is_empty() and game._high_done and (game._high == null or game._high_t >= game._high_hold)
		if (film_on or _open_film != null) and OpenFilm.available():
			if _open_film == null:
				_open_film = OpenFilm.new()
			if not _open_film.update(game, delta, film_on):
				_open_film = null
	else:
		game.flights.hand_veil_set(0.0)
	# The deck view shifts up into the top part of the screen as the band opens
	# (on the equipment tour, by how far off the thing it's looking at is)
	game.camera.v_offset = -0.34 * split_e * float(game._tour.get("look_d", game.camera.position.distance_to(game.cam_focus))) * tan(deg_to_rad(game.camera.fov * 0.5))
	_menu_shift = move_toward(_menu_shift, 1.0 if game.phase == "select" else 0.0, delta * 1.6)
	game.camera.h_offset = 0.0
	game.menu_tower.menu_frame_crew(delta)
	game.camera.h_offset += _erect_shift(delta)   # (after the menu's own slide, which sets it outright)
	game.menu_tower.update_menu_floors(delta)
	game.slab_end.update_photo()
	game.close_ups.update_band(delta, down, mid, split_e)
	# Shake is a smooth low wobble, capped, and can be turned off with F2
	var w: float = game.line.wear if game.line and game.line.fail_i >= 0 and game.line.pumping else 0.0
	var s_amt := minf(0.22, game.shake * 0.22 + w * w * 0.05) if game.shake_on else 0.0
	if s_amt > 0.0:
		var t := game.phase_t
		game.camera.position += Vector3(sin(t * 9.1 + 0.3) + 0.5 * sin(t * 17.3), sin(t * 8.3 + 1.7) + 0.5 * sin(t * 15.1 + 0.4), sin(t * 7.7 + 2.9)) * s_amt * 0.6

	# Picture-in-picture: close-ups of hands at work first (a clamp being
	# remade, a pin being driven, a slump test), then anyone off the deck
	var views: Array = []
	for p in game.humans():
		var f: Vector3 = game.work_focus(p)
		# (the street band already has the street close: no pop-up needed)
		if f.x != INF and not (game._split > 0.5 and game.close_ups.height_group(p) == "street" and game._slump_of(p) == null):
			views.append({"p": p, "focus": f, "close": true})
	# A failing clamp or a blocked pipe halfway up the tower gets its own view,
	# when it's a person who has to go and fix it (a bot's work gets none)
	var pump_op = game.crew.crew.get("pump")
	if game.phase == "pour" and game.line != null and pump_op != null and not pump_op.bot:
		var j: int = game.line.fix_i if game.line.fix_i >= 0 else game.line.fail_i
		var spot := Vector3.INF
		var what := ""
		if j >= 0:
			spot = game.line.clamps[j]["pos"]
			what = "C%d %s" % [j + 1, "BURST" if game.line.burst else ("BLOCKED PIPE" if game.line.job_kind == "block" else ("WEEPING" if game.line.job_kind == "" else "BEING SWAPPED"))]
		elif game.line.blocked and game.line.block_found and game.line.block_s >= 0:
			spot = game.line.clamps[game.line.block_s]["pos"]
			what = "BLOCKED PIPE above C%d" % (game.line.block_s + 1)
		if spot.x != INF:
			var seen := false
			for v in views:
				if (v["focus"] as Vector3).distance_to(spot) < 1.0:
					seen = true
			if not seen:
				views.push_front({"p": null, "focus": spot, "close": true, "label": "%s · %d m up" % [what, int(spot.y)]})
	# (the clamp kit's hand-over: the mate at the racking, then the kit going up the rope. clamp_mate.gd)
	var cm = game.line.get("clamp_mate") if game.phase == "pour" and game.line != null else null
	if cm != null:
		var cv: Array = cm.view()
		if not cv.is_empty():
			views.push_front({"p": null, "focus": cv[0], "close": true, "label": cv[1]})
	# (a jacking climb day: the cylinders while they stroke, for anyone playing. jack_climb.gd)
	if game.phase == "mastclimb" and game.mast != null and game.mast.get("jack") and not game.humans().is_empty():
		var jv: Dictionary = JackClimb.view(game.mast)
		if not jv.is_empty():
			views.push_front({"p": null, "focus": jv["focus"], "close": true, "label": jv["label"], "eye": jv["eye"], "big": 1.5})
	if game.autotest and game.crew.humans().is_empty():
		away.clear()
	for p in away:
		var already := false
		for v in views:
			if v["p"] == p:
				already = true
		if not already:
			views.append({"p": p, "focus": p.position + Vector3(0, 1.2, 0), "close": false})
	# Each close-up is a zoom-in that pops up over the spot where the work is,
	# in whichever view shows it (the deck view, or the street band when
	# split), sized to the screen, kept inside that view and clear of the
	# others and of the pump. Anyone off the screen gets a small view in the
	# deck view's bottom right corner instead.
	var vs: Vector2 = game.get_viewport().get_visible_rect().size
	var ph := clampf(vs.y * 0.2, 120.0, 230.0)
	var taken: Array = []
	# (a fault's call-out on the kit round the screen is never covered)
	if game.hud.assembly_on and game.hud.assembly.fault_rect.has_area():
		taken.append(game.hud.assembly.fault_rect.grow(40.0))
	var pump_spot := game.close_ups.pop_spot(game.line.PUMP_POS + Vector3(0, 1.5, 0), true) if game.line != null else {}
	if not pump_spot.is_empty() and pump_spot["seen"]:
		taken.append(Rect2(pump_spot["pt"] - Vector2(110, 90), Vector2(220, 170)))
	# (and never over the people themselves: the slump close-up sat on P1. Round 6)
	for hp in game.humans():
		var head: Vector3 = (hp as Node3D).global_position + Vector3(0, 1.0, 0)
		if not game.camera.is_position_behind(head):
			taken.append(Rect2(game.camera.unproject_position(head) - Vector2(80, 130), Vector2(160, 220)))
		# (and their prompt pills, either side of the body)
		if hp.has_method("cue_screen_rects"):
			for cr in hp.cue_screen_rects(game.camera):
				taken.append(cr)
	var corner_x := vs.x - 16.0
	for i in game.insets.size():
		var inset: Dictionary = game.insets[i]
		var box: SubViewportContainer = inset["box"]
		box.visible = i < views.size() and not game.skyline and game.phase != "roles" and game.phase != "select"
		var guide = inset["guide"]
		guide.visible = false
		if not box.visible:
			inset["key"] = null
			continue
		var v: Dictionary = views[i]
		var slump_view: bool = v["close"] and game._slump_of(v["p"]) != null
		# (the slump test reads cone, tape and slump off the picture, so it gets the big box:
		# cloud critics 1 Jan found the 1.2x one too small to read the tape from the couch)
		var sz := Vector2(ph * 1.6, ph) * (SLUMP_BIG if slump_view else float(v.get("big", 1.0)))
		var r := Rect2()
		if v["close"]:
			var street: bool = (v["focus"] as Vector3).y < 2.5 if v["p"] == null else game.close_ups.height_group(v["p"]) == "street"
			var spot := game.close_ups.pop_spot(v["focus"], street)
			var region: Rect2 = spot["region"]
			var gh := 0.0
			if slump_view:
				var sl = game._slump_of(v["p"])
				guide.steps = game.line.slump.GUIDE.map(func(g): return g[1])
				guide.at = game.line.slump.guide_index(sl)
				guide.text = game.line.slump.guide_text(sl)
				guide.accent = UI.ROLE.get(v["p"].role, Color.WHITE)
			# (a short view: the zoom-in shrinks to fit inside it)
			for pass_i in 2:
				gh = guide.fit(sz.x) if slump_view else 0.0
				var k := minf(1.0, minf(region.size.y / (sz.y + gh), region.size.x / sz.x))
				if k >= 0.999:
					break
				sz *= k
			var whole := game.close_ups.place_pop(spot["pt"], Vector2(sz.x, sz.y + gh), region, taken)
			taken.append(whole)
			r = Rect2(whole.position + Vector2(0, gh), sz)
			if slump_view:
				guide.position = whole.position
				guide.visible = true
		else:
			sz = Vector2(ph * 1.3, ph * 0.8)
			var bottom := vs.y - 16.0 - game._band_h
			r = Rect2(Vector2(corner_x - sz.x, bottom - sz.y), sz)
			corner_x -= sz.x + 14.0
			taken.append(r)
		box.set_anchors_preset(Control.PRESET_TOP_LEFT)
		box.position = r.position
		box.size = r.size
		(inset["badge"] as Control).position = Vector2(6, sz.y - 76)
		inset["badge"].max_w = sz.x - 12.0
		var p = v["p"]
		var cam: Camera3D = inset["cam"]
		var target: Vector3 = v["focus"]
		var eye: Vector3
		var lab: Label = inset["label"]
		# Close-ups leave out the floating labels and glyphs (layer 2); the
		# small views of someone off screen keep the name tags but not the
		# button glyphs (layer 4), which are sized for the main camera and
		# would fill the view: the badge in the corner shows the button
		cam.cull_mask = (1 | Main.CLOSE_ONLY) if v["close"] else (0xFFFFF & ~8 & ~Main.CLOSE_ONLY)
		cam.fov = 42.0 if v["close"] else 55.0
		if v["close"]:
			# Look at the work from outside, a couple of metres off
			var out := Vector3(target.x - Main.LAT_X, 0, target.z)
			if out.length() < 0.3:
				out = Vector3(0.3, 0, 1.0)
			eye = target + out.normalized() * 2.4 + Vector3(0, 0.9, 0)
			var sl = game._slump_of(p)
			if sl != null:
				# The slump test: low and side on, cone, tape and all
				eye = game.line.slump.eye(sl)
			elif game.climb.active and game.climb.stage == "pin":
				# Side on to the hammer swing, from the hammer-arm side
				eye = game.climb.close_eye(target, p)
			elif p != null and p.zone == "ladder" and game.line.fix_i >= 0 and game.line.joint_near(p) == game.line.fix_i:
				# A clamp job: further out and off to the side, the wedge side of the clamp
				# square on and the worker's hammer arm beside it, not their face (John, 4 Dec)
				eye = target + Vector3(-0.85, 0.7, 1.4)
			elif p != null and p.zone == "ladder":
				eye = target + Vector3(-0.5, 0.45, 1.6)
			elif p != null and p.zone == "ground":
				eye = target + Vector3(-0.3, 1.1, 1.9)
			if v.has("eye"):
				eye = v["eye"]
			lab.text = v.get("label", game.assembly.who(p) if p != null else "")
			if sl != null:
				lab.text = game.line.slump.caption(sl)
		else:
			eye = target + Vector3(-4.0, 8.5, -9.0)
			if p.zone == "hoist":
				eye = target + Vector3(6.0, 3.0, 7.0)
			if p.zone == "ladder":
				eye = target + Vector3(6.5, 1.0, 5.5)
			var where := {"ladder": "  ·  %d m up" % int(p.position.y), "hoist": "  ·  %d m" % int(p.position.y)}
			lab.text = game.assembly.who(p) + where.get(p.zone, "")
		# The name chip wraps rather than running off the side of the box
		var cap_w := sz.x - 44.0
		var cap_font: Font = lab.get_theme_font("font")
		if cap_font.get_string_size(lab.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x > cap_w:
			lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lab.custom_minimum_size.x = cap_w
		else:
			lab.autowrap_mode = TextServer.AUTOWRAP_OFF
			lab.custom_minimum_size.x = 0.0
		(inset["chip_node"] as Control).reset_size()
		# (the slump test's guide strip on top says it all: no name chip)
		(inset["chip_node"] as Control).visible = not slump_view
		# Framed in the colour of the job it's watching (the pump operator's colour, who fixes it, for a
		# failing clamp or pipe)
		var role_col: Color = UI.ROLE.get(p.role, Color.WHITE) if p != null else UI.ROLE["pump"]
		# (only when it changes: setting a style box re-lays its panel out)
		if (inset["frame"] as StyleBoxFlat).border_color != role_col:
			(inset["frame"] as StyleBoxFlat).border_color = role_col
		if (inset["chip"] as StyleBoxFlat).bg_color != role_col:
			(inset["chip"] as StyleBoxFlat).bg_color = role_col
		(inset["icon"] as TextureRect).texture = Icons.texture(p.role if p != null else "pump", 64)
		# The player's own button cue, for timing what they see in here
		var badge = inset["badge"]
		badge.dot_color = role_col
		# (every button they have, stacked: the truck hand's A, X and B)
		var list: Array = []
		if p != null and (not p.bot or _bot_badges):
			for cu in p.cues:
				var one: Array = (cu as Array).duplicate()
				if slump_view and list.is_empty() and p.cues.size() == 1:
					one[1] = ""   # (just the button: the guide strip says the step. Not at the call: A is "use it", one of three)
				list.append(one)
		badge.show_cues(list)
		var key := str(v["close"]) + str(p)
		if game.climb.active and game.climb.stage == "pin" and v["close"]:
			key += game.climb.cut_key(p)   # cut to the new angle when the job changes
		if v["close"] and game._slump_of(p) != null:
			key += "slump" + str(game.line.slump.step_of(game._slump_of(p)) in ["measure", "done"])
		if inset.get("key") != key or cam.position.distance_to(eye) > 20.0:
			cam.position = eye
		else:
			cam.position = cam.position.lerp(eye, minf(1.0, delta * 4.0))
		inset["key"] = key
		cam.look_at(target, Vector3.UP)
		# Close-ups clip away only what's right at the lens (a hard hat going
		# past); the tower, the riser or the hoist in front of the work get the
		# soft see-through circle round it instead (_update_see_through)
		cam.near = clampf(cam.position.distance_to(target) - 1.2, 0.05, 1.4) if v["close"] else 0.05
		if v["close"] and game._slump_of(p) != null:
			cam.near = 0.3   # (nothing in the way: the whole plate's in shot)
		if v["close"]:
			if p != null and p.zone == "ladder" and game.line.fix_i >= 0 and game.line.joint_near(p) == game.line.fix_i:
				# (a clamp swap: the riser pipe the clamp's on is the work too, so the cut starts in
				# front of it instead of dotting it grey. John, 4 Dec)
				game._close_targets.append(target + (cam.position - target).normalized() * 0.9)
			else:
				game._close_targets.append(target)
	game.close_ups.update_gauge_pop()


## On an erection day the day's checklist and the step card fill the right of the screen, and the crew
## working the joint ended up under them, their "YOUR TURN" and "WAITING ON" words printed through
## the list (round 6 sp_install_joint, sp_install_adaptor). The view slides right a little so the work
## sits left of the list: a sideways shift of the picture, the camera's angle unchanged.
var _erect_k := 0.0
const ERECT_SHIFT := 0.08     # of the screen's width
func _erect_shift(delta: float) -> float:
	var on: bool = game.phase == "mastclimb" and game.hud.assembly_on and game.mast != null \
		and game.mast.get_script() != null and String(game.mast.get_script().resource_path).ends_with("mast_erect.gd")
	_erect_k = move_toward(_erect_k, 1.0 if on else 0.0, delta * 1.5)
	if _erect_k <= 0.0:
		return 0.0
	var vs: Vector2 = game.get_viewport().get_visible_rect().size
	var d: float = game.camera.global_position.distance_to(game.cam_focus)
	var half_w: float = d * tan(deg_to_rad(game.camera.fov * 0.5)) * vs.x / maxf(1.0, vs.y)
	return ERECT_SHIFT * 2.0 * half_w * smoothstep(0.0, 1.0, _erect_k)
