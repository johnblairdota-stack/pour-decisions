## A concrete pump line WEDGE clamp, the kind every pipe joint on the line uses
## (John, 2 Dec 2026: "the clamps that hold the pipes are actually all the wedge
## type that requires hit with a hammer").
##
## How the real one works (Conforms coupling checklist; WorkSafe Qld 2024
## clamp-failure alert): two half shells go round the joint with the rubber
## gasket inside. At the free ends each half has a lug; a flat tapered wedge
## runs through both lugs ALONG the pipe (John's photo, 5 Dec 2026), captive in one, and hammer blows drive it through,
## drawing the halves together until the gap between them closes (the
## Putzmeister ZX coupling on John's Bowen Hills truck photo, 1 Dec 2026). The wedge has a hole
## at its narrow end for a safety pin, which must be in. A wedge whose head has
## mushroomed out from years of blows is a hazard (metal flies off it), so a
## worn clamp shows one. Before the pin comes out there must be no pressure in
## the line (reverse to 0 bar first, John 29 Nov). To open: pin out, knock the
## wedge back (it stays on the clamp), smack the halves to break the grout,
## swing them open. To close: halves shut, hammer both down tight on the pipe,
## then hammer the wedge home and pin it.
##
## The clamp sits on a vertical riser: the pipe runs along local y, the hinge is
## at +x and the lugs and wedge at -x. Its state lives in the dictionary:
##   open  0 closed .. 1 swung wide open
##   drive 0 wedge knocked out (loose, gap between halves) .. 1 driven home
extends RefCounted
class_name WedgeClamp

const F := preload("res://scripts/factory.gd")

const LINE := 1.65           # how much bigger than life the line is drawn (tools/blender/line_gear.py)
const R := 0.1145 * LINE     # the hinge pin's distance from the pipe's middle
const LUG := 0.118 * LINE    # and the wedge's, on the far side
const WEDGE_OUT := 0.13      # m the wedge slides back up through the lugs when it's knocked out
const GAP_ROT := 0.12        # rad each half sits open by while the wedge is loose

