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
## Keys: F9 drops a mark at that moment and pauses the game for a few typed words (Enter saves,
## Esc saves the mark with no words), F10 pauses or resumes recording.
## Trouble is flagged by itself as "check" events, so a long session can be skimmed: a person's
## button waiting 20 s with no hands on it, a person idle 45 s, Macca covering a person, the
## frame rate under 20 for 3 s, and (in test runs) run_stats.gd's [check] lines. Errors are in
## the log too.
## Where: the folder beside the game's, "<game folder>-replays" (so the release backup, the
## tablet copy and Godot's importer never see it), else user://replays. `--replay=<dir>` picks
## another. Only the newest sessions are kept, under KEEP_MB in all.
## On by itself on a PC when a person plays; off in test runs unless `--replay` is given,
## and `--noreplay` turns it off.
extends CanvasLayer

var FPS := 2.0               # pictures a second (`--replayfps=N`: a compare take uses 10)
const WIDTH := 960           # picture width (height follows the window's shape)
const QUALITY := 0.6         # jpg quality
const STATE_EVERY := 1.0     # s between state lines
const KEEP_MB := 2500.0      # all sessions together; the oldest go first

var game
var dir := ""                # this session's folder (absolute)
var on := true
var t := 0.0                 # session clock, s (counts only while recording)
var game_clock := false      # test runs count game time, not the wall's: a bot run in the cloud
                             # crawls at a frame or two a second, and its replay should play at the
                             # game's own pace (with --fixed-fps that's also the video's time)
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
var _build_short := ""        # the version beside the REC clock, so every picture carries it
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


static var script_path := "res://scripts/replay_rec.gd"   # (tools/replay/take_wrap.gd points this at
                                                         # its copy when it films an older version)
static var current = null    # the one recorder: it lives on the tree's root, so a scene reload
                             # (a restart, a new tower) carries on in the same session

## Called by main.gd's _ready: starts the recorder the first time, then points it at each new game.
static func attach(g, autotest: bool):
	if current != null and is_instance_valid(current):
		current.game = g
		current._last_phase = ""
		current._event("scene", {"site": str(g.get("site"))})
		g.get_tree().root.move_child.call_deferred(current, -1)   # (last on the root: its keys come first)
		return current
	if not wanted(autotest):
		return null
	var r = load(script_path).new()
	r.game = g
	r.game_clock = autotest
	current = r
	g.get_tree().root.add_child.call_deferred(r)
	return r


## `--take=<when>:<seconds>`: a compare take (tools/replay/take.sh, scenes.txt). <when> is one
## or more conditions joined by "&", all true at once, words matched anywhere, any case:
##   pour            the phase (also phase=pour);  pour+30  30 s into it
##   level=3         the level (1 = the first)
##   cue=line/slump  that job has a button whose words hold "slump" (cue=slump: anyone's;
##                   "_" for a space: cue=line/fill_and_rod)
##   task=prime      the task box at the top holds it;  toast=washout  a toast on screen holds it
##   print=blockage  the game has printed a line holding it (stays true once seen)
## The take starts the first frame they all hold and stops <seconds> later.
var _take_spec := ""
var _take_when: Array = []   # [kind, arg, arg2]
var _take_seen := {}         # print words -> seen
var _task := ""              # the task box's words, as the "task" events log them
var _take_len := 0.0
var _take_t0 := -1.0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--replayfilm="):
			_film_mode = a.substr(13)
	layer = 119
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--replayfps="):
			FPS = clampf(float(a.substr(12)), 0.5, 30.0)
		elif a.begins_with("--take="):
			_take_spec = a.substr(7)
			var cut := _take_spec.rfind(":")
			_take_len = float(_take_spec.substr(cut + 1)) if cut > 0 else 30.0
			_take_when = _parse_when(_take_spec.substr(0, cut) if cut > 0 else _take_spec)
	if _take_spec != "":
		seed(_take_spec.hash())   # (the same dice each take, where the game uses the global ones)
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
	_event("start", {"dir": dir, "build": build_stamp()})
	_build_short = build_stamp().get_slice(" ", 0) if not build_stamp().begins_with("git") else build_stamp().get_slice(" ", 2)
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


