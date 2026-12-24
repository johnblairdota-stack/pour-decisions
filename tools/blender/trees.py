"""Trees and planting round Riverlight (assets/nature/trees.glb): what grows
along the river at Hamilton and Northshore. Moreton Bay figs, jacarandas (in
flower, late October, with the purple carpet under them), poincianas, spotted
gums, paperbarks, river she-oaks, cabbage and foxtail palms, pandanus by the
water, grey mangroves on the bank, and bottlebrush and lomandra in the beds.

Run:  python tools/blender/trees.py

Each species is one mesh (one object, a material slot per part) with its
origin at the foot of the trunk, so the game can draw thousands of them as
multimeshes (scripts/flora.gd). A crown is a couple of dozen clusters of leaf
cards (assets/nature/leaves.png, tools/looks/leaves.py), a small dark heart in
the bigger ones, each on the end of its own branch (crown()). The leafy ones have a `<Name>Mid` for
past 100 m or so: the same tree with fewer, bigger cards on simpler lumps. Every species has a `<Name>Far` stand-in of a
few dozen triangles for the ones out past the park.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
from kit import bmesh, Piece, build, cylinder, export_glb, lathe, plate, reset, tri_count, tube  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "nature", "trees.glb")

PALETTE = {
	"bark": "6f5d4b", "bark_dark": "54473b", "fig_bark": "8d877b", "fig": "41623a", "fig_dark": "36532f",
	"jacaranda": "9b83d6", "jacaranda_leaf": "5f8a48", "jacaranda_fallen": "9d80d2",
	"poinciana": "6c9e45", "poinciana_red": "e04a2c",
	"gum_bark": "ddd6c6", "gum_patch": "a8a69a", "gum_leaf": "61774f",
	"paperbark": "e6dcc5", "paperbark_leaf": "5e7d4c", "tuckeroo": "4f7a3c",
	"sheoak": "5f7352", "palm_trunk": "8a7a63", "palm": "5f8f3e", "palm_dead": "a68d5f",
	"palm_grey": "b9b4a8", "crownshaft": "86a650", "foxtail": "5a9440",
	"pandanus": "6b8f48", "pandanus_fruit": "e08a3a", "mangrove": "5b7550", "pneumato": "6e6455",
	"mangrove_bark": "b9b5a8", "paper_dark": "a8825f",
	"bottlebrush_leaf": "4e6f3e", "bottlebrush_red": "d0342c", "lomandra": "7e9c4e", "lomandra_dark": "5d7a3a",
}

UP = (0.0, 1.0, 0.0)

MID = False              # building the lighter `<Name>Mid` trees
MID_CARDS = 0.30         # this share of the leaf cards...
MID_SIZE = 1.70          # ...each this much bigger, so the crown's as full


def put(name, pieces):
	o = build(name + ("Mid" if MID else ""), pieces, PALETTE, None, smooth=True)
	me = o.data
	# (build() keeps the pieces' faces in order, so each can be dressed here)
	me.uv_layers.new(name="UVMap")
	col = me.color_attributes.new("AO", "BYTE_COLOR", "CORNER")
	me.color_attributes.active_color = col
	me.color_attributes.render_color_index = me.color_attributes.active_color_index
	uv = me.uv_layers["UVMap"].data
	col = me.color_attributes["AO"]
	nors = [tuple(c.vector) for c in me.corner_normals]
	fi = 0
	for pc in pieces:
		at, sc, solid = getattr(pc, "lump", (None, None, 0))
		for k in range(len(pc.bm.faces)):
			pol = me.polygons[fi]
			fi += 1
			for li in pol.loop_indices:
				vi = me.loops[li].vertex_index
				shade = 1.0
				uv[li].uv = (-1.0, -1.0)      # no leaves here
				if at is not None and hasattr(pc, "cards"):
					co = me.vertices[vi].co
					# lit as part of the lump, not as a flat card
					q = [(co.x - at[0]) / sc[0], (co.z - at[1]) / sc[1], (-co.y - at[2]) / sc[2]]
					nx = norm((q[0] / sc[0], q[1] / sc[1], q[2] / sc[2]))
					nors[li] = (nx[0], -nx[2], nx[1])
					shade = 0.5
					if k >= solid:
						kind, r = pc.cards
						j = vi - pol_first(me, pol)
						uv[li].uv = ((kind + (0.02 if j in (0, 3) else 0.98)) / 6, 0.02 if j < 2 else 0.98)
						shade = min(1.0, 0.62 + 0.42 * max(0.0, math.sqrt(sum(c * c for c in q)) / r - 0.45) / 0.65)
				col.data[li].color = (shade, shade, shade, 1.0)
	me.normals_split_custom_set(nors)
	return o


def pol_first(me, pol):
	return min(me.loops[i].vertex_index for i in pol.loop_indices)


# ---------------------------------------------------------------- helpers

def add(a, b, k=1.0):
	return (a[0] + b[0] * k, a[1] + b[1] * k, a[2] + b[2] * k)


def norm(v):
	ln = math.sqrt(v[0] ** 2 + v[1] ** 2 + v[2] ** 2) or 1.0
	return (v[0] / ln, v[1] / ln, v[2] / ln)


def cross(a, b):
	return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


# Which leaf spray each foliage wears (tools/looks/leaves.py), how many cards
# per lump (times its radius squared), how big a card is (m) and how far it
# hangs (0 straight out, 1 down)
LEAVES = {
	"fig": (0, 11.0, 1.35, 0.1), "fig_dark": (0, 11.0, 1.35, 0.1),
	"jacaranda": (4, 26, 1.05, 0.0), "jacaranda_leaf": (1, 26, 1.0, 0.1),
	"poinciana": (1, 20, 1.25, 0.05), "poinciana_red": (4, 20, 1.15, 0.0),
	"gum_leaf": (2, 22, 1.15, 0.8), "paperbark_leaf": (2, 24, 0.95, 0.35),
	"tuckeroo": (0, 15, 1.1, 0.0), "sheoak": (3, 20, 1.5, 0.6),
	"mangrove": (0, 34, 0.65, 0.0), "bottlebrush_leaf": (2, 90, 0.5, -0.1),
}


def cards(p, r, mat, seed, share=1.0, up_only=False):
	"""A coat of leaf cards over a lump: a square each, wearing a spray of
	leaves. Half lie along the lump like shingles, half stand out from it, so
	the crown's edge is leaves against the sky."""
	kind, dens, size, hang = LEAVES[mat]
	n = max(8, int(dens * r * r * 1.25 * share))
	if MID:
		n, size = max(4, int(n * MID_CARDS)), size * MID_SIZE
	rng = random.Random(seed)
	for i in range(n):
		y = 1.0 - 2.0 * (i + 0.5) / n
		if y < (-0.1 if up_only else -0.8):
			continue
		a = i * 2.39996 + rng.uniform(-0.35, 0.35)
		q = math.sqrt(max(0.0, 1.0 - y * y))
		d = norm((math.sin(a) * q, y, math.cos(a) * q))
		# `g` is the way the spray grows, `sd` across it
		t0 = norm(cross(d, UP if abs(d[1]) < 0.9 else (1.0, 0.0, 0.0)))
		t1 = cross(t0, d)
		th = rng.uniform(0, 2 * math.pi)
		tan = add(tuple(t0[k] * math.cos(th) for k in range(3)), t1, math.sin(th))
		g = norm(add(add(tan, d, rng.uniform(0.25, 0.5) if i % 2 else rng.uniform(0.9, 2.0)), UP, -hang * 1.5))
		sd = norm(cross(g, norm(add(d, tan, rng.uniform(-0.6, 0.6)))))
		w = size * rng.uniform(0.8, 1.2)
		# (some start well inside: it's those that fill the crown out)
		deep = 0.45 if i % 3 == 0 else 0.84
		foot = add(tuple(d[k] * r * deep for k in range(3)), g, -w * 0.12)
		vs = [p.bm.verts.new(c) for c in (add(foot, sd, -w / 2), add(foot, sd, w / 2),
			add(add(foot, sd, w / 2), g, w), add(add(foot, sd, -w / 2), g, w))]
		p.bm.faces.new(vs)
	p.cards = (kind, r)


