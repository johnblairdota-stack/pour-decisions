## Playtest replay recorder (John 29 Dec 2026: "I can play and make time notes and you can go back
## and watch the replay to gather context of what I am referencing"). A dev tool, not a feature.
##
## While the game runs it keeps a session folder with:
##   frames/f_000123.jpg   the screen, scaled to 960 wide, twice a second (the number is the
##                         session time in half seconds, so f_000246.jpg is 2:03 in)
##   log.jsonl             one "state" line a second (phase, level, every crew member's job,
##                         who drives it, where they are, what button they're on, the toast and
##                         signal on screen, fps) plus "event" lines as they happen: phase
##                         changes, toasts, every line the game prints, errors, and marks
##   session.json          when it started (the PC's own clock), the tower, the window size
## A note can use either clock: the PC's time ("7:42 pm") or the session time from the small
## REC clock in the bottom left corner ("12:34"). tools/replay/view.py turns a note's time into
## a picture sheet and the log round it.
##
## Keys: F9 drops a mark (a "mark" event and a toast), F10 pauses or resumes recording.
## Where: the folder beside the game's, "<game folder>-replays" (so the release backup, the
## tablet copy and Godot's importer never see it), else user://replays. `--replay=<dir>` picks
## another. Only the newest sessions are kept, under KEEP_MB in all.
## On by itself on a PC when a person plays; off in test runs unless `--replay` is given,
## and `--noreplay` turns it off.
extends CanvasLayer

const FPS := 2.0             # pictures a second
const WIDTH := 960           # picture width (height follows the window's shape)
const QUALITY := 0.6         # jpg quality
const STATE_EVERY := 1.0     # s between state lines
const KEEP_MB := 2500.0      # all sessions together; the oldest go first

var game
var dir := ""                # this session's folder (absolute)
var on := true
var t := 0.0                 # session clock, s (counts only while recording)
var _shot_t := 0.0
var _state_t := 0.0
var _log: FileAccess
var _label: Label
var _last_phase := ""
var _last_toast := ""
var _last_signal := ""
var _busy := 0               # pictures being read back or saved
var _rd_ok := true           # the GPU read-back path works here (Forward+); else get_image()
var _catch: Catch
var _frames_saved := 0
var _frames_skipped := 0
var _tasks: Array[int] = []   # worker tasks saving pictures (waited on once they finish)

## Every line the game prints, and every error, with the session time (read on the main thread).
class Catch extends Logger:
	var lines: Array = []
	var _m := Mutex.new()

	func _log_message(message: String, error: bool) -> void:
		_push(("ERR " if error else "") + message.strip_edges())

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		_push("ERROR %s:%d %s() %s %s" % [file.get_file(), line, function, rationale, code])

	func _push(text: String) -> void:
		if text == "":
			return
		_m.lock()
		if lines.size() < 400:     # (a flood of the same error each frame is cut, not stored)
			lines.append(text.left(400))
		_m.unlock()

	func take() -> Array:
		_m.lock()
		var out := lines
		lines = []
		_m.unlock()
		return out


## Whether this run records: a PC where a person plays, unless told otherwise.
static func wanted(autotest: bool) -> bool:
	var args := OS.get_cmdline_user_args()
	if args.has("--noreplay"):
		return false
	for a in args:
		if a == "--replay" or a.begins_with("--replay="):
			return true
	return not autotest and OS.has_feature("pc") and DisplayServer.get_name() != "headless"


static var current = null    # the one recorder: it lives on the tree's root, so a scene reload
                             # (a restart, a new tower) carries on in the same session

## Called by main.gd's _ready: starts the recorder the first time, then points it at each new game.
static func attach(g, autotest: bool):
	if current != null and is_instance_valid(current):
		current.game = g
		current._last_phase = ""
		current._event("scene", {"site": str(g.get("site"))})
		return current
	if not wanted(autotest):
		return null
	var r = load("res://scripts/replay_rec.gd").new()
	r.game = g
	current = r
	g.get_tree().root.add_child.call_deferred(r)
	return r


func _ready() -> void:
	layer = 119
	process_mode = Node.PROCESS_MODE_ALWAYS   # (keeps the clock and pictures going in the pause menu)
	dir = _open_session()
	if dir == "":
		on = false
		current = null
		queue_free()
		return
	_log = FileAccess.open(dir.path_join("log.jsonl"), FileAccess.WRITE)
	_catch = Catch.new()
	OS.add_logger(_catch)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 18)
	_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_label.add_theme_constant_override("outline_size", 4)
	_label.anchor_top = 1.0
	_label.anchor_bottom = 1.0
	_label.offset_left = 10
	_label.offset_top = -30
	add_child(_label)
	_event("start", {"dir": dir})
	print("[replay] recording to %s" % dir)


func _exit_tree() -> void:
	for id in _tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	_tasks.clear()
	if _catch != null:
		OS.remove_logger(_catch)
	if _log != null:
		_event("end", {"frames": _frames_saved, "skipped": _frames_skipped})
		_log.close()


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.keycode == KEY_F9:
		mark("F9")
		get_viewport().set_input_as_handled()
	elif k.keycode == KEY_F10:
		on = not on
		_event("recording", {"on": on})
		_toast("Replay %s" % ("recording" if on else "paused"))
		get_viewport().set_input_as_handled()


