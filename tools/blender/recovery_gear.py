"""4x4 self recovery gear (assets/cars/recovery_gear.glb): what people carry to
get their own ute unstuck, bought from the shop in the phone wallet.

Run:  python tools/blender/recovery_gear.py [--shape]

Built off product photos (Kings recovery tracks, the Hercules 11 piece kit, the
Thumper Max compressor, the Kwiky deflator). Real sizes: boards 1.10 x 0.31 m,
snatch strap 9 m x 60 mm, tree trunk protector 3 m x 75 mm, 4.7 t shackles.

Stowed on a ute: one model of each (stow_<item>, or KitBag for the bag), and an empty
per ute that says where it goes, in the ute's own space (scripts/ute_kit.gd fits them):

  kit_boards_<ute>       two boards and the shovel, on edge down the tub's side
  kit_boardsrack_<ute>   the same, hung on the roof rack's right side
  kit_compressor_<ute>   the twin air compressor on the tub floor
  kit_recoverykit_<ute>  the canvas kit bag, strap roll and shackles on top

Loose, for when they're in use (scripts/self_recovery.gd), origins as noted:

  Board       flat on the ground, middle of its underside; the ramp end that goes
              under the tyre towards -z, the shovel end towards +z
  Shovel      the folding shovel, open: origin at the grip, blade down -y
  Compressor  on the ground, its front towards +z
  Deflator    the gauge, its hose and brass chuck, lying down
  SnatchStrap a strap rolled up
  KitBag      the bag
  TreeStrap   the tree trunk protector round a 1 m trunk (scale x and z to fit),
              its two eyes meeting at +z
  Shackle     a bow shackle, pin along x, the bow towards +y, origin at the pin
  SnatchBlock the pulley block, rope in the yz plane, eye towards +z
  Dampener    hung over a rope along z, origin on the rope
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import paint  # noqa: E402
import ute_kit  # noqa: E402
from kit import Piece, build, empty, export_glb, lathe, panel, plate, reset, rounded_rect, tri_count, tube  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "cars", "recovery_gear.glb")

PALETTE = {
	"board": "f0701c", "board_d": "b94e10", "stud": "b9bfc4", "leash": "ffd23f", "shovel": "26282b", "steel": "9aa0a6",
	"comp_blue": "2459b8", "comp_black": "1d1f22", "rubber": "17181a", "gauge": "f1f0ea", "brass": "c9a24a", "needle": "d9302c",
	"webbing": "ebe6d6", "sleeve": "1d1b1c", "purple": "6a3aa0", "bag": "26365a", "strap": "17181a", "shackle": "1b1c1f",
	"pin": "2459b8", "block": "d2343a", "damp": "ff6a1a", "reflect": "c9ced2", "label": "f4f4f0",
}

LB, WB, HB = 1.10, 0.31, 0.062       # a recovery board


def box(sx, sy, sz, mat, bevel=0.0, at=(0, 0, 0)):
	return panel(sx, sy, sz, mat, bevel, at)


def ring(r, t, mat, segs=14, rsegs=6):
	"""A round eye in the xy plane."""
	return tube([(math.cos(2 * math.pi * k / segs) * r, math.sin(2 * math.pi * k / segs) * r, 0) for k in range(segs)], t, mat, rsegs, closed=True)


def ribbon(pts, w, t, mat, axis=(1, 0, 0)):
	"""Flat webbing `w` wide along `axis`, following `pts`."""
	p = Piece(mat)
	n = len(pts)
	rows = []
	for i in range(n):
		a, b = pts[max(0, i - 1)], pts[min(n - 1, i + 1)]
		d = [b[k] - a[k] for k in range(3)]
		nx = (d[1] * axis[2] - d[2] * axis[1], d[2] * axis[0] - d[0] * axis[2], d[0] * axis[1] - d[1] * axis[0])
		ln = math.sqrt(sum(q * q for q in nx)) or 1.0
		nx = [q / ln * t / 2 for q in nx]
		row = []
		for s, u in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
			row.append(p.bm.verts.new([pts[i][k] + axis[k] * w / 2 * s + nx[k] * u for k in range(3)]))
		rows.append(row)
	for a, b in zip(rows, rows[1:]):
		for i in range(4):
			j = (i + 1) % 4
			p.bm.faces.new((a[i], a[j], b[j], b[i]))
	p.bm.faces.new(list(reversed(rows[0])))
	p.bm.faces.new(rows[-1])
	return p


def smooth(pts, n=4):
	"""A rounder line through the same points (Catmull-Rom)."""
	out = []
	for i in range(len(pts) - 1):
		a, b, c, d = pts[max(0, i - 1)], pts[i], pts[i + 1], pts[min(len(pts) - 1, i + 2)]
		for k in range(n):
			t = k / n
			out.append(tuple(0.5 * (2 * q1 + (q2 - q0) * t + (2 * q0 - 5 * q1 + 4 * q2 - q3) * t * t + (3 * q1 - q0 - 3 * q2 + q3) * t ** 3)
				for q0, q1, q2, q3 in zip(a, b, c, d)))
	return out + [tuple(pts[-1])]


# ------------------------------------------------------------------ the boards

def _half(z):
	"""Half width along the board: waisted grips a quarter in from each end, a rounded shovel end."""
	k = WB / 2
	for g in (-0.27, 0.27):
		k -= 0.010 * math.exp(-((z - g) / 0.035) ** 2)
	e = LB / 2 - abs(z)
	if e < 0.05:
		k -= 0.030 * (1 - e / 0.05) ** 2
	return k


def _rise(z):
	"""The ends kick up a little, as the real ones do."""
	return 0.030 * max(0.0, (abs(z) - 0.34) / 0.21) ** 2


def board(under=False):
	"""One board (`under`: the bottom one of a stack, with none of what the top one hides): a tray with deep side walls, a zigzag of raised bars down the middle with the holes
	between them, studs along the bars, three long ramps at each end, rope holes and the leash."""
	p = []
	n = 26
	zs = [-LB / 2 + LB * i / n for i in range(n + 1)]
	# the tray's floor and its side rails, as one skin
	sk = Piece("board")
	rows = []
	for z in zs:
		h, y = _half(z), _rise(z)
		sec = [(-h, 0.004), (-h + 0.006, HB - 0.006), (-h + 0.016, HB), (-h + 0.038, HB), (-h + 0.050, 0.016),
			(h - 0.050, 0.016), (h - 0.038, HB), (h - 0.016, HB), (h - 0.006, HB - 0.006), (h, 0.004), (h - 0.03, 0.0), (-h + 0.03, 0.0)]
		rows.append([sk.bm.verts.new((x, y + yy, z)) for x, yy in sec])
	for a, b in zip(rows, rows[1:]):
		for i in range(12):
			j = (i + 1) % 12
			sk.bm.faces.new((a[i], b[i], b[j], a[j]))
	sk.bm.faces.new(rows[0])
	sk.bm.faces.new(list(reversed(rows[-1])))
	sk.paint("board_d", lambda c: abs(c.x) < WB / 2 - 0.052 and c.y < 0.05 and abs(c.z) < 0.50)
	p.append(sk)
	# the ribs down the outside of the rails
	for side in (1, -1):
		for z in (-0.44, -0.40, -0.16, -0.12, -0.08, 0.08, 0.12, 0.16, 0.40, 0.44):
			p.append(box(0.010, 0.040, 0.018, "board", 0.003, (side * (_half(z) + 0.001), 0.032 + _rise(z), z)))
	if under:
		return p
	# the zigzag: two wavy bars and the bridges between them
	wave = [(-0.30 + 0.60 * i / 24) for i in range(25)]
	studs = []
	for side in (1, -1):
		bar = Piece("board")
		rs = []
		for z in wave:
			x = side * (0.053 + 0.022 * max(-1.0, min(1.0, 1.7 * math.sin(z / 0.60 * 2 * math.pi * 4))))
			rs.append([bar.bm.verts.new((x + dx, yy, z)) for dx, yy in ((-0.021, 0.014), (-0.016, HB + 0.004), (0.016, HB + 0.004), (0.021, 0.014))])
		for a, b in zip(rs, rs[1:]):
			for i in range(3):
				bar.bm.faces.new((a[i], b[i], b[i + 1], a[i + 1]))
		bar.bm.faces.new(rs[0])
		bar.bm.faces.new(list(reversed(rs[-1])))
		p.append(bar)
		for i in range(1, 24, 2):
			z = wave[i]
			studs.append((side * (0.053 + 0.022 * max(-1.0, min(1.0, 1.7 * math.sin(z / 0.60 * 2 * math.pi * 4)))), HB + 0.003, z))
	for i in range(5):
		z = -0.2625 + 0.13125 * i
		p.append(box(0.075, 0.034, 0.030, "board", 0.004, (0, 0.034, z)))
	# the three ramps at each end, studded
	for e in (1, -1):
		for x in (-0.068, 0.0, 0.068):
			r = Piece("board")
			rs = []
			for z, h in ((0.315, HB + 0.004), (0.40, HB - 0.004), (0.48, 0.040), (0.535, 0.020)):
				y = _rise(z)
				rs.append([r.bm.verts.new((x + dx, y + yy, e * z)) for dx, yy in ((-0.024, 0.010), (-0.018, h), (0.018, h), (0.024, 0.010))])
			for a, b in zip(rs, rs[1:]):
				for i in range(3):
					r.bm.faces.new((a[i], b[i], b[i + 1], a[i + 1]))
			r.bm.faces.new(rs[0])
			r.bm.faces.new(list(reversed(rs[-1])))
			p.append(r)
			for z, h in ((0.345, HB + 0.001), (0.395, HB - 0.005), (0.445, 0.049)):
				studs.append((x, _rise(z) + h, e * z))
	for x, y, z in studs:
		p.append(lathe([(0.0095, -0.004), (0.0085, 0.003), (0.0045, 0.004), (0.0035, 0.011), (0.0, 0.011)], 6, "stud", cap_bottom=False).move(x, y, z))
	# the leash through the end hole, so it's found again when it's buried
	y = _rise(0.53) + 0.03
	p.append(tube(smooth([(-0.05, y, 0.515), (-0.055, y + 0.02, 0.55), (-0.03, y - 0.01, 0.62), (0.03, y - 0.015, 0.66), (0.06, y - 0.01, 0.62), (0.055, y + 0.015, 0.555), (0.05, y, 0.515)], 3), 0.007, "leash", 6))
	return p


def shovel():
	"""The folding shovel, open, about 0.60 m: grip at the origin, blade down."""
	p = []
	# the D handle, the shaft, the locking collar
	p.append(tube([(-0.048, 0.012, 0), (0.048, 0.012, 0), (0.050, -0.012, 0), (0.022, -0.115, 0), (0.014, -0.135, 0), (-0.014, -0.135, 0), (-0.022, -0.115, 0), (-0.050, -0.012, 0)], 0.0105, "shovel", 7, closed=True))
	p.append(lathe([(0.0, -0.36), (0.017, -0.36), (0.019, -0.345), (0.019, -0.30), (0.0145, -0.29), (0.0145, -0.13), (0.0, -0.13)], 10, "shovel"))
	for k in range(4):
		p.append(lathe([(0.0195, -0.353 + k * 0.013), (0.0215, -0.349 + k * 0.013), (0.0195, -0.345 + k * 0.013)], 10, "rubber", cap_top=False, cap_bottom=False))
	p.append(box(0.050, 0.030, 0.026, "shovel", 0.004, (0, -0.372, 0)))
	for x in (-0.026, 0.026):
		p.append(lathe([(0.0, -0.004), (0.008, -0.004), (0.008, 0.004), (0.0, 0.004)], 6, "steel").rot("z", math.pi / 2).move(x, -0.372, 0))
	# the blade: dished, square shoulders, a pointed end
	b = Piece("shovel")
	top, bot = [], []
	rows = [(-0.385, 0.066), (-0.40, 0.076), (-0.46, 0.079), (-0.52, 0.076), (-0.565, 0.058), (-0.592, 0.030), (-0.603, 0.004)]
	m = 6
	for y, w in rows:
		a, c = [], []
		for j in range(m + 1):
			q = -1 + 2 * j / m
			z = 0.020 * q * q - 0.012 + 0.010 * ((-y - 0.385) / 0.22) ** 2
			a.append(b.bm.verts.new((q * w, y, z + 0.0018)))
			c.append(b.bm.verts.new((q * w, y, z - 0.0018)))
		top.append(a)
		bot.append(c)
	for i in range(len(rows) - 1):
		for j in range(m):
			b.bm.faces.new((top[i][j], top[i + 1][j], top[i + 1][j + 1], top[i][j + 1]))
			b.bm.faces.new((bot[i][j], bot[i][j + 1], bot[i + 1][j + 1], bot[i + 1][j]))
		b.bm.faces.new((top[i][0], bot[i][0], bot[i + 1][0], top[i + 1][0]))
		b.bm.faces.new((top[i][m], top[i + 1][m], bot[i + 1][m], bot[i][m]))
	for r, s in ((0, 1), (-1, -1)):
		for j in range(m):
			f = (top[r][j], top[r][j + 1], bot[r][j + 1], bot[r][j])
			b.bm.faces.new(f if s > 0 else tuple(reversed(f)))
	b.paint("steel", lambda c: c.y < -0.575)
	p.append(b)
	return p


# ------------------------------------------------------------------ air

def compressor(hose=True):
	"""The twin 12 V compressor, 0.34 m across: a motor lying each way out of a black middle, a finned blue
	cylinder up each side, a blue louvred cover, a carry handle, a skid plate on rubber feet."""
	p = []
	p.append(box(0.340, 0.008, 0.150, "comp_black", 0.003, (0, 0.022, 0)))
	for x in (-0.15, 0.15):
		for z in (-0.058, 0.058):
			p.append(lathe([(0.0, 0.0), (0.015, 0.0), (0.012, 0.018), (0.0, 0.018)], 8, "rubber").move(x, 0, z))
	# the motor's barrel, its end bells
	prof = [(0.0, -0.165), (0.044, -0.165), (0.050, -0.158), (0.050, -0.128), (0.056, -0.122), (0.056, 0.122), (0.050, 0.128), (0.050, 0.158), (0.044, 0.165), (0.0, 0.165)]
	p.append(lathe(prof, 18, "comp_black").rot("z", math.pi / 2).move(0, 0.086, 0))
	for x in (-0.09, 0.09):
		p.append(box(0.020, 0.030, 0.090, "steel", 0.003, (x, 0.034, 0)))
	# the cover over the middle
	p.append(box(0.176, 0.090, 0.012, "comp_blue", 0.004, (0, 0.082, 0.057)))
	for i in range(3):
		for x in (-0.055, 0.055):
			p.append(box(0.036, 0.0055, 0.004, "rubber", 0.0, (x, 0.056 + (i if i == 0 else i + 1.2) * 0.0165, 0.0635)))
	p.append(box(0.110, 0.015, 0.002, "label", 0.0, (0, 0.0835, 0.0635)))
	p.append(box(0.176, 0.050, 0.094, "comp_black", 0.010, (0, 0.152, 0)))
	p.append(box(0.062, 0.014, 0.002, "label", 0.0, (0, 0.155, 0.048)))
	for side in (1, -1):
		x = side * 0.122
		p.append(box(0.070, 0.020, 0.080, "comp_black", 0.004, (x, 0.132, 0)))
		for k in range(5):
			p.append(box(0.078, 0.0065, 0.088, "comp_blue", 0.0015, (x, 0.146 + k * 0.0125, 0)))
		p.append(box(0.064, 0.060, 0.074, "comp_blue", 0.003, (x, 0.170, 0)))
		p.append(lathe([(0.0, 0.0), (0.034, 0.0), (0.034, 0.010), (0.028, 0.017), (0.0, 0.017)], 14, "comp_black").move(x, 0.202, 0))
		# the handle's legs
		p.append(tube([(side * 0.082, 0.150, 0), (side * 0.080, 0.262, 0)], 0.0045, "steel", 6))
	p.append(lathe([(0.0, -0.086), (0.0125, -0.086), (0.0125, 0.086), (0.0, 0.086)], 10, "rubber").rot("z", math.pi / 2).move(0, 0.264, 0))
	for k in range(7):
		p.append(lathe([(0.0125, -0.004), (0.0150, 0.0), (0.0125, 0.004)], 10, "rubber", cap_top=False, cap_bottom=False).rot("z", math.pi / 2).move(-0.066 + k * 0.022, 0.264, 0))
	if hose:
		# the air hose, coiled beside it, and the two battery clamps
		pts = []
		for k in range(52):
			a = k * 2 * math.pi / 13
			r = 0.085 + 0.004 * math.sin(k * 1.7)
			pts.append((0.30 + math.cos(a) * r, 0.010 + 0.013 * (k // 13), math.sin(a) * r))
		p.append(tube([(0.165, 0.09, 0.0), (0.205, 0.06, 0.02), (0.30, 0.02, 0.085)] + pts, 0.0065, "rubber", 6))
		for x, m in ((-0.03, "needle"), (0.03, "comp_black")):
			p.append(tube([(x, 0.05, -0.05), (x * 1.5, 0.012, -0.10), (x * 2.5, 0.012, -0.16)], 0.004, "rubber", 5))
			p.append(box(0.018, 0.018, 0.075, m, 0.005, (x * 2.6, 0.012, -0.195)))
	return p


def deflator():
	"""The gauge in its rubber boot, the short hose, the brass chuck that winds the valve core out."""
	p = []
	g = lathe([(0.0, 0.0), (0.034, 0.0), (0.036, 0.004), (0.036, 0.026), (0.031, 0.030), (0.029, 0.027), (0.0, 0.027)], 22, "rubber")
	p.append(g)
	for k in range(20):
		a = 2 * math.pi * k / 20
		p.append(box(0.005, 0.022, 0.006, "rubber", 0.0).rot("y", a).move(math.sin(a) * 0.037, 0.015, math.cos(a) * 0.037))
	p.append(lathe([(0.0, 0.0275), (0.0285, 0.0275), (0.0285, 0.0282), (0.0, 0.0282)], 20, "gauge"))
	p.append(box(0.0025, 0.0012, 0.022, "needle", 0.0).rot("y", 0.7).move(0.006, 0.029, 0.007))
	for k in range(9):
		a = -2.2 + 4.4 * k / 8
		p.append(box(0.0012, 0.0008, 0.005, "rubber", 0.0).rot("y", a).move(math.sin(a) * 0.024, 0.0287, math.cos(a) * 0.024))
	p.append(lathe([(0.0, 0.0), (0.0065, 0.0), (0.0065, 0.045), (0.009, 0.047), (0.009, 0.060), (0.0, 0.060)], 8, "brass").rot("x", -math.pi / 2).move(0, 0.014, -0.034))
	hose = [(0, 0.014, -0.094), (0.004, 0.010, -0.15), (0.05, 0.007, -0.22), (0.14, 0.007, -0.24), (0.21, 0.007, -0.19), (0.225, 0.007, -0.11), (0.205, 0.009, -0.04)]
	p.append(tube(smooth(hose), 0.0055, "rubber", 7))
	b = lathe([(0.0, 0.0), (0.006, 0.0), (0.006, 0.010), (0.011, 0.014), (0.011, 0.030), (0.0065, 0.034), (0.0065, 0.046), (0.009, 0.048), (0.009, 0.056), (0.0, 0.056)], 10, "brass")
	p.append(b.rot("x", math.pi / 2).rot("y", -0.4).move(0.204, 0.011, -0.036))
	return p


# ------------------------------------------------------------------ straps and steel

def strap_roll(mat="webbing", w=0.060, r=0.105):
	"""A strap rolled up on its edge... lying flat, as it comes out of the bag: the wound turns, the black sleeve
	round the outside, the eye's black sleeve in the middle."""
	p = []
	pts = []
	turns = 7
	for k in range(turns * 18 + 1):
		a = 2 * math.pi * k / 18
		q = 0.035 + (r - 0.035) * k / (turns * 18)
		pts.append((math.cos(a) * q * 1.12, w / 2, math.sin(a) * q))
	p.append(ribbon(pts, w, (r - 0.035) / turns * 0.80, mat, (0, 1, 0)))
	s = [(math.cos(a) * (r + 0.003) * 1.12, w / 2, math.sin(a) * (r + 0.003)) for a in [-1.0 + 2.6 * k / 12 for k in range(13)]]
	p.append(ribbon(s, w * 1.04, 0.004, "sleeve", (0, 1, 0)))
	lab = [(math.cos(a) * (r + 0.0062) * 1.12, w / 2, math.sin(a) * (r + 0.0062)) for a in [-0.25 + 1.1 * k / 6 for k in range(7)]]
	p.append(ribbon(lab, w * 0.34, 0.0012, "label", (0, 1, 0)))
	e = [(-0.026, w / 2, 0.004), (0.0, w / 2, -0.014), (0.026, w / 2, -0.004), (0.024, w / 2, 0.012), (0.0, w / 2, 0.006)]
	p.append(ribbon(e, w * 0.95, 0.006, "sleeve", (0, 1, 0)))
	return p


