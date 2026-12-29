#!/usr/bin/env bash
# A bot replay in the cloud: an all-bot (or --play=<job>) test run recorded in the same format as
# John's own playtests, so both open in the same viewer (tools/replay/view.py html).
#   GODOT=/path/to/godot tools/replay/bot_run.sh <out dir> <name> <seconds> [game flags...]
#   e.g. tools/replay/bot_run.sh /tmp/replays l3_line 1500 --startlevel=3 --play=line
# Game time runs at --fixed-fps 30 and only the frames before each picture are drawn
# (--replayfast), so it goes several times quicker than a full recording. Cloud pictures come out
# washed out (software GL): fine for what happened, not for colour.
set -euo pipefail
out="$1"; name="$2"; limit="$3"; shift 3
G="${GODOT:-godot}"
cd "$(dirname "$0")/../.."
ud=$(mktemp -d)
mkdir -p "$out"
XDG_DATA_HOME="$ud" timeout "$limit" xvfb-run -a -s "-screen 0 1600x900x24" "$G" --rendering-driver opengl3 \
  --path . --resolution 1280x720 --fixed-fps 30 -- --autotest --nophones \
  --replay="$out" --replaytag="$name" --replayfast "$@" > "$out/$name.log" 2>&1 || true
rm -rf "$ud"
s=$(ls -d "$out"/*-"$name" 2>/dev/null | tail -1)
[ -n "$s" ] && python3 tools/replay/view.py html "$s"
