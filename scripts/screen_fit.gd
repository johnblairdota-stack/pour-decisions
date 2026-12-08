extends RefCounted
class_name ScreenFit
## Words standing on the slab (SPREAD IT, 1 POKE ... 4 BROOM) were cut off at the screen's edge
## ("EAD IT") and sat on people's name tags (round 5, 8 Dec). Before one shows, check where it
## lands on screen: well inside the edges, and not on a person's head.

const EDGE := 0.06        # share of the screen kept clear at each side
const HEAD_PX := 70.0     # px (at 1080 tall) a word keeps from a person's head

## How a word of `half_w` m half-width at `at` (world) sits: OK, OFF (near or past the screen's edge:
## hide it) or HEAD (on a person's name tag: lift it, LIFT m).
const OK := 0
const OFF := 1
const HEAD := 2
const LIFT := 1.3

static func check(g, at: Vector3, half_w: float) -> int:
	var cam = g.get("camera")
	if cam == null or not is_instance_valid(cam):
		return OK
	var c := cam as Camera3D
	if c.is_position_behind(at):
		return OFF
	var vp: Vector2 = c.get_viewport().get_visible_rect().size
	var right: Vector3 = c.global_transform.basis.x
	var a := c.unproject_position(at - right * half_w)
	var b := c.unproject_position(at + right * half_w)
	var mx := vp.x * EDGE
	var my := vp.y * EDGE
	for q in [a, b]:
		if q.x < mx or q.x > vp.x - mx or q.y < my or q.y > vp.y - my:
			return OFF
	var mid := (a + b) * 0.5
	var near := HEAD_PX * vp.y / 1080.0
	for p in g.humans():
		var head: Vector3 = p.global_position + Vector3(0, 1.9, 0)
		if c.is_position_behind(head):
			continue
		if c.unproject_position(head).distance_to(mid) < near:
			return HEAD
	return OK