def clump(r, mat, at, s=(1, 1, 1), rng=None, sub=2, jitter=0.16, bare=False):
	"""A lump of foliage: a jittered icosphere under a coat of leaf cards."""
	p = Piece(mat)
	leafy = not bare and mat in LEAVES
	if MID and leafy:
		# (the same draws as the full lump, so everything after it lands in the same place)
		if rng is not None and jitter > 0:
			for _ in range(10 * 4 ** (sub - 1) + 2):
				rng.uniform(-jitter, jitter)
		sub, rng = 1, None
	bmesh.ops.create_icosphere(p.bm, subdivisions=sub, radius=r * (0.88 if MID and leafy else 1.0))
	p.lump = (at, s, len(p.bm.faces) if leafy else 0)
	if rng is not None and jitter > 0:
		for v in p.bm.verts:
			v.co *= (1.0 + rng.uniform(-jitter, jitter)) * (0.88 if leafy else 1.0)
	if leafy:
		cards(p, r, mat, "%s %.3f %.3f" % (mat, r, at[0]))
	p.scale(*s)
	return p.move(*at)


def cluster(p, r, mat, at, s=(1, 1, 1), flower=None, share=0.6, core=True):
	"""One bough's leaves: cards all round, a small dark heart behind them so
	the sky doesn't show right through, and `flower` cards over the top of it."""
	leaf = Piece(mat)
	leaf.lump = (at, s, 0)
	if core:
		bmesh.ops.create_icosphere(leaf.bm, subdivisions=1, radius=r * 0.52)
		leaf.lump = (at, s, len(leaf.bm.faces))
	tag = "%s %.3f %.3f %.3f" % (mat, r, at[0], at[2])
	cards(leaf, r, mat, tag, 1.0 - share if flower else 1.0)
	p.append(leaf.scale(*s).move(*at))
	if flower:
		f = Piece(flower)
		f.lump = (at, s, 0)
		cards(f, r * 1.06, flower, tag + "f", share, True)
		p.append(f.scale(*s).move(*at))