## A mark at this moment (F9, or anything else that wants one).
func mark(why := "") -> void:
	_event("mark", {"why": why})
	_toast("Replay mark %s" % clock(t))


var _tick := 0   # ms, the last frame (the clock is real time, so it matches a note's watch)

func _process(_delta: float) -> void:
	if _log == null:
		return
	var now := Time.get_ticks_msec()
	var delta := 0.0 if _tick == 0 else minf((now - _tick) / 1000.0, 5.0)
	_tick = now
	for i in range(_tasks.size() - 1, -1, -1):
		if WorkerThreadPool.is_task_completed(_tasks[i]):
			WorkerThreadPool.wait_for_task_completion(_tasks[i])
			_tasks.remove_at(i)
	for line in _catch.take():
		_event("print", {"text": line})
	_label.text = ("REC %s" % clock(t)) if on else "REC paused"
	_label.modulate.a = 1.0 if on else 0.6
	if not on:
		return
	t += delta
	_watch()
	_state_t += delta
	if _state_t >= STATE_EVERY:
		_state_t = 0.0
		_state()
	_shot_t += delta
	if _shot_t >= 1.0 / FPS:
		_shot_t = 0.0
		_shot()


static func clock(s: float) -> String:
	var i := int(s)
	if i >= 3600:
		return "%d:%02d:%02d" % [i / 3600, (i / 60) % 60, i % 60]
	return "%d:%02d" % [i / 60, i % 60]


# ---------------------------------------------------------------- the session folder

func _open_session() -> String:
	var root := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--replay="):
			root = a.substr(9)
	if root == "":
		var game_dir := ProjectSettings.globalize_path("res://").rstrip("/\\")
		root = game_dir + "-replays"
	var stamp := Time.get_datetime_string_from_system(false, true).replace(":", "").replace(" ", "-")
	for base in [root, ProjectSettings.globalize_path("user://replays")]:
		var d: String = base.path_join(stamp)
		if DirAccess.make_dir_recursive_absolute(d.path_join("frames")) == OK and FileAccess.open(d.path_join("session.json"), FileAccess.WRITE) != null:
			_prune(base, stamp)
			var f := FileAccess.open(d.path_join("session.json"), FileAccess.WRITE)
			f.store_string(JSON.stringify({
				"started": Time.get_datetime_string_from_system(false, true),
				"started_unix": Time.get_unix_time_from_system(),
				"utc_offset_min": int(Time.get_time_zone_from_system().get("bias", 0)),
				"site": str(game.get("site")) if game != null else "",
				"tutorial": bool(game.get("tutorial")) if game != null else false,
				"boomtruck": bool(game.get("bowen")) if game != null else false,
				"args": OS.get_cmdline_user_args(),
				"window": [get_viewport().get_visible_rect().size.x, get_viewport().get_visible_rect().size.y],
				"fps": FPS, "frame_name": "frames/f_%06d.jpg = session time x 2",
				"engine": Engine.get_version_info().get("string", ""),
				"renderer": RenderingServer.get_current_rendering_method(),
			}, "  "))
			f.close()
			return d
	return ""


## Drop the oldest sessions until the rest fit under KEEP_MB.
func _prune(base: String, keep: String) -> void:
	var names := Array(DirAccess.get_directories_at(base))
	names.sort()
	names.reverse()   # (newest first: the folder names are dates)
	var total := 0.0
	for n in names:
		var p: String = base.path_join(n)
		if n == keep or not FileAccess.file_exists(p.path_join("session.json")):
			continue
		var mb := _size_mb(p)
		total += mb
		if total > KEEP_MB:
			_remove(p)


func _size_mb(p: String) -> float:
	var s := 0
	for sub in ["", "frames"]:
		var d := p.path_join(sub)
		for f in DirAccess.get_files_at(d):
			var fa := FileAccess.open(d.path_join(f), FileAccess.READ)
			if fa != null:
				s += fa.get_length()
	return s / 1048576.0


func _remove(p: String) -> void:
	for f in DirAccess.get_files_at(p.path_join("frames")):
		DirAccess.remove_absolute(p.path_join("frames").path_join(f))
	DirAccess.remove_absolute(p.path_join("frames"))
	for f in DirAccess.get_files_at(p):
		DirAccess.remove_absolute(p.path_join(f))
	DirAccess.remove_absolute(p)


# ---------------------------------------------------------------- the log

func _event(kind: String, data: Dictionary) -> void:
	if _log == null:
		return
	var d := {"t": snappedf(t, 0.01), "clock": Time.get_time_string_from_system(), "ev": kind}
	d.merge(data)
	_log.store_line(JSON.stringify(d))


