## The crane op's load gauge, and what they do off it (lattice_cab.gd on Riverlight, mast_climb.gd on
## Spire). From the 6 Dec crane op critique and John's rulings of 7 Dec:
##  - A slung load comes off the ground in three calls. TAKE UP THE SLACK: ease the hoist till the
##    slings are tight. HOLD IT: hands off while the dogger checks the slings and the hook's latch.
##    TAKE THE WEIGHT: ease the hoist while the gauge climbs to the load's weight, and let go on it.
##    Kept on past the weight, the load's snatched off the ground.
##  - Load moment: the load times its radius, against what the crane's rated for. From 90% hoisting
##    up and trolleying out go slow; at 100% the cut-out stops them (lower and trolley in still work).
##  - The wind is an alarm only: over the limit it sounds, and the op decides.
##  - The readout: load, load moment, radius, wind, and the millimetres to go on the call.
extends RefCounted

const RATE := 0.35       # of the load's weight a second, while the hoist's held
const BAND := 0.9        # this much of the weight and it's taken
const SNATCH := 1.15     # past this and it's snatched
const SETTLE := 0.6      # s hands off in the band before the dogger calls the hoist
const SLACK_T := 1.2     # s on the hoist to take up the slack
const CHECK_T := 1.0     # s hands off for the sling check
const LM_SLOW := 0.9
const ADAPTOR_T := 0.9   # t: the adaptor between column and boom (a guess: Putzmeister doesn't publish it)

## A placing boom's weight on the hook, from the makers' sheets. It's lifted whole, slewing head and
## power pack on it (John's photo of the Tannery boom on the hook), which is why it's well over the
## arms alone:
##  - Putzmeister MXR 35-4: boom 5.6 t + pedestal 2.5 t = 8.1 t (Putzmeister's MXR sheet)
##  - Schwing SPB 35: 8.6 t without the mast (Schwing data sheet; boom 5.8 t + power pack 2.7 t)
static func boom_t(schwing: bool) -> float:
	return 8.6 if schwing else 8.1

var load_t := 0.0        # t: what's slung on weighs
var weight := 0.0        # t: what the gauge reads
var rated := 0.0         # t·m: the load moment the crane's good for on this lift (0: not set)
var taking := false      # the dogger's asked for the weight and hasn't got it yet
var stage := 0           # 0 the slack, 1 hold it, 2 the weight
var _slack := 0.0
var _hold := 0.0
var _over := 0.0
var _alarm := false
var _alarm_at := -99.0
var _lm_said := false
var _notes: Array = []

## A load's slung on. `far`: the furthest out this lift goes (m), which the crane's rated for at 85%.
func start(t: float, far := 0.0) -> void:
	load_t = t
	weight = 0.0
	taking = true
	stage = 0
	_slack = 0.0
	_hold = 0.0
	_over = 0.0
	rated = t * far / 0.85 if far > 0.0 else 0.0

## A lift that's already hanging (someone's got in the cab part way).
func hang(t: float, far := 0.0) -> void:
	start(t, far)
	taking = false
	weight = t

func drop() -> void:
	taking = false
	weight = 0.0
	load_t = 0.0
	rated = 0.0

## The dogger's call while the weight's being taken.
func asking() -> String:
	return ["TAKE UP THE SLACK", "HOLD IT", "TAKE THE WEIGHT"][stage] if taking else ""

## Whether a test's stand-in op should be on the hoist now.
func wants_up() -> bool:
	return taking and (stage == 0 or (stage == 2 and weight < load_t * 0.97))

## Whether the op's doing what's asked (so the idle clock doesn't run on them).
func working(up: bool) -> bool:
	match stage:
		0: return up
		1: return not up
	return up or weight >= load_t * BAND

