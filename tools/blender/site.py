"""The site set-up (assets/site/site.glb): what makes the ground round
Riverlight read as a working 2017 Brisbane job. Sheds and their stairs, the
port-a-loos, temporary fencing and the gate, skips and bins, the materials
laydown (ply, pallets, bar, mesh), gas bottles, the genset, a lighting tower,
a water tank, the safety kit (extinguisher stand, spill kit, cones, bollards,
barrier mesh), the crib corner and the truck washout bay.

Run:  python tools/blender/site.py   (--quick leaves the paint out)

The crane's loads (props, bricks, strand, cages) are in loads.py.

Each part is a top-level node the game picks out with factory.gd's prop(),
its origin on the ground at its footprint's centre unless a note says not;
the game places them (scripts/yard.gd).
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
from kit import (box, build, cylinder, export_glb, extrude, lathe, loft, panel, plate, reset, rounded_rect,  # noqa: E402
	sphere, torus, tri_count, tube)
import loads  # noqa: E402
import paint  # noqa: E402
from line_gear import bent, rod, skin  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "site", "site.glb")

PALETTE = {
	"shed": "e8e6df", "shed_roof": "5f7f9f", "shed_trim": "9aa4ad", "glass": "5b7fa8", "steel": "afc0d2",
	"dark_steel": "6b7480", "grille": "2b2b2b", "rubber": "1d1f23", "machine": "ffc72c", "machine_dark": "e0a800",
	"orange": "ff7a1a", "loo": "2f6fd1", "loo_roof": "f4f7fa", "fence": "c9d1d8", "fence_wire": "b9c2ca", "cloth": "2e3a36",
	"fence_foot": "ff7a1a", "skip": "2f7a4a", "skip_dark": "245f3a", "rubbish": "b98a55", "ply": "c48d55",
	"ply_face": "d9a46c", "timber": "b98a55", "rebar": "8a5a3c", "tie": "2b2b2b", "red": "e5383b",
	"bottle_ox": "2b2b2b", "bottle_ac": "7a2430", "white": "f4f7fa", "genset": "4a6b8a", "lamp": "fff4c2",
	"tank": "8fa6b8", "first_aid": "2f8f6b", "cone": "ff7a1a", "band": "f4f7fa", "table": "f4f7fa",
	"chair": "2f6fd1", "esky": "e5383b", "umbrella": "ffc72c", "umbrella_b": "f4f7fa", "slurry": "6f7275",
	"wet_crust": "9b968a", "concrete": "b5b6b3", "bin_green": "2f6f3f", "bin_lid": "e5383b", "bin_yellow": "ffc72c",
	"sign": "f4f7fa", "sign_blue": "2f6fd1", "barrier": "ff7a1a", "screen": "4a689c", "screen_frame": "2c3e5c",
	"brick": "a8502f", "strand": "8d969c", "gal": "b4bbc0", "mark_white": "f4f7fa",
}


def put(name, pieces, texels=1.0):
	o = build(name, pieces, PALETTE, None, crease=35)
	o["texels"] = texels
	return o


def bar(a, b, r, mat, segs=6):
	return tube([a, b], r, mat, segs)


# ---------------------------------------------------------------- sheds

SHED_L, SHED_H, SHED_W = 12.0, 2.7, 3.0


def _wall(L, y0, y1, z, face, mat, pitch=0.2):
	"""Ribbed wall cladding along x: shallow trapezoid ribs, facing `face`."""
	n = int(round(L / pitch))
	poly = []
	for i in range(n):
		a = -L / 2 + i * L / n
		for f, d in ((0.0, 0.0), (0.62, 0.0), (0.72, 0.018), (0.90, 0.018)):
			poly.append((a + f * L / n, z + face * d))
	poly.append((L / 2, z))
	poly += [(L / 2, z - face * 0.03), (-L / 2, z - face * 0.03)]
	# (plate() cuts a side view and runs it along z: stood up, that's a wall)
	return plate(poly, -y1, -y0, mat).rot("x", math.pi / 2)


def _window(p, x, y, z, face, w=1.3, h=0.9):
	"""An aluminium slider in its frame, security bars over it, on the z wall."""
	f = face
	p.append(box(w, h, 0.02, "glass", at=(x, y, z + f * 0.018)))
	for sy in (-1, 1):
		p.append(panel(w + 0.1, 0.055, 0.06, "shed_trim", 0.006, at=(x, y + sy * h / 2, z + f * 0.025)))
	for sx in (-1, 1):
		p.append(panel(0.055, h, 0.06, "shed_trim", 0.006, at=(x + sx * w / 2, y, z + f * 0.025)))
	p.append(box(0.04, h, 0.035, "shed_trim", at=(x + 0.02, y, z + f * 0.025)))
	for k in range(5):
		p.append(rod(0.006, h, "grille", 5).move(x + (k - 2) * w / 5, y, z + f * 0.062))
	p.append(panel(w + 0.18, 0.03, 0.09, "shed_trim", 0.004, at=(x, y - h / 2 - 0.035, z + f * 0.035)))


def shed_unit():
	"""A 12 x 3 m site shed (a donga), long side along x, door side at +z:
	ribbed wall sheet between a steel floor channel and the roof's flashing."""
	p = []
	L, H, W = SHED_L, SHED_H, SHED_W
	hz, hx = W / 2, L / 2
	for face in (1, -1):
		p.append(_wall(L - 0.24, 0.2, H - 0.14, face * (hz - 0.04), face, "shed"))
	for face in (1, -1):
		w = _wall(W - 0.24, 0.2, H - 0.14, face * (hx - 0.04), face, "shed")
		p.append(w.rot("y", math.pi / 2))
	# Floor channels with fork pockets, corner posts, the roof and its flashing
	for z in (-hz + 0.04, hz - 0.04):
		p.append(panel(L, 0.17, 0.09, "dark_steel", 0.008, at=(0, 0.115, z)))
		for x in (-1.1, 1.1):
			p.append(box(0.32, 0.1, 0.094, "grille", at=(x, 0.115, z)))
	for x in (-hx + 0.04, hx - 0.04):
		p.append(panel(0.09, 0.17, W, "dark_steel", 0.008, at=(x, 0.115, 0)))
	for x in (-hx + 0.07, hx - 0.07):
		for z in (-hz + 0.07, hz - 0.07):
			p.append(panel(0.14, H - 0.05, 0.14, "shed_trim", 0.012, at=(x, H / 2, z)))
	p.append(panel(L + 0.05, 0.14, W + 0.05, "shed_trim", 0.012, at=(0, H - 0.07, 0)))
	n = 60
	p.append(skin(lambda u, v: ((u - 0.5) * L, H + 0.03 + 0.012 * math.cos(u * n * math.pi / 2) - 0.02 * abs(2 * v - 1), (v - 0.5) * (W + 0.02)),
		n, 2, 0.004, "shed_roof"))
	for x in (-hx + 0.2, hx - 0.2):
		p.append(rod(0.035, H - 0.2, "shed_trim", 8).move(x, H / 2, -hz - 0.02))     # downpipes at the back
	for face in (1, -1):
		for x in (-4.3, -1.5, 3.8):
			_window(p, x, 1.65, face * (hz - 0.02), face)
	# The door: a pressed steel leaf in its frame, a lever, a light over it, a step sign beside
	z = hz - 0.02
	p.append(panel(0.86, 2.0, 0.03, "shed_trim", 0.006, at=(1.2, 1.2, z + 0.02)))
	for sx in (-1, 1):
		p.append(panel(0.06, 2.1, 0.07, "dark_steel", 0.006, at=(1.2 + sx * 0.46, 1.22, z + 0.02)))
	p.append(panel(0.98, 0.06, 0.07, "dark_steel", 0.006, at=(1.2, 2.25, z + 0.02)))
	p.append(box(0.34, 0.45, 0.012, "glass", at=(1.2, 1.7, z + 0.04)))
	p.append(tube([(0.86, 1.15, z + 0.03), (0.86, 1.15, z + 0.085), (0.98, 1.15, z + 0.085)], 0.012, "steel", 6))
	p.append(box(0.05, 0.16, 0.012, "steel", at=(0.86, 1.13, z + 0.04)))
	p.append(panel(0.26, 0.09, 0.1, "lamp", 0.02, at=(1.2, 2.4, z + 0.06)))
	p.append(box(0.3, 0.42, 0.01, "sign", at=(1.95, 1.65, z + 0.03)))
	p.append(box(0.3, 0.1, 0.012, "sign_blue", at=(1.95, 1.81, z + 0.031)))
	# Split-system air conditioner on the end wall
	x = hx + 0.02
	p.append(panel(0.28, 0.58, 0.8, "white", 0.02, at=(x + 0.14, 1.0, 0.5)))
	p.append(cylinder(0.23, 0.012, "grille", 18).rot("z", -math.pi / 2).move(x + 0.276, 1.02, 0.42))
	for r in (0.07, 0.14, 0.21):
		p.append(torus(r, 0.005, "white", 16, 4).rot("z", math.pi / 2).move(x + 0.292, 1.02, 0.42))
	for dz in (0.2, 0.8):
		p.append(box(0.34, 0.03, 0.03, "dark_steel", at=(x + 0.14, 0.69, dz)))
	p.append(tube([(x + 0.05, 0.85, 0.12), (x + 0.03, 0.9, 0.0), (x + 0.03, 2.2, 0.0)], 0.022, "white", 6))
	put("ShedUnit", p, 1.3)


