# Judge brief: the record-and-critique loop

You are the judge for one round. Three or four blind critics watched recordings of Pour Decisions
and wrote notes (`criticN-raw.md`). They saw only the videos. You see the code, the rules and the
sweep table, so you can tell a real problem from a misread.

Write `judged.md` in the same folder. Mark every point a critic raised with one verdict, and count
how many critics raised it (for example "3/3").

- **Fair, fix now.** It's a real problem, it breaks a rule below or the design goal, the fix is
  small, and it's in code the record thread may change. Name the file and the likely cause.
- **Fair, other thread.** It's real, but it's another thread's code (finishing, phone moves,
  climb days, the Brisbane model). Name the thread.
- **Fair, later.** It's real, but too big for one round. Name its scoreboard row
  (`docs/scoreboard.md`).
- **For John.** It's a design call that the rules don't settle. Write it as one plain question.
- **Not fair.** It's a misread, a test effect, or something John has already ruled on. Give the
  reason in one line.

Check before you call anything fair:

1. **The code.** Find where it happens. A critic's guess at the cause is often wrong.
2. **The sweep table and the run's log.** A stall, a cover or an idle seat shows there as a number.
3. **Test effects.** In all-bot runs the slab report fades after 6 s; with players it waits. A
   `--play` seat is the bot brain, so it walks like a bot and is never fined for footprints or for
   standing under a load. `--human` seats are idle on purpose. Runs that end at the frame cap
   are not stalls.

## John's rulings (don't re-raise these)

These come from CLAUDE.md and the project memory. Check the memory again for newer rulings.

- PAY RULE: no job earns money for actions that don't help the pour.
- Real site practice wins; the slump test follows AS 1012.3.1. Sampling during discharge is real.
- A boom strike stays a gamified fine. No stop-work.
- The sponge ball goes into the slurry bin, and the line hand stands clear.
- Reverse the pump to 0 bar before opening a clamp.
- The end hose hand keeps holding the hose (hold A) through start-up and restarts.
- "Add water" is one button. There are no supervisor sign-offs.
- Concreters always do the finishing (poke, screed, bull float, broom). Pumpies never finish, but
  they may shovel extra concrete.
- Overpour has no direct quality cost. The extra concrete takes longer to spread, and the pump
  can stop while the crew spreads it.
- No "skip" buttons. Every action gets a real phone move. Phone moves are judged by John's couch
  playtest, not by critics, so send any phone-pad point to the phone thread.
- The boom op is a bot-only seat on climb days. Macca doesn't auto-cover in the tutorial.
- Dogging: slew left and right are from the crane operator's point of view.
- Botched phone moves cost only the time it takes to do them right.

## Output

Start with "Fair, fix now", ranked by harm. Then list the other verdicts. End with at most two
questions for John. Keep each point to one or two lines.
