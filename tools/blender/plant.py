"""The plant (assets/plant/plant.glb): the agitator, the trailer line pump and
the boom pump truck, in the Painted style (realistic shapes and proportions,
after John's site photos; light enough for the game). Each part is a top-level
node the game picks out with factory.gd's prop().

Run:  python tools/blender/plant.py [--preview DIR]

Truck frame (line.gd _truck_mesh): +x is the front (cab), the drum's tail
and chute at -x; wheels r 0.55 at x 2.8, -1.6, -2.8. Drum: its own node,
centred, axis along x (the game tilts and spins it). The chute ends at
(-4.55, 1.62), where the game hangs ChuteExt.
Pump frame (line.gd _build_pump, PUMP_POS): hopper end at +x (3.3, where
trucks back in), towing end and line outlet at -x. The canopy's sides are at
z 1.0: the gauge and the name sit on them.
PumpTruck shares the pump's frame (boom_truck.gd): cab at -x, the hopper at
+3.3, the boom's pedestal at x -1.6 with its top at y 3.25, outriggers at
x -3.4 and 2.4 (those move, so boom_truck.gd builds them).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from kit import (box, build, cylinder, export_glb, extrude, lathe, loft, panel, plate, reset, sphere,  # noqa: E402
	tri_count, torus, tube)
from kit import Piece  # noqa: E402

import paint  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "plant", "plant.glb")

PALETTE = {
	"agi_green": "0f7a4a", "drum": "e8ebee", "glass": "33434f", "black": "24272b", "tyre": "1d1f23", "rim": "c9d1d8",
	"steel": "afc0d2", "lamp_glass": "fff4c2", "tail": "c8202a", "amber": "ffb020", "yellow": "f0b41e",
	"wet_crust": "9b968a", "pump_white": "eef0ee", "pump_red": "c8202a", "timber": "b98a55", "pipe_cream": "e9e2c8", "dark_steel": "6b7480",
}


def put(name, pieces):
	return build(name, pieces, PALETTE, None, crease=38)


def cyl_x(r, x0, x1, y, z, mat, segs=14):
	return cylinder(r, x1 - x0, mat, segs).rot("z", -math.pi / 2).move(x0, y, z)


def cyl_z(r, z0, z1, x, y, mat, segs=14):
	return cylinder(r, z1 - z0, mat, segs).rot("x", math.pi / 2).move(x, y, z0)


def wheel(x, z, r=0.55, w=0.30, dual=False):
	"""A truck wheel, its outer face away from z 0: a square-shouldered tyre,
	a dished steel rim with its hub and nuts, and on a drive axle the second
	tyre inside it."""
	s = 1 if z > 0 else -1
	out = []
	# (the profile: radius, then out from the middle of the tyre)
	h = w / 2
	tyre = [(r * 0.58, -h * 0.9), (r * 0.80, -h), (r * 0.95, -h * 0.9), (r, -h * 0.66), (r, h * 0.66),
		(r * 0.95, h * 0.9), (r * 0.80, h), (r * 0.58, h * 0.9)]
	out.append(lathe(tyre, 24, "tyre", cap_top=False, cap_bottom=True))
	out.append(lathe([(r * 0.58, h * 0.9), (r * 0.54, h * 0.96), (r * 0.50, h * 0.55), (r * 0.42, h * 0.2),
		(r * 0.26, h * 0.35), (r * 0.24, h * 0.35)], 20, "rim", cap_bottom=False))
	out.append(cylinder(r * 0.17, h * 0.75, "black", 10, at=(0, h * 0.3, 0)))
	for k in range(8):
		a = k * math.pi / 4
		out.append(cylinder(r * 0.035, 0.03, "black", 5, at=(math.cos(a) * r * 0.33, h * 0.27, math.sin(a) * r * 0.33)))
	if dual:
		out.append(lathe(tyre, 24, "tyre").move(0, -w * 1.12, 0))
	for pc in out:
		pc.rot("x", s * math.pi / 2).move(x, r, z)
	return out


def guard(x, z, r, w, mat, a0=8, a1=172, steps=12):
	"""A mudguard: a curved sheet over a wheel."""
	pts = []
	for k in range(steps + 1):
		a = math.radians(a0 + (a1 - a0) * k / steps)
		pts.append((x + math.cos(a) * r, 0.55 + math.sin(a) * r))
	inner = [(x + (px - x) * (r - 0.03) / r, 0.55 + (py - 0.55) * (r - 0.03) / r) for px, py in reversed(pts)]
	p = Piece(mat)
	bm = p.bm
	rows = []
	for px, py in pts + inner:
		rows.append((bm.verts.new((px, py, z - w / 2)), bm.verts.new((px, py, z + w / 2))))
	n = len(rows)
	for i in range(n):
		a, b = rows[i], rows[(i + 1) % n]
		bm.faces.new((a[0], a[1], b[1], b[0]))
	m = len(pts)
	for i in range(m - 1):
		for side in (0, 1):
			bm.faces.new((rows[i][side], rows[i + 1][side], rows[n - 2 - i][side], rows[n - 1 - i][side]))
	return p


def cab(front, paint, half=1.2):
	"""A cab-over cab, its nose at x `front`, facing +x."""
	f = front
	p = []
	p.append(plate([(f - 1.95, 0.98), (f - 1.95, 2.92), (f - 1.6, 3.06), (f - 0.62, 3.03), (f - 0.36, 2.84), (f - 0.06, 1.92),
		(f, 1.05), (f - 0.05, 0.98)], -half, half, paint, bevel=0.05))
	# The raked windscreen in its black surround, and the sun visor over it
	lean = math.atan2(0.30, 0.92)
	for sx, sy, sz, off, mat in ((0.03, 0.92, 2.16, 0.0, "black"), (0.03, 0.82, 2.04, 0.012, "glass")):
		p.append(panel(sx, sy, sz, mat).rot("z", lean).move(f - 0.195 + off, 2.40, 0))
	p.append(panel(0.32, 0.04, 2.2, "black", 0.01).rot("z", -0.5).move(f - 0.24, 2.93, 0))
	for z in (-0.55, 0.15):
		p.append(tube([(f - 0.03, 1.99, z), (f - 0.13, 2.36, z + 0.42)], 0.012, "black", 4))
	# The grille: black slats on the nose, the bumper with its lamps, a step in it
	p.append(panel(0.04, 0.74, 1.62, "black", at=(f - 0.005, 1.45, 0)))
	for k in range(5):
		p.append(panel(0.05, 0.07, 1.56, paint, 0.01, at=(f + 0.015, 1.18 + k * 0.135, 0)))
	p.append(panel(0.42, 0.50, 2 * half + 0.02, "black", 0.05, at=(f - 0.16, 0.72, 0)))
	p.append(panel(0.05, 0.12, 1.1, "steel", 0.01, at=(f + 0.05, 0.60, 0)))
	for s in (-1, 1):
		p.append(panel(0.05, 0.20, 0.44, "lamp_glass", 0.02, at=(f + 0.04, 0.80, s * 0.88)))
		p.append(panel(0.06, 0.12, 0.07, "amber", 0.01, at=(f + 0.01, 0.80, s * 1.17)))
		# The door: its window, the shut lines and the handle, a grab rail and steps
		z = s * half
		p.append(plate([(f - 1.42, 1.94), (f - 1.42, 2.80), (f - 0.60, 2.80), (f - 0.26, 1.94)], z - 0.012, z + 0.012, "glass"))
		p.append(tube([(f - 1.50, 1.06, z), (f - 1.50, 2.88, z)], 0.009, "black", 4))
		p.append(tube([(f - 0.17, 1.06, z), (f - 0.17, 1.84, z), (f - 0.56, 2.88, z)], 0.009, "black", 4))
		p.append(panel(0.17, 0.045, 0.04, "black", 0.01, at=(f - 1.30, 1.80, z + s * 0.015)))
		p.append(tube([(f - 1.62, 1.35, z + s * 0.05), (f - 1.62, 2.45, z + s * 0.05)], 0.018, "black", 5))
		for y in (0.50, 0.80):
			p.append(panel(0.42, 0.05, 0.22, "black", 0.01, at=(f - 0.60, y, s * (half - 0.10))))
		# Mirrors: the arm, the big glass and the wide one under it
		p.append(tube([(f - 0.46, 2.84, z), (f - 0.22, 2.84, z + s * 0.24), (f - 0.22, 2.05, z + s * 0.24), (f - 0.26, 2.0, z)],
			0.018, "black", 5))
		p.append(panel(0.09, 0.44, 0.22, "black", 0.03, at=(f - 0.22, 2.58, z + s * 0.24)))
		p.append(panel(0.09, 0.20, 0.22, "black", 0.03, at=(f - 0.22, 2.20, z + s * 0.24)))
	for z in (-0.7, -0.24, 0.24, 0.7):
		p.append(panel(0.10, 0.05, 0.14, "amber", 0.015, at=(f - 0.85, 3.07, z)))
	return p


# ---------------------------------------------------------------- agitator

def truck():
	g = "agi_green"
	p = cab(3.90, g)
	# Chassis rails and cross members
	for z in (-0.42, 0.42):
		p.append(panel(7.3, 0.28, 0.09, "black", at=(0.0, 0.98, z)))
	for x in (-3.4, -2.2, -0.4, 0.7):
		p.append(panel(0.10, 0.20, 0.8, "black", at=(x, 0.98, 0)))
	# Wheels: two steer axles, two drive axles with dual tyres (an 8x4)
	for s in (-1, 1):
		for x in (2.8, 1.45):
			p.extend(wheel(x, s * 1.04))
		for x in (-1.6, -2.8):
			p.extend(wheel(x, s * 1.04, dual=True))
			p.append(guard(x, s * 0.90, 0.66, 0.66, g))
		p.append(guard(1.45, s * 1.02, 0.66, 0.42, g))
		p.append(guard(2.8, s * 1.04, 0.66, 0.34, "black", 20, 160, 8))
		# Mudflap, the tail lamps, the red and yellow side markers
		p.append(panel(0.03, 0.52, 0.56, "black", at=(-3.55, 0.45, s * 0.92)))
		p.append(panel(0.10, 0.14, 0.95, "black", 0.02, at=(-3.72, 0.92, s * 0.62)))
		p.append(panel(0.04, 0.10, 0.32, "tail", at=(-3.78, 0.92, s * 0.88)))
		for k in range(4):
			p.append(panel(0.26, 0.10, 0.02, "yellow" if k % 2 else "tail", at=(-0.54 + k * 0.26, 1.24, s * 1.17)))
		# The fuel tank one side, the air tanks the other
		if s > 0:
			p.append(cylinder(0.27, 0.95, "steel", 18, bevel=0.05).rot("z", -math.pi / 2).move(-0.64, 0.80, 0.92))
		else:
			for y in (0.62, 0.92):
				p.append(cylinder(0.13, 0.85, "steel", 12, bevel=0.04).rot("z", -math.pi / 2).move(-0.58, y, -0.98))
		# The pedestals the drum turns on: plates each side, front and back
		p.append(plate([(1.10, 1.10), (1.78, 1.10), (1.66, 2.02), (1.30, 2.02)], s * 0.52 - 0.05, s * 0.52 + 0.05, g, 0.01))
		p.append(plate([(-3.30, 1.10), (-2.50, 1.10), (-2.72, 2.55), (-3.12, 2.55)], s * 0.78 - 0.05, s * 0.78 + 0.05, g, 0.01))
		# (rollers under the drum's track, and the arms up to the charging hopper)
		p.append(cyl_x(0.13, -2.52, -2.30, 1.98, s * 0.60, "steel"))
		p.append(tube([(-2.95, 2.50, s * 0.78), (-3.20, 3.55, s * 0.60)], 0.045, g, 6))
	p.append(panel(0.14, 0.22, 1.50, g, at=(-2.92, 1.72, 0)))
	p.append(panel(0.30, 0.40, 0.96, g, at=(1.52, 1.72, 0)))
	# The gearbox that turns the drum, and the water tank behind the cab
	p.append(cylinder(0.27, 0.34, "black", 14).rot("z", -math.pi / 2).move(1.52, 1.93, 0))
	p.append(cylinder(0.25, 1.9, "steel", 18, bevel=0.05).rot("x", math.pi / 2).move(1.72, 2.55, -0.95))
	# The charging hopper over the drum's mouth, and the collector under it
	# that drops the concrete into the chute (open sheet: both faces show)
	for rows in ([(3.02, -3.30, -2.86, 0.30), (3.42, -3.62, -2.68, 0.60), (3.68, -3.68, -2.62, 0.66)],
			[(2.02, -3.62, -3.36, 0.20), (2.36, -3.74, -3.10, 0.40), (2.84, -3.70, -3.00, 0.56)]):
		p.append(loft(rows, g, cap_bottom=False))
		inner = loft([(y, a + 0.02, b - 0.02, h - 0.02) for y, a, b, h in rows], "wet_crust", cap_bottom=False)
		for f in inner.bm.faces:
			f.normal_flip()
		p.append(inner)
		y, a, b, h = rows[-1]
		p.append(tube([(a, y, -h), (b, y, -h), (b, y, h), (a, y, h)], 0.022, g, 5, closed=True))
	# The chute: a half pipe swinging on its post, down to where the extension hangs
	p.append(chute(1.32, 0.24).rot("z", 0.27).move(-3.34, 2.0, 0))
	p.append(cylinder(0.06, 1.05, g, 10, at=(-3.52, 0.95, 0)))
	p.append(tube([(-3.52, 1.10, 0), (-4.10, 1.60, 0)], 0.035, "steel", 6))
	# The operator's platform and ladder at the back corner
	y = "yellow"
	p.append(panel(0.60, 0.04, 0.50, y, at=(-3.40, 1.36, 1.10)))
	for x, z in ((-3.70, 0.88), (-3.70, 1.34), (-3.10, 1.34)):
		p.append(tube([(x, 1.36, z), (x, 2.36, z)], 0.02, y, 5))
	for h in (1.88, 2.36):
		p.append(tube([(-3.70, h, 0.88), (-3.70, h, 1.34), (-3.10, h, 1.34)], 0.018, y, 5))
	for z in (0.92, 1.30):
		p.append(tube([(-3.86, 0.42, z), (-3.72, 1.36, z)], 0.02, y, 5))
	for k in range(4):
		p.append(panel(0.10, 0.025, 0.40, y, at=(-3.84 + k * 0.036, 0.50 + k * 0.25, 1.11)))
	put("Truck", p)

	# The drum: pear-shaped, its mouth at -x, the supplier's stripe spiralling
	# round it (so it's plain to see turning), the track it rolls on
	prof = [(0.0, -2.35), (0.42, -2.35), (0.62, -2.28), (0.90, -1.80), (1.10, -1.20), (1.17, -0.60), (1.17, 0.10),
		(1.08, 0.75), (0.88, 1.40), (0.64, 2.05), (0.58, 2.20), (0.58, 2.32), (0.50, 2.32), (0.44, 2.05), (0.0, 1.95)]
	parts = [lathe(prof, 36, "drum")]
	parts.append(spiral(prof[1:11], -1.85, 1.75, 0.34, 1.15, "agi_green"))
	parts.append(lathe([(0.80, 1.52), (0.89, 1.52), (0.89, 1.70), (0.72, 1.70)], 36, "steel", cap_top=False, cap_bottom=False))
	for yy in (-1.20, 0.75):
		parts.append(torus(1.10 if yy < 0 else 1.08, 0.014, "steel", 36, 4, at=(0, yy, 0)))
	for pc in parts:
		pc.rot("z", math.pi / 2)   # axis along x, the narrow end (mouth) at -x
	put("TruckDrum", parts)

	# The chute extension, hung at its root, reaching back along -x
	put("ChuteExt", [chute(1.6, 0.20), panel(0.08, 0.10, 0.46, "steel", 0.01, at=(-0.02, 0.0, 0))])


def chute(length, r):
	"""A half pipe from x 0 back to -length, its lip rolled, concrete in the bottom."""
	n = 9
	out = [(math.cos(math.pi + math.pi * k / n) * r, math.sin(math.pi + math.pi * k / n) * r + 0.10) for k in range(n + 1)]
	inn = [(z * 0.93, (y - 0.10) * 0.93 + 0.10) for z, y in reversed(out)]
	c = extrude(out + inn, -length, 0.0, "agi_green")
	c.paint("wet_crust", lambda v: math.hypot(v.z, v.y - 0.10) < r * 0.955 and v.y < 0.02)
	return c


def spiral(prof, y0, y1, width, turns, mat, steps=72, lift=0.012):
	"""A stripe wound round a turned shape: `width` m wide along its axis."""
	def rad(y):
		for (ra, ya), (rb, yb) in zip(prof, prof[1:]):
			if ya <= y <= yb:
				return ra + (rb - ra) * (y - ya) / max(yb - ya, 1e-6)
		return prof[0][0] if y < prof[0][1] else prof[-1][0]
	p = Piece(mat)
	rows = []
	for k in range(steps + 1):
		u = k / steps
		a = u * turns * 2 * math.pi
		row = []
		for j in range(4):
			y = y0 + (y1 - y0) * u + width * (j / 3 - 0.5)
			y = min(max(y, prof[0][1]), prof[-1][1])
			r = rad(y) + lift
			row.append(p.bm.verts.new((math.sin(a) * r, y, math.cos(a) * r)))
		rows.append(row)
	for a, b in zip(rows, rows[1:]):
		for j in range(3):
			p.bm.faces.new((a[j], b[j], b[j + 1], a[j + 1]))
	return p


# ---------------------------------------------------------------- line pump

def line_pump():
	w, r = "pump_white", "pump_red"
	p = []
	# The red trailer frame, its drawbar and jockey stand
	for z in (-0.55, 0.55):
		p.append(panel(5.5, 0.24, 0.12, r, 0.01, at=(0.25, 0.80, z)))
		p.append(tube([(-2.45, 0.78, z), (-3.05, 0.66, z * 0.08)], 0.07, r, 6))
	for x in (-2.1, -0.8, 1.0, 2.2):
		p.append(panel(0.12, 0.20, 1.0, r, at=(x, 0.80, 0)))
	p.append(torus(0.07, 0.025, "steel", 12, 5, at=(-3.14, 0.64, 0)))
	# The engine cover: one long white housing hard up against the hopper
	# (John, 23 Dec 2026: no gap, no bare cylinders), a black sill under it
	p.append(plate([(-2.30, 1.02), (-2.30, 2.34), (-2.18, 2.46), (2.38, 2.46), (2.50, 2.34), (2.50, 1.02)], -0.98, 0.98, w, 0.05))
	p.append(panel(4.7, 0.14, 1.90, "black", at=(0.10, 0.97, 0)))
	for s in (-1, 1):
		z = s * 0.985
		for x in (-1.12, 0.08, 1.28):
			p.append(tube([(x, 1.10, z), (x, 2.36, z)], 0.008, "black", 4))
		for x in (-2.12, -0.94, 0.26, 1.46):
			for y in (1.30, 2.12):
				p.append(panel(0.05, 0.10, 0.03, "black", at=(x, y, z)))
		for x in (-1.24, -0.04, 1.16, 2.36):
			p.append(panel(0.10, 0.05, 0.05, "black", 0.01, at=(x, 1.66, z)))
		# Louvres on the engine's doors
		for x in ((1.88,) if s > 0 else (-1.7, 0.68)):
			p.append(panel(0.72, 0.46, 0.012, "black", at=(x, 2.02 if s < 0 else 1.42, z)))
			for k in range(6):
				p.append(panel(0.72, 0.03, 0.03, w, at=(x, (1.84 if s < 0 else 1.24) + k * 0.073, z + s * 0.008)))
	for k in range(9):
		p.append(panel(0.03, 0.05, 1.45, "black", at=(-2.31, 1.28 + k * 0.10, 0)))
	# On the roof: the exhaust (line.gd puffs smoke there) and the lifting eyes
	p.append(cylinder(0.075, 0.42, "steel", 12, at=(-0.8, 2.44, -0.6)))
	p.append(tube([(-0.8, 2.84, -0.6), (-0.8, 2.94, -0.6), (-0.90, 3.02, -0.6)], 0.075, "steel", 10))
	for x in (-1.7, 1.9):
		p.append(tube([(x - 0.08, 2.44, 0), (x - 0.06, 2.56, 0), (x + 0.06, 2.56, 0), (x + 0.08, 2.44, 0)], 0.016, "steel", 5))
	# The control box at the hopper end, on the far side
	p.append(panel(0.50, 0.62, 0.12, "steel", 0.015, at=(2.12, 1.72, -1.03)))
	p.append(panel(0.40, 0.24, 0.02, "black", at=(2.12, 1.84, -1.095)))
	for k, m in enumerate(("tail", "yellow", "steel", "agi_green")):
		p.append(cyl_z(0.028, -1.12, -1.09, 1.97 + k * 0.10, 1.56, m, 8))
	# One axle under the middle, its guards
	for s in (-1, 1):
		p.extend(wheel(0.10, s * 1.06, r=0.52, w=0.28))
		p.append(guard(0.10, s * 1.06, 0.62, 0.34, "black", 10, 170, 10))
	p.append(cyl_z(0.06, -0.95, 0.95, 0.10, 0.52, "black", 10))
	# Four red legs on timber, wound down so the wheels only just carry
	for x in (-2.05, 2.30):
		for s in (-1, 1):
			p.append(panel(0.16, 0.16, 0.50, r, 0.01, at=(x, 0.80, s * 0.80)))
			p.append(panel(0.15, 0.58, 0.15, r, 0.01, at=(x, 0.68, s * 1.06)))
			p.append(cylinder(0.04, 0.34, "steel", 10, at=(x, 0.10, s * 1.06)))
			p.append(cylinder(0.14, 0.04, "black", 12, at=(x, 0.07, s * 1.06)))
			p.append(panel(0.42, 0.07, 0.42, "timber", 0.008, at=(x, 0.035, s * 1.06)))
	# The delivery line: out of the valve under the hopper, along under the
	# frame and out the front, where the ground line starts
	p.append(tube([(3.0, 0.52, 0), (2.7, 0.50, 0), (-2.0, 0.50, 0), (-2.35, 0.56, 0), (-2.62, 0.82, 0), (-2.90, 0.90, 0)], 0.075, r, 10))
	for x in (2.45, 0.9, -1.75):
		p.append(cyl_x(0.105, x - 0.05, x + 0.05, 0.50, 0, "steel", 12))
	put("LinePump", p)

	# The hopper (its own node, at HOPPER): a red tapered bin, its grate, black
	# splash rubber round three sides, the agitator's motor on the side.
	# The game's concrete rises from 0.95 to 1.75 inside it, 1.5 by 1.7
	rows = [(0.40, -0.42, 0.34, 0.42), (0.92, -0.78, 0.77, 0.88), (1.84, -0.79, 0.82, 0.93)]
	q = [loft(rows, r)]
	inner = loft([(y + 0.03, a + 0.02, b - 0.02, h - 0.02) for y, a, b, h in rows[:-1]] + [(1.84, -0.77, 0.80, 0.91)], "dark_steel")
	for f in inner.bm.faces:
		f.normal_flip()
	q.append(inner)
	# The agitator: a shaft across it with paddles that keep the mix moving
	q.append(cyl_z(0.045, -0.84, 0.84, 0.0, 0.86, "steel", 10))
	for k, z in enumerate((-0.62, -0.32, 0.32, 0.62)):
		a = 0.5 + k * 1.3
		for e in (0.0, math.pi):
			q.append(tube([(0, 0.86, z), (math.cos(a + e) * 0.34, 0.86 + math.sin(a + e) * 0.34, z)], 0.026, "steel", 6))
			q.append(panel(0.10, 0.03, 0.22, "steel", at=(0, 0, 0)).rot("z", a + e).move(math.cos(a + e) * 0.36, 0.86 + math.sin(a + e) * 0.36, z))
	# Pressed ribs down the outside, and the clean-out door at the foot
	for x in (-0.45, 0.45):
		for s in (-1, 1):
			q.append(tube([(x * 0.98, 1.80, s * 0.93), (x * 0.94, 0.95, s * 0.885), (x * 0.5, 0.46, s * 0.47)], 0.028, r, 4))
	for z in (-0.5, 0.0, 0.5):
		q.append(tube([(0.825, 1.80, z), (0.775, 0.95, z * 0.94), (0.37, 0.46, z * 0.5)], 0.028, r, 4))
	for s in (-1, 1):
		q.append(panel(1.62, 0.05, 0.05, r, at=(0.015, 1.84, s * 0.93)))
		q.append(panel(1.60, 0.24, 0.025, "black", at=(0.0, 1.97, s * 0.94)))
		q.append(cyl_z(0.10, 0.60 if s > 0 else -0.98, 0.98 if s > 0 else -0.60, 0.0, 0.86, "black", 12))
		q.append(cyl_z(0.065, 0.98 if s > 0 else -1.10, 1.10 if s > 0 else -0.98, 0.0, 0.86, "steel", 12))
	q.append(panel(0.05, 0.05, 1.9, r, at=(0.82, 1.84, 0)))
	q.append(panel(0.025, 0.24, 1.88, "black", at=(-0.80, 1.97, 0)))
	for k in range(9):
		q.append(panel(0.025, 0.05, 1.82, "black", at=(-0.64 + k * 0.16, 1.86, 0)))
	for z in (-0.45, 0.45):
		q.append(panel(1.58, 0.04, 0.025, "black", at=(0.015, 1.86, z)))
	put("PumpHopper", q)


# ---------------------------------------------------------------- boom pump truck

def pump_truck():
	"""SCP's boom pump: a white eight-wheeler with the red side panel, the
	black pump cover at the back over the hopper's neck."""
	w, r, k_ = "pump_white", "pump_red", "black"
	# (built facing +x like the agitator, then turned round: the cab's at -x)
	p = cab(5.60, w)
	for s in (-1, 1):
		for x in (4.5, 3.15):
			p.extend(wheel(x, s * 1.04, r=0.52))
			p.append(guard(x, s * 1.04, 0.62, 0.36, k_, 15, 165, 8))
		for x in (-1.35, -2.70):
			p.extend(wheel(x, s * 1.04, r=0.52, dual=True))
			p.append(guard(x, s * 0.92, 0.62, 0.62, k_, 8, 172, 8))
		p.append(panel(8.4, 0.30, 0.10, k_, at=(0.75, 0.98, s * 0.42)))
		# The deck's edge, the long white side bin with SCP's red panel on it
		p.append(panel(5.3, 0.10, 0.10, "steel", at=(0.62, 1.30, s * 1.20)))
		p.append(panel(3.70, 0.86, 0.46, w, 0.02, at=(0.95, 1.80, s * 0.98)))
		p.append(panel(3.40, 0.58, 0.02, r, at=(0.95, 1.82, s * 1.215)))
		p.append(panel(3.40, 0.05, 0.03, k_, at=(0.95, 1.50, s * 1.215)))
		p.append(panel(0.55, 0.52, 0.03, k_, 0.01, at=(2.32, 1.82, s * 1.215)))
		# Tail lamps on their arms, side markers
		p.append(panel(0.34, 0.16, 0.62, "steel", 0.015, at=(-3.36, 0.42, s * 1.02)))
		p.append(panel(0.02, 0.09, 0.40, "tail", at=(-3.54, 0.42, s * 1.06)))
		# Steps up to the deck
		for j in range(3):
			p.append(panel(0.40, 0.03, 0.22, "steel", at=(-0.42, 0.50 + 0.28 * j, s * 1.12)))
		# (hung off the deck on a stringer each side)
		for x in (-0.63, -0.21):
			p.append(panel(0.025, 0.90, 0.20, k_, at=(x, 0.89, s * 1.12)))
		# The outrigger housings (boom_truck.gd's legs slide out of them)
		p.append(panel(0.52, 0.52, 2.0 if s > 0 else 0.1, w, 0.02, at=(3.40, 1.25, 0)))
		p.append(panel(0.52, 0.52, 2.0 if s > 0 else 0.1, w, 0.02, at=(-2.40, 1.25, 0)))
	p.append(cylinder(0.29, 1.0, "steel", 18, bevel=0.05).rot("z", -math.pi / 2).move(1.55, 0.78, 0.90))
	p.append(panel(0.95, 0.52, 0.42, k_, 0.02, at=(2.05, 0.80, -0.95)))
	# The deck, checker plate, and the slewing pedestal the boom stands on
	p.append(panel(5.4, 0.06, 2.36, k_, at=(0.62, 1.36, 0)))
	p.append(plate([(0.78, 1.38), (0.92, 2.62), (1.06, 2.80), (2.14, 2.80), (2.28, 2.62), (2.42, 1.38)], -0.62, 0.62, w, 0.03))
	p.append(cylinder(0.66, 0.30, k_, 24, at=(1.60, 2.80, 0)))
	p.append(cylinder(0.60, 0.15, "steel", 24, at=(1.60, 3.10, 0)))
	# The pump's moulded black cover at the back, chevrons across it
	p.append(plate([(-3.05, 1.40), (-3.05, 1.92), (-2.80, 2.20), (-2.10, 2.36), (-1.30, 2.36), (-1.02, 2.10), (-1.02, 1.40)], -0.98, 0.98, k_, 0.10))
	for j in range(5):
		p.append(panel(1.0, 0.03, 0.09, "tyre", 0.01, at=(-1.72, 2.372, -0.56 + j * 0.28)))
	for j in range(8):
		p.append(panel(0.02, 0.22, 0.215, r if j % 2 else "yellow", at=(-3.055, 1.72, -0.755 + j * 0.2155)))
	# The delivery cylinders and valve down to the hopper, under the cover
	p.append(panel(1.5, 0.34, 0.95, k_, 0.03, at=(-2.35, 1.14, 0)))
	for z in (-0.26, 0.26):
		p.append(cyl_x(0.12, -2.4, 0.4, 1.02, z, "steel"))
	# The red delivery line: from the hopper's valve up the side to the boom
	# (as on John's truck: down past the last wheel, a cream elbow at the corner, in to the hopper's foot)
	p.append(tube([(-3.42, 1.12, -1.17), (-2.80, 1.42, -1.17), (-2.20, 1.71, -1.16), (-1.55, 2.03, -1.12), (-0.98, 2.30, -1.02), (-0.55, 2.45, -0.90), (0.60, 2.50, -0.76), (1.10, 2.62, -0.70)], 0.075, r, 12))
	p.append(tube([(-3.42, 1.12, -1.16), (-3.58, 1.02, -1.165), (-3.66, 0.88, -1.15), (-3.67, 0.74, -1.10), (-3.63, 0.64, -1.0), (-3.55, 0.60, -0.86)], 0.078, "pipe_cream", 12))
	p.append(tube([(-3.55, 0.60, -0.86), (-3.38, 0.58, -0.50)], 0.075, r, 12))
	for x, y, z in ((-3.42, 1.12, -1.16), (-3.55, 0.60, -0.86), (-2.05, 1.78, -1.08), (-0.98, 2.30, -1.02), (0.45, 2.49, -0.77)):
		p.append(sphere(0.115, "steel", 10, 6, at=(x, y, z), s=(0.7, 1.0, 1.0)))
	for pc in p:
		pc.rot("y", math.pi)
	put("PumpTruck", p)


