"""The pump line's gear and the pokers, for props.py: the wedge clamp, a pipe,
the hammer, the parts racking, slings, the drive unit and the engine poker.

Real sizes first (a DN125 line: pipe 133 mm across, flange 148, clamp 195),
then LINE bigger all round so a joint still reads from across the site on a TV.
"""
import math
import random

from kit import arc_points, box, cylinder, extrude, lathe, panel, plate, sphere, torus, tube

LINE = 1.65                       # how much bigger than life the line is drawn
PIPE_R, FLANGE_R = 0.0665, 0.074  # real, m
RING_IN, RING_OUT, RING_W = 0.0745, 0.0975, 0.064
HINGE = RING_OUT + 0.017          # the hinge pin's distance from the pipe's middle
HALF_PI = math.pi / 2


def rod(r, h, mat, segs=8, bevel=0.0):
	"""A cylinder centred on the origin (kit's sits on y = 0), still upright."""
	return cylinder(r, h, mat, segs, bevel=bevel).move(0, -h / 2, 0)


def skin(fn, nu, nv, t, mat):
	"""Sheet metal: a grid of points fn(u, v) given the thickness t, closed all round."""
	p = box(1, 1, 1, mat)
	p.bm.clear()
	bm = p.bm
	from mathutils import Vector
	g = [[Vector(fn(i / nu, j / nv)) for j in range(nv + 1)] for i in range(nu + 1)]

	def normal(i, j):
		a = g[min(i + 1, nu)][j] - g[max(i - 1, 0)][j]
		b = g[i][min(j + 1, nv)] - g[i][max(j - 1, 0)]
		n = a.cross(b)
		return n.normalized() if n.length > 1e-9 else Vector((0, 1, 0))
	top = [[bm.verts.new(g[i][j] + normal(i, j) * t / 2) for j in range(nv + 1)] for i in range(nu + 1)]
	low = [[bm.verts.new(g[i][j] - normal(i, j) * t / 2) for j in range(nv + 1)] for i in range(nu + 1)]
	for i in range(nu):
		for j in range(nv):
			bm.faces.new((top[i][j], top[i + 1][j], top[i + 1][j + 1], top[i][j + 1]))
			bm.faces.new((low[i][j], low[i][j + 1], low[i + 1][j + 1], low[i + 1][j]))
	rim = [(i, 0) for i in range(nu)] + [(nu, j) for j in range(nv)]
	rim += [(i, nv) for i in range(nu, 0, -1)] + [(0, j) for j in range(nv, 0, -1)]
	for k, (i, j) in enumerate(rim):
		a, b = rim[(k + 1) % len(rim)]
		bm.faces.new((top[i][j], low[i][j], low[a][b], top[a][b]))
	return p


# ---------------------------------------------------------------- the wedge clamp

def flat_plate(poly, y, h, mat):
	"""An outline seen from above, [(x, z), ...], `h` thick and centred at height y."""
	return plate(poly, -h / 2, h / 2, mat, 0.0012).rot("x", HALF_PI).move(0, y, 0)


