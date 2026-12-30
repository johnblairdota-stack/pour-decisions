# Critic roles for set scene rounds

A scoring round over a set of takes (tools/replay/scenes.txt, filmed with take_all) uses blind
critics: each one sees only the pictures, sheets or clips and the scene's one-line note, never the
code. Then a judge with the code and the logs sorts their points (tools/record/JUDGE.md).

The four critics we started with (first-time couch player, game designer/UX, pump and site
veteran, TV readability from 3 m) all look at the whole game. They keep finding the same big
themes, and they miss faults that only a specialist sees. These roles are specialists. Each one
has a different excellence, looks at a different thing, and scores its own 0-10 number per scene,
so a round shows *which kind* of quality moved between two builds.

## How to run a round

1. **Pick the cast for each scene** from the table at the end (the scene tags), 4 to 6 critics.
   Always keep the **couch player** and the **site veteran**; add the specialists the scene's tag
   asks for. Rotate the rest so every specialist sees every tag at least once a week.
2. **Give each critic:** their role block below (copied whole), the scene list with the one-line
   notes from scenes.txt, the pictures (`view.py compare` sheets for two builds, or a take's
   frames at 2 a second), and nothing else. No code, no PR text, no earlier rounds' notes. When
   comparing builds, label them only **A** and **B** in a random order per scene, so a critic
   can't favour "the new one".
3. **Each critic writes** `<role>.md`: for each scene, a score 0-10 against their own rubric,
   then their faults, each with the scene, the take time (m:ss from take_start), how sure they
   are (sure / maybe), and what they would change. Between A and B: which is better *for their
   rubric*, by how much (same / slightly / clearly), and why in one line.
4. **The judge** (JUDGE.md) checks each fault in the code and the log.jsonl, marks it, and adds
   one row per role to the round's ranking: the role's mean score per tag, and the change from
   the last round. A fix PR names the scene, the role and the scoreboard row it moves.
5. **Rulings stand.** Everything under "John's rulings" in JUDGE.md applies to every critic: the
   judge marks a fault that re-raises a ruling as Not fair.

