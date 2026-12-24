extends RefCounted

## Building the site, moved out of main.gd: the world round it, the rain, the
## site and its stations, the deck walkway, the boom tower (Riverlight) or the
## climbing column in its penetration (Spire), and the boom on top.
## `game` is the game (main.gd); everything else it reads lives there.

const Main := preload("res://scripts/main.gd")
const UI := preload("res://scripts/ui.gd")
const Settings := preload("res://scripts/settings.gd")
const F := preload("res://scripts/factory.gd")
const PourScript := preload("res://scripts/pour.gd")
const ClimbScript := preload("res://scripts/climb.gd")
const LineScript := preload("res://scripts/line.gd")
const OpsScript := preload("res://scripts/ops.gd")
const Surrounds := preload("res://scripts/surrounds.gd")
const Yard := preload("res://scripts/yard.gd")
const GroundRoute := preload("res://scripts/ground_route.gd")
const WestWing := preload("res://scripts/west_wing.gd")
const RiverlightDeck := preload("res://scripts/riverlight_deck.gd")
const RiverlightWrap := preload("res://scripts/riverlight_wrap.gd")
const StairTower := preload("res://scripts/stair_tower.gd")
const TowerLadder := preload("res://scripts/tower_ladder.gd")
const SpireSite := preload("res://scripts/spire_site.gd")
const SpireScaffold := preload("res://scripts/spire_scaffold.gd")
const SpireBoxOut := preload("res://scripts/spire_boxout.gd")
const ZBoom := preload("res://scripts/zboom.gd")
const RS850 := preload("res://scripts/rs850.gd")
const SchwingBoom := preload("res://scripts/schwing_boom.gd")
const SchwingMast := preload("res://scripts/schwing_mast.gd")
const HEAD_TARGET := 9.5
## Riverlight's boom, picked by the reach the job needs (John, 12 Dec: "give it a boom based on reach
## required"): the east wing's far corner is 39.1 m from the boom's slew centre, past every published
## four-arm separate boom (Putzmeister MXR 35-4 35 m, Schwing SPB 35 34.7 m), so it's Putzmeister's
## MX 43/47Z, 42.09 m horizontal reach (putzmeister.com product 254). Its arm lengths aren't published:
## Spire's MXR arms (zboom.gd) stretched to that reach.
const RL_MODEL := "MX 43/47Z"
## ...and the hoist stands off the tank on the street.
const TUT_HOIST_Z := 8.4
## Which job works at each station: its spot and name are in that job's colour.
const STATION_ROLE := {"boom": "boom", "dogman": "boom", "screed": "screed", "poker": "poker", "tag": "poker", "tag2": "hose",
	"rigger": "pump", "ladder": "pump", "ladder_g": "pump", "pinsets": "line", "bay": "line", "panel": "pump",
	"spares": "pump", "haul": "line", "rack": "pump", "rig0": "pump", "rig1": "pump", "rig2": "pump",
	"rig3": "pump", "pins": "line", "sling": "line", "bin": "boom", "hose": "hose", "van": "screed"}
## Their near ends, building side: A beside the hoist, clear of its gate and the climb day's laydown;
## B at the pump end of the pad against the other wing, clear of the trucks' lane
const STAIRS_AT := Vector2(-3.6, 3.95)
const STAIRS_B_AT := Vector2(29.0, 3.65)

var game: Main
var _col_bare := false
var _col_nest := 0
var _fix_at := Vector4.INF


func _init(main: Main) -> void:
	game = main


func build_world() -> void:
	# The real place: the river, the park, the neighbours, Bulimba over the
	# water, the CBD and the Gateway Bridge (scripts/surrounds.gd)
	if game.spire:
		# Spire: the Blender model round the tower (streets, neighbours, the cathedral, the podium on site)
		game._spire_world = SpireSite.build_world(game)
		game.level_kit.podium_face(0)
		game.yard = Node3D.new()
		game.yard.name = "Yard"
		game.add_child(game.yard)
		_build_rain()
		return
	var world := Node3D.new()
	world.name = "Surrounds"
	world.position = -Main.REAL_ORIGIN
	game.add_child(world)
	game._spire_world = world      # (Riverlight's surroundings too: its fly-in film stands in for them, FlyFilm.site)
	Surrounds.build(world)
	# The site set-up: sheds, fencing, skips, laydown (scripts/yard.gd)
	game.yard = Node3D.new()
	game.yard.name = "Yard"
	game.add_child(game.yard)
	Yard.build(game.yard)
	# Site hardstand around the pump and truck bay, north of the west wing,
	# and into the notch at the boom tower's foot
	var hard := F.color_mat(Color("8f908c"))
	# (kept in _hardstand: it turns to lawn at the handover)
	game._hardstand.append(F.box(Vector3(26.5, 0.06, 11.3), hard, Vector3(21.75, 0.03, 7.35), false))
	game._hardstand.append(F.box(Vector3(Main.NOTCH_E - 8.4, 0.06, 2.9), hard, Vector3((Main.NOTCH_E + 8.4) * 0.5, 0.03, 0.25), false))
	# Tyre tracks where the trucks back in at 45 degrees (the washout runs
	# under the grates: ops.gd), and a kerb on the street each side of the gate
	var track := F.color_mat(Color("7c7e7b"))
	for across in [-2.55, -0.65, 0.65, 2.55]:
		var tk := F.box(Vector3(3.2, 0.01, 0.45), track, LineScript.pf(8.6, across, 0.065), false)
		tk.rotation.y = LineScript.PUMP_YAW
		game._hardstand.append(tk)
	for h in game._hardstand:
		game.add_child(h)
	var kerb := F.color_mat(Color("c8c4ba"))
	game.add_child(F.box(Vector3(Yard.GATE.x - 8.5, 0.15, 0.3), kerb, Vector3((Yard.GATE.x + 8.5) * 0.5, 0.075, 13.05), false))
	game.add_child(F.box(Vector3(35.0 - Yard.GATE.y, 0.15, 0.3), kerb, Vector3((35.0 + Yard.GATE.y) * 0.5, 0.075, 13.05), false))

	_build_rain()


