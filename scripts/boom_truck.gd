## The truck boom's truck: an SCP truck-mounted boom pump, as John saw one on the Showgrounds pour at
## Bowen Hills (1 Dec 2026): a white Putzmeister on a three-axle truck, SCP's red graphics down its
## side, the hopper at the back, and four "flex" outriggers. Each leg is red and white striped, with a
## round black foot that comes down on a black square pad, and on the side the boom pours to the pad
## sits on timber dunnage. Pink squares sprayed on the ground mark where the pads go.
##
## Built in the pump unit's own frame (line.gd's pump_unit): x along the truck to the hopper at the
## back (the cab's at -x), z across it, +z towards the slab. The legs keep the old node names (Beam,
## Foot, Pad) so line.gd's set_outriggers drives them.
extends RefCounted

const F := preload("res://scripts/factory.gd")

const WHITE := Color("eef0ee")
const RED := Color("c8202a")
const BLACK := Color("1d1f22")
const PINK := Color("ff4fa3")
const TIMBER := Color("a8794a")
## Where the legs stand along the truck (the stations rig0..3 are set to match, in main.gd)
const LEGS := [Vector3(-3.4, 0, -1), Vector3(-3.4, 0, 1), Vector3(2.4, 0, -1), Vector3(2.4, 0, 1)]
const REACH := 1.6      # m each leg's beam goes out past its stowed spot

