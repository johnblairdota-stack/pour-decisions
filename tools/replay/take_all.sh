#!/usr/bin/env bash
# Film every scene in tools/replay/scenes.txt (or the ones named) for one version, two at a time:
#   GODOT=<godot> tools/replay/take_all.sh <here|git ref> <out dir> [scene ...]
# The set lands in <out dir>/<ref>/, one session folder a scene, plus set.txt (which version,
# which scenes started and which never reached their moment). Open two sets in compare.html.
# In the cloud a scene takes 15-40 min (software GL), so a whole set is a long cloud job: John's PC
# does it far quicker with take_all.ps1.
set -uo pipefail
ref="$1"; base="$(realpath -m "$2")"; shift 2
here="$(cd "$(dirname "$0")/../.." && pwd)"
scenes=("$@")
[ ${#scenes[@]} -eq 0 ] && mapfile -t scenes < <(grep -vE '^\s*(#|$)' "$here/tools/replay/scenes.txt" | awk '{print $1}')
out="$base/$(echo "$ref" | tr '/' '_')"
mkdir -p "$out"
PAR="${PAR:-2}"
run() {
  local s="$1"
  if "$here/tools/replay/take.sh" "$s" "$ref" "$out" "${LIMIT:-3600}" >/dev/null 2>&1; then :; fi
  local d; d=$(ls -d "$out"/*-"$s@"*/ 2>/dev/null | tail -1)
  if [ -n "$d" ] && grep -q '"take_end"' "$d/log.jsonl"; then echo "$s ok $(basename "$d")"
  elif [ -n "$d" ] && grep -q '"take_start"' "$d/log.jsonl"; then echo "$s CUT SHORT by the time limit $(basename "$d")"
  else echo "$s NEVER STARTED (see $out/$s@*.log)"; fi
}
# (the old version's worktree and import first, once, so the parallel takes don't race for it)
[ "$ref" != "here" ] && "$here/tools/replay/take.sh" --prepare "$ref" >/dev/null 2>&1
{
  echo "version $ref ($(git -C "$here" rev-parse --short "$( [ "$ref" = here ] && echo HEAD || echo "$ref")")), filmed $(date -u +%F' '%H:%M) UTC"
  for s in "${scenes[@]}"; do
    while [ "$(jobs -rp | wc -l)" -ge "$PAR" ]; do sleep 5; done
    run "$s" &
  done
  wait
} | tee "$out/set.txt"