func _build_rain() -> void:
	game.rain = CPUParticles3D.new()
	game.rain.amount = 700
	game.rain.lifetime = 0.9
	game.rain.emitting = false
	game.rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	game.rain.emission_box_extents = Vector3(30, 0.5, 26)
	game.rain.direction = Vector3(0.15, -1, 0)
	game.rain.spread = 4.0
	game.rain.initial_velocity_min = 18.0
	game.rain.initial_velocity_max = 22.0
	game.rain.gravity = Vector3(0, -10, 0)
	var rm := BoxMesh.new()
	rm.size = Vector3(0.02, 0.5, 0.02)
	rm.material = F.flat_mat(Color(0.75, 0.82, 0.92, 0.6))
	game.rain.mesh = rm
	game.rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.add_child(game.rain)
	game.daylight.build_weather_fx()


## Spire: the frame. The players' slab is pour A (the Ann St side of the joint): the pour grid is its
## box in the game's frame, the boom tower stands at its Ann St face, and the deck sits on the podium.
func use_spire_frame() -> void:
	if not SpireSite.setup():
		game.spire = false
		game.site = "riverlight"
		return
	game.FH = float(SpireSite.d["tower_ftf_m"])
	game.base_y = SpireSite.top_y(0) - game.FH
	var a := SpireSite.poly("A")
	var bb := Rect2(a[0], Vector2.ZERO)
	for p in a:
		bb = bb.expand(p)
	game.BW = bb.size.x + 0.6
	game.BD = bb.size.y + 0.6
	game.SC = Vector3(bb.get_center().x, 0, bb.get_center().y)
	# The hoist: where Spire's stood is unknown (John), so it's on the Ann St face along from the
	# ladder tower, as Riverlight's is: on the footpath outside the podium's edge, with a landing
	# across to the scaffold
	game.hoist_x = Main.HOIST_X
	var front := SpireSite.front_z(game.hoist_x)
	game.HOIST_Z = maxf(front + 2.4, maxf(SpireSite.face_z(game.hoist_x - 1.2), SpireSite.face_z(game.hoist_x + 0.6)) + 1.15)
	game.hoist_off = game.HOIST_Z - front
	game.cam_yaw = SpireSite.cam_yaw()


## The street set-up: Riverlight's yard, or Spire's kerbside work zone on Ann St (line.gd use_site).
## The ground stations that belong to the pump move with it.
func use_street() -> void:
	var rigs: Array[Vector2] = []
	for i in 4:
		rigs.append(LineScript.in_pf(game.GROUND_STATIONS["rig%d" % i]["pos"]))
	if game.spire:
		# (the podium's real face where the riser and the stairs stand: its slabs come out past the boundary line there)
		var wall := maxf(SpireSite.boundary_z(Main.LAT_X), SpireSite.podium_z(Main.LAT_X - 2.0, Main.LAT_X + 2.4) + 0.05)
		LineScript.use_site(true, wall, game.base_y, SpireSite.front_z(Main.LAT_X) + 0.3 - (wall + 0.3), SpireSite.mast_xz())
		if game.schwing_kit():
			# (the octagon has no V for the line to sit in: it's on holders off the flat)
			LineScript.RISER.x = SpireSite.mast_xz().x + SchwingMast.PIPE_OUT
			LineScript.PIPE_IN.x = LineScript.RISER.x
	else:
		LineScript.use_site(false)
	OpsScript.use_site(game.spire)
	if not game.spire:
		return
	for i in 4:
		game.GROUND_STATIONS["rig%d" % i]["pos"] = LineScript.pf(rigs[i].x, rigs[i].y)
	game.GROUND_STATIONS["bay"]["pos"] = LineScript.pf(3.9, 2.3)
	game.GROUND_STATIONS["panel"]["pos"] = LineScript.pf(1.2, 2.0)
	for key in ["spares", "rack"]:
		game.GROUND_STATIONS[key]["pos"] = LineScript.RACKING + Vector3(1.5, 0, 0)
	game.GROUND_STATIONS["pins"]["pos"] = LineScript.RACKING + Vector3(-1.5, 0, 0)
	game.GROUND_STATIONS["sling"]["pos"] = Vector3(4.6, 0, 4.2)
	game.GROUND_STATIONS["ladder_g"]["pos"] = LineScript.LADDER_FOOT
	game.GROUND_STATIONS["ladder_g"]["label"] = "STAIRS" if LineScript.STAIRS else "LADDER"
	game.GROUND_STATIONS["haul"]["pos"] = LineScript.HAUL + Vector3(-0.8, 0, 0.8)
	if LineScript.STACK:
		# (in the passage into the podium, beside the ladder's foot)
		game.GROUND_STATIONS["haul"]["pos"] = Vector3(LineScript.LADDER_FOOT.x + 1.25, 0, LineScript.LADDER_FOOT.z - 0.45)
	game.GROUND_STATIONS["van"]["pos"] = Vector3(31.5, 0, 0.9)


func spire_tower(deck: float, head_y: float, lvl := -1) -> void:
	game.lattice.visible = false
	var m := SpireSite.mast_xz()
	game.head.position = Vector3(m.x, head_y, m.y)
	if lvl < 0:
		lvl = game.k
	spire_column(head_y, game.spire_foot_y(lvl), game.spire_wedge_y(lvl), true, true, lvl)


