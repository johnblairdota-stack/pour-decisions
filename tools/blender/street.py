"""The street round Riverlight (assets/street/street.glb): what Brisbane City
Council puts along a new Northshore street and riverside park. Street lights
on outreach arms, the riverwalk's post-top lights, a bus shelter and stop
sign, park benches, bins, a bubbler, an electric BBQ shelter with its picnic
tables, street name blades and give way signs, timber bollards, a bike hoop
and the riverwalk's railing.

Run:  python tools/blender/street.py

Each part is a top-level mesh with its origin on the ground at its foot, its
front (the side people use, or the road side) towards +z; the game places
them as multimeshes (scripts/street.gd).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402  (before bmesh, which it provides)
import paint  # noqa: E402
from kit import Piece, box, build, cylinder, export_glb, lathe, lower, panel, reset, tri_count, tube  # noqa: E402
from line_gear import skin  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "street", "street.glb")

PALETTE = {
	"galv": "a9b0b5", "galv_dark": "7d858b", "lamp_head": "5a6168", "lamp_glow": "fff4d0",
	"steel_black": "2e3236", "timber": "b98a55", "timber_dark": "8e6a44", "concrete": "c4c2bb",
	"glass": "9cc3d6", "shelter_roof": "e8e6df", "sign_blue": "1f4f9a", "sign_white": "f4f7fa", "sign_black": "1c1d1f",
	"sign_red": "d9302c", "sign_yellow": "ffc72c", "bin_green": "2f5f3f", "bin_lid": "24442f",
	"stainless": "d2d6d8", "bbq_roof": "3d6f73", "seat": "2f6fd1",
}


def put(name, pieces):
	o = build(name, pieces, PALETTE, None, crease=35)
	o["ao_floor"] = 0.45       # (long bars between few corners: full shading would smear)
	return o


def post(r, h, mat, at=(0, 0, 0), segs=10):
	return cylinder(r, h, mat, segs=segs, at=at)


def bolts(r, y, n=4, mat="galv_dark", a0=math.pi / 4):
	return [cylinder(0.016, 0.03, mat, 6, at=(math.cos(a0 + 2 * math.pi * k / n) * r, y, math.sin(a0 + 2 * math.pi * k / n) * r)) for k in range(n)]


def rounded(w, h, r, n=4):
	"""A plate's outline, corners rounded: [(x, y)] about its middle."""
	out = []
	for cx, cy, a0 in ((w / 2 - r, h / 2 - r, 0), (-w / 2 + r, h / 2 - r, 90), (-w / 2 + r, -h / 2 + r, 180), (w / 2 - r, -h / 2 + r, 270)):
		out += [(cx + r * math.cos(math.radians(a0 + 90 * k / n)), cy + r * math.sin(math.radians(a0 + 90 * k / n))) for k in range(n + 1)]
	return out


def plate(pts, z0, z1, mat, at=(0, 0, 0)):
	"""A flat shape [(x, y)] facing +z, z0 to z1 thick."""
	p = Piece(mat)
	a = [p.bm.verts.new((x, y, z0)) for x, y in pts]
	b = [p.bm.verts.new((x, y, z1)) for x, y in pts]
	n = len(pts)
	for i in range(n):
		p.bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
	p.bm.faces.new(a[::-1])
	p.bm.faces.new(b)
	return p.move(*at)


# ---------------------------------------------------------------- lights

