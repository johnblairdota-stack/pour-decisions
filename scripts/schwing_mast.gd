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
## NOT published anywhere we found: the width across the flats. ACROSS is our estimate (from the 1045 mm
## opening less the guide rollers and rails, and 1475 kg / 6 m of 10-12 mm plate). Measure one and fix it.
## The cross frame's size isn't published either (XF_R).

const F := preload("res://scripts/factory.gd")
const SchwingChannel := preload("res://scripts/schwing_channel.gd")

const ACROSS := 0.80          # m across the flats (ESTIMATE)
const SECTION := 6.0          # m: John's three are 6 m (4 m also made)
const OPENING := 1.045        # m square, in every slab it climbs through
const BOLTS := 16             # a joint: a pair at each of the octagon's 8 corners (John, 11 Dec: "the bolts
                              # are paired on the edges of each face", from Schwing's drawing of the head part)
const PAIR := 0.13            # rad: each bolt of a pair sits this far round from its corner
const FRAME_W := 1.75         # m: the floor frame's outside, square (ESTIMATE: round the 1045 opening)
const XF_R := 1.9             # m: the cross frame's arms from the middle (ESTIMATE)
const XF_H := 0.45
const STROKE := 0.48          # m: 19 in a lift of the climbing cylinders (brochure)

const WHITE := Color("eef0ee")
const RED := Color("d3202f")
const GALV := Color("b4bcc1")
const DARK := Color("2a2e33")
const FRAME := Color("ffc23d")   # (floor frames and wedges: site-yellow, as the game's other wedges)

## The radius to the octagon's corners, for a CylinderMesh of 8 sides turned so its flats face x and z.
static func corner_r(across := ACROSS) -> float:
	return across * 0.5 / cos(PI / 8.0)

## An octagonal prism `h` tall, `across` its flats, centred at `pos`.
static func octagon(across: float, h: float, mat: Material, pos: Vector3) -> MeshInstance3D:
	var m := F.cylinder(corner_r(across), h, mat, pos, 8)
	m.rotation.y = PI / 8.0
	return m

## Bolt `i`'s angle round the mast (0..15): pairs either side of each corner, a corner every 45 degrees
## with the flats facing x and z (as octagon() turns it).
static func bolt_angle(i: int) -> float:
	return PI / 8.0 + float(i / 2) * PI / 4.0 + (PAIR if i % 2 == 1 else -PAIR)

## How far out the bolts are: just clear of the tube, inside the flange's edge.
static func bolt_r() -> float:
	return (ACROSS * 0.5 + 0.05) / cos(PI / 8.0 - PAIR)

## Where the sections join, m up from the foot: 6 m sections stacked down from the top (the boom top part
## sits on the top one), any short make-up at the foot.
static func joints(length: float) -> Array:
	var out: Array = []
	var y := length - SECTION
	while y > 0.6:
		out.append(y)
		y -= SECTION
	return out