def clamp_half(put, name, side):
	"""One half of the wedge clamp, the pipe along y, `side` +1 for the half on
	+z (A, which keeps the wedge) and -1 for the other. The hinge is at +x and
	the lugs at -x. Origin = the hinge pin, as wedge_clamp.gd hangs it."""
	w = RING_W / 2
	ri, ro = RING_IN, RING_OUT
	prof = [(ri + 0.003, -w), (ro - 0.006, -w), (ro, -w + 0.007), (ro, w - 0.007), (ro - 0.006, w), (ri + 0.003, w),
		(ri, w - 0.004), (ri, w - 0.012), (ri + 0.010, w - 0.015), (ri + 0.010, -w + 0.015), (ri, -w + 0.012),
		(ri, -w + 0.004)]
	g = 0.03
	arc = (-HALF_PI + g, HALF_PI - g) if side > 0 else (HALF_PI + g, 3 * HALF_PI - g)
	parts = [lathe(prof, 14, "clamp", arc=arc, loop=True)]
	# A rib round the middle of the back, thickest at the crown
	a0, a1 = arc[0] + 0.45, arc[1] - 0.45
	parts.append(lathe([(ro - 0.002, -0.006), (ro + 0.006, -0.004), (ro + 0.006, 0.004), (ro - 0.002, 0.006)], 10,
		"clamp", arc=(a0, a1), loop=True))
	# The hinge: two ears on A with B's one between them
	ear = [(HINGE + 0.013, -0.004), (HINGE + 0.010, 0.013), (HINGE - 0.012, 0.026), (ro - 0.012, 0.036),
		(ro - 0.016, 0.010), (HINGE - 0.014, -0.011), (HINGE, -0.014)]
	ear = [(x, z * side) for x, z in ear]
	for y in ((-0.0165, 0.0165) if side > 0 else (0.0,)):
		parts.append(flat_plate(ear, y, 0.0145, "clamp"))
	if side > 0:
		parts.append(rod(0.0068, 0.058, "steel", 10, 0.0015).move(HINGE, 0, 0))
		for y in (-0.028, 0.028):
			parts.append(rod(0.0105, 0.004, "steel", 10, 0.001).move(HINGE, y, 0))
	# The lugs the wedge runs through, along the pipe: a jaw over the top on each half
	lx = ro + 0.0135
	lug = [(-ro + 0.010, 0.0015 * side), (-lx - 0.015, 0.0015 * side), (-lx - 0.0175, 0.017 * side),
		(-lx - 0.010, 0.034 * side), (-ro + 0.016, 0.040 * side)]
	for y in ((-0.017, 0.017) if side > 0 else (0.0,)):
		parts.append(flat_plate(lug, y, 0.0145 if side > 0 else 0.0165, "clamp"))
	parts.append(box(0.034, 0.046, 0.011, "clamp", 0.002, at=(-lx - 0.004, 0, side * 0.0235)))
	for pc in parts:
		pc.move(-HINGE, 0, 0).scale(LINE, LINE, LINE)
	put(name, parts)


def wedge(put):
	"""The wedge: a flat tapered bar with a sunk web and a hooked head, driven
	down along the pipe through the lugs, the safety pin's hole in its thin
	end. Origin where it sits in the lugs, driven home, its length along y;
	its thin way is x (out from the pipe)."""
	L = 0.185
	low = 0.085          # how far the thin end hangs below the origin
	rim = [
		[(-0.0105, 0), (0.0065, 0), (0.0042, 0.030), (-0.0065, 0.030)],
		[(0.0065, 0), (0.0205, L - 0.028), (0.0145, L - 0.036), (0.0042, 0.030)],
		[(-0.0105, 0), (-0.0065, 0.030), (-0.0082, L - 0.036), (-0.0125, L - 0.024)],
		[(-0.0125, L - 0.024), (-0.0082, L - 0.036), (0.0145, L - 0.036), (0.0205, L - 0.028), (0.0215, L - 0.012),
			(0.016, L), (-0.032, L), (-0.036, L - 0.004), (-0.036, L - 0.018), (-0.032, L - 0.022)],
	]
	web = [(-0.008, 0.02), (0.005, 0.02), (0.016, L - 0.032), (-0.010, L - 0.032)]
	parts = [extrude(q, -0.0065, 0.0065, "wedge") for q in rim]
	parts.append(extrude(web, -0.003, 0.003, "wedge"))
	for pc in parts:
		pc.move(0, -low, 0).scale(LINE, LINE, LINE)
	put("ClampWedge", parts)
	# Years of blows: the head spread out and split at the edges
	mush = lathe([(0.0, -0.010), (0.014, -0.010), (0.021, -0.002), (0.0225, 0.003), (0.017, 0.007), (0.0, 0.008)], 11,
		"rust")
	rng = random.Random(4)
	mush.warp(lambda v: (v.x * 0.62 * rng.uniform(0.9, 1.15), v.y, v.z * 1.45 * rng.uniform(0.9, 1.12) - 0.008))
	mush.move(0, L - low, 0).scale(LINE, LINE, LINE)
	put("ClampWedgeWorn", [mush])
	# The safety pin: a red R-clip, its leg along y through the wedge
	pts = [(0, -0.035, 0), (0, 0.022, 0)] + [(0, 0.022 + 0.011 - 0.011 * math.cos(a), 0.011 * math.sin(a)) for a in
		(0.8, 1.6, 2.4, 3.1, 3.9, 4.6)]
	pts += [(0, 0.012, -0.012), (0, 0.002, -0.006), (0, -0.010, -0.0075), (0, -0.024, -0.012)]
	put("ClampPin", [tube(pts, 0.0028, "red", 6).scale(LINE, LINE, LINE)])
	# The seal that sits over the joint, inside the clamp
	put("ClampSeal", [lathe([(0.0625, -0.013), (0.075, -0.014), (0.0785, -0.008), (0.0785, 0.008), (0.075, 0.014),
		(0.0625, 0.013)], 20, "rubber", loop=True).scale(LINE, LINE, LINE)])


