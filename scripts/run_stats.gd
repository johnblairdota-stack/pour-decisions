## Test-run numbers for the record-and-critique sweep (tools/record/sweep.py) and the theme
## scoreboard (docs/scoreboard.md): rows 1 (bot slips), 4 (idle jobs) and 7 (starved-line
## blockages) had no number until this. Autotest only. It watches the game from outside and prints
## one "[stats]" line each time a pour, climb or mast climb ends:
##   [stats] level 3 pour 162s | idle% boom 8 line 31 pump 22 poker 5 screed 12 hose 9 | slips 6 | blocks starved 0 bad 1 | covers 0 | checks wall 0 ignored 1 pop 0
## Idle = the seat had no button to press, pressed nothing, steered nothing and wasn't walking
## anywhere: the time a person in that seat would spend waiting.
## Checks: things a video showed looking wrong that the code can spot, so the logs catch them next
## time. Each one prints a "[check]" line with the time into the run (= the video time in a
## fixed-fps recording) and is counted on the "[stats]" line. Add a check for each new video find
## that can be measured:
##   wall     pushing the stick into something for 4 s without moving (walking into a wall)
##   ignored  a button waiting 20 s with nothing pressed and nobody moving (a job nobody does)
##   pop      a person jumping more than 6 m in one frame (popping from place to place)
##   repair   a line repair stuck on the same step for 30 s (round 5: the C7 clamp sat on
##            "pressure off" for 80 s)
##   camera   the camera inside (or right against) the boom, its tower or the crane mast for 1.5 s
##            (round 5: the shot all grey from inside the boom or the mast, cam_clear.gd)
##   queue    more than 3 trucks waiting for 30 s
##   stale    a load turned away from the queue for being too old
##   trucks   two mixer trucks touching in plan (round 6: one drove its cab into the other's drum)
##   screen   the game's window changed size mid-run (round 6: the HUD ran past the edges of one
##            recording)
##   stuck    pressing A for 10 s at the same button with no bar filling, not busy and not
##            moving: the press does nothing (11 Dec: the boom truck poker stood 0.75 m off a
##            heap with "plunge" up all pour, so the concreters earned nothing)
##   orders   a person named on the fault box while their own slump call is open (round 6: told
##            to wave the next truck in mid test)
extends Node

const PHASES := ["pour", "climb", "mastclimb"]
const MOVING := 0.3      # m/s: faster than this is walking to the job, which counts as working

var game
var _phase := ""
var _t := 0.0
var _idle := {}          # role -> s idle this phase
var _last := {}          # role -> position last frame
var slips := 0
var blocks_starved := 0
var blocks_bad := 0
var covers := 0
var checks := {}         # check -> count this phase
var _clock := 0.0        # s since the run began, every phase
var _wall := {}          # role -> s pushing without moving
var _waiting := {}       # role -> s with a button and no hands
var _press := {}         # role -> [cue verb, s pressing it with nothing happening]
const CHECKS := ["wall", "ignored", "pop", "repair", "camera", "queue", "stale", "trucks", "screen", "orders", "stuck"]
var _vp := Vector2.ZERO
var _touch := {}         # truck pair -> already flagged
var _orders_t := 0.0
var _step_key := ""
var _step_t := 0.0
var _queue_t := 0.0
var _stale_seen := 0

func setup(g) -> void:
	game = g

func slip() -> void:
	slips += 1

func blocked(from_bad: bool) -> void:
	if from_bad:
		blocks_bad += 1
	else:
		blocks_starved += 1

func covered() -> void:
	covers += 1

func _process(delta: float) -> void:
	_clock += delta
	if game == null or game.crew == null:
		return
	var ph: String = game.phase
	if ph != _phase:
		if _phase in PHASES and _t > 1.0:
			_print()
		_phase = ph
		_reset()
	if not ph in PHASES:
		return
	_t += delta
	for role in game.crew.crew:
		var p = game.crew.crew[role]
		var at: Vector3 = p.global_position
		var was: Vector3 = _last.get(role, at)
		_last[role] = at
		var moving: bool = delta > 0.0 and Vector2(at.x - was.x, at.z - was.z).length() / delta > MOVING
		# (in a test every seat is the bot brain: its stick and buttons are the ai_ flags. Steering
		# the boom or holding the hose on with no new button to show is still working)
		var hands: bool = p.ai_action or p.ai_alt or p.ai_slow or p.ai_move.length() > 0.1
		if not p.had_cues and p.cues.is_empty() and not moving and not hands:
			_idle[role] = float(_idle.get(role, 0.0)) + delta
		_check(role, p, at, was, delta, moving, hands)
	_check_site(delta)


