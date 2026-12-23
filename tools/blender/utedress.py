"""What goes on the utes' skins (utebody.py): the windows, shut lines and handles all three share, and
each one's own nose and tail, drawn off photos of the real thing. For utes.py."""
import math

import bpy  # noqa: F401  (before mathutils, which it provides)
from mathutils import Vector

from kit import Piece, box, cylinder, extrude, lathe, panel, rounded_rect, sphere, tube  # noqa: F401
from utebody import UteSkin, fair


def ell(cx, cy, rx, ry, n=16, a0=0.0, a1=360.0):
	k = n if a1 - a0 >= 360 else n + 1
	return [(cx + math.cos(math.radians(a0 + (a1 - a0) * i / n)) * rx, cy + math.sin(math.radians(a0 + (a1 - a0) * i / n)) * ry) for i in range(k)]


def rect(x0, y0, x1, y1):
	return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


def spot(u, view, a, b, rad, mat, off=0.012, deep=0.012, segs=14, bevel=0.0):
	"""A round lamp lying on the skin."""
	q = u.on(view, a, b, off)
	c = cylinder(rad, deep, mat, 8 if u.lite else segs, bevel=bevel)
	if view == "F":
		c.rot("x", math.pi / 2)
	elif view == "B":
		c.rot("x", -math.pi / 2)
	u.p.append(c.move(*q))


def block(u, view, a, b, w, h, deep, mat, off=0.0, bevel=0.0, turn=0.0):
	"""A box standing on the nose or tail, w across, h tall, sticking `deep` out."""
	q = u.on(view, a, b, 0.0)
	d = 1 if view == "F" else -1
	o = panel(w, h, deep, mat, bevel)
	if turn:
		o.rot("y", turn)
	u.p.append(o.move(a, b, q.z + d * (deep / 2 + off)))


# ------------------------------------------------------------------ the three share

def dress(name, s, lite=False, mid=False):
	u = UteSkin(s, lite, mid)
	u.build()
	u.cab()
	u.seal()
	glass(u)
	doors(u)
	tub(u)
	if s.get("flare_mat"):
		for a in (u.zf, u.zr):
			u.flare(a, s["flare_w"], s["flare_out"], s["flare_mat"])
	mirrors(u)
	{"Hilux": hilux, "Ranger": ranger, "Shark": shark}[name](u, s)
	return u


def glass(u):
	s = u.s
	w = s["win"]
	y0, y1 = w["y0"], w["y1"]
	# the side: one black opening, the glass in it, the door frames between
	f0, f1 = u.edge(y0)[0] - w["a"], u.edge(y1)[0] - w["a_top"]
	b0, b1 = w["rear"]
	rise = w.get("rise", 0.0)                  # (the sill climbs to the back)
	nose = (f0, y0 + w.get("lift", 0.02))
	dlo = [nose, (f1, y1), ((f1 + b1) / 2, y1 + 0.012), (b1, y1 - 0.01), (b0, y0 + rise + 0.03), (b0 + 0.03, y0 + rise)]
	u.decal("L", dlo, "trim", 0.006, r=0.03, both=True)
	pz = w["b"]

	def yb(z):
		return y0 + rise * max(0.0, min(1.0, (f0 - z) / (f0 - b0))) + 0.016
	fa = (nose[0] - 0.10, yb(nose[0]) + 0.01)
	k = 0.045
	front = [(nose[0] - 0.065, nose[1] + 0.012), (f1 - 0.045, y1 - 0.02), (pz + k, y1 - 0.012), (pz + k, yb(pz)), (fa[0], fa[1] - 0.008)]
	u.decal("L", front, "glass", 0.011, r=0.02, both=True)
	rear = [(pz - k, y1 - 0.012), (b1 + 0.035, y1 - 0.026), (b0 + 0.045, y0 + rise + 0.045), (b0 + 0.06, yb(b0)), (pz - k, yb(pz))]
	u.decal("L", rear, "glass", 0.011, r=0.02, both=True)
	if not u.lite:
		# a light patch across each window (the sky in it), the quarter bar in the front
		u.decal("L", [(pz + 0.24, y1 - 0.04), (pz + 0.14, y1 - 0.04), (pz + 0.22, yb(pz) + 0.03), (pz + 0.32, yb(pz) + 0.03)], "glass_hi", 0.0135, both=True)
		u.decal("L", [(pz - 0.40, y1 - 0.05), (pz - 0.48, y1 - 0.05), (pz - 0.60, yb(pz) + 0.05), (pz - 0.52, yb(pz) + 0.05)], "glass_hi", 0.0135, both=True)
	if w.get("chrome"):
		pts = [(nose[0] - 0.02, y0 + 0.004)] + [(z, y0 + rise * (f0 - z) / (f0 - b0) - 0.004) for z in (0.55, 0.0, -0.5)] + [(b0 + 0.02, y0 + rise - 0.002)]
		u.bead("L", pts, 0.007, w["chrome"], 0.006, both=True)
	# the windscreen: black round its edge, wipers along the bottom
	c = s["cab"]
	# (clear of the bonnet's crown, or its middle lands on the bonnet instead of the glass)
	crown = max(u.on("T", 0.0, s["cowl_z"] + 0.03 + 0.06 * k).y for k in range(12))
	yw0, yw1 = max(w["wy0"], crown + 0.008), u.cab_y[1] - 0.012
	wb, wt = w["ww"]
	scr = [(-wb, yw0 + 0.03), (0, yw0), (wb, yw0 + 0.03), (wt, yw1), (0, yw1 + 0.012), (-wt, yw1)]
	u.decal("F", scr, "trim", 0.005, r=0.05)
	u.decal("F", [(-wb + 0.045, yw0 + 0.075), (0, yw0 + 0.05), (wb - 0.045, yw0 + 0.075), (wt - 0.03, yw1 - 0.03), (0, yw1 - 0.02), (-wt + 0.03, yw1 - 0.03)], "glass", 0.010, r=0.05)
	if not u.lite:
		u.decal("F", [(0.30, yw0 + 0.09), (0.50, yw0 + 0.10), (0.30, yw1 - 0.05), (0.12, yw1 - 0.05)], "glass_hi", 0.0125)
		for a, b in (((0.42, yw0 + 0.04), (-0.12, yw0 + 0.065)), ((-0.18, yw0 + 0.035), (-0.66, yw0 + 0.095))):
			u.bead("F", [a, b], 0.008, "trim", 0.018, segs=4)
		block(u, "F", 0, yw1 - 0.065, 0.15, 0.07, 0.01, "trim", 0.006)
	# the back window and the high stop lamp
	by0, by1 = w["y0"] + 0.06, y1 - 0.02
	bw = c["half"][0][1] - 0.17
	u.decal("B", [(-bw, by0), (bw, by0), (bw - 0.10, by1), (-bw + 0.10, by1)], "trim", 0.005, r=0.04)
	u.decal("B", [(-bw + 0.03, by0 + 0.03), (bw - 0.03, by0 + 0.03), (bw - 0.125, by1 - 0.03), (-bw + 0.125, by1 - 0.03)], "glass", 0.010, r=0.035)
	u.decal("B", rect(-0.13, y1 + 0.02, 0.13, y1 + 0.045), "tail", 0.008)


