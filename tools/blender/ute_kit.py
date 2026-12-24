"""4x4 and camping gear for the three utes (assets/cars/ute_kit.glb), bought
with the crew's cash from the shop in their phone wallet.

Run:  python tools/blender/ute_kit.py [--shape]

Every part is fitted to each ute and named kit_<item>_<ute> (ute: hilux,
ranger, shark). Each has the same origin, scale and facing as the utes in
assets/cars/utes.glb (tools/blender/utes.py: on the road under the ute's
middle, front towards +z), so it goes under the ute's body with no offset.

  bullbar     a steel bar across the front: the pan, upright hoops round the
              lamps and a loop over the top
  winch       a drum winch in the bull bar's middle, with the fairlead and a
              red hook (goes with the bull bar)
  spotlights  a pair of round driving lights on the bull bar's top (ditto)
  snorkel     up the left A pillar, the air ram facing forward
  lightbar    an LED bar on the roof's front edge
  mudtyres    ONE whole wheel, centred, axle along x, rim face towards +x as
              the utes' own wheels: a chunky mud terrain tyre 0.045 m taller
              (raise the wheel centres by that) on a black steel rim
  roofrack    a flat platform rack on the cab's roof
  rooftent    a soft rooftop tent packed under its cover, on the rack (needs
              the rack)
  awning      a rolled awning in its bag down the rack's left side (ditto)
  canopy      a powder coated canopy over the tub: frame, roof, front and back
              door; its sides are the gull wing doors (canopywing)
  drawers     a twin drawer unit across the back of the tub, 0.30 m tall
  fridge      a 40 L fridge side on across the tub's front left corner
  jerrycans   two jerry cans in a holder in the tub's front right corner
  swag        a rolled swag across the back of the tub (on the tub floor:
              raise it 0.30 m when the drawers are in; with the canopy on,
              swagroof instead: strapped on the canopy's roof rails)

Not sold on their own (they go with the mud tyres and the bull bar):

  mudtyreslow    the mud tyre aired down (about 18 psi): lower, sidewalls
                 bowed out, round all the way so it still spins
  mudtyresbulge  its squashed bottom, the flat patch and the bagged
                 sidewalls; doesn't spin, goes at the hub
  canopywing     one gull wing door, origin on its hinge along the canopy's
                 top edge, outside towards +x: swung up about z to open
  swagroof       the swag on the canopy's roof
  bullbarscrape  a bash plate under the bull bar's pan, scuffed where it's
                 dragged over rocks

"Lift" is no mesh: the game raises the body. Materials are named by role
(scripts/ute_kit.gd paints them); "body" takes the ute's own paint.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import paint  # noqa: E402
from kit import Piece, build, cylinder, export_glb, extrude, lathe, panel, reset, rounded_rect, tri_count, tube  # noqa: E402
import utes  # noqa: E402
from utebody import UteSkin, curve  # noqa: E402
from utes import air_down, bulge  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "cars", "ute_kit.glb")

PALETTE = {
	"bar": "1d1f22", "bar_plate": "2a2d31", "steel": "9aa0a6", "light": "eef3f6", "lens": "f6f2dc",
	"amber": "ff9a1f", "hook": "d9302c", "rope": "c9c2b0", "tyre": "1e1e1e", "rim_black": "2a2d31",
	"badge": "d8dde2", "webbing": "3c4147", "cap": "1f56b0", "rack": "26292d", "shell": "3a3e44", "canvas": "4a5560", "canopy": "2b2e33",
	"glass": "26323d", "drawer": "2f3338", "carpet": "3a3d40", "handle": "b9bfc4", "fridge": "4a4f55",
	"fridge_lid": "23262b", "jerry": "c8402e", "jerry_d": "e8b830", "swag": "6f6a4a", "strap": "1d1f22",
	"body": "f4f4f2",
}

# The utes themselves: their measurements and shape (tools/blender/utes.py)
SPECS = {k.lower(): v for k, v in utes.SPECS.items()}

ITEMS = ["bullbar", "winch", "spotlights", "snorkel", "lightbar", "mudtyres", "roofrack", "rooftent", "awning",
	"canopy", "drawers", "fridge", "jerrycans", "swag"]

MUD_UP = 0.045


def box(sx, sy, sz, mat="white", bevel=0.0, at=(0, 0, 0)):
	return panel(sx, sy, sz, mat, bevel, at)


def loft(rings, mat, caps=True, closed=True):
	"""Joins outlines (lists of points, all as long) into a skin."""
	p = Piece(mat)
	vs = [[p.bm.verts.new(q) for q in r] for r in rings]
	n = len(vs[0])
	for a, b in zip(vs, vs[1:]):
		for i in range(n if closed else n - 1):
			j = (i + 1) % n
			p.bm.faces.new((a[i], a[j], b[j], b[i]))
	if caps:
		p.bm.faces.new(list(reversed(vs[0])))
		p.bm.faces.new(vs[-1])
	return p


def put(name, pieces):
	o = build(name, pieces, PALETTE, None, smooth=True, crease=34)
	o["ao_floor"] = 0.4
	return o


_skins = {}


class Ute:
	"""Where things are on one ute."""

	def __init__(self, s):
		self.s = s
		self.hw = s["hw"]
		self.nz = s["L"] / 2
		self.tz = -s["L"] / 2
		self.zf = self.nz - s["front"]
		self.zr = self.zf - s["wb"]
		self.R = s["r"] + s["gap"]
		self.H = s["H"]
		c = s["cab"]
		self.gt = c["half"][-1][1]                # the roof's half width
		self.rz = c["screen"][-1][1]              # its front and back
		self.bz = c["back"][-1][1]
		self.t0 = s["back_z"] - 0.085             # the tub, front to back
		self.t1 = self.tz + 0.065
		self.tub = curve(s["shoulder"], -1.8) + 0.02
		self.floor = s["floor"] + 0.024
		self.tw = 2 * (curve(s["plan"], self.zr) - 0.095)
		key = id(s)
		if key not in _skins:
			k = UteSkin(s)
			k.build()
			k.cab()
			k.seal()
			_skins[key] = k
		self.skin = _skins[key]

	@property
	def rack_y(self):
		return self.H + 0.095


# ------------------------------------------------------------------ the front

PAN_Y = (0.43, 0.715)      # the bull bar's pan, bottom and top, in the middle


def _pan_path(u):
	"""The line the bar's pan runs along, seen from above: across the nose, round the corner, back to the
	wheel arch. [(x, z, 0 in the middle to 1 at the arch)] on the +x side."""
	out = []
	for x in (0.0, 0.22, 0.44, 0.58, 0.70, 0.80, 0.88):
		x = min(x, u.hw - 0.07)
		out.append((x, u.skin.on("F", x, 0.60).z + 0.075))
	xe, ze = out[-1]
	zb = u.zf + u.R + 0.035
	out += [(u.hw - 0.005, ze - 0.075), (u.hw + 0.02, (ze - 0.075) * 0.55 + zb * 0.45), (u.hw + 0.02, zb)]
	d = [0.0]
	for a, b in zip(out, out[1:]):
		d.append(d[-1] + math.hypot(a[0] - b[0], a[1] - b[1]))
	return [(x, z, q / d[-1]) for (x, z), q in zip(out, d)]


def _pan_at(u, x):
	pts = _pan_path(u)
	for a, b in zip(pts, pts[1:]):
		if a[0] <= x <= b[0]:
			t = (x - a[0]) / max(1e-6, b[0] - a[0])
			return a[1] + (b[1] - a[1]) * t
	return pts[-1][1]


def _on_pan(u, piece, x, y, side, out=0.010):
	"""Sets a piece that faces +z on the pan's face at x (its near side), turned to sit flat on it."""
	a, b = _pan_at(u, x - 0.03), _pan_at(u, x + 0.03)
	return piece.rot("y", side * math.atan2(a - b, 0.06)).move(side * x, y, (a + b) / 2 + out)


