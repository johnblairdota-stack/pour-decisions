"""The public's bodies for people.py: the crew's own measured builds (crew.py) in civvies.

  Fit_<build>_Torso    a tee (or the body of a long sleeve) and the seat of the pants
  Arm*/Fit_<build>_Tee, Elbow*/Fit_<build>_Fore     short sleeve, bare arm and hand
  Arm*/Fit_<build>_Sleeve, Elbow*/Fit_<build>_Cuff  long sleeve, hand
  Leg*/Fit_<build>_Shorts, Knee*/Fit_<build>_Shin   shorts and bare legs
  Leg*/Fit_<build>_Pants, Knee*/Fit_<build>_Leg     long pants
  Head/Fit_<build>_Face, Head/Look_<build>_*        hair and beards cut to that head
  Look_*, Hold_*                                    what anyone can wear or carry

The game (scripts/people.gd) keeps one build's parts and drops the rest.
"""
import math

import numpy as np
from mathutils import Vector

import crew as C
from crew import (AVG_V, FI, HAND, HEAD_K, HEM, HIP, KNEE, LIFT, N, NECK, Body, clip, cut_out, flat, game_side, hv, limb,  # noqa: F401
	part, ramp, skin, smooth, stand_off)
from kit import arc_points, box, cylinder, empty, lathe, sphere, tube, torus

BUILDS = ["avg", "lean", "belly", "fem"]
SHORTS = 0.58 + LIFT
TEE = 1.29 + LIFT


def torso(b, root, put):
	y, x = b.v[:, 1], np.abs(b.v[:, 0])
	t = smooth(part("torso"), 4)
	loose = 0.012 + 0.020 * ramp(y, 1.12, 0.95) - 0.014 * ramp(t, 0.55, 0.2) * ramp(y, 1.2, 1.3) * ramp(x, 0.09, 0.13) - 0.008 * ramp(y, 1.47 + LIFT, 1.52 + LIFT) * ramp(x, 0.11, 0.08)
	sv = b.cloth(loose, 12 if b.name != "belly" else 24)
	sy, sx = sv[:, 1], np.abs(sv[:, 0])
	keep = ((t > 0.2) | ((sy > 1.42 + LIFT) & (sx < 0.135))) & (sy > HEM - 0.05) & (sy < 1.60 + LIFT) & ((part("thighL", "thighR") < 0.9) | (sy > HEM))
	shirt = clip(cut_out(sv, keep, 980, "top"), 1, HEM + 0.005)
	n = Vector((0, 1, 0.42)).normalized()
	import bmesh
	bmesh.ops.bisect_plane(shirt.bm, geom=shirt.bm.verts[:] + shirt.bm.edges[:] + shirt.bm.faces[:],
		plane_co=(0, 1.535 + LIFT, 0.0), plane_no=n, dist=0.0002, clear_outer=True)
	b.tree = C.BVHTree.FromBMesh(shirt.bm)
	# (the neck's ribbed band, on the cut)
	rib = []
	for i in range(22):
		a_ = 2 * math.pi * i / 22
		d = Vector((math.sin(a_), -0.42 * math.cos(a_), math.cos(a_)))
		hit = b.tree.ray_cast(Vector((0, 1.531 + LIFT, 0.0)) + d * 0.2 - Vector((0, 0.004, 0)), -d)
		if hit[0] is not None:
			rib.append(tuple(hit[0] - d * 0.001))
	pieces = [shirt, tube(rib, 0.0065, "top", 6, closed=True)]
	r = {"fem": 0.044, "lean": 0.047}.get(b.name, 0.050)
	for s in (-1, 1):
		pieces.append(sphere(r, "top", 10, 7, at=(b.shoulder.x * s - 0.014 * s, b.shoulder.y - 0.012, b.shoulder.z)))
	pv = b.cloth(np.full(N, 0.010), 6)
	hips = cut_out(pv, (part("torso", "thighL", "thighR") > 0.4) & (pv[:, 1] < 1.0 + LIFT) & (pv[:, 1] > 0.76 + LIFT), 220, "bottoms")
	pieces.append(clip(clip(hips, 1, 0.80 + LIFT), 1, HEM + 0.02, False))
	for s in (-1, 1):
		pieces.append(sphere(0.078, "bottoms", 10, 7, at=(b.hip.x * s * 0.92, b.hip.y - 0.03, b.hip.z)))
	put("Fit_%s_Torso" % b.name, pieces, root)
	# A day pack, its straps lying over the shoulders on this body
	back = min(C.onx(b, x, 1.28 + LIFT, 0.0, -1)[2] for x in (-0.08, 0.0, 0.08))
	pack = box(0.27, 0.40, 0.13, "pack", 0.045, at=(0, 1.24 + LIFT, back - 0.055))
	pocket = box(0.21, 0.17, 0.05, "pack", 0.022, at=(0, 1.15 + LIFT, back - 0.125))
	straps = []
	for s in (-1, 1):
		pts = [C.onx(b, 0.085 * s, 1.44 + LIFT, 0.006, -1), C.over(b, 0.088 * s, -0.02), C.over(b, 0.09 * s, 0.03)]
		pts += [C.onx(b, (0.092 + 0.022 * k / 3) * s, 1.42 + LIFT - 0.27 * k / 3, 0.006) for k in range(4)]
		straps.append(flat(pts, 0.022, 0.008, "pack"))
	put("Look_%s_backpack" % b.name, [pack, pocket, *straps], root, hidden=True)