def look(folder):
	"""Plain pictures of each part, to check shapes by eye."""
	import bpy
	from kit import G, hex_rgb
	from mathutils import Vector
	sc = bpy.context.scene
	sc.render.engine = "CYCLES"
	sc.cycles.samples = 12
	sc.cycles.use_denoising = True
	sc.render.resolution_x, sc.render.resolution_y = 1100, 620
	sc.view_settings.view_transform = "Standard"
	sc.world = sc.world or bpy.data.worlds.new("World")
	sc.world.use_nodes = True
	sc.world.node_tree.nodes["Background"].inputs["Color"].default_value = (*hex_rgb("cfe3f2"), 1)
	sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
	sun.data.energy = 3.0
	sun.rotation_euler = (math.radians(50), 0, math.radians(35))
	cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
	for o in (sun, cam):
		sc.collection.objects.link(o)
	sc.camera = cam
	ob = bpy.data.objects
	ob["TruckDrum"].matrix_world = ob["TruckDrum"].matrix_world.copy()
	ob["TruckDrum"].location = G(-0.6, 2.4, 0)
	ob["TruckDrum"].rotation_euler = (0, 0.2, 0)
	ob["PumpHopper"].location = G(3.3, 0, 0)
	ob["ChuteExt"].location = G(-4.55, 1.62, 0)
	os.makedirs(folder, exist_ok=True)
	sets = {"agitator": ["Truck", "TruckDrum", "ChuteExt"], "linepump": ["LinePump", "PumpHopper"], "pumptruck": ["PumpTruck", "PumpHopper"]}
	for nm, show in sets.items():
		for o in sc.objects:
			if o.type == "MESH":
				o.hide_render = o.name not in show
		for tag, eye in (("a", (7.5, 4.2, 9.0)), ("b", (-8.5, 3.6, 8.0)), ("c", (-6.0, 5.0, -9.0))):
			cam.location = G(*eye)
			cam.rotation_euler = (G(0, 1.5, 0) - cam.location).to_track_quat("-Z", "Y").to_euler()
			cam.data.lens = 46
			sc.render.filepath = os.path.join(folder, nm + "_" + tag + ".png")
			bpy.ops.render.render(write_still=True)


def main():
	reset()
	truck()
	line_pump()
	pump_truck()
	import bpy
	for o in bpy.context.scene.objects:
		if o.type == "MESH":
			print("  %-12s %5d triangles, %d materials" % (o.name, tri_count([o]), len(o.data.materials)))
	if "--preview" in sys.argv:
		look(sys.argv[sys.argv.index("--preview") + 1])
		return
	bpy.data.objects["TruckDrum"]["lift"] = 2.4
	bpy.data.objects["ChuteExt"]["lift"] = 1.6
	paint.bake(OUT.replace(".glb", "_paint.webp"))
	export_glb(OUT, ao=True, uv=True)
	print("wrote", OUT)


if __name__ == "__main__":
	main()
