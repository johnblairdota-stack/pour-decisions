"""The wildlife round Riverlight (assets/wildlife/wildlife.glb): what you'd see
on a weekday morning in the park, on the river and up the gum trees at
Hamilton.

Run:  python tools/blender/wildlife.py

Ground birds, pecking about the grass and the paths:
  BushTurkey     Australian brush-turkey: black, a bare red head, the
                 male's yellow wattle, a tall flat tail
  Ibis           Australian white ibis: white, a bare black head and a long
                 curved bill, black plumes at the tail
  Lapwing        masked lapwing: brown back, white front, yellow face
  Curlew         bush stone-curlew: streaky grey-brown, long legs, big
                 yellow eyes; stands stock still
  Magpie         Australian magpie, black and white
Perched:
  Kookaburra     laughing kookaburra: a big head and bill, brown and cream
Flying:
  Lorikeet       rainbow lorikeet, wings out (WingL, WingR flap)
On the river:
  Pelican        Australian pelican, floating, the big pink bill
Mammals and reptiles:
  Koala          sitting, arms round a trunk (the trunk's on its -z side)
  Possum         common brushtail possum, on all fours
  WaterDragon    eastern water dragon, basking

Each faces +z with its feet (or waterline) at y = 0. Birds have Head, Tail,
LegL, LegR (and WingL, WingR) for the game to move; the others Head and Tail.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402  (before bmesh, which it provides)
import bmesh  # noqa: E402
import paint  # noqa: E402
from kit import Piece, build, empty, export_glb, reset, sphere, torus, tri_count, tube  # noqa: E402
from line_gear import skin  # noqa: E402
from mathutils import Vector  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "wildlife", "wildlife.glb")

PALETTE = {
	"turkey": "1d1d1f", "turkey_brown": "3a2e26", "wattle_red": "d0342c", "wattle_yellow": "f2c14e",
	"leg_grey": "6d6c6e", "ibis": "f1efe8", "ibis_dirty": "d8d2c0", "black": "151515", "lap_brown": "8a6f4e",
	"lap_white": "f4f2ea", "lap_yellow": "f2d23c", "leg_pink": "c98a7a", "curlew": "8d7f6b", "curlew_streak": "6d5f4d", "curlew_buff": "b3a287", "curlew_dark": "463a2e", "curlew_leg": "a89a62",
	"eye_yellow": "f2c94c", "eye": "151515", "magpie_white": "f4f4f2", "kooka_brown": "5c4532", "kooka_cream": "efe4cf",
	"kooka_blue": "4f7fb0", "bill_dark": "2e2a26", "bill_pale": "d9c7a0", "lori_green": "3f9a3a", "lori_blue": "3255b0",
	"lori_orange": "f08a24", "lori_red": "d9302c", "pelican": "f6f4ee", "pelican_black": "222222", "bill_pink": "f2b8a8",
	"koala": "8a8782", "koala_light": "cdc7bb", "koala_brown": "7d6c60", "koala_pale": "a19c93", "koala_shade": "6f6b67", "koala_dark": "55524f", "nose": "1d1d1d", "possum": "7f7768", "possum_dark": "2a2a2a",
	"possum_pink": "e7a7a0", "dragon": "6f7a5a", "dragon_dark": "3a3f33", "dragon_red": "b8553a",
}


def put(name, pieces, parent=None, at=(0, 0, 0)):
	o = build(name, pieces, PALETTE, parent, at=at, crease=50)
	o["ao_floor"] = 0.45
	return o


# ---------------------------------------------------------------- shapes

def smooth(rows, k):
	"""Fills in between rows of numbers with a curve through them all, `k` steps a gap."""
	out = []
	n = len(rows)
	for i in range(n - 1):
		a, b, c, d = rows[max(0, i - 1)], rows[i], rows[i + 1], rows[min(n - 1, i + 2)]
		for q in range(k):
			t = q / k
			out.append(tuple(0.5 * (2 * b[m] + (c[m] - a[m]) * t + (2 * a[m] - 5 * b[m] + 4 * c[m] - d[m]) * t * t + (3 * b[m] - a[m] - 3 * c[m] + d[m]) * t ** 3) for m in range(len(b))))
	return out + [tuple(rows[-1])]


def cut_marks(bm, marks):
	"""Cuts the faces along the edges of the markings, so a patch of colour has a clean line round it."""
	new = set()
	kind = {v: marks(v.co) for v in bm.verts}
	for e in [e for e in bm.edges if kind[e.verts[0]] != kind[e.verts[1]]]:
		a, b = e.verts
		lo, hi = 0.0, 1.0
		for _ in range(9):
			t = (lo + hi) / 2
			if marks(a.co.lerp(b.co, t)) == kind[a]:
				lo = t
			else:
				hi = t
		_e, v = bmesh.utils.edge_split(e, a, min(0.96, max(0.04, hi)))
		new.add(v)
	for f in bm.faces[:]:
		vs = [v for v in f.verts if v in new]
		while len(vs) >= 2:
			a, b = vs[0], vs[1]
			vs = vs[2:]
			if any(a in e.verts for e in b.link_edges):
				continue
			for g in a.link_faces:
				if b in g.verts:
					bmesh.utils.face_split(g, a, b)
					break


def flesh(rows, mat, n=16, k=3, x=0.0, marks=None):
	"""A body, neck or limb: ovals (y, z, half width, half height) strung on a line down its middle, or
	(y, z, w, h, x) for one off to the side. `marks`: fn(centre) giving another colour, or None."""
	rows = smooth([tuple(r) + ((x,) if len(r) == 4 else ()) for r in rows], k)
	p = Piece(mat)
	rings = []
	for i, (y, z, w, h, xx) in enumerate(rows):
		a, b = rows[max(0, i - 1)], rows[min(len(rows) - 1, i + 1)]
		d = Vector((0, b[0] - a[0], b[1] - a[1])).normalized()
		up = Vector((0, d.z, -d.y))
		w, h = max(w, 0.0008), max(h, 0.0008)
		rings.append([p.bm.verts.new(Vector((xx + math.cos(2 * math.pi * q / n) * w, y, z)) + up * (math.sin(2 * math.pi * q / n) * h)) for q in range(n)])
	for a, b in zip(rings, rings[1:]):
		for q in range(n):
			p.bm.faces.new((a[q], a[(q + 1) % n], b[(q + 1) % n], b[q]))
	p.bm.faces.new(rings[0][::-1])
	p.bm.faces.new(rings[-1])
	if marks:
		cut_marks(p.bm, marks)
		p.bm.faces.ensure_lookup_table()
		p.bm.faces.index_update()
		for f in p.bm.faces:
			m = marks(f.calc_center_median())
			if m:
				p.face_mats[f.index] = m
	return p


def coat(skins, n, ln, w, pick, flow, seed, lift=0.12):
	"""Fur or feathers laid over `skins`: `n` flat locks, `ln` long and `w` wide, each lying back along the
	skin the way `flow`(point) runs. `pick`(point, rng) gives the lock's colour, or (colour, colour of a
	streak down its middle), or None for a bare patch."""
	rng = random.Random(seed)
	out = {}
	fs = [(f.calc_area(), f.calc_center_median(), f.normal.copy(), [v.co.copy() for v in f.verts]) for s in skins for f in _faced(s)]
	for _, c, nn, vs in rng.choices(fs, weights=[f[0] for f in fs], k=n):
		a, b, t = vs[0], vs[rng.randrange(1, len(vs) - 1)], rng.random()
		at = a.lerp(b, t).lerp(c, rng.random())
		d = Vector(flow(at))
		d = d - nn * d.dot(nn)
		m = pick(at, rng)
		if m is None or d.length < 1e-4:
			continue
		d.normalize()
		side = d.cross(nn).normalized()
		k = rng.uniform(0.75, 1.2)
		d = (d + side * rng.uniform(-0.22, 0.22)).normalized()
		main, mid = m if isinstance(m, tuple) else (m, None)
		for mat, ww, up, l0, l1 in ((main, w, 0.0006, -0.35, 0.65), (mid, w * 0.34, 0.0013, -0.30, 0.52)):
			if mat is None:
				continue
			q = out.setdefault(mat, Piece(mat))
			q.wound = True
			lie = lambda f, h: at + d * (ln * k * f) + nn * (up + h)
			q.bm.faces.new([q.bm.verts.new(v) for v in (lie(l0, 0.0), lie(0.1, ln * lift * 0.5) + side * (ww * 0.5), lie(l1, ln * lift), lie(0.1, ln * lift * 0.5) - side * (ww * 0.5))])
	for q in out.values():
		q.bm.normal_update()
	return list(out.values())


def _faced(p):
	"""A skin's faces, their normals pointing out."""
	bmesh.ops.recalc_face_normals(p.bm, faces=p.bm.faces[:])
	p.bm.normal_update()
	return p.bm.faces