def doors(u):
	s = u.s
	d = s["doors"]
	w = s["win"]
	y0 = u.sill(0) + 0.035
	sh = lambda z: u.shoulder(z)
	a, b, c = d["front"], w["b"], d["rear"]
	g = 0.0045
	# front door: down from the mirror corner, along the sill, up the B pillar; rear door round the arch
	arch = [(u.zr + math.sin(math.radians(t)) * (u.R + d["arch"]), u.r + math.cos(math.radians(t)) * (u.R + d["arch"])) for t in range(80, 14, -8 if not u.lite else -24)]
	arch = [q for q in arch if q[1] > y0 + 0.03 and q[0] > c]
	u.bead("L", [(a, sh(a) - 0.03), (a - 0.015, 0.85), (a - 0.02, y0 + 0.06), (a - 0.06, y0), (b + 0.05, y0), (b, y0 + 0.03), (b, sh(b) - 0.01)], g, "trim", -0.002, both=True, segs=4)
	if u.lite:
		u.bead("L", [(c, 0.95), (c, sh(c) - 0.01)], g, "trim", -0.002, both=True, segs=4)
	else:
		u.bead("L", [(b, y0 + 0.03), (b - 0.05, y0), (max(arch[0][0] + 0.04, u.zr + u.R + 0.03) if arch else c, y0)] + arch + [(c, arch[-1][1] + 0.06 if arch else 0.9), (c, sh(c) - 0.01)], g, "trim", -0.002, both=True, segs=4)
	for z in (b + d["hz"], c + d["hz"] + 0.02):
		y = d["hy"]
		for v in ("L", "R"):
			if not u.lite:
				u.decal(v, [(z + q[0], y + q[1]) for q in rounded_rect(0.15, 0.062, 0.028)], "trim" if d["handle"] != "trim" else "grille", 0.002)
			q0, q1, q2 = u.on(v, z + 0.095, y + 0.004, 0.004), u.on(v, z, y + 0.006, 0.034), u.on(v, z - 0.095, y + 0.004, 0.004)
			u.p.append(tube([q0, u.on(v, z + 0.07, y + 0.005, 0.028), q1, u.on(v, z - 0.07, y + 0.005, 0.028), q2], 0.013, d["handle"], 4 if u.lite else 7))
	# side steps on brackets, mudflaps
	z0, z1 = u.zf - u.R - 0.06, u.zr + u.R + 0.05
	ys = s["sill"][1][1] - 0.075
	for side in (1, -1):
		x = side * (s["hw"] - 0.015)
		st = panel(0.17, 0.045, z0 - z1, s["step"], 0.016)
		u.p.append(st.move(x, ys, (z0 + z1) / 2))
		if not u.lite:
			u.p.append(box(0.10, 0.006, z0 - z1 - 0.16, "grille", at=(x + side * 0.015, ys + 0.024, (z0 + z1) / 2)))
			for z in (z0 - 0.25, (z0 + z1) / 2, z1 + 0.25):
				u.p.append(box(0.16, 0.03, 0.05, "chassis", at=(x - side * 0.13, ys - 0.004, z)))
			for a2 in (u.zf, u.zr):
				u.p.append(panel(0.26, 0.24, 0.012, "liner", 0.004).rot("x", 0.10).move(side * (s["track"] / 2 + 0.02), u.r + 0.06, a2 - u.R + 0.005))