def pipe(put):
	"""3 m of the line lying along x: the tube, a raised flange each end with
	the shoulder welded in behind it, and set grout in the bore."""
	r, f = PIPE_R * LINE, FLANGE_R * LINE
	parts = [rod(r, 2.94, "pipe", 20).rot("z", HALF_PI)]
	for s in (-1, 1):
		col = lathe([(0.058 * LINE, 0.0), (f - 0.003, 0.0), (f, 0.003), (f, 0.018), (f - 0.002, 0.021), (r + 0.007, 0.023),
			(r + 0.006, 0.066), (r + 0.001, 0.078)], 20, "pipe_end", cap_top=False, cap_bottom=False)
		col.rot("z", s * HALF_PI).move(s * 1.5, 0, 0)
		parts.append(col)
		bore = lathe([(0.0, 0.03), (0.058 * LINE, 0.03), (0.058 * LINE, 0.0)], 20, "grille", cap_top=False)
		parts.append(bore.rot("z", s * HALF_PI).move(s * 1.5, 0, 0))
	put("Pipe3m", parts)


def hammer(put):
	"""A lump hammer in two parts: the game stretches the handle to the reach.
	The handle is 1 m along y, centred; the head strikes along z."""
	h = lathe([(0.0, -0.5), (0.021, -0.5), (0.024, -0.44), (0.022, -0.2), (0.026, 0.2), (0.029, 0.42), (0.026, 0.49),
		(0.0, 0.5)], 12, "timber").scale(0.8, 1, 1.15)
	put("HammerHandle", [h])
	head = lathe([(0.0, -0.105), (0.033, -0.105), (0.043, -0.096), (0.043, -0.072), (0.036, -0.06), (0.036, -0.036),
		(0.046, -0.026), (0.046, 0.026), (0.036, 0.036), (0.036, 0.06), (0.043, 0.072), (0.043, 0.096), (0.033, 0.105),
		(0.0, 0.105)], 8, "wedge").rot("y", math.pi / 8).rot("x", HALF_PI)
	put("HammerHead", [head, rod(0.02, 0.1, "timber", 8).scale(0.8, 1, 1.15)])


# ---------------------------------------------------------------- the parts racking

RACK_LEN, RACK_D = 3.3, 0.62
RACK_LOW, RACK_HIGH = 0.42, 1.42


