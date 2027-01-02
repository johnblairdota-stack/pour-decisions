# Pour Decisions — Godot prototype

Chapter 1, Riverlight at Hamilton Reach: 11 levels, plus two short tutorials (a water tower, and a boom truck pour at Bowen Hills), built by a crew of six. Pick who you are and your job, pick the kit, and run the pour day the way it really runs: trucks to the hopper, the pump up a clamped riser, the placing boom over the deck, pokers and a screed board in the concrete, and the boom tower climbing with the building. Each person takes one job and bots work the rest, so it plays solo or with up to six people. Phones work as controllers, like a TV party game.

![Swapping a weeping clamp on the riser](docs/screenshots/ladder.png)

## How a pour goes (one screen)

1. **Take a seat.** Each person picks a trade (Pumpy or Concreter, three seats each) and a seat in it on the crew page; bots sit in the rest. New? Press **Y** (or tap FULL HELP on the phone) for full help.
2. **Toolbox talk.** The day's plan. Hold **A** when you're ready.
3. **Pour.** Trucks back in, the gate hand tests each load, the pump pushes it up the riser, the boom and line hand put it in the bays, the pokers shake it, the screeder levels it. Press what glows over your chibi.
4. **Slab report.** Your medal, what each person earned, what went wrong, whose job it was, and how not to do it again.
5. **Up a floor.** Every few floors is a climb day: the crews change over (riggers, doggers, the crane op and one pumpy), everyone takes a climb seat, and the crew jacks the boom tower up with the crane. Every climb seat has real work on every section and pays about the same for the day. After the climb everyone's back on their pour hats.

## Run it

1. Install **Godot 4.7 or newer** (the standard build, not .NET) from godotengine.org.
2. Open Godot, choose **Import**, and pick `project.godot` in this folder.
3. Press **F5** (or the play button). The first open takes a few seconds while Godot imports the project.