def shackle(k=1.0):
	"""A 4.7 t bow shackle: 19 mm bow, 22 mm pin with its eye."""
	p = []
	r = 0.0098 * k
	pts = [(-0.0185, -0.004), (-0.0195, 0.018), (-0.029, 0.040), (-0.028, 0.062), (-0.014, 0.078), (0.0, 0.082), (0.014, 0.078), (0.028, 0.062), (0.029, 0.040), (0.0195, 0.018), (0.0185, -0.004)]
	p.append(tube([(x * k, y * k, 0) for x, y in smooth(pts)], r, "shackle", 10))
	for s in (1, -1):
		p.append(lathe([(0.0, -0.011 * k), (0.017 * k, -0.011 * k), (0.020 * k, -0.007 * k), (0.020 * k, 0.007 * k), (0.017 * k, 0.011 * k), (0.0, 0.011 * k)], 16, "shackle").rot("z", math.pi / 2).move(s * 0.0235 * k, 0, 0))
	p.append(lathe([(0.0, -0.042 * k), (0.0110 * k, -0.042 * k), (0.0110 * k, 0.040 * k), (0.0, 0.040 * k)], 10, "pin").rot("z", math.pi / 2))
	p.append(ring(0.0115 * k, 0.0050 * k, "pin", 16, 8).move(0.054 * k, 0, 0))
	return p


