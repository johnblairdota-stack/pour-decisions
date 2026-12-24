## Builds the prototype's stylized meshes from primitives: materials, beams,
## lattice sections, chibi crew and props. Swap these for modelled assets later.
extends RefCounted

const TOON := preload("res://shaders/toon.gdshader")
const OUTLINE := preload("res://shaders/outline.gdshader")
const WINDOWS := preload("res://shaders/windows.gdshader")

## The site palette (W8): one family of concrete greys with a touch of warmth
## (fresh concrete, columns, core, the podium in Riverlight's charcoal), steel
## a cool grey rather than candy blue, so the hi-vis yellow and orange, the
## formwork ply and the job colours are what pop.
const COLORS := {
	"concrete": Color("bebdb7"),
	"column": Color("8b8e90"),
	"core": Color("bab9b3"),
	"yellow": Color("ffc72c"),
	"yellow_dark": Color("e0a800"),
	"orange": Color("ff7a1a"),
	"steel": Color("a8b5c1"),
	"pipe": Color("dce1e6"),
	"hose": Color("2b2b2b"),
	"navy": Color("24324f"),
	"skin": Color("f2c9a0"),
	"white": Color("f4f7fa"),
	"eye": Color("151515"),
	"cheek": Color("f08a7a"),
	"ply": Color("c48d55"),
	"wet": Color("8f949b"),
	"wet_full": Color("e9ecef"),
	"grass": Color("6a8a4c"),
	"road": Color("3c4048"),
	"river": Color("4f6660"),
	"tree": Color("4f8a4a"),
	"trunk": Color("7a5a3a"),
	"bridge": Color("c4c3bc"),
	"podium": Color("7c7f82"),
	"red": Color("ff4d4d"),
	"green": Color("7cd992"),
	"blue": Color("4fa3ff"),
	"rope": Color("d9c27a"),
	# The surroundings (scripts/surrounds.gd)
	"rock": Color("6b665c"),
	"palm": Color("5f8f3e"),
	"palm_trunk": Color("8a7a63"),
	"shed": Color("c9c6bd"),
	"shed_roof": Color("a9adb0"),
	"dry_grass": Color("a39a68"),
	"fairway": Color("7fae58"),
	"green_cut": Color("8cc063"),
	"sand": Color("e6d7aa"),
	"citycat_blue": Color("1f4f8f"),
}

## How much of the baked ambient occlusion shows (W3).
const VC_AO := 0.6

static var _cache := {}

static func mat(name: String, outlined := false) -> ShaderMaterial:
	var key := name + ("_o" if outlined else "")
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = TOON
	m.set_shader_parameter("albedo", COLORS.get(name, Color.MAGENTA))
	if outlined:
		var o := ShaderMaterial.new()
		o.shader = OUTLINE
		inked(m, o)
	_cache[key] = m
	return m

static func color_mat(c: Color, outlined := false, emission := Color.BLACK) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TOON
	m.set_shader_parameter("albedo", c)
	m.set_shader_parameter("emission_color", emission)
	if outlined:
		var o := ShaderMaterial.new()
		o.shader = OUTLINE
		inked(m, o)
	return m

## Gives `m` its ink line `o`, drawn after it. A look with no ink lines (Painted, the default) takes them
## all off, or everything outlined would be drawn twice for nothing.
static var _inked: Array = []       # WeakRef to each one that has a line
static var ink_on := true

static func inked(m: Material, o: Material) -> void:
	m.next_pass = o
	m.set_meta("ink", o)
	_inked.append(weakref(m))
	if not ink_on:
		# (once whoever's making it is done setting it up)
		_ink_one.call_deferred(m)

static func _ink_one(m: Material) -> void:
	m.next_pass = m.get_meta("ink") if ink_on else null

static func ink_lines(on: bool) -> void:
	ink_on = on
	var live: Array = []
	for w in _inked:
		var m = (w as WeakRef).get_ref()
		if m != null:
			_ink_one(m)
			live.append(w)
	_inked = live

