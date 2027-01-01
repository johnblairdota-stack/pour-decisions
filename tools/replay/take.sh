#!/usr/bin/env bash
# Film a compare take: one scene from tools/replay/scenes.txt, in this checkout or in any older
# version (a commit, a release tag like r20261221-1022, or "main"), recorded with the replay
# recorder at 10 pictures a second. Two takes of the same scene open side by side in
# tools/replay/compare.html, lined up on the moment the scene starts.
#   GODOT=/path/to/godot tools/replay/take.sh <scene> <here|git ref> <out dir> [seconds limit]
#   e.g. tools/replay/take.sh tut_slump r20261221-1022 /tmp/takes
#        tools/replay/take.sh tut_slump here /tmp/takes
# TAKE_FPS=3 films 3 pictures a second instead of 10 (about 3x quicker in the cloud).
# In the cloud it draws only the frames it keeps (--replayfast); pictures come out washed out
# (software GL), fine for movement and timing, not for colour.
set -euo pipefail
prepare_only=0
if [ "${1:-}" = "--prepare" ]; then prepare_only=1; set -- "-" "$2" "/tmp"; fi
scene="$1"; ref="$2"; out="$(realpath -m "$3")"; limit="${4:-1800}"
G="${GODOT:-godot}"
here="$(cd "$(dirname "$0")/../.." && pwd)"
flags=$(grep -E "^$scene[[:space:]]" "$here/tools/replay/scenes.txt" | head -1 | sed -E "s/^$scene[[:space:]]+//; s/[[:space:]]+#.*$//")
[ -n "$flags" ] || [ $prepare_only = 1 ] || { echo "no scene '$scene' in tools/replay/scenes.txt"; exit 1; }
mkdir -p "$out"
if [ "$ref" = "here" ]; then
  dir="$here"; tag="here-$(git -C "$here" rev-parse --short HEAD)"
else
  sha=$(git -C "$here" rev-parse --short "$ref")
  dir="/tmp/take_$sha"; tag="$ref-$sha"
  if [ ! -d "$dir" ]; then
    git -C "$here" worktree add --detach "$dir" "$sha" >/dev/null
    # (a copy of this version's import cache saves a long first import)
    [ -d "$here/.godot" ] && cp -r "$here/.godot" "$dir/.godot"
  fi
  # (the build stamp the recorder reads, as the release job writes it)
  echo "$ref $sha $(git -C "$here" log -1 --format=%cs "$sha")" > "$dir/build.txt"
  mkdir -p "$dir/tools/replay"
  cp "$here/scripts/replay_rec.gd" "$dir/tools/replay/_rec.gd"
  cp "$here/tools/replay/take_wrap.gd" "$dir/tools/replay/take_wrap.gd"
  [ -f "$dir/.take_imported" ] || { timeout 900 "$G" --headless --path "$dir" --import >/dev/null 2>&1 || true; touch "$dir/.take_imported"; }
fi
[ $prepare_only = 1 ] && exit 0
tag=$(echo "$tag" | tr '/' '_')
ud=$(mktemp -d)
# shellcheck disable=SC2086
XDG_DATA_HOME="$ud" timeout "$limit" xvfb-run -a -s "-screen 0 1600x900x24" "$G" --rendering-driver opengl3 \
  --path "$dir" --resolution 1280x720 --fixed-fps 30 -s res://tools/replay/take_wrap.gd -- --autotest --nophones \
  --replay="$out" --replaytag="$scene@$tag" --replayfps=${TAKE_FPS:-10} --replayfast $flags > "$out/$scene@$tag.log" 2>&1 || true
rm -rf "$ud"
ls -d "$out"/*-"$scene@$tag" | tail -1