def feather(a, b, w, mat, face=(0, 1, 0), t=0.004, bow=0.0, tip=0.35):
	"""A long feather from a to b, `w` wide, its flat side to `face`, rounded off over the last `tip`."""
	a, b, face = Vector(a), Vector(b), Vector(face)
	d = b - a
	side = d.cross(face).normalized()
	out = side.cross(d).normalized()

	def fn(u, v):
		k = 1.0 if v < 1 - tip else math.sqrt(max(0.0, 1 - ((v - 1 + tip) / tip) ** 2))
		k *= 0.6 + 0.4 * min(1.0, v * 3)
		return tuple(a + d * v + side * ((u - 0.5) * w * k) + out * (bow * math.sin(math.pi * v) + 0.15 * w * (1 - (2 * u - 1) ** 2)))
	return skin(fn, 2, 6, t, mat)


def folded(s, rows, mat, tips, tip_mat, marks=None):
	"""A folded wing down one side: the coverts as a shell, then the long flight feathers past the rump.
	tips: [(start, end, width)] with x for the right-hand side."""
	out = [flesh([(y, z, w, h, x * s) for y, z, w, h, x in rows], mat, 12, 3, marks=marks)]
	for a, b, w in tips:
		out.append(feather((a[0] * s, a[1], a[2]), (b[0] * s, b[1], b[2]), w, tip_mat, (s, 0.45, 0)))
	return out


def eyes(r, x, y, z, mat="eye", ring=None, glint=True):
	out = []
	for s in (-1, 1):
		if ring:
			out.append(sphere(r, ring, 12, 8, at=(s * x, y, z)))
			out.append(sphere(r * 0.62, mat, 10, 6, at=(s * (x + r * 0.50), y, z + r * 0.22)))
		else:
			out.append(sphere(r, mat, 10, 7, at=(s * x, y, z)))
		if glint:
			out.append(sphere(r * 0.22, "glint", 6, 4, at=(s * (x + r * 0.86), y + r * 0.42, z + r * 0.45)))
	return out


def beak(rows, mat, n=10, marks=None):
	return flesh(rows, mat, n, 3, marks=marks)


def bird_legs(root, hip_y, hip_x, z, length, mat, thick=0.012, thigh=None, toe=0.07):
	"""Feathered thigh, the backward ankle, a scaly shank, three toes forward and one back."""
	for nm, s in (("LegL", -1), ("LegR", 1)):
		p = empty(nm, (s * hip_x, hip_y, z), root)
		L = length
		pc = [tube([(0, 0.02, 0.0), (0, -L * 0.42, -L * 0.13), (0, -L * 0.46, -L * 0.13), (0, -L + thick, 0.0)], lambda u: thick * (0.85 + 0.35 * abs(2 * u - 1)), mat, 7)]
		if thigh:
			pc.append(flesh([(0.062, 0.012, 0.001, 0.001), (0.045, 0.01, thick * 1.9, thick * 2.2), (0.0, 0.0, thick * 2.4, thick * 2.8), (-L * 0.22, -L * 0.06, thick * 1.7, thick * 1.9), (-L * 0.38, -L * 0.12, thick * 1.0, thick * 1.0)], thigh, 9, 2))
		for a, k in ((0.0, 1.0), (0.62, 0.86), (-0.62, 0.86), (math.pi, 0.45)):
			dx, dz = math.sin(a) * toe * k, math.cos(a) * toe * k
			pc.append(tube([(0, -L + thick, 0), (dx * 0.5, -L + thick * 0.95, dz * 0.5), (dx * 0.9, -L + thick * 0.5, dz * 0.9), (dx, -L + 0.002, dz)], lambda u: thick * (0.72 - 0.45 * u), mat, 6))
		put(nm + "_Mesh", pc, p)


# ---------------------------------------------------------------- the birds

