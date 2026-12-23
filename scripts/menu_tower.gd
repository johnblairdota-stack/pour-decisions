extends RefCounted

## The tower behind the menu, moved out of main.gd: the floors built up as
## the floor pick moves, the crew framed on its deck, the cold open, and the
## spill and fall when a pick tips over. `m` is the game (main.gd).

const Main := preload("res://scripts/main.gd")
const F := preload("res://scripts/factory.gd")
const PourScript := preload("res://scripts/pour.gd")
const SpireSite := preload("res://scripts/spire_site.gd")
const TowerHand := preload("res://scripts/tower_hand.gd")
const MENU_TIP := Vector3(0.5, 0, -1.6)   # where the boom pours, just behind the crew
## Where each of the crew stands for the photo (x along the slab's street
## edge), and how they hold their arms: [left z, right z, waves]
const MENU_POSE := {"boom": [-6.4, -2.5, 2.5, true], "line": [-4.3, -0.3, 2.4, true], "pump": [-2.2, -0.8, 0.8, false],
	"hose": [2.8, -2.4, 0.3, true], "poker": [4.9, -2.5, 2.5, false], "screed": [7.0, -0.4, 2.3, true]}
## The floor pick: the camera slides along so the crew's left end (and the
## name over their head) is clear of the floor rail, whatever the screen's
## shape. (A 16:10 tablet showed less either side, and the boom op's name
## tag went under the rail.)
const MENU_CLEAR_X := 330.0    # px, at 900 high: the rail's right edge and a name tag's half width

var m: Main
var _menu_deck: Node3D
var _menu_mast: Node3D         # the tower's sections past the four it starts with
var _menu_stream: MeshInstance3D
var _menu_d := 0.0
var _menu_fp := -2
var _menu_t := 0.0
var _menu_h := 0.0


func _init(main: Main) -> void:
	m = main


func wants_cold_open() -> bool:
	return m.shot_dir != "" and "coldopen" in m._shot_only and not m._shots_taken.has("coldopen")


func menu_deck_y(fp: int) -> float:
	return m.level_y(fp + 1) - 0.3


func _menu_sections(fp: int) -> int:
	var n := 4
	for c in Main.CLIMB_LEVELS:
		if fp >= int(c):
			n += Main.SECTIONS_PER_CLIMB
	return n