def street_light():
	"""A 9 m galvanised octagonal pole on a base plate, a curved 2 m outreach
	and a slim finned LED head over the road (+z)."""
	p = [cylinder(0.30, 0.10, "concrete", segs=14), box(0.36, 0.025, 0.36, "galv_dark", at=(0, 0.115, 0))] + bolts(0.20, 0.125)
	p.append(lathe([(0.115, 0.125), (0.112, 1.6), (0.09, 4.5), (0.062, 8.4)], 8, "galv", cap_bottom=False, cap_top=False))
	p.append(tube([(0, 8.35, 0), (0, 8.62, 0.10), (0, 8.84, 0.42), (0, 8.94, 0.95), (0, 8.97, 1.85)], lambda u: 0.060 - 0.022 * u, "galv", 8))
	p.append(plate(rounded(0.13, 0.34, 0.025, 3), 0.0, 0.016, "galv_dark", (0, 0.95, 0.103)))       # (the hatch to its fuse)
	head = lathe([(0.0, 0.0), (0.05, 0.015), (0.115, 0.10), (0.15, 0.28), (0.14, 0.56), (0.075, 0.68), (0.0, 0.70)], 14, "lamp_head").rot("x", math.pi / 2)
	head.scale(1.0, 0.30, 1.0).move(0, 8.985, 1.72)
	p.append(head)
	for k in range(5):
		p.append(box(0.012, 0.035, 0.26, "lamp_head", at=((k - 2) * 0.038, 9.028, 1.95)))
	p.append(panel(0.19, 0.012, 0.34, "lamp_glow", 0.004, at=(0, 8.945, 2.12)))
	p.append(cylinder(0.035, 0.07, "steel_black", 8, at=(0, 9.02, 2.18)))      # (the light sensor on top)
	put("StreetLight", p)


def park_light():
	"""The riverwalk's 4.5 m post-top light: a black tapered pole, a frosted
	drum under a flat spun hat."""
	p = [cylinder(0.22, 0.07, "concrete", segs=14), cylinder(0.13, 0.02, "steel_black", 14, at=(0, 0.07, 0))] + bolts(0.095, 0.09, mat="steel_black")
	p.append(lathe([(0.085, 0.09), (0.085, 0.75), (0.062, 0.80), (0.046, 4.0), (0.075, 4.04), (0.10, 4.10), (0.10, 4.14)], 12, "steel_black", cap_bottom=False))
	p.append(lathe([(0.0, 4.135), (0.125, 4.14), (0.145, 4.20), (0.145, 4.46), (0.0, 4.47)], 14, "lamp_glow"))
	for k in range(3):
		a = 2 * math.pi * k / 3
		p.append(tube([(math.cos(a) * 0.095, 4.12, math.sin(a) * 0.095), (math.cos(a) * 0.158, 4.18, math.sin(a) * 0.158), (math.cos(a) * 0.158, 4.50, math.sin(a) * 0.158)], 0.009, "steel_black", 4))
	p.append(lathe([(0.0, 4.47), (0.30, 4.475), (0.315, 4.49), (0.27, 4.53), (0.10, 4.60), (0.05, 4.65), (0.0, 4.66)], 18, "steel_black"))
	put("ParkLight", p)


# ---------------------------------------------------------------- the bus stop

