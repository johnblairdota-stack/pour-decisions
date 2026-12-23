"""What the crane flies on Riverlight besides the ply, bar and mesh: a pallet,
a stillage of steel props, a brick cage, a coil of post-tensioning strand on
its cradle, flat duct and a pre-tied reo cage. Built into site.glb by site.py;
each stands on y = 0 at its middle."""
import math
import random

from kit import box, panel, torus, tube
from line_gear import rod

HALF_PI = math.pi / 2


def pallet_pieces():
	p = []
	rng = random.Random(1)
	for z in (-0.525, 0.0, 0.525):
		p.append(panel(1.2, 0.08, 0.075, "timber", 0.004, at=(0, 0.058, z)))
	for x in (-0.52, 0.0, 0.52):
		p.append(panel(0.13, 0.018, 1.15, "timber", 0.003, at=(x, 0.009, 0)))
	for i in range(7):
		x = -0.535 + i * 0.1783
		b = panel(0.125 + rng.uniform(-0.012, 0.012), 0.02, 1.15, "timber", 0.003)
		p.append(b.rot("y", rng.uniform(-0.008, 0.008)).move(x, 0.108, 0))
	return p


def prop_stillage():
	"""Fifteen adjustable steel props strapped on a pallet: outer tube, the
	threaded collar and pin, inner tube, a square plate each end."""
	p = pallet_pieces()
	rng = random.Random(4)
	for x in (-0.5, 0.5):
		p.append(panel(0.09, 0.05, 0.75, "timber", 0.004, at=(x, 0.143, 0)))
	for r in range(3):
		for c in range(5):
			y, z = 0.205 + r * 0.085, -0.26 + c * 0.13
			x = rng.uniform(-0.05, 0.05)
			s = 1 if (r + c) % 2 else -1
			p.append(rod(0.030, 1.5, "gal", 10).rot("z", HALF_PI).move(x - s * 0.42, y, z))
			p.append(rod(0.024, 0.95, "gal", 8).rot("z", HALF_PI).move(x + s * 0.72, y, z))
			p.append(rod(0.041, 0.07, "red", 10).rot("z", HALF_PI).move(x + s * 0.30, y, z))
			p.append(tube([(x + s * 0.37, y, z - 0.05), (x + s * 0.37, y, z + 0.05)], 0.006, "steel", 5))
			for e in (-s * 1.17, s * 1.2):
				p.append(box(0.008, 0.075, 0.115, "gal", at=(x + e, y, z)))
	for x in (-0.75, 0.75):
		p.append(tube([(x, 0.16, -0.32), (x, 0.42, -0.32), (x, 0.42, 0.32), (x, 0.16, 0.32), (x, 0.16, -0.32)], 0.005, "tie", 4))
	return p


def brick_cage():
	"""A pallet of bricks in a lifting cage: mesh sides, a bar over the top."""
	p = pallet_pieces()
	rng = random.Random(9)
	L, H, W = 0.23, 0.076, 0.11
	for k in range(8):
		y = 0.12 + (k + 0.5) * (H + 0.004)
		# courses laid across and along in turn, as they're stacked to hold together
		nx, nz, lx, lz = (4, 7, L, W) if k % 2 else (8, 4, W, L)
		for i in range(nx):
			for j in range(nz):
				if 0 < i < nx - 1 and 0 < j < nz - 1 and k < 7:
					continue
				b = box(lx, H, lz, "brick")
				p.append(b.move((i - (nx - 1) / 2) * (lx + 0.007) + rng.uniform(-0.003, 0.003), y, (j - (nz - 1) / 2) * (lz + 0.007)))
	hx, hz, top = 0.63, 0.6, 1.3
	for sx in (-1, 1):
		for sz in (-1, 1):
			p.append(panel(0.05, top, 0.05, "machine_dark", 0.006, at=(sx * hx, top / 2, sz * hz)))
	for y in (0.12, 0.62, 1.12):
		for s in (-1, 1):
			p.append(panel(hx * 2, 0.035, 0.03, "machine_dark", 0.004, at=(0, y, s * hz)))
			p.append(panel(0.03, 0.035, hz * 2, "machine_dark", 0.004, at=(s * hx, y, 0)))
	for s in (-1, 1):
		for k in range(1, 9):
			p.append(box(0.007, 1.0, 0.007, "machine_dark", at=(-hx + k * hx * 2 / 9, 0.62, s * hz)))
			p.append(box(0.007, 1.0, 0.007, "machine_dark", at=(s * hx, 0.62, -hz + k * hz * 2 / 9)))
		p.append(panel(0.05, 0.05, hz * 2, "machine_dark", 0.006, at=(s * hx, top, 0)))
	p.append(panel(hx * 2 + 0.05, 0.08, 0.06, "machine_dark", 0.008, at=(0, top, 0)))
	p.append(torus(0.07, 0.016, "steel", 12, 6).rot("x", HALF_PI).move(0, top + 0.09, 0))
	return p