func _menu_build() -> void:
	m._menu_floors = Node3D.new()
	m.add_child(m._menu_floors)
	var grey := F.color_mat(Color("b5b6b3"))
	var dark := F.color_mat(Color("3a3f45"))
	var col := F.mat("column")
	var plan := PackedVector2Array(Main.OTHER_WING)
	var core: Array = Geometry2D.offset_polygon(plan, -1.5)
	var wall := plan.slice(1)
	wall.append(Vector2(10.7, -1.15))
	var inset: Array = Geometry2D.offset_polygon(wall, -0.2)
	for i: int in (m.floors() if m.spire else Main.FLOORS):
		var f := Node3D.new()
		f.position.y = m.level_y(i)
		m._menu_floors.add_child(f)
		if m.spire:
			# (Spire: the real plate, every level: the floor page shows the one picked)
			SpireSite.floor_slab(f, m.FH, 0.3, m.FH)
			var o3 := Node3D.new()
			var s3 := Node3D.new()
			f.add_child(o3)
			f.add_child(s3)
			m._menu_storeys.append({"node": f, "open": o3, "skin": s3})
			continue
		f.add_child(F.box(Vector3(m.BW + 0.6, 0.3, m.BD + 0.6), grey, Vector3(m.SC.x, m.FH - 0.15, m.SC.z)))
		f.add_child(F.prism(plan, m.FH - 0.3, 0.3, grey))
		# (open frame for the first storeys under the deck...)
		var open := Node3D.new()
		f.add_child(open)
		open.add_child(F.box(Vector3(m.BW - 3.0, m.FH - 0.3, m.BD - 3.0), dark, Vector3(m.SC.x, (m.FH - 0.3) * 0.5, m.SC.z)))
		for c in m._column_xz():
			open.add_child(F.box(Vector3(0.6, m.FH - 0.3, 0.6), col, Vector3(m.SC.x + c.x, (m.FH - 0.3) * 0.5, m.SC.z + c.y)))
		if not core.is_empty():
			open.add_child(F.prism(core[0], 0.0, m.FH - 0.3, dark, false))
		# (...and the cladding and glass further down)
		var skin := Node3D.new()
		f.add_child(skin)
		skin.add_child(F.box(Vector3(m.BW - 0.4, m.FH - 0.3, m.BD - 0.4), F.riverlight_mat(), Vector3(m.SC.x, (m.FH - 0.3) * 0.5, m.SC.z)))
		if not inset.is_empty():
			skin.add_child(F.prism(inset[0], 0.0, m.FH - 0.3, F.riverlight_mat(), false))
		skin.add_child(F.box(Vector3(3.0, m.FH - 0.3, 8.0), F.color_mat(Color("2f3538")), Vector3(9.25, (m.FH - 0.3) * 0.5, -6.6)))
		m._menu_storeys.append({"node": f, "open": open, "skin": skin})
	# The deck picked: its columns, and the formwork the crew stand on
	_menu_deck = Node3D.new()
	m._menu_floors.add_child(_menu_deck)
	for c in m._column_xz():
		_menu_deck.add_child(F.box(Vector3(0.6, m.FH - 0.3, 0.6), col, Vector3(m.SC.x + c.x, -(m.FH - 0.3) * 0.5, m.SC.z + c.y)))
	# (the game's own deck: ply, edge forms, both mats of steel. The form
	# on the street side is left off, so the concrete has somewhere to go)
	m._menu_pour = PourScript.new()
	_menu_deck.add_child(m._menu_pour)
	m._menu_pour.position = Vector3(m.SC.x, 0, m.SC.z)
	m._menu_pour.build(m.BW, m.BD, m._column_xz())
	m._menu_pour.open_front = true
	m._menu_pour.open_time = 1.0e6
	m._menu_pour.vol_k = 1.0
	m._menu_pour.splash_r = 0.45
	m._menu_pour._make_kernel()
	m._menu_pour.set_edge_view(0.0)
	(m._menu_pour._rect_parts[1] as Node3D).visible = false
	if m.spire:
		m._menu_pour.set_poly(m._spire_rel(SpireSite.poly("A")), [m._spire_rel(SpireSite.opening())])
		# (pour B's formwork is up too: the whole level's decked before either half is poured)
		var bdeck := Node3D.new()
		_menu_deck.add_child(bdeck)
		bdeck.add_child(F.prism(SpireSite.poly("B"), -0.12, 0.12, F.mat("ply")))
		var pb := SpireSite.poly("B")
		for j in pb.size():
			var fa: Vector2 = pb[j]
			var fb: Vector2 = pb[(j + 1) % pb.size()]
			var fm2 := (fa + fb) * 0.5
			var form := F.box(Vector3(fa.distance_to(fb) + 0.06, 0.45, 0.06), F.color_mat(Color("b07a45")), Vector3(fm2.x, 0.225, fm2.y))
			form.rotation.y = -atan2(fb.y - fa.y, fb.x - fa.x)
			bdeck.add_child(form)
	_menu_stream = F.cylinder(0.11, 1.0, F.color_mat(Color("6e7073")), Vector3.ZERO, 8)
	_menu_deck.add_child(_menu_stream)
	m._menu_fall = MeshInstance3D.new()
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.5, 0.505, 0.51)
	fm.vertex_color_use_as_albedo = true   # (streaks down it, column by column)
	fm.roughness = 0.5
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	m._menu_fall.material_override = fm
	m._menu_pour.add_child(m._menu_fall)
	# The tower's later sections, for the floors it's climbed by
	_menu_mast = Node3D.new()
	_menu_mast.position = m.lattice.position
	m._menu_floors.add_child(_menu_mast)
	for n in range(4, (4 + Main.CLIMB_LEVELS.size() * Main.SECTIONS_PER_CLIMB) if not m.spire else 4):
		var sec := F.lattice_section(Main.LS, Main.LW, true)
		sec.position.y = n * Main.LS
		_menu_mast.add_child(sec)
	m.site_build.build_boom(18.0, 18.0, true, 1.0 if m.spire else Main.RL_STRETCH)