## The column alone, its head at `head_y` (the boom may be off it), with its feet on the slab at
## `foot_y` if `feet` and its wedges and plates in if `wedged`.
func spire_column(head_y: float, foot_y: float, wedge_y: float, feet := true, wedged := true, lvl := -1) -> void:
	var m := SpireSite.mast_xz()
	if lvl < 0:
		lvl = game.k
	var top := head_y - 0.62               # the column's top (the adaptor and the pedestal over it)
	var length := game.spire_mast_head(lvl) - 0.62 - game.spire_foot_y(lvl)
	if game.spire_col_force >= 0.0:
		length = maxf(0.01, game.spire_col_force)
	if game._spire_mast == null:
		game._spire_mast = Node3D.new()
		game._spire_mast.name = "BoomMast"
		game.add_child(game._spire_mast)
		game._spire_fixings = Node3D.new()
		game._spire_fixings.name = "MastFixings"
		game.add_child(game._spire_fixings)
		game._spire_pen_rail = _pen_rail()
		game.rig.add_child(game._spire_pen_rail)
	var bare := game.spire_col_force >= 0.0 and game.spire_col_bare
	var nest := game.spire_col_nest if bare else 0
	if absf(length - game._col_len) > 0.005 or bare != _col_bare or nest != _col_nest:
		game._col_len = length
		_col_bare = bare
		_col_nest = nest
		_build_column(length, bare)
	game._spire_mast.visible = length > 0.05
	game._spire_mast.position = Vector3(m.x, top - game._col_len, m.y)
	game._spire_fixings.position = Vector3(m.x, 0, m.y)
	_set_fixings(foot_y, wedge_y, top - game._col_len, feet, wedged and not game.spire_free(lvl), game.spire_free(lvl))
	# (no deck round it yet while it's being stood on the roof)
	game._spire_pen_rail.visible = game.spire_col_force < 0.0


## The adaptor plate off the column's top, for the crane to lift (mast_climb.gd), and back on it.
func spire_adaptor() -> Node3D:
	var a: Node3D = game._spire_mast.get_node("Adaptor")
	var at := a.global_transform
	game._spire_mast.remove_child(a)
	game.add_child(a)
	# (its origin moved up to the plate itself, so the crane carries it by its middle)
	var off := Vector3(0, game._col_len + 0.13, 0)
	for c in a.get_children():
		c.position -= off
	a.global_transform = at
	a.global_position += off
	return a


func spire_adaptor_home(a: Node3D) -> void:
	if a == null:
		return
	game.remove_child(a)
	game._spire_mast.add_child(a)
	a.transform = Transform3D.IDENTITY
	for c in a.get_children():
		c.position += Vector3(0, game._col_len + 0.13, 0)


## The column, `length` long from its feet to its top: square sections pinned at the joints, the corner
## angles, the work platform and the adaptor plate at the top (with the boom pin ears, red), the two red
## lifting lugs under it, and the ladder's cage over the deck. Built along +y from 0.
func _build_column(length: float, bare := false) -> void:
	for c in game._spire_mast.get_children():
		# (out of the tree now: a queued "Adaptor" would still hold the name, and a second build in the
		# same frame would get an auto-renamed one that spire_adaptor() can't find)
		game._spire_mast.remove_child(c)
		c.queue_free()
	if game.schwing_kit():
		SchwingMast.dress(game._spire_mast, length, bare)
		if not bare:
			_ladder_cage(length - 1.15)
		return
	if bare:
		# (a section or two stood, nothing on top yet: mast_erect.gd)
		game._spire_mast.add_child(RS850.shaft(length, SpireSite.COLUMN * 0.5, F.color_mat(RS850.WHITE)))
		for sx in [-0.16, 0.16]:
			game._spire_mast.add_child(F.box(Vector3(0.05, 0.3, 0.22), F.color_mat(Color("d3202f")), Vector3(sx, length + 0.15, 0)))
		ZBoom.dress_column(game._spire_mast, length, SpireSite.COLUMN * 0.5, 1.0, 1.0, "532", -100.0, true, _col_nest > 0)
		if _col_nest > 0:
			_nest_platform(length - 1.15, _col_nest > 1)
		return
	var cream := F.color_mat(Color("eceeed"))       # (SCP white, as unit 531: John's photos, 24 Nov)
	var red := F.color_mat(Color("d3202f"))
	var grate := F.color_mat(Color("e3e5e2"))
	var galv := F.color_mat(Color("b4bcc1"))
	var rail := F.color_mat(Color("e3e5e2"))
	var h := SpireSite.COLUMN * 0.5
	game._spire_mast.add_child(RS850.shaft(length, h, cream))
	# The top: the two lifting lugs (under the adaptor), the adaptor plate with its red pin ears
	var lugs := Node3D.new()
	lugs.name = "Lugs"
	for i in 2:
		var sx: float = [-0.16, 0.16][i]
		lugs.add_child(F.box(Vector3(0.05, 0.3, 0.22), red, Vector3(sx, length + 0.15, 0)))
		# (numbered, not just red: "shackle lifting lugs 1 and 2")
		var num := F.label3d(str(i + 1), 40, Color.WHITE)
		num.no_depth_test = false
		num.position = Vector3(sx * 2.2, length + 0.45, 0)
		lugs.add_child(num)
	game._spire_mast.add_child(lugs)
	var adaptor := Node3D.new()
	adaptor.name = "Adaptor"
	var ad := RS850.adaptor(h)
	ad.position.y = length
	adaptor.add_child(ad)
	game._spire_mast.add_child(adaptor)
	# The work platform round the top, a body's height under it: chequer plate, hand rails, kick boards
	var py := length - 1.15
	var w := 2.5
	game._spire_mast.add_child(F.box(Vector3(w, 0.08, w), grate, Vector3(0.25, py, 0)))
	for side in 4:
		var along := Vector3(w, 0.06, 0.06) if side < 2 else Vector3(0.06, 0.06, w)
		var at := Vector3(0.25, 0, (w * 0.5) * (1.0 if side == 0 else -1.0)) if side < 2 else Vector3(0.25 + (w * 0.5) * (1.0 if side == 2 else -1.0), 0, 0)
		for hy in [0.55, 1.1]:
			game._spire_mast.add_child(F.box(along, rail, at + Vector3(0, py + hy, 0)))
		game._spire_mast.add_child(F.box(Vector3(along.x, 0.15, along.z), F.color_mat(Color("c3c7c6")), at + Vector3(0, py + 0.08, 0)))
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			game._spire_mast.add_child(F.box(Vector3(0.06, 1.1, 0.06), rail, Vector3(0.25 + cx * w * 0.5, py + 0.55, cz * w * 0.5)))
	_ladder_cage(length - 1.15)
	# The name down its street face, the pin holes, the red rail on the line's side
	ZBoom.dress_column(game._spire_mast, length, h, 1.0, 1.0, "532", py, true)


