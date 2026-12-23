"""The crew: real tradies, one set of joints (assets/crew/crew.glb).

Run:  python tools/blender/crew.py [--preview DIR | --shape]

Five bodies off a real human mesh (body_data.py: average, lean, gym, beer
belly, and a woman's), dressed like a Queensland concreting crew in summer:
hi-vis with reflective tape and the sleeves rolled, stubbies or long pants,
steel caps, gloves, a full-brim hard hat. About 1.8 m in their boots.

The joints the game animates (scripts/player.gd and friends):
  LegL, LegR   swing at the hip, with KneeL / KneeR inside (crew_rig.gd bends
               them), the boot on the knee
  ArmL, ArmR   pivot at the shoulder; the hand is HAND down from it
  Head         pivots at the base of the skull, with EyeL and EyeR (scaled to blink)

What a person wears is all in the file, hidden, and factory.gd turns on their
own (roster.gd says who):
  Fit_<body>_*    the five bodies; Pants_<body>_* long pants over the top
  Look_*          hair, beards, mos, speed dealers, earmuffs
  Ink_<body>_*    skin the tattoos are drawn on (tools/looks/ink.py)
  Kit_*           what each job wears (radio, docket, belly box, earmuffs,
                  gumboots, splatter, harness, whistle)
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402  (before bmesh, which it provides)
import bmesh  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

import paint  # noqa: E402
from kit import (Piece, arc_points, box, build, cylinder, empty, export_glb, lathe, panel, reset,  # noqa: E402
	sphere, tri_count, tube)

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "crew", "crew.glb")
DATA = np.load(os.path.join(os.path.dirname(os.path.abspath(__file__)), "data", "bodies.npz"))

# Preview colours only: the game paints these from factory.gd
PALETTE = {
	"vest": "ff7a1a", "tape": "d8dde2", "pants": "2b3444", "belt": "2a2a2a", "steel": "afc0d2", "boot": "a8723a",
	"sole": "2b2b2b", "sock": "55585c", "gumboot": "eef0f2", "glove": "c9a566", "skin": "d9a37a", "hair": "4a3122",
	"brow": "30200f", "eye": "151515", "eye_white": "eeeae2", "lips": "a8604e", "hat": "ffc72c", "hat_dark": "e0a800",
	"hat_rib": "f0b81f", "lens": "1f2a3d", "lens_hi": "e88a2a", "frame": "1d1f22", "muff": "ff4d4d", "kit_muff": "3d4a2f",
	"radio": "1d1f22", "remote": "ffc72c", "red": "ff4d4d", "harness": "22262b", "docket": "fff4c2", "splat": "a9adb3",
	"pocket": "e86d14", "ink": "26343c",
}

# The game's own names for the sides (its "L" is at -x), and body_data.py's
def game_side(side):
	return "L" if side < 0 else "R"


BODIES = ["avg", "lean", "gym", "belly", "fem"]
LIFT = 0.03          # the boots' soles
PARTS = ["torso", "head", "upperL", "foreL", "handL", "thighL", "shinL", "footL", "upperR", "foreR", "handR", "thighR", "shinR", "footR"]
PW = DATA["part_w"].astype(np.float32) / 255.0
for _i in np.nonzero(PW.sum(1) == 0)[0]:     # (a couple the base mesh leaves unweighted: as their nearest neighbour)
	_d = ((DATA["v_avg"] - DATA["v_avg"][_i]) ** 2).sum(1) + (PW.sum(1) == 0) * 9.0
	PW[_i] = PW[int(_d.argmin())]
FACES = [[i for i in f if i >= 0] for f in DATA["faces"].tolist()]
FI = np.array([f if len(f) == 4 else f + [f[0]] for f in FACES])
N = len(PW)
HEAD_K = 1.06        # the head a touch over life size, for the TV
NECK = Vector((0.0, 1.535 + LIFT, 0.013))
HIP = Vector((0.116, 0.947 + LIFT, 0.0))
KNEE = Vector((0.126, 0.52 + LIFT, 0.022))
HAND = 0.60


def part(*names):
	return PW[:, [PARTS.index(n) for n in names]].sum(1)


class Body:
	"""One build: its skin, and clothes made by pushing the skin out."""

	def __init__(self, name):
		self.name = name
		self.v = DATA["v_" + name].astype(np.float64).copy()
		self.v[:, 1] += LIFT
		j = DATA["j_" + name] + np.array([0, LIFT, 0])
		self.shoulder, self.elbow, self.wrist, self.hip, self.knee, self.ankle = [Vector(p) for p in j[:6].tolist()]
		if name == "belly":
			# The gut: out over the belt, and a bit round the sides
			y, z = self.v[:, 1] - LIFT, self.v[:, 2]
			g = np.exp(-((y - 1.065) / 0.105) ** 2) * part("torso")
			self.v[:, 2] += 0.085 * g * ramp(z, 0.0, 0.10)
			self.v[:, 0] *= 1 + 0.16 * g
		self.n = self.normals(self.v)

	def normals(self, v):
		a, b, c = v[FI[:, 0]], v[FI[:, 1]], v[FI[:, 2]]
		fn = np.cross(b - a, c - a)
		n = np.zeros_like(v)
		for k in range(4):
			np.add.at(n, FI[:, k], fn)
		return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)

	def cloth(self, off, relax=10):
		"""The body pushed out by `off` (m, per vertex) and relaxed, so cloth hangs over the hollows."""
		v = self.v + self.normals(smooth(self.v, 6)) * np.asarray(off).reshape(-1, 1)
		return smooth(v, relax)


def _adjacency():
	from scipy.sparse import coo_matrix
	e = np.concatenate([np.stack([FI[:, k], FI[:, (k + 1) % 4]], 1) for k in range(4)])
	e = e[e[:, 0] != e[:, 1]]
	e = np.unique(np.concatenate([e, e[:, ::-1]]), axis=0)
	m = coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(N, N)).tocsr()
	d = np.asarray(m.sum(1)).ravel()
	d[d == 0] = 1
	from scipy.sparse import diags
	return diags(1.0 / d) @ m


ADJ = _adjacency()


def smooth(v, n):
	for _ in range(n):
		v = v * 0.5 + (ADJ @ v) * 0.5
	return v


def cut_out(v, keep, tris, mat, at=(0, 0, 0)):
	"""The faces whose corners all pass `keep` (per vertex), thinned to about
	`tris` triangles, as a piece relative to `at`."""
	fs = [FACES[i] for i in np.nonzero(keep[FI].all(1))[0]]
	ids = sorted({i for f in fs for i in f})
	mp = {i: k for k, i in enumerate(ids)}
	me = bpy.data.meshes.new("t")
	o = np.array(at)
	me.from_pydata([tuple(v[i] - o) for i in ids], [], [[mp[i] for i in f] for f in fs])
	ob = bpy.data.objects.new("t", me)
	bpy.context.scene.collection.objects.link(ob)
	have = sum(len(f) - 2 for f in fs)
	if tris and have > tris:
		m = ob.modifiers.new("d", "DECIMATE")
		m.ratio = tris / have
		m.use_collapse_triangulate = True
	bpy.context.view_layer.update()
	ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
	p = Piece(mat)
	p.wound = True
	p.bm.from_mesh(ev.to_mesh())
	ev.to_mesh_clear()
	bpy.data.objects.remove(ob)
	bpy.data.meshes.remove(me)
	return p


def clip(p, axis, at, above=True):
	"""Trims the piece on a plane, for a clean hem: keeps what's above (or below) `at`."""
	n = Vector([1.0 if i == axis else 0.0 for i in range(3)])
	bmesh.ops.bisect_plane(p.bm, geom=p.bm.verts[:] + p.bm.edges[:] + p.bm.faces[:], plane_co=n * at, plane_no=n, dist=0.0002,
		clear_inner=above, clear_outer=not above)
	p.bm.faces.ensure_lookup_table()
	return p