def tub(u):
	s = u.s
	zc = s["back_z"] - 0.035
	# the gap between the cab and the tub, black caps on the rails, the fuel flap
	u.bead("L", [(zc, u.sill(zc) + 0.02), (zc, u.shoulder(zc) + 0.004)], 0.008, "liner", 0.0, both=True, segs=4)
	for side in (1, -1):
		pts = []
		for i in range(7):
			z = zc - 0.05 + (u.tz + 0.06 - zc + 0.05) * i / 6
			pts.append((side * (u.section(z)[-1 - len(s["dome"]) if not u.lite else -4][0] - 0.04), u.shoulder(z) + 0.014, z))
		cap = Piece("trim")
		rows = [[cap.bm.verts.new((x + dx, y + dy, z)) for dx, dy in ((-0.046, -0.012), (-0.040, 0.006), (0.040, 0.006), (0.046, -0.014))] for x, y, z in pts]
		for a, b in zip(rows, rows[1:]):
			for k in range(3):
				cap.bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
		u.p.append(cap)
	# the tray's liner
	w = u.half(u.zr) - 0.10
	z0, z1 = zc - 0.05, u.tz + 0.06
	u.p.append(box(2 * w, 0.012, z0 - z1, "liner", at=(0, s["floor"] + 0.008, (z0 + z1) / 2)))
	if not u.lite:
		for i in range(-5, 6):
			u.p.append(box(0.05, 0.01, z0 - z1 - 0.08, "liner", at=(i * w / 5.6, s["floor"] + 0.018, (z0 + z1) / 2)))
		for side in (1, -1):
			# the wheel boxes, and the tie-down eyes
			arc = [(u.zr + math.cos(math.radians(t)) * 0.44, s["floor"] - 0.12 + math.sin(math.radians(t)) * 0.30) for t in range(20, 161, 14)]
			u.p.append(extrude(arc, min(side * w, side * (w - 0.17)), max(side * w, side * (w - 0.17)), "liner"))
	f = s.get("fuel")
	if f:
		u.bead("L", rounded_rect(0.17, 0.17, 0.035, 2, f[0], f[1]), 0.0035, "trim", -0.001, closed=True, segs=4)
	# the tailgate's shut lines, its handle
	gx = s["gate"]
	y0, y1 = 0.71, u.shoulder(u.tz) - 0.015
	u.bead("B", [(-gx, y1), (-gx, y0), (gx, y0), (gx, y1)], 0.005, "trim", -0.002, segs=4)
	yh = y1 - s.get("gate_handle", 0.10)
	block(u, "B", 0, yh, 0.25, 0.085, 0.014, "grille", 0.0, 0.004)
	block(u, "B", 0, yh + 0.015, 0.20, 0.035, 0.03, s["doors"]["handle"], 0.004, 0.008)


def mirrors(u):
	s = u.s
	m = s["mirror"]
	for side in (1, -1):
		q = u.on("L" if side > 0 else "R", m["z"], m["y"] - 0.045, 0.0)
		x = abs(q.x)
		u.p.append(panel(0.13, 0.035, 0.07, "trim", 0.010).move(side * (x + 0.045), m["y"] - 0.05, m["z"]))
		h = lathe([(0.0, -0.5), (0.36, -0.46), (0.48, -0.30), (0.5, 0.0), (0.47, 0.32), (0.34, 0.47), (0.0, 0.5)], 8 if u.lite else 16, m["mat"])
		h.warp(lambda v: (v.x * m["w"], v.y * m["h"], (v.z if v.z > 0 else v.z * 0.35) * m["d"]))
		u.p.append(h.move(side * (x + 0.075 + m["w"] / 2), m["y"] + 0.045, m["z"]))
		u.p.append(box(m["w"] * 0.86, m["h"] * 0.80, 0.008, "glass", at=(side * (x + 0.075 + m["w"] / 2), m["y"] + 0.045, m["z"] - m["d"] * 0.172)))
		if not u.lite:
			u.p.append(box(m["w"] * 0.92, 0.022, m["d"] * 0.7, "trim", at=(side * (x + 0.075 + m["w"] / 2), m["y"] + 0.045 - m["h"] * 0.46, m["z"] + 0.01)))
			u.p.append(box(0.05, 0.014, 0.05, "amber", at=(side * (x + 0.07 + m["w"] * 0.86), m["y"] + 0.03, m["z"] + m["d"] * 0.33)))


