# Phone controller test tools

Test runs can have phones now. Before this, an autotest turned every phone away,
so nothing tested the controller page or what the game did with a phone's input.

| File | What it is |
| --- | --- |
| `scripts/phone_test.gd` | The game side: `--phonetest=N` lets N test phones join an autotest, holds the crew page till they're locked in, and answers a phone's `dbg` with what the game did with its input. |
| `fakephone.py` | A simulated phone (Python standard library only). It sends and reads exactly what the real page does. |
| `audit.py` | Starts headless games, connects simulated phones, checks every phone interaction and writes a report. |
| `page_drive.js` | The real controller page in a phone-sized headless Chromium (Playwright), played with taps. Catches JavaScript errors, saves a screenshot per screen, and can record the phone (`--video`). |

## Run it

```
python3 tools/phone/audit.py --godot /path/to/godot quick           # CI's check, about 1.5 min
python3 tools/phone/audit.py --godot /path/to/godot crew6 spire6     # 6 phones, a pour played only from phones
python3 tools/phone/audit.py --godot /path/to/godot riverlight_climb spire_climb spire_install tutorial --parallel 2
python3 tools/phone/audit.py --godot /path/to/godot towerpick topout --parallel 2   # the real start order; signing the top slab
python3 tools/phone/audit.py --godot /path/to/godot all --parallel 2   # every scenario (about an hour)
python3 tools/phone/audit.py --godot /path/to/godot quick --page --video   # the last phone is the real page, recorded
python3 tools/phone/audit.py --list
```

The report is `/tmp/phone-audit/report.md` (`--out DIR` to change it), with one
JSON per scenario (every check, what each phone was asked to press, and the last
messages both ways) and the game's log. Exit code 0 means every check passed.

## What it checks

- Joining: a wrong room code is turned away, phones get P1, P2... in order, a 7th is told the crew's full, a phone that drops and comes back keeps its number and job.
- The crew page: the roster, picking a free job, picking a taken one, the character arrows, FULL HELP, lock in, a locked phone can't change job, unlock, the day starts once everyone's in.
- Play: every job's ticket matches the job and has steps, the chibi is driven by the phone, the stick and A, B, X, Y reach the game (held and let go), a very quick tap still counts, and moving takes a covered job back.
- Smoko: the phone's menu button pauses for everyone, the stick moves down the menu, B gets back to work.
- Swaps: to a bot's job (ticket, roster, P number, the new chibi answers the phone), to a person's job (says it's taken). Two phones swapping to the same job at once: exactly one gets it and the other is told. Both holding A at once: each chibi gets its own.
- Buzz patterns reach every phone. A phone that drops mid-pour comes back to the same chibi, job and ticket.
- The wallet: the shop's utes and kit reach the phone, the chibi stands still while it's open, and buying what you can't afford says why.
- Knock off (free roam) from the phone's Smoko menu: the stick walks them round, holding B brings them back.
- The start order (`towerpick`): the countdown, P1's HOLD TO START, the hand of towers named on the phone, a card, the flight, the floor pick, the job.
- The top-out (`topout`): the phones play the top pour, then the signing screen, the seconds left, drawing and OK, and the game moving on.
- Climb and erection days: each seat's ticket has steps and a goal written as a sentence, the dogman's calls, the tag-line gauge, the crane cab's arrows. The dogman's dial: pushing at each call lights that call, and moves the load the way the stick pushed. The Spire cab seat: a phone swaps in and back out.
- Then each phone plays its job using only what its own screen shows: the pulsing button (held when it has a fill bar, let go when it says so), the stick toward the TV's "walk to" arrow, the boom remote toward the spot the TV shows, the cab's arrow. The table in the report says, job by job, what it was asked for, what it pressed, how long it stood idle, whether the leading hand had to cover, and what the job paid.

## Writing your own

```python
from fakephone import Phone
ph = Phone("my-token-123", code, ws_port)   # code and port: the game's "[phones] listening" log line
ph.connect(); ph.pick("poker"); ph.lock()
ph.wait_for(lambda q: q.screen == "play", 300)
ph.cues()          # the buttons the game is asking for right now
ph.hold("A", 1.2); ph.stick(0.5, 0)
ph.dbg()           # the game's own view: job, place, buttons down, covered, pause menu, where to walk
```

A phone player is `ai` underneath (like `--human`), so never key test help on
`p.ai` alone: a real phone would get it too. The cab helpers stay off in phone
tests (they only run with `--nophones`).