def crown(p, base, spots, mat, r0, boughs, leaves, rng, squash=0.7, flower=None, share=0.6, lift=0.5, tip=0.035, heart=True):
	"""A crown that hangs together: `boughs` main limbs from `base`, each
	forking to its own few of the `spots` [(x, y, z, r)], so every cluster of
	leaves sits on the end of a branch. `leaves`: its material, or several by turns."""
	leaves = [leaves] if isinstance(leaves, str) else leaves
	groups = [[] for _ in range(boughs)]
	for q in spots:
		a = math.atan2(q[0] - base[0], q[2] - base[2]) % (2 * math.pi)
		groups[int(a / (2 * math.pi) * boughs) % boughs].append(q)
	for g in groups:
		if not g:
			continue
		mid = tuple(sum(q[k] for q in g) / len(g) for k in range(3))
		fork = (base[0] + (mid[0] - base[0]) * 0.55, base[1] + (mid[1] - base[1]) * 0.6, base[2] + (mid[2] - base[2]) * 0.55)
		p.append(limb(base, fork, r0, r0 * 0.62, mat, lift=lift * 0.5, segs=6 if not MID else 4, steps=3 if not MID else 2))
		for q in g:
			p.append(limb(fork, (q[0], q[1] - q[3] * 0.1, q[2]), r0 * 0.5, tip, mat, lift=lift * rng.uniform(0.3, 1.0), segs=5 if not MID else 3, steps=3 if not MID else 2))
	for i, q in enumerate(spots):
		cluster(p, q[3], leaves[i % len(leaves)], q[:3], (1.0, squash, 1.0), flower, share, heart)


def dome(n, rx, ry, y, rng, r, inner=0.0, low=0.0):
	"""`n` spots spread over the top of a flattened dome, sunflower fashion."""
	out = []
	for i in range(n):
		t = (i + 0.5) / n
		q = math.sqrt(t)
		a = i * 2.39996 + rng.uniform(-0.25, 0.25)
		h = math.sqrt(max(0.0, 1.0 - (q * 0.97) ** 2))
		k = 1.0 - (inner if i % 3 == 1 else 0.0)
		out.append((math.sin(a) * q * rx * k, y + (h * ry - low * q * q) * k + rng.uniform(-0.15, 0.15) * ry * 0.4, math.cos(a) * q * rx * k, r * rng.uniform(0.85, 1.15)))
	return out


def limb(a, b, r0, r1, mat="bark", lift=0.0, segs=6, steps=4):
	"""A tapering branch from `a` to `b`, bowed upwards by `lift` m."""
	pts = []
	for i in range(steps + 1):
		t = i / steps
		pts.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t + math.sin(math.pi * t) * lift,
			a[2] + (b[2] - a[2]) * t))
	return tube(pts, lambda t: r0 + (r1 - r0) * t, mat, segs)


def ring_pts(n, radius, y, rng, a0=0.0, dr=0.0, dy=0.0):
	out = []
	for i in range(n):
		a = a0 + 2 * math.pi * i / n + rng.uniform(-0.25, 0.25)
		rr = radius + rng.uniform(-dr, dr)
		out.append((math.sin(a) * rr, y + rng.uniform(-dy, dy), math.cos(a) * rr))
	return out


def blade(base, d, length, width, mat, droop=0.4, steps=3):
	"""A strap leaf (palm leaflet, pandanus, lomandra): a strip from `base`
	out along `d`, drooping, tapering to a point."""
	d = norm(d)
	side = norm(cross(d, UP)) if abs(d[1]) < 0.95 else (1.0, 0.0, 0.0)
	p = Piece(mat)
	bm = p.bm
	rows = []
	for i in range(steps + 1):
		t = i / steps
		c = add(add(base, d, length * t), (0, -droop * t * t, 0))
		w = width * (1.0 - t) * (0.6 + 0.4 * math.sin(math.pi * min(1.0, t + 0.3)))
		if i == steps:
			rows.append([bm.verts.new(c)])
		else:
			rows.append([bm.verts.new(add(c, side, -w)), bm.verts.new(add(c, side, w))])
	for i in range(steps):
		a, b = rows[i], rows[i + 1]
		if len(b) == 1:
			bm.faces.new((a[0], a[1], b[0]))
		else:
			bm.faces.new((a[0], a[1], b[1], b[0]))
	return p


def petals(r, mat, rng, n):
	"""Fallen flowers: flat scraps on the ground, thick by the trunk and
	thinning out."""
	p = Piece(mat)
	for i in range(n):
		a = rng.uniform(0, 2 * math.pi)
		q = r * rng.random() ** 0.62
		w = rng.uniform(0.07, 0.15) * (1.15 - 0.4 * q / r)
		c = (math.sin(a) * q, 0.03 + 0.0004 * i, math.cos(a) * q)
		t = rng.uniform(0, math.pi)
		p.bm.faces.new([p.bm.verts.new((c[0] + math.sin(t + k * 1.5708) * w * rng.uniform(0.6, 1.2), c[1],
			c[2] + math.cos(t + k * 1.5708) * w * rng.uniform(0.6, 1.2))) for k in range(4)])
	return p


