extends RefCounted

## The see-through, moved out of main.gd: where the hoist, the boom tower,
## Spire's neighbours, podium or road barriers stand between the camera and
## someone at work, a soft-edged circle round the work is cut out of them
## (shaders/cutaway.gdshaderinc), and the section slot opens Spire's floors
## round a climber. `game` is the game (main.gd).

const Main := preload("res://scripts/main.gd")
const F := preload("res://scripts/factory.gd")
const LineScript := preload("res://scripts/line.gd")
const RiverlightDeck := preload("res://scripts/riverlight_deck.gd")
const SpireSite := preload("res://scripts/spire_site.gd")
const DeckSection := preload("res://scripts/deck_section.gd")
const TOON_CUT := preload("res://shaders/toon_cut.gdshader")
const OUTLINE_CUT := preload("res://shaders/outline_cut.gdshader")
const NET_CUT := preload("res://shaders/net_cut.gdshader")
const NET_ALPHA := 0.35   # the podium's shade cloth: lighter than its own 0.5, so the crew behind it read
const HOIST_SEC := 1.5   # m, one hoist mast section (tools/blender/towers.py)
## The hoist and the boom tower (with its riser, ladder and the boom's first
## arm) stand on the street side of the deck, right where the camera looks in. Where one's
## between the camera and someone at work, a soft-edged circle round the work
## is cut out of it (shaders/cutaway.gdshaderinc), clear in the middle and
## fading back to solid at the rim; the rest of it stays as it is.
const STREET_CUT_R := 11.0    # m, the circle cut out of Spire's neighbours round someone on the street
const CUT_R_STREET := 9.0     # ...and the barriers' own circle round someone behind Spire's road barriers,
const CUT_BACK_STREET := 6.0  # set this far back from the street behind them
const CUT_R := 4.0            # m, the see-through circle round each bit of work
const CUT_R_STACK := 7.0      # ...round someone on the ladder up Spire's column, or in the passage to it
const SLOT_SPAN := 10.0       # m above and below a climber the section slot opens the building's floors
const CUT_R_TOUR := 10.0      # ...and round what the equipment tour's camera is following
const CUT_R_CLOSE := 1.1      # ...and round what a close-up's on
const SLOT_HALF := 4.5        # m either side of the column the slot's cut
const SLOT_FLOOR := 3.4       # m: it starts above the ground storey

var game: Main
var _scr_cut := Vector3.INF    # the nearest concrete a screeder's still to do (world)
var _scr_cut_t := 0.0
var _pod_nodes: Array = []    # Spire: the podium's slabs, columns and face (cut away round the line's stack)
var _cut_sent: Array = []     # the circles last sent to them, and how many there were
var _cut_t := 0.0
var _boom_fade := BoomFade.new()   # the boom and its tower: cut only round a person's own chibi (boom_fade.gd)
## Spire's section view: the building's floors, columns, face and edge screens are cut away in a slot
## from the Ann St face in to the boom's column, so the column, its ladder and the line up beside it
## show like a section drawing, with the floors left in behind them and either side. On for the whole
## height under the deck on a climb day, and round anyone on the ladder the rest of the time (they
## see through the floors above and below them, not just a circle). [slot, heights] for the shader.
var slot_on := false
## Swaps the cut-away copy of its own material onto `n` and everything under it.
## (the modelled parts are painted a surface at a time, each its own colour:
## each surface gets its own cut-away copy)
## Spire: the road barriers stand between the camera and anyone in the work zone. They have circles
## of their own: wide, and set back behind each player (away from the street), so the whole run of
## barriers in front of them is properly clear and not just thinned out.
var _bar_sent: Array = []
var _bar_mats := {}
var _near_mats := {}          # a part's own material -> its copy that also takes the deck's section cut
## The twice-a-second walk that gives new parts the cut-away material, spread over frames:
## on Spire it is thousands of nodes, and done in one frame it was a 40-50 ms stutter
## twice a second. [node, near] pairs still to visit; at most CUT_BUDGET_US of it a frame.
var _cut_queue: Array = []
var _cut_next: Array = []
const G_CUT_P := ["g_cut_p0", "g_cut_p1", "g_cut_p2", "g_cut_p3", "g_cut_p4", "g_cut_p5"]
var _shared_n := -1   # how many cut-away materials there were when they were last told to read the globals
const CUT_BUDGET_US := 1000


