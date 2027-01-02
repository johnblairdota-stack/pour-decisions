## Spire's climb day, as on John's day at The Tannery (21 Nov 2026): every third level the tower crane
## lifts the placing boom's whole square column up through the slab openings, a pipe length at a time.
##   1. PARK      the boom operator, on the remote from wherever they stand (no need to go up),
##                swings the boom round to lie along the front of the jump form and folds it
##   2. BOOM OFF  the pump operator, up on the column's platform, knocks out its 4 pins, and the crane
##                lifts the boom off onto the deck
##   3. ADAPTOR   4 more pins, and the adaptor plate comes off on the crane too
##   4. LUGS      the hook's shackled onto the two lifting lugs (1 and 2) on the column's top
##   5. WEDGES    the hose hand, down the ladder, knocks the wedges and corner plates out of the slab
##                it's wedged at, and pulls the feet in off the pads
##   6. LIFT x5   the crane lifts the column a little over a pipe length; the bottom dogger, stood on
##                the slab beside the opening (off the ladder), radios the stop and then how many mm up
##                or down to the mark (the driver reacts a moment later). The pipes came up the rope
##                while the boom came off and wait on the slabs; the opening rigger swings one into
##                the gap, the dogger calls the column down onto it, the rigger clamps both joints,
##                with a ladder length every other lift (scripts/pipe_install.gd)
##   7. SEAT      feet out onto the pads two floors under the new deck, wedges and plates in up top
##   8. BOOM ON   shackles off, the adaptor and the boom back on, 4 + 4 pins
##   9. CHECK     the mobilisation check: the boom operator unfolds it and swings it on the remote
## Bots do any job nobody's doing (bots.gd hands them to bot()).
##
## The crew work the real trades on a climb day (trades.gd CLIMB_SEAT "spire"): the boom op (a pumpy, always a bot: CLIMB_BOT)
## parks the boom and does the check; the top rigger, harnessed on the boom, knocks the 4 boom pins and
## climbs off to do the adaptor's 4; the lug rigger the shackles; the opening rigger the wedges, feet and pipes down the ladder; the BOTTOM
## dogger, at the column's foot with the opening rigger, radios the column to its mark in mm; the TOP dogger,
## on the deck, radios the crane for the boom and adaptor lifts. The crane listens to both.
extends Node3D

signal finished

const CabRules := preload("res://scripts/cab_rules.gd")
const ZBoom := preload("res://scripts/zboom.gd")
const CabGauge := preload("res://scripts/cab_gauge.gd")
const CabHands := preload("res://scripts/cab_hands.gd")
const F := preload("res://scripts/factory.gd")
const LineScript := preload("res://scripts/line.gd")
const SpireSite := preload("res://scripts/spire_site.gd")
const UI := preload("res://scripts/ui.gd")
const Trades := preload("res://scripts/trades.gd")
const ClimbPhone := preload("res://scripts/climb_phone.gd")
const CabSignal := preload("res://scripts/cab_signal.gd")
const PipeInstall := preload("res://scripts/pipe_install.gd")
const SchwingClimb := preload("res://scripts/schwing_climb.gd")
const TagMates := preload("res://scripts/tag_mates.gd")
const ColSway := preload("res://scripts/col_sway.gd")
const WEDGES := ["wedges_in", "low_wedges_in"]   # wedging it at its new height, where its swing matters (col_sway.gd)
## The crane lifts where the boom or the adaptor hangs free on the hook, flying (tag lines on it).
const HANG_STEPS := ["boom_off", "adaptor_off", "adaptor_on", "boom_on"]
const JackClimb := preload("res://scripts/jack_climb.gd")
const SchwingMast := preload("res://scripts/schwing_mast.gd")

const PIPES := 5
const HOIST_V := 0.32       # m/s the crane lifts the column
const CREEP_V := 0.1        # m/s inching it up or down on a held call
const OP_DELAY := 0.35      # s: the driver's reaction to the radio call
const STOP_TOL := 0.02      # m either side of the mark: the dogman calls it to within 20 mm (John, 30 Nov)
const NO_CALL := 0.6        # m past the mark: the driver stops it himself
const PIN_T := 0.5          # s a pin takes to knock out or drive home
const HELP_T := 25.0        # s before a bot takes over a job a person's left
const REACH := 1.4          # m from a deck or ground job

var game
var active := false
var step := ""
var step_t := 0.0
var prog := 0.0             # 0..1 of the current job
var count := 0              # pins done this job
var lift_i := 0             # pipes in so far
var lifted := 0.0           # m the column's risen
var rise := 0.0             # m it rises today
var from_head := 0.0        # its head height before
var to_head := 0.0          # ...and after
var foot0 := 0.0            # the slab its feet were on
var wedge0 := 0.0           # ...and the one it was wedged at
var foot1 := 0.0
var wedge1 := 0.0
var feet := true
var wedged := true
var hoist := ""             # "up", "stopping", "held", "creep_up", "creep_down", ""
var _stop_in := 0.0
var _called := false
var _bot_err := 0.0
var _jobs_done := {}        # step -> who did it

# The crane: the hook goes where `_hook_to` says, a waypoint at a time
var hook_pos := Vector3.ZERO
var _way: Array = []
var _load: Node3D           # what's on the hook (the boom's head, the adaptor, or null)
var _load_off := Vector3.ZERO
var _on_column := false     # shackled to the column's lugs
var _slings: Array[MeshInstance3D] = []
var _rope: MeshInstance3D
var _boom_rest := Vector3.ZERO
var _adaptor: Node3D
var _adaptor_rest := Vector3.ZERO
var _mark: Label3D          # the dogman's mark at the column's foot: "0.4 m to go"
var _saved_borrow: Callable
var _tag: Label3D           # over the job: what it is and whose
var _absent := {}           # roles a bot's had to stand in for today (it waits less the next time)
var _who: Dictionary = {}     # player -> the label over them: their turn, or who they're waiting on
var open_air := false       # (the erection day's is out on the roof: mast_erect.gd)
var _shot_next := ""        # (dev: shoot this step a few seconds in, once things are moving)
var _radio_ok := false      # the top dogger's called this crane lift (the crane waits for the call)
var sway                    # the column swinging on the hook, set on its feet, till it's wedged (col_sway.gd)
var tags                    # the tag lines on a hanging load, for whoever's free on the deck (tag_mates.gd)
var pi                      # each pipe's install: pipe_install.gd
## The crane op's seat: a person in the tower crane's cab (null: the crane drives itself). They can't
## see the load; they go on the doggers' radio calls: X hoists, A lowers, the stick slews, left and
## right as the op sees it, sat facing out along the jib.
var cab = null
var signal_fx              # the crane op's arrow on the hook (cab_signal.gd)
var gauge := CabGauge.new()   # the cab's load gauge: take the weight, the wind, the readout
var _cab_mm := 0.0          # mm to go on the call that's out (signed: under 0 once it's past the mark)
var _cab_late := 0.0        # s of calls left unanswered this lift (pay's graded on it)
var _cab_since := -9.0      # step_t the call on now was made
var _cab_idle := 0.0        # s the cab's had a call and no hand on the controls
var _cab_call := ""         # the call the op's on now (for the radio line when it changes)
const CAB_IDLE := 20.0      # s before the crane's own driver takes back an idle cab
const CabPark := preload("res://scripts/cab_park.gd")
const CabRing := preload("res://scripts/cab_ring.gd")
var ring                    # the op's ring under the hook, as Riverlight's cab has (cab_ring.gd)
var park := CabPark.new()   # the wind park once the boom's back on (cab_park.gd)
const PARK_DROP := 6.0      # m under the jib with the hook right up
const PARK_R := 6.0         # m out from the mast with the trolley in
const CRANE_STEPS := ["boom_hook", "boom_off", "adaptor_hook", "adaptor_off", "hook_down", "adaptor_on", "boom_on"]
## Steps where the hook's free for the person in the cab to bring over for the next lift. None now:
## the crane takes the weight of anything before its pins come out (John, 28 Dec: "logically the
## crane takes the weight for each item pinned or bolted down so it can be undone safely"), so the
## hook's on the adaptor while its pins are knocked out.
const PREP_STEPS: Array = []
## What the top dogger radios for each crane lift, and the crane op's answer.
const RADIO := {"boom_hook": ["Hook on the boom, take the weight", "Taking the weight"], "boom_off": ["Take the boom up", "Boom's coming up"], "adaptor_hook": ["Hook on the adaptor, take the weight", "Taking the weight"], "adaptor_off": ["Adaptor's free, take it up", "Adaptor up"],
	"hook_down": ["Hook down to the lugs", "Hook coming down"], "adaptor_on": ["Bring the adaptor back", "Adaptor coming in"],
	"boom_on": ["Bring the boom back on", "Boom coming in"]}

func _ready() -> void:
	for i in 2:
		var s := F.cylinder(0.03, 1.0, F.color_mat(Color("3a6bd1")), Vector3.ZERO, 5)
		s.visible = false
		add_child(s)
		_slings.append(s)
	_rope = F.cylinder(0.015, 1.0, F.color_mat(Color("d9c27a")), Vector3.ZERO, 5)
	_rope.visible = false
	add_child(_rope)
	_mark = F.label3d("", 30, Color("ffc72c"))
	_mark.visible = false
	_mark.no_depth_test = true
	add_child(_mark)
	_tag = F.label3d("", 34, Color("ffc72c"))
	_tag.visible = false
	_tag.no_depth_test = true
	# (in with the other floating words: it gives way to a HUD card it would print under and to a
	# person's turn words, WAITING ON …, rather than print through them. PC round 8, open_flyin_spire
	# and sp_install_joint)
	_tag.set_meta("dc_pri", 55)
	_tag.set_meta("dc_mode", "hide")
	_tag.set_meta("dc_own_pos", true)
	_tag.add_to_group("tv_words")
	add_child(_tag)
	signal_fx = CabSignal.new()
	add_child(signal_fx)
	signal_fx.setup(self)
	signal_fx.read_fn = Callable(self, "cab_readout")
	signal_fx.now_fn = Callable(self, "cab_pads")
	signal_fx.how_fn = Callable(self, "cab_how")
	ring = CabRing.new()
	add_child(ring)
	ring.setup(game)
	pi = PipeInstall.new()
	add_child(pi)
	pi.setup(self)

## Today's a climb day: the column stands where it was for the last three levels.
func start() -> void:
	var g = game
	var k: int = g.k
	active = true
	_kit()
	step = ""
	lift_i = 0
	lifted = 0.0
	feet = true
	wedged = true
	hoist = ""
	_jobs_done = {}
	_absent = {}
	_cab_call = ""
	_cab_idle = 0.0
	if cab != null and not is_instance_valid(cab):
		cab = null
	if cab != null:
		_absent[cab.role] = true
	# (dev: `--cab` puts the first person in the crane cab, driven by cab_ai())
	if g.autotest and OS.get_cmdline_user_args().has("--cab") and cab == null and not g.crew.humans().is_empty():
		take_cab(g.crew.humans()[0])
	# (the riggers start the day up on the deck, by the column: John, 28 Nov)
	for role in g.crew.crew:
		var rp = g.crew.crew[role]
		if Trades.climb_trade(role, "spire") == "rigger" and rp != cab and rp.busy == "" and rp.held == null:
			rp.zone = "deck"
			rp.position = _deck_wait(role)
	from_head = g.spire_mast_head(k - 1)
	to_head = g.spire_mast_head(k)
	rise = to_head - from_head
	foot0 = g.spire_foot_y(k - 1)
	wedge0 = g.spire_wedge_y(k - 1)
	foot1 = g.spire_foot_y(k)
	wedge1 = g.spire_wedge_y(k)
	pi.start_day()
	_place_column()
	_saved_borrow = g.climb.borrow
	g.climb.borrow = Callable(self, "_crane")
	hook_pos = Vector3(g.climb.trolley_xz.x, g.climb.CRANE_H - g.climb.cable_len, g.climb.trolley_xz.y)
	_way = []
	_boom_rest = _laydown(0) + Vector3(0, 0.0 if g.schwing_kit() else ZBoom.FOOT_DROP, 0)      # (up on its foot's skirt)
	_adaptor_rest = _laydown(1)
	g.climb.park_stage = "slew"
	g.climb.park_slew = 0.0
	g.climb.park_fold = 0.0
	parking = true
	_go("park")
	strokes = 0
	_ext = 0.0
	jack_base = foot0
	if jacks != null:
		jacks.clear()
		jacks = null
	if jack:
		jacks = JackClimb.new()
		jacks.build(self, schwing, (SchwingMast.ACROSS if schwing else SpireSite.COLUMN) * 0.5)
		g.hud.toast("Climb day: the mast jacks itself %.0f m up through the slabs, %d mm a stroke" % [rise, int(JackClimb.STROKE * 1000.0)], 3.0)
	else:
		g.hud.toast("Climb day: the crane lifts the boom's column %.0f m up through the slabs" % rise, 3.0)
	# The roll call: who has which job today, by player tag
	var lines: Array = []
	lines.append_array(ClimbPhone.roster(g, "spire"))
	g.hud.job_intro("CLIMB DAY · WHO'S WHERE", "\n".join(lines) + ClimbPhone.tv_foot(g), UI.GOLD, 8.0)