def plate(u, view, y, off=0.012):
	block(u, view, 0, y, 0.385, 0.145, 0.012, "trim", off)
	block(u, view, 0, y, 0.372, 0.134, 0.004, "plate", off + 0.012)
	if not u.lite:
		# (the characters, a dark bar each: too small to read, right to look at)
		q = u.on(view, 0, y, 0).z + (1 if view == "F" else -1) * (off + 0.0175)
		for i, x in enumerate((-0.135, -0.085, -0.035, 0.035, 0.085, 0.135)):
			u.p.append(box(0.026, 0.070, 0.002, "ford_blue", at=(x, y - 0.006, q)))


def towbar(u, y=0.47):
	z = u.tz - 0.05
	u.p.append(panel(0.075, 0.075, 0.24, "chassis", 0.006).move(0, y, z + 0.02))
	if not u.lite:
		u.p.append(panel(0.06, 0.03, 0.16, "chassis", 0.004).move(0, y - 0.02, z - 0.15))
		u.p.append(cylinder(0.014, 0.05, "rim", 10, at=(0, y - 0.01, z - 0.20)))
		u.p.append(sphere(0.025, "rim", 12, 8, at=(0, y + 0.055, z - 0.20)))


def mesh_grille(u, poly, y0, y1, w, dx=0.085, dy=0.045, mat="trim"):
	"""Rows of short bars, brick fashion: a honeycomb grille from a few steps away."""
	if u.lite:
		return
	r = 0
	y = y0
	while y < y1:
		half = w(y)
		x = -half + (dx / 2 if r % 2 else 0)
		while x < half:
			a, b = max(-half, x - dx * 0.36), min(half, x + dx * 0.36)
			if b - a > 0.02:
				u.decal("F", rect(a, y - dy * 0.17, b, y + dy * 0.17), mat, 0.012, cut=1.0)
			x += dx
		y += dy
		r += 1


# ------------------------------------------------------------------ Hilux SR5 (2018)

