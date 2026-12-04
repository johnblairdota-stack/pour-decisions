## Dev: side-on sheets of the Schwing SPB 35 boom's poses (and its fold) on a stub of octagonal mast,
## with the Putzmeister beside it for scale.  godot --path . -s tools/dev/schwing_sheet.gd -- OUTDIR
extends SceneTree

const SchwingBoom := preload("res://scripts/schwing_boom.gd")
const SchwingMast := preload("res://scripts/schwing_mast.gd")
const F := preload("res://scripts/factory.gd")

func _initialize() -> void:
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	var world := Node3D.new()
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.5, 0)
	world.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("9fc3e6")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.7
	world.add_child(env)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	world.add_child(cam)
	# (a stub of octagonal mast through two floor frames, and the deck 9 m under the pivot)
	var col := Node3D.new()
	col.position.y = -21.0
	world.add_child(col)
	SchwingMast.dress(col, 20.38)
	SchwingMast.floor_frame(world, -15.0, true, true)
	SchwingMast.floor_frame(world, -12.0, false)
	SchwingMast.floor_frame(world, -9.0, true)
	world.add_child(F.box(Vector3(80, 0.3, 30), F.color_mat(Color("c9ccc8")), Vector3(10, -9.2, 0)))
	var z := SchwingBoom.new()
	world.add_child(z)
	z.build(1.7, SchwingBoom.END_HOSE)
	var shots := [["far", 33.0, -8.0, 0.0], ["mid", 20.0, -8.0, 0.0], ["near", 7.0, -8.0, 0.0], ["close", 3.0, -8.0, 0.0],
		["up", 15.0, 6.0, 0.0], ["carry", 20.0, -8.0, 0.22], ["fold4", 20.0, -8.0, 0.415], ["fold3", 20.0, -8.0, 0.61],
		["fold2", 20.0, -8.0, 0.805], ["stowed", 20.0, -8.0, 1.0]]
	for s in shots:
		z.pose(s[1], s[2], s[3])
		cam.size = 36.0
		cam.position = Vector3(14, 0.0, 40)
		cam.rotation = Vector3.ZERO
		if String(s[0]) == "stowed":
			cam.size = 11.0
			cam.position = Vector3(4.5, 1.5, 12)
			cam.rotation = Vector3(-0.12, 0.25, 0)
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png("%s/schwing_%s.png" % [out, s[0]])
		print("shot ", s[0], " ", z.ang, " tip ", z._tip_of(z.ang))
	# the mast close up: a joint, the rails, the floor frame
	z.pose(20.0, -8.0, 1.0)
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 45.0
	cam.position = Vector3(3.2, -13.0, 3.2)
	cam.look_at(Vector3(0, -14.6, 0))
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png("%s/schwing_mast_frame.png" % out)
	cam.position = Vector3(3.0, 0.2, 3.0)
	cam.look_at(Vector3(0, -1.0, 0))
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png("%s/schwing_mast_top.png" % out)
	quit()