func _place_column() -> void:
	var g = game
	# (the first climb: it comes up off the X base the length it was stood at, and its make-up piece
	# goes on under it as it's seated)
	var lvl: int = g.k - 1 if g.spire_free(g.k - 1) and lifted < rise - 0.01 else g.k
	g.spire_column(from_head + lifted, foot0 if lifted < rise - 0.01 else foot1, wedge0 if lifted < 0.01 else wedge1, feet, wedged, lvl)

# ------------------------------------------------------------------ the steps

## What each step needs: who does it (bot role), where (deck / ground / ladder, and the spot or height),
## what the button says, how many goes and how long each.
func job() -> Dictionary:
	if jack:
		var jo: Dictionary = JackClimb.job(self, step)
		if not jo.is_empty():
			return jo
	if schwing:
		var o: Dictionary = SchwingClimb.job(self, step)
		if not o.is_empty():
			return o
	return job_base()

## The Putzmeister's job for this step (and the Schwing's where it's the same).
func job_base() -> Dictionary:
	var g = game
	var top_y: float = from_head + lifted - 1.75   # (on the column's platform, under its top)
	var bottom: float = foot0 + lifted
	match step:
		"park":
			return {"role": "boom", "zone": "any", "at": _remote_at(), "verb": "hold: fold the boom on the remote", "n": 1, "t": 0.0}
		"harness":
			return {"role": "pump", "zone": "ladder", "y": top_y, "verb": "harness on, climb onto the boom", "n": 1, "t": 1.2}
		"harness2":
			return {"role": "pump", "zone": "ladder", "y": to_head - 1.75, "verb": "harness on, climb onto the boom", "n": 1, "t": 1.2}
		"boom_pins":
			return {"role": "pump", "zone": "ladder", "y": top_y, "verb": "knock out boom pin", "n": 4, "t": PIN_T}
		"adaptor_pins":
			return {"role": "pump", "zone": "ladder", "y": top_y, "verb": "knock out adaptor pin", "n": 4, "t": PIN_T}
		"shackle":
			return {"role": "poker", "zone": "ladder", "y": top_y, "verb": "shackle the lugs", "n": 2, "t": 0.8}
		"wedges_out":
			if g.spire_free(g.k - 1):
				# (its first climb: it's stood free on the X base till now)
				return {"role": "hose", "zone": "ladder", "y": foot0 + 0.1, "verb": "undo the hold-down nuts", "n": 8, "t": 0.5}
			return {"role": "hose", "zone": "ladder", "y": wedge0, "verb": "knock out the wedges", "n": 4, "t": 0.6}
		"feet_in":
			if g.spire_free(g.k - 1):
				return {"role": "hose", "zone": "ladder", "y": foot0 + 0.1, "verb": "unbolt the X base", "n": 1, "t": 1.4}
			return {"role": "hose", "zone": "ladder", "y": foot0 + 0.1, "verb": "pull the feet in", "n": 1, "t": 1.4}
		"send_pipe":
			return {"role": "line", "zone": "ground", "at": _haul_spot(), "verb": "send a pipe up", "n": 1, "t": 1.0}
		"fit_pipe":
			return pi.job()
		"feet_out":
			return {"role": "hose", "zone": "ladder", "y": foot1 + 0.1, "verb": "feet out on the pads", "n": 1, "t": 1.4}
		"wedges_in":
			return {"role": "hose", "zone": "ladder", "y": wedge1, "verb": "drive the wedges", "n": 4, "t": 0.6}
		"unshackle":
			return {"role": "poker", "zone": "ladder", "y": to_head - 1.75, "verb": "unshackle", "n": 2, "t": 0.6}
		"adaptor_in":
			return {"role": "pump", "zone": "ladder", "y": to_head - 1.75, "verb": "pin the adaptor", "n": 4, "t": PIN_T}
		"boom_in":
			return {"role": "pump", "zone": "ladder", "y": to_head - 1.75, "verb": "pin the boom", "n": 4, "t": PIN_T}
		"check":
			return {"role": "boom", "zone": "any", "at": _remote_at(), "verb": "hold: mobilisation check on the remote", "n": 1, "t": 0.0}
		"lift":
			# (the bottom dogger's on the slab beside the opening, off the ladder, where the column's foot stops)
			return {"role": "line", "zone": "ladder", "y": _dog_y(), "verb": "", "n": 0, "t": 0.0}
		"boom_hook", "boom_off", "adaptor_hook", "adaptor_off", "hook_down", "adaptor_on", "boom_on":
			if not _radio_ok:
				return {"role": "screed", "zone": "deck", "at": _dog_spot(), "verb": "radio: " + String(RADIO[step][0]).to_lower(), "n": 1, "t": 0.0, "radio": true}
	return {}

func _go(s: String) -> void:
	if cab != null and (step in CRANE_STEPS or (step == "lift" and s != "lift")):
		# (the crane op's pay for the lift just done, graded: cab_rules.gd)
		CabRules.pay(game, cab, hook_pos + Vector3(0, 2.0, 0), _cab_late, 0, gauge.notes())
	_cab_late = 0.0
	_cab_since = -9.0
	step = s
	step_t = 0.0
	_radio_ok = false
	prog = 0.0
	count = 0
	var j := job()
	var who := ""
	if j.has("role"):
		var p = game.crew.crew.get(j["role"])
		if p != null:
			who = " · " + p.char_name
	var say := {
		"park": "Fold the boom on the remote", "harness": "Top rigger: harness on, onto the boom", "harness2": "Top rigger: harness on, onto the boom",
		"boom_hook": "Top dogger: hook on the boom, crane takes the weight",
		"boom_pins": "Crane's got the weight: boom pins out, harnessed on the boom", "boom_off": "Top dogger: boom's free, take it up",
		"adaptor_hook": "Top dogger: hook on the adaptor's anchor points, crane takes the weight",
		"adaptor_pins": "Crane's got the adaptor: pins out", "adaptor_off": "Top dogger: call the adaptor off", "hook_down": "Top dogger: hook down to the lugs",
		"shackle": "Shackle the lugs", "wedges_out": "Wedges out", "feet_in": "Feet in off the pads",
		"lift": "Lift %d of %d: bottom dogger, on the slab by the opening, radio it to the mark" % [lift_i + 1, PIPES], "send_pipe": "Pipe up the rope",
		"fit_pipe": "Pipe in under the column", "feet_out": "Feet out onto the pads", "wedges_in": "Wedges in",
		"unshackle": "Shackles off", "adaptor_on": "Top dogger: adaptor back on", "adaptor_in": "Pin the adaptor",
		"boom_on": "Top dogger: boom back on", "boom_in": "Pin the boom", "check": "Mobilisation check: unfold it and swing it"}
	if schwing:
		say.merge(SchwingClimb.TOAST, true)
	if jack:
		say.merge(JackClimb.toast(schwing), true)
		if s in JackClimb.CYCLE and s != "fit_pipe" and strokes > 0:
			say.erase(s)   # (round and round: the HUD and the phone say it, not a toast every stroke)
		if s == "extend":
			_ext0 = lifted
			jack_span = clampf(lift_target() - lifted, 0.02, JackClimb.STROKE)
	if say.has(s):
		game.hud.toast("Climb · %s%s" % [say[s], who if j.get("n", 0) > 0 or s in ["park", "check", "lift"] or s in CRANE_STEPS else ""], 2.2)
	if game._spire_shots != "" and s in ["boom_off", "wedges_out", "fit_pipe", "boom_on", "check"] and (s != "fit_pipe" or lift_i == 2):
		game.mast_shot = s if s != "boom_off" else ""
		_shot_next = "boom_off" if s == "boom_off" else ""
	if game.autotest:
		print("[autotest]   mast climb: %s (lifted %.2f of %.2f m) at %.0fs" % [s, lifted, rise, game.phase_t])
	# (the ladder catches whoever's climbing at the job's height)
	game.line.extra_stops = [j["y"]] if j.get("zone", "") == "ladder" else []
	match s:
		"boom_hook":
			# (John, 29 Nov: the crane takes the boom's weight before a pin comes out)
			_hook_on(game.head, game.head.global_position + Vector3(0, 2.4, 0))
		"boom_off":
			_fly_off(_boom_rest + Vector3(0, 2.4, 0))
		"adaptor_hook":
			# (John, 28 Dec: the crane takes the weight of anything before its pins come out: the adaptor
			# by the two anchor points inside its top, 23 Dec)
			_adaptor = game.spire_adaptor()
			_hook_on(_adaptor, _adaptor.global_position + Vector3(0, 1.4, 0))
		"adaptor_off":
			_fly_off(_adaptor_rest + Vector3(0, 1.4, 0))
		"hook_down":
			_way = [_lug_hook()]
		"adaptor_on":
			_fly_to(_adaptor, _adaptor.global_position + Vector3(0, 1.4, 0), _col_top() + Vector3(0, 1.4, 0))
		"boom_on":
			_fly_to(game.head, game.head.global_position + Vector3(0, 2.4, 0), _col_top() + Vector3(0, 0.62 + 2.4, 0))
		"lift":
			hoist = "up"
			_called = false
			pi.prep()
			var tiers := [0.16, 0.09, 0.05]
			_bot_err = randf_range(-1.0, 1.0) * float(tiers[clampi(game.score.bot_tier, 0, 2)])
		"send_pipe":
			pass

func _done_step() -> void:
	# (the column on its feet, still on the hook: the feet damp its swing, the wedges stop it. The
	# Schwing's wedges go in the top frame, then the bottom one)
	if step == "feet_out":
		_sway().damp(0.6)
	elif step == ("low_wedges_in" if schwing else "wedges_in"):
		_sway().stop()
	if jack and JackClimb.next(self):
		return
	if schwing:
		var nx := SchwingClimb.next(step, game.spire_free(game.k - 1))
		if nx != "":
			# (the wedges come out of both frames, and go back in both, before the mast's free or held)
			if step == "low_wedges_out" or (step == "wedges_out" and nx == "feet_in"):
				wedged = false
				_place_column()
			elif step == "low_wedges_in":
				wedged = true
				_place_column()
			_go(nx)
			return
	match step:
		"park": _go("harness")
		"harness": _go("boom_hook")
		"boom_hook": _go("boom_pins")
		"harness2": _go("boom_in")
		"boom_pins": _go("boom_off")
		"boom_off": _go("adaptor_hook")
		"adaptor_hook": _go("adaptor_pins")
		"adaptor_pins": _go("adaptor_off")
		"adaptor_off": _go("hook_down")
		"hook_down": _go("shackle")
		"shackle":
			_on_column = true
			_go("wedges_out")
		"wedges_out":
			wedged = false
			_place_column()
			_go("feet_in")
		"feet_in":
			feet = false
			_place_column()
			_go("lift")
		"lift":
			# (the pipe's waiting on the slab: it came up the rope while the boom came off)
			pi.begin()
			_go("fit_pipe")
		"send_pipe": _go("fit_pipe")
		"fit_pipe":
			if not pi.advance():
				# (the next part of this pipe: take, swing, lower, clamps, ladder)
				prog = 0.0
				count = 0
				step_t = 0.0
				var pj: Dictionary = pi.job()
				game.line.extra_stops = [pj["y"]] if pj.get("zone", "") == "ladder" else []
				return
			lift_i += 1
			game.line.rebuild_riser()
			game.sfx.hit("clank")
			game.pop("PIPE %d IN" % lift_i, Vector3(LineScript.RISER.x, foot0 + lifted, LineScript.RISER.z) + Vector3(0, 1.2, 0.6), Color("7cd992"))
			if jack:
				_go("pins_in")
			elif lift_i < PIPES:
				_go("lift")
			else:
				lifted = rise
				feet = true
				_place_column()
				# (set down at its new height, but hanging on the hook till it's wedged: it swings)
				_sway().start()
				_go("frames" if schwing else "feet_out")
		"feet_out": _go("wedges_in")
		"wedges_in":
			wedged = true
			_place_column()
			_go("unshackle")
		"unshackle":
			_on_column = false
			_way = [hook_pos + Vector3(0, 4.0, 0)]
			_go("adaptor_on")
		"adaptor_on": _go("adaptor_in")
		"adaptor_in":
			_load = null
			_way = [hook_pos + Vector3(0, 2.0, 0)]
			game.spire_adaptor_home(_adaptor)
			_adaptor = null
			_go("boom_on")
		"boom_on": _go("harness2")
		"boom_in":
			game.head.position = Vector3(game.head.position.x, to_head, game.head.position.z)
			_load = null
			_way = [hook_pos + Vector3(0, 6.0, 0)]
			game.climb.park_stage = ""
			_go("check")
		"check":
			_finish()

## Where the power pack's switched on and off: the top dogger's spot on the deck.
func power_spot() -> Vector3:
	return _dog_spot()

