## Shared arm-and-body moves for the crew, so the same real action looks the same on every job: a
## hammer blow with a wind-up, a fast hit and a bounce back; a big two-arm beckon a truck driver can
## read in the mirror. (The animator critic, rounds 3 and 4: "knocking pins stands upright with no
## swing of a hammer", "beckon it back shows no arm signal that can be read".)
extends RefCounted

const HAMMER_T := 0.6     # s a blow

## Hammering at something in front: the left hand steadies the pin or wedge, the right swings.
## `t` is any running clock; call it every frame, after animate().
static func hammer(p, t: float, low := false) -> void:
	var u := fmod(t, HAMMER_T) / HAMMER_T
	var arm: float
	var lean: float
	if u < 0.6:
		# Up and back, slowing at the top
		var k := ease(u / 0.6, 0.4)
		arm = lerpf(-1.0, -2.85, k)
		lean = lerpf(0.08, -0.04, k)
	elif u < 0.72:
		# Down, fast, into the hit
		var k := (u - 0.6) / 0.12
		arm = lerpf(-2.85, -0.8, k * k)
		lean = lerpf(-0.04, 0.16, k)
	else:
		# The bounce off it, and settle
		var k := (u - 0.72) / 0.28
		arm = lerpf(-0.8, -1.0, ease(k, 0.5))
		lean = lerpf(0.16, 0.08, k)
	var reach := 0.35 if low else 0.0
	p.pose_arms(Vector3(-1.1 + reach, 0, -0.15), Vector3(arm + reach, 0, 0.22))
	p.lean(lean + (0.2 if low else 0.0), 0.8)
	if low:
		p.crouch(0.12)


## "Come back": both arms up in front, forearms beckoning towards the chest, the body rocking with it.
static func beckon(p, t: float) -> void:
	var w := sin(t * 5.5)
	p.pose_arms(Vector3(-1.75 - 0.85 * w, 0, -0.45), Vector3(-1.75 - 0.85 * w, 0, 0.45))
	p.lean(-0.05 - 0.05 * w, 0.6)


## "Stop": both arms straight up, palms out, set back on the heels.
static func stop_sign(p) -> void:
	p.pose_arms(Vector3(-3.0, 0, -0.9), Vector3(-3.0, 0, 0.9))
	p.lean(-0.06, 0.8)
