## Wind park: how the crane op leaves a tower crane when the lifts are done (John, 7 Dec: "take
## slack first, wind park"). The real three steps, in the real order:
##  1. HOOK UP: the empty hook goes right up under the jib, clear of everything;
##  2. TROLLEY IN: the trolley comes in to the mast;
##  3. SLEW BRAKE OFF: the slew brake's released, so the jib is free to swing round with the wind
##     (weathervane) instead of standing against it.
## The op does all three themselves (the crane goes wherever they send it, as on a lift), and
## it's paid once. Nothing waits on it: if the day ends first, the crane's own driver parks it
## and nobody's paid. The same on Riverlight (lattice_cab.gd) and Spire (mast_climb.gd).
extends RefCounted

const Wallet := preload("res://scripts/wallet.gd")
const CabHands := preload("res://scripts/cab_hands.gd")

const TOL := 0.3          # m: this near and that move's done
const BRAKE_HOLD := 1.0   # s the slow button's held for the brake (a pad or a phone with no switch)
const PAY := 10
const VANE := 0.15        # rad/s: how fast the free jib comes round to the wind
const DONE_WORD := "SLEWBRAKEOFF"   # the phone's switch: "g crane_done cab SLEWBRAKEOFF"

var stage := 0            # 0 not started · 1 hook up and trolley in · 2 the slew brake · 3 parked, free to slew
var _hold := 0.0
var _call := ""

func reset() -> void:
	stage = 0
	_hold = 0.0
	_call = ""

## Still being parked (the op's on it).
func on() -> bool:
	return stage == 1 or stage == 2

## Parked: the brake's off and the jib goes with the wind.
func parked() -> bool:
	return stage == 3

func _start(game, p) -> void:
	stage = 1
	CabHands.done(p, DONE_WORD)   # (a switch thrown before it was asked for doesn't count)
	game.sfx.hit("radio")
	game.hud.toast("Lifts are done. Park the crane for the wind: hook up, trolley in, slew brake off", 3.2)
	if game.autotest:
		print("[autotest]   wind park asked of the crane cab (P%d)" % p.index)

## One frame of the park. `e_up`: m the hook's still got to come up; `e_in`: m the trolley's still
## got to come in; `slow`: the slow button's held (not for a phone with the switch). Returns the
## call that's out ("" once it's parked).
func step(game, p, e_up: float, e_in: float, slow: bool, at: Vector3, delta: float) -> String:
	if stage == 0:
		_start(game, p)
	var want := ""
	if stage == 1 or stage == 2:
		# (sent back down or out again, it's asked for again: up before in, in before the brake)
		if e_up > TOL * (1.0 if stage == 1 else 3.0):
			stage = 1
			want = "HOOK UP"
		elif e_in > TOL * (1.0 if stage == 1 else 3.0):
			stage = 1
			want = "TROLLEY IN"
		else:
			stage = 2
			want = "SLEW BRAKE OFF"
			_hold = _hold + delta if slow else 0.0
			if CabHands.done(p, DONE_WORD) or _hold >= BRAKE_HOLD:
				_parked(game, p, at)
				want = ""
	if want != _call:
		_call = want
		_hold = 0.0
		if want != "":
			game.sfx.hit("radio")
			game.hud.toast("Park the crane · %s" % want, 1.6)
			# (a switch thrown before its turn doesn't count)
			CabHands.done(p, DONE_WORD)
	return _call

func _parked(game, p, at: Vector3) -> void:
	stage = 3
	# (their slab seat's covered while they're in the cab, and a covered seat earns nothing: this
	# is pay for the crane, which they parked themselves)
	var cov = p.get("covering")
	p.set("covering", false)
	game.score.award(p, PAY, "Crane parked")
	p.set("covering", cov)
	game.sfx.hit("ding")
	game.pop("CRANE PARKED · FREE TO SLEW  +$%d" % (PAY * Wallet.CASH), at, Color("7cd992"))
	game.hud.toast("Slew brake's off: the jib swings round with the wind", 2.6)
	if game.get("phones") != null and game.phones.has_method("vibrate"):
		game.phones.vibrate(p, "60")
	if game.autotest:
		print("[autotest]   crane parked for the wind by P%d: hook up, trolley in, slew brake off (paid %d)" % [p.index, PAY])

## The free jib coming round to the wind: its new angle (rad) from `ang`, the wind blowing along `wind`.
func vane(ang: float, wind: float, delta: float) -> float:
	return rotate_toward(ang, wind, VANE * delta)
