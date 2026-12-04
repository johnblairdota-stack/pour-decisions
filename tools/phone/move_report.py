#!/usr/bin/env python3
"""Sum up a playtest's move log (user://move_log.csv, written by scripts/move_log.gd).

    python3 tools/phone/move_report.py PATH/TO/move_log.csv [--since 2026-12-05] [--md out.md]

On John's PC the file is in %APPDATA%\\Godot\\app_userdata\\Pour Decisions\\move_log.csv.

One row per move and step, worst first. "Trouble" adds up the signs a pad isn't working:
people dropping it for plain A, fix-it words, idle nudges, leaving by accident, and moves
that didn't finish.
"""
import argparse
import csv
import statistics
import sys
from collections import Counter, defaultdict


def load(path, since):
    with open(path, newline="", encoding="utf-8") as f:
        rows = [r for r in csv.DictReader(f) if not since or r["when"] >= since]
    return rows


def summarise(rows):
    groups = defaultdict(list)
    for r in rows:
        groups[(r["move"], r["step"])].append(r)
    out = []
    for (move, step), rs in groups.items():
        n = len(rs)
        secs = [float(r["seconds"]) for r in rs]
        a = sum(int(r["used_a"]) or int(r["simple"]) for r in rs) / n
        fixes = sum(int(r["fixes"]) for r in rs) / n
        nudges = sum(int(r["nudges"]) for r in rs) / n
        leaves = sum(int(r["leaves"]) for r in rs) / n
        done = sum(int(r["done"]) for r in rs) / n
        words = Counter(w for r in rs for w in r["fix_words"].split("|") if w)
        inputs = Counter(r["input"] for r in rs)
        trouble = a * 3 + fixes + nudges * 2 + leaves * 3 + (1 - done) * 2
        out.append({"move": move, "step": step, "n": n, "median_s": statistics.median(secs), "a": a,
                    "fixes": fixes, "nudges": nudges, "leaves": leaves, "done": done,
                    "words": ", ".join(f"{w} x{c}" for w, c in words.most_common(3)),
                    "inputs": ", ".join(f"{k} {v}" for k, v in inputs.most_common()), "trouble": trouble})
    out.sort(key=lambda d: -d["trouble"])
    return out


def table(out, total):
    lines = [f"{total} moves logged.", "",
             "| Move | Step | Times | Median s | Dropped for A | Fix words each | Nudges each | Left by B | Finished | Top fix words | Input |",
             "|---|---|---|---|---|---|---|---|---|---|---|"]
    for d in out:
        lines.append(f"| {d['move']} | {d['step']} | {d['n']} | {d['median_s']:.1f} | {d['a']:.0%} | {d['fixes']:.1f} | "
                     f"{d['nudges']:.1f} | {d['leaves']:.1f} | {d['done']:.0%} | {d['words']} | {d['inputs']} |")
    return "\n".join(lines)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("csv")
    ap.add_argument("--since", default="", help="only rows on or after this date/time (e.g. 2026-12-05)")
    ap.add_argument("--md", default="", help="also write the table to this markdown file")
    args = ap.parse_args()
    rows = load(args.csv, args.since)
    if not rows:
        print("no moves logged", file=sys.stderr)
        return 1
    text = table(summarise(rows), len(rows))
    print(text)
    if args.md:
        with open(args.md, "w", encoding="utf-8") as f:
            f.write("# Move log report\n\n" + text + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
