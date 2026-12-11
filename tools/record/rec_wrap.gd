## Recording wrapper for tools/record (see README.md there). Loads the game, logs phase
## changes with the frame number, optionally registers a phone token for P1 (REC_PHONE),
## writes game time + room code to $REC_TFILE, and quits REC_TAIL s after the phases in
## $REC_UNTIL are left (default "pour,screed": once the slab is poured and screeded).
extends SceneTree
var main: Node = null
var last := ""
var t := 0.0
var frame := 0
var left_at := -1.0
var until := []
var seen := false
var tfile := ""
var tok_done := false
var win0 := Vector2i.ZERO
func _initialize():
	var s = load("res://scenes/main.tscn").instantiate()
	root.add_child(s)
	main = s
	until = OS.get_environment("REC_UNTIL").split(",") if OS.get_environment("REC_UNTIL") != "" else ["pour", "screed"]
	tfile = OS.get_environment("REC_TFILE")
	# The window keeps one size for the whole video (round 7: with several runs open it changed
	# shape mid-run, the "expand" stretch widened the canvas to 1699 px and Movie Maker cut ~50 px
	# of HUD off each side). No resizing, put back every frame, and the canvas never widens.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_RESIZE_DISABLED, true)
	win0 = DisplayServer.window_get_size()
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
func _process(dt):
	frame += 1
	t += dt
	if win0 != Vector2i.ZERO and DisplayServer.window_get_size() != win0:
		print("[rec] window went to %s: put back to %s" % [DisplayServer.window_get_size(), win0])
		DisplayServer.window_set_size(win0)
	if main == null:
		return false
	var ph = main.get("phase")
	if ph != last:
		print("[rec] frame %d t %.1f phase %s level %d" % [frame, t, ph, int(main.get("k")) + 1])
		last = ph
		if ph in until:
			seen = true
		elif seen and left_at < 0:
			left_at = t
	if not tok_done and OS.get_environment("REC_PHONE") != "":
		var ph_node = main.get("phones")
		var crew = main.get("crew")
		if ph_node != null and crew != null and crew.human(1) != null:
			ph_node.tokens["rectoken1"] = crew.human(1)
			tok_done = true
			print("[rec] phone token set, room ", ph_node.room_code)
	if tfile != "" and frame % 15 == 0:
		var f = FileAccess.open(tfile, FileAccess.WRITE)
		var rc = main.phones.room_code if main.get("phones") != null else ""
		f.store_string("%.2f %s %s" % [t, rc, ph])
		f.close()
	if left_at >= 0 and t - left_at > float(OS.get_environment("REC_TAIL") if OS.get_environment("REC_TAIL") != "" else "4"):
		print("[rec] done frame %d t %.1f" % [frame, t])
		quit()
	return false
