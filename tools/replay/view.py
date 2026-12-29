#!/usr/bin/env python3
"""Look at a playtest replay (scripts/replay_rec.gd) round a time John noted.

  view.py list  <replays folder>              sessions: start, length, marks
  view.py marks <session>                     the F9 marks with both clocks
  view.py at    <session> <time> [opts]       what happened round <time>:
        the log (toasts, signals, prints, errors, the crew each second) to stdout, and a
        picture sheet (one frame a second, stamped with both clocks) to --out
  view.py need  <session> <time> [opts]       just the frame files that `at` would use, one a
        line (to copy only those from the PC)
  view.py html  <session>                     replay.html in the session: the player with it built in
  view.py compare <old take> <new take> [--step S --length S --offset S --out F]
        two takes of a scene side by side from each one's start (tools/replay/take.sh)

<time> is the REC clock in the game's corner ("12:34", "1:02:03"), or the PC's own clock with
am/pm or an @ ("7:42pm", "@19:42", "@19:42:10"). Options: --before S (default 20),
--after S (default 10), --step S (seconds between pictures, default 1), --out FILE.
"""
import argparse
import json
import os
import re
import sys


def load(session):
    meta = {}
    p = os.path.join(session, "session.json")
    if os.path.exists(p):
        with open(p, encoding="utf-8") as f:
            meta = json.load(f)
    lines = []
    p = os.path.join(session, "log.jsonl")
    if os.path.exists(p):
        with open(p, encoding="utf-8") as f:
            for raw in f:
                raw = raw.strip()
                if raw:
                    try:
                        lines.append(json.loads(raw))
                    except json.JSONDecodeError:
                        pass   # (the last line of a session that crashed mid write)
    return meta, lines