def hilux(u, s):
	F, B = "F", "B"
	# the grille: a big six-sided chrome surround, black mesh in it, a gloss strip under the bonnet's lip
	g = [(-0.30, 1.045), (0.30, 1.045), (0.455, 1.035), (0.50, 0.965), (0.415, 0.775), (0.33, 0.755), (-0.33, 0.755), (-0.415, 0.775), (-0.50, 0.965), (-0.455, 1.035)]
	u.decal(F, g, "grille", 0.009)
	gi = [(x * 0.88, 0.90 + (y - 0.90) * 0.80) for x, y in g]
	for k in range(5):
		y = 0.80 + k * 0.046
		w = 0.355 + (y - 0.80) * 0.36
		u.bead(F, [(-w, y), (w, y)], 0.011, "trim", 0.012, segs=4)
	u.bead(F, [(-0.44, 1.012), (-0.485, 0.958), (-0.405, 0.785), (-0.33, 0.768), (0.33, 0.768), (0.405, 0.785), (0.485, 0.958), (0.44, 1.012)], 0.021, "chrome", 0.010, segs=6)
	u.bead(F, [(-0.44, 1.012), (0, 1.022), (0.44, 1.012)], 0.012, "chrome", 0.010, segs=5)
	# the badge: three ovals
	for e in () if u.lite else (ell(0, 0.90, 0.092, 0.062, 20), ell(0, 0.901, 0.024, 0.056), ell(0, 0.930, 0.058, 0.022)):
		u.bead(F, e, 0.0065, "badge", 0.030, closed=True, segs=5, step=0.03)
	u.decal(F, ell(0, 0.90, 0.090, 0.060), "badge" if u.lite else "grille", 0.022, cut=0.9)
	# headlamps: swept back from the grille round into the guard, a projector, a lit strip along the top
	lamp = [(0.505, 0.925), (0.52, 1.005), (0.62, 1.03), (0.76, 1.065), (0.90, 1.105), (0.915, 1.06), (0.88, 0.965), (0.80, 0.905), (0.62, 0.885), (0.53, 0.895)]
	u.decal(F, lamp, "lamp_in", 0.009, r=0.015, both=True)
	u.bead(F, [(0.52, 0.99), (0.62, 1.012), (0.76, 1.045), (0.895, 1.088)], 0.009, "drl", 0.010, segs=5, both=True)
	u.bead(F, [(0.53, 0.905), (0.62, 0.896), (0.79, 0.915), (0.865, 0.965)], 0.007, "chrome", 0.009, segs=5, both=True)
	for x in (1, -1):
		spot(u, F, x * 0.70, 0.965, 0.046, "chrome", 0.0, 0.016)
		spot(u, F, x * 0.70, 0.965, 0.036, "light", 0.012, 0.012)
		u.decal(F, [(x * 0.77, 0.955), (x * 0.845, 0.985), (x * 0.86, 1.035), (x * 0.785, 1.015)], "light", 0.014)
		u.decal(F, [(x * 0.565, 0.925), (x * 0.63, 0.92), (x * 0.63, 0.985), (x * 0.565, 0.97)], "light", 0.014)
	lamp_wrap(u, [(-0.06, 1.045), (0.10, 1.085), (0.30, 1.125), (0.17, 1.03), (0.06, 0.95), (-0.06, 0.93)], "lamp_in", 0.010)
	# the bumper: a black mouth, the fogs in their arrow-shaped pockets with a chrome edge, a silver lip
	m = [(-0.60, 0.735), (0.60, 0.735), (0.555, 0.655), (0.46, 0.585), (-0.46, 0.585), (-0.555, 0.655)]
	u.decal(F, m, "grille", 0.009, r=0.02)
	for y in (0.62, 0.66, 0.70):
		u.bead(F, [(-0.44 - (y - 0.60), y), (0.44 + (y - 0.60), y)], 0.007, "trim", 0.008, segs=4)
	fog = [(0.655, 0.695), (0.74, 0.79), (0.845, 0.805), (0.84, 0.60), (0.765, 0.585), (0.75, 0.655)]
	u.decal(F, fog, "trim", 0.009, r=0.012, both=True)
	u.bead(F, [(0.745, 0.775), (0.832, 0.79), (0.826, 0.615), (0.775, 0.60)], 0.008, "chrome", 0.009, segs=5, both=True)
	for x in (1, -1):
		spot(u, F, x * 0.785, 0.71, 0.032, "light", 0.006, 0.014)
	u.decal(F, [(-0.62, 0.545), (0.62, 0.545), (0.70, 0.505), (0.52, 0.47), (-0.52, 0.47), (-0.70, 0.505)], "skid", 0.010, r=0.02, skirt=0.02)
	plate(u, F, 0.655)
	# HILUX on the front doors, bonnet creases
	if not u.lite:
		u.bead("L", [(s["doors"]["front"] - 0.05, 1.045), (s["doors"]["front"] - 0.22, 1.045)], 0.009, "chrome", 0.0, both=True, segs=4)
	# the tail: tall lamps on the corners, wrapped round the sides, a chrome step bumper
	corner_lamp(u, 0.755, 0.80, 1.20, 0.17, "tail")
	u.decal(B, [(0.775, 0.955), (0.775, 1.03), (0.885, 1.03), (0.885, 0.955)], "light", 0.018, both=True)
	u.decal(B, [(0.775, 0.885), (0.775, 0.94), (0.885, 0.94), (0.885, 0.885)], "amber", 0.018, both=True)
	u.decal(B, [(0.775, 1.06), (0.775, 1.075), (0.885, 1.075), (0.885, 1.06)], "tail_hi", 0.018, both=True)
	u.decal(B, [(0.775, 1.14), (0.775, 1.155), (0.885, 1.155), (0.885, 1.14)], "tail_hi", 0.018, both=True)
	step_bumper(u, "chrome")
	u.bead(B, [(-0.30, 0.93), (0.30, 0.93)], 0.010, "chrome", 0.0, segs=4)
	towbar(u)


def corner_lamp(u, x0, y0, y1, wrap, mat, off=0.013):
	"""A tail lamp on the corner: across the back from x0 and round the side `wrap` far."""
	xe = u.half(u.tz) - 0.03
	z = max(u.on("B", xe, y).z for y in (y0, (y0 + y1) / 2, y1 - 0.03)) + 0.012      # (behind the corner, where the side starts)
	u.decal("B", [(x0, y0), (xe, y0), (xe, y1 - 0.03), (x0, y1 - 0.03)], mat, off, r=0.012, both=True, cut=0.06)
	u.decal("L", [(z, y0), (z + wrap * 0.75, y0 + 0.02), (z + wrap, y1 - 0.07), (z + wrap * 0.9, y1 - 0.03), (z, y1 - 0.03)], mat, off, r=0.010, both=True, cut=0.05)
	for x in (1, -1):
		# (round the corner itself)
		rows = [(u.on("L" if x > 0 else "R", z + 0.004, y, off), u.on("B", x * (xe - 0.004), y, off)) for y in (y0, (y0 + y1) / 2, y1 - 0.03)]
		for (a, b), (c, d) in zip(rows, rows[1:]):
			p = Piece(mat)
			vs = [p.bm.verts.new(q) for q in (a, b, d, c)]
			f = p.bm.faces.new(vs)
			f.normal_update()
			if f.normal.x * x < 0:
				f.normal_flip()
			p.wound = True
			u.p.append(p)


