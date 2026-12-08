#!/usr/bin/env python3
"""The record-and-critique sweep: every tower, level and job, headless, logs only.

Runs Godot autotests with P1 playing one job from the first second (`--play=<job>`), two at a
time, each in a throwaway user folder, then turns the logs into one table:

  - one row per level and job: quality, medal, pour time vs the gold target, idle % per seat,
    bot slips, blockages, covers, and flags (stall, script error, low quality, idle seat, covered)
  - a "worst runs" list at the top, which is what the video lane records next

Usage:
  python3 tools/record/sweep.py --godot <godot> --out <dir> [--set riverlight,spire,tutorial,boomtruck]
                                [--jobs boom,line,pump,poker,screed,hose] [--parallel 2] [--fps 15]
  python3 tools/record/sweep.py --report <dir>      # re-read the logs already in <dir>

On Windows (John's PC) the throwaway folder is APPDATA, on Linux XDG_DATA_HOME. Only the Godot
processes this script starts are ever stopped. See tools/record/README.md.
"""
import argparse
import os
import re
import subprocess
import sys
import tempfile
import time
from concurrent.futures import ThreadPoolExecutor

JOBS = ["boom", "line", "pump", "poker", "screed", "hose"]
JOB_NAMES = {"boom": "boom op", "line": "gate hand", "pump": "pump op", "poker": "poker",
             "screed": "screeder", "hose": "end hose"}
# name -> (args, seconds before the run is stopped)
SETS = {
    "riverlight": (["--startlevel=1"], 2400),
    "spire": (["--site=spire", "--startlevel=1"], 7200),
    "tutorial": (["--tutorial"], 1200),
    "boomtruck": (["--boomtruck"], 900),
}
IDLE_FLAG = 25        # % of a pour a seat may stand with nothing to do (scoreboard row 4)
LOW_QUALITY = 80

LEVEL_RE = re.compile(r"level (\d+): \+(-?\d+) pts .*?quality (\d+), medal (\w+) in ([\d.]+)s \(silver ([\d.]+), gold ([\d.]+)")
STATS_RE = re.compile(r"\[stats\] level (\d+) (\w+) (\d+)s \| idle% (.*?) \| slips (\d+) \| blocks starved (\d+) bad (\d+) \| covers (\d+)(?: \| checks (.*))?")
CHECK_RE = re.compile(r"\[check\] (\w+) (\w+) at ([\d:]+) \((\w+), level (\d+)\): (.*)")
STUCK_RE = re.compile(r"stuck in phase (\w+) at level (\d+)")


def run_one(godot, out, name, args, limit, fps):
    log = os.path.join(out, name + ".log")
    with tempfile.TemporaryDirectory(prefix="pdsweep_") as ud:
        env = dict(os.environ)
        env["APPDATA"] = ud
        env["XDG_DATA_HOME"] = ud
        cmd = [godot, "--headless", "--path", ".", "--fixed-fps", str(fps), "--",
               "--autotest", "--nophones"] + args
        t0 = time.time()
        with open(log, "w") as f:
            p = subprocess.Popen(cmd, stdout=f, stderr=subprocess.STDOUT, env=env)
            try:
                p.wait(timeout=limit)
            except subprocess.TimeoutExpired:
                p.kill()
                p.wait()
                f.write("\n[sweep] stopped after %d s\n" % limit)
        print("[sweep] %s done in %d s" % (name, time.time() - t0), flush=True)
    return log


def parse(log):
    rows = {}
    errors = []
    stuck = None
    found = []
    with open(log, errors="replace") as f:
        for line in f:
            if "SCRIPT ERROR" in line:
                errors.append(line.strip())
            m = CHECK_RE.search(line)
            if m:
                found.append(m.groups())
                continue
            m = STUCK_RE.search(line)
            if m:
                stuck = (m.group(1), int(m.group(2)))
            m = STATS_RE.search(line)
            if m:
                lvl = int(m.group(1))
                r = rows.setdefault(lvl, {"level": lvl})
                idle = dict((k, int(v)) for k, v in re.findall(r"(\w+) (\d+)", m.group(4)))
                ph = m.group(2)
                r.setdefault("phases", {})[ph] = {
                    "secs": int(m.group(3)), "idle": idle, "slips": int(m.group(5)),
                    "starved": int(m.group(6)), "bad": int(m.group(7)), "covers": int(m.group(8)),
                    "checks": dict((k, int(v)) for k, v in re.findall(r"(\w+) (\d+)", m.group(9) or ""))}
                continue
            m = LEVEL_RE.search(line)
            if m and "[autotest]" in line:
                lvl = int(m.group(1))
                r = rows.setdefault(lvl, {"level": lvl})
                r.update(pts=int(m.group(2)), quality=int(m.group(3)), medal=m.group(4),
                         time=float(m.group(5)), silver=float(m.group(6)), gold=float(m.group(7)))
    return rows, errors, stuck, found


