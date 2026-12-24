"""Three dual-cab utes you can jump in and drive when you knock off
(assets/cars/utes.glb), and that turn up in the traffic and the kerbs:

Run:  python tools/blender/utes.py [--preview DIR]

  Hilux     Toyota HiLux SR5 (N80, the 2018 face): a big six-sided grille in a
            chrome surround, lamps swept back into the guards, fogs in arrow
            shaped pockets, twin-spoke alloys, chrome mirrors, handles,
            sports bar and step bumper.
  Ranger    Ford Ranger XLT (P703, 2022 on): the flat high bonnet, twin chrome
            bars running out into the big C lamps, black arch mouldings.
  Shark     BYD Shark 6 (2024 on): the widest and most upright, a light bar
            right across the nose and tailgate, a closed black face with BYD
            on it, black cladding, bladed alloys.

utebody.py makes the skin, utedress.py what's drawn on it.

For each:
  <Name>        the whole ute (parked, and the traffic)
  <Name>Body    without its wheels, for driving: the game spins and steers
  <Name>Plate   its front number plate, for the Body (a bull bar hides it)
  <Name>Wheel   one wheel, centred, axle along x, rim face towards +x
  <Name>Lite    a lighter whole ute for the far kerbs and the traffic
  <Name>Under   what's under it, for the Body: chassis rails and cross
                members, the front diff and its half shafts, control arms and
                coil-overs, the sump guard (the Shark: its battery pack),
                gearbox and transfer case, tailshafts, fuel tank, exhaust and
                the tow bar. Same origin as the Body; parent it to the Body.
  <Name>AxleR   the rear axle, origin at the axle's centre (put it at
                (0, r, zr) and roll it with the rear wheels): the Hilux and
                Ranger a live beam axle with its diff pumpkin, drums, leaf
                springs and shocks; the Shark (independent rear) its e-motor
                and diff housing, half shafts, arms and coil springs.
  <Name>WheelLow    the wheel aired down to about 18 psi: a little lower,
                the sidewalls bulged; round all the way, so it can spin
  <Name>WheelBulge  the aired-down tyre's squashed bottom: the flat contact
                patch and the sidewall bulge over it. Doesn't spin: put it at
                the hub, not under the spinning wheel.

The arches are deep wells with a dark liner and an inner wall, room for the
wheels to ride 13 cm up into them (the flares cover the tyre's top).

Each model's origin is on the road under its middle, front towards +z, as
tools/blender/cars.py. Paint is "body" (the game picks the colour); the
rest is painted by part name (scripts/utes.gd).
"""
import math
import os
import sys

import bpy  # noqa: F401  (before bmesh, which it provides)
import bmesh

sys.path.insert(0, os.path.dirname(__file__))
import paint  # noqa: E402
import utedress  # noqa: E402
from kit import Piece, box, build, cylinder, export_glb, lathe, lower, reset, sphere, tri_count, tube  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "cars", "utes.glb")

PALETTE = {
	"body": "f4f4f2", "glass": "26323d", "tyre": "1e1e1e", "rim": "b9bfc4", "rim_dark": "3a3e44", "light": "eef3f6",
	"drl": "ffffff", "tail": "c8282a", "tail_hi": "ff5a4a", "amber": "ff9a1f", "trim": "25282c", "chrome": "d8dde2", "grille": "1a1c1f",
	"plate": "f4f4f2", "liner": "2c2e31", "skid": "9aa0a6", "badge": "d8dde2", "hook": "c23a2e", "ford_blue": "1f4f9a",
	"chassis": "26282b", "diff": "4a4d52", "spring": "1b1d20", "shock": "3a3e44", "drum": "6b6460",
	"exhaust": "8a847b", "battery": "39424d", "well": "1c1d1f", "lamp_in": "2e343b",
}