def ring(v, mask, y, r, mat, o, out=0.0):
	"""A rolled edge round a limb at height y, on the shape it has there."""
	q = v[mask & (np.abs(v[:, 1] - y) < 0.022)]
	c = q.mean(0)
	a = np.arctan2(q[:, 2] - c[2], q[:, 0] - c[0])
	d = np.hypot(q[:, 0] - c[0], q[:, 2] - c[2])
	pts = []
	for k in range(14):
		t = 2 * math.pi * k / 14
		w = np.exp(-(np.angle(np.exp(1j * (a - t))) / 0.3) ** 2) + 1e-9
		rad = float((d * w).sum() / w.sum()) + out
		pts.append((c[0] + math.cos(t) * rad - o[0], y - o[1], c[2] + math.sin(t) * rad - o[2]))
	return tube(pts, r, mat, 6, closed=True)


def bands(p, axis, *at):
	"""Cuts the piece across at these spots on an axis, so a stripe has a clean edge."""
	n = Vector([1.0 if i == axis else 0.0 for i in range(3)])
	for a in at:
		bmesh.ops.bisect_plane(p.bm, geom=p.bm.verts[:] + p.bm.edges[:] + p.bm.faces[:], plane_co=n * a, plane_no=n, dist=0.0004)
	p.bm.faces.ensure_lookup_table()
	return p


def put(name, pieces, parent=None, at=(0, 0, 0), hidden=False):
	return build(name, pieces, PALETTE, parent, at=at, hidden=hidden)


# ---------------------------------------------------------------- the bodies

SLEEVE_Y = 1.245 + LIFT       # rolled to just over the elbow
HEM = 0.90 + LIFT
SHORTS_Y = 0.60 + LIFT
HOOPS = ((1.03, 1.085), (1.205, 1.26))


def ramp(x, a, b):
	return np.clip((x - a) / (b - a), 0.0, 1.0)


def torso(b, root):
	v, y, x = b.v, b.v[:, 1], np.abs(b.v[:, 0])
	t = smooth(part("torso"), 4)
	loose = 0.018 + (0.044 if b.name == "gym" else 0.032) * ramp(y, 1.12, 0.95) - 0.022 * ramp(t, 0.55, 0.2) * ramp(y, 1.2, 1.3)
	shirt_v = b.cloth(loose, 14 if b.name != "gym" else 8)
	b.shirt_v = shirt_v
	sy, sx = shirt_v[:, 1], np.abs(shirt_v[:, 0])
	keep = (t > 0.2) & (sy > HEM - 0.05) & (sy < 1.62 + LIFT) & ((part("thighL", "thighR") < 0.9) | (sy > HEM))
	shirt = cut_out(shirt_v, keep, 900, "vest")
	clip(shirt, 1, HEM)
	clip(shirt, 1, (1.565 if b.name == "gym" else 1.55) + LIFT, False)
	bands(shirt, 1, *[a for h in HOOPS for a in h])
	bands(shirt, 0, -0.135, -0.085, -0.016, 0.016, 0.085, 0.135)
	shirt.paint("tape", lambda c: any(l < c.y < h for l, h in HOOPS))
	shirt.paint("tape", lambda c: c.y > HOOPS[1][1] and 0.085 < abs(c.x) < 0.135)
	shirt.paint("pocket", lambda c: abs(c.x) < 0.016 and c.z > 0 and not any(l < c.y < h for l, h in HOOPS))
	b.tree = BVHTree.FromBMesh(shirt.bm)
	pieces = [shirt]
	# The collar, turned down and open at the neck
	for s in (-1, 1):
		pts = [(math.sin(a) * 0.078, 1.56 + LIFT - 0.045 * (1 + math.cos(a)) * 0.5, 0.012 + math.cos(a) * 0.082)
			for a in [s * (0.35 + (math.pi - 0.35) * k / 7) for k in range(8)]]
		pieces.append(tube(pts, lambda u: 0.019 - 0.004 * u, "vest", 6))
	# A pocket each side of the chest
	for s in (-1, 1):
		pieces.append(flat([onx(b, (0.052 + 0.09 * k / 4) * s, 1.345 + LIFT, 0.003) for k in range(5)], 0.012, 0.005, "pocket"))
	# The shoulders carry on inside the sleeves, so an arm up doesn't open a hole
	r = {"gym": 0.064, "fem": 0.056, "lean": 0.058}.get(b.name, 0.064)
	for s in (-1, 1):
		pieces.append(sphere(r, "vest", 12, 8, at=(b.shoulder.x * s - 0.012 * s, b.shoulder.y - 0.012, b.shoulder.z)))
	# The seat of the pants, and a belt that shows under the shirt's tail
	pv = b.cloth(np.full(N, 0.010), 6)
	hips = cut_out(pv, (part("torso", "thighL", "thighR") > 0.4) & (pv[:, 1] < 1.0 + LIFT) & (pv[:, 1] > 0.76 + LIFT), 300, "pants")
	pieces.append(clip(clip(hips, 1, 0.80 + LIFT), 1, HEM + 0.012, False))
	for s in (-1, 1):
		pieces.append(sphere(0.080 if b.name != "gym" else 0.094, "pants", 12, 8, at=(b.hip.x * s * 0.92, b.hip.y - 0.03, b.hip.z)))
	put("Fit_%s_Torso" % b.name, pieces, root)


