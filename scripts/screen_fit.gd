extends RefCounted
class_name ScreenFit
## Words standing on the slab (SPREAD IT, 1 POKE ... 4 BROOM) were cut off at the screen's edge
## ("EAD IT") and sat on people's name tags (round 5, 8 Dec). Before one shows, check where it
## lands on screen: well inside the edges, and not on a person's head.

const EDGE := 0.06        # share of the screen kept clear at the left
## Round 6 (10 Dec): the HUD bands are deeper than the edge margin. The truck strip takes about the
## bottom 15%, the top bar and the crew icons about the top 12%, the tower gauge the right edge, and
## words still slid under them. A word's whole box is kept out of them.
const TOP := 0.13
const BOTTOM := 0.17
const RIGHT := 0.08
const TAG_W := 170.0      # px (at 1080 tall): a name tag's box round the head point
const TAG_H := 70.0
const WORD_H := 0.45      # m: half the height of a slab word

## How a word of `half_w` m half-width at `at` (world) sits: OK, OFF (in a HUD band or past the
## screen's edge: hide it) or HEAD (on someone's name tag: lift it LIFT m; the lifted spot is
## checked too, and if that's no good either the word hides).
const OK := 0
const OFF := 1
const HEAD := 2
const LIFT := 2.2

static func check(g, at: Vector3, half_w: float) -> int:
	var r := _place(g, at, half_w)
	if r == HEAD:
		return HEAD if _place(g, at + Vector3(0, LIFT, 0), half_w) == OK else OFF
	return r

static func _place(g, at: Vector3, half_w: float) -> int:
	var cam = g.get("camera")
	if cam == null or not is_instance_valid(cam):
		return OK
	var c := cam as Camera3D
	if c.is_position_behind(at):
		return OFF
	var vp: Vector2 = c.get_viewport().get_visible_rect().size
	var right: Vector3 = c.global_transform.basis.x
	var up: Vector3 = c.global_transform.basis.y
	var pts := [c.unproject_position(at - right * half_w + up * WORD_H), c.unproject_position(at + right * half_w + up * WORD_H),
		c.unproject_position(at - right * half_w - up * WORD_H), c.unproject_position(at + right * half_w - up * WORD_H)]
	var box := Rect2(pts[0], Vector2.ZERO)
	for q in pts:
		box = box.expand(q)
	if box.position.x < vp.x * EDGE or box.end.x > vp.x * (1.0 - RIGHT) \
			or box.position.y < vp.y * TOP or box.end.y > vp.y * (1.0 - BOTTOM):
		return OFF
	var s := vp.y / 1080.0
	var people: Array = g.get("players") if g.get("players") != null else g.humans()
	for p in people:
		if p == null or not is_instance_valid(p) or not (p as Node3D).is_visible_in_tree():
			continue
		var head: Vector3 = (p as Node3D).global_position + Vector3(0, 1.9, 0)
		if c.is_position_behind(head):
			continue
		var hp := c.unproject_position(head)
		var tag := Rect2(hp - Vector2(TAG_W * 0.5, TAG_H) * s, Vector2(TAG_W, TAG_H * 1.6) * s)
		if tag.intersects(box):
			return HEAD
	return OK