def bus_shelter():
	"""A council bus shelter: round steel posts, framed glass back and ends
	with a frosted band, a curved white roof on ribs, a slatted bench and the
	timetable case, open to the kerb (+z). 3.6 m long."""
	L, D, H = 3.6, 1.5, 2.45
	p = [panel(L + 0.4, 0.08, D + 0.4, "concrete", 0.012, at=(0, 0.04, 0))]
	xs, zb, zf = (-L / 2, 0.0, L / 2), -D / 2, D / 2 - 0.15
	for x in xs:
		p.append(cylinder(0.045, H - 0.08, "steel_black", 10, at=(x, 0.08, zb)))
		p.append(box(0.16, 0.014, 0.16, "steel_black", at=(x, 0.087, zb)))
	for x in (-L / 2, L / 2):
		p.append(cylinder(0.045, H - 0.08, "steel_black", 10, at=(x, 0.08, zf)))
		p.append(box(0.16, 0.014, 0.16, "steel_black", at=(x, 0.087, zf)))
	for s in (-1, 1):
		cx = s * L / 4
		p.append(box(L / 2 - 0.13, 1.72, 0.012, "glass", at=(cx, 1.20, zb)))
		p.append(box(L / 2 - 0.13, 0.16, 0.016, "sign_white", at=(cx, 1.42, zb)))
		for y in (0.33, 2.07):
			p.append(box(L / 2 - 0.09, 0.035, 0.035, "steel_black", at=(cx, y, zb)))
		p.append(box(0.012, 1.72, 0.95, "glass", at=(s * L / 2, 1.20, zb + 0.56)))
		p.append(box(0.016, 0.16, 0.95, "sign_white", at=(s * L / 2, 1.42, zb + 0.56)))
		for y in (0.33, 2.07):
			p.append(box(0.035, 0.035, 1.0, "steel_black", at=(s * L / 2, y, zb + 0.55)))
		p.append(box(0.03, 1.77, 0.03, "steel_black", at=(s * L / 2, 1.20, zb + 1.05)))
	# the roof: a thin curved sheet lipped at the front, on three bent ribs
	def arch(t, up=0.0):
		return (-D / 2 - 0.15 + (D + 0.4) * t, H + 0.20 * math.sin(math.pi * (0.10 + 0.80 * t)) + up)
	p.append(skin(lambda u, v: ((u - 0.5) * (L + 0.36), arch(v, 0.05)[1], arch(v)[0]), 1, 12, 0.03, "shelter_roof"))
	for x in xs:
		p.append(tube([(x, arch(k / 8)[1], arch(k / 8)[0]) for k in range(9)], 0.030, "steel_black", 6))
	for t in (0.02, 0.98):
		z, y = arch(t, 0.045)
		p.append(cylinder(0.030, L + 0.38, "shelter_roof", 8).rot("z", math.pi / 2).move(L / 2 + 0.19, y, z))
	for k in range(4):
		p.append(panel(L * 0.62, 0.035, 0.085, "timber", 0.010, at=(-0.35, 0.50, zb + 0.20 + k * 0.10)))
	for x in (-1.25, -0.35, 0.55):
		p.append(tube([(x, 0.08, zb + 0.32), (x, 0.44, zb + 0.32)], 0.026, "steel_black", 6))
		p.append(box(0.05, 0.035, 0.40, "steel_black", at=(x, 0.465, zb + 0.35)))
	p.append(panel(0.62, 0.92, 0.07, "steel_black", 0.012, at=(1.22, 1.32, zb + 0.08)))
	p.append(box(0.54, 0.84, 0.012, "sign_white", at=(1.22, 1.32, zb + 0.118)))
	p.append(box(0.54, 0.14, 0.014, "sign_blue", at=(1.22, 1.67, zb + 0.119)))
	for k in range(6):
		p.append(box(0.44, 0.012, 0.014, "steel_black", at=(1.22, 1.50 - 0.09 * k, zb + 0.118)))
	put("BusShelter", p)


def bus_stop_sign():
	"""The stop's pole and flag (blue and yellow, a bus in white)."""
	p = [post(0.038, 2.9, "galv"), cylinder(0.042, 0.02, "galv_dark", 10, at=(0, 2.9, 0))]
	p.append(plate(rounded(0.46, 0.62, 0.05), 0.0, 0.012, "sign_yellow", (0.0, 2.52, 0.042)))
	p.append(plate(rounded(0.40, 0.36, 0.035), 0.012, 0.016, "sign_blue", (0.0, 2.62, 0.042)))
	p.append(plate(rounded(0.26, 0.17, 0.035), 0.016, 0.020, "sign_white", (0.0, 2.63, 0.042)))
	for x in (-0.062, 0.062):
		p.append(plate(rounded(0.095, 0.065, 0.01, 2), 0.020, 0.023, "sign_blue", (x, 2.655, 0.042)))
		p.append(cylinder(0.022, 0.006, "sign_white", 10).rot("x", math.pi / 2).move(x * 1.2, 2.535, 0.058))
	for k in range(2):
		p.append(plate(rounded(0.34 - 0.10 * k, 0.03, 0.005, 1), 0.012, 0.016, "steel_black", (-0.05 * k, 2.37 - 0.055 * k, 0.042)))
	p.append(panel(0.24, 0.36, 0.03, "steel_black", 0.006, at=(0, 1.45, 0.055)))
	p.append(box(0.20, 0.32, 0.006, "sign_white", at=(0, 1.45, 0.072)))
	for y in (2.36, 2.72, 1.36, 1.54):
		p.append(cylinder(0.046, 0.03, "galv_dark", 10, at=(0, y, 0)))
	put("BusStopSign", p)


# ---------------------------------------------------------------- the park

