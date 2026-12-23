"""The CityCat and its terminal (assets/citycat/citycat.glb): the Northshore
Hamilton stop over the river from Bulimba, and the boat that calls there.

Run:  python tools/blender/citycat.py

  CityCat        a 25 m catamaran: navy hulls, a white cabin wrapped in dark
                 glass with a navy band, the wheelhouse up on the roof
                 forward, open decks at the bow and stern with rails and
                 life rings. Bow towards +x, waterline at y = 0.
  Terminal       the pontoon: deck at y = 0.8, 30 m along x, river side -z,
                 bank side +z; a winged shelter roof, a glass windbreak with
                 benches along it (a gap for the gangway), boarding rails with a gap in the middle,
                 a stop sign, bins, a life ring box and two guide piles.
  GangwaySpan    6 m of gangway (along +z from z = 0), trusses and
                 handrails; the game lays as many as the walk to the bank
                 needs.
  GangwayLanding the concrete landing at the bank end.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402  (before bmesh, which it provides)
import paint  # noqa: E402
from kit import Piece, box, build, cylinder, export_glb, lathe, panel, reset, torus, tri_count, tube  # noqa: E402
from line_gear import skin  # noqa: E402
from water import Boat, coach  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "citycat", "citycat.glb")

PALETTE = {
	"navy": "1f4f8f", "white": "f4f7fa", "glass": "2a3a48", "rubber": "222222", "rail": "d2d6d8",
	"ring": "ff7a1a", "yellow": "ffc72c", "concrete": "b9b7b0", "deck": "8d9196", "seat": "2f6fd1",
	"fascia": "5a6b78", "screen": "9cc3d6", "pile": "4a5056", "sign_blue": "1f4f9a", "bin": "2f5f3f", "antifoul": "7a2a24",
}


def put(name, pieces):
	o = build(name, pieces, PALETTE, None, crease=35)
	o["ao_floor"] = 0.55       # (big panels between few corners: full shading would smear)
	return o


def side(poly, z0, z1, mat):
	"""A side profile [(x, y)] run across from z0 to z1."""
	p = Piece(mat)
	bm = p.bm
	a = [bm.verts.new((x, y, z0)) for x, y in poly]
	b = [bm.verts.new((x, y, z1)) for x, y in poly]
	n = len(poly)
	for i in range(n):
		j = (i + 1) % n
		bm.faces.new((a[i], a[j], b[j], b[i]))
	bm.faces.new(list(reversed(a)))
	bm.faces.new(b)
	return p


def rail(points, mat="rail", r=0.03):
	return tube(points, r, mat, 6)


def life_ring(at, face_z):
	return torus(0.3, 0.07, "ring", 12, 6).rot("x", math.pi / 2).move(at[0], at[1], at[2] + 0.04 * face_z)


# ------------------------------------------------------------------ the boat

def demihull(z0):
	"""One of the cat's two slim hulls: a fine bow raked forward over the water, round bilges, a flat transom."""
	b = Boat(25.0, 1.75, 1.48, 0.34, 0.50, rake=1.4, chine=0.85, segs=22, stern=0.92, power=2.4, flare=0.10)
	p = [b.shell("navy", "antifoul", boot="white"), b.gunwale(0.075, "rubber", -0.08, 0.02), b.deck("deck", 0.02, 0.02, 0.0)]
	for s in (-1, 1):      # (the yellow flash along each side)
		p.append(tube([(b.x(t, 0.8), 0.98 + 0.34 * max(0.0, t - 0.2) ** 2, s * (b.hb(t) * 0.985 + 0.004)) for t in [0.02 + 0.045 * k for k in range(21)]], 0.055, "yellow", 5))
	return [q.move(0, 0, z0) for q in p]


