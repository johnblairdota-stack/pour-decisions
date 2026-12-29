"""Lay film frames rendered with ALPHA=1 (the street layer, fewer tiles: see-through past the land they hold) over the
same frames rendered with every tile and no street layer. High in a fly-in the street layer only fits in memory with the
tiles near the flight; the far city and the sky come from the plain frames underneath, so the detail does not switch on
part way through the film.

    python3 film_over.py <over dir> <under dir> <out dir> <first> <last>    (frames first..last, both included)
"""
import os
import sys

from PIL import Image


def main(over, under, out, a, b):
    os.makedirs(out, exist_ok=True)
    for i in range(int(a), int(b) + 1):
        name = "film_%04d.png" % i
        top = Image.open(os.path.join(over, name)).convert("RGBA")
        im = Image.open(os.path.join(under, name)).convert("RGBA")
        im.alpha_composite(top)
        im.convert("RGB").save(os.path.join(out, name))
    print("laid over", int(b) - int(a) + 1)


if __name__ == "__main__":
    main(*sys.argv[1:6])