def trunk(profile, mat, segs=8, lean=(0.0, 0.0), flute=0.0, flute_to=2.0):
	"""An upright trunk from a lathe profile, leaning (x, z per metre up),
	with buttress flutes at the foot."""
	p = lathe(profile, segs, mat)

	def w(co):
		a = math.atan2(co.x, co.z)
		k = 1.0
		if flute > 0 and co.y < flute_to:
			k += flute * (1.0 - co.y / flute_to) * max(0.0, math.sin(a * 5))
		return (co.x * k + lean[0] * co.y, co.y, co.z * k + lean[1] * co.y)
	return p.warp(w)


def far(name, trunk_h, trunk_r, crowns, trunk_mat="bark"):
	"""The stand-in for out past the park: a post and a lump or two."""
	if MID:
		return None
	rng = random.Random(name)
	p = [cylinder(trunk_r, trunk_h, trunk_mat, segs=5)]
	for at, r, s, mat in crowns:
		p.append(clump(r, mat, at, s, rng, sub=2, jitter=0.1, bare=True))
	return put(name, p)


# ---------------------------------------------------------------- the big shade trees

def fig():
	"""Moreton Bay fig: a great grey trunk on buttress roots taller than a
	person, limbs as thick as trees and a dark dome 20 m across that comes
	down low all round. The old ones line the river at Hamilton."""
	rng = random.Random(1)
	p = [trunk([(1.25, 0), (1.05, 0.7), (0.95, 1.8), (1.0, 3.0), (0.8, 4.2)], "fig_bark", 14, flute=0.35, flute_to=3.0)]
	# The buttresses: fins that run out along the ground, snaking a little
	for i in range(9):
		a = 2 * math.pi * i / 9 + rng.uniform(-0.2, 0.2)
		out, w, b = rng.uniform(3.0, 4.4), rng.uniform(0.10, 0.17), rng.uniform(-0.35, 0.35)
		fin = plate([(0.5, -0.05), (0.5, 3.2), (1.05, 2.2), (1.55, 1.25), (out * 0.68, 0.55), (out, 0.06), (out, -0.05)], -w, w, "fig_bark", 0.03)
		if not MID:
			p.append(fin.warp(lambda c: (c.x, c.y, c.z + b * max(0.0, c.x - 0.9) ** 1.4)).rot("y", a))
	spots = dome(24, 8.6, 5.6, 5.2, rng, 2.35, inner=0.12, low=0.9)
	crown(p, (0, 3.7, 0), spots, "fig_bark", 0.55, 7, ["fig", "fig_dark", "fig"], rng, 0.72, lift=0.7, tip=0.08)
	# Aerial roots hanging in bunches off the limbs
	for q in spots[7:16:2]:
		at = (q[0] * 0.5, 5.6, q[2] * 0.5)
		for k in range(1 if MID else 4):
			t = (at[0] + rng.uniform(-0.3, 0.3), at[1], at[2] + rng.uniform(-0.3, 0.3))
			p.append(tube([t, add(t, (0.05, -1.4, 0.03)), add(t, (0.02, -rng.uniform(2.0, 3.6), 0.06))], 0.022, "fig_bark", 3, cap=False))
	put("Fig", p)
	far("FigFar", 5.5, 0.9, [((0, 8.0, 0), 1.0, (9.8, 4.6, 9.8), "fig")], "fig_bark")


def jacaranda():
	"""Jacaranda in full flower (Brisbane's late October): an open lilac
	crown you can see the dark forking branches through, a few green leaves
	starting, the fallen flowers a purple ring on the grass."""
	rng = random.Random(2)
	p = [limb((0, 0, 0), (0.35, 2.3, 0.1), 0.3, 0.23, "bark_dark", segs=8, steps=3)]
	spots = dome(21, 4.5, 3.0, 4.9, rng, 1.35, inner=0.15, low=0.6)
	crown(p, (0.35, 2.2, 0.1), spots, "bark_dark", 0.19, 5, "jacaranda_leaf", rng, 0.72, "jacaranda", 0.86, lift=0.5, heart=False)
	p.append(petals(4.6, "jacaranda_fallen", rng, 90 if MID else 330))
	put("Jacaranda", p)
	far("JacarandaFar", 4.0, 0.3, [((0, 6.6, 0), 1.0, (4.9, 2.5, 4.9), "jacaranda")], "bark_dark")


def poinciana(bloom):
	"""Poinciana: a short trunk, limbs out flat and an umbrella of fern-green
	13 m wide; in flower, scarlet lies along the top of every bough with the
	green showing through."""
	rng = random.Random(3)
	p = [trunk([(0.5, 0), (0.4, 0.6), (0.36, 1.9)], "bark", 10, lean=(0.08, 0.0), flute=0.2, flute_to=0.8)]
	spots = dome(25, 6.0, 2.1, 3.7, rng, 1.6, inner=0.1, low=0.5)
	crown(p, (0.15, 1.8, 0), spots, "bark", 0.24, 6, "poinciana", rng, 0.5, "poinciana_red" if bloom else None, 0.55, lift=0.6, heart=False)
	name = "PoincianaBloom" if bloom else "Poinciana"
	put(name, p)
	far(name + "Far", 2.6, 0.32, [((0, 4.7, 0), 1.0, (6.4, 1.6, 6.4), "poinciana_red" if bloom else "poinciana")])