def bush_turkey():
	root = empty("BushTurkey")
	pc = [flesh([(0.47, -0.27, 0.02, 0.02), (0.46, -0.22, 0.075, 0.08), (0.43, -0.10, 0.130, 0.135), (0.42, 0.04, 0.142, 0.150), (0.44, 0.15, 0.112, 0.125), (0.50, 0.215, 0.062, 0.070), (0.555, 0.245, 0.032, 0.036)], "turkey", 18,
		marks=lambda c: "turkey_brown" if c.y < 0.36 and math.sin(c.z * 95 + c.x * 40) > 0.1 else None)]
	for s in (-1, 1):
		pc += folded(s, [(0.50, 0.14, 0.012, 0.02, 0.095), (0.475, 0.07, 0.026, 0.075, 0.125), (0.46, -0.05, 0.028, 0.092, 0.130), (0.455, -0.16, 0.020, 0.066, 0.100), (0.46, -0.23, 0.006, 0.02, 0.070)], "turkey_brown",
			[((0.135, 0.47 - 0.022 * k, -0.04), (0.070, 0.455 - 0.028 * k, -0.30 + 0.018 * k), 0.040) for k in range(4)], "turkey")
	put("BushTurkey_Body", pc, root)
	h = empty("Head", (0, 0.62, 0.26), root)
	put("Head_Parts", [flesh([(-0.075, -0.010, 0.030, 0.032), (-0.035, 0.0, 0.024, 0.026), (0.000, 0.004, 0.026, 0.030), (0.022, 0.022, 0.029, 0.029), (0.016, 0.048, 0.021, 0.021), (0.010, 0.060, 0.012, 0.012)], "wattle_red", 14),
		beak([(0.013, 0.048, 0.013, 0.013), (0.009, 0.072, 0.009, 0.010), (-0.001, 0.092, 0.002, 0.003)], "bill_dark"),
		*[tube([(0.0, 0.048, 0.0 + 0.006 * k), (0.004 * (k % 3 - 1), 0.062, -0.004 + 0.006 * k)], 0.0016, "turkey", 3) for k in range(5)],
		torus(0.034, 0.014, "wattle_yellow", 16, 7).rot("x", 0.45).move(0, -0.060, -0.008), sphere(0.020, "wattle_yellow", 10, 7, at=(0, -0.088, 0.030), s=(0.9, 1.5, 0.7)),
		*eyes(0.0075, 0.0245, 0.028, 0.030, ring="wattle_yellow")], h)
	t = empty("Tail", (0, 0.5, -0.24), root)
	# the tail: a tall flat fan held upright, folded side on like a tent
	fan = []
	for k in range(9):
		a = -0.25 + 1.55 * k / 8
		for s in (-1, 1):
			fan.append(feather((s * 0.012, -0.03, 0.02), (s * (0.018 + 0.010 * math.sin(a)), -0.03 + 0.285 * math.sin(a), 0.02 - 0.250 * math.cos(a)), 0.062, "turkey" if k % 2 else "turkey_brown", (s, 0, 0)))
	put("Tail_Mesh", fan, t)
	bird_legs(root, 0.27, 0.07, 0.02, 0.27, "leg_grey", 0.013, "turkey", 0.085)


def ibis():
	root = empty("Ibis")
	pc = [flesh([(0.455, -0.25, 0.018, 0.018), (0.45, -0.20, 0.062, 0.062), (0.435, -0.08, 0.108, 0.108), (0.44, 0.05, 0.116, 0.118), (0.475, 0.155, 0.082, 0.090), (0.525, 0.210, 0.044, 0.050), (0.56, 0.222, 0.028, 0.032)], "ibis", 18,
		marks=lambda c: "ibis_dirty" if c.y < 0.372 or (c.y < 0.40 and math.sin(c.z * 70) > 0.3) else None)]
	for s in (-1, 1):
		pc += folded(s, [(0.505, 0.12, 0.010, 0.018, 0.075), (0.485, 0.06, 0.022, 0.060, 0.098), (0.47, -0.05, 0.024, 0.078, 0.102), (0.465, -0.15, 0.016, 0.056, 0.078), (0.465, -0.21, 0.005, 0.02, 0.052)], "ibis",
			[((0.105, 0.475 - 0.02 * k, -0.05), (0.050, 0.462 - 0.026 * k, -0.30 + 0.02 * k), 0.034) for k in range(3)], "ibis_dirty")
	put("Ibis_Body", pc, root)
	h = empty("Head", (0, 0.52, 0.2), root)
	neck = flesh([(-0.01, 0.0, 0.034, 0.038), (0.05, 0.040, 0.025, 0.028), (0.11, 0.046, 0.021, 0.024), (0.165, 0.028, 0.021, 0.024), (0.198, 0.030, 0.027, 0.029), (0.205, 0.056, 0.026, 0.027), (0.198, 0.082, 0.016, 0.017)], "black", 14,
		marks=lambda c: "leg_pink" if c.z < 0.028 and c.y > 0.15 and int(c.y * 160) % 3 == 0 else None)
	bill = flesh([(0.198, 0.076, 0.013, 0.015), (0.186, 0.125, 0.0095, 0.012), (0.158, 0.175, 0.0080, 0.0095), (0.112, 0.216, 0.0065, 0.0075), (0.055, 0.236, 0.004, 0.0045)], "black", 9)
	put("Head_Parts", [neck, bill, *eyes(0.0068, 0.0235, 0.208, 0.062, ring="turkey_brown")], h)
	t = empty("Tail", (0, 0.45, -0.22), root)
	pl = [feather((0.020 * k, 0.0, 0.03), (0.030 * k, -0.035, -0.10), 0.036, "ibis") for k in (-1, 0, 1)]
	for k in range(9):      # (the black lace plumes that hang over its tail)
		x = (k - 4) * 0.016
		pl.append(feather((x * 0.7, 0.035, 0.03), (x * 1.5, -0.045 - 0.012 * (k % 3), -0.105 - 0.012 * ((k * 2) % 3)), 0.020, "black", bow=0.022))
	put("Tail_Mesh", pl, t)
	bird_legs(root, 0.34, 0.05, 0.02, 0.34, "black", 0.0095, "ibis", 0.08)


def lapwing():
	root = empty("Lapwing")
	pc = [flesh([(0.262, -0.15, 0.010, 0.010), (0.258, -0.11, 0.040, 0.036), (0.245, -0.03, 0.066, 0.064), (0.246, 0.05, 0.068, 0.068), (0.272, 0.10, 0.046, 0.050), (0.308, 0.115, 0.026, 0.030)], "lap_white", 18,
		marks=lambda c: "black" if (abs(c.x) > 0.026 and 0.045 < c.z < 0.085 and c.y > 0.235) else ("lap_brown" if c.y > 0.272 and c.z < 0.07 else None))]
	for s in (-1, 1):
		pc += folded(s, [(0.285, 0.055, 0.006, 0.010, 0.046), (0.272, 0.02, 0.013, 0.036, 0.060), (0.264, -0.05, 0.013, 0.042, 0.058), (0.262, -0.11, 0.006, 0.022, 0.036)], "lap_brown",
			[((0.062, 0.262 - 0.012 * k, -0.04), (0.026, 0.262 - 0.014 * k, -0.205 + 0.012 * k), 0.020) for k in range(3)], "black")
		pc.append(beak([(0.250, 0.066, 0.004, 0.004), (0.252, 0.078, 0.003, 0.003), (0.258, 0.088, 0.0008, 0.0008)], "lap_yellow", 6).move(0.062 * s, 0, 0))      # (the spur on its wing)
	put("Lapwing_Body", pc, root)
	h = empty("Head", (0, 0.32, 0.1), root)
	head = flesh([(-0.028, 0.006, 0.024, 0.027), (0.0, 0.008, 0.024, 0.027), (0.022, 0.012, 0.027, 0.028), (0.028, 0.030, 0.026, 0.025), (0.020, 0.050, 0.014, 0.014)], "lap_white", 14, marks=lambda c: "black" if c.y > 0.034 else None)
	wat = [skin(lambda u, v, s=s: (s * (0.025 - 0.010 * u + 0.005 * math.sin(math.pi * v)), 0.034 - 0.046 * v * math.sin(math.pi * (0.12 + 0.72 * u)), 0.022 + 0.026 * u), 5, 5, 0.004, "lap_yellow") for s in (-1, 1)]
	put("Head_Parts", [head, *wat, beak([(0.020, 0.046, 0.009, 0.010), (0.016, 0.064, 0.006, 0.007), (0.012, 0.082, 0.0015, 0.0015)], "lap_yellow"), *eyes(0.0062, 0.0265, 0.028, 0.026, ring="lap_yellow")], h)
	t = empty("Tail", (0, 0.26, -0.13), root)
	put("Tail_Mesh", [feather((0.010 * k, 0, 0.03), (0.022 * k, -0.008, -0.055), 0.022, "lap_white" if abs(k) < 2 else "black") for k in (-2, -1, 0, 1, 2)]
		+ [feather((0.010 * k, -0.002, -0.02), (0.022 * k, -0.010, -0.075), 0.023, "black") for k in (-2, -1, 0, 1, 2)], t)
	bird_legs(root, 0.18, 0.03, 0.0, 0.18, "leg_pink", 0.0062, "lap_white", 0.045)