def snatch_block():
	"""The pulley: two red cheek plates that swing on the sheave's pin, an eye each, a steel sheave between."""
	p = []
	for s in (1, -1):
		o = []
		for k in range(15):
			a = math.pi * (0.38 + 1.24 * k / 14)
			o.append((math.sin(a) * 0.062, math.cos(a) * 0.062))
		poly = o + [(-0.030, 0.088), (-0.012, 0.092), (0.012, 0.092), (0.030, 0.088)]
		p.append(plate(poly, s * 0.022 - 0.004, s * 0.022 + 0.004, "block", 0.0015).rot("x", math.pi / 2).rot("z", math.pi / 2))
		# (the eye the shackle goes through, cut out of the same plate)
		p.append(lathe([(0.021, -0.004), (0.036, -0.004), (0.036, 0.004), (0.021, 0.004)], 18, "block", loop=True).rot("z", math.pi / 2).move(s * 0.022, 0, 0.115))
	p.append(lathe([(0.0, -0.017), (0.054, -0.017), (0.055, -0.012), (0.040, -0.004), (0.040, 0.004), (0.055, 0.012), (0.054, 0.017), (0.0, 0.017)], 20, "steel").rot("z", math.pi / 2))
	p.append(lathe([(0.0, -0.033), (0.014, -0.033), (0.017, -0.028), (0.017, 0.028), (0.014, 0.033), (0.0, 0.033)], 10, "steel").rot("z", math.pi / 2))
	return p