def citycat():
	p = demihull(-2.75) + demihull(2.75)
	L = 12.5
	# the wet deck between the hulls, arched under, its front edge swept back in the middle
	p.append(side([(-L + 0.2, 1.42), (L - 2.6, 1.42), (L - 1.7, 1.62), (L - 1.7, 1.76), (-L + 0.2, 1.76)], -2.75, 2.75, "white"))
	p.append(side([(-L + 0.2, 1.60), (L - 2.6, 1.60), (L - 2.6, 1.77), (-L + 0.2, 1.77)], -3.58, 3.58, "white"))
	p.append(panel(20.4, 0.03, 6.9, "deck", at=(-1.9, 1.785, 0)))
	# the main cabin: a white skirt, one long wrap of dark glass, rounded and raked at the front
	x0, x1 = -8.8, 6.6
	p += coach(x0, x1 + 0.3, 1.78, 2.02, 6.75, 6.35, "white", "glass", 1.55, 0.10, (0.33, 0.86), 1.7, 0.05, post=0.035)
	for s in (-1, 1):
		p.append(panel(x1 - x0 - 2.4, 0.15, 0.03, "navy", 0.006).move((x0 + x1) / 2 - 0.9, 2.28, s * 3.352))
		for k in range(8):      # (mullions)
			x = x0 + 1.5 + 1.55 * k
			p.append(tube([(x, 2.45, s * 3.325), (x, 3.52, s * 3.215)], 0.030, "white", 4))
		p.append(panel(1.05, 1.62, 0.05, "glass", 0.02).move(x0 + 0.72, 2.66, s * 3.30))      # (the door aft)
		p.append(tube([(x0 + 0.32, 2.5, s * 3.36), (x0 + 0.32, 2.9, s * 3.34)], 0.018, "rail", 5))
	# the roof, its edge a white visor out over the glass
	p += coach(x0 - 0.45, x1 - 0.55, 3.74, 0.20, 6.85, 6.60, "white", None, 0.35, 0.0, nose=1.9, crown=0.10)
	# the wheelhouse up on the roof, forward
	p += coach(1.2, 5.2, 3.94, 1.28, 3.25, 2.75, "white", "glass", 0.85, 0.25, (0.30, 0.88), 0.9, 0.03, post=0.035)
	p += coach(1.05, 4.75, 5.20, 0.14, 3.25, 3.05, "white", None, 0.2, 0.0, nose=1.0, crown=0.06)
	p.append(torus(1.0, 0.03, "navy", 28, 4).scale(1.70, 1, 1.52).move(2.9, 5.19, 0))
	# mast: nav light, radar scanner, aerials, the horn
	p.append(lathe([(0.075, 5.3), (0.05, 6.75), (0.0, 6.78)], 10, "white", cap_bottom=False).move(1.9, 0, 0))
	p.append(tube([(1.9, 5.9, -0.7), (1.9, 6.0, 0), (1.9, 5.9, 0.7)], 0.03, "white", 6))
	p.append(panel(0.14, 0.09, 1.25, "fascia", 0.02, at=(2.12, 6.32, 0)))
	p.append(cylinder(0.10, 0.12, "fascia", 10, at=(2.12, 6.16, 0)))
	p.append(cylinder(0.05, 0.13, "yellow", 8, at=(1.9, 6.76, 0)))
	for z in (-0.7, 0.7):
		p.append(tube([(1.9, 5.9, z), (1.7, 7.9, z)], 0.010, "white", 4))
	p.append(lathe([(0.03, 0.0), (0.035, 0.22), (0.09, 0.36)], 10, "rail").rot("z", -math.pi / 2).move(4.2, 5.45, 0.7))
	# roof kit: air con pods, a hatch, the life raft canisters in their cradles, solar panels aft
	for x in (-0.9, -3.0):
		p.append(box(1.45, 0.34, 1.15, "white", 0.09, at=(x, 4.17, 0)))
		for z in (-0.28, 0.28):
			p.append(cylinder(0.22, 0.02, "fascia", 14, at=(x, 4.34, z)))
	for z in (-1.9, 1.9):
		p.append(lathe([(0.0, -0.62), (0.24, -0.60), (0.31, -0.52), (0.31, 0.52), (0.24, 0.60), (0.0, 0.62)], 14, "white").rot("z", math.pi / 2).move(-1.8, 4.33, z))
		for x in (-2.15, -1.45):
			p.append(box(0.06, 0.26, 0.62, "rail", at=(x, 4.10, z)))
	for k in range(4):
		p.append(panel(0.98, 0.035, 4.4, "glass", 0.006, at=(-4.9 - 1.05 * k, 4.09, 0)))
	# the bow deck: rails on stanchions, boarding gates at its shoulders, bitts and an anchor winch
	bow = [(x1 - 0.2, -3.42), (L - 2.7, -3.42), (L - 1.75, -2.9), (L - 1.75, 2.9), (L - 2.7, 3.42), (x1 - 0.2, 3.42)]
	for y, r in ((2.80, 0.028), (2.46, 0.014), (2.13, 0.014)):
		p.append(rail([(x, y, z) for x, z in bow], r=r))
	posts = [(x1 - 0.2, 3.42), (x1 + 1.2, 3.42), (L - 2.7, 3.42), (L - 1.75, 2.9), (L - 1.75, 1.45), (L - 1.75, 0.0)]
	for x, z in posts:
		for s in (-1, 1) if z else (1,):
			p.append(tube([(x, 1.76, z * s), (x, 2.80, z * s)], 0.024, "rail", 6))
	for s in (-1, 1):
		p.append(panel(1.15, 0.86, 0.05, "yellow", 0.015, at=(x1 + 0.55, 2.32, 3.44 * s)))
		p.append(panel(1.05, 0.30, 0.055, "white", 0.01, at=(x1 + 0.55, 2.42, 3.445 * s)))
		p.append(torus(0.29, 0.062, "ring", 18, 7).rot("x", math.pi / 2).move(L - 3.4, 2.36, 3.46 * s))
		for x in (L - 2.9, -L + 1.0):
			for dx in (-0.12, 0.12):
				p.append(lathe([(0.055, 0.0), (0.05, 0.20), (0.07, 0.22), (0.0, 0.24)], 9, "rail").move(x + dx, 1.78, 3.05 * s))
	p.append(box(0.55, 0.30, 0.65, "fascia", 0.05, at=(L - 2.6, 1.92, 0)))
	p.append(tube([(L - 1.62, 1.55, -2.9), (L - 1.55, 1.52, 0), (L - 1.62, 1.55, 2.9)], 0.13, "rubber", 8))
	# the stern deck under the open sky: rows of seats, rails, a flag, life rings facing aft
	for s in (-1, 1):
		for x in (-9.75, -10.75):
			for k in range(3):
				z = s * (0.75 + 0.55 * k)
				p.append(panel(0.42, 0.05, 0.47, "seat", 0.018, at=(x, 2.20, z)))
				p.append(panel(0.05, 0.46, 0.47, "seat", 0.018).rot("z", -0.16).move(x - 0.24, 2.46, z))
			p.append(tube([(x, 2.12, s * 0.55), (x, 2.12, s * 2.05)], 0.025, "rail", 5))
			for z in (0.75, 1.85):
				p.append(tube([(x, 1.78, s * z), (x, 2.12, s * z)], 0.022, "rail", 5))
		stern = [(x0 - 0.1, 3.45), (-L + 0.35, 3.45), (-L + 0.35, 0.95)]
		for y, r in ((2.80, 0.028), (2.46, 0.014), (2.13, 0.014)):
			p.append(rail([(x, y, z * s) for x, z in stern], r=r))
		for x, z in stern + [((x0 - L) / 2, 3.45), (-L + 0.35, 2.2)]:
			p.append(tube([(x, 1.76, z * s), (x, 2.80, z * s)], 0.024, "rail", 6))
		p.append(torus(0.29, 0.062, "ring", 18, 7).rot("z", math.pi / 2).move(-L + 0.27, 2.36, 1.6 * s))
		p.append(cylinder(0.36, 0.05, "fascia", 14).rot("z", math.pi / 2).move(-L - 0.01, 0.25, 2.75 * s))      # (the exhaust)
	p.append(tube([(-L + 0.3, 1.8, 0), (-L - 0.25, 3.9, 0)], 0.022, "white", 6))
	p.append(skin(lambda u, v: (-L - 0.22 - 0.95 * u, 3.85 - 0.12 * u - 0.55 * v, 0.07 * math.sin(6.0 * u + v)), 8, 3, 0.012, "sign_blue"))
	put("CityCat", p)


