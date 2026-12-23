"""Fences and gates round Riverlight (assets/fences/fences.glb): what the
estate's houses and blocks, the car yards, the sheds, the golf course and the
park are fenced with.

Run:  python tools/blender/fences.py

Each fence is one 3 m bay along x, centred on its origin, standing on the
ground; the game stretches a bay a little to fit a run and puts a post at
each end of the run (FencePost, FenceTimberPost). Parts named "paint" take
the colour the game gives each run (Colorbond colours, render, slats).

  ChainLink        2.1 m galvanised posts and rails, the wire ("wire") a
                   shader in the game
  Palisade         2.1 m steel pales with split tops, for the sheds
  Colorbond        1.8 m ribbed steel sheet between posts ("paint")
  Paling           1.8 m timber palings, rails on the back
  SlatFence        a rendered plinth and horizontal slats ("paint"): the
                   2017 estate's front fences
  PoolGlass        frameless glass on spigots
  LowWall          a 0.9 m rendered wall with a capping ("paint")
  Bollards         two timber bollards, the park's edge to the road
  SlidingGate      a 6 m chain-link gate on wheels and its track
  DrivewayGate     a 4 m pair of slatted swing gates between piers
  PedGate          a 1 m slatted gate between piers, a letterbox on one
  BoomGate         a car park boom: the housing and a 5 m striped arm
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402  (before bmesh, which it provides)
import paint  # noqa: E402
from kit import Piece, box, build, cylinder, export_glb, lathe, panel, reset, tri_count, tube  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "fences", "fences.glb")
BAY = 3.0

PALETTE = {
	"galv": "a9b0b5", "wire": "b9c2ca", "paint": "ffffff", "timber": "b98a55", "timber_dark": "8e6a44",
	"render": "e8e2d6", "glass": "9cc3d6", "steel_black": "2e3236", "boom_red": "d9302c", "boom_white": "f4f7fa",
	"concrete": "c4c2bb", "letterbox": "3a3f44", "rubber": "222222", "yellow": "ffc72c",
}


def put(name, pieces):
	o = build(name, pieces, PALETTE, None, crease=35)
	o["ao_floor"] = 0.55       # (long rails between few corners: full shading would smear)
	return o


def post(h, r=0.03, mat="galv"):
	return lathe([(r, 0.0), (r, h - 0.012), (r * 1.18, h - 0.012), (r * 1.18, h + 0.004), (0.0, h + 0.022)], 8, mat, cap_bottom=False)


def lean(k, amount):
	"""A steady little unevenness, the same every build."""
	return amount * math.sin(k * 12.9898 + 4.1)


def chain_link():
	"""A bay of 2.1 m chain wire: the corner of a post, top and bottom rails, the tension wire and its ties."""
	p = [post(2.1, 0.03).move(-BAY / 2, 0, 0)]
	p.append(cylinder(0.021, BAY, "galv", 6).rot("z", math.pi / 2).move(BAY / 2, 2.07, 0))
	p.append(cylinder(0.006, BAY, "galv", 4).rot("z", math.pi / 2).move(BAY / 2, 0.08, 0))
	p.append(cylinder(0.005, BAY, "galv", 4).rot("z", math.pi / 2).move(BAY / 2, 1.05, 0.006))
	p.append(box(BAY, 2.0, 0.01, "wire", at=(0, 1.07, 0)))
	for y in (0.25, 0.85, 1.45, 1.98):
		p.append(cylinder(0.036, 0.022, "galv", 8, at=(-BAY / 2, y, 0)))
	put("ChainLink", p)


def palisade():
	"""Palisade security fence: W-section pales with split pointed tops, bolted to two angle rails."""
	p = [panel(0.08, 2.15, 0.06, "galv", 0.006, at=(-BAY / 2, 1.07, 0))]
	for y in (0.35, 1.75):
		p.append(box(BAY, 0.05, 0.008, "galv", at=(0, y, 0.071)))
		p.append(box(BAY, 0.008, 0.05, "galv", at=(0, y - 0.021, 0.046)))
	n = 14
	for i in range(n):
		x = -BAY / 2 + (i + 0.5) * BAY / n
		pale = Piece("galv")
		bm = pale.bm
		sec = [(-0.034, 0.080, 2.10), (-0.012, 0.098, 2.02), (0.0, 0.084, 2.06), (0.012, 0.098, 2.02), (0.034, 0.080, 2.10)]
		rows = [[bm.verts.new((x + u, y if y is not None else top, z + dz)) for u, z, top in sec] for y, dz in ((0.05, 0.0), (None, 0.0))]
		back = [[bm.verts.new((x + u, y if y is not None else top, z - 0.004)) for u, z, top in sec] for y in (0.05, None)]
		for k in range(4):
			bm.faces.new((rows[0][k], rows[0][k + 1], rows[1][k + 1], rows[1][k]))
			bm.faces.new((back[0][k + 1], back[0][k], back[1][k], back[1][k + 1]))
			bm.faces.new((rows[1][k], rows[1][k + 1], back[1][k + 1], back[1][k]))
		pale.wound = True
		p.append(pale)
	put("Palisade", p)


def colorbond():
	"""A bay of Colorbond: channel posts and rails, the sheet's square ribs."""
	p = [panel(0.055, 1.86, 0.05, "paint", 0.006, at=(-BAY / 2, 0.93, 0)), panel(0.065, 0.018, 0.06, "paint", 0.004, at=(-BAY / 2, 1.865, 0))]
	for y in (1.80, 0.05):
		p.append(panel(BAY, 0.055, 0.046, "paint", 0.006, at=(0, y, 0)))
	sheet = Piece("paint")
	sheet.wound = True
	bm = sheet.bm
	pts, x, n = [], -BAY / 2, 15
	w = BAY / n
	for k in range(n):
		z = 0.014 if k % 2 else -0.014
		pts += [(x + 0.012, z), (x + w - 0.012, z)]
		x += w
	# (one sheet: the game draws both its faces.)
	for off, flip in ((0.0, False),):
		lo = [bm.verts.new((x, 0.06, z + off)) for x, z in pts]
		hi = [bm.verts.new((x, 1.79, z + off)) for x, z in pts]
		for k in range(len(pts) - 1):
			q = (lo[k], lo[k + 1], hi[k + 1], hi[k])
			bm.faces.new(q[::-1] if flip else q)
	p.append(sheet)
	# (the sheet's only corners are inside the rails, so the shading bake sees it all as buried)
	put("Colorbond", p)["ao_floor"] = 0.92