# The three utes, in metres off their brochures (length, half width, height, wheelbase, front overhang, track,
# tyre and rim), and their shape off photos: `plan` half the width along the car, `shoulder` the line under
# the windows, `sill`, `bonnet` the middle of it, `dome` the bonnet's pressings from the guard in, `side` how
# far the doors fall in from the widest line (sill to shoulder), `sweep` how far the nose's corners sweep
# back, `face` and `rear` how the nose and tailgate lean (by height), `cab` its half width, windscreen and
# back line from belt to roof, `win` the windows, `doors` the shut lines.
SPECS = {
	"Hilux": dict(L=5.33, hw=0.9275, H=1.815, wb=3.085, front=0.985, track=1.55, r=0.39, tw=0.265, gap=0.07,
		plan=[(2.665, 0.895), (2.2, 0.915), (1.6, 0.922), (0.5, 0.918), (-1.4, 0.922), (-2.665, 0.895)],
		shoulder=[(2.665, 1.03), (2.2, 1.125), (1.6, 1.19), (1.1, 1.225), (0, 1.24), (-1.2, 1.265), (-2.665, 1.285)],
		sill=[(2.665, 0.47), (1.2, 0.46), (-0.95, 0.47), (-1.9, 0.51), (-2.665, 0.64)],
		bonnet=[(2.665, 1.07), (2.45, 1.135), (2.0, 1.21), (1.5, 1.265), (1.2, 1.285)],
		dome=[(0.95, 0.014), (0.86, 0.018), (0.72, 0.004), (0.62, 0.022), (0.40, 0.030), (0, 0.034)],
		side=[(0, 0.045), (0.07, 0.018), (0.2, 0.010), (0.42, 0.016), (0.66, 0.010), (0.78, 0.0), (0.88, 0.004), (0.95, 0.018), (1, 0.045)],
		bulge=0.016, sweep=(0.33, 2.6), face=[(0.46, 0.13), (0.53, 0.05), (0.60, 0.02), (0.68, 0), (0.76, 0.02), (0.90, 0.035), (1.02, 0.06), (1.05, 0.10)],
		rear=[(0.6, 0.02), (0.72, 0), (1.1, 0.0), (1.25, 0.03)], tail_sweep=0.05,
		cowl_z=1.42, back_z=-0.875, floor=0.80, belt=1.24,
		cab=dict(half=[(0, 0.865), (0.25, 0.845), (1, 0.655)], edge=1.735, screen=[(0, 1.44), (0.5, 1.06), (1, 0.67)], back=[(0, -0.865), (1, -0.76)], bow=0.17),
		win=dict(y0=1.262, y1=1.675, a=0.075, a_top=0.10, lift=0.025, rear=(-0.70, -0.63), rise=0.045, b=0.08, chrome="chrome", wy0=1.305, ww=(0.755, 0.60)),
		doors=dict(front=1.12, rear=-0.79, arch=0.05, hz=0.14, hy=1.10, handle="chrome"), step="trim",
		mirror=dict(z=0.95, y=1.285, w=0.20, h=0.165, d=0.15, mat="chrome"), gate=0.735, rim="rim", rim_r=0.236, spokes=6, alloy="split", bar="chrome", fuel=(-1.33, 1.08)),
	"Ranger": dict(L=5.37, hw=0.959, H=1.884, wb=3.27, front=0.925, track=1.62, r=0.395, tw=0.265, gap=0.075,
		plan=[(2.685, 0.945), (2.2, 0.952), (1.6, 0.948), (0.5, 0.940), (-1.4, 0.948), (-2.685, 0.925)],
		shoulder=[(2.685, 1.14), (2.2, 1.195), (1.6, 1.24), (1.1, 1.262), (0, 1.28), (-1.2, 1.31), (-2.685, 1.33)],
		sill=[(2.685, 0.47), (1.2, 0.47), (-0.95, 0.48), (-1.9, 0.54), (-2.685, 0.68)],
		bonnet=[(2.685, 1.17), (2.45, 1.225), (2.0, 1.275), (1.5, 1.31), (1.2, 1.32)],
		dome=[(0.95, 0.020), (0.86, 0.030), (0.76, 0.026), (0.66, 0.002), (0.50, 0.014), (0, 0.018)],
		side=[(0, 0.040), (0.07, 0.014), (0.2, 0.006), (0.36, 0.012), (0.58, 0.028), (0.70, 0.020), (0.80, 0.002), (0.86, 0), (0.94, 0.014), (1, 0.040)],
		bulge=0.010, sweep=(0.20, 3.4), face=[(0.44, 0.10), (0.52, 0.02), (0.62, 0), (0.78, 0.012), (0.95, 0.02), (1.08, 0.03), (1.15, 0.07), (1.18, 0.10)],
		rear=[(0.6, 0.02), (0.72, 0), (1.1, 0.0), (1.29, 0.025)], tail_sweep=0.04,
		cowl_z=1.42, back_z=-0.895, floor=0.82, belt=1.275,
		cab=dict(half=[(0, 0.892), (0.25, 0.875), (1, 0.695)], edge=1.80, screen=[(0, 1.445), (0.5, 1.03), (1, 0.59)], back=[(0, -0.885), (1, -0.80)], bow=0.14),
		win=dict(y0=1.302, y1=1.74, a=0.075, a_top=0.10, lift=0.02, rear=(-0.75, -0.70), rise=0.025, b=-0.02, wy0=1.34, ww=(0.785, 0.64)),
		doors=dict(front=1.04, rear=-0.81, arch=0.05, hz=0.14, hy=1.145, handle="body"), step="trim",
		mirror=dict(z=0.93, y=1.335, w=0.205, h=0.18, d=0.16, mat="body"), gate=0.755, fuel=(-1.45, 1.12),
		flare_mat="trim", flare_w=0.062, flare_out=0.022, rim="rim", rim_r=0.225, spokes=6, alloy="chunky", bar="trim"),
	"Shark": dict(L=5.457, hw=0.9855, H=1.925, wb=3.26, front=0.98, track=1.67, r=0.405, tw=0.275, gap=0.075,
		plan=[(2.729, 0.965), (2.2, 0.978), (1.6, 0.972), (0.5, 0.965), (-1.4, 0.972), (-2.729, 0.955)],
		shoulder=[(2.729, 1.14), (2.2, 1.205), (1.6, 1.255), (1.1, 1.28), (0, 1.30), (-1.2, 1.335), (-2.729, 1.355)],
		sill=[(2.729, 0.43), (2.2, 0.45), (1.2, 0.48), (-0.95, 0.49), (-1.9, 0.55), (-2.729, 0.70)],
		bonnet=[(2.729, 1.175), (2.5, 1.235), (2.0, 1.29), (1.5, 1.33), (1.2, 1.34)],
		dome=[(0.95, 0.018), (0.86, 0.024), (0.74, 0.006), (0.64, 0.020), (0.40, 0.026), (0, 0.028)],
		side=[(0, 0.035), (0.07, 0.012), (0.2, 0.006), (0.40, 0.018), (0.62, 0.022), (0.74, 0.006), (0.80, 0), (0.88, 0.006), (0.95, 0.018), (1, 0.045)],
		bulge=0.010, sweep=(0.24, 3.0), face=[(0.40, 0.09), (0.47, 0.02), (0.62, 0), (0.78, 0.018), (0.95, 0.022), (1.10, 0.035), (1.15, 0.07), (1.18, 0.10)],
		rear=[(0.6, 0.02), (0.72, 0), (1.1, 0.0), (1.30, 0.03)], tail_sweep=0.045,
		cowl_z=1.45, back_z=-0.945, floor=0.83, belt=1.295,
		cab=dict(half=[(0, 0.92), (0.25, 0.90), (1, 0.71)], edge=1.84, screen=[(0, 1.475), (0.5, 1.09), (1, 0.69)], back=[(0, -0.935), (1, -0.85)], bow=0.15),
		win=dict(y0=1.322, y1=1.78, a=0.075, a_top=0.10, lift=0.02, rear=(-0.79, -0.75), rise=0.03, b=-0.01, wy0=1.36, ww=(0.81, 0.655)),
		doors=dict(front=1.10, rear=-0.85, arch=0.05, hz=0.14, hy=1.165, handle="body"), step="trim",
		mirror=dict(z=0.94, y=1.355, w=0.205, h=0.17, d=0.16, mat="trim"), gate=0.78, gate_handle=None, fuel=(-1.50, 1.13),
		flare_mat="trim", flare_w=0.078, flare_out=0.026, rim="rim_dark", rim_r=0.235, spokes=5, alloy="blade", bar="trim"),
}


