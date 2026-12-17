extends RefCounted

## Covering for a job nobody's doing, moved out of main.gd: when a person's
## job sits idle a bot (or Macca) steps in, the nudges before that, and the
## calls out when someone's lost. `m` is the game (main.gd).

const Main := preload("res://scripts/main.gd")
const UI := preload("res://scripts/ui.gd")
const ClimbHats := preload("res://scripts/climb_hats.gd")
const CabSeat := preload("res://scripts/cab_seat.gd")
## Nobody holds up the room. When the game's waiting on someone:
##   at once      their button cue, their hat glows gold on the crew bar and
##                their phone's edge glows
##   NUDGE_CALL s a crewmate calls out to them by name; a ghost thumb on
##                their phone shows the button
##   COVER_AFTER s the leading hand (the bot brain for that job) does just
##                that one step for them; they keep the job, and pressing
##                anything takes it straight back
const NUDGE_CALL := 8.0
const COVER_AFTER := 20.0
const CALL_OUTS := {"boom": "Bay's waiting on the boom!", "line": "Truck's waiting!", "pump": "Pump needs you!",
	"hose": "Grab the hose!", "poker": "Get the poker in!", "screed": "Screed's waiting!"}
## Seconds a job's been waiting on someone who's pressing things but isn't
## at it (wandering, or at the wrong station). The poker's patches and a
## spike (which follows them about) don't count: those are on them wherever
## they are.
const COVER_LOST := 40.0
const LOST_FAR := 6.0       # m from the job that counts as not at it

var m: Main


func _init(main: Main) -> void:
	m = main


func cover(p, delta: float) -> void:
	if p.bot or p.autoplay:
		return   # (a `--play` test seat is a person at work: never nudged or covered)
	if m.phase == "climb" and CabSeat.holder(m) == p:
		# (in Riverlight's crane cab: a trade-mate works their chibi for as long as they're up there)
		p.idle_in = 0.0
		p.lost_t = 0.0
		if not p.covering:
			p.covering = true
			p.cover_firm = true
		return
	if m.phase == "mastclimb" and m.mast != null and m.mast.get("cab") == p:
		# (up in the crane cab: their own job's a trade-mate bot's, nobody covers them)
		p.idle_in = 0.0
		p.lost_t = 0.0
		if p.covering:
			p.uncover()
			m.lead_hand.stop(p, true)
		return
	if p.covering:
		m.covered_t[p.role] = float(m.covered_t.get(p.role, 0.0)) + delta
	_lost_check(p, delta)
	if p.raw_active() and (not p.cover_firm or firm_cover_done(p)):
		p.idle_in = 0.0
		p.set_meta("called", false)
		if p.covering:
			p.uncover()
			m.lead_hand.stop(p, true)
			m.hud.toast("P%d's back on the %s" % [p.index, ClimbHats.job_name(p.role).to_lower()], 1.4)
		return
	if not p.raw_active():
		p.idle_in += delta
	# (their job's flagged, whether or not they're near enough to see its
	# button: someone stood at the wrong end of the site still holds it up)
	var waiting: bool = m.job_plan.waiting_on(p) or (int(m.urgent.get(p.role, 0)) >= 1 and m.phase in ["inspect", "pour", "climb", "mastclimb"])
	if p.covering and p.role == "pump" and m.phase == "pour" and (m.line.repair_pending() or m.line.tripped or p.zone == "ladder"):
		waiting = true   # (he sees a repair through, start to finish, and back down off the riser: a pump op
		# handed back up the ladder had no prompt while the line ran and the next spike hit, 30 Nov critics)
	if p.covering and m.climb.active and (p.busy in ["rigger", "dogman"] or m.climb.dog_bot == p):
		waiting = true   # (and a climb's rigging or dogging, till it's done)
	if p.covering and p.role == "hose" and m.phase == "pour" and m.hose_holder == p:
		waiting = true   # (once he's on the hose he stays on it till they're back)
	if p.covering and p.role == "boom" and m.phase == "pour" and p.busy == "boom" and m.ops.primed:
		waiting = true   # (and once he's on the boom, the same: the pour goes nowhere without it)
	if p.covering and p.role == "poker" and m.phase == "pour" and p.tool == "poker":
		waiting = true   # (the poker the same: handed back with it in hand, the purple built up again)
	if p.covering and p.role == "screed" and m.phase == "pour" and m.screed.holder == p:
		waiting = true   # (and the screed board: he keeps it going till they press something)
	if p.covering:
		# (and a step that's flagged again a moment later is the same job)
		p.cover_gap = 0.0 if waiting else p.cover_gap + delta
		waiting = waiting or p.cover_gap < 3.0
	if p.covering and not waiting:
		# That step's done: the job's theirs again
		p.uncover()
		p.set_meta("called", false)
		m.lead_hand.stop(p, false)
		m.hud.toast("%s's done that one. P%d's still on the %s." % [m.lead_hand.lh_name(), p.index, ClimbHats.job_name(p.role).to_lower()], 2.0)
		return
	if not waiting:
		p.set_meta("called", false)
		p.idle_in = minf(p.idle_in, 2.0)
		return
	if p.covering:
		return
	if p.idle_in > NUDGE_CALL and not bool(p.get_meta("called", false)) and not m.autotest_human(p):
		p.set_meta("called", true)
		m.skill.slipped(p, 0.04)
		_call_out(p)
	if m.tutorial and not m.autotest:
		# (John, 29 Nov: nobody does a learner's step for them in the tutorial. The nudges stay.
		# A test run's `--human` person is idle by design, so there it's still covered, or it stalls)
		return
	if p.idle_in > COVER_AFTER and not m.autotest_human(p):
		_start_cover(p, false)
	elif p.lost_t > COVER_LOST and not m.autotest_human(p):
		# Busy, but not at the job: lost. He covers this one whatever
		# they're pressing, and their chibi goes where it's needed
		_start_cover(p, true)


