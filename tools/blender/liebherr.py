"""The Liebherr parts of assets/plant/towers.glb: the bolted HC tower lengths
(the boom tower on Riverlight and every tower crane's mast), the saddle-jib
crane that sits on top, and the builder's hoist beside it. towers.py builds
and exports them; this file only makes the shapes.

Real sizes: a 290 HC length is 4.14 x 2.30 x 2.30 m, square corner posts,
square bracing, and two bolt sleeves on the outer faces of every post at each
end. A joint is eight bolts, two a corner, the head hard up under the lower
sleeve and one nut on top of the upper one. The ladder inside leans (about 80
degrees) from landing to landing, it isn't vertical.
"""
import math

from mathutils import Matrix, Vector

import kit
from kit import box, empty, lathe, loft, panel, plate, tube

LS = 4.14
LW = 2.3
PO = 0.20          # corner post
SLEEVE = 0.17      # bolt sleeve: length, radius (drawn a touch fat, so it reads on a TV)
SR = 0.06
# Where a corner's two sleeves sit: `OUT` out on one face, `ALONG` along it.
# mast_bolts.gd's hole() is the same spot, so keep the two in step.
OUT = LW * 0.5 + 0.044
ALONG = LW * 0.5 - PO + 0.045
JIB = 52.0
HOIST_SEC = 1.5
Y = "hc_yellow"


def cylinder(r, h, mat, segs=16, bevel=0.0, at=(0, 0, 0)):
	"""kit's upright cylinder, but centred on `at`."""
	return kit.cylinder(r, h, mat, segs, bevel, at=(0, -h * 0.5, 0)).move(*at)


def sq(a, b, w, h, mat=Y):
	"""A square bar from a to b: `w` across, `h` deep (toward up, or +x for an upright)."""
	a, b = Vector(a), Vector(b)
	d = b - a
	n = d.length
	d.normalize()
	ref = Vector((0, 1, 0)) if abs(d.y) < 0.95 else Vector((1, 0, 0))
	side = d.cross(ref).normalized()
	up = side.cross(d).normalized()
	m = Matrix((side, up, d)).transposed()
	p = box(w, h, n, mat)
	for v in p.bm.verts:
		v.co = m @ v.co + (a + b) * 0.5
	return p


def rod(a, b, r, mat, segs=6):
	return tube([a, b], r, mat, segs)


def sleeves():
	"""The eight sleeve spots (x, z)."""
	out = []
	for sx in (-1, 1):
		for sz in (-1, 1):
			out += [(sx * OUT, sz * ALONG), (sx * ALONG, sz * OUT)]
	return out


def ladder(p, a, b, w=0.4, mat="galv"):
	"""A leaning ladder from a to b, its rungs along z."""
	a, b = Vector(a), Vector(b)
	d = b - a
	for s in (-1, 1):
		o = Vector((0, 0, s * w * 0.5))
		p.append(sq(a + o, b + o, 0.03, 0.06, mat))
	n = int(d.length / 0.3)
	for i in range(n):
		q = a + d * ((i + 0.5) / n)
		p.append(sq(q - Vector((0, 0, w * 0.5)), q + Vector((0, 0, w * 0.5)), 0.028, 0.028, mat))