def bench():
	"""A park bench: timber slats on cast black frames, facing +z."""
	p = []
	for x in (-0.72, 0.72):
		p.append(tube([(x, 0.0, 0.26), (x, 0.40, 0.21), (x, 0.435, 0.16), (x, 0.42, -0.14), (x, 0.52, -0.22), (x, 0.86, -0.32)], 0.024, "steel_black", 6))
		p.append(tube([(x, 0.0, -0.27), (x, 0.30, -0.17), (x, 0.42, -0.12)], 0.024, "steel_black", 6))
		p.append(tube([(x, 0.40, 0.21), (x, 0.60, 0.21), (x, 0.655, 0.16), (x, 0.655, -0.10), (x, 0.62, -0.25)], 0.021, "steel_black", 6))
		for z in (0.26, -0.27):
			p.append(panel(0.10, 0.014, 0.12, "steel_black", 0.003, at=(x, 0.007, z)))
	for i in range(5):
		p.append(panel(1.8, 0.034, 0.075, "timber", 0.009, at=(0, 0.462 + 0.006 * abs(i - 2) - (0.012 if i == 4 else 0), -0.13 + i * 0.087)))
	for i in range(4):
		p.append(panel(1.8, 0.078, 0.030, "timber", 0.009).rot("x", -0.27).move(0, 0.565 + i * 0.090, -0.215 - i * 0.026))
	put("ParkBench", p)


def park_bin():
	"""A 240 L wheelie bin in the council's slatted steel surround, a curved
	hood over it with a chute front and back."""
	p = [box(0.60, 0.92, 0.60, "bin_green", 0.05, at=(0, 0.52, 0))]
	for x in (-0.34, 0.34):
		for z in (-0.34, 0.34):
			p.append(box(0.05, 1.12, 0.05, "steel_black", at=(x, 0.56, z)))
	for s in (-1, 1):
		for i in range(7):
			u = -0.27 + i * 0.09
			p.append(box(0.055, 0.90, 0.012, "steel_black", at=(u, 0.56, 0.342 * s)))
			p.append(box(0.012, 0.90, 0.055, "steel_black", at=(0.342 * s, 0.56, u)))
		for y in (0.12, 1.01):
			p.append(box(0.68, 0.045, 0.02, "steel_black", at=(0, y, 0.345 * s)))
			p.append(box(0.02, 0.045, 0.68, "steel_black", at=(0.345 * s, y, 0)))
	p.append(skin(lambda u, v: ((u - 0.5) * 0.78, 1.16 + 0.20 * math.sin(math.pi * v), (v - 0.5) * 0.80), 1, 10, 0.03, "bin_lid"))
	for s in (-1, 1):
		p.append(plate([(0.37 * math.cos(math.pi * k / 10), 1.13 + 0.215 * math.sin(math.pi * k / 10)) for k in range(11)], 0.355 * s - 0.012, 0.355 * s + 0.012, "bin_lid", (0, 0, 0)).rot("y", math.pi / 2))
	p.append(plate(rounded(0.24, 0.24, 0.02), 0.0, 0.010, "sign_white", (0, 0.62, 0.350)))
	p.append(plate(rounded(0.20, 0.06, 0.01, 2), 0.010, 0.014, "bin_green", (0, 0.68, 0.350)))
	put("ParkBin", p)


def bubbler():
	"""A stainless drinking fountain: a leaning column, a dished bowl with its
	bubbler and push button, a bottle tap, and a dog bowl at its foot."""
	p = [cylinder(0.27, 0.05, "concrete", segs=16)]
	p.append(lathe([(0.115, 0.05), (0.115, 0.07), (0.085, 0.085), (0.075, 0.55), (0.085, 0.80), (0.12, 0.88)], 16, "stainless", cap_bottom=False))
	p.append(lathe([(0.0, 0.915), (0.09, 0.92), (0.165, 0.955), (0.185, 0.985), (0.200, 0.985), (0.205, 0.965), (0.17, 0.90), (0.10, 0.875), (0.0, 0.875)], 20, "stainless"))
	p.append(tube([(0, 0.92, -0.10), (0, 1.03, -0.10), (0, 1.055, -0.08), (0, 1.045, -0.05)], 0.013, "stainless", 7))
	p.append(cylinder(0.022, 0.03, "galv_dark", 10).rot("x", math.pi / 2).move(0, 0.935, 0.185))
	p.append(tube([(0.07, 0.72, 0), (0.16, 0.73, 0), (0.17, 0.70, 0)], 0.013, "stainless", 6))
	p.append(lathe([(0.0, 0.085), (0.10, 0.09), (0.135, 0.15), (0.15, 0.15), (0.15, 0.135), (0.115, 0.055), (0.0, 0.055)], 16, "stainless").move(0, 0, 0.30))
	p.append(tube([(0, 0.30, 0.07), (0, 0.27, 0.20), (0, 0.23, 0.22)], 0.011, "stainless", 6))
	put("Bubbler", p)