## The ladder's cage on the column: hoops round the climber from a man's height over the wedged deck to
## the platform at `py` (line.gd draws the ladder itself, up the whole stack). The column's base is 3
## floors under that deck.
func _ladder_cage(py: float) -> void:
	var galv := F.color_mat(Color("b4bcc1"))
	var lx := LineScript.LADDER.x + 0.15 - SpireSite.mast_xz().x
	var lz := LineScript.LADDER.z - SpireSite.mast_xz().y
	var hy := 2.0 * game.FH + 2.4
	while hy < py - 0.3:
		game._spire_mast.add_child(F.box(Vector3(0.05, 0.05, 0.84), galv, Vector3(lx + 0.72, hy, lz)))
		for sz in [-0.42, 0.42]:
			game._spire_mast.add_child(F.box(Vector3(0.72, 0.05, 0.05), galv, Vector3(lx + 0.36, hy, lz + sz)))
		hy += 0.9
	for sz in [-0.42, 0.0, 0.42]:
		var run := py - (2.0 * game.FH + 2.4)
		if run > 0.5:
			game._spire_mast.add_child(F.box(Vector3(0.04, run, 0.04), galv, Vector3(lx + 0.72 if sz == 0.0 else lx + 0.36, 2.0 * game.FH + 2.4 + run * 0.5, lz + sz)))


## The crow's nest's platform on the bare column (the erection day): its U, three sides round the column
## with the ladder's side open (that flat side is what it lay on), and with `whole` the last side clicked in.
func _nest_platform(py: float, whole: bool) -> void:
	for n in ZBoom.nest_parts(py, whole):
		game._spire_mast.add_child(n)


## The feet on their pads, and the corner plates and wedges in the opening at the foot slab and at the
## deck above, where it's held. Only rebuilt when the climb's moved them.
func _set_fixings(foot_y: float, wedge_y: float, col_y: float, feet := true, wedged := true, free := false) -> void:
	var seated := absf(col_y - foot_y) < 0.3 and feet
	var want := Vector4(foot_y, wedge_y, (2.0 if free else 1.0) if seated else 0.0, 1.0 if wedged else 0.0)
	if want.is_equal_approx(_fix_at):
		return
	_fix_at = want
	for c in game._spire_fixings.get_children():
		c.queue_free()
	var steel := F.color_mat(Color("6d7178"))
	var wedge := F.mat("yellow")
	var leg_red := F.color_mat(Color("d3202f"))
	var h := SpireSite.COLUMN * 0.5
	if game.schwing_kit():
		# (the octagonal mast: on its cross frame while it free-stands, then held in floor frames, wedged
		# at the top and bottom frames only, its supporting pins on the bottom one. The frames stay in the
		# slabs while the crane has it, their guide rollers round it: mast_climb.gd + schwing_climb.gd)
		if free:
			game._spire_fixings.add_child(SchwingMast.cross_frame())
			game._spire_fixings.get_child(-1).position.y = foot_y
		else:
			SchwingMast.floor_frame(game._spire_fixings, foot_y, wedged, seated)
			if wedge_y - foot_y > game.FH * 1.5:
				SchwingMast.floor_frame(game._spire_fixings, foot_y + game.FH, false)
			SchwingMast.floor_frame(game._spire_fixings, wedge_y, wedged)
		return
	if seated and free:
		# (free-standing: bolted down on its X base, no feet out and no wedges)
		var xb := ZBoom.xbase()
		xb.position.y = foot_y
		game._spire_fixings.add_child(xb)
		var hold := ZBoom.xbase_hold(4)
		hold.position.y = foot_y
		game._spire_fixings.add_child(hold)
		return
	# (the feet come out of the column only where its base is on the foot slab)
	if seated:
		for d in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
			var at := Vector3(d.x * (h + 0.5), foot_y, d.y * (h + 0.5))
			# (a red leg pushed out of each corner, its foot plate down on a round rubber pad: John, 25 Nov)
			game._spire_fixings.add_child(F.cylinder(0.42, 0.09, F.color_mat(Color("1d1f22")), at + Vector3(0, 0.045, 0), 16))
			game._spire_fixings.add_child(F.box(Vector3(0.4, 0.06, 0.4), leg_red, at + Vector3(0, 0.12, 0)))
			game._spire_fixings.add_child(F.box(Vector3(0.16, 0.42, 0.16), leg_red, at + Vector3(0, 0.33, 0)))
			var arm := F.beam(Vector3(d.x * (h - 0.05), foot_y + 0.48, d.y * (h - 0.05)), at + Vector3(0, 0.48, 0), 0.1, leg_red)
			game._spire_fixings.add_child(arm)
	for y in ([foot_y, wedge_y] if wedged else []):
		for d in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
			# (an L of plate round each corner, a wedge driven in down each side of it)
			var c := Vector3(d.x * (h + 0.07), y + 0.05, d.y * (h + 0.07))
			game._spire_fixings.add_child(F.box(Vector3(0.34, 0.1, 0.06), steel, c + Vector3(-d.x * 0.14, 0, 0)))
			game._spire_fixings.add_child(F.box(Vector3(0.06, 0.1, 0.34), steel, c + Vector3(0, 0, -d.y * 0.14)))
			game._spire_fixings.add_child(F.box(Vector3(0.24, 0.34, 0.09), wedge, c + Vector3(-d.x * 0.18, 0.2, 0.06 * d.y)))
			game._spire_fixings.add_child(F.box(Vector3(0.09, 0.34, 0.24), wedge, c + Vector3(0.06 * d.x, 0.2, -d.y * 0.18)))