def put(name, pieces):
	o = build(name, pieces, PALETTE, None, crease=32)
	o["ao_floor"] = 0.7       # (paint is smooth panels between few corners: full shading would smear)
	o["ao_panel"] = 0.8
	return o


# ------------------------------------------------------------------ shapes

def profile_x(poly, x0, x1, mat):
	"""A side profile [(z, y)] run across from x0 to x1."""
	p = Piece(mat)
	bm = p.bm
	a = [bm.verts.new((x0, y, z)) for z, y in poly]
	b = [bm.verts.new((x1, y, z)) for z, y in poly]
	n = len(poly)
	for i in range(n):
		j = (i + 1) % n
		bm.faces.new((a[i], a[j], b[j], b[i]))
	bm.faces.new(list(reversed(a)))
	bm.faces.new(b)
	return p


def arc(cz, cy, r, a0, a1, steps):
	"""Points round a wheel arch in the side view: angle 0 straight up, +
	towards the front (+z)."""
	return [(cz + math.sin(math.radians(a0 + (a1 - a0) * i / steps)) * r,
		cy + math.cos(math.radians(a0 + (a1 - a0) * i / steps)) * r) for i in range(steps + 1)]


# ------------------------------------------------------------------ wheels

LITE_WHEEL = False


def spoke(r0, r1, w0, w1, x0, x1, deep, mat, turn=0.0, lean=0.0):
	"""One spoke: a tapered bar from r0 to r1, w0 wide at the hub and w1 at the rim, dished from x0 out to
	x1, `lean` shifting its outer end round (m)."""
	n = 1 if LITE_WHEEL else 4
	p = Piece(mat)
	rows = []
	for i in range(n + 1):
		t = i / n
		r = r0 + (r1 - r0) * t
		w = (w0 + (w1 - w0) * t) / 2
		x = x0 + (x1 - x0) * math.sin(t * math.pi / 2)
		c = lean * t
		rows.append([p.bm.verts.new(q) for q in ((x - deep, r, c - w), (x - 0.004, r, c - w), (x, r, c - w * 0.6), (x, r, c + w * 0.6), (x - 0.004, r, c + w), (x - deep, r, c + w))])
	for u, v in zip(rows, rows[1:]):
		for k in range(5):
			p.bm.faces.new((u[k], u[k + 1], v[k + 1], v[k]))
	return p.rot("x", turn)


