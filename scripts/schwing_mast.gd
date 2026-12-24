## The Schwing octagonal mast the SPB 35 stands on (the alternative to Putzmeister's square RS 850 column on
## Spire: John's company bought one, Aug 2026). Static builders, used by main.gd when Spire's boom kit is
## "schwing" (main.schwing_kit()).
##
## From Schwing's published papers (sources in the plan doc, 4 Dec 2026):
##   - Brochure: bolt-together octagonal sections, 4 m or 6 m, "16 reusable bolts" a joint; brackets welded
##     on every section for the ladder, the pipe holders and the work platform; prewelded climbing rails;
##     a 41-1/8 in (1045 mm) square floor opening; a four-part floor frame with a pin and wedges.
##   - SPB operating manual (02/2014): joint bolts M36 x 360, grade 10.9 (M27 Allen key, 36 mm socket);
##     3 floor frames, 272 kg each, 2 eccentric pins and guide rollers, 8 wedges; wedges in the TOP and
##     BOTTOM frames, never the middle one; cross frame 755 kg, held down on M36 grade 8.8 bolts (55 mm
##     socket); free-standing to 20 m on the cross frame.
##   - John's packing list: 3 x "tubular boom 6 M", 1475 kg each; the boom top part (860 kg, M24 lifting
##     eye nuts); a 4-railing work platform; galvanised tube supports with U-bolt stirrups on the pipe.
##   - Schwing's own drawings and photos of it (24 Dec): what the steel looks like, schwing_steel.gd.
## NOT published anywhere we found: the width across the flats. ACROSS is scaled off the brochure's photo
## of a climb (the rail holes are 480 mm apart in it). Measure one and fix it.
## The cross frame's size isn't published either (XF_R).

const F := preload("res://scripts/factory.gd")
const Steel := preload("res://scripts/schwing_steel.gd")

const ACROSS := 0.75          # m across the flats (ESTIMATE, off the photo)
const SECTION := 6.0          # m: John's three are 6 m (4 m also made)
const OPENING := 1.045        # m square, in every slab it climbs through
const BOLTS := 16             # a joint: a pair at each of the octagon's 8 corners (John, 11 Dec: "the bolts
                              # are paired on the edges of each face", from Schwing's drawing of the head part)
const PAIR := 0.11            # rad: each bolt of a pair sits this far round from its corner
const FRAME_W := 1.45         # m: the floor frame's outside, square (ESTIMATE, off the photo)
const XF_R := 1.9             # m: the cross frame's arms from the middle (ESTIMATE)
const XF_H := 0.45
const EYE := 0.36             # m: the top section's pin eyes, out from the middle each way
const EYE_Y := 0.48           # ...and up from its foot
const PIPE_OUT := 0.49        # m from the mast's middle to the delivery line, on holders off the +x flat
const STROKE := 0.48          # m: 19 in a lift of the climbing cylinders (brochure)

const WHITE := Color("eef0ee")
const RED := Color("d3202f")
const GALV := Color("b4bcc1")
const DARK := Color("2a2e33")

## Bolt `i`'s angle round the mast (0..15): pairs either side of each corner, a corner every 45 degrees
## with the flats facing x and z.
static func bolt_angle(i: int) -> float:
	return PI / 8.0 + float(i / 2) * PI / 4.0 + (PAIR if i % 2 == 1 else -PAIR)

## Where the sections join, m up from the foot: 6 m sections stacked down from the top (the boom top part
## sits on the top one), any short make-up at the foot.
static func joints(length: float) -> Array:
	var out: Array = []
	var y := length - SECTION
	while y > 0.6:
		out.append(y)
		y -= SECTION
	return out