def mast_section(centred):
	root = empty("MastSection")
	c = LW * 0.5 - PO * 0.5
	corners = [(-c, -c), (c, -c), (c, c), (-c, c)]
	for i, (x, z) in enumerate(corners):
		sx, sz = math.copysign(1, x), math.copysign(1, z)
		p = [panel(PO, LS - 0.012, PO, Y, 0.018, at=(x, LS * 0.5, z))]
		for y in (0.03, LS - 0.03):
			p.append(box(PO + 0.035, 0.048, PO + 0.035, Y, at=(x, y, z)))
		for y in (SLEEVE * 0.5 + 0.003, LS - SLEEVE * 0.5 - 0.003):
			for sleeve_x, sleeve_z in ((sx * OUT, sz * ALONG), (sx * ALONG, sz * OUT)):
				p.append(cylinder(SR, SLEEVE - 0.006, Y, 10, at=(sleeve_x, y, sleeve_z)))
		centred("Chord%d" % i, p, root)
	# Faces: three girts and a diagonal each way, all square tube
	e = c - PO * 0.5 + 0.02
	zs = (0.42, LS * 0.5, LS - 0.42)
	for i in range(4):
		x1, z1 = corners[i]
		x2, z2 = corners[(i + 1) % 4]
		mid = Vector(((x1 + x2) * 0.5, 0, (z1 + z2) * 0.5))
		along = Vector((x2 - x1, 0, z2 - z1)).normalized()

		def at(s, y):
			return mid + along * s + Vector((0, y, 0))
		p = [sq(at(-e, y), at(e, y), 0.1, 0.1) for y in zs]
		up = 1 if i % 2 else -1
		p.append(sq(at(-e * up, zs[0] + 0.07), at(e * up, zs[1] - 0.07), 0.085, 0.085))
		p.append(sq(at(e * up, zs[1] + 0.07), at(-e * up, zs[2] - 0.07), 0.085, 0.085))
		centred("Face%d" % i, p, root)
	# The way up: a leaning ladder, and the landing at its head with the hatch it comes through
	p = []
	ladder(p, (-0.36, 0.06, 0), (0.36, LS + 0.03, 0))
	w = LW - 0.46
	y = LS - 0.34
	hx0, hx1 = 0.02, 0.62
	p.append(box(w * 0.5 + hx0, 0.03, w, "galv", at=((hx0 - w * 0.5) * 0.5, y, 0)))
	p.append(box(w * 0.5 - hx1, 0.03, w, "galv", at=((hx1 + w * 0.5) * 0.5, y, 0)))
	for s in (-1, 1):
		p.append(box(hx1 - hx0, 0.03, w * 0.5 - 0.3, "galv", at=((hx0 + hx1) * 0.5, y, s * (w * 0.25 + 0.15))))
	centred("Landing", p, root)


def mast_bolts():
	"""The eight bolts of one made-up joint, the joint at y 0."""
	p = []
	for i, (x, z) in enumerate(sleeves()):
		a = 0.3 * i
		p.append(cylinder(0.034, SLEEVE * 2 + 0.13, "bolt", 6, at=(x, 0.045, z)))
		p.append(cylinder(0.062, 0.045, "bolt", 6).rot("y", a).move(x, -SLEEVE - 0.022, z))
		p.append(cylinder(0.062, 0.055, "bolt", 6).rot("y", a + 0.4).move(x, SLEEVE + 0.028, z))
	return p


def truss(p, x0, x1, bay, w, h0, h1, chord, top, lace):
	"""A three-chord jib length along +x: two square chords at z +-w the trolley
	rides, one top chord, and the lacing between them."""
	n = max(1, round((x1 - x0) / bay))
	b = (x1 - x0) / n

	def h(x):
		return h0 + (h1 - h0) * (x - x0) / (x1 - x0)
	for s in (-1, 1):
		p.append(sq((x0, 0, s * w), (x1, 0, s * w), chord, chord))
	p.append(sq((x0 + b * 0.5, h(x0 + b * 0.5), 0), (x1 - b * 0.5, h(x1 - b * 0.5), 0), top, top))
	for i in range(n):
		x = x0 + i * b
		m = x + b * 0.5
		for s in (-1, 1):
			p.append(rod((x, 0.04, s * w), (m, h(m), 0), lace, Y, 5))
			p.append(rod((m, h(m), 0), (x + b, 0.04, s * w), lace, Y, 5))
		p.append(sq((x, 0, -w), (x, 0, w), lace * 1.6, lace * 1.6))
		s = 1 if i % 2 else -1
		p.append(rod((x, 0, -s * w), (x + b, 0, s * w), lace * 0.8, Y, 4))


def handrail(p, pts, h=1.0, gap=2.0, mat=Y):
	for a, b in zip(pts, pts[1:]):
		a, b = Vector(a), Vector(b)
		up = Vector((0, h, 0))
		p.append(sq(a + up, b + up, 0.045, 0.045, mat))
		p.append(sq(a + up * 0.52, b + up * 0.52, 0.03, 0.03, mat))
		n = max(1, round((b - a).length / gap))
		for i in range(n + 1):
			q = a + (b - a) * (i / n)
			p.append(sq(q, q + up, 0.04, 0.04, mat))


