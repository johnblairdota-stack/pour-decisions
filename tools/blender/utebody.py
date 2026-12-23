"""The skin of a dual-cab ute, for utes.py: a lower body lofted along the car
from its own side view (bonnet, shoulder, sill, arches, tub), a nose and tail
with the real one's plan curve, a cab with curved glass, and everything else
(windows, lamps, grille, shut lines, handles) drawn flat in the front, back or
side view off photos and laid onto that skin.

Godot axes, as the rest: x across (+x is the ute's left), y up, z to the front.
"""
import math

import bpy  # noqa: F401  (before bmesh and mathutils, which it provides)
import bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree

from kit import Piece


def curve(rows, z):
	"""A smooth line through [(z, value)], z falling. No overshoot."""
	if z >= rows[0][0]:
		return rows[0][1]
	if z <= rows[-1][0]:
		return rows[-1][1]
	n = len(rows)
	sl = [(rows[i + 1][1] - rows[i][1]) / (rows[i + 1][0] - rows[i][0]) for i in range(n - 1)]
	for i in range(n - 1):
		(a, va), (b, vb) = rows[i], rows[i + 1]
		if z >= b:
			def tan(k):
				if k == 0:
					return sl[0]
				if k == n - 1:
					return sl[-1]
				p, q = sl[k - 1], sl[k]
				return 0.0 if p * q <= 0 else 2 * p * q / (p + q)
			h = b - a
			t = (z - a) / h
			t2, t3 = t * t, t * t * t
			return (2 * t3 - 3 * t2 + 1) * va + (t3 - 2 * t2 + t) * h * tan(i) + (3 * t2 - 2 * t3) * vb + (t3 - t2) * h * tan(i + 1)
	return rows[-1][1]


def line(rows, t):
	"""Straight lines through [(t, value)], t rising."""
	if t <= rows[0][0]:
		return rows[0][1]
	for (a, va), (b, vb) in zip(rows, rows[1:]):
		if t <= b:
			return va + (vb - va) * (t - a) / max(1e-9, b - a)
	return rows[-1][1]


def fair(pts, r=0.02, n=3, closed=True):
	"""Rounds a drawn outline's corners off by `r`."""
	out = []
	m = len(pts)
	for i in range(m):
		p = Vector(pts[i])
		if not closed and i in (0, m - 1):
			out.append(tuple(p))
			continue
		a, b = Vector(pts[i - 1]) - p, Vector(pts[(i + 1) % m]) - p
		rr = min(r, a.length * 0.45, b.length * 0.45)
		p0, p1 = p + a.normalized() * rr, p + b.normalized() * rr
		for k in range(n + 1):
			t = k / n
			out.append(tuple(p0 * (1 - t) ** 2 + p * 2 * t * (1 - t) + p1 * t * t))
	return out