func _init(main: Main) -> void:
	game = main


func update_see_through(delta: float) -> void:
	if game.hoist_mast == null:
		return
	# A real hoist mast is extended a section at a time as the building goes
	# up, a little past the deck, not to the full height from day one
	var mast_h := maxf(4.0, game.work_y + 3.5)
	var secs := int(ceil(mast_h / HOIST_SEC))
	while game.hoist_mast.get_child_count() < secs:
		var s := F.prop("HoistMastSection", {}, F.TOWERS)
		s.position.y = game.hoist_mast.get_child_count() * HOIST_SEC
		game.hoist_mast.add_child(s)
	for i in game.hoist_mast.get_child_count():
		(game.hoist_mast.get_child(i) as Node3D).visible = i < secs
	# (the tower grows a section a level, the riser's rebuilt after a climb:
	# every so often, give any new parts the cut-away material)
	_cut_t -= delta
	_walk_cuts()
	if _cut_t <= 0.0 and _cut_queue.is_empty():
		_cut_t = 0.5
		_cut_next.clear()
		# (not the boom or the tower it stands on: John, 28 Nov. They stay solid.)
		var roots: Array = [game.hoist_mast, game.hoist_cage]
		if game._spire_mast != null:
			roots += [game._spire_fixings, game._spire_pen_rail]
		if game.spire and LineScript.STACK:
			# (the line and its ladder go up through the building: the podium's slabs and columns, its
			# Ann St face and the finished floors over it are all cut away round anyone working on them)
			if _pod_nodes.is_empty() and game._spire_world != null:
				for nm in ["SLAB_*", "COLUMNS_*", "FORMWORK_*"]:   # (the formply under the podium roof: it hid everything under level 6)
					_pod_nodes += game._spire_world.find_children(nm, "MeshInstance3D", true, false)
			roots += _pod_nodes
			for c in game.get_children():
				if String(c.name).begins_with("PodiumFace"):
					roots.append(c)
			# (the floors and the perimeter scaffold take the deck's section cut as well: below)
		if game._spire_street != null:
			# (the water-filled barriers stand between the camera and the truck bay)
			roots += game._spire_street.barriers
		if game.climb != null:
			# (the climbing frame, the section on the hook or set down on the
			# deck, and the tower crane's mast)
			roots.append(game.climb.platform)
			roots.append(game.climb.load)
			if game.climb.crane_slew != null:
				roots.append(game.climb.crane_slew.get_parent())
		if game.line != null:
			roots += game.line.ladder_rails + game.line.brackets + [game.line.ladder_rungs]
			for sec in game.line.sections:
				roots.append(sec["node"])
			# (not the clamps: they're the work in the close-up, and the cut dithered the wedge
			# grey. John, 4 Dec)
		for r in roots:
			_queue_cut(r, false)
		if wrap_site():
			# (Riverlight: the walkway's rails and the screens round both wings take the see-through
			# circle, so whoever's behind them, on the tower's ladder or the hoist, still shows)
			for r in game._rect_rails + game.stair_towers + [game._tower_ladder]:
				_queue_cut(r, false)
		if game.spire:
			# (the deck's section cut, DeckSection: the perimeter scaffold with its blue edge screens, and
			# the floors under the deck)
			for r in game._rect_rails + game.floor_nodes:
				_queue_cut(r, true)
		_cut_next.reverse()
		_cut_queue = _cut_next
		_cut_next = []
	# The work: whatever the close-ups are on (a small circle: they're right
	# up close), then anyone on the deck and where the concrete's going in
	# (those not on a climb day, when the climbing frame and riser are the work)
	var ps: Array = []
	for q in game._close_targets:
		if ps.size() < 2:
			ps.append(Vector4(q.x, q.y, q.z, CUT_R_CLOSE))
	game._close_targets.clear()
	if game._tour.has("look"):
		# (the equipment tour: whatever the camera's following, seen through the building in front of it)
		var tl: Vector3 = game._tour["look"]
		ps.append(Vector4(tl.x, tl.y, tl.z, CUT_R_TOUR))
	if not game.stair_towers.is_empty():
		# (anyone on the stairs or the boom tower's ladder: the rails, the screens and the cage round
		# them fade, so you watch them climb)
		for p in game.humans():
			if (p.has_meta("stair_s") or p.zone == "ladder") and ps.size() < 4:
				ps.append(Vector4(p.position.x, p.position.y + 1.0, p.position.z, CUT_R))
	if game.spire and LineScript.STACK:
		# (anyone on the ladder up the column's stack, or in the passage to it under the podium: and the
		# column itself while it's being climbed)
		for p in game.humans():
			if ps.size() < 4 and (p.zone == "ladder" or (p.zone == "ground" and p.position.z < SpireSite.face_z(p.position.x) - 0.3)):
				ps.append(Vector4(p.position.x, p.position.y + 1.0, p.position.z, CUT_R_STACK))
		if game.mast != null and game.mast.active:
			# (the job inside the building, whoever's on it, and the column's foot while it's lifted)
			for cp in game.mast.cut_points():
				if ps.size() < 4:
					ps.append(cp)
	if not game.climb.active:
		for p in game.humans():
			if p.zone == "deck" and ps.size() < 5:
				ps.append(Vector4(p.position.x, p.position.y + 1.0, p.position.z, CUT_R))
		if game.phase == "pour" and ps.size() < 6:
			var d := game.hose.discharge()
			ps.append(Vector4(d.x, d.y, d.z, CUT_R))
	# The concrete still to screed nearest a screeder: seen through the boom
	# tower too, not just where they're standing
	_scr_cut_t -= delta
	if _scr_cut_t <= 0.0:
		_scr_cut_t = 0.4
		_scr_cut = Vector3.INF
		if game.phase == "pour" and game.pour != null:
			for p in game.humans():
				if p.tool == "screed" and p.zone == "deck":
					var l: Vector3 = game.pour.needs_screed(game._pour_local(p.position), Vector3(1e6, 0, 1e6), 0.0)
					if l.x != INF:
						_scr_cut = game.pour.position + l
					break
	if _scr_cut.x != INF and ps.size() < 6:
		ps.append(Vector4(_scr_cut.x, _scr_cut.y + 0.5, _scr_cut.z, CUT_R))
	if game.spire:
		# The buildings across Ann St stand between the camera and anyone down at the pump, the
		# truck bay or on the stairs: they're cut away in a wide circle round each of them
		var sp: Array = []
		for p in game.humans():
			if p.zone != "deck" and sp.size() < 6:
				sp.append(Vector4(p.position.x, p.position.y + 1.0, p.position.z, STREET_CUT_R))
		SpireSite.street_cut(sp)
	if game._spire_street != null:
		_barrier_cut()
	_boom_fade.update(game, delta)
	var n := ps.size()
	while ps.size() < 6:
		ps.append(Vector4.ZERO)
	# (only when the circles have moved, or there are new parts to tell)
	var slot := _section_slot()
	var near: Array = DeckSection.params(game.spire and not game.skyline and game.phase != "roles" and game.phase != "select", game.cam_yaw, game.rig.position.y, game.FH)
	var sent := [n, ps, game._cut_made.size(), slot, near]
	if sent == _cut_sent:
		return
	_cut_sent = sent
	# (one set of globals the shared parts all read: cutaway.gdshaderinc cut_shared. Writing all
	# six values to each of the ~460 materials every frame someone moved cost ~0.9 ms a frame)
	var rs := RenderingServer
	rs.global_shader_parameter_set("g_cut_n", n)
	for i in 6:
		rs.global_shader_parameter_set(G_CUT_P[i], ps[i])
	rs.global_shader_parameter_set("g_cut_slot", slot[0])
	rs.global_shader_parameter_set("g_cut_slot_y", slot[1])
	rs.global_shader_parameter_set("g_cut_near", near[0])
	rs.global_shader_parameter_set("g_cut_near2", near[1])
	if _shared_n != game._cut_made.size():
		_shared_n = game._cut_made.size()
		for m in game._cut_mats.values() + _near_mats.values():
			if not _bar_mats.has(m):   # (the barriers keep their own circles)
				(m as ShaderMaterial).set_shader_parameter("cut_shared", true)


