## Dev only: every impact.gd move on a plain slab, photographed a few times as it plays out, so a
## change to the kit can be looked at in seconds. xvfb-run -a godot --rendering-driver opengl3
## --path . -s res://tools/dev/impact_demo.gd -- --out=/tmp/impact_demo
extends SceneTree

const Impact := preload("res://scripts/impact.gd")

var _imp
var _t := 0.0
var _shots := [0.05, 0.15, 0.35, 0.7, 2.5]
var _out := "/tmp/impact_demo"
var _load: Node3D
var _fake := {"shake": 0.0}

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	var root := Node3D.new()
	get_root().add_child(root)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.6, 0.75, 0.9)
	env.environment.ambient_light_color = Color(0.7, 0.7, 0.75)
	env.environment.ambient_light_energy = 0.6
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	# (half gravel, half wet concrete)
	for k in 2:
		var g := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(6, 12)
		g.mesh = pm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.55, 0.5, 0.42) if k == 0 else Color(0.45, 0.46, 0.47)
		g.material_override = m
		g.position = Vector3(-3 + 6 * k, 0, 0)
		root.add_child(g)
	var cam := Camera3D.new()
	cam.fov = 50.0
	cam.position = Vector3(0, 15.0, 17.0)
	cam.look_at_from_position(cam.position, Vector3(0, 0.0, 0.5))
	root.add_child(cam)
	cam.current = true
	_imp = Impact.new()
	root.add_child(_imp)
	_load = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.2, 1.2, 1.2)
	(_load as MeshInstance3D).mesh = bm
	_load.position = Vector3(3.2, 2.6, -3)
	root.add_child(_load)
	# (a person, for scale)
	var man := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.height = 1.7
	cm.radius = 0.3
	man.mesh = cm
	man.position = Vector3(0.8, 0.85, 0.5)
	root.add_child(man)

func _process(delta: float) -> bool:
	if _t == 0.0:
		_imp.splash(Vector3(2.5, 0, 0), 1.0)
		_imp.dust(Vector3(-3.5, 0, 0), 1.2)
		_imp.thud(Vector3(-1.5, 0, -3), 0.8)
		_imp.sparks(Vector3(0, 0.8, 2), Vector3(1, 0.6, 0), 14)
		_imp.steam(Vector3(-2.5, 0.5, 2.5), Vector3.UP, 10)
		for i in 4:
			_imp.step(Vector3(1.5 + 0.35 * (i % 2), 0, 2 + i * 0.5), "wet", 1.0, 0.0)
			_imp.step(Vector3(-4 + 0.35 * (i % 2), 0, 2 + i * 0.5), "gravel", 1.0, 0.0)
	_imp.pour_at(Vector3(4, 0, 2), 1.0, Impact.CONCRETE, delta)
	_imp.hanging("demo", _load, Vector2(1.6, 1.6))
	_t += delta
	if not _shots.is_empty() and _t >= _shots[0]:
		var img := get_root().get_texture().get_image()
		img.save_png("%s/t%.2f.png" % [_out, _shots[0]])
		_shots.pop_front()
	return _shots.is_empty()
