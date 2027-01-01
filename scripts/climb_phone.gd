## Spire's crane days on the phone (John, 28 Nov: the TV's "who does what"
## box was too much to read). The TV says only who's in which seat. Each
## person's phone has their own step by step for the day: the steps they've
## done ticked, the one that's on now lit, the ones coming, and above them
## whose turn it is ("YOUR TURN · UP THE LADDER", "WAITING ON P2 KIRI ·
## YOU'RE NEXT").
##
## It reads the day off whichever's running: the column climb (mast_climb.gd)
## or the install / erection day (mast_erect.gd). phones.gd sends it.
extends RefCounted

const Trades := preload("res://scripts/trades.gd")

const WINDOW := 4            # steps on the phone at once (the one before, now, and what's next)
const TV_FOOT := "\nYour steps are on your phone"

## The TV card's last line: only when someone's playing on a phone (a pad-only couch had
## "Your steps are on your phone" with no phone in the room: round 4 critics, 2 Dec).
static func tv_foot(g) -> String:
	var ph = g.get("phones")
	if ph == null or not ph.running:
		return ""
	for p in g.crew.humans():
		if p.remote_id >= 0:
			return TV_FOOT
	return ""

## The column climb, step by step, said to the person doing it.
const SPIRE_SAY := {
	"park": "At the remote: hold A to fold the boom away",
	"check": "Last job. At the remote: hold A for the mobilisation check",
	"harness": "Up the column's ladder to the top. Hold A: harness on, onto the boom",
	"boom_pins": "Crane's got the weight. Hold A: knock out the 4 boom pins",
	"adaptor_pins": "Crane's got the adaptor. Hold A: knock out its 4 pins",
	"adaptor_in": "Adaptor's back on. Hold A: drive its 4 pins in",
	"harness2": "Boom's back on. Hold A: harness on, onto the boom",
	"boom_in": "Hold A: drive the 4 boom pins in",
	"shackle": "Up the ladder to the top of the column. Hold A: shackle lifting lugs 1 and 2",
	"unshackle": "Wedges are in. Up top again, hold A: shackles off",
	"wedges_out": "Down the ladder in the opening. Hold A: knock the wedges out",
	"feet_in": "Down to the feet. Hold A: pull them in off the pads",
	"fit_pipe": "On the slab where the pipes lie: pick one up, hold A to stand it in under the line, then circle the stick: 2 clamp bolts and the bracket",
	"feet_out": "Column's up. Hold A: feet out onto the pads",
	"wedges_in": "Up to the wedges. Hold A: drive them in",
	"lift": "On the slab where the work is. Tap A: radio ALL STOP within 20 mm of the mark. Then hold A to call it down onto the pipe, let go in the last few mm",
	"send_pipe": "Down at the haul rope: send a pipe up hand over hand (or hold A)",
	"boom_hook": "At the radio spot on the deck. Tap A: call the hook onto the boom to take its weight",
	"boom_off": "Boom's free. Tap A: call the crane to take the boom up",
	"adaptor_hook": "Tap A: call the hook onto the adaptor to take its weight, before its pins come out",
	"adaptor_off": "Tap A: call the crane to take the adaptor off",
	"hook_down": "Tap A: call the hook down to the column",
	"adaptor_on": "Tap A: call the adaptor back on",
	"boom_on": "Tap A: call the boom back on",
}
const LOOP := ["lift", "send_pipe", "fit_pipe"]

## The crane day that's running (mast_erect.gd or mast_climb.gd), or null.
static func day(g):
	for key in ["erect", "mast"]:
		var d = g.get(key)
		if d != null and is_instance_valid(d) and d.active:
			return d
	return null

## One line of the TV's roll call: "TOP RIGGER · P1 TASH".
static func roll_line(g, role: String, kind: String) -> String:
	var seat := String(((Trades.CLIMB_SEAT.get(kind, {}) as Dictionary).get(role, ["", role]) as Array)[1]).to_upper()
	var p = g.crew.crew.get(role)
	if p == null:
		return seat
	if p.bot:
		return "%s · %s (bot)" % [seat, String(p.char_name).to_upper()]
	return "%s · P%d %s" % [seat, p.index, String(p.char_name).to_upper()]

