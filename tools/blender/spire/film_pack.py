"""render_film.py's frames made into the game's film: the model's far edge and the empty sky past it
go under a band of haze (the cloud base it has just come down through), the frames are encoded as
Ogg Theora (the one video format Godot plays everywhere, the tablet included) and the cameras are
copied beside it.
    python tools/blender/spire/film_pack.py <frames_dir> [tower=spire] [q=9] [--soon]
Writes assets/fly/<tower>.ogv and assets/fly/<tower>_cams.json. Needs ffmpeg with libtheora.
--soon: a tower that isn't built yet (scripts/coming_soon.gd): the film alone, as assets/fly/<tower>_soon.ogv.
--sky: a tower's own film with no haze band: what is past the model's far edge is painted as far-off sky (Riverlight).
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


SKY_Z = 290.0                  # m AHD: the camera is above every tower in the city


def sky_mask(a):
    """Which pixels are past the model at the top of the frame (the void, or the render's flat sky), 0..1 with a
    soft edge. Pixel by pixel and frame by frame: down each column from the top until the first detail, so the
    painted sky is only ever behind a building, never across it, and never lingers."""
    lum = a.mean(axis=2)
    if np.abs(np.diff(lum[:4], axis=1)).mean() >= 0.012:          # (the top of the frame is all model: nothing to paint)
        return np.zeros(lum.shape)
    from PIL import ImageFilter
    k = 9                                                            # (detail ALONG a row only: the model, or a building's side.
    c = np.cumsum(np.pad(lum, ((0, 0), (k // 2 + 1, k // 2)), mode="edge"), axis=1)   # The render's level horizon line is not)
    soft = (c[:, k:] - c[:, :-k]) / k
    d = np.abs(lum - soft) > 0.02
    c = np.cumsum(np.pad(lum, ((k // 2 + 1, k // 2), (0, 0)), mode="edge"), axis=0)
    dv = np.abs(lum - (c[k:] - c[:-k]) / k) > 0.03                   # (and a level edge that is not most of the frame's width:
    wide = dv.mean(axis=1)                                           # a roof, not the horizon, which may tilt over a few rows)
    hz = np.convolve(wide, np.ones(9), mode="same") > 0.5
    dv[np.convolve(hz.astype(float), np.ones(9), mode="same") > 0] = False
    d |= dv
    land = np.nonzero(np.abs(lum - soft).__gt__(0.02).mean(axis=1) > 0.35)[0]   # (never below where the model fills the row)
    if len(land):
        d[land.min():] = True
    d |= lum < 0.16                                                  # (black glass is not the void)
    d = np.asarray(Image.fromarray((d * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3))) > 0
    m = (np.cumsum(d, axis=0) == 0).astype(float)
    return np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.5)), float) / 255.0 * m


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
    yv = 0.0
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
        sky = "--sky" in sys.argv
        if "--soon" in sys.argv or sky:
            # (a coming-soon film: no white band. What is past the model's far edge at the top of the frame, the
            # dark void or the render's flat sky, is painted as far-off sky, and the film comes down through the
            # cloud base in its first moments, as it has no game cloud over its start, fly_film.gd)
            # (the painted sky is for the high part of the flight. Down among the towers the horizon is the render's own)
            m = sky_mask(a) * min(1.0, max(0.0, (float(cams["cams"][i][2]) - SKY_Z) / 60.0))
            if m.any():
                g = np.clip(y / max(float(np.nonzero(m.any(axis=1))[0].max() + 1) / a.shape[0], 1e-3), 0.0, 1.0)[:, None]
                far = SKY_TOP * (1.0 - g) + SKY_LOW * g
                a = a * (1.0 - m[:, :, None]) + far[:, None, :] * m[:, :, None]
            c = min(1.0, max(0.0, (i / float(cams["fps"]) - 0.3) / (SOON_CLOUD_T - 0.3)))
            w = np.full_like(y, 0.0 if sky else 1.0 - c * c * (3.0 - 2.0 * c))     # (--sky: the game's own cloud parts over the start)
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