def bullbar(u):
	"""A folded and welded steel bar: a deep winch pan with a press line along it, wings swept up and back to
	the arches, a hoop over the top with two uprights."""
	s = u.s
	p = []
	y0, y1 = PAN_Y
	path = _pan_path(u)
	rows = []
	for side in (1, -1):
		rings = []
		for i, (x, z, t) in enumerate(path):
			a, b = path[max(0, i - 1)], path[min(len(path) - 1, i + 1)]
			dx, dz = b[0] - a[0], b[1] - a[1]
			ln = math.hypot(dx, dz)
			nx, nz = -dz / ln, dx / ln                 # (straight out from the bar)
			if i == 0:
				nx, nz = 0.0, 1.0
			lo = y0 + 0.17 * max(0.0, t - 0.25) ** 1.2 / 0.75 ** 1.2
			hi = y1 + 0.055 * min(1.0, t * 1.4)
			k = 1.0 - 0.35 * t
			sec = [(-0.12 * k, lo + 0.03), (-0.035, lo), (-0.004, lo + 0.03), (0.006, lo + (hi - lo) * 0.42), (-0.008, lo + (hi - lo) * 0.58),
				(-0.004, hi - 0.018), (-0.022, hi), (-0.12 * k, hi), (-0.12 * k, hi - 0.012), (-0.035, hi - 0.014), (-0.024, hi - 0.03), (-0.024, lo + 0.05)]
			rings.append([(side * (x + nx * q), y, z + nz * q) for q, y in sec])
		p.append(loft(rings, "bar_plate", caps=True))
	# the hoop: up off the wings, over the top, two uprights with gussets
	top = s["bonnet"][0][1] + 0.055
	xo, xi, xm = u.hw - 0.13, u.hw - 0.235, 0.335
	zt = u.nz + 0.085
	r = 0.030
	zo, zi = _pan_at(u, xo) - 0.05, _pan_at(u, xi) - 0.03
	pts = []
	for side in (-1, 1):
		q = [(side * xo, y1 + 0.03, zo), (side * (xo - 0.01), y1 + 0.17, zo + 0.005), (side * (xo - 0.05), top - 0.075, (zo + zi) / 2), (side * (xo - 0.11), top - 0.018, zi + 0.02),
			(side * (xi - 0.10), top, (zi + zt) / 2 - 0.01), (side * xm, top, zt - 0.012)]
		pts += q if side < 0 else list(reversed(q))
	p.append(tube(pts, r, "bar", 10))
	for side in (1, -1):
		zp = _pan_at(u, xm) - 0.05
		p.append(tube([(side * xm, y1 - 0.02, zp), (side * xm, (y1 + top) / 2, (zp + zt) / 2 - 0.004), (side * xm, top, zt - 0.012)], r, "bar", 10))
		# a lighter rail across the lamps, gussets where the uprights land
		p.append(tube([(side * xm, y1 + 0.17, (zp + zt) / 2 - 0.01), (side * (xo - 0.018), y1 + 0.17, zo + 0.005)], 0.019, "bar", 8))
		p.append(box(0.008, 0.10, 0.09, "bar_plate", 0.0, (side * xm, y1 + 0.035, zp)))
		# the fog and the blinker in the wing, in their own bezels; the recovery eye
		p.append(_on_pan(u, lathe([(0.0, -0.02), (0.056, -0.02), (0.056, 0.008), (0.046, 0.010), (0.044, 0.002), (0.0, 0.002)], 16, "bar").rot("x", math.pi / 2), 0.635, 0.60, side))
		p.append(_on_pan(u, cylinder(0.043, 0.004, "light", 14).rot("x", math.pi / 2), 0.635, 0.60, side, 0.0135))
		for y, m in ((0.665, "amber"), (0.628, "light")):
			p.append(_on_pan(u, box(0.105, 0.030, 0.030, m, 0.004), 0.775, y, side, 0.0))
		zx = _pan_at(u, 0.46)
		p.append(lathe([(0.026, -0.011), (0.052, -0.011), (0.052, 0.011), (0.026, 0.011)], 14, "hook", loop=True).rot("z", math.pi / 2).move(side * 0.46, y0 - 0.005, zx + 0.012))
		p.append(box(0.022, 0.05, 0.10, "hook", 0.004, (side * 0.46, y0 + 0.02, zx - 0.05)))
		# rubber buffers along the top of the pan, bolts on the uprights' feet
		p.append(box(0.20, 0.016, 0.05, "bar", 0.005, (side * 0.50, y1 + 0.006, _pan_at(u, 0.50) - 0.07)))
	# the number plate, on the pan to the left of the fairlead
	p.append(box(0.372, 0.108, 0.006, "badge", 0.0, (0, y0 + 0.215, _pan_at(u, 0) + 0.010)))
	for x in (-0.13, -0.08, -0.03, 0.03, 0.08, 0.13):
		p.append(box(0.022, 0.058, 0.003, "bar", 0.0, (x, y0 + 0.215, _pan_at(u, 0) + 0.014)))
	# the aerial: a sprung whip on the left upright
	ax, az = xm + 0.05, zt - 0.012
	p.append(cylinder(0.014, 0.06, "bar", 10, at=(ax, top - 0.01, az)))
	p.append(cylinder(0.011, 0.07, "steel", 10, at=(ax, top + 0.05, az)))
	p.append(tube([(ax, top + 0.12, az), (ax, top + 0.45, az - 0.005), (ax, top + 0.85, az - 0.03)], lambda t: 0.0065 - 0.003 * t, "bar", 6))
	p.append(box(0.10, 0.008, 0.04, "bar_plate", 0.0, (xm + 0.03, top - 0.012, az)))
	return p


def winch(u):
	"""In the pan, off the shop's photo: a black housing with the drum of rope in its window, ribbed ends for
	the motor and the gears, the control box sat down over the lot; under it the mounting plate runs down to
	the alloy hawse fairlead on the front, where the hook hangs on the rope's thimble."""
	z = _pan_at(u, 0) - 0.09
	zf = _pan_at(u, 0) + 0.004
	y = PAN_Y[1] + 0.028
	yf = PAN_Y[0] + 0.085
	def across(profile, seg, mat, x):
		return lathe(profile, seg, mat).rot("z", math.pi / 2).move(x, y, z)
	p = [across([(0.030, -0.085), (0.046, -0.085), (0.046, 0.085), (0.030, 0.085)], 14, "rope", 0)]
	for i in range(9):
		p.append(lathe([(0.044, -0.009), (0.0505, 0.0), (0.044, 0.009)], 12, "rope", cap_top=False, cap_bottom=False).rot("z", math.pi / 2).move(-0.076 + i * 0.019, y, z))
	for s in (1, -1):
		# the end plate, then the housing stepping down to its cap
		p.append(box(0.030, 0.150, 0.140, "bar", 0.012, (s * 0.100, y, z)))
		prof = [(0.0, 0.0), (0.066, 0.0), (0.066, 0.045), (0.058, 0.060), (0.058, 0.135), (0.050, 0.150), (0.0, 0.150)]
		c = lathe(prof, 14, "bar_plate")
		p.append(c.rot("z", -s * math.pi / 2).move(s * 0.113, y, z))
		for k in range(6):
			a = math.pi * (k + 0.5) / 6 - math.pi / 2
			p.append(box(0.085, 0.007, 0.012, "bar", 0.0, (0, 0, 0.060)).rot("x", a).move(s * 0.208, y, z))
	# (the two tie bars, top front and bottom front)
	for dy in (0.060, -0.060):
		p.append(box(0.19, 0.016, 0.020, "bar", 0.004, (0, y + dy, z + 0.050)))
	# the control box, wider at its foot, straddling the housing; its cable posts
	o = [(-0.105, 0.0), (0.105, 0.0), (0.105, 0.030), (0.078, 0.098), (-0.078, 0.098), (-0.105, 0.030)]
	p.append(loft([[(a * k, b * (0.5 + 0.5 * k) + y + 0.056, z + dz) for a, b in o] for k, dz in ((0.93, -0.066), (1.0, -0.054), (1.0, 0.040), (0.93, 0.054))], "bar"))
	p.append(box(0.105, 0.030, 0.006, "bar_plate", 0.002, (0, y + 0.108, z + 0.055)))
	p.append(tube([(0.150, y + 0.06, z), (0.150, y + 0.082, z)], 0.007, "bar", 8))
	p.append(cylinder(0.021, 0.014, "bar", 10).move(0.150, y + 0.080, z))
	# the mounting plate under it, turned down behind the fairlead
	zb = zf - 0.006
	p.append(box(0.40, 0.007, 0.15, "bar", 0.0, (0, y - 0.078, z + 0.012)))
	p.append(box(0.34, y - 0.075 - (yf - 0.045), 0.008, "bar", 0.0, (0, (y - 0.075 + yf - 0.045) / 2, zb)))
	# the hawse fairlead: a thick rounded plate, a deep mouth with its lip rolled, two bolts
	def oval(w, h, r, dz, n=5):
		return [(q[0], q[1] + yf, zf + dz) for q in rounded_rect(w, h, r, n)]
	p.append(loft([oval(0.300, 0.088, 0.043, 0.0), oval(0.300, 0.088, 0.043, 0.022), oval(0.288, 0.076, 0.037, 0.030), oval(0.196, 0.046, 0.022, 0.030), oval(0.180, 0.030, 0.0145, 0.018), oval(0.180, 0.030, 0.0145, 0.008)], "steel"))
	p.append(loft([oval(0.184, 0.034, 0.0165, 0.006), oval(0.184, 0.034, 0.0165, 0.010)], "bar"))
	for x in (-0.122, 0.122):
		p.append(cylinder(0.012, 0.008, "bar", 6).rot("x", math.pi / 2).move(x, yf, zf + 0.029))
	# the rope out of the mouth, its thimble in the hook's eye; a forged hook with its latch, a red strap
	hx, hy, hz = 0.030, yf - 0.026, zf + 0.052
	p.append(tube([(hx, yf, zf + 0.008), (hx, yf + 0.001, zf + 0.036), (hx, hy + 0.012, hz)], 0.0075, "rope", 6))
	p.append(lathe([(0.0085, -0.008), (0.019, -0.008), (0.019, 0.008), (0.0085, 0.008)], 14, "steel", loop=True).rot("x", math.pi / 2).move(hx, hy, hz))
	bow = [(0.0, -0.016), (-0.002, -0.034)] + [(0.022 + 0.032 * math.cos(a), -0.066 + 0.032 * math.sin(a)) for a in (2.5, 3.1, 3.8, 4.5, 5.2, 5.9, 6.5)]
	p.append(tube([(hx + a, hy + b, hz) for a, b in bow], lambda t: 0.0115 - 0.0045 * abs(2 * t - 1) ** 2, "steel", 8))
	p.append(tube([(hx + 0.004, hy - 0.030, hz), (hx + 0.050, hy - 0.056, hz)], 0.0032, "bar", 5))
	p.append(box(0.022, 0.075, 0.004, "hook", 0.0, (hx + 0.022, hy - 0.128, hz)))
	return p