def wheel(s, lite=False):
	"""One wheel: a road-terrain tyre (rounded shoulders, grooves, a rim
	protector) and the alloy off the real one on the outer (+x) face."""
	global LITE_WHEEL
	LITE_WHEEL = lite
	r, w = s["r"], s["tw"]
	segs = 12 if lite else 32
	rr = s["rim_r"]
	h = w / 2
	p = []
	prof = [(rr, -h + 0.02), (rr + 0.012, -h + 0.006), (rr + (r - rr) * 0.45, -h - 0.004), (r - 0.035, -h + 0.008), (r - 0.012, -h + 0.03), (r, -h + 0.062)]
	if lite:
		prof = [prof[0], prof[2], prof[3], prof[5]]
	else:
		for g in (-0.045, 0.045):
			prof += [(r, g - 0.006), (r - 0.010, g - 0.004), (r - 0.010, g + 0.004), (r, g + 0.006)]
	prof += [(a, -b) for a, b in reversed(prof[:4 if lite else 6])]
	p.append(lathe(prof, segs, "tyre", cap_top=False, cap_bottom=False).rot("z", -math.pi / 2))
	if not lite:
		# the shoulder blocks
		n = 32
		for i in range(n):
			a = 2 * math.pi * (i + 0.5) / n
			for side in (1, -1):
				b = box(0.052, 0.012, 0.050, "tyre", at=(side * (h - 0.034), r - 0.004, 0))
				b.warp(lambda v: (v.x, v.y - 0.016 * max(0.0, (abs(v.x) - h + 0.034) / 0.026), v.z))
				p.append(b.rot("x", a + (0.05 if side > 0 else 0.0)))
	# the barrel, its lip, and the brake disc behind the spokes
	face = h - 0.012
	p.append(lathe([(rr + 0.004, face), (rr - 0.022, face - 0.05)] if lite else [(rr - 0.004, face - 0.004), (rr + 0.010, face), (rr - 0.004, face + 0.004), (rr - 0.016, face - 0.006), (rr - 0.022, face - 0.05), (rr - 0.030, 0.0)],
		segs, s["rim"], cap_top=False, cap_bottom=False).rot("z", -math.pi / 2))
	p.append(cylinder(rr - 0.018, 0.012, "liner", segs).rot("z", -math.pi / 2).move(-0.02, 0, 0))
	if not lite:
		p.append(cylinder(rr * 0.72, 0.012, "drum", segs).rot("z", -math.pi / 2).move(0.0, 0, 0))
		p.append(box(0.05, 0.12, 0.09, "shock", bevel=0.01).rot("x", 0.0).move(0.02, 0.0, -rr * 0.62))
	xh, xr = face - 0.030, face - 0.008
	k = s["spokes"]
	for i in range(k):
		a = 2 * math.pi * i / k
		kind = s["alloy"]
		if kind == "split":        # (each spoke a machined pair, dark between)
			if not lite:
				p.append(spoke(0.045, rr - 0.012, 0.050, 0.075, xh - 0.012, xr - 0.014, 0.020, "rim_dark", a))
			for d in (1, -1):
				p.append(spoke(0.045, rr - 0.008, 0.024, 0.030, xh, xr, 0.030, "rim", a, d * 0.034))
		elif kind == "chunky":
			p.append(spoke(0.045, rr - 0.008, 0.052, 0.074, xh, xr, 0.034, "rim", a))
			if not lite:
				p.append(spoke(0.10, rr - 0.035, 0.012, 0.034, xh + 0.004, xr + 0.0015, 0.006, "rim_dark", a))
		else:                      # blades: machined on one side, dark on the other
			p.append(spoke(0.045, rr - 0.008, 0.066, 0.110, xh - 0.006, xr - 0.004, 0.030, "rim_dark", a, 0.02))
			p.append(spoke(0.055, rr - 0.008, 0.018, 0.034, xh, xr, 0.012, "rim", a, 0.055))
			if not lite:
				p.append(spoke(0.055, rr - 0.008, 0.012, 0.016, xh, xr, 0.012, "rim", a, -0.030))
	p.append(lathe([(0.0, xh - 0.04), (0.075, xh - 0.04), (0.072, xh - 0.004), (0.060, xh + 0.002), (0.036, xh + 0.002)], 8 if lite else 18, s["rim"], cap_top=False).rot("z", -math.pi / 2))
	if not lite:
		p.append(lathe([(0.0, xh), (0.036, xh), (0.034, xh + 0.010), (0.0, xh + 0.012)], 16, "rim_dark").rot("z", -math.pi / 2))
		p.append(cylinder(0.016, 0.003, "badge", 10).rot("z", -math.pi / 2).move(xh + 0.011, 0, 0))
		for i in range(6):
			a = 2 * math.pi * (i + 0.5) / 6
			p.append(cylinder(0.011, 0.012, "rim_dark", 6).rot("z", -math.pi / 2).move(xh - 0.004, math.cos(a) * 0.054, math.sin(a) * 0.054))
	return p


def wheels_at(s, lite):
	out = []
	zf = s["L"] / 2 - s["front"]
	zr = zf - s["wb"]
	for z in (zf, zr):
		for side in (1, -1):
			for pc in wheel(s, lite):
				if side < 0:
					pc.rot("y", math.pi)
				pc.move(side * s["track"] / 2, s["r"], z)
				out.append(pc)
	return out


# ------------------------------------------------------------------ the body

def body(name, s, lite=False, mid=False, bar=True, plate=True):
	"""The body with everything on it (utebody.py, utedress.py), and its wheel arches."""
	u = utedress.dress(name, s, lite, mid)
	p = u.p + (u.front_plate if plate else [])
	for z in (u.zf, u.zr):
		p += wells(s, z, u.R, lite or mid, u)
	if bar:
		sports_bar(p, s, lite)
	return p


def _ccw(poly):
	"""(profile_x is happy either way round; drops repeated points)"""
	out = []
	for q in poly:
		if not out or abs(out[-1][0] - q[0]) > 1e-4 or abs(out[-1][1] - q[1]) > 1e-4:
			out.append(q)
	if len(out) > 2 and abs(out[0][0] - out[-1][0]) < 1e-4 and abs(out[0][1] - out[-1][1]) < 1e-4:
		out.pop()
	return out


def sports_bar(p, s, lite=False):
	"""The hoop behind the cab: twin tubes over the tub, sweeping down each side to a foot on the rail."""
	mat = s["bar"]
	n = 5 if lite else 9
	x = s["hw"] - 0.085
	tub = 1.0
	for z, y in s["shoulder"]:
		if z < 0:
			tub = y
	y1 = s["H"] - 0.20
	z = s["back_z"] - 0.16
	xt = s["cab"]["half"][-1][1] + 0.03
	for side in (1, -1):
		p.append(tube([(side * x, tub + 0.02, z - 0.62), (side * (x - 0.01), tub + 0.10, z - 0.50), (side * (x - 0.06), y1 - 0.17, z - 0.16),
			(side * (xt + 0.03), y1 - 0.04, z - 0.03), (side * (xt - 0.06), y1, z)], 0.036, mat, n))
		p.append(tube([(side * (x - 0.005), tub + 0.02, z - 0.02), (side * (x - 0.05), y1 - 0.20, z + 0.0), (side * (xt + 0.035), y1 - 0.07, z - 0.02)], 0.030, mat, n))
		if not lite:
			for dz in (-0.62, -0.02):
				p.append(box(0.085, 0.022, 0.17, "trim", bevel=0.008, at=(side * x, tub + 0.022, z + dz)))
			# the sail plate between the two, under the bend
			p.append(box(0.012, 0.09, 0.14, "trim", at=(side * (x - 0.05), y1 - 0.24, z - 0.12)))
	p.append(tube([(-(xt - 0.06), y1, z), (xt - 0.06, y1, z)], 0.036, mat, n))
	if not lite:
		p.append(tube([(-(xt - 0.02), y1 - 0.13, z - 0.005), (xt - 0.02, y1 - 0.13, z - 0.005)], 0.022, mat, 7))