def lamp_wrap(u, pts, mat, off=0.009):
	"""The part of a headlamp that runs round onto the guard, drawn in the side view as (back from the nose's corner, y)."""
	z = u.on("F", u.half(u.nz), 0.95).z
	u.decal("L", [(z - a, y) for a, y in pts], mat, off, r=0.01, both=True, cut=0.05)


def step_bumper(u, mat, y=0.60, pad="trim"):
	"""The rear bumper: corners you can stand on, a dropped middle with the plate."""
	s = u.s
	w = s["hw"] - 0.03
	z = u.tz - 0.075
	sec = [(0.085, 0.075), (-0.06, 0.085), (-0.085, 0.05), (-0.075, -0.06), (0.0, -0.085), (0.085, -0.075)]
	for side in (1, -1):
		a, b = side * 0.27, side * w
		e = extrude([(z + q[0], y + q[1]) for q in sec], min(a, b), max(a, b), mat)
		e.warp(lambda v: (v.x, v.y, v.z + 0.10 * max(0.0, (abs(v.x) - w + 0.12) / 0.12) ** 2))
		u.p.append(e)
		u.p.append(box(abs(b - a) - 0.12, 0.008, 0.12, pad, at=((a + b) / 2 - side * 0.03, y + 0.082, z + 0.005)))
	u.p.append(extrude([(z + q[0] * 0.8 + 0.02, y - 0.05 + q[1] * 0.75) for q in sec], -0.275, 0.275, mat))
	u.p.append(box(0.5, 0.01, 0.12, pad, at=(0, y + 0.012, z + 0.01)))
	q = z - 0.056
	u.p.append(box(0.385, 0.115, 0.010, "trim", at=(0, y - 0.05, q)))
	u.p.append(box(0.372, 0.105, 0.012, "plate", at=(0, y - 0.05, q - 0.002)))


# ------------------------------------------------------------------ Ranger XLT (P703, 2022 on)

