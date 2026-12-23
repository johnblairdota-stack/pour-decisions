"""Tools and site props (assets/props/props.glb): each a top-level node the
game picks out by name with factory.gd's prop().

Run:  python tools/blender/props.py

The pump line's gear, the racking and the pokers are in line_gear.py. Origins
and reach match what the game expects of each (screed.gd, slump.gd,
shovel_crew.gd, finish_crew.gd ...). The painted surface is baked with them
into props_paint.webp (paint.py).
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
from kit import (arc_points, box, build, cylinder, export_glb, extrude, lathe, panel, reset,  # noqa: E402
	rounded_rect, sphere, tri_count, torus, tube)
import line_gear  # noqa: E402
import paint  # noqa: E402
from line_gear import rod, skin  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "props", "props.glb")

# Preview colours only: the game paints these from factory.gd (PROP_COLORS)
PALETTE = {
	"alu": "c9d1d8", "grip": "22262b", "steel": "afc0d2", "dark_steel": "6b7480", "machine": "ffc72c",
	"fuel": "e5383b", "rubber": "1d1f23", "pipe": "dce1e6", "pipe_end": "b9c0c7", "clamp": "8f9aa6", "wedge": "3b4046",
	"rust": "8a5a3a", "tray": "2f8f6b", "wet": "8f949b", "timber": "b98a55", "rope": "d9c27a", "chain_dark": "3a3f48",
	"red": "e5383b", "foam": "e0412f", "foam_dark": "b8301f", "nozzle": "ffc72c", "grille": "2b2b2b",
	"brass": "c9a24a", "air_red": "d8342c", "air_text": "d8342c", "air_sign": "f4f7fa", "gauge_face": "f4f7fa",
	"concrete": "b5b6b3", "rack_blue": "2f5fb3", "rack_orange": "f08a24", "iron": "aeb7c2", "ply": "c48d55",
	"engine": "70757b", "engine_white": "f0efe9", "sling": "2f9e55", "sling_tag": "f4f7fa", "bolt": "23272c",
	"bristle": "d8b56a", "tape_face": "ffc72c",
}


def put(name, pieces, at=(0, 0, 0), crease=38):
	return build(name, pieces, PALETTE, None, at=at, crease=crease)


# ---------------------------------------------------------------- the screeder's board

def screed_board():
	# 1 m of aluminium screed (the game stretches it to length): a box section
	# with a rib down each face, on a wider foot with a sharp striking edge
	body = rounded_rect(0.046, 0.1, 0.006, 2, 0, 0.005)
	foot = [(-0.03, -0.0675), (0.085, -0.0675), (0.09, -0.063), (0.088, -0.0575), (0.034, -0.050), (0.023, -0.040),
		(-0.023, -0.040), (-0.03, -0.047)]
	parts = [extrude(body, -0.5, 0.5, "alu"), extrude(foot, -0.5, 0.5, "alu")]
	for y in (-0.018, 0.03):
		parts.append(extrude(rounded_rect(0.053, 0.009, 0.003, 1, 0, y), -0.5, 0.5, "alu"))
	parts.append(extrude(rounded_rect(0.03, 0.008, 0.003, 1, 0, 0.056), -0.5, 0.5, "alu"))
	for x in (-0.499, 0.499):
		parts.append(box(0.006, 0.104, 0.05, "grip", at=(x, 0.005, 0)))
	put("ScreedBoard", parts)
	# A D-handle, bolted on top and leaning back
	pts = [(0, 0.0, 0.03), (0, 0.045, 0.012), (0, 0.07, -0.02), (0, 0.076, -0.07), (0, 0.065, -0.115), (0, 0.035, -0.142),
		(0, 0.0, -0.15)]
	parts = [tube(pts, 0.012, "alu", 8), tube(pts[2:5], 0.0175, "grip", 8)]
	for z in (0.025, -0.145):
		parts.append(box(0.05, 0.012, 0.05, "dark_steel", 0.003, at=(0, 0.0, z)))
		for x in (-0.017, 0.017):
			parts.append(cylinder(0.005, 0.006, "steel", 6, at=(x, 0.006, z)))
	put("ScreedHandle", parts)


# ---------------------------------------------------------------- slump test kit

def slump():
	"""The AS 1012.3.1 gear, life size (slump.gd draws the whole rig bigger):
	base plate, cone fittings, the 600 x 16 mm rod, scoop and tray."""
	plate = [panel(0.9, 0.012, 0.6, "steel", 0.003, at=(0, 0.009, 0))]
	for s in (-1, 1):
		for z in (-1, 1):
			plate.append(box(0.05, 0.02, 0.05, "dark_steel", 0.003, at=(s * 0.4, -0.005, z * 0.25)))
		plate.append(tube([(s * 0.42, 0.01, -0.11), (s * 0.42, 0.045, -0.1), (s * 0.42, 0.045, 0.1), (s * 0.42, 0.01, 0.11)],
			0.007, "dark_steel", 6))
	put("SlumpPlate", plate)
	# The cone's own metalwork: rolled rim, foot ring, the two foot rests and
	# the two lifting handles, the seam down the back. The game draws the cone
	# between them see-through, so the layers and the rod show.
	def wall(y):
		return 0.104 - 0.05 * y / 0.3
	k = [torus(wall(0.3) + 0.001, 0.004, "steel", 28, 6, at=(0, 0.3, 0)), torus(wall(0) + 0.002, 0.004, "steel", 32, 6, at=(0, 0.003, 0))]
	for s in (-1, 1):
		k.append(box(0.062, 0.004, 0.05, "steel", 0.001, at=(s * 0.138, 0.003, 0)))
		x = wall(0.2)
		k.append(tube([(s * x, 0.2, -0.034), (s * (x + 0.038), 0.206, -0.034), (s * (x + 0.045), 0.206, -0.026),
			(s * (x + 0.045), 0.206, 0.026), (s * (x + 0.038), 0.206, 0.034), (s * x, 0.2, 0.034)], 0.0048, "steel", 6))
		for z in (-0.034, 0.034):
			k.append(box(0.005, 0.03, 0.018, "steel", 0.001, at=(s * (x - 0.004), 0.2, z)))
	k.append(tube([(0, 0.003, -0.105), (0, 0.298, -0.055)], 0.0022, "steel", 5))
	put("SlumpCone", k)
	# The rod, rounded at both ends, standing on y = 0
	put("SlumpRod", [lathe([(0.0, 0.0), (0.005, 0.0012), (0.008, 0.007), (0.008, 0.593), (0.005, 0.5988), (0.0, 0.6)], 10, "steel")])
	# The mixing tray the sample's carried in, concrete in it
	tray = lathe([(0.0, 0.012), (0.17, 0.012), (0.185, 0.02), (0.225, 0.155), (0.245, 0.158), (0.246, 0.163), (0.222, 0.163),
		(0.180, 0.026), (0.0, 0.018)], 4, "tray", cap_top=False, cap_bottom=False)
	tray.rot("y", math.pi / 4).scale(1.16, 1, 0.84)
	parts = [tray]
	for s in (-1, 1):
		parts.append(tube([(s * 0.197, 0.15, -0.05), (s * 0.232, 0.147, -0.045), (s * 0.232, 0.147, 0.045), (s * 0.197, 0.15, 0.05)],
			0.005, "dark_steel", 6))
	put("SlumpTray", parts)
	rng = random.Random(6)
	bumps = [(rng.uniform(-0.17, 0.17), rng.uniform(-0.12, 0.12), rng.uniform(0.008, 0.026)) for _ in range(26)]

	def heap(u, v):
		x, z = (u - 0.5) * 0.345, (v - 0.5) * 0.25
		edge = min(1.0, 5.0 * min(u, 1 - u, v, 1 - v))
		return (x, 0.125 + 0.03 * edge + sum(h * math.exp(-((x - a) ** 2 + (z - b) ** 2) / 0.0007) for a, b, h in bumps) * 0.7 * edge, z)
	parts = [skin(heap, 20, 14, 0.004, "wet")]
	for _ in range(24):
		u, v = rng.uniform(0.08, 0.92), rng.uniform(0.08, 0.92)
		x, y, z = heap(u, v)
		parts.append(sphere(rng.uniform(0.006, 0.011), "wet", 6, 4, at=(x, y + 0.003, z), s=(1.2, 0.8, 1)))
	put("SlumpTrayMix", parts)
	# The scoop: a rolled sheet trough cut back at the lip (+x), a round back and a turned handle
	def trough(u, v):
		open_ = 1.0 if u < 0.4 else 1.0 - 0.55 * (u - 0.4) / 0.6
		a = (v - 0.5) * 2 * math.radians(108) * open_
		return (-0.045 + u * 0.15, 0.036 - 0.036 * math.cos(a) - 0.036, 0.036 * math.sin(a))
	back = lathe([(0.0, 0.0), (0.034, 0.0), (0.036, 0.004), (0.0, 0.008)], 14, "alu").rot("z", math.pi / 2).move(-0.044, 0, 0)
	grip = lathe([(0.0, 0.0), (0.009, 0.002), (0.0125, 0.03), (0.010, 0.075), (0.013, 0.095), (0.0, 0.102)], 10, "alu")
	put("SlumpScoop", [skin(trough, 8, 12, 0.0022, "alu"), back, grip.rot("z", math.pi / 2 - 0.12).move(-0.05, 0.004, 0)])


# ---------------------------------------------------------------- hand tools and gear

def hand_tools():
	"""The square-mouth shovel, standing up: the blade's lip at y = 0."""
	def blade(u, v):
		x = (u - 0.5) * 0.25
		k = abs(2 * u - 1)
		side = 0.032 * k ** 4 * min(1.0, 0.25 + v)             # turned-up sides
		return (x * (1.0 - 0.06 * v), v * 0.3, 0.012 + side - 0.02 * v * (1 - k * k) + 0.03 * max(0.0, v - 0.75) * (1 - k))
	parts = [skin(blade, 12, 8, 0.004, "dark_steel")]
	parts.append(box(0.2, 0.012, 0.022, "dark_steel", 0.003, at=(0, 0.3, 0.012)))       # the tread
	socket = lathe([(0.0, 0.0), (0.012, 0.0), (0.021, 0.07), (0.0225, 0.27), (0.0, 0.27)], 10, "dark_steel")
	parts.append(socket.rot("x", 0.1).move(0, 0.2, -0.004))
	pts = [(0, 0.42, 0.018), (0, 0.6, 0.032), (0, 0.9, 0.026), (0, 1.2, 0.010)]
	parts.append(tube(pts, 0.0175, "timber", 10))
	parts.append(tube([(0, 1.19, 0.01), (0, 1.24, 0.01)], 0.022, "grip", 10))
	parts.append(tube([(0, 1.23, 0.01), (-0.045, 1.265, 0.01), (-0.06, 1.33, 0.01), (0.06, 1.33, 0.01), (0.045, 1.265, 0.01), (0, 1.23, 0.01)],
		0.0115, "grip", 8))
	put("Shovel", parts)
	# The finishing broom's head: a timber block of stiff bristle on a bracket.
	# Bristle tips at y = 0; the game puts the handle on. Length along x.
	W = 0.9
	parts = [panel(W, 0.045, 0.085, "timber", 0.01, at=(0, 0.125, 0))]
	rng = random.Random(2)
	n = 30
	for i in range(n):
		for j in range(4):
			x = (i + 0.5) / n * (W - 0.03) - (W - 0.03) / 2
			z = (j - 1.5) * 0.02
			t = lathe([(0.0065, 0.105), (0.010, 0.0)][::-1], 5, "bristle", cap_top=False)
			dx, dz = rng.uniform(-0.006, 0.006), rng.uniform(-0.006, 0.006) + 0.12 * z
			t.warp(lambda v, dx=dx, dz=dz: (v.x + dx * (0.105 - v.y) * 9, v.y, v.z + dz * (0.105 - v.y) * 9))
			parts.append(t.move(x, 0, z))
	parts.append(box(0.1, 0.008, 0.075, "dark_steel", 0.002, at=(0, 0.151, 0)))
	parts.append(tube([(0, 0.15, 0.0), (0, 0.19, -0.02), (0, 0.24, -0.055)], 0.02, "dark_steel", 8))
	for s in (-1, 1):
		parts.append(tube([(s * 0.28, 0.146, -0.01), (s * 0.02, 0.205, -0.03)], 0.007, "dark_steel", 6))
	put("BroomHead", parts)