def crane_slew():
	p = []
	# The slewing ring on the mast's head: fixed seat, toothed ring, turning platform
	p.append(loft([(-1.42, -1.12, 1.12, 1.12), (-1.0, -1.25, 1.25, 1.25)], Y, cap_top=True))
	p.append(cylinder(1.22, 0.16, "dark_steel", 28, at=(0, -0.92, 0)))
	p.append(cylinder(1.14, 0.14, "galv", 28, at=(0, -0.77, 0)))
	p.append(panel(2.5, 0.5, 2.2, Y, 0.05, at=(0, -0.45, 0)))
	for s in (-1, 1):
		p.append(cylinder(0.17, 0.5, "dark_steel", 10, bevel=0.02, at=(0.75 * s, -0.02, 0.95 * s)))
	# The tower head: four square legs drawing in to the pendant pins, braced
	top = 7.0
	foot = [(-0.95, -0.8), (0.95, -0.8), (0.95, 0.8), (-0.95, 0.8)]

	def leg(i, y):
		f = 1.0 - (y + 0.2) / (top + 0.2) * 0.86
		x, z = foot[i % 4]
		return Vector((x * f, y, z * f))
	levels = (-0.2, 1.7, 3.4, 4.9, 6.2, top)
	for i in range(4):
		p.append(sq(leg(i, -0.2), leg(i, top), 0.15, 0.15))
		for k in range(1, 5):
			p.append(sq(leg(i, levels[k]), leg(i + 1, levels[k]), 0.08, 0.08))
		for k in range(5):
			a, b = (i, i + 1) if k % 2 else (i + 1, i)
			p.append(sq(leg(a, levels[k]), leg(b, levels[k + 1]), 0.065, 0.065))
	p.append(panel(0.5, 0.42, 0.5, Y, 0.04, at=(0, top + 0.05, 0)))
	p.append(cylinder(0.05, 0.6, "galv", 6, at=(0, top + 0.5, 0)))
	p.append(cylinder(0.1, 0.16, "red", 8, at=(0, top + 0.86, 0)))
	# The jib in three lengths, each lighter than the last, pinned end to end
	truss(p, 1.0, 20.0, 1.9, 0.7, 1.55, 1.5, 0.17, 0.17, 0.036)
	truss(p, 20.0, 38.0, 1.8, 0.7, 1.45, 1.4, 0.15, 0.15, 0.032)
	truss(p, 38.0, JIB, 1.75, 0.7, 1.3, 1.1, 0.13, 0.13, 0.028)
	for x in (20.0, 38.0):
		for s in (-1, 1):
			p.append(box(0.36, 0.24, 0.22, Y, at=(x, 0, s * 0.7)))
	p.append(panel(0.2, 0.5, 1.6, Y, 0.03, at=(JIB, 0.05, 0)))
	p.append(cylinder(0.16, 0.12, "dark_steel", 12).rot("x", math.pi / 2).move(JIB - 0.25, 0.32, 0))
	# The trolley's little winch at the root of the jib
	p.append(cylinder(0.2, 0.7, "dark_steel", 12).rot("x", math.pi / 2).move(3.2, 0.36, 0))
	# The counter jib: two deep girders, a grated walkway each side, the hoist winch, the ballast
	for s in (-1, 1):
		p.append(sq((-1.0, 0.1, s * 0.62), (-15.8, 0.1, s * 0.62), 0.16, 0.42))
		p.append(box(12.6, 0.05, 0.62, "galv", at=(-7.2, 0.26, s * 1.02)))
		handrail(p, [(-13.4, 0.28, s * 1.32), (-1.0, 0.28, s * 1.32)], 1.0, 2.1)
	for i in range(8):
		p.append(box(0.1, 0.24, 1.3, Y, at=(-1.6 - i * 1.7, 0.1, 0)))
	p.append(cylinder(0.42, 1.15, "dark_steel", 20).rot("x", math.pi / 2).move(-9.4, 0.85, 0))
	for z in (-0.6, 0.6):
		p.append(cylinder(0.56, 0.05, Y, 20).rot("x", math.pi / 2).move(-9.4, 0.85, z))
	p.append(panel(0.8, 0.75, 0.6, "dark_steel", 0.05, at=(-10.6, 0.72, -0.25)))
	p.append(panel(1.0, 1.6, 0.75, "cab", 0.03, at=(-6.3, 1.1, 0.0)))
	p.append(box(0.8, 0.5, 0.01, "grille", at=(-6.3, 1.45, 0.38)))
	for i in range(5):
		p.append(panel(0.4, 2.7, 1.12, "ballast", 0.03, at=(-13.75 - i * 0.44, -0.72, 0)))
		p.append(box(0.1, 0.16, 1.5, "dark_steel", at=(-13.75 - i * 0.44, 0.42, 0)))
	# The pendant bars: flat bars pinned in lengths, a pair fore, a pair aft
	for z in (-0.13, 0.13):
		for x, y in ((17.1, 1.56), (36.2, 1.45)):
			p.append(sq((0.1, top + 0.05, z), (x, y, z * 0.4), 0.035, 0.09))
		p.append(sq((-0.1, top + 0.05, z), (-13.2, 0.3, z * 4.6), 0.035, 0.09))
	# The cab hangs off the platform on the jib side, clear of the mast: raked glass front and floor
	x0, z0 = 1.55, 2.0
	shell = plate([(-0.95, -1.15), (0.55, -1.15), (0.98, -0.5), (0.98, 0.35), (0.7, 0.98), (-0.95, 0.98)], -0.72, 0.72, "cab", 0.04)
	p.append(shell.move(x0, -1.05, z0))
	p.append(sq((x0 + 0.60, -2.17, z0), (x0 + 1.0, -1.57, z0), 1.2, 0.03, "glass"))
	p.append(box(0.03, 0.72, 1.24, "glass", at=(x0 + 0.99, -1.12, z0)))
	p.append(sq((x0 + 0.99, -0.68, z0), (x0 + 0.73, -0.12, z0), 1.2, 0.03, "glass"))
	for s in (-1, 1):
		p.append(plate([(-0.15, -0.55), (0.6, -0.72), (0.86, -0.45), (0.86, 0.3), (0.62, 0.78), (-0.15, 0.78)], -0.015, 0.015, "glass").move(x0, -1.05, z0 + s * 0.73))
	p.append(sq((x0 - 0.4, 0.02, 0.9), (x0 - 0.4, 0.02, z0 + 0.6), 0.14, 0.2))
	p.append(sq((x0 + 0.5, 0.02, 0.9), (x0 + 0.5, 0.02, z0 + 0.6), 0.14, 0.2))
	p.append(box(1.9, 0.04, 0.6, "galv", at=(x0 - 2.0, -0.2, 1.5)))
	handrail(p, [(x0 - 2.9, -0.18, 1.78), (x0 - 1.05, -0.18, 1.78)], 1.0, 0.95)
	return p


