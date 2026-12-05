## A scaffold stair tower (John's pick C for Riverlight, 2 Dec 2026): the way most of the crew get
## between the street and the deck on a real job, up flight after flight of temporary stairs. The
## Queensland scaffolding code wants stairs "wherever possible" and two ways up on a building this
## long: main.gd builds two, one beside the hoist and one at the pump end, and bots.gd walks them.
##
## Two flights a storey in a switchback: up the building side, turn on the landing at the far end,
## back up the outside, turn at the near end, and so on to the deck, where a short bridge crosses
## through the edge screens onto the walkway. Standards at the corners, handrails along every flight,
## shade mesh on the two faces away from the camera, so you can always watch people climbing.
##
## Someone at the foot (or at the top, on the deck) presses A to step on, then holds the stick up or
## down to climb or go down, flight by flight, and lets go to stop (bots just walk them).
## While they're on them their zone is "hoist" (on the move between the ground and the deck, as in
## the hoist's cage) with the meta "stair_s": how far along the stairs they are, in metres.
## main.gd builds it, calls handle() for each player and update() once a frame.
extends Node3D

const F := preload("res://scripts/factory.gd")
const GroundRoute := preload("res://scripts/ground_route.gd")

const LAND := 0.9          # m, each landing's length
const RUN := 2.4           # m, each flight's run (one 2.4 m scaffold bay)
const LANE := 1.0          # m, each flight's width
const SPEED := 4.2         # m/s along the stairs: game-quick, about 1.4 m of height a second (L9 in ~20 s)
const REACH := 1.0         # m from the foot or the top to step on

var corner := Vector2.ZERO          # the near (low x) end, building side (x, z)
var deck_at := Vector2.ZERO         # where the bridge lands on the deck's walkway
var top_y := 3.0                    # the deck's height: the stairs reach it
var path := PackedVector3Array()    # the line people walk, foot to deck
var _len := PackedFloat32Array()    # distance along it at each point
var _built_y := -1.0
var _storey := 3.0                  # m a storey, for the level on the climber's badge
var letter := "A"                   # on the signs: STAIRS A, STAIRS B
var _signs: Array = []
var _geo: Node3D

## `corner`: the tower's near end on the building side; `deck_at`: the walkway spot the top bridge
## lands on (same x as the near landing).
func setup(at_corner: Vector2, deck_spot: Vector2) -> void:
	corner = at_corner
	deck_at = deck_spot
	name = "StairTower"

func foot() -> Vector3:
	return Vector3(corner.x + LAND * 0.5, 0, corner.y + LANE * 2.0 + 0.7)

func top() -> Vector3:
	return Vector3(deck_at.x, top_y, deck_at.y)

## Builds the tower and the walking line for a deck at `y` (only when it's moved).
func rise_to(y: float, fh: float) -> void:
	if absf(y - _built_y) < 0.01:
		return
	_built_y = y
	top_y = y
	var n := maxi(1, int(round(y / fh)))
	var h := y / n
	_storey = h
	var x0 := corner.x
	var xa := x0 + LAND * 0.5
	var xb := x0 + LAND
	var xc := x0 + LAND + RUN
	var xd := xc + LAND * 0.5
	var za := corner.y + LANE * 0.5
	var zb := corner.y + LANE * 1.5
	path = PackedVector3Array()
	path.append(foot())
	for i in n:
		var y0 := i * h
		path.append(Vector3(xa, y0, za))
		path.append(Vector3(xb, y0, za))
		path.append(Vector3(xc, y0 + h * 0.5, za))
		path.append(Vector3(xd, y0 + h * 0.5, za))
		path.append(Vector3(xd, y0 + h * 0.5, zb))
		path.append(Vector3(xc, y0 + h * 0.5, zb))
		path.append(Vector3(xb, y0 + h, zb))
		path.append(Vector3(xa, y0 + h, zb))
	path.append(Vector3(xa, y, za))
	path.append(top())
	_len = PackedFloat32Array()
	var s := 0.0
	for i in path.size():
		if i > 0:
			s += path[i].distance_to(path[i - 1])
		_len.append(s)
	_build(n, h)

func length() -> float:
	return _len[_len.size() - 1] if _len.size() > 0 else 0.0

## A point `s` metres up the stairs, and the way they face there.
func at(s: float) -> Array:
	s = clampf(s, 0.0, length())
	for i in range(1, path.size()):
		if _len[i] >= s:
			var seg := _len[i] - _len[i - 1]
			var t := 0.0 if seg < 0.001 else (s - _len[i - 1]) / seg
			return [path[i - 1].lerp(path[i], t), path[i] - path[i - 1]]
	return [path[path.size() - 1], Vector3.FORWARD]