func _finish() -> void:
	_sway().stop()
	if tags != null:
		tags.update(0.0, null, Vector3.ZERO, Callable(self, "_on_deck"))
	active = false
	if jacks != null:
		jacks.clear()
		jacks = null
	pi.end_day()
	for role in ["line", "screed"]:
		var dp = game.crew.crew.get(role)
		if dp != null:
			pi.step_on(dp)
	if cab != null:
		leave_cab()
	step = ""
	game.line.extra_stops = []
	game.climb.borrow = _saved_borrow
	for s in _slings:
		s.visible = false
	_rope.visible = false
	_mark.visible = false
	_tag.visible = false
	for p in _who:
		if is_instance_valid(_who[p]):
			_who[p].queue_free()
	_who = {}
	game.climb.park_slew = 0.0
	game.climb.park_fold = 0.0
	game.line.rebuild_riser()
	_draw_riser()
	game.hud.toast("Column's up %.0f m, wedged and the boom's tested. Back to pouring." % rise, 2.5)
	game.score.award(game.crew.crew.get("pump"), 30, "Climb day")
	finished.emit()

# ------------------------------------------------------------------ every frame

func update(delta: float) -> void:
	if not active:
		return
	step_t += delta
	game.impact.hanging("mast_climb", _load, Vector2(2.4, 2.4))
	_sway().update(delta, step in WEDGES)
	if tags == null:
		tags = TagMates.new(game, self, "deck")
	tags.update(delta, _load if _hanging() else null, _way_end(), Callable(self, "_on_deck"), _way.is_empty())
	# (a test run only: a phone's person is `ai` too, and their hands are their own)
	if game.autotest and OS.get_cmdline_user_args().has("--nophones") and cab != null and is_instance_valid(cab) and cab.ai:
		cab_ai(cab)
	_cab_ride()
	if _shot_next != "" and step_t > 8.0:
		game.mast_shot = _shot_next
		_shot_next = ""
	match step:
		"park":
			if game.climb.park_stage == "done":
				_done_step()
		"check":
			# (the day's end waits while the person in the cab parks the crane for the wind)
			if prog >= 1.0 and not (cab != null and not park.parked()):
				_done_step()
		"boom_hook", "boom_off", "adaptor_hook", "adaptor_off", "hook_down", "adaptor_on", "boom_on":
			if _radio_ok and _way.is_empty():
				if step in ["boom_off", "adaptor_off"]:
					# (set down: off the hook)
					if _load != null and is_instance_valid(_load):
						game.impact.thud(_load.global_position, 0.6)
						game.impact.punch(_load, 0.08)
					_load = null
					_way = [hook_pos + Vector3(0, 3.0, 0)]
					game.sfx.hit("thunk")
				_done_step()
		"extend":
			lifted = _ext0 + jack_span * clampf(prog, 0.0, 1.0)
			_ext = lifted - _ext0
			_place_column()
		"retract":
			_ext = jack_span * (1.0 - clampf(prog, 0.0, 1.0))
		"lift":
			_lift(delta)
			if game.autotest and fmod(step_t, 5.0) < delta:
				print("[autotest]     lift %d: %s lifted %.2f target %.2f t %.0f" % [lift_i, hoist, lifted, rise * float(lift_i + 1) / float(PIPES), step_t])
	pi.update(delta)
	if jack:
		# (the boom rides up on top, folded; the cylinders stand on the bottom frame)
		game.head.position.y = from_head + lifted
		if jacks != null:
			var m := SpireSite.mast_xz()
			jacks.pose(Vector3(m.x, jack_base + 0.16, m.y), _ext)
	_draw(delta)

## The column going up on the hook: the bottom dogger's radio call stops it (a moment later), short or long of
## the mark they inch it with held calls.
func _lift(delta: float) -> void:
	var target := lift_target()
	var dog = game.crew.crew.get("line")
	var drive := 1.0
	if cab != null:
		# (the cab's hoist: X takes it up, A lets it down; the dogger's calls say which)
		drive = 1.0 if cab.alt_held() else 0.0
		if hoist == "creep_down":
			drive = 1.0 if cab.action_held() else 0.0
		if hoist == "stopping" and not cab.alt_held():
			_stop_in = 0.0
		_cab_seen(drive > 0.0 or hoist == "held")
	pi.watch(delta, hoist == "up" and drive > 0.0 and lifted < target - 0.25, drive > 0.0 and hoist in ["up", "creep_up", "stopping"])
	if pi.hold_t > 0.0 and hoist in ["up", "creep_up"]:
		drive = 0.0   # (all stop: the column's fouling the slab edge)
	if hoist == "up" and lifted - rise * float(lift_i) / float(PIPES) < 0.02 and not _dog_there():
		# (the crane doesn't take the weight till the bottom dogger's at the foot to call it)
		drive = 0.0
	match hoist:
		"up":
			lifted += HOIST_V * delta * drive
			if lifted > target + NO_CALL:
				hoist = "held"
				game.hud.toast("No call: the driver's stopped it himself, well past the mark", 2.0)
				game.sfx.hit("clank")
		"stopping":
			lifted += HOIST_V * delta * (1.0 if cab == null or cab.alt_held() else 0.0)
			_stop_in -= delta if cab == null else 0.0
			if _stop_in <= 0.0:
				hoist = "held"
				var err := lifted - target
				if absf(err) <= STOP_TOL:
					game.pop("ON THE MARK", _mark.global_position + Vector3(0, 0.5, 0), Color("7cd992"))
					if dog != null:
						game.score.award(dog, 15, "Dogging")
				else:
					game.pop("%d mm %s" % [int(round(absf(err) * 1000.0 / 10.0)) * 10, "short" if err < 0.0 else "over"], _mark.global_position + Vector3(0, 0.5, 0), Color("ff8a1f"))
		"creep_up":
			lifted += CREEP_V * delta * drive
		"creep_down":
			lifted -= CREEP_V * delta * drive
	lifted = clampf(lifted, 0.0, rise + NO_CALL)
	hook_pos = _lug_hook()
	_place_column()
	if hoist == "held" and absf(lifted - target) <= STOP_TOL and step_t > 0.3:
		_done_step()

## Where the column stops for this lift: a pipe length up, and a little over so the pipe swings in.
func lift_target() -> float:
	return rise * float(lift_i + 1) / float(PIPES) + PipeInstall.CLEAR

## Where the bottom dogger stands for this lift: on the slab beside the opening nearest the gap, off
## the ladder (John, 30 Nov), looking in at the column's foot and the rigger fitting the pipe.
func _dog_y() -> float:
	return pi.slab_y()

func _dog_there() -> bool:
	for role in ["line", "screed"]:
		var p = game.crew.crew.get(role)
		if p != null and p != cab and p.zone == "ladder" and p.get_meta("on_slab", false) and absf(p.position.y - _dog_y()) < 0.3 and (role == "line" or _absent.has("line")):
			return true
	return false

## The dogman: off the ladder onto the slab at their spot (true while they're stood there).
func _dog_slab(p, delta: float) -> bool:
	if pi.on_slab(p, pi.dog_spot(), delta):
		return true
	game.line._ladder(p, delta)
	return false

## The column's down on the pipe (pipe_install.gd): on to the clamps.
func lower_done() -> void:
	_done_step()

## "Up 120 mm": how far the crane has to move, called in millimetres to the nearest ten.
func _mm(err: float) -> String:
	return "%s %d mm" % ["UP" if err < 0.0 else "DOWN", int(round(absf(err) * 100.0)) * 10]

var _dog_said := ""

## The bottom dogger's radio calls, from beside the opening rigger at the column's foot (a bot: bot()).
## The crane op can't see the column's foot down here: he goes on what the dogger says.
func _dog(p, delta: float) -> void:
	var target := lift_target()
	var err := lifted - target
	match hoist:
		"up":
			p.cue("action", "radio: ALL STOP", clampf(lifted / maxf(target, 0.01), 0.0, 1.0), absf(err) < 0.5)
			# (on the phone's radio pad: two quick taps, "STOP, STOP". Plain A still works)
			var pad := CabHands.on_pad(p)
			if pad:
				CabHands.ask_radio(p, "ALL STOP", maxf(0.0, -err) * 1000.0)
			if p.action_pressed() or (pad and CabHands.stop_stop(p)):
				hoist = "stopping"
				_stop_in = OP_DELAY
				game.sfx.hit("tink")
				game.hud.toast("Radio · %s: \"All stop\" · Crane: \"Stopping\"" % p.char_name, 1.4)
		"held", "creep_up", "creep_down":
			if absf(err) > STOP_TOL:
				var up := err < 0.0
				p.cue("action", "hold: radio %s" % _mm(err), -1.0, true)
				# (the phone: TALK held on HOIST UP or LOWER; letting go, or STOP STOP, stops it)
				var pad := CabHands.on_pad(p)
				if pad:
					CabHands.ask_radio(p, "UP SLOW" if up else "DOWN SLOW", absf(err) * 1000.0)
				var stopped := pad and CabHands.stop_stop(p)
				if (p.action_held() or (pad and CabHands.says(p, "HOIST UP" if up else "LOWER"))) and not stopped:
					hoist = "creep_up" if up else "creep_down"
					if _dog_said != hoist + str(lift_i):
						_dog_said = hoist + str(lift_i)
						game.hud.toast("Radio · %s: \"%s, slow\"" % [p.char_name, _mm(err).substr(0, 1) + _mm(err).substr(1).to_lower()], 1.4)
				else:
					hoist = "held"
			else:
				hoist = "held"

