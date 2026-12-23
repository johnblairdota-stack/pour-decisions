extends RefCounted

## Setting a level's kit, moved out of main.gd: the kit as picked (tower and
## boom, or column and boom), Spire's new level (the jump form, the other
## crew's rig, the podium and the tower crane), and the water tower
## tutorial's lifts. `m` is the game (main.gd).

const Main := preload("res://scripts/main.gd")
const Settings := preload("res://scripts/settings.gd")
const F := preload("res://scripts/factory.gd")
const MastClimb := preload("res://scripts/mast_climb.gd")
const LineScript := preload("res://scripts/line.gd")
const PokerScript := preload("res://scripts/poker.gd")
const Bowen := preload("res://scripts/bowen.gd")
const FinishCrew := preload("res://scripts/finish_crew.gd")
const ShovelCrew := preload("res://scripts/shovel_crew.gd")
const ScreedScript := preload("res://scripts/screed.gd")
const OpsScript := preload("res://scripts/ops.gd")
const SpireSite := preload("res://scripts/spire_site.gd")
const SpireB := preload("res://scripts/spire_b.gd")
const SpireInside := preload("res://scripts/spire_inside.gd")
const SpireStreet := preload("res://scripts/spire_street.gd")
const LookFx := preload("res://scripts/look_fx.gd")
const SHAFT_R := 3.0

var m: Main
var _spire_jack := 0.0       # (unused since the crane climb day: mast_climb.gd)
## Spire: the podium's brick and its scaffold as they stand at pour `at` (rebuilt only on a change).
var _spire_in: Node3D          # what's inside round the boom's column (spire_inside.gd)
var _pod_stage := [-1, false]


func _init(main: Main) -> void:
	m = main


func podium_face(at: int) -> void:
	var stg: Array = SpireSite.podium_stage(at)
	if stg == _pod_stage:
		return
	_pod_stage = stg
	# (the scaffold's clear at the hoist, and where the line and the crew go in to the column's ladder)
	var way := [LineScript.PIPE_IN.x - 1.0, LineScript.LADDER_FOOT.x + 2.2] if LineScript.STACK else [10.6, 16.6]
	SpireSite.build_podium_face(m, stg[0], stg[1], [[Main.HOIST_X - 2.0, Main.HOIST_X + 2.0], way])


## Spire: a new level. The core's jump form jumps to stay LEAD levels ahead of the deck, the bot
## crew's pour B is reset, and the camera swings round to look across pour A at the core.
func spire_level() -> void:
	if m._spire_core.is_empty():
		m._spire_core = SpireSite.build_core(m.building)
	if m._spire_b == null:
		m._spire_b = SpireB.new()
		m.add_child(m._spire_b)
		m._spire_b.build(m)
	else:
		m._spire_b.start_level()
	var lead := int(SpireSite.d["jump_form"]["lead_levels"])
	SpireSite.set_core(m._spire_core, m.level_y(0) - 0.3, m.level_y(mini(m.k + 1 + lead, m.floors() + 1)), m.FH)
	podium_face(m.k)
	m.cam_yaw = lerp_angle(m.cam_yaw, SpireSite.cam_yaw(), 1.0)
	# Climb day (every third level): the tower crane lifts the boom's whole column up through the
	# openings, a storey and more at a time, and it's wedged at its new height (_process). Between
	# climbs it stands where it is.
	var want := m.spire_mast_head(m.k)
	_spire_jack = 0.0
	m._mast_due = m.k in m.spire_climb_levels() and m.k >= Main.SPIRE_CLIMB
	if m._mast_due:
		# (it stands where it's been for the last three levels till the crane lifts it: mast_climb.gd)
		m.site_build.spire_tower(m.level_y(m.k + 1) - 0.3, m.spire_mast_head(m.k - 1), m.k - 1)
	else:
		m.site_build.spire_tower(m.level_y(m.k + 1) - 0.3, want)
	if m.mast == null:
		m.mast = MastClimb.new()
		m.mast.game = m
		m.add_child(m.mast)
		m.mast.finished.connect(m.erect_days.on_mast_done)
	spire_crane(m.level_y(m.k + 1))
	if LineScript.STACK:
		if _spire_in == null:
			_spire_in = SpireInside.new()
			_spire_in.game = m
			m.add_child(_spire_in)
		_spire_in.build(m.k)
	if m.line != null:
		m.line.rebuild_riser()


## The height of the other crew's boom head. Theirs is its own rig: it never follows ours while ours
## is on the crane's hook or lying on the deck on a climb day (it steps up once the day's done).
func spire_b_head() -> float:
	if m.erect != null and m.erect.active:
		return m.spire_mast_head(m.k)
	if m.mast != null and m.mast.active and m.mast.get("from_head") != null:
		return m.mast.from_head
	return m.spire_mast_head(m.k - 1) if m._mast_due else m.spire_mast_head(m.k)


