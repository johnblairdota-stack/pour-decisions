## Runs the game and films a compare take with the recorder, even in a version of the game from
## before the recorder existed (tools/replay/take.sh copies scripts/replay_rec.gd in beside this
## file as _rec.gd). A version that has its own recorder films with that one.
extends SceneTree

var main: Node
var done := false

func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	# (the game reloads its scene to change site: the Spire card, a restart. With no current scene
	# that reload failed, and open_flyin_spire sat on the river where the card was played. Round 5)
	current_scene = main


func _process(_dt: float) -> bool:
	if not is_instance_valid(main) and current_scene != null:
		# (reloaded: the new game gets the recorder too, if it doesn't start its own)
		main = current_scene
		done = false
	if done or main == null or not main.is_inside_tree():
		return false
	done = true
	if main.get("replay") != null:
		return false    # (this version's main.gd started its own recorder)
	var path := "res://tools/replay/_rec.gd"
	if not FileAccess.file_exists(path):
		path = "res://scripts/replay_rec.gd"
	var rec = load(path)
	rec.script_path = path
	rec.attach(main, true)
	return false