## A hand job's going (any player at the spot with A held): true when it's done.
func handle_player(p, delta: float) -> bool:
	if not active:
		return false
	if p == cab:
		_cab_cues(p)
		return true
	# (nothing of theirs on: a tag line on the boom or adaptor that's flying, if they go to one)
	if tags != null and tags.handle(p, delta, _has_job(p)):
		return true
	var is_dog: bool = p == game.crew.crew.get("line") or (p.bot and p.role == "screed" and _absent.has("line"))
	if p.get_meta("on_slab", false) and not step in ["lift", "fit_pipe"]:
		pi.step_on(p)   # (the day at the opening is done: back onto the ladder)
	if step == "lift" and not is_dog and (pi.stage in ["take", "seal"] or (pi.stage == "swing" and p.role == "hose")) and (pi.stage == "swing" or _may(p, pi.job())) and p.zone == "ladder" and absf(p.position.y - pi.slab_y()) < 1.2:
		# (the rigger gets the next pipe ready while the column goes up: carried to the opening's edge,
		# then its seal ring seated on the top end. Not waiting: blind critics, 3 Dec)
		if pi.on_slab(p, pi.rig_spot(), delta) and p.get_meta("on_slab", false):
			if pi.stage == "swing":
				if pi.snagging():
					p.cue("action", "TAP: radio ALL STOP, it's fouling the edge!", 1.0 - pi.snag_t / pi.SNAG_WIN, true)
				else:
					p.cue("action", "watch it clear the slab edge: tap all stop if it fouls", -1.0)
				if p.action_pressed():
					pi.call_stop(p)
			elif pi.stage == "take":
				p.cue("action", "tap: pick up pipe %d, ready at the opening" % (lift_i + 1), -1.0, true)
				if p.action_pressed():
					pi.take(p)
					game.score.award(p, 5, "Climb day")
			else:
				# (pressed down onto the pipe's top: Motion PUSH, or hold A)
				p.cue("action", Motion.prompt(p, "seat the seal ring on the pipe's top"), pi.seal_k, true)
				if Motion.held(p, Motion.PUSH):
					if pi.seal(delta / 0.8):
						game.sfx.hit("tink")
						game.score.award(p, 5, "Climb day")
			return true
	if step == "fit_pipe" and not is_dog and p.role == "hose" and pi.stage == "lower" and not pi.hands_clear and p.get_meta("on_slab", false):
		# (stepped back off the pipe: the rigger tells the dogman it's clear to come down)
		p.cue("action", "tap: step back, radio HANDS CLEAR", -1.0, true)
		if p.action_pressed():
			pi.call_clear(p)
		return true
	if is_dog and (step == "lift" or (step == "fit_pipe" and pi.stage == "lower")):
		if not _at(p, job()):
			return false
		if _dog_slab(p, delta):
			if step == "lift":
				_dog(p, delta)
			else:
				pi.lower(p, delta)
		else:
			p.cue("action", "step off onto the slab: let go of the stick", -1.0)
		return true
	var j := job()
	if is_dog and step == "fit_pipe" and String(j.get("role", "")) == "hose" and not _absent.has("hose"):
		# (the pipe is the rigger's: the dogman stays on their own spot and watches. They used to walk onto
		# the rigger's spot for every step, because any bot may take any job. John, 4 Dec)
		if pi.on_slab(p, pi.dog_spot(), delta):
			p.cue("action", "watch the rigger: you call it down next", -1.0)
			return true
		return false
	var my_turn: bool = not j.is_empty() and _may(p, j) and int(j.get("n", 0)) > 0
	if not my_turn and p.get_meta("on_slab", false):
		# (stood on the slab while the other one works: the stick takes them back onto the ladder)
		if pi.idle_on_slab(p, delta):
			if is_dog:
				p.cue("action", "watch the rigger: you call it down next", -1.0)
			else:
				p.cue("action", "the dogman's calling the crane", -1.0)
			return true
	if not j.is_empty() and not _may(p, j):
		return false
	if j.get("radio", false):
		if not _at(p, j):
			return false
		p.cue("action", j["verb"], -1.0, true)
		if p.action_pressed() or _pad_call(p):
			_call_lift(p)
		return true
	if j.is_empty() or (int(j.get("n", 0)) <= 0 and not (step in ["park", "check"])):
		return false
	if not _at(p, j):
		return false
	var at_ladder: bool = p.zone == "ladder"
	if at_ladder and step == "fit_pipe":
		# (the rigger works from the slab, off the ladder, where the pipes are)
		if not pi.on_slab(p, pi.rig_spot(), delta):
			game.line._ladder(p, delta)
			if absf(p.position.y - float(j["y"])) <= 1.0:
				p.cue("action", "step off onto the slab: let go of the stick", -1.0)
				return true
		elif not p.get_meta("on_slab", false):
			return true
	elif at_ladder:
		game.line._ladder(p, delta)
		# (anywhere within reach of the job on the ladder will do: it used to want the exact rung, and
		# the button did nothing a hand's breadth off it)
		if absf(p.position.y - float(j["y"])) > 1.0:
			p.cue("action", "a rung %s" % ("up" if float(j["y"]) > p.position.y else "down"), -1.0)
			# (and the button does it: it used to only say so, and a phone pressing A stood there for good)
			if p.action_pressed():
				p.position.y = float(j["y"])
			return true
	match step:
		"park":
			p.cue("action", j["verb"], (game.climb.park_slew + game.climb.park_fold) * 0.5, true)
			if p.action_held():
				game.climb._park_step(delta, true, true)
			return true
		"check":
			p.cue("action", j["verb"], prog, true)
			if p.action_held():
				prog = minf(1.0, prog + delta / 3.0)
				game.climb.park_fold = 1.0 - clampf(prog * 2.0, 0.0, 1.0)
				game.climb.park_slew = 1.0 - clampf(prog * 2.0 - 1.0, 0.0, 1.0)
			return true
		"fit_pipe":
			var w: String = pi.waiting()
			if w != "":
				p.cue("action", w, -1.0)
				return true
	var n: int = j["n"]
	var verb: String = j["verb"]
	if n > 1:
		verb = "%s %d/%d" % [verb, count + 1, n]
	var mk := Motion.kind_for(String(j["verb"]))
	var shown: String = Motion.prompt(p, verb)
	if step in WEDGES and _sway().on:
		# (in words, so it reads on the TV and isn't colour only: "swinging, wait" in place of the
		# job's words while it swings, the phone's pad and hint kept. Short, so the pill stays clear
		# of the step list)
		_sway().at_wedges(step)
		if not _sway().steady():
			shown = "swinging, wait" + shown.substr(verb.length())
	p.cue("action", shown, prog, true)
	if mk == Motion.STRIKE and not p.bot:
		p.gold(Motion.ring_closed(p))
	var got: float = Motion.work(p, mk, delta, float(j["t"])) if mk != "" else (delta / maxf(0.05, float(j["t"])) if p.action_held() else 0.0)
	if got > 0.0:
		prog += got
		if step == "fit_pipe" and pi.stage == "swing":
			pi.set_swing(prog)
		p.pose_arms(Vector3(-1.2 + 0.6 * sin(step_t * 14.0), 0, -0.3), Vector3(-1.2 - 0.6 * sin(step_t * 14.0), 0, 0.3))
		if prog >= 1.0:
			prog = 0.0
			if step in WEDGES and not _sway().tap():
				# (the column's still swinging: the wedge bounces back out, and wants another blow once
				# it's steady. No count and no pay for it: John, 2 Jan)
				_wedge_miss(p)
				return true
			count += 1
			game.sfx.hit("thunk" if step.ends_with("pins") or step.ends_with("_in") else "clank")
			# (each pin or bolt driven: the hammer's sparks at the hands)
			if p.get("hand_r") != null and (p.hand_r as Node3D).is_inside_tree():
				game.impact.sparks((p.hand_r as Node3D).global_position, Vector3.UP, 5)
			if count >= n:
				_jobs_done[step] = p
				game.score.award(p, 5 * n, "Climb day")
				_done_step()
	return true

func _sway():
	if sway == null:
		sway = ColSway.new(game)
	return sway

## A wedge blow while the column's swinging: it rings off and drops back, a knock on the column.
func _wedge_miss(p) -> void:
	game.sfx.hit("clang")
	_sway().miss_pop(p.global_position + Vector3(0, 2.2, 0))
	if game.autotest:
		print("[autotest]   mast climb: %s blow by %s bounced out, column swinging %.0f mm" % [step, p.char_name, _sway().amp * 1000.0])

## The top dogger's call on the radio, and the crane op's answer: the lift goes.
## The top dogger's call on the phone's radio pad (TALK + the call; the weight wheel for "take the
## weight"). False off the pad: plain A does it.
const PAD_CALL := {"boom_hook": ["Hook on the boom, take the weight", ""], "boom_off": ["Take the boom up", "HOIST UP"],
	"adaptor_hook": ["Hook on the adaptor, take the weight", ""], "adaptor_off": ["Adaptor's free, take it up", "HOIST UP"], "hook_down": ["Hook down to the lugs", "LOWER"],
	"adaptor_on": ["Bring the adaptor back in", "TROLLEY IN"], "boom_on": ["Bring the boom back in", "TROLLEY IN"]}
func _pad_call(p) -> bool:
	if not CabHands.on_pad(p) or not PAD_CALL.has(step):
		return false
	var c: Array = PAD_CALL[step]
	if c[1] == "":
		var t := snappedf(CabGauge.ADAPTOR_T if step == "adaptor_hook" else CabGauge.boom_t(game.schwing_kit()), 0.5)   # (the wheel goes in half tonnes)
		CabHands.ask_radio(p, c[0], INF, t)
		return CabHands.says_weight(p, t)
	CabHands.ask_radio(p, c[0])
	return CabHands.says(p, c[1])

func _call_lift(p) -> void:
	_radio_ok = true
	_jobs_done[step] = p
	var r: Array = RADIO.get(step, ["Take it up", "Coming up"])
	game.sfx.say(r[0])
	game.sfx.say(r[1], game.sfx.radio.length(r[0]) + 0.35)
	game.hud.toast("Radio · %s: \"%s\" · Crane: \"%s\"" % [p.char_name, r[0], r[1]], 2.0)
	game.score.award(p, 5, "Climb day")

## May this person do the job? It's theirs, or a trade-mate's (a rigger can do another rigger's pins,
## a dogger the other dogger's call): never another trade's. The boom op, a pumpy, doesn't pull pins.
## (A bot that's standing in for someone who's away does what it's sent to.)
func _may(p, j: Dictionary) -> bool:
	if p.bot:
		return true
	var role := String(j.get("role", ""))
	return p.role == role or Trades.climb_trade(p.role, "spire") == Trades.climb_trade(role, "spire")

## Where the boom op is, with the remote (for the tag over the job).
func _remote_at() -> Vector3:
	var p = game.crew.crew.get("boom")
	return p.position if p != null else _boom_spot()

## Parked for the climb, the boom lies along the FRONT of the jump form, pointing west: never over it
## or into it. And it only ever swings round the Ann St side to get there, the long way if it has to.
const PARK_TO := -PI
var parking := false
func park_yaw(from: float, s: float) -> float:
	if not active and s <= 0.001:
		parking = false
	var f := wrapf(from, -PI, PI)
	if f > PI - 0.3:
		f -= TAU          # (already near enough west: straight there)
	return lerpf(f, PARK_TO, s)

func _at(p, j: Dictionary) -> bool:
	match String(j["zone"]):
		"ladder":
			return p.zone == "ladder" and absf(p.position.y - float(j["y"])) < 1.2
		"any":
			# (the boom's remote works from wherever they stand, on the ground or the deck)
			return p.zone in ["deck", "ground"]
		_:
			var at: Vector3 = j["at"]
			return p.zone == j["zone"] and Vector2(p.position.x - at.x, p.position.z - at.z).length() < REACH

# ------------------------------------------------------------------ bots

## A crew bot's part in the climb day. True: it's been told what to do (bots.gd leaves it alone).
func bot(p, role: String, delta: float) -> bool:
	if not active:
		return false
	# (dev: a step that's hung, and where everyone is)
	if game.autotest and step_t > 60.0 and fmod(step_t, 30.0) < delta:
		print("[autotest]     mast step %s hung %.0fs: job %s | %s %s zone %s at %s busy '%s'" % [step, step_t, str(job()), role, p.char_name, p.zone, str(p.position), p.busy])
	var b = game.bots
	if p == cab:
		return true   # (up in the crane cab)
	# (a free bot on a tag line while the load's flying; off it again when it's set down)
	if tags != null and (p.busy == "" or p.busy in TagMates.KEYS) and tags.bot(p, b, _has_job(p) or _way.is_empty()):
		return true
	var j := job()
	# (a job that's a person's, and they haven't got to it: after a while a bot steps in for them)
	if not j.is_empty() and j.get("role", "") != role and step_t > (6.0 if _absent.has(j.get("role", "")) else HELP_T):
		var owner = game.crew.crew.get(j["role"])
		var back := {"pump": "poker", "poker": "pump", "hose": "pump", "line": "screed", "screed": "line", "boom": "screed"}
		if owner != null and not owner.bot and (not owner.covering or owner == cab) and back.get(j["role"], "") == role:
			_absent[j["role"]] = true
			j["role"] = role
			if step == "lift" or (step == "fit_pipe" and pi.stage == "lower"):
				role = "line"
	if role == "line" and (step == "lift" or (step == "fit_pipe" and pi.stage == "lower")):
		# (up the ladder to the column's foot, beside the opening rigger)
		if p.zone != "ladder":
			if b.walk(p, b._deck("ladder") if p.zone == "deck" else b._gnd("ladder_g"), 0.5):
				p.ai_action = b._tap()
			return true
		if not p.get_meta("on_slab", false) and not b._ladder_to(p, _dog_y(), false):
			return true
		if step == "fit_pipe":
			pi.bot_lower(p)
			return true
		var target := lift_target()
		var err := lifted - target
		var prev: bool = p._ai_prev["action"]
		match hoist:
			"up":
				p.ai_action = not prev and lifted >= target - HOIST_V * OP_DELAY + _bot_err
			"held", "creep_up", "creep_down":
				p.ai_action = absf(err) > STOP_TOL * 0.5
		return true
	if j.is_empty() or j.get("role", "") != role or (int(j.get("n", 0)) <= 0 and not (step in ["park", "check"])):
		# (nothing for them right now: off the ladder, out of the way; up top, the pump operator waits
		# on the platform while the crane's at work)
		if p.zone == "ladder" and role in ["pump", "poker"] and step in CRANE_STEPS:
			return true
		if jack and p.zone == "ladder" and role in ["pump", "poker", "line"] and step in JackClimb.CYCLE:
			# (the jacking crew stay on the ladder at the frame between their strokes: they used to climb back
			# to the deck after every pin and down again, and a person waited on that. Clip review, 30 Dec)
			return true
		if role == "hose" and step == "fit_pipe" and pi.stage == "lower" and not pi.hands_clear and p.get_meta("on_slab", false):
			p.ai_action = b._tap()
			return true
		if role == "hose" and step == "lift" and pi.stage in ["take", "seal", "swing"] and p.get_meta("on_slab", false):
			# (the next pipe up off the slab and its seal ring seated, while the column climbs; then
			# watching the edge, and not always quick enough on the call)
			if pi.stage == "swing":
				p.ai_action = pi.snagging() and pi.snag_t >= pi.bot_react and not p._ai_prev["action"]
			else:
				p.ai_action = b._tap() if pi.stage == "take" else true
			return true
		if role in ["line", "hose"] and step in ["lift", "fit_pipe"] and (p.zone == "ladder" or p.zone == "deck"):
			# (the dogman and the rigger stay on the work slab between lifts: they used to climb to the
			# deck and back down every lift, and the camera went with them. Critics, 3 Dec)
			if p.get_meta("on_slab", false):
				return true
			if p.zone == "deck":
				if b.walk(p, b._deck("ladder"), 0.5):
					p.ai_action = b._tap()
				return true
			b._ladder_to(p, pi.slab_y(), false)
			return true
		elif p.zone == "ladder":
			b._ladder_to(p, game.work_y if game.work_y > p.position.y - 6.0 else 0.0, true)
		elif role in ["pump", "poker", "hose"] and p.zone == "deck":
			b.walk(p, _deck_wait(role), 0.6)
		elif role == "line":
			b.go(p, "ground", _haul_spot() + Vector3(0, 0, 1.2), 0.6)
		elif role == "screed":
			b.go(p, "deck", _dog_spot(), 0.6)
		elif role == "boom":
			# (nothing for the boom op up the tower: they wait on the ground with the remote)
			b.go(p, "ground", _haul_spot() + Vector3(1.6, 0, 1.6), 0.6)
		else:
			b.go(p, "deck", _deck_wait(role), 0.6)
		return true
	match String(j["zone"]):
		"ladder":
			if p.zone == "ladder":
				var y: float = j["y"]
				# (a beat to hear the last call and reach for the pin: stood right at the frame, the strokes went
				# by quicker than anyone could)
				if b._ladder_to(p, y, false) and not (jack and step in JackClimb.CYCLE and step_t < 0.9):
					# (on the wedges it mostly waits for the column to steady; now and then it rushes a blow)
					p.ai_action = not (step in WEDGES) or _sway().bot_go()
			else:
				# (onto the ladder from wherever they are: the deck's top, or its foot on the street)
				var via: Vector3 = b._deck("ladder") if p.zone == "deck" else b._gnd("ladder_g")
				if b.walk(p, via, 0.5):
					p.ai_action = b._tap()
		"any":
			if p.zone in ["deck", "ground"]:
				p.ai_action = true
			else:
				b._ladder_to(p, game.work_y if game.work_y > p.position.y - 6.0 else 0.0, true)
		_:
			if b.go(p, j["zone"], j["at"], 0.45):
				# (a radio call's one press, a beat after they're there)
				p.ai_action = b._tap() if j.get("radio", false) else true
	return true