def spotlights(u):
	"""Two nine-inch LED driving lights on the pan, in front of the grille: eight sided, four rows of cells."""
	y = PAN_Y[1] + 0.155
	p = []
	for side in (1, -1):
		x = side * 0.215
		z = _pan_at(u, 0.215) - 0.030
		r = 0.112
		p.append(lathe([(0.0, -0.075), (r * 0.62, -0.072), (r * 0.90, -0.045), (r, -0.02), (r, 0.02), (r * 0.94, 0.026), (r * 0.90, 0.014), (0.0, 0.014)], 8, "bar").rot("y", math.pi / 8).rot("x", math.pi / 2).move(x, y, z))
		# the ring of light round the rim, the cells
		p.append(lathe([(r * 0.80, 0.0145), (r * 0.89, 0.0165), (r * 0.80, 0.0175)], 8, "light", cap_top=False, cap_bottom=False).rot("y", math.pi / 8).rot("x", math.pi / 2).move(x, y, z))
		for row, n in ((0.054, 3), (0.018, 4), (-0.018, 4), (-0.054, 3)):
			for i in range(n):
				cx = (i - (n - 1) / 2) * 0.038
				p.append(lathe([(0.0, 0.0), (0.0165, 0.0), (0.0185, 0.007)], 8, "light", cap_top=False).rot("x", math.pi / 2).move(x + cx, y + row, z + 0.0145))
				p.append(cylinder(0.0075, 0.004, "lens", 6).rot("x", math.pi / 2).move(x + cx, y + row, z + 0.0155))
		# cooling fins, the U bracket and its foot
		for i in range(5):
			p.append(box(r * 1.35, 0.006, 0.03, "bar", 0.0, (x, y - 0.05 + i * 0.025, z - 0.080)))
		p.append(tube([(x - r - 0.012, y, z), (x - r - 0.012, y - 0.075, z), (x - r * 0.6, y - r - 0.022, z), (x + r * 0.6, y - r - 0.022, z), (x + r + 0.012, y - 0.075, z), (x + r + 0.012, y, z)], 0.008, "bar_plate", 6))
		for e in (1, -1):
			p.append(cylinder(0.014, 0.012, "steel", 8).rot("z", math.pi / 2).move(x + e * (r + 0.012) + 0.006, y, z))
		p.append(cylinder(0.018, 0.03, "steel", 8, at=(x, PAN_Y[1] - 0.005, z)))
	return p


def _sect(w, d, r=0.35, n=3):
	return rounded_rect(w, d, min(w, d) * r, n)


def snorkel(u):
	"""The moulded one, on the driver's side: out of the guard, back along under the bonnet's edge, up the A
	pillar on two brackets, the ram head facing forward over the roof."""
	s = u.s
	k = u.skin
	side = -1
	v = "R"
	cz = s["cowl_z"]

	def on(z, y, off):
		q = k.on(v, z, y, 0.0)
		return (q.x + side * off, y, z)
	ys = k.shoulder(cz)
	# (the pillar's line, straight up the edge of the windscreen)
	ya, yb = s["belt"] + 0.10, k.cab_y[1] - 0.02
	za, zb = k.edge(ya)[0] + 0.045, k.edge(yb)[0] + 0.050
	pa, pb = on(za, ya, 0.050), on(zb, yb, 0.050)
	path = [on(cz + 0.47, ys - 0.185, -0.026), on(cz + 0.33, ys - 0.145, 0.022), on(cz + 0.20, ys - 0.095, 0.048), on(cz + 0.06, ys - 0.045, 0.052),
		(pa[0] * 0.62 + side * (u.hw + 0.02) * 0.38, ys + 0.055, za + 0.055), pa]
	for t in (0.33, 0.66, 1.0):
		path.append(tuple(pa[i] + (pb[i] - pa[i]) * t for i in range(3)))
	dy, dz = pb[1] - pa[1], pb[2] - pa[2]
	ln = math.hypot(dy, dz)
	path.append((pb[0] + side * 0.004, pb[1] + dy / ln * 0.10, pb[2] + dz / ln * 0.10))
	path.append((pb[0] + side * 0.004, u.H + 0.085, pb[2] + dz / ln * 0.17))
	size = [(0.10, 0.05), (0.15, 0.075), (0.115, 0.075), (0.095, 0.070), (0.085, 0.066), (0.080, 0.064), (0.078, 0.062), (0.078, 0.062), (0.078, 0.062), (0.078, 0.064), (0.080, 0.070)]
	rings = []
	from mathutils import Vector
	P = [Vector(q) for q in path]
	for i, c in enumerate(P):
		d = (P[min(i + 1, len(P) - 1)] - P[max(0, i - 1)]).normalized()
		out = Vector((side, 0.12, 0))
		out = (out - d * out.dot(d)).normalized()
		w = d.cross(out).normalized()
		a, b = size[i]
		rings.append([tuple(c + w * q[0] + out * q[1]) for q in _sect(a, b)])
	p = [loft(rings, "bar")]
	# the pillar brackets
	for t in (0.35, 0.8):
		c = Vector(pa).lerp(Vector(pb), t)
		p.append(box(0.055, 0.022, 0.095, "bar_plate", 0.004).rot("x", -math.atan2(dy, -dz) + math.pi / 2).move(c.x - side * 0.012, c.y, c.z))
	# the ram head: a moulded scoop, its mouth meshed, a clamp under it
	h = P[-1]
	hx = h.x
	hy = u.H + 0.165
	head = []
	for dz, w, t, y in ((-0.115, 0.075, 0.08, -0.012), (-0.10, 0.105, 0.115, -0.004), (-0.04, 0.128, 0.150, 0.0), (0.06, 0.134, 0.158, 0.002), (0.115, 0.138, 0.160, 0.004), (0.125, 0.128, 0.150, 0.004)):
		head.append([(hx + a, hy + y + b, h.z + 0.035 + dz) for a, b in _sect(w, t, 0.28)])
	p.append(loft(head, "bar"))
	zf = h.z + 0.035 + 0.1262
	p.append(loft([[(hx + a, hy + 0.004 + b, zf + d) for a, b in _sect(0.108, 0.128, 0.25)] for d in (0.0, 0.0015)], "bar_plate"))
	for i in range(5):
		p.append(box(0.106, 0.005, 0.006, "bar", 0.0, (hx, hy - 0.046 + i * 0.025, zf + 0.003)))
	p.append(tube([(hx, hy - 0.088, h.z), (hx, hy - 0.068, h.z + 0.002)], 0.047, "steel", 14))
	return p


