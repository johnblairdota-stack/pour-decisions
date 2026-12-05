## Riverlight's perimeter screens (John's pick C, 2 Dec 2026): blue edge screens right round both
## wings, as the July 2017 aerial of the real job shows, hung just outside the walkway round the
## building (riverlight_deck.gd's outline) from rail height down past the two floors under the deck.
## They're open where the hoist lands and across the boom tower's notch, where the riser, the tower
## ladder and the haul rope come up. They ride on the rig, so they climb with the deck, and they take
## the see-through circle round anyone behind them (main._wrap_site).
extends RefCounted

const Yard := preload("res://scripts/yard.gd")
const F := preload("res://scripts/factory.gd")
const RiverlightDeck := preload("res://scripts/riverlight_deck.gd")

const OUT := 0.25     # m outside the walkway's rail line
const LEAD := 0.9     # m the screens stand up past the walkway's rail: 2 m over the deck, as real screens lead the pour

## The screens round `outline`, on `rig`. `street_z`: the rail line along the street face;
## `gaps`: [x0, x1] spans along that face left open.
static func build(rig: Node3D, outline: PackedVector2Array, street_z: float, gaps: Array) -> Node3D:
	var node := Node3D.new()
	node.name = "EdgeScreens"
	rig.add_child(node)
	var grown: Array = Geometry2D.offset_polygon(outline, OUT, Geometry2D.JOIN_MITER)
	if grown.is_empty():
		return node
	var ring: PackedVector2Array = grown[0]
	var n := ring.size()
	for i in n:
		var a := ring[i]
		var b := ring[(i + 1) % n]
		var mid := (a + b) * 0.5
		var d := (b - a).normalized()
		var nin := Vector2(-d.y, d.x)
		if not Geometry2D.is_point_in_polygon(mid + nin * (OUT + 0.3), outline):
			nin = -nin
		var spans := [[a, b]]
		if absf(b.y - a.y) < 0.05 * maxf(1.0, absf(b.x - a.x)) and absf(mid.y - (street_z + OUT)) < 0.6:
			spans = RiverlightDeck._open(a, b, gaps)
		for s in spans:
			var p: Vector2 = s[0]
			var q: Vector2 = s[1]
			Yard.screen_line(node, Vector3(p.x, 0, p.y), Vector3(q.x, 0, q.y), Vector3(nin.x, 0, nin.y))
	F.bake(node)
	node.position.y = LEAD
	return node