## A frame of taking the weight, `up`: the hoist's held. True once it's taken (or snatched).
func take(game, p, up: bool, at: Vector3, delta: float) -> bool:
	if not taking:
		return true
	if stage == 0:
		if up:
			_slack += delta / SLACK_T
		if _slack >= 1.0:
			stage = 1
			_hold = 0.0
			_over = 0.0
			game.sfx.hit("radio")
			game.hud.toast("Radio · \"Slings are tight. Hold it there\"", 1.6)
		return false
	if stage == 1:
		if up:
			_over += delta
			if _over > 0.7 and _over - delta <= 0.7:
				note("DIDN'T HOLD FOR THE SLING CHECK")
				game.hud.toast("Hold it: hands off while the dogger checks the slings and the latch", 2.4)
		else:
			_hold += delta
		if _hold >= CHECK_T:
			stage = 2
			_hold = 0.0
			game.sfx.hit("radio")
			game.hud.toast("Radio · \"Slings good, latch shut. Take the weight\"", 1.8)
			game.pop("✓ SLINGS  ✓ LATCH", at, Color("7cd992"))
		return false
	if up:
		_hold = 0.0
		weight += load_t * RATE * delta
		if weight > load_t * SNATCH:
			weight = load_t
			taking = false
			note("SNATCHED IT")
			game.sfx.hit("clank")
			game.hud.toast("Snatched: the load jumped off the ground. Let go as the gauge reaches the weight", 2.6)
			if game.autotest:
				print("[autotest]   crane op snatched the load (%.1f t)" % load_t)
			return true
	elif weight >= load_t * BAND:
		_hold += delta
		if _hold >= SETTLE:
			weight = load_t
			taking = false
			game.sfx.hit("radio")
			game.hud.toast("Radio · \"She's sitting level. Hoist up\"", 1.8)
			game.pop("WEIGHT TAKEN · %.1f t" % load_t, at, Color("7cd992"))
			if game.autotest:
				print("[autotest]   crane op took the weight (%.1f t)" % load_t)
			return true
	return false

## Load moment at `radius` m with the load hanging: 1.0 is the crane's limit (0 with nothing on).
func moment(hung: bool, radius: float) -> float:
	if rated <= 0.0:
		return 0.0
	return (weight if taking else (load_t if hung else 0.0)) * radius / rated

## How fast hoisting up and trolleying out may go at that load moment: 1, slow from 90%, 0 at the
## cut-out. `asked`: the op's on one of them now (the cut-out's said once).
func cut(game, lm: float, asked: bool) -> float:
	if lm < 1.0 or not asked:
		_lm_said = _lm_said and lm >= 1.0
		return 1.0 if lm < LM_SLOW else (0.3 if lm < 1.0 else 0.0)
	if not _lm_said:
		_lm_said = true
		game.sfx.hit("radio")
		game.hud.toast("OVERLOAD cut-out: no more hoist up or trolley out. Trolley in or lower", 2.6)
		if game.autotest:
			print("[autotest]   overload cut-out (load moment %d%%)" % int(lm * 100.0))
	return 0.0

## The wind's an alarm only: it sounds as a gust goes over the limit, and the op decides.
func wind(game, p, gusting: bool) -> void:
	if gusting == _alarm:
		return
	_alarm = gusting
	# (a gust that hovers on the limit sounds it once, not every flicker)
	var now := Time.get_ticks_msec() / 1000.0
	if gusting and now - _alarm_at > 8.0:
		_alarm_at = now
		game.sfx.hit("radio")
		game.hud.toast("WIND ALARM · %d km/h: the op's call. Land it or hold it steady" % int(game.climb.wind_gust), 2.6)
		if game.get("phones") != null and game.phones.has_method("vibrate") and p != null:
			game.phones.vibrate(p, "200,80,200")
		if game.autotest:
			print("[autotest]   wind alarm in the cab at %d km/h" % int(game.climb.wind_gust))

func note(s: String) -> void:
	if not _notes.has(s):
		_notes.append(s)

## What went wrong on this lift, for its pay (cleared as it's read).
func notes() -> Array:
	var n := _notes
	_notes = []
	return n

## The readout: `hung` whether the load's on the hook, `radius` m from the mast, `mm` to go on the
## call (0 for none).
func read(game, hung: bool, radius: float, mm := 0.0) -> String:
	var t := weight if taking else (load_t if hung else 0.0)
	var w := int(game.climb.wind_gust)
	var s := "LOAD %.1f t" % t
	if taking:
		s += " of %.1f" % load_t
	var lm := moment(hung, radius)
	if lm > 0.0:
		s += (" · %d%% OVERLOAD" if lm >= 1.0 else " · %d%%") % int(lm * 100.0)
	s += " · RADIUS %d m · " % int(round(radius))
	s += ("WIND %d km/h OVER THE LIMIT" % w) if w >= int(game.climb.WIND_STOP) else ("WIND %d km/h" % w)
	if mm >= 10.0:
		s += " · %d mm TO GO" % (int(mm / 10.0) * 10)
	return s