def lightbar(u):
	"""A 40 inch single row LED bar on the front of the roof, a slight curve to it, blue end caps."""
	w = min(1.08, 2 * u.gt - 0.10)
	y = u.H + 0.062
	z = u.rz - 0.085

	def bow(v):
		return (v.x, v.y, v.z - 0.10 * (v.x / (w / 2)) ** 2)
	p = []
	n = 10
	sec = [(-0.045, -0.030), (-0.045, 0.030), (0.0, 0.041), (0.022, 0.041), (0.026, 0.034), (0.026, -0.034), (0.022, -0.041), (0.0, -0.041)]
	p.append(loft([[(-w / 2 + w * i / n, y + b, z + a) for a, b in sec] for i in range(n + 1)], "bar").warp(bow))
	p.append(loft([[(-w / 2 + 0.03 + (w - 0.06) * i / n, y + b, z + 0.0265) for b in (-0.031, 0.031)] for i in range(n + 1)], "bar_plate", caps=False, closed=False).warp(bow))
	k = 20
	for i in range(k):
		x = -w / 2 + 0.055 + (w - 0.11) * i / (k - 1)
		p.append(box(0.045, 0.048, 0.004, "light", 0.0, (x, y, z + 0.0285)).warp(bow))
		p.append(box(0.016, 0.018, 0.004, "lens", 0.0, (x, y, z + 0.0320)).warp(bow))
	# fins down its back, the end caps with their brackets
	for i in range(5):
		p.append(loft([[(-w / 2 + 0.05 + (w - 0.1) * j / n, y - 0.024 + i * 0.012 + b, z + a) for a, b in ((-0.058, -0.002), (-0.058, 0.002), (-0.044, 0.002), (-0.044, -0.002))] for j in range(n + 1)], "bar").warp(bow))
	for side in (1, -1):
		x = side * (w / 2 - 0.012)
		p.append(box(0.016, 0.088, 0.082, "cap", 0.006, (x, y, z - 0.010)).warp(bow))
		p.append(cylinder(0.011, 0.010, "steel", 6).rot("z", math.pi / 2).move(x + side * 0.014, y, z - 0.11))
		p.append(box(0.012, 0.13, 0.045, "bar_plate", 0.004, (x + side * 0.010, y - 0.045, z - 0.115)))
		p.append(box(0.055, 0.010, 0.075, "bar_plate", 0.003, (x + side * 0.004, y - 0.108, z - 0.115)))
	return p


def mudtyre(u):
	"""A mud terrain on a black steel wheel: big interlocked lugs with voids between them, lugs down onto
	the sidewalls, a deep dish with D-shaped holes."""
	s = u.s
	r = s["r"] + MUD_UP
	w = s["tw"] + 0.04
	h = w / 2
	rr = 0.212
	c = r - 0.017                     # (the casing, under the lugs)
	p = []
	prof = [(rr, -h + 0.02), (rr + 0.012, -h + 0.006), (rr + (r - rr) * 0.42, -h - 0.006), (c - 0.045, -h + 0.006), (c - 0.012, -h + 0.030), (c, -h + 0.065)]
	prof += [(a, -b) for a, b in reversed(prof)]
	p.append(lathe(prof, 30, "tyre", cap_top=False, cap_bottom=False).rot("z", -math.pi / 2))

	def lug(z0, x0, wx, wz, skew, tall=0.021):
		b = box(wx, tall, wz, "tyre", 0.0, (0, 0, 0))
		b.warp(lambda v: (v.x * (0.90 if v.y > 0 else 1.0), v.y, v.z * (0.88 if v.y > 0 else 1.0) + v.x * skew))
		return b.move(x0, c + tall / 2 - 0.004, 0).rot("x", z0)
	n = 18
	for i in range(n):
		a = 2 * math.pi * i / n
		st = 2 * math.pi / n
		p.append(lug(a, -0.034, 0.060, 0.074, 0.45))
		p.append(lug(a + st * 0.5, 0.034, 0.060, 0.074, 0.45))
		for side in (1, -1):
			aa = a + (0.0 if side > 0 else st * 0.5)
			long = 0.070 if i % 2 else 0.056
			b = box(long, 0.022, 0.078, "tyre", 0.0, (side * (h - 0.006 - long / 2), c + 0.006, 0))
			b.warp(lambda v: (v.x, v.y - (0.020 if abs(v.x) > h - 0.02 else 0.0), v.z * (0.9 if v.y > c + 0.005 else 1.0)))
			p.append(b.rot("x", aa))
			sb = box(0.012, 0.050 if i % 2 else 0.034, 0.050, "tyre", 0.0, (side * (h - 0.002), c - 0.052, 0))
			p.append(sb.rot("x", aa))
	# raised letters' ring on the sidewall
	p.append(lathe([(rr + 0.062, h + 0.003), (rr + 0.070, h + 0.007), (rr + 0.078, h + 0.004)], 30, "tyre", cap_top=False, cap_bottom=False).rot("z", -math.pi / 2))
	# the steel wheel
	f = h - 0.012
	p.append(lathe([(rr - 0.004, f - 0.004), (rr + 0.012, f), (rr - 0.002, f + 0.005), (rr - 0.016, f - 0.006), (rr - 0.022, f - 0.070), (rr - 0.040, f - 0.078), (0.150, f - 0.060), (0.100, f - 0.034), (0.086, f - 0.032), (0.050, f - 0.034), (0.050, f - 0.012), (0.040, f - 0.006), (0.0, f - 0.006)],
		26, "rim_black", cap_top=False, cap_bottom=False).rot("z", -math.pi / 2))
	for i in range(8):
		a = 2 * math.pi * i / 8
		o = [(-0.026, -0.016), (0.026, -0.016), (0.032, 0.004), (0.018, 0.018), (-0.018, 0.018), (-0.032, 0.004)]
		d = Piece("tyre")
		d.bm.faces.new([d.bm.verts.new((f - 0.0585 - (0.004 if yy > 0.0 else -0.004), 0.158 + yy * 1.15, zz * 1.15)) for zz, yy in o])
		p.append(d.rot("x", a))
	for i in range(6):
		a = 2 * math.pi * i / 6
		p.append(cylinder(0.0115, 0.022, "badge", 6).rot("z", -math.pi / 2).move(f - 0.034, math.cos(a) * 0.070, math.sin(a) * 0.070))
	p.append(cylinder(0.005, 0.03, "tyre", 6).rot("z", -math.pi / 2).rot("x", 0.4).move(f - 0.02, rr - 0.035, 0.0))
	return p


def bullbar_scrape(u):
	"""A bash plate bolted under the bull bar's pan, its bottom edge and front
	lip scuffed bright where it's dragged over rocks (fits with the bull bar)."""
	import random
	y0 = PAN_Y[0]
	sw = 1.06
	zc = _pan_at(u, 0.3)
	p = []
	sec = [(0.010, 0.045), (0.004, 0.006), (-0.05, -0.012), (-0.24, -0.018), (-0.24, -0.010), (-0.05, -0.004), (-0.004, 0.012), (0.002, 0.045)]
	p.append(loft([[(x, y0 + b, _pan_at(u, abs(x)) + a) for a, b in sec] for x in (-sw / 2, -0.3, 0.0, 0.3, sw / 2)], "bar_plate"))
	for x in (-0.42, -0.14, 0.14, 0.42):
		p.append(cylinder(0.012, 0.008, "steel", 6).move(x, y0 - 0.024, zc - 0.19))
	rng = random.Random(len(SPECS) + int(u.hw * 1000))
	for _ in range(26):
		x = rng.uniform(-sw / 2 + 0.05, sw / 2 - 0.05)
		ln = rng.uniform(0.05, 0.15)
		z = _pan_at(u, abs(x)) - rng.uniform(0.07, 0.17)
		p.append(box(rng.uniform(0.004, 0.012), 0.002, ln, "steel").rot("y", rng.uniform(-0.25, 0.25)).move(x, y0 - 0.0195, z))
	for _ in range(16):
		x = rng.uniform(-sw / 2 + 0.04, sw / 2 - 0.04)
		p.append(box(rng.uniform(0.01, 0.05), 0.004, 0.003, "steel").rot("z", rng.uniform(-0.4, 0.4)).move(x, y0 + rng.uniform(0.010, 0.036), _pan_at(u, abs(x)) + 0.0085))
	return p