**What it needs:** a GPU with Vulkan (Godot's Forward+ renderer). **Full** graphics is for a gaming PC or a recent laptop with its own graphics card; integrated graphics and tablets should use **Lite** (Smoko > Settings > Graphics). If a pour runs under 40 fps for 10 seconds on Full, the game switches itself to Lite and says so.

## Play on the TV with phones as controllers

Run the game on a laptop or PC plugged into the TV. The start screens and the pause menu show a QR code and an address like `http://192.168.1.23:8080`.

1. Each player connects their phone to the **same Wi-Fi** as the computer.
2. Everyone scans the same QR code on the crew screen (top right; it's big enough to scan from the couch), or types the address under it into the phone's browser. It's in the pause menu too, under **Add a player**. The QR carries a four-digit **room code** (shown beside the address); a phone that types the address in is asked for it, so only people who can see the TV can join. The code stays the same on this computer, so a phone that's joined before (or a home-screen copy) gets straight in.
3. Tap to join, and turn the phone sideways.

![Phone controller](docs/screenshots/phone_controller.png)

![Picking a job on the phone](docs/screenshots/phone_lobby.png) ![Swapping jobs on the phone](docs/screenshots/phone_swap.png)

Each phone gets the next player number, P1 to P6, and keeps that tag (its colour is on the phone and over the chibi on the TV). Before the pour the phone shows every job: tap one nobody has (taken jobs are greyed with their P tag), then hold **LOCK IN**. The game starts once everyone's locked in, or 20 seconds after the first person locks in, with bots on the jobs nobody took.

In the game the phone is a controller in three parts, in the Site Kit look the TV uses too: the stick in a zone on the left (it starts wherever your thumb lands, and never covers the middle), your **job ticket** in the middle, and **A B X Y** on the right. The ticket lists your job's steps with their buttons and highlights the one you're on now. **On Spire's crane days (the column climb, install day) the ticket is your own step by step for the day:** the steps you've done ticked, the one that's on now lit, what's coming, and above them whose turn it is (YOUR TURN · UP THE LADDER, or who everyone's waiting on and whether you're next). The TV only shows who's in which seat; the pump operator's ticket has the live line gauge on it. Tap the ticket's header to see the jobs bots are doing, tap one and hold **SWAP** to move onto it. Whatever the game wants you to press pulses on the phone and over your chibi on the TV at once: it breathes while it waits, beats when it's urgent, goes gold with star sparks at the right moment, and fills with concrete while you hold it. The screen edge glows when the game's waiting on you, and on Android each event has its own buzz. If a phone drops out, open the page again and it reconnects to the same chibi.

**Pause from the phone.** The Pause button, top left, pauses the game; the stick, A and B then work the pause menu.

**Full screen on the phone.** On Android the controller goes full screen on the first tap (and a corner button puts it back if you swipe out). An iPhone doesn't let a web page do that, so the join screen says how: tap Share, then **Add to Home Screen**, and open Pour Decisions from the home screen. It then opens like an app, sideways, with no browser bars, and joins the same way.

If phones can't join, the crew page says why in red: another program has the ports, the computer isn't on a network, or a phone loaded the page but can't reach the game (almost always the firewall). Guest and hotel Wi-Fi often stop phones reaching a computer at all: use a home network or a phone hotspot.

On Windows the first run asks whether Godot may use the network: allow it on **private networks**, or the phones can't connect. If the page won't load on the phone: check the phone's on the same Wi-Fi (not mobile data), allow Godot through the Windows firewall for private networks, and try the other addresses the Join in card lists (a computer with VirtualBox, Hyper-V or a VPN has more than one, and the game picks the Wi-Fi or Ethernet one first). If something else on the computer has ports 8080 and 8081, the game moves to the next free pair and shows that address.

## Controls

Four buttons and a stick, the same on phones, pads and keyboard:

| Button | What it does |
| --- | --- |
| **A** | Do the job. Take the end hose and call the pump on (line hand), start the pump, pick up, plunge, open or close (hold), pump (hold), slump test, use a tested load, sling a section, haul up the bolt sets, bolt in, nut on (hold), torque wrench (hold, let go in the green), paint mark (hold), lower the load |
| **B** | Put something down, step off the ladder or hoist, leave a station, send a load back |
| **X** | Extras: the pump's high/low output (pump operator, from anywhere but the truck bay), hoist (dogman), add the water held back (after a slump test), wave the next truck in during a slump test, safety pin, tow the poker's drive unit |
| **Y** | Signals: "slowly" for the dogman (tap twice for emergency stop), "boom over here" for the poker, skip a slump test (gate hand), hold at the panel to signal the truck's chute (pump op) |

| | Stick | A | B | X | Y |
| --- | --- | --- | --- | --- | --- |
| Keyboard P1 | WASD | Space | Q | E | F |
| Keyboard P2 | Arrow keys | Enter | Right Shift | Right Ctrl | / (or numpad 0) |
| Pads 1–4 | Left stick | A | B | X | RB |

**Real moves (pins, wedges, nuts, clamps, and the concreters' tools).** The jobs that are a real move on site, not a button, ask for the move. These are hammering a pin or a wedge, knocking the pipe or the grout, and turning a nut, bolt, clamp or shackle (thread "Rethink every press-A action"). On a pad the **right stick** does it. To STRIKE, flick it up then down. A ring closes after each blow, and a blow once it has closed (gold) is clean, so it drives further. Rush it and it glances. To TWIST, circle the right stick: clockwise does it up, anticlockwise undoes it. The prompt says which way. On a phone, the A button becomes a **move pad** for these jobs: tap the pin when its ring goes gold, or circle your thumb round the nut. **Holding A still works everywhere at the usual speed**, so keyboards are never stuck. On a phone, **USE A INSTEAD** brings the A button back, and the phone remembers it. Moves are a bit quicker and earn the gold. Nothing pays per blow or per turn. The job pays when it's done, as before. The concreters' tools have moves too. **Poker:** push the right stick down and hold it still while the bubbles come, and let it come back up to lift. On a phone, hold the pad. **Screed board and broom:** hold the right stick pulled back while you walk. On a phone, drag down on the pad and keep your thumb there. **Bull float:** work the right stick up and down, and the blade goes where the stick puts it. On a phone, swipe up and down. As always, holding A does the same at the usual speed.

**More moves (slump test, fitting, bar chair, rolling in, slinging, shovel, truck, hose).** **Slump test:** rod each layer with up-and-down strokes (right stick up, down; on a phone swipe up and down), then lift the cone straight up, slow and steady (right stick half forward, all the way is too fast; on a phone drag up and keep your thumb in the gold band as it rises). **Fitting a clamp:** it goes round the joint and you pinch it shut (squeeze L2 and R2; on a phone pinch two thumbs together on the pad, or put your left thumb in the left box and push both thumbs in; let go part way and it springs open). **A bar chair:** two hands, one holds the mesh up and the other slides the chair in under it (hold L2 and push the right stick left; on a phone the left thumb holds the mesh, in the left box or on the pad, and the right slides the chair). **Fitting a pipe, seal ring or feet:** push it home (hold the right stick up; on a phone drag up and hold). **Rolling a tower section in:** short shoves, again and again (flick the right stick forward; on a phone flick up); each shove gets it rolling and it slows to a stop when you stop. **Slinging:** for each of the 4 legs, slide the hook onto the lug and flick the latch shut, like an R-clip. **Shovel:** dig in (stick down), then place it (stick up). **Spotting a truck back:** beckon it (pull the stick back, again and again; on a phone swipe down, again) and let go on the mark. **Hosing the hopper:** play the hose side to side. Holding A still does each of them.

**Repeats get quicker, botches cost a little.** The first time you do a move in a pour (or a climb day), it's the full move. Each clean go at the same move after that is quicker: the second about a fifth quicker, the third on about two fifths. It's still the move every time, never a skip button. Get a move wrong and it goes back to full length. "Wrong" means the job itself went wrong, not just learning the pad: the phone's red **WRONG WAY**, **TOO FAST**, **KEEP IT STILL**, **STILL BUBBLING**, **HOLD TILL SHUT** or **NOT HELD UP**, or on a pad a nut turned a quarter turn the wrong way or the slump cone jerked up with the stick shoved all the way. After the first slip on each move in a day (that one's free, you're learning it), a botch costs a $10 note, at most one every 3 seconds, and shows under WHAT WENT WRONG on the slab report (`scripts/work_pace.gd`).

If you're playing on the keyboard, every button cue over your chibi shows the key too, like **kill the pump [Space]**, so nobody has to remember which key is A.

In the main game there's no step-by-step instruction text: every action is a pulsing button glyph over whoever needs to press it, with a ring that fills on hold actions. (The water tower tutorial has a coach panel that talks you through it.) **Esc** (or a pad's Start, or the Pause button on a phone) calls **smoko**: back to work (the gold default; B does it too), swap jobs, add a player (the QR), settings, start again or knock off, with your job ticket alongside and how the day's going along the bottom. Mouse: right-drag to orbit, scroll to zoom. Keys: **F11** full screen (also in the pause menu, and remembered), **Tab** skyline, **Ctrl+Shift+R** restart, **Ctrl+Shift+F1** skip to the first climb (both need Ctrl+Shift so a stray key can't throw a pour away), **F2** screen shake, **F3** sound. **F9** drops a playtest mark (type a few words, Enter) and **F10** pauses the playtest recorder: on a PC the game records a dev replay (pictures twice a second and a log) to `Documents\PourDecisions-replays`, with its clock as **REC 12:34** in the bottom left, so a playtest note can say when something happened; open `tools/replay/player.html` to watch one (tools/replay/README.md).

![The pause menu](docs/screenshots/pause.png)

**Settings** (kept between sessions):

- **Incidents:** None, Normal (one clamp or blockage a pour), Busy (one a bay from level 3) or Chaos (one a bay, blockages too, from level 1). Takes effect from the next pour.
- **Load call help:** on, the truck's label also says the right call. (The slump reading itself always shows the call it points to.) Always on in the tutorial.
- **Screen text:** 100, 125 (the default) or 150%, for a big TV across the room. At 150% the job tickets drop below the task bar so nothing on the HUD overlaps.
- **Split screen:** auto (the default: the deck on top, the street along the bottom, once the crew are far apart) or off (one camera pulls back over everyone).
- **Camera test:** try the multiplayer cameras on your own. The camera treats some bots as people playing, with their button prompts showing: Deck + street (boom, pump), Deck + ladder (boom, pump operator), Two on the deck (poker, screeder), Deck, ladder + street, Four players, or the Whole crew. Not saved: it's back to Off next time.
- **Brand names:** real (SCP, Riverlight, Hamilton Reach, Watpac, the Putzmeister boom) or lookalike (PourCo, Rivermark, Harbour Reach), for streaming or showing the game round.
- **Names & labels:** 100, 125 or 150%, for name tags, station names and sign captions in the world. They also grow as the camera pulls back.
- **Look:** Painted (the default: brushstrokes on everything, soft real light, no ink lines), or one of seven others, Site Toon (the old default) among them. F6 flicks through them live.
- Sound and screen shake.

### The HUD

![The HUD while pouring](docs/screenshots/pour.png)

The screen stays clear: most of what you need is in the world (the hand signs, the button by your head, the close-up cameras), so the HUD only carries what you can't see there, and nothing is said twice.

- **Top centre:** what the crew's doing now ("POUR bay 3 of 4", "CLIMB pin 2 of 4: drive the pin"), its progress bar and the pour clock.
- **Top right:** level, the crew's cash and rank. Under it while pouring, the pump: hopper level and whether it's on HIGH or LOW, trucks at the pump and on the road, and the line pressure. The wind shows only on climb days or when it's gusting.
- **Left:** the live jobs, most urgent first, each with a countdown bar and the icon of the job it's for, in that job's colour. Urgent ones get a coloured border and pulse. The boom operator's one is their progress: "Bay 2 of 4 · 64% · edge fresh", its bar filling with the bay and coloured by the wet edge (green fresh, amber ageing, red going off).
- **Centre:** one-line call-outs that fade.
- **The kit down the right and across the top** is drawn as the gear you picked: Riverlight's Liebherr lattice tower with a yellow band at each bolted joint, or on Spire the building's face with the column in its top floors, either the Putzmeister's square column on its red legs and wedges or the Schwing's octagonal mast in its floor frames. The boom across the top has its four white arms, and on pour days a plate at its inner end gives the boom's model, how far its tip is out and its full reach ("SPB 35 · 29.8 / 35 m").
- **Following a sequence:** on a set-up day, a climb day or a line repair (a clamp swap, a burst joint, a blockage), the day's stages stand as rungs down the left of the mast. The stage on now opens a card at its rung: the step, its count, the steps inside it (the three bolt passes, the jacking stroke's grip, pins out, extend, pipe, pins in, retract), and who's on it, with "YOUR JOB" on a person's own. A gold line runs from the card to the spot on the kit being worked, and on a bolt-up the card shows the joint's bolts. Every state is a shape, not just a colour: an empty ring still to come, a gold diamond now, a disc with a tick done, a red triangle stopped.
- **Close-up zoom-ins:** hands-on work a person's doing (a clamp, a pin, a slump test) pops up a zoom-in right beside the spot where it's happening, in whichever view shows it (the deck view, or the street band when the screen's split), framed in the colour of the job, with your button cue in the corner. It's sized to the screen, stays inside its own view, and keeps clear of the other pop-ups and of the pump. A failing clamp gets one when the pump operator's a person. Bots' work gets no pop-up. Anyone off the screen gets a small view in the deck view's bottom right corner.

Station names on the ground only show when that station is wanted or you're standing near it.

### Deck and street: the split screen

![Deck on top, the street band below](docs/screenshots/split.png)

When people are working both up top and down on the street and they're far apart (up past 9 m, or more than 12 m away, which the truck bay is from the deck even on level 1), the screen splits rather than pulling one camera back until everyone's a speck. The main camera never pulls back further than 30 m on its own (the mouse wheel still can). The split closes while the slab report's up, and the report and the day's briefing always sit on top of the street band. The deck view slides up into the top two-thirds and a street band opens along the bottom. The street band has its own camera on the truck bay and the pump, is framed in the colour of whoever's down there, and moves in close for hands-on work like a slump test. When everyone's back at one height, the band slides away again.

Anyone partway up the ladder (the pump operator swapping a clamp halfway up) gets a marker on the line between the two views, with their name and height, and their own close-up while they work. Close-ups sit just above the street band.

![A clamp halfway up the tower](docs/screenshots/split_clamp.png)

## Pick your crew: who you are, and your job

![Picking the crew](docs/screenshots/roles.png)

The crew page is a hat rack with a card per trade: Pumpy (boom op, line hand, pump op) and Concreter (poker hand, screeder, gate hand), three seats each, every seat a hard hat tagged with who's wearing it (a P tag) or the bot that is. Every person picks a job with the stick (up/down) and one of the named crew (left/right), then presses A to lock in: Macca, Tash, Gus, Priya, Robbo, Jules, Nev or Kiri. They look like a crew you'd meet on site: Macca's beer belly and horseshoe mo, Gus's gym arms, beard and full sleeves, Robbo's mullet and the bin chicken on a wheelie bin on their calf, Jules's rats tail and speed dealers, Tash's banksia sleeve, Priya in long pants and a bun, Nev's long grey beard and faded anchor, Kiri's curls and barbed wire. The hard hat is always the job's colour with the job's icon big on its crown, and the icon is on the tickets, hand signs, close-ups and phone too, so jobs are never told apart by colour alone. Once everyone's locked in there's a three-second count (B stops it); if anyone's still choosing, a 20-second ring starts the game anyway. Then the site page shows the tower floor by floor with the medals poured so far and picks the next floor and kit for you; anyone can change it, and it starts on its own after 15 seconds. Before each climb day the crews change over: a page shows the climb's trades (riggers, doggers and the crane op) with everyone on a seat. The placing boom gets packed away by a bot pumpy before the crane lifts over it, on every climb day; on Spire's climb, install and erection days the boom op is a bot's seat, so whoever had it on the pour moves to a free seat, and goes back to it after. While a load hangs well up on the crane's hook, a red DROP ZONE ring is painted on the floor under it: anyone in it is told to get out, and if they're still in it 3 seconds later it costs them $5. Left/right steps to the next free seat (the crane cab is one of them, on Riverlight's climb and Spire's column climb), A locks in, and it goes on its own after 25 seconds. On a phone, tap your job at the top to open the swap list: on a climb day it shows the climb's trades and seats, with the crane cab as a seventh seat. Tap it and hold to swap, and tap your own job again to step back out of the cab. In the cab your chibi's out of sight and your P tag and buttons ride on the crane's hook, which is what the camera follows. **The dogger's call is a big gold arrow on the hook,** pointing the way to move it with the call beside it (HOIST UP, SLEW LEFT, TROLLEY OUT; left and right are the crane op's own), a red ALL STOP when it's time to let go, and a green ring where the hook has to end up. The phone shows the same arrow and what to press. **On Riverlight's climb the cab is a seat too:** the dogman makes the calls on the radio and the tower crane only moves when the op moves it. The op steers by the ring under the load, the one the dogman used to drive with: the section's four legs, each numbered for its spot and coloured for how close it is, and four call arrows with the dogman's call lit gold. Push the stick toward an arrow and the crane goes that way; hold X to hoist, hold A to lower. **Both tower cranes steer the same way.** Spire's cab has the same ring under its hook (the four call arrows, the dogger's call lit gold), and its stick pushes toward an arrow as it looks on the TV, as Riverlight's does. The phone's crane levers are the same on both towers too. On Spire, while the top rigger pulls the adaptor's pins, the dogger calls the empty hook over the adaptor so it's waiting there for the next lift. On First Day the phone tells you what to hold with each call; past First Day (On Site, Ticketed) it's the dogger's call and the millimetres alone. A gold arrow rides on the hung section too, a trade-mate works your chibi while you're up there, and if the cab sits idle on a call the op gets a nudge on the TV and a buzz on the phone at 8 seconds, then a bot takes the crane back at 20. **The crane op is paid for every lift, and graded:** $300 for a lift that's sharp on the calls with no knocks, less if the calls sat unanswered or the load knocked. The dogger holds each call at least a second before the next (a stop is never held back),. **The op works off a load gauge.** A readout under the hook and on the phone shows the load in tonnes, the load moment as a percent of the crane's limit, the radius, the wind, and the millimetres to go on the call. A slung load comes off the ground in three calls: TAKE UP THE SLACK (hold X till the slings are tight), HOLD IT (hands off while the dogger checks the slings and the hook's latch), then TAKE THE WEIGHT (hold X while the gauge climbs and let go as it reaches the load's weight). Hold on past it and the load is snatched off the ground, which is marked on the lift's pay. **The crane goes where you send it.** The dogger calls one move at a time, but nothing stops you going the wrong way or working two moves at once; the millimetres count back up and the dogger calls you back. On Spire each move ends on the dogger's ALL STOP. **The dogman's radio:** on a phone with the crane pads, the dogman holds TALK and points at the call, close in for an easy one; letting go of TALK is radio silence, which is stop, and two quick taps is STOP, STOP, which stops the crane wherever the load is. **Load moment:** hoisting up and trolleying out go slow from 90% and cut out at 100%; lowering and trolleying in still work. **The wind is an alarm only:** over the limit it sounds and buzzes the phone, and it's the op's call to land the load or hold it. On Riverlight the last half metre onto the legs is inched in with Y and A together, and the op fetches the next section from the laydown while the riggers bolt up the one just landed. You can also step in or out of the cab from Smoko (pause). The riggers start a climb day up on the deck by the column. For the climb everyone's hard hat changes to the day's trade, on the chibis and on the TV: rigger blue with a podger spanner, dogger purple with a radio, the crane op's white with a hook, and the pumpy stays orange. After the climb everyone goes back to their pour-day seat and hat. **Wind park:** when the last lift of a climb day is down, the person in the cab parks the crane themselves, the real three steps in the real order: HOOK UP (the empty hook right up under the jib), TROLLEY IN (in to the mast), then SLEW BRAKE OFF (the switch on the phone's crane pads, or hold Y for a second), and the jib swings round with the wind. It pays once. The day's end waits while their hands are on it; a cab left idle is taken back by the crane's own driver as on any lift, and nobody's paid.

Every menu keeps casual players moving the same way: one gold default that any player can press, a countdown that picks it if nobody does, and B to go back. Before each pour a **toolbox talk** shows the day's conditions, the plan and every job's first move; anyone holds A to start, or it starts itself. After it the **slab report** shows the medal, points and quality, one card per hard hat with what earned it most (and, for a person, what cost them most), a gold **crew star**, **WHAT WENT WRONG** (the three costliest things that happened, whose job each was, when it first happened and one line on how not to do it again) and how far it is to the next rank; A pours the next floor (or it moves on after 15 seconds) and Y swaps jobs. Until a save has finished its first slab on the building, nothing moves on by itself: the site page, the toolbox talk and the slab report all wait for A. A person's first go at each job puts a caption along the bottom saying what the job's for in plain words and what to watch.

![Toolbox talk](docs/screenshots/toolbox.png)

![Slab report](docs/screenshots/report.png)