def shed_stair():
	"""The stair tower up to the second shed: two flights to a landing at 2.7
	m, rails round it. Origin at the foot of the tower's centre; the top
	landing reaches out to +z where the upper walkway starts."""
	p = []
	# Scaffold-tube posts on base plates, tied and braced
	for x in (-1.4, 1.4):
		for z in (-0.6, 0.6):
			p.append(rod(0.034, 3.8, "gal", 8).move(x, 1.9, z))
			p.append(box(0.16, 0.012, 0.16, "gal", at=(x, 0.006, z)))
			for y in (1.35, 2.7):
				p.append(rod(0.05, 0.07, "dark_steel", 8).move(x, y, z))
	p.append(bar((-1.4, 0.12, -0.6), (-1.4, 1.25, 0.6), 0.02, "gal"))
	p.append(bar((1.4, 0.2, 0.6), (1.4, 2.6, -0.6), 0.02, "gal"))

	def deck(x, y):
		for z in (-0.57, 0.57):
			p.append(panel(1.0, 0.1, 0.05, "gal", 0.006, at=(x, y - 0.03, z)))
		for k in range(12):
			p.append(box(0.06, 0.03, 1.1, "dark_steel", at=(x - 0.46 + k * 0.0836, y + 0.012, 0)))
	deck(-0.9, 1.35)
	deck(0.9, SHED_H)

	def flight(x0, y0, x1, y1, z):
		# two channel stringers and eight grated treads with a yellow nosing
		dx, dy = x1 - x0, y1 - y0
		ang = math.atan2(dy, dx)
		ln = math.hypot(dx, dy)
		for s in (-1, 1):
			st = panel(ln, 0.17, 0.035, "gal", 0.006).rot("z", ang)
			p.append(st.move((x0 + x1) / 2, (y0 + y1) / 2, z + s * 0.27))
		for i in range(8):
			t = (i + 0.5) / 8
			x, y = x0 + dx * t, y0 + dy * t + 0.03
			p.append(panel(0.25, 0.032, 0.52, "dark_steel", 0.005, at=(x, y, z)))
			p.append(box(0.03, 0.036, 0.52, "machine", at=(x - math.copysign(0.115, dx), y + 0.001, z)))
	flight(1.3, 0.05, -0.45, 1.33, -0.3)
	flight(-1.3 + 0.85, 1.38, 0.45, SHED_H - 0.02, 0.3)

	def rail(pts):
		for lift in (0.0, -0.48):
			p.append(tube([(x, y + lift, z) for x, y, z in pts], 0.021, "gal", 8))
	rail([(1.35, 1.05, -0.6), (-0.42, 2.38, -0.6), (-1.4, 2.4, -0.6), (-1.4, 2.4, 0.6), (-0.45, 2.42, 0.6), (0.45, 3.72, 0.6)])
	rail([(0.4, 3.7, -0.6), (1.4, 3.7, -0.6), (1.4, 3.7, 0.6)])
	for x, y, z in ((0.45, 1.05, -0.6), (-0.42, 1.88, -0.6), (0.42, 3.2, 0.6), (0.4, 3.2, -0.6)):
		p.append(rod(0.02, 1.0, "gal", 6).move(x, y, z))
	put("ShedStair", p, 0.8)


def shed_walkway():
	"""The upper-level walkway along a shed's door side (+z), 12 m: grated
	planks in a channel frame, a kickboard, two rails, brackets under."""
	L = SHED_L
	p = []
	for z in (0.03, 1.07):
		p.append(panel(L, 0.12, 0.05, "gal", 0.006, at=(0, -0.02, z)))
	for k in range(4):
		p.append(panel(L, 0.035, 0.235, "dark_steel", 0.006, at=(0, 0.02, 0.17 + k * 0.25)))
	p.append(panel(L, 0.15, 0.012, "machine", 0.002, at=(0, 0.12, 1.085)))
	for x in [-6 + i * 1.5 for i in range(9)]:
		x = max(-5.96, min(5.96, x))
		p.append(rod(0.021, 1.08, "gal", 8).move(x, 0.54, 1.07))
	for y in (0.56, 1.07):
		p.append(bar((-6, y, 1.07), (6, y, 1.07), 0.021, "gal", 8))
	for x in [-5.9 + i * 2.95 for i in range(5)]:
		p.append(panel(0.06, 0.09, 1.08, "gal", 0.006, at=(x, -0.1, 0.55)))
		p.append(bar((x, -0.62, 0.05), (x, -0.12, 0.85), 0.018, "gal"))
	put("ShedWalkway", p, 0.8)


def porta_loo():
	"""A moulded plastic hire toilet: ribbed panels between corner mouldings,
	a white see-through dome of a roof, louvres, its vent pipe and skids."""
	p = []
	for z in (-0.42, 0.42):
		p.append(panel(1.16, 0.1, 0.12, "grille", 0.015, at=(0, 0.05, z)))
	p.append(panel(1.14, 0.07, 1.18, "grille", 0.02, at=(0, 0.13, 0)))
	for sx in (-1, 1):
		for sz in (-1, 1):
			p.append(panel(0.12, 2.0, 0.12, "loo", 0.03, at=(sx * 0.5, 1.16, sz * 0.52)))
	for f in (1, -1):                                       # ribbed sides
		w = _wall(0.94, 0.17, 2.12, f * 0.51, f, "loo", 0.13)
		p.append(w.rot("y", math.pi / 2))
	p.append(_wall(0.9, 0.17, 2.12, -0.53, -1, "loo", 0.13))
	for f in (1, -1):
		for k in range(4):
			p.append(box(0.012, 0.022, 0.6, "grille", at=(f * 0.535, 1.88 + k * 0.045, 0)))
	# The door: a frame, a sunk panel with ribs, the lock's red dial, hinges, a pull
	p.append(panel(0.9, 0.1, 0.1, "loo", 0.015, at=(0, 2.1, 0.53)))
	p.append(panel(0.8, 1.84, 0.045, "loo", 0.015, at=(0, 1.12, 0.565)))
	for y in (0.68, 1.55):
		p.append(panel(0.58, 0.66, 0.02, "loo", 0.02, at=(0, y, 0.592)))
	p.append(panel(0.11, 0.17, 0.035, "grille", 0.012, at=(0.31, 1.12, 0.6)))
	p.append(cylinder(0.028, 0.012, "red", 12).rot("x", math.pi / 2).move(0.31, 1.15, 0.616))
	for y in (0.4, 1.12, 1.85):
		p.append(rod(0.018, 0.12, "steel", 8).move(-0.41, y, 0.58))
	p.append(box(0.2, 0.2, 0.008, "white", at=(0, 1.72, 0.604)))
	# The roof
	def dome(u, v):
		a, b = 2 * u - 1, 2 * v - 1
		return (a * 0.61, 2.2 + 0.17 * (1 - a ** 4) * (1 - b ** 4), b * 0.64)
	p.append(skin(dome, 10, 10, 0.02, "loo_roof"))
	p.append(panel(1.2, 0.06, 1.26, "loo_roof", 0.02, at=(0, 2.18, 0)))
	p.append(rod(0.045, 0.5, "grille", 10).move(-0.36, 2.42, -0.4))
	p.append(rod(0.06, 0.05, "grille", 10, 0.01).move(-0.36, 2.68, -0.4))
	put("PortaLoo", p, 1.5)


# ---------------------------------------------------------------- fencing

FENCE_W, FENCE_H = 2.4, 2.1


def _fence_frame(p, x0):
	hw = FENCE_W * 0.5 - 0.03
	r = 0.019
	for x in (-hw, hw):
		p.append(bar((x0 + x, 0.06, 0), (x0 + x, FENCE_H, 0), r, "gal", 8))
	for y in (0.17, FENCE_H - 0.01):
		p.append(bar((x0 - hw, y, 0), (x0 + hw, y, 0), r, "gal", 8))


def _fence_feet(p, x0):
	"""The concrete-filled plastic block under each joint, and the coupler up top."""
	for x in (-FENCE_W * 0.5, FENCE_W * 0.5):
		f = loft([(0.0, x0 + x - 0.3, x0 + x + 0.3, 0.115), (0.03, x0 + x - 0.3, x0 + x + 0.3, 0.115),
			(0.12, x0 + x - 0.265, x0 + x + 0.265, 0.085), (0.13, x0 + x - 0.25, x0 + x + 0.25, 0.07)], "fence_foot", cap_top=True)
		p.append(f)
		for k in (-1, 1):
			p.append(box(0.1, 0.01, 0.06, "grille", at=(x0 + x + k * 0.17, 0.127, 0)))
	x = x0 + FENCE_W * 0.5
	p.append(panel(0.13, 0.035, 0.06, "dark_steel", 0.006, at=(x, 1.75, 0)))
	p.append(rod(0.009, 0.08, "steel", 6).move(x, 1.76, 0.03))