static func window_mat(frame: Color, lit_ratio: float, glow := 1.2, glass := Color(0.20, 0.30, 0.46)) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = WINDOWS
	m.set_shader_parameter("frame_color", frame)
	m.set_shader_parameter("glass_color", glass)
	m.set_shader_parameter("lit_ratio", lit_ratio)
	m.set_shader_parameter("glow", glow)
	return m

## Riverlight's own facade (white slab bands, dark glass, charcoal panels)
static func riverlight_mat() -> ShaderMaterial:
	var m := window_mat(Color("ecebe8"), 0.0, 0.0, Color("6f818a"))
	m.set_shader_parameter("riverlight", true)
	m.set_shader_parameter("cell", Vector2(1.5, 3.0))
	m.set_shader_parameter("panel_color", Color("2e3136"))
	return m

static func flat_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

static func box(size: Vector3, material: Material, pos := Vector3.ZERO, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = material
	mi.position = pos
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func sphere(radius: float, material: Material, pos := Vector3.ZERO, hemisphere := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * (1.0 if hemisphere else 2.0)
	sm.is_hemisphere = hemisphere
	sm.radial_segments = 24
	sm.rings = 12
	mi.mesh = sm
	mi.material_override = material
	mi.position = pos
	return mi

static func cylinder(radius: float, height: float, material: Material, pos := Vector3.ZERO, sides := 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = sides
	mi.mesh = cm
	mi.material_override = material
	mi.position = pos
	return mi

## A square-section beam between two points.
static func beam(a: Vector3, b: Vector3, thickness: float, material: Material) -> MeshInstance3D:
	var d := b - a
	var mi := box(Vector3(thickness, thickness, d.length()), material)
	var dir := d.normalized()
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	mi.transform = Transform3D(Basis.looking_at(dir, up), (a + b) * 0.5)
	return mi

## Stretches a 1 m tall (along y) mesh between two points, for a rope, a
## sling or a pipe; hidden while it's shorter than `min_len`.
static func stretch(m: MeshInstance3D, a: Vector3, b: Vector3, min_len := 0.01) -> void:
	var d := b - a
	var ln := d.length()
	if ln < min_len:
		m.visible = false
		return
	m.visible = true
	var dir := d / ln
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	m.transform = Transform3D(Basis.looking_at(dir, up) * Basis(Vector3.RIGHT, -PI * 0.5), (a + b) * 0.5)
	m.scale = Vector3(1, ln, 1)

## One Liebherr HC tower section, base at y = 0. Modelled 2.3 m square and
## 4.14 m tall (tools/blender/liebherr.py); its four posts, four faces and its
## ladder are separate parts, so a dropped one bends apart. `bolted` puts the
## joint's eight bolts through its foot: only for one that stands on another.
static func lattice_section(height: float, width: float, bolted := false) -> Node3D:
	var g := prop("MastSection", {}, TOWERS)
	if bolted:
		g.add_child(prop("MastBolts", {}, TOWERS))
	if not is_equal_approx(height, 4.14) or not is_equal_approx(width, 2.3):
		g.scale = Vector3(width / 2.3, height / 4.14, width / 2.3)
	return g

## A chibi crew member, about 1.3 m tall, facing +Z. Returns the root with
## named parts so scripts can animate arms, legs and head.
## The crew model, built in Blender (tools/blender/crew.py, assets/crew/crew.glb).
## It keeps the joints the game animates: LegL and LegR swing at the hip (the
## knees look after themselves: crew_rig.gd), ArmL and ArmR pivot at the
## shoulder with the hand HAND down, Head at HEAD_Y with EyeL and EyeR to blink. Every material is named for what it is (skin,
## vest, hat, tape ...) and gets the game's toon look here; the Look_* and
## Kit_* parts start hidden (dress() and kit() turn them on).
const CREW_GLB := "res://assets/crew/crew.glb"
const HAND := 0.60
const HEAD_Y := 1.565
const CrewRig := preload("res://scripts/crew_rig.gd")
const CrewLook := preload("res://scripts/crew_look.gd")
const CrewParts := preload("res://scripts/crew_parts.gd")
const INK_SHEET := "res://assets/crew/ink.png"
## The crew's fixed colours, by material name. The rest come per person:
## vest and hat (the call), skin and hair (dress()).
const CREW_COLORS := {
	"tape": Color("dfe4e8"), "pants": Color("24324f"), "kneepad": Color("3a3f47"),
	"belt": Color("2a2a2a"), "steel": Color("afc0d2"), "boot": Color("8a5a32"), "sole": Color("2b2b2b"),
	"gumboot": Color("eef0f2"), "glove": Color("d9b26b"), "skin": Color("f2c9a0"), "nose": Color("e8bd94"), "hair": Color("4a3122"), "brow": Color("30200f"),
	"eye": Color("151515"), "eye_hi": Color("ffffff"), "cheek": Color("f08a7a"), "mouth": Color("7a3030"),
	"lens": Color("1f2a3d"), "lens_hi": Color("e88a2a"), "frame": Color("1d1f22"), "muff": Color("ff4d4d"), "kit_muff": Color("3d4a2f"), "radio": Color("1d1f22"),
	"remote": Color("ffc72c"), "red": Color("e5383b"), "harness": Color("22262b"), "docket": Color("fff4c2"),
	"splat": Color("a9adb3"), "sock": Color("55585c"), "eye_white": Color("ece8df"), "lips": Color("b06a55"),
}
## Small or painted-on parts: no outline (it would swallow them)
const CREW_NO_OUTLINE := ["brow", "lips", "eye_white", "sock", "ink", "harness", "lens_hi", "frame", "air_text", "nose", "eye", "eye_hi", "cheek", "mouth", "tape", "pocket", "splat", "docket",
	"wet", "wet_crust", "chain_dark", "sling_tag", "bristle", "rope", "fence_wire", "barrier", "band", "lamp", "sign_blue", "rebar"]
## What each job wears (role keys as in crew.gd)
const CREW_KIT := {
	"line": ["Kit_Radio", "Kit_Docket"],
	"pump": ["Kit_Radio", "Kit_Earmuffs"],
	"boom": ["Kit_BellyBox"],
	"hose": ["Kit_GumbootL", "Kit_GumbootR", "Kit_SplatterL", "Kit_SplatterR"],
	"poker": ["Kit_GumbootL", "Kit_GumbootR", "Kit_SplatterL", "Kit_SplatterR", "Kit_Earmuffs"],
	"screed": ["Kit_GumbootL", "Kit_GumbootR", "Kit_SplatterL", "Kit_SplatterR"],
	"dogman": ["Kit_Harness", "Kit_Radio"],
	"rigger": ["Kit_Harness", "Kit_Radio"],
}


## Tools and site props, built in Blender (tools/blender/props.py): one node
## each, by name (ScreedBoard, PokerHead, ClampHalfA, Pipe3m, Shovel ...).
const PROPS_GLB := "res://assets/props/props.glb"
const TOWERS := "res://assets/plant/towers.glb"
const SITE := "res://assets/site/site.glb"
const PROP_COLORS := {
	"alu": Color("c9d1d8"), "grip": Color("22262b"), "dark_steel": Color("6b7480"), "machine": Color("ffc72c"),
	"fuel": Color("e5383b"), "rubber": Color("1d1f23"), "pipe": Color("dce1e6"), "clamp": Color("c7d0da"),
	"tray": Color("2f8f6b"), "pipe_end": Color("b9c0c7"), "wedge": Color("3b4046"), "rust": Color("8a5a3a"),
	"rack_blue": Color("2f5fb3"), "rack_orange": Color("f08a24"), "iron": Color("aeb7c2"), "engine": Color("70757b"),
	"engine_white": Color("f0efe9"), "sling": Color("2f9e55"), "sling_tag": Color("f4f7fa"), "bristle": Color("d8b56a"),
	"wet": Color("8f949b"), "timber": Color("b98a55"), "tyre": Color("1d1f23"),
	"rope": Color("d9c27a"), "chain_dark": Color("3a3f48"), "bucket": Color("2b2b2b"), "wet_crust": Color("9b968a"),
	# The plant (tools/blender/plant.py)
	"cab": Color("f4f7fa"), "glass": Color("5b7fa8"), "chassis": Color("24324f"), "rim": Color("c9d1d8"),
	"drum": Color("e8ebee"), "livery": Color("ff7a1a"), "light": Color("fff4c2"), "tail": Color("e5383b"),
	"amber": Color("ffb020"), "machine_dark": Color("e0a800"), "water": Color("4f8fbf"), "grille": Color("2b2b2b"),
	"agi_green": Color("0b6239"), "black": Color("24272b"), "steel": Color("afc0d2"), "lamp_glass": Color("fff4c2"),
	"yellow": Color("f0b41e"), "pump_white": Color("eef0ee"), "pump_red": Color("c8202a"), "pipe_cream": Color("e9e2c8"),
	# The tall plant (tools/blender/towers.py)
	"orange": Color("ff7a1a"), "ballast": Color("a7aaa6"), "hc_yellow": Color("e6a417"), "galv": Color("aeb6bb"),
	"bolt": Color("3b3d40"),
	# The site set-up (tools/blender/site.py)
	"shed": Color("e8e6df"), "shed_roof": Color("5f7f9f"), "shed_trim": Color("9aa4ad"), "loo": Color("2f6fd1"),
	"loo_roof": Color("f4f7fa"), "fence": Color("c9d1d8"), "fence_wire": Color("b9c2ca"), "cloth": Color("2e3a36"),
	"fence_foot": Color("ff7a1a"), "skip": Color("2f7a4a"), "skip_dark": Color("245f3a"), "rubbish": Color("b98a55"),
	"ply": Color("c48d55"), "ply_face": Color("4a3a30"), "brick": Color("a8502f"), "strand": Color("8d969c"), "gal": Color("a7b0b6"), "rebar": Color("8a5a3c"), "tie": Color("2b2b2b"),
	"bottle_ox": Color("2b2b2b"), "bottle_ac": Color("7a2430"), "white": Color("f4f7fa"), "genset": Color("4a6b8a"),
	"lamp": Color("fff4c2"), "tank": Color("8fa6b8"), "first_aid": Color("2f8f6b"), "cone": Color("ff7a1a"),
	"band": Color("f4f7fa"), "table": Color("f4f7fa"), "chair": Color("2f6fd1"), "esky": Color("e5383b"),
	"umbrella": Color("ffc72c"), "umbrella_b": Color("f4f7fa"), "slurry": Color("6f7275"), "concrete": Color("b5b6b3"),
	"bin_green": Color("2f6f3f"), "bin_lid": Color("e5383b"), "bin_yellow": Color("ffc72c"), "sign": Color("f4f7fa"),
	"sign_blue": Color("2f6fd1"), "barrier": Color("ff7a1a"), "screen": Color("4a689c"),
	"screen_frame": Color("2c3e5c"),
	# Washout and finishing (tools/blender/props.py)
	"foam": Color("e0412f"), "foam_dark": Color("b8301f"), "hose": Color("2f5d3a"), "nozzle": Color("ffc72c"),
	"brass": Color("c9a24a"),
	# The 4x4 park's free air post and deflator (tools/blender/props.py)
	"air_red": Color("d8342c"), "air_text": Color("d8342c"), "air_sign": Color("f4f7fa"), "gauge_face": Color("f4f7fa"),
	# Smoko (tools/blender/smoko.py)
	"van": Color("f2efe6"), "van_stripe": Color("5a3a26"), "van_trim": Color("2b2e33"), "awning_a": Color("f4f7fa"),
	"awning_b": Color("c8402e"), "van_inside": Color("3a2a20"), "counter": Color("b98a55"), "menu": Color("26302b"),
	"chalk": Color("eef0e8"), "cup": Color("f6f4ee"), "sleeve": Color("9a6a42"), "lid": Color("f6f4ee"),
	"pulp": Color("b9ad94"), "foil": Color("c9d1d8"), "pastry": Color("cf9040"), "pastry_dark": Color("ad6a2a"), "pastry_gold": Color("e2b265"), "pastry_burnt": Color("7d4520"), "mince_dark": Color("5e3022"),
	"sauce": Color("c8241c"), "sausage": Color("8a4a36"), "paper": Color("f4f7fa"), "coffee": Color("5a3a26"),
}
static var _libs := {}
static var _paints := {}
## Props are small: a crew-weight outline would swallow a shovel handle
const PROP_OUTLINE := 0.012

## A fresh copy of one prop, toon-painted. `per` swaps a material by name
## (a worn clamp's colour, say).
## `glb` picks another model file of named parts (the plant, say).
static func prop(prop_name: String, per := {}, glb := PROPS_GLB) -> Node3D:
	if not _libs.has(glb):
		_libs[glb] = (load(glb) as PackedScene).instantiate()
	var src: Node = _libs[glb].get_node_or_null(prop_name)
	if src == null:
		push_warning("no prop " + prop_name)
		return Node3D.new()
	var n: Node3D = src.duplicate()
	n.transform = Transform3D.IDENTITY
	_paint(n, per, PROP_OUTLINE, glb)
	return n

const CREW_NO_SHADOW := ["Look_sunnies", "Kit_Docket", "Kit_Whistle", "Kit_Radio", "Kit_SplatterL", "Kit_SplatterR"]
const WHISKERS := ["moustache", "horseshoe", "wispy", "stubble", "beard"]

static func chibi(vest_color: Color, hat_color := Color("ffc72c")) -> Node3D:
	var root := CrewParts.bare()
	root.name = "Chibi"
	CrewParts.change(root, {})
	var per := {
		"vest": _person_mat("vest", vest_color),
		"pocket": _person_mat("pocket", vest_color.darkened(0.12)),
		"hat": _person_mat("hat", hat_color),
		"hat_dark": _person_mat("hat_dark", hat_color.darkened(0.15)),
		"hat_rib": _person_mat("hat_rib", hat_color.darkened(0.07)),
	}
	_paint(root, per, 0.0, CREW_GLB)
	root.set_meta("colours", per)
	for n in _crew_parts(root):
		if n.name.begins_with("Kit_"):
			n.visible = false
	_crew_shadows(root)
	CrewParts.plain(root, func(key: String) -> Material: return _crew_mat(key, 0.0, CREW_GLB))
	# Arms hang a little out from the body
	(root.get_node("ArmL") as Node3D).rotation.z = -0.12
	(root.get_node("ArmR") as Node3D).rotation.z = 0.12
	var rig := CrewRig.new()
	rig.name = "Rig"
	root.add_child(rig)
	return root

## (The eyes, the sunnies and the little kit would only add specks to the person's own shadow, each drawn
## again for every split of the sun's.)
static func _crew_shadows(root: Node3D) -> void:
	for n in _crew_parts(root):
		if n is GeometryInstance3D and (String(n.name).begins_with("Eye") or String(n.name).begins_with("Ink_") or n.name in CREW_NO_SHADOW or String(n.name).get_slice("_", 2) in WHISKERS):
			(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## One of a person's own colours (vest, hat, skin, hair) with the crew's baked paint on it.
static func _person_mat(key: String, c: Color) -> ShaderMaterial:
	var ck := "person_%s_%s" % [key, c.to_html()]
	if not _cache.has(ck):
		var from := _crew_mat(key, 0.0, CREW_GLB)
		var m := from.duplicate() as ShaderMaterial
		if from.has_meta("ink"):
			inked(m, from.get_meta("ink"))
		m.set_shader_parameter("albedo", c)
		if key.begins_with("hat"):
			m.set_shader_parameter("paint", 0.0)     # (the job's colour stays clean and easy to pick)
		elif key in ["skin", "lips"]:
			m.set_shader_parameter("paint", 0.45)     # (a grubby shirt, not a grubby face)
		_cache[ck] = m
	return _cache[ck]

## Tattooed skin: this skin with drawing `i` of the ink sheet on it.
static func _ink_mat(skin: Color, i: int) -> ShaderMaterial:
	var ck := "ink_%s_%d" % [skin.to_html(), i]
	if not _cache.has(ck):
		var m := color_mat(skin.darkened(0.06), false).duplicate() as ShaderMaterial
		m.set_shader_parameter("vc_ao", VC_AO)
		m.set_shader_parameter("ink_tex", load(INK_SHEET))
		m.set_shader_parameter("ink", float(i + 1))
		_cache[ck] = m
	return _cache[ck]

static func _crew_parts(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		out.append(c)
		out.append_array(_crew_parts(c))
	return out

## Gives every surface of the crew model its toon material, by the name it
## has in Blender. `per` overrides by name (this person's vest, hat, skin).
static func _paint(root: Node, per: Dictionary, outline := 0.0, glb := "") -> void:
	for n in [root] + _crew_parts(root):
		if not n is MeshInstance3D:
			continue
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			var key := src.resource_name if src != null else ""
			if per.has(key):
				mi.set_surface_override_material(i, per[key])
			elif mi.get_surface_override_material(i) == null:
				mi.set_surface_override_material(i, _crew_mat(key, outline, glb))

## The painted surface baked for a model file (tools/blender/paint.py), or null: <file>_paint.webp beside it.
static func paint_tex(glb: String) -> Texture2D:
	if glb == "":
		return null
	if not _paints.has(glb):
		var p := glb.replace(".glb", "_paint.webp")
		_paints[glb] = load(p) if ResourceLoader.exists(p) else null
	return _paints[glb]

## Lays a model file's baked paint and shading over a material made for it.
static func painted(m: ShaderMaterial, glb: String, k := 1.0) -> ShaderMaterial:
	m.set_shader_parameter("vc_ao", VC_AO)
	var tex := paint_tex(glb)
	if tex != null:
		m.set_shader_parameter("paint_tex", tex)
		m.set_shader_parameter("paint", k)
	return m

## `outline` > 0 sets the outline's thickness (else the shader's own).
static func _crew_mat(key: String, outline := 0.0, glb := "") -> ShaderMaterial:
	var tex := paint_tex(glb)
	var ck := "crew_%s_%s_%s" % [key, outline, glb if tex != null else ""]
	if not _cache.has(ck):
		var c: Color = CREW_COLORS.get(key, PROP_COLORS.get(key, Color.MAGENTA))
		var m := color_mat(c, not key in CREW_NO_OUTLINE)
		# (the modelled assets carry ambient occlusion baked into their
		# vertex colours: tools/blender/kit.py bake_ao)
		m.set_shader_parameter("vc_ao", VC_AO)
		if tex != null:
			m.set_shader_parameter("paint_tex", tex)
			m.set_shader_parameter("paint", 0.5 if key.begins_with("ply") else 1.0)     # (ply has its own grain: less brush on it)
		if outline > 0.0 and m.next_pass != null:
			(m.next_pass as ShaderMaterial).set_shader_parameter("thickness", outline)
		_cache[ck] = m
	return _cache[ck]

## Puts on (or takes off) what a job wears: `job` is a role key, or
## "dogman" / "rigger" for climb days.
static func kit(root: Node3D, job: String, on := true) -> void:
	if on and job in ["line", "pump", "boom", "hose", "poker", "screed"]:
		root.set_meta("job", job)
	for nm in CREW_KIT.get(job, []):
		var n := root.find_child(nm, true, false) as Node3D
		if n != null:
			n.visible = on
	# Gumboots go on over the boots
	var gum := root.find_child("Kit_GumbootL", true, false) as Node3D
	for side in ["L", "R"]:
		var boot := root.find_child("Boot%s" % side, true, false) as Node3D
		if boot != null and gum != null:
			boot.visible = not gum.visible
	# Someone in their own earmuffs doesn't need the hat's
	var own := root.find_child("Look_earmuffs", true, false) as Node3D
	var hat_muffs := root.find_child("Kit_Earmuffs", true, false) as Node3D
	if own != null and hat_muffs != null and own.visible:
		hat_muffs.visible = false

static func label3d(text: String, size := 48, color := Color.WHITE) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 12
	l.modulate = color
	l.outline_modulate = Color(0.04, 0.07, 0.12, 1)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.pixel_size = 0.01
	return l


## Dresses a chibi as one of the named crew: skin tone, hair colour, build,
## hair, beard and tattoos (crew_look.gd).
static func dress(root: Node3D, ch: Dictionary) -> void:
	var skin := Color(ch.get("skin", "f2c9a0"))
	var hair := Color(ch.get("hair", "4a3122"))
	var rig := root.get_node_or_null("Rig")
	if rig != null:
		rig.let_go()
	CrewParts.change(root, ch)
	var per: Dictionary = (root.get_meta("colours", {}) as Dictionary).duplicate()
	per.merge({
		"skin": _person_mat("skin", skin),
		"lips": _person_mat("lips", skin.lerp(Color("a04a40"), 0.32).darkened(0.05)),
		"hair": _person_mat("hair", hair),
		# (brows a shade darker than the hair, so even grey ones show)
		"brow": _person_mat("brow", hair.darkened(0.35)),
	}, true)
	_paint(root, per, 0.0, CREW_GLB)
	for n in _crew_parts(root):
		if String(n.name).begins_with("Ink_"):
			(n as MeshInstance3D).set_surface_override_material(0, _ink_mat(skin, CrewLook.drawing(String(n.name), ch)))
	_crew_shadows(root)
	CrewParts.plain(root, func(key: String) -> Material: return per[key] if per.has(key) else _crew_mat(key, 0.0, CREW_GLB))
	if rig != null:
		rig.take_hold()
	# (the job's kit again: the hat's earmuffs give way to their own)
	if root.has_meta("job"):
		kit(root, root.get_meta("job"))

## An upright prism over a floor plan `poly` (x/z points), from y0 up `h`:
## a floor slab or a storey of facade on a building that isn't a box. Each
## face goes in both windings with its own normal, so it reads from any side
## whichever way round the plan was drawn.
static func prism(poly: PackedVector2Array, y0: float, h: float, material: Material, caps := true) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := func(a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
		for v in [a, b, c, a, c, b]:
			st.set_normal(n)
			st.add_vertex(v)
	if caps:
		var idx := Geometry2D.triangulate_polygon(poly)
		for i in range(0, idx.size(), 3):
			var p := [poly[idx[i]], poly[idx[i + 1]], poly[idx[i + 2]]]
			for y in [y0, y0 + h]:
				tri.call(Vector3(p[0].x, y, p[0].y), Vector3(p[1].x, y, p[1].y), Vector3(p[2].x, y, p[2].y), Vector3.UP if y > y0 else Vector3.DOWN)
	# Outward from each wall: which side that is depends on the plan's winding
	var area := 0.0
	for i in poly.size():
		area += poly[i].cross(poly[(i + 1) % poly.size()])
	var out_k := 1.0 if area > 0.0 else -1.0
	for i in poly.size():
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		var d := (b - a).normalized()
		var n := Vector3(d.y, 0, -d.x) * out_k
		var a0 := Vector3(a.x, y0, a.y)
		var b0 := Vector3(b.x, y0, b.y)
		var up := Vector3(0, h, 0)
		tri.call(a0, b0, b0 + up, n)
		tri.call(a0, b0 + up, a0 + up, n)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = material
	return mi

## Merges every visible mesh under `root` that stands still relative to it (a scaffold, a row of
## barriers, the edge screens) into one mesh a material, so the lot costs a few draws instead of one each
## (and as many again for each split of the sun's shadow). The parts stay as they were, only emptied, so
## anything hung off them (labels, lights) is kept. Leave out anything that moves on its own, or a part
## meant to be shown and hidden by itself: give it (or a node above it) the meta "nobake". Returns how
## many parts went in.
static func bake(root: Node3D) -> int:
	var groups := {}
	var order: Array = []
	var parts: Array = []
	_bake_walk(root, root, Transform3D.IDENTITY, groups, order, parts)
	if parts.size() < 2:
		return 0
	var shadows := {}
	for key in order:
		var g: Dictionary = groups[key]
		var st := SurfaceTool.new()
		for it in g["items"]:
			st.append_from(it[0], it[1], it[2])
		var cast: int = g["cast"]
		if not shadows.has(cast):
			var mi := MeshInstance3D.new()
			mi.name = "Baked"
			mi.set_meta("baked", true)
			mi.mesh = ArrayMesh.new()
			mi.cast_shadow = cast
			root.add_child(mi)
			shadows[cast] = mi
		var into: MeshInstance3D = shadows[cast]
		var am := into.mesh as ArrayMesh
		st.commit(am)
		am.surface_set_material(am.get_surface_count() - 1, g["mat"])
	for mi in parts:
		if (mi as Node).has_meta("baked") and (mi as Node).get_child_count() == 0:
			# (an earlier bake's, merged again into this one. Emptied now, not just freed at the frame's
			# end: a second bake in the same frame would merge it in again, and its copy with it, the mesh
			# doubling every time. Jumping to a high Spire floor baked the crane's mast 12 times in a frame.)
			(mi as MeshInstance3D).mesh = null
			(mi as Node).queue_free()
		else:
			(mi as MeshInstance3D).mesh = null
			(mi as MeshInstance3D).material_override = null
	return parts.size()

static func _bake_walk(n: Node, root: Node3D, xf: Transform3D, groups: Dictionary, order: Array, parts: Array) -> void:
	if n != root:
		if not n is Node3D or n.has_meta("nobake") or not (n as Node3D).visible:
			return
		xf = xf * (n as Node3D).transform
		if n is MeshInstance3D:
			_bake_part(n as MeshInstance3D, xf, groups, order, parts)
	for c in n.get_children():
		_bake_walk(c, root, xf, groups, order, parts)

static func _bake_part(mi: MeshInstance3D, xf: Transform3D, groups: Dictionary, order: Array, parts: Array) -> void:
	var m := mi.mesh
	if m == null or mi.skin != null or (m is ArrayMesh and (m as ArrayMesh).get_blend_shape_count() > 0):
		return
	if xf.basis.determinant() < 1e-9:
		return   # (and a mirrored part would come out inside out)
	for s in m.get_surface_count():
		if mi.get_active_material(s) == null:
			return
	for s in m.get_surface_count():
		var mat := mi.get_active_material(s)
		var fmt: int = ((m as ArrayMesh).surface_get_format(s) & (Mesh.ARRAY_FORMAT_COLOR | Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_TEX_UV2)) if m is ArrayMesh else Mesh.ARRAY_FORMAT_TEX_UV
		var key := "%s/%d/%d" % [_mat_key(mat), fmt, mi.cast_shadow]
		if not groups.has(key):
			groups[key] = {"mat": mat, "cast": mi.cast_shadow, "items": []}
			order.append(key)
		groups[key]["items"].append([m, s, xf])
	parts.append(mi)

## Two materials that would draw the same (code makes a new one per box) merge as one: the same shader
## with the same settings, and the same for whatever's drawn after it (the outline).
static func _mat_key(mat: Material) -> String:
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null:
		var sm := mat as ShaderMaterial
		var parts: PackedStringArray = [str(sm.shader.get_instance_id()), str(sm.render_priority)]
		for u in sm.shader.get_shader_uniform_list():
			parts.append(str(sm.get_shader_parameter(u["name"])))
		var line: Material = sm.get_meta("ink", sm.next_pass)
		if line != null:
			parts.append("+" + _mat_key(line))
		return "|".join(parts)
	return str(mat.get_instance_id())