## Dresses `col` (built along +y from 0) as the octagonal mast, `length` long: the tube, the bolted
## flanges at the joints, the two channels with their lifting holes, the pipe in its tube supports, the work platform round
## the top, two lifting eyes (node "Lugs") and the boom top part with its four pin ears (node "Adaptor":
## main.spire_adaptor() hands that to the crane). `bare`: a length stood, nothing on top yet.
static func dress(col: Node3D, length: float, bare := false) -> void:
	var white := F.color_mat(WHITE)
	var red := F.color_mat(RED)
	var galv := F.color_mat(GALV)
	var dark := F.color_mat(DARK)
	var h := ACROSS * 0.5
	col.add_child(octagon(ACROSS, length, white, Vector3(0, length * 0.5, 0)))
	# The joints: a flange each side of the seam, 16 M36 bolts round them
	for y in joints(length):
		for dy in [-0.03, 0.03]:
			col.add_child(octagon(ACROSS + 0.16, 0.05, white, Vector3(0, y + dy, 0)))
		for i in BOLTS:
			var a := bolt_angle(i)
			col.add_child(F.cylinder(0.03, 0.2, dark, Vector3(cos(a) * bolt_r(), y, sin(a) * bolt_r()), 6))
	# The two channels down opposite flats: the climbing cylinders' lifting pins go in their holes, one
	# every stroke, and so do the crane's shackles
	SchwingChannel.build(col, h, 0.0, length, STROKE, 0.3, white, dark)
	# The delivery line up the +x flat, in galvanised tube supports with U-bolt stirrups every 3 m
	col.add_child(F.cylinder(0.07, length, red, Vector3(h + 0.1, length * 0.5, 0), 10))
	var sy := 1.5
	while sy < length - 0.5:
		col.add_child(F.box(Vector3(0.2, 0.08, 0.32), galv, Vector3(h + 0.06, sy, 0)))
		var u := F.cylinder(0.095, 0.03, galv, Vector3(h + 0.1, sy + 0.06, 0), 10)
		col.add_child(u)
		sy += 3.0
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
		var eye := F.cylinder(0.11, 0.04, red, Vector3(sx, length + 0.12, 0), 10)
		eye.rotation.x = PI * 0.5
		lugs.add_child(eye)
		var num := F.label3d(str(i + 1), 40, Color.WHITE)
		num.no_depth_test = false
		num.position = Vector3(sx * 2.2, length + 0.42, 0)
		lugs.add_child(num)
	col.add_child(lugs)
	# The boom top part's foot: an octagonal plate with the four pin ears the boom drops onto
	var top := Node3D.new()
	top.name = "Adaptor"
	top.add_child(octagon(ACROSS + 0.3, 0.26, white, Vector3(0, length + 0.13, 0)))
	for sx in [-0.36, 0.36]:
		for sz in [-0.36, 0.36]:
			top.add_child(F.box(Vector3(0.1, 0.32, 0.22), red, Vector3(sx, length + 0.42, sz)))
	col.add_child(top)

## One floor frame round the opening, its top at `y` (world, in `parent`'s frame at the mast's middle):
## four parts bolted into a square on the slab, a guide roller on each flat and, with `wedged`, its 8
## wedges driven in (two a side). With `pins`, the two supporting pins through the mast above it (the
## column's weight comes down on them).
static func floor_frame(parent: Node3D, y: float, wedged: bool, pins := false) -> void:
	var yel := F.color_mat(FRAME)
	var steel := F.color_mat(Color("6d7178"))
	var dark := F.color_mat(DARK)
	var red := F.color_mat(RED)
	var o := FRAME_W * 0.5
	var i := OPENING * 0.5
	var bw := o - i
	for s in [-1.0, 1.0]:
		parent.add_child(F.box(Vector3(FRAME_W, 0.16, bw), steel, Vector3(0, y + 0.08, s * (i + bw * 0.5))))
		parent.add_child(F.box(Vector3(bw, 0.16, OPENING), steel, Vector3(s * (i + bw * 0.5), y + 0.08, 0)))
		# (the four parts' bolted corners)
		for t in [-1.0, 1.0]:
			parent.add_child(F.box(Vector3(0.12, 0.2, 0.12), dark, Vector3(s * (o - 0.08), y + 0.1, t * (o - 0.08))))
	# guide rollers on the four flats
	for k in 4:
		var a := k * PI * 0.5
		var d := Vector3(cos(a), 0, sin(a))
		var roll := F.cylinder(0.08, 0.2, dark, d * (ACROSS * 0.5 + 0.08) + Vector3(0, y + 0.2, 0), 10)
		roll.rotation = Vector3(0, -a, PI * 0.5) if absf(d.x) > 0.5 else Vector3(PI * 0.5, 0, 0)
		parent.add_child(roll)
	if wedged:
		for k in 4:
			var a := k * PI * 0.5
			var d := Vector3(cos(a), 0, sin(a))
			var t := Vector3(-d.z, 0, d.x)
			for e in [-0.22, 0.22]:
				var w := F.box(Vector3(0.1, 0.24, 0.14), yel, d * (ACROSS * 0.5 + 0.06) + t * e + Vector3(0, y + 0.22, 0))
				w.rotation.y = -a
				parent.add_child(w)
	if pins:
		for s in [-1.0, 1.0]:
			var p := F.cylinder(0.05, 0.5, red, Vector3(0, y + 0.42, s * (ACROSS * 0.5 + 0.2)), 10)
			p.rotation.x = PI * 0.5
			parent.add_child(p)

