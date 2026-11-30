"""render_film.py's frames made into the game's film: the model's far edge and the empty sky past it
go under a band of haze (the cloud base it has just come down through), the frames are encoded as
Ogg Theora (the one video format Godot plays everywhere, the tablet included) and the cameras are
copied beside it.
    python tools/blender/spire/film_pack.py <frames_dir> [tower=spire] [q=9] [--soon]
Writes assets/fly/<tower>.ogv and assets/fly/<tower>_cams.json. Needs ffmpeg with libtheora.
--soon: a tower that isn't built yet (scripts/coming_soon.gd): the film alone, as assets/fly/<tower>_soon.ogv.
A frame that isn't rendered yet is stood in for by the nearest one that is (for a look part-way)."""
import json
import os
import shutil
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

HAZE = np.array((0.87, 0.89, 0.91))
SOLID, FADE = 0.035, 0.24      # of the height: solid haze this far under the model's edge, gone this much lower


def edge_row(a):
    """The bottom of the void past the model at the top of the frame (dark, and bluer than it is red), 0..1."""
    lum = a.mean(axis=2)
    void = (lum < 0.22) & (a[:, :, 2] > a[:, :, 0] * 1.15)
    # (only the run of void rows down from the top of the frame: a dark glass tower lower down is not the void,
    # and counting it put the whole of a fly-in under cloud)
    solid = np.nonzero(void.mean(axis=1) <= 0.5)[0]      # (the void is most of a row's width; towers against the sky are not)
    return (solid.min() if len(solid) else a.shape[0]) / a.shape[0]


SKY_TOP, SKY_LOW = np.array((0.50, 0.59, 0.68)), np.array((0.70, 0.77, 0.84))   # (the render's own sky at the end of a flight)
SOON_FADE = 0.035              # of the height: the painted sky is gone this far under the model's edge


def sky_row(a):
    """How far down the top of the frame is not the model (rows with no detail: the void, or plain sky), 0..0.3."""
    lum = a.mean(axis=2)
    flat = np.abs(np.diff(lum, axis=1)).mean(axis=1) < 0.012     # (smooth along the row, whatever its shade: the model is all detail)
    land = np.nonzero(~flat)[0]
    return min((land.min() if len(land) else a.shape[0]) / a.shape[0], 0.3)


CODE_BITS, CODE_BLOCK = 9, 16   # every frame's number, in black or white squares down its top left corner (the game reads it: fly_film.gd `clock`)


def stamp(im, i):
    """Frame i's number on it. The corner is black on an ordinary frame and outside what the game ever shows of a wide one."""
    a = np.asarray(im).copy()
    for b in range(CODE_BITS):
        a[b * CODE_BLOCK:(b + 1) * CODE_BLOCK, :CODE_BLOCK] = 255 if (i >> (CODE_BITS - 1 - b)) & 1 else 0
    return Image.fromarray(a)


SOON_CLOUD_T = 1.5   # s: a coming-soon film is clear of the cloud by here
HOLD = 1.5   # s: the last frame held on the end of the film, while the game fades up over it