def _mesh_panel(p, x0):
	"""Temporary fence panel: a wire mesh you can see through, on its feet."""
	_fence_frame(p, x0)
	n = 26
	lo, hi = 0.17, FENCE_H - 0.01
	for i in range(1, n):
		x = -FENCE_W * 0.5 + FENCE_W * i / n
		p.append(box(0.006, hi - lo, 0.006, "fence_wire", at=(x0 + x, (lo + hi) * 0.5, 0)))
	for k in range(1, 8):
		p.append(box(FENCE_W - 0.06, 0.006, 0.006, "fence_wire", at=(x0, lo + (hi - lo) * k / 8, 0.006)))
	_fence_feet(p, x0)


def _cloth_panel(p, x0, banner=False):
	"""The same panel faced with dark shade cloth, tied on and pulling between
	its eyelets (the far sides of the site), or with a banner across it."""
	_fence_frame(p, x0)
	w = FENCE_W - 0.05

	def cloth(u, v):
		pull = 0.03 * abs(math.sin(v * math.pi * 5)) * (1.0 if u > 0.97 or u < 0.03 else 0.0)
		wave = 0.012 * math.sin(u * 17 + v * 5) + 0.010 * math.sin(v * 13 - u * 6)
		sag = 0.018 * abs(math.sin(u * math.pi * 6)) * v
		return (x0 + (u - 0.5) * (w - pull), 0.2 + v * (FENCE_H - 0.24) - sag, 0.03 + wave * math.sin(math.pi * u) ** 0.5)
	p.append(skin(cloth, 12, 5, 0.006, "cloth"))
	for k in range(7):
		p.append(torus(0.026, 0.004, "white", 6, 3).rot("z", math.pi / 2).move(x0 - w / 2 + 0.05 + k * (w - 0.1) / 6, FENCE_H - 0.02, 0.01))
	if banner:
		def sheet(u, v, wide=FENCE_W - 0.2, y0=0.85, h=0.9, off=0.0):
			return (x0 + (u - 0.5) * wide, y0 + v * h - 0.012 * abs(math.sin(u * math.pi * 4)), 0.055 + off + 0.012 * math.sin(u * 9 + 1) * math.sin(v * 3))
		p.append(skin(sheet, 10, 3, 0.006, "white"))
		p.append(skin(lambda u, v: sheet(u, 0.55 + v * 0.25, FENCE_W - 0.4, off=0.006), 14, 2, 0.005, "sign_blue"))
		p.append(skin(lambda u, v: sheet(u, 0.22 + v * 0.13, FENCE_W - 0.9, off=0.006), 14, 1, 0.005, "grille"))
	_fence_feet(p, x0)


def fences():
	"""One panel of each, and runs of five (12 m) so a long fence is a few
	meshes, not dozens. A run's origin is its middle."""
	for name, fn in (("FencePanel", _mesh_panel), ("FenceCloth", _cloth_panel),
			("FenceBanner", lambda p, x0: _cloth_panel(p, x0, True))):
		p = []
		fn(p, 0.0)
		put(name, p)
		p = []
		for i in range(5):
			fn(p, (i - 2) * FENCE_W)
		put(name + "Run", p, 0.45)


def _pictogram(kind, x, y, face):
	"""One white-on-blue mandatory PPE symbol on the sign's `face` (+1/-1 z)."""
	z = face * 0.025
	p = [cylinder(0.105, 0.012, "sign_blue", 20).rot("x", math.pi / 2).move(x, y, z - face * 0.006)]
	zz = face * 0.034
	if kind == "hat":
		# a hard hat: dome and brim
		p.append(sphere(0.05, "white", 10, 5, at=(x, y - 0.02, zz), s=(1.0, 0.85, 0.15)).cull(lambda c: c.y < y - 0.02))
		p.append(box(0.13, 0.016, 0.01, "white", at=(x, y - 0.022, zz)))
	elif kind == "vest":
		# a hi-vis vest: body, neck V, a reflective band
		p.append(box(0.1, 0.12, 0.01, "white", at=(x, y - 0.005, zz)))
		p.append(box(0.04, 0.04, 0.012, "sign_blue", at=(x, y + 0.04, zz + face * 0.001)))
		p.append(box(0.1, 0.012, 0.012, "sign_blue", at=(x, y - 0.03, zz + face * 0.001)))
	elif kind == "boot":
		# a safety boot side on
		p.append(box(0.05, 0.09, 0.01, "white", at=(x - 0.02, y + 0.015, zz)))
		p.append(box(0.11, 0.035, 0.01, "white", at=(x + 0.008, y - 0.045, zz)))
	else:
		# safety glasses: two lenses and a bridge
		for sx in (-1, 1):
			p.append(cylinder(0.03, 0.01, "white", 12).rot("x", math.pi / 2).move(x + sx * 0.04, y, zz))
		p.append(box(0.03, 0.01, 0.01, "white", at=(x, y + 0.012, zz)))
	return p


def ppe_sign():
	"""The mandatory PPE sign at the gate: a blue band over four blue circles
	(hard hat, hi-vis, boots, glasses), the same both sides, on a post."""
	p = [panel(0.9, 0.72, 0.04, "sign", 0.01, at=(0, 1.78, 0))]
	for face in (1, -1):
		p.append(box(0.9, 0.14, 0.005, "sign_blue", at=(0, 2.07, face * 0.022)))
		# the band's "words": three white bars
		ws = (0.3, 0.16, 0.22)
		for i, w in enumerate(ws):
			p.append(box(w, 0.03, 0.004, "white", at=(-0.38 + sum(ws[:i]) + i * 0.04 + w / 2, 2.07, face * 0.026)))
		for i, kind in enumerate(("hat", "vest", "boot", "glasses")):
			x = -0.315 + i * 0.21
			p += _pictogram(kind, x, 1.78, face)
		# a line of "small print" under the symbols
		p.append(box(0.6, 0.025, 0.004, "sign_blue", at=(0, 1.58, face * 0.023)))
	p.append(bar((0, 0, -0.04), (0, 1.5, -0.04), 0.03, "steel"))
	p.append(box(0.4, 0.1, 0.3, "fence_foot", bevel=0.02, at=(0, 0.05, -0.04)))
	put("PPESign", p, 1.5)


# ---------------------------------------------------------------- bins and laydown

def skip_bin():
	"""A 6 m³ marrel skip with builder's rubbish in it; long side along x.
	Ends sloped, folded rim, pressed ribs, four lifting trunnions."""
	p = []
	hz = 0.86
	out = [(-1.28, 0.1), (1.28, 0.1), (1.84, 1.25), (-1.84, 1.25)]
	for s in (-1, 1):
		p.append(plate(out, s * hz - 0.012, s * hz + 0.012, "skip"))
		for x in (-0.95, -0.32, 0.32, 0.95):
			p.append(panel(0.09, 1.08, 0.05, "skip_dark", 0.01, at=(x, 0.67, s * (hz + 0.03))))
		p.append(panel(3.72, 0.09, 0.09, "skip", 0.012, at=(0, 1.27, s * (hz + 0.02))))
		for x in (-1.45, 1.45):
			p.append(rod(0.05, 0.13, "dark_steel", 12).rot("x", math.pi / 2).move(x, 1.0, s * (hz + 0.08)))
			p.append(rod(0.085, 0.02, "dark_steel", 14).rot("x", math.pi / 2).move(x, 1.0, s * (hz + 0.145)))
			p.append(panel(0.26, 0.26, 0.02, "skip_dark", 0.004, at=(x, 1.0, s * (hz + 0.02))))
	L = math.hypot(0.56, 1.15)
	for s in (-1, 1):
		e = panel(0.024, L, hz * 2, "skip", 0.004).rot("z", -s * math.atan2(0.56, 1.15))
		p.append(e.move(s * 1.56, 0.675, 0))
		p.append(panel(0.09, 0.09, hz * 2 + 0.12, "skip", 0.012, at=(s * 1.86, 1.27, 0)))
		for z in (-0.4, 0.4):
			r = panel(0.05, L * 0.94, 0.08, "skip_dark", 0.01).rot("z", -s * math.atan2(0.56, 1.15))
			p.append(r.move(s * 1.59, 0.67, z))
	p.append(box(2.56, 0.024, hz * 2, "skip_dark", at=(0, 0.1, 0)))
	for z in (-0.6, 0.6):
		p.append(panel(2.5, 0.1, 0.1, "skip_dark", 0.012, at=(0, 0.05, z)))
	p.append(box(0.62, 0.3, 0.006, "white", at=(0, 0.75, hz + 0.017)))
	p.append(box(0.5, 0.07, 0.008, "skip_dark", at=(0, 0.79, hz + 0.019)))
	# The rubbish: a lumpy heap with offcuts, ply, a broken pallet, plasterboard, bricks and a bag on it
	rng = random.Random(3)
	bumps = [(rng.uniform(-1.5, 1.5), rng.uniform(-0.7, 0.7), rng.uniform(0.05, 0.22)) for _ in range(16)]

	def heap(u, v):
		x, z = (u - 0.5) * 3.3, (v - 0.5) * hz * 1.96
		return (x, 0.92 + sum(h * math.exp(-((x - a) ** 2 + (z - b) ** 2) / 0.10) for a, b, h in bumps), z)
	p.append(skin(heap, 18, 10, 0.02, "rubbish"))

	def throw(pc, x, z, up=0.05):
		u, v = x / 3.3 + 0.5, z / (hz * 1.96) + 0.5
		pc.rot("x", rng.uniform(-0.35, 0.35)).rot("y", rng.uniform(0, 3.1)).rot("z", rng.uniform(-0.2, 0.2))
		p.append(pc.move(x, heap(u, v)[1] + up, z))
	for _ in range(9):
		throw(box(rng.uniform(0.6, 1.4), 0.045, 0.09, "timber"), rng.uniform(-1.2, 1.2), rng.uniform(-0.45, 0.45), 0.08)
	for _ in range(4):
		throw(box(rng.uniform(0.4, 0.9), 0.018, rng.uniform(0.3, 0.5), "ply_face"), rng.uniform(-1.1, 1.1), rng.uniform(-0.4, 0.4), 0.06)
	for _ in range(5):
		throw(box(rng.uniform(0.3, 0.6), 0.013, 0.3, "white"), rng.uniform(-1.2, 1.2), rng.uniform(-0.45, 0.45), 0.05)
	for _ in range(12):
		throw(box(0.23, 0.076, 0.11, "brick"), rng.uniform(-1.3, 1.3), rng.uniform(-0.6, 0.6), 0.02)
	for _ in range(5):
		throw(sphere(0.12, "concrete", 6, 4, s=(1.2, 0.7, 0.9)), rng.uniform(-1.2, 1.2), rng.uniform(-0.6, 0.6), 0.0)
	bag = sphere(0.27, "grille", 14, 9, s=(1.1, 0.8, 0.9))
	bag.warp(lambda v: (v.x * (1 + 0.1 * math.sin(v.z * 25)), v.y * (1 + 0.12 * math.sin(v.x * 21)), v.z))
	p.append(bag.move(-0.85, 1.2, 0.25))
	put("SkipBin", p, 1.3)