def racking(put):
	"""One bay of pallet racking (line.gd _build_stores hangs the stock on it):
	punched blue uprights with braces and foot plates, orange step beams on
	their hooks, slatted decks, a ply back board and a hooked rail."""
	half, d = RACK_LEN / 2, RACK_D
	p = []
	for ez in (-half, half):
		for ex in (-d, d):
			# an open C upright, 90 mm face, the slots down the front of it
			face = 1 if ez > 0 else -1
			c = [(-0.045, -0.035), (0.045, -0.035), (0.045, 0.035), (0.028, 0.035), (0.028, -0.018), (-0.028, -0.018),
				(-0.028, 0.035), (-0.045, 0.035)]
			up = extrude([(a, b) for a, b in c], 0.0, 2.5, "rack_blue").rot("z", HALF_PI)
			up.rot("y", 0.0 if ex > 0 else math.pi).move(ex, 0, ez)
			p.append(up)
			p.append(box(0.16, 0.012, 0.13, "rack_blue", 0.003, at=(ex, 0.006, ez)))
			for k in range(22):
				for q in (-0.02, 0.02):
					p.append(box(0.004, 0.026, 0.011, "grille", at=(ex * (1 + 0.0365 / d), 0.2 + k * 0.1, ez + q)))
		for y in (0.14, 0.85, 1.6, 2.38):
			p.append(box(d * 2 - 0.05, 0.035, 0.022, "rack_blue", at=(0, y, ez)))
		for a, b in (((-d, 0.16), (d, 0.83)), ((d, 0.87), (-d, 1.58)), ((-d, 1.62), (d, 2.36))):
			p.append(tube([(a[0] * 0.94, a[1], ez), (b[0] * 0.94, b[1], ez)], 0.014, "rack_blue", 6))
	# Beams: a box with a step along its top inside edge for the deck, a hooked plate each end
	for y, sx in ((RACK_LOW, 1), (RACK_HIGH, 1), (RACK_LOW, -1)):
		for x, inward in ((d, -1), (0.07, 1)):
			b = [(-0.022, -0.055), (0.022, -0.055), (0.022, 0.05), (0.002, 0.05), (0.002, 0.028), (-0.022, 0.028)]
			beam = extrude([(z * -inward * sx, q) for z, q in b], -half + 0.05, half - 0.05, "rack_orange")
			p.append(beam.rot("y", HALF_PI).move(sx * x, y, 0))
			for ez in (-1, 1):
				p.append(box(0.05, 0.19, 0.012, "rack_orange", 0.003, at=(sx * x, y - 0.01, ez * (half - 0.05))))
		wid = d - 0.05
		n = 5
		for k in range(n):
			x = 0.07 + 0.02 + (k + 0.5) * (wid - 0.04) / n
			p.append(box((wid - 0.04) / n - 0.018, 0.022, RACK_LEN - 0.14, "timber", 0.002, at=(sx * x, y + 0.062, 0)))
	p.append(box(0.022, 2.26, RACK_LEN - 0.12, "ply", at=(0, 1.27, 0)))
	for z in (-0.82, 0.0, 0.82):
		p.append(box(0.034, 2.26, 0.07, "timber", at=(0, 1.27, z)))
	# The rail the slings hang off (the winch side), a bent hook at each place
	p.append(box(0.04, 0.06, RACK_LEN - 0.2, "dark_steel", 0.004, at=(-0.13, 2.12, 0)))
	for z in (-1.25, -0.75, -0.2, 0.25, 0.7, 1.15):
		p.append(tube([(-0.12, 2.09, z), (-0.27, 2.075, z), (-0.31, 2.09, z), (-0.32, 2.125, z)], 0.011, "steel", 6))
	put("Racking", p)
	# The canopy: corrugated iron on two purlins; origin at its middle, level
	W, D = d * 2 + 0.9, RACK_LEN + 0.6
	n = 78
	wave = skin(lambda u, v: ((v - 0.5) * W, 0.012 * math.cos(u * n * math.pi / 2), (u - 0.5) * D), n, 1, 0.003, "iron")
	r = [wave]
	for x in (-0.62, 0.62):
		r.append(box(0.05, 0.07, D - 0.1, "timber", 0.003, at=(x, -0.05, 0)))
	r.append(box(W - 0.02, 0.05, 0.006, "iron", at=(0, -0.02, -D / 2)))
	r.append(box(W - 0.02, 0.05, 0.006, "iron", at=(0, -0.02, D / 2)))
	put("RackRoof", r)


def chain(points, mat, r=0.011, pitch=0.06):
	"""Links along a polyline, every second one turned a quarter."""
	from mathutils import Vector
	pts = [Vector(q) for q in points]
	out = []
	acc, k = 0.0, 0
	for a, b in zip(pts, pts[1:]):
		d = b - a
		n = d.normalized()
		while acc < d.length:
			ln = torus(pitch * 0.42, r, mat, 8, 4).scale(1.0, 1.0, 1.55)       # flat, long along z
			if k % 2:
				ln.rot("z", HALF_PI)
			q = Vector((0, 0, 1)).rotation_difference(n)
			ln.warp(lambda v, q=q: q @ v)
			c = a + n * acc
			out.append(ln.move(c.x, c.y, c.z))
			acc += pitch
			k += 1
		acc -= d.length
	return out


