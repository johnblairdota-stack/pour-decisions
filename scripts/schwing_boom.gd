## The Schwing SPB 35 separate placing boom (John's company's new one: serial 350076, Aug 2026), as an
## alternative to the Putzmeister on Spire's column. Same rig as zboom.gd (one stick steers the hose,
## the boom works out its arms), with the SPB 35's own numbers:
##   - Schwing data sheet "SPB 35" (boom "35 R"): four sections, 9.33 / 8.56 / 8.38 / 8.38 m,
##     joints opening 90 / 238 / 180 / 180 degrees, reach 34.70 m, slew 550 degrees, 4 m end hose, DN125.
##   - Schwing "Roll & Fold": arm 2 folds down under arm 1 (that knuckle opens 238 degrees: flat under,
##     or 58 degrees up past straight), and arms 3 and 4 ROLL in between them, each turning the same way
##     as the one before, so folded it's a coil: arm 1 on top, arm 3 under it, arm 4 under that and arm 2
##     at the bottom. Arms 3 and 4 open 180 degrees, one way: they work bent the way they roll up. (The
##     order of the coil is our reading of "roll and fold" and the joint angles, not from a drawing.)
##   - The arms are white with the red line along them (John's photo of the crates, 4 Dec 2026).
## Arm box sizes aren't published: these are the Putzmeister's, a touch slimmer (the SPB 35's boom is
## 5.8 t to the MXR's 5.6 t over a similar reach).
extends "res://scripts/zboom.gd"

const SL := [9.33, 8.56, 8.38, 8.38]
const SH := [0.54, 0.46, 0.40, 0.32]
const SW := [0.36, 0.32, 0.28, 0.24]
const END_HOSE := 4.0                      # m (data sheet; the Putzmeister's is 3 m)

func _init() -> void:
	model = "SPB 35"
	base_l = SL.duplicate()
	lens = SL.duplicate()
	arm_h = SH.duplicate()
	arm_w = SW.duplicate()
	# Joint 1: 10 degrees under level (as the Putzmeister's: the data sheet's 90 is up from level) to
	# straight up. Joint 2: 58 up past straight to 180 down under arm 1 (238 in all). Joints 3 and 4:
	# 180 each, one way.
	lim = [[-0.1745, PI * 0.5], [-deg_to_rad(58.0), PI], [0.0, PI], [0.0, PI]]
	stowed = [0.0, PI, PI, PI]
	# (up in the air before it folds: arm 1 raised, the rest in a loose curl)
	carry = [1.3, 1.2, 0.8, 1.0]
	# Working, wound right in: how far joints 2, 3 and 4 bend together, in these shares
	curl = [2.0, 1.6, 2.3]
	curl_max = 0.9
	rate = [0.2, 0.28, 0.34, 0.42]
	slew_max = deg_to_rad(275.0)          # 550 degrees in all
	body_col = Color("eef0ee")
	# The coil (see above): arm 2 down under arm 1 with room for 3 and 4 between; arm 3 back up just under
	# arm 1; arm 4 down onto arm 2. (+ is the arm before's left: up while it points out, down once it's
	# turned back.)
	var g := 0.06
	step_off = [0.0,
		-((SH[0] + SH[1]) * 0.5 + g + SH[2] + g + SH[3] + g),
		-((SH[1] + SH[2]) * 0.5 + SH[3] + 2.0 * g),
		-((SH[2] + SH[3]) * 0.5 + g)]

static func full_reach() -> float:
	return SL[0] + SL[1] + SL[2] + SL[3]