def on(b, a, y, out=0.012):
	"""A point on this body's shirt at angle a (0 = front) and height y."""
	d = Vector((math.sin(a), 0, math.cos(a)))
	hit = b.tree.ray_cast(Vector((0, y, 0.01)) + d * 0.6, -d)
	p = hit[0] if hit[0] is not None else Vector((0, y, 0.01)) + d * 0.14
	return tuple(p + d * out)


def onx(b, x, y, out=0.012, front=1):
	"""A point on the front (or back) of the shirt at x across and height y."""
	hit = b.tree.ray_cast(Vector((x, y, 0.6 * front)), Vector((0, 0, -front)))
	z = hit[0].z if hit[0] is not None else 0.13 * front
	return (x, y, z + out * front)


def arm(b, pivot, side):
	s = "L" if side > 0 else "R"
	o = Vector((b.shoulder.x * side, b.shoulder.y, b.shoulder.z))
	v, y = b.v, b.v[:, 1]
	up, fore, hand = part("upper" + s), part("fore" + s), part("hand" + s)
	ups = smooth(up, 4)
	sv = b.cloth(0.015 + 0.012 * ramp(y, 1.36, 1.22) - 0.024 * ramp(ups, 0.5, 0.15), 8)
	sleeve = cut_out(sv, (ups > 0.12) & (sv[:, 1] > SLEEVE_Y - 0.05) & (part("torso") < 0.9), 260, "vest", o)
	clip(sleeve, 1, SLEEVE_Y - o.y)
	bands(sleeve, 1, SLEEVE_Y + 0.045 - o.y, SLEEVE_Y + 0.09 - o.y)
	sleeve.paint("tape", lambda c: SLEEVE_Y + 0.045 < c.y + o.y < SLEEVE_Y + 0.09)
	roll = [ring(sv, up > 0.5, SLEEVE_Y + 0.004, 0.0085, "vest", o)]
	skin = cut_out(v, (up + fore > 0.5) & (y < SLEEVE_Y + 0.05), 420, "skin", o)
	gv = v + b.n * (0.004 + 0.006 * part("foot" + s)).reshape(-1, 1)
	glove = cut_out(gv, hand > 0.35, 520, "glove", o)
	w = b.wrist
	cuff = lathe([(0.030, -0.028), (0.036, -0.01), (0.038, 0.03), (0.034, 0.034)], 12, "glove", cap_top=False, cap_bottom=False)
	cuff.rot("x", -0.16).move(w.x * side - o.x, w.y - o.y, w.z - o.z)
	put("Fit_%s_Arm%s" % (b.name, game_side(side)), [sleeve, *roll, skin, glove, cuff], pivot)
	return skin, o


def leg(b, hip, knee, side):
	s = "L" if side > 0 else "R"
	h = Vector((HIP.x * side, HIP.y, HIP.z))
	k = Vector((KNEE.x * side, KNEE.y, KNEE.z))
	v, y = b.v, b.v[:, 1]
	th, sh = part("thigh" + s), part("shin" + s)
	pv = b.cloth(0.008 + 0.028 * ramp(y, 0.95, 0.66), 8)
	shorts = cut_out(pv, (th > 0.12) & (pv[:, 1] > SHORTS_Y - 0.05), 260, "pants", h)
	clip(clip(shorts, 1, SHORTS_Y - h.y), 1, HEM + 0.012 - h.y, False)
	thigh = clip(cut_out(v - b.n * 0.0015, (th + sh > 0.5) & (y < SHORTS_Y + 0.10) & (y > 0.44), 170, "skin", h), 1, k.y - 0.03 - h.y)
	ball = sphere(0.046 if b.name != "gym" else 0.056, "skin", 10, 6, at=tuple(k - h - Vector((0, 0, 0.008))))
	put("Fit_%s_Thigh%s" % (b.name, game_side(side)), [shorts, thigh, ball], hip)
	shin = clip(clip(cut_out(v, (sh + th > 0.5) & (y > 0.10 + LIFT) & (y < 0.66), 260, "skin", k), 1, 0.035, False), 1, 0.17 - k.y)
	so = b.cloth(np.full(N, 0.011), 4)
	sock = clip(clip(cut_out(so, (sh > 0.4) & (y < 0.34), 90, "sock", k), 1, 0.255 - k.y, False), 1, 0.17 - k.y)
	put("Fit_%s_Shin%s" % (b.name, game_side(side)), [shin, sock, ring(so, sh > 0.5, 0.254, 0.006, "sock", k)], knee)
	if b.name in ("fem", "avg", "belly"):
		# Long pants, worn in place of the shorts and shins above
		lv = b.cloth(0.008 + 0.022 * ramp(y, 0.95, 0.7) + 0.010 * ramp(y, 0.5, 0.2), 12)
		up = cut_out(lv, (th + sh > 0.12) & (lv[:, 1] > 0.44), 320, "pants", h)
		clip(clip(up, 1, k.y - 0.02 - h.y), 1, HEM + 0.012 - h.y, False)
		up2 = sphere(0.066, "pants", 10, 6, at=tuple(k - h - Vector((0, 0, 0.004))))
		lo = cut_out(lv, (sh + th + part("foot" + s) > 0.5) & (lv[:, 1] < 0.68) & (y > 0.05 + LIFT), 280, "pants", k)
		clip(clip(lo, 1, 0.03, False), 1, 0.125 - k.y)
		pad = panel(0.10, 0.15, 0.02, "belt", 0.016, at=(0, -0.015, 0.072))
		put("Pants_%s_Thigh%s" % (b.name, game_side(side)), [up, up2], hip, hidden=True)
		put("Pants_%s_Shin%s" % (b.name, game_side(side)), [lo, pad], knee, hidden=True)
	return shin, k


def last(rows, mat, grow_=0.0):
	"""A boot, built up in slices like a real last: (height, heel, toe, half width) each."""
	p = Piece(mat)
	n = 22
	rings = []
	for y, zb, zf, w in rows:
		cz, a = (zb + zf) / 2, (zf - zb) / 2 + grow_
		row = []
		for k in range(n):
			t = 2 * math.pi * k / n
			c, q = math.cos(t), math.sin(t)
			z = math.copysign(abs(c) ** 0.82, c) * a
			egg = 1.0 + 0.13 * (z / a) * ramp(a, 0.07, 0.12)
			row.append(p.bm.verts.new((math.copysign(abs(q) ** 0.85, q) * (w + grow_) * egg, y, cz + z)))
		rings.append(row)
	for a, c in zip(rings, rings[1:]):
		for k in range(n):
			p.bm.faces.new((a[k], a[(k + 1) % n], c[(k + 1) % n], c[k]))
	p.bm.faces.new(list(reversed(rings[0])))
	return p