def sling_hook(at, mat="red"):
	"""A sling hook hanging at `at`: eye, body and a spring latch."""
	x, y, z = at
	p = [torus(0.026, 0.009, mat, 10, 5).rot("z", HALF_PI).move(x, y - 0.02, z)]
	pts = [(x, y - 0.045, z), (x, y - 0.075, z + 0.012)] + [(x, y - 0.115 + 0.042 * math.cos(a), z + 0.042 * math.sin(a))
		for a in (0.5, 1.2, 1.9, 2.6, 3.3, 4.0, 4.6)]
	p.append(tube(pts, lambda t: 0.0145 * (1.0 - 0.45 * t), mat, 6))
	p.append(tube([(x, y - 0.07, z + 0.004), (x, y - 0.105, z - 0.04)], 0.004, "steel", 5))
	return p


def slings(put):
	"""Chain slings hung by the master link, origin at the hook they hang on:
	two and four legs, the yellow tag every one carries, a hook each."""
	for legs in (2, 4):
		p = [torus(0.05, 0.013, "machine", 14, 6).rot("z", HALF_PI).scale(1, 1.55, 1).move(0, -0.07, 0)]
		p.append(panel(0.004, 0.09, 0.055, "machine", 0.0015, at=(0.02, -0.2, 0.05)))
		for i in range(legs):
			z = (i - (legs - 1) * 0.5) * (0.17 if legs == 2 else 0.1)
			x = 0.0 if legs == 2 else (0.03 if i % 2 else -0.03)
			p += chain([(0, -0.15, z * 0.15), (x, -0.45, z * 0.9), (x, -1.02, z)], "chain_dark")
			p += sling_hook((x, -1.03, z))
		put("HungChain%d" % legs, p)
	# The same two-leg sling looped up in the hands (origin between them)
	p = [torus(0.05, 0.013, "machine", 14, 6).rot("x", HALF_PI).scale(1, 1.55, 1).move(0, 0.12, 0)]
	for s in (-1, 1):
		p += chain([(0, 0.05, 0), (s * 0.2, -0.3, 0), (s * 0.07, -0.55, 0.05)], "chain_dark")
		p += sling_hook((s * 0.07, -0.55, 0.05))
	put("HeldChain", p)
	# A round sling: a polyester loop, hung doubled; 1 m drop (the game stretches it), origin at the hook
	pts = [(0.0, -0.02, -0.035), (0.0, 0.0, 0.0), (0.0, -0.02, 0.035), (0.012, -0.3, 0.05), (0.008, -0.8, 0.06),
		(0.0, -0.97, 0.035), (0.0, -1.0, 0.0), (0.0, -0.97, -0.035), (-0.012, -0.8, -0.06), (-0.008, -0.3, -0.05)]
	put("RoundSling", [tube(pts, 0.021, "sling", 7, closed=True),
		box(0.012, 0.1, 0.05, "sling_tag", 0.002, at=(0.022, -0.55, 0.055))])


# ---------------------------------------------------------------- the pokers

def bent(points, r, mat, segs=8, turn=0.05):
	"""A bent tube: the corners of the polyline rounded off."""
	from mathutils import Vector
	pts = [Vector(q) for q in points]
	out = [pts[0]]
	for a, b, c in zip(pts, pts[1:], pts[2:]):
		u, v = (a - b), (c - b)
		t = min(turn, u.length * 0.45, v.length * 0.45)
		s, e = b + u.normalized() * t, b + v.normalized() * t
		for k in range(4):
			f = k / 3.0
			out.append(s.lerp(b, f).lerp(b.lerp(e, f), f))
	out.append(pts[-1])
	return tube([tuple(q) for q in out], r, mat, segs)