def curlew():
	root = empty("Curlew")
	body = flesh([(0.350, -0.215, 0.012, 0.012), (0.352, -0.15, 0.040, 0.040), (0.352, -0.04, 0.066, 0.074), (0.372, 0.05, 0.068, 0.078), (0.412, 0.108, 0.050, 0.058), (0.452, 0.132, 0.034, 0.038), (0.490, 0.142, 0.026, 0.029), (0.515, 0.146, 0.024, 0.026)], "curlew", 20,
		marks=lambda c: "kooka_cream" if c.y < 0.312 else None)
	pc, wings = [body], []
	for s in (-1, 1):
		wings += folded(s, [(0.412, 0.075, 0.006, 0.012, 0.046), (0.394, 0.03, 0.014, 0.044, 0.060), (0.376, -0.06, 0.014, 0.050, 0.059), (0.362, -0.14, 0.007, 0.030, 0.040)], "curlew",
			[((0.062, 0.366 - 0.014 * k, -0.06), (0.026, 0.342 - 0.016 * k, -0.285 + 0.015 * k), 0.022) for k in range(3)], "curlew_streak")
	pc += wings
	# The plumage: every feather buff with a dark shaft, paler and finer down the throat, white in a
	# bar along the wing's edge
	def plume(c, rng):
		if c.y < 0.315:
			return ("kooka_cream", "curlew") if rng.random() > 0.6 else "kooka_cream"
		if c.z > 0.07:
			return ("curlew_buff", "curlew_dark")
		return (("curlew", "curlew_buff", "curlew")[rng.randrange(3)], "curlew_dark")
	back = lambda c: (0.0, -0.9 if c.z > 0.08 else -0.18, -1.0)
	pc += coat([body], 620, 0.040, 0.013, plume, back, 3, 0.06)
	pc += coat([w for w in wings if len(w.bm.faces) > 60], 620, 0.050, 0.017, lambda c, rng: ("kooka_cream", "curlew") if 0.346 < c.y - 0.06 * c.z < 0.358 else plume(c, rng), back, 4, 0.06)
	put("Curlew_Body", pc, root)
	h = empty("Head", (0, 0.53, 0.15), root)
	head = flesh([(-0.045, -0.006, 0.024, 0.027), (-0.015, -0.002, 0.026, 0.029), (0.012, 0.006, 0.032, 0.033), (0.016, 0.030, 0.030, 0.029), (0.006, 0.052, 0.015, 0.015)], "curlew", 20,
		marks=lambda c: "kooka_cream" if (0.022 < c.y < 0.032 and abs(c.x) > 0.012) or c.y < -0.012 and c.z > 0.0 else ("curlew_dark" if abs(c.x) > 0.020 and -0.012 < c.y < 0.004 else None))
	pc = [head, beak([(0.004, 0.048, 0.010, 0.011), (0.001, 0.072, 0.007, 0.008), (-0.004, 0.100, 0.0015, 0.002)], "bill_dark"), *eyes(0.0135, 0.0235, 0.013, 0.028, ring="eye_yellow")]
	pc += coat([head], 260, 0.020, 0.0065, lambda c, rng: ("curlew_buff", "curlew_dark") if c.y > 0.034 or c.z < -0.004 else None, lambda c: (0.0, -0.5, -1.0), 8, 0.06)
	put("Head_Parts", pc, h)
	t = empty("Tail", (0, 0.345, -0.19), root)
	put("Tail_Mesh", [feather((0.007 * k, 0, 0.03), (0.013 * k, -0.034, -0.115 + 0.010 * abs(k)), 0.022, "curlew_streak" if k % 2 else "curlew") for k in range(-2, 3)], t)
	bird_legs(root, 0.29, 0.032, 0.0, 0.29, "curlew_leg", 0.0062, "curlew", 0.050)


def magpie():
	root = empty("Magpie")
	pc = [flesh([(0.215, -0.165, 0.012, 0.012), (0.212, -0.12, 0.038, 0.036), (0.200, -0.03, 0.062, 0.064), (0.214, 0.05, 0.064, 0.068), (0.256, 0.10, 0.045, 0.050), (0.300, 0.118, 0.031, 0.034)], "black", 18,
		marks=lambda c: "magpie_white" if (c.y > 0.242 and 0.030 < c.z < 0.115) or (c.z < -0.115 and c.y > 0.195) else None)]
	for s in (-1, 1):
		pc += folded(s, [(0.248, 0.065, 0.006, 0.010, 0.046), (0.232, 0.02, 0.013, 0.036, 0.058), (0.222, -0.05, 0.013, 0.042, 0.056), (0.218, -0.11, 0.006, 0.024, 0.038)], "black",
			[((0.060, 0.222 - 0.013 * k, -0.04), (0.026, 0.212 - 0.013 * k, -0.225 + 0.014 * k), 0.021) for k in range(3)], "black",
			marks=lambda c: "magpie_white" if c.y > 0.226 and c.z > -0.085 else None)
	put("Magpie_Body", pc, root)
	h = empty("Head", (0, 0.31, 0.12), root)
	put("Head_Parts", [flesh([(-0.028, -0.004, 0.031, 0.034), (0.0, 0.0, 0.030, 0.034), (0.018, 0.014, 0.030, 0.030), (0.014, 0.036, 0.022, 0.021), (0.006, 0.050, 0.013, 0.013)], "black", 16, marks=lambda c: "magpie_white" if c.z < -0.012 else None),
		beak([(0.005, 0.044, 0.0115, 0.013), (0.004, 0.066, 0.0085, 0.0105), (0.000, 0.086, 0.005, 0.0065), (-0.006, 0.098, 0.0012, 0.0015)], "bill_pale", marks=lambda c: "bill_dark" if c.z > 0.084 else None),
		*eyes(0.0062, 0.0265, 0.014, 0.026, ring="lori_red")], h)
	t = empty("Tail", (0, 0.22, -0.15), root)
	put("Tail_Mesh", [feather((0.008 * k, -0.002 * abs(k), 0.02), (0.016 * k, -0.016, -0.140 + 0.006 * abs(k)), 0.024, "magpie_white") for k in (-2, -1, 0, 1, 2)]
		+ [feather((0.0128 * k, -0.007 - 0.002 * abs(k), -0.07), (0.0165 * k, -0.017, -0.150 + 0.006 * abs(k)), 0.027, "black", t=0.0055) for k in (-2, -1, 0, 1, 2)], t)
	bird_legs(root, 0.13, 0.03, 0.0, 0.13, "black", 0.0065, "black", 0.042)