def gum():
	"""Spotted gum: a tall pale trunk with clean grey spots, white limbs
	reaching up and out, the leaves in open hanging bunches at their ends."""
	rng = random.Random(4)
	bend = lambda y: (0.45 * math.sin(y / 5.0), 0.2 * math.sin(y / 3.5))  # noqa: E731
	t = trunk([(0.52, 0), (0.40, 0.8), (0.37, 3.0), (0.35, 5.0), (0.32, 7.5), (0.27, 10.0)], "gum_bark", 10)
	t.warp(lambda co: (co.x + bend(co.y)[0], co.y, co.z + bend(co.y)[1]))
	p = [t]
	# (the spots: flat scraps lying on the bark, where the old bark's come away)
	for k in range(0 if MID else 46):
		y, a = 0.3 + 9.0 * k / 46 + rng.uniform(-0.1, 0.1), k * 2.39996
		rr = 0.40 - 0.012 * y + 0.006
		o = bend(y)
		w, h = rng.uniform(0.06, 0.13), rng.uniform(0.10, 0.24)
		q = Piece("gum_patch")
		q.bm.faces.new([q.bm.verts.new((o[0] + math.sin(a + math.sin(b) * w / rr) * rr, y + math.cos(b) * h * rng.uniform(0.75, 1.1), o[1] + math.cos(a + math.sin(b) * w / rr) * rr)) for b in (0.0, 0.9, 1.9, 2.8, 3.7, 4.6, 5.5)][::-1])
		p.append(q)
	o = bend(9.6)
	spots = [(q[0] + o[0], q[1], q[2] + o[1], q[3]) for q in dome(23, 5.7, 5.2, 11.2, rng, 1.35, inner=0.35, low=1.8)]
	crown(p, (o[0], 9.6, o[1]), spots, "gum_bark", 0.21, 5, "gum_leaf", rng, 0.85, lift=0.4, heart=False)
	# Two low side limbs with their own bunches
	for y, e in ((6.4, (3.3, 9.4, -0.8)), (7.6, (-2.9, 10.4, 1.4))):
		b = bend(y)
		crown(p, (b[0], y, b[1]), [(e[0], e[1], e[2], 1.2), (e[0] * 1.25, e[1] - 0.9, e[2] * 1.5, 0.95)], "gum_bark", 0.13, 1, "gum_leaf", rng, 0.85, heart=False)
	put("Gum", p)
	far("GumFar", 11.0, 0.4, [((0, 14.6, 0), 1.0, (4.6, 3.6, 4.6), "gum_leaf")], "gum_bark")


def paperbark():
	"""Broad-leaved paperbark (melaleuca): stout crooked cream stems, the
	bark hanging off them in papery sheets with rusty brown behind, forking
	into an uneven crown. Thick along the creeks and the golf course."""
	rng = random.Random(5)
	p, spots = [], dome(19, 3.0, 4.0, 5.2, rng, 1.2, inner=0.25, low=1.0)
	stems = ((0.10, 0.03, 4.6, 0.36, 0.0), (-0.13, 0.08, 4.0, 0.29, 2.0), (0.03, -0.16, 3.6, 0.25, 4.0))
	tops = []
	for lx, lz, h, r, ph in stems:
		at = lambda y, lx=lx, lz=lz, ph=ph: (lx * y * 1.4 + 0.12 * math.sin(y * 1.3 + ph), lz * y * 1.4 + 0.1 * math.sin(y * 0.9 + 1 + ph))  # noqa: E731
		t = trunk([(r * 1.35, 0), (r * 1.05, 0.4), (r, 1.4), (r * 0.94, h * 0.7), (r * 0.8, h)], "paperbark", 9)
		lump = {}
		t.warp(lambda co: (co.x * lump.setdefault((round(co.x, 3), round(co.y, 3), round(co.z, 3)), rng.uniform(0.86, 1.14)) + at(co.y)[0], co.y, co.z * lump[(round(co.x, 3), round(co.y, 3), round(co.z, 3))] + at(co.y)[1]))
		p.append(t)
		# The bark: torn upright sheets standing off the stem, some curled right out
		for k in range(0 if MID else int(h * 12)):
			y, a = rng.uniform(0.1, h * 0.92), rng.uniform(0, 2 * math.pi)
			ln, w = rng.uniform(0.35, 0.95), rng.uniform(0.35, 0.75)
			curl = rng.uniform(0.02, 0.05) if k % 3 else rng.uniform(0.08, 0.18)
			q = Piece("paper_dark" if k % 5 < 2 else "paperbark")
			rows = []
			for i in range(4):
				u = i / 3
				yy = min(h, y + ln * u)
				o, rr = at(yy), r * (1.09 - 0.15 * yy / h) + 0.012 + curl * (1.0 - u) ** 2
				hw = w * (0.45 + 0.55 * math.sin(math.pi * (0.2 + 0.7 * u))) * 0.5
				rows.append([q.bm.verts.new((o[0] + math.sin(b) * rr, yy, o[1] + math.cos(b) * rr)) for b in (a - hw, a, a + hw)])
			for i in range(3):
				for j in range(2):
					q.bm.faces.new((rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]))
			p.append(q)
		tops.append((at(h * 0.97)[0], h * 0.97, at(h * 0.97)[1], r))
	share = [[], [], []]
	for q in spots:
		share[min(range(3), key=lambda i: (q[0] - tops[i][0] * 2.2) ** 2 + (q[2] - tops[i][2] * 2.2) ** 2)].append(q)
	for t, g in zip(tops, share):
		crown(p, t[:3], g, "paperbark", t[3] * 0.72, 3, "paperbark_leaf", rng, 0.9, lift=0.3, heart=False)
	put("Paperbark", p)
	far("PaperbarkFar", 5.0, 0.25, [((0.1, 7.2, 0.0), 1.0, (3.2, 3.2, 3.2), "paperbark_leaf")], "paperbark")


