## House rules for a person in a tower crane's cab, the same on Riverlight's climb (lattice_cab.gd)
## and Spire's column climb (mast_climb.gd). From the 6 Dec crane op critique (a working crane
## operator, a game developer and a first-timer, blind from recordings):
##  - the crane op's paid and graded for each lift (it paid nothing: the dogman got the landing);
##  - a call's held at least a second before the next one (they flipped inside a second);
##  - a cab that's gone quiet on a call gets a nudge before the crane's own driver takes it back;
##  - Spire's crane holds a flying load in a gust over the limit, as Riverlight's does.
extends RefCounted

const Wallet := preload("res://scripts/wallet.gd")
const NUDGE_AT := 8.0        # s idle on a call before the nudge (the hand-back's at CAB_IDLE, 20)
const CALL_HOLD := 1.0       # s a call stands before the next (a stop's never held back)
const WIND_HOLD_MAX := 10.0  # s at most for one wind hold: the gust "eases" and the lift goes on
const WIND_COOL := 25.0      # s before the next hold
const SHARP := 2.5           # s of calls left unanswered in a lift and it's still "sharp"

## Idle time's just gone past the nudge: tell them on the TV and buzz their phone.
static func nudge(game, p, was: float, now: float) -> void:
	if p == null or was >= NUDGE_AT or now < NUDGE_AT:
		return
	if game.autotest:
		print("[autotest]   nudge to the crane cab (P%d, idle %.0fs)" % [p.index, now])
	game.hud.toast("P%d, the dogger's calling: hold what the gold arrow says, or the crane's driver takes it back" % p.index, 3.0)
	if game.get("phones") != null and game.phones.has_method("vibrate"):
		game.phones.vibrate(p, "90,60,90")

## Pay the crane op for a lift, graded: `late` s of calls they left unanswered, `knocks` it hit.
static func pay(game, p, at: Vector3, late: float, knocks := 0, notes: Array = []) -> void:
	if p == null or not is_instance_valid(p) or p.bot:
		return
	var faults: int = knocks + notes.size()
	var clean: bool = faults == 0 and late < SHARP
	var amount: int = 30 if clean else maxi(10, 20 - 5 * faults)
	# (their slab seat's covered while they're up in the cab, and a covered seat earns nothing:
	# this is pay for the crane, which they're working themselves)
	var cov = p.get("covering")
	p.set("covering", false)
	game.score.award(p, amount, "Crane lifts")
	p.set("covering", cov)
	var bits: Array = notes.duplicate()
	if knocks > 0:
		bits.append("%d KNOCK%s" % [knocks, "" if knocks == 1 else "S"])
	if bits.is_empty() and not clean:
		bits.append("SLOW ON THE CALLS")
	var why := "SHARP ON THE CALLS" if clean else " · ".join(bits)
	if game.autotest:
		print("[autotest]   crane op paid %d (%s, %.1fs late, %d knocks)" % [amount, why, late, knocks])
	game.pop("CRANE OP · %s  +$%d" % [why, amount * Wallet.CASH], at, Color("7cd992") if clean else Color("ffc72c"))

## Whether a gust's over the crane's limit right now.
static func gusting(game) -> bool:
	return game.climb != null and game.climb.wind_gust >= game.climb.WIND_STOP