def wheelie_bin(name, lid, body="bin_green", label=None):
	"""A 240 litre wheelie bin, front at +z: a tapered body with its comb rim,
	a domed lid hinged on the handle bar, two wheels at the back."""
	p = []

	def ring(y, w, z0, z1):
		return [(x, y, z) for x, z in rounded_rect(w, z1 - z0, 0.05, 2, 0, (z0 + z1) / 2)]
	rows = [ring(0.05, 0.44, -0.24, 0.22), ring(0.1, 0.46, -0.27, 0.25), ring(0.9, 0.555, -0.31, 0.33), ring(0.905, 0.60, -0.34, 0.37),
		ring(0.97, 0.60, -0.34, 0.37)]
	b = box(1, 1, 1, body)
	b.bm.clear()
	vs = [[b.bm.verts.new(q) for q in r] for r in rows]
	n = len(vs[0])
	for r0, r1 in zip(vs, vs[1:]):
		for i in range(n):
			b.bm.faces.new((r0[i], r0[(i + 1) % n], r1[(i + 1) % n], r1[i]))
	b.bm.faces.new(vs[0])
	b.bm.faces.new(vs[-1][::-1])
	p.append(b)

	def dome(u, v):
		a, c = 2 * u - 1, 2 * v - 1
		return (a * 0.31, 0.985 + 0.055 * (1 - a ** 6) * (1 - c ** 6) + 0.02 * (1 - v), -0.35 + v * 0.76)
	p.append(skin(dome, 8, 8, 0.012, lid))
	p.append(panel(0.62, 0.05, 0.02, lid, 0.006, at=(0, 0.965, 0.405)))
	p.append(bar((-0.27, 1.0, -0.4), (0.27, 1.0, -0.4), 0.016, body, 8))
	for x in (-0.24, 0.0, 0.24):
		p.append(box(0.05, 0.05, 0.09, body, at=(x, 0.99, -0.365)))
	p.append(bar((-0.27, 0.1, -0.29), (0.27, 0.1, -0.29), 0.011, "steel", 6))
	for s in (-1, 1):
		p.append(rod(0.1, 0.05, "rubber", 16, 0.012).rot("z", math.pi / 2).move(s * 0.265, 0.1, -0.29))
		p.append(rod(0.055, 0.056, "dark_steel", 12).rot("z", math.pi / 2).move(s * 0.265, 0.1, -0.29))
	for x in (-0.12, 0.12):
		p.append(box(0.02, 0.6, 0.012, body, at=(x, 0.5, 0.296)).warp(lambda v: (v.x, v.y, v.z + (v.y - 0.5) * 0.1)))
	if label:
		p.append(box(0.34, 0.26, 0.01, label, at=(0, 0.62, 0.312)).warp(lambda v: (v.x, v.y, v.z + (v.y - 0.62) * 0.1)))
		p.append(box(0.28, 0.06, 0.012, "white", at=(0, 0.67, 0.318)))
	put(name, p, 2.0)


def pallet():
	"""A hardwood pallet, 1.2 x 1.15: three bearers, gapped boards both sides."""
	put("Pallet", loads.pallet_pieces(), 1.5)


def ply_stack():
	"""A pack of 17 mm formply on bearers: 2.4 x 1.2 sheets, the dark film on
	the faces, the edges sealed, a couple slid out, two steel straps."""
	p = []
	rng = random.Random(8)
	for x in (-0.9, 0.0, 0.9):
		p.append(panel(0.095, 0.095, 1.25, "timber", 0.004, at=(x, 0.0475, 0)))
	n = 20
	for i in range(n):
		dx, dz = rng.uniform(-0.008, 0.008), rng.uniform(-0.006, 0.006)
		if i in (n - 2, n - 6):
			dx += 0.03
		s = box(2.4, 0.0285, 1.2, "ply", at=(dx, 0.111 + i * 0.0303, dz))
		s.paint("ply_face", lambda c, y=0.111 + i * 0.0303: c.y > y + 0.01)
		p.append(s)
	top = box(2.4, 0.0285, 1.2, "ply").paint("ply_face", lambda c: c.y > 0.01)
	p.append(top.rot("y", 0.035).move(0.03, 0.111 + n * 0.0303, 0.01))
	h = n * 0.0303
	for x in (-0.6, 0.6):
		for z in (-0.609, 0.609):
			p.append(box(0.02, h + 0.02, 0.003, "tie", at=(x, 0.1 + h / 2, z)))
	put("PlyStack", p, 1.1)


def bar_bundle():
	"""A bundle of 6 m N16 bar on dunnage, wire-tied in three places, the
	mill's tag on one end."""
	p = []
	rng = random.Random(5)
	for x in (-2.2, 0.0, 2.2):
		p.append(panel(0.095, 0.095, 0.6, "timber", 0.004, at=(x, 0.0475, 0)))
	for row, n in ((0, 7), (1, 6), (2, 5), (3, 3)):
		for i in range(n):
			z = (i - (n - 1) * 0.5) * 0.034
			y = 0.111 + row * 0.029
			a, b = rng.uniform(0, 0.09), rng.uniform(0, 0.09)
			pts = [(-3.0 + a, y, z), (-1.0, y + rng.uniform(-0.002, 0.003), z + rng.uniform(-0.004, 0.004)), (1.0, y, z + rng.uniform(-0.004, 0.004)),
				(3.0 - b, y, z)]
			p.append(tube(pts, 0.0155, "rebar", 6))
	for x in (-1.8, 0.2, 2.1):
		for q in (0.0, 0.03):
			p.append(torus(0.128, 0.004, "tie", 12, 4).rot("z", math.pi / 2).scale(1, 0.56, 1).move(x + q, 0.152, 0))
		p.append(tube([(x + 0.015, 0.22, 0.02), (x + 0.03, 0.25, 0.03)], 0.004, "tie", 4))
	p.append(box(0.002, 0.08, 0.05, "bin_yellow", at=(-2.94, 0.2, 0.09)))
	put("BarBundle", p)


def mesh_stack():
	"""Reinforcing mesh sheets (6 x 2.4) stacked on dunnage."""
	p = []
	for x in (-2.0, 0.0, 2.0):
		p.append(box(0.1, 0.1, 2.5, "timber", at=(x, 0.05, 0)))
	for k in range(4):
		y = 0.12 + k * 0.03
		for i in range(13):
			z = -1.2 + i * 0.2
			p.append(box(6.0, 0.01, 0.012, "rebar", at=(0, y, z)))
		for i in range(31):
			x = -3.0 + i * 0.2
			p.append(box(0.012, 0.01, 2.4, "rebar", at=(x, y + 0.012, 0)))
	put("MeshStack", p)


