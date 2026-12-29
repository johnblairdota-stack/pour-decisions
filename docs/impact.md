# Impact pass: every action in the set scenes

John, 29 Dec: "go through each action or movement in the set scenes. Find ways to improve them.
Each time consider the subject, the ground, shadows and vfx for each movement and action to make
it feel impactful."

The set scenes are `tools/replay/scenes.txt`. Many scenes share an action (the slump test is in
three of them), so this goes action by action. The shared pieces live in `scripts/impact.gd`
(`game.impact`): splash, pour_at, dust, thud, sparks, steam, step, mark (stains and boot prints),
punch (squash and settle), jolt (screen shake that falls off with distance), hanging (a load's
shadow). All bits are one MultiMesh, one draw call. `tools/dev/impact_demo.gd` shows every move
on a plain slab in a few seconds.

What each column means:
- **Subject**: the person or thing doing it (pose, timing, squash, recoil).
- **Ground**: what the action leaves on the deck or the hardstand.
- **Shadow**: what grounds it (contact shadows, a load's shadow).
- **VFX**: what flies off it.

| Action (scenes) | Subject | Ground | Shadow | VFX |
|---|---|---|---|---|
| Walking, every job (all) | (unchanged) | boot prints on wet concrete that fill back in | new contact shadow under every crew member, all settings | dust off gravel, flecks off wet concrete, a little ply dust |
| Pour stream: hose, boom, start-up slurry, top pours (tut_startup, tut_first_hose, rl_hose, rl_boom, bowen_edges, bowen_boom, sp_pour, sp_boom, *_top_pour) | stream surges thicker on each pump stroke; hose hand's arms give with each push | splats where drops land, soaking in | | crown of drops kicking up where it lands, rings spreading, harder on each stroke |
| Hose whip (rl_hose when the boom's flung) | | splats where the lumps land | | a splash under every flung lump |
| Slump test (tut_slump, bowen_slump, rl_slump) | the concrete squashes and settles when the cone comes off | a ring of cream round the foot | | flecks off the rod, a slop at each layer, a splash into the tray at the chute |
| Truck in and out (rl_truck_in, bowen_truck_in, rl_wet_load) | | | | dust off the back wheels while it's moving, an air-brake puff under the back wheels |
| Hopper spilling over (rl_truck_in, rl_chute_stop) | | a splash off the hopper's side | | splash |
| Pressure spike, kill (tut_spike, rl_spike) | the screen kicks with the line | | | oil mist off the pump on the spike, a puff when it's killed |
| Clamp burst (rl_block, rl_weep_swap) | | a big wet stain | | concrete splash and sparks at the joint |
| Hammer blows: wedge clamps (tut_clamp_swap, bowen_clamp_swap, rl_weep_swap) | the swing speeds up into the blow and the head sits on the steel a beat before coming back | | | sparks back towards the swing, a small nudge of the screen |
| Tapping for the plug (rl_block) | | | | a puff of dried grout off the pipe on the dead note |
| Poker (tut_poker, rl_poker) | (poker_fx already strong) | | | a ring and flecks as the head goes in |
| Screed (tut_screed, rl_screed) | (roll and crumbs already there) | | | the roll slops off an end of the board now and then |
| Bull float (bowen_float, rl_float) | | a glossy smear of cream that dulls off behind it | | |
| Washout, sponge ball (tut_washout, rl_washout, bowen_washout) | the ball squashes as it shoots out and when it slaps down | | | a burst of grey water off the hose end, a slap where it lands |
| Outriggers (bowen_setup, bowen_packup) | | dust where each pad drops, a scuff | | a thump as each foot comes down on its pad |
| Crane lifts on pour days (tut_build, rl pours with the crane) | the load settles on landing | dust ring and a scuff | shadow on the deck under the load while it's in the air | |
| Climb day section (rl_climb_section, rl_climb_start) | the section settles on its feet; knocks show where it hit | dust ring, scuff | shadow under the section while it's off the ground | sparks on a knock; a wreck throws dust and sparks |
| Jacking (rl_climb_jack) | | | | oil mist off the cylinder when the valve opens |
| Bolting and torque (rl_climb_bolt, rl_climb_torque) | the tower jolts as the section sits down on its legs | | | sparks when the podger glances off, a fleck off the nut at the torque click |
| Spire install (sp_install_*) | | dust ring as the column's foot sits on its mark | shadow under each load on the hook | sparks at the hands on every pin and wedge |
| Spire crane climb (sp_climb_crane, sp_climb_lift, sp_climb_pipe) | boom and adaptor settle when set down; a bang on the slab edge jolts | dust ring | shadow under the load on the hook | sparks on an edge bang; a breath of dust when it lands on the pipe |

## Not done yet (next round)

- Subject animation for the press-and-hold jobs (poker lift, screed saw, float push): a proper
  anticipation and recovery on each stroke instead of a steady loop.
- Hit stop: tried on paper, left out for now. With six people on one screen a freeze on one
  person's blow would stall the others. Worth a test on John's PC as a per-person freeze.
- Wet concrete darkening with the boot prints in the slab shader itself (the prints are a
  surface layer for now).
- The boom unfold and the boom truck's boom: a hiss and a settle at the end of each section.
- The top-out moment.

## Checks

- Cloud pictures show shape and timing only: colours are washed out (software GL).
- Decals (the contact shadows and a load's shadow) don't draw in the cloud's Compatibility
  renderer at all, so those are **unverified** until John's PC.
- Frame time: the kit is one MultiMesh of up to 600 quads and a per-frame loop over live bits
  (shown as "impact fx" in the F4 readout). Not measured on the PC yet.