# ------------------------------------------------------------------ the stop

def terminal():
	p = []
	W, D = 30.0, 9.0
	# pontoon: concrete float, deck at 0.8, yellow edge, rubber fender river side
	for k in range(3):
		p.append(panel(W / 3 - 0.06, 1.4, D, "concrete", 0.05, at=(-10.0 + 10.0 * k, 0.1, 0)))
	p.append(box(W - 0.4, 0.04, D - 0.4, "deck", at=(0, 0.82, 0)))
	for z in (-D / 2 + 0.12, D / 2 - 0.12):
		p.append(box(W, 0.06, 0.24, "yellow", at=(0, 0.83, z)))
	for x in (-W / 2 + 0.12, W / 2 - 0.12):
		p.append(box(0.24, 0.06, D, "yellow", at=(x, 0.83, 0)))
	p.append(panel(W, 0.40, 0.30, "rubber", 0.06, at=(0, 0.42, -D / 2 - 0.12)))
	for x in range(-13, 14, 2):
		p.append(tube([(x, 0.72, -D / 2 - 0.30), (x, -0.45, -D / 2 - 0.30)], 0.13, "rubber", 9))
	# guide piles behind the pontoon, with collars
	for x in (-11.0, 11.0):
		p.append(lathe([(0.55, -3.0), (0.55, 5.90), (0.60, 5.92), (0.60, 6.10), (0.0, 6.55)], 18, "pile", cap_bottom=False).move(x, 0, D / 2 + 0.7))
		p[-1].paint("white", lambda c: c.y > 5.9)
		p.append(torus(0.74, 0.11, "yellow", 20, 7).move(x, 0.86, D / 2 + 0.7))
		for s in (-1, 1):
			p.append(panel(0.20, 0.30, 0.95, "yellow", 0.03, at=(x + 0.80 * s, 0.86, D / 2 + 0.25)))
	# shelter: a gull-wing roof on raking steel columns, a grey fascia round its edge
	zf, zb = -3.0, 3.8
	prof = [(-4.4, 4.36), (-2.6, 4.20), (0.4, 4.02), (2.6, 4.32), (4.6, 4.66)]
	p.append(skin(lambda u, v: (-12.5 + 25.0 * u, prof[round(v * 4)][1], prof[round(v * 4)][0]), 10, 4, 0.12, "white"))
	for z, y in (prof[0], prof[-1]):
		p.append(panel(25.1, 0.24, 0.07, "fascia", 0.015, at=(0, y, z)))
	for s in (-1, 1):
		p.append(tube([(12.53 * s, y, z) for z, y in prof], 0.10, "fascia", 6))
	for k in range(13):      # (standing seams)
		x = -11.4 + 1.9 * k
		p.append(tube([(x, y + 0.075, z) for z, y in prof], 0.022, "white", 3))
	for x in (-10.5, -3.5, 3.5, 10.5):
		p.append(tube([(x, y - 0.14, z) for z, y in prof], 0.09, "white", 6))
		p.append(tube([(x, 0.82, zf + 0.45), (x, 4.12, zf + 0.10)], lambda u: 0.13 - 0.03 * u, "white", 10))
		p.append(tube([(x, 0.82, zb), (x, 4.42, zb)], lambda u: 0.12 - 0.02 * u, "white", 10))
		for z in (zf + 0.45, zb):
			p.append(cylinder(0.24, 0.03, "fascia", 12, at=(x, 0.84, z)))
		p.append(panel(1.4, 0.06, 0.16, "fascia", 0.01, at=(x, 3.86, 0.4)))
	# glass windbreak with benches along it, the river side open, and a gap
	# in the middle where the gangway comes in off the bank
	for x0, x1 in ((-10.0, -1.6), (1.6, 10.0)):
		p.append(box(x1 - x0, 2.0, 0.05, "screen", at=((x0 + x1) / 2, 1.9, zb + 0.15)))
		p.append(box(x1 - x0 + 0.2, 0.08, 0.1, "white", at=((x0 + x1) / 2, 2.92, zb + 0.15)))
		for k in range(6):      # (its posts, clamped to the glass)
			x = x0 + (x1 - x0) * k / 5
			p.append(tube([(x, 0.82, zb + 0.20), (x, 2.92, zb + 0.20)], 0.035, "rail", 6))
	for x in (-6.0, 6.0):
		for k in range(7):
			sx = x - 1.56 + 0.52 * k
			p.append(panel(0.47, 0.045, 0.42, "seat", 0.018, at=(sx, 1.26, zb - 0.38)))
			p.append(panel(0.47, 0.42, 0.045, "seat", 0.018).rot("x", 0.16).move(sx, 1.52, zb - 0.13))
		p.append(tube([(x - 1.8, 1.20, zb - 0.32), (x + 1.8, 1.20, zb - 0.32)], 0.030, "rail", 6))
		for dx in (-1.5, 0.0, 1.5):
			p.append(tube([(x + dx, 0.82, zb - 0.32), (x + dx, 1.20, zb - 0.32)], 0.035, "rail", 6))
	# boarding rail along the river edge, a gap in the middle for the boat
	for x0, x1 in ((-14.6, -2.5), (2.5, 14.6)):
		p.append(rail([(x0, 1.85, -D / 2 + 0.3), (x1, 1.85, -D / 2 + 0.3)], r=0.035))
		for y in (1.10, 1.35, 1.60):
			p.append(rail([(x0, y, -D / 2 + 0.3), (x1, y, -D / 2 + 0.3)], r=0.014))
		x = x0
		while x <= x1 + 0.01:
			p.append(cylinder(0.035, 1.05, "rail", 6, at=(x, 0.82, -D / 2 + 0.3)))
			x += 2.0
	for x in (-2.5, 2.5):
		p.append(cylinder(0.08, 1.2, "yellow", 8, at=(x, 0.82, -D / 2 + 0.3)))
	# the stop sign, a timetable board, bins, a life ring box
	p.append(cylinder(0.07, 3.8, "fascia", 8, at=(-13.5, 0.82, 2.5)))
	p.append(panel(0.08, 1.2, 0.9, "sign_blue", 0.015, at=(-13.5, 4.0, 2.5)))
	p.append(box(0.09, 0.5, 0.6, "white", at=(-13.5, 4.1, 2.5)))
	p.append(panel(1.2, 1.6, 0.1, "fascia", 0.02, at=(9.0, 1.9, zb - 0.05)))
	p.append(box(1.0, 1.3, 0.11, "white", at=(9.0, 1.95, zb - 0.06)))
	for x in (-9.0, 12.5):
		p.append(lathe([(0.27, 0.82), (0.29, 1.60), (0.31, 1.62), (0.31, 1.72), (0.20, 1.86), (0.0, 1.89)], 16, "bin", cap_bottom=False).move(x, 0, zb - 0.3))
		p.append(cylinder(0.12, 0.02, "rubber", 12).rot("x", -1.0).move(x, 1.80, zb - 0.53))
	p.append(box(0.8, 0.9, 0.3, "ring", 0.05, at=(13.5, 1.6, zb - 0.2)))
	p.append(life_ring((13.5, 1.6, zb - 0.36), -1))
	put("Terminal", p)