func _section_slot() -> Array:
	slot_on = false
	if not game.spire or not LineScript.STACK or game.skyline:
		return [Vector4.ZERO, Vector3.ZERO]
	var m := SpireSite.mast_xz()
	var y0 := INF
	var y1 := -INF
	if game.mast != null and game.mast.active and not game.mast.open_air:
		y0 = SLOT_FLOOR
		y1 = game.work_y - 0.45
	for p in game.humans():
		if p.zone == "ladder":
			y0 = minf(y0, p.position.y - SLOT_SPAN)
			y1 = maxf(y1, p.position.y + SLOT_SPAN)
	if not game._tour.is_empty() and game._tour.has("look"):
		var tl: Vector3 = game._tour["look"]
		if absf(tl.x - m.x) < 3.0 and absf(tl.z - m.y) < 3.0:
			y0 = minf(y0, tl.y - SLOT_SPAN)
			y1 = maxf(y1, tl.y + SLOT_SPAN)
	if y0 == INF:
		return [Vector4.ZERO, Vector3.ZERO]
	# (never the ground storey, where the passage, the winch and the racking are; never the deck)
	y0 = maxf(y0, SLOT_FLOOR)
	y1 = minf(y1, game.work_y - 0.45)
	if y1 - y0 < 1.0:
		return [Vector4.ZERO, Vector3.ZERO]
	slot_on = true
	# (quantised, so the materials aren't all written to every frame of a climb)
	y0 = snappedf(y0, 0.25)
	y1 = snappedf(y1, 0.25)
	var front := SpireSite.face_z(m.x) + 3.0
	return [Vector4(m.x - SLOT_HALF, m.x + SLOT_HALF + 1.0, m.y + 0.8, 1.0), Vector3(y0, y1, front)]