def boots(b, knee, side):
	"""Steel caps, lace-up, with the work sock rolled over the top (that's on the shin); and the gumboots."""
	s = game_side(side)
	k = Vector((KNEE.x * side, KNEE.y, KNEE.z))
	a = b.ankle
	turn = 0.13 * side

	def place(p):
		return p.rot("y", turn).move(a.x * side - k.x, -k.y, a.z - 0.002 - k.z)
	low = [(0.0, -0.082, 0.196, 0.047), (0.005, -0.088, 0.203, 0.053), (0.030, -0.088, 0.203, 0.053), (0.031, -0.081, 0.196, 0.048),
		(0.060, -0.081, 0.195, 0.049), (0.082, -0.079, 0.180, 0.047), (0.096, -0.076, 0.150, 0.044), (0.110, -0.073, 0.112, 0.043)]
	boot = last(low + [(0.130, -0.071, 0.083, 0.044), (0.160, -0.068, 0.062, 0.050), (0.205, -0.066, 0.056, 0.055)], "boot")
	boot.paint("sole", lambda c: c.y < 0.0305)
	cap = tube([(math.sin(t) * 0.056, 0.062 + 0.034 * math.cos(t), 0.118) for t in [-1.75 + 3.5 * i / 8 for i in range(9)]], 0.0022, "sole", 4)
	cuff = tube([(math.sin(t) * 0.056, 0.205, -0.005 + math.cos(t) * 0.061) for t in [2 * math.pi * i / 14 for i in range(14)]], 0.009, "boot", 6, closed=True)
	laces = [tube([(-0.026, 0.106 + 0.024 * i, zz), (0.026, 0.112 + 0.024 * i, zz)], 0.0038, "sock", 4) for i, zz in enumerate((0.118, 0.090, 0.070, 0.061))]
	put("Boot%s" % s, [place(q) for q in (boot, cap, cuff, *laces)], knee)
	gum = last(low + [(0.130, -0.074, 0.088, 0.050), (0.170, -0.072, 0.070, 0.060), (0.26, -0.078, 0.074, 0.070), (0.365, -0.082, 0.080, 0.078)], "gumboot", 0.004)
	gum.paint("sole", lambda c: c.y < 0.0305)
	rim = tube([(math.sin(t) * 0.080, 0.365, -0.001 + math.cos(t) * 0.083) for t in [2 * math.pi * i / 16 for i in range(16)]], 0.006, "gumboot", 6, closed=True)
	put("Kit_Gumboot" + s, [place(q) for q in (gum, rim)], knee, hidden=True)
	top = Vector((a.x * side - k.x, 0.0, a.z - 0.002 - k.z))
	rng = random.Random(7 if side < 0 else 11)
	blobs = []
	for _ in range(13):
		ang, yy, r = rng.uniform(-1.8, 1.8), rng.uniform(0.02, 0.24), rng.uniform(0.007, 0.017)
		rad = 0.068 + 0.055 * yy
		blobs.append(sphere(r, "splat", 6, 4, s=(1, 1.4, 0.4)).move(0, 0, rad).rot("y", ang).move(top.x, 0.13 + yy - k.y, top.z))
	put("Kit_Splatter" + s, blobs, knee, hidden=True)


# ---------------------------------------------------------------- heads

EYE = (0.032, 1.669 + LIFT, 0.1295)


def head_of(b, h):
	"""The face and neck. Each build has its own; hair and hats sit on the lot."""
	v = b.v
	y, z, x = v[:, 1] - LIFT, v[:, 2], np.abs(v[:, 0])
	skin = cut_out(v, (part("head", "torso") > 0.6) & (y > 1.485) & (x < 0.105) & (part("upperL", "upperR") < 0.05), 1500, "skin", NECK)
	lips = cut_out(v + b.n * 0.0015, (x < 0.027) & (y > 1.590) & (y < 1.611) & (z > 0.135), 0, "lips", NECK)
	brows = cut_out(v + b.n * 0.0045, (x > 0.010) & (x < 0.054) & (y > 1.686 - 0.004 * ramp(x, 0.03, 0.055)) & (y < 1.7005 - 0.006 * ramp(x, 0.03, 0.055)) & (z > 0.09), 0, "brow", NECK)
	lids = [sphere(0.0128, "skin", 12, 8, at=tuple(Vector((EYE[0] * s, EYE[1], EYE[2] - 0.001)) - NECK)) for s in (-1, 1)]
	pcs = [skin, lips, brows, *lids]
	for p in pcs:
		grow(p)
	put("Fit_%s_Head" % b.name, pcs, h)


def grow(p):
	"""The head's little bit over life size, about the skull's middle."""
	c = Vector((0.0, 0.0, 0.0))
	p.warp(lambda q: c + (q - c) * HEAD_K)
	return p


def hv(x, y, z):
	"""A spot on the head, in the measured head's own metres (y from the bare soles), as the Head node has it."""
	return tuple((Vector((x, y + LIFT, z)) - NECK) * HEAD_K)


def eyes(h):
	for s, nm in ((-1, "EyeL"), (1, "EyeR")):
		ball = sphere(0.0156, "eye_white", 12, 8)
		iris = sphere(0.0078, "eye", 10, 6, at=(-0.0008 * s, 0.0005, 0.0102), s=(1, 1.05, 0.72))
		put(nm, [grow(ball), grow(iris)], h, at=hv(EYE[0] * s, EYE[1] - LIFT, EYE[2]))


def hat(h):
	"""A full-brim hard hat: tall dome with ribs, brim all round, sat level."""
	dome = lathe([(0.47, 0.02), (0.475, 0.08), (0.465, 0.16), (0.44, 0.25), (0.39, 0.34), (0.31, 0.42), (0.2, 0.475), (0.08, 0.5),
		(0.0, 0.505)], 24, "hat", depth=1.14, cap_bottom=False)
	ribs = []
	for x in (-0.12, 0.0, 0.12):
		pts = []
		for k in range(11):
			a = -1.2 + 2.4 * k / 10
			r = 0.528 - abs(x) * 0.34
			pts.append((x, 0.03 + math.cos(a) * r * 0.93, math.sin(a) * r * 1.12))
		ribs.append(tube(pts, 0.026 if x == 0 else 0.02, "hat_rib", 6))
	brim = lathe([(0.45, 0.05), (0.5, 0.045), (0.58, 0.0), (0.625, -0.03), (0.615, -0.045), (0.5, 0.012), (0.44, 0.012)], 28, "hat_dark",
		cap_top=False, cap_bottom=False)
	brim.warp(lambda v: (v.x, v.y - max(0.0, v.z) * 0.05, v.z * 1.12 + 0.012))
	under = lathe([(0.0, 0.026), (0.462, 0.026), (0.462, 0.04), (0.0, 0.04)], 20, "hat_dark", depth=1.12, cap_top=False, cap_bottom=False)
	for pc in (dome, *ribs, brim, under):
		pc.scale(0.246, 0.272, 0.25).rot("x", -0.05)
	put("Hat", [dome, *ribs, brim, under], h, at=hv(0, 1.708, 0.052))