def crane_trolley():
	p = []
	for z in (-0.7, 0.7):
		p.append(panel(1.5, 0.2, 0.07, Y, 0.02, at=(0, -0.12, z * 1.17)))
		for x in (-0.55, 0.55):
			p.append(cylinder(0.12, 0.08, "dark_steel", 12).rot("x", math.pi / 2).move(x, 0.19, z))
			p.append(box(0.1, 0.36, 0.05, Y, at=(x, 0.02, z * 1.17)))
	for x in (-0.62, 0.62):
		p.append(sq((x, -0.2, -0.82), (x, -0.2, 0.82), 0.1, 0.12))
	for z in (-0.24, 0.24):
		p.append(sq((-0.62, -0.2, z), (0.62, -0.2, z), 0.07, 0.12))
	for x in (-0.28, 0.28):
		p.append(cylinder(0.22, 0.09, "dark_steel", 16).rot("x", math.pi / 2).move(x, -0.32, 0))
	# The rope runner's maintenance basket on one side
	p.append(box(1.1, 0.04, 0.55, "galv", at=(0, -0.62, 1.2)))
	for x in (-0.52, 0.52):
		p.append(sq((x, -0.62, 1.46), (x, 0.3, 1.46), 0.035, 0.035))
		p.append(sq((x, -0.62, 0.94), (x, -0.1, 0.86), 0.035, 0.035))
	for y in (-0.15, 0.3):
		p.append(sq((-0.52, y, 1.46), (0.52, y, 1.46), 0.035, 0.035))
	return p


