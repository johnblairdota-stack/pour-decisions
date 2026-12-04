## The Schwing SPB 35 separate placing boom (John's company's new one: serial 350076, Aug 2026), as an
## alternative to the Putzmeister on Spire's column. Same rig as zboom.gd (one stick steers the hose,
## the boom works out its arms), with the SPB 35's own numbers:
##   - Schwing data sheet "SPB 35" (boom "35 R"): four sections, 9.33 / 8.56 / 8.38 / 8.38 m,
##     joints opening 90 / 238 / 180 / 180 degrees, reach 34.70 m, slew 550 degrees, 4 m end hose, DN125.
##   - Schwing "Roll & Fold": the first knuckle ROLLS, arm 2 swinging up and over to lie on top of arm 1
##     (it opens 238 degrees: flat back over the top, or 58 degrees down past straight to work), and arms
##     3 and 4 FOLD in on top of it. Folded it's a coil: arm 1 at the bottom, arm 2 on it, arm 4 tucked
##     in on arm 2 and arm 3 over the lot. (Arms 3 and 4 open only 180 degrees, so they work bent the
##     same way they fold; the order of the stack is our reading of "roll and fold", not from a drawing.)
##   - The arms are white with the red line along them (John's photo of the crates, 4 Dec 2026).
## Arm box sizes aren't published: these are the Putzmeister's, a touch slimmer (the SPB 35's boom is
## 5.8 t to the MXR's 5.6 t over a similar reach).
extends "res://scripts/zboom.gd"

const SL := [9.33, 8.56, 8.38, 8.38]
const SH := [0.54, 0.46, 0.40, 0.32]
const SW := [0.36, 0.32, 0.28, 0.24]
const END_HOSE := 4.0                      # m (data sheet; the Putzmeister's is 3 m)

func _init() -> void:
	base_l = SL.duplicate()
	lens = SL.duplicate()
	arm_h = SH.duplicate()
	arm_w = SW.duplicate()
	# Joint 1: level to straight up (90 degrees). Joint 2: 180 up and over (the roll) to 58 down (238
	# in all). Joints 3 and 4: 180 each, one way.
	lim = [[0.0, PI * 0.5], [-PI, deg_to_rad(58.0)], [0.0, PI], [0.0, PI]]
	stowed = [0.0, -PI, PI, PI]
	# (up in the air before it rolls up: arm 1 raised, arm 2 straight on, 3 and 4 half in)
	carry = [1.1, -0.4, 1.4, 1.4]
	# Working, wound right in: joint 2 at its 58 degrees, 3 and 4 doing the rest
	curl = [deg_to_rad(58.0), 2.3, 2.3]
	curl_max = 1.0
	rate = [0.2, 0.28, 0.34, 0.42]
	slew_max = deg_to_rad(275.0)          # 550 degrees in all
	body_col = Color("eef0ee")
	# The coil (see above): arm 2 up on top of arm 1; arm 3 up over arm 2 with room for arm 4 under
	# it; arm 4 down onto arm 2. (+ is the arm before's left: up while it points out, down once it's
	# rolled back over.)
	var g := 0.06
	step_off = [0.0,
		(SH[0] + SH[1]) * 0.5 + g,
		-((SH[1] + SH[2]) * 0.5 + g + SH[3] + g),
		-((SH[2] + SH[3]) * 0.5 + g)]

static func full_reach() -> float:
	return SL[0] + SL[1] + SL[2] + SL[3]