# ------------------------------------------------------------------ under it

TRAVEL = 0.13       # how far a wheel rides up into its arch (m)


def wells(s, z, R, lite, u=None):
	"""The wheel arch wells, both sides: a dark liner arching over the wheel
	with room for it to ride TRAVEL up, and an inner wall so you can't see
	through to the other side."""
	r = s["r"]
	Rw = R + TRAVEL - 0.02
	n = 8 if lite else 14
	# (down each side only as far as the body's bottom edge, so no black
	# shows below it beside the wheel)
	a = math.degrees(math.acos(max(-1.0, min(1.0, (0.46 - r) / Rw))))
	out = []
	for side in (1, -1):
		xi = s["track"] / 2 - s["tw"] / 2 - 0.05
		xo = s["hw"] - 0.015 if u is None else u.side_x(u.sill(z), z) - 0.05
		shell = arc(z, r, Rw + 0.015, -a, a, n) + arc(z, r, Rw, a, -a, n)
		lo, hi = (xi, xo) if side > 0 else (-xo, -xi)
		out.append(profile_x(_ccw(shell), lo, hi, "well"))
		if u is not None:
			# (tucked in where the nose sweeps back)
			out[-1].warp(lambda v: (v.x - side * max(0.0, abs(v.z) - z - 0.30) * 0.5 if abs(v.x) > xi + 0.02 and z > 0 else v.x, v.y, v.z))
		wall = arc(z, r, Rw + 0.015, -a, a, n)
		wx = side * xi
		out.append(profile_x(_ccw(wall), min(wx, wx - side * 0.015), max(wx, wx - side * 0.015), "liner"))
	return out


def _rail_path(s):
	"""The chassis rail's line, nose to tail (z, y of its middle): level under
	the cab, kicking up over the rear axle."""
	L, r = s["L"], s["r"]
	zf = L / 2 - s["front"]
	zr = zf - s["wb"]
	y = r + 0.14
	return [(L / 2 - 0.3, y + 0.04), (zf - 0.5, y), (zr + 0.75, y), (zr + 0.35, y + 0.12), (zr - 0.35, y + 0.12),
		(zr - 0.7, y + 0.06), (-L / 2 + 0.2, y + 0.06)]


def _beam(a, b, sx, sy, mat, bevel=0.01):
	"""A box beam from a to b (in a z-y plane at a's x)."""
	dz, dy = b[2] - a[2], b[1] - a[1]
	ln = math.hypot(dz, dy)
	return box(sx, sy, ln + sy * 0.5, mat, bevel=bevel).rot("x", -math.atan2(dy, dz)).move(
		a[0], (a[1] + b[1]) / 2, (a[2] + b[2]) / 2)