## The hand rail round the column's opening on the deck, with a gap where the ladder comes up.
func _pen_rail() -> Node3D:
	var n := Node3D.new()
	n.name = "PenetrationRail"
	var op := SpireSite.opening()
	var x0 := op[0].x - 0.2
	var x1 := op[2].x + 0.2
	var z0 := op[0].y - 0.2
	var z1 := op[2].y + 0.2
	var rail := F.mat("yellow")
	var ladder_x := LineScript.LADDER_FOOT.x
	for hy in [0.5, 1.0]:
		n.add_child(F.box(Vector3(x1 - x0, 0.05, 0.05), rail, Vector3((x0 + x1) * 0.5, hy, z0)))
		n.add_child(F.box(Vector3(0.05, 0.05, z1 - z0), rail, Vector3(x0, hy, (z0 + z1) * 0.5)))
		n.add_child(F.box(Vector3(0.05, 0.05, z1 - z0), rail, Vector3(x1, hy, (z0 + z1) * 0.5)))
		# (the street side, open over the ladder's top)
		n.add_child(F.box(Vector3(ladder_x - 0.45 - x0, 0.05, 0.05), rail, Vector3((x0 + ladder_x - 0.45) * 0.5, hy, z1)))
	for p in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x0, z1), Vector2(x1, z1), Vector2(ladder_x - 0.45, z1)]:
		n.add_child(F.box(Vector3(0.06, 1.05, 0.06), rail, Vector3(p.x, 0.52, p.y)))
	for e in [[Vector3(x0, 0.08, z0), Vector3(x1, 0.08, z0)], [Vector3(x0, 0.08, z0), Vector3(x0, 0.08, z1)], [Vector3(x1, 0.08, z0), Vector3(x1, 0.08, z1)]]:
		var a: Vector3 = e[0]
		var b: Vector3 = e[1]
		n.add_child(F.box(Vector3(maxf(0.04, absf(b.x - a.x)), 0.15, maxf(0.04, absf(b.z - a.z))), F.mat("yellow_dark"), (a + b) * 0.5))
	n.add_child(SpireBoxOut.build(op, PourScript.SLAB))
	var sign := F.label3d("PENETRATION · NO POUR", 24, Color("d3202f"))
	sign.position = Vector3((x0 + x1) * 0.5, 1.2, z0)
	sign.pixel_size = 0.006
	n.add_child(sign)
	return n