def tuckeroo():
	"""Tuckeroo: the council's street tree, a short trunk and a tight round
	crown of glossy leaves."""
	rng = random.Random(6)
	p = [trunk([(0.2, 0), (0.17, 0.4), (0.15, 2.2)], "bark", 8)]
	for e in ring_pts(3, 0.9, 2.4, rng, 0.0, 0.2, 0.2):
		p.append(limb((0, 1.9, 0), e, 0.1, 0.05, "bark", lift=0.2))
	p.append(clump(2.5, "tuckeroo", (0, 4.3, 0), (1.0, 0.82, 1.0), rng, sub=3, jitter=0.08))
	for e in ring_pts(4, 1.9, 3.8, rng, 0.4, 0.2, 0.4):
		p.append(clump(rng.uniform(1.3, 1.6), "tuckeroo", e, (1.0, 0.85, 1.0), rng))
	put("Tuckeroo", p)
	far("TuckerooFar", 2.4, 0.16, [((0, 4.2, 0), 1.0, (2.9, 2.3, 2.9), "tuckeroo")])


def sheoak():
	"""River she-oak (casuarina): dark furrowed trunk, a drooping grey-green
	crown like a loose cone. Along the river bank."""
	rng = random.Random(7)
	p = [trunk([(0.3, 0), (0.24, 0.5), (0.2, 5.0), (0.1, 10.0)], "bark_dark", 8, lean=(0.04, -0.03))]
	for i, (y, r) in enumerate(((4.6, 2.3), (6.4, 2.0), (8.2, 1.6), (9.8, 1.15), (11.0, 0.7))):
		off = ring_pts(1, 0.35, y, rng, i * 1.7)[0]
		p.append(clump(r, "sheoak", add(off, (0.04 * y, 0, -0.03 * y)), (1.0, 1.15, 1.0), rng, jitter=0.22))
	for e in ring_pts(3, 1.8, 5.6, rng, 0.5, 0.3, 0.6):
		p.append(clump(1.2, "sheoak", e, (1.0, 1.3, 1.0), rng, jitter=0.22))
	put("SheOak", p)
	far("SheOakFar", 5.0, 0.25, [((0.2, 6.8, 0), 1.0, (2.3, 4.4, 2.3), "sheoak")], "bark_dark")


# ---------------------------------------------------------------- palms and the river edge

def cabbage_palm():
	"""Cabbage tree palm (livistona): a tall thin ringed trunk, a ball of
	round fan fronds and a skirt of dead ones."""
	rng = random.Random(8)
	h = 12.5
	prof = []
	for i in range(13):
		y = h * i / 12
		prof.append((0.24 - 0.05 * i / 12 + (0.025 if i % 2 else 0.0), y))
	p = [trunk(prof, "palm_trunk", 7)]
	top = (0.0, h, 0.0)
	n = 15
	for i in range(n):
		yaw = 2 * math.pi * i / n + rng.uniform(-0.2, 0.2)
		pitch = rng.uniform(-0.35, 0.75)        # radians above level
		f = (math.sin(yaw) * math.cos(pitch), math.sin(pitch), math.cos(yaw) * math.cos(pitch))
		stem_end = add(top, f, 1.4)
		p.append(tube([top, add(add(top, f, 0.7), (0, 0.1, 0)), stem_end], 0.035, "palm", 3, cap=False))
		# The fan: leaflets splayed from the stem's end, cupped
		side = norm(cross(f, UP))
		for k in range(7):
			t = -1.3 + 2.6 * k / 6
			d = add(add((0, 0, 0), f, math.cos(t)), side, math.sin(t))
			p.append(blade(stem_end, add(d, (0, 0.25, 0)), 1.25, 0.16, "palm", droop=0.35, steps=2))
	for i in range(6):
		yaw = 2 * math.pi * i / 6 + 0.3
		d = (math.sin(yaw) * 0.35, -1.0, math.cos(yaw) * 0.35)
		p.append(blade(add(top, (0, -0.2, 0)), d, 1.7, 0.35, "palm_dead", droop=0.0, steps=2))
	put("CabbagePalm", p)
	far("CabbagePalmFar", h, 0.2, [((0, h + 0.3, 0), 1.0, (2.4, 1.5, 2.4), "palm")], "palm_trunk")