func _start_cover(p, firm: bool) -> void:
	if m.autotest:
		print("[autotest]   %s covers P%d (%s)%s" % [m.lead_hand.lh_name(), p.index, p.role, " (lost)" if firm else ""])
	p.covering = true
	m.skill.slipped(p, 0.08)
	p.cover_firm = firm
	if m.run_stats != null:
		m.run_stats.covered()
	p.lost_t = 0.0
	m.lead_hand.start(p)
	var lh: String = m.lead_hand.lh_name()
	m.hud.lead_name = lh
	if firm:
		m.hud.toast("%s's covering P%d: watch where your chibi goes, that's the job." % [lh, p.index], 3.0)
	else:
		m.hud.toast("%s's covering P%d. Press anything to take it back." % [lh, p.index], 3.0)


## A "lost" cover (firm: he walks their chibi to the job whatever they press) is done once their
## chibi's at the job: then a press takes it straight back. It used to last the whole step, so a
## person working away watched the foreman keep their seat (John, 2 Dec).
func firm_cover_done(p) -> bool:
	if not p.covering or not p.cover_firm or CabSeat.holder(m) == p:
		return false
	for j in m._jobs_now:
		if j["role"] != p.role or int(j["level"]) < 1:
			continue
		var at: Vector3 = j["pos"]
		if Vector2(at.x - p.global_position.x, at.z - p.global_position.z).length() <= LOST_FAR:
			return true
	return false


func _lost_check(p, delta: float) -> void:
	if p.covering or m.phase not in ["pour", "climb"]:
		p.lost_t = 0.0
		return
	var far := false
	for j in m._jobs_now:
		if j["role"] != p.role or int(j["level"]) < 1 or String(j["key"]).begins_with("raw") or j["key"] == "panel" and m.line.spike_on:
			continue
		var at: Vector3 = j["pos"]
		far = Vector2(at.x - p.global_position.x, at.z - p.global_position.z).length() > LOST_FAR
		if not far:
			break
	p.lost_t = p.lost_t + delta if far else 0.0


## A crewmate shouts across to someone the job's waiting on, by name.
func _call_out(p) -> void:
	var best = null
	var best_d := INF
	for q in m.players:
		if q == p or not q.bot:
			continue
		var d: float = q.global_position.distance_to(p.global_position)
		if d < best_d:
			best_d = d
			best = q
	var line_text := "%s! %s" % [p.char_name, CALL_OUTS.get(p.role, "You're up!")]
	var toast_text := line_text
	if ClimbHats.on != "":
		# (a climb day: no pour jobs to wait on. The call's by today's seat, "Kiri! Bottom dogger, you're up!")
		line_text = "%s! You're up!" % p.char_name
		toast_text = "%s! %s, you're up!" % [p.char_name, ClimbHats.job_name(p.role)]
	if best != null:
		best.bark(line_text, 2.4)
	m.hud.toast(toast_text, 2.0)
	m.haptic(p, UI.BUZZ["turn"])


## 0 nothing, 1 it's their turn, 2 a crewmate's called out, 3 the leading
## hand's doing this step for them.
func nudge_level(p) -> int:
	if p.bot or CabSeat.holder(m) == p:
		return 0
	if p.covering:
		return 3
	if not m.job_plan.waiting_on(p):
		return 0
	return 2 if p.idle_in >= NUDGE_CALL else 1
