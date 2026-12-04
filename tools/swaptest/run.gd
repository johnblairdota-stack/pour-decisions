## Role swap test (John, 28 Nov 2026: "I need to know switching between roles is seamless").
## Runs the game's own autotest and adds a probe that moves one person, P1, through every seat
## mid-task, the way the phone's swap list does it (phones.gd "swap"), and checks each swap.
##   godot --headless --path . --fixed-fps 60 -s res://tools/swaptest/run.gd -- --autotest --nophones --nocover [--site=spire] [--startlevel=N] [--tutorial] [--swapquit=K]
## --nocover keeps the leading hand off P1, so P1's work (driven by the bots' own brain) is theirs and paid to them.
extends SceneTree

func _initialize() -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var probe: Node = (load("res://tools/swaptest/probe.gd") as GDScript).new()
	probe.g = main
	main.add_child(probe)