def under(name, s, lite=False):
	L, r, hw = s["L"], s["r"], s["hw"]
	nz, tz = L / 2, -L / 2
	zf = nz - s["front"]
	zr = zf - s["wb"]
	hub = s["track"] / 2 - s["tw"] / 2 - 0.04
	p = []
	path = _rail_path(s)
	rx = 0.46
	# the ladder: two rails, cross members, body mounts
	for side in (1, -1):
		for (z0, y0), (z1, y1) in zip(path, path[1:]):
			p.append(_beam((side * rx, y0, z0), (side * rx, y1, z1), 0.07, 0.17, "chassis"))
		for z in (zf + 0.35, zf - 0.75, zr + 1.2, zr - 0.95):
			p.append(box(0.12, 0.04, 0.1, "chassis", bevel=0.01, at=(side * (rx + 0.08), r + 0.22, z)))
	for z, y in ((nz - 0.32, r + 0.18), (zf - 0.45, r + 0.12), (zf - 1.25, r + 0.1), (zr + 0.85, r + 0.12),
			(zr - 0.75, r + 0.2), (tz + 0.25, r + 0.2)):
		p.append(box(2 * rx, 0.09, 0.08, "chassis", bevel=0.01, at=(0, y, z)))
	# the front: the diff off-centre, half shafts out to the hubs, the lower
	# arms and the coil-overs (independent front suspension on all three)
	dx = 0.07
	p.append(lathe([(0.0, -0.11), (0.1, -0.1), (0.13, 0.0), (0.1, 0.1), (0.0, 0.11)], 12 if lite else 18, "diff")
		.rot("z", math.pi / 2).move(dx, r + 0.01, zf))
	p.append(tube([(dx, r + 0.03, zf + 0.05), (dx, r + 0.1, zf - 0.45)], 0.05, "diff", 8))
	for side in (1, -1):
		p.append(tube([(dx + side * 0.1, r + 0.01, zf), (side * hub, r, zf)], 0.028, "spring", 8))
		p.append(cylinder(0.06, 0.08, "spring", 10).rot("z", math.pi / 2).move(side * (hub * 0.6 + 0.04), r, zf))
		for dz in (0.16, -0.16):
			p.append(tube([(side * (rx - 0.02), r + 0.03, zf + dz), (side * (hub - 0.04), r - 0.05, zf + dz * 0.2)],
				0.024, "chassis", 6))
		p.append(tube([(side * (hub - 0.12), r - 0.02, zf - 0.04), (side * (rx + 0.04), r + 0.42, zf - 0.08)],
			0.045, "shock", 8))
		p.append(tube([(side * (hub - 0.11), r + 0.08, zf - 0.04), (side * (rx + 0.03), r + 0.36, zf - 0.08)],
			0.07, "spring", 8))
		p.append(tube([(side * (rx - 0.02), r + 0.1, zf - 0.22), (side * (hub - 0.08), r + 0.05, zf - 0.18)],
			0.012, "chassis", 5))
	# the steering rack
	p.append(tube([(-hub + 0.12, r + 0.04, zf - 0.2), (hub - 0.12, r + 0.04, zf - 0.2)], 0.026, "diff", 8))
	if name == "Shark":
		# the battery pack between the axles, flat under the floor
		p.append(box(1.25, 0.12, zf - zr - 1.0, "battery", bevel=0.03, at=(0, r + 0.02, (zf + zr) / 2 + 0.05)))
		for k in range(6):
			z = zr + 0.75 + k * (zf - zr - 1.4) / 5
			p.append(box(1.2, 0.012, 0.03, "chassis", at=(0, r - 0.045, z)))
		# the engine's sump guard, and the front e-motor
		p.append(box(0.72, 0.012, 0.75, "skid", bevel=0.004, at=(0, r - 0.04, zf + 0.12)))
		p.append(box(0.32, 0.26, 0.3, "battery", bevel=0.03, at=(-0.12, r + 0.1, zf - 0.32)))
	else:
		# the sump guard: a bash plate from the bumper back under the engine,
		# its front turned up, with drain holes
		g = box(0.78, 0.012, 1.15, "skid", bevel=0.004, at=(0, r - 0.05, zf + 0.25))
		g.warp(lambda v: (v.x, v.y + max(0.0, v.z - (zf + 0.6)) * 0.55, v.z))
		p.append(g)
		for hx, hz in ((-0.18, zf + 0.1), (0.18, zf + 0.1), (0.0, zf - 0.15)):
			p.append(cylinder(0.035, 0.004, "chassis", 10).move(hx, r - 0.06, hz))
		# gearbox and transfer case, the tailshafts front and back
		p.append(lathe([(0.0, 0.0), (0.16, 0.05), (0.13, 0.55), (0.0, 0.6)], 12 if lite else 16, "diff")
			.rot("x", -math.pi / 2).move(0.0, r + 0.22, zf - 0.55))
		p.append(box(0.3, 0.22, 0.28, "diff", bevel=0.03, at=(0.04, r + 0.12, zf - 1.3)))
		p.append(tube([(0.07, r + 0.08, zf - 1.2), (dx, r + 0.07, zf - 0.5)], 0.03, "spring", 8))
		p.append(tube([(0.0, r + 0.12, zf - 1.45), (0.0, r + 0.04, zr + 0.28)], 0.038, "spring", 8))
		p.append(cylinder(0.05, 0.05, "diff", 10).rot("x", math.pi / 2).move(0, r + 0.08, zf - 1.42))
	# fuel tank on the left, the exhaust down the right with its muffler
	p.append(box(0.42, 0.24, 0.62, "chassis", bevel=0.04, at=(-0.22 if name != "Shark" else -0.3, r + 0.2,
		zr + 0.85)))
	ex = [(0.18, r + 0.18, zf - 0.9), (0.28, r + 0.09, zf - 1.5), (0.3, r + 0.09, zr + 1.1),
		(0.3, r + 0.1, zr + 0.45), (0.32, r + 0.28, zr), (0.32, r + 0.16, zr - 0.5), (0.55, r + 0.12, zr - 0.95)]
	p.append(tube(ex, 0.03, "exhaust", 8))
	p.append(lathe([(0.0, 0.0), (0.12, 0.02), (0.12, 0.5), (0.0, 0.52)], 12, "exhaust").rot("x", math.pi / 2)
		.move(0.29, r + 0.1, zr + 1.05))
	# the tow bar: a cross bar between the rails, the receiver, the tongue and
	# ball, the safety chain loops and the trailer plug
	ty = r + 0.1
	p.append(box(2 * rx + 0.1, 0.07, 0.07, "chassis", bevel=0.01, at=(0, ty, tz + 0.18)))
	for side in (1, -1):
		p.append(box(0.05, 0.16, 0.25, "chassis", at=(side * rx, ty + 0.08, tz + 0.27)))
	p.append(box(0.075, 0.075, 0.42, "chassis", bevel=0.008, at=(0, ty, tz + 0.14)))
	p.append(box(0.055, 0.055, 0.3, "chassis", bevel=0.006, at=(0, ty, tz - 0.04)))
	p.append(box(0.12, 0.02, 0.12, "chassis", bevel=0.005, at=(0, ty + 0.03, tz - 0.16)))
	p.append(cylinder(0.014, 0.05, "chrome", 8).move(0, ty + 0.04, tz - 0.16))
	p.append(lathe([(0.0, -0.025), (0.025, 0.0), (0.0, 0.025)], 12, "chrome").move(0, ty + 0.115, tz - 0.16))
	for side in (1, -1):
		p.append(tube([(side * 0.06, ty - 0.03, tz - 0.08), (side * 0.09, ty - 0.07, tz - 0.12),
			(side * 0.06, ty - 0.07, tz - 0.16), (side * 0.04, ty - 0.03, tz - 0.12)], 0.009, "chassis", 5))
	p.append(box(0.06, 0.06, 0.04, "trim", bevel=0.01, at=(0.16, ty + 0.02, tz + 0.02)))
	return p


