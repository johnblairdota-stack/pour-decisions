"""The public round Riverlight (assets/people/people.glb): morning walkers,
joggers, dog walkers, cyclists, people pushing prams, commuters for the
CityCat and the odd sidewalk super watching the pour.

Run:  python tools/blender/people.py [--shape]     (--shape: no paint bake, for a quick look)

  Person   real builds in civvies, in civvies.py: ArmL/R > ElbowL/R,
           LegL/R > KneeL/R, Head
  Dog      a kelpie, 0.5 m at the shoulder, with LegFL/FR/BL/BR, Tail and DogHead
  Bicycle  a flat-bar commuter with WheelF, WheelR and Cranks to turn
  Pram     a three-wheel jogger pram

Materials are by role (top, bottoms, shoes, skin, hair, cap ...): the game
gives each person their own colours by those names.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402,F401  (before bmesh, which it provides)
import civvies  # noqa: E402
import paint  # noqa: E402
from line_gear import skin  # noqa: E402
from kit import (box, build, cylinder, empty, export_glb, reset, sphere, tri_count, tube, torus)  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "people", "people.glb")

PALETTE = {
	"top": "4f8fd6", "bottoms": "2f3a4c", "shoes": "f2f2f2", "sole": "e9e7e1", "sock": "f4f4f2", "skin": "e8b48a", "lips": "a8604e",
	"hair": "4a3422", "brow": "30200f", "hair_tie": "2a2a2a", "eye": "151515", "eye_white": "eeeae2",
	"cap": "d9302c", "lens": "10151d", "pack": "2b2f36", "cup": "f4f1ea", "cup_band": "a87b4f", "cup_lid": "3a3d42",
	"phone": "1d1f22", "screen": "bfe0f2", "lead": "d9302c", "dog": "b07a45", "dog_dark": "5a3a22", "nose": "1d1d1d",
	"frame": "1f6f8f", "tyre": "2a2a2a", "rim": "b9bdc0", "seat": "1d1d1d", "steel": "a9b0b5",
	"pram": "34495e", "pram_hood": "4a6278",
}


def put(name, pieces, parent=None, at=(0, 0, 0), hidden=False, smooth=True):
	return build(name, pieces, PALETTE, parent, at=at, smooth=smooth, hidden=hidden)


def squash(p, x=1.0, y=1.0, z=1.0, at=(0, 0, 0)):
	"""Flattened about a spot, for limbs and bodies that aren't round."""
	return p.warp(lambda v: (at[0] + (v.x - at[0]) * x, at[1] + (v.y - at[1]) * y, at[2] + (v.z - at[2]) * z))


# ---------------------------------------------------------------- the dog

