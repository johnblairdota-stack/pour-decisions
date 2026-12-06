# Recording game runs for the critics

The record-and-critique loop (blind critics judge videos of the game, then we fix the fair points)
needs videos of real runs: every job, every day type, every tower. These tools make them.

- `rec_wrap.gd` is a `-s` SceneTree script. It loads the game as usual, prints `[rec]` lines with the frame
  number at each phase change, and quits a few seconds after the pour and screed are done
  (`REC_UNTIL`, `REC_TAIL`). With `REC_PHONE` set it registers the phone token `rectoken1` for P1, so a
  scripted phone page can join an autotest run (normally phones can't).
- `record.ps1` runs a list of recordings on John's PC with Godot's Movie Maker, two at a time, each with
  a throwaway user folder. **Run it from a clone of the repo, never the play folder**, and only while
  John isn't playing. It only ever stops the Godot processes it started.

In the cloud (software GL, washed-out colours, about 30 min per Riverlight L1 pour):

```
xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --resolution 1280x720 --path . \
  --fixed-fps 15 --write-movie out/NAME.avi --quit-after 3600 -s res://tools/record/rec_wrap.gd \
  -- --autotest --nophones --graphics=lite --startlevel=1 --human=boom
```

Then re-encode (`ffmpeg -i NAME.avi -vf scale=1280:720 -c:v libx264 -crf 26 NAME.mp4`) and take a still
every 3 s for the critics. `--human=<job>` makes that job P1, idle, so the video shows how the game
treats a player who's put the controller down (the leading hand covers them).

## The sweep (every level and job, logs only)

`sweep.py` runs the autotest for every job with P1 playing it (`--play=<job>`), two at a time, with
no video. It turns the logs into `sweep.md`: one row per level and job, plus the 10 worst runs.
Those 10 are what the video lane records next.

```
python3 tools/record/sweep.py --godot <godot> --out sweep_out --set riverlight,tutorial,boomtruck
python3 tools/record/sweep.py --godot <godot> --out sweep_spire --set spire    # long: run it overnight
python3 tools/record/sweep.py --report sweep_out                              # rebuild the table
```

The numbers come from `scripts/run_stats.gd`, which prints a `[stats]` line at the end of each
pour, climb and mast climb, in autotests only. The line gives:

- idle %: the share of the phase each seat had no button to press and wasn't walking
- bot slips
- blockages, split into a starved line and a bad load
- covers

These are the numbers behind scoreboard rows 1, 4 and 7.

## Judging

`JUDGE.md` is the brief for the judge agent. It reads the critics' notes against the code, the
sweep and John's rulings, and drafts `judged.md`. A person in the thread checks that draft before
anything is fixed.

`record.ps1` now converts each `.avi` to an `.mp4` with ffmpeg and deletes the `.avi`, which is
about 1 GB a run. Pass `-KeepAvi` to keep the raw files.