func rides(p) -> bool:
	return p.zone == "hoist" and p.has_meta("stair_s") and p.get_meta("stair_of", 0) == get_instance_id()

## Whether `at` (on the ground) is inside the tower's footprint, with a little room round it.
func blocks(at: Vector3) -> bool:
	return at.x > corner.x - 0.3 and at.x < corner.x + LAND * 2.0 + RUN + 0.3 \
			and at.y < 1.0 and at.z > corner.y - 0.3 and at.z < corner.y + LANE * 2.0 + 0.3

## At the foot or the top: A steps on. True while it's dealt with them (the cue's up).
func handle(p, near: String) -> bool:
	if not visible or p.has_meta("stair_s") or p.busy != "" or near != "":
		return false
	var up: bool = p.zone == "ground" and _flat(p.position).distance_to(_flat(foot())) < REACH
	var down: bool = p.zone == "deck" and _flat(p.position).distance_to(_flat(top())) < REACH
	if not (up or down):
		return false
	p.cue("action", "stairs " + ("up" if up else "down"))
	if p.action_pressed():
		p.zone = "hoist"
		p.set_meta("stair_s", 0.0 if up else length())
		p.set_meta("stair_dir", 1.0 if up else -1.0)
		p.set_meta("stair_of", get_instance_id())
	return true

## Walks everyone on the stairs along them; off at the top onto the deck, or at the foot.
func update(players: Array, delta: float, work_y: float) -> void:
	for p in players:
		if p.zone != "hoist" and p.has_meta("stair_s"):
			off(p)    # (put somewhere else by the game while they were on them)
		if not rides(p):
			continue
		var dir: float = p.get_meta("stair_dir")
		var speed: float = SPEED * p.pace
		if not p.ai:
			# A person climbs them: hold up to go up, down to go down, let go to stop on a flight or a
			# landing (John's pick, 4 Dec: the stairs are played, not watched). Off at either end.
			var push: float = -p.move_input().y
			if absf(push) < 0.25:
				p.say("L%d ▲▼" % (int(p.position.y / _storey + 0.15) + 1))
				p.animate(0.0)
				continue
			dir = signf(push)
			p.set_meta("stair_dir", dir)
			speed = SPEED * minf(1.0, absf(push) * 1.25)
		var s: float = float(p.get_meta("stair_s")) + dir * speed * delta
		var end := length() if dir > 0.0 else 0.0
		var done := (dir > 0.0 and s >= end) or (dir < 0.0 and s <= end)
		s = clampf(s, 0.0, length())
		p.set_meta("stair_s", s)
		var a: Array = at(s)
		var pos: Vector3 = a[0]
		var heading: Vector3 = a[1] * dir
		p.position = pos
		if Vector2(heading.x, heading.z).length() > 0.01:
			p.model.rotation.y = lerp_angle(p.model.rotation.y, atan2(heading.x, heading.z), minf(1.0, delta * 12.0))
		p._walk += delta * 11.0
		p.animate(0.0)
		if done:
			off(p)
			if dir > 0.0:
				p.zone = "deck"
				p.position = Vector3(deck_at.x, work_y, deck_at.y)
			else:
				p.zone = "ground"
				p.position = foot()
		else:
			# (the level they're passing and the way they're going, big enough to read on a TV)
			p.say("L%d %s" % [int(pos.y / _storey + 0.15) + 1, "▲" if dir > 0.0 else "▼"])

## Takes someone off the stairs where they are (the game resetting the crew).
static func off(p) -> void:
	if p.has_meta("stair_s"):
		p.remove_meta("stair_s")
		p.remove_meta("stair_dir")
		p.remove_meta("stair_of")

static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

# ------------------------------------------------------------------ the tower itself

