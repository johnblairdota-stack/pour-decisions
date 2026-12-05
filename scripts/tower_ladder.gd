## The boom tower's ladder kit on Riverlight (John, 2 Dec 2026: "we need to be able to see players
## ascending ... on the Liebherr tower segments"): a safety cage of hoops round the ladder from
## head height up, and a rest platform beside it at every section joint, as a long climb up a
## tower ladder has on a real job. Climbers already go hand over hand (line._ladder); this is what
## they climb through, and main.gd gives them the see-through circle so you can watch them go.
##
## The ladder itself (line.gd: rails and rungs on the tower's street-side +x face) is unchanged.
## main.gd builds this, and calls rise_to() once a frame, which rebuilds only when the tower grows.
extends Node3D

const F := preload("res://scripts/factory.gd")

const CAGE_FROM := 2.4     # m: the cage starts at head height, so you step on at the foot
const HOOP_STEP := 0.9     # m between hoops
const HOOP_R := 0.38       # m: round the climber's back
const PLAT_EVERY := 1      # a rest platform at every section joint (4.14 m: AS 1657 wants one at least every 6 m)
const PLAT_W := 0.75       # m along the face
const PLAT_D := 0.75       # m out from the face
const FRAME_CLEAR := 5.0   # m: none this close under the tower's head, where the climbing frame rides

var ladder := Vector3.ZERO   # the ladder's foot, mid rails (x on the rails, z between them)
var face_x := 0.0            # the tower's street-side face
var _built := ""
var _geo: Node3D

func setup(ladder_at: Vector3, tower_face_x: float) -> void:
	ladder = ladder_at
	face_x = tower_face_x
	name = "TowerLadderKit"

## Builds the cage up to `top` (the ladder's top) and the rest platforms at the joints of a tower
## `sections` sections of `ls` m tall (only when one of them has changed).
func rise_to(top: float, sections: int, ls: float) -> void:
	var key := "%.2f/%d" % [top, sections]
	if key == _built:
		return
	_built = key
	if _geo != null:
		_geo.queue_free()
	_geo = Node3D.new()
	add_child(_geo)
	var steel := F.mat("yellow_dark")
	var grate := F.color_mat(Color("8a8f94"))
	var rail := F.mat("orange")
	# The cage: hoops from one rail out round the back of whoever's climbing to the other, and the
	# straps that tie them together
	var hoop := func(a: float, hy: float) -> Vector3:
		return Vector3(ladder.x + cos(a) * HOOP_R * 2.0, hy, ladder.z + sin(a) * 0.3)
	var hoops := PackedFloat32Array()
	var y := CAGE_FROM
	while y < top - 0.3:
		hoops.append(y)
		y += HOOP_STEP
	var segs := 7
	for hy in hoops:
		for s in segs:
			var a0 := PI * (float(s) / segs - 0.5)
			var a1 := PI * (float(s + 1) / segs - 0.5)
			_geo.add_child(F.beam(hoop.call(a0, hy), hoop.call(a1, hy), 0.04, steel))
	if hoops.size() > 1:
		for a in [-PI * 0.3, 0.0, PI * 0.3]:
			_geo.add_child(F.beam(hoop.call(a, hoops[0]), hoop.call(a, hoops[hoops.size() - 1]), 0.03, steel))
	# Rest platforms beside the ladder on its far side from the riser, at every second joint up to
	# a little under the head
	var head := sections * ls
	for k in range(PLAT_EVERY, sections + 1, PLAT_EVERY):
		var py := k * ls
		if py > head - FRAME_CLEAR or py > top - 1.0:
			break
		var z1 := ladder.z - 0.35         # (the ladder's near rail, less a hand's breadth)
		var z0 := z1 - PLAT_W
		var x0 := face_x + 0.05
		var x1 := x0 + PLAT_D
		_geo.add_child(F.box(Vector3(x1 - x0, 0.06, z1 - z0), grate, Vector3((x0 + x1) * 0.5, py - 0.025, (z0 + z1) * 0.5)))
		# (a frame round the grating, and toe boards on the two open sides)
		_geo.add_child(F.box(Vector3(x1 - x0 + 0.06, 0.1, 0.05), steel, Vector3((x0 + x1) * 0.5, py - 0.05, z1)))
		_geo.add_child(F.box(Vector3(x1 - x0, 0.15, 0.03), steel, Vector3((x0 + x1) * 0.5, py + 0.075, z0)))
		_geo.add_child(F.box(Vector3(0.03, 0.15, z1 - z0), steel, Vector3(x1, py + 0.075, (z0 + z1) * 0.5)))
		for dy in [0.5, 1.0]:
			# (rails on the two open sides: the far end and out from the tower)
			_geo.add_child(F.box(Vector3(x1 - x0, 0.04, 0.04), rail, Vector3((x0 + x1) * 0.5, py + dy, z0)))
			_geo.add_child(F.box(Vector3(0.04, 0.04, z1 - z0), rail, Vector3(x1, py + dy, (z0 + z1) * 0.5)))
		for c in [Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z0)]:
			_geo.add_child(F.box(Vector3(0.04, 1.0, 0.04), rail, Vector3(c.x, py + 0.5, c.y)))
		# (and the brackets it hangs on, back to the section's leg)
		_geo.add_child(F.beam(Vector3(x1, py - 0.05, (z0 + z1) * 0.5), Vector3(x0, py - 0.6, (z0 + z1) * 0.5), 0.03, steel))
	F.bake(_geo)