# ------------------------------------------------------------------ the roof

def _rack_span(u):
	# front and back of the rack (z): behind the light bar and the snorkel's head
	return u.rz - 0.27, u.bz + 0.03


def roofrack(u):
	"""A flat platform: an extruded frame with radiused corners, slats across it, on legs to the gutters."""
	zf, zb = _rack_span(u)
	w = 2 * (u.gt + 0.02)
	y = u.rack_y
	zc = (zf + zb) / 2
	ln = zf - zb
	p = []
	o = rounded_rect(w, ln, 0.09, 3)
	p.append(tube([(a, y + 0.004, zc + b) for a, b in o], 0.021, "rack", 8, closed=True))
	# the side rails it hangs on: a pressed plate each side with long cut-outs
	for side in (1, -1):
		x = side * (w / 2 - 0.006)
		za, zb_ = zc - ln / 2 + 0.07, zc + ln / 2 - 0.07
		k = 4
		p.append(box(0.007, 0.018, zb_ - za, "rack", 0.0, (x, y - 0.070, zc)))
		for i in range(k + 1):
			z = za + (zb_ - za) * i / k
			b = box(0.007, 0.060, 0.050, "rack", 0.0, (x, y - 0.036, z))
			b.warp(lambda v: (v.x, v.y, v.z + (v.y - y + 0.036) * (0.9 if i < k / 2 else -0.9 if i > k / 2 else 0.0)))
			p.append(b)
	n = 9
	for i in range(n):
		z = zb + 0.085 + (ln - 0.17) * i / (n - 1)
		p.append(extrude([(z - 0.030, y - 0.006), (z - 0.030, y + 0.012), (z - 0.006, y + 0.015), (z - 0.006, y + 0.007), (z + 0.006, y + 0.007), (z + 0.006, y + 0.015), (z + 0.030, y + 0.012), (z + 0.030, y - 0.006)], -w / 2 + 0.02, w / 2 - 0.02, "rack"))
	# the wind deflector
	d = [[(x, y + 0.012, zf + 0.012 - 0.05 * (x / (w / 2)) ** 4), (x, y - 0.045, zf + 0.085 - 0.06 * (x / (w / 2)) ** 4), (x, y - 0.049, zf + 0.083 - 0.06 * (x / (w / 2)) ** 4), (x, y + 0.006, zf + 0.006 - 0.05 * (x / (w / 2)) ** 4)] for x in [(-1 + 2 * k / 8) * (w / 2 - 0.09) for k in range(9)]]
	p.append(loft(d, "rack"))
	# legs down to the roof's edge, a pad under each
	for side in (1, -1):
		for z in (zf - 0.10, zc, zb + 0.10):
			q = u.skin.on("T", side * (u.gt - 0.055), z, 0.0)
			hgt = y - 0.02 - q.y
			p.append(loft([[(side * (u.gt - 0.055) + a * 0.5, q.y, z + b) for a, b in ((-0.05, -0.045), (0.05, -0.045), (0.05, 0.045), (-0.05, 0.045))],
				[(side * (u.gt - 0.045) + a * 0.32, q.y + hgt * 0.4, z + b * 0.6) for a, b in ((-0.05, -0.045), (0.05, -0.045), (0.05, 0.045), (-0.05, 0.045))],
				[(side * (u.gt - 0.030) + a * 0.4, q.y + hgt, z + b * 0.9) for a, b in ((-0.05, -0.045), (0.05, -0.045), (0.05, 0.045), (-0.05, 0.045))]], "rack"))
	return p


def rooftent(u):
	"""A soft rooftop tent, packed: folded in half on its alloy base under a black PVC cover that sags between
	the poles, two buckled straps over it, the ladder laid along its side."""
	zf, _ = _rack_span(u)
	w = 2 * (u.gt - 0.015)
	y = u.rack_y + 0.022
	ln = 1.28
	zc = zf - 0.03 - ln / 2
	h = 0.30
	p = []
	for x in (-w / 4, w / 4):
		p.append(box(0.05, 0.026, ln - 0.06, "steel", 0.0, (x, y - 0.006, zc)))
	p.append(box(w, 0.026, ln, "steel", 0.006, (0, y + 0.018, zc)))
	# the cover: full at the sides, its top slack, pulled in under the straps
	n, m = 14, 12
	rings = []
	for i in range(n + 1):
		z = -ln / 2 + ln * i / n
		end = max(0.0, (abs(z) - ln / 2 + 0.10) / 0.10)
		st = math.exp(-((abs(z) - 0.33) / 0.05) ** 2)
		row = [(w / 2 - 0.004, y + 0.012), (w / 2 + 0.014 - 0.010 * st, y + 0.10)]
		for k in range(m + 1):
			a = math.pi * k / m
			c = math.cos(a)
			xx = (w / 2 + 0.004) * (1 if c > 0 else -1) * abs(c) ** 0.28
			top = h * (1.0 - 0.10 * end ** 2) - 0.018 * st + 0.010 * math.sin(z * 17 + c * 4) * (1 - end)
			row.append((xx * (1.0 - 0.02 * end), y + 0.17 + (top - 0.17) * math.sin(a) ** 0.35 - 0.012 * math.sin(a) * (1 - abs(c))))
		row += [(-(w / 2 + 0.014 - 0.010 * st), y + 0.10), (-(w / 2 - 0.004), y + 0.012)]
		rings.append([(a, b, zc + z * (1.0 - 0.03 * (b > y + 0.2) * end)) for a, b in row])
	p.append(loft(rings, "bar"))
	for e in (1, -1):
		row = rings[round((e * 0.33 + ln / 2) / ln * n)]
		z = zc + e * 0.33
		p.append(loft([[(a * 1.006, b + (0.006 if b > y + 0.15 else 0.0), z + d) for a, b, _ in row] for d in (-0.021, 0.021)], "webbing", caps=False, closed=False))
		for side in (1, -1):
			p.append(box(0.016, 0.060, 0.056, "steel", 0.004, (side * (w / 2 + 0.018), y + 0.115, z)))
	# the zip round it, the maker's patch at the back
	p.append(tube([(w / 2 + 0.016, y + 0.062, zc + ln / 2 - 0.03), (w / 2 + 0.016, y + 0.062, zc - ln / 2 + 0.03)], 0.006, "strap", 5))
	p.append(tube([(-w / 2 - 0.016, y + 0.062, zc + ln / 2 - 0.03), (-w / 2 - 0.016, y + 0.062, zc - ln / 2 + 0.03)], 0.006, "strap", 5))
	p.append(box(0.26, 0.075, 0.004, "handle", 0.0, (0, y + 0.150, zc - ln / 2 - 0.004)))
	# the telescopic ladder, along the right side
	x = -(w / 2 + 0.050)
	for b in (0.0, 0.042):
		p.append(tube([(x, y + 0.016 + b, zc - 0.52), (x, y + 0.016 + b, zc + 0.52)], 0.016, "steel", 8))
	for z in (-0.5, -0.17, 0.17, 0.5):
		p.append(box(0.036, 0.085, 0.022, "bar", 0.004, (x, y + 0.037, zc + z)))
	return p


