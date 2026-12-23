"""Car bodies in curves, for cars.py and the coffee van in smoko.py: a lower body lofted from nose to
tail with the sill arched over the wheels, a cabin with glass between its pillars, and the lamps,
grille and plates laid onto the shape. Everything is laid out from the side view's own measurements."""
import math

import bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree

from kit import Piece, box, cylinder, lathe, tube
from line_gear import skin


LITE = False       # (the model for down the street: the same shape in a fifth of the triangles)


def lerp(rows, z):
	"""A smooth line through [(z, value)], z falling from the nose back."""
	if z >= rows[0][0]:
		return rows[0][1]
	for (a, va), (b, vb) in zip(rows, rows[1:]):
		if z >= b:
			t = (a - z) / (a - b)
			t = t * t * (3 - 2 * t) * 0.5 + t * 0.5
			return va + (vb - va) * t
	return rows[-1][1]


class Car:
	"""`L`, `W`: length and width. `axles`: the wheels' z. `r`: wheel radius. `sill`: the bottom of the doors.
	`belt`: [(z, height)] of the shoulder under the windows. `top`: [(z, height)] down the middle of the
	bonnet and boot. `mat`: the paint. `gap`: from the tyre to
	the arch. `tub`: (front z, back z, floor height) of a ute's tray. `open_arch`: no roof to the arch slot,
	where the model brings its own wells."""

	def __init__(self, L, W, axles, r, sill, belt, top, tuck=0.10, plan=0.16, nose=0.42, tail=0.34, flare=0.0, mat="body", gap=0.055, plan_t=None, tub=None, open_arch=False):
		self.L, self.W, self.axles, self.r, self.sill = L, W, axles, r, sill
		self.belt, self.top, self.tuck, self.plan, self.nose, self.tail, self.flare, self.mat = belt, top, tuck, plan, nose, tail, flare, mat
		self.arch = r + gap
		self.plan_t = plan if plan_t is None else plan_t
		self.tub, self.open_arch = tub, open_arch
		self.p = []

	def half(self, z):
		"""Half the width at the waist: drawn in at the nose and tail."""
		h = self.L / 2
		e = 0.0
		if z > h - self.nose:
			e = (z - (h - self.nose)) / self.nose
		elif z < -h + self.tail:
			e = (-h + self.tail - z) / self.tail
		w = self.W / 2 * (1.0 - (self.plan if z > 0 else self.plan_t) * (1.0 - math.sqrt(max(0.0, 1.0 - min(1.0, e) ** 2.4))))
		for a in self.axles:
			w += self.flare * math.exp(-((z - a) / (self.arch * 0.95)) ** 4)
		return w

	def low(self, z):
		for a in self.axles:
			d = abs(z - a)
			if d < self.arch:
				return max(self.sill, self.r + math.sqrt(self.arch ** 2 - d * d) * 0.98)
		h = self.L / 2
		k = max(0.0, (abs(z) - (h - 0.5)) / 0.5)
		return self.sill + 0.05 * k * k

	def stations(self):
		h = self.L / 2
		z = [h, h - 0.012, h - 0.045, h - 0.11, h - 0.22, h - 0.36, -h, -h + 0.012, -h + 0.045, -h + 0.10, -h + 0.2, -h + 0.34]
		if LITE:
			z = [h, h - 0.045, h - 0.2, -h, -h + 0.045, -h + 0.2]
		for a in self.axles:
			k = 4 if LITE else 10
			z += [a + self.arch * math.cos(math.pi * i / k) for i in range(k + 1)] + [a + self.arch + 0.003, a - self.arch - 0.003]
		if not LITE:
			z += [k[0] for k in self.belt + self.top]
		if self.tub:
			z += [self.tub[0], self.tub[0] - 0.006, self.tub[1] + 0.006, self.tub[1]]
		z = sorted(set(round(q, 4) for q in z if -h <= q <= h), reverse=True)
		out = [z[0]]
		for q in z[1:]:
			while out[-1] - q > 0.42:
				out.append(out[-1] - 0.34)
			if out[-1] - q > 0.0025:
				out.append(q)
		return out

	def section(self, z):
		"""One side's outline at z: from under the sill, up the side, over the shoulder to the middle."""
		h = self.L / 2
		e = max(0.0, 1.0 - (h - abs(z)) / 0.11)          # (the last 11 cm rounds over into the face)
		rnd = 0.055 * (1.0 - math.sqrt(max(0.0, 1.0 - e * e)))
		w, lo, bl, tp = self.half(z) - rnd, self.low(z) + rnd, lerp(self.belt, z) - rnd, lerp(self.top, z) - rnd
		tp = max(tp, bl + 0.004)
		lo = min(lo, bl - 0.10)
		out = [(w - self.tuck, lo - 0.005), (w - 0.030, lo)]
		mid = min(max(self.sill + (lerp(self.belt, z) - self.sill) * 0.52, lo + 0.03), bl - 0.05)
		crease = bl - 0.045
		full = lambda y: 0.028 * abs((y - mid) / (bl - self.sill)) ** 1.6 * 2.0
		for y in (lo + 0.012, mid, crease) if LITE else (lo + 0.012, lo + (mid - lo) * 0.5, mid, mid + (crease - mid) * 0.55, crease):
			out.append((w - full(y), y))
		inn = w - full(crease)
		out += [(inn - 0.010, bl - 0.014), (inn - 0.040, bl)]
		if self.in_tub(z):
			f = self.tub[2]
			flat = [(inn - 0.075, bl), (inn - 0.085, f), ((inn - 0.085) * 0.4, f), (0.0, f)]
			return out + ([flat[1], flat[3]] if LITE else flat)
		for k in (0.70, 0.0) if LITE else (0.80, 0.52, 0.24, 0.0):
			out.append(((inn - 0.04) * k, bl + (tp - bl) * (1 - k ** 2.2)))
		return out

	def in_tub(self, z):
		return self.tub is not None and self.tub[1] < z < self.tub[0]

	def shell(self):
		p = Piece(self.mat)
		p.wound = True
		bm = p.bm
		rows = []
		for z in self.stations():
			s = self.section(z)
			rows.append([bm.verts.new((x, y, z)) for x, y in s] + [bm.verts.new((-x, y, z)) for x, y in reversed(s[:-1])])
		n = len(rows[0])
		dark = []
		for a, b in zip(rows, rows[1:]):
			za, zb = a[0].co.z, b[0].co.z
			for i in range(n - 1):
				f = bm.faces.new((a[i], a[i + 1], b[i + 1], b[i])[::-1])
				rail = 6 if LITE else 9
				if (self.in_tub(za) or self.in_tub(zb)) and rail <= i < n - 1 - rail:
					dark.append(f)
			if not (self.open_arch and any(abs((za + zb) / 2 - q) < self.arch for q in self.axles)):
				bm.faces.new((a[n - 1], a[0], b[0], b[n - 1])[::-1])
		for r, flip in ((rows[0], False), (rows[-1], True)):
			for i in range(n // 2):
				j = n - 1 - i
				if j - i > 2:
					q = (r[i], r[i + 1], r[j - 1], r[j])
				else:
					q = (r[i], r[i + 1], r[j]) if i + 1 != j else None
				if q:
					bm.faces.new(q[::-1] if flip else q)
		bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
		bm.normal_update()
		bm.faces.index_update()
		for f in dark:
			p.face_mats[f.index] = "liner"
		self.tree = BVHTree.FromBMesh(bm)
		self.p.append(p)
		return p

	def cabin(self, zf, zb, y0, roof, rf, rb, lean=0.13, inset=0.075, bpillar=0.47, cpillar=None, rake_c=1.0, glass=True, rear_glass=True, side_glass=(0.0, 1.0), crown=0.035, corner=0.16, hole=None):
		"""The glasshouse. zf, zb: where the screens meet the body; rf, rb: where they meet the roof.
		`lean`: how far the sides tip in. bpillar, cpillar: how far back along the side they stand (0 to 1).
		`hole`: (front z, back z) of an opening in the left side (+x), between 9% and 90% of its height."""
		cuts = [0.0, 0.055, bpillar - 0.022, bpillar + 0.022]
		cp = cpillar if cpillar else 0.90
		if cp < 0.93:
			cuts += [cp - 0.03 if cpillar else cp]
		cuts += [min(0.985, cp + 0.03) if cpillar else 0.975, 1.0]
		if hole:
			a, b = zf - 0.035 - corner, zb + corner
			hole = [(a - z) / (a - b) for z in hole]
			cuts = sorted([q for q in cuts if not hole[0] - 0.02 < q < hole[1] + 0.02] + hole)
		levels = [(0.0, 0.0), (0.045, 0.0), (0.09, 0.0), (0.50, 0.0), (0.90, 0.0), (0.955, 0.0), (0.985, 0.012), (1.0, 0.05), (1.0, 0.16), (1.0, 0.42)]
		p = Piece(self.mat)
		p.wound = True
		bm = p.bm
		rings = []
		for li_, (u, inn) in enumerate(levels):
			y = y0 + (roof - y0) * u
			# (screens and sides bow out a touch)
			f, r = zf + (rf - zf) * u + 0.045 * math.sin(math.pi * u), zb + (rb - zb) * u - 0.03 * math.sin(math.pi * u)
			w = self.W / 2 - inset - lean * (u ** 1.35)
			w += 0.012 * math.sin(math.pi * u)
			if inn:
				k = 1.0 - inn / 0.5
				f, r, w = r + (f - r) * (0.5 + 0.5 * k), r + (f - r) * (0.5 - 0.5 * k), w * k
				y += crown * (1 - k ** 2)
			q = 1.0 - inn / 0.5
			c, e = corner * q, 0.035 * q
			pts = [(0.0, f), (w * 0.5, f - 0.34 * e), (w - c * 0.62, f - e), (w - c * 0.16, f - e - c * 0.42), (w, f - e - c)]
			back = r + c
			side = [(w, (f - e - c) + (back - (f - e - c)) * t) for t in cuts[1:-1]]
			if hole and 2 <= li_ <= 4:      # (square to the van, whatever the screen's slope)
				for t in hole:
					side[cuts.index(t) - 1] = (w, a - (a - b) * t)
			pts += side + [(w, back), (w - c * 0.16, r + c * 0.42), (w - c * 0.62, r + 0.3 * e), (w * 0.5, r + 0.1 * e), (0.0, r)]
			full = pts + [(-x, z) for x, z in reversed(pts[1:-1])]
			rings.append([bm.verts.new((x, y, z)) for x, z in full])
		n, m = len(rings[0]), len(rings[0]) // 2 + 1
		names = {}
		ns = len(cuts) - 1
		for li, (a, b) in enumerate(zip(rings, rings[1:])):
			for i in range(n):
				j = (i + 1) % n
				if hole and 2 <= li <= 3 and 4 <= i < 4 + ns and hole[0] - 1e-6 <= cuts[i - 4] and cuts[i - 3] <= hole[1] + 1e-6:
					continue
				f = bm.faces.new((a[i], a[j], b[j], b[i]))
				seg = i if i < m - 1 else n - 1 - i          # (the same on both sides)
				is_glass = False
				if glass and 2 <= li <= 3:
					if seg in (0, 1):
						is_glass = True
					elif 4 <= seg < 4 + ns:
						c0, c1 = cuts[seg - 4], cuts[seg - 3]
						mid = (c0 + c1) / 2
						is_glass = c1 - c0 > 0.05 and mid > 0.05 and side_glass[0] <= mid <= side_glass[1] and mid < (cp if not cpillar else 1.0)
						if cpillar and cp - 0.031 < mid < cp + 0.031:
							is_glass = False
					elif seg >= m - 3:
						is_glass = rear_glass
				names[f] = "glass" if is_glass else self.mat
		# (the roof: strips across from side to side)
		t = rings[-1]
		for i in range(m - 1):
			q = [t[i], t[i + 1]] + ([t[n - i - 1]] if i + 1 < m - 1 else []) + ([t[n - i]] if i else [])
			names[bm.faces.new(q)] = self.mat
		bm.faces.ensure_lookup_table()
		bm.faces.index_update()
		bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
		for f, nm in names.items():
			if nm != self.mat:
				p.face_mats[f.index] = nm
		self.cab = BVHTree.FromBMesh(bm)
		self.p.append(p)
		return p

	def on(self, x, y, front=1, off=0.004):
		"""The spot on the nose (or tail) at (x, y)."""
		h = self.tree.ray_cast(Vector((x, y, 6.5 * front * 1.2)), Vector((0, 0, -front)))
		return Vector((x, y, h[0].z + off * front)) if h[0] is not None else Vector((x, y, self.L / 2 * front))

	def side(self, y, z, s=1, off=0.002, tree=None):
		h = (tree or self.tree).ray_cast(Vector((3.0 * s, y, z)), Vector((-s, 0, 0)))
		return Vector((h[0].x + off * s, y, z)) if h[0] is not None else Vector((self.W / 2 * s, y, z))

	def face(self, quad, mat, front=1, off=0.006, nu=6, nv=2, t=0.012, both=True):
		"""A lamp or grille laid on the nose: quad [(x, y)] bottom in, bottom out, top out, top in."""
		if LITE:
			nu, nv = 2, 1
		for s in ((-1, 1) if both else (1,)):
			def fn(u, v, s=s):
				(ax, ay), (bx, by), (cx, cy), (dx, dy) = quad
				x = (ax + (bx - ax) * u) * (1 - v) + (dx + (cx - dx) * u) * v
				y = (ay + (by - ay) * u) * (1 - v) + (dy + (cy - dy) * u) * v
				return self.on(x * s, y, front, off)
			self.p.append(skin(fn, nu, nv, t, mat))

	def line(self, pts, r=0.004, mat="trim", s=1, tree=None):
		"""A shut line or trim along the side: [(y, z)]."""
		if LITE and r < 0.01:
			return
		dense = []
		for (y0, z0), (y1, z1) in zip(pts, pts[1:]):
			k = max(1, int(math.hypot(y1 - y0, z1 - z0) / (0.6 if LITE else 0.2)))
			dense += [(y0 + (y1 - y0) * i / k, z0 + (z1 - z0) * i / k) for i in range(k)]
		dense.append(pts[-1])
		self.p.append(tube([self.side(y, z, s, 0.0, tree) for y, z in dense], r, mat, 4))

	def doors(self, cuts, y1, handles=()):
		for s in (-1, 1):
			for z in cuts:
				self.line([(self.sill + 0.05, z), (y1, z)], s=s)
			self.line([(self.sill + 0.05, max(cuts)), (self.sill + 0.05, min(cuts))], s=s)
			for z in handles:
				if LITE:
					break
				q = self.side(y1 - 0.12, z, s, 0.012)
				self.p.append(box(0.022, 0.026, 0.17, self.mat, 0.008, at=tuple(q)))

	def mirrors(self, y, z, mat=None):
		for s in (-1, 1):
			x = self.W / 2 - 0.05
			self.p.append(box(0.17, 0.125, 0.095, mat or self.mat, 0.0 if LITE else 0.035, at=((x + 0.13) * s, y, z)))
			if LITE:
				continue
			self.p.append(box(0.14, 0.095, 0.006, "glass", 0.0, at=((x + 0.13) * s, y, z - 0.049)))
			self.p.append(tube([((x - 0.03) * s, y - 0.055, z + 0.03), ((x + 0.07) * s, y - 0.03, z + 0.01)], 0.017, "trim", 6))

	def plates(self, yf, yr):
		for front, y in ((1, yf), (-1, yr)):
			z = self.on(0.0, y, front, 0.012).z
			self.p.append(box(0.372, 0.134, 0.012, "plate", 0.0, at=(0, y, z)))
			if LITE:
				continue
			for x in (-0.11, -0.055, 0.0, 0.055, 0.11):
				self.p.append(box(0.026, 0.066, 0.004, "trim", 0.0, at=(x, y, z + 0.0075 * front)))

	def wheels(self, w=0.205, spokes=5, steel=False, segs=22):
		r = self.r
		if LITE:
			segs = 12
		for a in self.axles:
			for s in (-1, 1):
				x = self.W / 2 - 0.022 + self.flare - w / 2
				self.p += [q.rot("y", 0.0 if s > 0 else math.pi).move(x * s, r, a) for q in wheel(r, w, spokes, steel, segs)]
				# (the dark well behind it, lapped up to the arch's lip)
				R = self.arch - 0.012
				self.p.append(skin(lambda u, v, s=s, a=a, R=R: (s * (self.W / 2 - 0.035 - 0.32 * v), r + R * math.sin(math.pi * (1.09 * u - 0.045)), a + R * math.cos(math.pi * (1.09 * u - 0.045))),
					5 if LITE else 12, 1, 0.006, "well"))
				if LITE:
					continue
				self.p.append(cylinder(R, 0.01, "well", 16).rot("z", -math.pi / 2).move(s * (self.W / 2 - 0.35), r, a))

	def under(self):
		h = self.L / 2
		self.p.append(box(self.W - 0.36, 0.06, self.L - 0.36, "well", 0.0, at=(0, self.sill + 0.02, 0)))


def wheel(r, w, spokes=5, steel=False, segs=22):
	"""A road wheel about its own centre, its face to +x: a rounded tyre and an alloy (or a steel one)."""
	rr = r * 0.66
	if LITE:
		out = [lathe([(rr, w * 0.44), (r * 0.94, w / 2), (r, w * 0.32), (r, -w * 0.32), (r * 0.9, -w / 2)], segs, "tyre", cap_top=False, cap_bottom=False),
			cylinder(rr * 1.01, 0.01, "rim" if steel else "rotor", segs).move(0, w * 0.40 if not steel else w * 0.2, 0)]
		if not steel:
			for i in range(spokes):
				a = 2 * math.pi * i / spokes
				out.append(skin(lambda u, v, a=a: ((rr * v) * math.cos(a) - (u - 0.5) * r * 0.2 * math.sin(a), w * 0.44, (rr * v) * math.sin(a) + (u - 0.5) * r * 0.2 * math.cos(a)), 1, 1, 0.004, "rim"))
		return [q.rot("z", -math.pi / 2) for q in out]
	ty = lathe([(r * 0.72, -w * 0.48), (r * 0.93, -w * 0.48), (r, -w * 0.32), (r, w * 0.30), (r * 0.985, w * 0.40), (r * 0.93, w * 0.48), (r * 0.80, w / 2), (rr, w * 0.46)], segs, "tyre", cap_top=False, cap_bottom=False)
	lip = lathe([(rr + 0.004, w * 0.46), (rr - 0.012, w * 0.47), (rr - 0.026, w * 0.36), (rr - 0.03, -w * 0.2)], segs, "rim", cap_top=False, cap_bottom=False)
	dish = lathe([(0.0, w * 0.02), (rr * 0.98, w * 0.02), (rr * 0.98, w * 0.0), (0.0, 0.0)], segs, "rim" if steel else "well", cap_top=False, cap_bottom=False)
	out = [ty, lip, dish, cylinder(r * 0.40, 0.012, "rotor", 12).move(0, w * 0.05, 0)] if not steel else [ty, lip, dish]
	hub = lathe([(0.0, w * 0.43), (r * 0.07, w * 0.43), (r * 0.17, w * 0.36), (r * 0.19, w * 0.10), (0.0, w * 0.10)], 14, "rim")
	out.append(hub)
	out.append(cylinder(r * 0.075, 0.006, "trim", 10).move(0, w * 0.43, 0))
	if steel:
		for i in range(8):
			a = 2 * math.pi * i / 8
			out.append(cylinder(r * 0.06, 0.006, "well", 8).move(math.cos(a) * rr * 0.66, w * 0.022, math.sin(a) * rr * 0.66))
	else:
		for i in range(spokes):
			for d in (-0.13, 0.13):
				a = 2 * math.pi * i / spokes
				b = a + d * 1.5
				p = tube([(math.cos(a + d * 1.2) * r * 0.10, w * 0.36, math.sin(a + d * 1.2) * r * 0.10), (math.cos(b) * rr * 0.55, w * 0.41, math.sin(b) * rr * 0.55),
					(math.cos(b) * rr * 0.965, w * 0.40, math.sin(b) * rr * 0.965)], lambda u: r * (0.062 - 0.012 * u), "rim", 4)
				out.append(p)
	return [q.rot("z", -math.pi / 2) for q in out]