# ------------------------------------------------------------------ the crane

## climb.gd's crane, while it's ours: true every frame (it has the hook).
## A gust over the limit with a load flying: the crane holds it where it is till the gust eases
## (cab_rules.gd; Riverlight's crane always did). True while it's holding.
var _wind_t := 0.0
var _wind_cool := 0.0
func _wind_hold(delta: float) -> bool:
	_wind_cool = maxf(0.0, _wind_cool - delta)
	if cab != null:
		# (a person in the cab hears the wind alarm and decides for themselves: John, 7 Dec)
		gauge.wind(game, cab, CabRules.gusting(game))
		_wind_t = 0.0
		return false
	if _wind_t <= 0.0:
		if _load == null or _wind_cool > 0.0 or not CabRules.gusting(game):
			return false
		_cab_call = "DOG EVERYTHING"
		_cab_since = step_t
		game.sfx.hit("radio")
		game.hud.toast("Radio · \"Dog everything\": gusting %d km/h, the crane's holding the load" % int(game.climb.wind_gust), 2.6)
		if game.autotest:
			print("[autotest]   wind hold on the crane at %d km/h (step %s)" % [int(game.climb.wind_gust), step])
	_wind_t += delta
	if _wind_t > CabRules.WIND_HOLD_MAX or (_wind_t > 3.0 and not CabRules.gusting(game)):
		_wind_t = 0.0
		_wind_cool = CabRules.WIND_COOL
		game.hud.toast("Gust's eased: carry on", 1.6)
		return false
	return true

func _crane(delta: float) -> bool:
	var c = game.climb
	# (the sling marker in the waypoints: the load comes on here)
	# (a lift waits on the top dogger's call)
	if step in CRANE_STEPS and not _radio_ok:
		c.trolley_xz = Vector2(hook_pos.x, hook_pos.z)
		c.cable_len = c.CRANE_H - hook_pos.y
		return true
	if cab != null and step == "check":
		# (the boom's back on and being tested: the person in the cab parks the crane for the wind)
		_cab_park(delta)
		c.trolley_xz = Vector2(hook_pos.x, hook_pos.z)
		c.cable_len = c.CRANE_H - hook_pos.y
		return true
	if not _way.is_empty() and _way[0] is Dictionary:
		var d: Dictionary = _way.pop_front()
		_load = d["sling"]
		_load_off = _load.global_position - hook_pos
		game.sfx.hit("clank")
		if cab != null and step in CRANE_STEPS:
			# (slung on: the dogger wants the weight taken before it leaves the ground. cab_gauge.gd)
			var far := _radius(hook_pos)
			for w in _way:
				if w is Vector3:
					far = maxf(far, _radius(w))
			gauge.start(CabGauge.boom_t(game.schwing_kit()) if _load == game.head else CabGauge.ADAPTOR_T, far)
			_cab_since = step_t
			game.sfx.hit("radio")
			game.hud.toast("Radio · Top dogger: \"Take up the slack\"", 1.6)
	if gauge.taking:
		if cab == null:
			gauge.taking = false
		else:
			var up: bool = _cab_hands()[2] > 0.1
			_cab_call = gauge.asking()
			_cab_mm = 0.0
			_cab_seen(gauge.working(up))
			gauge.take(game, cab, up, hook_pos, delta)
			c.trolley_xz = Vector2(hook_pos.x, hook_pos.z)
			c.cable_len = c.CRANE_H - hook_pos.y
			return true
	if not _way.is_empty() and _wind_hold(delta):
		c.trolley_xz = Vector2(hook_pos.x, hook_pos.z)
		c.cable_len = c.CRANE_H - hook_pos.y
		return true
	if not _way.is_empty():
		var to: Vector3 = _way[0]
		var dxz := Vector2(to.x - hook_pos.x, to.z - hook_pos.z)
		# (slower with the load turning free: nobody on its tag lines)
		var step_xz := dxz.limit_length(4.5 * delta * (tags.speed_k() if tags != null else 1.0))
		var dy := clampf(to.y - hook_pos.y, -3.5 * delta, 3.5 * delta)
		# (up before across, across before down)
		if to.y > hook_pos.y + 0.05 and dxz.length() > 0.2:
			step_xz = Vector2.ZERO
		elif to.y < hook_pos.y - 0.05 and dxz.length() > 0.2:
			dy = 0.0
		if cab != null and (step in CRANE_STEPS or step in PREP_STEPS):
			# (the person in the cab flies it, wherever they send it: _cab_fly)
			step_xz = Vector2.ZERO
			dy = 0.0
			if _cab_fly(to, delta):
				hook_pos = to
		elif cab != null:
			# (the person in the cab moves it: only on the call, and only while they hold it)
			var k := _cab_move(to, dxz, dy)
			step_xz *= k
			dy *= k
		hook_pos += Vector3(step_xz.x, dy, step_xz.y)
		if hook_pos.distance_to(to) < 0.05:
			hook_pos = to
			_way.pop_front()
	c.trolley_xz = Vector2(hook_pos.x, hook_pos.z)
	c.cable_len = c.CRANE_H - hook_pos.y
	if _load != null:
		_load.global_position = hook_pos + _load_off
	return true

## Up from where `load` is, over the jump form and the boom's column, and down to `to` (the hook's spot).
## Just the first half: the hook down to `load` at `pick`, slung on, and it holds the weight there.
func _hook_on(load: Node3D, pick: Vector3) -> void:
	var clear: float = maxf(game.spire_head_y(game.k), maxf(from_head, to_head)) + 5.0
	_way = [Vector3(pick.x, maxf(hook_pos.y, clear), pick.z), pick, {"sling": load}]

## The second half: what's already on the hook, up clear, across and down to `to`.
func _fly_off(to: Vector3) -> void:
	var clear: float = maxf(game.spire_head_y(game.k), maxf(from_head, to_head)) + 5.0
	_way = [Vector3(hook_pos.x, clear, hook_pos.z), Vector3(to.x, clear, to.z), to]

func _fly_to(load: Node3D, pick: Vector3, to: Vector3) -> void:
	var clear: float = maxf(game.spire_head_y(game.k), maxf(from_head, to_head)) + 5.0
	_way = [Vector3(pick.x, maxf(hook_pos.y, clear), pick.z), pick]
	# (once the hook's at `pick`, the load's slung on and comes with it)
	_way.append({"sling": load})
	_way.append(Vector3(pick.x, clear, pick.z))
	_way.append(Vector3(to.x, clear, to.z))
	_way.append(to)

func _draw(_delta: float) -> void:
	var att: Array = []
	if _load != null:
		var c := _load.global_position
		att = [c + Vector3(0.45, 0.3, 0.0), c + Vector3(-0.45, 0.3, 0.0)]
		if _load == game.head:
			att = [c + Vector3(0.7, 1.0, 0.0), c + Vector3(-0.7, 1.0, 0.0)]
	elif _on_column or step in ["shackle"]:
		var t := _col_top()
		att = [t + Vector3(0.16, 0.25, 0), t + Vector3(-0.16, 0.25, 0)]
	for i in 2:
		_slings[i].visible = att.size() == 2
		if att.size() == 2:
			F.stretch(_slings[i], hook_pos, att[i])
	# The pipe on the haul rope
	var rp: Node3D = pi.rope_pipe()
	_rope.visible = rp != null
	if rp != null:
		var top := Vector3(LineScript.HAUL.x, maxf(game.work_y + 3.0, rp.position.y + 2.0), LineScript.HAUL.z)
		F.stretch(_rope, top, rp.position + Vector3(0, pi.each() * 0.5, 0))
	_draw_riser()
	var ja := job_at()
	var j := job()
	var holder = game.crew.crew.get(j.get("role", "")) if not j.is_empty() else null
	# (once they're at it their own button says what to do: the tag would only sit on their name)
	_tag.visible = ja != Vector3.INF and not (holder != null and _at(holder, j))
	if _tag.visible and holder != null and not holder.bot and Vector2(holder.global_position.x - ja.x, holder.global_position.z - ja.z).length() < 4.0:
		_tag.visible = false   # (they're nearly there: their own "YOUR TURN" is enough, not two piled up)
	if _tag.visible:
		if holder != null and not holder.bot and _who.has(holder):
			# (a person's job: the step's words are already over their own head, "YOUR TURN ...".
			# Here it only marks the spot, so the same words aren't printed twice on top of each other)
			_tag.text = "HERE · %s" % who_text(String(j["role"])).get_slice(" · ", 0)
		else:
			_tag.text = "%s\n%s" % [String(j["verb"]).trim_prefix("hold: ").to_upper(), who_text(String(j["role"]))]
		_tag.position = ja + Vector3(0, 1.6 + 0.08 * sin(step_t * 3.0), 0)
	_draw_who(j)
	signal_fx.update(step_t)
	# (the op's ring: while the crane's theirs to fly, or to park)
	var ring_on: bool = cab != null and ((step in CRANE_STEPS and _radio_ok and not gauge.taking) or (step in PREP_STEPS and not _way.is_empty()) or (step == "check" and park.on()))
	ring.draw(ring_on, hook_pos, _cab_base(), _cab_call)
	# The dogman's mark: how far the column's foot is off the pipe length
	_mark.visible = step == "lift" or (step == "fit_pipe" and pi.stage == "lower")
	# (to the right of the line, clear of the dogman's helmet and the floor's labels)
	# (held still at the joint-to-be, not riding with the column's foot: riding, it ran through the
	# floor's own labels. Critics, round 3)
	var hang := LineScript.riser_at(pi.slab_y() + pi.each()) + Vector3(0.75, 1.1, 0.3)   # (above the floor label: round 4)
	if _mark.visible and step == "fit_pipe":
		var gp := lifted - rise * float(lift_i + 1) / float(PIPES)
		_mark.text = "GAP %d mm" % maxi(0, int(round(gp * 1000.0)))
		_mark.modulate = Color("7cd992") if gp <= PipeInstall.EASE else Color("ffc72c")
		_mark.position = hang
	elif _mark.visible:
		var target := lift_target()
		var togo := target - lifted
		_mark.text = ("ON THE MARK · %d mm CLEAR" % int(PipeInstall.CLEAR * 1000.0)) if absf(togo) <= STOP_TOL else _mm(-togo)
		_mark.modulate = Color("7cd992") if absf(togo) <= STOP_TOL else (Color("ffc72c") if togo > 0.0 else Color("ff5a4a"))
		_mark.position = hang

## The delivery line on a climb day. The line hangs from the column's foot and rides up with it, so each
## lift opens a one-pipe gap between the old riser's top on the work slab and the hanging line's bottom,
## and the pipe the rigger stands in closes it (pipe_install.gd). (line.gd's own riser from the foot up is hidden for the day; rebuild_riser puts it
## back, and that makes fresh nodes, so they're hidden again here every frame.)
var _stack: MeshInstance3D       # the fixed pipes under the column's foot, as many as are in
var _carried: MeshInstance3D     # the line on the column, from its foot to its head
var _joints: Array[Node3D] = []