def awning(u):
	"""A 2 m pull-out awning in its zipped bag down the kerb side of the rack."""
	zf, zb = _rack_span(u)
	x = u.gt + 0.02 + 0.105
	y = u.rack_y - 0.005
	length = 2.0
	zc = zf - 0.06 - length / 2
	sec = [(-0.055, -0.050), (0.030, -0.062), (0.068, -0.035), (0.074, 0.020), (0.045, 0.058), (-0.055, 0.052)]
	p = []
	n = 12
	rings = []
	for i in range(n + 1):
		k = 1.0 + 0.045 * math.sin(i * 2.3) if 0 < i < n else 0.90        # (the cloth inside isn't even)
		rings.append([(x + a * k, y + b * k, zc - length / 2 + length * i / n) for a, b in sec])
	p.append(loft(rings, "canvas"))
	# its back rail, the zip, the end flaps, buckled straps, two L brackets
	p.append(box(0.022, 0.095, length + 0.01, "steel", 0.0, (x - 0.062, y, zc)))
	p.append(tube([(x + 0.0625, y + 0.034, zc - length / 2 + 0.02), (x + 0.0625, y + 0.034, zc + length / 2 - 0.02)], 0.006, "bar", 5))
	for e in (1, -1):
		p.append(loft([[(x + a * 1.03, y + b * 1.03, zc + e * (length / 2 + d)) for a, b in sec] for d in (-0.07, 0.012)], "strap"))
		z = zc + e * length * 0.27
		p.append(loft([[(x + a * 1.09, y + b * 1.09, z + d) for a, b in sec] for d in (-0.018, 0.018)], "strap", caps=False))
		p.append(box(0.012, 0.034, 0.046, "bar", 0.003, (x + 0.082, y - 0.006, z)))
	for z in (zf - 0.22, zb + 0.14):
		p.append(box(0.006, 0.12, 0.05, "rack", 0.0, (x - 0.076, y - 0.01, z)))
		p.append(box(0.085, 0.006, 0.05, "rack", 0.0, (x - 0.112, y + 0.022, z)))
	return p


# ------------------------------------------------------------------ the tub

CAN_LEAN = 0.075       # how far the canopy's sides lean in, bottom to top


def _canopy_dims(u):
	w = 2 * (curve(u.s["plan"], u.zr) - 0.045)
	y0, y1 = u.tub + 0.004, u.H - 0.045
	length = u.t0 - u.tz - 0.03
	zc = (u.t0 + u.tz) / 2 + 0.0
	return w, y0, y1, length, zc


def canopy(u):
	"""A powder coated alloy canopy: base frame, front wall, roof with its edges folded over, a lift-up back
	door with a window. Its sides are the gull wing doors (canopywing), so with them up the gear shows."""
	w, y0, y1, length, zc = _canopy_dims(u)
	zf, zb = zc + length / 2, zc - length / 2
	ln = CAN_LEAN
	t = 0.03
	p = []
	hw = w / 2
	# the roof: folded edges, four ribs
	sec = [(-hw + ln, y1 - 0.055), (-hw + ln + 0.004, y1 - 0.018), (-hw + ln + 0.045, y1 + 0.012), (0.0, y1 + 0.022), (hw - ln - 0.045, y1 + 0.012), (hw - ln - 0.004, y1 - 0.018), (hw - ln, y1 - 0.055),
		(hw - ln - 0.02, y1 - 0.055), (hw - ln - 0.055, y1 - 0.012), (-hw + ln + 0.055, y1 - 0.012), (-hw + ln + 0.02, y1 - 0.055)]
	p.append(loft([[(a, b, z) for a, b in sec] for z in (zb, zf)], "canopy"))
	for i in range(4):
		x = (i - 1.5) * 0.30
		p.append(loft([[(x + a, y1 + 0.013 + b, z) for a, b in ((-0.05, 0.0), (-0.038, 0.012), (0.038, 0.012), (0.05, 0.0))] for z in (zb + 0.10, zf - 0.10)], "canopy"))

	def wall(z0, z1, mat="canopy", inset=0.0, lo=0.0, hi=0.0):
		o = [(-hw + inset + ln * lo, y0 + (y1 - y0) * lo + inset * 0.6), (hw - inset - ln * lo, y0 + (y1 - y0) * lo + inset * 0.6), (hw - ln * (1 - hi) - inset, y1 - 0.012 - (y1 - y0) * hi - inset * 0.6), (-hw + ln * (1 - hi) + inset, y1 - 0.012 - (y1 - y0) * hi - inset * 0.6)]
		return loft([[(a, b, z) for a, b in o] for z in (z0, z1)], mat)
	p.append(wall(zf - t, zf))
	# the back door: a frame, the tinted window in a rubber, a chequer plate kick strip, the lock and its struts
	p.append(wall(zb + 0.004, zb + 0.030))
	p.append(wall(zb - 0.012, zb + 0.006, "canopy", 0.035))
	p.append(wall(zb - 0.0150, zb - 0.010, "strap", 0.11, 0.28))
	p.append(wall(zb - 0.0175, zb - 0.014, "glass", 0.13, 0.28))
	p.append(box(2 * hw - 0.16, 0.085, 0.004, "bar_plate", 0.0, (0, y0 + 0.085, zb - 0.014)))
	p.append(box(0.16, 0.055, 0.016, "handle", 0.008, (0, y0 + 0.085, zb - 0.020)))
	p.append(box(0.10, 0.018, 0.018, "bar", 0.004, (0, y0 + 0.090, zb - 0.032)))
	p.append(box(0.30, 0.022, 0.014, "hook", 0.004, (0, y1 - 0.030, zb - 0.008)))
	for side in (1, -1):
		# posts, the sill the doors close on with its seal, rails on the roof, the light inside
		for z in (zf - 0.035, zb + 0.040):
			p.append(loft([[(side * (hw - 0.032 + a), y0, z + b) for a, b in ((-0.028, -0.03), (0.022, -0.03), (0.022, 0.03), (-0.028, 0.03))], [(side * (hw - ln - 0.032 + a), y1 - 0.02, z + b) for a, b in ((-0.028, -0.03), (0.022, -0.03), (0.022, 0.03), (-0.028, 0.03))]], "canopy"))
		p.append(box(0.06, 0.045, length, "canopy", 0.004, (side * (hw - 0.032), y0 + 0.022, zc)))
		p.append(box(0.012, 0.012, length - 0.12, "strap", 0.0, (side * (hw - 0.014), y0 + 0.050, zc)))
		p.append(box(0.040, 0.028, length - 0.16, "rack", 0.004, (side * (hw - ln - 0.10), y1 + 0.040, zc)))
		for z in (zf - 0.18, zc, zb + 0.18):
			p.append(box(0.055, 0.020, 0.07, "rack", 0.0, (side * (hw - ln - 0.10), y1 + 0.020, z)))
		p.append(box(0.022, 0.010, length * 0.72, "light", 0.0, (side * (hw - ln - 0.09), y1 - 0.020, zc)))
		# the clamps down onto the tub's rail
		for z in (zf - 0.30, zb + 0.30):
			p.append(box(0.04, 0.05, 0.035, "steel", 0.004, (side * (hw - 0.078), y0 - 0.02, z)))
	# a shelf and a jump pack on the front wall, so it doesn't look empty
	p.append(box(2 * hw - 0.30, 0.012, 0.18, "steel", 0.0, (0, y0 + (y1 - y0) * 0.62, zf - 0.13)))
	p.append(box(0.22, 0.12, 0.13, "jerry_d", 0.012, (0.32, y0 + (y1 - y0) * 0.62 + 0.066, zf - 0.13)))
	p.append(box(0.26, 0.09, 0.14, "bar", 0.010, (-0.28, y0 + (y1 - y0) * 0.62 + 0.051, zf - 0.13)))
	return p


WING_OPEN = 2.5      # how far the gull wing doors swing up (rad)


