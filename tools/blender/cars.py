"""The traffic round Riverlight (assets/cars/cars.glb): what drives and parks
round Northshore on a weekday morning in 2017.

Run:  python tools/blender/cars.py

  Sedan, Hatch, SUV   the usual
  Ute                 a dual-cab ute with a tub, tradie racks
  Van                 a high-roof delivery van
  Bus                 a city bus (12.5 m)
  ...Far              a box and a cabin, a dozen triangles, for the car
                      yard's thousand cars and anything far off

Each model's origin is on the road under its middle, front towards +z. The
body is painted white ("body") so the game gives each car its own colour.
The shapes are curves from autobody.py; --shape skips the paint bake.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402  (before bmesh, which it provides)
import paint  # noqa: E402
import autobody  # noqa: E402
from autobody import Car  # noqa: E402
from kit import box, build, cylinder, export_glb, lower, reset, tri_count, tube  # noqa: E402
from line_gear import skin  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "cars", "cars.glb")

PALETTE = {
	"body": "ffffff", "glass": "2c3a46", "tyre": "222222", "rim": "a9b0b5", "rotor": "6d7276", "well": "141517", "light": "eef3f6", "tail": "c8282a",
	"amber": "ff9a1f", "trim": "2a2d31", "plate": "f4f4f2", "rack": "8d9196", "liner": "2c2e31", "bus_band": "f2c14e", "bus_blue": "1c4f9c", "seat": "2f5d9a", "dest": "ffb52e",
}


def put(name, pieces):
	if autobody.LITE:
		name += "Mid"
	o = build(name, pieces, PALETTE, None)
	o["ao_floor"] = 0.7       # (paint is smooth panels between few corners: full shading would smear)
	return o


def nose(c, y, w, h=0.10, lamp=0.30, grille=0.16, low=0.40):
	"""The face: swept headlights with a daytime strip, a grille between, a dark intake under the plate."""
	c.face([(w - lamp, y - h * 0.35), (w - 0.015, y - h * 0.10), (w - 0.03, y + h * 0.62), (w - lamp - 0.02, y + h * 0.40)], "trim", off=0.003)
	c.face([(w - lamp + 0.03, y - h * 0.12), (w - 0.05, y + h * 0.06), (w - 0.06, y + h * 0.45), (w - lamp + 0.02, y + h * 0.30)], "light", off=0.011)
	c.face([(0.0, y - grille * 0.75), (w - lamp - 0.03, y - grille * 0.55), (w - lamp - 0.03, y + h * 0.35), (0.0, y + h * 0.40)], "trim", off=0.004)
	for k in range(1 if autobody.LITE else 3):
		yy = y - grille * 0.5 + k * grille * 0.32
		c.face([(0.0, yy), (w - lamp - 0.05, yy + 0.008), (w - lamp - 0.05, yy + 0.022), (0.0, yy + 0.014)], "rack", off=0.012, nv=1, t=0.008)
	c.face([(0.0, low - 0.075), (w - 0.20, low - 0.065), (w - 0.28, low + 0.05), (0.0, low + 0.055)], "trim", off=0.004)
	c.face([(w - 0.17, low - 0.05), (w - 0.07, low - 0.03), (w - 0.09, low + 0.05), (w - 0.18, low + 0.035)], "trim", off=0.004, nu=3)
	c.face([(w - 0.15, low - 0.02), (w - 0.10, low - 0.01), (w - 0.105, low + 0.025), (w - 0.15, low + 0.02)], "light", off=0.012, nu=2, nv=1)


def face_of(c, lamp, grille, bars=4, intake=None, fog=None, slit=None, badge=None):
	"""A car's own face, each part a quad [(x, y)] bottom in, bottom out, top out, top in on the left
	half: the headlight, the grille with its `bars`, a lower `intake`, the `fog` light's pocket, a thin
	`slit` of chrome or black, and the `badge` (its height)."""
	def inner(q, k=0.16):
		cx, cy = sum(a for a, _ in q) / 4, sum(b for _, b in q) / 4
		return [(a + (cx - a) * k, b + (cy - b) * k * 1.5) for a, b in q]
	c.face(lamp, "trim", off=0.003)
	c.face(inner(lamp), "light", off=0.011)
	c.face(grille, "trim", off=0.004, nu=8, nv=3)
	(ax, ay), (bx, by), (cx_, cy_), (dx, dy) = grille
	for k in range(1 if autobody.LITE else bars):
		t0, t1 = (k + 0.5) / bars - 0.06, (k + 0.5) / bars + 0.06
		at = lambda t: [(ax + (dx - ax) * t, ay + (dy - ay) * t), (bx + (cx_ - bx) * t - 0.03, by + (cy_ - by) * t)]  # noqa: E731
		lo, hi = at(t0), at(t1)
		c.face([lo[0], lo[1], hi[1], hi[0]], "liner", off=0.013, nv=1, t=0.008)
	if intake:
		c.face(intake, "trim", off=0.004)
	if slit:
		c.face(slit[0], slit[1], off=0.010, nv=1, t=0.010)
	if fog:
		c.face(fog, "trim", off=0.004, nu=3)
		c.face(inner(fog, 0.34), "light", off=0.012, nu=2, nv=1)
	if badge and not autobody.LITE:
		z = c.on(0, badge, 1, 0.012).z
		c.p.append(cylinder(0.055, 0.010, "rim", 16).scale(1.25, 1, 0.85).rot("x", math.pi / 2).move(0, badge, z))


def tail(c, y, w, h=0.12, lamp=0.34, low=0.40):
	c.face([(w - lamp, y - h * 0.4), (w - 0.02, y - h * 0.5), (w - 0.035, y + h * 0.5), (w - lamp + 0.03, y + h * 0.45)], "tail", -1, 0.008)
	c.face([(w - lamp + 0.10, y - h * 0.12), (w - 0.10, y - h * 0.14), (w - 0.10, y + h * 0.04), (w - lamp + 0.10, y + h * 0.06)], "amber", -1, 0.014, 3, 1, 0.008)
	c.face([(0.0, low - 0.07), (w - 0.06, low - 0.07), (w - 0.10, low + 0.03), (0.0, low + 0.035)], "trim", -1, 0.005)
	if not autobody.LITE:
		c.p.append(box(0.62, 0.02, 0.012, "trim", 0.004, at=(0, y - 0.03, c.on(0, y - 0.03, -1, 0.006).z)))


def wipers(c, z, y, w):
	for x in () if autobody.LITE else (-w * 0.55, w * 0.10):
		c.p.append(tube([(x, y, z + 0.02), (x + w * 0.5, y + 0.055, z - 0.045)], 0.006, "trim", 4))


def sedan():
	c = Car(4.75, 1.82, (1.42, -1.38), 0.325, 0.20, [(2.375, 0.70), (2.0, 0.79), (1.2, 0.865), (0.0, 0.905), (-1.6, 0.955), (-2.1, 0.94), (-2.375, 0.90)],
		[(2.375, 0.74), (2.1, 0.86), (1.15, 0.975), (0.7, 1.0), (-1.7, 1.03), (-2.2, 1.045), (-2.375, 0.985)])
	c.shell()
	c.cabin(1.16, -1.98, 0.885, 1.445, 0.16, -0.94, lean=0.185, cpillar=None, bpillar=0.46, crown=0.05, corner=0.24, inset=0.06)
	c.wheels()
	c.under()
	face_of(c, [(0.50, 0.655), (0.80, 0.70), (0.785, 0.77), (0.56, 0.725)], [(0.0, 0.30), (0.74, 0.31), (0.58, 0.585), (0.0, 0.60)], 6,
		slit=([(0.0, 0.655), (0.52, 0.675), (0.55, 0.705), (0.0, 0.69)], "trim"), badge=0.655)
	tail(c, 0.86, 0.80)
	c.doors((0.86, -0.16, -1.02), 0.87, (0.02, -0.92))
	c.mirrors(0.975, 0.72)
	c.plates(0.475, 0.62)
	wipers(c, 1.12, 0.98, 0.7)
	put("Sedan", c.p)


def hatch():
	c = Car(4.25, 1.77, (1.31, -1.29), 0.315, 0.19, [(2.125, 0.70), (1.8, 0.79), (1.1, 0.865), (-0.2, 0.92), (-1.6, 0.985), (-2.125, 0.96)],
		[(2.125, 0.74), (1.9, 0.87), (1.1, 1.005), (0.6, 1.02), (-1.6, 1.02), (-2.125, 0.985)])
	c.shell()
	c.cabin(1.12, -2.04, 0.895, 1.465, 0.20, -1.22, lean=0.175, bpillar=0.45, cpillar=None, crown=0.045, corner=0.24, inset=0.06)
	c.wheels(0.20)
	c.under()
	face_of(c, [(0.42, 0.655), (0.765, 0.71), (0.745, 0.835), (0.50, 0.765)], [(0.0, 0.29), (0.42, 0.32), (0.60, 0.50), (0.0, 0.485)], 4,
		fog=[(0.60, 0.30), (0.77, 0.34), (0.78, 0.50), (0.68, 0.47)], slit=([(0.0, 0.545), (0.44, 0.565), (0.46, 0.605), (0.0, 0.59)], "trim"), badge=0.665)
	tail(c, 0.88, 0.78, h=0.17, lamp=0.24)
	c.doors((0.84, -0.17, -0.98), 0.885, (0.0, -0.88))
	c.mirrors(0.985, 0.70)
	c.plates(0.475, 0.70)
	wipers(c, 1.08, 1.01, 0.68)
	c.p.append(skin(lambda u, v: ((u - 0.5) * 1.06, 1.475 - 0.02 * v - 0.014 * (2 * u - 1) ** 2, -1.16 - 0.20 * v), 8, 2, 0.02, "body"))      # (the spoiler)
	put("Hatch", c.p)


def suv():
	c = Car(4.60, 1.87, (1.37, -1.33), 0.385, 0.33, [(2.30, 0.98), (2.0, 1.06), (1.2, 1.115), (0.0, 1.135), (-1.6, 1.19), (-2.30, 1.17)],
		[(2.30, 1.03), (2.10, 1.135), (1.0, 1.235), (0.7, 1.24), (-1.6, 1.24), (-2.30, 1.20)], flare=0.022)
	c.shell()
	c.cabin(1.06, -2.20, 1.125, 1.775, 0.30, -1.72, lean=0.15, bpillar=0.40, cpillar=0.79, corner=0.19)
	c.wheels(0.23)
	c.under()
	face_of(c, [(0.56, 0.875), (0.875, 0.915), (0.86, 1.005), (0.60, 0.975)], [(0.0, 0.70), (0.44, 0.71), (0.55, 0.965), (0.0, 0.975)], 5,
		intake=[(0.0, 0.40), (0.88, 0.42), (0.78, 0.60), (0.0, 0.60)], fog=[(0.68, 0.655), (0.80, 0.665), (0.80, 0.745), (0.69, 0.735)], badge=0.88)
	tail(c, 1.06, 0.83, h=0.15, lamp=0.34, low=0.50)
	c.doors((0.90, -0.14, -1.0), 1.10, (0.04, -0.90))
	c.mirrors(1.225, 0.78)
	c.plates(0.655, 0.86)
	wipers(c, 1.00, 1.235, 0.72)
	for s in (-1, 1):
		c.p.append(tube([(0.60 * s, 1.775, 0.12), (0.605 * s, 1.830, 0.0), (0.605 * s, 1.830, -1.45), (0.60 * s, 1.775, -1.58)], 0.014, "rack", 6))
		for a in c.axles:      # (dark cladding round the arches)
			c.p.append(tube([(s * (c.half(a) - 0.012), 0.385 + 0.448 * math.sin(t), a + 0.448 * math.cos(t)) for t in [math.pi * (-0.04 + 1.08 * i / 12) for i in range(13)]], 0.034, "trim", 6))
		c.p.append(skin(lambda u, v, s=s: c.side(0.345 + 0.155 * v, 0.915 - 1.79 * u, s, 0.008), 8, 2, 0.016, "trim"))
	put("SUV", c.p)


def ute():
	"""A tradie's dual cab: tub out the back, a ladder rack over it with a ladder on."""
	c = Car(5.3, 1.86, (1.66, -1.44), 0.40, 0.46, [(2.65, 0.98), (2.35, 1.06), (1.4, 1.09), (0.0, 1.09), (-2.65, 1.10)],
		[(2.65, 1.03), (2.4, 1.13), (1.35, 1.185), (1.0, 1.175), (-0.7, 1.15), (-2.65, 1.14)], flare=0.018, plan_t=0.07, tub=(-1.02, -2.58, 0.80))
	c.shell()
	c.cabin(1.26, -0.92, 1.075, 1.80, 0.60, -0.72, lean=0.12, bpillar=0.50, corner=0.13)
	c.wheels(0.255, steel=True)
	c.under()
	nose(c, 0.91, 0.86, h=0.14, grille=0.30, low=0.58)
	for s in (-1, 1):
		c.p.append(box(0.10, 0.30, 0.045, "tail", 0.02, at=(0.84 * s, 0.93, -2.645)))
	c.p.append(box(1.78, 0.13, 0.16, "trim", 0.03, at=(0, 0.52, -2.70)))
	for x in (-0.68, 0.68):      # (the wheel boxes in the tray)
		c.p.append(box(0.26, 0.10, 0.92, "liner", 0.04, at=(x, 0.86, -1.44)))
	c.p.append(tube([(0, 0.44, -2.60), (0, 0.44, -2.86), (0, 0.50, -2.88)], 0.022, "rack", 6))
	c.doors((1.10, 0.17, -0.74), 1.06, (0.30, -0.62))
	c.mirrors(1.21, 0.98, "trim")
	c.plates(0.66, 0.78)
	wipers(c, 1.21, 1.185, 0.72)
	for s in (-1, 1):
		c.line([(1.06, -0.80), (0.52, -0.80)], s=s)
		for z in (-0.95, -2.52):
			c.p.append(tube([(0.80 * s, 1.10, z), (0.76 * s, 1.93, z)], 0.021, "rack", 6))
		c.p.append(tube([(0.76 * s, 1.93, 0.45), (0.76 * s, 1.93, -2.62)], 0.021, "rack", 6))
		c.p.append(tube([(0.795 * s, 1.17, -2.52), (0.77 * s, 1.88, -0.95)], 0.012, "rack", 5))
		c.p.append(tube([(0.12 + 0.19 * s, 1.985, 0.75), (0.12 + 0.19 * s, 1.985, -2.75)], 0.021, "light", 5))
	for z in (0.35, -0.95, -1.75, -2.52):
		c.p.append(tube([(-0.76, 1.935, z), (0.76, 1.935, z)], 0.017, "rack", 6))
	for k in range(0 if autobody.LITE else 11):
		c.p.append(tube([(-0.07, 1.985, 0.62 - 0.32 * k), (0.31, 1.985, 0.62 - 0.32 * k)], 0.012, "light", 5))
	put("Ute", c.p)


