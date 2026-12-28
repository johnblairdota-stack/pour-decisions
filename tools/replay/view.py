#!/usr/bin/env python3
"""Look at a playtest replay (scripts/replay_rec.gd) round a time John noted.

  view.py list  <replays folder>              sessions: start, length, marks
  view.py marks <session>                     the F9 marks with both clocks
  view.py at    <session> <time> [opts]       what happened round <time>:
        the log (toasts, signals, prints, errors, the crew each second) to stdout, and a
        picture sheet (one frame a second, stamped with both clocks) to --out
  view.py need  <session> <time> [opts]       just the frame files that `at` would use, one a
        line (to copy only those from the PC)
  view.py html  <session>                     replay.html in the session: a page to scrub through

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
        print("%s  started %s  length %s  marks %d  %s" % (name, meta.get("started", "?"), hms(length), len(marks), " > ".join(dict.fromkeys(x for x in sites if x))))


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
    meta, lines = load(session)
    fps = float(meta.get("fps", 2.0))
    frames = sorted(f for f in os.listdir(os.path.join(session, "frames")) if f.endswith(".jpg"))
    nums = [int(f[2:8]) for f in frames]
    events = [{"t": ln["t"], "clock": ln["clock"], "ev": ln["ev"], "text": ln.get("text") or ln.get("phase") or ln.get("why") or ""}
              for ln in lines if ln["ev"] in ("toast", "signal", "phase", "mark", "scene") or (ln["ev"] == "print" and ("ERR" in ln.get("text", "") or "[check]" in ln.get("text", "")))]
    page = HTML.replace("__DATA__", json.dumps({"fps": fps, "nums": nums, "events": events, "started": meta.get("started", "")}))
    out = os.path.join(session, "replay.html")
    with open(out, "w", encoding="utf-8") as f:
        f.write(page)
    print(out)


HTML = """<!DOCTYPE html><html><head><meta charset="utf-8"><title>Replay</title><style>
body{background:#111;color:#ddd;font:15px system-ui;margin:0;display:flex;height:100vh}
#l{flex:1;display:flex;flex-direction:column;padding:10px}#l img{max-width:100%;max-height:80vh;object-fit:contain}
#r{width:380px;overflow:auto;border-left:1px solid #333;padding:8px}.e{cursor:pointer;padding:2px 4px}.e:hover{background:#333}
.mark{color:#f66;font-weight:bold}.toast{color:#fd6}.phase{color:#6cf}#c{font-size:20px;margin:6px 0}
input{width:100%}</style></head><body><div id="l"><div id="c"></div><img id="i"><input id="s" type="range" min="0" step="1">
<div>Left/right: one picture. Shift: 10 s. Space: play.</div></div><div id="r"></div><script>
const D=__DATA__;const s=document.getElementById('s'),im=document.getElementById('i'),c=document.getElementById('c');
s.max=D.nums.length-1;const hms=t=>{t=Math.floor(t);return Math.floor(t/60)+':'+String(t%60).padStart(2,'0')};
function show(k){k=Math.max(0,Math.min(D.nums.length-1,k));s.value=k;const n=D.nums[k];im.src='frames/f_'+String(n).padStart(6,'0')+'.jpg';c.textContent='REC '+hms(n/D.fps)}
s.oninput=()=>show(+s.value);let play=null;
document.onkeydown=e=>{const k=+s.value,j=e.shiftKey?10*D.fps:1;if(e.key=='ArrowRight')show(k+j);if(e.key=='ArrowLeft')show(k-j);
if(e.key==' '){e.preventDefault();if(play){clearInterval(play);play=null}else play=setInterval(()=>show(+s.value+1),1000/D.fps)}};
function seek(t){let best=0;D.nums.forEach((n,i)=>{if(n/D.fps<=t)best=i});show(best)}
const r=document.getElementById('r');D.events.forEach(e=>{const d=document.createElement('div');d.className='e '+e.ev;
d.textContent=hms(e.t)+'  '+e.clock+'  '+e.ev+': '+e.text;d.onclick=()=>seek(e.t);r.appendChild(d)});show(0);
</script></body></html>"""


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("cmd", choices=["list", "marks", "at", "need", "html"])
    ap.add_argument("path")
    ap.add_argument("time", nargs="?")
    ap.add_argument("--before", type=float, default=20.0)
    ap.add_argument("--after", type=float, default=10.0)
    ap.add_argument("--step", type=float, default=1.0)
    ap.add_argument("--out", default="")
    a = ap.parse_args()
    if a.cmd == "list":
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