def drive_unit(put):
	"""The petrol drive unit: a 5.5 hp engine on a dished base plate in a tube
	roll frame with a lifting hook over the top. The flexible shaft plugs into
	the bell housing at (-0.36, 0.3, 0), facing -x (poker.gd draws it from there)."""
	p = []
	# the base: a dished plate that skates over the bars
	dish = skin(lambda u, v: ((u - 0.5) * 0.72, 0.035 + 0.05 * abs(2 * u - 1) ** 4 + 0.03 * abs(2 * v - 1) ** 4, (v - 0.5) * 0.5),
		12, 8, 0.006, "machine")
	p.append(dish)
	for z in (-0.12, 0.12):
		p.append(box(0.5, 0.04, 0.05, "machine", 0.004, at=(0, 0.06, z)))
	r = 0.017
	for z in (-0.23, 0.23):
		p.append(bent([(-0.33, 0.07, z), (-0.35, 0.66, z), (0.35, 0.66, z), (0.33, 0.07, z), (-0.32, 0.07, z)], r, "machine", 8, 0.1))
	for x, y in ((-0.35, 0.6), (0.35, 0.6), (0.33, 0.1), (-0.33, 0.1)):
		p.append(tube([(x, y, -0.23), (x, y, 0.23)], r, "machine", 8))
	p.append(tube([(0, 0.66, -0.23), (0, 0.66, 0.23)], r, "machine", 8))
	p.append(tube([(0, 0.67, 0.0)] + [(0.045 * math.sin(a), 0.735 - 0.045 * math.cos(a), 0) for a in
		(0.6, 1.3, 2.0, 2.7, 3.4, 4.1, 4.8, 5.5)], 0.011, "steel", 6))
	put("PokerSkid", p)
	m = [box(0.30, 0.09, 0.27, "grille", 0.02, at=(0.0, 0.135, 0))]                    # crankcase
	m.append(box(0.20, 0.17, 0.19, "engine", 0.012, at=(-0.03, 0.26, -0.02)))          # block, finned
	for k in range(6):
		m.append(box(0.225, 0.006, 0.215, "engine", at=(-0.03, 0.2 + k * 0.024, -0.02)))
	fan = lathe([(0.0, 0.0), (0.128, 0.0), (0.135, 0.012), (0.135, 0.055), (0.115, 0.085), (0.0, 0.09)], 22, "fuel")
	m.append(fan.rot("z", -HALF_PI).move(0.10, 0.27, 0))                                # the red shroud
	rec = lathe([(0.0, 0.0), (0.095, 0.0), (0.095, 0.02), (0.07, 0.034), (0.0, 0.036)], 18, "grille")
	m.append(rec.rot("z", -HALF_PI).move(0.185, 0.27, 0))                               # the recoil starter
	for k in range(8):
		a = k * math.pi / 4
		m.append(box(0.006, 0.05, 0.007, "fuel").rot("x", a).move(0.214, 0.27 + 0.055 * math.cos(a), 0.055 * math.sin(a)))
	m.append(tube([(0.20, 0.34, 0.09), (0.235, 0.36, 0.09), (0.235, 0.36, 0.14), (0.20, 0.36, 0.15)], 0.011, "grille", 6))
	tank = box(0.30, 0.12, 0.23, "engine_white", 0.035, at=(0.0, 0.42, 0.02))
	m.append(tank)
	m.append(box(0.305, 0.008, 0.236, "grille", at=(0.0, 0.395, 0.02)))
	m.append(cylinder(0.034, 0.028, "grille", 14, 0.006, at=(0.06, 0.475, 0.03)))
	# air cleaner on one side, the hot muffler in its guard on the other
	m.append(box(0.15, 0.13, 0.085, "grille", 0.02, at=(-0.05, 0.31, 0.155)))
	m.append(rod(0.016, 0.02, "steel", 8).rot("x", HALF_PI).move(-0.05, 0.31, 0.205))
	m.append(box(0.17, 0.10, 0.075, "engine", 0.018, at=(-0.03, 0.31, -0.165)))
	for k in range(6):
		m.append(box(0.012, 0.085, 0.004, "grille", at=(-0.095 + k * 0.026, 0.31, -0.205)))
	m.append(rod(0.013, 0.05, "engine", 8).rot("x", HALF_PI).move(-0.1, 0.27, -0.215))
	# the bell housing and the locking collar the shaft plugs into
	bell = lathe([(0.0, 0.0), (0.075, 0.0), (0.075, 0.03), (0.045, 0.075), (0.036, 0.08), (0.036, 0.12), (0.042, 0.122),
		(0.042, 0.15), (0.0, 0.15)], 18, "engine")
	m.append(bell.rot("z", HALF_PI).move(-0.15, 0.3, 0))
	m.append(tube([(-0.28, 0.33, 0), (-0.28, 0.38, 0)], 0.007, "steel", 6))
	put("PokerMotor", m)