func _pipe_between(node: Node3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	node.position = (a + b) * 0.5
	node.basis = Basis(Quaternion(Vector3.UP, d.normalized())) * Basis.from_scale(Vector3(1, maxf(0.01, d.length()), 1))


## The water tower keeps the old frame: a 16 x 12 grid round the origin, the
## hoist out on the street.
func use_tut_frame() -> void:
	game.BW = 16.0
	game.BD = 12.0
	game.SC = Vector3.ZERO
	game.HOIST_Z = TUT_HOIST_Z
	if game.pour == null:
		return
	# (the site's already up for Riverlight: move it across)
	game.remove_child(game.pour)
	game.pour.queue_free()
	game._make_pour()
	game.podium.position = Vector3(0, -0.49, 0)
	if game.west_podium != null:
		game.west_podium.visible = false
	game.hoist_mast.position.z = game.HOIST_Z
	game.hoist_cage.position.z = game.HOIST_Z
	(game.stations["hoist_g"]["node"] as Node3D).position.z = game.HOIST_Z + 1.4
	(game.stations["hoist_g"]["node"] as Node3D).position.x = game.hoist_x + 1.6


## Turns the site into the water tower: round rails, the walkway run in to
## the round deck, a round slab.
func tut_site() -> void:
	game.yard.visible = false
	for r in game._rect_rails:
		r.visible = false
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color("ff7a1a")
	ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rr := Main.TUT_R + Main.WALK_GAP + Main.WALK_W
	# The scaffold ring: grating round the slab, rails on its outside
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ri := Main.TUT_R + Main.WALK_GAP
	for k in 64:
		var a0 := TAU * k / 64.0
		var a1 := TAU * (k + 1) / 64.0
		var v := [Vector3(cos(a0) * ri, 0, sin(a0) * ri), Vector3(cos(a0) * rr, 0, sin(a0) * rr), Vector3(cos(a1) * rr, 0, sin(a1) * rr), Vector3(cos(a1) * ri, 0, sin(a1) * ri)]
		for q in [v[0], v[1], v[2], v[0], v[2], v[3]]:
			st.set_normal(Vector3.UP)
			st.add_vertex(q)
	var deck_ring := MeshInstance3D.new()
	deck_ring.mesh = st.commit()
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("8d969e")
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	deck_ring.material_override = gm
	deck_ring.position.y = 0.005
	game.rig.add_child(deck_ring)
	for y in [0.55, 1.08]:
		var ring := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = rr
		rm.bottom_radius = rr
		rm.height = 0.08
		rm.radial_segments = 56
		rm.cap_top = false
		rm.cap_bottom = false
		ring.mesh = rm
		ring.material_override = ring_mat
		ring.position.y = y
		game.rig.add_child(ring)
	for a in 20:
		var ang := TAU * a / 20.0
		game.rig.add_child(F.box(Vector3(0.08, 1.1, 0.08), F.mat("orange"), Vector3(cos(ang) * rr, 0.55, sin(ang) * rr)))
		game.rig.add_child(F.box(Vector3(0.06, game.FH, 0.06), F.mat("steel"), Vector3(cos(ang) * rr, -game.FH * 0.5, sin(ang) * rr)))
	# The walkway out to the boom tower starts at the deck's edge
	game.rig.add_child(F.box(Vector3(1.8, 0.12, 2.2), F.mat("steel"), Vector3(6.6, -0.06, 0)))
	# A landing from the hoist onto the deck
	game.rig.add_child(F.box(Vector3(3.7, 0.12, 4.2), F.mat("steel"), Vector3(-5.25, -0.06, 5.5)))
	game.pour.set_round(Main.TUT_R)
	game.screed.rack_local = Vector3(-4.0, 0, -3.4)


func build_site() -> void:
	game.podium = F.box(Vector3(game.BW + 10, 1.0, game.BD + 10), F.mat("podium"), Vector3(game.SC.x, -0.49, game.SC.z))
	game.add_child(game.podium)
	# The other wing stands on its own ground slab, with a 3 m apron (inside
	# the map's site cut) where ours doesn't already reach: their first deck
	# goes up off it, not off the grass
	var pr := Rect2(game.SC.x - game.BW * 0.5 - 5.0, game.SC.z - game.BD * 0.5 - 5.0, game.BW + 10.0, game.BD + 10.0)
	var ours := PackedVector2Array([pr.position, Vector2(pr.end.x, pr.position.y), pr.end, Vector2(pr.position.x, pr.end.y)])
	var apron: Array = Geometry2D.offset_polygon(PackedVector2Array(Main.OTHER_WING), 3.0, Geometry2D.JOIN_MITER)
	if game.spire:
		game.podium.visible = false      # (Spire's podium is in the site model)
		apron = []
	if not apron.is_empty():
		game.west_podium = Node3D.new()
		game.west_podium.name = "WestPodium"
		for part in Geometry2D.clip_polygons(apron[0], ours):
			game.west_podium.add_child(F.prism(part, -0.99, 1.0, F.mat("podium")))
		game.add_child(game.west_podium)
	game.building = Node3D.new()
	game.add_child(game.building)

	game.rig = Node3D.new()
	game.add_child(game.rig)
	_build_walkway()
	var grate := F.mat("steel")
	if game.spire:
		# the ladder tower's platform, from the scaffold out over the footpath to the ladder, and
		# the hoist's landing
		# (no platform out to a pipe tower any more: the stairs come up through the scaffold)
		var hz := SpireSite.front_z(game.hoist_x) + Main.WALK_GAP + Main.WALK_W
		game.rig.add_child(F.box(Vector3(2.2, 0.12, game.HOIST_Z - 0.7 - hz), grate, Vector3(game.hoist_x, -0.06, (game.HOIST_Z - 0.7 + hz) * 0.5)))
		for sx in [game.hoist_x - 1.1, game.hoist_x + 1.1]:
			for y in [0.55, 1.08]:
				game.rig.add_child(F.box(Vector3(0.06, 0.06, game.HOIST_Z - 0.7 - hz), F.mat("orange"), Vector3(sx, y, (game.HOIST_Z - 0.7 + hz) * 0.5)))
	else:
		game.rig.add_child(F.box(Vector3(3.6, 0.12, 2.2), grate, Vector3(9.3, -0.06, 0)))
		game.rig.add_child(F.box(Vector3(3.7, 0.12, 4.8), grate, Vector3(12.45, -0.06, 0)))
	game.ground_st = Node3D.new()
	game.add_child(game.ground_st)
	for key in Main.DECK_STATIONS:
		var def: Dictionary = Main.DECK_STATIONS[key].duplicate()
		def["pos"] = game.deck_pos(key)
		if game.spire and key == "ladder" and LineScript.STAIRS:
			def["label"] = "STAIRS"
		_make_station(key, def, game.rig, "deck")
	for key in game.GROUND_STATIONS:
		_make_station(key, game.GROUND_STATIONS[key], game.ground_st, "ground")
	(game.stations["hoist_g"]["node"] as Node3D).position.z = game.HOIST_Z + 1.4

	# Formwork deck, rebar and the concrete heightfield
	game._make_pour()

	game.lattice = Node3D.new()
	game.lattice.position = Vector3(Main.LAT_X, 0, 0)
	game.add_child(game.lattice)

	game.head = Node3D.new()
	game.head.position.x = Main.LAT_X
	game.add_child(game.head)
	# The collar and work deck at the tower head, and the slewing turret
	# (tools/blender/towers.py)
	if not game.spire:
		game.head_deco.append(F.prop("BoomCollar", {}, F.TOWERS))
	for d in game.head_deco:
		game.head.add_child(d)
	game.yaw_node = Node3D.new()
	game.head.add_child(game.yaw_node)
	# (Spire's is the Tannery's boom: white, not yellow)
	ZBoom.paint_turret(game.yaw_node, game.spire)
	for side in [1.0, -1.0]:
		var scp := Label3D.new()
		scp.text = Settings.brand("pumper")
		scp.add_to_group("brand_pumper")
		scp.font_size = 96
		scp.pixel_size = 0.009
		scp.modulate = Color("0f1b2d")
		scp.outline_size = 0
		scp.position = Vector3(0, 0.85, 1.12 * side)
		if side < 0:
			scp.rotation.y = PI
		game.yaw_node.add_child(scp)

	game.stream = F.cylinder(0.2, 1.0, F.color_mat(Color("6c6f73")), Vector3.ZERO, 10)
	game.stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.add_child(game.stream)

	# Concreters on the deck, each with a poker vibrator
	for i in 2:
		var n := F.chibi(Color("ff7a1a"), Color("f4f7fa"))
		F.dress(n, F.CrewLook.local(i + 1))
		F.kit(n, "poker")
		var poker := Node3D.new()
		poker.add_child(F.beam(Vector3(0, 0.45, 0.1), Vector3(0, -0.6, 0.9), 0.05, F.mat("hose")))
		poker.add_child(F.cylinder(0.05, 0.5, F.mat("steel"), Vector3(0, -0.85, 1.0), 6))
		poker.position = Vector3(0.36, 0.55, 0.2)
		n.add_child(poker)
		n.scale = Vector3.ONE * 1.05
		n.set_meta("goal", Vector3.ZERO)
		game.add_child(n)
		game.npcs.append(n)
	game.engineer = F.chibi(Color("f4f7fa"), Color("4fa3ff"))
	F.dress(game.engineer, F.CrewLook.local(8))
	game.engineer.add_child(F.box(Vector3(0.3, 0.4, 0.04), F.mat("navy"), Vector3(0.16, 1.16, 0.36)))
	game.engineer.visible = false
	game.add_child(game.engineer)
	game.defect = Node3D.new()
	var red := F.mat("red", true)
	var x1 := F.box(Vector3(1.2, 0.08, 0.16), red)
	x1.rotation.y = PI * 0.25
	var x2 := F.box(Vector3(1.2, 0.08, 0.16), red)
	x2.rotation.y = -PI * 0.25
	game.defect.add_child(x1)
	game.defect.add_child(x2)
	var dl := F.label3d("MISSING BAR CHAIR", 38, Color("ff4d4d"))
	dl.position.y = 1.2
	game.defect.add_child(dl)
	game.defect.visible = false
	game.add_child(game.defect)
	game.call_marker = F.label3d("▼ BOOM HERE", 44, Color("c49bff"))
	game.call_marker.visible = false
	game.add_child(game.call_marker)

	# Builder's hoist on the south face: the quick way between deck and ground
	# (its mast gets a 1.5 m section at a time, to just above the deck as the
	# building climbs: _update_see_through)
	game.hoist_mast = Node3D.new()
	game.hoist_mast.position = Vector3(game.hoist_x - 1.25, 0, game.HOIST_Z)
	game.add_child(game.hoist_mast)
	game.hoist_cage = F.prop("HoistCage", {}, F.TOWERS)
	game.hoist_cage.position = Vector3(game.hoist_x, 0, game.HOIST_Z)
	game.add_child(game.hoist_cage)

	game.confetti = CPUParticles3D.new()
	game.confetti.emitting = false
	game.confetti.one_shot = true
	game.confetti.amount = 400
	game.confetti.lifetime = 5.0
	game.confetti.explosiveness = 0.85
	game.confetti.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	game.confetti.emission_sphere_radius = 2.0
	game.confetti.direction = Vector3(0, 1, 0)
	game.confetti.spread = 55.0
	game.confetti.initial_velocity_min = 9.0
	game.confetti.initial_velocity_max = 17.0
	game.confetti.gravity = Vector3(0, -5, 0)
	var cmesh := BoxMesh.new()
	cmesh.size = Vector3(0.22, 0.04, 0.3)
	var cmat := StandardMaterial3D.new()
	cmat.vertex_color_use_as_albedo = true
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmesh.material = cmat
	game.confetti.mesh = cmesh
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.33, 0.66, 1.0])
	grad.colors = PackedColorArray([Color("ffc72c"), Color("ff7a1a"), Color("ffffff"), Color("4fa3ff")])
	game.confetti.color_initial_ramp = grad
	game.add_child(game.confetti)

	game.flag = Node3D.new()
	game.flag.add_child(F.cylinder(0.07, 4.5, F.mat("white"), Vector3(0, 2.25, 0), 8))
	game.flag.add_child(F.box(Vector3(0.05, 1.2, 2.0), F.mat("orange", true), Vector3(0, 3.9, 1.0)))
	game.flag.visible = false
	game.add_child(game.flag)

	# Starting tower: enough sections to clear level 1
	game.section_count = 0
	if game.spire:
		spire_tower(game.level_y(1) - 0.3, game.spire_mast_head(0))
	else:
		while game.section_count * Main.LS < game.level_y(1) + HEAD_TARGET:
			game._add_section()
		game.head.position.y = game.section_count * Main.LS

	game.climb = ClimbScript.new()
	game.add_child(game.climb)
	game.climb.build(game)
	if game.spire:
		game.level_kit.spire_crane(game.level_y(1))
	game.climb.finished.connect(game.erect_days.on_climb_done)


