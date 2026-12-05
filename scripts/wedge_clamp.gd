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

const R := 0.25              # the clamp's ring radius (line.gd CLAMP_R)
const WEDGE_OUT := 0.3      # m the wedge slides back across the lugs when it's knocked out
const GAP_ROT := 0.12        # rad each half sits open by while the wedge is loose

## A fresh clamp (bright steel, a clean wedge) or one off the line (dull).
## `worn` gives the wedge a mushroomed head: the tell of a clamp near its end.
## `bolted`: the 2-BOLT clamp the Spire mast line uses instead (John, 30 Nov and
## 2 Dec): the same halves and lugs, two bolts and nuts through the lugs in place
## of the wedge, and no safety pin. Its `drive` is how far the nuts are done up.
static func make(fresh := false, worn := false, bolted := false) -> Dictionary:
	var root := Node3D.new()
	var m: Material = F.color_mat(Color("c7d0da") if fresh else Color("8f9aa6"), true)
	(m.next_pass as ShaderMaterial).set_shader_parameter("thickness", F.PROP_OUTLINE * 1.5)
	var hinge := Vector3(R, 0, 0)
	var ha := Node3D.new()
	ha.position = hinge
	root.add_child(ha)
	var hb := Node3D.new()
	hb.position = hinge
	root.add_child(hb)
	# The two ribbed half shells (tools/blender/props.py), each hung off the hinge
	ha.add_child(F.prop("ClampHalfA", {"clamp": m}))
	hb.add_child(F.prop("ClampHalfB", {"clamp": m}))
	# Hinge knuckle
	root.add_child(F.cylinder(0.05, 0.22, F.mat("navy"), hinge, 8))
	# The lugs at the free ends, one on each half, with the wedge's slot through them
	var lug_x := -R * 2.0 - 0.05
	ha.add_child(F.box(Vector3(0.2, 0.13, 0.05), m, Vector3(lug_x - 0.035, 0.0, 0.032)))
	hb.add_child(F.box(Vector3(0.2, 0.13, 0.05), m, Vector3(lug_x - 0.035, 0.0, -0.032)))
	# The wedge (Putzmeister ZX-type coupling, as on John's Bowen Hills photos, 1 Dec):
	# a flat tapered steel bar running through the lugs ALONG the pipe (John's photo
	# of a ZX-type clamp, 5 Dec: the wedge stands parallel to the pipe). It's built
	# along its own z and turned so that z runs up the pipe (local +y): the fat end
	# and head at the top for the hammer, driven DOWN along the pipe. It's captive in
	# half A's lug: knocked back (up) it only clears half B's slot, so the halves can
	# open, and it stays on the clamp. Driven home its taper pulls the halves together. (line.gd turns a riser clamp so the lugs face the close-up camera
	# and the head faces the ladder.)
	var wedge := Node3D.new()
	# (through the lugs' outer tips, so it sits proud and reads from across the site: John, 4 Dec)
	wedge.position = Vector3(lug_x - 0.1, 0.0, 0.0)
	wedge.rotation.x = -PI * 0.5     # (its z up the pipe)
	ha.add_child(wedge)
	var bar := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.07
	cm.bottom_radius = 0.032
	cm.height = 0.6
	cm.radial_segments = 4
	cm.rings = 1
	bar.mesh = cm
	# (along +z: the fat end out on A's side, the thin end through B's lug)
	bar.rotation.x = PI * 0.5
	bar.material_override = F.color_mat(Color("3b4046") if not fresh else Color("4a5058"), true)
	wedge.add_child(bar)
	# The head the hammer hits: square and true on a good one, spread out and
	# rusty (mushroomed) on a worn one
	wedge.add_child(_head(worn))
	# The safety pin down through the hole in the wedge's thin end, past B's lug
	# (`pin` slides up out of its holder: 0 = home through the wedge)
	var holder := Node3D.new()
	holder.position = Vector3(0, 0, -0.24)
	wedge.add_child(holder)
	var pin := Node3D.new()
	holder.add_child(pin)
	var shank: Node3D = F.cylinder(0.012, 0.16, F.mat("red"), Vector3.ZERO, 6)
	pin.add_child(shank)
	var loop := MeshInstance3D.new()
	var lt := TorusMesh.new()
	lt.inner_radius = 0.025
	lt.outer_radius = 0.035
	lt.rings = 10
	lt.ring_segments = 4
	loop.mesh = lt
	loop.material_override = F.mat("red")
	loop.rotation.x = PI * 0.5
	loop.position = Vector3(0, 0.1, 0)
	pin.add_child(loop)
	# The old grout crust in the groove (seen when it's open) and the new gasket
	var crust := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.15
	tm.outer_radius = 0.23
	tm.rings = 14
	tm.ring_segments = 6
	crust.mesh = tm
	crust.material_override = F.color_mat(Color("9b968a"))
	crust.visible = false
	root.add_child(crust)
	var gasket := MeshInstance3D.new()
	var gm := TorusMesh.new()
	gm.inner_radius = 0.16
	gm.outer_radius = 0.21
	gm.rings = 14
	gm.ring_segments = 6
	gasket.mesh = gm
	gasket.material_override = F.color_mat(Color("1d1f23"))
	gasket.visible = false
	root.add_child(gasket)
	var nuts: Node3D = null
	if bolted:
		wedge.visible = false
		wedge = null
		worn = false
		nuts = Node3D.new()
		hb.add_child(nuts)
		for by in [-0.04, 0.04]:
			var bolt: Node3D = F.cylinder(0.016, 0.17, F.mat("steel"), Vector3(lug_x, by, 0.0), 6)
			bolt.rotation.x = PI * 0.5
			hb.add_child(bolt)
			hb.add_child(F.box(Vector3(0.045, 0.045, 0.02), F.mat("navy"), Vector3(lug_x, by, -0.07)))
			nuts.add_child(F.box(Vector3(0.045, 0.045, 0.025), F.mat("navy"), Vector3(lug_x, by, 0.07)))
	var c := {"node": root, "ha": ha, "hb": hb, "pin": pin, "crust": crust, "gasket": gasket, "mat": m,
		"wedge": wedge, "worn": worn, "open": 0.0, "drive": 1.0, "bolted": bolted, "nuts": nuts}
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
		nuts.position.z = (1.0 - d) * 0.06
	var w: Node3D = c.get("wedge")
	if w:
		# (driven home it's right through both lugs; knocked out it's slid back,
		# clear of B's slot but still in A's lug, and it opens with A)
		w.position.y = (1.0 - d) * WEDGE_OUT

## Swaps the wedge's head for a mushroomed one (a clamp that's started to weep).
static func set_worn(c: Dictionary, worn: bool) -> void:
	if bool(c.get("worn", false)) == worn or c.get("wedge") == null:
		return
	c["worn"] = worn
	var w: Node3D = c["wedge"]
	for ch in w.get_children():
		if ch.has_meta("head"):
			ch.queue_free()
	w.add_child(_head(worn))

static func _head(worn: bool) -> Node3D:
	var head: Node3D
	if worn:
		head = F.cylinder(0.1, 0.045, F.color_mat(Color("8a5a3a"), true), Vector3(0, 0, 0.315), 10)
		head.rotation.x = PI * 0.5
	else:
		head = F.box(Vector3(0.13, 0.13, 0.05), F.color_mat(Color("2c3035"), true), Vector3(0, 0, 0.315))
	head.set_meta("head", true)
	return head