## Dev: whether the work's showing through `at` (on the hoist or tower) on screen.
func cut_showing(at: Vector3) -> bool:
	var d := game.hose.discharge()
	if game.camera.is_position_behind(at) or game.camera.is_position_behind(d):
		return false
	var near: bool = game.camera.global_position.distance_to(at) < game.camera.global_position.distance_to(d) - 3.0
	return near and game.camera.unproject_position(at).distance_to(game.camera.unproject_position(d)) < 60.0


func _barrier_cut() -> void:
	var bp: Array = []
	for p in game.humans():
		if p.zone != "deck" and p.position.y < 2.5 and bp.size() < 6:
			bp.append(Vector4(p.position.x, p.position.y + 0.5, p.position.z - CUT_BACK_STREET, CUT_R_STREET))
	var n := bp.size()
	while bp.size() < 6:
		bp.append(Vector4.ZERO)
	var mats: Array = []
	for b in game._spire_street.barriers:
		if b != null and is_instance_valid(b):
			_cut_mats_of(b, mats)
	var sent := [n, bp, mats.size()]
	if sent == _bar_sent:
		return
	_bar_sent = sent
	for m in mats:
		(m as ShaderMaterial).set_shader_parameter("cut_shared", false)
		(m as ShaderMaterial).set_shader_parameter("cut_n", n)
		(m as ShaderMaterial).set_shader_parameter("cut_p", bp)
		_bar_mats[m] = true


## The cut-away materials (and their outline passes) on a node and its children.
func _cut_mats_of(n: Node, out: Array) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var list: Array = [mi.material_override]
		if mi.mesh != null:
			for i in mi.mesh.get_surface_count():
				list.append(mi.get_surface_override_material(i))
		for m in list:
			while m != null and game._cut_made.has(m) and not out.has(m):
				out.append(m)
				m = (m as Material).next_pass
	for ch in n.get_children():
		_cut_mats_of(ch, out)