def table(at=(0, 0, 0)):
	x0, y0, z0 = at
	p = []
	for i in range(6):
		p.append(panel(1.9, 0.040, 0.122, "timber", 0.009, at=(x0, y0 + 0.75, z0 - 0.325 + i * 0.13)))
	for s in (-1, 1):
		for i in range(2):
			p.append(panel(1.9, 0.040, 0.132, "timber", 0.009, at=(x0, y0 + 0.45, z0 + s * (0.60 + i * 0.14))))
	for x in (-0.68, 0.68):
		for s in (-1, 1):
			p.append(tube([(x0 + x, y0 + 0.0, z0 + 0.52 * s), (x0 + x, y0 + 0.42, z0 + 0.40 * s), (x0 + x, y0 + 0.70, z0 + 0.30 * s)], 0.026, "steel_black", 6))
			p.append(panel(0.10, 0.012, 0.12, "steel_black", at=(x0 + x, y0 + 0.006, z0 + 0.52 * s)))
		p.append(box(0.05, 0.035, 1.56, "steel_black", at=(x0 + x, y0 + 0.412, z0)))
		p.append(box(0.05, 0.035, 0.74, "steel_black", at=(x0 + x, y0 + 0.712, z0)))
	return p


def picnic_table():
	put("PicnicTable", [panel(2.6, 0.08, 2.4, "concrete", 0.012, at=(0, 0.04, 0))] + table((0, 0.08, 0)))


def bbq_shelter():
	"""The park's electric BBQ under a hipped steel roof on four posts: a
	stainless bench with two hotplates in a block plinth. 6.4 x 5.2 m."""
	p = [panel(6.4, 0.1, 5.2, "concrete", 0.015, at=(0, 0.05, 0))]
	for x in (-2.3, 2.3):
		for z in (-1.8, 1.8):
			p.append(box(0.12, 2.55, 0.12, "steel_black", 0.01, at=(x, 1.375, z)))
			p.append(panel(0.24, 0.016, 0.24, "steel_black", at=(x, 0.108, z)))
			for dx, dz in ((-1, 0), (0, -1)):      # (knee braces up to the beams)
				sx, sz = (1 if x > 0 else -1), (1 if z > 0 else -1)
				p.append(tube([(x, 2.15, z), (x + dx * sx * 0.45, 2.58, z + dz * sz * 0.45)], 0.03, "steel_black", 5))
	EX, EZ, Y0, Y1, RX = 2.95, 2.45, 2.66, 3.62, 0.62
	for z in (-1.8, 1.8):
		p.append(box(5.3, 0.16, 0.08, "steel_black", at=(0, 2.63, z)))
	for x in (-2.3, 2.3):
		p.append(box(0.08, 0.16, 4.3, "steel_black", at=(x, 2.63, 0)))
	# the four roof planes, ribbed down their fall, capped along the ridge and hips
	eave = [(-EX, -EZ), (EX, -EZ), (EX, EZ), (-EX, EZ)]
	top = [(-RX, 0), (RX, 0), (RX, 0), (-RX, 0)]
	for k in range(4):
		(ax, az), (bx, bz) = eave[k], eave[(k + 1) % 4]
		(cx, cz), (dx, dz) = top[(k + 1) % 4], top[k]
		p.append(skin(lambda u, v, q=(ax, az, bx, bz, cx, cz, dx, dz): ((q[0] + (q[2] - q[0]) * u) * (1 - v) + (q[6] + (q[4] - q[6]) * u) * v, Y0 + 0.05 + (Y1 - Y0) * v,
			(q[1] + (q[3] - q[1]) * u) * (1 - v) + (q[7] + (q[5] - q[7]) * u) * v), 4, 2, 0.03, "bbq_roof"))
		p.append(tube([(ax, Y0 + 0.07, az), (dx, Y1 + 0.07, dz)], 0.045, "bbq_roof", 6))
		p.append(tube([(ax, Y0 + 0.03, az), (bx, Y0 + 0.03, bz)], 0.055, "galv", 6))
		n = 14
		for i in range(1, n):
			u = i / n
			ex, ez = ax + (bx - ax) * u, az + (bz - az) * u
			ln = abs(bx - ax) + abs(bz - az)
			run = min(u, 1 - u) * ln      # (how far up before it meets the hip)
			f = min(1.0, run / (EX - RX if abs(bz - az) < 0.01 else EZ))
			hx, hz = (ex, az * (1 - f)) if abs(bz - az) < 0.01 else (ax + ((RX if ax > 0 else -RX) - ax) * f, ez)
			p.append(tube([(ex, Y0 + 0.07, ez), (hx, Y0 + 0.07 + (Y1 - Y0) * f, hz)], 0.018, "bbq_roof", 3))
	p.append(tube([(-RX, Y1 + 0.07, 0), (RX, Y1 + 0.07, 0)], 0.055, "bbq_roof", 6))
	# the BBQ
	for r_ in range(4):
		for k in range(4):
			w = 0.355
			x = -0.54 + k * 0.36
			p.append(box(w - 0.012, 0.188, 0.70, "concrete", 0.008, at=(x, 0.20 + r_ * 0.20, 0)))
	p.append(panel(1.62, 0.05, 0.86, "stainless", 0.010, at=(0, 0.925, 0)))
	for x in (-0.38, 0.38):
		p.append(panel(0.60, 0.014, 0.52, "galv_dark", 0.004, at=(x, 0.955, -0.05)))
		p.append(panel(0.54, 0.014, 0.46, "steel_black", 0.004, at=(x, 0.962, -0.05)))
		p.append(cylinder(0.024, 0.02, "sign_red", 10, at=(x, 0.95, 0.34)))
	p.append(plate(rounded(0.42, 0.28, 0.02), 0.0, 0.008, "sign_white", (0, 0.55, 0.352)))
	p.append(plate(rounded(0.36, 0.07, 0.01, 2), 0.008, 0.012, "sign_blue", (0, 0.62, 0.352)))
	put("BBQShelter", p)