def rigging():
	# Bow shackle: the bow, its two ears and the screw pin with its flat eye
	bow = tube([(-0.034, -0.012, 0), (-0.034, 0.02, 0)] + arc_points((0, 0.07, 0), 0.05, -math.pi / 2 - 0.45, math.pi / 2 + 0.45, 14, plane="xy") +
		[(0.034, 0.02, 0), (0.034, -0.012, 0)], 0.0105, "red", 8)
	parts = [bow]
	for s in (-1, 1):
		parts.append(rod(0.02, 0.02, "red", 12, 0.003).rot("z", math.pi / 2).move(s * 0.034, 0.0, 0))
	parts.append(rod(0.0105, 0.105, "steel", 10, 0.002).rot("z", math.pi / 2).move(0.004, 0, 0))
	parts.append(torus(0.011, 0.005, "steel", 10, 5).rot("x", math.pi / 2).move(0.066, 0, 0))
	put("Shackle", parts)


def finishing_and_washout():
	# The bull float, in two parts so the game can tilt the blade on its
	# knuckle as the pole's pushed and pulled. The head: magnesium blade with
	# its edges turned up, a ribbed back and the tilting bracket; origin at
	# the bracket's pivot, blade underneath, long edge along x.
	fblade = box(1.2, 0.012, 0.2, "alu", bevel=0.004, at=(0, -0.064, 0))
	fblade.warp(lambda v: (v.x, v.y + 0.02 * (abs(v.z) / 0.1) ** 3, v.z))
	ribs = [box(1.1, 0.014, 0.012, "alu", bevel=0.003, at=(0, -0.052, z)) for z in (-0.05, 0.05)]
	ends = [box(0.012, 0.018, 0.18, "alu", bevel=0.003, at=(x, -0.05, 0)) for x in (-0.58, 0.58)]
	base = box(0.16, 0.014, 0.08, "dark_steel", bevel=0.004, at=(0, -0.05, 0))
	cheeks = [box(0.012, 0.05, 0.05, "dark_steel", bevel=0.004, at=(x, -0.025, 0)) for x in (-0.03, 0.03)]
	knuckle = rod(0.022, 0.09, "dark_steel", 10).rot("z", math.pi / 2)
	socket = rod(0.026, 0.12, "dark_steel", 10).rot("x", math.pi / 2).move(0, 0, -0.07)
	put("BullFloatHead", [fblade, *ribs, *ends, base, *cheeks, knuckle, socket])
	# The pole: three snap-together alloy sections, 4.8 m, from the bracket
	# end (origin) back along -z to a rubber grip
	pole = [rod(0.019, 4.8, "alu", 10).rot("x", math.pi / 2).move(0, 0, -2.4)]
	for z in (-1.6, -3.2):
		pole.append(rod(0.024, 0.08, "dark_steel", 10).rot("x", math.pi / 2).move(0, 0, z))
		pole.append(cylinder(0.006, 0.05, "steel", 6).move(0, 0.02, z + 0.02))
	pole.append(rod(0.026, 0.3, "grip", 10).rot("x", math.pi / 2).move(0, 0, -4.65))
	pole.append(sphere(0.027, "grip", 10, 6, at=(0, 0, -4.8)))
	put("BullFloatPole", pole)
	# Washout sponge ball: soft red foam, about 150 mm, lumpy and open-celled
	rng = random.Random(11)
	bumps = [(rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(0.004, 0.009)) for _ in range(40)]
	ball = sphere(0.075, "foam", 24, 14)
	def lumpy(v):
		n = math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z) or 1.0
		d = sum(b[3] * max(0.0, (v.x * b[0] + v.y * b[1] + v.z * b[2]) / n / math.sqrt(b[0] ** 2 + b[1] ** 2 + b[2] ** 2) - 0.8) * 5
			for b in bumps)
		k = (n + d - 0.006) / n
		return (v.x * k, v.y * k, v.z * k)
	ball.warp(lumpy)
	pores = []
	for _ in range(26):
		a = rng.uniform(0, 2 * math.pi)
		y = rng.uniform(-0.9, 0.9)
		r = math.sqrt(1 - y * y) * 0.071
		pores.append(sphere(rng.uniform(0.006, 0.011), "foam_dark", 6, 4, at=(math.cos(a) * r, y * 0.071, math.sin(a) * r)))
	put("SpongeBall", [ball, *pores], at=(0, 0.075, 0))
	# Wash-down gun: a trigger nozzle on the end of the truck's hose. Origin
	# in the hand at the grip; it sprays forward along -z from the tip at
	# (0, 0.07, -0.3); the hose leaves from the bottom of the grip.
	grip = box(0.035, 0.13, 0.045, "nozzle", bevel=0.012, at=(0, -0.02, 0))
	grip.rot("x", 0.25)
	body = rod(0.026, 0.16, "nozzle", 12, bevel=0.006).rot("x", math.pi / 2).move(0, 0.07, -0.06)
	trigger = box(0.018, 0.1, 0.02, "grip", bevel=0.006, at=(0, 0.0, -0.05))
	trigger.rot("x", 0.35)
	guard = tube([(0, 0.04, -0.12), (0, -0.04, -0.1), (0, -0.07, -0.02)], 0.006, "grip", 6)
	barrel = rod(0.014, 0.12, "brass", 10).rot("x", math.pi / 2).move(0, 0.07, -0.2)
	tip = lathe([(0.0, 0.0), (0.022, 0.0), (0.03, 0.03), (0.024, 0.04), (0.0, 0.04)], 14, "nozzle")
	tip.rot("x", -math.pi / 2).move(0, 0.07, -0.26)
	cuff = cylinder(0.02, 0.05, "brass", 10).move(0, -0.1, 0.02)
	put("HoseGun", [grip, body, trigger, guard, barrel, tip, cuff])
	# The end of the second tag line where it's tied to the climb section:
	# a rope eye with its whipping, round a little shackle. Origin at the
	# shackle pin; the rope hangs down -y (rope_fx draws the rest).
	eye = torus(0.04, 0.011, "rope", 14, 6).rot("x", math.pi / 2).scale(1, 1.5, 1).move(0, -0.08, 0)
	whip = rod(0.016, 0.06, "grip", 8).move(0, -0.17, 0)
	tail = rod(0.012, 0.25, "rope", 6).move(0, -0.32, 0)
	bow = tube(arc_points((0, -0.02, 0), 0.03, -math.pi / 2 - 0.3, math.pi / 2 + 0.3, 10, plane="xy"), 0.007,
		"red", 6)
	pin = rod(0.008, 0.09, "steel", 8).rot("z", math.pi / 2).move(0.0, 0.0, 0)
	put("TagLineEye", [eye, whip, tail, bow, pin])