func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed:
		return
	if _typing:
		get_viewport().set_input_as_handled()   # (nothing else hears the typing)
		if k.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_F9]:
			_end_note(true)
		elif k.keycode == KEY_ESCAPE:
			_end_note(false)
		elif k.keycode == KEY_BACKSPACE:
			_note = _note.left(-1)
		elif k.unicode >= 32 and _note.length() < 120:
			_note += char(k.unicode)
		_note_label.text = "Mark at REC %s: %s_\nEnter saves it, Esc saves it with no words" % [clock(_note_t), _note]
		return
	if k.echo:
		return
	if k.keycode == KEY_F9:
		_begin_note()
		get_viewport().set_input_as_handled()
	elif k.keycode == KEY_F10:
		on = not on
		_event("recording", {"on": on})
		_toast("Replay %s" % ("recording" if on else "paused"))
		get_viewport().set_input_as_handled()


## A mark at this moment with no words (for anything else that wants one).
func mark(why := "") -> void:
	_event("mark", {"why": why})
	_toast("Replay mark %s" % clock(t))


var _typing := false
var _note := ""
var _note_t := 0.0
var _was_paused := false
var _note_box: PanelContainer
var _note_label: Label

## F9: the mark is this moment; the game waits while a few words go with it.
func _begin_note() -> void:
	_typing = true
	_note = ""
	_note_t = t
	_was_paused = get_tree().paused
	get_tree().paused = true
	if _note_box == null:
		_note_box = PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.05, 0.08, 0.9)
		sb.border_color = Color(0.9, 0.25, 0.25)
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(10)
		sb.set_content_margin_all(18)
		_note_box.add_theme_stylebox_override("panel", sb)
		_note_box.anchor_left = 0.2
		_note_box.anchor_right = 0.8
		_note_box.anchor_top = 0.4
		_note_label = Label.new()
		_note_label.add_theme_font_size_override("font_size", 30)
		_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_note_box.add_child(_note_label)
		add_child(_note_box)
	_note_label.text = "Mark at REC %s: _\nType a few words. Enter saves it, Esc saves it with no words" % clock(_note_t)
	_note_box.visible = true


func _end_note(keep_words: bool) -> void:
	_typing = false
	_note_box.visible = false
	get_tree().paused = _was_paused
	var words := _note.strip_edges() if keep_words else ""
	_event("mark", {"t": snappedf(_note_t, 0.01), "why": words})
	_toast("Replay mark %s%s" % [clock(_note_t), (": " + words) if words != "" else ""])


## `--replayfast` (cloud bot replays only, with --fixed-fps): draw just the few frames before
## each picture. A cloud run with no GPU spends most of its time drawing frames nobody sees, so
## this makes a bot replay quicker. Game logic runs the same; the game has no GPU particles or
## on-screen notifiers that would stop (drop this if it gets some).
var fast := OS.get_cmdline_user_args().has("--replayfast")
var _tick := 0   # ms, the last frame (the clock is real time, so it matches a note's watch)