def hairline(z):
	"""How low the hair comes at depth z on the side of the head."""
	return np.interp(z, [-0.03, 0.005, 0.035, 0.075, 0.10, 0.14], [1.588, 1.612, 1.69, 1.70, 1.725, 1.745])


def looks(b, h):
	v = b.v
	y, z, x = v[:, 1] - LIFT, v[:, 2], np.abs(v[:, 0])
	hd = part("head") > 0.5
	ear = (x > 0.0785) & (z > 0.0) & (z < 0.062) & (y > 1.625) & (y < 1.70)
	scalp = hd & (y > hairline(z)) & ~ear

	def shell(keep, off, tris, mat="hair", relax=2):
		w = v + b.normals(smooth(v, 4)) * np.asarray(off).reshape(-1, 1)
		w = v + (smooth(w - v, relax))
		return grow(cut_out(w, keep, tris, mat, NECK))
	buzz = lambda: shell(scalp, np.full(N, 0.0022), 420)
	short = lambda: shell(scalp, 0.004 + 0.007 * ramp(y, 1.62, 1.72), 420)
	put("Look_buzz", [buzz()], h, hidden=True)
	put("Look_short", [short()], h, hidden=True)

	def drape(y0, y1, w0, w1, z0, z1, wave, seed, cols=15, rows=8, spread=1.25):
		"""Hair hanging down the back from under the hat: a thick curtain with a ragged end."""
		rng = random.Random(seed)
		end = [rng.uniform(-1, 1) for _ in range(cols)]
		p = Piece("hair")
		grids = []
		for inner in (0, 1):
			g = []
			for i in range(rows + 1):
				u = i / rows
				row = []
				for j in range(cols):
					t = -1 + 2 * j / (cols - 1)
					a = t * spread
					drop = (y1 - y0) * u * (1.0 - 0.22 * abs(t) ** 2) + (0.016 * end[j] * u * u)
					rx = w0 + (w1 - w0) * u + 0.004 * math.sin(j * 2.1 + u * wave) * (0.3 + u)
					zz = z0 + (z1 - z0) * u ** 1.4 + 0.004 * math.sin(j * 1.7 + u * wave * 1.3)
					k = 1.0 - inner * (0.16 - 0.10 * u)
					row.append(p.bm.verts.new((math.sin(a) * rx * k, y0 + drop, 0.035 - (0.035 - zz) * math.cos(a) * k)))
				g.append(row)
			grids.append(g)
		o, n_ = grids
		for i in range(rows):
			for j in range(cols - 1):
				p.bm.faces.new((o[i][j], o[i][j + 1], o[i + 1][j + 1], o[i + 1][j]))
				p.bm.faces.new((n_[i][j], n_[i + 1][j], n_[i + 1][j + 1], n_[i][j + 1]))
			for j, fl in ((0, 0), (cols - 1, 1)):
				p.bm.faces.new((o[i][j], o[i + 1][j], n_[i + 1][j], n_[i][j]))
		for j in range(cols - 1):
			p.bm.faces.new((o[rows][j], o[rows][j + 1], n_[rows][j + 1], n_[rows][j]))
		p.warp(lambda q: hv(q.x, q.y, q.z))
		return p
	# The mullet: business in the front, party down past the collar
	put("Look_mullet", [short(), drape(1.70, 1.415, 0.078, 0.098, -0.060, -0.118, 7.0, 3)], h, hidden=True)
	# The permed one: wider, curlier, shorter
	curls = [short(), drape(1.70, 1.455, 0.082, 0.112, -0.066, -0.118, 15.0, 5)]
	rng = random.Random(9)
	for _ in range(34):
		a, yy = rng.uniform(-1.25, 1.25), rng.uniform(1.45, 1.64)
		u = (1.70 - yy) / 0.245
		curls.append(sphere(rng.uniform(0.013, 0.02), "hair", 7, 5).move(math.sin(a) * (0.084 + 0.03 * u), yy, 0.035 - (0.101 + 0.052 * u ** 1.4) * math.cos(a)).warp(lambda q: hv(q.x, q.y, q.z)))
	put("Look_perm", curls, h, hidden=True)
	# The rats tail: clipped all over, one thin plait off the nape
	tail = []
	pts = [(0.0, 1.60, -0.050), (0.0, 1.575, -0.066), (0.002, 1.54, -0.082), (0.005, 1.50, -0.100), (0.008, 1.455, -0.117), (0.010, 1.41, -0.128), (0.011, 1.365, -0.135)]
	for i in range(19):
		u = i / 18 * (len(pts) - 1)
		a, c = Vector(pts[int(min(u, len(pts) - 2))]), Vector(pts[int(min(u, len(pts) - 2)) + 1])
		q = a.lerp(c, u - int(min(u, len(pts) - 2)))
		q.x += 0.004 * (1 if i % 2 else -1)
		tail.append(sphere(0.0125 - 0.006 * i / 18, "hair", 7, 5, s=(1, 1.25, 0.9)).move(*hv(*q)))
	tail.append(cylinder(0.008, 0.014, "red", 8).move(*hv(0.011, 1.352, -0.136)))
	put("Look_ratstail", [buzz(), *tail], h, hidden=True)
	tie = sphere(0.018, "red", 10, 6).move(*hv(0, 1.655, -0.066))
	pony = tube([hv(0, 1.655, -0.062), hv(0, 1.655, -0.095), hv(0, 1.61, -0.125), hv(0.004, 1.54, -0.138), hv(0.008, 1.46, -0.136), hv(0.01, 1.41, -0.13)],
		lambda u: 0.012 + 0.020 * math.sin(math.pi * min(1.0, u * 1.15)) ** 0.7 * (1 - 0.35 * u), "hair", 10)
	put("Look_ponytail", [short(), tie, pony], h, hidden=True)
	put("Look_bun", [short(), sphere(0.038, "hair", 14, 9, s=(1.1, 1.0, 0.85)).move(*hv(0, 1.635, -0.078))], h, hidden=True)

	# Faces. The beard's patch: jaw and cheek up to the sideburn, clear of the lips
	jaw = hd & (z > 0.018) & (y > 1.545) & (y < np.interp(z, [0.02, 0.06, 0.10, 0.14], [1.668, 1.645, 1.618, 1.627])) & ~ear
	mouth = (x < 0.029) & (y > 1.588) & (y < 1.613) & (z > 0.12)
	put("Look_stubble", [shell(jaw & ~mouth, np.full(N, 0.0032), 420, relax=0)], h, hidden=True)
	patch = lambda: sphere(0.026, "hair", 10, 6, at=hv(0, 1.574, face(b, 0, 1.574, 0)[2] - 0.012), s=(1.0, 0.72, 0.85))   # under the lip
	full = shell(jaw & ~mouth, 0.004 + 0.018 * ramp(y, 1.64, 1.575) * ramp(z, 0.02, 0.09), 420)
	put("Look_beard", [full, patch(), mo(b, 0.040, 0.0085, 0.012)], h, hidden=True)
	long_ = shell(jaw & ~mouth, 0.004 + 0.020 * ramp(y, 1.64, 1.575) * ramp(z, 0.02, 0.09), 460)
	c0 = hv(0, 1.583, 0)[1]
	long_.warp(lambda q: (q.x * (1 - 1.2 * max(0.0, c0 - q.y)), q.y - 3.6 * max(0.0, c0 - q.y), q.z - 0.2 * max(0.0, c0 - q.y)))
	put("Look_longbeard", [long_, patch(), mo(b, 0.044, 0.010, 0.014)], h, hidden=True)
	put("Look_moustache", [mo(b, 0.040, 0.0095, 0.012)], h, hidden=True)
	# The horseshoe: over the lip and down both sides to the jaw
	legs = []
	for s in (-1, 1):
		pts = [face(b, 0.030 * s, 1.612, 0.004), face(b, 0.036 * s, 1.600, 0.004), face(b, 0.037 * s, 1.585, 0.004), face(b, 0.034 * s, 1.566, 0.003)]
		legs.append(tube([hv(*q) for q in pts], lambda u: 0.0095 - 0.002 * u, "hair", 8))
	put("Look_horseshoe", [mo(b, 0.036, 0.010, 0.004), *legs], h, hidden=True)
	put("Look_wispy", [mo(b, 0.030, 0.0042, 0.004)], h, hidden=True)
	put("Look_sunnies", speed_dealers(), h, hidden=True)
	put("Look_earmuffs", muffs("muff"), h, hidden=True)
	put("Kit_Earmuffs", muffs("kit_muff"), h, hidden=True)