class UteSkin:
	"""`s`: the ute's measurements (utes.py SPECS)."""

	RB = 0.05          # how round the edge is where the sides turn into the nose and tail

	def __init__(self, s, lite=False, mid=False):
		self.s, self.lite = s, lite
		# (`mid`: parked at the kerb. `lite`: down the street)
		self.cut_k, self.step_k = (3.2, 5.0) if lite else ((1.7, 2.0) if mid else (1.0, 1.0))
		self.mid = mid
		self.nz, self.tz = s["L"] / 2, -s["L"] / 2
		self.zf = self.nz - s["front"]
		self.zr = self.zf - s["wb"]
		self.r = s["r"]
		self.R = s["r"] + s.get("gap", 0.075)
		self.p = []            # the pieces
		self.tree = None

	# ---------------------------------------------------------- the lower body

	def half(self, z):
		return curve(self.s["plan"], z)

	def shoulder(self, z):
		return curve(self.s["shoulder"], z)

	def top_at(self, z):
		return curve(self.s["bonnet"], z) if z > 0 else self.shoulder(z)

	def low(self, z):
		s = self.s
		for a in (self.zf, self.zr):
			d = abs(z - a)
			if d < self.R:
				return max(self.sill(z), self.r + math.sqrt(self.R ** 2 - d * d))
		return self.sill(z)

	def sill(self, z):
		return curve(self.s["sill"], z)

	def side_x(self, y, z, lo=None):
		"""How far out the body's side is at height y (before the nose is bent round)."""
		s = self.s
		lo0 = self.sill(min(max(z, self.zr), self.zf))
		t = (y - lo0) / max(0.05, self.shoulder(z) - lo0)
		x = self.half(z) - line(s["side"], max(0.0, min(1.0, t)))
		k = max(0.0, 1.0 - max(0.0, t - 0.55) / 0.4)
		for a in (self.zf, self.zr):
			x += s.get("bulge", 0.012) * k * math.exp(-((z - a) / (self.R * 1.05)) ** 4)
		return x

	def rim(self, z):
		"""How much the section's drawn in over the last few cm, rounding the end's edge."""
		e = max(0.0, 1.0 - (self.nz - abs(z)) / self.RB)
		return self.RB * (1.0 - math.sqrt(max(0.0, 1.0 - e * e)))

	def section(self, z):
		s = self.s
		rn = self.rim(z)
		lo, sh = self.low(z), self.shoulder(z)
		lo_, sh_ = lo + rn, sh - rn
		out = [(self.side_x(lo, z) - rn - 0.07, lo_ + 0.004), (self.side_x(lo, z) - rn - 0.008, lo_)]
		ts = [0.07, 0.16, 0.27, 0.40, 0.52, 0.64, 0.74, 0.81, 0.87, 0.94, 1.0] if not self.lite else [0.12, 0.4, 0.68, 0.84, 0.92, 1.0]
		lo0 = self.sill(min(max(z, self.zr), self.zf))
		for t in ts:
			y = lo0 + (sh - lo0) * t
			y = max(y, lo + (sh - lo) * t)
			out.append((self.side_x(y, z) - rn, min(max(y, lo_ + 0.002 * t), sh_)))
		w = out[-1][0]
		cowl, back = s["cowl_z"] - 0.10, s["back_z"] - 0.035
		if z > cowl - 0.001:
			# the bonnet: off the shoulder, over the guard and across to the middle
			mid = curve(s["bonnet"], z) - rn
			for fx, dy in (s["dome"] if not self.lite else s["dome"][::2] + [s["dome"][-1]] * (len(s["dome"]) % 2 == 0)):
				edge = sh_ + (mid - sh_) * line([(0.0, 1.0), (0.6, 0.92), (0.86, 0.62), (1.0, 0.0)], fx)
				k = 1.0 if z < self.nz - 0.25 else max(0.0, (self.nz - z) / 0.25)
				out.append((w * fx, edge + dy * k))
		else:
			n = len(s["dome"] if not self.lite else s["dome"][::2] + [s["dome"][-1]] * (len(s["dome"]) % 2 == 0))
			tz0, tz1 = back - 0.045, self.tz + 0.055
			if tz1 - 0.001 <= z <= tz0 + 0.001:
				# the tub: its rail, down the inside, the floor
				fl = s["floor"]
				pts = [(w - 0.018, sh_ + 0.008), (w - 0.075, sh_ + 0.008), (w - 0.085, sh_ - 0.01), (w - 0.09, fl)]
				while len(pts) < n:
					pts.append(((w - 0.09) * (n - 1 - len(pts)) / max(1, n - 4), fl))
				out += pts[:n - 1] + [(0.0, fl)]
			else:
				out += [(w - 0.018 - (w - 0.018) * i / (n - 1), sh_ + 0.008) for i in range(n)]
		return out

	def stations(self):
		s = self.s
		nz, tz = self.nz, self.tz
		rb = self.RB
		if self.lite:
			z = [nz, nz - rb * 0.4, nz - rb, nz - 0.3, tz, tz + rb * 0.4, tz + rb]
		else:
			z = [nz - rb * q for q in (0.0, 0.08, 0.3, 0.62, 1.0)] + [tz + rb * q for q in (0.0, 0.08, 0.3, 0.62, 1.0)]
			z += [nz - 0.1, nz - 0.17, nz - 0.26, nz - 0.36]
		k = 5 if self.lite else (8 if self.mid else 12)
		for a in (self.zf, self.zr):
			z += [a + self.R * math.cos(math.pi * i / k) for i in range(k + 1)] + [a + self.R + 0.004, a - self.R - 0.004]
		c, b = s["cowl_z"] - 0.10, s["back_z"] - 0.035
		z += [c, c - 0.004, b - 0.045, b - 0.041, tz + 0.055, tz + 0.059]
		z = sorted(set(round(q, 4) for q in z if tz <= q <= nz), reverse=True)
		out = [z[0]]
		step = 0.6 if self.lite else (0.34 if self.mid else 0.17)
		for q in z[1:]:
			while out[-1] - q > step * 1.35:
				out.append(out[-1] - step)
			if out[-1] - q > 0.002:
				out.append(q)
		return out

	def bend(self, v):
		"""Bends the square-ended loft to the nose's (and tail's) real shape: swept back at the corners,
		the bumper standing proud, the bonnet's edge leaning back."""
		s = self.s
		x, y, z = v
		reach = s["front"] - self.R - 0.01
		if z > self.nz - reach:
			t = (z - (self.nz - reach)) / reach
			q = min(1.0, abs(x) / s["hw"])
			back = s["sweep"][0] * q ** s["sweep"][1] + line(s["face"], y)
			return (x, y, z - back * t ** 1.15)
		rr = 0.45
		if z < self.tz + rr:
			t = (self.tz + rr - z) / rr
			q = min(1.0, abs(x) / s["hw"])
			return (x, y, z + (s.get("tail_sweep", 0.035) * q ** 4 + line(s["rear"], y)) * t)
		return (x, y, z)

	def build(self):
		s = self.s
		p = Piece("body")
		bm = p.bm
		zs = self.stations()
		rows = []
		for z in zs:
			half = self.section(z)
			ring = [bm.verts.new((x, y, z)) for x, y in half]
			ring += [bm.verts.new((-x, y, z)) for x, y in reversed(half[:-1])]
			rows.append(ring)
		n = len(rows[0])
		cab0, cab1 = s["cowl_z"] - 0.35, s["back_z"] + 0.25
		top0 = len(self.section(zs[0])) - (len(s["dome"]) if not self.lite else len(s["dome"][::2] + [s["dome"][-1]] * (len(s["dome"]) % 2 == 0)))
		for (za, a), (zb, b) in zip(zip(zs, rows), zip(zs[1:], rows[1:])):
			for i in range(n - 1):
				if top0 <= i < n - 1 - top0 and za < cab0 and zb > cab1:
					continue          # (under the cab, never seen)
				bm.faces.new((a[i], b[i], b[i + 1], a[i + 1]))
		self._end(bm, rows[0], True)
		self._end(bm, rows[-1], False)
		p.warp(self.bend)
		bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
		p.wound = True
		# (wells() makes the arches; the underside stays open)
		self.p.append(p)
		self.body = p

	def _end(self, bm, ring, front):
		"""Closes the nose or tail with an even grid, so it can take the bend."""
		n = len(ring)
		half = n // 2                      # (the top's middle)
		s = self.s
		nt = len(s["dome"] if not self.lite else s["dome"][::2] + [s["dome"][-1]] * (len(s["dome"]) % 2 == 0))
		ns = half + 1 - nt                 # points up each side
		left = ring[:ns]
		right = ring[::-1][:ns]
		top = ring[ns - 1:n - ns + 1]
		m = len(top)
		grid = [[None] * m for _ in range(ns)]
		grid[ns - 1] = list(top)
		xt = [v.co.x / top[0].co.x for v in top]
		for j in range(ns - 1):
			for i in range(m):
				if i == 0:
					grid[j][i] = left[j]
				elif i == m - 1:
					grid[j][i] = right[j]
				else:
					l = left[j].co
					grid[j][i] = bm.verts.new((l.x * xt[i], l.y, l.z))
		for j in range(ns - 1):
			for i in range(m - 1):
				q = (grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i])
				if len(set(q)) == 4:
					bm.faces.new(q)

	# ---------------------------------------------------------- the cab

	def cab(self):
		s = self.s
		c = s["cab"]
		y0, ye, H = s["belt"] - 0.05, c["edge"], s["H"]
		p = Piece("body")
		bm = p.bm
		nf, nb, nsd = (3, 2, 4) if self.lite else ((5, 3, 6) if self.mid else (6, 4, 9))
		self.cab_y = (y0, ye)

		def ring(t, inset=0.0, y=None):
			tt = min(1.0, t)
			w = line(c["half"], tt) - inset
			zf = curve([(-q[0], q[1]) for q in c["screen"]], -tt) - inset * 1.5
			zb = line(c["back"], tt) + inset
			fw = c["bow"] * (1.0 - 0.25 * tt)
			cr = 0.05
			pts = []
			# half the ring, front middle to back middle, by +x
			for i in range(nf):
				q = i / (nf - 1) * (w - cr) / w
				pts.append((w * q, zf - fw * q ** 2.3))
			ze = pts[-1][1]
			pts.append((w - cr * 0.3, ze - cr * 0.55))
			pts.append((w, ze - cr * 1.5))
			for i in range(1, nsd):
				q = i / nsd
				z = ze - cr * 1.5 + (zb + 0.09 - ze + cr * 1.5) * q
				pts.append((w + 0.012 * math.sin(math.pi * q) * (1 if inset == 0 else 0.6), z))
			pts.append((w - 0.004, zb + 0.09))
			pts.append((w - 0.03, zb + 0.03))
			for i in range(nb):
				q = 1.0 - i / (nb - 1)
				pts.append(((w - 0.08) * q, zb + 0.012 * q * q))
			yy = y0 + (ye - y0) * tt if y is None else y
			full = [(x, yy, z) for x, z in pts] + [(-x, yy, z) for x, z in reversed(pts[1:-1])]
			return full
		ts = (0.0, 0.4, 1.0) if self.lite else (0.0, 0.12, 0.27, 0.42, 0.57, 0.72, 0.86, 1.0)
		rings = [ring(t) for t in ts]
		rise = H - ye
		for d, k in (((0.05, 0.62), (0.22, 0.90)) if self.lite else ((0.012, 0.28), (0.035, 0.52), (0.075, 0.70), (0.15, 0.84))):
			rings.append(ring(1.0, d, ye + rise * k))
		if not self.lite:
			# on in from there it's the same outline drawn smaller, so the corners can't cross over
			edge = rings[-1]
			zc = (edge[0][2] + edge[len(edge) // 2][2]) / 2
			for q, k in ((0.78, 0.94), (0.52, 0.985), (0.24, 1.0)):
				rings.append([(x * q, ye + rise * k, zc + (z - zc) * q) for x, _, z in edge])
		vs = [[bm.verts.new(q) for q in r] for r in rings]
		n = len(vs[0])
		for a, b in zip(vs, vs[1:]):
			for i in range(n):
				j = (i + 1) % n
				bm.faces.new((a[i], a[j], b[j], b[i]))
		# (the roof's middle: across from side to side)
		last = vs[-1]
		h = n // 2
		for i in range(h):
			a, b, c_, d = last[i], last[i + 1], last[(n - i - 1) % n], last[(n - i) % n]
			q = [a]
			for v in (b, c_, d):
				if v not in q:
					q.append(v)
			if len(q) >= 3:
				bm.faces.new(q)
		bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
		self.p.append(p)
		self.cabin = p

	def edge(self, y):
		"""The cab's outline in the side view at height y: (front corner z, back z)."""
		c = self.s["cab"]
		t = (y - self.cab_y[0]) / (self.cab_y[1] - self.cab_y[0])
		zf = curve([(-q[0], q[1]) for q in c["screen"]], -max(0, min(1, t))) - c["bow"] * (1 - 0.25 * t)
		return zf - 0.06, line(c["back"], max(0, min(1, t)))

	# ---------------------------------------------------------- laying things on

	def seal(self):
		"""Call once the skin's built: things can be laid on it from here."""
		vs, fs = [], []
		for p in self.p:
			base = len(vs)
			p.bm.verts.index_update()
			vs += [v.co.copy() for v in p.bm.verts]
			fs += [[base + v.index for v in f.verts] for f in p.bm.faces]
		self.tree = BVHTree.FromPolygons(vs, fs)

	AXES = {"F": Vector((0, 0, -1)), "B": Vector((0, 0, 1)), "L": Vector((-1, 0, 0)), "R": Vector((1, 0, 0)), "T": Vector((0, -1, 0))}

	def on(self, view, a, b, off=0.0):
		"""The spot on the skin behind (a, b) of a view: F, B: (x, y); L, R: (z, y); T: (x, z)."""
		d = self.AXES[view]
		if view in "FB":
			# (never past the corner, where it would run away down the side)
			z = self.nz if view == "F" else self.tz
			m = self.side_x(b, z) - 0.022 if b < self.shoulder(z) else self.half(z) * 0.93
			a = max(-m, min(m, a))
			b = min(b, self.top_at(z) - 0.012) if b < self.top_at(z) + 0.03 else b
			o = Vector((a, b, 0)) - d * 4.0
		elif view in "LR":
			o = Vector((0, b, a)) - d * 3.0
		else:
			o = Vector((a, 4.0, b))
		hit = self.tree.ray_cast(o, d, 3.9 if view in "FB" else 6.0)
		if hit[0] is None:
			o2 = o + d * (4.0 - self.nz + 0.25 if view in "FB" else 3.0 - self.s["hw"] + 0.1)
			hit = self.tree.find_nearest(o2)
		q, nn = hit[0], hit[1]
		if nn is None:
			return q
		if nn.dot(d) > 0:
			nn = -nn
		m = (nn * 0.6 - d * 0.4).normalized() if off < 0.03 else -d
		return q + m * off

	def decal(self, view, poly, mat, off=0.004, cut=0.11, skirt=0.0, r=0.0, both=False):
		"""A shape drawn flat, laid on the skin `off` proud of it. `skirt`: closes its edge back that deep.
		`r`: rounds its corners. `both`: the same on the other side."""
		if both:
			if view in "LR":
				self.decal("R" if view == "L" else "L", poly, mat, off, cut, skirt, r)
			else:
				self.decal(view, [(-a, b) for a, b in poly], mat, off, cut, skirt, r)
		if r > 0:
			poly = fair(poly, r, 2 if self.lite else 3)
		if view in "FB" and cut > 0.05 and cut < 0.9:
			cut = 0.05            # (the nose and tail curve: follow them closely, or the body shows through)
		cut *= self.cut_k
		if self.lite or self.mid:
			off = off * (1.7 if self.lite else 1.2) + (0.006 if self.lite else 0.002)
		p = Piece(mat)
		bm = p.bm
		vs = [bm.verts.new((a, b, 0)) for a, b in poly]
		es = [bm.edges.new((vs[i], vs[(i + 1) % len(vs)])) for i in range(len(vs))]
		bmesh.ops.triangle_fill(bm, use_beauty=True, edges=es)
		xs, ys = [v[0] for v in poly], [v[1] for v in poly]
		for ax, lo, hi in ((0, min(xs), max(xs)), (1, min(ys), max(ys))):
			k = int((hi - lo) / cut)
			for i in range(1, k + 1):
				no = [0, 0, 0]
				no[ax] = 1
				co = [0, 0, 0]
				co[ax] = lo + (hi - lo) * i / (k + 1)
				bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=co, plane_no=no)
		if skirt > 0:
			rim = [e for e in bm.edges if len(e.link_faces) == 1]
			ret = bmesh.ops.extrude_edge_only(bm, edges=rim)
			for v in [g for g in ret["geom"] if isinstance(g, bmesh.types.BMVert)]:
				v.co.z = -1.0
		out = self.AXES[view]
		for v in bm.verts:
			deep = v.co.z < -0.5
			v.co = self.on(view, v.co.x, v.co.y, (off - skirt) if deep else off)
		bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
		if skirt <= 0:
			for f in bm.faces:
				f.normal_update()
				if f.normal.dot(out) > 0:
					f.normal_flip()
			p.wound = True
		self.p.append(p)
		return p

	def bead(self, view, pts, rad, mat, off=0.0, closed=False, segs=5, both=False, step=0.07, flat=None):
		"""A round bead (a chrome strip, a shut line) along a line drawn in a view."""
		from kit import tube
		if both:
			if view in "LR":
				self.bead("R" if view == "L" else "L", pts, rad, mat, off, closed, segs, False, step)
			else:
				self.bead(view, [(-a, b) for a, b in pts], rad, mat, off, closed, segs, False, step)
		step *= self.step_k
		if self.lite or (self.mid and rad < 0.009):
			segs = 3
		q = []
		m = len(pts)
		for i in range(m if closed else m - 1):
			a, b = Vector(pts[i]), Vector(pts[(i + 1) % m])
			k = max(1, int((b - a).length / step))
			q += [a + (b - a) * j / k for j in range(k)]
		if not closed:
			q.append(Vector(pts[-1]))
		P = [self.on(view, v[0], v[1], off) for v in q]
		t = tube(P, rad, mat, segs, closed=closed)
		self.p.append(t)
		return t

	def flare(self, a, wide, proud, mat, lo_at=None):
		"""The moulding round an arch, following the body's side."""
		n = 6 if self.lite else (12 if self.mid else 20)
		R = self.R
		for side in (1, -1):
			p = Piece(mat)
			rows = []
			for i in range(n + 1):
				ang = math.radians(-100 + 200 * i / n)
				rr = []
				for rad, out, inn in ((R - 0.008, -0.075, 0), (R - 0.010, proud * 0.75, 0), (R + wide * 0.22, proud, 0), (R + wide * 0.8, proud * 0.8, 0), (R + wide, 0.0, 0)):
					z, y = a + math.sin(ang) * rad, self.r + math.cos(ang) * rad
					y = max(y, self.sill(z) - 0.02)
					x = self.side_x(max(y, self.sill(a)), z) + out
					rr.append(p.bm.verts.new(self.bend((side * x, y, z))))
				rows.append(rr)
			for u, v in zip(rows, rows[1:]):
				for k in range(4):
					try:
						p.bm.faces.new((u[k], u[k + 1], v[k + 1], v[k]))
					except ValueError:
						pass
			bmesh.ops.recalc_face_normals(p.bm, faces=p.bm.faces)
			# (an open strip: make sure it faces out)
			up = [f for f in p.bm.faces if abs(f.normal.x) > 0.5]
			if up and sum(f.normal.x for f in up) * side < 0:
				for f in p.bm.faces:
					f.normal_flip()
			p.wound = True
			self.p.append(p)