def kookaburra():
	root = empty("Kookaburra")
	pc = [flesh([(0.105, -0.095, 0.016, 0.016), (0.125, -0.070, 0.046, 0.044), (0.175, -0.025, 0.070, 0.066), (0.235, 0.010, 0.072, 0.070), (0.290, 0.022, 0.060, 0.060), (0.335, 0.028, 0.052, 0.052)], "kooka_cream", 26, 5,
		marks=lambda c: "kooka_brown" if c.z < -0.02 and c.y > 0.15 else None)]
	for s in (-1, 1):
		pc += folded(s, [(0.292, 0.010, 0.006, 0.012, 0.055), (0.262, -0.004, 0.015, 0.036, 0.068), (0.205, -0.034, 0.016, 0.042, 0.068), (0.150, -0.066, 0.009, 0.028, 0.048)], "kooka_brown",
			[((0.066, 0.190, -0.040 - 0.014 * k), (0.026, 0.080 + 0.012 * k, -0.120 - 0.006 * k), 0.022) for k in range(3)], "kooka_brown",
			marks=lambda c: "kooka_blue" if ((c.y - 0.243) / 0.026) ** 2 + ((c.z + 0.012 + (0.243 - c.y) * 0.5) / 0.030) ** 2 < 1.0 else None)
	put("Kookaburra_Body", pc, root)
	h = empty("Head", (0, 0.36, 0.03), root)
	head = flesh([(-0.030, -0.002, 0.052, 0.050), (-0.006, -0.012, 0.058, 0.058), (0.020, 0.000, 0.060, 0.056), (0.022, 0.030, 0.054, 0.046), (0.010, 0.058, 0.036, 0.031), (0.004, 0.068, 0.026, 0.024)], "kooka_cream", 32, 6,
		marks=lambda c: "kooka_brown" if (abs(c.x) > 0.030 and -0.004 < c.y < 0.020) or (abs(c.x) < 0.024 and c.y > 0.045) else None)
	up = beak([(0.010, 0.056, 0.026, 0.016), (0.008, 0.095, 0.020, 0.012), (0.003, 0.130, 0.011, 0.008), (-0.004, 0.152, 0.002, 0.003)], "bill_dark", 12)
	low = beak([(-0.008, 0.056, 0.024, 0.013), (-0.007, 0.095, 0.018, 0.010), (-0.007, 0.128, 0.009, 0.006), (-0.006, 0.146, 0.002, 0.002)], "bill_pale", 12)
	put("Head_Parts", [head, up, low, *eyes(0.0100, 0.0485, 0.014, 0.034, ring="turkey_brown"),
		*[tube([(0.012 * k, 0.062, 0.0), (0.014 * k, 0.068, -0.034), (0.012 * k, 0.052, -0.068)], 0.006, "kooka_brown", 5) for k in (-1, 0, 1)]], h)
	t = empty("Tail", (0, 0.14, -0.1), root)
	tl = []
	for k in (-2, -1, 0, 1, 2):
		a, b = Vector((0.006 * k, 0.01, 0.0)), Vector((0.014 * k, -0.105, -0.105 + 0.004 * abs(k)))
		f = feather(a, b, 0.024, "kooka_rufous", (0, 0.7, -0.7))
		f.paint("black", lambda c: math.sin((c.y - c.z) * 190) > 0.35)
		f.paint("kooka_cream", lambda c: c.y < -0.090)
		tl.append(f)
	put("Tail_Mesh", tl, t)
	bird_legs(root, 0.125, 0.032, -0.012, 0.125, "leg_grey", 0.0075, "kooka_cream", 0.035)


def lorikeet():
	root = empty("Lorikeet")
	put("Lorikeet_Body", [flesh([(0.0, -0.115, 0.008, 0.008), (0.0, -0.075, 0.026, 0.024), (-0.004, -0.01, 0.040, 0.040), (0.0, 0.05, 0.036, 0.037), (0.012, 0.085, 0.027, 0.028)], "lori_green", 18,
		marks=lambda c: ("lap_yellow" if c.z > 0.066 and c.y > 0.0 else ("lori_orange" if c.z > 0.012 else ("lori_blue" if c.z > -0.045 else None))) if c.y < 0.008 or c.z > 0.066 else None)], root)
	h = empty("Head", (0, 0.02, 0.1), root)
	put("Head_Parts", [flesh([(-0.004, -0.016, 0.025, 0.026), (0.002, 0.004, 0.027, 0.028), (0.002, 0.022, 0.021, 0.022), (-0.002, 0.032, 0.013, 0.014)], "lori_blue", 16),
		beak([(0.002, 0.028, 0.0095, 0.010), (-0.001, 0.041, 0.0075, 0.009), (-0.012, 0.050, 0.004, 0.004), (-0.020, 0.049, 0.001, 0.001)], "lori_red"), *eyes(0.0045, 0.0240, 0.007, 0.012, ring="lori_red", glint=False)], h)
	for nm, s in (("WingL", -1), ("WingR", 1)):
		w = empty(nm, (s * 0.035, 0.01, 0.0), root)
		pc = []

		def arm(u, v, s=s):
			x = 0.135 * u
			return (s * x, 0.004 * math.sin(math.pi * v) * (1 - u), 0.034 - 0.012 * u - (0.070 - 0.020 * u) * v)
		pc.append(skin(arm, 6, 4, 0.006, "lori_green"))
		for k in range(7):      # (long primaries at the hand, shorter toward the body, a yellow band under)
			u = k / 6
			a = (s * (0.040 + 0.092 * u), 0.0, 0.010)
			b = (s * (0.050 + 0.185 * u ** 1.1), -0.002, -0.082 + 0.035 * u ** 2)
			pc.append(feather(a, b, 0.026, "lori_green" if k < 3 else "turkey", t=0.0025))
			if 1 < k < 6:
				pc.append(feather((a[0], -0.004, a[2] - 0.022), ((a[0] + b[0]) / 2, -0.005, (a[2] + b[2]) / 2), 0.022, "lap_yellow", t=0.002))
		for k in range(4):
			pc.append(feather((s * (0.010 + 0.026 * k), -0.005, 0.024), (s * (0.014 + 0.028 * k), -0.006, -0.018), 0.030, "lori_orange", t=0.002))
		put(nm + "_Mesh", pc, w)
	t = empty("Tail", (0, 0, -0.09), root)
	put("Tail_Mesh", [feather((0.004 * k, 0, 0.02), (0.013 * k, -0.002 * abs(k), -0.135 + 0.018 * abs(k)), 0.016, "lori_green") for k in range(-3, 4)], t)


