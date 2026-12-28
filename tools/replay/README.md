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
- **F9** drops a mark at this moment. **F10** pauses or resumes recording.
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

## Afterwards (tools/replay/view.py)

```
python3 tools/replay/view.py list  <replays folder>
python3 tools/replay/view.py marks <session>
python3 tools/replay/view.py at    <session> 12:34  --out sheet.jpg   # REC clock
python3 tools/replay/view.py at    <session> 7:42pm --out sheet.jpg   # PC clock (am/pm or @19:42)
python3 tools/replay/view.py need  <session> 12:34                    # frame files for that window
python3 tools/replay/view.py html  <session>                          # replay.html to scrub through
```

`at` prints the log from 20 s before to 10 s after the note (`--before`, `--after`) and makes a
picture sheet, one frame a second, each stamped with both clocks and the note's frame in red.

From a cloud thread, the session is on John's PC: copy `session.json` and `log.jsonl` first
(device_stage_files), run `need` to get the frame list (about 30 files for the default window),
copy those, then run `at`.