def paling():
	"""Rough-sawn palings, none quite level, on two rails and a hardwood post; a capping board along the top."""
	p = [panel(0.1, 1.80, 0.075, "timber_dark", 0.008, at=(-BAY / 2, 0.90, 0.085))]
	for y in (0.35, 1.5):
		p.append(box(BAY, 0.075, 0.038, "timber_dark", at=(0, y, 0.029)))
	n = 20
	for i in range(n):
		x = -BAY / 2 + (i + 0.5) * BAY / n
		top = 1.79 + lean(i, 0.012)
		p.append(box(BAY / n - 0.006 - abs(lean(i + 7, 0.004)), top - 0.03, 0.014, "paint").rot("z", lean(i + 3, 0.004)).move(x, 0.03 + (top - 0.03) / 2, lean(i, 0.003)))
	put("Paling", p)


def pier(x=0.0):
	return [panel(0.35, 1.6, 0.35, "render", 0.012, at=(x, 0.8, 0)), panel(0.41, 0.045, 0.41, "concrete", 0.012, at=(x, 1.622, 0)), panel(0.37, 0.10, 0.37, "render", 0.008, at=(x, 0.05, 0))]


def slat_fence():
	p = [box(BAY, 0.45, 0.20, "render", at=(0, 0.225, 0)), panel(BAY, 0.045, 0.26, "concrete", 0.012, at=(0, 0.472, 0))] + pier(-BAY / 2)
	for k in range(12):
		p.append(box(BAY - 0.35, 0.065, 0.018, "paint", at=(0, 0.565 + k * 0.083, 0)))
	for x in (-1.30, 0.0, 1.30):
		p.append(box(0.045, 1.02, 0.03, "steel_black", at=(x, 1.02, -0.026)))
	put("SlatFence", p)