static func build(unit: Node3D, legs: Array, pour_side := 1.0) -> void:
	var white := F.color_mat(WHITE, true)
	var red := F.color_mat(RED)
	var dark := F.color_mat(Color("3a3d42"))
	var black := F.color_mat(BLACK)
	var body := Node3D.new()
	body.name = "TruckBody"
	unit.add_child(body)
	# Chassis rails, the cab out front with its windscreen and bumper, a beacon on the roof
	body.add_child(F.box(Vector3(9.2, 0.42, 1.0), dark, Vector3(-0.4, 0.82, 0)))
	body.add_child(F.box(Vector3(2.1, 2.1, 2.45), white, Vector3(-4.55, 2.0, 0)))
	body.add_child(F.box(Vector3(0.06, 0.85, 2.15), F.color_mat(Color("27405e")), Vector3(-5.62, 2.45, 0)))
	body.add_child(F.box(Vector3(0.25, 0.35, 2.45), black, Vector3(-5.6, 0.95, 0)))
	body.add_child(F.cylinder(0.11, 0.16, F.color_mat(Color("ff9a1a"), false, Color("ff7a1a")), Vector3(-4.2, 3.12, 0), 10))
	# Wheels: a steer axle under the cab and three at the back
	for ax in [-4.5, 0.4, 1.6, 2.8]:
		for sd in [-1.0, 1.0]:
			var w := F.cylinder(0.52, 0.42, black, Vector3(ax, 0.52, sd * 1.05), 16)
			w.rotation.x = PI * 0.5
			body.add_child(w)
	# The body over the rails: white, SCP's red band along each side, the boom's pedestal on top
	body.add_child(F.box(Vector3(5.6, 0.95, 2.4), white, Vector3(-0.7, 1.52, 0)))
	for sd in [-1.0, 1.0]:
		body.add_child(F.box(Vector3(4.6, 0.42, 0.04), red, Vector3(-0.9, 1.5, sd * 1.22)))
		var scp := Label3D.new()
		scp.text = "SCP"
		scp.font_size = 72
		scp.pixel_size = 0.008
		scp.modulate = Color.WHITE
		scp.outline_size = 0
		scp.position = Vector3(-0.3, 1.5, sd * 1.25)
		scp.rotation.y = 0.0 if sd > 0 else PI
		body.add_child(scp)
	# (the boom's pedestal: main.gd stands the boom's head on it)
	body.add_child(F.box(Vector3(1.5, 1.3, 1.6), white, Vector3(-1.6, 2.6, 0)))
	# The pump at the back: the trailer pump's model gives way to the truck's own (its hopper stays)
	var trailer := unit.get_node_or_null("LinePump") as Node3D
	if trailer != null:
		trailer.visible = false
	body.add_child(F.box(Vector3(1.3, 1.1, 1.9), dark, Vector3(2.45, 1.35, 0)))
	for sd in [-0.4, 0.4]:
		var cyl := F.cylinder(0.16, 2.6, F.color_mat(Color("9ea3a8")), Vector3(1.2, 1.05, sd), 10)
		cyl.rotation.z = PI * 0.5
		body.add_child(cyl)
	# Each leg: the outrigger box (white), a striped leg, a round black foot, its pad, and (on the
	# pour side) timber dunnage under the pad
	for c in LEGS:
		var leg := Node3D.new()
		leg.position = Vector3(c.x, 1.25, 0)
		var beam := Node3D.new()
		beam.name = "Beam"
		var bx := F.box(Vector3(0.38, 0.38, 1.0), white)
		beam.add_child(bx)
		leg.add_child(beam)
		var foot := Node3D.new()
		foot.name = "Foot"
		for i in 5:
			# (red and white bands down the leg)
			foot.add_child(F.cylinder(0.12, 0.22, red if i % 2 == 0 else white, Vector3(0, -0.11 - 0.22 * i, 0), 10))
		foot.add_child(F.cylinder(0.27, 0.07, black, Vector3(0, -1.135, 0), 16))
		leg.add_child(foot)
		var pad := Node3D.new()
		pad.name = "Pad"
		pad.add_child(F.box(Vector3(0.95, 0.07, 0.95), black, Vector3(0, -1.21, 0)))
		leg.add_child(pad)
		if c.z * pour_side > 0.0:
			var dun := Node3D.new()
			dun.name = "Dunnage"
			for j in 4:
				dun.add_child(F.box(Vector3(0.24, 0.07, 1.3), F.color_mat(TIMBER), Vector3(-0.39 + 0.26 * j, -1.25 + 0.0, 0)))
			leg.add_child(dun)
			# (the pad sits up on the timber)
			pad.position.y = 0.07
		leg.set_meta("side", c.z)
		unit.add_child(leg)
		legs.append(leg)
		# The pink square sprayed on the ground where this leg's pad goes
		var mark := Node3D.new()
		mark.name = "PadMark%d" % legs.size()
		var z: float = c.z * (0.6 + REACH)
		for e in [[Vector3(0, 0, -0.55), Vector3(1.1, 0.01, 0.06)], [Vector3(0, 0, 0.55), Vector3(1.1, 0.01, 0.06)],
				[Vector3(-0.55, 0, 0), Vector3(0.06, 0.01, 1.1)], [Vector3(0.55, 0, 0), Vector3(0.06, 0.01, 1.1)]]:
			mark.add_child(F.box(e[1], F.color_mat(PINK), Vector3(c.x, 0.012, z) + e[0], false))
		var x1 := F.box(Vector3(1.4, 0.01, 0.05), F.color_mat(PINK), Vector3(c.x, 0.012, z), false)
		x1.rotation.y = PI * 0.25
		mark.add_child(x1)
		unit.add_child(mark)

## Drives one leg, 0 stowed .. 1 down on its pad: the beam goes out first (to 0.5), then the pad
## (and the dunnage) go down on the mark (0.55), then the leg comes down onto it (0.7 to 1).
static func pose_leg(leg: Node3D, u: float) -> void:
	var side: float = leg.get_meta("side")
	var out := clampf(u / 0.5, 0.0, 1.0)
	var beam: Node3D = leg.get_node("Beam")
	beam.scale.z = 1.0 + REACH * out
	beam.position.z = 0.5 * side * beam.scale.z
	var foot: Node3D = leg.get_node("Foot")
	foot.position.z = side * (0.6 + REACH * out)
	foot.visible = u > 0.05
	var down := clampf((u - 0.7) / 0.3, 0.0, 1.0)
	foot.position.y = 0.4 * (1.0 - down) + (0.07 if leg.has_node("Dunnage") else 0.0)
	var placed := u >= 0.55
	var pad: Node3D = leg.get_node("Pad")
	pad.position.z = side * (0.6 + REACH)
	pad.visible = placed
	var dun := leg.get_node_or_null("Dunnage") as Node3D
	if dun != null:
		dun.position.z = pad.position.z
		dun.visible = placed