def axle_rear(name, s, lite=False):
	"""Round the axle's centre (0, 0, 0): x across, z forward."""
	r = s["r"]
	hub = s["track"] / 2 - s["tw"] / 2 - 0.04
	p = []
	segs = 12 if lite else 18
	if name == "Shark":
		# independent rear: the e-motor and diff in one housing, half shafts
		# with their CV boots, the lower arms, coil springs and shocks
		p.append(box(0.42, 0.26, 0.36, "diff", bevel=0.04, at=(0, 0.04, 0.02)))
		p.append(cylinder(0.14, 0.3, "battery", segs).rot("z", math.pi / 2).move(0.15, 0.06, 0.12))
		for side in (1, -1):
			p.append(tube([(side * 0.2, 0.0, 0.0), (side * hub, 0.0, 0.0)], 0.026, "spring", 8))
			for f in (0.28, 0.85):
				p.append(lathe([(0.0, -0.04), (0.05, -0.02), (0.05, 0.02), (0.0, 0.04)], 10, "spring")
					.rot("z", math.pi / 2).move(side * (0.2 + (hub - 0.2) * f), 0, 0))
			p.append(cylinder(0.14, 0.05, "drum", segs).rot("z", math.pi / 2).move(side * (hub - 0.04), 0, 0))
			for dz in (0.2, -0.18):
				p.append(tube([(side * 0.3, -0.04, dz), (side * (hub - 0.06), -0.08, dz * 0.25)], 0.022, "chassis", 6))
			p.append(tube([(side * (hub - 0.16), -0.06, -0.06), (side * (hub - 0.2), 0.36, -0.06)], 0.065, "spring", 8))
			p.append(tube([(side * (hub - 0.1), -0.04, 0.08), (side * (hub - 0.14), 0.38, 0.1)], 0.035, "shock", 8))
		return p
	# a live beam axle: the tubes, the pumpkin with its ribbed cover at the
	# back and the pinion snout forward, brake drums at the ends
	p.append(cylinder(0.045, 2 * hub - 0.1, "diff", 12).rot("z", math.pi / 2).move(hub - 0.05, 0, 0))
	for side in (1, -1):
		p.append(lathe([(0.045, 0.0), (0.075, 0.22), (0.045, 0.3)], 12, "diff", cap_top=False, cap_bottom=False)
			.rot("z", -side * math.pi / 2).move(side * 0.12, 0, 0))
	p.append(sphere(0.15, "diff", segs, 10, s=(1.0, 0.95, 0.85)).move(0.05, -0.01, 0.0))
	p.append(lathe([(0.0, 0.0), (0.13, 0.0), (0.12, 0.05), (0.0, 0.07)], segs, "diff").rot("x", -math.pi / 2)
		.move(0.05, -0.01, -0.1))
	for k in range(4):
		p.append(box(0.012, 0.16, 0.02, "chassis", at=(0.0 + k * 0.035, -0.01, -0.165)))
	p.append(lathe([(0.0, 0.0), (0.07, 0.0), (0.055, 0.18), (0.06, 0.2), (0.075, 0.24), (0.0, 0.25)], 12, "diff")
		.rot("x", -math.pi / 2).rot("x", math.pi).move(0.05, 0.0, 0.08))
	for side in (1, -1):
		p.append(cylinder(0.14, 0.09, "drum", segs).rot("z", math.pi / 2).move(side * hub + (0.0 if side > 0 else 0.09), 0, 0))
		for k in range(5):
			p.append(box(0.012, 0.02, 0.28, "drum", at=(side * (hub - 0.05), 0.0, 0.0)).rot("x", k * math.pi / 5)
				.move(0, 0, 0))
	# leaf springs: a pack of leaves, longest on top, arched with eyes at
	# their ends, clamped to the axle by U-bolts; shocks angled up to the rails
	for side in (1, -1):
		x = side * 0.48
		for k, half in enumerate((0.7, 0.6, 0.48, 0.34, 0.22)):
			y = 0.065 - k * 0.016
			pts = []
			for i in range(11):
				t = -1 + 2 * i / 10
				pts.append((t * half, y + 0.17 * (t * half / 0.7) ** 2))
			for (z0, y0), (z1, y1) in zip(pts, pts[1:]):
				p.append(_beam((x, y0, z0), (x, y1, z1), 0.07, 0.013, "spring", bevel=0.0))
		for zz in (-0.7, 0.7):
			p.append(cylinder(0.025, 0.08, "spring", 8).rot("z", math.pi / 2).move(x + 0.04, 0.24, zz))
		for dx in (-0.045, 0.045):
			p.append(tube([(x + dx, 0.1, -0.05), (x + dx, -0.06, -0.05), (x + dx, -0.06, 0.05), (x + dx, 0.1, 0.05)],
				0.008, "chassis", 5))
		p.append(box(0.1, 0.03, 0.14, "chassis", at=(x, -0.05, 0.0)))
		sx = side * (0.48 - 0.12)
		p.append(tube([(sx, -0.04, -0.12 * side), (sx + side * 0.05, 0.4, -0.2 * side)], 0.032, "shock", 8))
		p.append(tube([(sx, 0.02, -0.12 * side), (sx + side * 0.03, 0.22, -0.16 * side)], 0.042, "shock", 8))
	# the breather hose and the brake line along the housing
	p.append(tube([(0.15, 0.13, 0.0), (0.2, 0.3, 0.08)], 0.008, "spring", 4))
	p.append(tube([(-hub + 0.1, 0.05, 0.03), (hub - 0.1, 0.05, 0.03)], 0.005, "chassis", 4))
	return p