## Riverlight's tower job (not its tutorials): its screens and walkway take the see-through circle.
func wrap_site() -> bool:
	return RiverlightDeck.on and not game.spire and not game.tutorial and not game.bowen


## Roots go into _cut_next in walk order; when the round's list is done, it's flipped onto the stack.
func _queue_cut(n: Node, near: bool) -> void:
	if n != null and is_instance_valid(n):
		_cut_next.append([n, near])


func _walk_cuts() -> void:
	if _cut_queue.is_empty():
		return
	var end := Time.get_ticks_usec() + CUT_BUDGET_US
	while not _cut_queue.is_empty() and Time.get_ticks_usec() < end:
		var e: Array = _cut_queue.pop_back()
		var n = e[0]
		if not is_instance_valid(n):
			continue
		_give_cut_one(n, e[1])
		# (children pushed last-first, so they pop in the same order as the old one-frame walk)
		var kids: Array = (n as Node).get_children()
		for i in range(kids.size() - 1, -1, -1):
			_cut_queue.append([kids[i], e[1]])


func _give_cut(n: Node, near := false) -> void:
	_give_cut_one(n, near)
	for ch in n.get_children():
		_give_cut(ch, near)


## _give_cut for `n` alone, not what's under it.
func _give_cut_one(n: Node, near := false) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).material_override == null and (n as MeshInstance3D).mesh != null:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var s := mi.get_surface_override_material(i)
			var cut := _cut_of(s if s != null else mi.mesh.surface_get_material(i), near)
			if cut != null:
				mi.set_surface_override_material(i, cut)
	elif n is GeometryInstance3D:
		var gi := n as GeometryInstance3D
		var src: Material = gi.material_override
		if src == null:
			var mesh: Mesh = null
			if gi is MeshInstance3D:
				mesh = (gi as MeshInstance3D).mesh
			elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh != null:
				mesh = (gi as MultiMeshInstance3D).multimesh.mesh
			if mesh != null and mesh.get_surface_count() > 0:
				src = mesh.surface_get_material(0)
		var cut := _cut_of(src, near)
		if cut != null:
			gi.material_override = cut


func _cut_of(src: Material, near := false) -> Material:
	if src == null:
		return null
	if game._cut_made.has(src):
		return src
	var made: Dictionary = _near_mats if near else game._cut_mats
	if made.has(src):
		return made[src]
	if src is StandardMaterial3D and src.has_meta("net_cut"):
		# (the podium scaffold's shade cloth: see-through, so it takes its own cut shader. Round 5: it
		# covered the whole view of the bottom dogger at the column's foot on a climb day)
		var nm := ShaderMaterial.new()
		nm.shader = NET_CUT
		nm.set_shader_parameter("albedo", Color((src as StandardMaterial3D).albedo_color, NET_ALPHA))
		nm.set_shader_parameter("near_on", near)
		made[src] = nm
		game._cut_made[nm] = true
		return nm
	if not (src is ShaderMaterial and (src as ShaderMaterial).shader == F.TOON):
		return null
	var m := ShaderMaterial.new()
	m.shader = TOON_CUT
	for k in ["albedo", "emission_color", "rim_amount", "vc_ao", "paint_tex", "paint"]:
		var v = (src as ShaderMaterial).get_shader_parameter(k)
		if v != null:
			m.set_shader_parameter(k, v)
	var nxt: Material = src.get_meta("ink", src.next_pass)
	if nxt is ShaderMaterial and (nxt as ShaderMaterial).shader == F.OUTLINE:
		var o := ShaderMaterial.new()
		o.shader = OUTLINE_CUT
		for k in ["color", "thickness"]:
			var v = (nxt as ShaderMaterial).get_shader_parameter(k)
			if v != null:
				o.set_shader_parameter(k, v)
		F.inked(m, o)
		made[nxt] = o
		game._cut_made[o] = true
	if near:
		m.set_shader_parameter("near_on", true)
		if m.next_pass != null:
			(m.next_pass as ShaderMaterial).set_shader_parameter("near_on", true)
	made[src] = m
	game._cut_made[m] = true
	return m