func _make_station(key: String, def: Dictionary, parent: Node3D, zone: String) -> void:
	if STATION_ROLE.has(key):
		def = def.duplicate()
		def["color"] = UI.ROLE.get(STATION_ROLE[key], def["color"])
	var node := Node3D.new()
	node.position = def["pos"]
	var ring := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.95
	cm.bottom_radius = 0.95
	cm.height = 0.04
	ring.mesh = cm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var dcol: Color = def["color"]
	rm.albedo_color = Color(dcol, 0.55)
	ring.material_override = rm
	# On the deck the spot sits just over the concrete, so the slab and the
	# rebar never hide it; on the street it's on the ground
	ring.position.y = 0.5 if zone == "deck" else 0.06
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.layers = 4   # (left out of the close-up cameras)
	node.add_child(ring)
	# ...and a faint copy that shows through whatever's in front of it (a
	# truck, a crowd), so it's never lost, while people still stand on it
	var xray := MeshInstance3D.new()
	xray.mesh = cm
	var xm := StandardMaterial3D.new()
	xm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	xm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	xm.no_depth_test = true
	xm.render_priority = -1
	xm.albedo_color = Color(dcol, 0.2)
	xray.material_override = xm
	xray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	xray.layers = 4
	ring.add_child(xray)
	var lbl := F.label3d(def["label"], 34, def["color"])
	lbl.position.y = 0.45
	lbl.layers = 2
	lbl.no_depth_test = true
	lbl.render_priority = 9
	node.add_child(lbl)
	if key == "bin":
		# The bin itself is the target: just a ring round its foot, the name above it
		ring.mesh = null
		var tm := TorusMesh.new()
		tm.inner_radius = 0.95
		tm.outer_radius = 1.1
		ring.mesh = tm
		xray.mesh = tm
		lbl.position.y = 1.7
	parent.add_child(node)
	game.stations[key] = {"node": node, "ring": ring, "mat": rm, "xmat": xm, "color": def["color"], "label": lbl, "zone": zone}