func _build(n: int, h: float) -> void:
	if _geo != null:
		_geo.queue_free()
	_geo = Node3D.new()
	add_child(_geo)
	var steel := F.mat("steel")
	var rail := F.mat("orange")
	var tread := F.color_mat(Color("8a8f94"))
	var toe := F.mat("yellow_dark")
	var mesh := F.color_mat(Color("3b4a55"))
	var x0 := corner.x
	var x1 := x0 + LAND * 2.0 + RUN
	var z0 := corner.y
	var z1 := z0 + LANE * 2.0
	var top := n * h
	# Standards: the four corners and both ends of the flights, ground to rail height over the deck
	for x in [x0, x0 + LAND, x0 + LAND + RUN, x1]:
		for z in [z0, z0 + LANE, z1]:
			_geo.add_child(F.box(Vector3(0.06, top + 1.1, 0.06), steel, Vector3(x, (top + 1.1) * 0.5, z)))
	for i in n:
		var y0 := i * h
		var ym := y0 + h * 0.5
		# Landings: the far end half way up, the near end at each floor (and its ledgers)
		_geo.add_child(F.box(Vector3(LAND, 0.08, LANE * 2.0), tread, Vector3(x1 - LAND * 0.5, ym - 0.04, (z0 + z1) * 0.5)))
		_geo.add_child(F.box(Vector3(LAND, 0.08, LANE * 2.0), tread, Vector3(x0 + LAND * 0.5, y0 + h - 0.04, (z0 + z1) * 0.5)))
		for y in [ym, y0 + h]:
			for z in [z0, z1]:
				_geo.add_child(F.box(Vector3(x1 - x0, 0.05, 0.05), steel, Vector3((x0 + x1) * 0.5, y - 0.1, z)))
		# The two flights: up the building side to the far landing, back up the outside
		_flight(Vector3(x0 + LAND, y0, z0 + LANE * 0.5), Vector3(x0 + LAND + RUN, ym, z0 + LANE * 0.5), tread, steel)
		_flight(Vector3(x0 + LAND + RUN, ym, z0 + LANE * 1.5), Vector3(x0 + LAND, y0 + h, z0 + LANE * 1.5), tread, steel)
		# Handrails along the outside of the outer flight, and between the two
		for z in [z1, z0 + LANE]:
			var ya := ym if z == z1 else y0
			var yb := y0 + h if z == z1 else ym
			var xa := x0 + LAND + RUN
			var xb := x0 + LAND
			for dy in [0.5, 1.0]:
				_geo.add_child(F.beam(Vector3(xa if z == z1 else xb, ya + dy, z), Vector3(xb if z == z1 else xa, yb + dy, z), 0.04, rail))
		# Rails round the landings' open ends, with toe boards
		for y in [ym, y0 + h]:
			var ex := x1 if y == ym else x0
			for dy in [0.5, 1.0]:
				_geo.add_child(F.box(Vector3(0.05, 0.05, LANE * 2.0), rail, Vector3(ex, y + dy, (z0 + z1) * 0.5)))
			_geo.add_child(F.box(Vector3(0.03, 0.15, LANE * 2.0), toe, Vector3(ex, y + 0.075, (z0 + z1) * 0.5)))
	# Shade mesh on the two faces away from the camera (the building side and the near end), so the
	# street side and the far end stay open and you see people on the stairs
	_geo.add_child(F.box(Vector3(x1 - x0, top + 1.1, 0.02), mesh, Vector3((x0 + x1) * 0.5, (top + 1.1) * 0.5, z0 - 0.05)))
	_geo.add_child(F.box(Vector3(0.02, top + 1.1, z1 - z0), mesh, Vector3(x0 - 0.05, (top + 1.1) * 0.5, (z0 + z1) * 0.5)))
	# Ties back to the building at every second floor (a free-standing tower this tall would
	# need them: Qld scaffolding code), from the building-side standards to the slab edge, each
	# with its coupler plate on the slab
	var slab_z := deck_at.y - 0.85
	for i in range(2, n + 1, 2):
		for x in [x0, x0 + LAND, x0 + LAND + RUN, x1]:
			_geo.add_child(F.beam(Vector3(x, i * h - 0.25, z0), Vector3(x, i * h - 0.25, slab_z), 0.08, toe))
			_geo.add_child(F.box(Vector3(0.22, 0.22, 0.04), steel, Vector3(x, i * h - 0.25, slab_z)))
	# Which stair this is, on the scaffold itself: a big letter board on the street side every
	# second floor, and B wears a roof hood over its top flight, so the two read apart mid-climb
	# and in a wide shot, not only by their signs
	for i in range(1, n, 2):
		var lb := _board(letter, 1.1, 1.1, 150)
		lb.position = Vector3(x1 - LAND * 0.5, i * h + 2.0, z1 + 0.06)
		_geo.add_child(lb)
	if letter == "B":
		_geo.add_child(F.box(Vector3(x1 - x0 + 0.3, 0.06, z1 - z0 + 0.3), F.mat("yellow_dark"), Vector3((x0 + x1) * 0.5, top + 2.4, (z0 + z1) * 0.5)))
		for x in [x0, x1]:
			for z in [z0, z1]:
				_geo.add_child(F.box(Vector3(0.06, 1.3, 0.06), steel, Vector3(x, top + 1.75, z)))
	# The gate at the foot: a swing gate on its own post, latched shut, with the green scaffold tag
	# at eye height (inspected, safe to use)
	var gz := z1 + 0.05
	var gx0 := x0
	var gx1 := x0 + LAND
	for x in [gx0, gx1]:
		_geo.add_child(F.box(Vector3(0.06, 1.2, 0.06), steel, Vector3(x, 0.6, gz)))
	var leaf := Vector3(gx0 + 0.06, 0, gz)
	var lw := LAND - 0.12
	for gy in [0.12, 1.0]:
		_geo.add_child(F.box(Vector3(lw, 0.05, 0.05), rail, leaf + Vector3(lw * 0.5, gy, 0)))
	for gx in [0.0, lw]:
		_geo.add_child(F.box(Vector3(0.05, 0.93, 0.05), rail, leaf + Vector3(gx, 0.56, 0)))
	_geo.add_child(F.box(Vector3(lw, 0.85, 0.01), mesh, leaf + Vector3(lw * 0.5, 0.56, 0)))
	var tag := _board("SAFE", 0.34, 0.44, 40, Color("2fb34a"), Color.WHITE)
	tag.position = Vector3(gx1 + 0.25, 1.6, gz + 0.04)
	_geo.add_child(tag)
	# The bridge at the top: through the screens onto the walkway, with toe boards
	var bz0 := deck_at.y
	var bz1 := z0 + LANE * 0.5
	_geo.add_child(F.box(Vector3(LAND, 0.08, bz1 - bz0), tread, Vector3(x0 + LAND * 0.5, top - 0.04, (bz0 + bz1) * 0.5)))
	for x in [x0, x0 + LAND]:
		for dy in [0.5, 1.0]:
			_geo.add_child(F.box(Vector3(0.05, 0.05, bz1 - bz0), rail, Vector3(x, top + dy, (bz0 + bz1) * 0.5)))
		_geo.add_child(F.box(Vector3(0.03, 0.15, bz1 - bz0), toe, Vector3(x, top + 0.075, (bz0 + bz1) * 0.5)))
	# (the mesh across the bridge's opening is left out: that's the way in)
	F.bake(_geo)
	# Big word boards at the foot and over the bridge, clamped to the scaffold, so it's told from
	# the hoist and the tower's ladder by its name, not its look
	for sg in _signs:
		sg.queue_free()
	_signs = []
	for at in [[Vector3(x0 + LAND * 0.5, 2.5, z1 + 0.08), "STAIRS %s ▲" % letter], [Vector3(x0 + LAND * 0.5, top + 2.0, z1 + 0.08), "STAIRS %s ▼" % letter]]:
		var b := _board(at[1], 2.6, 0.7, 60)
		b.position = at[0]
		add_child(b)
		_signs.append(b)
		# (and the clamp tubes it hangs on)
		for dx in [-1.0, 1.0]:
			var cl := F.box(Vector3(0.05, 0.9, 0.05), F.mat("steel"), at[0] + Vector3(dx * 1.0, 0, -0.04))
			b.add_child(cl)
			cl.position = Vector3(dx * 1.0, 0, -0.04)

