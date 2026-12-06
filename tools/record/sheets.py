#!/usr/bin/env python3
"""Picture sheets: every recording as a few pages of stills, for the "looks wrong" critic.

Logs can't see a bug that only looks wrong: gear floating, people walking through things, a
stuck crew member, a wrong pose, text over text. Watching every full video is slow, so each
recording becomes sheets of stills (one every --step seconds, --cols x --rows to a page), each
still stamped with its time in the video. A critic scans every sheet (SCAN.md) and lists the
moments that look off. Those moments get watched as video.

Usage:
  python3 tools/record/sheets.py <folder with .mp4/.avi> [--step 3] [--cols 4] [--rows 4] [--width 480]

Writes <folder>/sheets/<run>_NN.jpg and <folder>/sheets/sheets.md (which run, which page, which
times). Needs ffmpeg on the PATH. If ffmpeg can't stamp the times (no font), the sheets are
made without stamps and sheets.md gives each cell's time instead.
"""
import argparse
import os
import subprocess
import sys

VIDEO = (".mp4", ".avi", ".mkv")


def duration(path):
    try:
        out = subprocess.check_output(
            ["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path], text=True)
        return float(out.strip())
    except Exception:
        return 0.0


def make(path, outdir, step, cols, rows, width):
    run = os.path.splitext(os.path.basename(path))[0]
    pattern = os.path.join(outdir, run + "_%02d.jpg")
    # select keeps each still's own time in the video, so the stamp is the time to seek to
    base = "select='isnan(prev_selected_t)+gte(t-prev_selected_t\\,%g)',scale=%d:-2" % (step - 0.01, width)
    stamp = (",drawtext=text='%%{pts\\:hms}':x=6:y=6:fontsize=%d:fontcolor=white:box=1:boxcolor=black@0.6"
             % max(14, width // 22))
    tile = ",tile=%dx%d:padding=4:margin=4:color=gray" % (cols, rows)
    for vf, stamped in ((base + stamp + tile, True), (base + tile, False)):
        cmd = ["ffmpeg", "-y", "-loglevel", "error", "-i", path, "-vf", vf, "-fps_mode", "vfr", "-q:v", "4",
               pattern]
        if subprocess.call(cmd) == 0:
            break
    else:
        return run, 0, False
    pages = len([f for f in os.listdir(outdir) if f.startswith(run + "_") and f.endswith(".jpg")])
    return run, pages, stamped


def hms(s):
    return "%d:%02d:%02d" % (s // 3600, (s // 60) % 60, s % 60)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("folder")
    ap.add_argument("--step", type=float, default=3.0, help="seconds of video between stills")
    ap.add_argument("--cols", type=int, default=4)
    ap.add_argument("--rows", type=int, default=4)
    ap.add_argument("--width", type=int, default=480, help="width of one still in pixels")
    a = ap.parse_args()
    outdir = os.path.join(a.folder, "sheets")
    os.makedirs(outdir, exist_ok=True)
    vids = sorted(f for f in os.listdir(a.folder) if f.lower().endswith(VIDEO))
    if not vids:
        sys.exit("no videos in " + a.folder)
    per = a.cols * a.rows
    lines = ["# Picture sheets", "",
             "One still every %g s of video, %d x %d to a page, read left to right then down." % (a.step, a.cols, a.rows),
             "Scan them with SCAN.md. Give times as the video time on the still.", ""]
    for v in vids:
        run, pages, stamped = make(os.path.join(a.folder, v), outdir, a.step, a.cols, a.rows, a.width)
        secs = duration(os.path.join(a.folder, v))
        lines.append("## %s (%s of video, %d pages%s)" % (run, hms(int(secs)), pages,
                                                         "" if stamped else ", no time stamps"))
        for n in range(1, pages + 1):
            t0 = (n - 1) * per * a.step
            t1 = min(secs, (n * per - 1) * a.step) if secs else (n * per - 1) * a.step
            lines.append("- `%s_%02d.jpg`: %s to %s" % (run, n, hms(int(t0)), hms(int(t1))))
        lines.append("")
        print("[sheets] %s: %d pages" % (run, pages), flush=True)
    with open(os.path.join(outdir, "sheets.md"), "w") as f:
        f.write("\n".join(lines))


if __name__ == "__main__":
    main()