def crane_hook():
	"""The hook block off John's crane photo: a wide red box of two cheek plates
	with cut corners, a sheave near each end for the outer falls, the middle fall
	on a socket on top, a swivel under it and a dark forged hook. Rope at y 0."""
	p = []
	outline = [(-0.33, -0.60), (0.33, -0.60), (0.50, -0.44), (0.50, -0.12), (0.42, -0.06), (-0.42, -0.06), (-0.50, -0.12), (-0.50, -0.44)]
	for s in (-1, 1):
		p.append(plate(outline, s * 0.105 - 0.018, s * 0.105 + 0.018, "red", 0.008))
		for x in (-0.30, 0.30):
			# the sheave's pin: boss, washer and nut
			p.append(cylinder(0.075, 0.02, "red", 16).rot("x", math.pi / 2).move(x, -0.30, s * 0.133 - 0.01))
			p.append(cylinder(0.042, 0.05, "galv", 6).rot("x", math.pi / 2).move(x, -0.30, s * 0.15 - 0.025))
		for x, y in ((-0.44, -0.16), (0.44, -0.16), (-0.13, -0.12), (0.13, -0.12), (-0.30, -0.54), (0.30, -0.54), (0.0, -0.44)):
			p.append(cylinder(0.018, 0.03, "galv", 6).rot("x", math.pi / 2).move(x, y, s * 0.13 - 0.015))
	for x in (-0.30, 0.30):
		p.append(lathe([(0.0, -0.035), (0.215, -0.035), (0.225, -0.028), (0.185, -0.008), (0.185, 0.008), (0.225, 0.028), (0.215, 0.035), (0.0, 0.035)], 24, "dark_steel").rot("x", math.pi / 2).move(x, -0.30, 0))
	# The spacer along the bottom, and the socket the middle fall ends in
	p.append(panel(0.62, 0.05, 0.19, "red", 0.01, at=(0, -0.57, 0)))
	p.append(panel(0.13, 0.16, 0.19, "red", 0.01, at=(0, -0.13, 0)))
	p.append(lathe([(0.05, -0.08), (0.06, -0.04), (0.035, 0.10), (0.022, 0.12)], 10, "dark_steel"))
	# The swivel and the hook: thick at the bowl, thin at the tip, a sprung latch across the mouth
	p.append(cylinder(0.10, 0.07, "red", 16, 0.012, at=(0, -0.665, 0)))
	p.append(cylinder(0.068, 0.07, "dark_steel", 14, 0.01, at=(0, -0.73, 0)))
	p.append(cylinder(0.045, 0.14, "dark_steel", 12, at=(0, -0.85, 0)))
	c, R = (-0.012, -1.03), 0.125
	pts = [(0, -0.80, 0), (0.012, -0.865, 0), (0.062, -0.925, 0)]
	for k in range(17):
		a = math.radians(28 - k * 14.2)
		pts.append((c[0] + math.cos(a) * R, c[1] + math.sin(a) * R, 0))
	pts.append((c[0] - 0.165, c[1] + 0.115, 0))
	n = len(pts)

	def thick(t):
		i = t * (n - 1)
		return 0.042 + 0.026 * math.sin(min(1.0, max(0.0, (i - 1.0) / 13.0)) * math.pi) - 0.026 * max(0.0, (i - 13.0) / (n - 14.0))
	p.append(tube(pts, thick, "dark_steel", 14))
	p.append(sq((0.03, -0.895, 0), (-0.135, -0.955, 0), 0.055, 0.014, "galv"))
	return p