def hms(t):
    t = int(t)
    return "%d:%02d:%02d" % (t // 3600, t // 60 % 60, t % 60) if t >= 3600 else "%d:%02d" % (t // 60, t % 60)


def secs_of_day(clock):
    h, m, s = (int(x) for x in clock.split(":"))
    return h * 3600 + m * 60 + s


def parse_time(text, lines):
    """Session seconds for a note's time."""
    s = text.strip().lower().replace(" ", "")
    wall = s.startswith("@") or s.endswith("am") or s.endswith("pm")
    s = s.lstrip("@")
    pm = s.endswith("pm")
    am = s.endswith("am")
    s = re.sub(r"(am|pm)$", "", s)
    parts = [int(x) for x in s.split(":")]
    if not wall:
        t = 0
        for x in parts:
            t = t * 60 + x
        return float(t)
    h = parts[0]
    m = parts[1] if len(parts) > 1 else 0
    sec = parts[2] if len(parts) > 2 else 0
    if pm and h < 12:
        h += 12
    if am and h == 12:
        h = 0
    want = h * 3600 + m * 60 + sec
    # the first log line at or after that time (lines carry both clocks; a session can run past
    # midnight, so compare going round the clock from the session's start)
    if not lines:
        return 0.0
    start = secs_of_day(lines[0]["clock"])
    rel_want = (want - start) % 86400
    best = None
    for ln in lines:
        rel = (secs_of_day(ln["clock"]) - start) % 86400
        if rel >= rel_want:
            return float(ln["t"]) - (rel - rel_want) if best is None else float(ln["t"])
        best = ln
    return float(lines[-1]["t"])


def wall_at(t, lines):
    """The PC's clock at session time t (from the nearest log line)."""
    best = None
    for ln in lines:
        if ln["t"] <= t:
            best = ln
        else:
            break
    if best is None:
        return "?"
    sod = (secs_of_day(best["clock"]) + int(t - best["t"])) % 86400
    return "%02d:%02d:%02d" % (sod // 3600, sod // 60 % 60, sod % 60)


def frame_name(t, fps):
    return "frames/f_%06d.jpg" % int(round(t * fps))


def frames_for(meta, t0, t1, step):
    fps = float(meta.get("fps", 2.0))
    out, t = [], max(0.0, t0)
    while t <= t1 + 1e-6:
        out.append((t, frame_name(t, fps)))
        t += step
    return out


def crew_line(st):
    bits = []
    for c in st.get("crew", []):
        b = "%s[%s]" % (c["role"], c["who"])
        if c.get("cue"):
            b += " '%s'" % c["cue"]
        elif c.get("task"):
            b += " %s" % c["task"]
        if c.get("held"):
            b += " holding %s" % c["held"]
        if c.get("idle_s"):
            b += " idle %ds" % c["idle_s"]
        bits.append(b)
    return "; ".join(bits)


def cmd_list(root):
    for name in sorted(os.listdir(root)):
        s = os.path.join(root, name)
        if not os.path.exists(os.path.join(s, "session.json")):
            continue
        meta, lines = load(s)
        length = lines[-1]["t"] if lines else 0
        marks = [ln for ln in lines if ln["ev"] == "mark"]
        sites = [meta.get("site", "")] + [ln.get("site", "") for ln in lines if ln["ev"] == "scene"]
        print("%s  started %s  length %s  marks %d  build %s  %s" % (name, meta.get("started", "?"), hms(length), len(marks), meta.get("build", "?"), " > ".join(dict.fromkeys(x for x in sites if x))))


def cmd_marks(session):
    _, lines = load(session)
    for ln in lines:
        if ln["ev"] == "mark":
            print("REC %s  (PC clock %s)  %s" % (hms(ln["t"]), ln["clock"], ln.get("why", "")))


def cmd_at(session, when, before, after, step, out):
    meta, lines = load(session)
    t = parse_time(when, lines)
    t0, t1 = t - before, t + after
    print("# %s at REC %s (PC clock %s), from %s to %s" % (os.path.basename(session.rstrip("/\\")), hms(t), wall_at(t, lines), hms(max(0, t0)), hms(t1)))
    print("# build %s, scripts %s" % (meta.get("build", "?"), meta.get("scripts_md5", "?")))
    last_crew = ""
    for ln in lines:
        if ln["t"] < t0 or ln["t"] > t1:
            continue
        ev = ln["ev"]
        head = "%s %s%s" % (hms(ln["t"]).rjust(7), ln["clock"], "  <<<" if abs(ln["t"] - t) < 0.6 else "")
        if ev == "state":
            cl = crew_line(ln)
            extra = "phase %s %ss, level %s, fps %s%s" % (ln.get("phase"), ln.get("phase_t"), ln.get("level"), ln.get("fps"), ", PAUSED" if ln.get("paused") else "")
            # (the crew only when it changed: a second-by-second copy of the same line is noise)
            print("%s  state  %s%s" % (head, extra, ("\n" + " " * 18 + "crew: " + cl) if cl != last_crew else ""))
            last_crew = cl
        elif ev == "print":
            print("%s  print  %s" % (head, ln.get("text", "")))
        elif ev in ("toast", "signal"):
            print("%s  %s  %s" % (head, ev, ln.get("text", "")))
        else:
            rest = {k: v for k, v in ln.items() if k not in ("t", "clock", "ev")}
            print("%s  %s  %s" % (head, ev.upper(), json.dumps(rest)))
    if out:
        sheet(session, meta, lines, frames_for(meta, t0, t1, step), t, out)


def sheet(session, meta, lines, frames, t_note, out):
    from PIL import Image, ImageDraw, ImageFont
    have = [(t, os.path.join(session, f)) for t, f in frames if os.path.exists(os.path.join(session, f))]
    if not have:
        print("# no frames here for that time (copy them first: view.py need ...)", file=sys.stderr)
        return
    w = 480
    first = Image.open(have[0][1])
    h = int(first.height * w / first.width)
    cols = 4
    rows = (len(have) + cols - 1) // cols
    img = Image.new("RGB", (cols * w, rows * (h + 22)), (20, 20, 20))
    d = ImageDraw.Draw(img)
    try:
        font = ImageFont.truetype("DejaVuSans-Bold.ttf", 15)
    except OSError:
        font = ImageFont.load_default()
    for i, (t, p) in enumerate(have):
        x, y = (i % cols) * w, (i // cols) * (h + 22)
        img.paste(Image.open(p).convert("RGB").resize((w, h)), (x, y + 22))
        note = abs(t - t_note) < 0.6
        d.rectangle([x, y, x + w - 1, y + 21], fill=(170, 40, 40) if note else (45, 45, 45))
        d.text((x + 6, y + 3), "REC %s   PC %s%s" % (hms(t), wall_at(t, lines), "   <<< note" if note else ""), fill=(255, 255, 255), font=font)
    img.save(out, quality=82)
    print("# sheet: %s (%d pictures)" % (out, len(have)))


def cmd_html(session):
    """replay.html in the session folder: tools/replay/player.html with this session built in."""
    meta, _ = load(session)
    frames = sorted(f for f in os.listdir(os.path.join(session, "frames")) if f.endswith(".jpg"))
    with open(os.path.join(session, "log.jsonl"), encoding="utf-8") as f:
        log = f.read()
    data = {"title": os.path.basename(os.path.abspath(session)), "fps": float(meta.get("fps", 2.0)),
            "nums": [int(f[2:8]) for f in frames], "log": log}
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "player.html"), encoding="utf-8") as f:
        page = f.read()
    page = page.replace("const PRELOAD = null;", "const PRELOAD = %s;" % json.dumps(data).replace("</", "<\\/"), 1)
    out = os.path.join(session, "replay.html")
    with open(out, "w", encoding="utf-8") as f:
        f.write(page)
    print(out)


def take_start(lines):
    for ln in lines:
        if ln["ev"] == "take_start":
            return float(ln["t"])
    return 0.0


def cmd_compare(a, b, step, length, offset, out):
    """Two takes side by side, a row a step, from each take's start (tools/replay/take.sh)."""
    from PIL import Image, ImageDraw, ImageFont
    sides = []
    for s in (a, b):
        meta, lines = load(s)
        sides.append((s, meta, lines, take_start(lines)))
        print("# %s: build %s, scripts %s, take starts at REC %s" % (os.path.basename(s.rstrip("/\\")), meta.get("build", "?"), meta.get("scripts_md5", "?"), hms(take_start(lines))))
    w, rows, t = 560, [], 0.0
    while t <= length + 1e-6:
        row = []
        for i, (s, meta, lines, t0) in enumerate(sides):
            local = t0 + t + (offset if i == 1 else 0.0)
            f = os.path.join(s, frame_name(local, float(meta.get("fps", 2.0))))
            row.append(f if os.path.exists(f) else None)
        rows.append((t, row))
        t += step
    first = next((f for _, r in rows for f in r if f), None)
    if first is None:
        print("# no frames for those times")
        return
    im0 = Image.open(first)
    h = int(im0.height * w / im0.width)
    img = Image.new("RGB", (2 * w + 70, len(rows) * h), (20, 20, 20))
    d = ImageDraw.Draw(img)
    try:
        font = ImageFont.truetype("DejaVuSans-Bold.ttf", 15)
    except OSError:
        font = ImageFont.load_default()
    for k, (t, row) in enumerate(rows):
        d.text((6, k * h + h // 2 - 8), "+%.1fs" % t, fill=(255, 255, 255), font=font)
        for i, f in enumerate(row):
            if f:
                img.paste(Image.open(f).convert("RGB").resize((w, h)), (70 + i * w, k * h))
    for i, (s, meta, _, _) in enumerate(sides):
        d.rectangle([70 + i * w, 0, 70 + (i + 1) * w - 1, 20], fill=(40, 40, 40))
        d.text((76 + i * w, 2), ("OLD " if i == 0 else "NEW ") + str(meta.get("build", "?")), fill=(140, 200, 255), font=font)
    img.save(out, quality=82)
    print("# compare sheet: %s (%d rows)" % (out, len(rows)))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("cmd", choices=["list", "marks", "at", "need", "html", "compare"])
    ap.add_argument("path")
    ap.add_argument("time", nargs="?")
    ap.add_argument("--before", type=float, default=20.0)
    ap.add_argument("--after", type=float, default=10.0)
    ap.add_argument("--step", type=float, default=1.0)
    ap.add_argument("--out", default="")
    ap.add_argument("--length", type=float, default=20.0, help="compare: seconds of the take to show")
    ap.add_argument("--offset", type=float, default=0.0, help="compare: the new take's offset, s")
    a = ap.parse_args()
    if a.cmd == "compare":
        cmd_compare(a.path, a.time, a.step, a.length, a.offset, a.out or "compare.jpg")
    elif a.cmd == "list":
        cmd_list(a.path)
    elif a.cmd == "marks":
        cmd_marks(a.path)
    elif a.cmd == "html":
        cmd_html(a.path)
    else:
        if not a.time:
            ap.error("give the time of the note")
        meta, lines = load(a.path)
        if a.cmd == "need":
            t = parse_time(a.time, lines)
            for _, f in frames_for(meta, t - a.before, t + a.after, a.step):
                print(f)
        else:
            cmd_at(a.path, a.time, a.before, a.after, a.step, a.out)


if __name__ == "__main__":
    main()