During the pour the crew bar in the bottom left shows all six hats; the one the game's waiting on glows gold. If a person doesn't act, 8 seconds on a crewmate calls them by name, and at 20 seconds the leading hand does just that one step for them; pressing anything takes it back. Keyboard P1 can swap jobs mid-game with **1–6**, and keeps their character. **Your trade's tasks are yours to take:** walk up to a trade-mate bot at its task (a pumpy at the boom remote, end hose or pump panel; a concreter on the poker, the screed or at the truck bay) and press **Y**. The bot says "All yours" and goes to the job you left, so nothing's ever left empty. Each task spot shows who's on it, a P tag or the bot's name. When the line goes down and a bot's on the pump panel, it calls it ("Clamp's gone on 3! Anyone?") and waits a few seconds: a pumpy who presses **Y** ("Mine!") gets the repair, climbs up and fixes it while the bot minds the panel. Nobody claims it, or the claimant wanders off, and the bot goes up itself.

**The rest of the site keeps working round you.** On Spire the tower crane isn't idle while you pour: its driver and two doggers (all bots) fly 8 loads a level for the other trades. Reo and stair frames go up to the steelies on top of the jump form; ply and prop packs, a brick cage, post-tensioning strand and edge screens land on a loading platform out from the east face three floors down, where the formies, brickies, post-tensioners and scaffies carry them in; a full skip comes down to the gantry over Ann St. You'll see the dogger's radio calls over their head ("Slew left...", "All stop"). When a load passes over your deck a horn sounds and its shadow crosses the slab. The crane waits if a placing boom is in its way, and in high wind (60 km/h) it stops first, so the boom op knows the boom parks next (72 km/h). None of it scores or blocks the pour. On Riverlight the other wing's lifts get the same wind stop.

Every job belongs to a real site trade, and the game names the trade first ("Pumpy · Line hand"). A tower pour has three **pumpies** (boom op, line hand, pump op) and three **concreters** (poker hand, screeder, and the gate hand on the truck bay and slump tests).

