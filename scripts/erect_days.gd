extends RefCounted

## The kit going up, moved out of main.gd: the climb kit, the end of an
## erect, mast or climb day, the heights those days work to, and the water
## tower tutorial's free-standing mast and column. `game` is the game (main.gd).

const Main := preload("res://scripts/main.gd")
const F := preload("res://scripts/factory.gd")
const SpireSite := preload("res://scripts/spire_site.gd")
const ZBoom := preload("res://scripts/zboom.gd")

var game: Main


func _init(main: Main) -> void:
	game = main


## Climb day: the truck hand (slinging, dogging) and the pump operator
## (rigging up the tower) harness up.
func climb_kit(on: bool) -> void:
	F.kit(game.crew.crew["line"].model, "dogman", on)
	F.kit(game.crew.crew["pump"].model, "rigger", on)
	if not on:
		for role in ["line", "pump"]:
			F.kit(game.crew.crew[role].model, role)


func on_erect_done() -> void:
	game.mast = game._mast_keep
	if game.tutorial:
		tut_column(Main.TUT_COL, false, true)
		game.head.position = Vector3(Main.LAT_X, Main.TUT_COL + 0.62, 0)
		game.line.rebuild_riser()
		game._set_phase("columns")
		return
	game.spire_col_force = -1.0
	game.spire_col_bare = false
	game.spire_col_nest = 0
	game.spire_col_fix = 2
	game.site_build.spire_tower(game.level_y(game.k + 1) - 0.3, game.spire_mast_head(game.k))
	game.line.rebuild_riser()
	game._set_phase("columns")


## The erection day's site (mast_erect.gd): where the column stands, and the head's height once it's up.
func erect_foot() -> Vector3:
	if game.tutorial:
		return Vector3(Main.LAT_X, 0, 0)
	var m := SpireSite.mast_xz()
	return Vector3(m.x, game.spire_foot_y(0), m.y)


func erect_head_y() -> float:
	return Main.TUT_COL + 0.62 if game.tutorial else game.spire_mast_head(0)


## ...how high the crane carries a load to clear everything.
func erect_clear_y() -> float:
	return (Main.TUT_COL + 0.62 if game.tutorial else maxf(game.spire_head_y(game.k), game.spire_mast_head(0))) + 6.0


## ...and this much of the column stood so far (`bare`: nothing on its top yet).
func erect_column(stood: float, bare: bool) -> void:
	if game.tutorial:
		tut_column(stood, bare, false)
		return
	var f := game.spire_foot_y(0)
	game.spire_col_force = stood
	game.spire_col_bare = bare
	game.site_build.spire_column(f + stood + 0.62, f, game.spire_wedge_y(0), game.spire_col_fix >= 1, game.spire_col_fix >= 2)


## ...and the deck the day's worked from (Spire: the podium's roof; the column's foot is a floor under it).
func erect_deck_y() -> float:
	return 0.0 if game.tutorial else game.level_y(0)


func tut_free_mast() -> void:
	game.lattice.visible = false
	for d in game.head_deco:
		d.visible = false
	ZBoom.paint_turret(game.yaw_node, true)   # (SCP's white, not the tower kit's yellow)
	tut_column(Main.TUT_COL, false, true)
	game.head.position = Vector3(Main.LAT_X, Main.TUT_COL + 0.62, 0)


## `length` of it stood (0: none yet); `bare`: no platform or adaptor on top; `base`: on its X base, held down.
func tut_column(length: float, bare: bool, base: bool) -> void:
	if game._tut_col == null:
		game._tut_col = Node3D.new()
		game._tut_col.name = "TutColumn"
		game._tut_col.position = Vector3(Main.LAT_X, 0, 0)
		game.add_child(game._tut_col)
	for c in game._tut_col.get_children():
		c.queue_free()
	game._tut_col_len = length
	if base:
		game._tut_col.add_child(ZBoom.xbase())
		game._tut_col.add_child(ZBoom.xbase_hold(4))
	if length < 0.05:
		return
	var white := F.color_mat(Color("eceeed"))
	var red := F.color_mat(Color("d3202f"))
	var rail := F.color_mat(Color("e3e5e2"))
	var galv := F.color_mat(Color("b4bcc1"))
	game._tut_col.add_child(F.box(Vector3(1.0, length, 1.0), white, Vector3(0, length * 0.5, 0)))
	for sx in [-0.16, 0.16]:
		game._tut_col.add_child(F.box(Vector3(0.05, 0.3, 0.22), red, Vector3(sx, length + 0.15, 0)))
	var py := -100.0
	if not bare:
		game._tut_col.add_child(F.box(Vector3(1.2, 0.26, 1.2), white, Vector3(0, length + 0.13, 0)))
		for sx in [-0.42, 0.42]:
			for sz in [-0.42, 0.42]:
				game._tut_col.add_child(F.box(Vector3(0.1, 0.32, 0.24), red, Vector3(sx, length + 0.42, sz)))
		# (the work platform round the top, flush with it as on unit 531)
		py = length - 1.15
		var w := 2.5
		game._tut_col.add_child(F.box(Vector3(w, 0.08, w), rail, Vector3(0.25, py, 0)))
		for side in 4:
			var along := Vector3(w, 0.06, 0.06) if side < 2 else Vector3(0.06, 0.06, w)
			var at := Vector3(0.25, 0, (w * 0.5) * (1.0 if side == 0 else -1.0)) if side < 2 else Vector3(0.25 + (w * 0.5) * (1.0 if side == 2 else -1.0), 0, 0)
			for hy in [0.55, 1.1]:
				game._tut_col.add_child(F.box(along, rail, at + Vector3(0, py + hy, 0)))
		for cx in [-1.0, 1.0]:
			for cz in [-1.0, 1.0]:
				game._tut_col.add_child(F.box(Vector3(0.06, 1.1, 0.06), rail, Vector3(0.25 + cx * w * 0.5, py + 0.55, cz * w * 0.5)))
		# (the ladder's cage, from 2.5 m up to the platform)
		var lx := 0.5 + 0.27
		var hy2 := 2.5
		while hy2 < py - 0.3:
			game._tut_col.add_child(F.box(Vector3(0.05, 0.05, 0.84), galv, Vector3(lx + 0.72, hy2, 0.12)))
			for sz in [-0.42, 0.42]:
				game._tut_col.add_child(F.box(Vector3(0.72, 0.05, 0.05), galv, Vector3(lx + 0.36, hy2, 0.12 + sz)))
			hy2 += 0.9
		for sz in [-0.42, 0.0, 0.42]:
			game._tut_col.add_child(F.box(Vector3(0.04, py - 2.5, 0.04), galv, Vector3(lx + 0.72 if sz == 0.0 else lx + 0.36, 2.5 + (py - 2.5) * 0.5, 0.12 + sz)))
	ZBoom.dress_column(game._tut_col, length, 0.5, 1.0, 1.0, "531", py, 0.12, false, not bare or length > Main.TUT_COL - 0.1)


func on_mast_done() -> void:
	game.site_build.spire_tower(game.level_y(game.k + 1) - 0.3, game.spire_mast_head(game.k))
	game.line.rebuild_riser()
	game._start_inspect()


func on_climb_done() -> void:
	climb_kit(false)
	game.climb_notes["unclipped"] += game.climb.unclipped
	game.climb_notes["wind"] += game.climb.wind_misses
	game.line.rebuild_riser()
	game.hud.toast("Boom's up %d section%s. Riser extended." % [game.sections_per_climb(), "" if game.sections_per_climb() == 1 else "s"], 2.0)
	game._start_inspect()