# ------------------------------------------------------------------ aired down

LOW_DROP = 0.035      # how much lower the aired-down tyre's tread sits
LOW_BULGE = 0.022     # how far each sidewall bows out


def air_down(pieces, r, rim_r, w, mat="tyre"):
	"""Lets the air out of a wheel's tyre pieces, the same all round so it can
	still spin: the tread drops LOW_DROP and the sidewalls bow out."""
	def fn(v):
		d = math.hypot(v.y, v.z)
		if d < rim_r * 0.98 or d < 1e-6:
			return (v.x, v.y, v.z)
		t = max(0.0, min(1.0, (d - rim_r) / (r - rim_r)))
		nd = d - LOW_DROP * t
		k = nd / d
		side = 1.0 if v.x > 0 else -1.0
		bul = LOW_BULGE * math.sin(math.pi * min(1.0, t * 1.15)) * min(1.0, abs(v.x) / (w * 0.35))
		return (v.x + side * bul, v.y * k, v.z * k)
	for pc in pieces:
		if pc.mat == mat:
			pc.warp(fn)
	return pieces


def bulge(r, w, mat="tyre", lite=False):
	"""The bottom of an aired-down tyre, which doesn't turn: the flat patch on
	the ground and the sidewalls bagging out over it. Round the hub."""
	p = []
	y = -(r - LOW_DROP)          # where the ground is
	patch = 0.32
	p.append(box(w + 0.01, 0.06, patch, mat, bevel=0.02, at=(0, y + 0.03, 0)))
	n = 6 if lite else 10
	for side in (1, -1):
		pts = []
		for i in range(n + 1):
			a = math.radians(-34 + 68 * i / n)
			rr = r - LOW_DROP - 0.065
			pts.append((side * (w / 2 + LOW_BULGE * 0.6), -math.cos(a) * rr, math.sin(a) * rr))
		p.append(tube(pts, lambda t: 0.028 + 0.03 * math.sin(math.pi * t), mat, 8))
	return p


def main():
	reset()
	made = []
	for name, s in SPECS.items():
		made.append(put(name + "Body", body(name, s, bar=False, plate=False)))
		made.append(put(name + "Plate", utedress.dress(name, s).front_plate))
		bp = []
		sports_bar(bp, s)
		made.append(put(name + "SportsBar", bp))
		made.append(put(name + "Wheel", wheel(s)))
		made.append(put(name, body(name, s, mid=True) + wheels_at(s, True)))
		made.append(put(name + "Lite", body(name, s, lite=True) + wheels_at(s, True)))
		made.append(put(name + "Under", under(name, s)))
		made.append(put(name + "AxleR", axle_rear(name, s)))
		made.append(put(name + "WheelLow", air_down(wheel(s), s["r"], s["r"] * 0.64, s["tw"])))
		made.append(put(name + "WheelBulge", bulge(s["r"], s["tw"])))
	tot = 0
	for o in made:
		t = tri_count([o])
		tot += t
		print("  %-12s %6d triangles" % (o.name, t))
	print("  total %d" % tot)
	if "--preview" in sys.argv:
		_preview(sys.argv[sys.argv.index("--preview") + 1])
	if "--shape" not in sys.argv:     # (--shape: a quick look without the paint bake)
		paint.bake(OUT.replace(".glb", "_paint.webp"), mud=0.6, scale=0.8)
	# (four on every ute, and each drawn again for every shadow split)
	for n in [u + w for u in SPECS for w in ("Wheel", "WheelLow")]:
		light = lower(n, n + "Low_", 2300)
		bpy.data.objects.remove(bpy.data.objects[n])
		light.name = light.data.name = n
	# (parked in the street from 55 m, and what a ute's shadow is drawn from up close)
	for u in SPECS:
		light = lower(u + "Lite", u + "Lite_", 3300)
		bpy.data.objects.remove(bpy.data.objects[u + "Lite"])
		light.name = light.data.name = u + "Lite"
	export_glb(OUT, ao=True, uv=True)
	print("wrote", OUT)


def _preview(out_dir):
	"""A turntable of the three, side by side, for the thread."""
	import bpy
	from kit import preview
	os.makedirs(out_dir, exist_ok=True)
	keep = {"Hilux": -2.4, "Ranger": 0.0, "Shark": 2.4}
	for o in bpy.context.scene.objects:
		if o.name in keep:
			o.location.x = keep[o.name]
	preview(os.path.join(out_dir, "utes.png"),
		[("front", 25, 12), ("rear", 160, 14), ("side", 90, 6), ("side_l", -90, 6), ("high", -40, 35)],
		show=lambda o: o.name in keep or o.type != "MESH", target=(0, 0.9, 0), dist=10.5, samples=16)
	for o in bpy.context.scene.objects:
		if o.name in keep:
			o.location.x = 0.0


if __name__ == "__main__":
	main()