def van_body(L=5.35, W=1.95, roof=2.28, mat="body", glass_to=0.30, axles=(1.72, -1.55), belt=1.13, lean=0.085, inset=0.028, hole=None):
	"""A one-box van: a short bonnet running into the screen, tall flat sides."""
	h = L / 2
	c = Car(L, W, axles, 0.345, 0.24, [(h, 0.98), (h - 0.25, 1.08), (h - 0.6, min(belt, 1.12)), (0.6, belt), (-h, belt)],
		[(h, 1.04), (h - 0.22, 1.18), (h - 0.50, 1.27), (h - 0.85, 1.30), (-h, belt + 0.03)], mat=mat, tail=0.12, plan=0.12)
	c.shell()
	c.cabin(h - 0.40, -h + 0.015, belt - 0.015, roof, h - 1.40, -h + 0.05, lean=lean, inset=inset, hole=hole, bpillar=0.262, cpillar=None, side_glass=(0.0, glass_to), rear_glass=False, corner=0.12, crown=0.05)
	c.wheels(0.225, steel=True)
	c.under()
	face_of(c, [(0.60, 0.80), (0.90, 0.86), (0.875, 1.075), (0.64, 0.985)], [(0.0, 0.70), (0.60, 0.72), (0.585, 0.90), (0.0, 0.89)], 4,
		intake=[(0.0, 0.36), (0.62, 0.36), (0.58, 0.48), (0.0, 0.48)], fog=[(0.72, 0.40), (0.84, 0.42), (0.875, 0.68), (0.80, 0.66)], slit=([(0.0, 0.935), (0.60, 0.950), (0.61, 0.995), (0.0, 0.985)], "rim"), badge=0.965)
	c.mirrors(1.36, h - 1.12, "trim")
	c.plates(0.555, 0.60)
	wipers(c, h - 0.44, 1.265, 0.78)

	def back(x, y, off):      # (the spot on the back doors)
		q = c.cab.ray_cast(Vector_((x, y, -h - 3.0)), Vector_((0, 0, 1)))[0]
		return Vector_((x, y, (q.z if q is not None else -h) - off))
	for s in (-1, 1):
		c.p.append(box(0.085, 0.46, 0.035, "tail", 0.015, at=(s * (W / 2 - 0.085), 1.02, -h - 0.002)))
		c.p.append(skin(lambda u, v, s=s: back(s * (0.13 + 0.56 * u), roof - 0.80 + 0.50 * v, 0.006), 4, 3, 0.010, "glass"))
	c.p.append(tube([(0, 0.42, -h - 0.003), (0, belt - 0.03, -h - 0.003)] + [back(0, y, 0.0) for y in (belt + 0.04, 1.5, 1.9, roof - 0.1)], 0.006, "trim", 4))
	c.p.append(box(W - 0.1, 0.10, 0.10, "trim", 0.03, at=(0, 0.36, -h - 0.02)))
	for s in (-1, 1):
		for z in (1.27, 0.20):
			c.line([(0.32, z), (belt - 0.03, z)], s=s)
		c.line([(0.32, 1.27), (0.32, 0.20)], s=s)
		q = c.side(belt - 0.11, 0.33, s, 0.012)
		c.p.append(box(0.024, 0.03, 0.17, "trim", 0.008, at=tuple(q)))
		for za, zb in ((0.70, axles[1] + 0.42), (axles[1] - 0.42, -h + 0.15)):
			c.line([(0.50, za), (0.50, zb)], 0.016, "trim", s)
	return c