| Trade · job | On a pour | On a climb day |
| --- | --- | --- |
| **Pumpy · Boom op** | Walks the deck with the radio remote, steering the hose and pumping bay by bay | Dogman: radios the crane in |
| **Pumpy · Line hand** | On the end hose: puts the concrete exactly where it's wanted, right into the corners, and does the radio calls at the start-up. When a clamp or a pipe on the riser needs swapping, puts the hose down, climbs the riser and swaps it, as on site | Tag line 2: steadies the section from the second corner |
| **Pumpy · Pump op** | Watches the pressure gauge on the side of the pump and kills the pump (A) the moment it spikes, points for how fast, then restarts it. A spike is often the line going: kill it and reverse the pressure off while the line hand climbs up to fix the riser (weeping clamp, burst or blockage). The pump op stays at the pump unless there's no line hand to go. Opens the washout valve. **Between the calls, the pump op's own checks** (not in the tutorials or on the boom truck): **prime on low** (X on the remote once the pump's started, so the slurry coats the line; left on high, the line grabs and a spike comes a few seconds into the pour), **grease the S-tube** at the start (a pump of the gun a stroke, two nipples, until fresh grease shows at the seal), **change the water box** when it goes milky mid-pour (level 2 up) (the pistons run through it: quarter turn the drain cock open, let the grey water run out, shut it, open the fill tap and shut it at the yellow FULL line, remembering it keeps rising while you turn it), and now and then from level 2 up (most pours higher up), a **rock on the hopper grate** (stop the pump at the panel first, never a hand in a running hopper, lift the rock off at the hopper, restart). A dry S-tube or a milky water box slows the pump till it's done; a rock backs the chute up. Each pays once, only when it was due. | Rigger: jacks the frame, bolts the new sections on |
| **Concreter · Poker hand** | Vibrates the concrete as it lands | Tag line: walks the section in on its first corner's line |
| **Concreter · Screeder** | Strikes the slab flat behind the pokers | Second rigger: bolts the opposite corners of each new section alongside the rigger, and does the smoko run |
| **Concreter · Gate hand** | The truck bay: waves trucks in and spots them back onto the hopper, slump-tests every load, checks its docket against the order and makes the call | Slinging dogger: checks the next section on the laydown (lugs sound, nothing loose), slings it and clips its two tag lines on, holds tag line 1 off the street through the lift-off, then sends the bolts up the haul rope |

Where does the boom operator stand? On a real job, on the deck: a belly-box radio remote, a few metres back from the hose end and off to the side, out from under the boom, where they can see the concrete landing. That's what the boom operator does here: they walk with the pour while you steer.

### The gold assist

Every job's button lights up **gold** at the moment, or in the spot, where pressing it is the right call, the same way on the TV, in the close-ups and on the phone (with a shower of gold sparks and a little buzz the moment it turns):

| Job | Gold means |
| --- | --- |
| Boom | The hose tip is over the leading strip of the bay, where concrete's wanted now (when nobody's on the end hose: otherwise the pumping is the line hand's) |
| Poker | **Plunge:** you're over a good patch of purple. (When it's done there, or won't reach further, the button goes red and shakes instead: let go.) |
| Screeder | Board down over vibrated, unscreeded concrete, and "keep pulling" while the board's finishing as it goes |
| Bull float, broom | The blade or the broom over concrete that's ready for it (fresh off the screed for the float, firm for the broom), and while it's working |
| Pump | Kill the pump the moment it spikes (flashes red); restart after a spike (once the line's fixed); stroke the pump before the line goes off; tapping at the blocked pipe; swap a weeping clamp |
| Gate hand | Wave the next truck in now; let go of A as the reversing truck's readout flashes green STOP; the slump test steps; the right call on a load (with Load call help on) |
| Line hand | Radio the moment the hose puffs or the colour changes |
| Climb day | Pump the ram, podger in when the holes line up, sling when the hook's down, lower when the load's over the ghost, let go of the torque wrench in the green |

Gold belongs to the assist and nothing else: the assist ring has its own look (a white inner ring, a gold outer one and gold dashes turning round it), the cash pops are banknotes, and a screeded patch that's ready glows a cool green-white.

**Gold fades as you learn.** The gold is on a spectrum, kept for each person (their crew name) at each job. Someone new at a job gets the lot: bright gold, the ring, the sparks, the trickle and the buzz. At the jobs with real calls in them (the gate hand and the poker) it's the calls that teach: a right slump call or docket check is a big step, a lift on the bubbles a smaller one, and following the glow through a routine step (rodding, lifting the cone, spotting a truck) barely counts. Three right slump calls in a row and the tape stops saying what to do (a wrong call brings it back). At the other jobs every press on the gold takes their sureness up a notch, and the effects fall away one by one (the trickle, then the sparks, then the buzz, then the ring) until only the button's gold tint is left, then nothing but the action itself. If they slip, it comes back: a call-out for their step, a crewmate covering them, a cue left waiting over 4 seconds or a costly mistake each knock their sureness down, so the gold brightens again until they've got it back. The tutorial and the bots always show full gold.

**First time on the tools tonight?** The help follows the person, not the hat. On the hat rack a pad player presses **Y** (a phone taps **FULL HELP** beside LOCK IN) and their name shows FULL HELP: they get full help at every job and learn fresh for the night, kept by their P number through job swaps and a dropped phone, and the crew character's saved sureness is left alone. So a guest who picks the host's usual Priya doesn't get Priya's three nights of experience. Everyone else's name on the rack shows how much help they'll get at that job (FIRST DAY, ON SITE or TICKETED), and a phone that's never joined on this computer before starts on FULL HELP by itself.

**Gold assist** in the pause menu has three settings: *fades as you learn* (the default), *full sparkle* (locked on at full for everyone, for casual nights) and *off*. The hammer's gold band is the mechanic itself, so it always shows.

### The scaffold walkway

A scaffold walkway runs right round the slab, off the concrete, with a handrail and toe boards on the outside. It climbs with the deck. The **boom operator works from it, and can step onto the pad when they need to** (boot prints in wet concrete cost the same as anyone's): on the remote they work from the front walkway (the side nearest the camera), keeping in line with the line hand so they can see the concrete landing. They pick up the remote at the south-east corner of the scaffold, and on a climb day the same spot is where they dog the new section in: BOOM REMOTE on a pour, DOGMAN on a climb. When a clamp or a pipe on the riser needs swapping, the line hand is the pumpy who goes: the hose goes down, then down the ladder from the deck, taking a clamp kit off the hook at the ladder head, while the boom op stays parked on the remote and the pump op stays at the pump (another pumpy can still call "Mine!"). At start-up the line hand and the boom wait at the bin for the slurry, instead of heading for the pour and coming back.

**Footprints.** Boots leave prints in fresh concrete. Prints in concrete that hasn't been screeded yet don't matter (the screed takes them out), but walking back over the **screeded finish** spoils it: it costs points and that patch needs the screed again. Once the concrete has gone off, it doesn't matter. So the walkway is the way to get round the slab without walking through the work. (The bots step lightly: prints are for people. And the screeder with the board down, holding A, leaves none: the board takes them out behind them. The same goes for a concreter holding A on the bull float or the broom.)

### The pour plan on the scaffold

A bold green line along the scaffold walkway marks the pour so far: alongside every bay that's been poured plus the one going in now, with a thin green line across the slab where the next joint is. It's out on the walkway so it never covers the slab's edges, and it grows bay by bay until it rings the whole slab, square or round.

### Station spots

Every work spot on the ground and the deck (BOOM REMOTE, DOGMAN, TAG LINE, RIGGER, TRUCK BAY, BOLTS and the rest) is in the colour of the job that works there. Deck spots sit just above the concrete so the slab and the rebar never hide them; people stand on them properly (their legs in front), and if anything does cover a spot (a truck, a crowd) a faint copy shows through. They're left out of the close-up views.

**Labels never print over each other.** Just before each frame is drawn, the floating labels are tidied on screen: the hand signs win, people's name tags step up (or down) out of each other's way, and station names, truck dockets and status lines give way until there's room. Queued trucks' ages only show to the pump operator nearby.

### Hands-needed signs

![Hand signs over the jobs](docs/screenshots/signs.png)

Anything that needs a worker gets a small orange marker with a hand on it and the icon of the job it's for, floating over the spot: the poker's drive unit when nobody's holding it, a truck waiting on its slump test, the pump panel when it's ready to restart, a clamp weeping up the riser. When it gets urgent it turns red, and when it's critical it shakes and throws sparks. Bots run for their red signs. Bots also call out what they're doing in little speech balloons that float up off their heads and pop ("Clamp coming up!", "On it!"). A balloon is sized to its words, with a tail down to whoever said it: a long line wraps onto two or three lines rather than running wide, and newer balloons push older ones up so they never overlap. A sign for your job that's off the edge of the screen (or behind the street band) gets an arrow on the screen's edge in your job's colour, pointing to it.

### Cash, wallets and ranks

There are no stars and no points: the work pays. Every bit of real work earns cash the moment it's done, and the notes that pay it rise off whoever did it, real Australian notes drawn in the look of the polymer ones ($5 purple with the eastern spinebill, $10 blue with the cockatoo, $20 red with the kookaburra, $50 yellow with the black swan, $100 green with the masked owl). Every job pays a note: under $150 it's the one note nearest its rate, more than that rounds to $50s and comes as a fan of notes with the sum over the top. The work that pays: concrete placed in the right bay, each spot poked, screeding, slump tests, good calls on bad loads, every repair step, safety pins, sections landed, tower bolts torqued and paint-marked. Mistakes cost money (a burst, a hose whip, a bad load accepted, a tower bolt left without its paint mark). The site's rate card pays the quick calls and reactions, where a person makes the difference, more than the steady square-metre work: a killed spike or a bad load turned away pays three times its old points, screeding a quarter.

**The crew pool and your wallet.** The whole crew's take is the slab's score and climbs the rank ladder. Each person also keeps their own **wallet**, saved between sessions under the crew name they play: everything they earned themselves, plus an even share of crew-wide money like the quality bonus. The slab report shows what went into each person's wallet.

**The wallet on the phone.** A wallet button sits top left of the phone controller during the pour and at Smoko. It opens the wallet: the balance, what this pour paid, and a leather wallet that gets fatter the more you've got. Spend it in the shop: buy a **4x4 ute** (Toyota Hilux, Ford Ranger or BYD Shark, the utes you drive in explore mode), then kit it out from the **4x4** tab (mud-terrain tyres, lift kit, bull bar, winch, snorkel, light bar, spotlights, recovery boards with a shovel, an air compressor, a recovery kit bag) and the **Camping** tab (roof rack, rooftop tent, awning, canopy, drawers, fridge, jerry cans, swag). Some kit needs other kit first (the winch needs the bull bar, the tent needs the roof rack). The shop shows your real ute turning on a turntable (the game draws it and sends it to your phone), with the kit you own on it; kit you already have is crossed out in red, and the piece you pick shows on the ute in see-through gold until you buy it. The list scrolls. Hold the button to buy: the part drops onto the ute with a flash and a shower of sparks, and the phone stamps it INSTALLED. The garage tab shows your ute with everything fitted.

**Getting yourself unstuck.** Three pieces of kit get your own ute out of the bog or the sand traps in free roam, in the real steps. *Recovery boards* (carried in the tub, on the roof rack, or on the canopy's roof): hop out, dig the front tyres clear with the shovel, wedge a board in under each one, then ease out in 4L (MUD mode in the Shark). Boot it and the tyres spit the boards out. Once you're on firm ground, walk back and pull them out by their leashes. *Air compressor*: let your tyres down for the soft stuff and pump them back up anywhere, not just at the park's air hose. *Recovery kit bag*: your winch goes round a tree with a trunk protector, a rated shackle and a dampener on the rope, and runs through a snatch block, so it reaches further and pulls twice as hard at half the speed.

At the end of each slab the report adds a **quality bonus** (the engineer's score out of 100) and a bonus for finishing early. **Overpour costs quality:** every crew gets 1.3 times the slab's concrete free (spill, the screed's roll, the washout). Past that, the engineer takes 4% off the quality for each extra 0.1 times, at most 15% (`scripts/overpour.gd`). The toolbox talk says so on the first two floors, and the report says how much was used. It's a quality cost, never a pay cut. The crew's total climbs a rank ladder in dollars: Labourer, Apprentice ($25,000), Tradie ($70,000), Leading Hand ($130,000), Foreman ($200,000), Site Super ($260,000), Concrete Legend ($370,000). A bronze crew takes about $25,000 a slab, so it tops out around Site Super; Legend takes a crew that pours better than the bots.

Every slab also gets a **medal**, the way a builder would judge the pour: was it good, and was it quick? Silver takes 85% quality inside the silver time, gold 95% inside the gold time (the report shows both, and they ease up a little as the riser grows, plus 3 s for every person playing, since people talk, look about and learn). The times are set against what bots do on the full-size slab: bronze bots on the tower take about 140 to 175 s and silver or gold bots about 120 s, so silver (135 s) means a crew that's working well together and gold (121 s, and 95% quality) a crew as sharp as the best bots. Those times are for one line fault a pour; trouble builds up the tower (two, three, then four faults, some of them blockages), and each extra fault planned for the day adds only a little slack (5 s a clamp, 12 s a blockage), less than it really costs, and up high the line spikes more often too, so a medal is harder to win the higher the tower gets. The chapter's end tallies them.

**Bots slip, like people.** A bronze bot loses about 6 seconds twice a slab ("Where'd I put the…", a phone call, a boot lace), a silver one once, a gold one never, so a bot crew isn't a perfect machine to measure yourself against.

**The bots work at your level.** They start on bronze, a bit slower on their feet and only switching the pump's output when it really matters. Each time the crew beats the bots' medal they step up one (silver, then gold: full pace, sharp on every call), and step back down if the crew falls short. So good players aren't held back, and new ones aren't left behind. An all-bot crew stays on bronze bots (though a lucky run of trucks can still earn it a silver).

## Pick the job and the kit

![The job and the kit](docs/screenshots/select.png)

Next comes the building, Riverlight at Hamilton Reach (11 levels, a 33 m top slab, a shared tower crane), and the kit to build it with. The first player picks (it says who); B goes back to the crew. The two kits you can play now are the big cards, with the tutorial beside them; the later chapters' kits sit small underneath.

Howard Smith Wharves, 1 William St, Queen's Wharf, Skytower and The Tannery (West End, mid-build) are in the hand of tower cards too, marked UNDER CONSTRUCTION... COMING SOON. You can play any of those cards and fly in to it, but their pours aren't built yet: the level select is greyed out behind a site hoarding, and B takes you back to the towers.

- **Stationary pump + placing boom on a lattice tower.** What SCP ran on Riverlight. Its boom is picked by the reach the job needs: the east wing's far corner is 39 m from the boom, past any published four-arm separate boom, so it's a Putzmeister MX 43/47Z (42 m).
- **Truck-mounted boom pump.** Outriggers before every pour, no climbing, and on the top floors the far corners are out of reach.
- **Water tower (tutorial).** A short guided job, below.
- **Boom truck (tutorial).** A small footing poured off an SCP truck boom at Bowen Hills, below. It has its own card in the hand of towers, after Spire.
- **Spire's boom kit.** On Spire's card, **X** steps through the placing boom and how its climb days go (the phone says which is picked): SCP's white Putzmeister on its square column (the default), or a **Schwing SPB 35 on its octagonal mast**, the one SCP's crew took delivery of in 2026. The Schwing has four arms that *roll and fold* (arm 2 folds down under arm 1 and arms 3 and 4 roll up in between, like a coil), 9.33, 8.56, 8.38 and 8.38 m long, slews 550 degrees before its stop, and its white octagonal mast is bolted together from 6 m sections (16 bolts a joint, a pair at each corner of the octagon) with climbing rails down two faces, held at the slabs in floor frames with wedges at the top and bottom frames only. **Jacking climb** (either boom, X again): instead of the crane, the mast climbs itself on its hydraulic cylinders off the bottom floor, 480 mm a stroke, with the boom left on top, folded. The pump operator holds the valve to extend and retract, the lug rigger puts the lifting pins (the Putzmeister's upper catch) in the rail's next hole every stroke, the bottom dogger pulls and drives the supporting pins (the Putzmeister's pawl), the top dogger runs the power pack, and a pipe goes in under it every pipe length as on the crane day. The Schwing has two cylinders, one on each climbing rail; the Putzmeister RS 850 has one, on its one climbing rail (its stroke isn't published: Schwing's is used). **Set-up day** (Spire's first level): with the Schwing, its 6 m lengths are bolted together lying on the podium roof (16 M36 bolts a joint, each nipped up, then all torqued across the joint like wheel nuts, a split coupling on the pipe over each joint), the three floor frames are bolted round the openings, the crane stands the mast up and lowers it through them by its two lifting eyes, the supporting pins go in and the 8 wedges top and bottom, then the work platform, the boom top part and the boom on its 4 pins, and the test. On a crane climb day the crane lifts it, as it does the Putzmeister. A Schwing climb day follows Schwing's manual: the 8 wedges come out of the top floor frame and the 8 out of the bottom one, the 2 supporting pins are pulled, the crane lifts it a pipe at a time, then the floor frames go up round the new openings, the pins go back in and both frames are wedged again (never the middle one).
- **Line pump** and **floor-climbing mast**: coming in later chapters.

## The water tower tutorial

![The water tower tutorial](docs/screenshots/tutorial.png)

A concrete water tower's pedestal is a round shaft, cast in lifts a couple of metres high with jump forms (pour a lift, climb the forms, pour the next), or slipformed day and night. At the top it flares out in a cone to carry the tank; the tank floor, its wall and the roof are cast on top ([jumpform and slipform](https://www.designingbuildings.co.uk/wiki/Jumpform_v_slipform), [a pedestal tower's construction](https://patents.google.com/patent/US8261510)).

The tutorial starts with the shaft already up. The crew pumps the round tank floor, climbs the boom one section (slinging it on the laydown, hauling up the pin sets, dogging it in and pinning it), then pumps the roof slab over the tank wall, with one weeping clamp for the gate hand. A coach panel down the left says what's going on and, for each person playing, the next thing their job needs, with its icon. It's a mild, still day: no rain, no traffic, no defects, and load call help is on.

## The boom truck tutorial

A small footing at the Showgrounds, 574 Gregory Tce, Bowen Hills, as John watched it poured on 1 December 2026: an excavated basement with shored walls and red and white barriers along the top, and in it a strip footing with a pile cap off one end, between black formply forms braced with timber. Starter bars stand up out of it with yellow safety caps, and a pink nail on the forms marks how high the concrete goes. It's one pour, at ground level, off an SCP truck-mounted boom pump.

**The fly-in.** Playing its card runs a film through the model of Brisbane first: out of the cloud north of the city, in over Windsor and down to the open lot beside the Showgrounds, off Gregory Tce, looking over it to the city. Then it fades onto the dig. Press A to skip it.

The truck is white with SCP's red down its side, behind an orange mesh exclusion fence with a DANGER sign. Before the boom goes up, each of its four outriggers goes out (the pump operator holds A at each one): the leg's box slides out, a black pad goes down on the pink square sprayed on the ground (on timber dunnage on the side the boom pours to), then the red and white leg comes down onto it. The boom stays folded on the truck till its legs are down.

**The truck's own start-up.** No slurry and no bin here: the pump operator sprays the hopper with the oil and diesel mix (hold A at the PUMP PANEL) so nothing sticks, the boom operator holds A to put the boom up in an A (an upside-down V, which helps the mix through), the line hand holds A to pinch the end hose shut, the pump starts (the horn goes), and the line hand presses A to lift the hose the moment the concrete kicks through: on the dot pays a bonus. The agitator fills the hopper no higher than the grate across its top. **The horn** goes every time the pump starts or stops pumping, with HORN: PUMPING or HORN: STOPPED over the hopper, so the agitator driver knows to feed or hold.

**The wash back**, instead of the tower's washout: a big soapy sponge into the end hose (line hand, hold A), the pump in reverse to pull it back (pump operator), and then listen: when the sponge reaches the pin by the hopper the sound changes (a THUNK, over the hopper too) and the pump operator presses A to stop it, on the dot for a bonus. Then the line hand coils the end hose up, two buckets of soapy water and a second sponge go in, the pump operator checks the hopper's got the water, the boom operator folds the boom (hold A), the legs come in, and the waste bag goes under the hopper while its door opens to drop what's left into it.

**Edges first, up to the pink nail.** The way the boom operator told the line hand to pour it: along the forms first, up to the height the pink nails mark, then fill the gap between. The TV's task line says which part you're on ("edges first, up to the pink nails", then "fill the gap between"), the line hand's A goes gold only along the forms until the edges are up, and concrete pumped well into the middle before then shows "edges first" and counts as poured out of sequence on the slab report. It's one small footing, so there are no bays. **The poker is an engine poker**, hand-held like a whipper snipper, with the little motor on the handle and no drive unit to tow. Worked in between the form and the bars, it slumps the concrete out along the edge, and each plunge there pays a little extra ("Between the form and the bars"). Otherwise the pour runs as the truck kit does, with load call help on and nothing extra going wrong. Dev: `--boomtruck` starts on it.

## The jobs

| Job | Where | What it's like |
| --- | --- | --- |
| **Boom** | Deck | Take the radio remote. The stick steers the boom. **The line hand on the end hose turns the concrete on and off**, so your job is to keep the boom over them and along the wet edge. With nobody on the end hose (or once the line hand's stood quiet for a while), hold A to pump yourself; you also pump the start-up slurry and the washout into the bin. The stick is mapped onto the slab: left and right run along the slab edge that reads left to right on screen, up and down go from the far edge to the near one, so the boom moves square to the pad whichever way the camera's turned. The boom moves like a real one on a radio remote: a small push creeps it, a full push swings it, it eases off while you're pumping so you can place, and it stops where you let go. **Knocking the boom into anything costs money** (the jump form, the crane's load, or its own mast if you fold it in too tight): each knock is on the day's sheet as "Boom collision". Hold it hard over for more than a second and it winds up, to twice the speed. Swing it that fast and the end hose starts to whip: lumps of concrete fly off across the slab, and the line hand gets swung off their feet like a pendulum, arms and legs flailing, still hanging on. **In sync:** while the line hand's pumping, keep the boom tip within a metre of them and every few seconds of it pays you both, more the longer the run. **The wet edge is on the concrete:** fresh, it's glossy; as it ages toward going off it goes dull and crazed. New to the boom, a thin gold line still marks it, fading as you learn. High and low output is the pump operator's call now (see the pump below). If a clamp starts weeping or the line blocks, whoever's pumping gets a red, shaking A: let go and stop pumping until the pump operator has fixed it. |
| **Poker** | Deck | Grab the poker at its drive unit. While you hold it, concrete that still needs vibrating glows purple (red when it's about to go off). Plunge (hold A): the concrete shudders, the drone strains, and big shiny air bubbles swell up, wobble and pop. **The bubbles are the timer:** they come hard as it goes in, slow down, and stop as the cream comes up glossy. That's when you lift. Hold on past that and bleed water pools on top (on the slab and the report). New to the job, the button fills gold as the bubbles slow and says when to lift; that fades as you get it, and then it's the bubbles. Keep holding and you can creep it along slowly, about a metre from where it went in; at the end of that the button goes red. Walk on and plunge again where the button goes gold over the purple. Walk past the end of the shaft and you drag the drive unit along. **She's right:** with a person on the poker, the screeder only gets the strips you call. When a strip (about 2 m wide, across the slab) is glossy end to end, stand on it and tap A: it lights green for the screeder and pays you both. Call it with raw spots left and the board drags over them, and it's on your card ("strips called early"). A finished strip nobody calls, the leading hand calls after 15 seconds. With a bot on the poker, every strip's open as it's done. |
| **Line hand** | Deck | The end hose hangs off the boom tip: walk under it and press A to take it (its spot, END HOSE, follows the tip round). Now the concrete comes out of *your* hands: walk it where it's wanted, slowly, up to 2 m from under the tip (go further and the boom drags you along). That's how it gets right out to the forms and into the corners, which the boom alone can't quite reach. The button goes gold where the concrete's wanted now (the leading strip of the bay being poured). **Hold A to pump, let go to stop**: the concrete is your call, whoever's on the boom remote; they keep the boom over you. On the start-up you're on the radio (A from anywhere): "the dragon's breathing" and "concrete's on". B lets go of the hose. A second person joining gets this job, so the two of you work the boom and the hose together. With nobody on it, a bot does it, steering the hose into the low spots in reach. |
| **Screed** | Deck | On a pour the screeder always has the board (on climb days it stays on its rack): upright at their side like a staff, and if they're left standing with nothing to do, they spin it round like a bow staff (any button or a nudge of the stick stops the show). While you're on the pour, vibrated concrete that's ready to screed glows gold. Hold A and the board swings down into the screeding position, resting on the concrete with its bottom edge on the finished level and tipped a little toward you, then walk: you face the board and walk backwards at a steady pull, pulling it toward you and sawing it side to side, the way a concreter strikes off a slab ([technique](https://app.studyraid.com/en/read/118589/5472539/ruling-off-with-straight-edge-technique)). The board cuts the high spots down and the surplus rolls along in front of it into the low spots. Pull it right up to the formwork and you step out over the form to finish the edge; the surplus goes over into the barrow instead of being left in a heap. Screed it before it goes off. When a person's on the screed, the slab isn't called done until the last bit's screeded: the crew only steps in to finish by hand if nothing's been screeded for 25 seconds. Concrete that's already gone off (a ridge left behind after a stoppage, say) still gets knocked down to level by the board, but it tears instead of finishing: it looks rough and still counts against quality. **The bull float and the broom** are any concreter's: see *Every concreter does every step* below. |
| **Truck bay** | Ground | Wave a truck back (A). Loads that need a **slump test** get one by hand, in its own close-up (see below). Then your call: **A** uses it, **X** adds the water the plant held back (right for a stiff load, then mix and test again), **B** sends it back (too wet, or batched over 90 minutes ago). A wrong call plays out later: water a good load and it's too wet to use, use a stiff one and it can block the line, use a wet or old one and it leaves a weak patch. **Test or skip** (tower): after the first load, a load at the bay can be waved on untested with **Y**. The Y and the docket show the **SKIP RISK**: 10% for the first skip, 10% more for each skip in a row, up to 50%, and back to 10% after a test. Bots always test. **Radio ahead:** after the call, flick the stick to tell the pump and the boom what's coming: up GOOD ONE, left BIT STIFF, right WET ONE, down NOT TESTED (the honest call after a skip). It pops up over the pump operator and the boom operator and buzzes the pump operator's phone; a radio that's right pays you both. B lets it go. |
| **Pump** | Ground, then up the riser | **Watch the gauge** on the side of the pump: a big dial with a red band, and the reading floats over it in big type, sized for the TV from any camera. Every so often the line starts to pack and the pressure spikes, and more often the higher the tower gets: the line is taller and the pump pushes harder. Half a second before it does, a small close-up of the gauge pops up over the pump (inside the street view when the screen's split, and clear of the other close-ups) so you see the needle jump, with the A to kill it. **Press A anywhere, on the street, the deck or up the ladder, to kill the pump.** Under half a second is a lightning stop (+40), under a second +25, under 1.8 s +15. Most spikes are the line going: a clamp starting to let go, or a plug forming. Killing the pump is the first step of the repair, and it takes the pressure off the line at the same time, so the joint can be opened straight away. Then climb up and fix it, and hold A at the **PUMP PANEL** to restart once it's done (the pump won't restart into a broken line). A random spike with nothing broken is just a restart (a bot restarts it if nobody does). Leave any spike 3 seconds and it costs you: a clamp that was letting go blows, and a random one packs the line solid or cracks a joint. When the line's sitting still, A there strokes the pump to keep it from going off. **X on your belt remote switches high and low output**, from anywhere but the truck bay, and X pops up beside you when it's worth it: drop to LOW when the hopper's running low between trucks, when a clamp's weeping, or to top up the last of the slab gently; back up to HIGH when a truck's feeding again. **Read the creep:** a stiff (or old) load in the line on high makes the needle climb for a few seconds (the reading turns amber with a ▲) before the line packs solid. Drop to LOW while it creeps and it eases through: **CAUGHT EARLY**, worth more than the fastest kill. While you're new, X tells you; once you know the job, the gauge is yours to read. **Keep the hopper:** when a person's on the pump, the truck driver runs the chute to your signals. Hold Y at the panel and flick the stick up for more chute (STOP, SLOW, STEADY, FAST) or down for less, to keep the hopper between the two lines on the meter; that pays a trickle. Too low and the pump sucks air; FAST at the brim slops over the side, until the driver eases it back himself. With a bot on the pump, the driver tops the hopper up himself and the bot picks the output. |
| **Pump operator** (repairs) | Ladder | Swap a weeping clamp before it bursts, remake a burst joint, and find and replace a blocked pipe section. Grab the part on the way (CLAMP KITS or PIPES), or someone can send it up the haul rope. The safety pin goes through the wedge with the R-clip move (or hold A); B skips it to get the line back sooner, but that clamp is the next to weep, works loose faster, and it's a safety mark on the report. |
| **Dogman, tag line, rigger, slinger, pin sets** | Deck and street | The boom climb, every 3 levels (tower kit). |

### The slump test

![A slump test: the tape down to the slumped concrete](docs/screenshots/slump.png)

There's no docket card on the TV: the docket is over the truck at the bay, in bigger type than the queue's, and the gate hand's **phone** shows it as a paper docket whenever a truck is at the bay: what was ordered against what's on the truck, the load's age (amber near 90 minutes, red past it), the water held back and, once tested, the slump against spec. It doesn't say what to do (with docket help on, a wrong line is marked red). The slump test is done by hand at the truck bay, the way it's done on an Australian site (AS 1012.3.1, with the load judged against the order under AS 1379), in a close-up that pops up (bigger than the other close-ups) with you in it:

Four presses a load, and each one stops itself at the right point, so anyone can do the test the first time. A guide sits just above the close-up: the four steps in a row, ticked off as they're done with the one you're on lit gold, and a line under them saying what you're doing and why.

1. **Sample** (press A): you walk over to the truck's chute with the green tray, fill it off the running load and carry it back to the plate.
2. **Fill and rod** (one hold of A): the cone (300 mm tall, 200 mm base, 100 mm top) goes in **three layers** of about equal volume, each filled to its yellow ring and rodded **25 times** with the 16 mm rod to push the air out, then the top's struck off with the rod. Let go part way and it waits for you; it stops itself when it's done.
3. **Lift** the cone straight up, steady (hold A, a fresh press). Stop part way and you get a moment's grace; stop longer than that and it jerks: one side shears off, a shear slump isn't a test, so scoop it back and do it again. A lift with no stop at all is a bonus.
4. **Measure** (press A): the cone goes upside down beside it with the rod across the top, and the tape runs down from the rod until it touches the concrete. It's read off to the nearest 5 mm. While you're new, the reading shows the way: gold and bold with a tick when it's in spec (A glows gold), blue with water pouring over the cone when it's stiff (X turns water-blue), red when it goes back (B flashes red). As you get the job, those fade with the gold assist, and the tape just gives the number and the spec: the call's yours.

The guide then says what the reading means: how far it dropped against the order (a 100 mm pump mix, ±20 mm), and whether to use it, add the water the plant held back (10 L/m³, then the driver mixes it in and the load gets tested again), or send it back (out of spec, batched over 90 minutes ago, or the wrong mix on the docket). The caption on the close-up keeps the reading and the load's age.

**The pour doesn't stop for the test.** Once you go for the sample, the driver keeps the chute running into the hopper on trust, slowly (up to 2 m³), while you test. A quick, clean test means the call comes before much has gone in; a bad load caught late has already put some in the hopper (half as harmful, mixed with good concrete, but a wet load still leaves a weak patch where it lands). The test itself runs about 10 seconds.

Watering doesn't always land on the order: the driver adds what the plant held back, and a very stiff load can still be stiff after it, so the retest matters. The label on the truck only says a load "looks off at the chute", never which way: that's what the test is for. Some loads sit just outside the limits, so read the tape carefully.

On the tower **every load gets a test** (the truck pump's smaller slabs only test the first and any that look wrong). The truck's docket is on its side, with the order above it: now and then the plant sends the wrong mix (the wrong strength, stone size or site), and that load goes back whatever the slump reads. While you're testing, **X** waves the next truck onto the free side so the pour doesn't stop. If nobody comes to test or call a load for 20 seconds, the driver does it (agitator drivers often do), which costs the crew.

Sources: [MixHub: concrete slump test](https://www.mixhub.com.au/guides/concrete-slump-test), [CCAA: Concrete testing and quality assurance](https://www.ccaa.com.au/common/Uploaded%20files/CCAA/Publications/Technical%20Publications/PART_VIII_-_26_-_CONCRETE_TESTING_AND_QUALITY_ASSURANCE_GTCC_2020.pdf), [DIT SA ST-SC-S7 Supply of concrete](https://dit.sa.gov.au/__data/assets/pdf_file/0010/1423783/ST-SC-S7-SUPPLY-OF-CONCRETE.pdf).

![X pops up when it's worth switching the pump's output](docs/screenshots/highlow.png)

**Button prompts** sit small, just beside your chibi's head, so the name tag above stays readable.

**Every concreter does every step.** The finishing goes in the real order: **1 poke** (the poker in the raw concrete), **2 screed** (the board, struck off level), **3 bull float** (straight after the screed, before the bleed water comes up) and **4 broom** (once the floated concrete has lost its shine and firmed up: a fine non-slip texture dragged across it). While a concreter's on the deck the slab shows what each patch wants next, each step in its own colour **and** pattern, with its word over the patch that's waited longest: purple dots and 1 POKE, green-white bands and 2 SCREED, blue diagonal hatching and 3 BULL FLOAT, orange lines and 4 BROOM. Broomed concrete keeps fine grooves. Any concreter on the deck (poker hand, screeder, or the gate hand if they walk up) presses **B** to change tool, round the four in that order; the button names the tool you'd get. There's one screed board: take it off the bot screeder and it says "All yours" and does the float and the broom instead; swap it off again and the bot picks it back up. The poker bot floats and brooms too when there's no purple left, and goes straight back to the poker when there is. With the bull float, hold A and the blade's pushed out and drawn back over the concrete under it: get on it soon after the screed, because left too long it won't close. With the broom, hold A and walk it back over the orange: too soon and it only tears the cream, too late and it skates over. Both pay only for concrete that needed them. The finish bar lists the bull float and the broom alongside vibrate and screed; after the last load the crew floats and brooms whatever's still workable, so the slab never ends half finished, but concrete that went too hard before anyone floated or broomed it is docked on the report (up to 4% for the float, 2% for the broom). The words over the slab keep apart, one per patch. B is offered when it helps (nothing left for your tool, something waiting for another), and works any time.

**The pumpies shovel the extra.** Concrete poured on top of slab that is already full depth hardly creeps by itself: it stays a heap. While a pumpy is on the deck the biggest heap carries the word SPREAD IT in the pumpies' orange. A pumpy with free hands (the hose hand after letting go of the hose with B, or the boom op off the remote) presses **B** for a shovel and holds **A** at the heap: a shovelful at a time comes off the top and goes into the lowest spot within a throw. It is slow, so the pump stops while a pumpy is spreading a heap near where the concrete lands, rather than piling more on. B puts the shovel down (then A at the hose to pick it back up). The hose bot does the same when the pump has stopped anyway, waiting on a truck. A shovelful only pays when it went into a spot that was short of full depth. The finishing (poke, screed, bull float, broom) stays the concreters' job.

**Pokers first, then the screed, forgivingly.** The screed board only finishes concrete that's been vibrated (it tells you if it's skating over purple), but a small missed spot with vibrated concrete all round it counts, so you never get stuck hunting for slivers. **Poker and screeder don't undo each other.** Screeding never spoils vibration and a poker never spoils a screeded finish, so the two jobs can happen in either order. Vibration also carries into small missed slivers between plunges, and a little extra concrete topped up on a vibrated patch doesn't turn it purple again. Each "VIBRATE HERE" sign hangs right over a patch that's getting close to going off.

**A first.** Every job's main action is A. X, Y and B are for the calls that matter: the boom's high/low, the dogman's hoist and "slowly", and the call on a load (use it, add water, send it back), where the right button is the one you have to know.

**Can't see it? It comes to you.** A clamp weeping or bursting halfway up the tower, or a blocked pipe, pops up in its own close-up window with its name and height, wherever you are.

![The screeder sawing the board across behind the pokers](docs/screenshots/screed.png)

### Keeping the hopper fed

A real pump hopper is a small buffer, a minute or two of concrete, and on a good pour it never runs dry. That isn't because it's big: it's a **twin truck feed**. Two agitators back in from the east side by side, their rears just short of the hopper, each with an extra chute section swung in to reach it. One discharges while the next stands by, tested and ready, and the moment the first is empty the second starts. The trucks drive like trucks: they pull up along the road, then reverse onto the hopper on a turning path, and drive forwards out onto the far lane to leave. Only one manoeuvres at a time, and a reversing truck stops dead if anyone is behind it (WorkSafe QLD: nobody stands between a reversing truck and the hopper; twin feeds may need a spotter for each truck). The truck bay and the slump cone sit just south of the hopper, so the gate hand can test the next load while the first one pours, and everything they need sits along one clear lane to the tower: the bay, the **PUMP PANEL** beside the pump, then the parts store at the tower's foot (**CLAMP KITS**, **PIPES** and the **BOLTS**) next to the **HAUL ROPE**. No trucks in the way. Run the hopper dry on high and air goes up the line and the hose whips. (The truck pump kit only has room for one truck at a time, because its own outriggers take up the second side.)

**The gate hand's loads.** Each load gives the gate hand something different to do:
- **Spotting it back.** Beckon a truck in and you're its spotter: on a phone swipe down again and again (a gamepad's right stick pulled back, again), or hold A. It only reverses while you beckon, and it stops where you let go. A big readout over the truck's tail counts down the metres to the wheel stops (white, then amber as it creeps), and the moment the chute's over the hopper it flashes green **STOP!** with a ding and the yellow wheel stops behind the tyres light green: let go then ("Spot on!" pays most). Hold on too long and it backs into the hopper. Walk off, or stand there without waving it on, and the driver backs in on their mirrors.
- **The docket.** Every load's docket is on the truck against the order (40 MPa, 20 mm stone, Riverlight). Now and then it's the wrong mix (the wrong strength, the wrong stone or another site's load): it goes back whatever the slump reads, so B sends it back at the call. (On the truck pump's smaller slabs, loads not due a test only get the docket check: A pours a right one, B sends a wrong one back.)
- **The slump test** on every load, four presses (below).
- **Tight changeovers.** Each new load whose chute opens before the hopper's run low grows a streak, and each one pays more. Let the hopper run low between trucks and the streak's over.

![The street: twin trucks side by side, the bay south of the hopper, the panel and the parts store on one lane](docs/screenshots/layout.png)

### The line: real parts, carried by hand

The riser is 3 m pipe sections with a wedge clamp at every joint, bracketed to the tower. A wedge clamp is two half shells round the joint and its rubber gasket, held shut by a tapered steel wedge hammered down through their lugs, with a red safety pin through the wedge. To swap one: pressure off (reverse to 0 bar), pull the safety pin, knock the wedge back across the lugs with the hammer (STRIKE; it stays captive on the clamp), smack the clamp to break the set grout, and the halves swing open. To close: halves shut, hammer both halves down tight onto the pipe, then hammer the wedge home until the gap reads 0 mm, then the safety pin through the wedge (the R-clip move: slide it through, flick it over). A clamp that's about to let go has a mushroomed, rusty wedge head. Extra blows once it's home do nothing. On Spire the joints up the boom's mast column are 2-bolt clamps instead, like the real mast line: undo the two nuts (TWIST anticlockwise), and do them up again (clockwise). They have no safety pin. The stack below the column, down through the openings, keeps wedge clamps. Spare **clamp kits** (a clamp and its gasket) live in the blue **CLAMP KITS** bin at the foot of the tower, and spare pipes on the **PIPES** rack. Carry them with A, put them down with B. You can carry one up the ladder. The ladder is magnetic: let go of the stick anywhere near the joint being worked (or the deck, or the ground) and you're pulled to the exact working height, and if you climb past one you catch on it for a moment. No fiddling to line up.

Repairs can run in parallel. The pump operator can climb straight up and get the joint open while someone on the ground (the gate hand, say) grabs the part and sends it up the **haul rope** beside the ladder: carry it to HAUL ROPE and press A. It rides up over the gin wheel to the joint, and the pump operator takes it off the hook. You can also hand a part straight to the pump operator (A when you're next to them), or drop it by a joint on the truck pump.

![A clamp kit going up the haul rope](docs/screenshots/haul.png)

- **Weeping clamp:** it drips grout and knocks with every stroke, and its ticket counts down.
    1. Grab a clamp kit (or have one sent up) and climb to it.
    2. It starts with a spike: kill the pump (A). The pump stays off until the joint's remade (nobody pumps with someone on the line).
    3. Take the pressure off: at the joint, hold A to run the pump in reverse on the belt remote until the gauge reads 0. A clamp never opens under pressure, because the plug can blow out at you.
    4. Open the clamp (hold A) and knock the old grout out of the groove (tap A).
    5. Fit the new clamp and gasket (A), close it (hold A) and put the safety pin in (X).
- **Burst:** the pump trips and nothing pumps until the joint is remade. Same steps, minus opening.
- **Blockage:** a still line goes off.
    1. Tap along the riser with A: a clear pipe rings, a packed one thuds.
    2. Fetch a new pipe, reverse the pressure off to 0 bar (hold A), then open the clamps at both ends.
    3. Lower the plugged section, fit the new one, then close and pin both clamps.

**Nobody gets stuck.** A party game on a TV can't leave the room watching a line that never comes back, so the line looks after itself when someone misses their cue:

- A blockage only blows one joint. Pump into it again and the pump's relief valve cuts in and it just stalls at full pressure.
- One thing goes wrong at a time: no new failure starts while the line's blocked or a joint's being worked on, and the line doesn't go off while a joint's open (the crew wash it through), so a long repair can't turn into a second blockage.
- A blockage nobody's found after 30 seconds is heard by the pump operator, and a repair that drags past 80 seconds gets the leading hand jumping in to finish it.
- **Finishing can't hang.** If the last of the vibrating and screeding stops getting smaller for 12 seconds (or it's been 45 seconds since the last load), the concreters finish the last bits by hand, for a small points cost.
- **Crewmates cover.** If someone's job has been waiting on them (a red sign) for 15 seconds and they haven't touched their controls, a crewmate covers it: the job's bot drives their chibi until they press anything, and then it's straight back to them. Not in the tutorial: there nobody does a learner's step for them, they just get the call-outs.

### Bolting a tower section on

![Driving a pin, with a close-up of the lug, pin and hammer](docs/screenshots/pin.png)

The boom's tower is the real Liebherr kind: **21 HC 290 sections, 2.30 m square, 4.14 m long and 2.5 t each.** Each corner leg ends in two round bolt sleeves, and **two high-tensile bolts go up through each pair of sleeves: 8 bolts a joint**, each with its head under the lower sleeve and one nut on top, done up with a hydraulic torque wrench. (The screenshot above is still the old pinned joint, until the screenshots are refreshed.) The rigger works from the climbing frame's walkway below the joint, so the bolts sit at chest height, and walks round it from corner to corner.

It goes the way it does on site: **the section sits down once, then three passes round all eight bolts.** A chart in the tracker's card, at the joint, shows it from above, each bolt as a shape: an empty ring (no bolt), a ring with a dot (in and nipped up), a solid disc (torqued), and a gold disc with a stripe (marked).

1. **Sit it down (first corner only).** The new section hangs a little high on the rams, and the holes glow red. A yellow arrow shows which way to push the stick. Inch it down until the holes glow green, then **podger in (A, or flick up)**. If they're still out, the podger just bounces off, with no penalty.
2. **Pass 1: every bolt in and nipped up.** At each corner: **podger the holes true** (A, or flick up), then for each bolt, **bolt in** (A, or flick up: it slides up through both sleeves from underneath) and **nut on** (hold A, or circle your thumb or the right stick: the nut runs down the thread, then nips up).
3. **Pass 2: torque, across the diagonals.** Like wheel nuts: one bolt at a corner, then the corner opposite, round all four, then the second bolt of each. **Hold A** (or hold your thumb on the phone's dial, or hold the right stick back). The wrench's pump runs and the needle on its dial climbs. Let go when it's in the green: it clicks and kicks. Let go early and it holds where it got to, so hold again. Past the green it's over-tight: back it off and do it again. Too tight is as bad as loose.
4. **Pass 3: paint marks (hold A, or drag down).** A yellow stripe across each nut, the bolt's end and the sleeve. It shows the bolt's been torqued, and if the nut ever turns, the stripe breaks.
5. **The walk-round, before the boom settles.** A bot sometimes walks past a bolt without marking it. The walk-round rings any bare nut in red on the tower (a ring and an arrow) and on the chart (a ring and a "!"), says which bolt in big red text, and someone goes back to mark it. Each one is a safety note on the day's report.
6. **SECTION SECURED.** All eight marked: the chart turns green and the boom settles onto the new section.

**Two can bolt.** Once the section's sat down, a second person can join at the **RIGGER** sign ("help bolt up") and take the opposite corners, so the two of you are always across the tower from each other, as on site. When nobody's playing it, the poker hand's bot climbs up to help once the tag lines are off.

A corner pays once for being podgered true, and each bolt pays once when it's torqued in the green and once when it's marked. Nothing pays for spinning a nut, torquing a bolt again, an over-tight bolt or a mark the walk-round had to ask for. Liebherr only gives the real torque figure in the crane's assembly manual, so the dial reads "the green", not a number.

Jacking the frame up between sections: press or hold A. Each stroke goes as soon as the ram is back, and the button's ring shows it coming back. The crane doesn't wait for you: the moment a section's slings come off and the bolts start going in, it goes straight back to the laydown for the next one. The slinger can sling it while the rigger bolts up, and it flies up and hangs beside the tower, ready for the dogman the moment the gap opens. (A slinger bot sends the bolt bag up first if the rigger's waiting on bolts.)

**Slinging (the gate hand).** Each section stands on the **LAYDOWN** on the street. The crane drops its hook over it and waits: hold A to put the four sling legs on, one at a time. "Take it up!" and the crane lifts it straight up clear of everything before it swings it over. The street band moves in close while you sling.

![Slinging the next section on the laydown, in the street band](docs/screenshots/sling.png)

**Bolts (the gate hand again).** A joint's eight bolts and their nuts come in one clear bag from the **BOLTS** crate in the parts store. Grab one (A), take it to the **HAUL ROPE** and press A: it goes up to the climbing frame and the rigger takes it off the hook, a corner's set at a time. No bolts on the frame, no bolting up.

### Dogging

![Dogging from the south: the load, the tower and the dogman in one shot](docs/screenshots/guide.png)

The camera swings round to the south while you dog a section in, so the load, the tower and the dogman's hand signals are all in shot side by side. The tag line goes on before the lift and hangs off the load all the way up ([CICB](https://blog.cicb.com/using-tag-lines-to-control-loads)). The tag-line job only opens once the crane has the load up higher than the deck and close by: wait at TAG LINE and hold A, and your chibi runs out to the dangling line on its own, grabs it and walks it back to the tag spot. Keep holding A to keep the line; let go and you drop it, and you're back in control wherever you're standing. The crane brings each section over but can't see the landing, so it hands it over off-target and swinging. Push the stick toward the green ghost: each push is a radio call and a hand signal to the crane driver, who acts on it a moment later and slows down near the ghost. Let go of the stick and the driver stops (that's "Stop" on the radio). When the ring under the load turns green, hold A to lower it in. A light knock just bounces it back off what it hit, and the crane driver eases off for a moment. Go gently: knock it hard into the boom head, the tower or the slab and the section buckles, drops off the slings and crumples where it lands. The crane then has to rig a whole new one, which costs time and points. Low over the runway, the crew on the platform get hands on it and steady it. If the wind gusts over the limit (36 km/h, the real limit for climbing a tower), the crane just holds until it eases. X hoists if you need height, and Y means "slowly".

## How a level plays

1. Columns, core, formwork deck. On Spire you watch the real order: steel fixers crane in the column cages, formworkers close and brace the column forms, the columns are poured and stripped, then the props, bearers and joists go up under the new deck while the scaffold's top lift is raised round it.
2. Climb the boom (tower kit, every 3 levels) or put the outriggers down (truck kit).
3. Pre-pour briefing and the engineer's hold point. A defect like a missing bar chair has to be fixed first.
4. Pour the slab in four bays (split across whatever slab there is, so on the water tower they're slices of the round slab), far end first, keeping the edge wet, while the trucks, pump and line keep up. The first truck has already backed onto the hopper during the pre-start, so its slump test can be done while the line's primed, not with everyone watching it reverse in.
5. The pour isn't finished when the last of the concrete is in. The line gets washed out (below), and the slab only counts as done once it's all been vibrated and screeded too (the HUD shows what's left). Then the slab report (points, quality bonus) and the cure.

### Start-up and washout

Every pour starts by priming the line and ends by washing it out, the way a pump crew runs it. Each step is one person, one place and one button: it has a hand sign over the spot, a ticket on the left, a line under the task bar, and the button goes gold.

![The line hand on the end hose](docs/screenshots/hose.png)

**Start-up** (the pour clock doesn't start until the concrete's on):

1. **Start the pump.** Pump operator, hold A at the PUMP PANEL.
2. **The dragon's breathing.** The pump pushes the air out of the line ahead of it, and hot air puffs out of the end hose. The line hand watches the hose and radios it down (A) the moment it puffs: on the dot is +15. Press before it puffs and the boom operator asks "not yet?". If a person doesn't call it in about 6 seconds, the boom operator sees it anyway and the pour carries on.
3. **Slurry in.** Pump operator, hold A at the panel to drop the bag of slurry (cement, sand and water) on the hopper's grate: the bars split it and it runs through. It coats the inside of the line so the concrete slides; it takes a moment to come up the line.
4. **Slurry into the bin.** Slurry mustn't go in the slab. The boom swings the hose over the BIN on the near scaffold, beside the last bay (the end of the pour, so at washout nobody walks across fresh concrete to reach it) (the line hand can walk the end hose to it) and pumps it in: the button goes gold over the bin, and missing it costs points.
5. **Concrete's on.** The grey slurry turns to concrete at the hose: the line hand radios the colour change (A, on the dot for +15), and the pour begins.

**Washout**, once the slab's full, using SCP's water washout ([SCP](https://scpaus.com.au/water-washout-clean-out-system/)): water pumped in behind the concrete pushes it out of the line, the last of it goes in a bin, then the water's blown back to the pump and into the settling tanks to be used again.

1. **Water in.** Pump operator, hold A at the panel: the hopper's cleaned out and filled with water.
2. **Sponge ball.** Pump operator, hold A at the panel again: the sponge ball goes in between the last of the concrete and the water, and wipes the line clean on its way up.
3. **The last of it into the bin.** The boom puts the hose back over the BIN and pumps: the stream comes out grey (the last of the concrete), then blue (the water). Miss the bin and it lands on the finished slab.
4. **Stand clear.** The sponge ball shoots out of the end hose into the bin. Nobody stands in front of the end hose at the washout: the line hand keeps the hose down in the bin and presses A to step back before the ball comes (pays the line hand and the pump operator). Still in front of it when it comes out costs the line hand. A bot on the hose always stands clear.
5. **Blow it back.** Pump operator, hold A at the RELEASE VALVE by the pump: the water runs down the blue hose into the SETTLING TANK beside it. The tank stands on a big blue ring on the ground (seen through trucks and people), with its name over it, and an arrow bobs over it while the water's to go back. Its water rises as it fills.

**Wash down.** The trucks are gone by the washout, so the gate hand grabs the hose gun and hoses the hopper down: grey slurry streaks run down its sides, and holding A facing the hopper knocks them off one by one, with the hiss of the jet. There's no fail state; get them all and the gate hand's report card says "Hopper hosed clean" in gold. (A person on the gate hand does it; bots leave it to the yard.)

Nobody gets stuck on any of it. A step nobody's doing gets a loud call after 7 seconds (and crewmates cover a quiet person after 15), the radio calls are made by a bot line hand on their own, and after 30 seconds the crew does the step themselves, for a points cost.

![Slab report](docs/screenshots/grade.png)

**Smoko** (a rest mechanic) is a concept for now: see [docs/smoko.md](docs/smoko.md). The worn-out look is built but only shows with the `--weary` dev flag.

### The boom and the line hand

The boom and the tower it stands on stay solid, so you can always see where the boom is. The one exception is a person's own chibi: when the boom or the tower is between the camera and a person playing, a chibi-sized circle of it fades so you can see yourself (`scripts/boom_fade.gd`). Bots and the concrete don't get one.

On a real pour the line hand on the end hose and the boom operator work as a pair, and here they do too. The line hand turns the concrete on and off (hold A on the end hose), and the boom operator keeps the boom over them, so the hose reaches where they're working. A bot line hand calls the pump the same way: not into an empty hopper, a weeping clamp or a blocked line, and not while it's walking off a spot that's full. If a person on the hose stands quiet for a while, the boom operator's own A pumps again, so nobody stands waiting.

The boom's gold is judged where the tip is, not the boom, so the two of you are aiming at the same spot.

### Bots

The bots play through the same buttons as people. They find their way round anything in the way with a route search over whatever is walkable on their level, the deck or the ground, and they read every work spot off the site's stations instead of fixed coordinates. A bot that's pushing the stick but going nowhere sidesteps and re-plans. The screed bot works the slab in rows from form to form, and every row gets checked, including the ones right against the formwork; it only drops the board where there's concrete. Whatever a row can't reach (a corner, an edge, a patch the strips missed, or the curve of the round slab) it finishes with short pulls: it stands inside the patch, puts the board on it and pulls it in toward the middle, coming at it from another angle if the first pull didn't finish it. The boom bot pours the way a boom operator keeps a live edge: the bay is taken in strips from the far end back toward the boom, and the hose works the lowest spot in the leading strip until it's full, so each load goes against the last and the wet edge stays at the front, instead of filling low spots anywhere in the bay and leaving concrete behind to go off. The pump operator bot keeps its eyes on the gauge, kills the spike, grabs its own part on the way to the joint, fixes it and restarts the pump; the gate hand bot runs the truck bay.

## The Site Band

While the concrete's going in, the site plays a tune made out of its own noises, on the pump's beat (one stroke a beat). Each job has a part: the pump's stroke grows a kick drum, the line hand's hose is the snare, the poker's drone is the bass line, the screed board's rasp is the hi-hat, the truck's reversing beeper plays the hook, and the boom's hydraulics hum the chords. A part plays only while that job's working, so when a job goes quiet its part drops out and you can hear who's idle. Each hat in the crew bar has a little level that bounces with its part. Site Band is a setting in the pause menu (on by default).

The parts are recorded sounds in `sounds/band/<part>.ogg` (`pump`, `hose`, `poker`, `screed`, `line`, `boom`): the bass, the hook and the chords are pitched to each note. A part with no recording is made up in code (`scripts/sfx.gd`).

## The sound

Every sound in the game was made with ElevenLabs: the place (birds, river, traffic, wind, rain), each machine, every hit and footstep, the Site Band and the crew's radio calls. There are no voices (the people on the couch do the talking): a radio call is the muffled sound of someone talking over a crackly two-way radio, and its words show on screen. `tools/sounds/sound_list.json` lists every sound with where it plays and the prompt it was made from; `tools/sounds/generate_sounds.ps1` makes them on a PC with an ElevenLabs key in the `ELEVENLABS_API_KEY` setting, and `tools/sounds/tidy_sounds.sh` trims and levels them into `sounds/`. A sound with no recording falls back to the made-up one in `scripts/sfx.gd`.

The site's sounds come from where they happen, with the camera listening (`scripts/sound_place.gd`): the truck in the bay, the pump, the boom, the hose end, the poker and screed hands, the crane's trolley, the hoist cage, each footstep and the line's bangs and hisses. Further away is quieter and duller, and left or right follows the screen. The place's sound follows the camera too: the street and traffic down low, the wind and the city's hum as it climbs, so the equipment tour and the flights change as they go. The score's dings, the hand sign bleeps and the radio play the same everywhere: they're for the players.

## The tower's story

Each floor is a named day, so the eleven slabs read as the story of the building going up. The site page lists them, the day's name pops up as the level starts, and the toolbox talk opens with its line. Each day sets its own weather and light (`scripts/story.gd`). **Heavy rain doesn't stop the pour:** the crew works through a shower, slower while it's coming down (everyone, people and bots, walks at 80% and every held step goes at 75%, like working in the rain), and everything earned in it pays double (the briefing says SHOWER DUE · DOUBLE PAY when one's on the way):

| Level | Day | Light and weather |
|---|---|---|
| 1 | First slab | Clear morning, still and mild, the client on the deck |
| 2 | Hold point | Mid-morning; the engineer finds something to fix before the pour |
| 3 | Friday arvo | Warm afternoon sun from the west; traffic on Kingsford Smith Drive |
| 4 | Up a floor | Climb day, bright mid-morning, no wind |
| 5 | School holidays | Clear, high sun, not a cloud |
| 6 | Hot one | 36 °C, the sun overhead, a pale heat haze; the edge goes off fast |
| 7 | Storm's coming | Climb day under cloud; the sky closes in and a storm hits mid-pour, then lifts |
| 8 | Dawn pour | Starts in the dark at 5:10 am; sunrise over Bulimba is the clock |
| 9 | Engineer's back | Grey and still; a second look at the steel |
| 10 | Last climb | Golden late afternoon, the sun low in the west; gusty |
| 11 | Top-out | Sundown over the city, the street lights coming on |

## The dawn pour

Level 8 is a big pour, so it starts before sunrise: the first truck at 5:10 am under the floodlights, with the river still black. The sun comes up over Bulimba as the slab fills, so the sky is the pour clock (the time shows on the pour line of the HUD). At 5:38 the sun's up and the floodlights go off; by full morning the slab should be in. The trucks beat the traffic and it's cool before sunrise, so a dawn pour never has traffic and the concrete stays workable a little longer.

## Sign the slab

When the top slab's screeded, before it goes off, everyone playing signs it (bots don't). Each person gets a square in the front corner of the roof slab, as big as fits: one person gets one big square. People draw on their phone with a finger (CLEAR starts again, PRESS IT IN finishes), or with the stick and A on a keyboard or pad (X when done). Anyone who doesn't draw leaves a handprint, and each square has its name pressed in under it. The camera then holds on the finished square for a few seconds before the last slab report, whose button reads TOP OUT. Then a CityCat comes down the river past Riverlight: the camera rides behind it, lifts off the water and flies up the tower to the signatures, and stays there a few seconds before the top-out card (A skips it). With no one playing, there's no signing.

## Project layout

| File | What it does |
| --- | --- |
| `scripts/main.gd` | Game flow, kits, levels and outside factors, stations, hoist, job list for the hand signs, tickets, slab report, cameras and close-ups |
| `scripts/crew.gd` | The six jobs, who's playing which, joining and swapping |
| `scripts/ops.gd` | The start-up (priming the line) and the washout, step by step, and the boom truck's own start-up and wash back |
| `scripts/roster.gd` | The named crew: names, looks and one-liners |
| `scripts/bots.gd` | The crew bots, one brain per job, driving the same buttons a person uses |
| `scripts/score.gd` | Cash: the rate card, the rising banknotes, the crew pool, medals and the rank ladder |
| `scripts/work_pace.gd` | Game timing for the work: heavy rain slows everyone, repeats of a move get quicker, botched moves cost a little |
| `scripts/floor_curve.gd` | What gets harder up the tower (off-spec loads and line spikes rise with the floor) |
| `scripts/overpour.gd` | Overpour's quality cost on the engineer's report |
| `scripts/boom_fade.gd` | The boom and its tower: solid, except a small fade where they hide a person's own chibi |
| `scripts/wallet.gd` | Each crew member's wallet, their ute and kit, the shop, and their sureness at each job (fades the gold) |
| `scripts/signs.gd` | The hands-needed signs |
| `scripts/screed.gd` | The screed board, the surplus roll, the sawing motion |
| `scripts/slump.gd` | The slump test at the truck bay: cone, rod, barrow, tape and the close-up |
| `scripts/line.gd` | Trucks (with the standby truck), hopper, pump, which loads get tested and the call on each, the riser's sections and hinged clamps, parts, the haul rope, repairs, blockages and tap tests, hose whip |
| `scripts/poker.gd` | The poker: drive unit and shaft, plunge cycle, the tremble and air bubbles, the drone, over-vibration |
| `scripts/pour.gd` | The slab: concrete flow, open time and cold joints, vibration and bleed, bays, reach, rebar, screed |
| `scripts/crane_day.gd` | The tower crane's pour day: lifts for the bot trades (Spire), the horn and shadow over the deck, the crane's wind stop |
| `scripts/schwing_boom.gd`, `scripts/schwing_mast.gd`, `scripts/schwing_steel.gd`, `scripts/schwing_climb.gd`, `scripts/schwing_erect.gd`, `scripts/jack_climb.gd` | Spire's other boom kit: the Schwing SPB 35 (Roll & Fold, on zboom.gd's rig) and its octagonal mast, floor frames and cross frame, its climb day's own steps (on mast_climb.gd), its set-up day's steps (on mast_erect.gd), and the jacking climb for either boom |
| `scripts/climb.gd` | The boom climb: frame, tower crane, swinging load, wind, dogman radio calls and hand signals, tag line, pinning props |
| `scripts/phones.gd`, `scripts/controller_page.gd` | The phone controller web server and the controller page |
| `scripts/qr.gd` | QR code generator for the join address |
| `scripts/player.gd` | Players: input (keys, pads, phones, bots), button glyphs, carrying, poses |
| `scripts/hud.gd` | HUD: task bar, points, pump and wind panels, job list, call-outs, briefing, slab report |
| `scripts/ui.gd` | The UI look: colours (one per job), panels, labels, button glyphs, bars |
| `scripts/pause.gd` | The pause menu (Esc): your job, controls and joining, settings |
| `scripts/settings.gd` | Settings kept between sessions |
| `scripts/icons.gd` | The job icons, drawn in code |
| `scripts/coach.gd` | The water tower tutorial's coach panel |
| `scripts/bowen.gd` | The boom truck tutorial's site: the dig at Bowen Hills, the footing's forms, the exclusion fence |
| `scripts/bowen_film.gd` | The boom truck card's fly-in film (assets/fly/bowen.ogv), played before the job's built |
| `scripts/edges_first.gd` | The boom truck tutorial's pour rule: the edges up to the pink nail first, then the middle |
| `scripts/boom_truck.gd` | The truck boom's truck: body, outriggers, pads and dunnage |
| `scripts/cue_badge.gd` | The button cue drawn in a close-up camera's corner |
| `scripts/select.gd` | The front end: pick your crew (character and job), then the job and the kit |
| `scripts/sfx.gd` | The mix: recorded sounds, with made-up ones for any gaps |
| `scripts/radio_voice.gd` | Radio calls: muffled radio chatter, no words |
| `scripts/ute_sound.gd` | The ute's recorded sounds in free roam |
| `scripts/sound_place.gd` | Where each site sound comes from |
| `scripts/terrain.gd` | The real ground round Riverlight and the hills out to the horizon (QldDem: the 2019 LiDAR at 2 m to 800 m, then grids at 5 m to 2.6 km and 40 m to 16 km; `data/terrain*.bin` from `tools/terrain_to_game.py`): its height anywhere, and `drape`, which puts what's built on flat ground onto it. The site pad stays at 0, the river stays put, streets are level across, buildings sit on level pads. `python3 tools/terrain_check.py` says if anything leans, floats or sinks; `tools/terrain_views.gd` takes pictures of it from round the site |
| `shaders/` | Toon shading, outlines, windows, button glyphs, and the concrete surface (wet, going off, cold joints, honeycomb, bleed water) |

## Testing

An all-bot crew plays the whole chapter through the same controls a person uses.

```
godot --headless --path . --fixed-fps 60 -- --autotest
godot --headless --path . --fixed-fps 60 -- --autotest --kit=truck
godot --headless --path . --fixed-fps 60 -- --autotest --tutorial
```

Each slab prints its points and report, and the run ends with `TOPPED OUT with N points (rank)`. Other flags:

| Flag | What it does |
| --- | --- |
| `--letburst` | Lets a clamp blow, to test the burst-and-fix path |
| `--blocktest` | Forces a blockage, to test the tap test and the pipe swap |
| `--skip` | Jumps straight to the first climb |
| `--nophones` | Turns off the phone server |
| `--boomkit=schwing` | Spire with the Schwing SPB 35 on its octagonal mast (`--boomkit=scp`: the Putzmeister, the default). Not `--kit=`, which picks tower or truck |
| `--climb=jack` | Spire's climb days by hydraulic jacking instead of the tower crane (`--climb=crane`: the default) |
| `--dbg` | Prints pump, truck and crew state |
| `--human=<job>` | Leaves that job to an idle "person", to see how the rest of the crew copes (a crewmate covers after 15 s) |
| `--nocover` | With `--human`, nobody covers the idle person, to test the line looking after itself |
| `--pokerspam` | After 50 s the poker stands still and plunges the same spot over and over; prints `[pokerspam]` pay every 10 s (it should stop rising) |
| `--botcues` | Shows the bots' button cues in the close-up cameras (for screenshots) |
| `--weary` | Keeps the crew in the worn-out smoko pose all the time |
| `--collidetest` | Sets each section down against the tower to check it bounces off |
| `--uitest` | (without `--autotest`) clicks through the crew and kit screens and starts the game |
| `--startlevel=N` | Jumps straight to level N |
| `--dawn` | Makes the start level a dawn pour (level 8 always is one) |
| `--cam=boom,pump` | The camera treats those bots as the people playing (to see the split screen in a test) |
| `--midclamp` | The clamp that fails is the one halfway up |
| `--tutorial` | Plays the water tower tutorial |
| `--boomtruck` | Plays the boom truck tutorial (the Bowen Hills footing) |
| `--nofilm` | The boom truck card goes straight to its job, without its fly-in film |
| `--incidents=N` | Incidents 0 (none) to 3 (chaos); autotest defaults to 1 |
| `--bots=bronze` / `silver` / `gold` | Pins the bots' level |
| `--noslips` | Bots never slip (to time a clean bot run) |
| `--camtest=N` | Starts with the pause menu's camera test on preset N (1 to 6) |
| `--nosplit` | Starts with split screen off |
| `--uiscale=1.5` | Sets the text size, to check the HUD at big text |

## Check with the crew

These follow published guidance, but SCP's own procedures should win:

- the radio calls;
- the hand signal chart;
- the tower bolt-up (podger, bolt, nut, torque wrench, paint mark);
- the clamp swap and pipe replacement steps, and how parts really get up the tower (haul rope and gin wheel, or carried);
- screeding by hand behind the pokers, and whether SCP's crews use a vibrating screed instead;
- two trucks at the pump at once (standby truck backed in alongside);
- poker technique;
- the 90-minute docket guideline, and how much water a docket allows on site;
- the slump order and tolerance on SCP's pump mixes, how often loads get tested, and whether the pump operator or the driver does it;
- how sections are slung on the laydown, and how pins come up to the frame;
- Queensland noise hours.
