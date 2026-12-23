"""The tall plant (assets/plant/towers.glb): the boom tower's lattice sections
and the placing boom on top, the builder's hoist, and the tower crane. Each
part is a top-level node the game picks out with factory.gd's prop(); sizes
and origins match the code that places them.

Run:  python tools/blender/towers.py

MastSection: a Liebherr HC length (liebherr.py), 2.3 square, 4.14 tall, base
  at y 0 (main.gd / climb.gd; the crane's 2.2 m mast is the same section
  scaled). Its posts, faces and ladder are separate meshes, each with its
  origin at its own middle, so a dropped section can bend apart (climb.gd
  _wreck / _bend). MastBolts: a made-up joint's eight bolts, the joint at y 0.
BoomCollar: the climbing collar and work deck at the tower head (main.head).
BoomTurret: the slewing unit (main.yaw_node); the first arm pins at y 1.7.
BoomArm1 / BoomArm2: 20 m long out along +x from the pin; the game stretches
  them to the kit's length. BoomTip: the elbow the hose hangs off.
HoistMastSection: 1.5 m of hoist mast, 0.65 square, base at y 0.
HoistCage: 1.6 square floor at y 0, the mast side at -x.
CraneSlew: everything that slews on the tower crane, y 0 at the jib's bottom
  chords, jib out along +x (JIB 52 m), counter jib along -x.
CraneTrolley: rides the jib's bottom chords. CraneHook: the hook block, the
  rope at its top (y 0).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from kit import (box, build, cylinder, empty, export_glb, lathe, panel, plate, reset, torus,  # noqa: E402
	tri_count, tube)  # noqa: E402

import liebherr as lb  # noqa: E402
import paint  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "plant", "towers.glb")

PALETTE = {
	"steel": "afc0d2", "dark_steel": "6b7480", "machine": "ffc72c", "machine_dark": "e0a800",
	"chassis": "24324f", "orange": "ff7a1a", "pipe": "dce1e6", "clamp": "c7d0da", "rubber": "1d1f23",
	"glass": "5b7fa8", "cab": "f4f7fa", "grille": "2b2b2b", "ballast": "a7aaa6", "red": "e5383b",
	"rope": "2b2b2b", "hc_yellow": "e6a417", "galv": "aeb6bb", "bolt": "3b3d40",
}

SHOULDER = 1.7
ARM = 20.0


def bar(a, b, r, mat, segs=6):
	return tube([a, b], r, mat, segs)


def put(name, pieces, at=(0, 0, 0), parent=None, smooth=True):
	return build(name, pieces, PALETTE, parent, at=at, smooth=smooth)


def centred(name, pieces, parent, smooth=True, crease=None):
	"""A mesh whose origin is the middle of its own pieces."""
	n = 0
	s = [0.0, 0.0, 0.0]
	for pc in pieces:
		for v in pc.bm.verts:
			s[0] += v.co.x
			s[1] += v.co.y
			s[2] += v.co.z
			n += 1
	c = (s[0] / n, s[1] / n, s[2] / n)
	for pc in pieces:
		pc.move(-c[0], -c[1], -c[2])
	o = build(name, pieces, PALETTE, parent, at=c, smooth=smooth, crease=crease)
	if crease:
		o["ao_floor"] = 0.6
	return o


# ---------------------------------------------------------------- boom tower

def boom_collar():
	p = []
	# The collar that clamps the tower head, then the deck plate on top
	for s in (-1, 1):
		p.append(box(2.5, 0.5, 0.2, "machine_dark", bevel=0.03, at=(0, -0.2, s * 1.15)))
		p.append(box(0.2, 0.5, 2.5, "machine_dark", bevel=0.03, at=(s * 1.15, -0.2, 0)))
	p.append(box(3.8, 0.14, 3.8, "machine_dark", bevel=0.03, at=(0, 0.13, 0)))
	for s in (-1, 1):
		p.append(box(3.8, 0.12, 0.04, "orange", at=(0, 0.26, s * 1.88)))
		p.append(box(0.04, 0.12, 3.8, "orange", at=(s * 1.88, 0.26, 0)))
	# Handrails: posts, top and mid rails
	for x in (-1.85, -0.62, 0.62, 1.85):
		for s in (-1, 1):
			p.append(bar((x, 0.2, s * 1.85), (x, 1.07, s * 1.85), 0.03, "orange"))
			p.append(bar((s * 1.85, 0.2, x), (s * 1.85, 1.07, x), 0.03, "orange"))
	for y, r in ((1.05, 0.04), (0.62, 0.028)):
		ring = [(-1.85, y, -1.85), (1.85, y, -1.85), (1.85, y, 1.85), (-1.85, y, 1.85)]
		for i in range(4):
			p.append(bar(ring[i], ring[(i + 1) % 4], r, "orange"))
	put("BoomCollar", p)


def boom_turret():
	"""What slews: the toothed ring, the turntable, the two cheeks arm 1 hangs
	between, the motor housings each side (the name goes on them) and the oil
	cooler, after the photos of the Tannery's boom (origin: the head, y 0.18
	the ring's underside, SHOULDER arm 1's pin)."""
	p = []
	# The slewing ring's teeth, and the turntable on it
	n = 44
	teeth = []
	for k in range(n):
		a = 2 * math.pi * k / n
		for da, r in ((-0.045, 0.90), (-0.028, 0.96), (0.028, 0.96), (0.045, 0.90)):
			teeth.append((math.cos(a + da) * r, math.sin(a + da) * r))
	p.append(plate(teeth, 0, 0.14, "dark_steel").rot("x", -math.pi / 2).move(0, 0.19, 0))
	p.append(cylinder(0.88, 0.12, "machine", 28, at=(0, 0.33, 0)))
	for s in (-1, 1):
		# (a cheek each side, its foot welded along the turntable, a boss at the pin)
		p.append(plate([(-0.86, 0.44), (0.86, 0.44), (0.80, 0.72), (0.34, 1.55), (0.26, 1.86), (0.12, 1.98), (-0.12, 1.98),
			(-0.28, 1.86), (-0.62, 1.05), (-0.86, 0.80)], s * 0.36 - 0.04, s * 0.36 + 0.04, "machine", 0.012))
		p.append(cylinder(0.17, 0.10, "machine_dark", 18).rot("x", math.pi / 2).move(0, SHOULDER, s * 0.42 - 0.05))
		p.append(cylinder(0.06, 0.16, "dark_steel", 12).rot("x", math.pi / 2).move(0, SHOULDER, s * 0.46 - 0.08))
		# (the housings: a door each, its hinges and handle)
		p.append(panel(1.50, 0.92, 0.66, "machine", 0.03, at=(-0.05, 0.92, s * 0.76)))
		p.append(panel(0.012, 0.80, 0.012, "grille", at=(0.62, 0.92, s * 1.092)))
		p.append(panel(0.05, 0.10, 0.03, "grille", at=(0.66, 0.90, s * 1.09)))
		p.append(panel(1.34, 0.05, 0.03, "grille", at=(-0.05, 0.53, s * 1.085)))
	# The bracket out front that arm 1's ram stands on
	for s in (-1, 1):
		p.append(plate([(0.5, 0.44), (0.95, 0.44), (1.36, 0.68), (1.36, 0.84), (1.20, 0.90), (0.5, 0.90)], s * 0.17 - 0.03, s * 0.17 + 0.03, "machine", 0.008))
	# The oil cooler and the hydraulic tank at the back
	p.append(panel(0.42, 0.62, 0.86, "grille", 0.03, at=(-1.06, 0.86, 0)))
	for k in range(5):
		p.append(panel(0.03, 0.05, 0.74, "dark_steel", at=(-1.275, 0.64 + k * 0.11, 0)))
	p.append(cylinder(0.15, 0.5, "machine_dark", 14, bevel=0.03, at=(-0.62, 1.40, 0)))
	# The delivery line up through the middle, out to the first swivel
	p.append(tube([(0.0, 0.3, 0.10), (0.0, 1.05, 0.10), (0.04, 1.30, 0.20), (0.04, 1.52, 0.38), (0.04, 1.66, 0.60), (0.12, SHOULDER, 0.62)],
		0.075, "red", 10))
	p.append(torus(0.085, 0.028, "clamp", 10, 5, at=(0.0, 0.98, 0.10)))
	build("BoomTurret", p, PALETTE, None, crease=38)


def boom_foot():
	"""What doesn't slew: the square skirt over the adaptor's top tier (its
	pins flush, in the same square as the adaptor's) and the ribbed flare up
	to the slewing ring. The head's origin is 0.62 over the column's top."""
	h = 0.475
	p = [panel(2 * h, 0.33, 2 * h, "machine", 0.012, at=(0, -0.205, 0))]
	for s in (-1, 1):
		for x in (-0.275, 0.275):
			p.append(cylinder(0.062, 0.03, "grille", 14).rot("x", math.pi / 2).move(x, -0.21, s * (h + 0.005) - 0.015))
			p.append(cylinder(0.024, 0.03, "clamp", 8).rot("x", math.pi / 2).move(x, -0.21, s * (h + 0.018) - 0.015))
	p.append(lathe([(0.52, -0.05), (0.60, 0.02), (0.84, 0.13), (0.86, 0.19)], 28, "machine", cap_bottom=False))
	for k in range(14):
		a = 2 * math.pi * (k + 0.5) / 14
		p.append(plate([(0.50, -0.05), (0.60, -0.05), (0.86, 0.10), (0.86, 0.15), (0.5, 0.12)], -0.012, 0.012, "machine").rot("y", a))
	build("BoomFoot", p, PALETTE, None, crease=38)


def tapered_box(length, h0, h1, w0, w1, mat, y=0.0):
	b = box(length, 1.0, 1.0, mat, bevel=0.06, at=(length * 0.5, 0, 0))

	def fn(v):
		t = max(0.0, min(1.0, v.x / length))
		return (v.x, y + v.y * (h0 + (h1 - h0) * t), v.z * (w0 + (w1 - w0) * t))
	return b.warp(fn)


def boom_arm(name, h0, h1, w0, w1, ram_top):
	p = [tapered_box(ARM, h0, h1, w0, w1, "machine")]
	# Pin bosses at each end
	p.append(cylinder(h0 * 0.48, w0 + 0.12, "chassis", 14).rot("x", math.pi / 2).move(0, 0, -(w0 + 0.12) * 0.5))
	p.append(cylinder(h1 * 0.5, w1 + 0.1, "chassis", 14).rot("x", math.pi / 2).move(ARM, 0, -(w1 + 0.1) * 0.5))
	# The luffing ram: under the first arm, over the knuckle on the second
	sy = 1 if ram_top else -1
	ry = sy * (h0 * 0.5 + 0.2)
	p.append(box(0.3, 0.22, 0.26, "chassis", bevel=0.03, at=(0.9, sy * (h0 * 0.5 + 0.08), 0)))
	p.append(cylinder(0.15, 3.4, "machine_dark", 12).rot("z", -math.pi / 2).move(1.0, ry, 0))
	p.append(cylinder(0.075, 2.6, "steel", 10).rot("z", -math.pi / 2).move(4.3, ry, 0))
	p.append(box(0.3, 0.22, 0.26, "chassis", bevel=0.03, at=(6.9, sy * (h0 * 0.5 + 0.02), 0)))
	# The delivery pipe along the side, clamped every 3 m
	pz = (w0 * 0.5 + 0.1)
	p.append(bar((-0.2, 0.05, pz), (ARM - 0.3, 0.05, pz), 0.065, "pipe", 10))
	x = 1.5
	while x < ARM:
		p.append(torus(0.075, 0.025, "clamp", 10, 5).rot("z", math.pi / 2).move(x, 0.05, pz))
		p.append(box(0.08, 0.06, 0.12, "dark_steel", at=(x, 0.05, pz - 0.08)))
		x += 3.0
	put(name, p)


def boom_tip():
	p = [tube([(-0.35, 0.05, 0.38), (-0.05, 0.05, 0.38), (0.12, -0.05, 0.2), (0.0, -0.3, 0.0)], 0.07, "pipe", 10)]
	p.append(torus(0.085, 0.03, "clamp", 10, 5, at=(0.0, -0.28, 0.0)))
	p.append(cylinder(0.12, 0.16, "dark_steel", 12, bevel=0.02, at=(0, -0.45, 0)))
	p.append(cylinder(0.19, 0.08, "rubber", 12, bevel=0.02, at=(0, -0.52, 0)))
	put("BoomTip", p)


# ---------------------------------------------------------------- hoist

HOIST_SEC = 1.5


def solid(name, pieces):
	o = build(name, pieces, PALETTE, crease=32)
	o["ao_floor"] = 0.6
	return o


def main():
	reset()
	lb.mast_section(lambda n, p, r: centred(n, p, r, crease=32))
	solid("MastBolts", lb.mast_bolts())
	boom_collar()
	boom_turret()
	boom_foot()
	boom_arm("BoomArm1", 0.7, 0.5, 0.56, 0.46, False)
	boom_arm("BoomArm2", 0.5, 0.34, 0.44, 0.34, True)
	boom_tip()
	solid("HoistMastSection", lb.hoist_mast())
	solid("HoistCage", lb.hoist_cage())
	solid("CraneSlew", lb.crane_slew())
	solid("CraneTrolley", lb.crane_trolley())
	solid("CraneHook", lb.crane_hook())
	import bpy
	tot = 0
	for o in bpy.context.scene.objects:
		if o.type == "MESH":
			t = tri_count([o])
			tot += t
			print("  %-18s %5d triangles" % (o.name, t))
	print("  total %d" % tot)
	# (it all stands in the air: rain runs and worn edges, no mud off the ground)
	paint.bake(OUT.replace(".glb", "_paint.webp"), mud=0.0)
	export_glb(OUT, ao=True, uv=True)
	print("wrote", OUT)


if __name__ == "__main__":
	main()
