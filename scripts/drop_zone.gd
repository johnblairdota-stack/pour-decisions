## The drop zone (blind climb-day critique, 29 Nov: "crews stand under and beside loads, no drop
## zone"). While a load hangs on the tower crane's hook and is still well up, a red ring is
## painted on the floor under it: that's where it'd land if it came off. A person in it gets told
## to get out, and if they're still in it after a few seconds it costs them, once a load (so a load
## that swings over someone stood still gives them time to step clear). Low down (the last 2 m) the
## hands may come in to land it, as on a real site.
##
## It reads whichever crane day's running: Riverlight's lattice section (climb.gd), Spire's
## boom and adaptor lifts (mast_climb.gd), or an install / erection day's loads (mast_erect.gd).
## climb.gd owns it and calls update() every frame.
extends Node3D

const F := preload("res://scripts/factory.gd")
const CabSeat := preload("res://scripts/cab_seat.gd")

const MARGIN := 1.5        # m of clear ground round the load's own footprint
const LOW := 2.0           # m: below this over the floor, hands may come in to land it
const PENALTY := 5         # $ for staying under a load, once a load each person
const GRACE := 3.0         # s to step clear after the warning
const RED := Color("ff4d4d")

var game
var results              # climb_results.gd, told when someone walks under a load
var _disc: MeshInstance3D
var _rim: MeshInstance3D
var _word: Label3D
var _disc_mat: StandardMaterial3D
var _load_was: Node3D = null
var _r := 3.0
var _told := {}            # person -> true once charged, for the load that's up now
var _in_t := {}            # person -> s they've been in the ring
var _warned := {}          # person -> true once told, this load
var _t := 0.0

func setup(owner_game) -> void:
	game = owner_game
	top_level = true   # (world coordinates, whatever it hangs off)
	_disc_mat = StandardMaterial3D.new()
	_disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_disc_mat.albedo_color = Color(RED, 0.16)
	_disc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var dm := CylinderMesh.new()
	dm.top_radius = 1.0
	dm.bottom_radius = 1.0
	dm.height = 0.02
	dm.radial_segments = 40
	_disc = MeshInstance3D.new()
	_disc.mesh = dm
	_disc.material_override = _disc_mat
	_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_disc)
	var rim_mat := StandardMaterial3D.new()
	rim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rim_mat.albedo_color = RED
	var tm := TorusMesh.new()
	tm.inner_radius = 0.96
	tm.outer_radius = 1.0
	tm.rings = 48
	tm.ring_segments = 6
	_rim = MeshInstance3D.new()
	_rim.mesh = tm
	_rim.material_override = rim_mat
	_rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rim)
	# (the words lie on the floor at the ring's near edge, like paint: not floating)
	_word = F.label3d("DROP ZONE · KEEP CLEAR", 44, RED)
	_word.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	_word.no_depth_test = false
	_word.pixel_size = 0.009
	_word.rotation = Vector3(-PI * 0.5, 0, 0)
	add_child(_word)
	visible = false

## What's on the hook now and still up, or null.
func _hung() -> Node3D:
	var m = game.get("mast")
	if m != null and is_instance_valid(m) and m.active:
		if m.has_method("load_up") and not m.load_up():
			return null   # (an install / erection day's load sat on its seat, slings still on: not hanging)
		var l = m.get("_load")
		if l != null and is_instance_valid(l):
			return l
	var c = game.get("climb")
	if c != null and c.active and c.load != null and is_instance_valid(c.load) and c.stage in ["fly", "guide"]:
		return c.load
	return null

## The load's footprint radius on the floor, from its meshes, plus the margin.
func _radius_of(l: Node3D) -> float:
	var box := AABB()
	var first := true
	for n in l.find_children("*", "VisualInstance3D", true, false):
		var vi := n as VisualInstance3D
		if not vi.is_visible_in_tree():
			continue
		var b: AABB = vi.global_transform * vi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first:
		return 2.5 + MARGIN
	var half := Vector2(box.size.x, box.size.z).length() * 0.5
	return clampf(half, 1.0, 8.0) + MARGIN

## The floor under `at` (deck or ground) that the load would land on, or NAN if it's over nothing
## anyone walks on.
func _floor_under(at: Vector3) -> float:
	var deck_y: float = game.work_y
	if at.y > deck_y + 0.3 and game._walkable(Vector3(at.x, deck_y, at.z), "deck"):
		return deck_y
	if at.y > 0.3 and game._walkable(Vector3(at.x, 0.0, at.z), "ground"):
		return 0.0
	return NAN

func update(delta: float) -> void:
	_t += delta
	var l := _hung()
	if l != _load_was:
		_load_was = l
		_told = {}
		_in_t = {}
		_warned = {}
		if l != null:
			_r = _radius_of(l)
	elif l != null and fmod(_t, 0.5) < delta:
		# (a column section comes up off the roof lying flat and hangs plumb: its ring shrinks with it)
		_r = _radius_of(l)
	if l == null:
		visible = false
		return
	var at: Vector3 = l.global_position
	var fy := _floor_under(at)
	if is_nan(fy) or at.y - fy < LOW:
		visible = false
		return
	if not visible and game.autotest:
		print("[autotest]   drop zone: %s, %.1f m round, floor %.1f m" % [l.name, _r, fy])
	visible = true
	position = Vector3(at.x, fy + 0.04, at.z)
	_disc.scale = Vector3(_r, 1.0, _r)
	_rim.scale = Vector3(_r, 1.0, _r)
	_word.position = Vector3(0, 0.02, _r - 0.45)
	var someone_in := false
	for p in game.players:
		if p.bot or not is_instance_valid(p) or p.busy != "" or CabSeat.holder(game) == p or p.covering:
			continue   # (a bot, someone working a job there, a tag line, the dogging, up in the cab, or a seat
			# the leading hand's walking for them: his path, not theirs, 30 Nov critics)
		var d := Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length()
		if d > _r or absf(p.global_position.y - fy) > 1.5:
			_in_t.erase(p)
			continue
		someone_in = true
		var was := float(_in_t.get(p, -1.0))
		_in_t[p] = maxf(0.0, was) + delta
		if was < 0.0 and not _warned.has(p):
			_warned[p] = true
			# (the cost said up front, not only once it's charged: round 4 critic, 30 Dec)
			game.hud.toast("P%d %s: out from under the load! -$%d in %d s" % [p.index, p.char_name, PENALTY, int(GRACE)], 2.0)
			game.sfx.hit("horn")
			# (and big and red at the person: a safety call, not a faint line at the top. Round 6 sp_install_legs)
			game.pop("OUT FROM UNDER THE LOAD!", p.global_position + Vector3(0, 2.6, 0), Color(RED, 1.0))
		elif not _told.has(p) and float(_in_t[p]) >= GRACE:
			_told[p] = true
			game.hud.toast("P%d %s: still under the load. -$%d" % [p.index, p.char_name, PENALTY], 2.0)
			game.pop("UNDER THE LOAD · -$%d" % PENALTY, p.global_position + Vector3(0, 2.6, 0), Color(RED, 1.0))
			game.score.award(p, -PENALTY, "Under a load")
			if game.autotest:
				print("[autotest]   drop zone: P%d %s under %s (%s, busy '%s'), %.1f m off its middle" % [p.index, p.role, l.name, str(p.global_position), p.busy, d])
			if results != null:
				results.walked_under(p)
	# (it pulses while someone's in it)
	_disc_mat.albedo_color = Color(RED, 0.16 + (0.2 * (0.5 + 0.5 * sin(_t * 9.0)) if someone_in else 0.0))
