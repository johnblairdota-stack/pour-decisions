## Test-run numbers for the record-and-critique sweep (tools/record/sweep.py) and the theme
## scoreboard (docs/scoreboard.md): rows 1 (bot slips), 4 (idle jobs) and 7 (starved-line
## blockages) had no number until this. Autotest only. It watches the game from outside and prints
## one "[stats]" line each time a pour, climb or mast climb ends:
##   [stats] level 3 pour 162s | idle% boom 8 line 31 pump 22 poker 5 screed 12 hose 9 | slips 6 | blocks starved 0 bad 1 | covers 0
## Idle = the seat had no button to press, pressed nothing, steered nothing and wasn't walking
## anywhere: the time a person in that seat would spend waiting.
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

func _reset() -> void:
	_t = 0.0
	_idle.clear()
	_last.clear()
	slips = 0
	blocks_starved = 0
	blocks_bad = 0
	covers = 0

func _print() -> void:
	var parts: Array = []
	for role in game.crew.crew:
		parts.append("%s %d" % [role, int(round(100.0 * float(_idle.get(role, 0.0)) / _t))])
	print("[stats] level %d %s %ds | idle%% %s | slips %d | blocks starved %d bad %d | covers %d" % [
		game.k + 1, _phase, int(_t), " ".join(parts), slips, blocks_starved, blocks_bad, covers])