def arm(b, a, e, side, put):
	s = "L" if side > 0 else "R"
	g = game_side(side)
	o = Vector((C.Body.shared.shoulder.x * side, C.Body.shared.shoulder.y, C.Body.shared.shoulder.z))
	k = Vector((C.Body.shared.elbow.x * side, C.Body.shared.elbow.y, C.Body.shared.elbow.z))
	w = Vector((C.Body.shared.wrist.x * side, C.Body.shared.wrist.y, C.Body.shared.wrist.z))
	# (every build's arm brought over the same joints)
	v = b.v.copy()
	y = v[:, 1]
	up, fore, hand = part("upper" + s), part("fore" + s), part("hand" + s)
	arm_ = up + fore + hand
	ys = [b.wrist.y, b.elbow.y, b.shoulder.y]
	for i in range(3):
		d = [(w - Vector((b.wrist.x * side, b.wrist.y, b.wrist.z)))[i], (k - Vector((b.elbow.x * side, b.elbow.y, b.elbow.z)))[i],
			(o - Vector((b.shoulder.x * side, b.shoulder.y, b.shoulder.z)))[i]]
		v[:, i] += np.interp(y, ys, d) * smooth(arm_, 3)
	y = v[:, 1]
	keep = b.v
	b.v = v
	n = b.normals(v)
	ups = smooth(up, 4)
	tee = b.cloth(0.010 + 0.010 * ramp(y, 1.40, 1.26) - 0.014 * ramp(ups, 0.5, 0.15), 6)
	long_ = b.cloth(0.010 + 0.004 * ramp(y, 1.40, 1.26) - 0.014 * ramp(ups, 0.5, 0.15) - 0.002 * ramp(y, 1.1, 0.96), 6)
	b.v = keep
	top = lambda c, at: clip(cut_out(c, (ups > 0.12) & (c[:, 1] > at - 0.05) & (part("torso") < 0.9), 190, "top", o), 1, at - o.y)
	m = up + fore > 0.5
	put("Fit_%s_Tee%s" % (b.name, g), [top(tee, TEE), limb(v, m, k, w, TEE + 0.06, None, "skin", o, nu=10)], a)
	hd = lambda mat_v: cut_out(mat_v, (hand > 0.35), 260, "skin", k)
	put("Fit_%s_Fore%s" % (b.name, g), [limb(v, m, k, w, None, w.y - 0.012, "skin", k, nu=10), hd(v)], e)
	put("Fit_%s_Sleeve%s" % (b.name, g), [top(long_, k.y + 0.10), limb(long_, m, k, w, k.y + 0.104, None, "top", o, sink=0.0006, nu=10)], a, hidden=True)
	put("Fit_%s_Cuff%s" % (b.name, g), [limb(long_, m, k, w, None, w.y + 0.006, "top", k, nu=10), hd(v)], e, hidden=True)
	return n