func _process(frame_delta: float) -> void:
	if _log == null:
		return
	var now := Time.get_ticks_msec()
	var delta := frame_delta if game_clock else (0.0 if _tick == 0 else minf((now - _tick) / 1000.0, 5.0))
	_tick = now
	for i in range(_tasks.size() - 1, -1, -1):
		if WorkerThreadPool.is_task_completed(_tasks[i]):
			WorkerThreadPool.wait_for_task_completion(_tasks[i])
			_tasks.remove_at(i)
	for line in _catch.take():
		for c in _take_when:
			if c[0] == "print" and line.to_lower().contains(c[1]):
				_take_seen[c[1]] = true
		if line.begins_with("[check]"):    # (run_stats.gd's problem checks, in test runs)
			_event("check", {"text": line})
		else:
			_event("print", {"text": line})
	_label.text = ("REC %s" % clock(t) if on else "REC paused") + "  " + _build_short
	_label.modulate.a = 1.0 if on else 0.6
	if not on:
		return
	t += delta
	_watch()
	_take()
	if not _typing:
		_trouble(delta)
	_state_t += delta
	if _state_t >= STATE_EVERY:
		_state_t = 0.0
		_state()
	_shot_t += delta
	if _shot_t >= 1.0 / FPS - 0.001:
		_shot_t = 0.0
		_shot()
	if game_clock:
		# (while a film plays, a fixed-clock run is held to real time: with only the film to draw it ran
		# up to 4x faster than real time (128 fps at --fixed-fps 30), the video's decoding couldn't keep
		# up, and the fly-in froze on a half-decoded fog frame for 6 s. PC open_cards takes, 1 Jan. A
		# normal playtest runs on real time already and never needed this)
		var film := _film_playing()
		if film != _film_capped:
			_film_capped = film
			_film_real0 = Time.get_ticks_usec()
			_film_game0 = t
		# (Engine.max_fps does nothing under --fixed-fps (PC check, 1 Jan): wait here instead, till real
		# time has caught up with the game's)
		if film:
			var ahead := int((t - _film_game0) * 1000000.0) - (Time.get_ticks_usec() - _film_real0)
			if ahead > 0:
				OS.delay_usec(mini(ahead, 100000))
		if fast:
			RenderingServer.render_loop_enabled = film or _shot_t >= 1.0 / FPS - 3.5 * maxf(delta, 0.001)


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
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--replaytag="):    # (a recording run's name: "l3_line" etc.)
			stamp += "-" + a.substr(12).validate_filename()
	if DirAccess.dir_exists_absolute(root.path_join(stamp)):   # (two test runs started the same second)
		stamp += "-%d" % (randi() % 1000)
	for base in [root, ProjectSettings.globalize_path("user://replays")]:
		var d: String = base.path_join(stamp)
		if DirAccess.make_dir_recursive_absolute(d.path_join("frames")) == OK and FileAccess.open(d.path_join("session.json"), FileAccess.WRITE) != null:
			# (a compare take's folder holds a whole set of scenes: keep every one, whatever its size)
			if _take_spec == "":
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
				"game_clock": game_clock,
				"fps": FPS, "frame_name": "frames/f_%06d.jpg = session time x fps",
				"take": _take_spec,
				"build": build_stamp(),
				"scripts_md5": scripts_md5(),
				"engine": Engine.get_version_info().get("string", ""),
				"renderer": RenderingServer.get_current_rendering_method(),
			}, "  "))
			f.close()
			return d
	return ""


## Which version of the game this is: the release job's build.txt ("r20261229-1800 main 1a2b3c4
## 2026-12-29") in the play folder, else the commit of a git clone, else "unknown".
static func build_stamp() -> String:
	var f := FileAccess.open("res://build.txt", FileAccess.READ)
	if f != null:
		return f.get_as_text().strip_edges()
	var head := FileAccess.open("res://.git/HEAD", FileAccess.READ)
	if head == null:
		return "unknown"
	var ref := head.get_as_text().strip_edges()
	if ref.begins_with("ref: "):
		var rf := FileAccess.open("res://.git/" + ref.substr(5), FileAccess.READ)
		if rf != null:
			return "git %s %s" % [ref.substr(5).get_file(), rf.get_as_text().strip_edges().left(7)]
		return "git " + ref.substr(5)
	return "git " + ref.left(7)