func _check_site(delta: float) -> void:
	var line = game.get("line")
	if line == null or _phase != "pour":
		return
	var key := ""
	if line.job_kind != "":
		key = "%s %d %s" % [line.job_kind, line.fix_i, line._step_name()]
	_step_t = _step_t + delta if key != "" and key == _step_key else 0.0
	_step_key = key
	if _step_t > 30.0 and _step_t - delta <= 30.0:
		var w = line.get("_worker")
		var who: String = str(w.role) if w != null and is_instance_valid(w) else "nobody"
		var where := _at(w.global_position) if w != null and is_instance_valid(w) else "-"
		_flag("repair", who, "C%d %s stuck on '%s' for 30 s, %s at %s zone %s holding '%s', %d bar, hook %s %s" % [line.fix_i + 1, line.job_kind, line._step_name(), who, where, str(w.zone) if w != null and is_instance_valid(w) else "-", str(w.held_kind) if w != null and is_instance_valid(w) else "", int(line.pressure), str(line.hook["kind"]), str(line.hook["state"])])
	var cc = game.get("cam_clear")
	if cc != null and cc.blocked_t > 1.5 and cc.blocked_t - delta <= 1.5:
		_flag("camera", "-", "the camera inside the boom, its tower, the frame or the crane mast (part '%s')" % cc.blocked_by)
	var q: int = line._queue_count()
	_queue_t = _queue_t + delta if q > 3 else 0.0
	if _queue_t > 30.0 and _queue_t - delta <= 30.0:
		_flag("queue", "line", "%d trucks waiting for 30 s" % q)
	var vp: Vector2 = game.get_viewport().get_visible_rect().size
	if _vp == Vector2.ZERO and DisplayServer.get_name() != "headless" and absf(vp.x / maxf(1.0, vp.y) - 16.0 / 9.0) > 0.01:
		# (round 7: three runs were cut from the first frame and never flagged)
		_flag("screen", "-", "the canvas is %dx%d from the start, not 16:9: the video cuts the HUD's sides" % [int(vp.x), int(vp.y)])
	if _vp != Vector2.ZERO and vp != _vp:
		_flag("screen", "-", "window went from %dx%d to %dx%d" % [int(_vp.x), int(_vp.y), int(vp.x), int(vp.y)])
	_vp = vp
	for i in line.trucks.size():
		var a: Dictionary = line.trucks[i]
		if a.get("node") == null or not is_instance_valid(a["node"]) or not (a["state"] in ["approach", "back", "bay", "check", "water", "ready", "pour", "docket", "leave_wait", "leave"]):
			continue
		var an: Node3D = a["node"]
		if line.truck_hits(a, an.position, an.rotation.y):
			var tkey := "%d %s" % [i, a["state"]]
			if not _touch.has(tkey):
				_touch[tkey] = true
				var near := ""
				for b in line.trucks:
					if b != a and b.get("node") != null and is_instance_valid(b["node"]) and (b["node"] as Node3D).position.distance_to(an.position) < 14.0:
						near += "%s at %s yaw %.2f; " % [b["state"], _at((b["node"] as Node3D).position), (b["node"] as Node3D).rotation.y]
				_flag("trucks", "line", "a truck %s (yaw %.2f) touching another at %s: %s" % [a["state"], an.rotation.y, _at(an.position), near])
	var hand = game.crew.crew.get("line")
	var dbl: bool = hand != null and not hand.bot and game._slump_of(hand) != null and str(game._assembly_fault(30.0).get("sub", "")).ends_with("get the next truck in")
	_orders_t = _orders_t + delta if dbl else 0.0
	if _orders_t > 1.0 and _orders_t - delta <= 1.0:
		_flag("orders", "line", "told to get the next truck in during their own slump call")
	var turned: int = int(line.get("turned_stale")) if line.get("turned_stale") != null else 0
	if turned > _stale_seen:
		_stale_seen = turned
		_flag("stale", "line", "a load turned away from the queue for its age")