def poker_head(put):
	"""The end of the flexible shaft: rubber hose, crimped collar, and the
	steel bottle (50 mm across, drawn a little fatter). Hangs from y = 0."""
	p = [rod(0.034, 0.14, "rubber", 12).move(0, -0.06, 0)]
	for y in (-0.03, -0.055, -0.08):
		p.append(torus(0.0345, 0.004, "rubber", 12, 4, at=(0, y, 0)))
	p.append(lathe([(0.0, -0.19), (0.039, -0.19), (0.043, -0.182), (0.043, -0.13), (0.036, -0.12), (0.0, -0.12)], 14, "dark_steel"))
	p.append(lathe([(0.0, -0.6), (0.014, -0.597), (0.031, -0.583), (0.041, -0.555), (0.043, -0.53), (0.043, -0.235),
		(0.040, -0.225), (0.040, -0.215), (0.043, -0.21), (0.043, -0.19), (0.0, -0.19)], 16, "steel"))
	put("PokerHead", p)


def engine_poker(put):
	"""The hand-held petrol poker (Bowen Hills): a small four-stroke on the end
	of an alloy drive tube, two rubber grips and a loop handle, and the
	flexible whip down to the bottle. Standing up: the bottle's tip at y = 0,
	the engine on top."""
	p = [lathe([(0.0, 0.0), (0.013, 0.003), (0.027, 0.018), (0.034, 0.045), (0.034, 0.36), (0.026, 0.385), (0.0, 0.39)], 14, "steel")]
	p.append(tube([(0, 0.38, 0), (0.012, 0.55, 0.01), (0.012, 0.75, 0.01), (0, 0.92, 0)], 0.019, "rubber", 8))
	p.append(rod(0.026, 0.07, "dark_steel", 10, 0.004).move(0, 0.4, 0))
	p.append(rod(0.028, 0.09, "dark_steel", 10, 0.004).move(0, 0.94, 0))
	p.append(rod(0.0165, 0.62, "alu", 10).move(0, 1.24, 0))
	for y in (1.08, 1.42):
		p.append(rod(0.024, 0.15, "rubber", 10, 0.006).move(0, y, 0))
	# the loop handle, clamped on between the grips, and the throttle by the top one
	p.append(bent([(-0.02, 1.25, 0.0), (-0.16, 1.27, 0.05), (-0.16, 1.27, 0.19), (0.16, 1.27, 0.19), (0.16, 1.27, 0.05), (0.02, 1.25, 0.0)],
		0.0115, "grille", 8, 0.06))
	p.append(box(0.05, 0.05, 0.05, "grille", 0.008, at=(0, 1.25, 0)))
	p.append(box(0.026, 0.09, 0.03, "grille", 0.008, at=(0, 1.42, 0.032)))
	p.append(tube([(0, 1.46, 0.04), (0.03, 1.52, 0.06), (0.05, 1.6, 0.05)], 0.005, "rubber", 5))
	# the engine: clutch housing, red shroud, white tank, recoil cover, muffler box
	p.append(lathe([(0.0, 1.53), (0.026, 1.53), (0.058, 1.56), (0.062, 1.585), (0.0, 1.585)], 16, "engine"))
	p.append(box(0.15, 0.12, 0.17, "engine", 0.02, at=(0, 1.64, 0)))
	p.append(box(0.17, 0.10, 0.12, "fuel", 0.03, at=(0, 1.66, 0.06)))
	p.append(box(0.16, 0.12, 0.075, "engine_white", 0.026, at=(0, 1.64, -0.11)))
	p.append(rod(0.02, 0.028, "fuel", 10, 0.004).rot("x", HALF_PI).move(0.05, 1.65, -0.155))
	p.append(lathe([(0.0, 1.7), (0.074, 1.7), (0.078, 1.715), (0.07, 1.745), (0.0, 1.755)], 16, "grille"))
	p.append(box(0.05, 0.09, 0.1, "grille", 0.012, at=(-0.1, 1.64, 0.03)))
	put("EnginePoker", p)


def bolt_bag(put):
	"""The joint's eight tower bolts, each with its nut, as they lie in their bag."""
	p = []
	for i in range(8):
		x = -0.21 + i * 0.06
		p.append(rod(0.022, 0.3, "steel", 10).move(x, 0, 0))
		p.append(rod(0.037, 0.028, "bolt", 6, 0.003).move(x, -0.16, 0))
		p.append(rod(0.037, 0.034, "bolt", 6, 0.003).move(x, 0.1, 0))
		p.append(rod(0.04, 0.007, "steel", 12).move(x, 0.078, 0))
	put("TowerBolts", p)