def dampener():
	"""The orange bib over the winch rope: two shoulders over the rope, a weighted hem, reflective tabs."""
	p = []
	for s in (1, -1):
		o = [(-0.20, 0.0), (-0.085, 0.0), (-0.080, -0.055), (-0.045, -0.085), (0.045, -0.085), (0.080, -0.055), (0.085, 0.0), (0.20, 0.0), (0.215, -0.10), (0.245, -0.30), (0.245, -0.355), (0.225, -0.375), (-0.225, -0.375), (-0.245, -0.355), (-0.245, -0.30), (-0.215, -0.10)]
		b = plate(o, -0.003, 0.003, "damp", 0.0)
		b.rot("y", math.pi / 2)
		b.warp(lambda v: (v.x + s * (0.006 + 0.055 * min(1.0, -v.y / 0.375) ** 0.7) + 0.006 * math.sin(v.z * 19.0) * min(1.0, -v.y / 0.2), v.y + 0.012, v.z))
		p.append(b)
		for z in (-0.143, 0.143):
			p.append(box(0.003, 0.020, 0.100, "reflect", 0.0, (s * 0.027, -0.030, z)))
		p.append(box(0.003, 0.085, 0.300, "sleeve", 0.0).rot("z", s * 0.10).move(s * 0.0545, -0.200, 0))
		p.append(box(0.003, 0.036, 0.250, "label", 0.0).rot("z", s * 0.10).move(s * 0.0570, -0.195, 0))
	for z in (-0.143, 0.143):
		p.append(box(0.024, 0.006, 0.112, "damp", 0.002, (0, 0.014, z)))
	return p