def gangway():
	p = []
	Lg, w = 6.0, 2.4
	p.append(box(w, 0.06, Lg, "deck", at=(0, 0.03, Lg / 2)))
	for k in range(7):
		p.append(box(w, 0.09, 0.07, "rail", at=(0, -0.045, 0.05 + (Lg - 0.1) * k / 6)))
	for k in range(12):      # (grip strips across it)
		p.append(box(w - 0.3, 0.012, 0.05, "fascia", at=(0, 0.064, 0.25 + 0.5 * k)))
	for s in (-1, 1):
		x = s * w / 2
		# a Warren truss each side, a mesh of rails inside it
		for y in (-0.05, 1.12):
			p.append(panel(0.10, 0.10, Lg, "white", 0.012, at=(x, y, Lg / 2)))
		for i in range(6):
			za, zb = Lg * i / 6, Lg * (i + 1) / 6
			ya, yb = (0.0, 1.08) if i % 2 == 0 else (1.08, 0.0)
			p.append(tube([(x, ya, za), (x, yb, zb)], 0.032, "white", 6))
			p.append(tube([(x, 0.0, zb - 0.02), (x, 1.08, zb - 0.02)], 0.022, "white", 5))
		for y, r in ((0.95, 0.024), (0.70, 0.010), (0.45, 0.010), (0.22, 0.010)):
			p.append(rail([(x - s * 0.09, y, 0), (x - s * 0.09, y, Lg)], r=r))
	put("GangwaySpan", p)
	put("GangwayLanding", [panel(4.0, 1.4, 3.0, "concrete", 0.04, at=(0, -0.65, 0)), box(3.0, 0.05, 2.6, "deck", at=(0, 0.06, 0)), box(2.4, 0.012, 0.3, "yellow", at=(0, 0.09, -1.1))]
		+ [lathe([(0.07, 0.05), (0.065, 1.0), (0.0, 1.06)], 10, "yellow", cap_bottom=False).move(s * 1.8, 0, -1.3) for s in (-1, 1)])


def main():
	reset()
	citycat()
	terminal()
	gangway()
	tot = 0
	for o in bpy.context.scene.objects:
		if o.type == "MESH":
			t = tri_count([o])
			tot += t
			print("  %-15s %5d triangles" % (o.name, t))
	print("  total %d" % tot)
	if "--shape" not in sys.argv:     # (--shape: a quick look without the paint bake)
		paint.bake(OUT.replace(".glb", "_paint.webp"), mud=0.3, scale=0.5)
	export_glb(OUT, ao=True, uv=True)
	print("wrote", OUT)


if __name__ == "__main__":
	main()