# ---------------------------------------------------------------- signs and bits

def street_sign():
	"""A street name blade (blue, white border) on a galvanised post; the game
	letters the name on (+z face) in Label3D."""
	p = [post(0.030, 2.72, "galv"), lathe([(0.032, 2.72), (0.030, 2.74), (0.0, 2.75)], 10, "galv_dark", cap_bottom=False)]
	p.append(plate(rounded(1.1, 0.20, 0.025, 3), -0.013, 0.013, "sign_white", (0.5, 2.6, 0)))
	p.append(plate(rounded(1.065, 0.165, 0.018, 3), -0.0175, 0.0175, "sign_blue", (0.5, 2.6, 0)))
	for y in (2.54, 2.66):
		p.append(cylinder(0.037, 0.022, "galv_dark", 10, at=(0, y, 0)))
	put("StreetSign", p)


def words(text, high, at, mat):
	"""Lettering as flat shapes facing +z, capitals `high` m, centred on `at`."""
	cu = bpy.data.curves.new("words", "FONT")
	cu.body, cu.align_x, cu.size, cu.resolution_u = text, "CENTER", high / 0.70, 3
	cu.offset = 0.004
	o = bpy.data.objects.new("words", cu)
	bpy.context.scene.collection.objects.link(o)
	bpy.context.view_layer.update()
	me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
	p = Piece(mat)
	p.wound = True
	p.bm.from_mesh(me)
	bpy.data.objects.remove(o)
	return p.move(*at)