# Stroke letters on a 2 x 4 grid, for signs: each a list of (x0, y0, x1, y1)
LETTERS = {
	"F": [(0, 0, 0, 4), (0, 4, 2, 4), (0, 2, 1.6, 2)],
	"R": [(0, 0, 0, 4), (0, 4, 1.6, 4), (2, 3.6, 2, 2.4), (0, 2, 1.6, 2), (0.9, 2, 2, 0)],
	"E": [(0, 0, 0, 4), (0, 4, 2, 4), (0, 2, 1.6, 2), (0, 0, 2, 0)],
	"A": [(0, 0, 1, 4), (1, 4, 2, 0), (0.5, 1.6, 1.5, 1.6)],
	"I": [(1, 0, 1, 4), (0.4, 4, 1.6, 4), (0.4, 0, 1.6, 0)],
	"P": [(0, 0, 0, 4), (0, 4, 1.6, 4), (2, 3.6, 2, 2.4), (0, 2, 1.6, 2)],
	"S": [(2, 4, 0.3, 4), (0, 3.7, 0, 2.3), (0.3, 2, 1.7, 2), (2, 1.7, 2, 0.3), (1.7, 0, 0, 0)],
}


def sign_text(text, cx, cy, z, h, mat, depth=0.006, facing=1):
	"""Block capitals `h` high centred on (cx, cy), standing proud of a sign
	face at z (facing +z, or -z with facing=-1)."""
	u = h / 4.0
	stroke = u * 0.7
	adv = 2.8 * u
	width = adv * len(text) - 0.8 * u
	out = []
	for i, ch in enumerate(text):
		x0 = cx - width / 2 + i * adv
		for a, b, c, d in LETTERS.get(ch, []):
			ax, ay = x0 + a * u, cy - h / 2 + b * u
			bx, by = x0 + c * u, cy - h / 2 + d * u
			ln = math.hypot(bx - ax, by - ay) + stroke
			pc = box(ln, stroke, depth, mat).rot("z", math.atan2(by - ay, (bx - ax) * facing))
			out.append(pc.move((ax + bx) / 2 * facing, (ay + by) / 2, z + facing * depth / 2))
	return out