## Spire's tower crane stood outside the tower on the Ann St side, tied to the building (John's
## fly-by photos, about the middle of that face): here it's on the footpath clear of the podium, along
## at the Clark Lane end so it isn't between the camera and the slab, its mast a few sections over the deck.
func spire_crane(deck: float) -> void:
	if m.climb == null or m.climb.crane == null:
		return
	var cx := 23.0       # (west of the ladder tower: out of the way of the view in over Ann St)
	m.climb.MAST = Vector3(cx, 0, SpireSite.boundary_z(cx) + 1.35)
	m.climb.crane.position = m.climb.MAST
	# (well over the placing booms at full stretch: head 3 floors up, a 15 m arm standing, and clear air)
	var want := deck + 3.0 * m.FH + 3.2 + 32.0
	var n := 0
	for c in m.climb.crane.get_children():
		if c != m.climb.crane_slew and not c.has_meta("baked"):
			n += 1
	var added := false
	while n * Main.LS < want:
		var sec := F.lattice_section(Main.LS, 2.2, n > 0)
		sec.position.y = n * Main.LS
		m.climb.crane.add_child(sec)
		n += 1
		added = true
	if added:
		# (the mast's sections never move: one mesh a material for the lot, made again as it grows; the
		# slewing part on top turns, so it's left out)
		m.climb.crane_slew.set_meta("nobake", true)
		F.bake(m.climb.crane)
	m.climb.CRANE_H = n * Main.LS
	m.climb.crane_slew.position.y = m.climb.CRANE_H


func apply_kit(which: String) -> void:
	m._tour_due = true
	if m._menu_yaw != INF:
		m.cam_yaw = m._menu_yaw
	if m._menu_floors != null:
		m._menu_floors.queue_free()
		m._menu_floors = null
		m._menu_storeys.clear()
		m._spire_core = {}       # (the menu's core went with its floors: the level builds its own)
		m._menu_hop.clear()
		m._menu_pour = null
		m._menu_fall = null
		m._menu_run.clear()
		m._menu_over = 0.0
		# (the site page lifted the rig and the tower's head, and had the
		# crew's arms up)
		m.rig.position.y = 0.0
		if not m.spire:
			m.head.position.y = m.section_count * Main.LS
		m.sfx.set_loop("concrete_pour", 0.0)
		for p in m.players:
			p.set_arms(0.0, 0.0)
	if which == "tutorial":
		m.tutorial = true
		m.site_build.use_tut_frame()
		which = "tower"
		LineScript.use_column(Vector2(Main.LAT_X, 0))
	if which == "bowen":
		m.bowen = true
		Bowen.frame(m)
		which = "truck"
	m.kit = which
	if is_instance_valid(m.selector) and not m.tutorial and m._start_level <= 1:
		m._start_level = m.selector.start_level
	m.line = LineScript.new()
	m.add_child(m.line)
	# (the site's wear on the ground round the pump and the truck bay)
	if not m.tutorial:
		LookFx.grime(m, LineScript, OpsScript)
	if m.kit == "truck":
		# The boom rides on the pump truck itself; no tower, no riser, no climbs
		m.lattice.visible = false
		for d in m.head_deco:
			d.visible = false
		m.climb.visible = false
		# (on the truck's pedestal, behind the cab: boom_truck.gd)
		m.head.position = LineScript.pf(-1.6, 0.0, 3.25)
		if m.bowen:
			m.site_build.build_boom(18.0, 18.0, true)    # (SCP's white Putzmeister, folded in a Z)
		else:
			m.site_build.build_boom(19.0, 19.0)
			m.hud.toast("Truck boom it is. Mind the reach up top.", 2.4)
	elif m.tutorial:
		# The water tower's is SCP's free-standing set-up (John, 25 Nov): the square column on its X base,
		# the four-arm boom on top
		m.site_build.build_boom(18.0, 18.0, true)
		m.erect_days.tut_free_mast()
	elif m.spire:
		# Spire ran separate placing booms, one per pour area. Ours stands on a square column up through
		# the slabs' openings (the Tannery's set-up, John 21 Nov: an MXR 36-4 T, about 36 m), climbed every
		# third level, so its head stands up to five floors over the deck: 36 m reaches both ends of pour A
		m.site_build.build_boom(18.0, 18.0, true)
		m.hud.toast("Spire: your crew pours the Ann St side. The other crew's on pour B round the core with their own boom.", 3.0)
	else:
		# SCP's white four-arm Z boom (Spire's) on the Liebherr jacking tower (John, 2 Dec), its arms
		# run out to the MX 43/47Z's 42 m (RL_MODEL) so it reaches the east wing's far corner from the notch
		m.site_build.build_boom(18.0, 18.0, true, Main.RL_STRETCH)
		m.hud.toast(Settings.branded("Good call: that's the kit SCP ran on Riverlight."), 2.4)
	m.line.build(m, m.kit)
	if m.spire:
		# (Ann St's kerbside work zone: barriers, the gantry, the traffic controllers and the spotter)
		m._spire_street = SpireStreet.new()
		m.add_child(m._spire_street)
		m._spire_street.build(m)
	m.line.whip.connect(m.hose.on_whip)
	m.poker = PokerScript.new()
	m.add_child(m.poker)
	m.poker.build(m)
	m.screed = ScreedScript.new()
	m.add_child(m.screed)
	m.screed.build(m)
	m.screed.rack_local = m.deck_pos("screed")
	m.finish = FinishCrew.new()
	m.add_child(m.finish)
	m.finish.build(m)
	m.shovel = ShovelCrew.new()
	m.add_child(m.shovel)
	m.shovel.build(m)
	m.ops = OpsScript.new()
	m.add_child(m.ops)
	m.ops.setup(m)
	if m.kit == "truck":
		m.line.add_truck_boom_body()
	if m.bowen:
		Bowen.site(m)
	m.crew.place_start()
	if is_instance_valid(m.selector):
		m.selector.queue_free()
	if m.tutorial:
		m.site_build.tut_site()
		for key in Main.DECK_STATIONS:
			(m.stations[key]["node"] as Node3D).position = m.deck_pos(key)
		m.ops.place()
		for p in m.players:
			if p.zone == "deck":
				p.position.x = clampf(p.position.x, -3.5, 3.5)
				p.position.z = clampf(p.position.z, -3.5, 3.5)
		_tut_prebuild()
		return
	m._start_floor()


