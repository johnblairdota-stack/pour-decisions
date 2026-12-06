#!/usr/bin/env python3
"""Tonight's recordings: a rotation so every job on every level gets watched, not just the runs
the logs flag (logs miss bugs that only look wrong).

Every combination (tower or tutorial, level, job) is listed once in a fixed order that mixes
levels and jobs, and each night takes the next --count from it. After a full turn it starts
again. Runs flagged by the sweep (sweep.md "Worst runs") can be put first with --extra.

Usage:
  python3 tools/record/rotation.py --night 3 [--count 8] [--extra "name fps max args..."] > runs.txt
  python3 tools/record/rotation.py --list          # how many nights a full turn takes

The output is a runs list for record.ps1 ("name fps maxframes args..."). P1 plays the job
(--play) from the first second. A recording stops once the first pour and screed are done
(rec_wrap.gd), so Riverlight levels 4, 7 and 10 show their climb day first, then the pour. Spire
joins the rotation once its runs fit a night.
"""
import argparse
import random

JOBS = ["boom", "line", "pump", "poker", "screed", "hose"]
FPS = 15
# name -> (args per level, levels, frames before the run is stopped)
SETS = [
    ("riverlight", lambda n: ["--startlevel=%d" % n], range(1, 12), 15 * 60 * 25),
    ("tutorial", lambda n: ["--tutorial"], [1], 15 * 60 * 18),
    ("boomtruck", lambda n: ["--boomtruck"], [1], 15 * 60 * 12),
]


def all_runs():
    runs = []
    for name, args, levels, frames in SETS:
        for n in levels:
            for job in JOBS:
                tag = "%s-l%d_%s" % (name, n, job) if len(levels) > 1 else "%s_%s" % (name, job)
                runs.append("%s %d %d %s --play=%s" % (tag, FPS, frames, " ".join(args(n)), job))
    # fixed shuffle, so a night mixes towers, levels and jobs and the order never changes
    random.Random(276).shuffle(runs)
    return runs


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--night", type=int, default=0, help="0 for the first night, then 1, 2, ...")
    ap.add_argument("--count", type=int, default=8, help="recordings a night")
    ap.add_argument("--extra", action="append", default=[], help="a run line to put first")
    ap.add_argument("--list", action="store_true")
    a = ap.parse_args()
    runs = all_runs()
    nights = -(-len(runs) // a.count)
    if a.list:
        print("%d runs, %d a night: a full turn takes %d nights" % (len(runs), a.count, nights))
        return
    start = (a.night % nights) * a.count
    pick = (runs + runs)[start:start + a.count]
    print("# night %d of %d in the rotation" % (a.night % nights + 1, nights))
    for line in a.extra + pick:
        print(line)


if __name__ == "__main__":
    main()