## Things worth a line the moment they change: the phase, the toast, the signal box.
func _watch() -> void:
	if game == null or not is_instance_valid(game) or not game.is_inside_tree():
		return
	var ph := str(game.get("phase"))
	if ph != _last_phase:
		_event("phase", {"phase": ph, "from": _last_phase, "level": int(game.get("k")) + 1})
		_last_phase = ph
	var hud = game.get("hud")
	if hud == null:
		return
	var toast := ""
	if hud.get("toast_panel") != null and hud.toast_panel.visible and hud.get("toast_label") != null:
		toast = str(hud.toast_label.text)
	if toast != _last_toast:
		if toast != "":
			_event("toast", {"text": toast})
		_last_toast = toast
	var sig := ""
	if hud.get("signal_label") != null and hud.signal_label.is_visible_in_tree():
		sig = str(hud.signal_label.text)
	if sig != _last_signal:
		if sig != "":
			_event("signal", {"text": sig})
		_last_signal = sig


func _state() -> void:
	if game == null or not is_instance_valid(game) or not game.is_inside_tree():
		return
	var d := {
		"phase": str(game.get("phase")),
		"phase_t": snappedf(float(game.get("phase_t")), 0.1),
		"level": int(game.get("k")) + 1,
		"fps": int(Engine.get_frames_per_second()),
		"paused": game.get_tree().paused,
	}
	if _last_toast != "":
		d["toast"] = _last_toast
	if _last_signal != "":
		d["signal"] = _last_signal
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		d["cam"] = _v(cam.global_position)
	var crew = game.get("crew")
	if crew != null and crew.get("crew") is Dictionary:
		var people := []
		for role in crew.crew:
			var p = crew.crew[role]
			if p == null or not is_instance_valid(p):
				continue
			var who := "bot"
			if p.covering:
				who = "covered"
			elif p.autoplay:
				who = "P%d autoplay" % p.index
			elif not p.bot:
				who = "P%d %s" % [p.index, "phone" if p.remote_id >= 0 else "pad/keys"]
			var e := {"role": role, "who": who, "at": _v(p.global_position), "zone": p.zone}
			if p.busy != "":
				e["busy"] = p.busy
			if str(p.task) != "":
				e["task"] = str(p.task)
			if p.held_kind != "":
				e["held"] = p.held_kind
			if not p.cues.is_empty():
				var cu: Array = p.cues[0]
				e["cue"] = "%s %s%s" % [str(cu[0]), str(cu[1]), (" %d%%" % int(100.0 * float(cu[2]))) if float(cu[2]) >= 0.0 else ""]
			if p.idle_in > 5.0 and not p.bot:
				e["idle_s"] = int(p.idle_in)
			people.append(e)
		d["crew"] = people
	_event("state", d)


static func _v(v: Vector3) -> Array:
	return [snappedf(v.x, 0.1), snappedf(v.y, 0.1), snappedf(v.z, 0.1)]


func _toast(text: String) -> void:
	var hud = game.get("hud") if game != null and is_instance_valid(game) else null
	if hud != null and hud.has_method("toast"):
		hud.toast(text, 1.5)


# ---------------------------------------------------------------- the pictures

## Read the screen back without stalling the frame: on Forward+ the GPU hands the pixels over
## a frame or two later (texture_get_data_async); elsewhere get_image() (a short stall, fine
## at twice a second). Scaling and the jpg run on a worker thread.
func _shot() -> void:
	if _busy > 2:      # (the disk or the GPU is behind: skip this one rather than queue up)
		_frames_skipped += 1
		return
	var n := int(round(t * FPS))
	var path := dir.path_join("frames/f_%06d.jpg" % n)
	var vt := get_viewport().get_texture()
	var rd := RenderingServer.get_rendering_device()
	if _rd_ok and rd != null:
		var rid := RenderingServer.texture_get_rd_texture(vt.get_rid())
		if rid.is_valid():
			var fmt: RDTextureFormat = rd.texture_get_format(rid)
			if fmt != null and fmt.format in [RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM, RenderingDevice.DATA_FORMAT_R8G8B8A8_SRGB]:
				var w := fmt.width
				var h := fmt.height
				_busy += 1
				var err := rd.texture_get_data_async(rid, 0, func(data: PackedByteArray) -> void:
					_tasks.append(WorkerThreadPool.add_task(_save.bind(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data), path))))
				if err == OK:
					return
				_busy -= 1
		_rd_ok = false
	var img := vt.get_image()
	if img == null:
		return
	_busy += 1
	_tasks.append(WorkerThreadPool.add_task(_save.bind(img, path)))


func _save(img: Image, path: String) -> void:
	if img.get_width() > WIDTH:
		img.resize(WIDTH, int(round(float(img.get_height()) * WIDTH / img.get_width())), Image.INTERPOLATE_BILINEAR)
	if img.get_format() != Image.FORMAT_RGB8:
		img.convert(Image.FORMAT_RGB8)
	var ok := img.save_jpg(path, QUALITY) == OK
	_done.call_deferred(ok)


func _done(ok: bool) -> void:
	_busy -= 1
	if ok:
		_frames_saved += 1
	else:
		_frames_skipped += 1
