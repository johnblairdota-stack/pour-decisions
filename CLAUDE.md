# Pour Decisions: rules for every Claude session

John designs this game and plays it. He is not a programmer. He works from his phone through a project chat, and parallel Claude threads build the game in PRs. This file holds the rules every session needs, including sessions that can't see the project memory.

## The game in one paragraph
Godot 4.7 (Forward+, standard build, GDScript only), couch co-op concrete pours. A crew of six, with bots filling any job nobody takes, and phones that join as controllers (web server on :8080/:8081). Riverlight (11 levels, Hamilton, Brisbane) and Spire (34 pours) are both towers, plus two tutorials: the water tower and the boom truck (a small footing at Bowen Hills, scripts/bowen.gd). The README is the player-facing guide, so keep it true.

## Design rules (John's, keep them)
- Anyone can play any job with no experience, have a good time at it, and learn the real physical steps.
- PAY RULE: no job earns money for actions that don't help the pour (no spam pay, no overfill pay, no idle pay).
- Dogging: slew left and right are always from the crane operator's point of view. Signal text belongs in the arrows, not floating.
- **Real steps, game timing** (John, 6 Dec). Every step is the real step, in the real order, with the real names and gear. The slump test follows AS 1012.3.1 (scripts/slump.gd). How long a step takes, how often it repeats and what a mistake costs are game choices made for fun. Ask John only when the step itself would change.
- Repeats get quicker (John, 6 Dec): the first time a step comes up in a pour is the full phone move; later repeats of the same step are shorter, and go back to full after a botch. Never a skip button.
- Locked seats stay locked (John, 6 Dec): bot-only jobs (pour-day crane op and doggers, climb-day boom op, gate crew) are not opened to players, because of clashing camera needs and too little work.
- The recurring critique themes are the main target: bots too perfect, no difficulty curve, idle jobs, text too small for a TV, colour-only marking, and the game making decisions for the player.
- Those themes are scored in `docs/scoreboard.md`. A core-loop PR names the row it moves in its description. The scoreboard numbers are refreshed once a week or with a release, not in every PR.