def pelican():
	root = empty("Pelican")
	pc = [flesh([(0.20, -0.46, 0.03, 0.03), (0.17, -0.36, 0.13, 0.10), (0.10, -0.15, 0.235, 0.185), (0.10, 0.08, 0.250, 0.200), (0.15, 0.27, 0.180, 0.165), (0.24, 0.36, 0.090, 0.095), (0.31, 0.365, 0.062, 0.066)], "pelican", 22)]
	for s in (-1, 1):
		pc += folded(s, [(0.24, 0.18, 0.02, 0.03, 0.17), (0.215, 0.08, 0.045, 0.105, 0.215), (0.205, -0.12, 0.048, 0.120, 0.205), (0.215, -0.30, 0.030, 0.075, 0.140), (0.225, -0.42, 0.01, 0.03, 0.090)], "pelican",
			[((0.215, 0.215 - 0.035 * k, -0.02), (0.075, 0.235 - 0.045 * k, -0.52 + 0.035 * k), 0.070) for k in range(4)], "pelican_black",
			marks=lambda c: "pelican_black" if c.y < 0.225 or c.z < -0.2 else None)
	put("Pelican_Body", pc, root)
	h = empty("Head", (0, 0.3, 0.32), root)
	neck = flesh([(-0.02, 0.03, 0.060, 0.066), (0.08, 0.075, 0.045, 0.050), (0.19, 0.055, 0.038, 0.043), (0.30, -0.005, 0.036, 0.041), (0.39, -0.030, 0.038, 0.043), (0.445, 0.0, 0.050, 0.050), (0.440, 0.055, 0.042, 0.040), (0.425, 0.095, 0.030, 0.026)], "pelican", 16,
		marks=lambda c: "ibis_dirty" if c.z < -0.035 and c.y > 0.2 else None)
	up = beak([(0.430, 0.080, 0.028, 0.020), (0.375, 0.23, 0.020, 0.011), (0.315, 0.38, 0.024, 0.009), (0.270, 0.49, 0.022, 0.008), (0.250, 0.525, 0.010, 0.010), (0.240, 0.530, 0.004, 0.005)], "bill_pink", 12, marks=lambda c: "leg_grey" if c.z > 0.47 else None)
	low = beak([(0.400, 0.070, 0.030, 0.030), (0.335, 0.20, 0.026, 0.046), (0.285, 0.34, 0.021, 0.034), (0.255, 0.46, 0.014, 0.012), (0.245, 0.505, 0.006, 0.005)], "bill_pouch", 12)
	put("Head_Parts", [neck, up, low, *eyes(0.0125, 0.040, 0.455, 0.048, ring="wattle_yellow"),
		*[feather((0, 0.45, -0.035), (0.012 * k, 0.385, -0.105), 0.016, "ibis_dirty", (0, 0.6, -0.8)) for k in (-1, 0, 1)]], h)
	t = empty("Tail", (0, 0.15, -0.42), root)
	put("Tail_Mesh", [feather((0.022 * k, 0.03, 0.05), (0.048 * k, 0.01, -0.13 + 0.012 * abs(k)), 0.055, "pelican" if abs(k) < 2 else "pelican_black", t=0.007) for k in range(-3, 4)], t)


# ---------------------------------------------------------------- the rest

def claws(at, d, n, r, mat, spread):
	out = []
	at, d = Vector(at), Vector(d)
	side = d.cross(Vector((0, 1, 0))).normalized()
	for k in range(n):
		q = at + side * (spread * (k - (n - 1) / 2))
		out.append(tube([q, q + d * 0.6 + Vector((0, r * 0.6, 0)), q + d - Vector((0, r, 0))], lambda u: r * (1 - 0.75 * u), mat, 5))
	return out


def tufts(centre, r, n, ln, mat, seed, arc=(0.0, 2 * math.pi), flat=(1, 1, 0.5)):
	"""Fluff round the edge of an ear or a cheek: little locks of fur."""
	rng = random.Random(seed)
	out = []
	c = Vector(centre)
	for k in range(n):
		a = arc[0] + (arc[1] - arc[0]) * (k + rng.uniform(0.2, 0.8)) / n
		d = Vector((math.cos(a) * flat[0], math.sin(a) * flat[1], rng.uniform(-0.3, 0.3) * flat[2]))
		b = c + d * r
		out.append(tube([b - d * r * 0.35, b, b + d * ln * rng.uniform(0.7, 1.2)], lambda u: 0.013 * (1 - 0.92 * u), mat, 5))
	return out