def tree_strap():
	"""The tree trunk protector round a trunk 1 m across: 75 mm webbing, its two eyes together at +z."""
	p = []
	r = 0.506
	pts = [(math.sin(a) * r, 0, math.cos(a) * r) for a in [0.42 + (2 * math.pi - 0.84) * k / 40 for k in range(41)]]
	pts = [(0.035, 0, 0.80), (0.10, 0, 0.66)] + pts + [(-0.10, 0, 0.66), (-0.035, 0, 0.80)]
	p.append(ribbon(pts, 0.075, 0.007, "purple", (0, 1, 0)))
	for s in (1, -1):
		p.append(ribbon([(s * 0.036, 0, 0.78), (s * 0.030, 0, 0.90), (s * 0.012, 0, 0.93), (s * 0.006, 0, 0.90), (s * 0.020, 0, 0.78)], 0.045, 0.007, "sleeve", (0, 1, 0)))
	return p


def bag():
	"""The canvas kit bag, 0.52 m long: soft sides, a zip, two web handles round it."""
	p = []
	sk = Piece("bag")
	n, m = 12, 20
	rows = []
	for i in range(n + 1):
		x = -0.26 + 0.52 * i / n
		k = 1.0 - 0.10 * (abs(x) / 0.26) ** 6
		row = []
		for a, b in rounded_rect(0.24, 0.235, 0.06, 4):
			sag = 0.010 * math.sin(x * 23.0 + b * 9.0) * (1.0 if b > -0.05 else 0.0)
			row.append(sk.bm.verts.new((x, max(0.0, 0.1175 + b * k + sag * 0.6), a * k + sag)))
		rows.append(row)
	m = len(rows[0])
	for a, b in zip(rows, rows[1:]):
		for i in range(m):
			j = (i + 1) % m
			sk.bm.faces.new((a[i], a[j], b[j], b[i]))
	sk.bm.faces.new(list(reversed(rows[0])))
	sk.bm.faces.new(rows[-1])
	p.append(sk)
	p.append(box(0.44, 0.005, 0.016, "strap", 0.0, (0, 0.2375, 0)))
	for x in (-0.13, 0.13):
		o = [(z * 1.02, y) for z, y in ((-0.119, 0.02), (-0.121, 0.12), (-0.119, 0.19), (-0.075, 0.236))]
		for s in (1, -1):
			p.append(ribbon([(x, y + 0.002, s * z) for z, y in o], 0.034, 0.005, "strap"))
	for s in (1, -1):
		p.append(ribbon(smooth([(-0.13, 0.236, s * 0.075), (-0.118, 0.275, s * 0.054), (-0.06, 0.300, s * 0.034), (0.06, 0.300, s * 0.034), (0.118, 0.275, s * 0.054), (0.13, 0.236, s * 0.075)], 3), 0.030, 0.005, "strap", (0, 0, 1)))
		p.append(box(0.17, 0.042, 0.002, "label", 0.0, (0, 0.120, s * 0.1310)))
	return p