def gas_cage():
	"""Gas bottles chained upright in a mesh cage with a roof: oxygen (black,
	white shoulder) and acetylene (maroon), the standard colours."""
	p = []
	M = "machine_dark"
	for x in (-0.77, 0.77):
		for z in (-0.42, 0.42):
			p.append(panel(0.05, 1.95, 0.05, M, 0.006, at=(x, 0.98, z)))
	for y in (0.09, 1.0, 1.9):
		for z in (-0.42, 0.42):
			p.append(panel(1.5, 0.035, 0.035, M, 0.004, at=(0, y, z)))
		for x in (-0.77, 0.77):
			p.append(panel(0.035, 0.035, 0.8, M, 0.004, at=(x, y, 0)))
	p.append(skin(lambda u, v: ((u - 0.5) * 1.72, 1.99 + 0.008 * math.cos(u * 40 * math.pi / 2) + 0.05 * v, (v - 0.5) * 1.02), 40, 1, 0.004, "gal"))
	p.append(panel(1.56, 0.03, 0.88, "dark_steel", 0.004, at=(0, 0.05, 0)))
	for z in (-0.42, 0.42):
		for k in range(1, 20):
			p.append(box(0.006, 1.8, 0.006, M, at=(-0.77 + k * 0.077, 1.0, z)))
		for k in range(1, 9):
			if k != 4:
				p.append(box(1.5, 0.006, 0.006, M, at=(0, 0.09 + k * 0.2, z)))
	p.append(panel(0.04, 1.8, 0.04, M, 0.004, at=(0, 1.0, 0.43)))
	p.append(panel(0.05, 0.08, 0.05, "steel", 0.008, at=(0.05, 1.0, 0.46)))
	for x, m, cap in ((-0.52, "bottle_ox", "white"), (-0.19, "bottle_ox", "white"), (0.19, "bottle_ac", "bottle_ac"), (0.52, "bottle_ac", "bottle_ac")):
		for z in (-0.18, 0.12):
			b = lathe([(0.0, 0.07), (0.105, 0.07), (0.115, 0.085), (0.115, 1.16)], 16, m, cap_top=False)
			p.append(b.move(x, 0, z))
			t = lathe([(0.115, 1.16), (0.112, 1.23), (0.09, 1.31), (0.045, 1.37), (0.036, 1.40), (0.0, 1.40)], 16, cap, cap_bottom=False)
			p.append(t.move(x, 0, z))
			p.append(lathe([(0.0, 1.40), (0.022, 1.40), (0.022, 1.46), (0.03, 1.465), (0.03, 1.49), (0.0, 1.49)], 10, "brass").move(x, 0, z))
			p.append(tube([(x, 1.44, z), (x, 1.44, z + 0.045)], 0.012, "brass", 6))
	pts = [(-0.75 + k * 0.1, 0.92 - 0.02 * abs(math.sin(k * 1.4)), 0.26) for k in range(16)]
	p.append(tube(pts, 0.009, "dark_steel", 5))
	p.append(panel(0.44, 0.3, 0.012, "sign", 0.004, at=(-0.42, 1.55, 0.445)))
	p.append(box(0.44, 0.1, 0.014, "red", at=(-0.42, 1.65, 0.446)))
	p.append(panel(0.24, 0.24, 0.012, "red", 0.004).rot("z", math.pi / 4).move(0.4, 1.55, 0.446))
	put("GasCage", p)


def genset():
	"""A hire diesel generator in its quiet box: doors with lift latches,
	louvres each end, the control window, a lifting bail, skids you can fork."""
	p = [panel(2.2, 1.28, 1.0, "genset", 0.05, at=(0, 0.88, 0))]
	p.append(panel(2.26, 0.05, 1.06, "genset", 0.015, at=(0, 1.52, 0)))
	for z in (-0.44, 0.44):
		p.append(panel(2.36, 0.2, 0.12, "dark_steel", 0.01, at=(0, 0.13, z)))
		for x in (-0.45, 0.45):
			p.append(box(0.24, 0.1, 0.124, "grille", at=(x, 0.13, z)))
	for x in (-1.12, 1.12):
		p.append(panel(0.1, 0.16, 1.0, "dark_steel", 0.01, at=(x, 0.13, 0)))
	for f in (1, -1):
		for x in (-0.7, 0.02, 0.74):
			p.append(panel(0.68, 1.08, 0.025, "genset", 0.01, at=(x, 0.88, f * 0.508)))
			if not (f > 0 and x < -0.5):
				for k in range(7):
					p.append(box(0.44, 0.03, 0.03, "grille", at=(x, 0.52 + k * 0.055, f * 0.516)).rot("x", 0.0))
			p.append(panel(0.035, 0.14, 0.03, "grille", 0.006, at=(x + 0.27, 1.0, f * 0.527)))
			for y in (0.5, 1.25):
				p.append(rod(0.012, 0.09, "dark_steel", 6).move(x - 0.345, y, f * 0.523))
	for s in (-1, 1):
		p.append(box(0.012, 0.8, 0.78, "grille", at=(s * 1.103, 0.92, 0)))
		for k in range(10):
			p.append(box(0.04, 0.014, 0.8, "genset", at=(s * 1.115, 0.55 + k * 0.082, 0)).rot("z", 0.0))
	# control panel, sockets, stop button
	p.append(panel(0.42, 0.34, 0.02, "grille", 0.008, at=(-0.7, 1.12, 0.522)))
	p.append(box(0.16, 0.1, 0.006, "glass", at=(-0.78, 1.18, 0.534)))
	p.append(cylinder(0.025, 0.02, "red", 10).rot("x", math.pi / 2).move(-0.58, 1.18, 0.53))
	for k in range(3):
		p.append(panel(0.1, 0.12, 0.05, "orange", 0.012, at=(-0.84 + k * 0.14, 0.72, 0.53)))
	p.append(box(0.5, 0.2, 0.004, "white", at=(0.38, 1.24, 0.524)))
	p.append(box(0.4, 0.05, 0.006, "sign_blue", at=(0.38, 1.27, 0.525)))
	# on top: the bail, the exhaust with its flap, the filler
	p.append(bent([(-0.12, 1.54, 0), (-0.12, 1.66, 0), (0.12, 1.66, 0), (0.12, 1.54, 0)], 0.02, "steel", 8, 0.05))
	p.append(rod(0.04, 0.2, "dark_steel", 12).move(0.82, 1.62, -0.28))
	p.append(cylinder(0.05, 0.008, "dark_steel", 12).rot("z", 0.5).move(0.82, 1.735, -0.28))
	p.append(rod(0.055, 0.035, "bin_yellow", 14, 0.008).move(-0.85, 1.56, 0.3))
	put("Genset", p, 1.1)


def light_tower():
	"""A towable lighting tower, mast up, four lamps pointing at the slab (-z):
	an engine box on a single axle, four screw jacks out, a telescopic mast."""
	p = [panel(1.9, 0.85, 1.05, "machine", 0.05, at=(0.15, 0.98, 0))]
	for f in (1, -1):
		p.append(panel(1.0, 0.66, 0.02, "machine", 0.01, at=(0.3, 1.0, f * 0.53)))
		for k in range(6):
			p.append(box(0.5, 0.025, 0.02, "grille", at=(0.42, 0.78 + k * 0.055, f * 0.542)))
		p.append(panel(0.04, 0.12, 0.03, "grille", 0.006, at=(-0.12, 1.02, f * 0.545)))
	p.append(box(0.012, 0.55, 0.7, "grille", at=(1.103, 1.0, 0)))
	for z in (-0.38, 0.38):
		p.append(panel(2.6, 0.1, 0.07, "dark_steel", 0.008, at=(0, 0.5, z)))
	for x in (-1.25, 0.1, 1.25):
		p.append(panel(0.07, 0.1, 0.8, "dark_steel", 0.008, at=(x, 0.5, 0)))
	# drawbar with its coupling and jockey wheel
	for z in (-0.38, 0.38):
		p.append(bar((1.2, 0.5, z), (2.15, 0.5, 0), 0.035, "dark_steel", 8))
	p.append(panel(0.32, 0.09, 0.1, "dark_steel", 0.015, at=(2.28, 0.51, 0)))
	p.append(rod(0.028, 0.75, "gal", 8).move(1.95, 0.5, 0.12))
	p.append(rod(0.1, 0.05, "rubber", 14, 0.012).rot("x", math.pi / 2).move(1.95, 0.1, 0.12))
	# wheels and guards
	for s in (-1, 1):
		w = lathe([(0.0, -0.05), (0.17, -0.06), (0.19, -0.085), (0.28, -0.085), (0.305, -0.06), (0.305, 0.06), (0.28, 0.085), (0.19, 0.085),
			(0.17, 0.06), (0.0, 0.05)], 20, "rubber")
		w.paint("steel", lambda c: math.hypot(c.x, c.z) < 0.175)
		p.append(w.rot("x", math.pi / 2).move(0.1, 0.305, s * 0.68))
		g = [(0.1 + 0.37 * math.cos(a), 0.32 + 0.37 * math.sin(a)) for a in [math.pi * k / 10 for k in range(11)]]
		g += [(x + (0.1 - x) * 0.05, y - 0.02) for x, y in reversed(g)]
		p.append(plate(g, s * 0.68 - 0.12, s * 0.68 + 0.12, "grille"))
	# outriggers: a sliding arm, a screw jack with a handle, a foot
	for x in (-1.15, 1.05):
		for s in (-1, 1):
			p.append(panel(0.06, 0.06, 0.62, "machine_dark", 0.006, at=(x, 0.5, s * 0.68)))
			p.append(rod(0.028, 0.62, "gal", 8).move(x, 0.36, s * 0.98))
			p.append(rod(0.045, 0.3, "machine_dark", 8).move(x, 0.52, s * 0.98))
			p.append(cylinder(0.1, 0.03, "gal", 12, at=(x, 0.0, s * 0.98)))
			p.append(tube([(x, 0.7, s * 0.98), (x + 0.12, 0.7, s * 0.98), (x + 0.12, 0.76, s * 0.98)], 0.01, "grille", 5))
	# the mast: four square sections, each inside the last, its winch and cable
	x, y0 = -0.95, 0.5
	for i, (w, top) in enumerate(((0.19, 2.6), (0.155, 4.6), (0.12, 6.5), (0.088, 8.35))):
		lo = y0 if i == 0 else (2.5, 4.5, 6.4)[i - 1]
		p.append(panel(w, top - lo, w, "gal", 0.008, at=(x, (top + lo) / 2, 0)))
		if i < 3:
			p.append(panel(w + 0.04, 0.09, w + 0.04, "dark_steel", 0.008, at=(x, top - 0.05, 0)))
	p.append(rod(0.07, 0.12, "dark_steel", 12).rot("x", math.pi / 2).move(x - 0.17, 1.35, 0))
	p.append(tube([(x - 0.17, 1.35, 0.06), (x - 0.17, 1.35, 0.14), (x - 0.17, 1.55, 0.14), (x - 0.17, 1.55, 0.22)], 0.011, "grille", 5))
	coil = []
	for k in range(90):
		a = k * 0.55
		coil.append((x + 0.15 + 0.055 * math.cos(a), 1.6 + k * 0.074, 0.055 * math.sin(a)))
	p.append(tube(coil, 0.008, "grille", 4))
	p.append(panel(0.07, 0.07, 1.9, "gal", 0.008, at=(x, 8.38, 0)))
	for z in (-0.75, -0.25, 0.25, 0.75):
		h = [panel(0.42, 0.34, 0.07, "dark_steel", 0.012), box(0.37, 0.29, 0.012, "lamp", at=(0, 0, -0.037))]
		for k in range(7):
			h.append(box(0.012, 0.26, 0.05, "dark_steel", at=(-0.15 + k * 0.05, 0, 0.055)))
		h.append(tube([(-0.23, 0, 0), (-0.23, -0.2, 0.0), (0.23, -0.2, 0.0), (0.23, 0, 0)], 0.012, "gal", 6))
		for q in h:
			p.append(q.rot("x", -0.35).move(x, 8.62, z))
	put("LightTower", p, 1.2)