def koala():
	"""Sitting up against a trunk (on its -z side, 0.4 m off), arms round it: a round rump, no neck to
	speak of, brown fur over the shoulders, grey limbs, a pale seat."""
	root = empty("Koala")
	def fur(c, rng):
		k = rng.random()
		if c.y < 0.02 + 0.13 * k and c.z > -0.08:
			return "koala_light" if k > 0.45 else "koala_pale"
		if (c.y - 0.20) / 0.20 > k and c.z > -0.16:
			return "koala_brown"
		return "koala_pale" if k > 0.90 else ("koala_shade" if k < 0.12 else "koala")
	body = flesh([(0.000, -0.02, 0.08, 0.07), (0.035, 0.020, 0.160, 0.145), (0.11, 0.045, 0.192, 0.180), (0.20, 0.050, 0.188, 0.176), (0.29, 0.035, 0.170, 0.158), (0.38, 0.012, 0.150, 0.136), (0.45, 0.004, 0.126, 0.114), (0.51, 0.008, 0.090, 0.084)], "koala", 22,
		marks=lambda c: "koala_brown" if c.y > 0.36 else None)
	pc, limbs = [body], []
	for s in (-1, 1):
		# (the arm reaches up and round, the wrist bent over the bark)
		limbs.append(flesh([(0.40, 0.03, 0.050, 0.065, 0.07 * s), (0.400, -0.02, 0.070, 0.078, 0.130 * s), (0.425, -0.10, 0.056, 0.060, 0.182 * s), (0.480, -0.20, 0.046, 0.048, 0.210 * s), (0.545, -0.300, 0.042, 0.040, 0.205 * s), (0.585, -0.360, 0.036, 0.028, 0.180 * s), (0.600, -0.385, 0.012, 0.012, 0.165 * s)], "koala", 12, 3))
		# (a big round haunch along the flank, the shin folded under it, the foot flat to the bark)
		limbs.append(flesh([(0.10, 0.10, 0.040, 0.060, 0.12 * s), (0.150, 0.06, 0.082, 0.120, 0.152 * s), (0.185, -0.03, 0.084, 0.128, 0.182 * s), (0.150, -0.13, 0.066, 0.092, 0.198 * s), (0.100, -0.21, 0.050, 0.056, 0.198 * s), (0.095, -0.30, 0.044, 0.036, 0.190 * s), (0.120, -0.365, 0.036, 0.024, 0.172 * s), (0.135, -0.385, 0.012, 0.010, 0.160 * s)], "koala", 14, 3))
		for y in (0.603, 0.137):
			pc += claws((0.172 * s, y, -0.348), (-0.030 * s, 0.020, -0.016), 4, 0.0065, "nose", 0.015)
	pc += limbs
	pc += coat([body], 3400, 0.040, 0.0085, fur, lambda c: (c.x * 0.6, -1.0, 0.0), 5, 0.16)
	pc += coat(limbs, 2600, 0.034, 0.0080, fur, lambda c: (0.0, -0.35, -1.0) if c.y > 0.36 else (0.0, -1.0, -0.25), 6, 0.16)
	put("Koala_Body", pc, root)
	h = empty("Head", (0, 0.52, 0.02), root)
	head = flesh([(0.005, -0.115, 0.03, 0.03), (0.010, -0.085, 0.098, 0.084), (0.008, -0.02, 0.138, 0.116), (0.0, 0.04, 0.130, 0.106), (-0.014, 0.085, 0.092, 0.070), (-0.024, 0.115, 0.054, 0.040), (-0.026, 0.128, 0.02, 0.016)], "koala", 22,
		marks=lambda c: "koala_light" if c.y < -0.046 and c.z > 0.02 else "koala_brown")
	nose = flesh([(0.046, 0.085, 0.010, 0.008), (0.030, 0.104, 0.024, 0.015), (-0.002, 0.124, 0.029, 0.018), (-0.028, 0.133, 0.022, 0.013), (-0.038, 0.128, 0.008, 0.006)], "nose", 14)
	pc = [head, nose, *eyes(0.0125, 0.062, 0.026, 0.094)]
	pc.append(tube([(-0.034, -0.050, 0.102), (0.0, -0.057, 0.117), (0.034, -0.050, 0.102)], 0.003, "nose", 4))
	def face(c, rng):
		if c.z > 0.075 and abs(c.x) < 0.085 and c.y > -0.045:
			return None      # (short and smooth round the eyes and the nose)
		k = rng.random()
		if c.y < -0.030 - 0.02 * k:
			return "koala_light"
		return "koala_brown" if k > 0.35 - 3.0 * c.y else ("koala_pale" if k > 0.88 else "koala")
	pc += coat([head], 1700, 0.028, 0.0075, face, lambda c: (c.x * 2.0, c.y * 2.0 - 0.06, -0.16), 7)
	for s in (-1, 1):
		c = (0.140 * s, 0.078, -0.018)
		ear = sphere(0.070, "koala", 16, 10, at=c, s=(1.0, 0.95, 0.48))
		pc += [ear, sphere(0.046, "koala_dark", 12, 7, at=(c[0], c[1] - 0.004, c[2] + 0.022), s=(0.95, 0.9, 0.35))]
		# round, soft ears: fur all the way out past the rim, the long pale fringe inside and below
		out = lambda p, c=c: (p.x - c[0], p.y - c[1], -0.01)
		pc += coat([ear], 700, 0.050, 0.0085, lambda p, rng, c=c: None if (p - Vector(c)).length < 0.040 else ("koala_pale" if rng.random() > 0.7 else "koala"), out, 11 + s, 0.05)
		rim = sphere(0.050, "koala_light", 12, 8, at=(c[0], c[1] - 0.006, c[2] + 0.022), s=(1.0, 1.0, 0.4))
		pc += coat([rim], 420, 0.055, 0.0080, lambda p, rng, c=c: "koala_light" if p.y < c[1] + 0.012 and p.z > c[2] + 0.02 else None, out, 21 + s, 0.05)
	put("Head_Parts", pc, h)


def possum():
	root = empty("Possum")
	body = flesh([(0.17, -0.215, 0.022, 0.024), (0.165, -0.18, 0.074, 0.076), (0.165, -0.08, 0.106, 0.104), (0.168, 0.04, 0.094, 0.090), (0.182, 0.12, 0.068, 0.070), (0.202, 0.17, 0.050, 0.052)], "possum", 20,
		marks=lambda c: "koala_light" if c.y < 0.108 else ("possum_dark" if abs(c.x) < 0.014 and c.y > 0.2 else None))
	pc = [body]
	for s in (-1, 1):
		pc.append(flesh([(0.16, 0.115, 0.030, 0.036, 0.050 * s), (0.105, 0.120, 0.023, 0.026, 0.066 * s), (0.050, 0.110, 0.016, 0.017, 0.068 * s), (0.016, 0.122, 0.014, 0.014, 0.070 * s), (0.010, 0.150, 0.016, 0.009, 0.070 * s)], "possum", 10))
		pc.append(flesh([(0.16, -0.11, 0.040, 0.062, 0.066 * s), (0.095, -0.085, 0.034, 0.046, 0.088 * s), (0.048, -0.125, 0.020, 0.024, 0.088 * s), (0.016, -0.115, 0.016, 0.014, 0.088 * s), (0.010, -0.070, 0.017, 0.009, 0.088 * s)], "possum", 10))
		pc += claws((0.070 * s, 0.010, 0.150), (0.0, 0, 0.026), 4, 0.0045, "possum_pink", 0.009) + claws((0.088 * s, 0.010, -0.070), (0.0, 0, 0.028), 4, 0.0048, "possum_pink", 0.009)
	put("Possum_Body", pc, root)
	h = empty("Head", (0, 0.22, 0.2), root)
	head = flesh([(-0.012, -0.035, 0.044, 0.044), (0.004, 0.0, 0.054, 0.051), (0.002, 0.035, 0.045, 0.041), (-0.010, 0.070, 0.026, 0.024), (-0.016, 0.098, 0.014, 0.014)], "possum", 18, marks=lambda c: "koala_light" if c.y < -0.022 else ("possum_dark" if c.z > 0.052 and c.y > -0.004 and abs(c.x) < 0.018 else None))
	pc = [head, sphere(0.0095, "possum_pink", 8, 6, at=(0, -0.013, 0.103), s=(1.1, 0.8, 0.8)), *eyes(0.0125, 0.0355, 0.014, 0.038)]
	for s in (-1, 1):
		e = skin(lambda u, v: ((u - 0.5) * 0.050 * math.sqrt(max(0.0, 1 - v ** 2.2)), v * 0.078, 0.014 * (1 - (2 * u - 1) ** 2) * (1 - v)), 6, 6, 0.004, "possum")
		e.paint("possum_pink", lambda c: abs(c.x) < 0.014 and 0.01 < c.y < 0.06 and c.z < 0.012)
		pc.append(e.rot("y", math.pi + 0.55 * s).rot("z", -0.42 * s).move(0.036 * s, 0.040, -0.012))
		for k in range(3):
			pc.append(tube([(0.012 * s, -0.016, 0.092), (0.045 * s, -0.012 + 0.012 * (k - 1), 0.098), (0.075 * s, -0.022 + 0.022 * (k - 1), 0.088)], 0.0008, "possum_dark", 3))
	put("Head_Parts", pc, h)
	t = empty("Tail", (0, 0.18, -0.2), root)
	put("Tail_Mesh", [flesh([(0.0, 0.03, 0.026, 0.026), (0.015, -0.05, 0.040, 0.041), (0.035, -0.15, 0.052, 0.052), (0.015, -0.27, 0.050, 0.049), (-0.045, -0.37, 0.034, 0.033), (-0.085, -0.43, 0.006, 0.006)], "possum_dark", 14)]
		+ tufts((0, -0.060, -0.395), 0.018, 10, 0.024, "possum_dark", 5, flat=(1, 1, 2.0)), t)