def ranger(u, s):
	F, B = "F", "B"
	# the grille: a tall rounded panel, dashes in it, and the twin chrome bar that runs out into the lamps
	g = [(-0.55, 1.115), (0.55, 1.115), (0.565, 1.03), (0.55, 0.88), (0.49, 0.795), (-0.49, 0.795), (-0.55, 0.88), (-0.565, 1.03)]
	u.decal(F, g, "grille", 0.009, r=0.03)
	for ys in ((1.050, 1.085), (0.835, 0.870, 0.905)):
		for j, y in enumerate(ys):
			n = 9
			for i in range(-n, n + 1):
				x = (i + (0.5 if j % 2 else 0)) * 0.054
				if abs(x) < 0.50 and not u.lite and not u.mid:
					u.bead(F, [(x - 0.013, y), (x + 0.013, y)], 0.0045, "chrome", 0.013, segs=4)
	u.bead(F, [(-0.52, 1.105), (-0.3, 1.112), (0.3, 1.112), (0.52, 1.105)], 0.008, "chrome", 0.011, segs=5)
	for y in (0.952, 1.010):
		u.bead(F, [(-0.60, y), (0.60, y)], 0.017, "chrome", 0.014, segs=6)
	u.decal(F, [(-0.57, 0.968), (0.57, 0.968), (0.57, 0.994), (-0.57, 0.994)], "trim", 0.018)
	# the blue oval
	u.decal(F, ell(0, 0.981, 0.118, 0.052, 20), "badge", 0.034, skirt=0.03, cut=0.9)
	u.decal(F, ell(0, 0.981, 0.108, 0.044, 20), "ford_blue", 0.038, cut=0.9)
	if not u.lite:
		u.bead(F, [(-0.06, 0.972), (-0.03, 0.992), (0.0, 0.972), (0.03, 0.990), (0.06, 0.976)], 0.0045, "badge", 0.040, segs=4, step=0.02)
	# the lamps: a big C each side, lit round its outside, the chrome bar's black clamp in its middle
	lamp = [(0.585, 1.115), (0.80, 1.135), (0.915, 1.13), (0.935, 1.05), (0.930, 0.86), (0.90, 0.785), (0.72, 0.775), (0.70, 0.85), (0.60, 0.885)]
	u.decal(F, lamp, "lamp_in", 0.009, r=0.02, both=True)
	u.bead(F, [(0.62, 1.098), (0.78, 1.113), (0.880, 1.108), (0.902, 1.05), (0.900, 0.87), (0.875, 0.805), (0.745, 0.795)], 0.012, "drl", 0.014, segs=5, both=True)
	for x in (1, -1):
		u.decal(F, [(x * 0.80, 1.075), (x * 0.875, 1.075), (x * 0.875, 0.975), (x * 0.80, 0.975)], "light", 0.014, r=0.012)
		u.decal(F, [(x * 0.80, 0.95), (x * 0.875, 0.95), (x * 0.868, 0.845), (x * 0.80, 0.835)], "light", 0.014, r=0.012)
		u.decal(F, [(x * 0.635, 1.075), (x * 0.76, 1.085), (x * 0.76, 1.055), (x * 0.635, 1.045)], "amber", 0.014)
		u.decal(F, [(x * 0.58, 1.035), (x * 0.745, 1.035), (x * 0.765, 0.98), (x * 0.745, 0.925), (x * 0.58, 0.925)], "grille", 0.020, r=0.02, skirt=0.01)
		u.bead(F, [(x * 0.58, 1.028), (x * 0.742, 1.028), (x * 0.758, 0.98), (x * 0.742, 0.932), (x * 0.58, 0.932)], 0.010, "chrome", 0.022, segs=5)
	lamp_wrap(u, [(-0.03, 1.10), (0.11, 1.09), (0.13, 1.04), (0.09, 0.90), (0.03, 0.80), (-0.03, 0.80)], "lamp_in")
	# the bumper: a slot of an intake, fogs in black frames, a black chin
	u.decal(F, [(-0.50, 0.665), (0.50, 0.665), (0.475, 0.555), (-0.475, 0.555)], "trim", 0.009, r=0.015)
	for y in (0.585, 0.610, 0.635):
		u.bead(F, [(-0.36, y), (0.36, y)], 0.006, "grille", 0.012, segs=4)
	u.decal(F, [(0.665, 0.665), (0.865, 0.675), (0.875, 0.60), (0.845, 0.555), (0.675, 0.555)], "trim", 0.010, r=0.02, both=True)
	u.bead(F, [(0.715, 0.645), (0.845, 0.650), (0.850, 0.60), (0.83, 0.580), (0.715, 0.580)], 0.005, "chrome", 0.013, closed=True, segs=4, both=True)
	for x in (1, -1):
		spot(u, F, x * 0.785, 0.614, 0.027, "light", 0.010, 0.012)
	u.decal(F, [(-0.93, 0.505), (0.93, 0.505), (0.90, 0.455), (0.55, 0.435), (-0.55, 0.435), (-0.90, 0.455)], "trim", 0.012, skirt=0.03)
	plate(u, F, 0.735)
	# the vent behind the front arch
	z = s["doors"]["front"] + 0.045
	u.decal("L", [(z + 0.05, 1.145), (z + 0.005, 1.15), (z - 0.005, 0.955), (z + 0.018, 0.925), (z + 0.045, 1.0)], "grille", 0.007, r=0.01, both=True)
	u.bead("L", [(z + 0.05, 1.145), (z + 0.045, 1.0), (z + 0.018, 0.925)], 0.005, "chrome", 0.008, both=True, segs=4)
	# the tail: tall lamps with their own C, RANGER pressed across the gate, a black bumper
	corner_lamp(u, 0.775, 0.80, 1.235, 0.15, "tail")
	u.bead(B, [(0.80, 1.165), (0.895, 1.17), (0.900, 0.86), (0.80, 0.855)], 0.010, "tail_hi", 0.018, segs=4, both=True)
	u.decal(B, [(0.80, 0.985), (0.875, 0.985), (0.875, 1.055), (0.80, 1.055)], "light", 0.019, both=True)
	letters(u, "RANGER", 0.90, 0.115, 0.098, "trim")
	step_bumper(u, "trim", pad="grille")
	towbar(u)


STROKES = {        # block capitals, as strokes in a unit box
	"R": [[(0, 0), (0, 1), (0.85, 1), (1, 0.8), (0.85, 0.52), (0, 0.52)], [(0.5, 0.52), (1, 0)]],
	"A": [[(0, 0), (0.5, 1), (1, 0)], [(0.2, 0.33), (0.8, 0.33)]],
	"N": [[(0, 0), (0, 1), (1, 0), (1, 1)]],
	"G": [[(1, 0.85), (0.8, 1), (0.15, 1), (0, 0.8), (0, 0.2), (0.15, 0), (1, 0), (1, 0.48), (0.55, 0.48)]],
	"E": [[(1, 1), (0, 1), (0, 0), (1, 0)], [(0, 0.5), (0.85, 0.5)]],
	"B": [[(0, 0), (0, 1), (0.85, 1), (1, 0.8), (0.85, 0.52), (0, 0.52)], [(0.85, 0.52), (1, 0.28), (0.85, 0), (0, 0)]],
	"Y": [[(0, 1), (0.5, 0.5), (1, 1)], [(0.5, 0.5), (0.5, 0)]],
	"D": [[(0, 0), (0, 1), (0.75, 1), (1, 0.75), (1, 0.25), (0.75, 0), (0, 0)]],
}