def face(b, x, y, out):
	"""A spot on the front of the face, pushed out a bit."""
	v = b.v
	d = (v[:, 0] - x) ** 2 + (v[:, 1] - LIFT - y) ** 2 + (v[:, 2] < 0.06) * 1.0
	near = np.argsort(d)[:4]
	return (x, y, float(v[near, 2].max()) + out)


def mo(b, half, r, droop):
	"""A moustache: thick under the nose, tapering out and down past the corners of the mouth."""
	pts = []
	for k in range(13):
		t = -1 + 2 * k / 12
		pts.append(hv(*face(b, half * t, 1.6195 - droop * abs(t) ** 2.2, r * 0.35)))
	p = tube(pts, lambda u: r * (0.35 + 0.65 * math.cos((u * 2 - 1) * 1.35) ** 0.8) * (0.86 if abs(u - 0.5) < 0.04 else 1.0), "hair", 8)
	return p


def speed_dealers():
	"""Speed dealers: one mirrored wrap lens from temple to temple, a frame along the top, arms back over the ears."""
	p = Piece("lens_hi")
	cols, rows = 21, 4
	g = []
	for i in range(cols):
		t = -1 + 2 * i / (cols - 1)
		a = t * 1.28
		half = 0.0205 * (1 - 0.55 * abs(t) ** 2.5) * (0.72 if abs(t) < 0.06 else 1.0)
		cy = 1.670 + 0.004 * abs(t)
		col = []
		for k in range(rows + 1):
			w = -1 + 2 * k / rows
			bulge = 0.004 * (1 - w * w)
			col.append(p.bm.verts.new(hv(math.sin(a) * (0.080 + bulge), cy + half * w, 0.068 + math.cos(a) * (0.096 + bulge))))
		g.append(col)
	for i in range(cols - 1):
		for k in range(rows):
			p.bm.faces.new((g[i][k], g[i + 1][k], g[i + 1][k + 1], g[i][k + 1]))
	p.paint("lens", lambda c: c.y > hv(0, 1.676, 0)[1])
	top = [tuple(c[-1].co + Vector((0, 0.001, 0.001))) for c in g]
	bot = [tuple(c[0].co) for c in g]
	out = [p, tube(top, 0.0038, "frame", 6), tube(bot, 0.002, "frame", 5)]
	for s in (-1, 1):
		out.append(tube([hv(0.0775 * s, 1.678, 0.095), hv(0.086 * s, 1.681, 0.055), hv(0.088 * s, 1.678, 0.02), hv(0.084 * s, 1.664, 0.0)], 0.0036, "frame", 6))
	return out


def muffs(mat):
	out = []
	for s in (-1, 1):
		out.append(cylinder(0.036, 0.034, mat, 16, bevel=0.009).move(0, -0.017, 0).rot("z", math.pi / 2).scale(1, 1.2, 1).move(*hv(0.104 * s, 1.660, 0.028)))
		out.append(cylinder(0.034, 0.016, "frame", 14).move(0, -0.008, 0).rot("z", math.pi / 2).scale(1, 1.2, 1).move(*hv(0.087 * s, 1.660, 0.028)))
		out.append(tube([hv(0.121 * s, 1.67, 0.028), hv(0.131 * s, 1.70, 0.03), hv(0.127 * s, 1.735, 0.04)], 0.0055, "radio", 6))
	return out


# ---------------------------------------------------------------- tattoos

def ink(b, name, skin, parent, y0, y1, top, bottom, side, front=None):
	"""The skin of a limb again, a hair's breadth out, its UVs wrapped round the limb: u round it from the
	outside, v down it from `top` to `bottom`. `front`: only the outside half (a single piece, not a sleeve)."""
	p = Piece("ink")
	src = skin.bm
	src.normal_update()
	src.verts.ensure_lookup_table()
	keep = [f for f in src.faces if all(y0 < v.co.y < y1 for v in f.verts)]
	mp = {}
	for f in keep:
		for v in f.verts:
			if v not in mp:
				mp[v] = p.bm.verts.new(v.co + v.normal * 0.0016)
		p.bm.faces.new([mp[v] for v in f.verts])
	o = put(name, [p], parent, hidden=True)
	me = o.data
	uv = me.uv_layers.new(name="ink")
	co = [Vector((v.co.x, v.co.z, -v.co.y)) for v in me.vertices]

	def mid(y):
		r = [c for c in co if abs(c.y - y) < 0.03]
		return (sum(c.x for c in r) / len(r), sum(c.z for c in r) / len(r)) if r else (0.0, 0.0)
	for poly in me.polygons:
		us = []
		for li in poly.loop_indices:
			c = co[me.loops[li].vertex_index]
			mx, mz = mid(c.y)
			us.append((math.atan2(c.z - mz, (c.x - mx) * side) / (2 * math.pi) + 0.5, (top - c.y) / (top - bottom)))
		big = max(u for u, _ in us)
		for li, (u, vv) in zip(poly.loop_indices, us):
			if big - u > 0.5:
				u += 1.0
			uv.data[li].uv = (u, 1.0 - vv)