def van():
	c = van_body()
	h = 5.35 / 2
	# (the sliding door on the kerb side: its shut lines and the rail it runs along)
	c.line([(0.32, -1.0), (1.10, -1.0)], s=-1)
	c.line([(1.14, -1.0), (2.10, -1.0)], s=-1, tree=c.cab)
	c.line([(1.14, 0.16), (2.10, 0.16)], s=-1, tree=c.cab)
	c.line([(1.20, -1.0), (1.20, -h + 0.25)], 0.010, "trim", -1, tree=c.cab)
	put("Van", c.p)


def bus():
	"""A low-floor city bus: big glass, the destination up front, doors on the kerb side (-x going +z)."""
	L, W, H = 12.5, 2.5, 3.08
	h = L / 2
	c = Car(L, W, (h - 2.72, -h + 3.35), 0.485, 0.30, [(h, 1.02), (-h, 1.02)], [(h, 1.04), (-h, 1.04)], tuck=0.05, plan=0.05, nose=0.30, tail=0.25)
	c.shell()
	c.cabin(h - 0.012, -h + 0.012, 1.005, H, h - 0.17, -h + 0.05, lean=0.045, inset=0.03, glass=False, crown=0.05, corner=0.15)
	c.wheels(0.29, steel=True)
	c.under()
	W2 = W / 2
	for s in (-1, 1):
		# the windows: one dark band the length of it, mullions through
		z0, z1 = h - 0.28, -h + 0.75
		c.p.append(skin(lambda u, v, s=s: (c.side(1.22 + 1.33 * v, z0 + (z1 - z0) * u, s, 0.006, c.cab)), 14, 3, 0.012, "glass"))
		for k in range(1, 8):
			z = z0 + (z1 - z0) * k / 8
			c.line([(1.23, z), (2.54, z)], 0.012, "trim", s, tree=c.cab)
		c.line([(2.28, z0 - 0.05), (2.28, z1 + 0.05)], 0.006, "trim", s, tree=c.cab)
		# the livery: a blue sweep under the glass and up the back, a yellow line over it
		c.p.append(skin(lambda u, v, s=s: c.side(0.62 + 0.36 * v + 0.02, (h - 0.35) - (L - 0.65) * u, s, 0.004), 24, 2, 0.008, "bus_blue") if False else
			tube([c.side(0.98, (h - 0.35) - (L - 0.65) * u / 20, s, 0.0) for u in range(21)], 0.018, "bus_band", 4))
		c.p.append(skin(lambda u, v, s=s: c.side(1.12 + 1.75 * v, -h + 0.72 - 0.52 * u - 0.10 * v, s, 0.008, c.cab), 4, 4, 0.010, "bus_blue"))
	for z in (h - 0.98, -0.15):
		# (two-leaf doors on the left)
		c.p.append(skin(lambda u, v, z=z: Vector_(c.side(0.36 + 0.66 * v, z + 0.58 - 1.16 * u, 1, 0.006)), 4, 3, 0.012, "glass"))
		for dz in (-0.58, 0.0, 0.58):
			c.line([(0.36, z + dz), (1.0, z + dz)], 0.018, "trim", 1)
			c.line([(1.03, z + dz), (2.54, z + dz)], 0.018, "trim", 1, tree=c.cab)

	def front(u, v, f=1, off=0.008, y0=1.10, y1=2.62, w=1.12):
		x, y = (u - 0.5) * 2 * w, y0 + (y1 - y0) * v
		hit = c.cab.ray_cast(Vector_((x, y, 8.0 * f)), Vector_((0, 0, -f)))
		return Vector_((x, y, (hit[0].z if hit[0] is not None else (h - 0.1) * f) + off * f))
	c.p.append(skin(front, 10, 4, 0.012, "glass"))
	c.p.append(skin(lambda u, v: front(u, v, 1, 0.010, 2.66, 2.94, 1.0), 8, 2, 0.012, "trim"))
	c.p.append(skin(lambda u, v: front(u, v, 1, 0.018, 2.73, 2.87, 0.72), 6, 1, 0.006, "dest"))
	c.p.append(skin(lambda u, v: front(u, v, -1, 0.010, 1.70, 2.60, 0.95), 6, 2, 0.012, "glass"))
	c.p.append(skin(lambda u, v: front(u, v, -1, 0.010, 1.06, 1.52, 0.95), 6, 2, 0.012, "trim"))
	for x in (-0.5, 0.5):
		c.p.append(tube([(x, 1.13, front(0.5, 0.0).z + 0.03), (x + 0.42, 1.95, front(0.5, 0.5).z + 0.03)], 0.012, "trim", 4))
	c.face([(0.70, 0.66), (1.10, 0.68), (1.10, 0.86), (0.74, 0.84)], "trim", off=0.004)
	c.face([(0.74, 0.70), (1.07, 0.71), (1.07, 0.82), (0.77, 0.81)], "light", off=0.012, nu=3)
	c.face([(0.0, 0.38), (1.08, 0.38), (1.08, 0.52), (0.0, 0.52)], "trim", off=0.006)
	c.face([(0.90, 0.62), (1.10, 0.62), (1.10, 0.92), (0.90, 0.92)], "tail", -1, 0.010, 2)
	c.face([(0.0, 0.38), (1.08, 0.38), (1.08, 0.50), (0.0, 0.50)], "trim", -1, 0.006)
	c.plates(0.60, 0.72)
	for s in (-1, 1):
		c.p.append(box(0.10, 0.36, 0.20, "trim", 0.04, at=(s * (W2 + 0.17), 2.22, h + 0.06)))
		c.p.append(tube([(s * (W2 - 0.12), 2.70, h - 0.18), (s * (W2 + 0.10), 2.66, h + 0.03), (s * (W2 + 0.17), 2.42, h + 0.06)], 0.018, "trim", 6))
	c.p.append(box(1.9, 0.24, 2.3, "body", 0.08, at=(0, H + 0.13, -h + 3.6)))
	c.p.append(box(1.6, 0.03, 0.9, "trim", 0.01, at=(0, H + 0.26, -h + 3.6)))
	c.p.append(box(1.7, 0.18, 1.3, "body", 0.07, at=(0, H + 0.10, h - 3.6)))
	put("Bus", c.p)