def letters(u, word, y, h, w, mat, view="B", gap=0.055, rad=0.009, off=0.004):
	"""A name pressed across the tailgate or the grille."""
	if u.lite:
		return
	run = len(word) * w + (len(word) - 1) * gap
	for i, ch in enumerate(word):
		x0 = -run / 2 + i * (w + gap)
		for st in STROKES[ch]:
			pts = [(x0 + a * w, y + b * h) for a, b in st]
			if view == "B":
				pts = [(-a, b) for a, b in pts]
			u.bead(view, pts, rad, mat, off, segs=4)


# ------------------------------------------------------------------ BYD Shark 6 (2024 on)

def shark(u, s):
	F, B = "F", "B"
	# the face: a gloss black panel from lamp to lamp, BYD across it, a light bar over the top that turns
	# down round the lamps at its ends
	g = [(-0.66, 1.10), (0.66, 1.10), (0.64, 0.86), (0.56, 0.74), (-0.56, 0.74), (-0.64, 0.86)]
	u.decal(F, g, "grille", 0.009, r=0.025)
	for k in range(4):
		y = 0.785 + k * 0.045
		u.bead(F, [(-0.50 - k * 0.02, y), (0.50 + k * 0.02, y)], 0.007, "trim", 0.012, segs=4)
	letters(u, "BYD", 0.985, 0.075, 0.115, "badge", "F", gap=0.075, rad=0.011, off=0.016)
	lamp = [(0.66, 1.105), (0.92, 1.105), (0.945, 1.03), (0.935, 0.90), (0.87, 0.835), (0.68, 0.835), (0.65, 0.88)]
	u.decal(F, lamp, "lamp_in", 0.009, r=0.02, both=True)
	u.bead(F, [(-0.90, 1.118), (-0.45, 1.128), (0.45, 1.128), (0.90, 1.118)], 0.013, "drl", 0.012, segs=5)
	u.bead(F, [(0.90, 1.112), (0.925, 1.03), (0.915, 0.91), (0.86, 0.855), (0.76, 0.850)], 0.012, "drl", 0.014, segs=5, both=True)
	for x in (1, -1):
		for y in (1.04, 0.945):
			u.decal(F, [(x * 0.70, y + 0.032), (x * 0.865, y + 0.032), (x * 0.855, y - 0.032), (x * 0.70, y - 0.032)], "light", 0.014, r=0.01)
	lamp_wrap(u, [(-0.03, 1.09), (0.10, 1.09), (0.12, 1.02), (0.08, 0.92), (-0.03, 0.88)], "lamp_in")
	# the bumper: black across the bottom, air slots at its ends, a silver skid plate with its hooks
	u.decal(F, [(-0.93, 0.70), (-0.62, 0.68), (0.62, 0.68), (0.93, 0.70), (0.93, 0.47), (0.60, 0.45), (-0.60, 0.45), (-0.93, 0.47)], "trim", 0.011, r=0.02)
	u.decal(F, [(-0.52, 0.66), (0.52, 0.66), (0.47, 0.585), (-0.47, 0.585)], "grille", 0.015, r=0.015)
	u.decal(F, [(-0.56, 0.555), (0.56, 0.555), (0.47, 0.455), (-0.47, 0.455)], "skid", 0.020, r=0.02, skirt=0.02)
	for x in (1, -1):
		u.decal(F, [(x * 0.80, 0.665), (x * 0.88, 0.665), (x * 0.87, 0.53), (x * 0.80, 0.53)], "grille", 0.015, r=0.012)
		block(u, F, x * 0.36, 0.525, 0.05, 0.05, 0.05, "hook", 0.0, 0.008)
	plate(u, F, 0.625, 0.016)
	# black cladding along the doors
	z0, z1 = u.zf - u.R - 0.05, u.zr + u.R + 0.05
	u.decal("L", [(z0, 0.50), (z0, 0.66), (z1, 0.68), (z1, 0.50)], "trim", 0.010, r=0.01, both=True)
	# the tail: a light bar right across, lamps down the corners, BYD in the gate
	corner_lamp(u, 0.80, 0.86, 1.245, 0.12, "tail")
	u.decal(B, [(-0.80, 1.215), (0.80, 1.215), (0.80, 1.165), (-0.80, 1.165)], "tail", 0.010)
	u.bead(B, [(-0.88, 1.19), (0.88, 1.19)], 0.007, "tail_hi", 0.014, segs=4)
	u.bead(B, [(0.905, 1.17), (0.905, 0.89), (0.83, 0.885)], 0.009, "tail_hi", 0.019, segs=4, both=True)
	u.decal(B, [(0.825, 0.96), (0.88, 0.96), (0.88, 1.06), (0.825, 1.06)], "light", 0.019, both=True)
	letters(u, "BYD", 0.755, 0.095, 0.15, "trim", gap=0.09)
	step_bumper(u, "trim", pad="grille")
	towbar(u)