def dog():
	"""A kelpie: deep chest, tucked belly, pricked ears, a brush of a tail. 0.5 m at the shoulder, facing +z."""
	root = empty("Dog")
	r = [0.055, 0.092, 0.100, 0.098, 0.104, 0.116, 0.122, 0.112, 0.080]
	ys = [0.440, 0.432, 0.436, 0.436, 0.424, 0.408, 0.402, 0.420, 0.452]
	body = tube([(0, ys[i], -0.33 + 0.079 * i) for i in range(9)], lambda u: r[round(u * 8)], "dog", 14)
	squash(body, x=0.78)
	body.paint("dog_dark", lambda c: c.y > 0.488)
	neck = squash(tube([(0, 0.44, 0.24), (0, 0.51, 0.305), (0, 0.585, 0.365)], lambda u: 0.088 - 0.026 * u, "dog", 12), x=0.82)
	haunch = [squash(sphere(0.095, "dog", 12, 9, at=(0.055 * s, 0.405, -0.235), s=(0.55, 1.15, 1.0)), 1) for s in (-1, 1)]
	collar = torus(0.068, 0.009, "lead", 18, 5).rot("x", 0.72).move(0, 0.548, 0.336)
	put("Dog_Body", [body, neck, *haunch, squash(collar, x=0.86)], root)
	h = empty("DogHead", (0, 0.605, 0.385), root)
	skull = sphere(0.066, "dog", 14, 10, s=(0.92, 0.88, 1.12))
	snout = squash(tube([(0, -0.004, 0.040), (0, -0.018, 0.085), (0, -0.025, 0.128), (0, -0.026, 0.150)], lambda u: 0.042 - 0.020 * u, "dog", 12), x=0.88)
	mouth = [tube([(0.004 * s, -0.041, 0.147), (0.020 * s, -0.038, 0.105), (0.029 * s, -0.030, 0.066)], 0.0022, "nose", 4) for s in (-1, 1)]
	nose = sphere(0.013, "nose", 8, 6, at=(0, -0.014, 0.153), s=(1.15, 0.85, 0.8))
	ears = []
	for s in (-1, 1):
		e = skin(lambda u, v: ((u - 0.5) * 0.050 * (1 - v) ** 0.8, v * 0.082, 0.010 * (1 - (2 * u - 1) ** 2) * (1 - v)), 6, 5, 0.007, "dog_dark")
		ears.append(e.rot("y", 0.45 * s).rot("z", -0.28 * s).move(0.038 * s, 0.042, -0.018))
	eyes = [sphere(0.0085, "eye", 8, 6, at=(0.033 * s, 0.012, 0.056)) for s in (-1, 1)]
	put("DogHead_Parts", [skull, snout, nose, *mouth, *ears, *eyes], h)
	for nm, x, z, back in (("LegFL", -0.058, 0.215, 0), ("LegFR", 0.058, 0.215, 0), ("LegBL", -0.062, -0.245, 1), ("LegBR", 0.062, -0.245, 1)):
		p = empty(nm, (x, 0.40, z), root)
		pts = [(0, 0.03, 0.0), (0, -0.09, -0.018), (0, -0.19, 0.006), (0, -0.30, 0.004), (0, -0.375, 0.008)] if not back else \
			[(0, 0.01, 0.0), (0, -0.11, 0.030), (0, -0.21, -0.045), (0, -0.30, -0.038), (0, -0.375, -0.026)]
		rad = [0.050, 0.036, 0.024, 0.018, 0.019] if not back else [0.066, 0.046, 0.023, 0.017, 0.019]
		lg = tube(pts, lambda u, rad=rad: rad[round(u * 4)], "dog", 10)
		paw = sphere(0.025, "dog", 10, 6, at=(0, -0.384, pts[-1][2] + 0.013), s=(0.95, 0.66, 1.35))
		put(nm + "_Mesh", [lg, paw], p)
	t = empty("Tail", (0, 0.455, -0.325), root)
	tr = [0.022, 0.030, 0.036, 0.034, 0.022, 0.006]
	put("Tail_Mesh", [tube([(0, 0, 0.02), (0, -0.045, -0.050), (0, -0.115, -0.090), (0, -0.185, -0.110), (0, -0.245, -0.135), (0, -0.285, -0.165)],
		lambda u: tr[round(u * 5)], "dog_dark", 9)], t)


# ---------------------------------------------------------------- bike, pram

BB = (0, 0.285, -0.04)          # the bottom bracket; people.gd puts the feet on the pedals from it