def canopy_wing(u):
	"""One gull wing door, hanging from its hinge at the origin (the canopy's
	top edge), its outside towards +x: the game swings it up about z."""
	w, y0, y1, length, zc = _canopy_dims(u)
	h = y1 - 0.05 - y0 - 0.012
	ln = length - 0.13
	k = CAN_LEAN * h / (y1 - y0)

	def sheet(x0, x1, top, bot, e, mat):
		o = [(top, -ln / 2 + e), (top, ln / 2 - e), (bot, ln / 2 - e), (bot, -ln / 2 + e)]
		return loft([[(x + k * (-yy / h), yy, z) for yy, z in o] for x in (x0, x1)], mat)
	p = [sheet(0.0, 0.022, 0.0, -h, 0.0, "canopy")]
	# the pressed panel, a window, the two whale-tail locks, the drip rail over the hinge
	p.append(sheet(0.021, 0.029, -0.050, -h + 0.045, 0.05, "canopy"))
	p.append(sheet(0.028, 0.0315, -0.085, -h * 0.60, 0.11, "strap"))
	p.append(sheet(0.031, 0.0335, -0.097, -h * 0.60 + 0.012, 0.122, "glass"))
	for z in (-ln * 0.30, ln * 0.30):
		x = 0.029 + k * 0.82
		p.append(box(0.010, 0.080, 0.115, "handle", 0.006, (x, -h * 0.80, z)))
		p.append(box(0.016, 0.028, 0.080, "bar", 0.005, (x + 0.008, -h * 0.80 + 0.006, z)))
	p.append(cylinder(0.013, ln, "bar_plate", 8).rot("x", math.pi / 2).move(0.004, 0, -ln / 2))
	for z in (ln / 2 - 0.06, -ln / 2 + 0.06):
		p.append(tube([(-0.012, -h * 0.10, z), (-0.012 + k * 0.45, -h * 0.55, z)], 0.0095, "bar", 7))
		p.append(tube([(-0.012 + k * 0.45, -h * 0.55, z), (-0.010 + k * 0.72, -h * 0.80, z)], 0.0050, "steel", 6))
	# inside: a fold-down table's edge
	p.append(box(0.014, h * 0.55, ln * 0.62, "steel", 0.004, (-0.012 + k * 0.5, -h * 0.50, 0.0)))
	return p


def wing_hinge(u):
	w, y0, y1, length, zc = _canopy_dims(u)
	return (w / 2 - CAN_LEAN - 0.004, y1 - 0.048, zc)


DRAWER_H = 0.30


def drawers(u):
	"""Twin drawers, carpeted, with a wing down each side and tie-down track on top."""
	w = u.tw - 0.36
	length = 1.0
	z1 = u.t1 + 0.015
	zc = z1 + length / 2
	y = u.floor
	h = DRAWER_H - 0.02
	p = [box(w, h, length, "carpet", 0.008, (0, y + h / 2, zc))]
	p.append(box(u.tw - 0.05, 0.016, 0.42, "carpet", 0.004, (0, y + h + 0.004, z1 + 0.22)))
	p.append(box(w + 0.01, 0.016, length, "carpet", 0.004, (0, y + h + 0.0045, zc)))
	for side in (1, -1):
		x = side * w / 4
		# alloy edges round each front, the carpeted face, a T-handle lock, a pull strap
		p.append(box(w / 2 - 0.012, h - 0.022, 0.010, "steel", 0.003, (x, y + h / 2, z1 - 0.002)))
		p.append(box(w / 2 - 0.034, h - 0.046, 0.010, "drawer", 0.003, (x, y + h / 2, z1 - 0.008)))
		p.append(box(0.125, 0.072, 0.008, "handle", 0.006, (x, y + h * 0.58, z1 - 0.0155)))
		p.append(box(0.088, 0.020, 0.018, "bar", 0.005, (x, y + h * 0.60, z1 - 0.026)))
		# the wing beside the wheel box
		xw = side * (w / 2 + (u.tw - w) / 4 - 0.004)
		p.append(box((u.tw - w) / 2 - 0.045, 0.10, 0.25, "carpet", 0.004, (xw, y + h - 0.056, z1 + 0.13)))
		for xx in (side * (w / 2 - 0.035), side * 0.05):
			p.append(box(0.030, 0.008, length - 0.05, "steel", 0.0, (xx, y + h + 0.015, zc)))
		for z in (z1 + 0.12, z1 + length - 0.12):
			p.append(lathe([(0.013, -0.004), (0.022, -0.004), (0.022, 0.004), (0.013, 0.004)], 10, "steel", loop=True).rot("x", math.pi / 2).move(side * (w / 2 - 0.035), y + h + 0.036, z))
	return p


def fridge(u):
	"""A dark cased chest fridge on its slide, across the tub's front left corner: fold-down handles, the
	lid's latch, the vents and the little screen."""
	w, h, d = 0.63, 0.45, 0.37
	x = u.tw / 2 - w / 2 - 0.075
	z = u.t0 - d / 2 - 0.05
	y = u.floor + 0.038
	p = []

	def tubby(y0, y1, mat, g=0.0, r=0.035, soft=0.0):
		o = rounded_rect(w + g, d + g, r, 3)
		rows = [[(x + a, y0, z + b) for a, b in o], [(x + a, y1 - soft, z + b) for a, b in o]]
		if soft > 0:
			rows.append([(x + a * (1 - soft * 1.6), y1, z + b * (1 - soft * 2.4)) for a, b in o])
		return loft(rows, mat)
	p.append(tubby(y, y + 0.045, "fridge_lid", 0.006))
	p.append(tubby(y + 0.044, y + h - 0.085, "fridge"))
	p.append(tubby(y + h - 0.086, y + h - 0.076, "strap", -0.008))
	p.append(tubby(y + h - 0.077, y + h, "fridge_lid", 0.008, soft=0.018))
	# the end the works are in: vents, the panel with its screen
	zb = z - d / 2
	p.append(box(0.215, 0.24, 0.008, "fridge_lid", 0.004, (x - 0.185, y + 0.205, zb - 0.002)))
	for i in range(6):
		p.append(box(0.165, 0.008, 0.006, "bar", 0.0, (x - 0.185, y + 0.115 + i * 0.020, zb - 0.0075)))
	p.append(box(0.085, 0.038, 0.004, "light", 0.0, (x - 0.215, y + 0.285, zb - 0.0075)))
	for i in range(3):
		p.append(box(0.016, 0.016, 0.006, "steel", 0.0, (x - 0.150 + i * 0.024, y + 0.285, zb - 0.0075)))
	p.append(box(0.055, 0.075, 0.016, "bar", 0.005, (x + 0.10, y + h - 0.090, zb - 0.006)))
	for e in (1, -1):
		xe = x + e * (w / 2)
		p.append(tube([(xe, y + h - 0.17, z - 0.085), (xe + e * 0.030, y + h - 0.18, z - 0.080), (xe + e * 0.030, y + h - 0.18, z + 0.080), (xe, y + h - 0.17, z + 0.085)], 0.0095, "steel", 7))
		p.append(box(0.006, 0.05, 0.23, "fridge_lid", 0.0, (xe + e * 0.003, y + h - 0.17, z)))
	# the slide under it, the strap over the top
	p.append(box(w + 0.05, 0.030, d + 0.03, "bar", 0.004, (x, y - 0.020, z)))
	for e in (1, -1):
		p.append(box(w + 0.06, 0.036, 0.014, "steel", 0.0, (x, y - 0.018, z + e * (d / 2 + 0.018))))
	for xx in (x - 0.02, x + 0.22):
		p.append(tube([(xx, y - 0.005, z - d / 2 - 0.014), (xx, y + h - 0.03, z - d / 2 - 0.010), (xx, y + h + 0.004, z - d / 2 + 0.03), (xx, y + h + 0.004, z + d / 2 - 0.03), (xx, y + h - 0.03, z + d / 2 + 0.010), (xx, y - 0.005, z + d / 2 + 0.014)], 0.0085, "strap", 5))
	return p