func _draw_riser() -> void:
	if _stack == null:
		var red := F.color_mat(Color("c4281c"))
		_stack = MeshInstance3D.new()
		_carried = MeshInstance3D.new()
		for m in [_stack, _carried]:
			add_child(m)
			game.line._line(m, Vector3.ZERO, Vector3.UP, 0.16)
			m.material_override = red
		for i in PIPES + 1:
			# (a 2-bolt clamp at each joint: the mast line's own kind, John 2 Dec)
			var jn: Node3D = F.cylinder(0.24, 0.12, F.mat("steel"), Vector3.ZERO, 10)
			for sx in [-1.0, 1.0]:
				var bolt: Node3D = F.cylinder(0.025, 0.16, F.mat("navy"), Vector3(-0.28, 0.0, sx * 0.04), 6)
				jn.add_child(bolt)
			add_child(jn)
			_joints.append(jn)
	var cut := INF
	for s in game.line.sections:
		var hide: bool = active and maxf(s["a"].y, s["b"].y) > foot0 - 0.2
		(s["node"] as Node3D).visible = not hide
		if hide:
			cut = minf(cut, minf(s["a"].y, s["b"].y))
	for c in game.line.clamps:
		if active and c["pos"].y > foot0 - 0.2:
			(c["node"] as Node3D).visible = false
			if c.has("label"):
				(c["label"] as Node3D).visible = false   # (C32, C33 sat still while the line climbed past them)
	var on := active and cut < INF
	var each := rise / float(PIPES)
	var stack_top := foot0
	var foot := foot0 + lifted
	var hang := foot - each * lift_i
	pi.draw_fitted(on, hang, lift_i)
	_stack.visible = on and stack_top > cut + 0.05
	if _stack.visible:
		game.line._line(_stack, LineScript.riser_at(cut), LineScript.riser_at(stack_top), 0.16)
	_carried.visible = on
	if on:
		game.line._line(_carried, LineScript.riser_at(hang), LineScript.riser_at(maxf(foot + 1.0, game.riser_top_y())), 0.16)
	# (the old riser's top flange, and a joint at the bottom of the hanging line and each pipe in it)
	for i in _joints.size():
		_joints[i].visible = on and i <= lift_i + 1
		_joints[i].position = LineScript.riser_at(stack_top if i == 0 else hang + each * float(i - 1))

# ------------------------------------------------------------------ the crane cab

## A person takes the crane op's seat: their own job goes to a bot from their trade.
func take_cab(p) -> void:
	if p == null or p.bot:
		return
	cab = p
	_cab_idle = 0.0
	_cab_call = ""
	park.reset()
	_absent[p.role] = true
	if game.autotest:
		print("[autotest]   P%d (%s) takes the crane cab" % [p.index, p.role])
	game.hud.toast("P%d's in the crane cab. You can't see the load: go on the doggers' radio calls" % p.index, 3.0)

## The person in the cab isn't on the ground any more: their chibi's out of sight up in the cab, and
## their P tag and buttons ride on the crane's hook, which is what the camera's on and what they're
## driving. Back where they stood when they leave the cab.
var _cab_was: Array = []      # [position, zone] before they went up

func _cab_ride() -> void:
	if cab == null or not is_instance_valid(cab):
		return
	if _cab_was.is_empty():
		_cab_was = [cab.position, cab.zone]
	if cab.model != null:
		cab.model.visible = false
	cab.position = hook_pos + Vector3(0, 0.4, 0)

func _cab_down(p) -> void:
	if p != null and is_instance_valid(p):
		if p.model != null:
			p.model.visible = true
		if not _cab_was.is_empty():
			p.position = _cab_was[0]
			p.zone = _cab_was[1]
	_cab_was = []

## The cab's readout for the TV and the phone: load, radius, wind ("" with nobody in the cab).
func cab_readout() -> String:
	if cab == null or not active or not (step in CRANE_STEPS or step in PREP_STEPS or step == "lift" or (step == "check" and park.on())):
		return ""
	var base: Vector3 = game.climb.crane.global_position if game.climb.crane != null else Vector3.ZERO
	return gauge.read(game, _load != null, Vector2(hook_pos.x - base.x, hook_pos.z - base.z).length(), absf(_cab_mm))

## For the phone's crane pads: the numbers behind the readout.
func cab_pads() -> Dictionary:
	if cab == null or not active:
		return {}
	var d := {"move": "weight" if _cab_call == "TAKE THE WEIGHT" else "cab", "live": 1,
		"weight": snappedf(gauge.weight if gauge.taking else (gauge.load_t if _load != null else 0.0), 0.1),
		"wind": int(game.climb.wind_gust), "windMax": int(game.climb.WIND_STOP),
		"lm": snappedf(gauge.moment(_load != null, _radius(hook_pos)), 0.01), "dist": int(_cab_mm)}
	if gauge.taking and gauge.stage == 2:
		d["load"] = snappedf(gauge.weight / maxf(gauge.load_t, 0.01), 0.01)
	return d

func leave_cab() -> void:
	_cab_down(cab)
	if game.autotest and cab != null:
		print("[autotest]   P%d leaves the crane cab (step %s)" % [cab.index, step])
	if cab != null and is_instance_valid(cab):
		_absent.erase(cab.role)
	cab = null
	_cab_call = ""

## The call the op's on, from the waypoint the hook's heading for: [call, button].
func _cab_need(to: Vector3, dxz: Vector2, dy: float) -> Array:
	if absf(dy) > 0.0001 and (dxz.length() <= 0.2 or dy > 0.0):
		return ["HOIST UP", "alt"] if dy > 0.0 else ["LOWER, EASY", "action"]
	if dxz.length() > 0.001:
		# (left or right as the op sees it, facing out along the jib: anticlockwise from above is left)
		var base: Vector3 = game.climb.crane.global_position if game.climb.crane != null else Vector3.ZERO
		var a0 := atan2(-(hook_pos.z - base.z), hook_pos.x - base.x)
		var a1 := atan2(-(to.z - base.z), to.x - base.x)
		var turn := wrapf(a1 - a0, -PI, PI)
		if absf(turn) > 0.01:
			return ["SLEW LEFT", "left"] if turn > 0.0 else ["SLEW RIGHT", "right"]
		var r0 := Vector2(hook_pos.x - base.x, hook_pos.z - base.z).length()
		var r1 := Vector2(to.x - base.x, to.z - base.z).length()
		return ["TROLLEY OUT", "up"] if r1 > r0 else ["TROLLEY IN", "down"]
	return ["", ""]

func _radius(at: Vector3) -> float:
	var base: Vector3 = game.climb.crane.global_position if game.climb.crane != null else Vector3.ZERO
	return Vector2(at.x - base.x, at.z - base.z).length()

## The op's hands on the crane: [slew (+ right, as they see it), trolley (+ out), hoist (+ up), slowly].
## The phone's lever pads if they're on them (cab_hands.gd), or the stick, X and A.
func _cab_hands() -> Array:
	var lv := CabHands.levers(cab)
	if not lv.is_empty() and not (game.autotest and OS.get_cmdline_user_args().has("--nophones")):
		return lv
	var m: Vector2 = cab.move_input()
	var vert: float = (1.0 if cab.alt_held() else 0.0) - (1.0 if cab.action_held() else 0.0)
	if game.autotest and OS.get_cmdline_user_args().has("--nophones"):
		# (a test run's stand-in pushes as the op sits: cab_ai)
		return [m.x if absf(m.x) > 0.3 else 0.0, -m.y if absf(m.y) > 0.3 else 0.0, vert, cab.slow_held()]
	# The ring under the hook, the same as Riverlight's cab (John, 7 Dec): push the stick toward a
	# call's arrow, as it looks on the TV, and the crane goes that way
	var k: String = ring.pick(m, hook_pos, _cab_base())
	return [(1.0 if k == "SLEW RIGHT" else 0.0) - (1.0 if k == "SLEW LEFT" else 0.0),
		(1.0 if k == "TROLLEY OUT" else 0.0) - (1.0 if k == "TROLLEY IN" else 0.0), vert, cab.slow_held()]

func _cab_base() -> Vector3:
	return game.climb.crane.global_position if game.climb.crane != null else Vector3.ZERO

## For the op's phone: [the arrow, what to do] for a slew or trolley call, the way that call's
## arrow lies on the ring as the TV shows it ([] for the rest: cab_signal's own).
func cab_how(call: String) -> Array:
	var g: String = ring.glyph(call, hook_pos, _cab_base())
	return [g, "Stick this way"] if g != "" else []

## How fast a move goes for how far it's got to its mark (`e`, signed) and the way it's sent.
func _ease(e: float, sent: float, tol: float) -> float:
	if absf(e) <= tol:
		return 0.12
	return clampf(absf(e) / 2.0, 0.12, 1.0) if signf(e) == signf(sent) else 1.0

const TOL_XZ := 0.35   # m: this near on the slew or the trolley and that move's done
const TOL_Y := 0.25

## The person in the cab flies the hook to `to`, one call at a time, and the crane goes wherever
## they send it (John, 7 Dec: "crane should have freedom of movement"): the wrong way too, two
## moves at once if they like. Each move ends on the dogger's "all stop". True once it's there.
func _cab_fly(to: Vector3, delta: float) -> bool:
	if not _radio_ok and not step in PREP_STEPS:
		return false
	var c = game.climb
	var base: Vector3 = c.crane.global_position if c.crane != null else Vector3.ZERO
	var rel := Vector2(hook_pos.x - base.x, hook_pos.z - base.z)
	var r := maxf(rel.length(), 0.5)
	var out := rel / r
	var right := Vector2(-out.y, out.x)
	var trel := Vector2(to.x - base.x, to.z - base.z)
	# How far each move's got to go (m): the slew along its arc, the trolley, the hoist
	var turn := wrapf(atan2(-trel.y, trel.x) - atan2(-rel.y, rel.x), -PI, PI)
	var e_slew := -turn * r            # (+ = to the right)
	var e_trol := trel.length() - r    # (+ = out)
	var e_y := to.y - hook_pos.y       # (+ = up)
	# The call: up before across, across before down
	var need := ""
	var err := 0.0
	var across: bool = absf(e_slew) > TOL_XZ or absf(e_trol) > TOL_XZ
	if e_y > TOL_Y and across:
		need = "HOIST UP"; err = e_y
	elif absf(e_slew) > TOL_XZ:
		need = "SLEW RIGHT" if e_slew > 0.0 else "SLEW LEFT"; err = absf(e_slew)
	elif absf(e_trol) > TOL_XZ:
		need = "TROLLEY OUT" if e_trol > 0.0 else "TROLLEY IN"; err = absf(e_trol)
	elif absf(e_y) > TOL_Y:
		need = "HOIST UP" if e_y > 0.0 else "LOWER, EASY"; err = absf(e_y)
	var h := _cab_hands()
	var on: bool = absf(h[0]) > 0.05 or absf(h[1]) > 0.05 or absf(h[2]) > 0.05
	if need != _cab_call and _cab_call != "ALL STOP":
		# (that move's done, or they've flown it off the mark: "all stop" till their hands are off)
		_cab_call = "ALL STOP" if on and _cab_call != "" else ""
	if _cab_call == "ALL STOP" and not on:
		_cab_call = ""
	if _cab_call == "" and need != "":
		_cab_call = need
		_cab_since = step_t
		game.sfx.hit("radio")
		game.hud.toast("Radio · Top dogger: \"%s\"" % need.capitalize(), 1.4)
	if need == "" and not on:
		_cab_mm = 0.0
		return true
	# Where their hands send it
	var along := 0.0
	match _cab_call:
		"SLEW RIGHT": along = h[0]
		"SLEW LEFT": along = -h[0]
		"TROLLEY OUT": along = h[1]
		"TROLLEY IN": along = -h[1]
		"HOIST UP": along = h[2]
		"LOWER, EASY": along = -h[2]
	_cab_mm = err * 1000.0 if _cab_call == need else 0.0
	_cab_seen(along > 0.3 if _cab_call != "ALL STOP" else not on)
	var k: float = 0.15 if h[3] else 1.0
	# (each move eases in as it comes up to its mark, and creeps while it's on it, so it can be
	# stopped there; sent away from the mark it just goes)
	var lm := gauge.moment(_load != null, r)
	var cut := gauge.cut(game, lm, h[1] > 0.05 or h[2] > 0.05)
	var v_slew: float = h[0] * 4.5 * k * _ease(e_slew, h[0], TOL_XZ)
	var v_trol: float = h[1] * 4.5 * k * _ease(e_trol, h[1], TOL_XZ) * (cut if h[1] > 0.0 else 1.0)
	var v_y: float = h[2] * 3.5 * k * _ease(e_y, h[2], TOL_Y) * (cut if h[2] > 0.0 else 1.0)
	var nr := clampf(r + v_trol * delta, 3.0, c.JIB - 2.0)
	var nrel := (out.rotated(v_slew * delta / r)) * nr
	# (never lower than this lift ever goes, nor up into the jib)
	var low := to.y
	for w in _way:
		if w is Vector3:
			low = minf(low, w.y)
	hook_pos = Vector3(base.x + nrel.x, clampf(hook_pos.y + v_y * delta, minf(low, hook_pos.y), c.CRANE_H - 3.0), base.z + nrel.y)
	return false

