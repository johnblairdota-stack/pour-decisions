class_name MoveLog
## Playtest log of the phone / stick moves (John 4 Dec 2026: "real playtest + move logging").
## One line per move a person did, appended to user://move_log.csv, so a couch playtest
## shows which pads people get stuck on, give up on for A, or leave by accident:
##   when, player, role, input (phone / pad / keys), move, dir, step, seconds,
##   used_a (held A during it), simple (switched the pad to plain A), fixes (fix-it words
##   shown), fix_words, nudges (idle nudges), leaves (B held to leave), done (got to 85%,
##   or a step with no progress bar that wasn't left with B), last_prog
## Crew bots aren't logged. tools/phone/move_report.py sums it up.
## A move starts when a job asks for it (Motion.ask) and ends when it stops being asked
## for (GAP), the move changes, or the next move starts.

const PATH := "user://move_log.csv"
const GAP := 0.6     # s without an ask: the move's over
const HEAD := "when,player,role,input,move,dir,step,seconds,used_a,simple,fixes,fix_words,nudges,leaves,done,last_prog"

static var _open := {}       # player instance id -> the move under way

## Motion.ask calls this every frame a job wants a move from `p`.
static func asked(p, kind: String, dir: int) -> void:
	if p.bot:
		return
	var t := Time.get_ticks_msec() / 1000.0
	_close_stale(t)
	var id: int = p.get_instance_id()
	var s: Dictionary = _open.get(id, {})
	if not s.is_empty() and (s["move"] != kind or int(s["dir"]) != dir):
		_close(s)
		s = {}
	if s.is_empty():
		s = {"p": p, "move": kind, "dir": dir, "t0": t, "last": t, "step": "", "used_a": false, "simple": false,
			"fixes": 0, "fix_words": [], "nudges": 0, "leaves": 0, "prog": -1.0}
		_open[id] = s
	s["last"] = t
	if p.action_held():
		s["used_a"] = true

## Player.begin_cues calls this with last frame's cues still up: the step the move was for.
static func note(p) -> void:
	if _open.is_empty() or p.cues.is_empty():
		return
	var s: Dictionary = _open.get(p.get_instance_id(), {})
	if s.is_empty() or Time.get_ticks_msec() / 1000.0 - float(s["last"]) > 0.25:
		return
	var cu: Array = p.cues[0]
	if str(s["step"]) == "":
		s["step"] = str(cu[1]).get_slice(" · ", 0)     # (the step as first asked: later words change, LET GO!...)
	s["prog"] = float(cu[2])

## The phone's own side of a move: `ml fix <WORD>`, `ml nudge`, `ml simple`, `ml leave`.
static func phone(p, what: String, arg: String) -> void:
	if p == null or p.bot:
		return
	var s: Dictionary = _open.get(p.get_instance_id(), {})
	if s.is_empty():
		return
	match what:
		"fix":
			s["fixes"] = int(s["fixes"]) + 1
			(s["fix_words"] as Array).append(arg.left(20))
		"nudge":
			s["nudges"] = int(s["nudges"]) + 1
		"simple":
			s["simple"] = true
		"leave":
			s["leaves"] = int(s["leaves"]) + 1

## Writes out every move still open (the game calls it on the way out).
static func flush() -> void:
	for id in _open.keys():
		_close(_open[id])
	_open.clear()

static func _close_stale(t: float) -> void:
	for id in _open.keys():
		var s: Dictionary = _open[id]
		if t - float(s["last"]) > GAP:
			_close(s)

static func _close(s: Dictionary) -> void:
	var p = s["p"]
	_open.erase(p.get_instance_id() if is_instance_valid(p) else -1)
	for id in _open.keys():
		if _open[id] == s:
			_open.erase(id)
	var secs := float(s["last"]) - float(s["t0"])
	if secs < 0.2 and int(s["fixes"]) == 0:
		return     # (a flicker of a cue, not a move)
	var input := "keys"
	if is_instance_valid(p):
		if Motion.pad_of(p) >= 0:
			input = "pad"
		elif p.remote_id >= 0:
			input = "phone"
	var row := [Time.get_datetime_string_from_system(), p.index if is_instance_valid(p) else 0,
		str(p.role) if is_instance_valid(p) else "", input, s["move"], s["dir"], _csv(str(s["step"])),
		"%.1f" % secs, int(s["used_a"]), int(s["simple"]), s["fixes"], _csv("|".join(s["fix_words"])),
		s["nudges"], s["leaves"], int(float(s["prog"]) >= 0.85 or (float(s["prog"]) < 0.0 and int(s["leaves"]) == 0)), "%.2f" % float(s["prog"])]
	var new_file := not FileAccess.file_exists(PATH)
	var f := FileAccess.open(PATH, FileAccess.READ_WRITE if not new_file else FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	if new_file:
		f.store_line(HEAD)
	f.store_line(",".join(row.map(func(v): return str(v))))
	f.close()

static func _csv(v: String) -> String:
	return "\"" + v.replace("\"", "'") + "\""