def water_dragon():
	band = lambda c: "dragon_dark" if math.sin(c.z * 62) > 0.62 else None
	root = empty("WaterDragon")
	body = flesh([(0.062, -0.185, 0.030, 0.028), (0.066, -0.13, 0.044, 0.038), (0.070, -0.03, 0.060, 0.046), (0.076, 0.08, 0.054, 0.046), (0.090, 0.145, 0.038, 0.036), (0.098, 0.18, 0.032, 0.031)], "dragon", 20,
		marks=lambda c: "dragon_red" if c.y < 0.062 and c.z > -0.04 else band(c))
	pc = [body]
	for i in range(15):      # (the crest of spines down its back)
		z = 0.165 - 0.024 * i
		y = 0.100 + 0.026 * math.sin(math.pi * min(1.0, max(0.0, (z + 0.25) / 0.45)))
		pc.append(skin(lambda u, v, z=z, y=y: (0.0, y - 0.004 + v * (0.022 - 0.0007 * i), z + (u - 0.5) * 0.022 * (1 - v) - 0.010 * v), 1, 1, 0.003, "dragon_dark"))
	for s in (-1, 1):
		pc.append(flesh([(0.072, 0.105, 0.016, 0.018, 0.030 * s), (0.064, 0.100, 0.018, 0.017, 0.066 * s), (0.048, 0.085, 0.014, 0.013, 0.104 * s), (0.020, 0.105, 0.010, 0.010, 0.118 * s), (0.008, 0.132, 0.011, 0.006, 0.120 * s)], "dragon", 9, marks=band))
		pc.append(flesh([(0.064, -0.115, 0.020, 0.022, 0.028 * s), (0.066, -0.085, 0.024, 0.023, 0.068 * s), (0.058, -0.050, 0.019, 0.017, 0.112 * s), (0.028, -0.090, 0.011, 0.012, 0.128 * s), (0.008, -0.060, 0.012, 0.006, 0.132 * s)], "dragon", 9, marks=band))
		pc += claws((0.120 * s, 0.007, 0.130), (0.006 * s, 0, 0.032), 5, 0.0032, "dragon_dark", 0.0075) + claws((0.132 * s, 0.007, -0.058), (0.010 * s, 0, 0.045), 5, 0.0034, "dragon_dark", 0.0085)
	put("WaterDragon_Body", pc, root)
	h = empty("Head", (0, 0.1, 0.19), root)
	head = flesh([(-0.002, -0.022, 0.032, 0.030), (0.006, 0.006, 0.040, 0.033), (0.006, 0.036, 0.034, 0.027), (0.0, 0.068, 0.021, 0.017), (-0.003, 0.086, 0.010, 0.009)], "dragon", 16,
		marks=lambda c: "dragon_dark" if c.z < 0.028 and 0.0 < c.y < 0.018 and abs(c.x) > 0.02 else ("koala_light" if c.y < -0.012 else None))
	pc = [head, *eyes(0.0068, 0.0300, 0.016, 0.030, ring="lori_orange", glint=False), tube([(-0.022, -0.006, 0.058), (0, -0.007, 0.088), (0.022, -0.006, 0.058)], 0.0015, "dragon_dark", 4)]
	for i in range(5):
		z = 0.012 - 0.014 * i
		pc.append(skin(lambda u, v, z=z, i=i: (0.0, 0.034 - 0.001 * i + v * (0.018 + 0.003 * i), z + (u - 0.5) * 0.016 * (1 - v) - 0.010 * v), 1, 1, 0.003, "dragon_dark"))
	for s in (-1, 1):
		pc.append(sphere(0.012, "dragon_dark", 8, 5, at=(0.034 * s, 0.004, 0.0), s=(0.4, 0.8, 1.0)))
	put("Head_Parts", pc, h)
	t = empty("Tail", (0, 0.06, -0.16), root)
	put("Tail_Mesh", [flesh([(0.002, 0.0, 0.032, 0.030, 0.0), (-0.012, -0.10, 0.025, 0.026, 0.012), (-0.028, -0.22, 0.018, 0.020, 0.030), (-0.040, -0.35, 0.013, 0.015, -0.012), (-0.048, -0.47, 0.008, 0.009, -0.034), (-0.055, -0.60, 0.002, 0.002, 0.020)], "dragon", 12, 4,
		marks=lambda c: "dragon_dark" if math.sin(c.z * 62) > 0.1 else None)], t)


def main():
	reset()
	bush_turkey()
	ibis()
	lapwing()
	curlew()
	magpie()
	kookaburra()
	lorikeet()
	pelican()
	koala()
	possum()
	water_dragon()
	tot = 0
	for o in bpy.context.scene.objects:
		if o.type == "MESH":
			tot += tri_count([o])
			print("  %-20s %5d" % (o.name, tri_count([o])))
	print("  total %d triangles" % tot)
	if "--shape" not in sys.argv:     # (--shape: a quick look without the paint bake)
		paint.bake(OUT.replace(".glb", "_paint.webp"), mud=0.0, scale=3.5)
	export_glb(OUT, ao=True, uv=True)
	print("wrote", OUT)


if __name__ == "__main__":
	main()