def bicycle():
	"""A flat-bar commuter, 700C wheels on a 1.03 m wheelbase, facing +z: saddle 0.98 m, bars 1.02 m."""
	root = empty("Bicycle")
	R = 0.34
	for nm, z in (("WheelF", 0.55), ("WheelR", -0.48)):
		w = empty(nm, (0, R, z), root)
		pcs = [torus(R - 0.018, 0.018, "tyre", 32, 8).rot("z", math.pi / 2), torus(R - 0.042, 0.010, "rim", 32, 5).rot("z", math.pi / 2),
			cylinder(0.018, 0.09, "steel", 10).rot("z", math.pi / 2).move(0.045, 0, 0)]
		for i in range(20):
			a = 2 * math.pi * i / 20
			b = a + (0.32 if i % 4 < 2 else -0.32)
			pcs.append(tube([(0.022 * (1 if i % 2 else -1), 0.016 * math.cos(b), 0.016 * math.sin(b)), (0, (R - 0.048) * math.cos(a), (R - 0.048) * math.sin(a))], 0.0016, "rim", 3))
		pcs.append(cylinder(0.075, 0.003, "steel", 18).rot("z", math.pi / 2).move(-0.040, 0, 0))      # (a disc brake)
		if z < 0:
			pcs.append(cylinder(0.045, 0.022, "steel", 16).rot("z", math.pi / 2).move(0.050, 0, 0))   # (the cassette)
		put(nm + "_Mesh", pcs, w)
	seat, head_t, head_b = (0, 0.80, -0.205), (0, 0.86, 0.385), (0, 0.72, 0.432)
	fr = [
		tube([BB, seat], 0.017, "frame", 10), tube([BB, head_b], 0.021, "frame", 10), tube([(0, 0.775, -0.197), (0, 0.845, 0.385)], 0.016, "frame", 10),
		tube([head_b, head_t], 0.022, "frame", 10), cylinder(0.024, 0.074, "frame", 12).rot("z", math.pi / 2).move(0.037, BB[1], BB[2]),
		tube([seat, (0, 0.945, -0.247)], 0.0135, "seat", 8), tube([head_t, (0, 0.95, 0.355)], 0.015, "seat", 8), tube([(0, 0.95, 0.355), (0, 0.965, 0.425)], 0.016, "seat", 8),
	]
	for s in (-1, 1):
		fr.append(tube([(0.030 * s, BB[1], BB[2]), (0.045 * s, 0.315, -0.22), (0.058 * s, R, -0.48)], 0.0095, "frame", 7))
		fr.append(tube([(0.012 * s, 0.770, -0.200), (0.045 * s, 0.60, -0.31), (0.058 * s, R, -0.48)], 0.0080, "frame", 7))
		fr.append(tube([(0.020 * s, 0.715, 0.433), (0.047 * s, 0.68, 0.445), (0.052 * s, 0.48, 0.505), (0.052 * s, R, 0.55)], 0.0115, "frame", 7))
		fr.append(tube([(0, 0.965, 0.425), (0.10 * s, 0.972, 0.425), (0.21 * s, 0.978, 0.400)], 0.0125, "seat", 8))
		fr.append(tube([(0.20 * s, 0.9775, 0.402), (0.315 * s, 0.982, 0.372)], 0.0165, "tyre", 10))
		fr.append(tube([(0.205 * s, 0.965, 0.430), (0.215 * s, 0.945, 0.462), (0.285 * s, 0.944, 0.445)], 0.0055, "steel", 5))
	fr.append(tube([(0, 0.95, 0.43), (0.03, 0.87, 0.50), (0.04, 0.70, 0.47), (0.055, 0.42, 0.51)], 0.0035, "tyre", 4))
	saddle = skin(lambda u, v: ((u - 0.5) * (0.040 + 0.108 * (1 - v) ** 1.8), 0.978 - 0.026 * (2 * u - 1) ** 2 * (1.0 - 0.4 * v) + 0.010 * (1 - v) ** 2, -0.375 + 0.265 * v), 8, 8, 0.022, "seat")
	fr.append(saddle)
	for s in (-1, 1):          # a rear rack over the wheel
		fr.append(tube([(0.055 * s, 0.735, -0.24), (0.055 * s, 0.74, -0.62)], 0.0055, "steel", 5))
		fr.append(tube([(0.062 * s, 0.35, -0.49), (0.056 * s, 0.74, -0.52)], 0.0050, "steel", 5))
	fr += [tube([(-0.055, 0.74, z), (0.055, 0.74, z)], 0.0045, "steel", 5) for z in (-0.30, -0.42, -0.54, -0.62)]
	for s, y in ((1, 0.045), (-1, -0.032)):          # the chain's two runs
		fr.append(tube([(0.050, BB[1] + s * 0.078, BB[2]), (0.050, R + y, -0.48)], 0.0042, "steel", 4))
	fr.append(box(0.05, 0.035, 0.022, "lead", 0.006, at=(0, 0.70, -0.63)))
	put("Bicycle_Frame", fr, root)
	c = empty("Cranks", BB, root)
	pcs = [torus(0.080, 0.005, "steel", 26, 4).rot("z", math.pi / 2).move(0.050, 0, 0)]
	pcs += [box(0.004, 0.156, 0.014, "steel").rot("x", a).move(0.050, 0, 0) for a in (0, math.pi / 3, 2 * math.pi / 3)]
	for s in (-1, 1):
		pcs.append(tube([(0.062 * s, 0, 0), (0.072 * s, -0.170 * s, 0)], 0.010, "steel", 6))
		pcs.append(box(0.092, 0.018, 0.074, "tyre", 0.004, at=(0.125 * s, -0.170 * s, 0)))
	put("Cranks_Mesh", pcs, c)


