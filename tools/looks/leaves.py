"""The leaf sprays the trees wear (assets/nature/leaves.png), painted here.

Run:  python tools/looks/leaves.py

Six sprays side by side, each growing up from the middle of its bottom edge:
  0  broad glossy leaves (fig, tuckeroo, mangrove)
  1  ferny, small paired leaflets (jacaranda, poinciana)
  2  long narrow leaves that hang (gum, paperbark, bottlebrush)
  3  fine needles (she-oak)
  4  blossom: loose heads of small flowers (jacaranda, poinciana)
  5  one bottlebrush: a stem furred all round with bristles
Alpha is the leaf's outline, the colour a grey that lightens or darkens each
leaf (the game tints it: shaders/foliage_card.gdshader).
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "nature", "leaves.png")
N = 256
S = 4     # drawn this much bigger, then shrunk


def leaf(d, x, y, a, ln, wd, tone):
	"""One leaf from (x, y) pointing along `a` (0 up), a lighter half and a darker."""
	ca, sa = math.cos(a), math.sin(a)

	def at(t, w):
		return (x + (sa * t * ln + ca * w), y - (ca * t * ln - sa * w))
	left, right = [], []
	for i in range(9):
		t = i / 8
		w = wd * math.sin(math.pi * t ** 0.8) * 0.5
		left.append(at(t, -w))
		right.append(at(t, w))
	mid = [at(0, 0), at(1, 0)]
	d.polygon(left + mid[::-1], fill=(tone, 255))
	d.polygon(right + mid[::-1], fill=(max(0, tone - 34), 255))


def spray(kind):
	rng = random.Random(kind + 40)
	z = N * S
	im = Image.new("LA", (z, z), (150, 0))
	d = ImageDraw.Draw(im)
	stems = {0: 6, 1: 7, 2: 7, 3: 11}[kind]
	order = list(range(stems))
	rng.shuffle(order)
	for i in order:
		a = (-1.05 + 2.1 * i / (stems - 1)) * (0.8 if kind == 3 else 1.0) + rng.uniform(-0.08, 0.08)
		ln = z * rng.uniform(0.66, 0.8) * (1.0 - 0.42 * abs(a))
		x, y = z * 0.5, z * 0.97
		steps = {0: 6, 1: 13, 2: 7, 3: 9}[kind]
		bend = rng.uniform(-0.35, 0.35)
		for k in range(steps):
			t0, t1 = k / steps, (k + 1) / steps
			nx, ny = x + math.sin(a) * ln / steps, y - math.cos(a) * ln / steps
			d.line([(x, y), (nx, ny)], fill=(96, 255), width=int(z * (0.012 - 0.006 * t0)))
			tone = int(rng.uniform(150, 235) * (0.72 + 0.28 * t1))
			for sd in (-1, 1):
				if kind == 0:
					leaf(d, nx, ny, a + sd * rng.uniform(0.5, 1.0), z * 0.17, z * 0.085, tone)
				elif kind == 1:
					w = math.sin(math.pi * min(1.0, 0.18 + t1 * 0.8))
					leaf(d, nx, ny, a + sd * 1.15, z * 0.115 * w + 8, z * 0.034, tone)
				elif kind == 2:
					leaf(d, nx, ny, a + sd * rng.uniform(0.15, 0.6), z * rng.uniform(0.2, 0.28), z * 0.036, tone)
				else:
					leaf(d, nx, ny, a + sd * rng.uniform(0.08, 0.32), z * rng.uniform(0.18, 0.3), z * 0.014, tone)
			if k == steps - 1:
				leaf(d, nx, ny, a, z * (0.14 if kind != 3 else 0.2), z * (0.07 if kind == 0 else 0.03), 235)
			x, y = nx, ny
			a += bend / steps
	return im.resize((N, N), Image.LANCZOS)


def blossom():
	"""Flower heads on short stalks, gaps between them."""
	rng = random.Random(90)
	z = N * S
	im = Image.new("LA", (z, z), (150, 0))
	d = ImageDraw.Draw(im)
	for i in range(9):
		a = -1.15 + 2.3 * i / 8 + rng.uniform(-0.1, 0.1)
		ln = z * rng.uniform(0.5, 0.86) * (1.0 - 0.3 * abs(a))
		tip = (z * 0.5 + math.sin(a) * ln, z * 0.97 - math.cos(a) * ln)
		d.line([(z * 0.5, z * 0.97), tip], fill=(92, 255), width=int(z * 0.008))
		for k in range(26):
			t = rng.uniform(0.35, 1.04)
			w = z * 0.085 * math.sin(math.pi * min(1.0, 0.25 + (t - 0.35) * 0.9))
			x = z * 0.5 + math.sin(a) * ln * t + rng.uniform(-w, w)
			y = z * 0.97 - math.cos(a) * ln * t + rng.uniform(-w, w)
			tone = int(rng.uniform(150, 250))
			b = rng.uniform(0, 6.28)
			for q in range(5):
				leaf(d, x, y, b + q * 1.2566, z * rng.uniform(0.026, 0.04), z * 0.026, max(90, tone - (q % 2) * 26))
	return im.resize((N, N), Image.LANCZOS)


def bristles():
	rng = random.Random(91)
	z = N * S
	im = Image.new("LA", (z, z), (150, 0))
	d = ImageDraw.Draw(im)
	for k in range(620):
		t = rng.random()
		y = z * (0.93 - 0.80 * t)
		sd = rng.choice((-1, 1))
		a = sd * rng.uniform(0.75, 1.45)
		ln = z * 0.24 * rng.uniform(0.75, 1.0) * (0.75 + 0.25 * math.sin(math.pi * t))
		tip = (z * 0.5 + math.sin(a) * ln, y - math.cos(a) * ln)
		tone = int(rng.uniform(120, 215))
		d.line([(z * 0.5 + rng.uniform(-0.02, 0.02) * z, y), tip], fill=(tone, 255), width=int(z * 0.007))
		d.ellipse([tip[0] - z * 0.007, tip[1] - z * 0.007, tip[0] + z * 0.007, tip[1] + z * 0.007], fill=(250, 255))
	return im.resize((N, N), Image.LANCZOS)


def main():
	W = Image.new("LA", (N * 6, N), (150, 0))
	for k in range(4):
		W.paste(spray(k), (k * N, 0))
	W.paste(blossom(), (4 * N, 0))
	W.paste(bristles(), (5 * N, 0))
	# (the grey bleeds out past each leaf's edge, so no dark fringe)
	g, a = W.split()
	fill = Image.composite(g, Image.new("L", g.size, 165), a.point(lambda v: 255 if v > 128 else 0))
	fill = Image.composite(g, fill.filter(ImageFilter.GaussianBlur(3)), a.point(lambda v: 255 if v > 200 else 0))
	# a solid scrap in the bottom left corner, for everything that isn't leaves
	Image.merge("RGBA", (fill, fill, fill, a)).save(OUT)
	print("wrote", os.path.abspath(OUT))


if __name__ == "__main__":
	main()
