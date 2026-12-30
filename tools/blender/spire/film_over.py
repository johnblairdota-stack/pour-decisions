"""Lay film frames rendered with ALPHA=1 (the street layer, fewer tiles: see-through past the land they hold) over the
same frames rendered with every tile and no street layer. High in a fly-in the street layer only fits in memory with the
tiles near the flight; the far city and the sky come from the plain frames underneath, so the detail does not switch on
part way through the film.

    python3 film_over.py <over dir> <under dir> <out dir> <first> <last> [match=1] [feather=40]

The street layer renders darker and with more contrast than the plain tiles (up to ~13% darker by the end of the high
part), so laid over as it is, it shows as a darker patch with a hard edge (John 30 Dec on the Spire film). match=1
grades the plain frame to the street layer's colour (mean and spread, per channel, measured where both show the same
land), fading the grade out away from the patch, and feather=N softens the patch's edge over about N pixels.
tone=1 does the opposite: it grades the street layer to the plain frame's tone, fully at <first> and less each frame
until none at <last>, so high up the detailed centre matches the city round it and it reaches the street layer's own
look by the time the film crossfades into the street-layer frames (used for the Spire film, John 30 Dec).
"""
import os
import sys

import numpy as np
from PIL import Image, ImageFilter


def blend(top, im, match, feather, tone=0.0):
    o = np.asarray(top).astype(np.float32)
    b = np.asarray(im.convert("RGB")).astype(np.float32)
    a = o[..., 3] / 255.0
    if tone > 0:
        m = a > 0.98
        if m.sum() > 1000:
            om, bm = o[..., :3][m].mean(0), b[m].mean(0)
            os_, bs = o[..., :3][m].std(0), b[m].std(0)
            g = (o[..., :3] - om) * (bs / np.maximum(os_, 1e-3)) + bm
            o = o.copy()
            o[..., :3] = o[..., :3] * (1 - tone) + g * tone
    if match:
        m = a > 0.98
        if m.sum() > 1000:
            om, bm = o[..., :3][m].mean(0), b[m].mean(0)
            os_, bs = o[..., :3][m].std(0), b[m].std(0)
            g = (b - bm) * (os_ / np.maximum(bs, 1e-3)) + om
            mask = Image.fromarray((a * 255).astype(np.uint8))
            w = np.asarray(mask.filter(ImageFilter.GaussianBlur(radius=max(60, feather * 3)))).astype(np.float32) / 255.0
            w = np.clip(w * 1.6, 0, 1)[..., None]                   # full grade on and near the patch, fading out past it
            b = b * (1 - w) + g * w
    if feather:
        mask = Image.fromarray((a * 255).astype(np.uint8))
        k = max(3, (feather // 2) * 2 + 1)
        inner = mask.filter(ImageFilter.MinFilter(min(k, 31))).filter(ImageFilter.GaussianBlur(radius=feather / 2))
        a = np.minimum(a, np.asarray(inner).astype(np.float32) / 255.0)
    a = a[..., None]
    out = o[..., :3] * a + b * (1 - a)
    return Image.fromarray(np.clip(out + 0.5, 0, 255).astype(np.uint8))


def main(over, under, out, a, b, *opts):
    kv = dict(x.split("=", 1) for x in opts if "=" in x)
    match, feather = kv.get("match", "0") == "1", int(kv.get("feather", "0"))
    tone = kv.get("tone", "0") == "1"
    os.makedirs(out, exist_ok=True)
    for i in range(int(a), int(b) + 1):
        name = "film_%04d.png" % i
        top = Image.open(os.path.join(over, name)).convert("RGBA")
        im = Image.open(os.path.join(under, name)).convert("RGBA")
        if match or feather or tone:
            t = max(0.0, 1.0 - (i - int(a)) / max(1, int(b) - int(a))) if tone else 0.0
            blend(top, im, match, feather, t).save(os.path.join(out, name))
        else:
            im.alpha_composite(top)
            im.convert("RGB").save(os.path.join(out, name))
    print("laid over", int(b) - int(a) + 1)


if __name__ == "__main__":
    main(*sys.argv[1:])
