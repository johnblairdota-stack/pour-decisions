extends RefCounted
class_name WorkPace
## Game timing for the work itself: John's design picks of 6 Dec 2026 ("real steps,
## game timing": the steps stay real, their time, repeats and mistake costs are game
## choices). Motion.work and Player.walk ask this file; nothing here pays.
##
##   HEAVY RAIN  Everyone's slower while it's coming down, like working in the rain:
##               walking (people and bots alike) and every hold-type step. Pay stays
##               double (score.gd award).
##   REPEATS     The first time a person does a move in a pour (or a climb day) it's the
##               full move. Each clean go after that is quicker, up to REPEAT_K's last
##               step. A botch puts that move back to full length. Never a skip button:
##               the move's still done every time, just quicker.
##   BOTCHES     A move done wrong (the phone's red ✕ words that mean the job was done
##               wrong, not just "how to use the pad", and the gamepad's wrong-way turn or
##               jerked cone) costs a little: BOTCH_PAY, at most once every BOTCH_GAP s, and
##               the first botch of each move in a day is free (you're learning it).
##               Bots don't botch here: their slips are bots.gd's.

const RAIN_MOVE := 0.8      # walking speed while the heavy rain's on
const RAIN_WORK := 0.75     # a hold-type step's speed while it's on
const REPEAT_K := [1.0, 1.2, 1.4]   # a move's speed: first go, second, third and on
const REP_GAP := 2.5        # s with no work on a move: that go at it is over
const REP_DONE := 0.85      # share of a step that counts as having done it
const BOTCH_PAY := 1        # points (x $10 in score.gd): a $10 note
const BOTCH_GAP := 3.0      # s: at most one botch cost this often, per person
## The phone pad's fix-it words that mean the job itself went wrong (controller_page.gd
## nope()/fault()). Words that only teach the pad ("DRAG IT", "FLICK UP FIRST") cost nothing.
const BOTCH_WORDS := ["WRONG WAY", "TOO FAST", "KEEP IT STILL", "STILL BUBBLING", "HOLD TILL SHUT", "NOT HELD UP"]

static var _key := ""       # which day the repeats count for (level, pour or climb)
static var _reps := {}      # person id -> {move: clean goes so far}
static var _go := {}        # person id -> {move: {"t": last work, "got": share done, "bad": botched}}
static var _bt := {}        # person id -> {"t": last botch cost, "seen": {move: true}}
static var _botches := 0    # botches this day (the autotest prints it)

static func _game():
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		var g = (ml as SceneTree).current_scene
		if g != null and "pour" in g:
			return g
	return null

## Heavy rain on the pour right now?
static func raining() -> bool:
	var g = _game()
	return g != null and g.pour != null and bool(g.pour.raining) and String(g.phase) == "pour"

## Walking speed for anyone (people and bots), from the weather.
static func move_k() -> float:
	return RAIN_MOVE if raining() else 1.0

## A step's speed from the weather (people and bots).
static func rain_k() -> float:
	return RAIN_WORK if raining() else 1.0

## A new day (another level, or a pour turned into a climb day): everyone's repeats start again.
static func _day() -> void:
	var g = _game()
	var key := ""
	if g != null:
		var climbing: bool = g.get("climb") != null and bool(g.climb.get("active"))
		var mast_day: bool = g.get("mast") != null and bool(g.mast.get("active"))
		key = "%s:%d:%s:%s" % [str(g.get("spire")), int(g.k), str(climbing), str(mast_day)]
	if key != _key:
		_key = key
		_reps.clear()
		_go.clear()
		_bt.clear()
		_botches = 0

## How much quicker this person does this move now (1 the first time in a day).
static func repeat_k(p, kind: String) -> float:
	if p == null or p.bot or kind == "":
		return 1.0
	_day()
	var n: int = int((_reps.get(p.get_instance_id(), {}) as Dictionary).get(kind, 0))
	return float(REPEAT_K[mini(n, REPEAT_K.size() - 1)])

## Motion.work tells this about every bit of a move a person got done, so a go can be
## counted once it's finished.
static func worked(p, kind: String, share: float) -> void:
	if p == null or p.bot or kind == "" or share <= 0.0:
		return
	_day()
	var id: int = p.get_instance_id()
	var now := Time.get_ticks_msec() / 1000.0
	var gs: Dictionary = _go.get(id, {})
	var g: Dictionary = gs.get(kind, {})
	if g.is_empty() or now - float(g["t"]) > REP_GAP:
		g = {"t": now, "got": 0.0, "bad": false}
	g["t"] = now
	g["got"] = float(g["got"]) + share
	# (a step done in one go counts as soon as it's done, so the next one is already quicker)
	if float(g["got"]) >= REP_DONE and not bool(g.get("counted", false)) and not bool(g["bad"]):
		g["counted"] = true
		var r: Dictionary = _reps.get(id, {})
		r[kind] = int(r.get(kind, 0)) + 1
		_reps[id] = r
	gs[kind] = g
	_go[id] = gs

## Back to the full move for this one next time: it went wrong in a way that costs nothing
## (off the clock: self_recovery.gd).
static func start_over(p, kind: String) -> void:
	if p != null and _reps.has(p.get_instance_id()):
		(_reps[p.get_instance_id()] as Dictionary)[kind] = 0

## A move done wrong. `word` is the phone's fix-it word, or the gamepad's equivalent.
static func botch(p, word: String) -> void:
	if p == null or p.bot or p.bot_hands():
		return
	if not word.strip_edges().to_upper() in BOTCH_WORDS:
		return
	var kind: String = String(Motion.asked(p).get("move", ""))
	if kind == "":
		return
	_day()
	var id: int = p.get_instance_id()
	# (back to the full move for this one)
	var r: Dictionary = _reps.get(id, {})
	r[kind] = 0
	_reps[id] = r
	var gs: Dictionary = _go.get(id, {})
	if gs.has(kind):
		(gs[kind] as Dictionary)["bad"] = true
	var b: Dictionary = _bt.get(id, {"t": -100.0, "seen": {}})
	_bt[id] = b
	var seen: Dictionary = b["seen"]
	if not seen.has(kind):
		# (the first time you get a move wrong in a day you're learning it: free)
		seen[kind] = true
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(b["t"]) < BOTCH_GAP:
		return
	b["t"] = now
	_botches += 1
	var g = _game()
	if g != null and g.get("score") != null:
		g.score.award(p, -BOTCH_PAY, "Botched moves", p.position + Vector3(0, 2.2, 0))

## Botches that cost money this day (the autotest's [stakes] line).
static func botches() -> int:
	return _botches
