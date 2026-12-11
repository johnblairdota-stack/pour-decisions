extends RefCounted
class_name FloorCurve
## The difficulty curve up a tower (theme 3 on docs/scoreboard.md: it ran backwards, the
## top floors easier than the bottom). What changes with the floor lives here, so the
## jobs' own files only ask.
##
##   Off-spec loads: about 1 in 10 on the first slab, rising to 1 in 4 by the top (the
##   truck hand's job gets harder up the tower, not only the pump op's). It was about
##   1 in 5 on every floor.

const OFFSPEC_BASE := 0.21     # the share line.gd's truck roll was tuned for
const OFFSPEC_LOW := 0.10      # the first slab
const OFFSPEC_HIGH := 0.25     # the top slab

## 0 on a tower's first slab .. 1 on its top one. -1 for a tutorial or the boom truck
## (they keep today's roll).
static func frac(game) -> float:
	if game == null or bool(game.get("tutorial")) or bool(game.get("bowen")) or String(game.get("kit")) == "truck":
		return -1.0
	var top := 33.0 if bool(game.get("spire")) else 10.0
	return clampf(float(game.k) / top, 0.0, 1.0)

## The share of loads that turn up off spec on this floor.
static func offspec(game) -> float:
	var f := frac(game)
	if f < 0.0:
		# (a tutorial or the boom truck is a first slab: round 7 found the tutorial getting the
		# top floors' rate of bad loads, and its first pour stalled on rejects)
		return OFFSPEC_LOW
	return lerpf(OFFSPEC_LOW, OFFSPEC_HIGH, f)

## line.gd's truck roll `r` (under 0.21 is an off-spec load), rescaled for this floor.
static func load_roll(game, r: float) -> float:
	return r * OFFSPEC_BASE / offspec(game)