## One lift of the water tower: the shaft (cast with jump forms, so each lift
## shows its construction joint), then at the top the cone that flares out
## under the tank floor, and above that the tank's own wall.
func tut_frame(frame: Node3D) -> void:
	var conc := F.mat("core")
	if m.k < Main.TUT_FIRST:
		var sh := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = SHAFT_R
		cm.bottom_radius = SHAFT_R
		cm.height = m.FH
		cm.radial_segments = 40
		sh.mesh = cm
		sh.material_override = conc
		sh.position.y = m.FH * 0.5
		frame.add_child(sh)
		# The lift joint and the tie holes from the jump form
		var joint := MeshInstance3D.new()
		var jm := CylinderMesh.new()
		jm.top_radius = SHAFT_R + 0.02
		jm.bottom_radius = SHAFT_R + 0.02
		jm.height = 0.05
		jm.radial_segments = 40
		joint.mesh = jm
		joint.material_override = F.mat("column")
		joint.position.y = m.FH - 0.03
		frame.add_child(joint)
	elif m.k == Main.TUT_FIRST:
		# The cone: from the shaft out to the tank floor's edge
		var cone := MeshInstance3D.new()
		var cn := CylinderMesh.new()
		cn.top_radius = Main.TUT_R + 0.3
		cn.bottom_radius = SHAFT_R
		cn.height = m.FH - 0.42
		cn.radial_segments = 48
		cone.mesh = cn
		cone.material_override = conc
		cone.position.y = (m.FH - 0.42) * 0.5
		frame.add_child(cone)
	else:
		# The tank wall, up to the roof
		var wall := MeshInstance3D.new()
		var wm := CylinderMesh.new()
		wm.top_radius = Main.TUT_R + 0.3
		wm.bottom_radius = Main.TUT_R + 0.3
		wm.height = m.FH - 0.3
		wm.radial_segments = 48
		wm.cap_top = false
		wm.cap_bottom = false
		wall.mesh = wm
		var wmat := StandardMaterial3D.new()
		wmat.albedo_color = Color("b7bcc3")
		wmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		wall.material_override = wmat
		wall.position.y = (m.FH - 0.3) * 0.5
		frame.add_child(wall)
		# A painted band round the tank
		var band := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = Main.TUT_R + 0.32
		bm.bottom_radius = Main.TUT_R + 0.32
		bm.height = 0.5
		bm.radial_segments = 48
		bm.cap_top = false
		bm.cap_bottom = false
		band.mesh = bm
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color("4fa3ff")
		bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		band.material_override = bmat
		band.position.y = m.FH * 0.55
		frame.add_child(band)


## The shaft's first lifts are already cast when the tutorial starts.
func _tut_prebuild() -> void:
	for i in Main.TUT_FIRST:
		m._start_floor()
		(m.floor_nodes[m.k].get_node("Frame") as Node3D).scale.y = 1.0
		m.k += 1
	m._start_floor()
	m.line.rebuild_riser()
	m.work_y = m.level_y(m.k)
	m.work_target = m.level_y(m.k)
	for p in m.players:
		if p.zone == "deck":
			p.position.y = m.work_y
	m.coach.start()
