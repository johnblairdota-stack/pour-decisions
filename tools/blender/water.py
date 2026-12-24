"""The river at Hamilton Reach (assets/water/water.glb): what floats on the
Brisbane River off Northshore. A tinny, a moored yacht and a cruiser on their
swing moorings, a rowing eight out at dawn, the channel piles (green to
starboard, red to port coming upstream), a mooring buoy, a floating pontoon
and its gangway, rocks for the bank's revetment, and the cruise ship that
ties up at Portside Wharf.

Run:  python tools/blender/water.py

Each part is a top-level mesh with its origin at the waterline (y 0) at its
middle, bow towards +x; the game places them (scripts/water.gd).
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402  (before bmesh, which it provides)
import paint  # noqa: E402
from kit import bmesh, Piece, box, build, cylinder, export_glb, lower, lathe, panel, reset, sphere, torus, tri_count, tube  # noqa: E402
from line_gear import skin  # noqa: E402
from mathutils import Vector  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "water", "water.glb")

PALETTE = {
	"hull_white": "f2f2ee", "hull_navy": "1f3550", "alloy": "b8c0c6", "alloy_dark": "8a949b",
	"antifoul": "a8423a", "deck": "d9c9a6", "glass": "3a5068", "mast": "d8dcdf", "sail": "e9e4d6",
	"sail_cover": "2c5f8a", "motor": "2b2d30", "seat": "e8e2d0", "shell": "f4f1e8", "oar": "e9e1c8",
	"blade": "c8302c", "rower": "2f6fd1", "skin": "d9a07a", "pile": "6b5a48", "green": "2f8a4a",
	"red": "d0342c", "buoy": "f4f7fa", "pontoon": "c4c2bb", "float": "2b2d30", "rail": "a9b0b5",
	"rock": "8a8478", "rock_dark": "6e695f", "funnel": "1f4f9a", "funnel_top": "2b2b2b",
	"lifeboat": "ff7a1a", "balcony": "dfe3e6", "window": "34495e", "pool": "4fa3c7",
}


def put(name, pieces):
	o = build(name, pieces, PALETTE, None, crease=35)
	o["ao_floor"] = 0.5
	return o


def half_beam(t, beam, full=0.50, stern=0.90, power=1.7):
	"""Half the beam at t (0 the stern, 1 the bow): a little narrower at the transom, fullest amidships, fine at the bow."""
	if t < full:
		return beam / 2 * (stern + (1 - stern) * math.sin(math.pi / 2 * t / full))
	return beam / 2 * max(0.0, 1.0 - ((t - full) / (1 - full)) ** power)


class Boat:
	"""A hull along x, stern at -L/2: `free` the freeboard aft, `sheer` how much higher the bow stands, `draft`
	below the waterline (y 0), `rake` how far the stem leans out over the water, `chine` how hard the bilge is."""

	def __init__(self, L, beam, free, sheer, draft, rake=0.5, chine=0.5, segs=18, stern=0.90, power=1.7, flare=0.12):
		self.L, self.beam, self.free, self.sheer, self.draft, self.rake, self.chine, self.segs, self.stern, self.power, self.flare = L, beam, free, sheer, draft, rake, chine, segs, stern, power, flare

	def top(self, t):
		return self.free + self.sheer * max(0.0, t - 0.2) ** 2 / 0.64

	def x(self, t, v=1.0):
		return -self.L / 2 + (self.L - self.rake * (1 - v)) * t

	def hb(self, t):
		return half_beam(t, self.beam, 0.5, self.stern, self.power)

	def shell(self, mat, under="antifoul", boot=None, inside=None, t0=0.03, floor=None):
		"""`boot`: a stripe at the waterline. `inside`: makes it an open boat, its inner skin in that colour."""
		ys = lambda t: [(-self.draft * (1 - 0.75 * max(0.0, t - 0.6) / 0.4), 0.0), (-self.draft * 0.62 * (1 - 0.75 * max(0.0, t - 0.6) / 0.4), self.chine * 0.80), (-0.04, 0.86 + 0.06 * self.chine), (0.05, 0.89 + 0.04 * self.chine),
			(self.top(t) * 0.55, 0.96), (self.top(t), 1.0)]
		p = Piece(mat)
		p.wound = True
		rows = []
		for k in range(self.segs + 1):
			t = k / self.segs
			t = 1 - (1 - t) ** 1.25
			top = self.top(t)
			side = []
			for y, w in ys(t):
				v = (y + self.draft) / (top + self.draft)
				w = w - self.flare * max(0.0, t - 0.45) * (1 - v) * 1.6
				side.append((self.x(t, v), y, max(0.0, self.hb(t) * max(w, 0.0))))
			rows.append(side)
		bm = p.bm
		ring = lambda side: [bm.verts.new((x, y, z)) for x, y, z in reversed(side)] + [bm.verts.new((x, y, -z)) for x, y, z in side[1:]]
		rs = [ring(q) for q in rows]
		for a, b in zip(rs, rs[1:]):
			for q in range(len(a) - 1):
				bm.faces.new((a[q], a[q + 1], b[q + 1], b[q]))
		bm.faces.new(rs[0][::-1])
		if inside:
			ins = []
			for side in rows:
				x0, yt, zt = side[-1]
				z = max(0.0, zt - t0)
				f = floor if floor is not None else -self.draft * 0.3
				ins.append([(x0 + (t0 if side is rows[0] else 0), yt, z), (x0 + (t0 if side is rows[0] else 0), max(f, 0.0) + (yt - max(f, 0.0)) * 0.4, z * 0.97), (min(x0, self.x(1.0, 0.45)), f, z * 0.80), (min(x0, self.x(1.0, 0.45)), f, 0.0)])
			ir = [[bm.verts.new((x, y, z)) for x, y, z in q] + [bm.verts.new((x, y, -z)) for x, y, z in q[-2::-1]] for q in ins]
			n0 = len(bm.faces)
			for a, b in zip(ir, ir[1:]):
				for q in range(len(a) - 1):
					bm.faces.new((b[q], b[q + 1], a[q + 1], a[q]))
			bm.faces.new(ir[0])
			for a, b, c, d in zip(rs, rs[1:], ir, ir[1:]):
				bm.faces.new((a[0], b[0], d[0], c[0]))
				bm.faces.new((b[-1], a[-1], c[-1], d[-1]))
			bm.faces.new((rs[0][0], ir[0][0], ir[0][-1], rs[0][-1]))
			bm.faces.index_update()
			bm.faces.ensure_lookup_table()
			for f in bm.faces[n0:]:
				p.face_mats[f.index] = inside
		bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
		bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-5)
		bm.faces.ensure_lookup_table()
		bm.faces.index_update()
		p.face_mats = {}
		for f in bm.faces:
			c = f.calc_center_median()
			if inside and f.normal.dot(Vector((0, c.y - 0.6, c.z))) < -1e-6 and f.normal.length > 0 and self._in(c, t0):
				p.face_mats[f.index] = inside
			elif c.y < -0.02:
				p.face_mats[f.index] = under
			elif boot and c.y < 0.06:
				p.face_mats[f.index] = boot
		return p

	def _in(self, c, t0):
		t = min(1.0, max(0.0, (c.x + self.L / 2) / self.L))
		return abs(c.z) < self.hb(t) * 0.99 - t0 * 0.4 and c.y > -self.draft * 0.5

	def deck(self, mat, drop=0.02, inset=0.02, crown=0.04):
		"""A cambered deck just under the gunwale."""
		return skin(lambda u, v: (self.x(u) - (0.03 if u > 0.9 else 0), self.top(u) - drop + crown * (1 - (2 * v - 1) ** 2), (2 * v - 1) * max(0.004, self.hb(u) - inset)), self.segs, 4, 0.012, mat)

	def gunwale(self, r, mat, y=0.0, out=0.0):
		n = self.segs
		pts = [(self.x(k / n), self.top(k / n) + y, self.hb(k / n) + out) for k in range(n + 1)]
		return tube(pts + [(x, yy, -z) for x, yy, z in reversed(pts[:-1])], r, mat, 6)

	def rail(self, t0, t1, h, mat, r=0.014, n=8, inset=0.06, wires=1):
		out = []
		pts = [(self.x(t0 + (t1 - t0) * k / n), self.top(t0 + (t1 - t0) * k / n), max(0.02, self.hb(t0 + (t1 - t0) * k / n) - inset)) for k in range(n + 1)]
		for s in (-1, 1):
			for w in range(1, wires + 1):
				hh = h * w / wires
				out.append(tube([(x, y + hh, z * s) for x, y, z in pts], r if w == wires else r * 0.55, mat, 5))
			for x, y, z in pts[::2]:
				out.append(tube([(x, y - 0.02, z * s), (x, y + h, z * s)], r, mat, 5))
		return out


def coach(x0, x1, y0, h, w0, w1, mat, glass=None, rake_f=0.5, rake_b=0.1, band=(0.30, 0.80), nose=0.35, crown=0.06, post=None):
	"""A cabin seen from above as a long rounded shape, sloped at the front, with a wrap of windows; bow to +x."""
	p = Piece(mat)
	p.wound = True
	bm = p.bm
	rows = [(0.0, 0.0), (band[0], 0.0), (band[1], 0.0), (0.93, 0.0), (1.0, 0.06), (1.0, 0.45), (1.0, 0.98)]
	rings = []
	for v, inn in rows:
		w = (w0 + (w1 - w0) * v) / 2 * (1 - inn)
		a, b = x0 + rake_b * v, x1 - rake_f * v
		mid = (a + b) / 2
		a, b = mid + (a - mid) * (1 - inn), mid + (b - mid) * (1 - inn)
		c, y = min(nose, w * 0.9) * (1 - inn), y0 + h * v + crown * (1 - (1 - inn) ** 2)
		half = [(b, 0.0), (b - c * 0.10, w * 0.5), (b - c * 0.45, w * 0.86), (b - c, w)] + [(b - c - (b - c - a - c * 0.3) * q, w) for q in (0.25, 0.5, 0.75)] + [(a + c * 0.3, w), (a, w - c * 0.3), (a, 0.0)]
		rings.append([bm.verts.new((x, y, z)) for x, z in half] + [bm.verts.new((x, y, -z)) for x, z in half[-2:0:-1]])
	n = len(rings[0])
	for k, (a, b) in enumerate(zip(rings, rings[1:])):
		for q in range(n):
			f = bm.faces.new((a[q], b[q], b[(q + 1) % n], a[(q + 1) % n]))
	bm.faces.new(rings[-1])
	bm.faces.ensure_lookup_table()
	bm.faces.index_update()
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
	if glass:
		for q in range(n):
			p.face_mats[n + q] = glass
	out = [p]
	if post:
		for q in range(n):
			a, b = rings[1][q].co, rings[2][q].co
			out.append(tube([a, b], post, mat, 4))
	return out


def figure(at, mat="rower", face=0.0, reach=0.45, legs="seat"):
	"""Somebody sitting: hips at `at`, facing +x turned by `face`, hands out `reach` in front."""
	x, y, z = at
	pc = [tube([(0, 0.02, 0), (-0.01, 0.16, 0), (0.02, 0.34, 0), (0.05, 0.47, 0), (0.06, 0.53, 0)], lambda u: (0.150, 0.135, 0.160, 0.125, 0.060)[round(u * 4)], mat, 10).scale(0.78, 1, 1.1),
		tube([(0.06, 0.50, 0), (0.075, 0.60, 0)], 0.048, "skin", 8), sphere(0.098, "skin", 12, 9, at=(0.095, 0.69, 0), s=(1.0, 1.18, 0.82)),
		sphere(0.104, "motor", 12, 7, at=(0.086, 0.715, 0), s=(1.0, 1.0, 0.86)), sphere(0.05, "skin", 8, 6, at=(0.150, 0.675, 0), s=(0.9, 1.2, 1.2))]
	for s in (-1, 1):
		pc.append(tube([(0.04, 0.43, 0.165 * s), (0.10, 0.27, 0.215 * s), (reach * 0.65, 0.25, 0.15 * s), (reach, 0.27, 0.07 * s)], lambda u: 0.050 - 0.020 * u, "skin", 7))
		pc.append(sphere(0.068, mat, 8, 6, at=(0.045, 0.42, 0.165 * s)))
		pc.append(tube([(0.02, 0.05, 0.09 * s), (0.30, 0.13 if legs == "row" else 0.08, 0.12 * s), (0.42, 0.15 if legs == "row" else 0.04, 0.12 * s)], lambda u: 0.082 - 0.022 * u, "hull_navy", 8))
		pc.append(tube([(0.42, 0.15 if legs == "row" else 0.04, 0.12 * s), (0.68, 0.02, 0.10 * s) if legs == "row" else (0.45, -0.32, 0.12 * s)], 0.045, "skin", 7))
	return [q.rot("y", face).move(x, y, z) for q in pc]


def outboard(x, y, z=0.0, s=1.0):
	"""A cowled outboard on the transom, tiller forward."""
	return [q.scale(s, s, s).move(x, y, z) for q in (
		lathe([(0.10, 0.0), (0.145, 0.04), (0.150, 0.20), (0.120, 0.30), (0.0, 0.335)], 14, "motor").scale(1.25, 1, 0.85).move(-0.10, 0.10, 0),
		box(0.10, 0.045, 0.20, "red", 0.01, at=(-0.10, 0.17, 0)).scale(1, 1, 1.32), box(0.12, 0.60, 0.075, "motor", 0.02, at=(-0.12, -0.20, 0)), box(0.20, 0.05, 0.16, "motor", 0.02, at=(-0.14, -0.38, 0)),
		lathe([(0.0, -0.17), (0.045, -0.10), (0.05, 0.06), (0.0, 0.12)], 10, "motor").rot("z", math.pi / 2).move(-0.12, -0.52, 0),
		box(0.08, 0.20, 0.18, "alloy_dark", 0.01, at=(-0.02, 0.02, 0)), tube([(0.02, 0.16, 0), (0.25, 0.20, 0), (0.48, 0.22, 0)], 0.022, "motor", 7))]


# ---------------------------------------------------------------- small boats

def tinny():
	"""A 4.3 m pressed-aluminium dinghy, open, with a tiller outboard and
	one bloke fishing."""
	b = Boat(4.3, 1.75, 0.42, 0.22, 0.17, rake=0.45, chine=0.75, segs=14, stern=0.92, power=2.2)
	p = [b.shell("alloy", "alloy_dark", inside="alloy_dark", t0=0.035, floor=0.10), b.gunwale(0.028, "alloy", 0.0, 0.004)]
	for y in (0.16, 0.27):      # (the pressed strakes down its sides)
		for s in (-1, 1):
			p.append(tube([(b.x(t, 0.7), y + 0.5 * (b.top(t) - b.free), s * (b.hb(t) * 0.955 + 0.004)) for t in [0.02 + 0.09 * k for k in range(10)]], 0.011, "alloy", 4))
	for x, w in ((-1.25, 1.45), (-0.15, 1.58), (0.95, 1.18)):
		p.append(panel(0.30, 0.035, w, "alloy", 0.008, at=(x, 0.33, 0)))
		p.append(box(0.24, 0.28, w * 0.86, "alloy_dark", at=(x, 0.18, 0)))
	p += outboard(-2.17, 0.36)
	p += figure((-1.28, 0.36, 0.0), "sail_cover", 0.25, 0.46)
	p.append(cylinder(0.17, 0.012, "sail", 14, at=(-1.19, 1.12, -0.02)))
	p.append(tube([(-0.95, 0.60, -0.12), (0.25, 1.30, -0.42), (1.35, 1.80, -0.70), (1.75, 1.86, -0.80)], lambda u: 0.012 - 0.009 * u, "motor", 5))
	p.append(tube([(1.75, 1.86, -0.80), (2.3, 0.6, -0.95), (2.6, -0.05, -1.0)], 0.0025, "sail", 3))
	p.append(box(0.46, 0.26, 0.30, "sail", 0.03, at=(0.42, 0.18, 0.28)))
	p.append(box(0.48, 0.05, 0.32, "red", 0.015, at=(0.42, 0.33, 0.28)))
	put("Tinny", p)


def yacht():
	"""A 10 m sloop on a swing mooring: sail flaked on the boom under its
	cover, mast 13 m, a spray dodger, guard wires and a self-steering pole."""
	b = Boat(10.0, 3.3, 0.95, 0.42, 0.55, rake=1.5, chine=0.45, segs=22, stern=0.74, power=1.9)
	p = [b.shell("hull_white", boot="hull_navy"), b.deck("deck", 0.03, 0.03, 0.07), b.gunwale(0.032, "mast")]
	for s in (-1, 1):
		p.append(tube([(b.x(t, 0.85), b.top(t) - 0.15, s * (b.hb(t) * 0.985 + 0.004)) for t in [0.02 + 0.0465 * k for k in range(21)]], 0.018, "hull_navy", 4))
	p += coach(-1.7, 2.3, 0.95, 0.46, 2.05, 1.75, "hull_white", None, 0.55, 0.05, nose=0.7, crown=0.07)
	for s in (-1, 1):
		for x, w in ((-1.05, 0.62), (-0.15, 0.62), (0.75, 0.55)):
			p.append(panel(w, 0.17, 0.02, "glass", 0.008).rot("x", 0.30 * s).move(x, 1.21, s * 0.965))
	p.append(box(0.55, 0.05, 0.55, "glass", 0.02, at=(1.25, 1.49, 0)))
	# the cockpit: a well with benches, the wheel, the dodger over the hatch
	p.append(box(2.1, 0.04, 1.05, "alloy_dark", at=(-3.05, 1.00, 0)))
	for s in (-1, 1):
		p.append(box(2.2, 0.26, 0.10, "hull_white", 0.03, at=(-3.05, 1.12, 0.95 * s)))
		p.append(panel(2.0, 0.05, 0.40, "deck", 0.01, at=(-3.05, 1.07, 0.66 * s)))
	p.append(torus(0.40, 0.014, "rail", 22, 6).rot("z", math.pi / 2).move(-3.75, 1.55, 0))
	for k in range(3):
		a = math.pi * k / 3
		p.append(tube([(-3.75, 1.55 + 0.39 * math.cos(a), 0.39 * math.sin(a)), (-3.75, 1.55 - 0.39 * math.cos(a), -0.39 * math.sin(a))], 0.008, "rail", 4))
	p.append(tube([(-3.70, 1.0, 0), (-3.70, 1.55, 0)], 0.055, "hull_white", 8))
	p.append(skin(lambda u, v: (-1.35 - 0.75 * u, 1.40 + 0.62 * math.sin(math.pi * v) ** 0.55 * (0.55 + 0.45 * u), (v - 0.5) * 2.0), 4, 12, 0.02, "sail_cover"))
	# the rig
	p.append(lathe([(0.085, 1.0), (0.082, 9.0), (0.055, 13.8), (0.0, 13.85)], 10, "mast", cap_bottom=False).scale(1.3, 1, 0.9).move(0.85, 0, 0))
	p.append(tube([(0.85, 2.05, 0), (-3.05, 2.12, 0)], 0.055, "mast", 8))
	p.append(tube([(0.78, 2.45, 0), (0.45, 2.36, 0), (-1.2, 2.28, 0), (-2.95, 2.22, 0)], lambda u: 0.20 - 0.09 * u, "sail_cover", 12))
	for y, w in ((5.6, 0.95), (9.6, 0.75)):
		p.append(tube([(0.72, y + 0.03, -w), (0.85, y, 0), (0.72, y + 0.03, w)], 0.022, "mast", 5))
	for s in (-1, 1):
		p.append(tube([(0.78, 1.25, 1.52 * s), (0.72, 5.63, 0.95 * s), (0.72, 9.63, 0.75 * s), (0.85, 13.5, 0)], 0.007, "rail", 3, cap=False))
		p.append(tube([(0.45, 1.25, 1.50 * s), (0.85, 5.5, 0)], 0.007, "rail", 3, cap=False))
	p.append(tube([(0.90, 13.7, 0), (4.85, 1.40, 0)], 0.030, "sail", 5, cap=False))      # (the furled headsail on its stay)
	p.append(tube([(0.85, 13.75, 0), (-4.75, 1.05, 0)], 0.007, "rail", 3, cap=False))
	p += b.rail(0.06, 0.94, 0.58, "rail", 0.011, 10, 0.07, 2)
	p.append(tube([(4.55, 1.95, 0.42), (5.0, 1.98, 0.0), (4.55, 1.95, -0.42)], 0.014, "rail", 5))
	p.append(torus(0.24, 0.055, "lifeboat", 16, 7).rot("z", math.pi / 2).move(-4.82, 1.42, 0.75))
	p.append(tube([(4.9, 1.30, 0.1), (5.3, 0.45, 0.05), (5.6, -0.1, 0.0)], 0.015, "sail", 4))
	put("Yacht", p)


def cruiser():
	"""An 11 m flybridge motor cruiser."""
	b = Boat(11.0, 3.7, 1.05, 0.65, 0.55, rake=1.5, chine=0.85, segs=22, stern=0.94, power=2.3, flare=0.35)
	p = [b.shell("hull_white", boot="hull_navy"), b.deck("deck", 0.05, 0.05, 0.05), b.gunwale(0.045, "rail", -0.02, 0.01)]
	for s in (-1, 1):
		p.append(tube([(b.x(t, 0.6), 0.50 + 0.45 * (b.top(t) - b.free), s * (b.hb(t) * 0.965 + 0.006)) for t in [0.02 + 0.047 * k for k in range(20)]], 0.055, "hull_navy", 5))
	p += coach(-3.2, 2.7, 1.05, 1.45, 3.05, 2.75, "hull_white", "glass", 1.45, 0.05, (0.42, 0.84), 1.1, 0.03, post=0.035)
	p.append(panel(5.3, 0.09, 3.15, "hull_white", 0.035, at=(-1.7, 2.56, 0)))
	p += coach(-2.9, 1.0, 2.60, 0.62, 2.70, 2.55, "hull_white", None, 0.55, 0.0, nose=0.9, crown=0.0)
	p.append(box(2.9, 0.03, 2.15, "deck", at=(-1.35, 3.225, 0)))
	p.append(skin(lambda u, v: (0.62 - 0.30 * u - 0.55 * (2 * v - 1) ** 2, 3.22 + 0.38 * u, (v - 0.5) * 2.4), 3, 10, 0.012, "glass"))
	for z in (-0.55, 0.55):
		p.append(box(0.50, 0.42, 0.55, "sail", 0.07, at=(-0.55, 3.40, z)))
		p.append(box(0.14, 0.55, 0.55, "sail", 0.05, at=(-0.80, 3.72, z)))
	p.append(torus(0.19, 0.015, "motor", 16, 6).rot("z", 1.15).move(0.02, 3.62, 0.55))
	for x in (-2.55, 0.15):
		for z in (-1.22, 1.22):
			p.append(tube([(x, 2.65, z), (x - 0.10, 4.62, z * 0.96)], 0.026, "rail", 6))
	p.append(skin(lambda u, v: (-3.0 + 3.3 * u, 4.62 + 0.09 * math.sin(math.pi * v), (v - 0.5) * 2.65), 3, 8, 0.035, "sail_cover"))
	p.append(tube([(-1.3, 4.70, 0), (-1.3, 5.35, 0)], 0.030, "hull_white", 7))
	p.append(lathe([(0.0, 0.0), (0.27, 0.02), (0.29, 0.10), (0.20, 0.19), (0.0, 0.21)], 16, "hull_white").move(-1.3, 5.0, 0))
	for z in (-0.9, 0.9):
		p.append(tube([(-2.6, 4.66, z), (-3.1, 7.4, z * 1.1)], 0.010, "sail", 4))
	# the cockpit aft: a sole, a lounge across the transom, the swim platform and its ladder
	p.append(box(1.9, 0.05, 2.9, "deck", at=(-4.2, 1.07, 0)))
	p.append(box(0.45, 0.42, 2.4, "sail", 0.08, at=(-5.05, 1.30, 0)))
	p.append(panel(0.75, 0.07, 3.2, "deck", 0.02, at=(-5.85, 0.30, 0)))
	p += b.rail(0.55, 0.97, 0.62, "rail", 0.016, 8, 0.10, 2)
	p.append(tube([(5.05, 2.32, 0.42), (5.46, 2.36, 0.0), (5.05, 2.32, -0.42)], 0.016, "rail", 5))
	for s in (-1, 1):
		for x in (-2.4, 0.6):
			p.append(tube([(x, 0.98, s * 1.90), (x, 0.80, s * 1.93), (x, 0.35, s * 1.94), (x, 0.25, s * 1.92)], lambda u: 0.02 + 0.10 * math.sin(math.pi * min(1.0, max(0.0, u * 1.25 - 0.18))), "hull_navy", 8))
	put("Cruiser", p)


def rowing_eight():
	"""A rowing eight: an 18 m shell, eight rowers in club singlets facing aft
	and the cox in the stern, oars out both sides (they don't pull: it glides)."""
	p = []
	L = 18.0
	hull = tube([(-L / 2 + L * k / 24, 0.06 + 0.05 * abs(2 * k / 24 - 1) ** 3, 0) for k in range(25)], lambda u: max(0.012, 0.29 * (1 - abs(2 * u - 1) ** 2.6)), "shell", 14)
	p.append(hull.scale(1, 0.62, 1))
	p.append(tube([(-6.9, 0.215, 0.0), (5.9, 0.215, 0.0)], 0.20, "motor", 8).scale(1, 0.14, 1).move(0, 0.190, 0))
	for s in (-1, 1):
		p.append(tube([(-7.6, 0.21, 0.02 * s), (-6.8, 0.27, 0.225 * s), (0, 0.27, 0.285 * s), (5.6, 0.27, 0.235 * s), (6.6, 0.21, 0.02 * s)], 0.014, "shell", 5))
	for i in range(8):
		x = -5.2 + i * 1.40
		p += figure((x, 0.24, 0.0), "rower", math.pi, 0.60, "row")
		side = 1 if i % 2 == 0 else -1
		p.append(tube([(x - 0.60, 0.50, -0.12 * side), (x - 0.42, 0.46, side * 0.80), (x + 0.10, 0.09, side * 3.55)], lambda u: 0.026 - 0.006 * u, "oar", 6))
		p.append(skin(lambda u, v, x=x, side=side: (x + 0.13 + 0.02 * math.sin(math.pi * u) - 0.12 + 0.24 * v, 0.055 + 0.02 * (2 * v - 1) ** 2, side * (3.50 + 0.52 * u)), 3, 3, 0.012, "blade"))
		for dx in (-0.62, -0.22, 0.10):      # (the rigger's three stays)
			p.append(tube([(x + dx, 0.26, side * 0.25), (x - 0.42, 0.42, side * 0.80)], 0.011, "rail", 4))
	p += figure((-7.0, 0.16, 0.0), "hull_navy", 0.0, 0.32, "row")
	put("RowingEight", p)


# ---------------------------------------------------------------- moorings, markers, pontoon

def channel_pile(name, mat, top):
	"""A timber channel pile 6 m out of the water with its top mark: a green
	cone (starboard) or a red can (port), a light on its bracket, a ladder and the tide's weed line."""
	p = [lathe([(0.27, -1.0), (0.262, 1.1), (0.25, 3.0), (0.235, 5.45), (0.20, 5.52), (0.0, 5.54)], 12, "pile")]
	p[0].paint("float", lambda c: c.y < 0.65)
	p.append(lathe([(0.262, 3.2), (0.258, 4.6)], 14, mat, cap_top=False, cap_bottom=False))
	for y in (3.2, 4.6, 0.95):
		p.append(torus(0.262, 0.018, "rail", 14, 5).move(0, y, 0))
	p.append(tube([(0, 5.5, 0), (0, 5.75, 0)], 0.05, "rail", 7))
	if top == "cone":
		p.append(lathe([(0.0, 5.70), (0.46, 5.72), (0.44, 5.78), (0.03, 6.46), (0.0, 6.47)], 16, mat))
	else:
		p.append(lathe([(0.0, 5.70), (0.32, 5.72), (0.33, 5.76), (0.33, 6.36), (0.32, 6.40), (0.0, 6.42)], 16, mat))
	p.append(lathe([(0.07, 6.40), (0.07, 6.52), (0.055, 6.54), (0.055, 6.64), (0.0, 6.68)], 10, "buoy", cap_bottom=False))
	p.append(panel(0.40, 0.32, 0.015, "window", 0.004).rot("x", 0.6).move(0, 5.25, -0.36))
	for s in (-1, 1):
		p.append(tube([(0.33, 0.1, 0.16 * s), (0.31, 5.3, 0.16 * s)], 0.018, "rail", 5))
	for k in range(16):
		p.append(tube([(0.33 - 0.0012 * k, 0.35 + 0.31 * k, -0.16), (0.33 - 0.0012 * k, 0.35 + 0.31 * k, 0.16)], 0.011, "rail", 4))
	p.append(panel(0.02, 0.36, 0.30, "buoy", 0.004, at=(-0.275, 3.9, 0)))
	put(name, p)


def mooring_buoy():
	put("MooringBuoy", [lathe([(0.0, -0.22), (0.12, -0.21), (0.24, -0.15), (0.32, -0.05), (0.352, 0.05)], 32, "buoy", cap_top=False),
		lathe([(0.352, 0.05), (0.358, 0.055), (0.358, 0.145), (0.352, 0.15)], 32, "sail_cover", cap_top=False, cap_bottom=False),
		lathe([(0.352, 0.15), (0.32, 0.25), (0.24, 0.34), (0.13, 0.395), (0.05, 0.41), (0.0, 0.41)], 32, "buoy", cap_bottom=False),
		lathe([(0.055, 0.40), (0.055, 0.425), (0.022, 0.43), (0.022, 0.46), (0.0, 0.46)], 14, "rail"),
		torus(0.042, 0.011, "rail", 18, 7).rot("x", math.pi / 2).move(0, 0.495, 0)])


def pontoon():
	"""A 12 x 3 m floating pontoon on its piles, the gangway up to the bank
	(towards -z) hinged at the land end."""
	p = []
	for k in range(3):
		x = -4.0 + 4.0 * k
		p.append(panel(3.94, 0.42, 2.90, "pontoon", 0.03, at=(x, 0.22, 0)))
		p.append(box(3.8, 0.25, 2.75, "float", at=(x, -0.08, 0)))
	for s in (-1, 1):
		p.append(panel(12.0, 0.17, 0.09, "pile", 0.012, at=(0, 0.34, 1.49 * s)))
	n = 40
	for k in range(n):
		p.append(box(12.0 / n - 0.02, 0.03, 2.86, "deck", at=(-6 + (k + 0.5) * 12.0 / n, 0.445, 0)))
	for x in (-5.2, 5.2):
		p.append(lathe([(0.23, -1.5), (0.23, 4.35), (0.25, 4.36), (0.0, 4.75)], 14, "float", cap_bottom=False).move(x, 0, 1.92))
		p.append(torus(0.33, 0.045, "rail", 16, 6).move(x, 0.42, 1.92))
		for s in (-1, 1):
			p.append(tube([(x + 0.30 * s, 0.42, 1.85), (x + 0.34 * s, 0.42, 1.45)], 0.035, "rail", 6))
	for x in (-4.0, -1.0, 2.0, 5.0):
		p.append(tube([(x - 0.17, 0.555, 1.34), (x - 0.08, 0.54, 1.34), (x + 0.08, 0.54, 1.34), (x + 0.17, 0.555, 1.34)], 0.022, "rail", 6))
		for s in (-1, 1):
			p.append(cylinder(0.022, 0.09, "rail", 7, at=(x + 0.05 * s, 0.455, 1.34)))
	# power and water bollards, a life ring on its post
	for x in (-2.4, 3.4):
		p.append(lathe([(0.10, 0.45), (0.085, 1.25), (0.0, 1.38)], 10, "hull_white", cap_bottom=False).move(x, 0, -1.15))
		p.append(cylinder(0.087, 0.10, "sail_cover", 10, at=(x, 1.02, -1.15)))
	p.append(tube([(5.6, 0.45, -1.2), (5.6, 1.75, -1.2)], 0.03, "rail", 6))
	p.append(torus(0.28, 0.06, "lifeboat", 18, 7).rot("x", math.pi / 2).move(5.6, 1.42, -1.10))
	# Gangway: from the pontoon's back edge up to the bank 1.4 m higher, a truss each side
	gx = -3.0
	at = lambda z, up: (0.50 + (-1.5 - z) * 1.40 / 8.0 + up)
	p.append(skin(lambda u, v: (gx + (u - 0.5) * 1.36, at(-1.5 - 8.0 * v, 0.0), -1.5 - 8.0 * v), 1, 8, 0.05, "alloy_dark"))
	for s in (-1, 1):
		x = gx + 0.70 * s
		for up, r in ((0.0, 0.040), (1.0, 0.030), (0.52, 0.016)):
			p.append(tube([(x, at(-1.5, up), -1.5), (x, at(-9.5, up), -9.5)], r, "rail", 6))
		for k in range(9):
			z = -1.5 - k
			p.append(tube([(x, at(z, 0), z), (x, at(z, 1.0), z)], 0.020, "rail", 5))
			if k < 8:
				z1 = z - 1.0
				p.append(tube([(x, at(z, 0 if k % 2 else 1.0), z), (x, at(z1, 1.0 if k % 2 else 0), z1)], 0.014, "rail", 4))
	put("Pontoon", p)


# ---------------------------------------------------------------- the bank

def rocks():
	"""Three quarried revetment rocks, about a metre across: split blocks with
	flat broken faces and sharp corners."""
	for k in range(3):
		rng = random.Random(61 + k)
		p = Piece("rock")
		p.wound = True
		# (a block knocked out of true, then its corners broken off)
		hx, hy, hz = rng.uniform(0.48, 0.60), rng.uniform(0.34, 0.44), rng.uniform(0.42, 0.52)
		bmesh.ops.create_cube(p.bm, size=2.0)
		for v in p.bm.verts:
			v.co = Vector((v.co.x * hx * rng.uniform(0.78, 1.1), v.co.y * hy * rng.uniform(0.8, 1.12), v.co.z * hz * rng.uniform(0.78, 1.1)))
		for i in range(17):
			d = Vector((rng.gauss(0, 1), rng.gauss(0.25, 0.8), rng.gauss(0, 1))).normalized()
			reach = max(v.co.dot(d) for v in p.bm.verts)
			g = p.bm.verts[:] + p.bm.edges[:] + p.bm.faces[:]
			bmesh.ops.bisect_plane(p.bm, geom=g, plane_co=d * reach * rng.uniform(0.76, 0.93), plane_no=d, clear_outer=True)
			bmesh.ops.holes_fill(p.bm, edges=[e for e in p.bm.edges if e.is_boundary])
		bmesh.ops.triangulate(p.bm, faces=p.bm.faces)
		bmesh.ops.recalc_face_normals(p.bm, faces=p.bm.faces[:])
		bmesh.ops.split_edges(p.bm, edges=[e for e in p.bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > 0.12])
		p.paint("rock_dark", lambda c: c.y < -0.16)
		put("Rock%d" % k, [p])


# ---------------------------------------------------------------- the cruise ship

def cruise_ship():
	"""A cruise ship alongside Portside Wharf: 250 m, a white hull with a navy
	band, ten decks of balconies stepping in, the funnel aft, lifeboats along
	the promenade. Stylised; the game only ever sees it from 1.5 km off."""
	L, B = 250.0, 32.0
	p = [Boat(L, B, 9.6, 5.5, 6.4, rake=12.0, chine=0.95, segs=26, stern=0.92, power=2.6, flare=0.3).shell("hull_navy")]
	p.append(box(L * 0.62, 3.0, B * 1.0, "hull_white", at=(-L * 0.19, 8.6, 0)))
	decks = [(0.0, 10.0, 0.86, 0.96), (13.0, 9.0, 0.80, 0.94), (21.0, 8.0, 0.72, 0.90), (28.0, 6.0, 0.6, 0.84)]
	for y0, h, lf, bf in decks:
		ln = L * lf
		x = -L / 2 + 6 + ln / 2
		p += coach(x - ln / 2, x + ln / 2, 10.0 + y0, h, B * bf, B * bf, "hull_white", None, 3.0, 0.5, nose=9.0, crown=0.2)
		# window bands
		for k in range(int(h // 3)):
			p.append(box(ln - 21.0, 1.7, B * bf + 0.2, "window", at=(x - 3.0, 10.0 + y0 + 1.5 + k * 3.0, 0)))
			p.append(box(ln - 21.0, 0.22, B * bf + 2.2, "balcony", at=(x - 3.0, 10.0 + y0 + 0.55 + k * 3.0, 0)))
			p.append(box(ln - 21.0, 0.75, B * bf + 2.3, "sail", at=(x - 3.0, 10.0 + y0 + 1.0 + k * 3.0, 0)) if k % 2 else box(ln - 21.0, 0.75, B * bf + 2.3, "balcony", at=(x - 3.0, 10.0 + y0 + 1.0 + k * 3.0, 0)))
			for m in range(int((ln - 21.0) // 9)):
				p.append(box(0.25, 2.5, B * bf + 2.1, "hull_white", at=(x - 3.0 - (ln - 21.0) / 2 + 4.5 + m * 9.0, 10.0 + y0 + 1.9 + k * 3.0, 0)))
	# Bridge wing forward, funnel aft, a pool deck
	p.append(box(6.0, 3.0, B + 4.0, "hull_white", at=(L * 0.23, 34.0, 0)))
	p.append(box(5.6, 1.2, B + 4.2, "window", at=(L * 0.23, 34.5, 0)))
	funnel = lathe([(6.0, 0.0), (5.4, 12.0), (5.0, 14.0)], 10, "funnel")
	funnel.scale(1.6, 1.0, 1.0).move(-L * 0.3, 34.0, 0)
	p.append(funnel)
	p.append(lathe([(5.0, 14.0), (4.6, 15.5), (0.0, 15.5)], 10, "funnel_top").scale(1.6, 1.0, 1.0).move(-L * 0.3, 34.0, 0))
	p.append(box(20.0, 0.4, 10.0, "pool", at=(-L * 0.05, 34.3, 0)))
	for i in range(9):
		for z in (-B / 2 - 1.0, B / 2 + 1.0):
			p.append(box(9.0, 3.0, 3.0, "lifeboat", bevel=0.8, at=(-L * 0.28 + i * 15.0, 11.5, z)))
	put("CruiseShip", p)


def main():
	reset()
	tinny()
	yacht()
	cruiser()
	rowing_eight()
	channel_pile("PileGreen", "green", "cone")
	channel_pile("PileRed", "red", "can")
	mooring_buoy()
	pontoon()
	rocks()
	cruise_ship()
	tot = 0
	for o in bpy.context.scene.objects:
		if o.type == "MESH":
			t = tri_count([o])
			tot += t
			print("  %-18s %5d triangles" % (o.name, t))
	print("  total %d" % tot)
	if "--shape" not in sys.argv:     # (--shape: a quick look without the paint bake)
		small = [o for o in bpy.context.scene.objects if o.type == "MESH" and o.name != "CruiseShip"]
		paint.bake(OUT.replace(".glb", "_paint.webp"), mud=0.25, scale=0.8, objects=small)
	for k in range(3):      # (past 110 m)
		lower("Rock%d" % k, "Rock%dLow" % k, 20)
	for n in ("Yacht", "Cruiser", "Tinny"):
		lower(n, n + "Low", 900)
	export_glb(OUT, ao=True, uv=True)
	print("wrote", OUT)


if __name__ == "__main__":
	main()