def pool_glass():
	"""Frameless pool glass on stainless spigots."""
	p = []
	for x in (-BAY / 2 + 0.75, BAY / 2 - 0.75):
		p.append(box(1.44, 1.2, 0.012, "glass", at=(x, 0.7, 0)))
		for dx in (-0.45, 0.45):
			p.append(lathe([(0.05, 0.0), (0.05, 0.010), (0.024, 0.016), (0.024, 0.05)], 10, "galv", cap_bottom=False).move(x + dx, 0, 0))
			for s in (-1, 1):
				p.append(panel(0.046, 0.14, 0.014, "galv", 0.004, at=(x + dx, 0.115, 0.014 * s)))
				p.append(cylinder(0.008, 0.006, "steel_black", 6).rot("x", s * math.pi / 2).move(x + dx, 0.13, 0.021 * s))
	put("PoolGlass", p)


def low_wall():
	p = [box(BAY, 0.85, 0.20, "paint", at=(0, 0.425, 0)), panel(BAY, 0.05, 0.27, "concrete", 0.014, at=(0, 0.875, 0)), box(BAY, 0.09, 0.225, "paint", at=(0, 0.045, 0))]
	put("LowWall", p)


def bollards():
	p = []
	for x in (-BAY / 4, BAY / 4):
		b = lathe([(0.092, 0.0), (0.090, 0.70), (0.083, 0.71), (0.083, 0.775), (0.090, 0.785), (0.088, 0.865), (0.062, 0.895), (0.0, 0.900)], 12, "timber", cap_bottom=False)
		b.paint("boom_white", lambda c: 0.705 < c.y < 0.78)
		p.append(b.move(x, 0, 0))
	put("Bollards", p)


def posts():
	put("FencePost", [post(2.15, 0.035)])
	put("FenceTimberPost", [panel(0.1, 1.80, 0.075, "timber_dark", 0.008, at=(0, 0.90, 0))])
	put("FencePier", pier())


def sliding_gate():
	L = 6.0
	p = []
	for x in (-L / 2, 0.0, L / 2):
		p.append(panel(0.05, 2.0, 0.05, "galv", 0.005, at=(x, 1.1, 0)))
	for y, h in ((2.08, 0.05), (1.1, 0.04), (0.14, 0.08)):
		p.append(panel(L, h, 0.05, "galv", 0.005, at=(0, y, 0)))
	p.append(box(L, 1.94, 0.01, "wire", at=(0, 1.1, 0)))
	for s in (-1, 1):
		p.append(tube([(s * 0.03, 2.05, 0), (s * (L / 2 - 0.03), 0.17, 0)], 0.017, "galv", 5))
	for x in (-L / 2 + 0.5, L / 2 - 0.5):
		p.append(cylinder(0.075, 0.03, "rubber", 12).rot("x", math.pi / 2).move(x, 0.105, 0.045))
		p.append(cylinder(0.022, 0.04, "galv", 8).rot("x", math.pi / 2).move(x, 0.105, 0.05))
		p.append(box(0.07, 0.10, 0.02, "galv", at=(x, 0.15, 0.062)))
	p.append(box(L * 2, 0.02, 0.08, "galv", at=(-L / 2, 0.010, 0.045)))
	p.append(tube([(-L, 0.026, 0.045), (L, 0.026, 0.045)], 0.012, "galv", 5).move(-L / 2, 0, 0))
	p.append(tube([(L / 2 - 0.10, 0.95, 0.03), (L / 2 - 0.10, 0.97, 0.08), (L / 2 - 0.10, 1.23, 0.08), (L / 2 - 0.10, 1.25, 0.03)], 0.010, "steel_black", 5))
	put("SlidingGate", p)


def driveway_gate():
	p = pier(-2.15) + pier(2.15)
	for s in (-1, 1):
		cx = s * 0.99
		for y in (1.50, 0.12):
			p.append(box(1.93, 0.05, 0.04, "steel_black", at=(cx, y, 0)))
		for x in (cx - 0.945, cx + 0.945):
			p.append(box(0.05, 1.43, 0.04, "steel_black", at=(x, 0.81, 0)))
		for k in range(16):
			p.append(box(1.80, 0.065, 0.018, "paint", at=(cx, 0.19 + k * 0.083, 0)))
		for y in (0.35, 1.27):
			p.append(cylinder(0.018, 0.12, "steel_black", 8, at=(s * 1.965, y - 0.06, 0)))
		# (the swing arm motor behind each leaf)
		p.append(tube([(s * 1.95, 0.55, -0.12), (s * 1.10, 0.55, -0.05)], 0.032, "galv", 7))
	put("DrivewayGate", p)