def Vector_(q):
	from mathutils import Vector
	return Vector(q)


def far(name, length, width, belt, roof, cab_len, cab_off=0.0):
	"""A box body and a smaller cabin box: 24 triangles."""
	put(name + "Far", [box(width, belt - 0.25, length, "body", at=(0, (belt + 0.25) / 2, 0)),
		box(width - 0.15, roof - belt, cab_len, "glass", at=(0, (roof + belt) / 2, cab_off))])


def few(name):
	"""Which paints a far-off car can do without, and what wears them instead."""
	have = {m.name for m in bpy.data.objects[name].data.materials}
	return {k: v for k, v in {"rotor": "rim", "well": "tyre", "liner": "tyre", "amber": "tail", "plate": "light", "rack": "rim", "seat": "trim"}.items()
		if k in have and v in have}


def main():
	reset()
	sedan()
	hatch()
	suv()
	ute()
	van()
	bus()
	autobody.LITE = True
	for f in (sedan, hatch, suv, ute, van):
		f()
	autobody.LITE = False
	far("Sedan", 4.7, 1.8, 0.95, 1.45, 2.1, -0.2)
	far("SUV", 4.7, 1.9, 1.12, 1.75, 2.6, -0.4)
	far("Ute", 5.3, 1.85, 1.0, 1.85, 1.8, 0.3)
	tot = 0
	for o in bpy.context.scene.objects:
		if o.type == "MESH":
			t = tri_count([o])
			tot += t
			print("  %-10s %5d triangles" % (o.name, t))
	print("  total %d" % tot)
	if "--shape" not in sys.argv:     # (--shape: a quick look without the paint bake)
		paint.bake(OUT.replace(".glb", "_paint.webp"), mud=0.45, scale=0.8)
	for n in ("Sedan", "Hatch", "SUV", "Ute", "Van"):      # (past 130 m)
		lower(n + "Mid", n + "Low", 520, few(n + "Mid"))
	lower("Bus", "BusMid", 3400)
	lower("Bus", "BusLow", 620, few("Bus"))
	export_glb(OUT, ao=True, uv=True)
	print("wrote", OUT)


if __name__ == "__main__":
	main()