# ------------------------------------------------------------------ on a ute

def _all(ps, fn):
	for q in ps:
		fn(q)
	return ps


def _pair():
	"""Two boards nested, one on the other, and the shovel strapped on top."""
	p = board(True)
	p += _all(board(), lambda q: q.move(0, 0.030, 0))
	sh = shovel()
	p += _all(sh, lambda q: q.rot("x", math.pi / 2).move(0, 0.128, 0.30))
	for z in (-0.20, 0.20):
		p.append(box(WB + 0.012, 0.005, 0.030, "strap", 0.0, (0, 0.116 if z > 0 else 0.100, z)))
		for s in (1, -1):
			p.append(box(0.004, 0.100, 0.030, "strap", 0.0, (s * (WB / 2 + 0.005), 0.058, z)))
	return p


def stow_boards():
	"""The pair on edge."""
	return _all(_pair(), lambda q: q.rot("z", math.pi / 2))


def stow_rack():
	"""The pair on edge with the two brackets that hang it off a roof rack."""
	p = stow_boards()
	for z in (-0.34, 0.34):
		p.append(box(0.020, 0.16, 0.040, "shovel", 0.003, (0.012, -0.07, z)))
	return p


def at_boards(u):
	"""Along the tub's left side, over the wheel box."""
	return (u.tw / 2 - 0.03, u.floor + 0.235 + WB / 2, u.t1 + 0.09 + LB / 2)