def _jerry(x, y, z, mat):
	"""A 20 L steel jerry can: two pressings welded round the middle, the X in each side, three handles, the
	cam-lock spout."""
	w, h, d = 0.165, 0.42, 0.345
	p = []
	o = [(-d / 2, 0.03), (-d / 2 + 0.03, 0.0), (d / 2 - 0.03, 0.0), (d / 2, 0.03), (d / 2, h - 0.085), (d / 2 - 0.085, h), (-d / 2 + 0.03, h), (-d / 2, h - 0.03)]
	c = (0.0, h / 2)

	def ring(xx, k):
		return [(x + xx, y + c[1] + (b - c[1]) * k, z + a * k) for a, b in o]
	p.append(loft([ring(-w / 2, 0.86), ring(-w / 2 + 0.014, 0.965), ring(-w / 2 + 0.03, 1.0), ring(w / 2 - 0.03, 1.0), ring(w / 2 - 0.014, 0.965), ring(w / 2, 0.86)], mat))
	p.append(loft([ring(-0.004, 1.022), ring(0.004, 1.022)], mat))
	for side in (1, -1):
		xs = x + side * (w / 2 + 0.001)
		for a, b in (((-0.105, 0.075), (0.105, 0.335)), ((0.105, 0.075), (-0.105, 0.335))):
			p.append(tube([(xs, y + a[1], z + a[0]), (xs, y + b[1], z + b[0])], 0.0095, mat, 5))
		p.append(tube([(xs, y + q[1], z + q[0]) for q in ((-0.125, 0.055), (0.125, 0.055), (0.125, 0.30), (0.075, 0.355), (-0.125, 0.355))], 0.006, mat, 4, closed=True))
	for k in (-1, 0, 1):
		xx = x + k * 0.050
		p.append(tube([(xx, y + h - 0.012, z - 0.125), (xx, y + h + 0.035, z - 0.105), (xx, y + h + 0.035, z + 0.035), (xx, y + h - 0.012, z + 0.055)], 0.0095, mat, 7))
	# the spout on the shoulder and its cam lever
	a = 0.785
	sp = lathe([(0.0, 0.0), (0.026, 0.0), (0.026, 0.028), (0.031, 0.030), (0.031, 0.044), (0.0, 0.048)], 12, "fridge_lid")
	p.append(sp.rot("x", a).move(x, y + h - 0.050, z + d / 2 - 0.050))
	p.append(box(0.016, 0.010, 0.085, "steel", 0.002).rot("x", a).move(x, y + h - 0.006, z + d / 2 - 0.028))
	return p


def jerrycans(u):
	cw, ch, cd = 0.165, 0.42, 0.345
	z = u.t0 - cd / 2 - 0.055
	y = u.floor + 0.012
	p = []
	x0 = -(u.tw / 2 - 0.085)
	for i, m in enumerate(("jerry", "jerry_d")):
		p += _jerry(x0 + cw / 2 + i * (cw + 0.034), y, z, m)
	x1 = x0 + 2 * cw + 0.034
	xm, w = (x0 + x1) / 2, x1 - x0 + 0.030
	# the holder: an angle iron frame, uprights, the webbing over the cans with its ratchet
	for zz in (z - cd / 2 - 0.012, z + cd / 2 + 0.012):
		p.append(box(w, 0.045, 0.006, "bar", 0.0, (xm, y + 0.014, zz)))
		p.append(box(w, 0.030, 0.006, "bar", 0.0, (xm, y + 0.20, zz)))
	for xx in (x0 - 0.014, xm, x1 + 0.014):
		p.append(box(0.006, 0.045, cd + 0.03, "bar", 0.0, (xx, y + 0.014, z)))
		for zz in (z - cd / 2 - 0.012, z + cd / 2 + 0.012):
			p.append(box(0.022, 0.215, 0.006, "bar", 0.0, (xx, y + 0.10, zz)))
	p.append(box(w + 0.02, 0.010, cd + 0.05, "bar_plate", 0.0, (xm, y - 0.006, z)))
	zs = z - 0.150
	p.append(tube([(x0 - 0.016, y + 0.05, zs), (x0 - 0.006, y + ch - 0.03, zs), (x0 + 0.02, y + ch + 0.006, zs), (x1 - 0.02, y + ch + 0.006, zs), (x1 + 0.006, y + ch - 0.03, zs), (x1 + 0.016, y + 0.05, zs)], 0.0085, "strap", 5))
	p.append(box(0.055, 0.024, 0.036, "steel", 0.004, (xm, y + ch + 0.016, zs)))
	return p


SWAG_W = 1.0   # a rolled single swag, end to end


def swag(u, roof=False):
	"""A rolled canvas swag across the back of the tub (on the tub floor: raise it
	DRAWER_H when the drawers are in); `roof`: strapped on the canopy's roof
	rails instead."""
	r = 0.155
	w = SWAG_W
	if roof:
		_, _, y1, length, zc = _canopy_dims(u)
		z = zc - 0.32
		y = y1 + 0.054 + r * 0.93
	else:
		z = u.t1 + 0.10 + r
		y = u.floor + r * 0.93
	p = []
	# the roll: not quite round, pulled in under the straps, the flap's edge down the front
	n, m = 14, 20
	rings = []
	for i in range(n + 1):
		x = -w / 2 + w * i / n
		k = 1.0 - 0.07 * math.exp(-((abs(x) - 0.27) / 0.035) ** 2) - 0.09 * max(0.0, (abs(x) - w / 2 + 0.05) / 0.05)
		row = []
		for j in range(m):
			a = 2 * math.pi * j / m
			rr = r * k * (1.0 + 0.018 * math.sin(3 * a + x * 5) + 0.012 * math.sin(7 * a + i))
			row.append((x, y + math.cos(a) * rr * 0.94, z + math.sin(a) * rr * 1.04))
		rings.append(row)
	p.append(loft(rings, "swag"))
	p.append(tube([(-w / 2 + 0.02, y + 0.075, z - r * 0.92), (-0.27, y + 0.070, z - r * 0.86), (0, y + 0.076, z - r * 0.93), (0.27, y + 0.070, z - r * 0.86), (w / 2 - 0.02, y + 0.075, z - r * 0.92)], 0.007, "swag", 5))
	for e in (1, -1):
		# the end shows the mattress rolled up in it
		sp = []
		for j in range(34):
			a = j * 0.52
			q = 0.018 + 0.0072 * j * 0.52
			sp.append((e * (w / 2 + 0.003), y + math.cos(a) * q * 0.94, z + math.sin(a) * q * 1.04))
		p.append(tube(sp, 0.0055, "canvas", 4))
		x = e * 0.27
		p.append(loft([[(x + dx, y + math.cos(2 * math.pi * k / 20) * (r * 0.945 + 0.004) * 0.945, z + math.sin(2 * math.pi * k / 20) * (r * 0.945 + 0.004) * 1.045) for k in range(20)] for dx in (-0.021, 0.021)], "strap", caps=False))
		p.append(box(0.058, 0.014, 0.040, "steel", 0.003, (x, y + r * 0.90 + 0.004, z - 0.01)))
	# the carry handle between the straps
	p.append(tube([(-0.25, y + r * 0.86, z - 0.035), (-0.12, y + r * 0.95 + 0.022, z - 0.040), (0.12, y + r * 0.95 + 0.022, z - 0.040), (0.25, y + r * 0.86, z - 0.035)], 0.0095, "strap", 6))
	return p


BUILD = {"bullbar": bullbar, "winch": winch, "spotlights": spotlights, "snorkel": snorkel, "lightbar": lightbar,
	"mudtyres": mudtyre, "roofrack": roofrack, "rooftent": rooftent, "awning": awning, "canopy": canopy,
	"drawers": drawers, "fridge": fridge, "jerrycans": jerrycans, "swag": swag}


# ------------------------------------------------------------------ main

def main():
	reset()
	tot = 0
	for ute, s in SPECS.items():
		u = Ute(s)
		for item in ITEMS:
			o = put("kit_%s_%s" % (item, ute), BUILD[item](u))
			t = tri_count([o])
			tot += t
			print("  %-22s %6d triangles" % (o.name, t))
		# extras the shop doesn't sell on their own: the mud tyres aired down
		# (and their squashed bottom, which doesn't spin), and the bull bar's
		# scuffed bash plate
		r = s["r"] + MUD_UP
		w = s["tw"] + 0.04
		for nm, pcs in (("mudtyreslow", air_down(mudtyre(u), r, 0.212, w)), ("mudtyresbulge", bulge(r, w)),
				("bullbarscrape", bullbar_scrape(u)), ("swagroof", swag(u, roof=True))):
			o = put("kit_%s_%s" % (nm, ute), pcs)
			t = tri_count([o])
			tot += t
			print("  %-22s %6d triangles" % (o.name, t))
		# the canopy's gull wing door, its origin on the hinge (the game
		# reads where that is off the node)
		o = build("kit_canopywing_%s" % ute, canopy_wing(u), PALETTE, None, at=wing_hinge(u), smooth=True, crease=38)
		tot += tri_count([o])
	print("  total %d" % tot)
	if "--shape" not in sys.argv:     # (--shape: a quick look without the paint bake)
		paint.bake(OUT.replace(".glb", "_paint.webp"), mud=0.35, scale=1.0)
	export_glb(OUT, ao=True, uv=True)
	print("wrote", OUT)


if __name__ == "__main__":
	main()