func update_menu_floors(delta: float) -> void:
	# (it stays up behind the hat rack if they go back to the crew page)
	var on: bool = m.kit == "" and is_instance_valid(m.selector) and (m.phase == "select" or (m.phase == "roles" and m._menu_floors != null))
	var fp: int = m.selector.floor_pick() if on else -1
	if not on:
		if m._menu_floors != null:
			m._menu_floors.visible = false
		return
	if m._menu_floors == null:
		_menu_build()
	_menu_t += delta
	m._menu_floors.visible = fp >= 0
	# (no station signs behind the menu: the game shows them again each frame)
	for key in m.stations:
		(m.stations[key]["node"] as Node3D).visible = false
	var deck_y := menu_deck_y(fp) if fp >= 0 else 0.0
	if fp != _menu_fp:
		for i in m._menu_storeys.size():
			var e: Dictionary = m._menu_storeys[i]
			var f: Node3D = e["node"]
			var was: bool = f.visible
			f.visible = i < fp
			(e["skin"] as Node3D).visible = i < fp - Main.FACADE_LAG
			(e["open"] as Node3D).visible = i >= fp - Main.FACADE_LAG
			if f.visible and not was and _menu_fp >= 0:
				# (the floor they've just left goes up under them)
				f.scale.y = 0.05
				m.create_tween().tween_property(f, "scale:y", 1.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			else:
				f.scale.y = 1.0
		var secs := _menu_sections(maxi(fp, 0))
		for n in _menu_mast.get_child_count():
			(_menu_mast.get_child(n) as Node3D).visible = n + 4 < secs
		# (the crew hop up, or down, one after the other)
		m._menu_hop.clear()
		for i in m.crew.ROLES.size():
			var p = m.crew.crew[m.crew.ROLES[i]]
			m._menu_hop.append([p.position.y, deck_y, -0.07 * i if _menu_fp > -2 else 1.0])
		if _menu_fp > -2:
			m.sfx.hit("thud")
		_menu_fp = fp
		_menu_wash()
	# The rig (walkway, rails, edge screens) rides at the deck, and the
	# tower's head at the height it's climbed to
	m.rig.position.y = lerpf(m.rig.position.y, deck_y, minf(1.0, delta * 6.0))
	if m.spire:
		m.site_build.spire_tower(m.rig.position.y, lerpf(m.head.position.y, m.spire_mast_head(maxi(fp, 0)), minf(1.0, delta * 6.0)), maxi(fp, 0))
		if m._spire_core.is_empty():
			m._spire_core = SpireSite.build_core(m._menu_floors)
		var lead := int(SpireSite.d["jump_form"]["lead_levels"])
		SpireSite.set_core(m._spire_core, m.level_y(0) - 0.3, m.level_y(mini(maxi(fp, 0) + 1 + lead, m.floors() + 1)), m.FH)
	else:
		m.head.position.y = lerpf(m.head.position.y, _menu_sections(maxi(fp, 0)) * Main.LS, minf(1.0, delta * 6.0))
	if fp >= 0:
		_menu_deck.position.y = deck_y
	# The crew, in a row along the street edge for the photo
	for i in m.crew.ROLES.size():
		var role: String = m.crew.ROLES[i]
		var p = m.crew.crew[role]
		var pose: Array = MENU_POSE[role]
		var h: Array = m._menu_hop[i]
		h[2] = float(h[2]) + delta / 0.4
		var u := clampf(float(h[2]), 0.0, 1.0)
		var y: float = lerpf(float(h[0]), float(h[1]), ease(u, -2.0)) + sin(u * PI) * 0.9 * (0.0 if is_equal_approx(float(h[0]), float(h[1])) else 1.0)
		if fp >= 0:
			p.position = Vector3(float(pose[0]), y, (SpireSite.front_z(float(pose[0])) if m.spire else m.SC.z + m.BD * 0.5) - 1.4)
			# (they stand in whatever's reached them, boots just under)
			var wet: float = m._menu_pour.height_at(p.position - m._menu_pour.position)
			p.position.y += maxf(0.0, wet - Main.BOOT_SINK)
		else:
			p.position = Vector3(15.0 + 2.2 * i, y, 9.5)
		p.model.rotation.y = 0.0
		var wob := sin(_menu_t * 5.0 + i * 1.7) * 0.25 if bool(pose[3]) else 0.0
		p.pose_arms(Vector3(0, 0, float(pose[1])), Vector3(0, 0, float(pose[2]) + wob))
	if fp < 0:
		m.sfx.set_loop("concrete_pour", 0.0)
		return
	# The boom, pouring behind them. It's real concrete on the real deck:
	# it heaps up under the hose, slumps out toward the open street edge,
	# and (left long enough) goes over it. The hose runs just hard enough
	# that it gets there as the countdown's getting short.
	var d: float = m.selector.site_dawdle()
	if d < _menu_d - 0.05:
		_menu_wash()
	_menu_d = d
	var menu_tip := MENU_TIP if not m.spire else Vector3(MENU_TIP.x, 0, SpireSite.front_z(MENU_TIP.x) - 3.6)
	var tl := Vector3(menu_tip.x - m.SC.x, 0, menu_tip.z - m.SC.z)
	var mh: float = m._menu_pour.height_at(tl)
	if m.phase == "select":
		var edge := m.BD * 0.5 - tl.z
		var cell: float = m._menu_pour.dx
		var toe := 0.0
		while toe < edge and float(m._menu_pour.height_at(tl + Vector3(0, 0, toe + cell))) > 0.02:
			toe += cell
		var want: float = maxf(1.0, edge * d / m.selector.LATE_AT) if d < m.selector.LATE_AT else edge + 0.45
		var rate := clampf(0.3 + 4.0 * (want - toe), 0.2, 3.0) * clampf((1.5 - mh) / 0.5, 0.15, 1.0)
		m._menu_pour.deposit(tl, rate * delta)
	m._menu_pour.step(delta)
	_menu_fall_update(delta)
	var tipw := Vector3(menu_tip.x, deck_y, menu_tip.z)
	var hp := m.head.global_position + Vector3(0, Main.SHOULDER, 0)
	var t := tipw + Vector3(0, 1.6 + Main.HOSE + mh, 0)
	var hv := Vector2(t.x - hp.x, t.z - hp.z)
	m.yaw_node.rotation.y = atan2(-hv.y, hv.x)
	var hd := hv.length()
	var ty := t.y - hp.y
	var reach := clampf(sqrt(hd * hd + ty * ty), 1.0, m.l1 + m.l2 - 0.05)
	var phi := atan2(ty, hd)
	var a := acos(clampf((m.l1 * m.l1 + reach * reach - m.l2 * m.l2) / (2.0 * m.l1 * reach), -1.0, 1.0))
	var b := acos(clampf((m.l1 * m.l1 + m.l2 * m.l2 - reach * reach) / (2.0 * m.l1 * m.l2), -1.0, 1.0))
	if m.zboom != null:
		m.zboom.pose(hd, ty)
	else:
		m.arm1.rotation.z = phi + a
		m.arm2.rotation.z = -(PI - b)
		m.tip.rotation.z = -(m.arm1.rotation.z + m.arm2.rotation.z)
	var fall := 1.6
	_menu_stream.position = Vector3(tipw.x, mh + fall * 0.5 - 0.1, tipw.z)
	_menu_stream.scale = Vector3(1.0 + 0.15 * sin(_menu_t * 23.0), fall + 0.2, 1.0 + 0.15 * sin(_menu_t * 19.0))
	_menu_stream.visible = m.phase == "select"
	m.sfx.set_loop("concrete_pour", 0.5 if m.phase == "select" else 0.0)


## A clean deck again: a new floor picked, or the countdown's started over.
func _menu_wash() -> void:
	if m._menu_pour == null:
		return
	m._menu_pour.reset()
	m._menu_run.fill(0.0)
	m._menu_over = 0.0
	m._menu_fall.mesh = null


## Is the menu's concrete going over the slab's edge? (the floor pick page
## tells the crew to get on with it)
func menu_spilling() -> bool:
	return m._menu_floors != null and m._menu_over > 0.03


## The sheet of concrete off the open edge: over the ply's lip and down the
## building's face. It starts at the height of the concrete at the edge, so
## it's one piece with the heap, and each column of it runs down at its own
## pace, so its bottom edge comes down in tongues.
func _menu_fall_update(delta: float) -> void:
	var nx: int = m._menu_pour.NX
	var flow: PackedFloat32Array = m._menu_pour.front_flow
	if flow.size() != nx:
		return
	if m._menu_run.size() != nx:
		m._menu_run.resize(nx)
		m._menu_run.fill(0.0)
	var cell: float = m._menu_pour.dx
	var total := 0.0
	var c0 := nx
	var c1 := -1
	for ix in nx:
		var f := flow[ix]
		total += f * cell
		if f > 0.02:
			var n1 := 0.5 + 0.5 * sin(ix * 0.83 + 1.7) * sin(ix * 0.31 + 0.4)
			var n2 := 0.5 + 0.5 * sin(ix * 1.9 + 4.0)
			var run := m._menu_run[ix]
			m._menu_run[ix] = minf(run + (0.5 + 1.5 * n1 + 0.5 * n2 + 1.3 * run) * delta, m.FH * (1.5 + 1.5 * n1))
		if f > 0.004 or m._menu_run[ix] > 0.0:
			c0 = mini(c0, ix)
			c1 = maxi(c1, ix)
	m._menu_over = total
	if c1 < 0:
		m._menu_fall.mesh = null
		return
	c0 = maxi(c0 - 1, 0)
	c1 = mini(c1 + 1, nx - 1)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z0 := m.BD * 0.5
	var lip := z0 + 0.3
	const ROWS := 6
	var edge: PackedFloat32Array = m._menu_pour.front_edge
	var curved: bool = not m._menu_pour.poly.is_empty() and edge.size() == nx
	for ix in range(c0, c1 + 1):
		if curved:
			# (Spire: the sheet follows the slab's own street edge)
			z0 = edge[ix]
			lip = z0 + 0.3
		var a := maxi(ix - 1, 0)
		var b := mini(ix + 1, nx - 1)
		var th := maxf(0.0, (0.25 * flow[a] + 0.5 * flow[ix] + 0.25 * flow[b]) / 5.0)
		var ln := 0.25 * m._menu_run[a] + 0.5 * m._menu_run[ix] + 0.25 * m._menu_run[b]
		if th > 0.002:
			th += 0.03
		var x := -m.BW * 0.5 + (ix + 0.5) * cell
		# (nothing coming over here: tucked away inside the ply)
		var sink := 0.0 if th > 0.002 or ln > 0.01 else -0.04
		var t := 0.0 if sink < 0.0 else 0.04 + minf(th * 0.9, 0.12)
		var shade := 0.9 + 0.2 * (0.5 + 0.5 * sin(ix * 2.7 + 0.9) * sin(ix * 1.13 + 2.2))
		st.set_color(Color(shade, shade, shade))
		st.add_vertex(Vector3(x, th + sink, z0 - 0.06))
		st.add_vertex(Vector3(x, th * 0.9 + sink, lip - 0.02))
		st.add_vertex(Vector3(x, th * 0.35 + sink, lip + t))
		st.add_vertex(Vector3(x, sink - minf(ln, 0.35), lip + t))
		st.add_vertex(Vector3(x, sink - ln * 0.8, lip + t * 0.8))
		st.add_vertex(Vector3(x, sink - ln, lip + 0.02))
	for q in c1 - c0:
		for r in ROWS - 1:
			var i := q * ROWS + r
			st.add_index(i)
			st.add_index(i + ROWS)
			st.add_index(i + ROWS + 1)
			st.add_index(i)
			st.add_index(i + ROWS + 1)
			st.add_index(i + 1)
	st.generate_normals()
	m._menu_fall.mesh = st.commit()


func menu_frame_crew(delta: float) -> void:
	var on: bool = m.phase == "select" and is_instance_valid(m.selector) and m.selector.floor_pick() >= 0 and m.crew != null and m.crew.crew.has("boom") and m.crew.crew.has("screed")
	if on and not TowerHand.arrival.is_empty() and float(TowerHand.arrival.get("t", 0.0)) < m.ARRIVE_T - 4.0:
		on = false         # (still flying in: the slide waits for the last of the arc)
	var want := 0.0
	if on:
		# (measured with the view square on, then slid: the left end clear of
		# the rail, the right end still on the screen, or the row centred
		# between them if it can't have both)
		m.camera.h_offset = 0.0
		var vs: Vector2 = m.get_viewport().get_visible_rect().size
		var k := vs.y / 900.0
		var l_at: Vector3 = (m.crew.crew["boom"] as Node3D).global_position + Vector3(0, 2.2, 0)
		var r_at: Vector3 = (m.crew.crew["screed"] as Node3D).global_position + Vector3(0, 2.2, 0)
		if not m.camera.is_position_behind(l_at) and not m.camera.is_position_behind(r_at):
			var lx := m.camera.unproject_position(l_at).x
			var rx := m.camera.unproject_position(r_at).x
			var lo := MENU_CLEAR_X * k
			var hi := vs.x - 90.0 * k
			var px := maxf(0.0, lo - lx)
			if rx + px > hi:
				px = maxf(0.0, ((lo + hi) - (lx + rx)) * 0.5)
			# (pixels a metre of slide moves them, at the crew's distance)
			var ppm := vs.y / maxf(1.0, 2.0 * m.camera.global_position.distance_to(l_at.lerp(r_at, 0.5)) * tan(deg_to_rad(m.camera.fov * 0.5)))
			want = clampf(-px / ppm, -6.0, 0.0)
	_menu_h = lerpf(_menu_h, want, minf(1.0, delta * 3.0))
	m.camera.h_offset = _menu_h
