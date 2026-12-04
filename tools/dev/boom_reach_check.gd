## Dev: where each Spire boom's tip can't get to (miss over 0.5 m), for tip heights under the pivot.
##   godot --headless --path . -s tools/dev/boom_reach_check.gd
extends SceneTree

const ZBoom := preload("res://scripts/zboom.gd")
const SchwingBoom := preload("res://scripts/schwing_boom.gd")

func _initialize() -> void:
	for b in [ZBoom.new(), SchwingBoom.new()]:
		root.add_child(b)
		b.build(1.7, 3.0)
		var bad := []
		for ty in [-4.0, -8.0, -12.0, -16.0, -19.0]:
			var d := 2.0
			while d < 34.0:
				b.pose(d, ty)
				var miss: float = (b._tip_of(b.ang) - Vector2(d, ty)).length()
				if miss > 0.5:
					bad.append("%.0f@%.0f:%.1f" % [d, ty, miss])
				d += 1.0
		print(b.get_script().resource_path.get_file(), " misses: ", bad.size(), " ", bad)
	quit()