def pram():
	"""A three-wheel jogger pram, the handle at the back (-z) at 1.02 m: seat sling, ribbed hood, a basket under."""
	root = empty("Pram")
	parts = []
	for s in (-1, 1):
		parts.append(tube([(0.265 * s, 1.02, -0.44), (0.265 * s, 0.93, -0.36), (0.245 * s, 0.52, -0.02), (0.12 * s, 0.31, 0.30), (0.05 * s, 0.215, 0.47)], 0.0135, "steel", 8))
		parts.append(tube([(0.250 * s, 0.60, -0.09), (0.285 * s, 0.20, -0.36)], 0.0125, "steel", 8))
		parts.append(tube([(0.245 * s, 0.50, 0.0), (0.262 * s, 0.33, -0.27)], 0.009, "steel", 6))
		parts.append(tube([(0.036 * s, 0.30, 0.40), (0.036 * s, 0.155, 0.50)], 0.010, "steel", 6))
	parts.append(tube([(-0.265, 1.02, -0.44), (0.265, 1.02, -0.44)], 0.019, "seat", 10))
	parts.append(tube([(-0.30, 0.20, -0.36), (0.30, 0.20, -0.36)], 0.011, "steel", 8))

	def sling(u, v):
		# the seat: back, bottom and footwell in one, dished across
		pts = [(0.93, -0.235), (0.74, -0.170), (0.545, -0.085), (0.485, 0.02), (0.50, 0.135), (0.40, 0.215), (0.285, 0.285)]
		i = min(int(v * 6), 5)
		t = v * 6 - i
		y, z = [pts[i][k] + (pts[i + 1][k] - pts[i][k]) * t for k in (0, 1)]
		e = (2 * u - 1) ** 4
		return ((u - 0.5) * (0.40 - 0.10 * max(0.0, v - 0.6)), y + 0.075 * e * (1 - 0.4 * v), z + 0.075 * e)
	parts.append(skin(sling, 12, 18, 0.018, "pram"))

	def hood(u, v):
		a = -0.55 + 2.05 * v          # from low behind, up and over the seat
		t = (u - 0.5) * math.pi
		rib = 1.0 - 0.035 * abs(math.sin(v * math.pi * 4)) ** 0.5 * -1 - 0.035
		r = 0.36 * rib
		c = max(0.0, math.cos(t)) ** 0.42
		return (0.215 * math.copysign(abs(math.sin(t)) ** 0.7, math.sin(t)), 0.70 + r * c * math.cos(a - 0.5), -0.10 + r * c * math.sin(a - 0.5))
	parts.append(skin(hood, 14, 16, 0.010, "pram_hood"))
	parts.append(skin(lambda u, v: ((u - 0.5) * 0.40, 0.235 + 0.09 * (abs(2 * u - 1) ** 6 + abs(2 * v - 1) ** 6) / 1.4, -0.30 + 0.36 * v), 10, 10, 0.006, "pack"))
	parts.append(tube([(-0.20, 0.625, 0.17), (-0.12, 0.655, 0.23), (0.12, 0.655, 0.23), (0.20, 0.625, 0.17)], 0.016, "seat", 8))
	for x, z, r in ((-0.31, -0.36, 0.195), (0.31, -0.36, 0.195), (0.0, 0.50, 0.150)):
		parts.append(torus(r - 0.020, 0.020, "tyre", 22, 7).rot("z", math.pi / 2).move(x, r, z))
		parts.append(torus(r - 0.044, 0.007, "rim", 22, 4).rot("z", math.pi / 2).move(x, r, z))
		parts += [box(0.012, (r - 0.045) * 2, 0.012, "rim").rot("x", a).move(x, r, z) for a in (0.3, 0.3 + math.pi / 3, 0.3 + 2 * math.pi / 3)]
	put("Pram_Body", parts, root)


def main():
	reset()
	civvies.person(put)
	dog()
	bicycle()
	pram()
	objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
	for b in civvies.BUILDS:
		print("  %s in a tee and shorts:" % b, tri_count([o for o in objs if o.name.startswith("Fit_%s_" % b) and "hidden" not in o]))
	for n in ("Dog", "Bicycle", "Pram"):
		print("  %s:" % n, tri_count([o for o in objs if o.parent and (o.parent.name == n or (o.parent.parent and o.parent.parent.name == n))]))
	print("  everything:", tri_count(objs))
	if "--shape" not in sys.argv:
		paint.bake(OUT.replace(".glb", "_paint.webp"), mud=0.0, scale=2.2)
	export_glb(OUT, ao=True, uv=True)
	print("wrote", OUT)


if __name__ == "__main__":
	main()