## A fresh clamp (bright steel, a clean wedge) or one off the line (dull).
## `worn` gives the wedge a mushroomed head: the tell of a clamp near its end.
## `bolted`: the 2-BOLT clamp the Spire mast line uses instead (John, 30 Nov and
## 2 Dec): the same halves and lugs, two bolts and nuts through the lugs in place
## of the wedge, and no safety pin. Its `drive` is how far the nuts are done up.
static func make(fresh := false, worn := false, bolted := false) -> Dictionary:
	var root := Node3D.new()
	# (this clamp's own steel: line.gd flashes it when it weeps)
	var m: ShaderMaterial = F.color_mat(Color("c7d0da") if fresh else Color("8f9aa6"), true)
	(m.next_pass as ShaderMaterial).set_shader_parameter("thickness", F.PROP_OUTLINE * 1.5)
	m.set_shader_parameter("vc_ao", F.VC_AO)
	m.set_shader_parameter("paint_tex", F.paint_tex(F.PROPS_GLB))
	m.set_shader_parameter("paint", 0.6 if fresh else 1.0)
	var hinge := Vector3(R, 0, 0)
	var ha := Node3D.new()
	ha.position = hinge
	root.add_child(ha)
	var hb := Node3D.new()
	hb.position = hinge
	root.add_child(hb)
	# The two half shells with their hinge ears and lugs, each hung off the hinge pin
	ha.add_child(F.prop("ClampHalfA", {"clamp": m}))
	hb.add_child(F.prop("ClampHalfB", {"clamp": m}))
	# The wedge (Putzmeister ZX-type coupling, as on John's Bowen Hills photos, 1 Dec):
	# a flat tapered steel bar running through the lugs ALONG the pipe (John's photo
	# of a ZX-type clamp, 5 Dec: the wedge stands parallel to the pipe), the head at
	# the top for the hammer, driven DOWN along the pipe. It's captive in half A's lug:
	# knocked back (up) it only clears half B's slot, so the halves can open, and it
	# stays on the clamp. Driven home its taper pulls the halves together. (line.gd
	# turns a riser clamp so the lugs face the close-up camera.)
	var wedge := Node3D.new()
	wedge.position = Vector3(-R - LUG, 0.0, 0.0)
	ha.add_child(wedge)
	wedge.add_child(F.prop("ClampWedge"))
	# The head spread out and split by years of blows, on a worn one
	var mush := F.prop("ClampWedgeWorn")
	mush.visible = worn
	wedge.add_child(mush)
	# The safety pin through the hole in the wedge's thin end, below the lugs
	# (`pin` slides out of its holder, away from the pipe: 0 = home through the wedge)
	var holder := Node3D.new()
	holder.position = Vector3(0, -0.105, 0)
	holder.rotation.z = PI * 0.5
	wedge.add_child(holder)
	var pin := Node3D.new()
	holder.add_child(pin)
	pin.add_child(F.prop("ClampPin"))
	# The old grout crust round the joint (seen when it's open) and the new gasket
	var crust := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.105
	tm.outer_radius = 0.142
	tm.rings = 14
	tm.ring_segments = 6
	crust.mesh = tm
	crust.material_override = F.color_mat(Color("9b968a"))
	crust.visible = false
	root.add_child(crust)
	var gasket := F.prop("ClampSeal")
	gasket.visible = false
	root.add_child(gasket)
	var nuts: Node3D = null
	if bolted:
		wedge.visible = false
		wedge = null
		worn = false
		nuts = Node3D.new()
		hb.add_child(nuts)
		for by in [-0.026, 0.026]:
			var at := Vector3(-R - LUG, by, 0.0)
			var bolt: Node3D = F.cylinder(0.011, 0.16, F.mat("steel"), at, 8)
			bolt.rotation.x = PI * 0.5
			hb.add_child(bolt)
			var hd: Node3D = F.cylinder(0.019, 0.014, F.color_mat(Color("3b3d40")), at + Vector3(0, 0, -0.063), 6)
			hd.rotation.x = PI * 0.5
			hb.add_child(hd)
			var nut: Node3D = F.cylinder(0.019, 0.02, F.color_mat(Color("3b3d40")), at + Vector3(0, 0, 0.066), 6)
			nut.rotation.x = PI * 0.5
			nuts.add_child(nut)
	var c := {"node": root, "ha": ha, "hb": hb, "pin": pin, "crust": crust, "gasket": gasket, "mat": m,
		"wedge": wedge, "mush": mush, "worn": worn, "open": 0.0, "drive": 1.0, "bolted": bolted, "nuts": nuts}
	pose(c)
	return c

## Puts the halves and the wedge where `open` and `drive` say.
static func pose(c: Dictionary) -> void:
	var u: float = c.get("open", 0.0)
	var d: float = c.get("drive", 1.0)
	var gap := (1.0 - d) * GAP_ROT
	# (half A is the +z half: turning it +y swings its free end out to +z, away from B.
	# John, 4 Dec: they'd been swinging in through each other)
	(c["ha"] as Node3D).rotation.y = u * 1.35 + gap
	(c["hb"] as Node3D).rotation.y = -u * 1.35 - gap
	# (until they're hammered down onto the pipe's collars the halves sit proud and crooked)
	var tilt := (1.0 - float(c.get("seat", 1.0))) * 0.14
	(c["ha"] as Node3D).rotation.x = tilt
	(c["hb"] as Node3D).rotation.x = -tilt
	var nuts: Node3D = c.get("nuts")
	if nuts:
		# (the nuts back off the bolts as they're undone)
		nuts.position.z = (1.0 - d) * 0.03
	var w: Node3D = c.get("wedge")
	if w:
		# (driven home it's right through both lugs; knocked out it's slid back,
		# clear of B's slot but still in A's lug, and it opens with A)
		w.position.y = (1.0 - d) * WEDGE_OUT

## Shows the wedge's head mushroomed (a clamp that's started to weep), or true again.
static func set_worn(c: Dictionary, worn: bool) -> void:
	if c.get("wedge") == null:
		return
	c["worn"] = worn
	(c["mush"] as Node3D).visible = worn
