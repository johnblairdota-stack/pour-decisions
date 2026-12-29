#!/usr/bin/env bash
# Checks every scene in scenes.txt still reaches its moment, quickly: each runs headless (the log
# only, no pictures) until its take starts. Run it after a change that renames a step, and fix the
# scene's words when one says NEVER STARTED.
#   GODOT=<godot> tools/replay/check_scenes.sh [scene ...]
set -uo pipefail
here="$(cd "$(dirname "$0")/../.." && pwd)"; cd "$here"
G="${GODOT:-godot}"; PAR="${PAR:-3}"; LIMIT="${LIMIT:-600}"
scenes=("$@")
[ ${#scenes[@]} -eq 0 ] && mapfile -t scenes < <(grep -vE '^\s*(#|$)' tools/replay/scenes.txt | awk '{print $1}')
tmp=$(mktemp -d)
one() {
  local s="$1" flags
  flags=$(grep -E "^$s[[:space:]]" tools/replay/scenes.txt | head -1 | sed -E "s/^$s[[:space:]]+//; s/[[:space:]]+#.*$//")
  # (stop as soon as the take starts: a 1 s take)
  flags=$(echo "$flags" | sed -E 's/(--take=[^ ]*):[0-9.]+/\1:1/')
  local t0=$SECONDS
  # shellcheck disable=SC2086
  XDG_DATA_HOME="$tmp/ud_$s" timeout "$LIMIT" "$G" --headless --path . --fixed-fps 30 -- --autotest --nophones \
    --replay="$tmp/$s" --replaytag="$s" $flags > "$tmp/$s.log" 2>&1
  local st; st=$(grep -h '"take_start"' "$tmp/$s"/*/log.jsonl 2>/dev/null | head -1 | sed -E 's/.*"t":([0-9.]+).*/\1/')
  local errs; errs=$(grep -c "SCRIPT ERROR" "$tmp/$s.log")
  if [ -n "$st" ]; then printf "%-22s ok   starts %6ss into the run (%ds)%s\n" "$s" "$st" $((SECONDS - t0)) "$([ "$errs" != 0 ] && echo ", $errs script errors")"
  else printf "%-22s NEVER STARTED in %ds%s\n" "$s" $((SECONDS - t0)) "$([ "$errs" != 0 ] && echo ", $errs script errors")"; fi
}
for s in "${scenes[@]}"; do
  while [ "$(jobs -rp | wc -l)" -ge "$PAR" ]; do sleep 2; done
  one "$s" &
done
wait
rm -rf "$tmp"
