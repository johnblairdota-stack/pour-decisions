# Playtest replays

A dev tool so John can play, jot down times ("12:40 truck hand stuck at the bay"), and a Claude
thread can later look at exactly what was on screen and what the game was doing then. It records
pictures and a log. It is not a re-simulation: the game isn't deterministic (bots roll dice,
physics), so playing the inputs back wouldn't show the same thing.

## While playing (scripts/replay_rec.gd)

- It turns on by itself whenever the game runs windowed on a PC. Test runs don't record unless
  you add `--replay`. `--noreplay` turns it off.
- **REC 12:34** in the bottom left corner is the session clock. Write that time in your notes, or
  just the PC's clock time ("7:42 pm"). Both work.
- **F9** drops a mark at that moment and pauses the game while you type a few words about it
  (Enter saves; Esc keeps the mark with no words). **F10** pauses or resumes recording.
- The version is stamped on every session (`build` in session.json and beside the REC clock):
  the release job writes `build.txt` (release name, main's commit, date) into the play folder; a
  git clone shows its branch and commit. `scripts_md5` tells two runs of the same build apart if
  the code was changed locally.
- Trouble is flagged by itself (`check` events): a person's button waiting 20 s with no hands on
  it, a person idle 45 s, Macca covering a person, the frame rate under 20 for 3 s, and in bot runs
  every run_stats.gd [check]. Errors are logged too.
- One session runs from launch to quit, through restarts and tower changes.
- Where it goes: `Documents\PourDecisions-replays\<date-time>\`, next to the play folder. The
  release backup, the tablet copy and Godot's importer don't touch it. If that can't be written,
  it uses `user://replays`. `--replay=<dir>` puts it somewhere else.
- Size: 2 pictures a second at 960 wide, about 150-250 MB an hour. The oldest sessions are
  deleted once all of them pass 2.5 GB.

A session folder holds:

| File | What's in it |
| --- | --- |
| `session.json` | start time (PC clock), tower, window size, renderer, launch flags |
| `log.jsonl` | a `state` line every second (phase, level, fps, the toast and signal on screen, the camera, and for each job: who drives it (P1 phone, P2 pad, bot, covered), where they stand, their task, the button they're on and how far along it is, what they're holding, how long a person's been idle), plus `phase`, `toast`, `signal`, `scene`, `mark` and `print` events (every line the game prints, errors included) as they happen |
| `frames/f_NNNNNN.jpg` | the screen; NNNNNN is the session time in half seconds |

On Forward+ (John's PC) the screen is read back from the GPU without stalling the frame. Other
renderers use `get_image()`. Saving the jpg runs on a worker thread.

## Watching one: tools/replay/player.html

Open `tools/replay/player.html` (in the play folder too) in a browser. No server or Python needed.
- **Open a playtest or bot replay folder**: pick a session folder (or the whole replays folder:
  it opens the newest session).
- **Open a clip**: pick a recording's `.mp4` and its `.log` (tools/record). Its [check] lines
  carry the video time, so the problems line up with the video. Newer recordings also get a
  `replays/` folder beside the videos: pick that session's `log.jsonl` with the `.mp4` to get the
  whole game log alongside the video.
- Play at 1x to 16x, step a picture at a time, type a time (REC "12:34" or the PC's "7:42pm"),
  jump to the next or previous mark or problem, click any line in the list. Marks are red and
  problems orange on the bar under the picture. Under the picture: the phase, fps, and each job's
  driver, task and button at that moment.

## Bot replays

Test runs record the same way with `--replay`, on game time (so a slow cloud run still plays
back at the game's pace). `tools/record/record.ps1` gives each video a replay beside it, and in the
cloud `tools/replay/bot_run.sh <out> <name> <seconds> [game flags]` records one (pictures only
drawn when taken, `--replayfast`), then builds its `replay.html`.

## Afterwards (tools/replay/view.py)

```
python3 tools/replay/view.py list  <replays folder>
python3 tools/replay/view.py marks <session>
python3 tools/replay/view.py at    <session> 12:34  --out sheet.jpg   # REC clock
python3 tools/replay/view.py at    <session> 7:42pm --out sheet.jpg   # PC clock (am/pm or @19:42)
python3 tools/replay/view.py need  <session> 12:34                    # frame files for that window
python3 tools/replay/view.py html  <session>                          # replay.html: the player with this session built in
```

`at` prints the log from 20 s before to 10 s after the note (`--before`, `--after`) and makes a
picture sheet, one frame a second, each stamped with both clocks and the note's frame in red.

From a cloud thread, the session is on John's PC: copy `session.json` and `log.jsonl` first
(device_stage_files), run `need` to get the frame list (about 30 files for the default window),
copy those, then run `at`.

## Comparing versions: scenes, takes and sets

A full session never plays out the same way twice, so a comparison films **takes**: short named
scenes from `scenes.txt`, one for each moment a playthrough goes through (91 so far: the opening (crew page, the hand of towers, each fly-in), the water
tower and boom truck tutorials, Riverlight's first slab, each kind of story day (traffic, hot, rain,
dawn, gusty, Hard incidents), climb day, smoko and top floor, crew moments (Macca covering, split
screen, taking a bot's job, the shovel, a Spire crane lift and a west wing lift landing, signing the top
slab), Spire's install day, pours, mid tower and every kind of climb
day, and knock off). Each runs all bots at `--fixed-fps 30` with the same
dice, P1 on the job the moment is about, recorded at 10 pictures a second. It marks `take_start`
the first frame its moment arrives. The moment can be a phase (`pour`, `pour+30`), a job's button
(`cue=line/fill_and_rod`), the task at the top (`task=bay_2`), a toast (`toast=blockage`) or a
printed line, joined with `&`. The same scene in the same version plays out frame for frame the
same, so a difference between two versions is a real change.

```
GODOT=<godot> tools/replay/take_all.sh r20261221-1022 /tmp/sets     # every scene, one version
GODOT=<godot> tools/replay/take_all.sh here /tmp/sets                # this checkout
GODOT=<godot> tools/replay/take.sh tut_slump here /tmp/takes         # one scene
GODOT=<godot> tools/replay/check_scenes.sh                           # does every scene still reach its moment?
python3 tools/replay/view.py compare <old take> <new take> --step 1 --length 20 --out cmp.jpg
```

On John's PC: `powershell -ExecutionPolicy Bypass -File tools\replay\take_all.ps1 -Ref play`
films the build he plays, and `-Ref r20261221-1022` (or any tag or commit) films an older one. Sets go
in `Documents\PourDecisions-takes\<ref>\`, and `set.txt` lists which scenes started. The PC is far
quicker than the cloud, where a scene takes 15-40 minutes.

An older version is checked out (a git worktree in the cloud, a clone on the PC) and filmed with
today's recorder through `take_wrap.gd`, so any commit or release tag works, even one from before the
recorder existed. `compare.html` takes one take or a whole set on each side. With sets, pick
the scene from the list. The two play side by side, in step from the moment, each labelled with
its build, at 0.25x to 4x, with an offset for a version that gets there sooner.

On the PC, `powershell -ExecutionPolicy Bypass -File tools\replay\compare.ps1` (the desktop's **Compare clips**) opens
compare.html with every set in `Documents\PourDecisions-takes` already there: pick the OLD and NEW version and the
scene from lists, no folders to open. It serves that folder on localhost only, and new clips show up while a set is
still filming.

When a step's words change in the game, `check_scenes.sh` reports the scene as NEVER STARTED (it
runs every scene headless in about 15 minutes in the cloud). Fix that scene's line in
`scenes.txt`, and add a scene for anything new.

A take of the top-out (`tut_topout`, `rl_topout`, `sp_topout`) or of the Bowen Hills pack-up runs
past the top-out screen. Builds from before 30 Dec quit one second after it, so those scenes come
out CUT SHORT when an older build is filmed. That's the old build, not the scene.

The fly-in scenes (`open_cards`, `open_flyin_rl`, `open_flyin_spire`, `open_title`) freeze on the PC
when they're filmed as a take (`--take`): the film sticks on one frame for several seconds and shows
square patches, then jumps ahead. It happens with or without `--fixed-fps`, and a recorded run
without `--take` plays the film through, so John's own recorded playtests aren't affected. Until
it's found, film these four with `--replay` only (no `--take`), or leave them out of scoring. The
cause isn't known yet. Two places to look: the take reseeds the global dice (`seed()` in
replay_rec.gd `_ready`), and the scene's own flags (`--pickplay`, `--pickwait`) change how the opening runs.

## Scoring a set: the expert critics

`CRITICS.md` holds twelve critic roles, each with a different excellence and its own 0-10 score:
game feel, animation, difficulty, co-op, 10-foot UI, onboarding, camera, lighting, QA, performance,
the site veteran and the first-time couch player. A round picks the experts each scene's tag asks
for, shows the two builds as A and B in a random order, and keeps one score line per role per
round, so the ranking shows which kind of quality moved. The judge brief is
`tools/record/JUDGE.md`. The gamedev skill (`.claude/skills/gamedev/SKILL.md`, "Set scenes") uses
these takes and critics as the before and after for every change a player sees.
