"""The crew's tattoos: one sheet, eight drawings side by side (assets/crew/ink.png).

Run:  python tools/looks/ink.py

Each drawing wraps once round a limb (left to right, the outside of the limb in
the middle) and runs down it (top to bottom). Alpha is where the ink is. The
ideas are the ones you see on site: flash roses and skulls, a cockatoo, a bin
chicken, native flowers, the Southern Cross, a faded anchor and MUM. No designs
that belong to a culture (no moko, no Aboriginal or Torres Strait art).

Order, as scripts/crew_look.gd INK has them:
  0 sleeve   roses, skull, compass, waves: a full blackwork sleeve
  1 sleeve2  the other arm: snake, dagger, chain, clouds
  2 flora    banksia, wattle and gum leaves, some colour
  3 old      a faded anchor, swallow and MUM banner
  4 ibis     a bin chicken on a wheelie bin
  5 cross    Southern Cross and lightning
  6 cocky    a sulphur-crested cockatoo and leaves
  7 bands    solid bands and barbed wire
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFont

W, H, SS = 256, 384, 4
INK = (26, 34, 44, 255)
OLD = (44, 74, 86, 205)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "crew", "ink.png")


class Sheet:
	def __init__(self, ink=INK):
		self.im = Image.new("RGBA", (W * SS, H * SS), ink[:3] + (0,))
		self.d = ImageDraw.Draw(self.im)
		self.ink = ink

	def p(self, pts):
		return [(x * SS, y * SS) for x, y in pts]

	def line(self, pts, w=2.0, c=None):
		self.d.line(self.p(pts), fill=c or self.ink, width=max(1, int(w * SS)), joint="curve")

	def poly(self, pts, c=None):
		self.d.polygon(self.p(pts), fill=c or self.ink)

	def clear(self, pts):
		self.d.polygon(self.p(pts), fill=self.ink[:3] + (0,))

	def dot(self, x, y, r, c=None):
		self.d.ellipse([(x - r) * SS, (y - r) * SS, (x + r) * SS, (y + r) * SS], fill=c or self.ink)

	def ring(self, x, y, r, w=2.0, c=None):
		self.d.ellipse([(x - r) * SS, (y - r) * SS, (x + r) * SS, (y + r) * SS], outline=c or self.ink, width=max(1, int(w * SS)))

	def hole(self, x, y, r):
		self.dot(x, y, r, self.ink[:3] + (0,))

	def text(self, x, y, s, size, c=None):
		f = ImageFont.load_default(size * SS)
		self.d.text((x * SS, y * SS), s, font=f, fill=c or self.ink, anchor="mm")

	def done(self):
		return self.im.resize((W, H), Image.LANCZOS)


def blob(x, y, r, n, amp, k, rot=0.0):
	return [(x + math.cos(a) * r * (1 + amp * math.sin(a * k + rot)), y + math.sin(a) * r * (1 + amp * math.sin(a * k + rot)))
		for a in [2 * math.pi * i / n for i in range(n)]]


def leaf(s, x, y, ang, ln, w, c=None, vein=True):
	ca, sa = math.cos(ang), math.sin(ang)
	pts = []
	for k in range(13):
		u = k / 12
		pts.append((u * ln, math.sin(math.pi * u ** 0.8) * w))
	pts += [(p[0], -p[1]) for p in reversed(pts)]
	s.poly([(x + a * ca - b * sa, y + a * sa + b * ca) for a, b in pts], c)
	if vein:
		s.line([(x, y), (x + ln * 0.85 * ca, y + ln * 0.85 * sa)], 1.6, s.ink[:3] + (0,))


def rose(s, x, y, r, red=None):
	for k in range(5):
		leaf(s, x, y, k * 1.26 + 0.4, r * 1.75, r * 0.34)
	s.hole(x, y, r * 1.08)
	s.poly(blob(x, y, r, 40, 0.07, 5), red)
	for i, q in enumerate((0.80, 0.58, 0.36, 0.16)):
		pts = blob(x, y, r * q, 40, 0.10, 3 + i % 2, i * 1.3)
		s.line(pts[:33], r * 0.10, s.ink[:3] + (0,))
	if red:
		s.line(blob(x, y, r, 40, 0.07, 5) + blob(x, y, r, 40, 0.07, 5)[:1], 2.2)


def skull(s, x, y, r):
	s.poly(blob(x, y, r, 40, 0.0, 1))
	s.poly([(x - r * .62, y + r * .5), (x + r * .62, y + r * .5), (x + r * .5, y + r * 1.4), (x - r * .5, y + r * 1.4)])
	s.poly(blob(x, y - r * .02, r * .86, 40, 0.0, 1), s.ink[:3] + (0,))
	s.clear([(x - r * .5, y + r * .5), (x + r * .5, y + r * .5), (x + r * .4, y + r * 1.28), (x - r * .4, y + r * 1.28)])
	for q in (-1, 1):
		s.dot(x + q * r * .37, y + r * .12, r * .27)
	s.poly([(x, y + r * .34), (x - r * .13, y + r * .66), (x + r * .13, y + r * .66)])
	for k in range(-2, 3):
		s.line([(x + k * r * .17, y + r * .84), (x + k * r * .16, y + r * 1.22)], 1.8)
	s.line([(x - r * .42, y + r * 1.02), (x + r * .42, y + r * 1.02)], 1.6)


def star(s, x, y, r, n=7, inner=0.45, c=None):
	pts = []
	for k in range(n * 2):
		a = -math.pi / 2 + math.pi * k / n
		q = r if k % 2 == 0 else r * inner
		pts.append((x + math.cos(a) * q, y + math.sin(a) * q))
	s.poly(pts, c)


def fill(s, rng, n):
	"""The shading between the pictures: whip-shaded dots and little leaves."""
	a = s.im.split()[3]
	for _ in range(n):
		x, y = rng.uniform(0, W), rng.uniform(0, H)
		if a.getpixel((min(W * SS - 1, int(x * SS)), min(H * SS - 1, int(y * SS)))) == 0:
			s.dot(x, y, rng.uniform(0.8, 2.1))


def sleeve():
	s, rng = Sheet(), random.Random(4)
	rose(s, 128, 62, 34)
	rose(s, 30, 120, 28)
	rose(s, 226, 40, 24)
	skull(s, 132, 164, 34)
	x, y = 218, 160       # a compass
	s.ring(x, y, 32, 3.0)
	s.ring(x, y, 25, 1.4)
	star(s, x, y, 30, 4, 0.22)
	rose(s, 74, 240, 27)
	rose(s, 180, 262, 30)
	for k in range(5):     # waves to the wrist
		for j in range(9):
			cx, cy = j * 30 + (k % 2) * 15, 312 + k * 17
			s.poly(blob(cx, cy, 15, 20, 0, 1))
			s.poly(blob(cx, cy + 4, 11, 20, 0, 1), s.ink[:3] + (0,))
			s.line([(cx - 6, cy + 5), (cx, cy + 1), (cx + 6, cy + 5)], 2.0)
	for k in range(26):
		leaf(s, rng.uniform(0, W), rng.uniform(10, 290), rng.uniform(0, 6.3), rng.uniform(16, 28), 4.5, vein=False)
	fill(s, rng, 900)
	return s.done()


def sleeve2():
	s, rng = Sheet(), random.Random(8)
	path = [(128 + 78 * math.sin(k * 0.11), 14 + k * 3.7) for k in range(96)]   # a snake down the arm
	for i, (x, y) in enumerate(path):
		s.dot(x, y, 12.5 * min(1, (97 - i) / 30))
	for i in range(0, 92, 3):
		s.hole(*path[i], 5.2 * min(1, (97 - i) / 30))
		s.dot(*path[i], 2.3)
	x, y = path[0]
	s.poly([(x - 16, y + 8), (x, y - 14), (x + 18, y + 6), (x, y + 18)])
	s.poly([(120, 90), (136, 90), (131, 300), (128, 318), (125, 300)])     # a dagger through it
	s.line([(98, 90), (158, 90)], 9)
	s.line([(128, 88), (128, 52)], 8)
	s.dot(128, 48, 8)
	s.line([(128, 104), (128, 296)], 1.6, s.ink[:3] + (0,))
	rose(s, 36, 60, 26)
	rose(s, 222, 212, 30)
	rose(s, 40, 300, 28)
	skull(s, 218, 92, 24)
	for j in range(14):
		s.ring(8 + j * 19, 366, 9, 3.2)
	for k in range(30):
		leaf(s, rng.uniform(0, W), rng.uniform(10, 340), rng.uniform(0, 6.3), rng.uniform(16, 28), 4.5, vein=False)
	fill(s, rng, 800)
	return s.done()


def flora():
	s, rng = Sheet(), random.Random(2)
	red, gold, green = (170, 62, 48, 235), (206, 150, 44, 235), (72, 104, 72, 230)
	s.line([(120, 6), (108, 90), (140, 190), (118, 290), (130, 376)], 4)
	for k in range(18):
		y = 20 + k * 20
		side = 1 if k % 2 else -1
		leaf(s, 122 + 8 * math.sin(k), y, 1.57 - side * rng.uniform(0.7, 1.2), rng.uniform(42, 62), 7.5, green)
	for x, y, r in ((92, 78, 30), (170, 214, 34)):     # banksias
		s.poly([(x + math.cos(a) * r * .72, y + math.sin(a) * r * 1.35) for a in [k * .2 for k in range(32)]], gold)
		for i in range(-5, 6):
			for j in range(-3, 4):
				if (i / 5.5) ** 2 + (j / 3.6) ** 2 < 1:
					s.dot(x + j * r * .2 + (i % 2) * 3, y + i * r * .24, 2.1)
		s.line([(x + math.cos(a) * r * .74, y + math.sin(a) * r * 1.37) for a in [k * .2 for k in range(33)]], 2.4)
	for x, y in ((196, 80), (62, 206)):     # waratahs
		for k in range(11):
			leaf(s, x, y + 12, -math.pi / 2 + (k - 5) * 0.3, 34, 5.5, red, False)
		s.poly(blob(x, y, 13, 24, 0.08, 8), red)
		s.line(blob(x, y, 13, 24, 0.08, 8), 1.8)
	for _ in range(46):     # wattle
		s.dot(rng.uniform(40, 216), rng.uniform(290, 372), rng.uniform(3, 5), gold)
	return s.done()


def old():
	s = Sheet(OLD)
	x = 128
	s.ring(x, 74, 11, 5)     # the anchor
	s.line([(x, 84), (x, 186)], 8)
	s.line([(x - 28, 102), (x + 28, 102)], 7)
	s.line([(x + math.cos(a) * 48, 146 + math.sin(a) * 42) for a in [0.15 + k * (math.pi - 0.3) / 14 for k in range(15)]], 8)
	for q in (-1, 1):
		s.poly([(x + q * 60, 158), (x + q * 38, 156), (x + q * 50, 134)])
	s.line([(x - 26 + 13 * math.sin(k * .8), 90 + k * 9) for k in range(11)], 3)
	s.poly([(70, 208), (186, 208), (200, 224), (186, 240), (70, 240), (56, 224)])     # the banner
	s.text(128, 224, "MUM", 26, OLD[:3] + (0,))
	s.poly([(24, 300), (92, 272), (66, 300), (108, 316), (64, 318), (52, 344), (46, 314)])     # a swallow
	s.poly([(168, 330), (206, 288), (204, 318), (238, 322), (204, 332), (200, 356), (190, 334)])
	for px, py, r in ((216, 60, 8), (216, 140, 10), (190, 96, 7), (240, 90, 7), (228, 112, 4)):
		star(s, px, py, r * 1.5, 7, .5)
	return s.done()


def ibis():
	s = Sheet()
	x = 124
	s.poly([(x - 44, 250), (x + 48, 250), (x + 38, 366), (x - 34, 366)])     # the wheelie bin
	s.clear([(x - 36, 262), (x + 40, 262), (x + 32, 358), (x - 28, 358)])
	s.poly([(x - 52, 236), (x + 56, 236), (x + 52, 252), (x - 48, 252)], (170, 52, 44, 235))
	for k in range(3):
		s.line([(x - 18 + k * 20, 272), (x - 15 + k * 18, 350)], 3)
	s.dot(x + 34, 362, 9)
	s.poly([(x - 52, 176), (x - 20, 132), (x + 30, 134), (x + 52, 160), (x + 36, 190), (x - 10, 200)])     # the body
	s.clear([(x - 34, 174), (x - 14, 144), (x + 24, 144), (x + 38, 162), (x + 26, 180), (x - 8, 188)])
	for k in range(5):
		s.line([(x - 56 + k * 5, 172 + k * 5), (x - 82 + k * 9, 190 + k * 5)], 4.5)     # black tail plumes
		s.line([(x - 18 + k * 9, 160 + k), (x - 26 + k * 9, 178)], 2)
	s.line([(x + 40, 148), (x + 62, 122), (x + 54, 92), (x + 62, 70)], 12)     # neck
	s.dot(x + 64, 62, 13)
	s.line([(x + 72 + 40 * math.sin(k * .16), 62 + k * 7.2) for k in range(11)], 6.5)     # the long curved bill
	s.hole(x + 67, 58, 2.6)
	s.line([(x - 2, 196), (x - 6, 236)], 5)
	s.line([(x + 18, 194), (x + 20, 236)], 5)
	return s.done()


def cross():
	s = Sheet()
	for x, y, r, n in ((128, 306, 30, 7), (74, 176, 24, 7), (128, 64, 26, 7), (184, 142, 23, 7), (154, 212, 13, 5)):
		star(s, x, y, r, n, .48)
		s.hole(x, y, r * .2)
	for q in ((18, 60), (214, 236)):
		x, y = q
		s.poly([(x + 14, y), (x - 6, y + 44), (x + 8, y + 44), (x - 8, y + 92), (x + 30, y + 32), (x + 14, y + 32), (x + 28, y)])
	rng = random.Random(3)
	fill(s, rng, 160)
	return s.done()


def cocky():
	s, rng = Sheet(), random.Random(6)
	x, y = 128, 150
	yellow, green = (214, 170, 48, 240), (72, 104, 72, 230)
	for k in range(16):
		leaf(s, x + rng.uniform(-20, 20), 210 + rng.uniform(-10, 120), rng.uniform(0, 6.3), rng.uniform(40, 64), 8, green)
	body = [(x - 20, y - 76), (x + 18, y - 82), (x + 38, y - 54), (x + 34, y - 10), (x + 48, y + 60), (x + 20, y + 130), (x - 18, y + 176), (x - 24, y + 110), (x - 44, y + 50), (x - 36, y - 14), (x - 36, y - 50)]
	s.poly(body, (232, 230, 220, 235))
	s.line(body + body[:2], 4.2)
	for k in range(5):     # the crest up
		s.line([(x - 6 + k * 5, y - 78), (x - 40 + k * 11, y - 112 - 8 * math.sin(k)), (x - 52 + k * 13, y - 112 + abs(k - 2) * 3)], 6.5, yellow)
		s.line([(x - 9 + k * 5, y - 78), (x - 44 + k * 11, y - 114 - 8 * math.sin(k))], 1.8)
	s.poly([(x + 34, y - 58), (x + 60, y - 48), (x + 56, y - 24), (x + 46, y - 34), (x + 34, y - 32)])
	s.dot(x + 18, y - 52, 5.5)
	for i in range(6):
		for j in range(4):
			cx, cy = x - 26 + j * 17 + (i % 2) * 8, y + 4 + i * 19
			s.line([(cx - 8, cy), (cx, cy + 9), (cx + 8, cy)], 2.2)
	fill(s, rng, 120)
	return s.done()


def bands():
	s = Sheet()
	for y0, y1 in ((26, 74), (86, 94), (276, 284), (296, 350)):
		s.poly([(0, y0), (W, y0), (W, y1), (0, y1)])
	for y, q in ((150, 1), (215, -1)):     # barbed wire, twice round
		s.line([(x, y + 7 * math.sin(x * 2 * math.pi / 32)) for x in range(0, W + 1, 2)], 4)
		s.line([(x, y - 7 * math.sin(x * 2 * math.pi / 32)) for x in range(0, W + 1, 2)], 4)
		for x in range(16, W, 48):
			s.line([(x - 10, y - 20 * q), (x + 8, y + 20 * q)], 4)
			s.line([(x + 10, y - 18 * q), (x - 8, y + 18 * q)], 4)
	return s.done()


def main():
	tiles = [f() for f in (sleeve, sleeve2, flora, old, ibis, cross, cocky, bands)]
	out = Image.new("RGBA", (W * len(tiles), H), INK[:3] + (0,))
	for i, t in enumerate(tiles):
		out.paste(t, (i * W, 0))
	out.save(OUT)
	print("wrote", os.path.normpath(OUT), out.size)
	return out


if __name__ == "__main__":
	main()