Cloud takes: pictures are washed out (software GL) and frame times mean nothing there. The
lighting artist and the performance engineer only score **PC sets** (John's PC); on a cloud set
they judge shape, silhouette and readability only, and say so.

Critics are Opus or Sonnet subagents with no tools but reading the pictures. Keep each one
under about 40 pictures a scene, or it skims.

---

## The roles

Copy a role's block whole into the critic's brief.

### 1. Game feel engineer (juice)
*Excellence: makes every press feel like it did something.* Has shipped action games where the
difference between flat and great was 80 ms of anticipation and a two-frame squash.
- Look at: every action the player's job does in the scene. Is there anticipation (wind-up)
  before it, a clear contact frame, a reaction after (dust, splash, shake, squash, sound cue on
  screen, a number)? Does the world answer: concrete moves, the hose kicks, the truck rocks?
- Hunt for: actions that just change a number, a button press with no visible result in the
  next half second, effects that hide the action, the same reaction for a big and a small thing.
- Score (feel): 0 nothing happens when you act · 5 it reacts but weakly or late · 10 every
  action has wind-up, hit and follow-through you could feel with the sound off.

### 2. Character animator
*Excellence: weight, timing and contact in moving people and machines.*
- Look at: crew walking, climbing, carrying, pushing a screed, holding a hose under pressure;
  the boom unfolding, the crane load swinging, a truck reversing.
- Hunt for: feet sliding, floating above the deck or sinking into it, hands not on the tool,
  T-pose or snapping between poses, people walking through gear or each other, a heavy thing
  moving like a light one (no ease in or out, no settle), loops that repeat too visibly.
- Score (motion): 0 broken or robotic · 5 believable at a glance, wrong when watched · 10 reads
  as real labour: you can tell what's heavy from how they move.

### 3. Difficulty and systems designer
*Excellence: pacing, pressure curves and fair stakes.* Has tuned difficulty in co-op games
where the weakest player sets the pace.
- Look at: what can go wrong in this scene, how much warning the player gets, what a mistake
  costs, whether the pressure rises and then gives a rest, and whether a later scene (higher
  level, top floor) is harder than the same moment early on.
- Hunt for: a fault with no warning, a warning with no consequence, a scene where nothing can go
  wrong, the bots solving the problem before the player can, a cost too small to notice or too
  big to recover from. Compare like with like: rl_startup vs rl_top_pour, tut_spike vs rl_spike.
- Score (stakes): 0 nothing is at stake · 5 there's a risk but it's flat or unfair · 10 clear
  warning, a real choice under pressure, a cost you feel, a breather after.

### 4. Co-op and couch designer
*Excellence: games for 2-6 people on one sofa.* Thinks about who is doing what *right now*.
- Look at: every crew member in shot. Who is working, who is waiting, who depends on whom; are
  the hand-offs between jobs visible (the line hand calls, the pump answers)? With split screen,
  can each person find themselves?
- Hunt for: a job with nothing to do for more than ~10 s, one person's mistake that stops
  everyone with nothing to do about it, hand-offs that happen off screen, a bot doing the
  interesting part of a person's job, nothing to talk about with the others.
- Score (together): 0 six people playing alone or waiting · 5 busy but not together · 10 the
  crew has to talk, and the jobs push and pull on each other all scene.

### 5. UI/UX designer for the TV (10-foot UI)
*Excellence: information hierarchy on a TV across a room.* Different from the TV readability
critic (who checks size): this one checks *order and meaning*.
- Look at: what the eye lands on first, second, third; whether the one thing to do now is the
  biggest thing; where prompts, toasts, the job list, world labels and money pops sit and
  whether they fight; whether marks use shape or words as well as colour (greyscale it).
- Hunt for: two things shouting at once, the current job's prompt smaller than a stranger's
  toast, labels stacking on each other, text over busy backgrounds with no plate, a prompt that
  moves around the screen, colour-only meaning, numbers with no unit.
- Score (clarity): 0 you can't tell what to do · 5 you can after reading everything · 10 one
  glance from the sofa tells you your job, where, and how it's going.

### 6. Onboarding and tutorial designer
*Excellence: teaching by doing.* Watches as someone who has never seen a concrete pour.
- Look at (tutorial and first-day scenes most): does the game show a step before it asks for
  it, let the player try it, and confirm they did it right? Is each new idea alone first, then
  combined? Is the real step's name taught once and then used?
- Hunt for: walls of text, a step named before it's shown, steps that are only explained and
  never done, the game doing the step for the player, a new idea arriving while another one is
  still being learned, no "you did it" moment.
- Score (learning): 0 confused or bored · 5 you'd get through, without knowing why · 10 after the
  scene a stranger could explain the real step to a friend.

### 7. Camera and cinematography designer
*Excellence: framing and staging in third-person and party games.*
- Look at: whether the player's own person and the thing they are working on are both in frame;
  what blocks the view (boom, tower, crane, trucks, walls); how the camera moves between
  moments (cuts, swings, close-up insets); whether the big moments (first concrete, a spike,
  top-out) get a shot that sells them.
- Hunt for: the player under a HUD band or off screen, the work out of shot, sudden yaw jumps,
  the camera inside or pressed against geometry, a close-up inset covering the action, a big
  moment shot from the same dull angle as the rest.
- Score (framing): 0 you can't see your work · 5 you can, but it's ugly or jumpy · 10 every shot
  shows you and your work, and the big moments look like a trailer.

### 8. Lighting and technical artist (PC sets only for colour)
*Excellence: light, materials, shadows and VFX making a scene read and feel real.* Judges the
Painted look (John's pick): stylised, painterly, but grounded.
- Look at: whether things sit on the ground (contact shadows, load shadows), materials that
  read as what they are (wet vs set concrete, steel, plywood, hi-vis), sky and sun direction,
  VFX that match their cause (slurry, dust, rain, splash).
- Hunt for: floating objects, flat single-colour surfaces, one model that doesn't match the
  Painted style around it, wet and finished concrete looking the same, VFX that look like debug
  shapes, a light jump between shots.
- Score (look): 0 looks like a grey-box test · 5 consistent but flat · 10 a screenshot you would
  put on the store page. On a cloud set, score shape and readability only.

### 9. QA tester
*Excellence: finding what's broken, not what's ugly.* Watches every frame edge to edge.
- Look at: everything that should not happen: clipping, popping in or out, objects in the wrong
  place, two of something there should be one of, text cut off or overflowing, wrong names or
  numbers (a level called the wrong thing, money that doesn't add up), a step that happens out
  of order, a person stuck in place.
- Hunt for: reproducible faults with an exact take time. Rank by how often a player would hit
  it, then by how bad it looks.
- Score (polish): 0 broken in plain sight · 5 small faults a player would notice · 10 nothing
  wrong found after looking hard.

### 10. Performance engineer (PC bench and playtest replays only)
*Excellence: frame pacing.* Set scene takes run at a fixed frame rate (`--fixed-fps 30`), so their fps
numbers mean nothing: skip this role on take sets. Use it on a playtest replay (John playing, the
log.jsonl `state` lines carry real fps) or on `--bench` runs at the same place in two builds.
- Look at: fps through the scene, hitches (a big gap between pictures), which moments cost the
  most (first concrete, split screen, the Spire top, the fly-in), and whether fps changed
  between A and B.
- Hunt for: drops under 50 on John's PC, hitches over 100 ms, a cost that arrived with a new
  build. Always give numbers (median, 1% low, worst frame) for A and B.
- Score (smooth): 0 under 30 or hitching every few seconds · 5 playable with visible drops · 10
  locked 60 the whole scene. On a cloud set, skip the score and say why.

### 11. Site veteran (kept, sharpened)
*Excellence: 20 years of concrete pumping and finishing in Brisbane.* (The pump veteran critic
from earlier rounds, now on every scene.)
- Look at: every step's name, order and gear against a real pour (AS 1012.3.1 slump; pump
  start-up, slurry, the sponge ball, reversing to 0 bar; wedge clamps; dogging signals from the
  crane op's view; crane takes the weight before pins come out).
- Hunt for: a step out of order, the wrong name or tool, an unsafe thing shown as normal, a real
  step missing. Game timing (how long, how often) is a game choice: only raise it if it teaches
  the wrong idea.
- Score (real): 0 a pumpie would laugh · 5 right steps, wrong details · 10 a pumpie would nod.

### 12. First-time couch player (kept)
*Excellence: being the target audience.* Has played Overcooked and Moving Out, never seen a
pour.
- Look at: is it fun, would you keep playing, would you pass the controller or grab it.
- Score (fun): 0 put it down · 5 fine for one go · 10 "one more slab".

---

## Which critics for which scene

Tags are by what the scene is about. The prefix of a scene name gives its site.

| Tag | Scenes | Specialists to add to couch player + site veteran |
| --- | --- | --- |
| first-time | tut_*, bowen_setup, bowen_hopper, rl_startup, toolbox and first-day scenes | onboarding, UI/UX, game feel |
| hands-on action | *_poker, *_screed, *_float, *_hose, *_first_hose, *_edges, *_slump, *_truck_in | game feel, animator, camera |
| fault | *_spike, *_block, *_weep_swap, *_clamp_swap, *_wet_load, *_chute_stop, rain and hard-mode scenes | difficulty, co-op, UI/UX |
| machine | *_boom, *_setup, *_packup, *_washout, crane and climb lifts | animator, camera, lighting |
| climb day | rl_climb_*, sp_climb_*, sp_install_* | co-op, camera, difficulty |
| big moment | *_topout, rl_slab_end, sp_first_pour, report and fly-in scenes | camera, lighting, game feel |
| top floor | rl_top_pour, sp_top_pour, sp_pour (Spire mid) | difficulty, performance (PC), lighting |
| every set, once | the whole set | QA tester |

## Reading the scores

The judge keeps one line per role per round in the ranking, so a trend shows which kind of
quality moved:

```
round  build    feel  motion  stakes  together  clarity  learning  framing  look  polish  smooth  real  fun
r3     f89709a  5.1   4.8     4.2     4.0       5.5      6.0       4.6      -     6.2     -       7.1   6.0
```

A fix that helps one role and hurts another shows here before John sees it. When a role stays
flat for two rounds, its next fix needs a different approach, not a stronger dose of the same.