## One md5 over every game script, so two replays can tell whether the code differed even when
## the build stamp is the same (a local edit, a thread's branch).
static func scripts_md5() -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	var names := Array(DirAccess.get_files_at("res://scripts"))
	names.sort()
	for n in names:
		if str(n).ends_with(".gd"):
			ctx.update(FileAccess.get_file_as_bytes("res://scripts/" + n))
	return ctx.finish().hex_encode().left(12)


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
	d.merge(data, true)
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
	var task := ""
	# (the task box itself is hidden since the step tracker came in, but its words are kept up)
	if hud.get("task_label") != null and str(hud.task_label.text) != "":
		task = ("%s · %s" % [str(hud.task_chip.text), str(hud.task_label.text)]) if str(hud.task_chip.text) != "" else str(hud.task_label.text)
		if hud.get("sub_label") != null and str(hud.sub_label.text) != "":
			task += " | " + str(hud.sub_label.text)
	if task != _task:
		if task != "":
			_event("task", {"text": task})
		_task = task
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
			if bool(p.get("covering")):
				who = "covered"
			elif bool(p.get("autoplay")):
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
			if float(p.get("idle_in") if p.get("idle_in") != null else 0.0) > 5.0 and not p.bot:
				e["idle_s"] = int(float(p.get("idle_in") if p.get("idle_in") != null else 0.0))
			people.append(e)
		d["crew"] = people
	_event("state", d)


## A compare take: "take_start" when the game first reaches the take's phase, and quit the given
## seconds later, so two versions line up from the same moment.
static func _parse_when(w: String) -> Array:
	var out := []
	# (a "_" is a space: the flag can't hold one. cue=line/fill_and_rod)
	for part in w.to_lower().replace("_", " ").split("&", false):
		var kv := part.split("=", true, 1)
		var kind: String = kv[0] if kv.size() == 2 else "phase"
		var arg: String = kv[1] if kv.size() == 2 else kv[0]
		var arg2 := ""
		if kind == "phase" and arg.contains("+"):
			arg2 = arg.get_slice("+", 1)
			arg = arg.get_slice("+", 0)
		elif kind == "cue" and arg.contains("/"):
			arg2 = arg.get_slice("/", 1)
			arg = arg.get_slice("/", 0)
		out.append([kind, arg, arg2])
	return out


func _when_holds() -> bool:
	for c in _take_when:
		var kind: String = c[0]
		var arg: String = c[1]
		match kind:
			"phase":
				if str(game.get("phase")) != arg or (c[2] != "" and float(game.get("phase_t")) < float(c[2])):
					return false
			"level":
				if int(game.get("k")) + 1 != int(arg):
					return false
			"task":
				if not _task.to_lower().contains(arg):
					return false
			"toast":
				if not _last_toast.to_lower().contains(arg):
					return false
			"print":
				if not _take_seen.get(arg, false):
					return false
			"cue":
				if not _cue_holds(arg, c[2]):
					return false
	return true


func _cue_holds(role: String, words: String) -> bool:
	if words == "":     # (cue=slump: anyone's button)
		words = role
		role = ""
	var crew = game.get("crew")
	if crew == null or not (crew.get("crew") is Dictionary):
		return false
	for r in crew.crew:
		if role != "" and str(r) != role:
			continue
		var p = crew.crew[r]
		if p == null or not is_instance_valid(p):
			continue
		for cu in p.cues:
			if str(cu[1]).to_lower().contains(words):
				return true
	return false


## True while a compare take still has to start or finish (the autotest waits for it at the top-out).
func taking() -> bool:
	return _take_spec != ""


func _take() -> void:
	if _take_spec == "" or game == null or not is_instance_valid(game):
		return
	if _take_t0 < 0.0 and _when_holds():
		_take_t0 = t
		_event("take_start", {"take": _take_spec})
	if _take_t0 >= 0.0 and t - _take_t0 > _take_len:
		_event("take_end", {"take": _take_spec})
		_take_spec = ""
		_log.flush()
		for id in _tasks:
			WorkerThreadPool.wait_for_task_completion(id)
		_tasks.clear()
		get_tree().quit()


var _flagged := {}     # role -> the trouble already flagged for this stretch ("ignored", "idle")
var _was_covered := {}
var _slow_t := 0.0
var _slow_next := 0.0