def foxtail_palm():
	"""Foxtail palm: the smooth grey trunk and green crownshaft every 2010s
	apartment garden in Brisbane has, fronds arching like a bottlebrush."""
	rng = random.Random(9)
	h = 7.0
	p = [trunk([(0.24, 0), (0.2, 0.4), (0.25, h * 0.45), (0.19, h)], "palm_grey", 9)]
	p.append(cylinder(0.2, 1.3, "crownshaft", segs=9, at=(0, h - 0.02, 0)))
	top = (0.0, h + 1.25, 0.0)
	for i in range(9):
		yaw = 2 * math.pi * i / 9 + rng.uniform(-0.15, 0.15)
		up = rng.uniform(0.5, 1.1)
		f = (math.sin(yaw), 0, math.cos(yaw))
		spine = []
		for k in range(6):
			t = k / 5
			spine.append(add(add(top, f, 2.8 * t), (0, up * 1.6 * math.sin(math.pi * t * 0.75) - 1.6 * t * t, 0)))
		p.append(tube(spine, 0.03, "foxtail", 3, cap=False))
		# Leaflets all round the rachis (that's the foxtail)
		for k in range(1, 6):
			a, b = spine[k - 1], spine[k]
			d = norm((b[0] - a[0], b[1] - a[1], b[2] - a[2]))
			side = norm(cross(d, UP))
			for sgn in (-1, 1):
				for lift in (-0.5, 0.35):
					out = norm(add(add((0, 0, 0), side, sgn), (0, lift, 0)))
					p.append(blade(a, add(out, d, 0.6), 0.95 * (1.0 - k * 0.12), 0.13, "foxtail", droop=0.2, steps=1))
	put("FoxtailPalm", p)
	far("FoxtailPalmFar", h + 1.2, 0.2, [((0, h + 1.6, 0), 1.0, (2.5, 1.3, 2.5), "foxtail")], "palm_grey")


def pandanus():
	"""Pandanus: up on stilt roots by the water, a few leaning arms, each
	ending in a thick head of long straps that arch over and hang, the orange
	fruit like a pineapple on a stalk under one."""
	rng = random.Random(10)
	p = []
	for i in range(9):
		a = 2 * math.pi * i / 9 + rng.uniform(-0.15, 0.15)
		q = rng.uniform(0.75, 1.05)
		foot = (math.sin(a) * q, -0.03, math.cos(a) * q)
		p.append(tube([foot, (math.sin(a) * q * 0.55, 0.8, math.cos(a) * q * 0.55), (0, 1.6, 0)], 0.05, "bark", 5, cap=False))
	p.append(limb((0, 1.3, 0), (0.3, 2.8, 0.1), 0.18, 0.15, "bark", segs=8))
	tufts = [(-1.2, 3.7, 0.4), (1.4, 4.2, -0.3), (0.3, 4.6, 1.1), (0.1, 3.9, -1.2)]
	for n, tf in enumerate(tufts):
		p.append(limb((0.3, 2.7, 0.1), tf, 0.12, 0.10, "bark", lift=0.3))
		for k in range(46):
			# (three spirals of them, the old ones underneath hanging)
			yaw = 2.0944 * (k % 3) + k * 0.33 + rng.uniform(-0.1, 0.1)
			u = k / 45
			el = -0.35 + 1.75 * u
			d = (math.sin(yaw) * math.cos(el), math.sin(el), math.cos(yaw) * math.cos(el))
			ln = rng.uniform(1.5, 1.95) * (1.0 - 0.35 * u)
			p.append(blade(add(tf, (0, -0.2 + 0.4 * u, 0)), d, ln, 0.055, "palm_dead" if k in (1, 4) else "pandanus", droop=1.25 * (1.0 - 0.6 * u), steps=4))
	fr = add(tufts[1], (0.35, -0.85, -0.1))
	p.append(tube([add(tufts[1], (0, -0.1, 0)), add(tufts[1], (0.25, -0.3, -0.07)), add(fr, (0, 0.18, 0))], 0.03, "bark", 5))
	for k in range(26):
		y = 1 - 2 * (k + 0.5) / 26
		q, a = math.sqrt(1 - y * y), k * 2.39996
		p.append(clump(0.062, "pandanus_fruit", add(fr, (math.sin(a) * q * 0.17, y * 0.21, math.cos(a) * q * 0.17)), sub=1, bare=True))
	put("Pandanus", p)
	far("PandanusFar", 2.6, 0.15, [((0.2, 4.0, 0.0), 1.0, (2.6, 1.3, 2.4), "pandanus")])