# ---------------------------------------------------------------- job kit

def kits(bodies, root):
	groups = {}
	for nm in ("Kit_Radio", "Kit_Docket", "Kit_BellyBox", "Kit_Harness", "Kit_Whistle"):
		groups[nm] = empty(nm, (0, 0, 0), root)
		groups[nm]["hidden"] = 1
	for b in bodies:
		def fit(nm, pieces):
			put("Fit_%s_%s" % (b.name, nm), pieces, groups[nm])
		# Two-way radio on the right hip, aerial up
		c = on(b, -1.15, 1.0 + LIFT, 0.018)
		fit("Kit_Radio", [pc.rot("y", -1.15).move(*c) for pc in (panel(0.058, 0.115, 0.034, "radio", 0.006), cylinder(0.005, 0.10, "radio", 6, at=(0.017, 0.055, 0)),
			cylinder(0.008, 0.016, "red", 8, at=(-0.014, 0.055, 0)))])
		c = on(b, 0.52, 1.355 + LIFT, 0.007)
		fit("Kit_Docket", [panel(0.06, 0.08, 0.004, "docket").rot("y", 0.4).move(*c)])

		def strap(s, back_a, y0):
			"""A padded strap from the front of the belt up over the shoulder to the back plate."""
			pts = [onx(b, 0.112 * s, y0 + (1.42 - y0) * k / 6 + LIFT, 0.012) for k in range(7)]
			pts += [over(b, 0.105 * s, z) for z in (0.055, 0.03, 0.005, -0.02, -0.045)]
			pts += [onx(b, (0.098 - 0.065 * k / 4) * s, 1.43 - 0.09 * k / 4 + LIFT, 0.012, -1) for k in range(5)]
			q = np.array(pts)
			for _ in range(2):
				q[1:-1] = q[1:-1] * 0.5 + (q[:-2] + q[2:]) * 0.25
			# (and lifted clear of the shirt wherever the smoothing sank it, across its whole width)
			for i, e in enumerate(q):
				for dx in (-0.022, 0.0, 0.022):
					if i < 7:
						e[2] = max(e[2], onx(b, e[0] + dx, e[1], 0.009)[2])
					elif i >= 12:
						e[2] = min(e[2], onx(b, e[0] + dx, e[1], 0.009, -1)[2])
					else:
						e[1] = max(e[1], over(b, e[0] + dx, e[2])[1])
			pts = [tuple(e) for e in q]
			return flat(pts, 0.024, 0.009, "harness")
		front = on(b, 0, 1.03 + LIFT, 0.0)
		bx = front[2] + 0.085
		box_y = 1.03 + LIFT
		remote = [panel(0.34, 0.10, 0.17, "remote", 0.02, at=(0, box_y, bx)), panel(0.30, 0.014, 0.13, "radio", 0.004, at=(0, box_y + 0.055, bx))]
		for x in (-0.10, -0.035, 0.035, 0.10):
			remote.append(cylinder(0.007, 0.045, "radio", 6, at=(x, box_y + 0.06, bx)))
			remote.append(sphere(0.013, "radio", 8, 6, at=(x, box_y + 0.11, bx)))
		remote.append(cylinder(0.016, 0.02, "red", 10, at=(0, box_y + 0.06, bx + 0.045)))
		for s in (-1, 1):
			remote.append(tube([(0.155 * s, box_y + 0.045, bx - 0.05), (0.16 * s, box_y + 0.09, bx), (0.155 * s, box_y + 0.045, bx + 0.05)], 0.009, "steel", 6))
			remote.append(strap(s, 0.3, 1.06))
		fit("Kit_BellyBox", remote)
		# The riggers' and doggers' full-body harness: a strap over each shoulder to the back plate, chest strap, belt, leg loops
		h = [strap(s, 0.3, 0.99) for s in (-1, 1)]
		h.append(flat([onx(b, 0.112 * (k / 3 - 1), 1.275 + LIFT, 0.020) for k in range(7)], 0.018, 0.007, "harness"))
		h.append(flat([on(b, 2 * math.pi * k / 20, 0.985 + LIFT, 0.012) for k in range(20)], 0.024, 0.008, "harness", closed=True))
		c = on(b, 0, 1.275 + LIFT, 0.024)
		h.append(panel(0.045, 0.034, 0.014, "steel", 0.004, at=c))
		c = on(b, math.pi, 1.33 + LIFT, 0.018)
		h.append(panel(0.085, 0.095, 0.016, "harness", 0.012, at=c))
		h.append(tube([(math.sin(a) * 0.026, c[1] + 0.012 + math.cos(a) * 0.03, c[2] - 0.018) for a in [2 * math.pi * k / 10 for k in range(10)]], 0.0055, "steel", 6, closed=True))
		h.append(tube([(0, c[1] - 0.015, c[2] - 0.02), (0.03, c[1] - 0.14, c[2] - 0.045), (0.09, c[1] - 0.30, c[2] - 0.03), (0.135, c[1] - 0.355, c[2] + 0.02)], 0.013, "remote", 6))
		h.append(panel(0.03, 0.075, 0.022, "steel", 0.006, at=(0.137, c[1] - 0.385, c[2] + 0.03)))
		fit("Kit_Harness", h)
		cord = [on(b, 0.5 * s, 1.47 + LIFT - 0.0, 0.012) for s in (-1,)] + [on(b, 0, 1.30 + LIFT, 0.012)] + [on(b, 0.5, 1.47 + LIFT, 0.012)]
		c = on(b, 0, 1.285 + LIFT, 0.02)
		fit("Kit_Whistle", [tube(cord, 0.004, "red", 5), panel(0.02, 0.018, 0.045, "red", 0.004, at=c)])


def over(b, x, z):
	hit = b.tree.ray_cast(Vector((x, 2.0, z)), Vector((0, -1, 0)))
	y = hit[0].y if hit[0] is not None else 1.47 + LIFT
	return (x, y + 0.012, z)