## Dresses `col` (built along +y from 0) as the octagonal mast, `length` long: the tube with its paired
## bolt sleeves and two climbing rails (schwing_steel.gd), the pipe in its holders, the work platform round
## the top, two lifting eyes (node "Lugs") and the top section with its four pin eyes (node "Adaptor":
## main.spire_adaptor() hands that to the crane). `bare`: a length stood, nothing on top yet.
static func dress(col: Node3D, length: float, bare := false) -> void:
	var white := F.color_mat(WHITE)
	var red := F.color_mat(RED)
	var dark := F.color_mat(DARK)
	var js := joints(length)
	Steel.tube(col, ACROSS, 0.0, length, js, STROKE, white, dark, not bare)
	# The delivery line up the +x flat, in galvanised holders on the cross plates
	col.add_child(F.cylinder(0.07, length, red, Vector3(PIPE_OUT, length * 0.5, 0), 14))
	if bare:
		Steel.pipe_ends(col, PIPE_OUT, length, F.color_mat(GALV), dark)
	var hold: Array = []
	var ends: Array = [0.0] + js + [length]
	ends.sort()
	for k in ends.size() - 1:
		var y: float = ends[k] + 1.0
		while y < float(ends[k + 1]) - 0.4:
			hold.append(Steel.RS850._box(Vector3(PIPE_OUT - ACROSS * 0.5, 0.07, 0.3), Vector3((PIPE_OUT + ACROSS * 0.5) * 0.5, y, 0)))
			hold.append(Steel.RS850._disc(0.125, 0.03, Vector3(PIPE_OUT, y, 0), Vector3.ZERO, 12))
			y += 2.0
	if not hold.is_empty():
		col.add_child(Steel.RS850.merged(hold, F.color_mat(GALV)))
	if bare:
		return
	# The work platform round the top (4 railings), a body's height under the boom top part
	var py := length - 1.15
	var w := 2.4
	var grate := F.color_mat(Color("e3e5e2"))
	var kick := F.color_mat(Color("c3c7c6"))
	col.add_child(F.box(Vector3(w, 0.08, w), grate, Vector3(0.2, py, 0)))
	for side in 4:
		var along := Vector3(w, 0.06, 0.06) if side < 2 else Vector3(0.06, 0.06, w)
		var at := Vector3(0.2, 0, (w * 0.5) * (1.0 if side == 0 else -1.0)) if side < 2 else Vector3(0.2 + (w * 0.5) * (1.0 if side == 2 else -1.0), 0, 0)
		for hy in [0.55, 1.1]:
			col.add_child(F.box(along, grate, at + Vector3(0, py + hy, 0)))
		col.add_child(F.box(Vector3(along.x, 0.15, along.z), kick, at + Vector3(0, py + 0.08, 0)))
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			col.add_child(F.box(Vector3(0.06, 1.1, 0.06), grate, Vector3(0.2 + cx * w * 0.5, py + 0.55, cz * w * 0.5)))
	# Two M24 lifting eyes on the top (numbered, not just red)
	var lugs := Node3D.new()
	lugs.name = "Lugs"
	for i in 2:
		var sx: float = [-0.2, 0.2][i]
		var eye := Steel.lifting_eye(red)
		eye.position = Vector3(sx, length, 0)
		lugs.add_child(eye)
		var num := F.label3d(str(i + 1), 40, Color.WHITE)
		num.no_depth_test = false
		num.position = Vector3(sx * 2.2, length + 0.42, 0)
		lugs.add_child(num)
	col.add_child(lugs)
	# The top section the boom drops onto, its four pin eyes 0.36 out
	var top := Node3D.new()
	top.name = "Adaptor"
	var sec := Steel.top_section(ACROSS, EYE, EYE_Y)
	sec.position.y = length
	top.add_child(sec)
	col.add_child(top)

## One floor frame round the opening, its foot at `y` (world, in `parent`'s frame at the mast's middle):
## four beams bolted into a square on the slab, a guide roller on each side and, with `wedged`, its 8
## wedges driven in (two a side). With `pins`, the two supporting pins through the climbing rails, sat in
## the frame's forked posts (the column's weight comes down on them).
static func floor_frame(parent: Node3D, y: float, wedged: bool, pins := false) -> void:
	Steel.floor_frame(parent, y, ACROSS, FRAME_W, wedged, pins)

## The cross frame a free-standing mast is bolted to (755 kg): an octagon hub under the mast and four arms
## out on the diagonals, each held down on M36 bolts. Built from y 0 up.
static func cross_frame() -> Node3D:
	return Steel.cross_frame(ACROSS, XF_R, XF_H)

## One length lying on the roof for the set-up day (mast_erect.gd): built DOWN from its top at y 0, as
## zboom.section() is, with its rails, pipe and two lifting eyes on top.
static func section(length: float) -> Node3D:
	var n := Node3D.new()
	var body := Node3D.new()
	body.position.y = -length
	n.add_child(body)
	dress(body, length, true)
	# (it's an open tube: the end rings, dark inside)
	var white := F.color_mat(WHITE)
	n.add_child(Steel.end_ring(ACROSS, 0.0, true, white, F.color_mat(DARK)))
	n.add_child(Steel.end_ring(ACROSS, -length, false, white, F.color_mat(DARK)))
	for sx in [-0.2, 0.2]:
		var eye := Steel.lifting_eye(F.color_mat(RED))
		eye.position.x = sx
		n.add_child(eye)
	return n

## The work platform as it's flown on (543 kg, 4 railings): a grating square round the mast's top with
## its rails, its middle at the mast's centre.
static func platform_part() -> Node3D:
	var n := Node3D.new()
	var w := 2.4
	var grate := F.color_mat(Color("e3e5e2"))
	var kick := F.color_mat(Color("c3c7c6"))
	n.add_child(F.box(Vector3(w, 0.08, w), grate, Vector3(0.2, 0, 0)))
	for side in 4:
		var along := Vector3(w, 0.06, 0.06) if side < 2 else Vector3(0.06, 0.06, w)
		var at := Vector3(0.2, 0, (w * 0.5) * (1.0 if side == 0 else -1.0)) if side < 2 else Vector3(0.2 + (w * 0.5) * (1.0 if side == 2 else -1.0), 0, 0)
		for hy in [0.55, 1.1]:
			n.add_child(F.box(along, grate, at + Vector3(0, hy, 0)))
		n.add_child(F.box(Vector3(along.x, 0.15, along.z), kick, at + Vector3(0, 0.08, 0)))
	return n

## The top section as it lies on the roof, its middle at y 0.
static func top_part() -> Node3D:
	var n := Node3D.new()
	var sec := Steel.top_section(ACROSS, EYE, EYE_Y)
	sec.position.y = -0.13
	n.add_child(sec)
	return n