def water_tank():
	"""A 5000 litre poly rainwater tank: rolled ribs, the domed lid with its
	strainer, an outlet tap low on the front (+z)."""
	prof = [(0.0, 0.0), (0.97, 0.0), (1.0, 0.03)]
	n = 9
	for k in range(n):
		y = 0.06 + k * 0.2
		prof += [(1.0, y), (1.0, y + 0.12), (0.972, y + 0.15), (0.972, y + 0.175)]
	prof += [(1.0, 1.9), (0.985, 1.94), (0.8, 2.02), (0.5, 2.09), (0.26, 2.12), (0.26, 2.17), (0.0, 2.17)]
	p = [lathe(prof, 28, "tank")]
	for k in range(8):
		a = k * math.pi / 4
		p.append(tube([(0.3 * math.sin(a), 2.12, 0.3 * math.cos(a)), (0.9 * math.sin(a), 1.99, 0.9 * math.cos(a))], 0.018, "tank", 5))
	p.append(cylinder(0.23, 0.025, "grille", 18, 0.006, at=(0, 2.16, 0)))
	p.append(tube([(-0.7, 2.02, 0.25), (-0.7, 2.25, 0.25), (-0.95, 2.3, 0.4), (-1.08, 2.2, 0.5), (-1.08, 0.1, 0.5)], 0.04, "white", 8))
	p.append(rod(0.05, 0.05, "brass", 10).rot("x", math.pi / 2).move(0, 0.17, 1.0))
	p.append(bar((0, 0.17, 1.0), (0, 0.17, 1.2), 0.026, "brass", 8))
	p.append(tube([(0, 0.17, 1.17), (0, 0.08, 1.2)], 0.022, "brass", 8))
	p.append(tube([(0, 0.19, 1.12), (0, 0.26, 1.12), (0, 0.27, 1.0)], 0.009, "red", 6))
	put("WaterTank", p)


# ---------------------------------------------------------------- safety kit

def extinguisher_stand():
	"""Two extinguishers on a stand under the sign: dry powder (red, white
	band) and carbon dioxide (red, black band)."""
	p = [panel(0.52, 0.05, 0.42, "red", 0.012, at=(0, 0.025, 0))]
	for x in (-0.2, 0.2):
		p.append(rod(0.016, 1.62, "red", 8).move(x, 0.83, -0.16))
	p.append(panel(0.5, 0.05, 0.03, "red", 0.006, at=(0, 0.62, -0.15)))
	p.append(panel(0.42, 0.52, 0.012, "sign", 0.004, at=(0, 1.38, -0.14)))
	p.append(box(0.38, 0.3, 0.014, "red", at=(0, 1.46, -0.138)))
	p.append(lathe([(0.0, 0.0), (0.03, 0.0), (0.035, 0.12), (0.015, 0.16), (0.0, 0.17)], 10, "white", depth=0.2).move(-0.06, 1.37, -0.13))
	p.append(box(0.3, 0.03, 0.014, "red", at=(0, 1.2, -0.138)))
	for x, band, horn in ((-0.12, "white", False), (0.12, "grille", True)):
		p.append(lathe([(0.0, 0.05), (0.066, 0.05), (0.078, 0.065), (0.078, 0.5), (0.07, 0.55), (0.04, 0.59), (0.024, 0.60), (0.024, 0.63), (0.0, 0.63)],
			18, "red").move(x, 0, 0))
		p.append(lathe([(0.0795, 0.44), (0.0795, 0.49)], 18, band, cap_top=False, cap_bottom=False).move(x, 0, 0))
		p.append(box(0.085, 0.16, 0.004, "white", at=(x, 0.29, 0.079)))
		p.append(panel(0.03, 0.05, 0.05, "steel", 0.006, at=(x, 0.65, 0)))
		p.append(box(0.024, 0.012, 0.14, "grille", at=(x, 0.7, 0.04)).rot("x", 0.0))
		p.append(box(0.024, 0.012, 0.13, "grille", at=(x, 0.665, 0.045)))
		p.append(cylinder(0.017, 0.012, "white", 10).rot("x", math.pi / 2).move(x + 0.03, 0.65, 0.02))
		end = (x + 0.09, 0.3, 0.05)
		p.append(tube([(x + 0.01, 0.65, 0.02), (x + 0.07, 0.62, 0.06), (x + 0.1, 0.5, 0.07), end], 0.01, "grille", 6))
		if horn:
			p.append(lathe([(0.0, 0.0), (0.04, 0.0), (0.016, 0.16), (0.0, 0.16)], 10, "grille").move(end[0], end[1] - 0.14, end[2]))
	put("ExtinguisherStand", p, 2.5)


def first_aid():
	"""A wall-mounted first aid cabinet: green, a white cross, a carry handle
	on top, hinges one side and the catch on the other."""
	p = [panel(0.5, 0.4, 0.09, "first_aid", 0.012, at=(0, 0, -0.035))]
	p.append(panel(0.5, 0.4, 0.065, "first_aid", 0.012, at=(0, 0, 0.046)))
	p.append(box(0.17, 0.055, 0.008, "white", at=(0, 0.0, 0.08)))
	p.append(box(0.055, 0.17, 0.008, "white", at=(0, 0.0, 0.08)))
	p.append(box(0.3, 0.03, 0.006, "white", at=(0, -0.14, 0.079)))
	p.append(tube([(-0.09, 0.2, -0.02), (-0.07, 0.235, -0.02), (0.07, 0.235, -0.02), (0.09, 0.2, -0.02)], 0.01, "grille", 8))
	for y in (-0.12, 0.12):
		p.append(rod(0.009, 0.06, "steel", 8).move(-0.252, y, 0.01))
		p.append(panel(0.016, 0.05, 0.05, "steel", 0.004, at=(0.254, y, 0.01)))
	put("FirstAid", p, 3.0)


def spill_kit():
	wheelie_bin("SpillKit", "bin_yellow", "bin_yellow", "grille")