func _check(role: String, p, at: Vector3, was: Vector3, delta: float, moving: bool, hands: bool) -> void:
	if delta <= 0.0:
		return
	var speed: float = Vector2(at.x - was.x, at.z - was.z).length() / delta
	# a free person on their feet (not at a station, where the stick steers the boom, a crane or a
	# float, nor on a ladder or the hoist, where it climbs)
	var pushing: bool = p.busy == "" and p.zone in ["deck", "ground"] and p.ai_move.length() > 0.5 and speed < 0.05
	_wall[role] = float(_wall.get(role, 0.0)) + delta if pushing else 0.0
	if _wall[role] > 4.0 and _wall[role] - delta <= 4.0:
		_flag("wall", role, "pushing the stick %s without moving, at %s, task '%s' zone %s" % [_dir(p.ai_move), _at(at), str(p.task), p.zone])
	var waiting: bool = not p.cues.is_empty() and not moving and not hands
	_waiting[role] = float(_waiting.get(role, 0.0)) + delta if waiting else 0.0
	if _waiting[role] > 20.0 and _waiting[role] - delta <= 20.0:
		_flag("ignored", role, "'%s' waiting 20 s with no hands on it" % str(p.cues[0][1]))
	# (a hold job going on, "keep floating", isn't stuck)
	var press_key: String = str(p.cues[0][1]) if p.ai_action and not p.cues.is_empty() and float(p.cues[0][2]) < 0.0 and p.busy == "" and not moving else ""
	if press_key.begins_with("keep") or press_key.begins_with("hold"):
		press_key = ""
	if press_key != "" and press_key == str(_press.get(role, ["", 0.0])[0]):
		_press[role] = [press_key, float(_press[role][1]) + delta]
	else:
		_press[role] = [press_key, 0.0]
	if float(_press[role][1]) > 10.0 and float(_press[role][1]) - delta <= 10.0:
		_flag("stuck", role, "pressing '%s' for 10 s and nothing happens, at %s" % [press_key, _at(at)])
	if at.distance_to(was) > 6.0:
		_flag("pop", role, "jumped %.0f m in one frame, %s to %s" % [at.distance_to(was), _at(was), _at(at)])


func _flag(check: String, role: String, what: String) -> void:
	checks[check] = int(checks.get(check, 0)) + 1
	print("[check] %s %s at %s (%s, level %d): %s" % [check, role, _hms(_clock), _phase, game.k + 1, what])


func _at(v: Vector3) -> String:
	return "(%.1f, %.1f, %.1f)" % [v.x, v.y, v.z]


func _dir(v: Vector2) -> String:
	return "(%.1f, %.1f)" % [v.x, v.y]


func _hms(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]

func _reset() -> void:
	_t = 0.0
	_idle.clear()
	_last.clear()
	slips = 0
	blocks_starved = 0
	blocks_bad = 0
	covers = 0
	checks.clear()
	_step_key = ""
	_step_t = 0.0
	_queue_t = 0.0
	_touch.clear()
	_orders_t = 0.0
	_wall.clear()
	_waiting.clear()
	_press.clear()

func _print() -> void:
	var parts: Array = []
	for role in game.crew.crew:
		parts.append("%s %d" % [role, int(round(100.0 * float(_idle.get(role, 0.0)) / _t))])
	var cparts: Array = []
	for c in CHECKS:
		cparts.append("%s %d" % [c, int(checks.get(c, 0))])
	var cc = game.get("cam_clear")
	if cc != null:
		print("[stats-cam] level %d %s: camera came in or went up for %d%% of it" % [game.k + 1, _phase, int(round(100.0 * cc.moved_t / maxf(1.0, _t)))])
		cc.moved_t = 0.0
	print("[stats] level %d %s %ds | idle%% %s | slips %d | blocks starved %d bad %d | covers %d | checks %s" % [
		game.k + 1, _phase, int(_t), " ".join(parts), slips, blocks_starved, blocks_bad, covers, " ".join(cparts)])