def at_rack(u):
	"""On the rack's right side (the awning has the left)."""
	zf, zb = ute_kit._rack_span(u)
	return (-(u.gt + 0.05), u.rack_y + 0.065, (zf + zb) / 2)


def at_comp(u):
	"""Right of the middle, in front of the swag and clear of the wheel box."""
	return (-(u.tw / 2 - 0.46), u.floor, u.t1 + 0.60)


def at_kit(u):
	return (0.06, u.floor, u.t0 - 0.24)


LOOSE = {"Board": board, "Shovel": shovel, "Compressor": compressor, "Deflator": deflator, "SnatchStrap": strap_roll,
	"KitBag": bag, "TreeStrap": tree_strap, "Shackle": shackle, "SnatchBlock": snatch_block, "Dampener": dampener}
ON = {"boards": (stow_boards, at_boards), "boardsrack": (stow_rack, at_rack),
	"compressor": (lambda: _all(compressor(False), lambda q: q.rot("y", math.pi)), at_comp), "recoverykit": (bag, at_kit)}


def main():
	reset()
	tot = 0
	todo = [(n, f()) for n, f in LOOSE.items()] + [("stow_" + n, f[0]()) for n, f in ON.items() if n != "recoverykit"]
	for ute, s in ute_kit.SPECS.items():
		u = ute_kit.Ute(s)
		for n, f in ON.items():
			empty("kit_%s_%s" % (n, ute), f[1](u))
	for n, ps in todo:
		o = build(n, ps, PALETTE, None, smooth=True, crease=34)
		o["ao_floor"] = 0.4
		t = tri_count([o])
		tot += t
		print("  %-24s %6d triangles" % (n, t))
	print("  total %d" % tot)
	if "--shape" not in sys.argv:     # (--shape: a quick look without the paint bake)
		paint.bake(OUT.replace(".glb", "_paint.webp"), mud=0.3, scale=1.0)
	export_glb(OUT, ao=True, uv=True)
	print("wrote", OUT)


if __name__ == "__main__":
	main()
