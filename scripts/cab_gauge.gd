## The crane op's load gauge, and the two things they do off it (lattice_cab.gd on Riverlight,
## mast_climb.gd on Spire). From the 6 Dec crane op critique: the seat had no weight to feel, no
## readout, and the wind stop was done for them.
##  - TAKE THE WEIGHT: the dogger's first call on a slung load. The op eases the hoist (holds it)
##    while the gauge climbs to the load's weight, and lets go on it. The dogger checks the slings
##    and calls the hoist. Kept on past the weight, the load's snatched off the ground.
##  - The wind: a gust over the limit, and the op's hands come off inside two seconds (the brakes
##    are on when the levers are let go). Kept flying, it's marked on the lift's pay.
##  - The readout: load, radius, wind, on the TV under the hook and on the phone.
extends RefCounted

const RATE := 0.35       # of the load's weight a second, while the hoist's held
const BAND := 0.9        # this much of the weight and it's taken
const SNATCH := 1.15     # past this and it's snatched
const SETTLE := 0.6      # s hands off in the band before the dogger calls the hoist
const WIND_GRACE := 2.0  # s to let go once a gust's over the limit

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
var taking := false      # the dogger's asked for the weight and hasn't got it yet
var _hold := 0.0
var _gust := 0.0
var _judged := false
var _notes: Array = []

func start(t: float) -> void:
	load_t = t
	weight = 0.0
	taking = true
	_hold = 0.0

func drop() -> void:
	taking = false
	weight = 0.0
	load_t = 0.0

## Whether a test's stand-in op should be on the hoist now.
func wants_up() -> bool:
	return taking and weight < load_t * 0.97

## Whether the op's doing what's asked (so the idle clock doesn't run on them).
func working(up: bool) -> bool:
	return up or weight >= load_t * BAND

## A frame of taking the weight, `up`: the hoist's held. True once it's taken (or snatched).
func take(game, p, up: bool, at: Vector3, delta: float) -> bool:
	if not taking:
		return true
	if up:
		_hold = 0.0
		weight += load_t * RATE * delta
		if weight > load_t * SNATCH:
			weight = load_t
			taking = false
			_notes.append("SNATCHED IT")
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
			game.hud.toast("Radio · \"Slings are tight, she's sitting level. Hoist up\"", 1.8)
			game.pop("WEIGHT TAKEN · %.1f t" % load_t, at, Color("7cd992"))
			if game.autotest:
				print("[autotest]   crane op took the weight (%.1f t)" % load_t)
			return true
	return false

## The wind, every frame a load's flying: `hands` whether the op's on any control.
func wind(game, gusting: bool, hands: bool, at: Vector3, delta: float) -> void:
	if not gusting:
		_gust = 0.0
		_judged = false
		return
	if _judged:
		return
	_gust += delta
	if not hands and _gust > 0.25:
		_judged = true
		game.pop("HELD FOR THE GUST", at, Color("7cd992"))
	elif _gust > WIND_GRACE:
		_judged = true
		_notes.append("FLEW IN A GUST")
		game.hud.toast("Over the wind limit and still on the levers: hands off when the wind reads over %d" % int(game.climb.WIND_STOP), 2.6)
		if game.autotest:
			print("[autotest]   crane op flew in a gust")

func note(s: String) -> void:
	if not _notes.has(s):
		_notes.append(s)

## What went wrong on this lift, for its pay (cleared as it's read).
func notes() -> Array:
	var n := _notes
	_notes = []
	return n

## The readout: `hung` whether the load's on the hook, `radius` m from the mast.
func read(game, hung: bool, radius: float) -> String:
	var t := weight if taking else (load_t if hung else 0.0)
	var w := int(game.climb.wind_gust)
	var s := "LOAD %.1f t" % t
	if taking:
		s += " of %.1f" % load_t
	s += " · RADIUS %d m · " % int(round(radius))
	s += ("WIND %d km/h OVER THE LIMIT" % w) if w >= int(game.climb.WIND_STOP) else ("WIND %d km/h" % w)
	return s