## The TV's roll call, short enough for 22 px text: the people first, one line each ("YOU: TOP
## RIGGER" when there's one person, "P2 TASH: TOP RIGGER" when there are more), then the bots'
## names on one line. (PC round 8, open_flyin_spire: six full lines at 18 px didn't read from the couch)
static func roster(g, kind: String) -> Array:
	var out: Array = []
	var bots: Array = []
	var humans: Array = []
	for role in ["boom", "pump", "poker", "hose", "line", "screed"]:
		var p = g.crew.crew.get(role)
		if p == null:
			continue
		if p.bot:
			bots.append(String(p.char_name).capitalize())
		else:
			humans.append([p, role])
	for h in humans:
		var seat := String(((Trades.CLIMB_SEAT.get(kind, {}) as Dictionary).get(h[1], ["", h[1]]) as Array)[1]).to_upper()
		out.append(("YOU: %s" % seat) if humans.size() == 1 else ("P%d %s: %s" % [h[0].index, String(h[0].char_name).to_upper(), seat]))
	if not bots.is_empty():
		out.append("Bots: " + ", ".join(bots))
	return out

## Every step `role` has today, in order: [words, done, on now].
static func plan(g, role: String) -> Array:
	var d = day(g)
	var out: Array = []
	if d == null:
		return out
	if d.get("steps") is Array:
		# (the install and erection days: a built list of steps, each with its job)
		var list: Array = d.steps
		for i in list.size():
			var s: Dictionary = list[i]
			if String(s.get("role", "")) == role:
				out.append([String(s.get("say", "")), d.step_done(i), d.step_on(i)])
		return out
	var order: Array = d.STEP_ORDER
	var ci: int = order.find(d.step)
	var loop: Array = d.get("loop_steps") if d.get("loop_steps") is Array else LOOP
	var loop_end: int = order.find(loop[-1])
	for i in order.size():
		var id := String(order[i])
		if String(d.STEP_ROLE.get(id, "")) != role:
			continue
		var over: Dictionary = d.get("say_over") if d.get("say_over") is Dictionary else {}
		var words := String(over.get(id, SPIRE_SAY.get(id, String(d.STEP_SAY.get(id, id)).capitalize())))
		var done := i < ci
		if id in loop:
			# (round and round, a pipe at a time: done when the last pipe's in)
			done = ci > loop_end
			if not done:
				words += " (pipe %d of %d)" % [mini(int(d.lift_i) + 1, int(d.PIPES)), int(d.PIPES)]
		out.append([words, done, i == ci])
	return out

## What person `p`'s phone shows: {steps: [[button, words, done]], i (the lit
## one, or -1), go (whose turn it is)}. Empty when there's no crane day on.
static func state(g, p) -> Dictionary:
	var d = day(g)
	if d == null or p == null or d.get("cab") == p:
		return {}
	var rows := plan(g, String(p.role))
	var cur := -1
	var nxt := -1
	for i in rows.size():
		if rows[i][2]:
			cur = i
		elif nxt < 0 and not rows[i][1]:
			nxt = i
	var at := cur if cur >= 0 else (nxt if nxt >= 0 else rows.size() - 1)
	var from := clampi(at - 1, 0, maxi(0, rows.size() - WINDOW))
	var steps: Array = []
	for i in range(from, mini(rows.size(), from + WINDOW)):
		steps.append(["A", ("✓ " if rows[i][1] else "") + String(rows[i][0]), 1 if rows[i][1] else 0])
	var tt: Array = d.turn_text(p, d.job())
	var go := String(tt[0]).replace("\n", " · ")
	if go == "" and cur < 0 and rows.size() > 0 and nxt < 0:
		go = "ALL YOUR JOBS ARE DONE"
	return {"steps": steps, "i": (cur - from) if cur >= 0 else -1, "go": go}