def ped_gate():
	p = pier(-0.68) + pier(0.68)
	for x in (-0.47, 0.47):
		p.append(box(0.04, 1.36, 0.035, "steel_black", at=(x, 0.84, 0)))
	for k in range(15):
		p.append(box(0.88, 0.065, 0.018, "paint", at=(0, 0.21 + k * 0.086, 0)))
	p.append(panel(0.05, 0.16, 0.012, "galv", 0.004, at=(0.42, 1.0, 0.022)))
	p.append(tube([(0.42, 1.03, 0.025), (0.42, 1.03, 0.065), (0.32, 1.03, 0.065)], 0.009, "galv", 6))
	p.append(panel(0.30, 0.22, 0.10, "letterbox", 0.012, at=(0.68, 1.2, 0.20)))
	p.append(box(0.24, 0.035, 0.012, "steel_black", at=(0.68, 1.26, 0.252)))
	p.append(panel(0.10, 0.14, 0.02, "steel_black", 0.004, at=(-0.68, 1.25, 0.182)))       # (the intercom)
	p.append(cylinder(0.014, 0.008, "galv", 8).rot("x", math.pi / 2).move(-0.68, 1.21, 0.192))
	put("PedGate", p)


def boom_gate():
	"""A car park boom: the cabinet, the counterweighted hub and a round-edged striped arm over to its rest."""
	p = [panel(0.52, 0.10, 0.50, "concrete", 0.015, at=(0, 0.05, 0)), panel(0.36, 0.90, 0.32, "boom_white", 0.030, at=(0, 0.55, 0)), panel(0.39, 0.07, 0.35, "boom_red", 0.025, at=(0, 1.02, 0))]
	p.append(panel(0.24, 0.40, 0.008, "steel_black", 0.002, at=(0, 0.45, -0.162)))
	p.append(cylinder(0.085, 0.07, "steel_black", 14).rot("x", math.pi / 2).move(0, 0.88, 0.16))
	p.append(panel(0.36, 0.13, 0.03, "steel_black", 0.012, at=(-0.10, 0.88, 0.235)))
	n = 10
	for k in range(n):
		p.append(tube([(0.06 + k * 0.52, 0.88, 0.235), (0.06 + (k + 1) * 0.52, 0.88, 0.235)], 0.045, "boom_red" if k % 2 == 0 else "boom_white", 8, cap=k in (0, n - 1)))
	p.append(panel(5.15, 0.022, 0.06, "rubber", 0.006, at=(2.68, 0.828, 0.235)))
	p.append(post(0.80, 0.04, "yellow").move(5.1, 0, 0.235))
	p.append(tube([(5.1, 0.80, 0.235), (5.1, 0.86, 0.17), (5.1, 0.93, 0.17)], 0.012, "steel_black", 5))
	p.append(tube([(5.1, 0.80, 0.235), (5.1, 0.86, 0.30), (5.1, 0.93, 0.30)], 0.012, "steel_black", 5))
	put("BoomGate", p)


def main():
	reset()
	chain_link()
	palisade()
	colorbond()
	paling()
	slat_fence()
	pool_glass()
	low_wall()
	bollards()
	posts()
	sliding_gate()
	driveway_gate()
	ped_gate()
	boom_gate()
	tot = 0
	for o in bpy.context.scene.objects:
		if o.type == "MESH":
			t = tri_count([o])
			tot += t
			print("  %-16s %5d triangles" % (o.name, t))
	print("  total %d" % tot)
	if "--shape" not in sys.argv:     # (--shape: a quick look without the paint bake)
		paint.bake(OUT.replace(".glb", "_paint.webp"), mud=0.2, scale=1.0)
	export_glb(OUT, ao=True, uv=True)
	print("wrote", OUT)


if __name__ == "__main__":
	main()