## The cross frame a free-standing mast is bolted to (755 kg): a box hub under the mast and four arms out
## on the diagonals, each held down on M36 bolts. Built from y 0 up.
static func cross_frame() -> Node3D:
	var n := Node3D.new()
	n.name = "CrossFrame"
	var white := F.color_mat(WHITE)
	var dark := F.color_mat(DARK)
	var bolt := F.color_mat(Color("8d9196"))
	n.add_child(F.box(Vector3(1.3, XF_H, 1.3), white, Vector3(0, XF_H * 0.5, 0)))
	n.add_child(octagon(ACROSS + 0.16, 0.06, white, Vector3(0, XF_H + 0.03, 0)))
	for k in 4:
		var a := PI * 0.25 + k * PI * 0.5
		var arm := Node3D.new()
		arm.rotation.y = -a
		n.add_child(arm)
		arm.add_child(F.box(Vector3(XF_R - 0.55, XF_H, 0.42), white, Vector3((XF_R + 0.55) * 0.5, XF_H * 0.5, 0)))
		arm.add_child(F.box(Vector3(0.5, 0.04, 0.7), dark, Vector3(XF_R - 0.25, XF_H + 0.02, 0)))
		for sz in [-0.24, 0.24]:
			arm.add_child(F.cylinder(0.036, 0.16, bolt, Vector3(XF_R - 0.25, XF_H + 0.1, sz), 6))
			arm.add_child(F.cylinder(0.055, 0.06, bolt, Vector3(XF_R - 0.25, XF_H + 0.05, sz), 6))
	for i in BOLTS:
		var a := bolt_angle(i)
		n.add_child(F.cylinder(0.03, 0.12, bolt, Vector3(cos(a) * bolt_r(), XF_H + 0.08, sin(a) * bolt_r()), 6))
	return n

## One length lying on the roof for the set-up day (mast_erect.gd): built DOWN from its top at y 0, as
## zboom.section() is, with its rails, pipe and two lifting eyes on top.
static func section(length: float) -> Node3D:
	var n := Node3D.new()
	var body := Node3D.new()
	body.position.y = -length
	n.add_child(body)
	dress(body, length, true)
	# (its bolted flange at each end, the 16 holes the M36s go through)
	for y in [-0.03, -length + 0.03]:
		n.add_child(octagon(ACROSS + 0.16, 0.05, F.color_mat(WHITE), Vector3(0, y, 0)))
	# (it's an open tube: dark inside)
	for y in [0.0, -length]:
		n.add_child(octagon(ACROSS - 0.06, 0.006, F.color_mat(DARK), Vector3(0, y, 0)))
	for sx in [-0.2, 0.2]:
		var eye := F.cylinder(0.11, 0.04, F.color_mat(RED), Vector3(sx, 0.12, 0), 10)
		eye.rotation.x = PI * 0.5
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

## The boom top part as it lies on the roof: the octagonal plate and the four pin ears.
static func top_part() -> Node3D:
	var n := Node3D.new()
	n.add_child(octagon(ACROSS + 0.3, 0.26, F.color_mat(WHITE), Vector3.ZERO))
	for sx in [-0.36, 0.36]:
		for sz in [-0.36, 0.36]:
			n.add_child(F.box(Vector3(0.1, 0.32, 0.22), F.color_mat(RED), Vector3(sx, 0.29, sz)))
	return n