def cone():
	"""A 700 mm traffic cone on its black base, two reflective bands."""
	p = [panel(0.38, 0.035, 0.38, "rubber", 0.01, at=(0, 0.0175, 0))]

	def r(y):
		return 0.135 - 0.105 * (y - 0.05) / 0.65
	p.append(lathe([(0.155, 0.033), (0.15, 0.045), (r(0.05), 0.055), (r(0.3), 0.3)], 18, "cone", cap_top=False, cap_bottom=False))
	p.append(lathe([(r(0.3) + 0.002, 0.3), (r(0.42) + 0.002, 0.42)], 18, "band", cap_top=False, cap_bottom=False))
	p.append(lathe([(r(0.42), 0.42), (r(0.5), 0.5)], 18, "cone", cap_top=False, cap_bottom=False))
	p.append(lathe([(r(0.5) + 0.002, 0.5), (r(0.58) + 0.002, 0.58)], 18, "band", cap_top=False, cap_bottom=False))
	p.append(lathe([(r(0.58), 0.58), (r(0.69), 0.69), (0.026, 0.7), (0.018, 0.7), (0.016, 0.64), (0.0, 0.64)], 18, "cone", cap_bottom=False))
	put("Cone", p, 3.0)


def bollard():
	"""A T-top bollard on its rubber base, two reflective bands."""
	p = [lathe([(0.0, 0.0), (0.2, 0.0), (0.2, 0.05), (0.18, 0.065), (0.075, 0.075), (0.0, 0.075)], 8, "rubber")]
	p.append(lathe([(0.062, 0.07), (0.052, 0.86), (0.045, 0.9), (0.03, 0.92), (0.03, 0.98), (0.0, 0.98)], 14, "bin_yellow", cap_bottom=False))
	for y in (0.55, 0.74):
		p.append(lathe([(0.0585, y), (0.0575, y + 0.09)], 14, "band", cap_top=False, cap_bottom=False))
	p.append(panel(0.19, 0.06, 0.06, "bin_yellow", 0.018, at=(0, 1.0, 0)))
	put("Bollard", p, 2.5)


def barrier_mesh():
	"""Orange barrier mesh, 4 m between star pickets with safety caps, sagging
	between its ties."""
	p = []
	for x in (-2.0, 0.0, 2.0):
		for a in (0.5, 2.6, 4.7):
			q = box(0.032, 1.25, 0.006, "dark_steel", at=(0.016, 0.625, 0))
			p.append(q.rot("y", a).move(x, 0, 0))
		p.append(rod(0.034, 0.07, "bin_yellow", 10, 0.012).move(x, 1.25, 0))

	def at(x, v):
		u = (x % 2.0) / 2.0
		sag = 0.07 * v * 4 * u * (1 - u)
		return (x, 0.1 + 0.92 * v - sag, 0.03 + 0.03 * math.sin(x * 3.1 + v * 2) * 4 * u * (1 - u))
	for k in range(9):
		v = k / 8
		pts = [at(-2.0 + i * 0.2, v) for i in range(21)]
		h = 0.014 if k in (0, 8) else 0.008
		p.append(_ribbon(pts, h, "barrier"))
	for i in range(41):
		x = -2.0 + i * 0.1
		a, b = at(min(x, 1.999), 0), at(min(x, 1.999), 1)
		p.append(box(0.013, b[1] - a[1], 0.004, "barrier", at=(x, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2)))
	put("BarrierMesh", p)


def _ribbon(pts, h, mat):
	"""A flat strip `h` either side of a line of points, seen from both sides."""
	return skin(lambda u, v: (pts[int(round(u * (len(pts) - 1)))][0], pts[int(round(u * (len(pts) - 1)))][1] + (v - 0.5) * 2 * h,
		pts[int(round(u * (len(pts) - 1)))][2]), len(pts) - 1, 1, 0.004, mat)


# ---------------------------------------------------------------- crib corner

def crib_table():
	"""A blow-moulded folding table: the fold across its middle, bent tube legs."""
	p = []
	for s in (-1, 1):
		p.append(panel(0.895, 0.045, 0.75, "table", 0.014, at=(s * 0.45, 0.73, 0)))
	for x in (-0.68, 0.68):
		p.append(bent([(x, 0.7, -0.27), (x + math.copysign(0.05, x), 0.012, -0.3), (x + math.copysign(0.05, x), 0.012, 0.3), (x, 0.7, 0.27)], 0.014, "dark_steel", 8, 0.06))
		p.append(bar((x, 0.38, -0.285), (x, 0.38, 0.285), 0.011, "dark_steel"))
		p.append(bar((x, 0.38, 0), (x * 0.35, 0.7, 0), 0.01, "dark_steel"))
	for z in (-0.3, 0.3):
		p.append(panel(1.6, 0.03, 0.025, "dark_steel", 0.004, at=(0, 0.698, z)))
	put("CribTable", p, 1.5)


def crib_chair():
	"""A moulded plastic garden chair facing +z, all one piece: a dished seat,
	arms that sweep round into the back's top rail, slats down to the seat."""
	c = "chair"
	p = []
	p.append(skin(lambda u, v: ((u - 0.5) * (0.42 + 0.06 * v), 0.425 + 0.035 * (2 * u - 1) ** 4 - 0.030 * math.sin(math.pi * min(1.0, v * 1.05)) * (1 - (2 * u - 1) ** 2) + (-0.045 * ((v - 0.86) / 0.14) ** 2 if v > 0.86 else 0.0),
		-0.21 + 0.44 * v), 12, 14, 0.010, c))
	# The rail: up the front leg's top, back along the arm, over the top of the back and down again
	half = [(0.255, 0.655, 0.215), (0.275, 0.670, 0.10), (0.272, 0.680, -0.04), (0.245, 0.715, -0.17), (0.190, 0.790, -0.245), (0.105, 0.838, -0.275), (0.0, 0.850, -0.282)]
	path = half + [(-x, y, z) for x, y, z in half[-2::-1]]

	def rail(u, v):
		t = u * (len(path) - 1)
		i = min(int(t), len(path) - 2)
		f = t - i
		q = [path[max(0, i - 1)], path[i], path[i + 1], path[min(len(path) - 1, i + 2)]]
		at = [0.5 * (2 * q[1][k] + (q[2][k] - q[0][k]) * f + (2 * q[0][k] - 5 * q[1][k] + 4 * q[2][k] - q[3][k]) * f * f + (3 * q[1][k] - q[0][k] - 3 * q[2][k] + q[3][k]) * f ** 3) for k in range(3)]
		# (lying flat as an armrest, standing up on edge round the back)
		up = max(0.0, min(1.0, (0.10 - at[2]) / 0.30))
		w = (v - 0.5) * 0.058
		s = 1.0 if at[0] >= 0 else -1.0
		return (at[0] + s * w * math.cos(up * math.pi / 2) * min(1.0, abs(at[0]) * 8), at[1] + w * math.sin(up * math.pi / 2), at[2])
	p.append(skin(rail, 40, 3, 0.014, c))
	# The back: slats fanning from the seat to the rail, a solid band across their feet
	for k in range(6):
		t = -1 + 2 * k / 5
		p.append(skin(lambda u, v, t=t: (t * (0.150 + 0.055 * v) + (u - 0.5) * 0.036, 0.44 + (0.392 - 0.055 * t * t) * v, -0.205 - 0.072 * v ** 0.8 + 0.030 * t * t * v - 0.012 * math.sin(math.pi * v)), 2, 8, 0.010, c))
	p.append(skin(lambda u, v: ((u - 0.5) * 0.40, 0.405 + 0.115 * v, -0.202 - 0.018 * v), 10, 3, 0.011, c))
	for s in (-1, 1):
		# (the legs are channels: wide at the seat, narrow at the floor)
		p.append(skin(lambda u, v, s=s: (s * (0.268 - 0.018 * v + 0.006 * math.sin(math.pi * u)), 0.655 * v, 0.262 - 0.045 * v + (u - 0.5) * (0.036 + 0.034 * v)), 4, 8, 0.014, c))
		p.append(skin(lambda u, v, s=s: (s * (0.262 - 0.020 * v) - s * u * (0.026 + 0.026 * v), 0.60 * v, 0.280 - 0.040 * v), 2, 8, 0.012, c))
		p.append(skin(lambda u, v, s=s: (s * (0.245 - 0.035 * v), 0.52 * v, -0.300 + 0.095 * v + (u - 0.5) * (0.034 + 0.034 * v)), 3, 7, 0.014, c))
		p.append(skin(lambda u, v, s=s: (s * (0.215 + 0.045 * u), 0.418 - 0.012 * u - 0.05 * (1 - v), -0.18 + 0.42 * (0.0 if u < 0 else 1.0) * v), 2, 6, 0.010, c))
	put("CribChair", p, 2.0)


def esky():
	"""A hard cooler: red body with a moulded skirt, a white lid on its hinge,
	rope handles, the drain bung and the latch."""
	p = [loft([(0.02, -0.32, 0.32, 0.185), (0.40, -0.345, 0.345, 0.205)], "esky", cap_top=True, bevel=0.02)]
	p.append(panel(0.66, 0.05, 0.39, "white", 0.015, at=(0, 0.045, 0)))
	p.append(panel(0.71, 0.07, 0.43, "white", 0.022, at=(0, 0.435, 0)))
	p.append(panel(0.56, 0.02, 0.3, "white", 0.01, at=(0, 0.475, 0)))
	for s in (-1, 1):
		p.append(tube([(s * 0.35, 0.33, -0.09), (s * 0.375, 0.25, -0.07), (s * 0.375, 0.25, 0.07), (s * 0.35, 0.33, 0.09)], 0.011, "rope", 6))
		p.append(tube([(s * 0.374, 0.25, -0.05), (s * 0.374, 0.25, 0.05)], 0.018, "grille", 8))
		p.append(panel(0.035, 0.09, 0.02, "grille", 0.006, at=(s * 0.18, 0.4, 0.217)))
	p.append(rod(0.022, 0.03, "white", 10).rot("z", math.pi / 2).move(-0.335, 0.08, 0.1))
	put("Esky", p, 2.5)