def flat(pts, half, thick, mat, closed=False):
	"""Webbing: a flat strap along a line of points lying on the body, its width across the line."""
	p = Piece(mat)
	pts = [Vector(q) for q in pts]
	n = len(pts)
	mid = Vector((0, 0, 0.0))
	rows = []
	for i, c in enumerate(pts):
		d = (pts[(i + 1) % n] - pts[i - 1]) if closed else (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)])
		d.normalize()
		out = Vector((c.x * 0.5, max(0.0, c.y - (1.36 + LIFT)) * 2.2, c.z)) - mid
		out = (out - d * out.dot(d)).normalized()
		side = d.cross(out).normalized()
		rows.append([p.bm.verts.new(c + side * half * a + out * thick * o) for a, o in ((-1, -0.6), (1, -0.6), (1, 0.6), (-1, 0.6))])
	for i in range(n if closed else n - 1):
		a, c = rows[i], rows[(i + 1) % n]
		for k in range(4):
			p.bm.faces.new((a[k], a[(k + 1) % 4], c[(k + 1) % 4], c[k]))
	if not closed:
		p.bm.faces.new(list(reversed(rows[0])))
		p.bm.faces.new(rows[-1])
	return p


# Whose tattoos need skin on which body (roster.gd "ink")
INKS = {"gym": ["sleeveL", "sleeveR", "calfL", "calfR"], "belly": ["forearmL", "forearmR"], "lean": ["calfL"],
	"avg": ["forearmL", "calfR"], "fem": ["sleeveL"]}


def look(folder):
	"""Pictures of the crew dressed up, to check them by eye."""
	who = {"macca": ("belly", ["horseshoe", "short"]), "tash": ("fem", ["ponytail"]), "gus": ("gym", ["buzz", "beard"]), "priya": ("fem", ["bun"]),
		"robbo": ("lean", ["mullet", "wispy", "earmuffs"]), "jules": ("avg", ["ratstail", "stubble", "sunnies"]), "nev": ("belly", ["short", "longbeard"]),
		"kiri": ("gym", ["perm", "sunnies"])}
	sc = bpy.context.scene
	sc.render.engine = "CYCLES"
	sc.cycles.samples = 14
	sc.cycles.use_denoising = True
	sc.view_settings.view_transform = "Standard"
	sc.world = sc.world or bpy.data.worlds.new("World")
	sc.world.use_nodes = True
	sc.world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.68, 0.8, 1)
	sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
	sun.data.energy = 2.6
	sun.rotation_euler = (0.85, 0, 0.5)
	cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
	for o in (sun, cam):
		sc.collection.objects.link(o)
	sc.camera = cam
	src = [o for o in sc.objects if o.type == "MESH"]
	for o in src:
		o.hide_render = True
	for i, (nm, (body, ls)) in enumerate(who.items()):
		for o in src:
			n = o.name
			long_ = nm in ("priya", "nev")
			show = n in ("Hat", "BootL", "BootR", "EyeL", "EyeR") or (n.startswith("Fit_%s_" % body) and ("Kit_" not in n or (nm in ("kiri", "tash") and "Harness" in n) or (nm == "jules" and "BellyBox" in n)))
			show = show and not (long_ and ("_Thigh" in n or "_Shin" in n))
			show = show or any(n == "Look_" + l for l in ls) or (long_ and n.startswith("Pants_%s_" % body))
			if show:
				q = bpy.data.objects.new("s", o.data)
				q.matrix_world = o.matrix_world.copy()
				q.location.x += i * 0.95
				sc.collection.objects.link(q)
	os.makedirs(folder, exist_ok=True)
	for tag, size, eye, at, lens in (("front", (1900, 640), (3.3, -11, 1.5), (3.3, 0, 0.95), 50), ("back", (1900, 640), (3.3, 11, 1.8), (3.3, 0, 0.95), 50),
			("faces1", (1800, 620), (1.4, -4.2, 1.75), (1.4, 0, 1.6), 46), ("faces2", (1800, 620), (5.2, -4.2, 1.75), (5.2, 0, 1.6), 46),
			("backs", (1800, 620), (5.0, 4.0, 1.9), (5.0, 0, 1.55), 46)):
		cam.location = eye
		cam.rotation_euler = (Vector(at) - cam.location).to_track_quat("-Z", "Y").to_euler()
		cam.data.lens = lens
		sc.render.resolution_x, sc.render.resolution_y = size
		sc.render.filepath = os.path.join(folder, "crew_%s.png" % tag)
		bpy.ops.render.render(write_still=True)


def main():
	reset()
	root = None   # (parts at the top, so the game finds LegL, Head ... straight under the model)
	bodies = [Body(n) for n in BODIES]
	avg = bodies[0]
	limbs = {}
	for s, side in (("L", -1), ("R", 1)):
		a = empty("Arm" + s, (avg.shoulder.x * side, avg.shoulder.y, avg.shoulder.z), root)
		l = empty("Leg" + s, (HIP.x * side, HIP.y, HIP.z), root)
		limbs[s] = (side, a, l, empty("Knee" + s, tuple(Vector(((KNEE.x - HIP.x) * side, KNEE.y - HIP.y, KNEE.z - HIP.z))), l))
	h = empty("Head", tuple(NECK), root)
	for b in bodies:
		torso(b, root)
		head_of(b, h)
		for s, (side, a, l, k) in limbs.items():
			skin, so = arm(b, a, side)
			shin, _ = leg(b, l, k, side)
			for nm in INKS.get(b.name, []):
				if not nm.endswith(s):
					continue
				if nm.startswith("calf"):
					ink(b, "Ink_%s_%s" % (b.name, nm), shin, k, -0.36, 0.0, 0.0, -0.36, side)
				else:
					top = -0.16 if nm.startswith("sleeve") else -0.27
					ink(b, "Ink_%s_%s" % (b.name, nm), skin, a, -0.50, top, top, -0.50, side)
	for s, (side, a, l, k) in limbs.items():
		boots(avg, k, side)
	eyes(h)
	hat(h)
	looks(avg, h)
	kits(bodies, root)
	objs = [o for o in bpy.context.scene.objects]
	print("triangles, everything:", tri_count(objs))
	for b in BODIES:
		print("triangles,", b, tri_count([o for o in objs if o.name.startswith("Fit_%s_" % b) and "Kit_" not in o.name] + [bpy.data.objects[n] for n in ("Hat", "BootL", "BootR", "EyeL", "EyeR")]))
	for b in bodies:
		print("  %s: shoulder %s hip %s" % (b.name, [round(c, 3) for c in b.shoulder], [round(c, 3) for c in b.hip]))
	if "--preview" in sys.argv:
		look(sys.argv[sys.argv.index("--preview") + 1])
		return
	if "--shape" not in sys.argv:     # (--shape: a quick look without baking the paint again)
		paint.bake(OUT.replace(".glb", "_paint.webp"), mud=0.7, scale=2.2, objects=[o for o in objs if not o.name.startswith("Ink_")])
	export_glb(OUT, ao=True, uv=True)
	print("wrote", OUT)


if __name__ == "__main__":
	main()