## How work flows
- One PR per topic. A thread may bundle small fixes on the same topic into one PR, with a "How to see it" line for each fix.
- **Merging** (John, 6 Dec). John OKs merges in words. "merge N" merges that PR; "merge all green" merges every open PR whose CI is green and whose thread says it is done. Render-only PRs (city model and Blender files, no game scripts touched) merge themselves once every check is green. Merges can run from a cloud thread, so they don't wait for John's PC. Never merge a red PR.
- **CI must be green.** `.github/workflows/smoke.yml` runs `tools/ci/smoke.sh` on every PR. Don't ask John to merge a red PR. If CI is red because of your change, fix it. If main was already red, say so.
- Every PR description has a **"How to see it"** line: which tower, which level, and what to look at, so John can check it in two minutes.
- **Work-in-progress limit:** at most 3 threads building game code plus 1 design/research thread at a time. Render and city model threads (which never touch game scripts) don't count. New ideas go on the list and wait.
- **No sync after every merge.** Merges go to main, and the release job (`tools/release/release.ps1` on John's PC) ships main to his PC folder every evening (about 6 PM Brisbane) when the PC is online and no Godot window is open, or when John says "ship it". The tablet syncs only when it's plugged in and John says so. Only the release thread runs it.
- **Core loop share:** at least half of each week's game PRs should move a scoreboard row. New towers, flights and renders are fine alongside.
- **Long runs go to the cloud first.** Full autotests, recordings and builds run in the cloud. John's PC is only for colour, fps and feel checks, and only when a thread asks him.
- Render critic loops are capped at 5 rounds, or stop after 2 rounds with no gain. Showcase pages are refreshed at milestones, not after every model change.

## Code map (big files, edit with care)
| File | Lines (6 Dec) | What's in it |
| --- | --- | --- |
| scripts/main.gd | ~3.4k | game flow, phases, levels, the main loop, player handling, autotest flags. **Still big. Don't add to it.** |
| main.gd's parts (17 Dec split) | 130–850 each | each is a RefCounted made in main.gd with the game passed in (`m` or `game` in the file): site_build, game_camera, open_flights, slab_end, close_ups, menu_tower, dev_shots, see_through, daylight, level_kit, jobs, slab_sign, world_labels, stations, boom_rig, hud_feed, hose, cover, assembly_state, pour_day, skill, erect_days, equipment_tour, walk_area. Functions other scripts call on the game stay in main.gd as one-line forwarders. |
| scripts/explore.gd | ~4.8k | free roam |
| scripts/line.gd | ~4.8k | trucks, hopper, pump, riser, clamps, slump (role key "line" = truck hand) |
| scripts/climb.gd | ~3.2k | climb days, boom tower jacking |
| scripts/pour.gd | ~2.0k | concrete volume and finish (pour.vol_k) |
| scripts/hud.gd, ui.gd | | TV HUD and shared UI |
| scripts/bots.gd | | bot behaviour |
| scripts/controller_page.gd | | the phone controller page |

- **New code goes in a new file.** A new tower, mode or system gets its own script, not more lines in main.gd. When you touch a big file anyway, move a self-contained piece out if you safely can.
- Several threads touch main.gd, line.gd, pour.gd, ui.gd, hud.gd, pause.gd and climb.gd. Keep diffs there small. Rebase on main before opening the PR, and again before asking for a merge.
- Role keys stay "line" and "pump" in code, even where the display names changed.

## Testing
- Quick check (about 10 min, what CI runs): `GODOT=/path/to/godot tools/ci/smoke.sh`. It imports, then runs short all-bot autotests (Riverlight top floor, tutorial, boom truck tutorial, Spire top floor). Each run must finish with no script errors and no stalls. Each run uses a throwaway user folder, so saved progress never affects a test.
- Full run: `godot --headless --path . --fixed-fps 60 -- --autotest --nophones`. All 11 levels take 25–60 min. Don't run more than 2 at once or they time out.
- Getting Godot in the cloud: download `Godot_v4.7.2-stable_linux.x86_64.zip` from the godotengine GitHub releases, then `--headless --path . --import`.
- Syntax only: `pip install gdtoolkit && gdparse scripts/*.gd`.
- Phones in test runs: `python3 tools/phone/audit.py --godot <godot> quick` (CI runs it). Simulated phones join a `--phonetest` game and check joining, the crew page, every button, Smoko, swaps and climb-day cards, then play each job from the phone alone. `--page --video` adds the real controller page in Chromium, recorded. See `tools/phone/README.md`.
- Other dev flags live in main.gd (`--startlevel=N`, `--site=spire`, `--tutorial`, `--boomtruck`, `--shots=DIR --only=...`, `--trucktest`, `--human=<role>`, `--play=<role>`). `--human` is an idle P1 (to test covers and nudges); `--play` is a P1 working the job from the first second, so use `--play` for recordings that should show a player at work. `--human` people are bots underneath, so drive them with ai_slow/ai_move, not Input.action_press.
- **Cloud renders are washed out** (software GL). Don't "fix" colour or exposure from a cloud shot. Check colour and fps on John's PC.
- Godot 4.7 can crash (AudioServer race) if `volume_db` is set every frame. Only set it when it changes.

## John's PC and tablet
- Play folder: `C:\Users\John\Documents\PourDecisions`. Tools: `C:\Users\John\Documents\PourDecisions-tools`. Back it up before overwriting anything, which the release script does.
- Never kill every Godot process. Kill only the PID your session started, because John may be playing.
- If a changed image still looks old, the `.godot\imported` cache is stale. The release script clears stale entries.
- The tablet (Galaxy Tab S10 Ultra) gets files over USB/MTP from `sync_to_tablet.ps1`. It must be unlocked with File transfer allowed. Only one sync runs at a time.

## The Brisbane model (renders)
- Rules, the detail ladder and the plan are in `docs/city/METHOD.md`. Where the model stands is `docs/city/coverage.md`.
- It takes the one design/research slot and never edits game scripts.
- Blender runs in the cloud only: `tools/city/setup_cloud.sh` (one version for every thread).
- A model PR runs `python3 tools/city/coverage.py` and `python3 tools/city/check.py` and says which coverage number moved. CI runs the check ("City model check").

## Repo hygiene
- Large reference material (photos, LiDAR, render pairs) belongs in the project files folder, not in git. Don't add files over ~5 MB without a reason.
- Never commit secrets or John's own site photos.