def leg(b, l, kn, side, put):
	s = "L" if side > 0 else "R"
	g = game_side(side)
	h, k = Vector((HIP.x * side, HIP.y, HIP.z)), Vector((KNEE.x * side, KNEE.y, KNEE.z))
	an = Vector((b.ankle.x * side, b.ankle.y, b.ankle.z))
	v, y = b.v, b.v[:, 1]
	th, sh = part("thigh" + s), part("shin" + s)
	m = th + sh > 0.5
	pv = b.cloth(0.008 + 0.026 * ramp(y, 0.95, 0.66), 8)
	shorts = cut_out(pv, (th > 0.12) & (pv[:, 1] > SHORTS - 0.05), 220, "bottoms", h)
	clip(clip(shorts, 1, SHORTS - h.y), 1, HEM + 0.02 - h.y, False)
	put("Fit_%s_Shorts%s" % (b.name, g), [shorts, limb(v, m, k, an, SHORTS + 0.09, None, "skin", h, nu=12)], l)
	put("Fit_%s_Shin%s" % (b.name, g), [limb(v, m, k, an, None, 0.115, "skin", k, nu=12)], kn)
	lv = b.cloth(0.006 + 0.012 * ramp(y, 0.95, 0.7), 10)
	seam = k.y + 0.13
	up = cut_out(lv, (th + sh > 0.12) & (lv[:, 1] > seam - 0.05), 300, "bottoms", h, fine=lv[:, 1] < seam + 0.03)
	clip(clip(up, 1, seam - h.y), 1, HEM + 0.02 - h.y, False)
	put("Fit_%s_Pants%s" % (b.name, g), [up, limb(lv, m, k, an, seam + 0.004, None, "bottoms", h, sink=0.0003, nu=16)], l, hidden=True)
	put("Fit_%s_Leg%s" % (b.name, g), [limb(lv, (sh + th + part("foot" + s) > 0.5), k, an, None, 0.098, "bottoms", k, over=(0.055, 0.066, 0.076))], kn, hidden=True)


def shoe(b, kn, side, put):
	"""A runner: a thick sole kicked up at the toe, a padded collar, laces."""
	k = Vector((KNEE.x * side, KNEE.y, KNEE.z))
	an = b.ankle
	rows = [(0.0, -0.080, 0.176, 0.040), (0.006, -0.086, 0.188, 0.046), (0.026, -0.086, 0.190, 0.047), (0.029, -0.079, 0.183, 0.043),
		(0.052, -0.078, 0.176, 0.043), (0.070, -0.075, 0.150, 0.041), (0.086, -0.071, 0.112, 0.038), (0.105, -0.067, 0.074, 0.037), (0.122, -0.066, 0.054, 0.038)]
	p = C.last(rows, "shoes")
	p.warp(lambda c: (c.x, c.y + 0.014 * max(0.0, (c.z - 0.10) / 0.09) ** 2, c.z))
	p.paint("sole", lambda c: c.y < 0.028)
	sock = cylinder(0.0445, 0.05, "sock", 12, at=(0, 0.095, -0.006))
	laces = [tube([(-0.022, 0.083 + 0.013 * i, zz), (0.022, 0.085 + 0.013 * i, zz)], 0.0032, "sole", 4) for i, zz in enumerate((0.122, 0.100, 0.080))]
	put("Shoe%s" % game_side(side), [q.rot("y", 0.12 * side).move(an.x * side - k.x, -k.y, an.z - 0.002 - k.z) for q in (p, sock, *laces)], kn)