def air():
	# The free air post at the 4x4 park gate: a steel post on a concrete
	# footing, the red compressor head with its dial and the FREE AIR sign
	# on both sides, the coiled hose hanging off a hook, the chuck on its end.
	# Origin on the ground at the footing's middle, front (the dial) to +z.
	p = [box(0.4, 0.12, 0.4, "concrete", bevel=0.02, at=(0, 0.06, 0))]
	p.append(box(0.1, 1.1, 0.1, "dark_steel", bevel=0.01, at=(0, 0.66, 0)))
	head = (0, 1.32, 0)
	p.append(box(0.36, 0.42, 0.24, "air_red", bevel=0.04, at=head))
	p.append(box(0.4, 0.04, 0.28, "dark_steel", bevel=0.01, at=(0, 1.55, 0)))
	# the dial and the + / - buttons on the front
	p.append(cylinder(0.075, 0.03, "dark_steel", 20).rot("x", math.pi / 2).move(0, 1.38, 0.12))
	p.append(cylinder(0.065, 0.004, "gauge_face", 20).rot("x", math.pi / 2).move(0, 1.38, 0.149))
	for k in range(9):
		a = math.radians(-120 + 30 * k)
		p.append(box(0.004, 0.014, 0.003, "grip").rot("z", -a).move(math.sin(a) * 0.052, 1.38 + math.cos(a) * 0.052, 0.152))
	p.append(box(0.004, 0.05, 0.003, "red").rot("z", -0.6).move(0.012, 1.395, 0.154))
	for x, ch in ((-0.1, "+"), (0.1, "-")):
		p.append(cylinder(0.025, 0.02, "machine", 12).rot("x", math.pi / 2).move(x, 1.22, 0.12))
		p.append(box(0.022, 0.005, 0.003, "grip", at=(x, 1.22, 0.142)))
		if ch == "+":
			p.append(box(0.005, 0.022, 0.003, "grip", at=(x, 1.22, 0.142)))
	# the sign board on top, both faces
	p.append(box(0.6, 0.2, 0.03, "air_sign", bevel=0.01, at=(0, 1.72, 0)))
	p.append(box(0.04, 0.06, 0.04, "dark_steel", at=(0, 1.6, 0)))
	for f in (1, -1):
		p.append(box(0.58, 0.035, 0.004, "air_red", at=(0, 1.645, f * 0.017)))
		p += sign_text("FREE AIR", 0, 1.745, f * 0.015, 0.08, "air_text", facing=f)
	# the hook and the coiled hose hanging from it, its end and chuck
	p.append(tube([(0.18, 1.2, 0.0), (0.26, 1.2, 0.0), (0.27, 1.25, 0.0)], 0.01, "dark_steel", 6))
	pts = []
	for k in range(70):
		t = k / 69
		a = t * 2 * math.pi * 5
		pts.append((0.31 + 0.03 * math.cos(a), 1.2 - 0.17 - 0.15 * math.cos(a) - t * 0.02, 0.15 * math.sin(a) * 0.35 + t * 0.03))
	pts += [(0.31, 0.95, 0.06), (0.3, 0.75, 0.1), (0.3, 0.62, 0.12)]
	p.append(tube(pts, 0.011, "rubber", 6))
	p.append(cylinder(0.016, 0.07, "brass", 10).move(0.3, 0.55, 0.12))
	p.append(tube([(0.0, 1.12, -0.1), (0.15, 1.2, -0.08), (0.24, 1.2, -0.02)], 0.012, "rubber", 6))
	put("AirPost", p)
	# A tyre deflator: a dial gauge with a short hose to a brass chuck that
	# screws onto the valve, and the bleed button. Origin at the dial's
	# middle, face to +z, the chuck below it (about 0.25 m long all up).
	d = [cylinder(0.035, 0.03, "air_red", 20, bevel=0.008).rot("x", math.pi / 2).move(0, 0, -0.015)]
	d.append(cylinder(0.03, 0.003, "gauge_face", 20).rot("x", math.pi / 2).move(0, 0, 0.016))
	for k in range(7):
		a = math.radians(-120 + 40 * k)
		d.append(box(0.002, 0.008, 0.002, "grip").rot("z", -a).move(math.sin(a) * 0.024, math.cos(a) * 0.024, 0.018))
	d.append(box(0.002, 0.024, 0.002, "red").rot("z", 0.9).move(-0.008, 0.006, 0.019))
	d.append(cylinder(0.009, 0.03, "brass", 10).move(0, -0.06, 0))
	d.append(cylinder(0.008, 0.02, "machine", 10).rot("z", math.pi / 2).move(0.02, -0.05, 0))
	d.append(tube([(0, -0.06, 0), (0.0, -0.1, 0.0), (0.02, -0.16, 0.01), (0.0, -0.21, 0.0)], 0.007, "rubber", 6))
	d.append(cylinder(0.009, 0.04, "brass", 10).move(0, -0.25, 0))
	d.append(cylinder(0.005, 0.012, "steel", 8).move(0, -0.262, 0))
	put("Deflator", d)


def main():
	reset()
	screed_board()
	line_gear.drive_unit(put)
	line_gear.poker_head(put)
	line_gear.engine_poker(put)
	line_gear.clamp_half(put, "ClampHalfA", 1)
	line_gear.clamp_half(put, "ClampHalfB", -1)
	line_gear.wedge(put)
	line_gear.pipe(put)
	line_gear.hammer(put)
	line_gear.racking(put)
	line_gear.slings(put)
	line_gear.bolt_bag(put)
	slump()
	hand_tools()
	rigging()
	finishing_and_washout()
	air()
	import bpy
	for o in bpy.context.scene.objects:
		if o.type == "MESH":
			print("  %-14s %5d triangles" % (o.name, tri_count([o])))
		if o.name.startswith(("Slump", "Clamp", "Shovel", "Hammer")):
			o["texels"] = 2.5
		elif o.name in ("Racking", "RackRoof"):
			o["texels"] = 0.6
	if "--quick" not in sys.argv:
		paint.bake(OUT.replace(".glb", "_paint.webp"), mud=0.35, scale=2.0)
	export_glb(OUT, ao=True, uv="--quick" not in sys.argv)
	print("wrote", OUT)


if __name__ == "__main__":
	main()