def strand_coil():
	"""A coil of seven-wire strand in its cradle: wound layers, steel bands,
	the tail let out."""
	p = []
	for x in (-0.5, 0.5):
		p.append(panel(0.1, 0.1, 1.4, "timber", 0.004, at=(x, 0.05, 0)))
	rng = random.Random(3)
	for r, n in ((0.40, 11), (0.475, 12), (0.55, 11), (0.615, 12)):
		for k in range(n):
			y = 0.15 + (k + (0.5 if n == 11 else 0.0)) * 0.072
			if r < 0.6 and 0 < k < n - 1 and r > 0.41:
				continue
			p.append(torus(r + rng.uniform(-0.006, 0.006), 0.038, "strand", 28, 5, at=(0, y, 0)))
	for k in range(6):
		a = k * math.pi / 3
		s, c = math.sin(a), math.cos(a)
		p.append(tube([(0.35 * s, 0.1, 0.35 * c), (0.66 * s, 0.1, 0.66 * c), (0.665 * s, 1.0, 0.665 * c), (0.35 * s, 1.0, 0.35 * c), (0.35 * s, 0.1, 0.35 * c)],
			0.011, "tie", 5))
	p.append(tube([(0.62, 0.95, 0.1), (0.6, 1.03, 0.35), (0.42, 1.06, 0.6), (0.15, 0.98, 0.72)], 0.012, "strand", 6))
	p.append(box(0.002, 0.1, 0.14, "bin_yellow", at=(0.682, 0.6, 0.05)))
	return p


def duct_bundle():
	"""Flat corrugated duct for the slab cables, 6 m lengths strapped on dunnage."""
	p = []
	for x in (-2.2, 0.0, 2.2):
		p.append(panel(0.095, 0.075, 0.5, "timber", 0.004, at=(x, 0.0375, 0)))
	from line_gear import skin
	for r in range(4):
		for c in range(4):
			y, z = 0.092 + r * 0.031, -0.165 + c * 0.11
			for f in (1, -1):
				p.append(skin(lambda u, v, f=f, y=y, z=z, r=r: ((u - 0.5) * 6.0 + 0.02 * r, y + f * (0.011 * math.sin(math.pi * v) + 0.002 * (int(u * 60) % 2)),
					z + (v - 0.5) * 0.1), 60 if r == 3 and f > 0 else 1, 4 if r == 3 else 2, 0.002, "gal"))
	for x in (-1.6, 0.2, 1.9):
		p.append(tube([(x, 0.078, -0.225), (x, 0.205, -0.222), (x, 0.205, 0.222), (x, 0.078, 0.225)], 0.005, "tie", 4))
	return p


def reo_cage():
	"""A pre-tied wall cage flown flat: two mats of N16 with ligatures between."""
	p = []
	for y in (0.1, 0.42):
		for i in range(11):
			x = -0.95 + i * 0.19
			p.append(tube([(x, y, -1.25), (x, y, 1.25)], 0.0125, "rebar", 6))
		for j in range(13):
			z = -1.2 + j * 0.2
			p.append(tube([(-1.02, y + 0.024, z), (1.02, y + 0.024, z)], 0.0105, "rebar", 6))
	for i in range(0, 11, 2):
		for j in range(0, 13, 2):
			x, z = -0.95 + i * 0.19, -1.2 + j * 0.2
			p.append(tube([(x + 0.05, 0.085, z), (x + 0.012, 0.09, z), (x + 0.012, 0.45, z), (x - 0.04, 0.45, z)], 0.007, "rebar", 4))
	return p


def build_all(put):
	put("PropStillage", prop_stillage(), 1.0)
	put("BrickCage", brick_cage(), 1.0)
	put("StrandCoil", strand_coil(), 1.0)
	put("DuctBundle", duct_bundle(), 0.8)
	put("ReoCage", reo_cage(), 1.0)