def head(b, h, put):
	put("Fit_%s_Face" % b.name, C.head_parts(b, 2300), h)
	ay, az, ax = AVG_V[:, 1] - LIFT, AVG_V[:, 2], np.abs(AVG_V[:, 0])
	hf, bf = C.hair_field(b.name != "fem"), C.beard_field()
	mess = 0.0035 * np.sin(ax * 190 + az * 60) * np.sin(az * 150)
	short = lambda k=1.0: stand_off(b, hf, k * (0.005 + 0.020 * ramp(ay, 1.65, 1.77) + mess))
	wear = lambda nm, pcs: put("Look_%s_%s" % (b.name, nm), pcs, h, hidden=True)
	if b.name == "fem":
		smooth_ = lambda: stand_off(b, hf, 0.006 + 0.007 * ramp(ay, 1.66, 1.76))
		tie = sphere(0.016, "hair_tie", 8, 5).move(*hv(0, 1.70, -0.092))
		tail = tube([hv(0, 1.70, -0.082), hv(0, 1.708, -0.115), hv(0, 1.67, -0.150), hv(0.004, 1.59, -0.160), hv(0.008, 1.51, -0.150), hv(0.01, 1.46, -0.140)],
			lambda u: 0.012 + 0.021 * math.sin(math.pi * min(1.0, u * 1.15)) ** 0.7 * (1 - 0.35 * u), "hair", 9)
		wear("ponytail", [smooth_(), tie, tail])
		wear("bun", [smooth_(), sphere(0.040, "hair", 12, 8, s=(1.1, 0.95, 0.85)).move(*hv(0, 1.735, -0.092))])
		wear("long", [smooth_(), C.drape(1.735, 1.44, 0.082, 0.100, -0.070, -0.105, 5.0, 4, cols=13, rows=7, spread=1.62)])
	else:
		wear("short", [short()])
		wear("buzz", [stand_off(b, hf, np.full(N, 0.0042))])
		chin = ramp(ay, 1.632, 1.575) * ramp(az, 0.02, 0.09)
		wear("beard", [stand_off(b, bf, 0.0035 + 0.010 * chin)])
	if b.name != "avg":
		return
	# A cap: the crown laid on the skull itself, a curved peak out in front
	line = 1.712 + 0.10 * (az - 0.05)
	put("Look_cap", [stand_off(b, np.where(part("head") > 0.5, ay - line, -1.0), np.full(N, 0.019), "cap", edge=0.004),
		skin(lambda u, v: hv((u - 0.5) * 0.158 * (1 - 0.25 * v ** 2), 1.724 - 0.030 * (2 * u - 1) ** 2 - 0.016 * v,
			0.146 + 0.076 * v * math.sqrt(max(0.0, 1 - 0.72 * (2 * u - 1) ** 2)) - 0.075 * (2 * u - 1) ** 2), 10, 4, 0.004, "cap"),
		sphere(0.007, "cap", 6, 4).move(*hv(0, float(ay.max()) + 0.019, float(az[ay.argmax()])))], h, hidden=True)
	bucket = lathe([(0.150, -0.052), (0.114, 0.0), (0.106, 0.075), (0.092, 0.092), (0.0, 0.096)], 20, "cap", cap_bottom=False, depth=1.18)
	put("Look_bucket", [bucket.move(*hv(0, 1.735, 0.028))], h, hidden=True)
	# Sunnies: two lenses, a bridge and arms back to the ears
	fr = []
	for s in (-1, 1):
		c = Vector((0.0335 * s, 1.6705, 0.0))
		def lens(u, v, s=s, c=c):
			x = c.x + (u - 0.5) * 0.050
			yy = c.y + (v - 0.5) * 0.036 * (1 - 0.22 * abs(2 * u - 1) ** 3)
			return hv(x, yy, 0.1585 - 5.2 * x * x)
		fr.append(skin(lens, 6, 4, 0.003, "lens"))
		fr.append(tube([hv(0.058 * s, 1.676, 0.141), hv(0.078 * s, 1.676, 0.110), hv(0.082 * s, 1.674, 0.040), hv(0.081 * s, 1.662, 0.018)], 0.0022, "lens", 5))
	fr.append(tube([hv(-0.010, 1.676, 0.1585), hv(0, 1.678, 0.160), hv(0.010, 1.676, 0.1585)], 0.0022, "lens", 5))
	put("Look_sunnies", fr, h, hidden=True)
	band = tube([hv(0.088 * math.sin(a), 1.688 + 0.110 * math.cos(a), 0.022) for a in [-1.6 + 3.2 * i / 14 for i in range(15)]], 0.006, "pack", 6)
	cups = [cylinder(0.034, 0.024, "pack", 14, 0.006).rot("z", -math.pi / 2 * s).move(*hv(0.082 * s, 1.664, 0.026)) for s in (-1, 1)]
	put("Look_headphones", [band, *cups], h, hidden=True)