def give_way_sign():
	"""Give way: the red-bordered white triangle, point down, corners rounded."""
	def tri(s, r):
		out = []
		for k in range(3):
			a = math.radians(-90 + 120 * k)
			cx, cy = math.cos(a) * s, math.sin(a) * s
			out += [(cx + r * math.cos(a + math.radians(d)), cy + r * math.sin(a + math.radians(d))) for d in (-60, -20, 20, 60)]
		return out
	p = [post(0.030, 2.42, "galv"), cylinder(0.032, 0.012, "galv_dark", 10, at=(0, 2.42, 0))]
	p.append(plate(tri(0.36, 0.05), 0.030, 0.036, "galv_dark", (0, 2.1, 0)))
	p.append(plate(tri(0.36, 0.05), 0.036, 0.040, "sign_red", (0, 2.1, 0)))
	p.append(plate(tri(0.275, 0.012), 0.040, 0.044, "sign_white", (0, 2.1, 0)))
	p.append(words("GIVE", 0.115, (0, 2.150, 0.0445), "sign_black"))
	p.append(words("WAY", 0.088, (0, 2.042, 0.0445), "sign_black"))
	for y in (2.0, 2.2):
		p.append(box(0.20, 0.03, 0.02, "galv_dark", at=(0, y, 0.024)))
		p.append(cylinder(0.036, 0.03, "galv_dark", 10, at=(0, y - 0.015, 0)))
	put("GiveWaySign", p)


def timber_bollard():
	"""A square hardwood bollard, its top weathered off to a low pyramid, a
	reflector let into two faces."""
	p = [lathe([(0.106, 0.0), (0.106, 0.72), (0.096, 0.73), (0.096, 0.755), (0.106, 0.765), (0.106, 0.87), (0.0, 0.915)], 4, "timber").rot("y", math.pi / 4)]
	p[0].paint("timber_dark", lambda c: 0.725 < c.y < 0.77)
	for s in (-1, 1):
		p.append(box(0.05, 0.05, 0.006, "sign_red" if s > 0 else "sign_white", at=(0, 0.64, 0.076 * s)))
	put("TimberBollard", p)


def bike_hoop():
	arc = [(-0.35 * math.cos(math.pi * k / 12), 0.55 + 0.27 * math.sin(math.pi * k / 12), 0) for k in range(13)]
	p = [tube([(-0.35, 0, 0)] + arc + [(0.35, 0, 0)], 0.025, "galv", 8, cap=False)]
	for x in (-0.35, 0.35):
		p.append(cylinder(0.07, 0.012, "galv_dark", 12, at=(x, 0, 0)))
		p += [b.move(x, 0, 0) for b in bolts(0.05, 0.008, 3)]
	p.append(tube([(-0.35, 0.28, 0), (0.35, 0.28, 0)], 0.018, "galv", 6))
	put("BikeHoop", p)


RAIL = 3.0


def riverwalk_rail():
	"""A 3 m bay of the riverwalk's balustrade: flat steel posts leaning in at
	the top, a broad timber handrail, tensioned stainless wires. Along x."""
	p = []
	for x in (-RAIL / 2, 0.0, RAIL / 2):
		p.append(box(0.016, 1.02, 0.09, "steel_black", at=(x, 0.51, 0)))
		p.append(box(0.10, 0.012, 0.16, "steel_black", at=(x, 0.006, 0)))
		p.append(box(0.10, 0.010, 0.10, "steel_black", at=(x, 1.035, 0)))
	p.append(panel(RAIL + 0.02, 0.045, 0.145, "timber", 0.012, at=(0, 1.062, 0)))
	for k in range(8):
		p.append(tube([(-RAIL / 2, 0.12 + k * 0.115, 0), (RAIL / 2, 0.12 + k * 0.115, 0)], 0.006, "galv", 3, cap=False))
	put("RiverwalkRail", p)


def main():
	reset()
	street_light()
	park_light()
	bus_shelter()
	bus_stop_sign()
	bench()
	park_bin()
	bubbler()
	picnic_table()
	bbq_shelter()
	street_sign()
	give_way_sign()
	timber_bollard()
	bike_hoop()
	riverwalk_rail()
	tot = 0
	for o in bpy.context.scene.objects:
		if o.type == "MESH":
			t = tri_count([o])
			tot += t
			print("  %-18s %5d triangles" % (o.name, t))
	print("  total %d" % tot)
	if "--shape" not in sys.argv:     # (--shape: a quick look without the paint bake)
		paint.bake(OUT.replace(".glb", "_paint.webp"), mud=0.15, scale=1.0)
	for n, k in (("StreetLight", 150), ("ParkLight", 150), ("ParkBench", 220), ("BBQShelter", 700)):      # (past 90 m)
		lower(n, n + "Low", k)
	export_glb(OUT, ao=True, uv=True)
	print("wrote", OUT)


if __name__ == "__main__":
	main()