def flags_for(job, r):
    out = []
    if "quality" in r and r["quality"] < LOW_QUALITY:
        out.append("quality %d" % r["quality"])
    for ph, s in r.get("phases", {}).items():
        mine = s["idle"].get(job)
        if mine is not None and mine > IDLE_FLAG:
            out.append("P1 idle %d%% (%s)" % (mine, ph))
        if s["covers"]:
            out.append("covered x%d (%s)" % (s["covers"], ph))
        if s["starved"]:
            out.append("starved-line block x%d" % s["starved"])
        for c, n in s.get("checks", {}).items():
            if n:
                out.append("%s x%d (%s)" % (c, n, ph))
    return out


def report(out):
    logs = sorted(f for f in os.listdir(out) if f.endswith(".log"))
    lines = ["# Sweep", "", "Build: %s" % _head(), ""]
    worst = []
    moments = []
    table = ["| Run | Level | Quality | Medal | Pour s (gold) | P1 idle % | Worst seat idle % | Slips | Blocks starved/bad | Covers | Flags |",
             "| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |"]
    for name in logs:
        job = name.rsplit("_", 1)[-1][:-4]
        rows, errors, stuck, found = parse(os.path.join(out, name))
        for check, role, at, ph, lvl, what in found:
            moments.append("- %s, level %s %s, %s: **%s** %s: %s" % (name[:-4], lvl, ph, at, check, role, what))
        run = name[:-4]
        if errors:
            worst.append((100, "%s: %d script errors, first: %s" % (run, len(errors), errors[0][:160])))
        if stuck:
            worst.append((90, "%s: stuck in %s at level %d" % (run, stuck[0], stuck[1])))
        if not rows:
            worst.append((80, "%s: no level finished (a stuck first screen means the import didn't run)" % run))
        for lvl in sorted(rows):
            r = rows[lvl]
            pour = r.get("phases", {}).get("pour", {})
            idle = pour.get("idle", {})
            seat, seat_idle = max(idle.items(), key=lambda kv: kv[1]) if idle else ("", 0)
            fl = flags_for(job, r)
            score = (100 - r.get("quality", 100)) + max(0, idle.get(job, 0) - IDLE_FLAG) + 20 * sum(
                s["covers"] for s in r.get("phases", {}).values())
            if fl:
                worst.append((min(79, score), "%s level %d: %s" % (run, lvl, ", ".join(fl))))
            table.append("| %s | %d | %s | %s | %s | %s | %s | %s | %s | %s | %s |" % (
                run, lvl, r.get("quality", "-"), r.get("medal", "-"),
                "%.0f (%.0f)" % (r["time"], r["gold"]) if "time" in r else "-",
                idle.get(job, "-"), "%s %d" % (JOB_NAMES.get(seat, seat), seat_idle) if seat else "-",
                pour.get("slips", "-"), "%s/%s" % (pour.get("starved", "-"), pour.get("bad", "-")),
                sum(s["covers"] for s in r.get("phases", {}).values()), ", ".join(fl)))
    worst.sort(key=lambda w: -w[0])
    lines.append("## Worst runs (what the video lane records next)")
    lines.append("")
    lines += ["%d. %s" % (i + 1, w[1]) for i, w in enumerate(worst[:10])] or ["Nothing flagged."]
    lines += ["", "## Checks (moments to watch)", "",
              "Each is a time into the run, which is the video time when the run is recorded.", ""]
    lines += moments[:60] or ["None."]
    if len(moments) > 60:
        lines.append("- ...and %d more in the logs" % (len(moments) - 60))
    lines += ["", "## Every level", ""] + table
    md = "\n".join(lines) + "\n"
    with open(os.path.join(out, "sweep.md"), "w") as f:
        f.write(md)
    print(md)


def _head():
    try:
        return subprocess.check_output(["git", "log", "--oneline", "-1"], text=True).strip()
    except Exception:
        return "?"


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--godot")
    ap.add_argument("--out", default="sweep_out")
    ap.add_argument("--set", default="riverlight,tutorial,boomtruck")
    ap.add_argument("--jobs", default=",".join(JOBS))
    ap.add_argument("--parallel", type=int, default=2)
    ap.add_argument("--fps", type=int, default=15)
    ap.add_argument("--report", metavar="DIR")
    a = ap.parse_args()
    if a.report:
        report(a.report)
        return
    if not a.godot:
        sys.exit("--godot is needed (or --report DIR)")
    os.makedirs(a.out, exist_ok=True)
    # import first, so a fresh pull's new classes and assets load (else every run hangs on the first screen)
    subprocess.call([a.godot, "--headless", "--path", ".", "--import"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    runs = []
    for s in a.set.split(","):
        args, limit = SETS[s]
        for job in a.jobs.split(","):
            runs.append(("%s_%s" % (s, job), args + ["--play=" + job], limit))
    with ThreadPoolExecutor(a.parallel) as ex:
        list(ex.map(lambda r: run_one(a.godot, a.out, r[0], r[1], r[2], a.fps), runs))
    report(a.out)


if __name__ == "__main__":
    main()