def holds(e, side, put):
	"""What the hand carries, in the forearm's own space (its hand hangs at about y -0.33)."""
	palm = Vector((-0.004 * side, -0.335, 0.045))
	if side > 0:
		# (upright once the forearm's level: the cup's axis runs along the forearm's front)
		cup = lathe([(0.0, 0.0), (0.029, 0.0), (0.038, 0.098), (0.0, 0.098)], 14, "cup")
		band = lathe([(0.0325, 0.028), (0.0345, 0.029), (0.0378, 0.068), (0.0358, 0.069)], 14, "cup_band", cap_top=False, cap_bottom=False)
		lid = lathe([(0.0, 0.098), (0.0405, 0.098), (0.0405, 0.104), (0.036, 0.107), (0.034, 0.116), (0.0, 0.114)], 14, "cup_lid")
		put("Hold_coffee", [q.move(0, -0.035, 0).rot("x", math.pi / 2).move(*palm) for q in (cup, band, lid)], e, hidden=True)
		ph = box(0.074, 0.152, 0.009, "phone", 0.004)
		glow = box(0.068, 0.140, 0.002, "screen", 0.0, at=(0, 0, 0.0052))
		put("Hold_phone", [q.move(*(palm + Vector((0, -0.035, 0.0)))) for q in (ph, glow)], e, hidden=True)
	else:
		loop = torus(0.042, 0.007, "lead", 14, 5).rot("x", math.pi / 2).move(*(palm + Vector((0, 0.0, -0.01))))
		put("Hold_lead", [loop], e, hidden=True)


def person(put):
	root = empty("Person")
	bodies = [Body(n) for n in BUILDS]
	avg = bodies[0]
	C.Body.shared = avg
	limbs = []
	for s, side in (("L", -1), ("R", 1)):
		sh, el = avg.shoulder, avg.elbow
		a = empty("Arm" + s, (sh.x * side, sh.y, sh.z), root)
		e = empty("Elbow" + s, ((el.x - sh.x) * side, el.y - sh.y, el.z - sh.z), a)
		l = empty("Leg" + s, (HIP.x * side, HIP.y, HIP.z), root)
		k = empty("Knee" + s, ((KNEE.x - HIP.x) * side, KNEE.y - HIP.y, KNEE.z - HIP.z), l)
		limbs.append((side, a, e, l, k))
	h = empty("Head", tuple(NECK), root)
	for b in bodies:
		torso(b, root, put)
		for side, a, e, l, k in limbs:
			arm(b, a, e, side, put)
			leg(b, l, k, side, put)
		head(b, h, put)
	for side, a, e, l, k in limbs:
		shoe(avg, k, side, put)
		holds(e, side, put)
	old = C.put
	C.put = put
	C.eyes(h)
	C.put = old