## Trouble flagged as it happens, for people's seats (a test run's bots have run_stats.gd's checks).
func _trouble(delta: float) -> void:
	var fps := Engine.get_frames_per_second()
	_slow_t = _slow_t + delta if fps > 0 and fps < 20 and not get_tree().paused and not game_clock else 0.0
	if _slow_t > 3.0 and t > _slow_next:
		_slow_next = t + 30.0
		_check("fps", "-", "the frame rate under 20 for 3 s (%d fps)" % fps)
	if game == null or not is_instance_valid(game) or game.get("crew") == null or not (game.crew.get("crew") is Dictionary):
		return
	for role in game.crew.crew:
		var p = game.crew.crew[role]
		if p == null or not is_instance_valid(p) or p.bot or bool(p.get("autoplay")):
			_was_covered.erase(role)
			continue
		var who := "P%d %s" % [p.index, role]
		if bool(p.get("covering")) and not _was_covered.get(role, false):
			_check("covered", who, "Macca took over %s's job" % who)
		_was_covered[role] = bool(p.get("covering"))
		var f := str(_flagged.get(role, ""))
		if float(p.get("idle_in") if p.get("idle_in") != null else 0.0) < 1.0:
			_flagged.erase(role)
		elif not p.cues.is_empty() and float(p.get("idle_in") if p.get("idle_in") != null else 0.0) > 20.0 and f == "":
			_flagged[role] = "ignored"
			_check("ignored", who, "'%s %s' waiting 20 s with no hands on it" % [str(p.cues[0][0]), str(p.cues[0][1])])
		elif p.cues.is_empty() and float(p.get("idle_in") if p.get("idle_in") != null else 0.0) > 45.0 and f == "":
			_flagged[role] = "idle"
			_check("idle", who, "nothing to do and no hands on the controls for 45 s, task '%s'" % str(p.task))


func _check(kind: String, who: String, what: String) -> void:
	_event("check", {"text": "[check] %s %s at %s: %s" % [kind, who, clock(t), what], "kind": kind})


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
var _film_mode := ""
var _film_capped := false
var _film_real0 := 0
var _film_game0 := 0.0
## The run's --fixed-fps (30 in a take), or 0.
static func _fixed_fps() -> int:
	var args := OS.get_cmdline_args()
	for i in args.size():
		if args[i] == "--fixed-fps" and i + 1 < args.size():
			return int(args[i + 1])
	return 0
var _film_gap := 0.0
func _film_playing() -> bool:
	for v in get_tree().get_nodes_in_group("film"):
		if (v as VideoStreamPlayer).is_playing() and (v as VideoStreamPlayer).is_visible_in_tree():
			return true
	return false

func _shot() -> void:
	if DisplayServer.get_name() == "headless":   # (a headless run has no picture: the log only)
		return
	# (a film playing: on the PC, pictures read back off the GPU while a video played stopped the
	# video's picture updating, and the fly-in froze on a half-decoded fog frame, 1 Jan. Test modes,
	# `--replayfilm=`: "skip" takes no pictures while a film plays, "slow" one every 0.5 s, "sync"
	# reads them back with get_image instead of the async GPU read; anything else, as before)
	var sync := false
	if _film_mode != "" and _film_playing():
		if _film_mode == "skip":
			return
		if _film_mode == "slow":
			_film_gap += 1.0 / FPS
			if _film_gap < 0.5 - 0.001:
				return
			_film_gap = 0.0
		sync = _film_mode == "sync"
	if _busy > 2:      # (the disk or the GPU is behind: skip this one rather than queue up)
		_frames_skipped += 1
		return
	var n := int(round(t * FPS))
	var path := dir.path_join("frames/f_%06d.jpg" % n)
	var vt := get_viewport().get_texture()
	var rd := RenderingServer.get_rendering_device()
	if _rd_ok and rd != null and not sync:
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
