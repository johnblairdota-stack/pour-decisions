---
name: gamedev
description: Improves how Pour Decisions looks, moves, sounds, plays and runs - light, materials, the Painted models, the site and city around it, crew animation, game feel, difficulty, TV HUD and phone UI, fps and stutter. Use when John says something looks flat, plastic, cheap or "AI made", feels stiff, plays boring, stutters or has low fps, or asks to polish or optimize part of the game, and for every critic round on visuals or design. Not for plain gameplay code, bug fixes, or the Brisbane city render (docs/city/METHOD.md rules that).
---

# Gamedev (Pour Decisions copy)

Adapted from [Serion89/gamedev](https://github.com/Serion89/gamedev) (MIT, see `LICENSE`, copied from commit 2947844). The reference files in `references/` are the originals. **This file wins where they differ, and the repo's CLAUDE.md wins over both.**

Improve what is there. Keep the design, the real site steps and the layout unless John asks for a change.

## Our overrides (read these first)

| The original says | In Pour Decisions |
|---|---|
| Sound: real recordings only, never generated | Our sounds are made with ElevenLabs (John's pick, 28 Nov). Keep that. Its timing, variation and mixing advice in `references/sound.md` still applies. |
| Take a scanned CC0 model first | The look is **Painted** (John's pick, 22-23 Dec). Free scanned models are welcome to try (John, 26 Dec): put the scan in, show it next to the Painted models around it (same camera, before and after), and let John judge whether it fits as is or needs repainting. Record each scan's source and licence. Real reference photos of the gear are fine to look at, even from sales sites (John, 24 Dec), but don't ship them. |
| Four graphics levels, `graphics_settings.gd` | We have Looks presets (scripts/look.gd, look_fx.gd) and Full/Lite graphics (scripts/settings.gd). Add a cheaper path there, never a second preset system. |
| Bake light for rooms that don't change | The site changes every pour and the sun moves (daylight.gd). Don't bake light. Do merge static meshes (`factory.gd` `bake()`, tag moving parts with meta `nobake`). |
| `fixed_shots.gd` for cameras | Use what the game has: `--shots=DIR --only=...` (dev_shots.gd), `--spireshots=DIR`, and `tools/record` for clips. |
| `-off shadow` switches to build in | Already built: `--bench=N --benchoff=shadows,msaa,glow,labels,particles,hud,views,world,vsync,split1,split2 --benchdump` (scripts/perf.gd). |
| Ask before changing story, layout or art direction | Same, plus CLAUDE.md design rules: real steps in the real order, the pay rule, locked seats stay locked. Ask John only when a real step would change. |
| Measure frame time on this machine | **Cloud frame times and colours mean nothing** (software GL, washed out). Pictures from the cloud are fine for shape, scale and layout. Frame times, colour and feel come only from John's PC, when a thread asks him. |

## Frame limit

- Target: John's PC (RTX 3060 Ti, Ryzen 5 5500, 1080p60). 60 fps = **16.7 ms**, measured in the heaviest place: Spire with split screen and a full crew mid-pour. The tablet is not checked unless it is measured there.
- The game is CPU bound (one thread: game script plus engine draw prep). Read the `[bench]` line's script / draw cpu / gpu split before choosing what to cut.
- A change that goes over the limit doesn't stay as it is: optimize it, make it cheaper, or put it behind a Look or Full graphics. Tell John both prices.
- Noise is about ±7 fps between runs: run the bench twice, compare medians.

## Loop

1. **See it.** Run the real game: cloud shots for shape, John's PC for colour and ms. Never judge from code alone. If it can't be seen, mark the result **unverified**.
2. **Name the fault** in plain words ("the hopper is one flat grey", "the pump op only presses A"), then find the technique in the matching reference file.
3. **Smallest change, largest effect.** Looks: light, then materials, then shapes, then dressing, then post. Speed: measure, then the largest cost first.
4. **Change one thing.** Keep a switch or the old build to compare.
5. **Prove it.** Same cameras before and after (`python3 .claude/skills/gamedev/scripts/compare.py before after compare`); bench ms on the PC for anything that could cost time. No gain: take it out and write down that it failed.
6. **Optimize** after any visual change: the pass in `references/optimization.md`, reporting pieces, shadow casters and ms (`--benchdump`) before and after.
7. **Hard eye.** Read the finished picture against the "Hard eye" list in `references/graphics.md`, zoomed in, as someone hunting a fault. Fix what it finds first.
8. **Regression round.** `tools/ci/smoke.sh` stays green. Look next to the change: floating parts, clipping, blocked bot paths, text cut off on a TV.
9. **Log** in the PR: what was wrong, what changed, pictures or numbers before and after, what was tried and dropped, what needs John (colour, fps, feel).

## Design and critic rounds

`references/design.md` and `references/art-direction.md` double as checklists for the recurring critique themes in `docs/scoreboard.md`:

| Scoreboard theme | Check from the references |
|---|---|
| no difficulty curve | difficulty curve with rest after each peak; new threat alone first, then combined |
| idle jobs | core loop: what each job does every 30 seconds, count the verbs |
| bots too perfect | record where players stall or botch; tune one number at a time |
| text too small for a TV | readable at TV distance, one thing large, soft shadow on bright and dark |
| colour-only marking | colour is never the only sign; greyscale check |
| game deciding for the player | one current objective, verb first, names the place; signposting before markers |
| phone controller | touch targets about 9 mm, safe area, taps over precise drags, survive losing focus |

A core-loop PR still names the scoreboard row it moves.

## Set scenes: the before and after for game changes

For anything a player sees or does, "Prove it" (step 5) uses the **set scenes**: short, repeatable
takes of every moment a playthrough goes through (`tools/replay/scenes.txt`, README there).

1. **Find the scene.** Pick the scenes that show the change. If no scene shows it, add one to
   `scenes.txt` first (one line, one moment, a `--take=<when>:<seconds>` trigger) and check it starts:
   `GODOT=<godot> tools/replay/check_scenes.sh <scene>`.
2. **Film before and after** at the same scene: `tools/replay/take.sh <scene> origin/main <out>` and
   `take.sh <scene> here <out>`, then `python3 tools/replay/view.py compare <before> <after> --out cmp.jpg`.
   On John's PC, `take_all.ps1` films a whole set and `compare.ps1` opens them side by side.
3. **Score it with the expert critics** in `tools/replay/CRITICS.md`: the couch player and the site
   veteran every time, plus the specialists the scene's tag asks for (game feel, animator, difficulty,
   co-op, 10-foot UI, onboarding, camera, lighting, QA, performance). Show the two builds as A and B in
   a random order. The judge (`tools/record/JUDGE.md`) checks each point in the code and the log.
4. **Put it in the PR:** the scenes filmed, the compare sheet, and each critic's score before and
   after for their own rubric. A fix that lifts one role and drops another says so.
5. **Pick the next fix** from the round's ranking: the lowest role score on the most-played scenes
   first, then the scoreboard row it moves.

## Which reference to read

| Complaint | Read |
|---|---|
| flat, plastic, blocky, empty, cheap, bad light | `references/graphics.md`, start values in `references/recipes.md` |
| a model or piece of gear, working from a photo | `references/objects.md` (with the Painted override above) |
| site, terrain, streets near the tower | `references/worlds.md` |
| stiff or floaty crew motion, hose, boom, crane swing | `references/animation.md` |
| HUD, menus, fonts, colour, composition | `references/art-direction.md` |
| boring, confusing, unfair, idle, phone controls | `references/design.md` |
| sound timing, mix | `references/sound.md` (with the ElevenLabs override above) |
| low fps, stutter, loading | `references/optimization.md` |

Several complaints: wrong things first (bugs, blocked progress), then clarity, then looks, then speed. Measure speed again after looks.

## Rules

- "Optimize without loss" means removing only work that can't be seen. Lowering distance, resolution or an effect is a setting, and goes in Lite or a Look, never silently into Full.
- Give John real numbers, also when the gain is small. Never call a result the best possible or fully optimized; say what wasn't checked (tablet, long play, other levels).
- Assets: only files whose licence allows it. Never take assets from other games. Record source and licence.
- Text in the world (signs, site boards, truck dockets) looks like an Aussie site made it: real wording, wear, reason to be there.
- Don't stack effects to hide weak basics. Bloom and grain over flat materials look worse.
- Look up engine calls for Godot 4.7; never set `volume_db` every frame (AudioServer crash).
- If the look isn't what John had in mind, ask him for a reference photo instead of guessing again.