## The wind park, the op's own (cab_park.gd): hook up, trolley in, slew brake off, and then the
## jib's left free to come round with the wind. The crane goes wherever they send it.
func _cab_park(delta: float) -> void:
	var c = game.climb
	_way.clear()
	var base: Vector3 = c.crane.global_position if c.crane != null else Vector3.ZERO
	var rel := Vector2(hook_pos.x - base.x, hook_pos.z - base.z)
	var r := maxf(rel.length(), 0.5)
	var out := rel / r
	if park.parked():
		var a := park.vane(rel.angle(), (c.wind_dir as Vector2).angle(), delta)
		hook_pos = Vector3(base.x + cos(a) * r, hook_pos.y, base.z + sin(a) * r)
		_cab_call = ""
		_cab_mm = 0.0
		return
	var e_up: float = (c.CRANE_H - PARK_DROP) - hook_pos.y
	var e_in: float = r - PARK_R
	var h := _cab_hands()
	var pads: bool = bool(cab.get_meta("pads_crane", false))
	_cab_call = park.step(game, cab, e_up, e_in, bool(h[3]) and not pads, hook_pos, delta)
	_cab_mm = (maxf(e_up, 0.0) if _cab_call == "HOOK UP" else (maxf(e_in, 0.0) if _cab_call == "TROLLEY IN" else 0.0)) * 1000.0
	if not park.on():
		return
	# (a cab gone quiet's taken back, so the day never waits on it)
	_cab_seen(absf(h[0]) > 0.05 or absf(h[1]) > 0.05 or absf(h[2]) > 0.05 or bool(h[3]))
	if cab == null:
		return
	var k: float = 0.15 if h[3] else 1.0
	var v_slew: float = h[0] * 4.5 * k
	var v_trol: float = h[1] * 4.5 * k * _ease(-e_in, h[1], CabPark.TOL)
	var v_y: float = h[2] * 3.5 * k * _ease(e_up, h[2], CabPark.TOL)
	var nr := clampf(r + v_trol * delta, 3.0, c.JIB - 2.0)
	var nrel := out.rotated(v_slew * delta / r) * nr
	# (never down into the boom it's just put back, nor up into the jib)
	hook_pos = Vector3(base.x + nrel.x, clampf(hook_pos.y + v_y * delta, minf(to_head + 6.0, hook_pos.y), c.CRANE_H - 3.0), base.z + nrel.y)

## 0 or 1: the op's holding what the call wants. (The radio line goes out as the call changes.)
func _cab_move(to: Vector3, dxz: Vector2, dy: float) -> float:
	if step in CRANE_STEPS and not _radio_ok:
		return 0.0
	# (up before across, across before down, as the crane's own driver does it)
	var ddy := dy
	if to.y > hook_pos.y + 0.05 and dxz.length() > 0.2:
		dxz = Vector2.ZERO
	elif to.y < hook_pos.y - 0.05 and dxz.length() > 0.2:
		ddy = 0.0
	var need := _cab_need(to, dxz, ddy)
	if need[0] != _cab_call:
		if String(need[0]) != "" and _cab_call != "" and step_t - _cab_since < CabRules.CALL_HOLD:
			return 0.0   # (the dogger holds a call a second before the next)
		_cab_call = need[0]
		_cab_since = step_t
		if _cab_call != "":
			# (the top dogger's the caller: never the cab's own name, when it's their chibi a bot's working)
			var dog = game.crew.crew.get("screed")
			game.hud.toast("Radio · %s: \"%s\"" % [String(dog.char_name) if dog != null and dog != cab else "Top dogger", _cab_call.capitalize()], 1.4)
	if String(need[1]) == "":
		return 1.0   # (settling the last few centimetres)
	var ok := _cab_holding(String(need[1]))
	_cab_seen(ok)
	return 1.0 if ok else 0.0

func _cab_holding(what: String) -> bool:
	var c = cab
	var m: Vector2 = c.move_input()
	match what:
		"alt": return c.alt_held()
		"action": return c.action_held()
		"left": return m.x < -0.4
		"right": return m.x > 0.4
		"up": return m.y < -0.4
		"down": return m.y > 0.4
	return false

## An idle cab: after a while the crane's own driver takes it back, so the climb never stalls.
func _cab_seen(working: bool) -> void:
	if not working:
		CabRules.nudge(game, cab, _cab_idle, _cab_idle + get_process_delta_time())
		_cab_late += get_process_delta_time()
	_cab_idle = 0.0 if working else _cab_idle + get_process_delta_time()
	if _cab_idle > CAB_IDLE and cab != null:
		game.hud.toast("No hands on the crane: its own driver's taken it back", 2.2)
		leave_cab()

## The cab's buttons: what the doggers are asking for now.
func _cab_cues(p) -> void:
	if step == "fit_pipe" and pi.stage == "lower":
		if hoist == "lowering":
			p.cue("action", "hold: down slow (dogger's call)", -1.0, true)
		else:
			p.cue("alt", "waiting on the dogger", -1.0)
		_cab_seen(hoist == "lowering" and p.action_held() or hoist != "lowering")
		return
	if step == "lift":
		var target := lift_target()
		match hoist:
			"up":
				p.cue("alt", "hold: HOIST (\"take it up\")", clampf(lifted / maxf(target, 0.01), 0.0, 1.0), true)
			"stopping":
				p.cue("alt", "ALL STOP: let go", -1.0, true, Vector2(-1, -1), true)
			"creep_up":
				p.cue("alt", "hold: up slow", -1.0, true)
			"creep_down":
				p.cue("action", "hold: down slow", -1.0, true)
			_:
				p.cue("alt", "waiting on the dogger", -1.0)
		return
	if step in CRANE_STEPS:
		if not _radio_ok:
			p.cue("alt", "waiting on the top dogger's call", -1.0)
			return
		if _cab_call == "":
			return
		var btn := {"HOIST UP": "alt", "LOWER, EASY": "action"}
		p.cue(String(btn.get(_cab_call, "stick")), "hold: " + _cab_call, -1.0, true)
		return
	if step in PREP_STEPS and _cab_call != "" and not _way.is_empty():
		var qbtn := {"HOIST UP": "alt", "LOWER, EASY": "action"}
		p.cue(String(qbtn.get(_cab_call, "stick")), "hold: " + _cab_call + " (hook to the adaptor)", -1.0, true)
		return
	if step == "check" and park.on() and _cab_call != "":
		var pbtn := {"HOOK UP": "alt", "SLEW BRAKE OFF": "slow"}
		p.cue(String(pbtn.get(_cab_call, "stick")), "hold: " + _cab_call + " (wind park)", -1.0, true)
		return
	if step == "check" and park.parked():
		p.cue("alt", "crane's parked, free to slew", -1.0)
		return
	p.cue("alt", "in the cab: next lift soon", -1.0)

## Dev / test: a person in the cab driven like a bot (ai), holding whatever the call wants.
func cab_ai(p) -> void:
	p.ai_alt = false
	p.ai_action = false
	p.ai_move = Vector2.ZERO
	if step == "check":
		p.ai_slow = _cab_call == "SLEW BRAKE OFF"
	if gauge.taking:
		p.ai_alt = gauge.wants_up()
		return
	if _wind_t > 0.0:
		return   # (a gust: hands off)
	if step == "fit_pipe":
		p.ai_action = hoist == "lowering"
		return
	if step == "lift":
		var target := lift_target()
		p.ai_alt = hoist in ["up", "creep_up"] or (hoist == "stopping" and lifted < target - 0.02)
		p.ai_action = hoist == "creep_down"
		return
	match _cab_call:
		"TAKE UP THE SLACK", "TAKE THE WEIGHT": p.ai_alt = gauge.wants_up()
		"HOIST UP", "HOOK UP": p.ai_alt = true
		"LOWER, EASY": p.ai_action = true
		"SLEW LEFT": p.ai_move = Vector2(-1, 0)
		"SLEW RIGHT": p.ai_move = Vector2(1, 0)
		"TROLLEY OUT": p.ai_move = Vector2(0, -1)
		"TROLLEY IN": p.ai_move = Vector2(0, 1)

# ------------------------------------------------------------------ places

func _col_top() -> Vector3:
	var m := SpireSite.mast_xz()
	return Vector3(m.x, from_head + lifted - 0.62, m.y)

func _lug_hook() -> Vector3:
	return _col_top() + Vector3(0, 2.2, 0)

func _boom_spot() -> Vector3:
	var st: Vector3 = game.bots._station("boom")
	return Vector3(st.x + 1.6, game.work_y, st.z)

func _dog_spot() -> Vector3:
	var m := SpireSite.mast_xz()
	return _on_deck(Vector3(m.x + 2.4, 0, m.y + 2.2))

## A load hanging free on the hook (the boom or adaptor flying, or coming down to its seat).
func _hanging() -> bool:
	return _load != null and is_instance_valid(_load) and step in HANG_STEPS and _radio_ok

## Where the hook's going (the last of its way), or where it is.
func _way_end() -> Vector3:
	for i in range(_way.size() - 1, -1, -1):
		if _way[i] is Vector3:
			return _way[i]
	return hook_pos

## Whether the day's step is `p`'s own right now.
func _has_job(p) -> bool:
	var j := job()
	return not j.is_empty() and String(j.get("role", "")) == String(p.role)

func _haul_spot() -> Vector3:
	# (the gin wheel's rope comes down in the passage under the podium, by the ladder's foot)
	return game.bots._gnd("haul")

func _deck_wait(role: String) -> Vector3:
	var m := SpireSite.mast_xz()
	var off := {"pump": Vector3(1.8, 0, 2.8), "hose": Vector3(3.0, 0, 3.0), "poker": Vector3(4.2, 0, 2.0), "screed": Vector3(4.0, 0, 3.6)}
	return _on_deck(Vector3(m.x, 0, m.y) + off.get(role, Vector3(3, 0, 3)))

## The nearest spot on the deck's slab to `p` (at deck height).
func _on_deck(p: Vector3) -> Vector3:
	var g = game
	for r in [0.0, 1.0, 2.0, 3.0, 4.5, 6.0]:
		for a in 12:
			var q: Vector3 = p + Vector3(cos(a * TAU / 12.0), 0, sin(a * TAU / 12.0)) * r
			q.y = g.work_y
			if g.on_pad(q) and g._walkable(q, "deck"):
				return q
	return Vector3(p.x, g.work_y, p.z)

## Where the boom (0) and the adaptor (1) are set down on the deck while the column's lifted.
func _laydown(i: int) -> Vector3:
	var m := SpireSite.mast_xz()
	var p := _on_deck(Vector3(m.x + 6.0 + 2.5 * i, 0, m.y + 4.0))
	return Vector3(p.x, game.work_y + 0.1, p.z)

const SCP_ORDER := ["park", "harness", "boom_hook", "boom_pins", "boom_off", "adaptor_hook", "adaptor_pins", "adaptor_off", "hook_down", "shackle", "wedges_out", "feet_in",
	"lift", "send_pipe", "fit_pipe", "feet_out", "wedges_in", "unshackle", "adaptor_on", "adaptor_in", "boom_on", "harness2", "boom_in", "check"]
const SCP_SAY := {
	"park": "fold the boom on the remote", "harness": "top rigger: harness on, onto the boom", "harness2": "top rigger: harness on, onto the boom", "boom_hook": "crane takes the boom's weight", "boom_pins": "4 boom pins out", "boom_off": "crane lifts the boom off",
	"adaptor_hook": "crane takes the adaptor's weight", "adaptor_pins": "4 adaptor pins out", "adaptor_off": "crane lifts the adaptor off", "hook_down": "hook down to the column",
	"shackle": "shackle lifting lugs 1 and 2", "wedges_out": "wedges and corner plates out", "feet_in": "feet in off the pads",
	"lift": "crane lifts the column: radio STOP at the mark", "send_pipe": "a pipe up the rope", "fit_pipe": "pipe in under the column",
	"feet_out": "feet out onto the pads", "wedges_in": "wedges and corner plates in", "unshackle": "shackles off",
	"adaptor_on": "crane brings the adaptor back", "adaptor_in": "4 adaptor pins in", "boom_on": "crane brings the boom back",
	"boom_in": "4 boom pins in", "check": "mobilisation check on the remote"}

## Which job each step is (the rest are the tower crane's), and what each job does on a climb day.
const SCP_ROLE := {"park": "boom", "harness": "pump", "harness2": "pump", "boom_hook": "screed", "boom_pins": "pump", "boom_off": "screed", "adaptor_hook": "screed", "adaptor_pins": "pump", "adaptor_off": "screed",
	"hook_down": "screed", "shackle": "poker", "wedges_out": "hose", "feet_in": "hose", "lift": "line", "send_pipe": "line",
	"fit_pipe": "hose", "feet_out": "hose", "wedges_in": "hose", "unshackle": "poker", "adaptor_on": "screed", "adaptor_in": "pump",
	"boom_on": "screed", "boom_in": "pump", "check": "boom"}
const CLIMB_JOB := {
	"boom": "on the remote, from the ground: folds the boom, and unfolds it for the check at the end",
	"pump": "up top, harnessed on the boom: the 4 boom pins, then off the boom for the adaptor's 4, out and back in",
	"poker": "up on the column: shackles on and off lifting lugs 1 and 2",
	"hose": "down the ladder in the openings: wedges, feet, and each pipe under the column",
	"line": "on the slab beside the opening: radios the column up to each mark, then down onto each pipe",
	"screed": "on the deck: radios the crane onto the boom to take its weight, then the boom and adaptor lifts"}
