## Dev only: side-on pictures of one crew member at work, close up, so a change to the crew's poses
## (lean, stance, crouch: player.gd lean()) can be judged without the game camera's high view.
##   xvfb-run -a godot --rendering-driver opengl3 --path . --resolution 960x720 --fixed-fps 30 \
##     -s res://tools/dev/pose_shots.gd -- --autotest --nophones --tutorial --play=hose \
##     --poseof=hose --poseout=/tmp/poses [--posefrom=20 --poseevery=3 --posen=8 --posedist=3.2]
## Pictures go to <poseout>/<role>_NN_<busy>.png, the person seen from their side.
extends SceneTree

var main: Node
var _cam_node: Node

func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_cam_node = PoseCam.new()
	_cam_node.main = main
	root.add_child(_cam_node)


class PoseCam extends Node:
	var main: Node
	var role := "hose"
	var out := "/tmp/poses"
	var from := 20.0
	var every := 3.0
	var n := 8
	var dist := 3.2
	var _next := -1.0
	var _i := 0
	var _shoot := -1

	func _ready() -> void:
		process_priority = 1000      # (after the game's own camera)
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--poseof="): role = a.substr(9)
			elif a.begins_with("--poseout="): out = a.substr(10)
			elif a.begins_with("--posefrom="): from = float(a.substr(11))
			elif a.begins_with("--poseevery="): every = float(a.substr(12))
			elif a.begins_with("--posen="): n = int(a.substr(8))
			elif a.begins_with("--posedist="): dist = float(a.substr(11))
		DirAccess.make_dir_recursive_absolute(out)

	func _process(_dt: float) -> void:
		if main == null or not is_instance_valid(main) or str(main.get("phase")) != "pour":
			return
		var t: float = float(main.get("phase_t"))
		if t < from:
			return
		var crew = main.get("crew")
		if crew == null or not crew.crew.has(role):
			return
		var p = crew.crew[role]
		var cam: Camera3D = main.get("camera")
		if cam == null or p == null:
			return
		if _next < 0.0:
			_next = t
		if _shoot < 0 and t >= _next:
			_shoot = 3       # (a few drawn frames before the picture)
		if _shoot >= 0:
			# From the person's right side, a little above the hips, looking at their chest
			var fwd := Vector3(sin(p.model.rotation.y), 0, cos(p.model.rotation.y))
			var side := fwd.cross(Vector3.UP).normalized()
			var at: Vector3 = p.global_position + Vector3(0, 0.9, 0)
			cam.h_offset = 0.0
			cam.v_offset = 0.0
			cam.look_at_from_position(at + side * dist + Vector3(0, 0.5, 0) - fwd * 0.6, at, Vector3.UP)
			for c in main.get_children():
				if c is CanvasLayer:
					(c as CanvasLayer).visible = false
			_shoot -= 1
			if _shoot < 0:
				var img := get_viewport().get_texture().get_image()
				img.save_png(out.path_join("%s_%02d_%s.png" % [role, _i, str(p.busy) if str(p.busy) != "" else "-"]))
				for c in main.get_children():
					if c is CanvasLayer:
						(c as CanvasLayer).visible = true
				_i += 1
				_next = t + every
				if _i >= n:
					get_tree().quit()