## A sign board facing the street (+z): a coloured panel with the words on its face.
func _board(text: String, w: float, hgt: float, size: int, bg := Color("1f2a33"), fg := Color("ffc72c")) -> Node3D:
	var n := Node3D.new()
	n.add_child(F.box(Vector3(w, hgt, 0.04), F.color_mat(bg), Vector3.ZERO, false))
	var l := F.label3d(text, size, fg)
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.no_depth_test = false
	l.outline_size = 0
	l.position = Vector3(0, 0, 0.03)
	GroundRoute.fit(l, w * 0.86, hgt * 0.75)
	n.add_child(l)
	return n

## One flight of stairs from `a` (bottom, centre of its foot) to `b` (top): stringers and treads.
func _flight(a: Vector3, b: Vector3, tread: Material, steel: Material) -> void:
	var steps := 8
	var along := Vector3(b.x - a.x, 0, 0)
	for side in [-1.0, 1.0]:
		var o := Vector3(0, 0, side * (LANE * 0.5 - 0.05))
		_geo.add_child(F.beam(a + o, b + o, 0.05, steel))
	for j in steps:
		var t := (j + 0.5) / steps
		var p := a.lerp(b, t)
		_geo.add_child(F.box(Vector3(absf(along.x) / steps * 0.9, 0.05, LANE - 0.1), tread, p))