def hoist_mast():
	"""1.5 m of rack-and-pinion hoist mast, 0.65 square: round corner tubes, light lacing, the rack."""
	w = 0.325 - 0.038
	cs = [(-w, -w), (w, -w), (w, w), (-w, w)]
	p = []
	for x, z in cs:
		p.append(rod((x, 0, z), (x, HOIST_SEC, z), 0.038, "galv", 8))
		p.append(cylinder(0.055, 0.05, "galv", 8, at=(x, HOIST_SEC - 0.03, z)))
	for i in range(4):
		x1, z1 = cs[i]
		x2, z2 = cs[(i + 1) % 4]
		p.append(rod((x1, 0.08, z1), (x2, HOIST_SEC * 0.5, z2), 0.014, "galv", 5))
		p.append(rod((x2, HOIST_SEC * 0.5, z2), (x1, HOIST_SEC - 0.08, z1), 0.014, "galv", 5))
		p.append(sq((x1, 0.06, z1), (x2, 0.06, z2), 0.045, 0.045, "galv"))
	p.append(box(0.05, HOIST_SEC, 0.06, "dark_steel", at=(w + 0.063, HOIST_SEC * 0.5, 0)))
	for k in range(15):
		p.append(box(0.03, 0.05, 0.06, "dark_steel", at=(w + 0.1, 0.05 + k * 0.1, 0)))
	return p


def hoist_cage():
	"""The cage: channel frame, sheet kick panels, mesh above, a slatted gate
	each end that lifts, and the drive on the roof against the mast (-x)."""
	p = []
	H = 2.3
	e = 0.77
	p.append(panel(1.6, 0.12, 1.6, "dark_steel", 0.015, at=(0, 0.05, 0)))
	p.append(panel(1.6, 0.07, 1.6, "dark_steel", 0.015, at=(0, H, 0)))
	for x in (-e, e):
		for z in (-e, e):
			p.append(box(0.07, H, 0.07, Y, at=(x, H * 0.5, z)))
	# The two closed sides: sheet to knee height, mesh between rails above
	for x in (-e, e):
		p.append(box(0.02, 0.62, 1.48, Y, at=(x, 0.42, 0)))
		for y in (0.75, 1.5, H - 0.08):
			p.append(box(0.045, 0.05, 1.5, Y, at=(x, y, 0)))
		for k in range(1, 12):
			t = -e + k * 2 * e / 12
			p.append(sq((x, 0.75, t), (x, H - 0.08, t), 0.012, 0.012, "galv"))
		for k in range(1, 8):
			y = 0.75 + k * 0.185
			p.append(sq((x, y, -e), (x, y, e), 0.012, 0.012, "galv"))
	# The gates: a frame of slats, a yellow and black sill
	for z in (-e, e):
		for y in (0.14, 1.12, 1.98):
			p.append(box(1.46, 0.05, 0.035, Y, at=(0, y, z)))
		for k in range(1, 9):
			x = -e + k * 2 * e / 9
			p.append(box(0.025, 1.84, 0.02, "galv", at=(x, 1.06, z)))
	# The drive: two motors stood on their gearboxes, on a plate against the mast
	p.append(panel(0.1, 1.25, 1.1, Y, 0.02, at=(-0.74, H + 0.66, 0)))
	for z in (-0.28, 0.28):
		p.append(panel(0.42, 0.36, 0.34, "dark_steel", 0.04, at=(-0.46, H + 0.3, z)))
		p.append(cylinder(0.15, 0.46, "dark_steel", 14, bevel=0.02, at=(-0.42, H + 0.72, z)))
		p.append(cylinder(0.17, 0.07, "galv", 14, at=(-0.42, H + 0.98, z)))
	p.append(panel(0.3, 0.5, 0.42, "cab", 0.02, at=(0.3, H + 0.28, -0.45)))
	# The roof's handrail, for the mast crew
	handrail(p, [(-0.72, H + 0.03, -e), (e, H + 0.03, -e), (e, H + 0.03, e), (-0.72, H + 0.03, e)], 1.05, 1.5)
	p.append(cylinder(0.06, 0.12, "red", 8, at=(0.5, H + 0.1, 0.55)))
	return p