## What `role` does on Spire's climb days, as the game's set up now (crane or jacking).
static func climb_job(g, role: String) -> String:
	if g != null and g.spire_jack():
		return String(JackClimb.JOB.get(role, ""))
	return String(CLIMB_JOB.get(role, ""))

## The day in eight stages, for the strip on the HUD.
const SCP_STAGES := ["BOOM OFF", "ADAPTOR OFF", "HOOK ON", "WEDGES OUT", "LIFT + PIPES", "FEET + WEDGES", "BOOM ON", "CHECK"]
const SCP_STAGE_OF := {"park": 0, "harness": 0, "boom_hook": 0, "boom_pins": 0, "boom_off": 0, "adaptor_hook": 1, "adaptor_pins": 1, "adaptor_off": 1, "hook_down": 2, "shackle": 2,
	"wedges_out": 3, "feet_in": 3, "lift": 4, "send_pipe": 4, "fit_pipe": 4, "feet_out": 5, "wedges_in": 5, "unshackle": 5,
	"adaptor_on": 6, "adaptor_in": 6, "boom_on": 6, "harness2": 6, "boom_in": 6, "check": 7}

## Today's steps, their words, jobs and stages: the Putzmeister's (SCP_*), or with the Schwing kit its
## floor frames, supporting pins and 8-wedge frames (schwing_climb.gd). Set in start().
var schwing := false
var STEP_ORDER: Array = SCP_ORDER
var STEP_SAY: Dictionary = SCP_SAY
var STEP_ROLE: Dictionary = SCP_ROLE
var STAGES: Array = SCP_STAGES
var STAGE_OF: Dictionary = SCP_STAGE_OF
## The phone's words where they differ from climb_phone.SPIRE_SAY.
var say_over: Dictionary = {}
## The steps that go round once a pipe (climb_phone.gd and the HUD count them as one).
var loop_steps: Array = ["lift", "send_pipe", "fit_pipe"]
## A jacking day (jack_climb.gd): the mast climbs on its own cylinders, the boom left on top.
var jack := false
var jack_span := 0.0        # m this stroke takes it (a full one, or what's left to the pipe's mark)
var _ext0 := 0.0            # where this stroke started
var _ext := 0.0             # m the rods are out
var strokes := 0
var jack_base := 0.0        # the floor frame the cylinders stand on (it goes up a floor as the mast climbs)
var jacks = null

func _kit() -> void:
	schwing = game.schwing_kit()
	STEP_ORDER = SchwingClimb.ORDER if schwing else SCP_ORDER
	STEP_SAY = SCP_SAY.merged(SchwingClimb.SAY, true) if schwing else SCP_SAY
	STEP_ROLE = SCP_ROLE.merged(SchwingClimb.ROLE, true) if schwing else SCP_ROLE
	STAGES = SchwingClimb.STAGES if schwing else SCP_STAGES
	STAGE_OF = SCP_STAGE_OF.merged(SchwingClimb.STAGE_OF, true) if schwing else SCP_STAGE_OF
	say_over = SchwingClimb.PHONE if schwing else {}
	jack = game.spire_jack()
	loop_steps = JackClimb.CYCLE if jack else ["lift", "send_pipe", "fit_pipe"]
	if jack:
		STEP_ORDER = JackClimb.order(schwing)
		STEP_SAY = STEP_SAY.merged(JackClimb.say(schwing), true)
		STEP_ROLE = STEP_ROLE.merged(JackClimb.ROLE, true)
		STAGES = JackClimb.STAGES
		STAGE_OF = JackClimb.STAGE_OF
		say_over = say_over.merged(JackClimb.phone(schwing), true)

func stages() -> Array:
	var out := STAGES.duplicate()
	if step in loop_steps:
		var si := int(STAGE_OF.get("fit_pipe", 4))
		out[si] = "%s + PIPE %d OF %d" % ["JACK" if jack else "LIFT", mini(lift_i + 1, PIPES), PIPES]
	return out

func stage_i() -> int:
	return int(STAGE_OF.get(step, 0))

## "P2 TASH" for a person, "JULES (bot)" for a bot, on `role`.
func who_text(role: String) -> String:
	var p = game.crew.crew.get(role)
	var job_name := Trades.climb_seat(role, "spire").to_upper()
	if p == null:
		return job_name
	if p == cab:
		return "(bot) · %s" % job_name   # (they're up in the cab: a bot's working this seat)
	if p.bot:
		return "%s (bot) · %s" % [String(p.char_name).to_upper(), job_name]
	return "P%d %s · %s" % [p.index, String(p.char_name).to_upper(), job_name]

## The job that's up after this step (skipping the crane's own moves).
func next_role() -> String:
	match step:
		"lift": return "hose"
		"send_pipe": return "hose"
		"fit_pipe": return "line" if lift_i + 1 < PIPES else "hose"
	var i := STEP_ORDER.find(step)
	for n in range(i + 1, STEP_ORDER.size()):
		if STEP_ROLE.has(STEP_ORDER[n]):
			return STEP_ROLE[STEP_ORDER[n]]
	return ""

## Whose turn it is, said to person `p`: [text, is it theirs]. Over their head on the TV, and on their phone.
func turn_text(p, j: Dictionary) -> Array:
	if p == cab:
		return ["", true]   # (in the cab: the arrow on the hook says it)
	var now := String(STEP_ROLE.get(step, ""))
	var nxt := next_role()
	var text := ""
	var mine: bool = p.role == now      # (theirs even while the leading hand's covering them)
	if step == "lift" and p.role == "hose" and p.get_meta("on_slab", false) and pi.stage in ["take", "seal", "swing"]:
		return ["", true]   # (the rigger's busy on the slab: pipe, seal, then watching the edge)
	if mine:
		if j.is_empty():
			text = ""
		elif _at(p, j):
			text = ""
		elif String(j["zone"]) == "ladder":
			var up: bool = float(j["y"]) > p.position.y
			text = "YOUR TURN\n%s THE LADDER" % ("UP" if up else "DOWN")
		elif String(j["zone"]) == "ground":
			text = "YOUR TURN\nDOWN TO THE HAUL ROPE"
		elif j.get("radio", false):
			text = "YOUR TURN\nTO THE RADIO SPOT ON THE DECK"
		else:
			text = "YOUR TURN\nOFF THE LADDER: USE THE REMOTE"
	else:
		var on := "THE CRANE'S MOVE" if now == "" else "WAITING ON %s" % who_text(now).get_slice(" · ", 0)
		if p.role == nxt:
			text = "%s\nYOU'RE NEXT" % on
		elif not STEP_ROLE.values().has(p.role):
			text = "%s\nNO JOB TODAY · STAND CLEAR" % on
		else:
			text = on
	return [text, mine]

## Over each person: it's their turn and where to go, or who everyone's waiting on (and "you're next").
func _draw_who(j: Dictionary) -> void:
	for p in game.crew.humans():
		var l: Label3D = _who.get(p)
		if l == null or not is_instance_valid(l):
			l = F.label3d("", 54, Color("ffc72c"))
			l.no_depth_test = true
			# (stepped clear of the other words over the crew: world_labels.gd)
			l.set_meta("dc_pri", 75)
			l.set_meta("dc_mode", "nudge")
			l.add_to_group("tv_words")
			add_child(l)
			_who[p] = l
		var tt := turn_text(p, j)
		var text := String(tt[0])
		var mine: bool = tt[1]
		l.visible = text != ""
		l.text = text
		l.modulate = Color("ffc72c") if mine else Color("e9e4d6")
		l.position = p.global_position + Vector3(0, 3.3 + (0.08 * sin(step_t * 3.0) if mine else 0.0), 0)
	for p in _who.keys():
		if not is_instance_valid(p) or p.bot:
			if is_instance_valid(_who[p]):
				_who[p].queue_free()
			_who.erase(p)

## For the HUD: [task, who it's on, 0..1 of the day, their job].
func hud_task() -> Array:
	var j := job()
	var who := "TOWER CRANE"
	if j.has("role") and game.crew.crew.get(j["role"]) != null:
		who = who_text(String(j["role"]))
	var done := 0.0
	var i := STEP_ORDER.find(step)
	var li := STEP_ORDER.find(loop_steps[0])
	var le := STEP_ORDER.find(loop_steps[-1])
	if step in loop_steps:
		done = (float(li) + 6.0 * (float(lift_i) + (float(i) - float(li)) / float(le - li + 1)) / float(PIPES)) / float(STEP_ORDER.size() + 3)
	elif i > le:
		done = (float(li) + 6.0 + float(i - le - 1)) / float(STEP_ORDER.size() + 3)
	else:
		done = float(maxi(i, 0)) / float(STEP_ORDER.size() + 3)
	var lift_txt := " · pipe %d of %d" % [mini(lift_i + 1, PIPES), PIPES] if step in loop_steps else ""
	return ["Climb day · %s%s" % [STEP_SAY.get(step, ""), lift_txt], who, done, String(j.get("role", ""))]

## Where the current job is, for a floating tag over it (Vector3.INF if it's the crane's).
func job_at() -> Vector3:
	var j := job()
	if j.is_empty():
		return Vector3.INF
	if step == "lift":
		# (the bottom dogger's spot on the ladder, till they're at it: a person had no sign, no
		# "go" on their phone and no cover, and the column never went up)
		var dg = game.crew.crew.get("line")
		if dg == null or dg.bot or _at(dg, j):
			return Vector3.INF
	if String(j["zone"]) == "ladder":
		return Vector3(LineScript.LADDER.x, float(j["y"]) + 1.0, LineScript.LADDER.z)
	return (j["at"] as Vector3) + Vector3(0, 0.2, 0)

## For the see-through circle: the job that's inside the building (down the ladder at the wedges, the
## feet or the pipe going in), and the column's foot while it's going up.
func cut_points() -> Array:
	var m := SpireSite.mast_xz()
	var out: Array = []
	var j := job()
	if not j.is_empty() and String(j["zone"]) == "ladder" and float(j["y"]) < game.work_y - 1.0:
		out.append(Vector4(m.x, float(j["y"]) + 0.8, m.y, 4.5))
	if step in ["lift", "send_pipe", "fit_pipe", "feet_in", "feet_out"]:
		out.append(Vector4(m.x, (foot0 + 1.2) if step in ["lift", "fit_pipe"] else (foot0 + lifted + 0.6), m.y, 4.5))
	return out

## For the camera when the only person playing is up in the cab: the hook and what's on it, with the
## column's top, the way the doggers see it (not Nev on the ladder: the blind climb-day critique).
func cab_focus() -> Array:
	var top := _col_top()
	if step in ["lift", "send_pipe", "fit_pipe"]:
		return [top + Vector3(0, 1.0, 0), 26.0, false]
	var mid := (hook_pos + top) * 0.5
	return [mid, clampf(hook_pos.distance_to(top) * 1.3 + 14.0, 16.0, 40.0), false]

## For the camera: [what to look at, how far back, is it inside the building (the section view)].
func focus() -> Array:
	var m := SpireSite.mast_xz()
	var top := _col_top()
	match step:
		"boom_hook", "boom_off", "adaptor_hook", "adaptor_off", "adaptor_on", "boom_on", "hook_down":
			# (the hook and what's on it, with the column's top)
			var mid := (hook_pos + top) * 0.5
			return [mid, clampf(hook_pos.distance_to(top) * 1.3 + 14.0, 16.0, 40.0), false]
		"lift", "send_pipe", "fit_pipe":
			# (the work slab, held for the whole lift and install, whoever's followed: the old riser's top,
			# the pipe going in, the hanging line's bottom, the rigger and the dogman. It cut back and
			# forth every few seconds before: blind critics, 3 Dec)
			var r := LineScript.riser_at(foot0 + 1.4)
			if step == "fit_pipe" and pi.stage in ["clamp_hi", "clamp_lo", "bracket", "seal"]:
				# (right in on the joint for the clamp and bracket: the bolts are what you're doing)
				var jy: float = foot0 + (0.0 if pi.stage == "clamp_lo" else pi.each())
				var jr := LineScript.riser_at(jy)
				return [jr + Vector3(0.5, 0.0, 0.3), 6.5, true, true]
			return [Vector3((m.x + r.x) * 0.5 + 0.6, foot0 + 1.4, (m.y + r.z) * 0.5 + 0.5), 11.0, true, true]
	var j := job()
	if not j.is_empty() and String(j["zone"]) == "ladder":
		var inside: bool = float(j["y"]) < game.work_y - 1.0
		# (inside, 13 m: at 22 the crew on the ladder were specks in a wide wash of pale floors, and the
		# jack's 480 mm stroke never read. Clip review round 4, sp_climb_jack_stroke, the lowest scene)
		return [Vector3(m.x, float(j["y"]) + 1.0, m.y), 13.0 if inside else 14.0, inside]
	return [Vector3(m.x, game.work_y + 2.0, m.y), 20.0, false]