def main():
    src = os.path.abspath(sys.argv[1])
    tower = next((x[6:] for x in sys.argv if x.startswith("tower=")), "spire")
    q = next((x[2:] for x in sys.argv if x.startswith("q=")), "9")
    out = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "assets", "fly"))
    os.makedirs(out, exist_ok=True)
    cams = json.load(open(os.path.join(src, "cams.json")))
    n = int(cams["frames"])
    have = [i for i in range(n) if os.path.exists(os.path.join(src, "film_%04d.png" % i))]
    tmp = tempfile.mkdtemp()
    # (a film whose last part is wide frames, render_film.py: the ordinary ones before them are set in
    # the middle of a frame that size, and cams.json says where: "wide"."rect")
    wide = cams.get("wide") or {}
    wfrom = int(wide.get("from", -1))
    hz_end = float(cams.get("run_in", 1e9)) - (1.6 if wfrom >= 0 else 0.0)
    yv = ys = 0.0
    for i in range(n):
        j = min(have, key=lambda k: abs(k - i))
        if 0 <= wfrom <= i:
            if j < wfrom:
                j = min((k for k in have if k >= wfrom), key=lambda k: abs(k - i), default=j)
            im = Image.open(os.path.join(src, "film_%04d.png" % j)).convert("RGB")
            if j < wfrom:                                # (none rendered yet: black)
                im = Image.new("RGB", tuple(wide["size"]))
            stamp(im, i).save(os.path.join(tmp, "f%04d.png" % i))
            continue
        a = np.asarray(Image.open(os.path.join(src, "film_%04d.png" % j)).convert("RGB"), float) / 255.0
        # (the edge only ever goes up the frame as the camera comes down: no flicker from a missed row)
        e = max(edge_row(a), 0.06)
        yv = e if i == 0 else min(yv, e) if e < yv else yv * 0.5 + e * 0.5
        y = (np.arange(a.shape[0]) + 0.5) / a.shape[0]
        t = np.clip((y - (yv + SOLID)) / FADE, 0.0, 1.0)
        w = 1.0 - t * t * (3.0 - 2.0 * t)
        # (the haze is for the far edge of the model seen from high up: gone by the time it's down at the tower)
        tt = (i / float(cams["fps"]) - hz_end) / 1.6      # (and before the wide frames, which have none)
        w = w * (1.0 - min(1.0, max(0.0, tt)))
        if "--soon" in sys.argv:
            # (a coming-soon film: no white band. What is past the model's far edge at the top of the frame, the
            # dark void or the render's flat sky, is painted as far-off sky, and the film comes down through the
            # cloud base in its first moments, as it has no game cloud over its start, fly_film.gd)
            es = sky_row(a)
            ys = es if i == 0 else ys * 0.6 + es * 0.4
            g = np.clip(y / max(ys, 1e-3), 0.0, 1.0)[:, None]
            sky = SKY_TOP * (1.0 - g) + SKY_LOW * g
            ws = (1.0 - np.clip((y - ys) / SOON_FADE, 0.0, 1.0)) if ys > 0.004 else np.zeros_like(y)
            ws = ws * ws * (3.0 - 2.0 * ws)
            a = a * (1.0 - ws[:, None, None]) + sky[:, None, :] * ws[:, None, None]
            c = min(1.0, max(0.0, (i / float(cams["fps"]) - 0.3) / (SOON_CLOUD_T - 0.3)))
            w = np.full_like(y, 1.0 - c * c * (3.0 - 2.0 * c))
        a = a * (1.0 - w[:, None, None]) + HAZE * w[:, None, None]
        im = Image.fromarray((a * 255.0 + 0.5).astype(np.uint8))
        if wfrom >= 0:
            full = Image.new("RGB", tuple(wide["size"]))
            wide["rect"] = [(full.width - im.width) // 2, (full.height - im.height) // 2, im.width, im.height]
            full.paste(im, tuple(wide["rect"][:2]))
            im = stamp(full, i)
            cams["code"] = {"bits": CODE_BITS, "block": CODE_BLOCK}
        im.save(os.path.join(tmp, "f%04d.png" % i))
    soon = "--soon" in sys.argv
    ogv = os.path.join(out, tower + ("_soon" if soon else "") + ".ogv")
    subprocess.check_call(["ffmpeg", "-y", "-loglevel", "error", "-framerate", str(cams["fps"]), "-i", os.path.join(tmp, "f%04d.png"),
                           "-vf", "tpad=stop_mode=clone:stop_duration=%.2f" % HOLD, "-c:v", "libtheora", "-q:v", q, "-pix_fmt", "yuv420p", "-an", ogv])
    shutil.rmtree(tmp)
    if not soon:                                         # (nothing flies under a coming-soon film: no cameras needed)
        json.dump(cams, open(os.path.join(out, tower + "_cams.json"), "w"))
    print("film_pack: %d of %d frames rendered, %s (%.1f MB)" % (len(have), n, ogv, os.path.getsize(ogv) / 1e6))


if __name__ == "__main__":
    main()