def mangrove():
	"""Grey mangrove: pale grey crooked stems forking low, an uneven
	grey-green top, on the mud at the water's edge in a carpet of
	breathing roots."""
	rng = random.Random(11)
	p, spots = [], dome(17, 2.7, 1.5, 2.9, rng, 0.85, inner=0.2, low=0.5)
	share = [[], [], [], []]
	for q in spots:
		share[int((math.atan2(q[0], q[2]) % (2 * math.pi)) / (math.pi / 2)) % 4].append(q)
	for i, g in enumerate(share):
		a = math.pi * (i + 0.5) / 2
		foot = (math.sin(a) * 0.22, -0.05, math.cos(a) * 0.22)
		knee = (math.sin(a + 0.5) * 0.65, rng.uniform(1.1, 1.6), math.cos(a + 0.5) * 0.65)
		p.append(limb(foot, knee, 0.13, 0.095, "mangrove_bark", lift=0.12, segs=7, steps=4))
		crown(p, knee, g, "mangrove_bark", 0.085, 2, "mangrove", rng, 0.7, lift=0.2, tip=0.02, heart=False)
	for k in range(40 if MID else 190):
		a = rng.uniform(0, 2 * math.pi)
		r = 0.4 + 2.9 * math.sqrt(rng.random())
		h = rng.uniform(0.12, 0.30)
		q = Piece("pneumato")
		vs = [q.bm.verts.new((math.sin(a) * r + math.sin(b) * 0.022, -0.05, math.cos(a) * r + math.cos(b) * 0.022)) for b in (0, 2.094, 4.189)]
		top = q.bm.verts.new((math.sin(a) * r + rng.uniform(-0.03, 0.03), h, math.cos(a) * r + rng.uniform(-0.03, 0.03)))
		for j in range(3):
			q.bm.faces.new((vs[j], vs[(j + 1) % 3], top))
		p.append(q)
	put("Mangrove", p)
	far("MangroveFar", 1.4, 0.15, [((0, 3.6, 0), 1.0, (3.2, 1.1, 3.2), "mangrove")], "mangrove_bark")


# ---------------------------------------------------------------- the garden beds

def bottlebrush():
	"""Bottlebrush: a loose leafy shrub of thin stems, a red bristly brush
	hanging near the end of every twig."""
	rng = random.Random(12)
	p = []
	spots = dome(13, 1.0, 1.0, 1.25, rng, 0.5, inner=0.2, low=0.55)
	for i in range(3):
		a = 2.1 * i
		p.append(limb((0, -0.03, 0), (math.sin(a) * 0.2, 0.75, math.cos(a) * 0.2), 0.05, 0.035, "bark", segs=5, steps=2))
	crown(p, (0, 0.65, 0), spots, "bark", 0.035, 5, "bottlebrush_leaf", rng, 0.9, lift=0.1, tip=0.01, heart=False)
	for k in range(34):
		q = spots[k % len(spots)]
		a = math.atan2(q[0], q[2]) + rng.uniform(-1.3, 1.3)
		el = rng.uniform(-0.45, 1.0)
		d = (math.sin(a) * math.cos(el), math.sin(el), math.cos(a) * math.cos(el))
		at = add(q[:3], d, q[3] * 0.85)
		# (a brush is crossed cards wearing the bristles, hanging out and down)
		g = norm(add(d, UP, -0.55))
		L = rng.uniform(0.26, 0.36)
		f = Piece("bottlebrush_red")
		f.lump, f.cards = (q[:3], (1.0, 1.0, 1.0), 0), (5, q[3])
		sd = norm(cross(g, (0.3, 0.2, 1.0)))
		sd2 = cross(g, sd)
		for j in range(2 if MID else 3):
			b = math.pi * j / 3
			w = tuple(sd[m] * math.cos(b) + sd2[m] * math.sin(b) for m in range(3))
			f.bm.faces.new([f.bm.verts.new(c) for c in (add(at, w, -L / 2), add(at, w, L / 2), add(add(at, w, L / 2), g, L), add(add(at, w, -L / 2), g, L))])
		p.append(f)
	put("Bottlebrush", p)


def lomandra():
	"""Lomandra tussock, the strappy clump in every council garden bed:
	a dense fountain of fine arching leaves, a few straw flower spikes in it."""
	rng = random.Random(13)
	p = []
	for k in range(130):
		a = k * 2.39996 + rng.uniform(-0.1, 0.1)
		u = (k + 0.5) / 130
		el = 1.5 - 0.85 * u
		d = (math.sin(a) * math.cos(el), math.sin(el), math.cos(a) * math.cos(el))
		q = 0.14 * math.sqrt(u)
		p.append(blade((math.sin(a) * q, -0.02, math.cos(a) * q), d, rng.uniform(0.75, 1.05), 0.013, "lomandra_dark" if k % 4 == 0 else "lomandra", droop=0.36 * u + 0.10, steps=3))
	for k in range(5):
		a = k * 1.3 + 0.4
		p.append(blade((0, 0, 0), (math.sin(a) * 0.3, 1.0, math.cos(a) * 0.3), 0.8, 0.016, "palm_dead", droop=0.06, steps=2))
	put("Lomandra", p)


def main():
	global MID
	reset()
	for f in (fig, jacaranda, lambda: poinciana(False), lambda: poinciana(True), gum, paperbark, tuckeroo, sheoak,
			cabbage_palm, foxtail_palm, pandanus, mangrove, bottlebrush, lomandra):
		f()
	MID = True
	for f in (fig, jacaranda, lambda: poinciana(False), lambda: poinciana(True), gum, paperbark, tuckeroo, sheoak, mangrove, bottlebrush):
		f()
	MID = False
	import bpy
	tot = 0
	for o in bpy.context.scene.objects:
		if o.type == "MESH":
			t = tri_count([o])
			tot += t
			if not o.name.endswith("Far"): print("  %-18s %5d triangles" % (o.name, t))
	print("  total %d" % tot)
	export_glb(OUT, uv=True, colors=True)
	print("wrote", OUT)


if __name__ == "__main__":
	main()