def umbrella():
	"""A market umbrella: eight panels hanging between their ribs, a valance,
	stretchers and the crank, in a cast base."""
	p = [bar((0, 0.02, 0), (0, 2.34, 0), 0.024, "white", 10)]
	p.append(panel(0.5, 0.07, 0.5, "dark_steel", 0.015, at=(0, 0.035, 0)))
	p.append(rod(0.035, 0.25, "dark_steel", 10).move(0, 0.19, 0))

	def top(u, v):
		a = u * 2 * math.pi
		seg = (u * 8) % 1.0
		flat = math.cos(math.pi / 8) / math.cos((seg - 0.5) * math.pi / 4)
		r = 0.03 + 1.3 * v * (1.0 - (1.0 - flat) * v)
		dip = 0.05 * v * math.sin(math.pi * seg)
		return (r * math.sin(a), 2.36 - 0.40 * v ** 1.15 - dip, r * math.cos(a))
	can = skin(top, 48, 5, 0.006, "umbrella")

	def drop(u, v):
		x, y, z = top(u, 1.0)
		return (x, y - v * (0.12 + 0.015 * math.sin(u * 48 * math.pi)), z)
	val = skin(drop, 48, 1, 0.006, "umbrella")
	for q in (can, val):
		q.paint("umbrella_b", lambda c: int((math.atan2(c.x, c.z) % (2 * math.pi)) / (math.pi / 4)) % 2 == 1)
		p.append(q)
	for k in range(8):
		a = k * math.pi / 4
		s, c = math.sin(a), math.cos(a)
		p.append(tube([(0.03 * s, 2.33, 0.03 * c), (1.27 * s, 1.95, 1.27 * c)], 0.009, "timber", 5))
		p.append(tube([(0.03 * s, 1.85, 0.03 * c), (0.62 * s, 2.13, 0.62 * c)], 0.008, "timber", 5))
	p.append(rod(0.045, 0.06, "white", 10).move(0, 1.85, 0))
	p.append(rod(0.03, 0.05, "white", 10, 0.01).move(0, 2.38, 0))
	put("Umbrella", p, 1.3)


# ---------------------------------------------------------------- washout bay

def washout_bay():
	"""Where the trucks wash their chutes: a bunded pit with slurry in it,
	4.5 x 3 m, the open side (a ramp) at +x."""
	rng = random.Random(12)
	p = [box(4.5, 0.05, 3.0, "concrete", at=(0, 0.025, 0))]
	bumps = [(rng.uniform(-1.9, 1.7), rng.uniform(-1.1, 1.1), rng.uniform(0.01, 0.07), rng.uniform(0.02, 0.15)) for _ in range(26)]

	def slurry(u, v):
		x, z = -0.1 + (u - 0.5) * 3.9, (v - 0.5) * 2.42
		return (x, 0.06 + sum(h * math.exp(-((x - a) ** 2 + (z - b) ** 2) / w) for a, b, h, w in bumps), z)
	p.append(skin(slurry, 30, 18, 0.01, "slurry"))
	bund = [(-0.16, 0.0), (0.16, 0.0), (0.10, 0.33), (0.07, 0.36), (-0.07, 0.36), (-0.10, 0.33)]
	for s in (-1, 1):
		p.append(extrude(bund, -2.25, 2.25, "concrete").move(0, 0, s * 1.35))
		# crust dried down the inside and over the top
		pts = [(-1.9 + k * 0.32 + rng.uniform(-0.1, 0.1), rng.uniform(0.15, 0.34), rng.uniform(0.08, 0.2)) for k in range(12)]
		for x, w, h in pts:
			p.append(sphere(1.0, "wet_crust", 8, 5, at=(x, 0.36 - h * 0.45, s * (1.35 - 0.1)), s=(w, h, 0.03)))
			p.append(sphere(1.0, "wet_crust", 8, 4, at=(x + 0.05, 0.36, s * 1.34), s=(w * 0.8, 0.014, 0.075)))
	p.append(extrude(bund, -1.5, 1.5, "concrete").rot("y", math.pi / 2).move(-2.1, 0, 0))
	p.append(extrude([(0.25, 0.0), (0.25, 0.012), (-0.25, 0.09), (-0.25, 0.0)], -1.2, 1.2, "wet_crust").rot("y", math.pi / 2).move(2.0, 0, 0))
	# a grate over the sump and the drain pipe to the settling tank
	p.append(box(0.62, 0.02, 0.62, "grille", at=(-1.5, 0.09, 0.8)))
	for k in range(9):
		p.append(box(0.6, 0.02, 0.02, "dark_steel", at=(-1.5, 0.105, 0.54 + k * 0.065)))
	p.append(bar((-2.0, 0.15, 0.8), (-2.8, 0.1, 0.8), 0.07, "grille", 12))
	p.append(torus(0.075, 0.014, "grille", 14, 5).rot("z", math.pi / 2).move(-2.4, 0.125, 0.8))
	put("WashoutBay", p)


# ---------------------------------------------------------------- edge screens

SCREEN_TOP, SCREEN_BOT = 1.1, -7.0


def _screen_panel(p, x0):
	"""One 2.4 m bay of perimeter screen, hung off the slab edge: perforated
	blue sheet from the deck's handrail height down past two floors, a white
	header, galvanised rails at each floor and the posts either side. The
	origin is at deck level; the sheet faces +z (out)."""
	h = SCREEN_TOP - SCREEN_BOT
	n = 4
	bay = (h - 0.4) / n
	# (there are nearly a hundred bays round the building, each drawn again for every shadow pass: plain
	# boxes, and the four sheets are one folded in shallow ribs with a steel edge over each join)
	p.append(_wall(FENCE_W - 0.05, SCREEN_BOT + 0.02, SCREEN_TOP - 0.42, 0.0, 1, "screen", 0.29).move(x0, 0, 0))
	for k in range(n):
		y0 = SCREEN_BOT + k * bay
		p.append(box(FENCE_W - 0.03, 0.045, 0.034, "screen_frame", at=(x0, y0 + 0.02, 0.012)))
	p.append(box(FENCE_W - 0.03, 0.4, 0.035, "white", at=(x0, SCREEN_TOP - 0.2, 0.005)))
	for x in (-FENCE_W * 0.5 + 0.045, FENCE_W * 0.5 - 0.045):
		p.append(box(0.08, h, 0.08, "screen_frame", at=(x0 + x, SCREEN_BOT + h * 0.5, -0.06)))
	for y in (-0.15, -3.15, -6.15):
		p.append(box(FENCE_W, 0.09, 0.06, "gal", at=(x0, y, -0.12)))
		x = x0 - FENCE_W * 0.5 + 0.045
		p.append(box(0.1, 0.12, 0.34, "dark_steel", at=(x, y, -0.27)))
		p.append(box(0.16, 0.2, 0.02, "dark_steel", at=(x, y, -0.43)))


def edge_screens():
	p = []
	_screen_panel(p, 0.0)
	put("EdgeScreen", p, 0.6)
	p = []
	for i in range(5):
		_screen_panel(p, (i - 2) * FENCE_W)
	put("EdgeScreenRun", p, 0.3)


def main():
	reset()
	shed_unit()
	shed_stair()
	shed_walkway()
	porta_loo()
	fences()
	ppe_sign()
	skip_bin()
	wheelie_bin("WheelieBin", "bin_lid")
	wheelie_bin("WheelieBinRecycle", "bin_yellow")
	pallet()
	ply_stack()
	bar_bundle()
	mesh_stack()
	gas_cage()
	genset()
	light_tower()
	water_tank()
	extinguisher_stand()
	first_aid()
	spill_kit()
	cone()
	bollard()
	barrier_mesh()
	crib_table()
	crib_chair()
	esky()
	umbrella()
	washout_bay()
	edge_screens()
	loads.build_all(put)
	import bpy
	tot = 0
	for o in bpy.context.scene.objects:
		if o.type == "MESH":
			t = tri_count([o])
			tot += t
			print("  %-18s %5d triangles" % (o.name, t))
	print("  total %d" % tot)
	if "--quick" not in sys.argv:
		for o in bpy.context.scene.objects:
			# (these go up in the air, or stand on the walkway: no mud up from y = 0)
			if o.name in ("ShedWalkway", "FirstAid", "EdgeScreen", "EdgeScreenRun"):
				o["lift"] = 8.0
		paint.bake(OUT.replace(".glb", "_paint.webp"), mud=0.7, scale=1.3)
	export_glb(OUT, ao=True, uv="--quick" not in sys.argv)
	print("wrote", OUT)


if __name__ == "__main__":
	main()
