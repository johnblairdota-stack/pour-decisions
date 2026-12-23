"""The leaf sprays the trees wear (assets/nature/leaves.png), painted here.

Run:  python tools/looks/leaves.py

Four sprays side by side, each growing up from the middle of its bottom edge:
  0  broad glossy leaves (fig, tuckeroo, mangrove)
  1  ferny, small paired leaflets (jacaranda, poinciana)
  2  long narrow leaves that hang (gum, paperbark, bottlebrush)
  3  fine needles (she-oak)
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


def main():
	W = Image.new("LA", (N * 4, N), (150, 0))
	for k in range(4):
		W.paste(spray(k), (k * N, 0))
	# (the grey bleeds out past each leaf's edge, so no dark fringe)
	g, a = W.split()
	fill = Image.composite(g, Image.new("L", g.size, 165), a.point(lambda v: 255 if v > 128 else 0))
	fill = Image.composite(g, fill.filter(ImageFilter.GaussianBlur(3)), a.point(lambda v: 255 if v > 200 else 0))
	# a solid scrap in the bottom left corner, for everything that isn't leaves
	Image.merge("RGBA", (fill, fill, fill, a)).save(OUT)
	print("wrote", os.path.abspath(OUT))


if __name__ == "__main__":
	main()