## The scaffold walkway round the square slab: grating, a handrail on the
## outside (open where the walkway to the boom and the hoist meet it), and
## standards down to the floor below. It's all on the rig, so it climbs.
func _build_walkway() -> void:
	if game.spire:
		# (round the plate's real edge, open at the hoist's landing and the ladder tower's platform)
		game._rect_rails = SpireScaffold.build(game.rig, Main.WALK_GAP, Main.WALK_W, game.FH, [[game.hoist_x - 1.1, game.hoist_x + 1.1], [12.5, 15.6]])
		for sm in SpireScaffold.mesh_mats:   # (its mesh takes the see-through circle as it is, and the section cut)
			game._cut_mats[sm] = sm
			game._cut_made[sm] = true
			(sm as ShaderMaterial).set_shader_parameter("near_on", true)
		return
	var ox := game.BW * 0.5 + Main.WALK_GAP + Main.WALK_W     # outer edge
	var oz := game.BD * 0.5 + Main.WALK_GAP + Main.WALK_W
	# The walkway runs right round both wings, and the boom tower's notch is decked over at
	# deck height, so there's a lap round the tower and the building (riverlight_deck.gd)
	RiverlightDeck.setup(game.SC, game.BW, game.BD, Main.WALK_GAP + Main.WALK_W, PackedVector2Array(Main.OTHER_WING), Main.NOTCH_E,
		Vector2(Main.LAT_X, 0.0), Vector2(LineScript.RISER.x, LineScript.RISER.z), WestWing.CORE_C, WestWing.CORE_S)
	RiverlightDeck.crane = Vector2(ClimbScript.RIVERLIGHT_CRANE.x, ClimbScript.RIVERLIGHT_CRANE.z)
	# Two stair towers from the street up to the walkway (stair_tower.gd): A beside the hoist, B at the
	# pump end against the other wing, the code's two ways up on a building this long
	for old in game.stair_towers:
		old.queue_free()
	game.stair_towers = []
	var gaps := [[game.hoist_x - 1.0, game.hoist_x + 1.0]]
	for at in [STAIRS_AT, STAIRS_B_AT]:
		var st := StairTower.new()
		st.setup(at, Vector2(at.x + StairTower.LAND * 0.5, RiverlightDeck.street_mid(at.x + StairTower.LAND * 0.5, Main.WALK_W)))
		st.letter = "A" if at == STAIRS_AT else "B"
		st.name = "StairTower" + st.letter
		game.add_child(st)
		game.stair_towers.append(st)
		gaps.append([at.x - 0.05, at.x + StairTower.LAND + 0.05])
	# The painted walking route from the sheds to stair A, and B's keep-clear box (ground_route.gd)
	if game.yard != null and game.yard.get_node_or_null("GroundRoute") == null:
		GroundRoute.build(game.yard, game.stair_towers[0].foot(), game.stair_towers[1].foot())
	game._rect_rails.append(RiverlightDeck.build(game.rig, gaps, game.SC.z + oz, Main.WALK_W, game.FH))
	# The boom tower ladder's cage and rest platforms (tower_ladder.gd)
	if game._tower_ladder != null:
		game._tower_ladder.queue_free()
	game._tower_ladder = TowerLadder.new()
	game._tower_ladder.setup(Vector3(LineScript.LADDER.x + 0.15, 0, LineScript.LADDER.z), Main.LAT_X + Main.LW * 0.5)
	game.add_child(game._tower_ladder)
	# Blue edge screens right round both wings, as the 2017 aerial of the real job shows, open at the
	# hoist's landing and across the boom tower's notch (riverlight_wrap.gd)
	game._screens = RiverlightWrap.build(game.rig, RiverlightDeck.outline, game.SC.z + oz,
		[[game.hoist_x - 1.9, game.hoist_x + 1.2], [game.SC.x + ox + 0.25, Main.NOTCH_E - 1.8]] + gaps.slice(1))
	game._rect_rails.append(game._screens)


## Builds the placing boom's two arms for the chosen kit.
func build_boom(a: float, b: float, z_fold := false, stretch := 1.0) -> void:
	game.l1 = a
	game.l2 = b
	ZBoom.paint_turret(game.yaw_node, z_fold or game.spire)
	if game.zboom != null:
		game.zboom.queue_free()
		game.zboom = null
		game.arm1 = null
	if game.arm1:
		game.arm1.queue_free()
	if z_fold:
		# Spire: a four-arm Z-fold boom (zboom.gd). For the rest of the game it's still two halves:
		# arms 1 + 2 and arms 3 + 4.
		game._slew_mid = NAN
		game._slew_unwind = 0.0
		game.zboom = SchwingBoom.new() if game.schwing_kit() else ZBoom.new()
		game.zboom.name = "ZBoom"
		game.yaw_node.add_child(game.zboom)
		game.zboom.build(Main.SHOULDER, Main.HOSE, stretch)
		if not is_equal_approx(stretch, 1.0):
			game.zboom.model = RL_MODEL
		game.l1 = game.zboom.lens[0] + game.zboom.lens[1]
		game.l2 = game.zboom.lens[2] + game.zboom.lens[3]
		game.arm1 = game.zboom.arms[0]
		game.arm2 = game.zboom.arms[1]
		game.tip = game.zboom.tip
		game.hose_end = game.zboom.hose_end
		return
	# (the arms are modelled 20 m long and stretched to the kit's length)
	game.arm1 = Node3D.new()
	game.arm1.position.y = Main.SHOULDER
	game.yaw_node.add_child(game.arm1)
	var a1 := F.prop("BoomArm1", {}, F.TOWERS)
	a1.scale.x = game.l1 / 20.0
	game.arm1.add_child(a1)
	game.arm2 = Node3D.new()
	game.arm2.position.x = game.l1
	game.arm1.add_child(game.arm2)
	var a2 := F.prop("BoomArm2", {}, F.TOWERS)
	a2.scale.x = game.l2 / 20.0
	game.arm2.add_child(a2)
	game.tip = Node3D.new()
	game.tip.position.x = game.l2
	game.arm2.add_child(game.tip)
	game.tip.add_child(F.prop("BoomTip", {}, F.TOWERS))
	var hang := F.cylinder(0.11, Main.HOSE, F.mat("hose"), Vector3(0, -Main.HOSE * 0.5, 0), 8)
	hang.name = "Hose"
	game.tip.add_child(hang)
	game.hose_end = Node3D.new()
	game.hose_end.position.y = -Main.HOSE
	game.tip.add_child(game.hose_end)
