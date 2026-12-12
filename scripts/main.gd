## Pour Decisions — vertical-slice prototype, Chapter 1: Riverlight, Hamilton Reach.
##
## Pick the kit, then per level: columns and core go up -> formwork deck ->
## (climb the boom every 3 levels with the tower kit; outriggers down with the
## truck boom) -> pre-pour briefing and the engineer's hold point -> pour the
## slab: trucks to the hopper, the pump up the line, the boom over the deck, the
## crew vibrating it, while the line hand keeps the riser sound -> screed, grade
## card, cure -> next level. Eleven levels, then top out.
##
## A crew of five (boom, line hand, pump, poker, screeder). One to four people
## each take a job; bots work the rest through the same controls a person
## uses. Run with `-- --autotest` to watch an all-bot crew play it through.
extends Node3D

const UI := preload("res://scripts/ui.gd")
const Trades := preload("res://scripts/trades.gd")
const PauseScript := preload("res://scripts/pause.gd")
const PerfScript := preload("res://scripts/perf.gd")
const CoachScript := preload("res://scripts/coach.gd")
const LeadingHand := preload("res://scripts/leading_hand.gd")
const Icons := preload("res://scripts/icons.gd")
const Settings := preload("res://scripts/settings.gd")
const Story := preload("res://scripts/story.gd")
const Wallet := preload("res://scripts/wallet.gd")
const CueBadge := preload("res://scripts/cue_badge.gd")
const SlumpGuide := preload("res://scripts/slump_guide.gd")
const F := preload("res://scripts/factory.gd")
const PlayerScript := preload("res://scripts/player.gd")
const HudScript := preload("res://scripts/hud.gd")
const PourScript := preload("res://scripts/pour.gd")
const SfxScript := preload("res://scripts/sfx.gd")
const ClimbScript := preload("res://scripts/climb.gd")
const MastClimb := preload("res://scripts/mast_climb.gd")
const MastErect := preload("res://scripts/mast_erect.gd")
const LineScript := preload("res://scripts/line.gd")
const PokerScript := preload("res://scripts/poker.gd")
const PhoneTest := preload("res://scripts/phone_test.gd")
const PhonesScript := preload("res://scripts/phones.gd")
const SelectScript := preload("res://scripts/select.gd")
const OpenFilm := preload("res://scripts/open_film.gd")
const Bowen := preload("res://scripts/bowen.gd")
const CrewScript := preload("res://scripts/crew.gd")
const BotsScript := preload("res://scripts/bots.gd")
const TradeSwap := preload("res://scripts/trade_swap.gd")
const FinishCrew := preload("res://scripts/finish_crew.gd")
const ShovelCrew := preload("res://scripts/shovel_crew.gd")
const CraneDay := preload("res://scripts/crane_day.gd")
const ScoreScript := preload("res://scripts/score.gd")
const SignsScript := preload("res://scripts/signs.gd")
const ScreedScript := preload("res://scripts/screed.gd")
const OpsScript := preload("res://scripts/ops.gd")
const Surrounds := preload("res://scripts/surrounds.gd")
const Street := preload("res://scripts/street.gd")
const Wildlife := preload("res://scripts/wildlife.gd")
const Yard := preload("res://scripts/yard.gd")
const GroundRoute := preload("res://scripts/ground_route.gd")
const WestWing := preload("res://scripts/west_wing.gd")
const RiverlightDeck := preload("res://scripts/riverlight_deck.gd")
const RiverlightWrap := preload("res://scripts/riverlight_wrap.gd")
const StairTower := preload("res://scripts/stair_tower.gd")
const TowerLadder := preload("res://scripts/tower_ladder.gd")
const ExploreScript := preload("res://scripts/explore.gd")
const Look := preload("res://scripts/look.gd")
const SpireSite := preload("res://scripts/spire_site.gd")
const SpireB := preload("res://scripts/spire_b.gd")
const SpireInside := preload("res://scripts/spire_inside.gd")
const SpireScaffold := preload("res://scripts/spire_scaffold.gd")
const DeckSection := preload("res://scripts/deck_section.gd")
const SpireFloorCycle := preload("res://scripts/spire_floor_cycle.gd")
const SpireBoxOut := preload("res://scripts/spire_boxout.gd")
const BoomBumpFx := preload("res://scripts/boom_bump_fx.gd")
const RunStats := preload("res://scripts/run_stats.gd")
var run_stats = null   # (autotest only: the sweep's numbers, run_stats.gd)
const ZBoom := preload("res://scripts/zboom.gd")
const StepTracker := preload("res://scripts/step_tracker.gd")
const SchwingBoom := preload("res://scripts/schwing_boom.gd")
const SchwingMast := preload("res://scripts/schwing_mast.gd")
const SpireStreet := preload("res://scripts/spire_street.gd")
const TowerHand := preload("res://scripts/tower_hand.gd")
const Flight := preload("res://scripts/flight.gd")
const SoundPlace := preload("res://scripts/sound_place.gd")
const FlyFilm := preload("res://scripts/fly_film.gd")
const FlySites := preload("res://scripts/fly_sites.gd")
const RoofSet := preload("res://scripts/roof_set.gd")
const LookFx := preload("res://scripts/look_fx.gd")

# Riverlight: 11 levels; 10 lattice sections reached a 41.4 m free-stand.
const FLOORS := 11
var FH := 3.0          # floor to floor (Spire: 2.9 m)
# The slab this crew pours each level: Riverlight's east wing, 30 x 21.8 m
# (a second crew pours the west wing beside it). Its north-west corner (game
# +x, +z) is set 4 m short of the boom tower, which stands in the notch
# between the two wings, so the street and the tower sit where they always
# have and the wing reaches away from them. The water tower tutorial keeps
# the old 16 x 12 frame centred on the origin.
var BW := 30.0
var BD := 21.8
var SC := Vector3(8.0 - 15.0, 0, 2.0 - 10.9)   # the slab's centre
## Where the game's origin is in the real-world frame Riverlight's map data
## uses (Riverlight's centroid, x west, z north)
const REAL_ORIGIN := Vector3(-15.8, 0, 9.5)
const BIG_SLAB_TRUCKS := 1.35   # trucks come up to this much more often on a big slab
const BIG_SLAB_LOAD := 1.3      # ...carrying up to this much more each
const LS := 4.14
const LW := 2.3   # the boom's Liebherr tower: 21 HC 290 sections, 2.30 m square (climb.LW)
const LAT_X := 12.0
const HEAD_TARGET := 9.5
const SHOULDER := 1.7
const HOSE := 3.0
## Riverlight's boom, picked by the reach the job needs (John, 12 Dec: "give it a boom based on reach
## required"): the east wing's far corner is 39.1 m from the boom's slew centre, past every published
## four-arm separate boom (Putzmeister MXR 35-4 35 m, Schwing SPB 35 34.7 m), so it's Putzmeister's
## MX 43/47Z, 42.09 m horizontal reach (putzmeister.com product 254). Its arm lengths aren't published:
## Spire's MXR arms (zboom.gd) stretched to that reach.
const RL_MODEL := "MX 43/47Z"
const RL_STRETCH := 42.09 / 35.11
const COVERAGE_DONE := 0.985  # share of the slab at full depth that counts as poured
const DAY_LIMIT := 220.0      # s on the pour clock before you're past the noise curfew
const BOOM_WIND := 72.0       # km/h gust at which the placing boom has to be parked
const CLIMB_LEVELS := [3, 6, 9]   # climb before pouring levels 4, 7 and 10
const SECTIONS_PER_CLIMB := 2      # 4 starting + 3 climbs x 2 = Riverlight's 10 sections
const HOIST_X := -6.6
const HOIST_SEC := 1.5   # m, one hoist mast section (tools/blender/towers.py)
var HOIST_Z := 4.4
var hoist_x := HOIST_X
var hoist_off := 2.4       # m from the slab's street edge out to the hoist (Spire: out past the podium's edge)
# The perimeter scaffold: a walkway right round the slab, off the concrete,
# that climbs with the deck. The boom operator works from it and never steps
# on the pad; everyone else can use it to get round without walking through
# fresh concrete.
const WALK_GAP := 0.15        # m between the slab edge and the walkway (the formwork)
const WALK_W := 1.4           # m wide
const WALK_MID := WALK_GAP + WALK_W * 0.5   # centreline, out from the slab edge

const DECK_STATIONS := {
	"boom": {"pos": Vector3(8.85, 0, 2.85), "label": "BOOM REMOTE", "color": Color("ffc72c")},
	"screed": {"pos": Vector3(-21.2, 0, -18.8), "label": "SCREED", "color": Color("f4f7fa")},
	"ladder": {"pos": Vector3(13.6, 0, 1.6), "label": "LADDER", "color": Color("7cd992")},
	"tag": {"pos": Vector3(8.85, 0, -1.8), "label": "TAG LINE", "color": Color("d9c27a")},
	"tag2": {"pos": Vector3(8.85, 0, -4.4), "label": "TAG LINE 2", "color": Color("c9d97a")},
	"dogman": {"pos": Vector3(8.85, 0, 2.85), "label": "DOGMAN", "color": Color("4fa3ff")},
	"rigger": {"pos": Vector3(13.4, 0, -1.6), "label": "RIGGER", "color": Color("ff7a1a")},
	"poker": {"pos": Vector3(1.5, 0, 1.0), "label": "POKER", "color": Color("c49bff")},
	"hoist": {"pos": Vector3(HOIST_X + 1.5, 0, 2.85), "label": "HOIST", "color": Color("9fb3c8")},
	"pinsets": {"pos": Vector3(-3.0, 0, 1.1), "label": "BOLT SETS", "color": Color("f4f7fa")},
	"bin": {"pos": Vector3(5.2, 0, 2.85), "label": "BIN", "color": Color("ffc72c")},
	"hose": {"pos": Vector3(0, 0, 0), "label": "END HOSE", "color": Color("2fd3e8")},
}
var GROUND_STATIONS := {
	# The pump, hopper and trucks stand on one line at 45 degrees (line.gd
	# DIR): the bay's spot is beside the trucks' rears and the panel's on the
	# pump's street side. The ladder's behind the pipe step-over; the haul
	# rope's round the tower's far side; and the parts racking between them
	# has a spot on each side (pump operator's: pipes and clamps; winch
	# side: pin bags and lifting gear).
	"bay": {"pos": Vector3(17.24, 0, 9.58), "label": "TRUCK BAY", "color": Color("ffc72c")},
	"panel": {"pos": Vector3(17.1, 0, 6.33), "label": "PUMP PANEL", "color": Color("ff7a1a")},
	"ladder_g": {"pos": Vector3(13.9, 0, 1.5), "label": "LADDER", "color": Color("7cd992")},
	"hoist_g": {"pos": Vector3(HOIST_X + 1.6, 0, 5.8), "label": "HOIST", "color": Color("9fb3c8")},
	"spares": {"pos": Vector3(14.35, 0, 5.0), "label": "PIPES · CLAMPS", "color": Color("4f8dff")},
	"haul": {"pos": Vector3(9.9, 0, 1.9), "label": "HAUL ROPE", "color": Color("d9c27a")},
	# (the same spot as "spares": A there hands over whichever the job needs)
	"rack": {"pos": Vector3(14.35, 0, 5.0), "label": "PIPES", "color": Color("dce1e6")},
	"rig0": {"pos": Vector3(16.96, 0, 2.6), "label": "OUTRIGGER", "color": Color("ff7a1a")},
	"rig1": {"pos": Vector3(13.57, 0, 3.36), "label": "OUTRIGGER", "color": Color("ff7a1a")},
	"rig2": {"pos": Vector3(21.06, 0, 4.07), "label": "OUTRIGGER", "color": Color("ff7a1a")},
	"rig3": {"pos": Vector3(17.67, 0, 7.46), "label": "OUTRIGGER", "color": Color("ff7a1a")},
	"pins": {"pos": Vector3(11.35, 0, 5.0), "label": "BOLTS · LIFTING GEAR", "color": Color("ff7a1a")},
	"sling": {"pos": Vector3(1.0, 0, 8.6), "label": "LAYDOWN", "color": Color("ff7a1a")},
	"van": {"pos": Vector3(31.0, 0, 12.1), "label": "COFFEE VAN", "color": Color("f4f7fa")},
}
const PLAYER_COLORS := UI.P_COLORS

## Which site: "riverlight" (Chapter 1) or "spire" (Spire Residences, `--site=spire`: L6 up, the
## players pour the Ann St side of each level while a bot crew pours the other: spire_site.gd)
var site := _pick_site()
var spire := site == "spire"
## Height of level 0's floor (Riverlight: the ground; Spire: under the L6 deck, up on the podium)
var base_y := 0.0
var _spire_world: Node3D
var _spire_core := {}
var _spire_b: SpireB
var _spire_street: SpireStreet
var _spire_mast: Node3D      # the placing boom's square column, up through the slabs' openings
var _spire_jack := 0.0       # (unused since the crane climb day: mast_climb.gd)
const MAST_VIEW_GAP := 24.0
var _mast_view_was := false
var _yaw_before_mast := 0.0
var _pitch_before_mast := 0.0
var mast: Node3D             # Spire's climb day: the crane lifts the boom's column (scripts/mast_climb.gd)
var _mast_due := false       # this level opens with one

## The site: `--site=spire` / `--site=riverlight`, else the one picked last on the site page (X there
## swaps them). Test runs only go by the command line.
static func _pick_site() -> String:
	var args := OS.get_cmdline_user_args()
	if args.has("--site=spire"):
		return "spire"
	if args.has("--site=riverlight") or args.has("--autotest") or args.has("--tutorial") or args.has("--boomtruck"):
		return "riverlight"
	return "spire" if Settings.value("site") == "spire" else "riverlight"

## Spire's boom kit: SCP's Putzmeister on its square RS 850 column (the default), or the Schwing SPB 35 on
## its octagonal mast (schwing_boom.gd, schwing_mast.gd). Picked on the Spire card (tower_hand.gd, X) or
## `--boomkit=schwing` / `--boomkit=scp` (not --kit=: that one picks tower or truck).
func schwing_kit() -> bool:
	if not spire:
		return false
	var args := OS.get_cmdline_user_args()
	if args.has("--boomkit=schwing"):
		return true
	if args.has("--boomkit=scp") or args.has("--autotest"):
		return false
	return String(Settings.value("spire_kit")) == "schwing"

## Spire's climb days by hydraulic jacking (jack_climb.gd) instead of the tower crane. Picked with the
## boom kit on the Spire card, or `--climb=jack` / `--climb=crane`.
func spire_jack() -> bool:
	if not spire:
		return false
	var args := OS.get_cmdline_user_args()
	if args.has("--climb=jack"):
		return true
	if args.has("--climb=crane") or args.has("--autotest"):
		return false
	return String(Settings.value("spire_climb")) == "jack"

## Where this site's medals are saved (Spire's 34 levels mustn't overwrite Riverlight's 11).
func medal_key() -> String:
	return "medals_spire" if spire else "medals"

## The folder this tower's pour photos are kept in.
func photo_tower() -> String:
	return "bowen" if bowen else ("water" if tutorial else ("spire" if spire else "riverlight"))

## The site page's floor label for level i (0-based).
func level_label(i: int) -> String:
	return SpireSite.level_name(i) if spire else "L%d" % (i + 1)

## The other site, picked on the site page: saved, then the game starts again on it.
func swap_site() -> void:
	Settings.put("site", "riverlight" if spire else "spire")
	get_tree().reload_current_scene()

## Height of the floor of level i (its slab is poured at level_y(i + 1)).
func level_y(i: int) -> float:
	return base_y + i * FH

var kit := ""
var phase := "roles"
var phase_t := 0.0
var k := 0
var cfg := {}
var autotest := false
var skyline := false
## How far out the skyline view is: 1 the whole of Riverlight, 2 the
## neighbourhood round it, 3 the reach of the river out to the city. Tab steps
## through them from the game's own view and back round.
var sky_zoom := 1
const SKY_ZOOMS := 3
var _frames := 0
var shot_dir := ""          # dev only: `-- --autotest --shots=<dir>` saves screenshots
var _shots_taken := {}
var _shot_wait := 0

var building: Node3D
var podium: Node3D
var west_podium: Node3D      # the other wing's ground slab, under their first deck
var hoist_mast: Node3D
var yard: Node3D          # the site set-up (yard.gd)
var floor_nodes: Array[Node3D] = []
var rig: Node3D
var ground_st: Node3D
var pour
var sfx
var climb
var line
var poker
var screed
var crew
var bots
var trade_swap               # trade_swap.gd: Y takes a trade-mate bot's task
var finish                   # finish_crew.gd: every concreter does every finishing step
var shovel                   # shovel_crew.gd: the pumpies shovel the extra
var crane_day                # crane_day.gd: the tower crane lifting for the other trades while we pour
var score
var signs
var urgent := {}                 # role -> how urgent its most pressing job is (0..2)
var go_to := {}                  # role -> [place name, where, level] of its most pressing hand sign
const GO_NEAR := 3.5             # m: close enough to a sign's spot for the camera to stop framing it
const GO_HERE := 1.2             # m: close enough that the phone stops saying where (its button takes over)
var phones
var hud
var selector
var pause_menu
var perf   # the frame-rate readout (F4, or Settings)
var explore                  # knocking off: off the clock, wandering the area (explore.gd)
var coach
var shake_on := true
var lattice: Node3D
var section_count := 0
var head: Node3D
var head_deco: Array[Node3D] = []
var yaw_node: Node3D
var zboom: Node3D           # Spire's four-arm Z-fold boom (zboom.gd), or null: then it's arm1 + arm2
var arm1: Node3D
var arm2: Node3D
var tip: Node3D
var hose_end: Node3D
var stream: MeshInstance3D
var l1 := 12.0
var l2 := 12.0
var stations := {}
var players: Array = []
var npcs: Array[Node3D] = []      # concreters with pokers
var engineer: Node3D
var lead_hand               # the leading hand, when he steps in to cover someone (leading_hand.gd)
var covered_t := {}         # role -> seconds the leading hand covered it this slab
var defect: Node3D
var defect_fixed := false
var _defect_prog := 0.0
var signed := false
var hoist_cage: Node3D
var rain: CPUParticles3D
var confetti: CPUParticles3D
var flag: Node3D
var camera: Camera3D
var insets: Array = []           # {box, view, cam, label}
var call_marker: Label3D
var _pops: Array[Label3D] = []
var call_t := 0.0
var outriggers := [0.0, 0.0, 0.0, 0.0]
var _rig_npc_t := 0.0

var tip_target := Vector3(3, 0, 0)
var tip_pos := Vector3(3, 0, 0)
var tip_kick := Vector3.ZERO
var pumping := false
var pour_clock := 0.0
var clamp_trigger := 0.5
var shake := 0.0
var work_y := 0.0
var work_target := 0.0
var climb_notes := {"unclipped": 0, "wind": 0}

var cam_yaw := 0.55
var cam_pitch := 0.62
var cam_dist := 32.0
var cam_focus := Vector3(0, 4, 0)
var rmb := false
var _dog_view := false       # camera swung round side-on to the runway while dogging
var _yaw_before := 0.55
var _pitch_before := 0.62

# ------------------------------------------------------------------ setup

func _ready() -> void:
	# (the crew's hand-sign pictures are drawn on a worker thread now, not mid-pour)
	preload("res://scripts/hand_signs.gd").warm()
	get_tree().create_timer(4.0, true).timeout.connect(preload("res://scripts/hand_signs.gd").finish)
	# (a pause never carries over a restart: the crew page has to run)
	get_tree().paused = false
	UI.install_fonts()
	var args := OS.get_cmdline_user_args()
	autotest = args.has("--autotest")
	var want_kit := ""
	for arg in args:
		if arg.begins_with("--shots="):
			shot_dir = arg.substr(8)
		if arg.begins_with("--only="):
			_shot_only = Array(arg.substr(7).split(","))
		if arg.begins_with("--kit="):
			want_kit = arg.substr(6)
		if arg.begins_with("--cardcam="):
			_card_cam = arg.substr(10).split_floats(",")
		if arg.begins_with("--cardart="):
			_card_art = arg.substr(10)
		if arg.begins_with("--roofshot="):
			_roof_file = arg.substr(11)
			if _card_cam.size() < 6:
				_card_cam = PackedFloat64Array([0, 0, 0, 0, 0, 1])
		if arg.begins_with("--roofcam="):
			_roof_cam = arg.substr(10).split_floats(",")
		if arg == "--cardlight=day":
			_card_day = true
		if arg.begins_with("--cardview="):
			_card_view = arg.substr(11)
		if arg.begins_with("--cardfloor="):
			_card_floor = int(arg.substr(12))
		if arg.begins_with("--camtest="):
			Settings.cam_test = clampi(int(arg.substr(10)), 0, Settings.CAM_TESTS.size() - 1)
		if arg == "--nosplit":
			Settings.ensure()   # (or loading the saved settings would undo it)
			Settings.data["split"] = false
		if arg.begins_with("--cam="):
			_cam_roles = Array(arg.substr(6).split(","))
		if arg.begins_with("--startlevel="):
			_start_level = int(arg.substr(13))
		if arg.begins_with("--spireshots="):
			_spire_shots = arg.substr(13)
		if arg.begins_with("--spirefill="):
			_spire_shot_fill = float(arg.substr(12))
	# (a tablet has no console: its errors go up on the screen instead.
	# Loaded by name, so a fault in it can't stop the game starting)
	if OS.has_feature("mobile") or args.has("--errlog"):
		var eo = load("res://scripts/err_overlay.gd")
		if eo != null and eo.can_instantiate():
			add_child(eo.new())
	if args.has("--errtest"):
		# (dev: a deliberate script error, to see the overlay catch it)
		(func():
			var nothing = null
			nothing.call("nope")).call_deferred()
	randomize()
	# World labels get untangled just before each frame's drawn, when
	# everything's where it's going to be
	RenderingServer.frame_pre_draw.connect(_declutter_labels)
	if not autotest:
		Settings.apply_window()
	_setup_input()
	if tutorial or args.has("--oldslab"):
		# (dev `--oldslab`: the old 16 x 12 slab, to compare against)
		_use_tut_frame()
	if bowen:
		Bowen.frame(self)
	if spire:
		_use_spire_frame()
	_use_street()
	_build_environment()
	_build_world()
	_build_site()
	hud = HudScript.new()
	add_child(hud)
	hud.visible = false   # (the front end comes first)
	camera = Camera3D.new()
	camera.fov = 50.0
	camera.near = 0.5      # (the default 5 cm loses the map's ground to the depth buffer this far out)
	camera.far = 16000.0   # the CBD 6.4 km up the river, Mt Coot-tha at 13 km
	camera.cull_mask = 0xFFFFF & ~CLOSE_ONLY
	add_child(camera)
	sfx = SfxScript.new()
	add_child(sfx)
	if not OS.get_cmdline_user_args().has("--noinset"):
		_build_insets()
	_build_band()
	# "This way" arrows at the screen's edge to a job that's off it
	var go_layer := CanvasLayer.new()
	go_layer.layer = 2
	add_child(go_layer)
	var arrows := preload("res://scripts/go_arrows.gd").new()
	arrows.game = self
	go_layer.add_child(arrows)
	score = ScoreScript.new()
	add_child(score)
	score.setup(self)
	signs = SignsScript.new()
	add_child(signs)
	signs.setup(self)
	crew = CrewScript.new()
	add_child(crew)
	crew.build(self)
	bots = BotsScript.new()
	add_child(bots)
	bots.setup(self)
	trade_swap = TradeSwap.new()
	add_child(trade_swap)
	trade_swap.setup(self)
	crane_day = CraneDay.new()
	add_child(crane_day)
	crane_day.setup(self)
	if autotest:
		print("[autotest] started")
		run_stats = RunStats.new()
		add_child(run_stats)
		run_stats.setup(self)
		# `--human=<job>`: leave that job to an idle "person", to test the rest
		for arg in args:
			if arg.begins_with("--human="):
				crew.crew[arg.substr(8)].set_driver(crew.human_identity(1, true))
			# `--play=<job>`: P1 on that job, playing it from the first second (the bot brain
			# on a person's seat, so a recording shows a player at work, not one Macca's waiting on)
			if arg.begins_with("--play="):
				crew.crew[arg.substr(7)].set_driver(crew.human_identity(1, true))
				crew.crew[arg.substr(7)].autoplay = true
			# `--trade=<trade>[:<n>]`: the same, by trade: an idle person in that
			# trade's first free seat, or its nth (1-based)
			if arg.begins_with("--trade="):
				var tp := arg.substr(8).split(":")
				var seats: Array = Trades.roles(tp[0])
				var at := clampi(int(tp[1]) - 1, 0, seats.size() - 1) if tp.size() > 1 else -1
				var seat: String = String(seats[at]) if at >= 0 and not seats.is_empty() else crew.free_seat(tp[0])
				if seat != "":
					crew.crew[seat].set_driver(crew.human_identity(1, true))
					print("[autotest] P1 is a %s on the %s" % [Trades.trade_name(tp[0]), seat])
		if PhoneTest.on(self):
			PhoneTest.setup(self)
	else:
		crew.crew["boom"].set_driver(crew.human_identity(1, false))
		crew.restore_carry()       # (back from the tower pick on the other site: same people, same jobs)
	phones = PhonesScript.new()
	add_child(phones)
	if not args.has("--nophones"):
		phones.start(self)
	pause_menu = PauseScript.new()
	add_child(pause_menu)
	pause_menu.setup(self)
	perf = PerfScript.new()
	add_child(perf)
	perf.setup(self)
	explore = ExploreScript.new()
	explore.name = "Explore"
	add_child(explore)
	explore.setup(self)
	coach = CoachScript.new()
	add_child(coach)
	coach.setup(self)
	lead_hand = LeadingHand.new()
	add_child(lead_hand)
	lead_hand.setup(self)
	if not autotest:
		PauseScript.apply_ui_scale(get_tree())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--uiscale="):
			# (dev: try the HUD at a given screen-text size)
			get_tree().root.content_scale_factor = a.substr(10).to_float()
	phones.process_mode = Node.PROCESS_MODE_ALWAYS
	selector = SelectScript.new()
	selector.game = self
	add_child(selector)
	selector.chosen.connect(_apply_kit)
	selector.roles_done.connect(func(): _set_phase("select"))
	selector.back_to_crew.connect(func(): _set_phase("roles"))
	if autotest:
		_auto_kit = want_kit if want_kit != "" else "tower"

var _auto_kit := ""
var _start_level := 0   # dev: `--startlevel=N` jumps to level N
var _shot_human := false
var _dbg := OS.get_cmdline_user_args().has("--dbg")
var let_burst := OS.get_cmdline_user_args().has("--letburst")

func _setup_input() -> void:
	var keys := {
		"p1_": {"left": [KEY_A], "right": [KEY_D], "up": [KEY_W], "down": [KEY_S], "action": [KEY_SPACE], "alt": [KEY_E], "slow": [KEY_F], "leave": [KEY_Q]},
		"p2_": {"left": [KEY_LEFT], "right": [KEY_RIGHT], "up": [KEY_UP], "down": [KEY_DOWN], "action": [KEY_ENTER, KEY_KP_ENTER], "alt": [KEY_CTRL], "slow": [KEY_SLASH, KEY_KP_0], "leave": [KEY_SHIFT, KEY_BACKSPACE]},
		"p3_": {"left": [], "right": [], "up": [], "down": [], "action": [], "alt": [], "slow": [], "leave": []},
		"p4_": {"left": [], "right": [], "up": [], "down": [], "action": [], "alt": [], "slow": [], "leave": []},
	}
	var axes := {"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0], "up": [JOY_AXIS_LEFT_Y, -1.0], "down": [JOY_AXIS_LEFT_Y, 1.0]}
	var pad := {"left": JOY_BUTTON_DPAD_LEFT, "right": JOY_BUTTON_DPAD_RIGHT, "up": JOY_BUTTON_DPAD_UP, "down": JOY_BUTTON_DPAD_DOWN, "action": JOY_BUTTON_A, "alt": JOY_BUTTON_X, "slow": [JOY_BUTTON_Y, JOY_BUTTON_RIGHT_SHOULDER], "leave": JOY_BUTTON_B}
	var device := 0
	for prefix in keys:
		var map: Dictionary = keys[prefix]
		for act in map:
			var act_name: String = prefix + act
			if InputMap.has_action(act_name):
				InputMap.erase_action(act_name)
			InputMap.add_action(act_name, 0.3)
			for code in map[act]:
				var ev := InputEventKey.new()
				ev.keycode = code
				InputMap.action_add_event(act_name, ev)
			if axes.has(act):
				var jm := InputEventJoypadMotion.new()
				jm.device = device
				jm.axis = axes[act][0]
				jm.axis_value = axes[act][1]
				InputMap.action_add_event(act_name, jm)
			# (Y, as every prompt says; RB too, as it always was)
			for b in (pad[act] if pad[act] is Array else [pad[act]]):
				var jb := InputEventJoypadButton.new()
				jb.device = device
				jb.button_index = b
				InputMap.action_add_event(act_name, jb)
		device += 1
	# Restart and skip-to-climb are dev keys: Ctrl+Shift with them, so a stray R
	# from P1's side of the keyboard can't throw a pour away (Start again is in
	# the pause menu).
	for pair in [["skyline", KEY_TAB], ["restart", KEY_R, true], ["dev_climb", KEY_F1, true], ["toggle_shake", KEY_F2], ["toggle_sound", KEY_F3], ["toggle_perf", KEY_F4], ["cycle_look", KEY_F6]]:
		if InputMap.has_action(pair[0]):
			InputMap.erase_action(pair[0])
		InputMap.add_action(pair[0])
		var e := InputEventKey.new()
		e.keycode = pair[1]
		if pair.size() > 2:
			e.ctrl_pressed = true
			e.shift_pressed = true
		InputMap.action_add_event(pair[0], e)

var env: Environment
var sky_mat: ShaderMaterial
var sun: DirectionalLight3D

func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/sky.gdshader")
	sky_mat = sm
	# A pour-day morning in Brisbane: blue sky with scattered fair-weather
	# cloud, the haze over the river, a high, hard sun from the north-east
	sm.set_shader_parameter("sky_top", Color("3a78c9"))
	sm.set_shader_parameter("sky_horizon", Color("cfdfe8"))
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.3
	# (only what's really bright glows: floodlights, lit windows, lamps, the
	# hammer, not the pale concrete and the sky)
	env.glow_hdr_threshold = 1.2
	env.fog_enabled = true
	env.fog_density = 0.00015   # (a light haze: the city 6 km off still shows)
	env.fog_light_color = Color("cfdfe8")
	env.fog_sky_affect = 0.0
	# (the haze takes the sky's colour, so far off goes soft and pale)
	env.fog_aerial_perspective = 0.35
	# The day's finishing grade (Story.LIGHTS): a touch of contrast and colour
	env.adjustment_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_color = Color("fff2df")
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 160.0
	far_shadows(false)
	sun.rotation_degrees = Vector3(-42, -24, 0)
	_day_q = sun.quaternion
	add_child(sun)
	# Cloud shadows drift across the site with the day's cover (look.gdshaderinc),
	# things standing on the ground or the deck darken a touch at the base
	RenderingServer.global_shader_parameter_set("look_wind", Vector2(2.6, 1.1))
	RenderingServer.global_shader_parameter_set("look_base", 0.22)
	# Mist sits low over the river (thick at dawn, lifting by day)
	env.fog_height = Surrounds.RIVER_Y + 1.6
	if spire:
		# (Spire's river is 21 m under the Ann St kerb: the ground mist sits on it, not up at the street)
		env.fog_height = float(SpireSite.d.get("river_ahd", 0.3)) - SpireSite.street + 1.6
	LookFx.vignette(self)
	Look.cur = Look.pick(int(Settings.value("look")))
	apply_graphics()

## Graphics: Full or Lite (Settings, or `--graphics=lite` / `full` to try one).
## Full: 4x soft edges, contact shadows (the dark where a thing meets the
## deck, so nothing floats), glow. Lite: those off, the 3D drawn a little
## smaller and scaled up, a smaller shadow map, and the close-ups and the
## street band drawn every other frame.
var lite := false

func apply_graphics() -> void:
	lite = int(Settings.value("graphics")) == 1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--graphics="):
			lite = arg.substr(11) == "lite"
	var aa := Viewport.MSAA_DISABLED if lite else Viewport.MSAA_4X
	var vp := get_viewport()
	vp.msaa_3d = aa
	vp.scaling_3d_scale = 0.8 if lite else 1.0
	# Lite: FXAA takes the jagged edges off for next to nothing, and FSR
	# scales the smaller picture up sharper than a plain stretch
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if lite else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if lite else Viewport.SCALING_3D_MODE_BILINEAR
	# (blob shadows under the crew and the trucks, where Lite's soft shadows
	# would leave them floating)
	LookFx.lite = lite
	for b in get_tree().get_nodes_in_group("look_blob"):
		(b as Node3D).visible = lite
	env.glow_enabled = not lite
	env.ssao_enabled = not lite
	env.ssao_radius = 0.7
	env.ssao_intensity = 1.6
	env.ssao_power = 1.4
	env.ssao_detail = 0.3
	env.ssao_light_affect = 0.25
	RenderingServer.directional_shadow_atlas_set_size(2048 if lite else 4096, true)
	# (the look sets the glow and Comic Ink's lines, which Lite leaves off)
	Look.apply(self, Look.cur)

## On Full graphics, a pour that's run under 40 fps for 10 seconds straight
## drops to Lite (once a session, kept, and said on screen): a laptop on a
## TV shouldn't have to find the setting mid-pour.
const SLOW_FPS := 40.0
const SLOW_FOR := 10.0
var _slow_t := 0.0
var _slow_done := false
func _watch_fps(delta: float) -> void:
	if _slow_done or lite or autotest or DisplayServer.get_name() == "headless" or phase != "pour" or get_tree().paused:
		return
	_slow_t = (_slow_t + delta) if Engine.get_frames_per_second() < SLOW_FPS else 0.0
	if _slow_t >= SLOW_FOR:
		_slow_done = true
		Settings.put("graphics", 1)
		apply_graphics()
		hud.toast("Running slow: switched to Lite graphics (Smoko > Settings to change back)", 4.0)

## A new look's on (look.gd): the light's drawn again with its multipliers.
func relight() -> void:
	_day_shown = -1.0

## Flick to the next look (F6), and keep it.
func next_look() -> void:
	Look.apply(self, (Look.cur + 1) % Look.KEYS.size())
	Settings.put("look", Look.cur)
	if hud != null:
		hud.toast("Look: %s" % Look.NAMES[Look.cur], 1.6)

## The close-ups cost a whole extra drawing of the site each (shadows and
## all). On Lite, or with more than one up, each is drawn every other frame,
## turn about; the street band too on Lite.
func _pace_views() -> void:
	if perf != null and "views" in perf._off:
		return
	var boxes: Array = []
	if _inset_layer != null:
		for c in _inset_layer.get_children():
			if c is SubViewportContainer and (c as Control).visible and c.get_child_count() > 0 and c.get_child(0) is SubViewport:
				boxes.append(c)
	var half := lite or boxes.size() > 1
	for i in boxes.size():
		var v: SubViewport = boxes[i].get_child(0)
		if half:
			v.render_target_update_mode = SubViewport.UPDATE_ONCE if (_frames + i) % 2 == 0 else SubViewport.UPDATE_DISABLED
		else:
			v.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	if band_view != null and band_box != null and band_box.visible:
		if lite:
			band_view.render_target_update_mode = SubViewport.UPDATE_ONCE if _frames % 2 == 1 else SubViewport.UPDATE_DISABLED
		else:
			band_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE

## The sun's shadow is the dearest thing drawn. From the site camera, well
## back and looking down, two passes look the same as four, and the boats,
## the ferry terminal and the 4x4 park are too far off for theirs to show.
## Knock-off (explore.gd) walks right up to them, so it asks for the lot.
const FAR_CASTERS := ["OnTheRiver", "Park4x4", "Terminal", "CityCatRun"]

func far_shadows(on: bool) -> void:
	# (and on site the shadow only has to reach as far as the camera looks,
	# so it's spread over less ground and comes out crisper)
	sun.directional_shadow_max_distance = 160.0 if on else 100.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if on else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	for nm in FAR_CASTERS:
		var at := find_child(nm, true, false)
		if at == null:
			continue
		var all: Array = at.find_children("*", "GeometryInstance3D", true, false)
		all.append(at)
		for n in all:
			var g := n as GeometryInstance3D
			if g == null:
				continue
			if on:
				if g.has_meta("cast"):
					g.cast_shadow = g.get_meta("cast")
					g.remove_meta("cast")
			elif g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				g.set_meta("cast", g.cast_shadow)
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ------------------------------------------------------------------ the dawn pour

## Big pours start before sunrise, so the trucks aren't stuck in the morning
## traffic and the slab's in before the heat. Level 8 is one: the first truck
## at 5:10 under the floodlights, the river still black, and the sun comes up
## over Bulimba (east-south-east, across the river) as the slab fills, so the
## sky's the pour clock. `--dawn` makes the start level a dawn pour.
const DAWN_LEVEL := 7
const DAWN_FROM := 5 * 60 + 10   # 5:10 am, in minutes
const DAWN_LEN := 55.0           # ...to 6:05, full morning, over the pour
const SUNRISE_U := 0.5           # 5:38
## [u, sky top, horizon, sun colour, sun energy, ambient, sun elevation (deg)]
const DAWN_KEYS := [
	# (the ambient is the sky's own light times this, and the 5 AM sky is nearly black: at 0.12 everything
	# outside the floodlights' pools was pure black. A good deal more of that dark blue reads as night
	# you can still see the street by.)
	[0.0, Color("070b1e"), Color("1a2140"), Color("ff8c50"), 0.0, 1.1, -6.0],
	[0.3, Color("162250"), Color("c97a62"), Color("ff8c50"), 0.15, 0.6, 0.0],
	[0.5, Color("2f4f8e"), Color("f0a868"), Color("ffb070"), 0.6, 0.35, 6.0],
	[0.75, Color("3568b0"), Color("e6cdb0"), Color("ffdcb0"), 0.95, 0.5, 20.0],
	[1.0, Color("3a78c9"), Color("cfdfe8"), Color("fff2df"), 1.2, 0.6, 42.0],
]
var _day_u := 1.0
var _day_shown := -1.0
var _day_q := Quaternion.IDENTITY   # the sun's usual morning angle
var _floods: Array = []             # {light, head, deck}
var _floods_on := false
var _dawn_flag := OS.get_cmdline_user_args().has("--dawn")

func is_dawn() -> bool:
	return bool(cfg.get("dawn", false))

## The clock on a dawn pour, as "5:38 AM".
func dawn_clock() -> String:
	var m := DAWN_FROM + int(_day_u * DAWN_LEN)
	return "%d:%02d AM" % [m / 60, m % 60]

func _build_floods() -> void:
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = Color("fff6dc")
	lamp.emission_enabled = true
	lamp.emission = Color("fff1d0")
	lamp.emission_energy_multiplier = 4.0
	var mast := F.mat("steel")
	# Two on the scaffold at the deck's corners (they climb with it), two on
	# towers over the truck bay and the pump
	var spots := [
		[Vector3(SC.x - BW * 0.5 - 1.2, 0, SC.z + BD * 0.5 + 1.2), true],
		[Vector3(SC.x + BW * 0.5 + 1.2, 0, SC.z - BD * 0.5 - 1.2), true],
		[Vector3(-22.0, 0, 18.0), false],
		[Vector3(12.0, 0, 18.0), false],
	]
	if spire:
		# (Spire's pump, hopper and trucks are at the Ann St kerb, not where Riverlight's yard is: its two
		# ground floods stand against the podium wall either side of the pump and light the kerb. They
		# used to stand at Riverlight's spots, and the street was pitch black at 5 AM.)
		# (off the podium's street edge itself, not the riser: the line's about to move inside the building)
		for i in 2:
			var fx: float = LineScript.PUMP_POS.x - 7.0 if i == 0 else LineScript.BAY.x + 9.0
			var to: Vector3 = (LineScript.PUMP_POS + Vector3(1.0, 0, 1.5)) if i == 0 else (LineScript.BAY + Vector3(-1.0, 0, 1.5))
			var wall: float = maxf(SpireSite.boundary_z(fx), SpireSite.podium_z(fx - 1.0, fx + 1.0) + 0.05)
			spots[2 + i] = [Vector3(fx, 0, wall + 0.5), false, to]
	for sp in spots:
		var at: Vector3 = sp[0]
		var deck: bool = sp[1]
		var n := Node3D.new()
		n.position = at
		add_child(n)
		var h := 6.0 if deck else 10.0
		n.add_child(F.box(Vector3(0.18, h, 0.18), mast, Vector3(0, h * 0.5, 0)))
		var head := F.box(Vector3(1.4, 0.7, 0.3), lamp, Vector3(0, h, 0))
		n.add_child(head)
		var l := SpotLight3D.new()
		l.light_color = Color("fff1d6")
		l.light_energy = 7.0
		l.spot_range = 60.0
		l.spot_angle = 58.0
		l.shadow_enabled = false
		l.position = Vector3(0, h + 0.2, 0)
		n.add_child(l)
		var aim: Vector3 = (Vector3(SC.x, 0, SC.z) if deck else (sp[2] if sp.size() > 2 else Vector3(-4.0, 0, 26.0))) - at
		if sp.size() > 2:
			l.spot_angle = 68.0
		l.look_at_from_position(l.global_position, l.global_position + Vector3(aim.x, -h * (0.9 if deck else 1.4), aim.z), Vector3.UP)
		head.look_at_from_position(head.global_position, head.global_position + Vector3(aim.x, -h, aim.z), Vector3.UP)
		n.visible = false
		_floods.append({"node": n, "light": l, "deck": deck})

## Lights the world for `u` of the way from 5:10 am (0) to full morning (1).
func _apply_daylight(u: float) -> void:
	if absf(u - _day_shown) < 0.002:
		return
	_day_shown = u
	var i := 0
	while i < DAWN_KEYS.size() - 2 and u > DAWN_KEYS[i + 1][0]:
		i += 1
	var a: Array = DAWN_KEYS[i]
	var b: Array = DAWN_KEYS[i + 1]
	var w := clampf((u - a[0]) / (b[0] - a[0]), 0.0, 1.0)
	var horizon: Color = (a[2] as Color).lerp(b[2], w)
	sky_mat.set_shader_parameter("sky_top", (a[1] as Color).lerp(b[1], w))
	sky_mat.set_shader_parameter("sky_horizon", horizon)
	env.fog_light_color = horizon
	env.ambient_light_energy = lerpf(a[5], b[5], w) * Look.k("amb")
	sun.light_color = (a[3] as Color).lerp(b[3], w)
	sun.light_energy = lerpf(a[4], b[4], w)
	var elev := deg_to_rad(lerpf(a[6], b[6], w))
	var east := Vector3(-1.0, 0.0, -0.45).normalized()
	var to_sun := east * cos(elev) + Vector3.UP * sin(elev)
	var q := Basis.looking_at(-to_sun, Vector3.UP).get_rotation_quaternion()
	# (from the low dawn sun round to the usual morning one over the last quarter)
	sun.quaternion = q.slerp(_day_q, clampf((u - 0.75) / 0.25, 0.0, 1.0))

var _light_now: Array = []   # the story light as last shown ([] after a dawn pour)

## Every day but the dawn pour: the light for that day in the tower's story,
## eased in from the last one, and on the storm day the sky closing in as the
## shower comes and lifting after it.
## The pick screen and its river flight: golden hour, little haze.
func picking() -> bool:
	if _card_cam.size() >= 6:
		return not _card_day
	return (phase == "roles" or phase == "select") and is_instance_valid(selector) and (selector.page == "tower" or selector.page == "arrive")

## The river flight to the floor pick: the city is the picture, so it gets the pick's light haze (not
## the deck's, which pales everything beyond the fence).
func _flying_in() -> bool:
	return is_instance_valid(selector) and selector.arriving

func _update_story_light(delta: float) -> void:
	var want: Array = Story.LIGHTS["morning"] if tutorial else Story.light(story_k(k))
	if picking():
		want = Story.LIGHTS["golden"]
		if spire:
			# (Spire's river views are judged against clear-day photos: a blue sky and a higher sun off
			# to one side, keeping some of the golden warmth)
			want = Story.mix(want, Story.LIGHTS["midmorning"], 0.6)
			want[0] = Color("2f6fd0")
			want[1] = Color("d3dbdc")       # (the horizon lights the fog and the shade: blue here turns the whole city blue)
	if cfg.get("rain", false) and not tutorial:
		var t0: float = cfg["rain_at"]
		var t1: float = t0 + float(cfg["rain_len"])
		var clock := pour_clock if phase == "pour" else (t1 + 99.0 if phase in ["screed", "cure", "topout"] else 0.0)
		var f := smoothstep(t0 - 25.0, t0, clock) * (1.0 - smoothstep(t1, t1 + 25.0, clock))
		want = Story.mix(want, Story.LIGHTS["storm"], f)
	if _light_now.is_empty():
		_light_now = Story.LIGHTS["morning"]
	if _light_snap and not picking():
		_light_snap = false
		_light_now = want
	_light_now = Story.mix(_light_now, want, minf(1.0, delta * 0.6))
	var l := _light_now
	# (Warm Haze: the sky and the sun lean golden, but not under a grey sky)
	var wk := Look.warm() * (1.0 - smoothstep(0.6, 0.95, float(l[8])))
	if wk > 0.0:
		var gold: Array = Story.LIGHTS["golden"]
		l = l.duplicate()
		for i in 3:
			l[i] = (l[i] as Color).lerp(gold[i], wk)
	sky_mat.set_shader_parameter("sky_top", l[0])
	sky_mat.set_shader_parameter("sky_horizon", l[1])
	sky_mat.set_shader_parameter("cover", l[8])
	_set_clouds(float(l[8]))
	env.fog_height_density = MIST_DAY
	env.fog_light_color = l[1]
	env.fog_density = l[7] * _haze_k() * Look.k("haze") * (0.25 if picking() or _flying_in() else 1.0)
	env.adjustment_contrast = l[9] * Look.k("con")
	env.adjustment_saturation = l[10] * Look.k("sat")
	env.ambient_light_energy = l[4] * Look.k("amb")
	sun.light_color = l[2]
	sun.light_energy = l[3]
	var elev := deg_to_rad(l[5])
	var dir: Vector2 = (l[6] as Vector2).normalized()
	var to_sun := Vector3(dir.x, 0.0, dir.y) * cos(elev) + Vector3.UP * sin(elev)
	sun.quaternion = Basis.looking_at(-to_sun, Vector3.UP).get_rotation_quaternion()
	# (the street lights come on as the sun goes down on top-out day)
	Street.set_lit(1.0 - smoothstep(4.0, 12.0, l[5]))
	Wildlife.dawn = 0.0
	if pour != null and pour.smat != null:
		pour.smat.set_shader_parameter("low_light", 0.0)
	_day_shown = -1.0

## River mist (env.fog_height_density under fog_height, just over the water):
## thick before sunrise on the dawn pour, a light breath the rest of the time.
const MIST_DAWN := 0.45
const MIST_DAY := 0.1

var _clouds_shown := -1.0
var _deck_shown := -999.0

## Cloud shadows from the sky's cover (0 clear .. 1 overcast): patchy and
## darkest at half cover, gone again under a full overcast.
func _set_clouds(cover: float) -> void:
	var k := 0.45 * smoothstep(0.1, 0.45, cover) * (1.0 - smoothstep(0.75, 0.95, cover))
	if absf(k - _clouds_shown) > 0.005:
		_clouds_shown = k
		RenderingServer.global_shader_parameter_set("look_clouds", k)
	var d := deck_top()
	if absf(d - _deck_shown) > 0.01:
		_deck_shown = d
		RenderingServer.global_shader_parameter_set("look_deck", d)

## The background beyond the fence sits back: a little more haze than the
## plain light gives, so the city and the river go calm and pale behind the
## site. Not in Knock-off, where you drive out into it.
const HAZE_K := 2.6

func _haze_k() -> float:
	return 1.0 if explore != null else HAZE_K

func _update_daylight(delta: float) -> void:
	_update_weather_fx(delta)
	if not is_dawn() and _day_u >= 1.0:
		if _floods_on:
			_floods_on = false
			for f in _floods:
				(f["node"] as Node3D).visible = false
		_update_story_light(delta)
		return
	_light_now = []
	env.fog_density = 0.00015 * _haze_k() * Look.k("haze") * (0.25 if picking() else 1.0)
	# (grey before sunrise, the colour coming up with the sun)
	env.adjustment_contrast = 1.04 * Look.k("con")
	env.adjustment_saturation = lerpf(0.82, 1.06, smoothstep(0.2, 1.0, _day_u)) * Look.k("sat")
	sky_mat.set_shader_parameter("cover", 0.42)
	_set_clouds(0.42)
	env.fog_height_density = lerpf(MIST_DAWN, MIST_DAY, smoothstep(0.3, 1.0, _day_u))
	if not is_dawn():
		_day_u = move_toward(_day_u, 1.0, delta * 0.5)
	else:
		match phase:
			"pour":
				_day_u = maxf(_day_u, minf(1.0, _filled_ratio()))
			"screed", "cure", "topout":
				_day_u = move_toward(_day_u, 1.0, delta * 0.25)
			_:
				_day_u = 0.0
	_apply_daylight(_day_u)
	if pour != null and pour.smat != null:
		pour.smat.set_shader_parameter("low_light", 1.0 - smoothstep(0.35, 0.8, _day_u))
	# (the street lights stay on till the sun's well up)
	Street.set_lit(1.0 - smoothstep(0.3, 0.6, _day_u) if is_dawn() else 0.0)
	# (and the possums are still out)
	Wildlife.dawn = 1.0 - smoothstep(0.3, 0.6, _day_u) if is_dawn() else 0.0
	var want := is_dawn() and _day_u < SUNRISE_U and phase in ["columns", "deck", "inspect", "pour"]
	if want != _floods_on:
		if _floods.is_empty():
			_build_floods()
		_floods_on = want
		for f in _floods:
			(f["node"] as Node3D).visible = want
		if not want and phase == "pour":
			sfx.hit("thunk")
			hud.toast("%s · sun's up over Bulimba. Floodlights off." % dawn_clock(), 3.0)
	if _floods_on:
		for f in _floods:
			if f["deck"]:
				(f["node"] as Node3D).position.y = work_y

# ------------------------------------------------------------------ weather touches

## Rain bouncing off the deck while it pours down, everything that faces the
## sky going dark and glossy and then drying off (the `wetness` shader global,
## toon.gdshader and ground.gdshader), and on a windy day leaves and grit
## blowing across the site.
var _splash: CPUParticles3D
var _rain_low: CPUParticles3D   # the same shower down at the street, for the street band
var _blow: CPUParticles3D
var _wet := 0.0
var _wet_shown := -1.0

func _build_weather_fx() -> void:
	_splash = CPUParticles3D.new()
	_splash.amount = 220
	_splash.lifetime = 0.3
	_splash.emitting = false
	_splash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_splash.emission_box_extents = Vector3(BW * 0.5, 0.02, BD * 0.5)
	_splash.direction = Vector3.UP
	_splash.spread = 35.0
	_splash.initial_velocity_min = 0.8
	_splash.initial_velocity_max = 1.8
	_splash.gravity = Vector3(0, -9.8, 0)
	_splash.scale_amount_min = 0.6
	_splash.scale_amount_max = 1.2
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.08
	sm.radial_segments = 6
	sm.rings = 3
	sm.material = F.flat_mat(Color(0.85, 0.9, 0.97, 0.7))
	(sm.material as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_splash.mesh = sm
	_splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_splash)
	_rain_low = rain.duplicate() as CPUParticles3D
	_rain_low.emitting = false
	_rain_low.amount = 500
	_rain_low.emission_box_extents = Vector3(26, 0.5, 18)
	_rain_low.position = Vector3(14.0, 17.0, 10.0)
	_rain_low.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rain_low)
	_blow = CPUParticles3D.new()
	_blow.amount = 36
	_blow.lifetime = 3.5
	_blow.emitting = false
	_blow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_blow.emission_box_extents = Vector3(22.0, 3.0, 2.0)
	# (a northerly: it blows from the river side of the site to the south)
	_blow.direction = Vector3(0.25, 0.08, -1.0)
	_blow.spread = 14.0
	_blow.initial_velocity_min = 6.0
	_blow.initial_velocity_max = 10.0
	_blow.gravity = Vector3(0, -0.6, 0)
	_blow.angular_velocity_min = -540.0
	_blow.angular_velocity_max = 540.0
	_blow.particle_flag_rotate_y = true
	_blow.scale_amount_min = 0.7
	_blow.scale_amount_max = 1.4
	_blow.color = Color("7a6a3e")
	_blow.hue_variation_min = -0.06
	_blow.hue_variation_max = 0.08
	var lm := BoxMesh.new()
	lm.size = Vector3(0.09, 0.01, 0.05)
	var lmat := F.flat_mat(Color.WHITE)
	lmat.vertex_color_use_as_albedo = true
	lm.material = lmat
	_blow.mesh = lm
	_blow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_blow)

func _update_weather_fx(delta: float) -> void:
	if _splash == null:
		return
	var raining: bool = rain != null and rain.emitting
	_splash.emitting = raining
	# (the deck's shower starts well above it, so it never gets down to the
	# street once the deck's a few floors up: it falls there too)
	_rain_low.emitting = raining and work_y > 4.0
	if raining:
		_splash.position = Vector3(SC.x, deck_top() + 0.04, SC.z)
	# Soaked in a few seconds of a downpour, dry again a minute and a half after
	_wet = move_toward(_wet, 1.0, delta * 0.2) if raining else move_toward(_wet, 0.0, delta * 0.011)
	if explore != null or phase in ["roles", "select"]:
		_wet = 0.0
	if absf(_wet - _wet_shown) > 0.004 or (_wet == 0.0 and _wet_shown != 0.0):
		_wet_shown = _wet
		RenderingServer.global_shader_parameter_set("wetness", _wet)
	var windy: bool = explore == null and climb != null and phase in ["climb", "columns", "deck", "inspect", "pour", "screed"] and (bool(cfg.get("gusty", false)) or climb.wind_gust > 45.0)
	_blow.emitting = windy
	if windy:
		_blow.position = Vector3(SC.x, work_y + 2.5, SC.z + BD * 0.5 + 14.0)

# ------------------------------------------------------------------ sign the slab

## The top slab's last wet corner, before it goes off: everyone signs it. A
## square each, one per job: people draw on their phone (or with the stick and
## A on a keyboard or pad, X when done), bots and anyone who doesn't draw leave
## a handprint, and each square gets its name pressed in under it. It stays in
## the roof for the fly-past and the skyline view.
const INK_PX := Vector2i(768, 512)
const INK_SIZE := Vector2(6.0, 4.0)        # m on the slab
const INK_TIME := 35.0                     # s at most
const INK_BOTS := 3.0                      # s for an all-bot crew
const INK_R := 7                           # px, the groove's radius
const INK_ADMIRE := 6.0                   # s on the finished signatures before the report
var _ink_rim: Image                        # the light edge each groove throws up
var _ink_cut: Image                        # the groove itself
var _ink_img: Image
var _ink_tex: ImageTexture
var _ink_node: Node3D
var _ink_dirty := false
var _ink_last := {}                        # player -> last point (cell 0..1), or absent
var _ink_drew := {}                        # player -> they've drawn something
var _ink_done := {}                        # player -> said they're finished
var _ink_cursor := {}                      # player -> cursor for stick drawing (cell 0..1)
var _ink_marks := {}                       # player -> MeshInstance3D, the stick cursor
var _ink_saved := []                       # [cam_pitch, cam_yaw] before the close-up
var _ink_signers: Array = []               # the people signing (never the bots), in square order
var _ink_sealed := -1.0                    # phase_t when it was pressed in, or -1

func ink_centre() -> Vector3:
	# (the front corner away from the boom tower, clear of the end hose
	# where the boom rests)
	return Vector3(SC.x - BW * 0.5 + INK_SIZE.x * 0.5 + 2.0, level_y(floors()) + 0.07, SC.z + BD * 0.5 - INK_SIZE.y * 0.5 - 1.0)

func ink_left() -> float:
	return maxf(0.0, (INK_BOTS if crew.humans().is_empty() else INK_TIME) - phase_t) if phase == "sign" and _ink_sealed < 0.0 else 0.0

## Each signer's square: up to three to a row, as big as fits, rows centred
## (one person gets one big square in the middle).
func _ink_cell(p) -> Rect2i:
	var i := _ink_signers.find(p)
	var n := maxi(1, _ink_signers.size())
	var cols := mini(n, 3)
	var rows := (n + 2) / 3
	var sz := mini(INK_PX.x / cols, INK_PX.y / rows)
	var in_row := cols if i / 3 < rows - 1 else n - (rows - 1) * 3
	var x0 := (INK_PX.x - sz * in_row) / 2
	var y0 := (INK_PX.y - sz * rows) / 2
	return Rect2i(x0 + (i % 3) * sz, y0 + (i / 3) * sz, sz, sz)

func _start_sign() -> void:
	# Only the people playing sign it. No one playing, no signing.
	_ink_signers = []
	for p in humans():
		if not p.bot:
			_ink_signers.append(p)
	if _ink_signers.is_empty() and autotest and shot_dir != "":
		_ink_signers = [crew.crew["boom"]]   # (dev: a stand-in, so a screenshot shows a drawing)
	if _ink_signers.is_empty():
		_finish_screed()
		return
	_ink_sealed = -1.0
	_ink_rim = Image.create(INK_PX.x, INK_PX.y, false, Image.FORMAT_RGBA8)
	_ink_cut = Image.create(INK_PX.x, INK_PX.y, false, Image.FORMAT_RGBA8)
	_ink_img = Image.create(INK_PX.x, INK_PX.y, false, Image.FORMAT_RGBA8)
	_ink_tex = ImageTexture.create_from_image(_ink_img)
	_ink_node = Node3D.new()
	_ink_node.position = ink_centre()
	building.add_child(_ink_node)
	var q := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = INK_SIZE
	q.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_texture = _ink_tex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 1.0
	q.material_override = m
	_ink_node.add_child(q)
	# Each square's name, pressed in along its bottom edge
	for p in _ink_signers:
		var cell := _ink_cell(p)
		var lab := Label3D.new()
		lab.text = String(p.char_name).to_upper()
		lab.font_size = 64 if cell.size.x <= 256 else 96
		lab.pixel_size = 0.004
		lab.modulate = Color("5f5a52")
		lab.outline_size = 0
		lab.rotation_degrees = Vector3(-90, 0, 0)
		var cx := (cell.position.x + cell.size.x * 0.5) / float(INK_PX.x) - 0.5
		var cz := (cell.position.y + cell.size.y * 0.9) / float(INK_PX.y) - 0.5
		lab.position = Vector3(cx * INK_SIZE.x, 0.01, cz * INK_SIZE.y)
		_ink_node.add_child(lab)
	_ink_last = {}
	_ink_drew = {}
	_ink_done = {}
	_ink_cursor = {}
	for p in players:
		if p.bot:
			_ink_done[p] = true
	_ink_saved = [cam_pitch, cam_yaw]
	# (the slab report comes up once it's signed)
	hud.card_away = true
	hud.toast("Sign the slab! Draw on your phone (keyboard: stick and A, X when done)", 4.0)
	sfx.hit("chime")
	_set_phase("sign")

## A point of someone's drawing, 0..1 across their square (as the phone's
## square), into the part of it above the name.
func _ink_map(at: Vector2) -> Vector2:
	return Vector2(0.04 + clampf(at.x, 0.0, 1.0) * 0.92, 0.04 + clampf(at.y, 0.0, 1.0) * 0.8)

## A point of someone's drawing, `at` 0..1 across their square.
func ink_point(p, at: Vector2) -> void:
	if phase != "sign" or p == null or _ink_done.get(p, false) or not _ink_signers.has(p):
		return
	var cell := _ink_cell(p)
	at = _ink_map(at)
	var px := Vector2(cell.position) + at * Vector2(cell.size)
	var last = _ink_last.get(p)
	if last == null:
		_ink_stamp(px)
	else:
		var a: Vector2 = Vector2(cell.position) + (last as Vector2) * Vector2(cell.size)
		var n := maxi(1, int(a.distance_to(px) / 2.0))
		for i in n:
			_ink_stamp(a.lerp(px, float(i + 1) / n))
	_ink_last[p] = at
	_ink_drew[p] = true

func ink_up(p) -> void:
	_ink_last.erase(p)

func ink_clear(p) -> void:
	if phase != "sign" or p == null or _ink_done.get(p, false) or not _ink_signers.has(p):
		return
	var cell := _ink_cell(p)
	_ink_rim.fill_rect(cell, Color(0, 0, 0, 0))
	_ink_cut.fill_rect(cell, Color(0, 0, 0, 0))
	_ink_last.erase(p)
	_ink_drew.erase(p)
	_ink_dirty = true

func ink_done(p) -> void:
	if phase == "sign" and p != null:
		_ink_done[p] = true
		_ink_last.erase(p)

## One dab of the groove: a light rim thrown up down-right, the cut darker.
func _ink_stamp(c: Vector2) -> void:
	var r := INK_R
	for dy in range(-r - 2, r + 3):
		for dx in range(-r - 2, r + 3):
			var x := int(c.x) + dx
			var y := int(c.y) + dy
			if x < 0 or y < 0 or x >= INK_PX.x or y >= INK_PX.y:
				continue
			var d := Vector2(dx, dy).length()
			if d <= r - 1:
				_ink_cut.set_pixel(x, y, Color(0.36, 0.34, 0.31, 0.92))
			var dr := Vector2(dx - 2, dy - 2).length()
			if dr <= r:
				_ink_rim.set_pixel(x, y, Color(0.80, 0.78, 0.74, 0.85))
	_ink_dirty = true

## A handprint in the middle of someone's square.
func _ink_hand(p) -> void:
	var cell := _ink_cell(p)
	var c := Vector2(cell.position) + Vector2(cell.size) * Vector2(0.5, 0.5)
	var rot := randf_range(-0.4, 0.4)
	var parts := [[Vector2(0, 18), Vector2(34, 40)], [Vector2(-34, -38), Vector2(8, 22)], [Vector2(-13, -52), Vector2(8, 24)],
		[Vector2(10, -53), Vector2(8, 24)], [Vector2(31, -42), Vector2(7, 20)], [Vector2(48, 8), Vector2(7, 18)]]
	for part in parts:
		var at: Vector2 = c + (part[0] as Vector2).rotated(rot)
		var rr: Vector2 = part[1]
		var step := 6.0
		var y := -rr.y
		while y <= rr.y:
			var x := -rr.x
			while x <= rr.x:
				if (x * x) / (rr.x * rr.x) + (y * y) / (rr.y * rr.y) <= 1.0:
					_ink_stamp(at + Vector2(x, y).rotated(rot))
				x += step
			y += step

func _update_sign(delta: float) -> void:
	# Close in over the square, looking down on it
	cam_pitch = lerpf(cam_pitch, 1.05, minf(1.0, delta * 2.0))
	# Pressed in: a few seconds to take it in before the report comes back
	if _ink_sealed >= 0.0:
		var held := phase_t - _ink_sealed
		if held > (INK_ADMIRE if not crew.humans().is_empty() else 1.0) or (_human_a and held > 1.5):
			_end_sign()
		return
	if autotest and shot_dir != "":
		# (dev: the boom bot "draws" a star, so a screenshot shows a drawing
		# beside the handprints)
		var pb = crew.crew["boom"]
		var u := clampf(phase_t / 2.0, 0.0, 1.0)
		var pts: Array = []
		for i in 6:
			var a := -PI * 0.5 + i * TAU * 2.0 / 5.0
			pts.append(Vector2(0.5, 0.5) + Vector2(cos(a), sin(a)) * 0.42)
		var at: float = u * 5.0
		var seg := mini(4, int(at))
		_ink_done[pb] = false
		ink_point(pb, (pts[seg] as Vector2).lerp(pts[seg + 1], at - seg))
		_ink_done[pb] = true
	# Stick drawing for everyone not on a phone
	for p in humans():
		if p.remote_id >= 0 or _ink_done.get(p, false):
			if _ink_marks.has(p):
				(_ink_marks[p] as Node3D).visible = false
			continue
		var cur: Vector2 = _ink_cursor.get(p, Vector2(0.5, 0.5))
		var mv: Vector2 = p.move_input()
		cur = (cur + mv * delta * 0.6).clamp(Vector2.ZERO, Vector2.ONE)
		_ink_cursor[p] = cur
		if p.action_held():
			ink_point(p, cur)
		else:
			ink_up(p)
		if p.alt_pressed():
			ink_done(p)
		if not _ink_marks.has(p):
			var mk := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.09
			sm.height = 0.18
			mk.mesh = sm
			mk.material_override = F.color_mat(p.tag_color)
			_ink_node.add_child(mk)
			_ink_marks[p] = mk
		var cell := _ink_cell(p)
		var uv := (Vector2(cell.position) + _ink_map(cur) * Vector2(cell.size)) / Vector2(INK_PX)
		(_ink_marks[p] as Node3D).visible = true
		(_ink_marks[p] as Node3D).position = Vector3((uv.x - 0.5) * INK_SIZE.x, 0.08, (uv.y - 0.5) * INK_SIZE.y)
		p.cue("A", "Draw", -1.0, false)
		p.cue("X", "Done", -1.0, false)
	var all_done := true
	for p in humans():
		if not _ink_done.get(p, false):
			all_done = false
	if all_done and phase_t > (INK_BOTS if crew.humans().is_empty() else 1.0) or ink_left() <= 0.0:
		_seal_sign()
	if _ink_dirty:
		_ink_dirty = false
		_ink_img.copy_from(_ink_rim)
		_ink_img.blend_rect(_ink_cut, Rect2i(Vector2i.ZERO, INK_PX), Vector2i.ZERO)
		_ink_tex.update(_ink_img)

## Everyone's in (or time's up): a handprint for anyone who didn't draw,
## then it holds on the finished square for a moment.
func _seal_sign() -> void:
	for p in _ink_signers:
		if not _ink_drew.get(p, false):
			_ink_hand(p)
		_ink_done[p] = true
		_ink_last.erase(p)
	for p in _ink_marks:
		(_ink_marks[p] as Node3D).queue_free()
	_ink_marks = {}
	_ink_img.copy_from(_ink_rim)
	_ink_img.blend_rect(_ink_cut, Rect2i(Vector2i.ZERO, INK_PX), Vector2i.ZERO)
	_ink_tex.update(_ink_img)
	_ink_sealed = phase_t
	sfx.hit("chime")
	hud.toast("Signed. That's up there as long as Riverlight stands.", INK_ADMIRE - 0.5)

func _end_sign() -> void:
	if not _ink_saved.is_empty():
		cam_pitch = _ink_saved[0]
	hud.card_away = false
	sfx.hit("ding")
	_finish_screed()

## The screed's done: the slab goes off and the report comes up.
func _finish_screed() -> void:
	_lock_slab(k)
	pour.visible = false
	sfx.hit("ding")
	_set_phase("cure")

# ------------------------------------------------------------------ the fly-past

## Topped out: a CityCat comes down the river past Riverlight, the camera
## rides behind it, then lifts off the water, up the tower to the signed
## corner of the roof. Any A skips it.
const FLY_T := 24.0                        # (lands on the signatures at 18 s, then holds there)
## [s, camera (surroundings frame: from Riverlight's middle, x west, z north)]
## (the first two ride behind the boat and out on the river side, so it's
## in the shot, between the camera and the tower)
const FLY_BOAT := Vector3(420, Surrounds.RIVER_Y, -400)    # where the boat starts, going downstream at 12 m/s
const FLY_KEYS := [[0.0, Vector3(445, 9, -422)], [6.0, Vector3(373, 9, -422)], [10.0, Vector3(170, 20, -300)],
	[14.0, Vector3(50, 42, -95)], [18.0, Vector3(0, 0, 0)]]
var _fly_on := false
var _fly_t := 0.0
var _fly_boat: Node3D
var _topout_text := ""

var _hardstand: Array = []         # the site's hardstand, slurry and tyre tracks
var handover                       # the site packing up after the fly-past (handover.gd), or null
const HANDOVER_SHOTS := {"handover0": 0.2, "handover1": 3.8, "handover2": 8.0, "handover": 9.0}   # dev: s into the handover

func _start_fly() -> void:
	_fly_on = true
	_fly_t = 0.0
	_fly_boat = preload("res://scripts/citycat.gd").boat()
	# (heading downstream, east: -x)
	_fly_boat.rotation.y = PI
	add_child(_fly_boat)
	hud.toast("Topped out! Press A to skip", 3.0)

func _fly_point(t: float) -> Vector3:
	var keys: Array = FLY_KEYS.duplicate(true)
	keys[keys.size() - 1][1] = ink_centre() + REAL_ORIGIN + Vector3(-2.5, 10.0, 7.0)
	var i := 0
	while i < keys.size() - 2 and t > keys[i + 1][0]:
		i += 1
	var u := clampf((t - keys[i][0]) / (keys[i + 1][0] - keys[i][0]), 0.0, 1.0)
	var p0: Vector3 = keys[maxi(0, i - 1)][1]
	var p1: Vector3 = keys[i][1]
	var p2: Vector3 = keys[i + 1][1]
	var p3: Vector3 = keys[mini(keys.size() - 1, i + 2)][1]
	# (Catmull-Rom, so it never stops dead at a key)
	var u2 := u * u
	var u3 := u2 * u
	return -REAL_ORIGIN + 0.5 * (2.0 * p1 + (p2 - p0) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u2 + (3.0 * p1 - p0 - 3.0 * p2 + p3) * u3)

func _update_fly(delta: float) -> void:
	_fly_t += delta
	if _fly_boat != null:
		_fly_boat.position = -REAL_ORIGIN + FLY_BOAT + Vector3(-12.0 * _fly_t, 0.0, 0.0)
	if _fly_t >= 17.5 and _fly_t - delta < 17.5 and not _ink_signers.is_empty() and _ink_node != null:
		var names: Array = []
		for p in _ink_signers:
			names.append(String(p.char_name))
		hud.toast("Signed by " + ", ".join(names), FLY_T - 17.5)
	if _fly_t >= FLY_T or (_human_a and _fly_t > 0.5):
		_end_fly()

func _fly_camera() -> void:
	camera.position = _fly_point(_fly_t)
	var tower := -REAL_ORIGIN + Vector3(0, level_y(floors()) * 0.7, 0)
	var look := tower.lerp(ink_centre(), smoothstep(12.0, 17.0, _fly_t))
	camera.look_at(look, Vector3.UP)

func _end_fly() -> void:
	_fly_on = false
	if _fly_boat != null:
		_fly_boat.queue_free()
		_fly_boat = null
	skyline = true
	sky_zoom = 1
	if tutorial:
		hud.show_topout(_topout_text)
		return
	handover = preload("res://scripts/handover.gd").new()
	add_child(handover)
	handover.finished.connect(func(): hud.show_topout(_topout_text))
	handover.start(self)

func _build_world() -> void:
	# The real place: the river, the park, the neighbours, Bulimba over the
	# water, the CBD and the Gateway Bridge (scripts/surrounds.gd)
	if spire:
		# Spire: the Blender model round the tower (streets, neighbours, the cathedral, the podium on site)
		_spire_world = SpireSite.build_world(self)
		_podium_face(0)
		yard = Node3D.new()
		yard.name = "Yard"
		add_child(yard)
		_build_rain()
		return
	var world := Node3D.new()
	world.name = "Surrounds"
	world.position = -REAL_ORIGIN
	add_child(world)
	_spire_world = world      # (Riverlight's surroundings too: its fly-in film stands in for them, FlyFilm.site)
	Surrounds.build(world)
	# The site set-up: sheds, fencing, skips, laydown (scripts/yard.gd)
	yard = Node3D.new()
	yard.name = "Yard"
	add_child(yard)
	Yard.build(yard)
	# Site hardstand around the pump and truck bay, north of the west wing,
	# and into the notch at the boom tower's foot
	var hard := F.color_mat(Color("8f908c"))
	# (kept in _hardstand: it turns to lawn at the handover)
	_hardstand.append(F.box(Vector3(26.5, 0.06, 11.3), hard, Vector3(21.75, 0.03, 7.35), false))
	_hardstand.append(F.box(Vector3(NOTCH_E - 8.4, 0.06, 2.9), hard, Vector3((NOTCH_E + 8.4) * 0.5, 0.03, 0.25), false))
	# Tyre tracks where the trucks back in at 45 degrees (the washout runs
	# under the grates: ops.gd), and a kerb on the street each side of the gate
	var track := F.color_mat(Color("7c7e7b"))
	for across in [-2.55, -0.65, 0.65, 2.55]:
		var tk := F.box(Vector3(3.2, 0.01, 0.45), track, LineScript.pf(8.6, across, 0.065), false)
		tk.rotation.y = LineScript.PUMP_YAW
		_hardstand.append(tk)
	for h in _hardstand:
		add_child(h)
	var kerb := F.color_mat(Color("c8c4ba"))
	add_child(F.box(Vector3(Yard.GATE.x - 8.5, 0.15, 0.3), kerb, Vector3((Yard.GATE.x + 8.5) * 0.5, 0.075, 13.05), false))
	add_child(F.box(Vector3(35.0 - Yard.GATE.y, 0.15, 0.3), kerb, Vector3((35.0 + Yard.GATE.y) * 0.5, 0.075, 13.05), false))

	_build_rain()

func _build_rain() -> void:
	rain = CPUParticles3D.new()
	rain.amount = 700
	rain.lifetime = 0.9
	rain.emitting = false
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(30, 0.5, 26)
	rain.direction = Vector3(0.15, -1, 0)
	rain.spread = 4.0
	rain.initial_velocity_min = 18.0
	rain.initial_velocity_max = 22.0
	rain.gravity = Vector3(0, -10, 0)
	var rm := BoxMesh.new()
	rm.size = Vector3(0.02, 0.5, 0.02)
	rm.material = F.flat_mat(Color(0.75, 0.82, 0.92, 0.6))
	rain.mesh = rm
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rain)
	_build_weather_fx()

## The water tower tutorial: a short, guided job on a round concrete water
## tower instead of Riverlight. Its shaft has already been cast in lifts with
## jump forms; the crew pumps the tank floor at the top, climbs the boom one
## section, and pumps the roof slab over the tank walls.
var tutorial := OS.get_cmdline_user_args().has("--tutorial")
## The boom truck tutorial: a small footing poured off an SCP truck boom at the Showgrounds, Bowen
## Hills (John was on it, 1 Dec 2026). One pour at ground level; scripts/bowen.gd builds it.
var bowen := OS.get_cmdline_user_args().has("--boomtruck")
const TUT_FIRST := 2          # the shaft's first lifts are already up; this level's the cone and tank floor
const TUT_LAST := 3           # the tank wall and its roof slab
const TUT_R := 5.8            # radius of the tank floor and roof slabs
const SHAFT_R := 3.0
var _rect_rails: Array = []

## Deck stations sit a little further in on the round slab.
const TUT_DECK := {
	"boom": Vector3(4.57, 0, 4.84), "screed": Vector3(-4.0, 0, -3.4), "dogman": Vector3(4.57, 0, 4.84),
	"poker": Vector3(1.5, 0, 4.0), "hoist": Vector3(-5.9, 0, 4.6), "pinsets": Vector3(-2.6, 0, 4.6),
	"bin": Vector3(3.33, 0, -5.76), "tag": Vector3(8.85, 0, 4.0), "tag2": Vector3(8.85, 0, 1.6),
}
## ...and the hoist stands off the tank on the street.
const TUT_HOIST_Z := 8.4

func deck_pos(key: String) -> Vector3:
	if tutorial and TUT_DECK.has(key):
		return TUT_DECK[key]
	if spire:
		# Spire: along pour A's Ann St walkway (it follows the slab's edge), spaced as Riverlight's are
		var edge := func(x: float, inn: float) -> Vector3:
			return Vector3(x, 0, SpireSite.front_z(x) + inn)
		var a_poly := SpireSite.poly("A")
		var far := Vector2(SC.x - BW * 0.5 + 3.5, SpireSite.centroid(a_poly).y)
		if not Geometry2D.is_point_in_polygon(far, a_poly):
			far = SpireSite.centroid(a_poly)
		var spots := {"boom": edge.call(8.85, WALK_MID), "dogman": edge.call(8.85, WALK_MID),
			"bin": edge.call(5.2, WALK_MID), "hoist": edge.call(hoist_x + 1.5, WALK_MID),
			"screed": Vector3(far.x, 0, far.y), "poker": edge.call(1.5, -1.0),
			"pinsets": edge.call(-3.0, -0.9), "ladder": edge.call(13.6, WALK_MID)}
		if LineScript.STACK:
			# (the caged ladder comes up through the column's opening: you step off it onto the deck)
			spots["ladder"] = Vector3(LineScript.LADDER_FOOT.x, 0, LineScript.LADDER_FOOT.z)
		if spots.has(key):
			return spots[key]
	return DECK_STATIONS[key]["pos"]

func floors() -> int:
	if bowen:
		return 1
	if spire:
		return SpireSite.levels().size()
	return TUT_LAST + 1 if tutorial else FLOORS

func climb_levels() -> Array:
	if spire:
		# (no climb days on Spire yet: its booms jump with the crane between pours: _spire_level)
		return []
	# (the water tower's boom stands free on its X base at its full height: no climb)
	return [] if tutorial else CLIMB_LEVELS

## Spire: the frame. The players' slab is pour A (the Ann St side of the joint): the pour grid is its
## box in the game's frame, the boom tower stands at its Ann St face, and the deck sits on the podium.
func _use_spire_frame() -> void:
	if not SpireSite.setup():
		spire = false
		site = "riverlight"
		return
	FH = float(SpireSite.d["tower_ftf_m"])
	base_y = SpireSite.top_y(0) - FH
	var a := SpireSite.poly("A")
	var bb := Rect2(a[0], Vector2.ZERO)
	for p in a:
		bb = bb.expand(p)
	BW = bb.size.x + 0.6
	BD = bb.size.y + 0.6
	SC = Vector3(bb.get_center().x, 0, bb.get_center().y)
	# The hoist: where Spire's stood is unknown (John), so it's on the Ann St face along from the
	# ladder tower, as Riverlight's is: on the footpath outside the podium's edge, with a landing
	# across to the scaffold
	hoist_x = HOIST_X
	var front := SpireSite.front_z(hoist_x)
	HOIST_Z = maxf(front + 2.4, maxf(SpireSite.face_z(hoist_x - 1.2), SpireSite.face_z(hoist_x + 0.6)) + 1.15)
	hoist_off = HOIST_Z - front
	cam_yaw = SpireSite.cam_yaw()

## The street set-up: Riverlight's yard, or Spire's kerbside work zone on Ann St (line.gd use_site).
## The ground stations that belong to the pump move with it.
func _use_street() -> void:
	var rigs: Array[Vector2] = []
	for i in 4:
		rigs.append(LineScript.in_pf(GROUND_STATIONS["rig%d" % i]["pos"]))
	if spire:
		# (the podium's real face where the riser and the stairs stand: its slabs come out past the boundary line there)
		var wall := maxf(SpireSite.boundary_z(LAT_X), SpireSite.podium_z(LAT_X - 2.0, LAT_X + 2.4) + 0.05)
		LineScript.use_site(true, wall, base_y, SpireSite.front_z(LAT_X) + 0.3 - (wall + 0.3), SpireSite.mast_xz())
	else:
		LineScript.use_site(false)
	OpsScript.use_site(spire)
	if not spire:
		return
	for i in 4:
		GROUND_STATIONS["rig%d" % i]["pos"] = LineScript.pf(rigs[i].x, rigs[i].y)
	GROUND_STATIONS["bay"]["pos"] = LineScript.pf(3.9, 2.3)
	GROUND_STATIONS["panel"]["pos"] = LineScript.pf(1.2, 2.0)
	for key in ["spares", "rack"]:
		GROUND_STATIONS[key]["pos"] = LineScript.RACKING + Vector3(1.5, 0, 0)
	GROUND_STATIONS["pins"]["pos"] = LineScript.RACKING + Vector3(-1.5, 0, 0)
	GROUND_STATIONS["sling"]["pos"] = Vector3(4.6, 0, 4.2)
	GROUND_STATIONS["ladder_g"]["pos"] = LineScript.LADDER_FOOT
	GROUND_STATIONS["ladder_g"]["label"] = "STAIRS" if LineScript.STAIRS else "LADDER"
	GROUND_STATIONS["haul"]["pos"] = LineScript.HAUL + Vector3(-0.8, 0, 0.8)
	if LineScript.STACK:
		# (in the passage into the podium, beside the ladder's foot)
		GROUND_STATIONS["haul"]["pos"] = Vector3(LineScript.LADDER_FOOT.x + 1.25, 0, LineScript.LADDER_FOOT.z - 0.45)
	GROUND_STATIONS["van"]["pos"] = Vector3(31.5, 0, 0.9)

## Spire: where the placing boom stands (its mast in the lift core) and how high its head is while
## level `lvl` is poured: clear over the jump form, which leads the deck.
func spire_head_y(lvl: int) -> float:
	var lead := int(SpireSite.d["jump_form"]["lead_levels"])
	return level_y(mini(lvl + 1 + lead, floors() + 1)) + 3.2

## Spire's boom climbs every SPIRE_CLIMB levels (k 3, 6, 9...): the tower crane lifts its whole column
## up through the slabs' openings (John's Tannery day, 21 Nov), and between climbs it stands still.
const SPIRE_CLIMB := 3

## Spire: the level the boom's column was last climbed for (0 for the first levels).
func spire_climb_base(lvl: int) -> int:
	return (maxi(lvl, 0) / SPIRE_CLIMB) * SPIRE_CLIMB

## Spire: the levels on which the column climbs before the pour.
func spire_climb_levels() -> Array:
	var out: Array = []
	var i := SPIRE_CLIMB
	while i < floors():
		# (not a day with nowhere to climb: by the last levels the column's already at its full height)
		if spire_mast_head(i) - spire_mast_head(i - 1) > 0.1:
			out.append(i)
		i += SPIRE_CLIMB
	return out

## Spire: how high the boom's head stands while level `lvl` is poured: climbed high enough to stay clear
## over the jump form until the next climb.
func spire_mast_head(lvl: int) -> float:
	return spire_head_y(mini(spire_climb_base(lvl) + SPIRE_CLIMB - 1, floors() - 1))

## Spire: the slab the column's feet stand on for level `lvl` (two floors under the deck it was climbed
## from), and the deck it's wedged at above that.
func spire_foot_y(lvl: int) -> float:
	# (from its first day it hangs in the penetration: lowered in from the top, its legs pushed out onto
	# rubber pads a floor under the podium's roof. No X base on Spire: John, 25 Nov)
	return level_y(spire_climb_base(lvl) - 1)

## Spire: never free-standing (the X base is the water tower's).
func spire_free(_lvl: int) -> bool:
	return false

var spire_col_force := -1.0      # the erection day: this much of the column's stood so far (mast_erect.gd)
var spire_col_bare := false      # ...and its top's still bare (no platform or adaptor yet)
var spire_col_nest := 0          # ...with the crow's nest platform on it: 1 its U (three sides), 2 the last side on too
var spire_col_fix := 2           # ...its legs out on the pads (1), and wedged at both floors (2)
var erect: Node3D                # Spire's first day: the X base, the column and the boom go up (mast_erect.gd)
var _erected := false
var _mast_keep: Node3D

func spire_wedge_y(lvl: int) -> float:
	# (before its first climb the upper wedges are in the podium roof's opening)
	return level_y(maxi(1, spire_climb_base(lvl)) + (1 if spire_climb_base(lvl) > 0 else -1))

## Spire: the boom stands on a Putzmeister RS 850 square column (1 m square, cream, pinned sections)
## up through a penetration in each slab, with its delivery line and caged ladder on it (line.gd: the
## riser and the ladder are the stack's). Its feet sit on pads on a slab two floors down, with corner
## plates and wedges in the opening there and at the deck it was climbed from; the adaptor and the
## boom's pedestal on top, a work platform round them. `deck`: the deck being poured (the rails round
## the opening ride on it), `head_y`: the boom's head, `lvl`: which level's feet and wedges to show.
var _col_len := -1.0
var _col_bare := false
var _col_nest := 0
func _spire_tower(deck: float, head_y: float, lvl := -1) -> void:
	lattice.visible = false
	var m := SpireSite.mast_xz()
	head.position = Vector3(m.x, head_y, m.y)
	if lvl < 0:
		lvl = k
	spire_column(head_y, spire_foot_y(lvl), spire_wedge_y(lvl), true, true, lvl)

## The column alone, its head at `head_y` (the boom may be off it), with its feet on the slab at
## `foot_y` if `feet` and its wedges and plates in if `wedged`.
func spire_column(head_y: float, foot_y: float, wedge_y: float, feet := true, wedged := true, lvl := -1) -> void:
	var m := SpireSite.mast_xz()
	if lvl < 0:
		lvl = k
	var top := head_y - 0.62               # the column's top (the adaptor and the pedestal over it)
	var length := spire_mast_head(lvl) - 0.62 - spire_foot_y(lvl)
	if spire_col_force >= 0.0:
		length = maxf(0.01, spire_col_force)
	if _spire_mast == null:
		_spire_mast = Node3D.new()
		_spire_mast.name = "BoomMast"
		add_child(_spire_mast)
		_spire_fixings = Node3D.new()
		_spire_fixings.name = "MastFixings"
		add_child(_spire_fixings)
		_spire_pen_rail = _pen_rail()
		rig.add_child(_spire_pen_rail)
	var bare := spire_col_force >= 0.0 and spire_col_bare
	var nest := spire_col_nest if bare else 0
	if absf(length - _col_len) > 0.005 or bare != _col_bare or nest != _col_nest:
		_col_len = length
		_col_bare = bare
		_col_nest = nest
		_build_column(length, bare)
	_spire_mast.visible = length > 0.05
	_spire_mast.position = Vector3(m.x, top - _col_len, m.y)
	_spire_fixings.position = Vector3(m.x, 0, m.y)
	_set_fixings(foot_y, wedge_y, top - _col_len, feet, wedged and not spire_free(lvl), spire_free(lvl))
	# (no deck round it yet while it's being stood on the roof)
	_spire_pen_rail.visible = spire_col_force < 0.0

## The adaptor plate off the column's top, for the crane to lift (mast_climb.gd), and back on it.
func spire_adaptor() -> Node3D:
	var a: Node3D = _spire_mast.get_node("Adaptor")
	var at := a.global_transform
	_spire_mast.remove_child(a)
	add_child(a)
	# (its origin moved up to the plate itself, so the crane carries it by its middle)
	var off := Vector3(0, _col_len + 0.13, 0)
	for c in a.get_children():
		c.position -= off
	a.global_transform = at
	a.global_position += off
	return a

func spire_adaptor_home(a: Node3D) -> void:
	if a == null:
		return
	remove_child(a)
	_spire_mast.add_child(a)
	a.transform = Transform3D.IDENTITY
	for c in a.get_children():
		c.position += Vector3(0, _col_len + 0.13, 0)

var _spire_fixings: Node3D       # the column's feet, pads, corner plates and wedges (world heights)
var _spire_pen_rail: Node3D      # the hand rail round the opening on the deck
var _fix_at := Vector4.INF

## The column, `length` long from its feet to its top: square sections pinned at the joints, the corner
## angles, the work platform and the adaptor plate at the top (with the boom pin ears, red), the two red
## lifting lugs under it, and the ladder's cage over the deck. Built along +y from 0.
func _build_column(length: float, bare := false) -> void:
	for c in _spire_mast.get_children():
		# (out of the tree now: a queued "Adaptor" would still hold the name, and a second build in the
		# same frame would get an auto-renamed one that spire_adaptor() can't find)
		_spire_mast.remove_child(c)
		c.queue_free()
	if schwing_kit():
		SchwingMast.dress(_spire_mast, length, bare)
		return
	if bare:
		# (a section or two stood, nothing on top yet: mast_erect.gd)
		_spire_mast.add_child(F.box(Vector3(SpireSite.COLUMN, length, SpireSite.COLUMN), F.color_mat(Color("eceeed")), Vector3(0, length * 0.5, 0)))
		for sx in [-0.16, 0.16]:
			_spire_mast.add_child(F.box(Vector3(0.05, 0.3, 0.22), F.color_mat(Color("d3202f")), Vector3(sx, length + 0.15, 0)))
		ZBoom.dress_column(_spire_mast, length, SpireSite.COLUMN * 0.5, 1.0, 1.0, "532", -100.0, 0.12, true, _col_nest > 0)
		if _col_nest > 0:
			_nest_platform(length - 1.15, _col_nest > 1)
		return
	var cream := F.color_mat(Color("eceeed"))       # (SCP white, as unit 531: John's photos, 24 Nov)
	var red := F.color_mat(Color("d3202f"))
	var grate := F.color_mat(Color("e3e5e2"))
	var galv := F.color_mat(Color("b4bcc1"))
	var rail := F.color_mat(Color("e3e5e2"))
	var h := SpireSite.COLUMN * 0.5
	_spire_mast.add_child(F.box(Vector3(SpireSite.COLUMN, length, SpireSite.COLUMN), cream, Vector3(0, length * 0.5, 0)))
	# (a smooth box, pinned at the joints: no corner angles or bands on the real one)
	# The top: the two lifting lugs (under the adaptor), the adaptor plate with its red pin ears
	var lugs := Node3D.new()
	lugs.name = "Lugs"
	for i in 2:
		var sx: float = [-0.16, 0.16][i]
		lugs.add_child(F.box(Vector3(0.05, 0.3, 0.22), red, Vector3(sx, length + 0.15, 0)))
		# (numbered, not just red: "shackle lifting lugs 1 and 2")
		var num := F.label3d(str(i + 1), 40, Color.WHITE)
		num.no_depth_test = false
		num.position = Vector3(sx * 2.2, length + 0.45, 0)
		lugs.add_child(num)
	_spire_mast.add_child(lugs)
	var adaptor := Node3D.new()
	adaptor.name = "Adaptor"
	adaptor.add_child(F.box(Vector3(1.2, 0.26, 1.2), cream, Vector3(0, length + 0.13, 0)))
	for sx in [-0.42, 0.42]:
		for sz in [-0.42, 0.42]:
			adaptor.add_child(F.box(Vector3(0.1, 0.32, 0.24), red, Vector3(sx, length + 0.42, sz)))
	_spire_mast.add_child(adaptor)
	# The work platform round the top, a body's height under it: chequer plate, hand rails, kick boards
	var py := length - 1.15
	var w := 2.5
	_spire_mast.add_child(F.box(Vector3(w, 0.08, w), grate, Vector3(0.25, py, 0)))
	for side in 4:
		var along := Vector3(w, 0.06, 0.06) if side < 2 else Vector3(0.06, 0.06, w)
		var at := Vector3(0.25, 0, (w * 0.5) * (1.0 if side == 0 else -1.0)) if side < 2 else Vector3(0.25 + (w * 0.5) * (1.0 if side == 2 else -1.0), 0, 0)
		for hy in [0.55, 1.1]:
			_spire_mast.add_child(F.box(along, rail, at + Vector3(0, py + hy, 0)))
		_spire_mast.add_child(F.box(Vector3(along.x, 0.15, along.z), F.color_mat(Color("c3c7c6")), at + Vector3(0, py + 0.08, 0)))
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			_spire_mast.add_child(F.box(Vector3(0.06, 1.1, 0.06), rail, Vector3(0.25 + cx * w * 0.5, py + 0.55, cz * w * 0.5)))
	# The ladder's cage: hoops round the climber from a man's height over the wedged deck to the platform
	# (line.gd draws the ladder itself, up the whole stack). The column's base is 3 floors under that deck.
	var lx := LineScript.LADDER.x + 0.15 - SpireSite.mast_xz().x
	var lz := LineScript.LADDER.z - SpireSite.mast_xz().y
	var hy := 2.0 * FH + 2.4
	while hy < py - 0.3:
		_spire_mast.add_child(F.box(Vector3(0.05, 0.05, 0.84), galv, Vector3(lx + 0.72, hy, lz)))
		for sz in [-0.42, 0.42]:
			_spire_mast.add_child(F.box(Vector3(0.72, 0.05, 0.05), galv, Vector3(lx + 0.36, hy, lz + sz)))
		hy += 0.9
	for sz in [-0.42, 0.0, 0.42]:
		var run := py - (2.0 * FH + 2.4)
		if run > 0.5:
			_spire_mast.add_child(F.box(Vector3(0.04, run, 0.04), galv, Vector3(lx + 0.72 if sz == 0.0 else lx + 0.36, 2.0 * FH + 2.4 + run * 0.5, lz + sz)))
	# The name down its street face, the pin holes, the red rail on the line's side
	ZBoom.dress_column(_spire_mast, length, h, 1.0, 1.0, "532", py, 0.12, true)

## The crow's nest's platform on the bare column (the erection day): its U, three sides round the column
## with the ladder's side open (that flat side is what it lay on), and with `whole` the last side clicked in.
func _nest_platform(py: float, whole: bool) -> void:
	for n in ZBoom.nest_parts(py, whole):
		_spire_mast.add_child(n)

## The feet on their pads, and the corner plates and wedges in the opening at the foot slab and at the
## deck above, where it's held. Only rebuilt when the climb's moved them.
func _set_fixings(foot_y: float, wedge_y: float, col_y: float, feet := true, wedged := true, free := false) -> void:
	var seated := absf(col_y - foot_y) < 0.3 and feet
	var want := Vector4(foot_y, wedge_y, (2.0 if free else 1.0) if seated else 0.0, 1.0 if wedged else 0.0)
	if want.is_equal_approx(_fix_at):
		return
	_fix_at = want
	for c in _spire_fixings.get_children():
		c.queue_free()
	var steel := F.color_mat(Color("6d7178"))
	var wedge := F.mat("yellow")
	var leg_red := F.color_mat(Color("d3202f"))
	var h := SpireSite.COLUMN * 0.5
	if schwing_kit():
		# (the octagonal mast: on its cross frame while it free-stands, then held in floor frames, wedged
		# at the top and bottom frames only, its supporting pins on the bottom one. The frames stay in the
		# slabs while the crane has it, their guide rollers round it: mast_climb.gd + schwing_climb.gd)
		if free:
			_spire_fixings.add_child(SchwingMast.cross_frame())
			_spire_fixings.get_child(-1).position.y = foot_y
		else:
			SchwingMast.floor_frame(_spire_fixings, foot_y, wedged, seated)
			if wedge_y - foot_y > FH * 1.5:
				SchwingMast.floor_frame(_spire_fixings, foot_y + FH, false)
			SchwingMast.floor_frame(_spire_fixings, wedge_y, wedged)
		return
	if seated and free:
		# (free-standing: bolted down on its X base, no feet out and no wedges)
		var xb := ZBoom.xbase()
		xb.position.y = foot_y
		_spire_fixings.add_child(xb)
		var hold := ZBoom.xbase_hold(4)
		hold.position.y = foot_y
		_spire_fixings.add_child(hold)
		return
	# (the feet come out of the column only where its base is on the foot slab)
	if seated:
		for d in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
			var at := Vector3(d.x * (h + 0.5), foot_y, d.y * (h + 0.5))
			# (a red leg pushed out of each corner, its foot plate down on a round rubber pad: John, 25 Nov)
			_spire_fixings.add_child(F.cylinder(0.42, 0.09, F.color_mat(Color("1d1f22")), at + Vector3(0, 0.045, 0), 16))
			_spire_fixings.add_child(F.box(Vector3(0.4, 0.06, 0.4), leg_red, at + Vector3(0, 0.12, 0)))
			_spire_fixings.add_child(F.box(Vector3(0.16, 0.42, 0.16), leg_red, at + Vector3(0, 0.33, 0)))
			var arm := F.beam(Vector3(d.x * (h - 0.05), foot_y + 0.48, d.y * (h - 0.05)), at + Vector3(0, 0.48, 0), 0.1, leg_red)
			_spire_fixings.add_child(arm)
	for y in ([foot_y, wedge_y] if wedged else []):
		for d in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
			# (an L of plate round each corner, a wedge driven in down each side of it)
			var c := Vector3(d.x * (h + 0.07), y + 0.05, d.y * (h + 0.07))
			_spire_fixings.add_child(F.box(Vector3(0.34, 0.1, 0.06), steel, c + Vector3(-d.x * 0.14, 0, 0)))
			_spire_fixings.add_child(F.box(Vector3(0.06, 0.1, 0.34), steel, c + Vector3(0, 0, -d.y * 0.14)))
			_spire_fixings.add_child(F.box(Vector3(0.24, 0.34, 0.09), wedge, c + Vector3(-d.x * 0.18, 0.2, 0.06 * d.y)))
			_spire_fixings.add_child(F.box(Vector3(0.09, 0.34, 0.24), wedge, c + Vector3(0.06 * d.x, 0.2, -d.y * 0.18)))

## The hand rail round the column's opening on the deck, with a gap where the ladder comes up.
func _pen_rail() -> Node3D:
	var n := Node3D.new()
	n.name = "PenetrationRail"
	var op := SpireSite.opening()
	var x0 := op[0].x - 0.2
	var x1 := op[2].x + 0.2
	var z0 := op[0].y - 0.2
	var z1 := op[2].y + 0.2
	var rail := F.mat("yellow")
	var ladder_x := LineScript.LADDER_FOOT.x
	for hy in [0.5, 1.0]:
		n.add_child(F.box(Vector3(x1 - x0, 0.05, 0.05), rail, Vector3((x0 + x1) * 0.5, hy, z0)))
		n.add_child(F.box(Vector3(0.05, 0.05, z1 - z0), rail, Vector3(x0, hy, (z0 + z1) * 0.5)))
		n.add_child(F.box(Vector3(0.05, 0.05, z1 - z0), rail, Vector3(x1, hy, (z0 + z1) * 0.5)))
		# (the street side, open over the ladder's top)
		n.add_child(F.box(Vector3(ladder_x - 0.45 - x0, 0.05, 0.05), rail, Vector3((x0 + ladder_x - 0.45) * 0.5, hy, z1)))
	for p in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x0, z1), Vector2(x1, z1), Vector2(ladder_x - 0.45, z1)]:
		n.add_child(F.box(Vector3(0.06, 1.05, 0.06), rail, Vector3(p.x, 0.52, p.y)))
	for e in [[Vector3(x0, 0.08, z0), Vector3(x1, 0.08, z0)], [Vector3(x0, 0.08, z0), Vector3(x0, 0.08, z1)], [Vector3(x1, 0.08, z0), Vector3(x1, 0.08, z1)]]:
		var a: Vector3 = e[0]
		var b: Vector3 = e[1]
		n.add_child(F.box(Vector3(maxf(0.04, absf(b.x - a.x)), 0.15, maxf(0.04, absf(b.z - a.z))), F.mat("yellow_dark"), (a + b) * 0.5))
	n.add_child(SpireBoxOut.build(op, PourScript.SLAB))
	var sign := F.label3d("PENETRATION · NO POUR", 24, Color("d3202f"))
	sign.position = Vector3((x0 + x1) * 0.5, 1.2, z0)
	sign.pixel_size = 0.006
	n.add_child(sign)
	return n

func _pipe_between(node: Node3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	node.position = (a + b) * 0.5
	node.basis = Basis(Quaternion(Vector3.UP, d.normalized())) * Basis.from_scale(Vector3(1, maxf(0.01, d.length()), 1))

## The top of the riser: at the boom's head.
func riser_top_y(_deck := INF) -> float:
	# (Spire: the line rides the column right up to the boom, the same as up a lattice tower)
	if spire and _spire_mast != null and _col_len > 0.0:
		# (the column's head: where the boom sits on it, even while the boom's off on a climb day)
		return _spire_mast.position.y + _col_len + 0.62 + 0.6
	if tutorial and _tut_col != null:
		return _tut_col_len + 0.62 + 0.6
	return head.position.y + 0.6

## The story's day for level k (Spire has 34 levels; the days go round).
func story_k(i: int) -> int:
	return i % 11 if spire else i

## Spire's level title: "L06 · TRANSFER SLAB".
func spire_title(i: int) -> String:
	var nm := SpireSite.level_name(i)
	return "%s · %s" % [nm, "TRANSFER SLAB" if SpireSite.is_transfer(i) else Story.title(story_k(i)).to_upper()]

func sections_per_climb() -> int:
	return 1 if tutorial else SECTIONS_PER_CLIMB

## The water tower keeps the old frame: a 16 x 12 grid round the origin, the
## hoist out on the street.
func _use_tut_frame() -> void:
	BW = 16.0
	BD = 12.0
	SC = Vector3.ZERO
	HOIST_Z = TUT_HOIST_Z
	if pour == null:
		return
	# (the site's already up for Riverlight: move it across)
	remove_child(pour)
	pour.queue_free()
	_make_pour()
	podium.position = Vector3(0, -0.49, 0)
	if west_podium != null:
		west_podium.visible = false
	hoist_mast.position.z = HOIST_Z
	hoist_cage.position.z = HOIST_Z
	(stations["hoist_g"]["node"] as Node3D).position.z = HOIST_Z + 1.4
	(stations["hoist_g"]["node"] as Node3D).position.x = hoist_x + 1.6

## Turns the site into the water tower: round rails, the walkway run in to
## the round deck, a round slab.
func _tut_site() -> void:
	yard.visible = false
	for r in _rect_rails:
		r.visible = false
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color("ff7a1a")
	ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rr := TUT_R + WALK_GAP + WALK_W
	# The scaffold ring: grating round the slab, rails on its outside
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ri := TUT_R + WALK_GAP
	for k in 64:
		var a0 := TAU * k / 64.0
		var a1 := TAU * (k + 1) / 64.0
		var v := [Vector3(cos(a0) * ri, 0, sin(a0) * ri), Vector3(cos(a0) * rr, 0, sin(a0) * rr), Vector3(cos(a1) * rr, 0, sin(a1) * rr), Vector3(cos(a1) * ri, 0, sin(a1) * ri)]
		for q in [v[0], v[1], v[2], v[0], v[2], v[3]]:
			st.set_normal(Vector3.UP)
			st.add_vertex(q)
	var deck_ring := MeshInstance3D.new()
	deck_ring.mesh = st.commit()
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("8d969e")
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	deck_ring.material_override = gm
	deck_ring.position.y = 0.005
	rig.add_child(deck_ring)
	for y in [0.55, 1.08]:
		var ring := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = rr
		rm.bottom_radius = rr
		rm.height = 0.08
		rm.radial_segments = 56
		rm.cap_top = false
		rm.cap_bottom = false
		ring.mesh = rm
		ring.material_override = ring_mat
		ring.position.y = y
		rig.add_child(ring)
	for a in 20:
		var ang := TAU * a / 20.0
		rig.add_child(F.box(Vector3(0.08, 1.1, 0.08), F.mat("orange"), Vector3(cos(ang) * rr, 0.55, sin(ang) * rr)))
		rig.add_child(F.box(Vector3(0.06, FH, 0.06), F.mat("steel"), Vector3(cos(ang) * rr, -FH * 0.5, sin(ang) * rr)))
	# The walkway out to the boom tower starts at the deck's edge
	rig.add_child(F.box(Vector3(1.8, 0.12, 2.2), F.mat("steel"), Vector3(6.6, -0.06, 0)))
	# A landing from the hoist onto the deck
	rig.add_child(F.box(Vector3(3.7, 0.12, 4.2), F.mat("steel"), Vector3(-5.25, -0.06, 5.5)))
	pour.set_round(TUT_R)
	screed.rack_local = Vector3(-4.0, 0, -3.4)

func _build_site() -> void:
	podium = F.box(Vector3(BW + 10, 1.0, BD + 10), F.mat("podium"), Vector3(SC.x, -0.49, SC.z))
	add_child(podium)
	# The other wing stands on its own ground slab, with a 3 m apron (inside
	# the map's site cut) where ours doesn't already reach: their first deck
	# goes up off it, not off the grass
	var pr := Rect2(SC.x - BW * 0.5 - 5.0, SC.z - BD * 0.5 - 5.0, BW + 10.0, BD + 10.0)
	var ours := PackedVector2Array([pr.position, Vector2(pr.end.x, pr.position.y), pr.end, Vector2(pr.position.x, pr.end.y)])
	var apron: Array = Geometry2D.offset_polygon(PackedVector2Array(OTHER_WING), 3.0, Geometry2D.JOIN_MITER)
	if spire:
		podium.visible = false      # (Spire's podium is in the site model)
		apron = []
	if not apron.is_empty():
		west_podium = Node3D.new()
		west_podium.name = "WestPodium"
		for part in Geometry2D.clip_polygons(apron[0], ours):
			west_podium.add_child(F.prism(part, -0.99, 1.0, F.mat("podium")))
		add_child(west_podium)
	building = Node3D.new()
	add_child(building)

	rig = Node3D.new()
	add_child(rig)
	_build_walkway()
	var grate := F.mat("steel")
	if spire:
		# the ladder tower's platform, from the scaffold out over the footpath to the ladder, and
		# the hoist's landing
		# (no platform out to a pipe tower any more: the stairs come up through the scaffold)
		var hz := SpireSite.front_z(hoist_x) + WALK_GAP + WALK_W
		rig.add_child(F.box(Vector3(2.2, 0.12, HOIST_Z - 0.7 - hz), grate, Vector3(hoist_x, -0.06, (HOIST_Z - 0.7 + hz) * 0.5)))
		for sx in [hoist_x - 1.1, hoist_x + 1.1]:
			for y in [0.55, 1.08]:
				rig.add_child(F.box(Vector3(0.06, 0.06, HOIST_Z - 0.7 - hz), F.mat("orange"), Vector3(sx, y, (HOIST_Z - 0.7 + hz) * 0.5)))
	else:
		rig.add_child(F.box(Vector3(3.6, 0.12, 2.2), grate, Vector3(9.3, -0.06, 0)))
		rig.add_child(F.box(Vector3(3.7, 0.12, 4.8), grate, Vector3(12.45, -0.06, 0)))
	ground_st = Node3D.new()
	add_child(ground_st)
	for key in DECK_STATIONS:
		var def: Dictionary = DECK_STATIONS[key].duplicate()
		def["pos"] = deck_pos(key)
		if spire and key == "ladder" and LineScript.STAIRS:
			def["label"] = "STAIRS"
		_make_station(key, def, rig, "deck")
	for key in GROUND_STATIONS:
		_make_station(key, GROUND_STATIONS[key], ground_st, "ground")
	(stations["hoist_g"]["node"] as Node3D).position.z = HOIST_Z + 1.4

	# Formwork deck, rebar and the concrete heightfield
	_make_pour()

	lattice = Node3D.new()
	lattice.position = Vector3(LAT_X, 0, 0)
	add_child(lattice)

	head = Node3D.new()
	head.position.x = LAT_X
	add_child(head)
	# The collar and work deck at the tower head, and the slewing turret
	# (tools/blender/towers.py)
	if not spire:
		head_deco.append(F.prop("BoomCollar", {}, F.TOWERS))
	for d in head_deco:
		head.add_child(d)
	yaw_node = Node3D.new()
	head.add_child(yaw_node)
	# (Spire's is the Tannery's boom: white, not yellow)
	ZBoom.paint_turret(yaw_node, spire)
	for side in [1.0, -1.0]:
		var scp := Label3D.new()
		scp.text = Settings.brand("pumper")
		scp.add_to_group("brand_pumper")
		scp.font_size = 96
		scp.pixel_size = 0.009
		scp.modulate = Color("0f1b2d")
		scp.outline_size = 0
		scp.position = Vector3(0, 0.85, 1.12 * side)
		if side < 0:
			scp.rotation.y = PI
		yaw_node.add_child(scp)

	stream = F.cylinder(0.2, 1.0, F.color_mat(Color("6c6f73")), Vector3.ZERO, 10)
	stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stream)

	# Concreters on the deck, each with a poker vibrator
	for i in 2:
		var n := F.chibi(Color("ff7a1a"), Color("f4f7fa"))
		F.kit(n, "poker")
		var poker := Node3D.new()
		poker.add_child(F.beam(Vector3(0, 0, 0), Vector3(0, -0.6, 0.9), 0.05, F.mat("hose")))
		poker.add_child(F.cylinder(0.05, 0.5, F.mat("steel"), Vector3(0, -0.85, 1.0), 6))
		poker.position = Vector3(0.36, 0.55, 0.2)
		n.add_child(poker)
		n.scale = Vector3.ONE * 1.05
		n.set_meta("goal", Vector3.ZERO)
		add_child(n)
		npcs.append(n)
	engineer = F.chibi(Color("f4f7fa"), Color("4fa3ff"))
	engineer.add_child(F.box(Vector3(0.3, 0.4, 0.04), F.mat("navy"), Vector3(0.2, 0.75, 0.32)))
	engineer.visible = false
	add_child(engineer)
	defect = Node3D.new()
	var red := F.mat("red", true)
	var x1 := F.box(Vector3(1.2, 0.08, 0.16), red)
	x1.rotation.y = PI * 0.25
	var x2 := F.box(Vector3(1.2, 0.08, 0.16), red)
	x2.rotation.y = -PI * 0.25
	defect.add_child(x1)
	defect.add_child(x2)
	var dl := F.label3d("MISSING BAR CHAIR", 38, Color("ff4d4d"))
	dl.position.y = 1.2
	defect.add_child(dl)
	defect.visible = false
	add_child(defect)
	call_marker = F.label3d("▼ BOOM HERE", 44, Color("c49bff"))
	call_marker.visible = false
	add_child(call_marker)

	# Builder's hoist on the south face: the quick way between deck and ground
	# (its mast gets a 1.5 m section at a time, to just above the deck as the
	# building climbs: _update_see_through)
	hoist_mast = Node3D.new()
	hoist_mast.position = Vector3(hoist_x - 1.25, 0, HOIST_Z)
	add_child(hoist_mast)
	hoist_cage = F.prop("HoistCage", {}, F.TOWERS)
	hoist_cage.position = Vector3(hoist_x, 0, HOIST_Z)
	add_child(hoist_cage)

	confetti = CPUParticles3D.new()
	confetti.emitting = false
	confetti.one_shot = true
	confetti.amount = 400
	confetti.lifetime = 5.0
	confetti.explosiveness = 0.85
	confetti.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	confetti.emission_sphere_radius = 2.0
	confetti.direction = Vector3(0, 1, 0)
	confetti.spread = 55.0
	confetti.initial_velocity_min = 9.0
	confetti.initial_velocity_max = 17.0
	confetti.gravity = Vector3(0, -5, 0)
	var cmesh := BoxMesh.new()
	cmesh.size = Vector3(0.22, 0.04, 0.3)
	var cmat := StandardMaterial3D.new()
	cmat.vertex_color_use_as_albedo = true
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmesh.material = cmat
	confetti.mesh = cmesh
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.33, 0.66, 1.0])
	grad.colors = PackedColorArray([Color("ffc72c"), Color("ff7a1a"), Color("ffffff"), Color("4fa3ff")])
	confetti.color_initial_ramp = grad
	add_child(confetti)

	flag = Node3D.new()
	flag.add_child(F.cylinder(0.07, 4.5, F.mat("white"), Vector3(0, 2.25, 0), 8))
	flag.add_child(F.box(Vector3(0.05, 1.2, 2.0), F.mat("orange", true), Vector3(0, 3.9, 1.0)))
	flag.visible = false
	add_child(flag)

	# Starting tower: enough sections to clear level 1
	section_count = 0
	if spire:
		_spire_tower(level_y(1) - 0.3, spire_mast_head(0))
	else:
		while section_count * LS < level_y(1) + HEAD_TARGET:
			_add_section()
		head.position.y = section_count * LS

	climb = ClimbScript.new()
	add_child(climb)
	climb.build(self)
	if spire:
		_spire_crane(level_y(1))
	climb.finished.connect(_on_climb_done)

## Which job works at each station: its spot and name are in that job's colour.
const STATION_ROLE := {"boom": "boom", "dogman": "boom", "screed": "screed", "poker": "poker", "tag": "poker", "tag2": "hose",
	"rigger": "pump", "ladder": "pump", "ladder_g": "pump", "pinsets": "line", "bay": "line", "panel": "pump",
	"spares": "pump", "haul": "line", "rack": "pump", "rig0": "pump", "rig1": "pump", "rig2": "pump",
	"rig3": "pump", "pins": "line", "sling": "line", "bin": "boom", "hose": "hose", "van": "screed"}

func _make_station(key: String, def: Dictionary, parent: Node3D, zone: String) -> void:
	if STATION_ROLE.has(key):
		def = def.duplicate()
		def["color"] = UI.ROLE.get(STATION_ROLE[key], def["color"])
	var node := Node3D.new()
	node.position = def["pos"]
	var ring := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.95
	cm.bottom_radius = 0.95
	cm.height = 0.04
	ring.mesh = cm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var dcol: Color = def["color"]
	rm.albedo_color = Color(dcol, 0.55)
	ring.material_override = rm
	# On the deck the spot sits just over the concrete, so the slab and the
	# rebar never hide it; on the street it's on the ground
	ring.position.y = 0.5 if zone == "deck" else 0.06
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.layers = 4   # (left out of the close-up cameras)
	node.add_child(ring)
	# ...and a faint copy that shows through whatever's in front of it (a
	# truck, a crowd), so it's never lost, while people still stand on it
	var xray := MeshInstance3D.new()
	xray.mesh = cm
	var xm := StandardMaterial3D.new()
	xm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	xm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	xm.no_depth_test = true
	xm.render_priority = -1
	xm.albedo_color = Color(dcol, 0.2)
	xray.material_override = xm
	xray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	xray.layers = 4
	ring.add_child(xray)
	var lbl := F.label3d(def["label"], 34, def["color"])
	lbl.position.y = 0.45
	lbl.layers = 2
	lbl.no_depth_test = true
	lbl.render_priority = 9
	node.add_child(lbl)
	if key == "bin":
		# The bin itself is the target: just a ring round its foot, the name above it
		ring.mesh = null
		var tm := TorusMesh.new()
		tm.inner_radius = 0.95
		tm.outer_radius = 1.1
		ring.mesh = tm
		xray.mesh = tm
		lbl.position.y = 1.7
	parent.add_child(node)
	stations[key] = {"node": node, "ring": ring, "mat": rm, "xmat": xm, "color": def["color"], "label": lbl, "zone": zone}

## The scaffold walkway round the square slab: grating, a handrail on the
## outside (open where the walkway to the boom and the hoist meet it), and
## standards down to the floor below. It's all on the rig, so it climbs.
func _build_walkway() -> void:
	if spire:
		# (round the plate's real edge, open at the hoist's landing and the ladder tower's platform)
		_rect_rails = SpireScaffold.build(rig, WALK_GAP, WALK_W, FH, [[hoist_x - 1.1, hoist_x + 1.1], [12.5, 15.6]])
		for sm in SpireScaffold.mesh_mats:   # (its mesh takes the see-through circle as it is, and the section cut)
			_cut_mats[sm] = sm
			_cut_made[sm] = true
			(sm as ShaderMaterial).set_shader_parameter("near_on", true)
		return
	var ox := BW * 0.5 + WALK_GAP + WALK_W     # outer edge
	var oz := BD * 0.5 + WALK_GAP + WALK_W
	# The walkway runs right round both wings, and the boom tower's notch is decked over at
	# deck height, so there's a lap round the tower and the building (riverlight_deck.gd)
	RiverlightDeck.setup(SC, BW, BD, WALK_GAP + WALK_W, PackedVector2Array(OTHER_WING), NOTCH_E,
		Vector2(LAT_X, 0.0), Vector2(LineScript.RISER.x, LineScript.RISER.z), WestWing.CORE_C, WestWing.CORE_S)
	RiverlightDeck.crane = Vector2(ClimbScript.RIVERLIGHT_CRANE.x, ClimbScript.RIVERLIGHT_CRANE.z)
	# Two stair towers from the street up to the walkway (stair_tower.gd): A beside the hoist, B at the
	# pump end against the other wing, the code's two ways up on a building this long
	for old in stair_towers:
		old.queue_free()
	stair_towers = []
	var gaps := [[hoist_x - 1.0, hoist_x + 1.0]]
	for at in [STAIRS_AT, STAIRS_B_AT]:
		var st := StairTower.new()
		st.setup(at, Vector2(at.x + StairTower.LAND * 0.5, RiverlightDeck.street_mid(at.x + StairTower.LAND * 0.5, WALK_W)))
		st.letter = "A" if at == STAIRS_AT else "B"
		st.name = "StairTower" + st.letter
		add_child(st)
		stair_towers.append(st)
		gaps.append([at.x - 0.05, at.x + StairTower.LAND + 0.05])
	# The painted walking route from the sheds to stair A, and B's keep-clear box (ground_route.gd)
	if yard != null and yard.get_node_or_null("GroundRoute") == null:
		GroundRoute.build(yard, stair_towers[0].foot(), stair_towers[1].foot())
	_rect_rails.append(RiverlightDeck.build(rig, gaps, SC.z + oz, WALK_W, FH))
	# The boom tower ladder's cage and rest platforms (tower_ladder.gd)
	if _tower_ladder != null:
		_tower_ladder.queue_free()
	_tower_ladder = TowerLadder.new()
	_tower_ladder.setup(Vector3(LineScript.LADDER.x + 0.15, 0, LineScript.LADDER.z), LAT_X + LW * 0.5)
	add_child(_tower_ladder)
	# Blue edge screens right round both wings, as the 2017 aerial of the real job shows, open at the
	# hoist's landing and across the boom tower's notch (riverlight_wrap.gd)
	_screens = RiverlightWrap.build(rig, RiverlightDeck.outline, SC.z + oz,
		[[hoist_x - 1.9, hoist_x + 1.2], [SC.x + ox + 0.25, NOTCH_E - 1.8]] + gaps.slice(1))
	_rect_rails.append(_screens)

## The walkway's centreline as a loop: a point `s` metres round it.
func walkway_point(s: float) -> Vector2:
	if tutorial:
		var r := TUT_R + WALK_MID
		var a := s / r
		return Vector2(cos(a), sin(a)) * r
	if spire:
		return SpireSite.loop_point(s)
	var A := BW * 0.5 + WALK_MID
	var B := BD * 0.5 + WALK_MID
	var per := 4.0 * (A + B)
	var c := Vector2(SC.x, SC.z)
	s = fposmod(s, per)
	if s < 2.0 * A:
		return c + Vector2(-A + s, -B)
	s -= 2.0 * A
	if s < 2.0 * B:
		return c + Vector2(A, -B + s)
	s -= 2.0 * B
	if s < 2.0 * A:
		return c + Vector2(A - s, B)
	s -= 2.0 * A
	return c + Vector2(-A, B - s)

## How far round the walkway the point nearest `q` is.
func walkway_param(q: Vector2) -> float:
	if tutorial:
		var r := TUT_R + WALK_MID
		return fposmod(atan2(q.y, q.x), TAU) * r
	if spire:
		return SpireSite.loop_param(q)
	var A := BW * 0.5 + WALK_MID
	var B := BD * 0.5 + WALK_MID
	q -= Vector2(SC.x, SC.z)
	var sides := [[Vector2(-A, -B), Vector2(A, -B), 0.0], [Vector2(A, -B), Vector2(A, B), 2.0 * A],
		[Vector2(A, B), Vector2(-A, B), 2.0 * A + 2.0 * B], [Vector2(-A, B), Vector2(-A, -B), 4.0 * A + 2.0 * B]]
	var best := 1e9
	var out := 0.0
	for sd in sides:
		var a: Vector2 = sd[0]
		var b: Vector2 = sd[1]
		var ab := b - a
		var t := clampf((q - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d := (a + ab * t).distance_to(q)
		if d < best:
			best = d
			out = float(sd[2]) + t * ab.length()
	return out

## Is this deck point on the slab itself (not the walkway or a landing)?
func on_pad(p: Vector3) -> bool:
	if tutorial:
		return Vector2(p.x, p.z).length() < TUT_R - 0.2
	if spire:
		return Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), SpireSite.poly("A"))
	return absf(p.x - SC.x) < BW * 0.5 - 0.2 and absf(p.z - SC.z) < BD * 0.5 - 0.2

## Builds the placing boom's two arms for the chosen kit.
func _build_boom(a: float, b: float, z_fold := false, stretch := 1.0) -> void:
	l1 = a
	l2 = b
	ZBoom.paint_turret(yaw_node, z_fold or spire)
	if zboom != null:
		zboom.queue_free()
		zboom = null
		arm1 = null
	if arm1:
		arm1.queue_free()
	if z_fold:
		# Spire: a four-arm Z-fold boom (zboom.gd). For the rest of the game it's still two halves:
		# arms 1 + 2 and arms 3 + 4.
		_slew_mid = NAN
		_slew_unwind = 0.0
		zboom = SchwingBoom.new() if schwing_kit() else ZBoom.new()
		zboom.name = "ZBoom"
		yaw_node.add_child(zboom)
		zboom.build(SHOULDER, HOSE, stretch)
		if not is_equal_approx(stretch, 1.0):
			zboom.model = RL_MODEL
		l1 = zboom.lens[0] + zboom.lens[1]
		l2 = zboom.lens[2] + zboom.lens[3]
		arm1 = zboom.arms[0]
		arm2 = zboom.arms[1]
		tip = zboom.tip
		hose_end = zboom.hose_end
		return
	# (the arms are modelled 20 m long and stretched to the kit's length)
	arm1 = Node3D.new()
	arm1.position.y = SHOULDER
	yaw_node.add_child(arm1)
	var a1 := F.prop("BoomArm1", {}, F.TOWERS)
	a1.scale.x = l1 / 20.0
	arm1.add_child(a1)
	arm2 = Node3D.new()
	arm2.position.x = l1
	arm1.add_child(arm2)
	var a2 := F.prop("BoomArm2", {}, F.TOWERS)
	a2.scale.x = l2 / 20.0
	arm2.add_child(a2)
	tip = Node3D.new()
	tip.position.x = l2
	arm2.add_child(tip)
	tip.add_child(F.prop("BoomTip", {}, F.TOWERS))
	var hang := F.cylinder(0.17, HOSE, F.mat("hose"), Vector3(0, -HOSE * 0.5, 0), 8)
	hang.name = "Hose"
	tip.add_child(hang)
	hose_end = Node3D.new()
	hose_end.position.y = -HOSE
	tip.add_child(hose_end)

## The site page, out on the real site and seen side on: the storeys under
## the floor picked are built (clad a few floors behind the deck, as in the
## game), the crew stand posing on its deck, and the boom pours a mound
## behind them the whole time. Nothing's drawn above the deck, so the floors
## to come stay out of sight until the crew go up to them. Leave it too long
## and the mound goes over the slab's edge.
var _menu_floors: Node3D
var _menu_storeys: Array = []  # per level: {node, open, skin}
var _menu_deck: Node3D
var _menu_mast: Node3D         # the tower's sections past the four it starts with
var _menu_pour                 # the deck itself: real formwork, steel and concrete (pour.gd)
var _menu_stream: MeshInstance3D
var _menu_fall: MeshInstance3D # the concrete going over the open street edge and down the face
var _menu_run := PackedFloat32Array()   # per column of the deck: how far down the face it's got, m
var _menu_d := 0.0
var _menu_over := 0.0          # how hard it's going over the edge right now
var _menu_fp := -2
var _menu_hop: Array = []      # per crew member: [from y, to y, clock]
var _menu_yaw := INF           # the camera's own angle, to go back to after the menu
var _menu_shift := 0.0
var _menu_t := 0.0
const MENU_TIP := Vector3(0.5, 0, -1.6)   # where the boom pours, just behind the crew
## Where each of the crew stands for the photo (x along the slab's street
## edge), and how they hold their arms: [left z, right z, waves]
const MENU_POSE := {"boom": [-6.4, -2.5, 2.5, true], "line": [-4.3, -0.3, 2.4, true], "pump": [-2.2, -0.8, 0.8, false],
	"hose": [2.8, -2.4, 0.3, true], "poker": [4.9, -2.5, 2.5, false], "screed": [7.0, -0.4, 2.3, true]}

## The floor pick: the camera slides along so the crew's left end (and the
## name over their head) is clear of the floor rail, whatever the screen's
## shape. (A 16:10 tablet showed less either side, and the boom op's name
## tag went under the rail.)
const MENU_CLEAR_X := 330.0    # px, at 900 high: the rail's right edge and a name tag's half width
var _menu_h := 0.0

func _menu_frame_crew(delta: float) -> void:
	var on: bool = phase == "select" and is_instance_valid(selector) and selector.floor_pick() >= 0 and crew != null and crew.crew.has("boom") and crew.crew.has("screed")
	if on and not TowerHand.arrival.is_empty() and float(TowerHand.arrival.get("t", 0.0)) < ARRIVE_T - 4.0:
		on = false         # (still flying in: the slide waits for the last of the arc)
	var want := 0.0
	if on:
		# (measured with the view square on, then slid: the left end clear of
		# the rail, the right end still on the screen, or the row centred
		# between them if it can't have both)
		camera.h_offset = 0.0
		var vs: Vector2 = get_viewport().get_visible_rect().size
		var k := vs.y / 900.0
		var l_at: Vector3 = (crew.crew["boom"] as Node3D).global_position + Vector3(0, 2.2, 0)
		var r_at: Vector3 = (crew.crew["screed"] as Node3D).global_position + Vector3(0, 2.2, 0)
		if not camera.is_position_behind(l_at) and not camera.is_position_behind(r_at):
			var lx := camera.unproject_position(l_at).x
			var rx := camera.unproject_position(r_at).x
			var lo := MENU_CLEAR_X * k
			var hi := vs.x - 90.0 * k
			var px := maxf(0.0, lo - lx)
			if rx + px > hi:
				px = maxf(0.0, ((lo + hi) - (lx + rx)) * 0.5)
			# (pixels a metre of slide moves them, at the crew's distance)
			var ppm := vs.y / maxf(1.0, 2.0 * camera.global_position.distance_to(l_at.lerp(r_at, 0.5)) * tan(deg_to_rad(camera.fov * 0.5)))
			want = clampf(-px / ppm, -6.0, 0.0)
	_menu_h = lerpf(_menu_h, want, minf(1.0, delta * 3.0))
	camera.h_offset = _menu_h

## Dev: `--only=coldopen` holds the cold open for its screenshot.
# ------------------------------------------------------------------ the pick's river flights

const ARRIVE_BOAT_V := 19.0      # m/s (a CityCat does about 13: a little quick, for the screen)
var ARRIVE_RIVER_T := 3.6        # s low on the water behind the CityCat (Spire's is longer: under the Story Bridge)
var ARRIVE_T := 12.0             # s all up: the river, then one arc up and round onto the floor pick (Spire's is longer)
const ARRIVE_UI_T := 0.8         # s at the end the floor pick's page fades up over (the camera all but still by then)
var _arrive_keys: Array = []     # [t, camera, look], game coordinates; the last one is the floor pick's own view
var _arrive_line: Array = []     # the CityCat's run in to the site, on the water
var _river_path: Array = []      # camera points low over the river, ending by the site (game x/z, y)
var _pick_boat: Node3D
var _pick_wake: MeshInstance3D
var _caption: CanvasLayer
var _hand_u := 0.0
var _hand_laps := 0              # times the cruise behind the join and the hand has started again
var _hand_veil: CanvasLayer      # the haze it starts again behind (under every page)
var _on_river := false           # this frame's camera is the cruise up the river (the place's sound)
var _arrive_fl: Dictionary = {}  # the flight being flown (Flight.TOWERS), its keys in _arrive_keys
var _arrive_apex := -1.0         # s: the top of its arc (the float)
var _arrive_gate := -1.0         # s: through its gate (the Story Bridge)
var _arrive_snd: Dictionary = {} # the sound's score this frame (Flight.score), or empty

func _hand_veil_set(a: float) -> void:
	if _hand_veil == null:
		if a <= 0.0:
			return
		_hand_veil = CanvasLayer.new()
		_hand_veil.layer = -1
		add_child(_hand_veil)
		var r := ColorRect.new()
		r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hand_veil.add_child(r)
	var rect := _hand_veil.get_child(0) as ColorRect
	rect.color = Color(env.fog_light_color, a)
	_hand_veil.visible = a > 0.0

## The flight's path: low over the river to this site, from downstream (game coordinates).
func _river_pts() -> Array:
	if not _river_path.is_empty():
		return _river_path
	var out: Array = []
	if spire:
		var water_y := float(SpireSite.d.get("river_ahd", 0.3)) - SpireSite.street
		var tc := SpireSite.centroid(SpireSite.poly("plate"))
		var pts: Array = []
		for p in SpireSite.d.get("river_local", []):
			pts.append(SpireSite.g(p))
		var near := 0
		for i in pts.size():
			if (pts[i] as Vector2).distance_to(tc) < (pts[near] as Vector2).distance_to(tc):
				near = i
		# from downstream (New Farm reach), under the Story Bridge, to the city reach by the site
		var i0 := mini(pts.size() - 1, near + 7)
		for i in range(i0, near - 1, -1):
			var q: Vector2 = pts[i]
			out.append(Vector3(q.x, water_y + 9.0, q.y))
	else:
		# Riverlight (and the water tower): up Hamilton Reach to the site (the top-out fly, run in)
		for kk in FLY_KEYS.size() - 1:
			out.append(-REAL_ORIGIN + (FLY_KEYS[kk][1] as Vector3) + Vector3(0, 3.0, 0))
	_river_path = out
	return out

## A point u (0..1) along the river path, smoothed (Catmull-Rom).
func _river_at(u: float) -> Vector3:
	var pts := _river_pts()
	if pts.size() < 2:
		return Vector3(0, 30, 60)
	var f := clampf(u, 0.0, 1.0) * (pts.size() - 1)
	var i := mini(int(f), pts.size() - 2)
	var t := f - i
	var p0: Vector3 = pts[maxi(0, i - 1)]
	var p1: Vector3 = pts[i]
	var p2: Vector3 = pts[i + 1]
	var p3: Vector3 = pts[mini(pts.size() - 1, i + 2)]
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * (2.0 * p1 + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (3.0 * p1 - p0 - 3.0 * p2 + p3) * t3)

## The CityCat and its wake, on the water ahead of the camera.
func _pick_boat_at(u: float, ahead: float) -> void:
	if _pick_boat == null:
		_pick_boat = preload("res://scripts/citycat.gd").boat()
		add_child(_pick_boat)
		_pick_wake = MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(17.0, 84.0)
		_pick_wake.mesh = pm
		# (a V of foam off the stern, all in the shader: shaders/wake.gdshader)
		var wm := ShaderMaterial.new()
		wm.shader = preload("res://shaders/wake.gdshader")
		_pick_wake.material_override = wm
		_pick_wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_pick_wake)
	# (about 80 m ahead of the camera along the river, 14 m to the side)
	var cam_at := _river_at(u)
	var ua := u
	while ua < 1.2 and Vector2(_river_at(ua).x - cam_at.x, _river_at(ua).z - cam_at.z).length() < 80.0:
		ua += 0.004
	# (then the exact spot between the last two steps: stopping on a step made the boat
	# hop back and forth a few metres every time the count of steps changed)
	if ua > u and ua < 1.2:
		var lo := ua - 0.004
		var hi := ua
		for _k in 12:
			var mid := (lo + hi) * 0.5
			if Vector2(_river_at(mid).x - cam_at.x, _river_at(mid).z - cam_at.z).length() < 80.0:
				lo = mid
			else:
				hi = mid
		ua = (lo + hi) * 0.5
	var at := _river_at(ua)
	var nx := _river_at(ua + 0.02)
	var side := Vector3(nx.z - at.z, 0, -(nx.x - at.x)).normalized()
	at += side * 5.0
	var water := at.y - 9.0 - (3.0 if not spire else 0.0)
	_pick_boat.position = Vector3(at.x, water, at.z)
	var dir := Vector3(nx.x - at.x, 0, nx.z - at.z).normalized()
	if dir.length() > 0.1:
		_pick_boat.look_at(_pick_boat.position + dir, Vector3.UP)
		_pick_boat.rotate_y(PI * 0.5)      # (the model runs along its x)
		_pick_wake.position = _pick_boat.position - dir * 45.0 + Vector3(0, 0.15, 0)
		_pick_wake.look_at(_pick_wake.position + dir, Vector3.UP)

# ------------------------------------------------------------------ the high open

## The high open (the towers and transitions plan): the game opens high over Brisbane, the river
## through the city and every tower's reach in the one picture, then eases down onto the river
## cruise behind the join screen. It's a still from the master Blender scene with a slow push in
## and two bands of haze drifting across it: the far city at full render quality for the cost of
## one texture. Once a session, not on test runs; A goes straight to the river.
## Dev: `--highopen` shows it on test runs too.
const HIGH_PIC := "res://assets/open/brisbane_high.jpg"
const HIGH_HOLD := 8.0        # s on the picture (the title's up from the start, the join code from 6 s)
const HIGH_FADE := 3.0        # s down onto the river
const HIGH_AGAIN := 2.5       # s on it when it's been seen this session (back at the tower pick)
## SCP's towers in the picture: [name, x, y of the tower's top as a share of the picture (worked out
## from the render's camera, tools/blender/spire/render_open.py), pin height px, label to the left].
## A crane light comes on at each in turn and its name with it. Hamilton Reach (Riverlight, Alcyone)
## is off the picture's right edge.
const HIGH_MARKS := [
	["Spire", 0.595, 0.164, 44.0, false],
	["Howard Smith Wharves", 0.734, 0.226, 58.0, true],
	["Skytower", 0.54, 0.249, 40.0, false],
	["1 William St", 0.422, 0.376, 46.0, true],
	["Queen's Wharf", 0.412, 0.39, 14.0, false],
	["Hamilton Reach ›", 0.76, 0.07, 0.0, true],
]
const HIGH_MARK_T := 1.2      # s till the first light, then one every HIGH_MARK_DT
const HIGH_MARK_DT := 0.75
var _high_done := false          # (this visit to the tower pick has had its look)
static var _high_seen := false
var _high_hold := HIGH_HOLD
var _high_marks: Array = []   # [{pin, lamp, name, at}]
var _high: CanvasLayer
var _high_t := 0.0
var _high_a := 0.0            # how much of the picture's still up (the place's sound)
var _open_film = null         # the Brisbane fly-over behind the crew page (open_film.gd)

func _high_open(delta: float) -> void:
	if _high == null:
		if _high_done:
			return
		if not TowerHand.arrival.is_empty():
			_high_done = true       # (the scene's come up straight into a tower's fly-in: that's the picture now)
			return
		_high_done = true
		if (autotest and not OS.get_cmdline_user_args().has("--highopen")) or not ResourceLoader.exists(HIGH_PIC):
			return
		# (the whole of it once a session; a short look again each time they're back at the tower pick)
		_high_hold = HIGH_AGAIN if _high_seen else HIGH_HOLD
		_high = CanvasLayer.new()
		_high.layer = -2
		add_child(_high)
		var pic := TextureRect.new()
		pic.texture = load(HIGH_PIC)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_high.add_child(pic)
		var g := Gradient.new()
		g.set_color(0, Color(1.0, 0.96, 0.9, 0.0))
		g.set_color(1, Color(1.0, 0.96, 0.9, 0.0))
		g.add_point(0.5, Color(1.0, 0.96, 0.9, 0.34))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill_from = Vector2(0, 0)
		gt.fill_to = Vector2(0, 1)
		gt.width = 8
		gt.height = 64
		for i in 2:
			var band := TextureRect.new()
			band.texture = gt
			band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			band.stretch_mode = TextureRect.STRETCH_SCALE
			band.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_high.add_child(band)
		_high_marks = []
		for m in HIGH_MARKS:
			var e := {"at": Vector2(float(m[1]), float(m[2])), "len": float(m[3]), "left": bool(m[4])}
			var pin := ColorRect.new()
			pin.color = Color(1, 1, 1, 0.85)
			pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pic.add_child(pin)
			var lamp := ColorRect.new()
			lamp.color = Color("ff3b30")
			lamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pic.add_child(lamp)
			var nm := UI.label(String(m[0]), 22, UI.WHITE, 6)
			pic.add_child(nm)
			e["pin"] = pin
			e["lamp"] = lamp
			e["name"] = nm
			_high_marks.append(e)
		_high_t = 0.0
	if _human_a and _high_t > 0.6:
		_high_t = maxf(_high_t, _high_hold)
	_high_t += minf(delta, 0.1)
	var vs: Vector2 = get_viewport().get_visible_rect().size
	_high_a = 1.0 - smoothstep(_high_hold, _high_hold + HIGH_FADE, _high_t)
	var pic := _high.get_child(0) as TextureRect
	# (a slow push in on the river's bend below the city, quickening as it goes down to the water)
	var u := _high_t / (_high_hold + HIGH_FADE)
	# (fitted to cover the screen and kept to its right-hand side: the towers stand right of the
	# picture's middle, and the join panel covers the screen's right, so the city sits left of that)
	var tex_size: Vector2 = pic.texture.get_size()
	var fit := maxf(vs.x / tex_size.x, vs.y / tex_size.y)
	pic.size = tex_size * fit
	pic.position = Vector2(vs.x - pic.size.x, (vs.y - pic.size.y) * 0.5)
	pic.pivot_offset = vs * Vector2(0.65, 0.62) - pic.position
	pic.scale = Vector2.ONE * (1.0 + 0.1 * u + 0.5 * pow(maxf(0.0, (_high_t - _high_hold) / HIGH_FADE), 2.0))
	pic.modulate.a = _high_a
	# (the towers' crane lights and names: placed on the picture as it's fitted to the screen, so they
	# ride the push in with it)
	for i in _high_marks.size():
		var e: Dictionary = _high_marks[i]
		var on := 1.0 if _high_seen else smoothstep(0.0, 0.35, _high_t - HIGH_MARK_T - HIGH_MARK_DT * i)
		var top: Vector2 = (e["at"] as Vector2) * tex_size * fit
		var up: float = e["len"]
		var pin := e["pin"] as ColorRect
		pin.size = Vector2(2.0, up * on)
		pin.position = top + Vector2(-1.0, -up * on)
		pin.visible = up > 0.0 and on > 0.0
		var lamp := e["lamp"] as ColorRect
		lamp.size = Vector2(10.0, 10.0)
		lamp.position = top + Vector2(-5.0, -up * on - 10.0)
		lamp.visible = up > 0.0 and on > 0.0
		# (a slow aviation-light blink, each tower out of step with the next)
		lamp.modulate.a = 0.45 + 0.55 * (0.5 + 0.5 * sin(_high_t * 3.2 + i * 1.7))
		var nm := e["name"] as Label
		var ns: Vector2 = nm.get_minimum_size()
		nm.position = top + Vector2((-ns.x - 10.0) if e["left"] else 10.0, -up - ns.y * 0.5 - 4.0)
		nm.modulate.a = on
	for i in 2:
		var band := _high.get_child(1 + i) as TextureRect
		band.size = Vector2(vs.x * 2.2, vs.y * (0.2 + 0.08 * i))
		band.position = Vector2(-vs.x * 0.6 + (18.0 if i == 0 else -11.0) * _high_t, vs.y * (0.3 + 0.17 * i))
		band.modulate.a = _high_a * smoothstep(0.0, 1.5, _high_t)
	if _high_t >= _high_hold + HIGH_FADE:
		_high.queue_free()
		_high = null
		_high_a = 0.0
		_high_marks = []
		_high_seen = true

## Behind the hand: a slow flight up the river, never stopping.
func _hand_camera(delta: float) -> void:
	_high_open(delta)
	_hand_u += delta * 0.012
	if _hand_u >= 0.7:
		_hand_u -= 0.7
		_hand_laps += 1
	# (the cruise starts again every 58 s: the jump back down the river goes by behind a moment of
	# river haze, not as a cut)
	var veil := smoothstep(0.7 - 1.3 * 0.012, 0.7 - 0.15 * 0.012, _hand_u)
	if _hand_laps > 0:
		veil = maxf(veil, 1.0 - smoothstep(0.1 * 0.012, 1.3 * 0.012, _hand_u))
	_hand_veil_set(veil)
	_on_river = true
	var p := _river_at(_hand_u) + Vector3(0, 22.0, 0)
	var ahead := _river_at(_hand_u + 0.18) + Vector3(0, 16.0, 0)     # (up the reach: the skyline over the water)
	camera.position = p
	camera.look_at(ahead, Vector3.UP)
	_pick_boat_at(_hand_u, 0.035)

## The CityCat's run in: the last few hundred metres of river before the site (game coordinates, on
## the water). Riverlight: down Hamilton Reach from the city to the Northshore Hamilton terminal.
## Spire: up the Town Reach past Howard Smith Wharves, the city ahead.
func _arrive_boat_line() -> Array:
	if not _arrive_line.is_empty():
		return _arrive_line
	var out: Array = []
	var fl: Dictionary = _arrive_fl if not _arrive_fl.is_empty() else Flight.of("spire" if spire else "riverlight")
	if String(fl["frame"]) == "spire":
		var y := float(SpireSite.d.get("river_ahd", 0.3)) - SpireSite.street
		for q in fl["line"]:
			var gq := SpireSite.g(q)
			out.append(Vector3(gq.x, y, gq.y))
	else:
		for q in fl["line"]:
			out.append(-REAL_ORIGIN + Vector3(float(q[0]), Surrounds.RIVER_Y, float(q[1])))
	_arrive_line = out
	return out

## [where the CityCat is, which way it's heading] t seconds into the run (it eases up at the end of the line).
func _arrive_boat(t: float) -> Array:
	var line := _arrive_boat_line()
	var total := 0.0
	for i in line.size() - 1:
		total += (line[i] as Vector3).distance_to(line[i + 1])
	# (the run is timed to end as the boat comes up to the end of its line, nearest the site)
	var s := maxf(0.0, total - ARRIVE_BOAT_V * ARRIVE_RIVER_T - 35.0) + ARRIVE_BOAT_V * t
	var ease_at := total - 45.0
	if s > ease_at:
		s = ease_at + 45.0 * (1.0 - exp(-(s - ease_at) / 45.0))
	var at: Vector3 = line[0]
	var dir: Vector3 = ((line[1] as Vector3) - at).normalized()
	if s < 0.0:
		return [at + dir * s, dir]
	for i in line.size() - 1:
		var a: Vector3 = line[i]
		var b: Vector3 = line[i + 1]
		var l := a.distance_to(b)
		if s <= l or i == line.size() - 2:
			# (the heading turns through each corner, not at it)
			var d0: Vector3 = (b - a).normalized()
			var d_prev: Vector3 = (a - (line[i - 1] as Vector3)).normalized() if i > 0 else d0
			var d_next: Vector3 = ((line[i + 2] as Vector3) - b).normalized() if i < line.size() - 2 else d0
			var u := clampf(s / l, 0.0, 1.0)
			var h := d_prev.lerp(d0, 0.5).lerp(d0, smoothstep(0.0, 0.5, u)).lerp(d0.lerp(d_next, 0.5), smoothstep(0.5, 1.0, u))
			return [a.lerp(b, u), h.normalized()]
		s -= l
	return [at, dir]

func _arrive_place_boat(t: float) -> void:
	if _pick_boat == null:
		_pick_boat_at(0.0, 0.0)       # (builds the boat and its wake)
	var b := _arrive_boat(t)
	var at: Vector3 = b[0]
	var dir: Vector3 = b[1]
	_pick_boat.position = at
	_pick_boat.look_at(at + dir, Vector3.UP)
	_pick_boat.rotate_y(PI * 0.5)      # (the model runs along its x)
	_pick_wake.position = at - dir * 45.0 + Vector3(0, 0.15, 0)
	_pick_wake.look_at(_pick_wake.position + dir, Vector3.UP)

## The flight's keys: behind the CityCat down the river, the site ahead and to one side the whole way,
## then off the water in one arc round the end of the building to the floor pick's own view
## (`fin`, `fin_look`: the last key, which the floor pick's camera owns).
func _arrive_build(tower: Vector3, fin: Vector3, fin_look: Vector3) -> Array:
	var fl := _arrive_fl
	var keys: Array = []
	var n := 4
	for i in n + 1:
		var t := ARRIVE_RIVER_T * i / n
		var b := _arrive_boat(t)
		var at: Vector3 = b[0]
		var dir: Vector3 = b[1]
		var side := Vector3(dir.z, 0, -dir.x)
		if side.dot(tower - at) > 0.0:
			side = -side                    # (the camera rides on the far side of the boat from the site)
		var ch := Flight.chase(fl, float(i) / n, at, dir, side, tower)
		var cam: Vector3 = ch[0]
		var look: Vector3 = ch[1]
		keys.append([t, cam, look])
	var r: Vector3 = keys[n][1]
	var out_n := Vector3(fin.x - fin_look.x, 0, fin.z - fin_look.z).normalized()     # (the side the floor pick looks in from)
	var e := Vector3(out_n.z, 0, -out_n.x)
	var deck := fin_look.y
	# (round the end of the building: [s, along e, along out_n, m over the deck, how far the look's gone to the deck])
	var arc: Array = fl["arc"]
	var floor_y := float(fl["floor_y"])
	var floor_n := int(fl["floor_n"])
	ARRIVE_T = float(fl["total_t"])
	# (Riverlight: round the east end, the crew's own wing; the west wing stands at the other)
	e *= -float(fl["end"])
	for k in arc:
		var p := Vector3(fin_look.x, deck + float(k[3]), fin_look.z) + e * float(k[1]) + out_n * float(k[2])
		if arc.find(k) < floor_n:
			p.y = maxf(p.y, floor_y)        # (Spire's last two are already down over the cathedral grounds and Ann St)
		keys.append([float(k[0]), p, tower.lerp(fin_look, float(k[4]))])
	# (the first of the arc sits between the river and the site, wherever the river is)
	var k1: Array = keys[n + 1]
	var p1: Vector3 = r.lerp(k1[1], 0.62)
	k1[1] = Vector3(p1.x, lerpf(r.y, maxf(deck + float(arc[0][3]), floor_y + 8.0), float(fl["rise"])), p1.z)
	keys.append([ARRIVE_T, fin, fin_look])
	return keys

## A point on the flight at t (which = 1 camera, 2 look): the kit's curve through the keys.
func _arrive_at(t: float, which: int) -> Vector3:
	return Flight.at(_arrive_keys, t, which)

## Playing a card: its picture dissolves onto the river, a short run behind the CityCat with the site
## ahead, then one arc off the water and round onto the floor pick (whose page fades up as it lands).
## `fin` is where the floor pick's own camera wants to be (it looks at cam_focus).
func _arrive_camera(delta: float, fin: Vector3) -> void:
	var a: Dictionary = TowerHand.arrival
	if not a.has("on"):
		# (the floor pick is set up behind the picture: its floors, the crew on the deck, its camera)
		a["on"] = true
		a["t"] = 0.0
		if _high != null:
			# (a card played while the opening picture was still up: it's only moved on from the hand's
			# camera, and would sit there under the whole flight)
			_high.queue_free()
			_high = null
			_high_a = 0.0
			_high_marks = []
			_high_seen = true
		_arrive_keys = []
		_arrive_line = []
		_arrive_fl = Flight.of(String(a["card"].get("id", "")))
		ARRIVE_RIVER_T = float(_arrive_fl["river_t"])
		ARRIVE_T = float(_arrive_fl["total_t"])
		_arrive_apex = -1.0
		a["film"] = FlyFilm.ready(_arrive_fl) and not OS.get_cmdline_user_args().has("--riverflight")
		selector.arrive_site(a["card"])
		_light_snap = true       # (behind the picture: straight to that floor's own light, so nothing shifts on landing)
		return
	if a.get("film", false):
		_arrive_film(delta, fin, a)
		return
	if _human_a and float(a["t"]) > 0.4:
		a["skip"] = true                 # (A: the rest of it at six times the speed)
	# (a moment's float at the top of the arc: the flight's own clock eases there)
	var dt := minf(delta, 0.1) * (6.0 if a.get("skip", false) else 1.0) * Flight.rate(float(a["t"]), _arrive_apex)
	a["t"] = minf(float(a["t"]) + dt, ARRIVE_T)
	var t: float = a["t"]
	var tower := Vector3(SC.x, cam_focus.y * 0.6 + 4.0, SC.z)
	if spire:
		var pc := SpireSite.centroid(SpireSite.poly("plate"))
		tower = Vector3(pc.x, cam_focus.y, pc.y)
	if _arrive_keys.is_empty() or t < ARRIVE_RIVER_T - 0.6:
		# (built again while it's still on the river: the floor pick's camera takes a moment to find
		# its deck, and the arc is measured up from that deck)
		_arrive_keys = _arrive_build(tower, fin, cam_focus)
		_arrive_apex = Flight.apex_t(_arrive_keys, ARRIVE_RIVER_T)
		_arrive_gate = Flight.gate_t(_arrive_fl, _arrive_keys)
	var last: Array = _arrive_keys[_arrive_keys.size() - 1]
	last[1] = fin
	last[2] = cam_focus
	TowerHand.uncover(smoothstep(0.3, 1.3, t), 0.03 * t)
	_arrive_place_boat(t)
	if _caption == null:
		_caption = CanvasLayer.new()
		_caption.layer = 6
		add_child(_caption)
		var strip := UI.pill(Color(0.05, 0.06, 0.08, 0.8), Vector4(24, 8, 28, 8))
		strip.add_child(UI.head(String(a["card"]["caption"]), 34, Color("f4f2ec")))
		_caption.add_child(strip)
		UI.place(strip, Vector2(0, 1), Vector2(48, -56))      # (bottom left: clear of the CityCat)
	(_caption.get_child(0) as CanvasItem).modulate.a = smoothstep(0.8, 1.6, t) * (1.0 - smoothstep(ARRIVE_T - ARRIVE_UI_T - 1.2, ARRIVE_T - ARRIVE_UI_T - 0.2, t))
	camera.position = _arrive_at(t, 1)
	camera.look_at(_arrive_at(t, 2), Vector3.UP)
	# (the feel: banked into the turns, the lens opening with the speed, both gone as it settles)
	var feel := Flight.feel(_arrive_keys, t, ARRIVE_RIVER_T)
	a["roll"] = lerpf(float(a.get("roll", 0.0)), float(feel["roll"]), minf(1.0, dt * 2.5))
	camera.rotate_object_local(Vector3(0, 0, 1), -float(a["roll"]))
	camera.fov = lerpf(camera.fov, float(feel["fov"]), minf(1.0, dt * 5.0))
	_arrive_snd = {"t": t}
	if OS.get_cmdline_user_args().has("--arrivedbg"):      # (dev: the flight, frame by frame, to measure its speed)
		print("ARR t=%.2f cam=%s look=%s fin=%s v=%.0f roll=%.1f fov=%.1f apex=%.1f gate=%.1f" % [t, str(camera.position.snapped(Vector3.ONE * 0.1)), str(_arrive_at(t, 2).snapped(Vector3.ONE * 0.1)), str(fin.snapped(Vector3.ONE * 0.1)), float(feel["v"]), rad_to_deg(float(a["roll"])), camera.fov, _arrive_apex, _arrive_gate])
	selector.arrive_fade(smoothstep(ARRIVE_T - ARRIVE_UI_T, ARRIVE_T - 0.2, t))
	if TowerHand.shots != "" and TowerHand.shots != "-":
		for sh in [["order_5_flight", 3.0], ["order_6_arrive", 9.0]]:
			if t >= float(sh[1]) and t - dt < float(sh[1]):
				TowerHand.shot(sh[0], get_viewport())
	if t >= ARRIVE_T:
		TowerHand.arrival = {}
		camera.fov = Flight.FOV
		_arrive_snd = {}
		_arrive_fl = {}
		TowerHand.uncover(1.0)
		_caption.queue_free()
		_caption = null
		if _pick_boat != null:
			_pick_boat.queue_free()
			_pick_wake.queue_free()
			_pick_boat = null
		selector.arrive_done()

## The fly-in as a film (scripts/fly_film.gd): out of the cloud over Brisbane and down to the tower
## on one camera flight rendered from the model, the game's own camera flying the same line under it;
## then live from where the film ends onto the floor pick. No boat, no banking, no float.
var _fall_layer: CanvasLayer

## The model's own metres (x east, y north, z AHD) in the game's.
func _spire_local(p: Vector3) -> Vector3:
	var q := SpireSite.g([p.x, p.y])
	return Vector3(q.x, p.z - SpireSite.street, q.y)

func _arrive_film(delta: float, fin: Vector3, a: Dictionary) -> void:
	var fl := _arrive_fl
	var to_game: Callable = _spire_local if spire else FlySites.riverlight
	if _fall_layer == null:
		_fall_layer = FlyFilm.make(self, fl)
		FlyFilm.set_wide(_fall_layer, to_game)
		if _spire_world != null:
			FlyFilm.site(_fall_layer, _spire_world, camera, env, spire)
	# (the film runs down the tower's face past every deck's floor pick and is stopped on the frame of
	# the one the crew is up to: the game just fades up over that held frame. Only a floor pick the
	# film has no frame for is flown on to live as the film fades.)
	var stop := FlyFilm.stop_t(_fall_layer, fin, to_game)
	var same := stop >= 0.0
	var ft := FlyFilm.end_t(_fall_layer, stop)
	var last: Array = FlyFilm.cam(_fall_layer, ft)
	var from: Vector3 = to_game.call(last[0])
	var aim: Vector3 = to_game.call(last[1])
	ARRIVE_T = ft + (FlyFilm.HAND_T if same else FlyFilm.LIVE_T)
	if _human_a and float(a["t"]) > 0.4:
		a["skip"] = true                 # (A: the film's dropped and the rest goes by at six times the speed)
	var dt := minf(delta, 0.1) * (6.0 if a.get("skip", false) else 1.0)
	a["t"] = minf(float(a["t"]) + dt, ARRIVE_T)
	var t: float = a["t"]
	TowerHand.uncover(smoothstep(0.0, 0.6, t), 0.03 * t)
	var clk: Array = FlyFilm.clock(_fall_layer, t, stop, a.get("skip", false))
	FlyFilm.draw(_fall_layer, t, a.get("skip", false), same, stop)
	if (t < ft) if not same else (not FlyFilm.held(_fall_layer) and t < ARRIVE_T):
		# (under the film: the same camera, so the live site's already there as the film fades. It is
		# exactly where the film's was for the frame on the screen now: FlyFilm.clock.)
		# (and from the end of the run in it looks down onto the deck it's going to stop at: FlyFilm.aim)
		camera.position = to_game.call(FlyFilm.cam(_fall_layer, float(clk[0]))[0])
		camera.look_at(FlyFilm.aim(_fall_layer, float(clk[1]), stop, camera.position, cam_focus, to_game), Vector3.UP)
	elif same:
		camera.position = fin
		camera.look_at(cam_focus, Vector3.UP)
	else:
		var keys: Array = [[0.0, from, aim], [FlyFilm.LIVE_T, fin, cam_focus]]
		camera.position = Flight.at(keys, t - ft, 1)
		camera.look_at(Flight.at(keys, t - ft, 2), Vector3.UP)
	FlyFilm.follow(_fall_layer, camera)
	if OS.get_cmdline_user_args().has("--arrivedbg"):      # (dev: where the floor pick stands, for render_film.py's END)
		print("FILMDBG fin=%s focus=%s th=%.5f off=%s street=%.3f" % [str(fin), str(cam_focus), SpireSite.th, str(SpireSite.off), SpireSite.street])
	camera.fov = Flight.FOV
	if _caption == null:
		_caption = CanvasLayer.new()
		_caption.layer = 6
		add_child(_caption)
		var strip := UI.pill(Color(0.05, 0.06, 0.08, 0.8), Vector4(24, 8, 28, 8))
		strip.add_child(UI.head(String(a["card"]["caption"]), 34, Color("f4f2ec")))
		_caption.add_child(strip)
		UI.place(strip, Vector2(0, 1), Vector2(48, -56))
	(_caption.get_child(0) as CanvasItem).modulate.a = smoothstep(1.2, 2.0, t) * (1.0 - smoothstep(ARRIVE_T - ARRIVE_UI_T - 1.2, ARRIVE_T - ARRIVE_UI_T - 0.2, t))
	_arrive_snd = {"t": t, "fall": clampf(t / ARRIVE_T, 0.0, 1.0)}
	selector.arrive_fade(smoothstep(ARRIVE_T - ARRIVE_UI_T, ARRIVE_T - 0.2, t))
	# (the floor pick's shading is over the film from the moment the cloud parts: the picture it lands
	# on is the picture it flew in)
	if not a.get("skip", false):
		selector.arrive_shade(maxf(smoothstep(ARRIVE_T - ARRIVE_UI_T, ARRIVE_T - 0.2, t), smoothstep(0.2, FlyFilm.CLOUD_T + 0.4, t)))
	if t >= ARRIVE_T:
		TowerHand.arrival = {}
		_arrive_snd = {}
		_arrive_fl = {}
		TowerHand.uncover(1.0)
		if same and not a.get("skip", false):
			_fall_stay = fin              # (the film's city stays behind the floor pick: _film_stay)
			_fall_out = 1.0
		else:
			FlyFilm.done(_fall_layer, camera)
			_fall_layer.queue_free()
			_fall_layer = null
		_caption.queue_free()
		_caption = null
		if _pick_boat != null:
			_pick_boat.queue_free()
			_pick_wake.queue_free()
			_pick_boat = null
		selector.arrive_done()

## The film's city stays behind the floor pick it ended on, with the game's own site over it: nothing
## changes when the flight's over. It only gives way to the game's own city once the camera leaves
## that view (another floor's picked, or the pour starts), and then quickly, while the picture's moving.
var _fall_stay := Vector3.INF
var _fall_out := 1.0

func _film_stay(delta: float, picking: bool) -> void:
	if _fall_layer == null or _fall_stay == Vector3.INF:
		return
	if _fall_out >= 1.0 and picking and camera.position.distance_to(_fall_stay) < FlyFilm.STAY_M:
		FlyFilm.follow(_fall_layer, camera)
		return
	_fall_out -= delta / FlyFilm.LEAVE_T
	FlyFilm.follow(_fall_layer, camera)
	FlyFilm.leave(_fall_layer, maxf(0.0, _fall_out))
	if _fall_out <= 0.0:
		FlyFilm.done(_fall_layer, camera)
		_fall_layer.queue_free()
		_fall_layer = null
		_fall_stay = Vector3.INF

## The truck dispatcher must never sit idle while the slab still needs concrete: nothing in the
## hopper, no truck anywhere between the plant and the pump, and the slab not full. Logged (an error
## on test runs) after 20 s of it. `--trucktest` also fails the run if it ever happens.
var _idle_dispatch := 0.0
var _truck_test := false
var _tt_t := 0.0
var _tt_moved := false
var _tt_parked := false

func _watch_dispatch(delta: float) -> void:
	var feeding := false
	for t in line.trucks:
		if not (String(t["state"]) in ["leave", "leave_wait", "road", "turned"]):
			feeding = true
	if _filled_ratio() < 1.0 and not feeding and line.hopper < 0.3:
		_idle_dispatch += delta
		if _idle_dispatch > 20.0 and _idle_dispatch - delta <= 20.0:
			var msg := "[dispatch] no truck coming for 20 s with the slab at %d%%: %s" % [int(_filled_ratio() * 100), line.dispatch_debug()]
			if autotest:
				push_error(msg)
				if _truck_test:
					print("[trucktest] FAIL")
					get_tree().quit(1)
			else:
				print(msg)
	else:
		_idle_dispatch = 0.0
	if _truck_test and phase == "pour" and _tt_t >= 0.0:
		_tt_t += delta
		var bo = crew.crew["boom"]
		if _tt_t > 3.0 and not _tt_moved:
			# (the boom operator off the remote, round on the far walkway: the stall seen 15 Nov)
			_tt_moved = true
			bo.busy = ""
			var far := walkway_point(walkway_param(Vector2(SC.x, SC.z - BD)))
			bo.position = Vector3(far.x, work_y, far.y)
			print("[trucktest] boom operator moved to the far walkway at %s" % str(bo.position))
			var st: Vector3 = (stations["boom"]["node"] as Node3D).global_position
			var path: Array = bots._bfs(bo.position, Vector3(st.x, work_y, st.z), "deck", bo)
			print("[trucktest]   station %s walkable %s roomy %s, start walkable %s, bounds %s, path %d" % [str(st), _walkable(st, "deck", bo), bots._roomy(Vector3(st.x, work_y, st.z), "deck", bo), _walkable(bo.position, "deck", bo), str(walk_bounds("deck")), path.size()])
		if _tt_moved and bo.busy == "boom":
			print("[trucktest] boom operator back on the remote after %.1fs" % (_tt_t - 3.0))
			_tt_t = -1.0
		elif _tt_moved and _tt_t > 60.0:
			print("[trucktest] FAIL: the boom operator never got back to the remote (at %s)" % str(bo.position))
			get_tree().quit(1)
	if _truck_test and phase == "pour":
		for tr in line.trucks:
			if tr["state"] == "back" and not _tt_parked:
				# (the pump operator right behind the truck backing in: the hopper stall seen 15 Nov)
				_tt_parked = true
				var rear: Vector3 = (tr["node"] as Node3D).global_transform * Vector3(-5.6, 0, 0)
				var pp = crew.crew["pump"]
				pp.position = Vector3(17.0, 0, 6.8) if not spire else LineScript.PUMP_POS + LineScript.DIR * 6.6 + LineScript.SIDE * 0.5     # (its old waiting spot by the panel: the stall in the logs)
				print("[trucktest] pump operator put behind the reversing truck's rear at %s" % str(pp.position))
			if tr["state"] == "back" and float(tr.get("blocked_t", 0.0)) > 25.0:
				print("[trucktest] FAIL: a truck sat 25 s behind someone and never reached the hopper")
				get_tree().quit(1)
	if _truck_test and phase == "pour" and _filled_ratio() >= 1.0:
		print("[trucktest] PASS: the slab filled after the bad loads and the blockage")
		_truck_test = false

## Spire: the podium's brick and its scaffold as they stand at pour `at` (rebuilt only on a change).
var _spire_in: Node3D          # what's inside round the boom's column (spire_inside.gd)
var _pod_stage := [-1, false]
func _podium_face(at: int) -> void:
	var stg: Array = SpireSite.podium_stage(at)
	if stg == _pod_stage:
		return
	_pod_stage = stg
	# (the scaffold's clear at the hoist, and where the line and the crew go in to the column's ladder)
	var way := [LineScript.PIPE_IN.x - 1.0, LineScript.LADDER_FOOT.x + 2.2] if LineScript.STACK else [10.6, 16.6]
	SpireSite.build_podium_face(self, stg[0], stg[1], [[HOIST_X - 2.0, HOIST_X + 2.0], way])

## Spire: a new level. The core's jump form jumps to stay LEAD levels ahead of the deck, the bot
## crew's pour B is reset, and the camera swings round to look across pour A at the core.
func _spire_level() -> void:
	if _spire_core.is_empty():
		_spire_core = SpireSite.build_core(building)
	if _spire_b == null:
		_spire_b = SpireB.new()
		add_child(_spire_b)
		_spire_b.build(self)
	else:
		_spire_b.start_level()
	var lead := int(SpireSite.d["jump_form"]["lead_levels"])
	SpireSite.set_core(_spire_core, level_y(0) - 0.3, level_y(mini(k + 1 + lead, floors() + 1)), FH)
	_podium_face(k)
	cam_yaw = lerp_angle(cam_yaw, SpireSite.cam_yaw(), 1.0)
	# Climb day (every third level): the tower crane lifts the boom's whole column up through the
	# openings, a storey and more at a time, and it's wedged at its new height (_process). Between
	# climbs it stands where it is.
	var want := spire_mast_head(k)
	_spire_jack = 0.0
	_mast_due = k in spire_climb_levels() and k >= SPIRE_CLIMB
	if _mast_due:
		# (it stands where it's been for the last three levels till the crane lifts it: mast_climb.gd)
		_spire_tower(level_y(k + 1) - 0.3, spire_mast_head(k - 1), k - 1)
	else:
		_spire_tower(level_y(k + 1) - 0.3, want)
	if mast == null:
		mast = MastClimb.new()
		mast.game = self
		add_child(mast)
		mast.finished.connect(_on_mast_done)
	_spire_crane(level_y(k + 1))
	if LineScript.STACK:
		if _spire_in == null:
			_spire_in = SpireInside.new()
			_spire_in.game = self
			add_child(_spire_in)
		_spire_in.build(k)
	if line != null:
		line.rebuild_riser()

## The height of the other crew's boom head. Theirs is its own rig: it never follows ours while ours
## is on the crane's hook or lying on the deck on a climb day (it steps up once the day's done).
func _spire_b_head() -> float:
	if erect != null and erect.active:
		return spire_mast_head(k)
	if mast != null and mast.active and mast.get("from_head") != null:
		return mast.from_head
	return spire_mast_head(k - 1) if _mast_due else spire_mast_head(k)

## Spire's tower crane stood outside the tower on the Ann St side, tied to the building (John's
## fly-by photos, about the middle of that face): here it's on the footpath clear of the podium, along
## at the Clark Lane end so it isn't between the camera and the slab, its mast a few sections over the deck.
func _spire_crane(deck: float) -> void:
	if climb == null or climb.crane == null:
		return
	var cx := 23.0       # (west of the ladder tower: out of the way of the view in over Ann St)
	climb.MAST = Vector3(cx, 0, SpireSite.boundary_z(cx) + 1.35)
	climb.crane.position = climb.MAST
	# (well over the placing booms at full stretch: head 3 floors up, a 15 m arm standing, and clear air)
	var want := deck + 3.0 * FH + 3.2 + 32.0
	var n := 0
	for c in climb.crane.get_children():
		if c != climb.crane_slew and not c.has_meta("baked"):
			n += 1
	var added := false
	while n * LS < want:
		var sec := F.lattice_section(LS, 2.2)
		sec.position.y = n * LS
		climb.crane.add_child(sec)
		n += 1
		added = true
	if added:
		# (the mast's sections never move: one mesh a material for the lot, made again as it grows; the
		# slewing part on top turns, so it's left out)
		climb.crane_slew.set_meta("nobake", true)
		F.bake(climb.crane)
	climb.CRANE_H = n * LS
	climb.crane_slew.position.y = climb.CRANE_H

func wants_cold_open() -> bool:
	return shot_dir != "" and "coldopen" in _shot_only and not _shots_taken.has("coldopen")

func _menu_deck_y(fp: int) -> float:
	return level_y(fp + 1) - 0.3

func _menu_sections(fp: int) -> int:
	var n := 4
	for c in CLIMB_LEVELS:
		if fp >= int(c):
			n += SECTIONS_PER_CLIMB
	return n

func _menu_build() -> void:
	_menu_floors = Node3D.new()
	add_child(_menu_floors)
	var grey := F.color_mat(Color("b5b6b3"))
	var dark := F.color_mat(Color("3a3f45"))
	var col := F.mat("column")
	var plan := PackedVector2Array(OTHER_WING)
	var core: Array = Geometry2D.offset_polygon(plan, -1.5)
	var wall := plan.slice(1)
	wall.append(Vector2(10.7, -1.15))
	var inset: Array = Geometry2D.offset_polygon(wall, -0.2)
	for i: int in (floors() if spire else FLOORS):
		var f := Node3D.new()
		f.position.y = level_y(i)
		_menu_floors.add_child(f)
		if spire:
			# (Spire: the real plate, every level: the floor page shows the one picked)
			SpireSite.floor_slab(f, FH, 0.3, FH)
			var o3 := Node3D.new()
			var s3 := Node3D.new()
			f.add_child(o3)
			f.add_child(s3)
			_menu_storeys.append({"node": f, "open": o3, "skin": s3})
			continue
		f.add_child(F.box(Vector3(BW + 0.6, 0.3, BD + 0.6), grey, Vector3(SC.x, FH - 0.15, SC.z)))
		f.add_child(F.prism(plan, FH - 0.3, 0.3, grey))
		# (open frame for the first storeys under the deck...)
		var open := Node3D.new()
		f.add_child(open)
		open.add_child(F.box(Vector3(BW - 3.0, FH - 0.3, BD - 3.0), dark, Vector3(SC.x, (FH - 0.3) * 0.5, SC.z)))
		for c in _column_xz():
			open.add_child(F.box(Vector3(0.6, FH - 0.3, 0.6), col, Vector3(SC.x + c.x, (FH - 0.3) * 0.5, SC.z + c.y)))
		if not core.is_empty():
			open.add_child(F.prism(core[0], 0.0, FH - 0.3, dark, false))
		# (...and the cladding and glass further down)
		var skin := Node3D.new()
		f.add_child(skin)
		skin.add_child(F.box(Vector3(BW - 0.4, FH - 0.3, BD - 0.4), F.riverlight_mat(), Vector3(SC.x, (FH - 0.3) * 0.5, SC.z)))
		if not inset.is_empty():
			skin.add_child(F.prism(inset[0], 0.0, FH - 0.3, F.riverlight_mat(), false))
		skin.add_child(F.box(Vector3(3.0, FH - 0.3, 8.0), F.color_mat(Color("2f3538")), Vector3(9.25, (FH - 0.3) * 0.5, -6.6)))
		_menu_storeys.append({"node": f, "open": open, "skin": skin})
	# The deck picked: its columns, and the formwork the crew stand on
	_menu_deck = Node3D.new()
	_menu_floors.add_child(_menu_deck)
	for c in _column_xz():
		_menu_deck.add_child(F.box(Vector3(0.6, FH - 0.3, 0.6), col, Vector3(SC.x + c.x, -(FH - 0.3) * 0.5, SC.z + c.y)))
	# (the game's own deck: ply, edge forms, both mats of steel. The form
	# on the street side is left off, so the concrete has somewhere to go)
	_menu_pour = PourScript.new()
	_menu_deck.add_child(_menu_pour)
	_menu_pour.position = Vector3(SC.x, 0, SC.z)
	_menu_pour.build(BW, BD, _column_xz())
	_menu_pour.open_front = true
	_menu_pour.open_time = 1.0e6
	_menu_pour.vol_k = 1.0
	_menu_pour.splash_r = 0.45
	_menu_pour._make_kernel()
	_menu_pour.set_edge_view(0.0)
	(_menu_pour._rect_parts[1] as Node3D).visible = false
	if spire:
		_menu_pour.set_poly(_spire_rel(SpireSite.poly("A")), [_spire_rel(SpireSite.opening())])
		# (pour B's formwork is up too: the whole level's decked before either half is poured)
		var bdeck := Node3D.new()
		_menu_deck.add_child(bdeck)
		bdeck.add_child(F.prism(SpireSite.poly("B"), -0.12, 0.12, F.mat("ply")))
		var pb := SpireSite.poly("B")
		for j in pb.size():
			var fa: Vector2 = pb[j]
			var fb: Vector2 = pb[(j + 1) % pb.size()]
			var fm2 := (fa + fb) * 0.5
			var form := F.box(Vector3(fa.distance_to(fb) + 0.06, 0.45, 0.06), F.color_mat(Color("b07a45")), Vector3(fm2.x, 0.225, fm2.y))
			form.rotation.y = -atan2(fb.y - fa.y, fb.x - fa.x)
			bdeck.add_child(form)
	_menu_stream = F.cylinder(0.11, 1.0, F.color_mat(Color("6e7073")), Vector3.ZERO, 8)
	_menu_deck.add_child(_menu_stream)
	_menu_fall = MeshInstance3D.new()
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.5, 0.505, 0.51)
	fm.vertex_color_use_as_albedo = true   # (streaks down it, column by column)
	fm.roughness = 0.5
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_menu_fall.material_override = fm
	_menu_pour.add_child(_menu_fall)
	# The tower's later sections, for the floors it's climbed by
	_menu_mast = Node3D.new()
	_menu_mast.position = lattice.position
	_menu_floors.add_child(_menu_mast)
	for n in range(4, (4 + CLIMB_LEVELS.size() * SECTIONS_PER_CLIMB) if not spire else 4):
		var sec := F.lattice_section(LS, LW)
		sec.position.y = n * LS
		_menu_mast.add_child(sec)
	_build_boom(18.0, 18.0, true, 1.0 if spire else RL_STRETCH)

func _update_menu_floors(delta: float) -> void:
	# (it stays up behind the hat rack if they go back to the crew page)
	var on: bool = kit == "" and is_instance_valid(selector) and (phase == "select" or (phase == "roles" and _menu_floors != null))
	var fp: int = selector.floor_pick() if on else -1
	if not on:
		if _menu_floors != null:
			_menu_floors.visible = false
		return
	if _menu_floors == null:
		_menu_build()
	_menu_t += delta
	_menu_floors.visible = fp >= 0
	# (no station signs behind the menu: the game shows them again each frame)
	for key in stations:
		(stations[key]["node"] as Node3D).visible = false
	var deck_y := _menu_deck_y(fp) if fp >= 0 else 0.0
	if fp != _menu_fp:
		for i in _menu_storeys.size():
			var e: Dictionary = _menu_storeys[i]
			var f: Node3D = e["node"]
			var was: bool = f.visible
			f.visible = i < fp
			(e["skin"] as Node3D).visible = i < fp - FACADE_LAG
			(e["open"] as Node3D).visible = i >= fp - FACADE_LAG
			if f.visible and not was and _menu_fp >= 0:
				# (the floor they've just left goes up under them)
				f.scale.y = 0.05
				create_tween().tween_property(f, "scale:y", 1.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			else:
				f.scale.y = 1.0
		var secs := _menu_sections(maxi(fp, 0))
		for n in _menu_mast.get_child_count():
			(_menu_mast.get_child(n) as Node3D).visible = n + 4 < secs
		# (the crew hop up, or down, one after the other)
		_menu_hop.clear()
		for i in crew.ROLES.size():
			var p = crew.crew[crew.ROLES[i]]
			_menu_hop.append([p.position.y, deck_y, -0.07 * i if _menu_fp > -2 else 1.0])
		if _menu_fp > -2:
			sfx.hit("thud")
		_menu_fp = fp
		_menu_wash()
	# The rig (walkway, rails, edge screens) rides at the deck, and the
	# tower's head at the height it's climbed to
	rig.position.y = lerpf(rig.position.y, deck_y, minf(1.0, delta * 6.0))
	if spire:
		_spire_tower(rig.position.y, lerpf(head.position.y, spire_mast_head(maxi(fp, 0)), minf(1.0, delta * 6.0)), maxi(fp, 0))
		if _spire_core.is_empty():
			_spire_core = SpireSite.build_core(_menu_floors)
		var lead := int(SpireSite.d["jump_form"]["lead_levels"])
		SpireSite.set_core(_spire_core, level_y(0) - 0.3, level_y(mini(maxi(fp, 0) + 1 + lead, floors() + 1)), FH)
	else:
		head.position.y = lerpf(head.position.y, _menu_sections(maxi(fp, 0)) * LS, minf(1.0, delta * 6.0))
	if fp >= 0:
		_menu_deck.position.y = deck_y
	# The crew, in a row along the street edge for the photo
	for i in crew.ROLES.size():
		var role: String = crew.ROLES[i]
		var p = crew.crew[role]
		var pose: Array = MENU_POSE[role]
		var h: Array = _menu_hop[i]
		h[2] = float(h[2]) + delta / 0.4
		var u := clampf(float(h[2]), 0.0, 1.0)
		var y: float = lerpf(float(h[0]), float(h[1]), ease(u, -2.0)) + sin(u * PI) * 0.9 * (0.0 if is_equal_approx(float(h[0]), float(h[1])) else 1.0)
		if fp >= 0:
			p.position = Vector3(float(pose[0]), y, (SpireSite.front_z(float(pose[0])) if spire else SC.z + BD * 0.5) - 1.4)
			# (they stand in whatever's reached them, boots just under)
			var wet: float = _menu_pour.height_at(p.position - _menu_pour.position)
			p.position.y += maxf(0.0, wet - BOOT_SINK)
		else:
			p.position = Vector3(15.0 + 2.2 * i, y, 9.5)
		p.model.rotation.y = 0.0
		var wob := sin(_menu_t * 5.0 + i * 1.7) * 0.25 if bool(pose[3]) else 0.0
		p.pose_arms(Vector3(0, 0, float(pose[1])), Vector3(0, 0, float(pose[2]) + wob))
	if fp < 0:
		sfx.set_loop("concrete_pour", 0.0)
		return
	# The boom, pouring behind them. It's real concrete on the real deck:
	# it heaps up under the hose, slumps out toward the open street edge,
	# and (left long enough) goes over it. The hose runs just hard enough
	# that it gets there as the countdown's getting short.
	var d: float = selector.site_dawdle()
	if d < _menu_d - 0.05:
		_menu_wash()
	_menu_d = d
	var menu_tip := MENU_TIP if not spire else Vector3(MENU_TIP.x, 0, SpireSite.front_z(MENU_TIP.x) - 3.6)
	var tl := Vector3(menu_tip.x - SC.x, 0, menu_tip.z - SC.z)
	var mh: float = _menu_pour.height_at(tl)
	if phase == "select":
		var edge := BD * 0.5 - tl.z
		var cell: float = _menu_pour.dx
		var toe := 0.0
		while toe < edge and float(_menu_pour.height_at(tl + Vector3(0, 0, toe + cell))) > 0.02:
			toe += cell
		var want: float = maxf(1.0, edge * d / selector.LATE_AT) if d < selector.LATE_AT else edge + 0.45
		var rate := clampf(0.3 + 4.0 * (want - toe), 0.2, 3.0) * clampf((1.5 - mh) / 0.5, 0.15, 1.0)
		_menu_pour.deposit(tl, rate * delta)
	_menu_pour.step(delta)
	_menu_fall_update(delta)
	var tipw := Vector3(menu_tip.x, deck_y, menu_tip.z)
	var hp := head.global_position + Vector3(0, SHOULDER, 0)
	var t := tipw + Vector3(0, 1.6 + HOSE + mh, 0)
	var hv := Vector2(t.x - hp.x, t.z - hp.z)
	yaw_node.rotation.y = atan2(-hv.y, hv.x)
	var hd := hv.length()
	var ty := t.y - hp.y
	var reach := clampf(sqrt(hd * hd + ty * ty), 1.0, l1 + l2 - 0.05)
	var phi := atan2(ty, hd)
	var a := acos(clampf((l1 * l1 + reach * reach - l2 * l2) / (2.0 * l1 * reach), -1.0, 1.0))
	var b := acos(clampf((l1 * l1 + l2 * l2 - reach * reach) / (2.0 * l1 * l2), -1.0, 1.0))
	if zboom != null:
		zboom.pose(hd, ty)
	else:
		arm1.rotation.z = phi + a
		arm2.rotation.z = -(PI - b)
		tip.rotation.z = -(arm1.rotation.z + arm2.rotation.z)
	var fall := 1.6
	_menu_stream.position = Vector3(tipw.x, mh + fall * 0.5 - 0.1, tipw.z)
	_menu_stream.scale = Vector3(1.0 + 0.15 * sin(_menu_t * 23.0), fall + 0.2, 1.0 + 0.15 * sin(_menu_t * 19.0))
	_menu_stream.visible = phase == "select"
	sfx.set_loop("concrete_pour", 0.5 if phase == "select" else 0.0)

## A clean deck again: a new floor picked, or the countdown's started over.
func _menu_wash() -> void:
	if _menu_pour == null:
		return
	_menu_pour.reset()
	_menu_run.fill(0.0)
	_menu_over = 0.0
	_menu_fall.mesh = null

## Is the menu's concrete going over the slab's edge? (the floor pick page
## tells the crew to get on with it)
func menu_spilling() -> bool:
	return _menu_floors != null and _menu_over > 0.03

## The sheet of concrete off the open edge: over the ply's lip and down the
## building's face. It starts at the height of the concrete at the edge, so
## it's one piece with the heap, and each column of it runs down at its own
## pace, so its bottom edge comes down in tongues.
func _menu_fall_update(delta: float) -> void:
	var nx: int = _menu_pour.NX
	var flow: PackedFloat32Array = _menu_pour.front_flow
	if flow.size() != nx:
		return
	if _menu_run.size() != nx:
		_menu_run.resize(nx)
		_menu_run.fill(0.0)
	var cell: float = _menu_pour.dx
	var total := 0.0
	var c0 := nx
	var c1 := -1
	for ix in nx:
		var f := flow[ix]
		total += f * cell
		if f > 0.02:
			var n1 := 0.5 + 0.5 * sin(ix * 0.83 + 1.7) * sin(ix * 0.31 + 0.4)
			var n2 := 0.5 + 0.5 * sin(ix * 1.9 + 4.0)
			var run := _menu_run[ix]
			_menu_run[ix] = minf(run + (0.5 + 1.5 * n1 + 0.5 * n2 + 1.3 * run) * delta, FH * (1.5 + 1.5 * n1))
		if f > 0.004 or _menu_run[ix] > 0.0:
			c0 = mini(c0, ix)
			c1 = maxi(c1, ix)
	_menu_over = total
	if c1 < 0:
		_menu_fall.mesh = null
		return
	c0 = maxi(c0 - 1, 0)
	c1 = mini(c1 + 1, nx - 1)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z0 := BD * 0.5
	var lip := z0 + 0.3
	const ROWS := 6
	var edge: PackedFloat32Array = _menu_pour.front_edge
	var curved: bool = not _menu_pour.poly.is_empty() and edge.size() == nx
	for ix in range(c0, c1 + 1):
		if curved:
			# (Spire: the sheet follows the slab's own street edge)
			z0 = edge[ix]
			lip = z0 + 0.3
		var a := maxi(ix - 1, 0)
		var b := mini(ix + 1, nx - 1)
		var th := maxf(0.0, (0.25 * flow[a] + 0.5 * flow[ix] + 0.25 * flow[b]) / 5.0)
		var ln := 0.25 * _menu_run[a] + 0.5 * _menu_run[ix] + 0.25 * _menu_run[b]
		if th > 0.002:
			th += 0.03
		var x := -BW * 0.5 + (ix + 0.5) * cell
		# (nothing coming over here: tucked away inside the ply)
		var sink := 0.0 if th > 0.002 or ln > 0.01 else -0.04
		var t := 0.0 if sink < 0.0 else 0.04 + minf(th * 0.9, 0.12)
		var shade := 0.9 + 0.2 * (0.5 + 0.5 * sin(ix * 2.7 + 0.9) * sin(ix * 1.13 + 2.2))
		st.set_color(Color(shade, shade, shade))
		st.add_vertex(Vector3(x, th + sink, z0 - 0.06))
		st.add_vertex(Vector3(x, th * 0.9 + sink, lip - 0.02))
		st.add_vertex(Vector3(x, th * 0.35 + sink, lip + t))
		st.add_vertex(Vector3(x, sink - minf(ln, 0.35), lip + t))
		st.add_vertex(Vector3(x, sink - ln * 0.8, lip + t * 0.8))
		st.add_vertex(Vector3(x, sink - ln, lip + 0.02))
	for q in c1 - c0:
		for r in ROWS - 1:
			var i := q * ROWS + r
			st.add_index(i)
			st.add_index(i + ROWS)
			st.add_index(i + ROWS + 1)
			st.add_index(i)
			st.add_index(i + ROWS + 1)
			st.add_index(i + 1)
	st.generate_normals()
	_menu_fall.mesh = st.commit()

func _apply_kit(which: String) -> void:
	_tour_due = true
	if _menu_yaw != INF:
		cam_yaw = _menu_yaw
	if _menu_floors != null:
		_menu_floors.queue_free()
		_menu_floors = null
		_menu_storeys.clear()
		_spire_core = {}       # (the menu's core went with its floors: the level builds its own)
		_menu_hop.clear()
		_menu_pour = null
		_menu_fall = null
		_menu_run.clear()
		_menu_over = 0.0
		# (the site page lifted the rig and the tower's head, and had the
		# crew's arms up)
		rig.position.y = 0.0
		if not spire:
			head.position.y = section_count * LS
		sfx.set_loop("concrete_pour", 0.0)
		for p in players:
			p.set_arms(0.0, 0.0)
	if which == "tutorial":
		tutorial = true
		_use_tut_frame()
		which = "tower"
		LineScript.use_column(Vector2(LAT_X, 0))
	if which == "bowen":
		bowen = true
		Bowen.frame(self)
		which = "truck"
	kit = which
	if is_instance_valid(selector) and not tutorial and _start_level <= 1:
		_start_level = selector.start_level
	line = LineScript.new()
	add_child(line)
	# (the site's wear on the ground round the pump and the truck bay)
	if not tutorial:
		LookFx.grime(self, LineScript, OpsScript)
	if kit == "truck":
		# The boom rides on the pump truck itself; no tower, no riser, no climbs
		lattice.visible = false
		for d in head_deco:
			d.visible = false
		climb.visible = false
		# (on the truck's pedestal, behind the cab: boom_truck.gd)
		head.position = LineScript.pf(-1.6, 0.0, 3.25)
		if bowen:
			_build_boom(18.0, 18.0, true)    # (SCP's white Putzmeister, folded in a Z)
		else:
			_build_boom(19.0, 19.0)
			hud.toast("Truck boom it is. Mind the reach up top.", 2.4)
	elif tutorial:
		# The water tower's is SCP's free-standing set-up (John, 25 Nov): the square column on its X base,
		# the four-arm boom on top
		_build_boom(18.0, 18.0, true)
		_tut_free_mast()
	elif spire:
		# Spire ran separate placing booms, one per pour area. Ours stands on a square column up through
		# the slabs' openings (the Tannery's set-up, John 21 Nov: an MXR 36-4 T, about 36 m), climbed every
		# third level, so its head stands up to five floors over the deck: 36 m reaches both ends of pour A
		_build_boom(18.0, 18.0, true)
		hud.toast("Spire: your crew pours the Ann St side. The other crew's on pour B round the core with their own boom.", 3.0)
	else:
		# SCP's white four-arm Z boom (Spire's) on the Liebherr jacking tower (John, 2 Dec), its arms
		# run out to the MX 43/47Z's 42 m (RL_MODEL) so it reaches the east wing's far corner from the notch
		_build_boom(18.0, 18.0, true, RL_STRETCH)
		hud.toast(Settings.branded("Good call: that's the kit SCP ran on Riverlight."), 2.4)
	line.build(self, kit)
	if spire:
		# (Ann St's kerbside work zone: barriers, the gantry, the traffic controllers and the spotter)
		_spire_street = SpireStreet.new()
		add_child(_spire_street)
		_spire_street.build(self)
	line.whip.connect(_on_whip)
	poker = PokerScript.new()
	add_child(poker)
	poker.build(self)
	screed = ScreedScript.new()
	add_child(screed)
	screed.build(self)
	screed.rack_local = deck_pos("screed")
	finish = FinishCrew.new()
	add_child(finish)
	finish.build(self)
	shovel = ShovelCrew.new()
	add_child(shovel)
	shovel.build(self)
	ops = OpsScript.new()
	add_child(ops)
	ops.setup(self)
	if kit == "truck":
		line.add_truck_boom_body()
	if bowen:
		Bowen.site(self)
	crew.place_start()
	if is_instance_valid(selector):
		selector.queue_free()
	if tutorial:
		_tut_site()
		for key in DECK_STATIONS:
			(stations[key]["node"] as Node3D).position = deck_pos(key)
		ops.place()
		for p in players:
			if p.zone == "deck":
				p.position.x = clampf(p.position.x, -3.5, 3.5)
				p.position.z = clampf(p.position.z, -3.5, 3.5)
		_tut_prebuild()
		return
	_start_floor()

## One lift of the water tower: the shaft (cast with jump forms, so each lift
## shows its construction joint), then at the top the cone that flares out
## under the tank floor, and above that the tank's own wall.
func _tut_frame(frame: Node3D) -> void:
	var conc := F.mat("core")
	if k < TUT_FIRST:
		var sh := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = SHAFT_R
		cm.bottom_radius = SHAFT_R
		cm.height = FH
		cm.radial_segments = 40
		sh.mesh = cm
		sh.material_override = conc
		sh.position.y = FH * 0.5
		frame.add_child(sh)
		# The lift joint and the tie holes from the jump form
		var joint := MeshInstance3D.new()
		var jm := CylinderMesh.new()
		jm.top_radius = SHAFT_R + 0.02
		jm.bottom_radius = SHAFT_R + 0.02
		jm.height = 0.05
		jm.radial_segments = 40
		joint.mesh = jm
		joint.material_override = F.mat("column")
		joint.position.y = FH - 0.03
		frame.add_child(joint)
	elif k == TUT_FIRST:
		# The cone: from the shaft out to the tank floor's edge
		var cone := MeshInstance3D.new()
		var cn := CylinderMesh.new()
		cn.top_radius = TUT_R + 0.3
		cn.bottom_radius = SHAFT_R
		cn.height = FH - 0.42
		cn.radial_segments = 48
		cone.mesh = cn
		cone.material_override = conc
		cone.position.y = (FH - 0.42) * 0.5
		frame.add_child(cone)
	else:
		# The tank wall, up to the roof
		var wall := MeshInstance3D.new()
		var wm := CylinderMesh.new()
		wm.top_radius = TUT_R + 0.3
		wm.bottom_radius = TUT_R + 0.3
		wm.height = FH - 0.3
		wm.radial_segments = 48
		wm.cap_top = false
		wm.cap_bottom = false
		wall.mesh = wm
		var wmat := StandardMaterial3D.new()
		wmat.albedo_color = Color("b7bcc3")
		wmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		wall.material_override = wmat
		wall.position.y = (FH - 0.3) * 0.5
		frame.add_child(wall)
		# A painted band round the tank
		var band := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = TUT_R + 0.32
		bm.bottom_radius = TUT_R + 0.32
		bm.height = 0.5
		bm.radial_segments = 48
		bm.cap_top = false
		bm.cap_bottom = false
		band.mesh = bm
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color("4fa3ff")
		bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		band.material_override = bmat
		band.position.y = FH * 0.55
		frame.add_child(band)

## The shaft's first lifts are already cast when the tutorial starts.
func _tut_prebuild() -> void:
	for i in TUT_FIRST:
		_start_floor()
		(floor_nodes[k].get_node("Frame") as Node3D).scale.y = 1.0
		k += 1
	_start_floor()
	line.rebuild_riser()
	work_y = level_y(k)
	work_target = level_y(k)
	for p in players:
		if p.zone == "deck":
			p.position.y = work_y
	coach.start()

## Which height a person is working at: "deck", "street" or "mid" (partway
## up the ladder, or riding the hoist).
func _height_group(p) -> String:
	match p.zone:
		"deck":
			return "deck"
		"ground":
			return "street"
		"ladder", "hoist":
			if p.position.y > work_y - 2.5:
				return "deck"
			if p.position.y < 2.0:
				return "street"
	return "mid"

## The street band: a wide strip along the bottom with its own camera on the
## truck bay and the pump, framed in the colour of whoever's working down
## there. It slides up as the split opens and away again when it closes.
const SPLIT_Y := 9.0          # deck height (m) above which the street gets its own band
const BAND_FRAC := 0.38       # share of the screen height the band takes
const SPLIT_DIST := 12.0      # m between the deck crew and the street crew before the screen splits
const DIST_MAX := 30.0        # m: the main camera never pulls back further than this (people's view)
const BAND_CUE_K := 1.3       # the street crew's button size in the band, against the deck view's
var _split := 0.0
var _band_h := 0.0
var _band_d := 20.0
var band_box: SubViewportContainer
var band_view: SubViewport
var band_cam: Camera3D
var band_edge: ColorRect
var band_chip: PanelContainer
var band_chip_label: Label
var band_focus := Vector3(20, 0, 6)
var _mid_marks: Array = []

func _build_band() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	band_box = SubViewportContainer.new()
	# (not stretched: the view keeps its full size and the box slides up
	# over it. Stretched, the view was made again at a new size every frame
	# the band was opening or closing, which is dear)
	band_box.stretch = false
	band_box.clip_contents = true
	band_box.anchor_left = 0.0
	band_box.anchor_right = 1.0
	band_box.anchor_top = 1.0
	band_box.anchor_bottom = 1.0
	band_box.offset_top = 0
	band_box.offset_bottom = 0
	band_box.visible = false
	layer.add_child(band_box)
	band_view = SubViewport.new()
	band_view.world_3d = get_viewport().world_3d
	# (off till its frame's shown: the container turns it on and off with its
	# own visibility from then on, but not for a view added while it's hidden,
	# which would otherwise draw the whole scene every frame unseen)
	band_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	band_box.add_child(band_view)
	band_cam = Camera3D.new()
	band_cam.fov = 34.0
	band_cam.far = 400.0
	band_cam.cull_mask = 0xFFFFF & ~CLOSE_ONLY
	band_view.add_child(band_cam)
	band_edge = ColorRect.new()
	band_edge.anchor_right = 1.0
	band_edge.offset_bottom = 4
	band_edge.color = UI.ROLE["pump"]
	band_box.add_child(band_edge)
	band_chip = PanelContainer.new()
	var csb := StyleBoxFlat.new()
	csb.bg_color = UI.ROLE["pump"]
	csb.corner_radius_top_left = 10
	csb.corner_radius_bottom_right = 12
	csb.content_margin_left = 10
	csb.content_margin_right = 12
	csb.content_margin_top = 4
	csb.content_margin_bottom = 4
	band_chip.add_theme_stylebox_override("panel", csb)
	band_chip.position = Vector2(0, 4)
	band_box.add_child(band_chip)
	band_chip_label = Label.new()
	band_chip_label.add_theme_font_size_override("font_size", 14)
	band_chip_label.add_theme_color_override("font_color", UI.INK)
	band_chip.add_child(band_chip_label)
	# Markers for anyone partway up the ladder, sitting on the line between
	for i in 4:
		var m := PanelContainer.new()
		var msb := StyleBoxFlat.new()
		msb.bg_color = Color.WHITE
		msb.set_corner_radius_all(10)
		msb.content_margin_left = 10
		msb.content_margin_right = 10
		msb.content_margin_top = 3
		msb.content_margin_bottom = 4
		m.add_theme_stylebox_override("panel", msb)
		var ml := Label.new()
		ml.add_theme_font_size_override("font_size", 15)
		ml.add_theme_color_override("font_color", UI.INK)
		m.add_child(ml)
		m.visible = false
		layer.add_child(m)
		_mid_marks.append({"panel": m, "label": ml, "style": msb})

func _update_band(delta: float, down: Array, mid: Array, split_e: float) -> void:
	if band_box == null:
		return
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var h: float = vs.y * BAND_FRAC * split_e
	band_box.visible = h > 2.0
	band_box.offset_top = -h
	_band_h = h
	# (the bottom of the HUD sits above the band, not under it)
	hud.set_bottom_inset(h if band_box.visible else 0.0)
	if band_box.visible:
		var bw := int(vs.x)
		var bh := int(maxf(8.0, vs.y * BAND_FRAC))
		if band_view.size != Vector2i(bw, bh):
			band_view.size = Vector2i(bw, bh)
		# Frame whoever's down there, with the pump and the truck bay in view
		var target := Vector3(20.5, 0.0, 7.0)
		var spread := 0.0
		if not down.is_empty():
			# (on a climb day, where each one's job wants them too: the pin
			# bags, the haul rope, the coffee van)
			var band_pts: Array = []
			for p in down:
				band_pts.append(p.position)
				if climb.active:
					var dest := _job_dest(p, 40.0)
					if dest.x != INF:
						band_pts.append(dest)
			var avg := Vector3.ZERO
			for q in band_pts:
				avg += q
			avg /= band_pts.size()
			for q in band_pts:
				spread = maxf(spread, (q - avg).length())
			target = target.lerp(Vector3(avg.x, 0.0, avg.z), 0.9)
		var d := minf(12.0 + spread * 0.8, 18.0 if not climb.active else 26.0)
		# Hands-on work down there (a slump test): the band moves in on it
		for p in down:
			var wf: Vector3 = work_focus(p)
			if wf.x != INF and down.size() == 1:
				target = Vector3(wf.x, 0.0, wf.z)
				d = 11.0
		band_focus = band_focus.lerp(target + Vector3(0, 1.4, 0), minf(1.0, delta * 2.5))
		_band_d = lerpf(_band_d, d, minf(1.0, delta * 2.5))
		d = _band_d
		var pitch := 0.48
		var off := Vector3(sin(cam_yaw) * cos(pitch), sin(pitch), cos(cam_yaw) * cos(pitch)) * d
		band_cam.position = band_focus + off
		band_cam.look_at(band_focus, Vector3.UP)
		var col: Color = UI.ROLE.get(down[0].role, UI.ROLE["pump"]) if not down.is_empty() else UI.ROLE["pump"]
		band_edge.color = col
		var chip_sb := band_chip.get_theme_stylebox("panel") as StyleBoxFlat
		if chip_sb.bg_color != col:
			chip_sb.bg_color = col
		var names := []
		for p in down:
			names.append(_who(p))
		band_chip_label.text = "STREET  ·  " + ", ".join(names) if not names.is_empty() else "STREET"
	# Ladder markers on the dividing line (or the bottom edge when not split)
	var line_y: float = vs.y - h if band_box.visible else vs.y - 30.0
	for i in _mid_marks.size():
		var mk: Dictionary = _mid_marks[i]
		var panel: PanelContainer = mk["panel"]
		panel.visible = i < mid.size() and split_e > 0.5
		if not panel.visible:
			continue
		var p = mid[i]
		var sx: float = camera.unproject_position(p.global_position).x
		sx = clampf(sx, 80.0, vs.x - 260.0)
		var below: bool = p.global_position.y < work_y * 0.5
		(mk["label"] as Label).text = "%s %s  %d m" % ["▼" if below else "▲", _who(p), int(round(p.global_position.y))]
		var mk_col: Color = UI.ROLE.get(p.role, Color.WHITE)
		if (mk["style"] as StyleBoxFlat).bg_color != mk_col:
			(mk["style"] as StyleBoxFlat).bg_color = mk_col
		panel.position = Vector2(sx - panel.size.x * 0.5, line_y - panel.size.y * 0.5)

## Two picture-in-picture cameras, bottom right, each framed in the colour of
## the job it's watching, with a small name chip.
const INSET := Vector2(352, 198)
var _inset_layer: CanvasLayer
func _build_insets() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	_inset_layer = layer
	for i in 2:
		var box := SubViewportContainer.new()
		box.stretch = true
		box.custom_minimum_size = Vector2(64, 40)   # (sized each frame to the screen)
		box.size = INSET
		box.anchor_left = 1.0
		box.anchor_right = 1.0
		box.anchor_top = 1.0
		box.anchor_bottom = 1.0
		box.offset_left = -16 - INSET.x - i * (INSET.x + 14)
		box.offset_right = -16 - i * (INSET.x + 14)
		box.offset_top = -16 - INSET.y
		box.offset_bottom = -16
		box.visible = false
		layer.add_child(box)
		var view := SubViewport.new()
		view.size = Vector2i(int(INSET.x), int(INSET.y))
		view.world_3d = get_viewport().world_3d
		# (off till its frame's shown, as the street band's)
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		box.add_child(view)
		var cam := Camera3D.new()
		cam.fov = 55.0
		cam.far = 400.0
		view.add_child(cam)
		cam.cull_mask = 0xFFFFF
		# The frame, in the job's colour
		var frame := Panel.new()
		var fsb := StyleBoxFlat.new()
		fsb.draw_center = false
		fsb.set_border_width_all(4)
		fsb.border_color = Color.WHITE
		fsb.set_corner_radius_all(10)
		fsb.anti_aliasing = true
		frame.add_theme_stylebox_override("panel", fsb)
		frame.set_anchors_preset(Control.PRESET_FULL_RECT)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(frame)
		# Name chip, top left, on a tab of the same colour
		var chip := PanelContainer.new()
		var csb := StyleBoxFlat.new()
		csb.bg_color = Color.WHITE
		csb.corner_radius_top_left = 10
		csb.corner_radius_bottom_right = 12
		csb.content_margin_left = 10
		csb.content_margin_right = 12
		csb.content_margin_top = 3
		csb.content_margin_bottom = 4
		chip.add_theme_stylebox_override("panel", csb)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.position = Vector2(0, 0)
		box.add_child(chip)
		var chip_row := HBoxContainer.new()
		chip_row.add_theme_constant_override("separation", 5)
		chip.add_child(chip_row)
		var chip_icon := TextureRect.new()
		chip_icon.custom_minimum_size = Vector2(18, 18)
		chip_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		chip_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		chip_icon.modulate = Color("0f1b2d")
		chip_row.add_child(chip_icon)
		var lab := Label.new()
		lab.add_theme_font_override("font", UI.font("head"))
		lab.add_theme_font_size_override("font_size", 16)
		lab.add_theme_color_override("font_color", Color("111111"))
		chip_row.add_child(lab)
		var badge := CueBadge.new()
		badge.position = Vector2(6, INSET.y - 76)
		badge.visible = false
		box.add_child(badge)
		# The slump test's step guide, just above its close-up
		var guide := SlumpGuide.new()
		guide.visible = false
		layer.add_child(guide)
		insets.append({"box": box, "view": view, "cam": cam, "label": lab, "badge": badge, "frame": fsb, "chip": csb, "icon": chip_icon, "chip_node": chip, "guide": guide})
	_build_gauge_pop(layer)

## The gauge close-up: a small camera on the pump's pressure gauge that pops
## up half a second before a spike, over the pump wherever it is on screen
## (kept inside its own half of a split screen and clear of the other pop-ups),
## with the A to kill it.
const GAUGE_POP := Vector2(250, 180)
var gauge_pop: SubViewportContainer
var _gauge_cam: Camera3D
var _gauge_badge
var _gauge_label: Label
var _gauge_frame: StyleBoxFlat

func _build_gauge_pop(layer: CanvasLayer) -> void:
	gauge_pop = SubViewportContainer.new()
	gauge_pop.stretch = true
	gauge_pop.size = GAUGE_POP
	gauge_pop.visible = false
	gauge_pop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(gauge_pop)
	var view := SubViewport.new()
	view.size = Vector2i(int(GAUGE_POP.x), int(GAUGE_POP.y))
	view.world_3d = get_viewport().world_3d
	# (off till its frame's shown, as the street band's)
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	gauge_pop.add_child(view)
	_gauge_cam = Camera3D.new()
	_gauge_cam.fov = 34.0
	_gauge_cam.far = 60.0
	_gauge_cam.cull_mask = 1
	view.add_child(_gauge_cam)
	var frame := Panel.new()
	_gauge_frame = StyleBoxFlat.new()
	_gauge_frame.draw_center = false
	_gauge_frame.set_border_width_all(4)
	_gauge_frame.border_color = UI.ALARM
	_gauge_frame.set_corner_radius_all(10)
	_gauge_frame.anti_aliasing = true
	frame.add_theme_stylebox_override("panel", _gauge_frame)
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gauge_pop.add_child(frame)
	var chip := PanelContainer.new()
	var csb := StyleBoxFlat.new()
	csb.bg_color = UI.ROLE["pump"]
	csb.corner_radius_bottom_right = 8
	csb.content_margin_left = 8
	csb.content_margin_right = 10
	csb.content_margin_top = 2
	csb.content_margin_bottom = 3
	chip.add_theme_stylebox_override("panel", csb)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gauge_pop.add_child(chip)
	_gauge_label = Label.new()
	_gauge_label.add_theme_font_override("font", UI.font("head"))
	_gauge_label.add_theme_font_size_override("font_size", 17)
	_gauge_label.add_theme_color_override("font_color", Color("111111"))
	chip.add_child(_gauge_label)
	_gauge_badge = CueBadge.new()
	_gauge_badge.position = Vector2(6, GAUGE_POP.y - 76)
	gauge_pop.add_child(_gauge_badge)

## Where a spot in the world is on the screen, and the view it's in: the
## street band when the screen's split and it's down on the street, else the
## deck view. {pt, region, seen}: seen is false when it's off the screen (pt
## is then pulled inside the region).
func _pop_spot(world: Vector3, street: bool) -> Dictionary:
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var split_on: bool = band_box != null and band_box.visible and _band_h > 120.0
	var use_band := split_on and street
	var band_h := _band_h if band_box != null and band_box.visible else 0.0
	var region := _pop_region(vs, band_h)
	if use_band:
		region = Rect2(16, vs.y - _band_h + 10, vs.x - 32, _band_h - 20)
	var cam: Camera3D = band_cam if use_band else camera
	var pt := Vector2(region.get_center().x, region.end.y)
	var seen := false
	if cam != null and not cam.is_position_behind(world):
		pt = cam.unproject_position(world)
		if use_band:
			var bv := Vector2(band_view.size)
			pt = Vector2(pt.x * vs.x / maxf(1.0, bv.x), vs.y - _band_h + pt.y * _band_h / maxf(1.0, bv.y))
		seen = region.has_point(pt)
	pt = pt.clamp(region.position, region.end)
	return {"pt": pt, "region": region, "seen": seen}

## Where on the screen the close-ups can go: clear of the task bar, or of
## the kit drawn round the screen (the boom along the top, the tower down
## the right, the trucks and pump along the bottom).
func _pop_region(vs: Vector2, band_h: float) -> Rect2:
	if hud != null and hud.assembly_on:
		var s := vs.y / 900.0
		return Rect2(16, 128.0 * s, vs.x - 16 - 150.0 * s, vs.y - 128.0 * s - maxf(150.0 * s, band_h))
	return Rect2(16, 96, vs.x - 32, vs.y - 112 - band_h)

## A box of `sz` near `pt` (above it, beside it, then below), inside `region`,
## picked to cover as little as it can of the spot itself and of `taken`.
func _place_pop(pt: Vector2, sz: Vector2, region: Rect2, taken: Array) -> Rect2:
	var gap := 28.0
	var tries := [Vector2(pt.x - sz.x * 0.5, pt.y - gap - sz.y), Vector2(pt.x + gap, pt.y - sz.y * 0.5),
			Vector2(pt.x - gap - sz.x, pt.y - sz.y * 0.5), Vector2(pt.x - sz.x * 0.5, pt.y + gap)]
	var at_pt := Rect2(pt - Vector2(30, 30), Vector2(60, 60))
	var best := Rect2(tries[0], sz)
	var best_cost := INF
	for i in tries.size():
		var c: Vector2 = tries[i]
		c.x = clampf(c.x, region.position.x, maxf(region.position.x, region.end.x - sz.x))
		c.y = clampf(c.y, region.position.y, maxf(region.position.y, region.end.y - sz.y))
		var r := Rect2(c, sz)
		var cost := float(i) * 50.0 + r.intersection(at_pt).get_area() * 4.0
		for o in taken:
			cost += r.intersection((o as Rect2).grow(10.0)).get_area()
		if cost < best_cost:
			best_cost = cost
			best = r
	return best

## A person (not a bot) is on the pump.
func _pump_played() -> bool:
	return crew != null and crew.crew.has("pump") and not crew.crew["pump"].bot

func _update_gauge_pop() -> void:
	if gauge_pop == null:
		return
	# (only for a person on the pump: with a bot there, it's its job, not theirs)
	gauge_pop.visible = phase == "pour" and line != null and line.gauge_popup() and not skyline and _pump_played()
	if not gauge_pop.visible:
		return
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var target: Vector3 = line.gauge_target()
	_gauge_cam.position = line.gauge_eye()
	_gauge_cam.look_at(target, Vector3.UP)
	# Which view the pump's in: the street band when split, else the main one
	var split_on: bool = band_box != null and band_box.visible and _band_h > GAUGE_POP.y * 0.6
	var region := _pop_region(vs, _band_h) if not split_on else Rect2(16, vs.y - _band_h + 10, vs.x - 32, _band_h - 20)
	var cam: Camera3D = band_cam if split_on else camera
	var pt := Vector2(region.position.x + region.size.x * 0.5, region.end.y)
	if not cam.is_position_behind(target):
		pt = cam.unproject_position(target)
		if split_on:
			pt = Vector2(pt.x, vs.y - _band_h + pt.y * _band_h / maxf(1.0, float(band_view.size.y)))
	# (a short band: the close-up shrinks to fit inside it)
	var k := minf(1.0, region.size.y / GAUGE_POP.y)
	var sz := GAUGE_POP * k
	gauge_pop.size = sz
	gauge_pop.scale = Vector2.ONE
	# Over the pump: just above it if there's room, else just below
	var r := Rect2(Vector2(pt.x - sz.x * 0.5, pt.y - 40.0 - sz.y), sz)
	if r.position.y < region.position.y:
		r.position.y = pt.y + 40.0
	r.position.x = clampf(r.position.x, region.position.x, region.end.x - sz.x)
	r.position.y = clampf(r.position.y, region.position.y, region.end.y - sz.y)
	# Clear of the other pop-ups: slide sideways off any it would cover
	for inset in insets:
		var b: SubViewportContainer = inset["box"]
		if not b.visible:
			continue
		var other := b.get_global_rect().grow(10.0)
		var gd: Control = inset["guide"]
		if gd.visible:
			other = other.merge(gd.get_global_rect().grow(10.0))
		if r.intersects(other):
			var left_x := other.position.x - sz.x
			var right_x := other.end.x
			if left_x >= region.position.x and (absf(left_x - r.position.x) <= absf(right_x - r.position.x) or right_x + sz.x > region.end.x):
				r.position.x = left_x
			elif right_x + sz.x <= region.end.x:
				r.position.x = right_x
	gauge_pop.position = r.position
	var spike: bool = line.spike_on
	var gauge_col: Color = UI.ALARM if spike or line.spike_warn else UI.ROLE["pump"]
	if _gauge_frame.border_color != gauge_col:
		_gauge_frame.border_color = gauge_col
	_gauge_badge.dot_color = UI.ROLE["pump"]
	_gauge_label.text = "PUMP GAUGE" if spike or line.spike_warn else "PUMP OFF"
	var akey := "A"
	_gauge_badge.position = Vector2(6, sz.y - 76)
	_gauge_badge.show_cue([akey, "KILL THE PUMP", -1.0, true, Vector2(-1, -1), true, false, false] if spike else ([akey, "get ready", -1.0, true, Vector2(-1, -1), false, false, false] if line.spike_warn else []))

func _add_section() -> void:
	var s := F.lattice_section(LS, LW)
	s.position.y = section_count * LS
	lattice.add_child(s)
	section_count += 1
	if section_count % 3 == 0 and not spire:
		var y := section_count * LS - 0.6
		add_child(F.beam(Vector3(SC.x + BW * 0.5 + 0.3, y, 0), Vector3(LAT_X - LW * 0.5, y, 0), 0.22, F.mat("steel")))

## The people playing (not bots), or the whole crew in an all-bot test.
func humans() -> Array:
	if not _cam_roles.is_empty():
		var out: Array = []
		for r in _cam_roles:
			out.append(crew.crew[r])
		return out
	var h: Array = crew.humans()
	# Camera test (pause menu): these bots count as people too
	for r in cam_test_roles():
		if crew.crew.has(r) and not h.has(crew.crew[r]):
			h.append(crew.crew[r])
	return h if not h.is_empty() else players

## The jobs the pause menu's camera test treats as people playing.
func cam_test_roles() -> Array:
	return Settings.CAM_TESTS[Settings.cam_test][1]

## Dev (`--cam=boom,pump`): the camera treats these bots as the people playing.
var _cam_roles: Array = []

## A buzz in a phone player's hand.
## How bright a person's gold assist is at their job right now: 1 full
## sparkle for someone new, fading to 0 (just the button) as they get it
## right, back up when they slip. The setting can lock it full or off; the
## tutorial is always full.
func gold_level(p) -> float:
	var mode := int(Settings.value("gold_mode"))
	if mode == 2:
		return 0.0
	if mode == 1 or tutorial or p.bot:
		return 1.0
	return clampf(1.0 - skill_of(p) * 1.15, 0.0, 1.0)

## Help follows the person, not the hat. Someone who says "first time on the
## tools tonight" (Y on the hat rack, or the toggle on their phone) learns
## from scratch for this session: their own skill per job, kept by their
## P number (it survives a job swap and a phone dropping out), and the crew
## character's saved skill is left alone. Everyone else uses the character's.
var learners := {}   # P number -> {role: 0..1}

func is_learner(p) -> bool:
	return p != null and not p.bot and learners.has(p.index)

## Bots keep their hand signs to themselves while a person's being asked for
## something urgent, or there are already three signs up.
const MAX_SIGNS := 3
func bots_quiet() -> bool:
	var live := 0
	for p in players:
		live += (p._balloons as Array).size()
		if not p.bot:
			for cu in p.cues:
				if bool(cu[3]) or bool(cu[5]):
					return true
	return live >= MAX_SIGNS

## How much help someone gets on their job now, in words for the crew page.
func help_level(p) -> String:
	if is_learner(p):
		return "FULL HELP"
	var s := skill_of(p)
	return "FIRST DAY" if s < 0.34 else ("ON SITE" if s < 0.67 else "TICKETED")

func set_learner(index: int, on: bool) -> void:
	if on and not learners.has(index):
		learners[index] = {}
	elif not on:
		learners.erase(index)

func skill_of(p) -> float:
	if is_learner(p):
		return float((learners[p.index] as Dictionary).get(p.role, 0.0))
	return Wallet.skill(p.char_id, p.role)

func _add_skill(p, d: float) -> void:
	if is_learner(p):
		var s: Dictionary = learners[p.index]
		s[p.role] = clampf(float(s.get(p.role, 0.0)) + d, 0.0, 1.0)
	else:
		Wallet.add_skill(p.char_id, p.role, d)

## A person pressed while their button was gold. Following the glow through a
## routine step (rodding, lifting, spotting) is worth very little towards
## their ticket at a job that has real calls in it; the calls themselves
## (learned() below) are what fade the help.
func gold_hit(p) -> void:
	if not p.bot:
		_add_skill(p, GOLD_STEP_ROUTINE if CALL_JOBS.has(p.role) else GOLD_STEP)
		_gold_fx(p)

## A person made a real call (a slump call, a docket, a poker lift on the
## bubbles). Right is a big step towards their ticket (a poker lift, which
## comes every few seconds, a smaller one) and builds the streak that takes
## the slump reading's verdict away; wrong ends the streak.
const CALL_JOBS := ["line", "poker"]
const CALL_STEP := 0.05
const GOLD_STEP_ROUTINE := 0.003
var right_streak := {}   # "P number:job" -> right calls in a row (this session)

func learned(p, right: bool, step := CALL_STEP) -> void:
	if p == null or p.bot or p.get("covering"):
		return
	if right:
		_add_skill(p, step)
		right_streak[_streak_key(p)] = calls_in_a_row(p) + 1
	else:
		right_streak[_streak_key(p)] = 0
		# (a wrong call that costs points has already slipped them, in
		# score.award: this is for the ones that only show up later)
		slipped(p, 0.03)

## Three right calls in a row: they read the tape themselves now.
func calls_in_a_row(p) -> int:
	return int(right_streak.get(_streak_key(p), 0)) if p != null else 0

func _streak_key(p) -> String:
	return "%d:%s" % [p.index, p.role]

## The press landed on gold: the game holds its breath for a few frames and
## a gold ring runs out across the deck from their feet. (F2, the screen
## shake switch, turns the hold off too.)
const HIT_PAUSE := 0.06
var _goldfx_test := OS.get_cmdline_user_args().has("--goldfx")   # dev: a gold press every 3 s of the pour
var _hit_at := -10.0

func _gold_fx(p) -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.52
	tm.outer_radius = 0.64
	tm.rings = 40
	tm.ring_segments = 6
	ring.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.84, 0.25, 0.95)
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	ring.global_position = p.global_position + Vector3(0, 0.12, 0)
	ring.scale = Vector3(0.6, 0.5, 0.6)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(3.4, 0.5, 3.4), 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(ring.queue_free)
	# (not on top of the last one: six people can all land gold at once)
	var now := Time.get_ticks_msec() / 1000.0
	if shake_on and (not autotest or _goldfx_test) and now - _hit_at > 0.5 and not get_tree().paused:
		_hit_at = now
		Engine.time_scale = 0.05
		get_tree().create_timer(HIT_PAUSE, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)

## A person slipped (a mistake, a missed moment, a crewmate covering for
## them): the gold comes back up a bit.
func slipped(p, amount: float) -> void:
	if p != null and not p.bot:
		_add_skill(p, -amount)

const GOLD_STEP := 0.01   # about a hundred right presses to lose the gold

func haptic(p, pattern: String) -> void:
	if p != null and phones != null and not p.bot and p.remote_id >= 0:
		phones.vibrate(p, pattern)

# ------------------------------------------------------------------ geometry helpers

## The columns under the slab (slab-local x/z): the old four by two, or on
## Riverlight's wing a grid about 7 m each way.
func _column_xz() -> Array:
	var xs := [-BW * 0.5 + 0.6, -BW * 0.25, BW * 0.25, BW * 0.5 - 0.6]
	var zs := [-BD * 0.5 + 0.6, BD * 0.5 - 0.6]
	if BW > 20.0:
		xs = []
		for i in 5:
			xs.append(lerpf(-BW * 0.5 + 0.6, BW * 0.5 - 0.6, i / 4.0))
		zs = [-BD * 0.5 + 0.6, 0.0, BD * 0.5 - 0.6]
	var out := []
	for x in xs:
		for z in zs:
			out.append(Vector2(x, z))
	return out

## The lift core under the slab (slab-local), clear of the columns.
func _core_xz() -> Vector2:
	return Vector2(BW * 0.125, 0) if BW > 20.0 else Vector2(-2.0, 0)

func _make_pour() -> void:
	pour = PourScript.new()
	add_child(pour)
	pour.build(BW, BD, _column_xz())
	pour.walk_mid = WALK_MID
	pour.visible = false
	pour.position = Vector3(SC.x, 0, SC.z)
	if spire:
		# pour A's outline (the core's notch is cut out of it already)
		pour.set_poly(_spire_rel(SpireSite.poly("A")), [_spire_rel(SpireSite.opening())])
		pour.walk_loop = _spire_rel(SpireSite.poly("loop"))

## A Spire outline (game x/z) round the pour grid's centre.
func _spire_rel(pp: PackedVector2Array) -> PackedVector2Array:
	var o := PackedVector2Array()
	for p in pp:
		o.append(p - Vector2(SC.x, SC.z))
	return o

func pour_level() -> float:
	return level_y(k + 1)

func deck_top() -> float:
	return pour_level() - 0.3

func deck_open() -> bool:
	return phase != "select" and phase != "roles"

func _walkable(p: Vector3, zone: String, who = null) -> bool:
	if zone == "ground":
		var ok := (p.x >= 9.4 and p.x <= 33.5 and p.z >= -4.0 and p.z <= 12.5) or (p.x >= -9.5 and p.x <= 9.4 and p.z >= 6.9 and p.z <= 12.5)
		if spire:
			# Spire: Ann St's footpath and kerb lanes, off the podium's edge, round the hoist's
			# mast and the crane's
			ok = p.x >= -9.5 and p.x <= 33.5 and p.z <= LineScript.KERB_EDGE - 0.3 and p.z >= SpireSite.face_z(p.x) + 0.35
			if absf(p.x - (hoist_x - 1.25)) < 0.7 and absf(p.z - HOIST_Z) < 0.8:
				ok = false
			if climb != null and absf(p.x - climb.MAST.x) < 1.5 and absf(p.z - climb.MAST.z) < 1.5:
				ok = false
			if LineScript.STACK and p.x >= LineScript.LADDER_FOOT.x - 0.25 and p.x <= LineScript.LADDER_FOOT.x + 1.5 \
					and p.z >= SpireSite.mast_xz().y + 0.85 and p.z <= SpireSite.face_z(p.x) + 0.6:
				ok = true    # (the passage in through the podium to the column's ladder)
			var mz := SpireSite.mast_xz().y
			if LineScript.STACK and p.x >= LineScript.LADDER_FOOT.x - 0.25 and p.x <= LineScript.LADDER_FOOT.x + 6.5 \
					and p.z >= mz + 0.85 and p.z <= mz + 6.6:
				ok = true    # (and the ground floor's store room beside it: the winch and the parts racking)
		elif not tutorial and not bowen:
			# Riverlight's two wings come right up to the street: the west wing
			# east of x 14.3 and the east wing round the slab, with the boom
			# tower in the notch between them
			ok = (p.x >= NOTCH_E - 0.1 and p.x <= 33.5 and p.z >= 1.9 and p.z <= 12.5) or (p.x >= 8.4 and p.x <= NOTCH_E - 0.1 and p.z >= -1.2 and p.z <= 12.5) or (p.x >= -9.5 and p.x <= 8.4 and p.z >= 2.9 and p.z <= 12.5)
		if not ok:
			return false
		if kit == "tower" and not spire and absf(p.x - LAT_X) < 1.4 and absf(p.z) < 1.4:
			return false
		for st in stair_towers:
			if st.visible and st.blocks(p):
				return false   # (a stair tower's footprint: you go up it from its street side)
		if spire and LineScript.STAIRS and p.x > LineScript.LADDER.x - 0.9 and p.x < LineScript.LADDER.x + 2.2 and p.z < LineScript.LADDER.z + 0.7:
			return false   # (the foot of the scaffold stairs)
		# The pump and its hopper (on their 45 degree line), and the racking
		var pfr: Vector2 = LineScript.in_pf(p)
		if pfr.x > -2.6 and pfr.x < 4.2 and absf(pfr.y) < 1.2:
			return false
		if kit == "tower" and absf(p.x - LineScript.RACKING.x) < 0.8 and absf(p.z - LineScript.RACKING.z) < LineScript.RACK_LEN * 0.5 + 0.15:
			return false
		if line and line.truck_blocks(p):
			return false
		return true
	if tutorial:
		# The round deck and its scaffold ring, the walkway in from its edge,
		# and the hoist landing
		if Vector2(p.x, p.z).length() <= TUT_R + WALK_GAP + WALK_W - 0.3:
			return true
		if p.x >= 5.0 and p.x <= 11.0 and absf(p.z) <= 1.0:
			return true
		if p.x >= -7.1 and p.x <= -3.4 and p.z >= 3.4 and p.z <= 7.6:
			return true
	elif spire:
		# pour A and its scaffold (never into the jump form), the ladder tower's platform and the
		# hoist's landing
		if Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), SpireSite.poly("walk")):
			# (but not into the column's opening)
			var op := SpireSite.opening()
			return not (p.x > op[0].x - 0.25 and p.x < op[2].x + 0.25 and p.z > op[0].y - 0.25 and p.z < op[2].y + 0.25)
		if absf(p.x - hoist_x) <= 0.95 and p.z <= HOIST_Z - 0.75 and p.z >= SpireSite.front_z(p.x):
			return true
		return false
	elif RiverlightDeck.on and not bowen:
		# (round both wings and the boom tower's notch, never through the tower)
		return RiverlightDeck.walkable(p)
	elif absf(p.x - SC.x) <= BW * 0.5 + WALK_GAP + WALK_W - 0.3 and absf(p.z - SC.z) <= BD * 0.5 + WALK_GAP + WALK_W - 0.3:
		return true
	if p.x >= 7.0 and p.x <= 11.0 and absf(p.z) <= 1.0:
		return true
	if p.x >= 10.7 and p.x <= 14.2 and absf(p.z) <= 2.3:
		return true
	return false

## Nobody ever ends up inside a truck: a truck that pulls in or out over
## someone (or someone who's been pushed into one) is shuffled out to the
## nearest clear ground, so they can always get back to work.
func _clear_trucks_of_people() -> void:
	if line == null:
		return
	for p in players:
		if p.zone != "ground":
			continue
		if not line.truck_blocks(p.position):
			continue
		var best := Vector3.INF
		for ring in range(1, 12):
			var rad := 0.4 * ring
			for k2 in 16:
				var a := TAU * k2 / 16.0
				var q: Vector3 = p.position + Vector3(cos(a), 0, sin(a)) * rad
				if _walkable(q, "ground"):
					best = q
					break
			if best != Vector3.INF:
				break
		if best != Vector3.INF:
			p.position = Vector3(best.x, p.position.y, best.z)
			if autotest:
				print("[autotest]   moved %s out from inside a truck" % p.role)

## The box a level's walkable area sits in, for the bots' route search.
func walk_bounds(zone: String) -> Rect2:
	if zone == "deck" and spire:
		# (Spire: the whole of pour A's deck and its walkway, both sides of the boom tower)
		return Rect2(SC.x - BW * 0.5 - 2.0, SC.z - BD * 0.5 - 2.0, BW + 4.0, 2.6 - (SC.z - BD * 0.5 - 2.0))
	if zone == "deck" and RiverlightDeck.on and not tutorial and not bowen:
		return RiverlightDeck.bounds()
	if zone == "deck":
		var x0 := SC.x - BW * 0.5 - 2.0
		return Rect2(x0, SC.z - BD * 0.5 - 2.0, LAT_X + 2.6 - x0, BD + 4.0)
	if spire and LineScript.STACK:
		# (and the passage in under the podium to the column's ladder)
		var z0 := SpireSite.mast_xz().y + 0.5
		return Rect2(-9.6, z0, 43.6, 13.1 - z0)
	return Rect2(-9.6, -4.5, 43.6, 17.6)

func _filled_ratio() -> float:
	if kit == "truck":
		return clampf(pour.reach_coverage() / COVERAGE_DONE, 0.0, 1.0)
	return clampf(pour.coverage() / COVERAGE_DONE, 0.0, 1.0)

func _pour_local(world: Vector3) -> Vector3:
	return world - pour.position

func _can_reach(local: Vector3) -> bool:
	var hp := head.global_position + Vector3(0, SHOULDER, 0)
	var t: Vector3 = pour.position + local + Vector3(0, 1.3 + HOSE, 0)
	return hp.distance_to(t) <= l1 + l2 - 0.15

# ------------------------------------------------------------------ level factors

## Outside factors for this level's pour, shown on the briefing card.
func _level_cfg(level: int) -> Dictionary:
	var c := {}
	var temp := randi_range(21, 35)
	if level == 0:
		temp = 24
	c["temp"] = temp
	c["open"] = 44.0 - (temp - 21) * 1.0
	c["rain"] = level >= 2 and randf() < 0.25
	c["rain_at"] = randf_range(10.0, 30.0)
	c["rain_len"] = 14.0
	c["traffic"] = 1.5 if level >= 1 and randf() < 0.3 else 1.0
	c["late"] = 26.0 if c["traffic"] > 1.0 else 0.0
	c["defect"] = level == 1 or (level >= 2 and randf() < 0.35)
	c["gusty"] = level >= 4 and randf() < 0.2
	c["gust_at"] = randf_range(12.0, 30.0)
	c["dawn"] = level == DAWN_LEVEL or (_dawn_flag and level == maxi(0, _start_level - 1))
	# The day in the tower's story sets the weather to match its light
	if not tutorial and not bowen:
		var dawn: bool = c["dawn"]
		for key in Story.day(story_k(level))[3]:
			c[key] = Story.day(story_k(level))[3][key]
		c["dawn"] = dawn or c.get("dawn", false)
		c["open"] = 44.0 - (int(c["temp"]) - 21) * 1.0
		c["late"] = 26.0 if c["traffic"] > 1.0 else 0.0
	# Level 1 is the quiet one: good loads, no clamps letting go, and the
	# pump operator's one spike comes with plenty of warning
	c["quiet"] = level == 0
	if c["dawn"]:
		# (the trucks run before the traffic, and it's cool before sunrise)
		c["traffic"] = 1.0
		c["late"] = 0.0
		c["temp"] = mini(temp, 22)
		c["open"] = 44.0 - (c["temp"] - 21) * 1.0
	if tutorial or bowen:
		# A mild, still day with nothing extra going on
		c["temp"] = 22
		# (Bowen Hills: down in the shade of the dig, and the edges wait for the middle)
		c["open"] = 70.0 if bowen else 50.0
		c["rain"] = false
		c["traffic"] = 1.0
		c["late"] = 0.0
		c["defect"] = false
		c["gusty"] = false
		c["dawn"] = false
		c["quiet"] = false
	return c

## The toolbox talk before a pour: the day's conditions as chips, the pour
## plan, and each job's first move.
func _toolbox(wait: bool) -> Dictionary:
	var chips: Array = []
	var notes: Array = []
	var t: int = cfg["temp"]
	if not tutorial:
		notes.append(Story.line(story_k(k)))
		if spire and SpireSite.is_transfer(k):
			notes.push_front("Transfer slab: 1250 mm deep. More trucks, a longer pour. The bot crew's pouring B with the other boom.")
	if bool(cfg.get("quiet", false)):
		chips.append(["A QUIET ONE", ""])
		notes.append("Good loads all day. Pump op: one spike, and you'll see the needle climb first.")
	elif not tutorial and incident_level() == 1 and _trouble_n() >= 2:
		notes.append("The higher the line runs, the more goes wrong on it: expect about %d faults today." % _trouble_n())
	if is_dawn():
		chips.append(["DAWN POUR · 5:10 AM", "warn"])
	if t >= 31:
		chips.append(["HOT · %d°C" % t, "hot"])
		notes.append("Concrete goes off fast: about %ds to keep an edge wet. Started at first light." % int(cfg["open"]))
	else:
		chips.append(["%d°C" % t, ""])
	chips.append(["EDGE WET ~%ds" % int(cfg["open"]), ""])
	if cfg["rain"]:
		chips.append(["SHOWER DUE · DOUBLE PAY", ""])
		notes.append("Shower mid-pour: keep pouring. Everyone works slower in the heavy rain, and everything earned in it pays double.")
	if not tutorial and FloorCurve.frac(self) >= 0.5:
		notes.append("Up this high the plant's loads wander more: about 1 in %d is off. Test every truck." % int(roundf(1.0 / FloorCurve.offspec(self))))
	if not tutorial and k <= 1:
		notes.append("Fill to level and move on: concrete past %.1fx the slab comes off the quality." % Overpour.ALLOW)
	if cfg["traffic"] > 1.0:
		chips.append(["TRAFFIC", "warn"])
		notes.append("Kingsford Smith Drive's jammed: trucks spaced out, some running old. Check every docket.")
	if cfg["gusty"]:
		chips.append(["GUSTY", "warn"])
		notes.append("The boom parks over %d km/h until it eases." % int(BOOM_WIND))
	if k in climb_levels():
		chips.append(["CLIMBED TODAY", ""])
	var moves: Array = []
	for role in ["boom", "line", "pump", "hose", "poker", "screed"]:
		var p = crew.crew[role]
		var st: Array = UI.how(role, "pour")
		if st.is_empty():
			continue
		moves.append({"role": role, "btn": st[0][0], "text": st[0][1], "p": p.index, "bot": p.bot})
	return {"title": "WATER TOWER · TOOLBOX TALK" if tutorial else (Bowen.LABEL + " · TOOLBOX TALK" if bowen else (spire_title(k) if spire else "LEVEL %d · %s" % [k + 1, Story.title(k).to_upper()])),
		"plan": Bowen.PLAN if bowen else "%d bays, far end first, back toward the boom. Keep the edge wet." % pour.BAYS,
		"chips": chips, "notes": notes, "moves": moves, "wait": wait}

# ------------------------------------------------------------------ phases

func _set_phase(p: String) -> void:
	if autotest and phase != "":
		print("[autotest]   (%s took %.1fs)" % [phase, phase_t])
	if not p in ["changeover", "climb", "mastclimb"]:
		ClimbHats.restore(self)
	if not _pour_seats.is_empty() and not p in ["changeover", "climb", "mastclimb"]:
		# (the climb's done: everyone back on their pour-day hats)
		Changeover.restore(crew, _pour_seats)
		_pour_seats = {}
		if autotest:
			print("[autotest]   back on pour hats: %s" % ", ".join(crew.humans().map(func(h): return "P%d %s" % [h.index, h.role])))
	phase = p
	phase_t = 0.0
	# (the far things are built after the sun, and some come and go)
	if sun != null and (explore == null or not explore.active):
		far_shadows(false)
	if autotest and p == "pour":
		# `--pourhuman=<job>`: that job's left to an idle "person" from the pour on
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--pourhuman=") and crew.crew[arg.substr(12)].bot:
				crew.crew[arg.substr(12)].set_driver(crew.human_identity(1, true))
	if autotest or _dbg:
		print("[autotest] level %d: %s (head %.1f m, sections %d)" % [k + 1, p, head.position.y, section_count])

## The crews change over before a climb day (changeover.gd): the people playing take their climb
## seats (the cab too, on Spire), then `go` starts the climb. Bots-only crews go straight on.
const Changeover := preload("res://scripts/changeover.gd")
const ClimbHats := preload("res://scripts/climb_hats.gd")
const CabSeat := preload("res://scripts/cab_seat.gd")
var _changeover = null
var _pour_seats := {}        # person index -> pour-day job, while they're on climb seats

func _change_over(climb_kind: String, go: Callable) -> void:
	var was := Changeover.seats_now(crew)
	if Changeover.off_bot_seats(self, climb_kind):
		_pour_seats = was   # (someone was the boom op: a bot packs the boom on climb days)
	if not Changeover.wanted(self):
		ClimbHats.apply(self, climb_kind)
		go.call()
		return
	_pour_seats = was
	_set_phase("changeover")
	_changeover = Changeover.new()
	_changeover.setup(self, climb_kind)
	add_child(_changeover)
	_changeover.done.connect(func(cab):
		_changeover.queue_free()
		_changeover = null
		var cab_host = CabSeat.host_for(self, climb_kind)
		if cab != null and cab_host != null:
			cab_host.take_cab(cab)
		# (everyone into the day's hats: rigger blue, dogger purple, the crane op's white)
		ClimbHats.apply(self, climb_kind, cab)
		go.call())

func _start_floor() -> void:
	var f := Node3D.new()
	f.position.y = level_y(k)
	var frame := Node3D.new()
	frame.name = "Frame"
	f.add_child(frame)
	var col := F.mat("column")
	if tutorial:
		_tut_frame(frame)
	elif spire:
		# (Spire: the core and the slabs are spire_site.gd's; the columns and the deck's props go up
		# stage by stage, spire_floor_cycle.gd)
		SpireFloorCycle.begin(f, FH, k)
	elif not bowen:
		for c in _column_xz():
			frame.add_child(F.box(Vector3(0.6, FH - 0.3, 0.6), col, Vector3(SC.x + c.x, (FH - 0.3) * 0.5, SC.z + c.y)))
		var core := _core_xz()
		frame.add_child(F.box(Vector3(4.0, FH - 0.3, 4.0), F.mat("core"), Vector3(SC.x + core.x, (FH - 0.3) * 0.5, SC.z + core.y)))
	frame.scale.y = 0.01
	building.add_child(f)
	floor_nodes.append(f)
	pour.visible = false
	work_target = level_y(k)
	cfg = _level_cfg(k)
	if spire:
		hud.toast(spire_title(k), 3.5)
		_spire_level()
	elif bowen:
		hud.toast(Bowen.TITLE, 3.5)
	elif not tutorial:
		hud.toast("LEVEL %d · %s" % [k + 1, Story.title(k).to_upper()], 3.5)
		if west == null:
			west = WestWing.new()
			add_child(west)
			west.build(self, RiverlightDeck.crane_cut(PackedVector2Array(OTHER_WING)))
		west.start_level(k)
	crane_day.start_level(k)
	_set_phase("columns")

func _start_inspect() -> void:
	signed = false
	defect_fixed = not cfg["defect"]
	_defect_prog = 0.0
	climb.wind_mean = 36.0 if cfg["gusty"] else randf_range(14.0, 26.0)
	if cfg["defect"]:
		var dx := randf_range(-BW * 0.5 + 1.5, BW * 0.25)
		var dz := randf_range(-BD * 0.5 + 1.5, BD * 0.5 - 1.5)
		defect.position = SC + Vector3(dx, deck_top() + 0.5, dz)
		if spire:
			# (somewhere on our half of the slab itself, in from its edge: the box round it is mostly not slab)
			var m := 4
			for tries in 200:
				var nx: int = pour.NX
				var i: int = randi() % (nx * int(pour.NZ))
				var ix: int = i % nx
				var iz: int = i / nx
				if ix < m or ix >= pour.NX - m or iz < m or iz >= pour.NZ - m:
					continue
				if pour.mask[i] == 1 and pour.mask[i - m] == 1 and pour.mask[i + m] == 1 and pour.mask[i - m * nx] == 1 and pour.mask[i + m * nx] == 1:
					var c: Vector3 = pour.position + pour.cell_center(i)
					defect.position = Vector3(c.x, deck_top() + 0.5, c.z)
					break
		defect.visible = true
	engineer.visible = true
	engineer.position = SC + Vector3(-6.0, work_y, -4.0)
	# A crew with people in it reads the brief and says when they're ready
	_brief_ok = crew.humans().is_empty() or autotest
	_brief_hold = 0.0
	hud.show_toolbox(_toolbox(not _brief_ok or (autotest and not _cam_roles.is_empty())))
	_set_phase("inspect")
	_tour_begin()

# ------------------------------------------------------------------ the equipment tour

## The equipment tour (scripts/flight.gd): before the toolbox talk, the camera follows the
## concrete's route once, each machine named as it passes with whose job it is. The whole route
## the first time in a session, just the climb to the deck after that. A skips it.
## Dev: `--tour` plays it on test runs too, `--tourfull` the whole route every time.
var _tour: Dictionary = {}          # the tour while it's on: Flight.tour()'s keys and cues, "t", "cue"
var _tour_cap: CanvasLayer
static var _tour_seen := false      # this session's had the whole route
var _tour_due := false              # the level's just been picked: the next pour opens with the tour

func _tour_route() -> Array:
	var data: Dictionary = Flight.TOURS.get("spire" if spire else "riverlight", {})
	var out: Array = []
	for q in data.get("route", []):
		out.append([String(q[0]), Vector3(float(q[1]), float(q[2]), float(q[3]))])
	if not out.is_empty():
		return out
	# (no confirmed route for this tower yet: the places the level itself has)
	var gy := 0.0
	out.append(["truck", LineScript.BAY + Vector3(0, gy + 1.5, 0)])
	out.append(["hopper", LineScript.HOPPER + Vector3(0, gy + 1.0, 0)])
	out.append(["pump", LineScript.PUMP_POS + Vector3(0, gy + 1.0, 0)])
	var top := maxf(work_y, 3.0)
	var n := clampi(int(top / 12.0) + 1, 1, 5)
	if LineScript.PIPE_IN.is_finite():
		# (the line turns in through the podium and climbs inside, through the slab openings beside the
		# column. The camera stays outside the building's face and looks in at it: the see-through
		# circle (_update_see_through) opens the face, the slabs and the columns in front of the pipe.
		# Standing the camera in there with it put it inside the podium's walls.)
		var inp: Vector3 = LineScript.PIPE_IN
		out.append(["ground", Vector3(inp.x, 0.6, inp.z + 0.6)])
		var foot: Vector3 = LineScript.riser_at(0.6)
		out.append(["ground", foot, Vector3(foot.x, 0.6, inp.z + 0.6)])
		for i in n:
			var at: Vector3 = LineScript.riser_at(top * float(i + 1) / n)
			out.append(["up", at, Vector3(at.x, at.y, inp.z + 0.6)])
	else:
		out.append(["ground", LineScript.riser_at(0.6)])
		for i in n:
			out.append(["up", LineScript.riser_at(top * float(i + 1) / n)])
	if head != null:
		out.append(["column", head.global_position])
	# (the hose end isn't out over the deck until the boom's working: where the crew are)
	out.append(["hose", cam_focus])
	return out

func _tour_begin() -> void:
	var args := OS.get_cmdline_user_args()
	var forced := args.has("--tour") or args.has("--tourfull")
	_tour = {}
	if tutorial or kit == "truck" or line == null:
		return           # (the water tower's coach walks them round it)
	if not forced and (autotest or crew.humans().is_empty() or not _tour_due):
		return
	_tour_due = false       # (once, after the level's picked: not again before each pour that follows)
	_tour = {"t": 0.0, "cue": -1, "short": _tour_seen and not args.has("--tourfull")}
	_tour_seen = true
	hud.brief.visible = false

func _tour_end() -> void:
	_tour = {}
	hud.brief.visible = true
	phase_t = 0.0
	if _tour_cap != null:
		_tour_cap.queue_free()
		_tour_cap = null

## The tour's camera: `fin` is where the game's own camera wants to be (it looks at cam_focus).
func _tour_camera(delta: float, fin: Vector3) -> void:
	if not _tour.has("keys"):
		var tr := Flight.tour(_tour_route(), fin - cam_focus, fin, cam_focus, bool(_tour["short"]))
		if tr.is_empty():
			_tour_end()
			return
		_tour.merge(tr)
	if _human_a and float(_tour["t"]) > 0.4:
		_tour["skip"] = true
	var total: float = _tour["total"]
	_tour["t"] = minf(float(_tour["t"]) + minf(delta, 0.1) * (6.0 if _tour.get("skip", false) else 1.0), total)
	var t: float = _tour["t"]
	var keys: Array = _tour["keys"]
	var last: Array = keys[keys.size() - 1]
	last[1] = fin
	last[2] = cam_focus
	camera.position = Flight.at(keys, t, 1)
	camera.look_at(Flight.at(keys, t, 2), Vector3.UP)
	_tour["look"] = Flight.at(keys, t, 2)
	_tour["look_d"] = camera.position.distance_to(Flight.at(keys, t, 2))
	# (what's going by, and whose job it is)
	var cues: Array = _tour["cues"]
	var ci := -1
	for i in cues.size():
		if t >= float(cues[i][0]):
			ci = i
	if _tour_cap == null:
		_tour_cap = CanvasLayer.new()
		_tour_cap.layer = 6
		add_child(_tour_cap)
		var strip := UI.pill(Color(0.05, 0.06, 0.08, 0.85), Vector4(26, 10, 30, 10))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		row.add_child(UI.head("", 30, UI.GOLD))
		row.add_child(UI.head("", 34, Color("f4f2ec")))
		strip.add_child(row)
		_tour_cap.add_child(strip)
		UI.place(strip, Vector2(0, 1), Vector2(48, -64))
	if ci != int(_tour["cue"]) and ci >= 0:
		_tour["cue"] = ci
		var stop: Array = Flight.TOUR_STOPS[String(cues[ci][1])]
		var role := String(stop[3])
		var who := ""
		if role != "":
			who = UI.job_full(role).to_upper()
			var p = crew.crew.get(role)
			if p != null and not p.bot:
				who = "P%d · %s" % [p.index, who]
		var row := (_tour_cap.get_child(0) as Control).get_child(0)
		(row.get_child(0) as Label).text = who
		(row.get_child(0) as Label).add_theme_color_override("font_color", UI.ROLE.get(role, UI.GOLD))
		(row.get_child(0) as Label).visible = who != ""
		(row.get_child(1) as Label).text = String(stop[4])
		if autotest:
			print("[autotest]   tour %.1fs: %s" % [t, String(cues[ci][1])])
	(_tour_cap.get_child(0) as CanvasItem).modulate.a = smoothstep(0.0, 0.4, t) * (1.0 - smoothstep(total - Flight.TOUR_LAND_T, total - 0.5, t))
	if t >= total:
		_tour_end()

var _incidents: Array = []   # [{at: fill fraction, kind: "clamp"/"block"}]
var _fault_slack := 0.0       # medal slack for this pour's planned faults (score.fault_slack)
var _brief_ok := true        # someone's held A on the toolbox talk (or it ran out)

## How far through the hold to start the toolbox talk is (0..1), or -1 when
## it's not up (for the phones: "Hold A to start").
func brief_hold() -> float:
	if _brief_ok or hud == null or not hud.brief.visible:
		return -1.0
	return clampf(_brief_hold / BRIEF_HOLD, 0.0, 1.0)
var _brief_hold := 0.0       # how long A's been held on it
const BRIEF_HOLD := 0.8      # s of A to start
const BRIEF_AUTO := 20.0     # s till it starts itself
const REPORT_AUTO := 15.0    # s the slab report waits for an A before moving on
var _human_a := false        # a person pressed A this frame (for the brief and the slab report)
var _a_by                    # ...and who

func incident_level() -> int:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--incidents="):
			return int(arg.substr(12))
	if autotest:
		return 1
	return int(Settings.value("incidents"))

## On Normal, how many things go wrong on the line this pour. It builds
## with the building: one a day on the low floors while everyone's finding
## their feet, three a day by the top, when the crew knows every job.
func _trouble_n() -> int:
	if spire:
		# (34 pours and a long climb to every joint: one a day, two on every third floor higher up)
		return 2 if k > 8 and k % 3 == 0 else 1
	if k <= 2:
		return 1
	if k <= 7:
		return 2
	return 3

func _plan_incidents() -> Array:
	var lvl := incident_level()
	var out: Array = []
	if bool(cfg.get("quiet", false)):
		return out
	if tutorial:
		# The tutorial's first pour goes smoothly; the second has one weeping
		# clamp, to show the line hand's job
		if k == TUT_LAST and lvl > 0:
			out.append({"at": 0.4, "kind": "clamp"})
		return out
	match lvl:
		0:
			pass
		1:
			# (spread through the pour, one after the other; blockages
			# only turn up once there's more than one a day)
			var n := _trouble_n()
			var block_p := 0.12 * (n - 1)
			for i in n:
				var kind := "block" if randf() < block_p else "clamp"
				out.append({"at": (i + randf_range(0.2, 0.7)) / float(n) * 0.9, "kind": kind})
		2, 3:
			var per_bay: bool = lvl == 3 or k >= 2
			if per_bay:
				for b in pour.BAYS:
					var kind := "block" if randf() < (0.3 if lvl == 3 else 0.15) else "clamp"
					out.append({"at": (b + randf_range(0.15, 0.7)) / float(pour.BAYS), "kind": kind})
			else:
				out.append({"at": randf_range(0.2, 0.55), "kind": "clamp"})
	return out

func _start_pour() -> void:
	if not tutorial and not autotest and not bool(Settings.value("tower_started")):
		Settings.put("tower_started", true)
	covered_t = {}
	pour.reset()
	# (a big slab's face is longer, so each strip takes longer to come back
	# to: the concrete stays workable for longer to match, in game time)
	pour.open_time = cfg["open"] * sqrt(pour.vol_k)
	if kit == "truck":
		pour.set_reach(Callable(self, "_can_reach"))
	else:
		pour.reach_all()
	pour_clock = 0.0
	score.start_level()
	clamp_trigger = randf_range(0.2, 0.55)
	_incidents = _plan_incidents()
	# (the medal times get slack for the trouble planned on this floor)
	_fault_slack = score.fault_slack(_incidents) if kit != "truck" else 0.0
	if spire:
		# (Spire's riser starts 21 m up, and the transfer slab is 1250 mm deep: the medal times allow for it)
		# (pour A is half the floor, a U round the core: the boom has further to swing between its arms)
		_fault_slack += 0.8 * float(score.SILVER_T.get(kit, 80.0)) if SpireSite.is_transfer(k) else 10.0
	# (and the trucks come closer together and carry more, so the pump
	# isn't kept waiting on changeovers)
	if spire:
		# (the 1250 mm transfer slab takes much more concrete per square metre of deck)
		if not pour.has_meta("vol_k0"):
			pour.set_meta("vol_k0", pour.vol_k)
		pour.vol_k = float(pour.get_meta("vol_k0")) / (1.7 if SpireSite.is_transfer(k) else 1.0)
		# (and it stays workable longer: retarded mix, poured in layers)
		pour.open_time = cfg["open"] * sqrt(float(pour.get_meta("vol_k0"))) * (1.8 if SpireSite.is_transfer(k) else 1.0)
	line.load_m3 = line.TRUCK_LOAD * minf(BIG_SLAB_LOAD, sqrt(pour.vol_k)) * (LineScript.KERB_LOAD_K if LineScript.KERB else 1.0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--trucktest=") and int(arg.substr(12)) == k + 1:
			line.force_bad = 2
			line.force_top_block = true
			_incidents = [{"at": 0.05, "kind": "block"}] + _incidents
			_truck_test = true
	line.start_pour(pour.needed(), cfg)
	line.interval /= minf(BIG_SLAB_TRUCKS, sqrt(pour.vol_k))
	line._arrive_t = line.interval
	ops.start_pour()
	hud.show_brief(false)
	if is_dawn():
		hud.toast("%s · first truck, under the floodlights" % dawn_clock(), 3.0)
	engineer.visible = false
	defect.visible = false
	_set_phase("pour")
	if kit == "truck" and not pour.reach_full():
		hud.toast("Some of this slab is out of the truck boom's reach", 2.4)

func _finish_pour() -> void:
	pumping = false
	ops.end_pour()
	drop_hose()
	pour.set_splash(false, Vector3.ZERO)
	pour.show_bays(false)
	if kit == "truck":
		pour.hand_place()
	line.end_pour()
	rain.emitting = false
	pour.raining = false
	call_marker.visible = false
	# Whoever's on a poker (crew or players) finishes off behind the last load
	var pokers := 0
	for n in npcs:
		if n.visible:
			pokers += 1
	for p in players:
		if p.tool == "poker":
			pokers += 1
	pour.finish_vibration(minf(1.0, 0.4 * pokers))
	finish.clear()
	shovel.clear()
	poker.clear()
	screed.clear()
	for p in players:
		if p.busy == "boom":
			p.busy = ""
	_grade()
	_take_photo()
	_set_phase("screed")

# ------------------------------------------------------------------ the photo of the pour

## Someone on the street gets a photo as the last load goes in: the crew
## where they stood, the slab still wet. It goes on the slab report, and
## it's kept for that floor on the floor pick page.
var _photo_vp: SubViewport
var _photo_cam: Camera3D
var _photo_wait := -1      # frames till the picture can be read back
var _photo_k := -1
var _photos := {}           # level -> this run's photo of its pour

## Every floor's photo for the top-out album: this run's, or the last one
## saved for that floor.
func _album() -> Array:
	var out: Array = []
	for i in floors():
		var tex: Texture2D = _photos.get(i)
		if tex == null and FileAccess.file_exists(Settings.photo_path(i, photo_tower())):
			var img := Image.load_from_file(Settings.photo_path(i, photo_tower()))
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
		if tex != null:
			out.append({"tex": tex, "caption": "L%d · %s" % [i + 1, Story.title(i)]})
	return out

func _take_photo() -> void:
	if tutorial or DisplayServer.get_name() == "headless":
		return
	if _photo_vp == null:
		_photo_vp = SubViewport.new()
		_photo_vp.size = Vector2i(720, 480)
		_photo_vp.world_3d = get_viewport().world_3d
		_photo_vp.msaa_3d = Viewport.MSAA_2X
		_photo_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(_photo_vp)
		_photo_cam = Camera3D.new()
		_photo_cam.fov = 52.0
		_photo_cam.far = 900.0
		_photo_cam.cull_mask = 1
		_photo_vp.add_child(_photo_cam)
		_photo_cam.current = true
	var deck := deck_top()
	_photo_cam.look_at_from_position(Vector3(SC.x + 5.0, deck + 12.0, SC.z + BD * 0.5 + 10.0), Vector3(SC.x, deck + 0.4, SC.z - 1.0))
	_photo_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_photo_wait = 2
	_photo_k = k

func _update_photo() -> void:
	if _photo_wait < 0:
		return
	_photo_wait -= 1
	if _photo_wait >= 0:
		return
	var img: Image = _photo_vp.get_texture().get_image()
	if img == null or img.is_empty():
		return
	var tex := ImageTexture.create_from_image(img)
	_photos[_photo_k] = tex
	hud.set_slab_photo(tex, "Bowen Hills · the footing" if bowen else "Level %d · %s" % [_photo_k + 1, Story.title(_photo_k)])
	# (test runs leave the crew's own photos alone, as they do its medals)
	if not autotest:
		var path := Settings.photo_path(_photo_k, photo_tower())
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		img.save_png(path)

## The end-of-slab report: what an engineer, the builder and the safety
## officer would pick up on, as a quality score out of 100 that pays a bonus
## on top of the points the crew earned doing the work.
func _grade() -> void:
	var d: Dictionary = pour.defects()
	var st: Dictionary = line.stats
	var ratio: float = pour.poured / pour.needed()
	var rows := []
	var acc := {"score": 100.0}
	var pen := func(label: String, pts: float) -> void:
		if pts > 0.5:
			acc["score"] -= pts
			rows.append("%s   -%d%%" % [label, int(round(pts))])
	pen.call("Cold joints: %.1f%% of the slab" % (d["cold"] * 100.0), minf(30.0, d["cold"] * 300.0))
	pen.call("Not vibrated (honeycomb): %d%%" % int(d["voids"] * 100.0), minf(20.0, maxf(0.0, d["voids"] * 100.0 - 10.0) * 0.8))
	if d["bleed"] > 0.0:
		pen.call("Bleed water (over-vibrated or a wet load): %.1f%%" % (d["bleed"] * 100.0), minf(10.0, d["bleed"] * 200.0))
	var rough: float = pour.rough_share()
	pen.call("Went off before it was screeded: %d%%" % int(rough * 100.0), minf(15.0, maxf(0.0, rough * 100.0 - 10.0) * 0.5))
	for row in Overpour.rows(pour):   # (overpour's quality cost: overpour.gd)
		pen.call(row[0], row[1])
	pen.call("Line: %d burst, %d hose whip, %d blockage" % [st["bursts"], st["whips"], st["blocks"]], st["bursts"] * 15.0 + st["whips"] * 8.0 + st["blocks"] * 6.0)
	pen.call("%d bad load accepted" % st["bad_loads"], st["bad_loads"] * 10.0)
	if pour.out_of_seq > 0.5:
		pen.call("Poured out of sequence: %.0f m³" % pour.out_of_seq, minf(15.0, maxf(0.0, pour.out_of_seq - 4.0) * 1.5))
	var safety := []
	var spts := 0.0
	if st["unpinned"] > 0:
		safety.append("%d clamp without safety pin" % st["unpinned"])
		spts += st["unpinned"] * 10.0
	if climb_notes["unclipped"] > 0:
		safety.append("%d tower bolt left without its paint mark till the walk-round" % climb_notes["unclipped"])
		spts += climb_notes["unclipped"] * 8.0
	if climb_notes["wind"] > 0:
		safety.append("no dog-everything call in the wind")
		spts += climb_notes["wind"] * 8.0
	climb_notes = {"unclipped": 0, "wind": 0}
	if safety.size() > 0:
		pen.call("Safety: " + ", ".join(safety), spts)
	if pour.hand_placed > 0:
		var m2: float = pour.hand_placed * pour.dx * pour.dx
		pen.call("Placed by hand beyond the boom's reach: %.0f m²" % m2, minf(45.0, m2 * 0.8))
	# (the finish: concrete that went too hard before anyone got the bull float or the broom on it)
	pen.call("Went too hard for the bull float: %d%%" % int(finish.missed.x * 100.0), minf(4.0, finish.missed.x * 15.0))
	pen.call("Went too hard for the broom: %d%%" % int(finish.missed.y * 100.0), minf(2.0, finish.missed.y * 10.0))
	if pour_clock > DAY_LIMIT:
		pen.call("Ran past the noise curfew", 15.0)
	var quality: float = clampf(acc["score"], 0.0, 100.0)
	var bonus := int(round(quality * 6.0))
	score.award(null, bonus, "Slab quality bonus (%d%%)" % int(quality))
	# A quick, clean pour earns a little extra
	if pour_clock < DAY_LIMIT * 0.6:
		score.award(null, int((DAY_LIMIT * 0.6 - pour_clock) * 2.0), "Finished early")
	var body := []
	body.append_array(score.report_rows())
	if rows.size() > 0:
		body.append("")
		body.append("Quality knocked back by:")
		body.append_array(rows)
	var fin: Vector2 = pour.finish_shares()
	if fin.x > 0.01:
		body.append("Bull floated %d%% of the slab, broomed %d%%%s" % [int(fin.x * 100.0), int(fin.y * 100.0), " (the crew did the last of it after the pour)" if finish.crew_done > 0 else ""])
	var verdict := "Engineer's happy." if quality >= 85.0 else ("Passable." if quality >= 60.0 else "The builder's not impressed.")
	var was_tier: int = score.bot_tier
	var kit_key := "tutorial" if tutorial or bowen else ("truck" if kit == "truck" else "tower")
	var medal: int = score.finish_slab(kit_key, k, score.active_people(), quality, pour_clock, _fault_slack)
	var tg: Vector2 = score.targets(kit_key, k, score.active_people(), _fault_slack)
	var note := "poured in %s  ·  silver: %d%% in %s  ·  gold: %d%% in %s" % [_mmss(pour_clock), int(score.SILVER_Q), _mmss(tg.x), int(score.GOLD_Q), _mmss(tg.y)]
	if medal < 2:
		# (why not the next one up: one run missed silver by 0.2 s and never said so. Round 5, 8 Dec)
		var want_q: float = score.SILVER_Q if medal == 0 else score.GOLD_Q
		var want_t: float = tg.x if medal == 0 else tg.y
		var miss := []
		if quality < want_q:
			miss.append("quality %d%% short of %d%%" % [int(quality), int(want_q)])
		if pour_clock > want_t:
			miss.append("%.1f s over the time" % (pour_clock - want_t))
		if not miss.is_empty():
			note += "\n%s missed: %s" % [score.MEDALS[medal + 1], " and ".join(miss)]
	if score.bot_tier != was_tier:
		note += "\nThe bots are working at %s pace now" % score.MEDALS[score.bot_tier].to_lower()
	if not tutorial:
		var nr: String = score.next_rank_line(score.level)
		if nr != "":
			note += "\n" + nr
	if tutorial:
		# (the coach keeps it short during the pour; the facts are here)
		note += "\nDid you know? " + ("The shaft below was cast in 3 m lifts with jump forms, and the cone up top flares out to carry the tank." if k == TUT_FIRST else "Before any concrete goes in, slurry coats the inside of the line so the concrete slides, and the washout pushes the last of it out with water.")
	hud.show_slab(_slab_report(quality, verdict, medal, note, rows), -1.0 if not crew.humans().is_empty() and not autotest or "report" in _shot_only or "lastreport" in _shot_only else 6.0)
	_save_medal(medal)
	Wallet.save()
	if autotest:
		print("[autotest]   footprints in the finish: %d blamed, %d forgiven" % [prints_n[0], prints_n[1]])
		prints_n = [0, 0]
		print("[autotest]   trades: %s" % str(score.by_trade))
		print("[stakes] level %d: used %.2fx, off-spec share %.2f, botches %d, rain %s" % [k + 1, ratio, FloorCurve.offspec(self), WorkPace.botches(), str(cfg["rain"])])
		print("[autotest]   level %d: +%d pts (total %d, %s), quality %.0f, medal %s in %.1fs (silver %.0f, gold %.0f, fault slack %.0f) (bots %s) | %s | %s" % [k + 1, score.level, score.total, score.rank_name(), quality, score.MEDALS[medal], pour_clock, tg.x, tg.y, _fault_slack, score.MEDALS[was_tier], " | ".join(score.report_rows()), " | ".join(rows)])

## The slab report's contents: the medal, each hard hat's points and what
## earned them most, the crew star (the person with the most), and what's next.
func _slab_report(quality: float, verdict: String, medal: int, note: String, losses: Array) -> Dictionary:
	var crew_rows: Array = []
	var star := ""
	# (the star's earned: at least the crew's average take. A lone person used to be the
	# star every pour, even after the worst one: round 4 critics, 2 Dec)
	var avg := 0.0
	for role in UI.PICK_ORDER:
		avg += float(score.by_role.get(role, 0)) / UI.PICK_ORDER.size()
	var star_pts := maxi(0, int(ceil(avg)) - 1)
	for role in UI.PICK_ORDER:
		var p = crew.crew[role]
		var pts := int(score.by_role.get(role, 0))
		var why: String = score.top_reason(role)
		var cov := int(round(float(covered_t.get(role, 0.0))))
		crew_rows.append({"role": role, "trade": Trades.of_role(role), "p": p.index, "bot": p.bot, "name": p.char_name, "pts": pts, "why": why if why != "" else "Kept out of trouble",
			"covered": cov, "lh": lead_hand.lh_name()})
		if role == "line" and line.wash.clean:
			crew_rows[-1]["good"] = "Hopper hosed clean"
		if role == "hose" and ops.ball_caught:
			crew_rows[-1]["good"] = "Stood clear, ball in the bin"
		if not p.bot:
			crew_rows[-1]["wallet"] = int(score.wallet_pour.get(p.char_id, 0))
			# (and what cost them most, so a person sees their own slip)
			crew_rows[-1]["bad"] = score.worst_reason(role)
		# (never the star if the leading hand had to do their job for them)
		if (not p.bot or _cam_roles.has(role)) and pts > star_pts and cov < 10:
			star_pts = pts
			star = role
	var nxt := ""
	if bowen:
		nxt = "Pack up: legs in, off to the next job"    # (a footing, not a tower: round 6)
	elif k + 1 >= floors():
		nxt = "Top out"
	elif tutorial:
		nxt = "The roof slab"
	else:
		nxt = ("Level %s" % level_label(k + 1).trim_prefix("L") if spire else "Level %d" % (k + 2)) + (" · climb day first" if (k + 1) in climb_levels() else "")
	var lvl_title := ("%s · POUR %d OF %d" % [level_label(k), k + 1, floors()]) if spire else "LEVEL %d" % (k + 1)
	return {"title": (Bowen.LABEL if bowen else ("WATER TOWER" if tutorial else lvl_title)) + " · SLAB REPORT", "points": score.level,
		"quality": quality, "verdict": verdict, "medal": medal, "medal_note": note, "crew": crew_rows,
		"trades": _trade_totals(crew_rows),
		"star": star, "losses": losses, "wrong": score.worst(3), "next": nxt, "last": k + 1 >= floors()}

## Each trade's take on the slab report, in pick order: [{id, name, pts}].
## (A trade's points are its people's and bots' jobs added up.)
func _trade_totals(crew_rows: Array) -> Array:
	var out: Array = []
	for t in Trades.POUR_TRADES:
		var pts := 0
		for r in crew_rows:
			if r["trade"] == t:
				pts += int(r["pts"])
		out.append({"id": t, "name": Trades.plural(t), "pts": pts})
	return out

## Keeps the best medal for each of the building's floors, for the site page.
## Till this save's finished a slab on the building, nothing moves on by
## itself (the site page, the toolbox talk, the slab report): first-timers
## read at their own pace and press A when they're ready.
func first_day() -> bool:
	if autotest:
		return false
	var m = Settings.value(medal_key())
	return not (m is Array and not (m as Array).is_empty())

func _save_medal(medal: int) -> void:
	if tutorial and not autotest and not bool(Settings.value("tut_done")):
		Settings.put("tut_done", true)
	if bowen and not autotest:
		Settings.put("bowen_done", true)
	if tutorial or bowen or autotest:
		return
	var m = Settings.value(medal_key())
	var arr: Array = (m as Array).duplicate() if m is Array else []
	while arr.size() <= k:
		arr.append(-1)
	arr[k] = maxi(int(arr[k]), medal)
	Settings.put(medal_key(), arr)

func _mmss(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]

func _lock_slab(level: int, instant := false) -> void:
	if tutorial:
		var disc := MeshInstance3D.new()
		var dm := CylinderMesh.new()
		dm.top_radius = TUT_R + 0.3
		dm.bottom_radius = TUT_R + 0.3
		dm.height = 0.3
		dm.radial_segments = 48
		disc.mesh = dm
		disc.material_override = F.color_mat(Color("b5b6b3"))
		disc.position.y = FH - 0.15
		floor_nodes[level].add_child(disc)
		return
	if bowen:
		Bowen.lock(self, floor_nodes[level])
		return
	if spire:
		var lv: Dictionary = SpireSite.levels()[clampi(level, 0, SpireSite.levels().size() - 1)]
		SpireSite.floor_slab(floor_nodes[level], FH, float(lv["slab_m"]), FH)
		return
	var slab := F.box(Vector3(BW + 0.6, 0.3, BD + 0.6), F.color_mat(Color("b5b6b3")), Vector3(SC.x, FH - 0.15, SC.z))
	floor_nodes[level].add_child(slab)
	_other_crew_floor(level, instant)
	# The storeys under the deck are open frame (dark, no skin yet); the
	# cladding and glass follow a few floors behind, like on the real job
	floor_nodes[level].add_child(F.box(Vector3(BW - 3.0, FH - 0.3, BD - 3.0), F.color_mat(Color("3a3f45")), Vector3(SC.x, (FH - 0.3) * 0.5, SC.z)))
	if level >= FACADE_LAG:
		_glaze(level - FACADE_LAG, instant)

## Riverlight's floor plan east of this slab (game x/z, from the map data's
## footprint): the narrow link the boom tower stands against, and the west
## wing out to its rounded end. Another crew pours it, a level at a time,
## alongside ours.
const FACADE_LAG := 3   # storeys of open frame under the deck before the skin
var _other_stacks: Node3D
var west: WestWing          # the other crew building their next deck as we pour ours
var _screens: Node3D        # our deck's edge screens (on the rig)
var _tower_ladder: TowerLadder   # the boom tower ladder's cage and rest platforms on Riverlight (tower_ladder.gd)
var stair_towers: Array = []   # Riverlight's scaffold stair towers (stair_tower.gd); bots.gd walks them
## Their near ends, building side: A beside the hoist, clear of its gate and the climb day's laydown;
## B at the pump end of the pad against the other wing, clear of the trucks' lane
const STAIRS_AT := Vector2(-3.6, 3.95)
const STAIRS_B_AT := Vector2(29.0, 3.65)
const OTHER_WING := [Vector2(8.3, -12.1), Vector2(10.7, -12.1), Vector2(10.6, -19.7), Vector2(59.0, -20.0),
	Vector2(55.0, -10.1), Vector2(49.6, -10.2), Vector2(47.1, -3.5), Vector2(47.7, 1.6), Vector2(NOTCH_E, 1.8),
	Vector2(NOTCH_E, -1.15), Vector2(8.3, -1.15)]
## The east edge of the boom tower's notch: the west wing starts 3 m back from
## the ladder and the pipe step-over, so nothing of it stands over them
const NOTCH_E := 17.3

## The other crew's slab for `level`, and the storey of facade under it.
func _other_crew_floor(level: int, instant: bool) -> void:
	if tutorial:
		return
	# (round the tower crane's slot: it stands inside this wing, riverlight_deck.gd)
	var plan := RiverlightDeck.crane_cut(PackedVector2Array(OTHER_WING))
	var plate := F.prism(plan, FH - 0.3, 0.3, F.color_mat(Color("b5b6b3")))
	floor_nodes[level].add_child(plate)
	var core: Array = Geometry2D.offset_polygon(plan, -1.5)
	if not core.is_empty():
		floor_nodes[level].add_child(F.prism(core[0], 0.0, FH - 0.3, F.color_mat(Color("3a3f45")), false))
	# Their concrete's in as ours is: the deck they built during our pour
	# (west_wing.gd) goes under it
	if west != null and level == k:
		west.pour_done()
	if _other_stacks == null:
		_other_stacks = Node3D.new()
		building.add_child(_other_stacks)
		# (their edge screens are part of the wrap round both wings on the rig: riverlight_wrap.gd)
	_other_stacks.position.y = level_y(level + 1)
	_other_stacks.visible = phase != "topout"

## Clad storey `level` of both wings, a few floors behind the deck, with
## the dark recessed slot where the two wings meet
func _glaze(level: int, instant: bool) -> void:
	if tutorial or level < 0 or level >= floor_nodes.size() or floor_nodes[level].has_node("Facade"):
		return
	var fac := F.box(Vector3(BW - 0.4, FH - 0.3, BD - 0.4), F.riverlight_mat(), Vector3(SC.x, (FH - 0.3) * 0.5, SC.z))
	fac.name = "Facade"
	fac.scale.y = 1.0 if instant else 0.01
	floor_nodes[level].add_child(fac)
	# (the other wing's skin starts past the link, which stays a dark slot)
	var wall := PackedVector2Array(OTHER_WING).slice(1)
	wall.append(Vector2(10.7, -1.15))
	var inset: Array = Geometry2D.offset_polygon(wall, -0.2)
	if not inset.is_empty():
		var ofac := F.prism(RiverlightDeck.crane_cut(inset[0]), 0.0, FH - 0.3, F.riverlight_mat(), false)
		ofac.name = "OtherFacade"
		ofac.scale.y = 1.0 if instant else 0.01
		floor_nodes[level].add_child(ofac)
	var slot := F.box(Vector3(3.0, FH - 0.3, 8.0), F.color_mat(Color("2f3538")), Vector3(9.25, (FH - 0.3) * 0.5, -6.6))
	floor_nodes[level].add_child(slot)

func _top_out() -> void:
	_set_phase("topout")
	hud.card.visible = false
	hud._card_t = 0.0
	skyline = true
	flag.visible = true
	flag.position = SC + Vector3(-BW * 0.5 + 2.0, level_y(floors()), -BD * 0.5 + 2.0)
	confetti.position = SC + Vector3(0, level_y(floors()) + 2.0, 0)
	confetti.restart()
	confetti.emitting = true
	if not tutorial and not bowen:
		for i in floor_nodes.size():
			_glaze(i, true)
		if _other_stacks != null:
			_other_stacks.visible = false
		if _screens != null:
			_screens.visible = false
		_build_roof()
	var tally := [0, 0, 0]
	for m in score.medals:
		tally[m] += 1
	var medal_line := "Medals: %d gold · %d silver · %d bronze\n" % [tally[2], tally[1], tally[0]]
	if bowen:
		hud.show_topout(Bowen.done_text(self, medal_line), "FOOTING POURED!")
		return
	if tutorial:
		flag.position = Vector3(0, level_y(floors()), 0)
		hud.show_topout(
			"Water tower · tutorial done\n" +
			"Shafts like this are cast in lifts a couple of metres high with jump forms (or slipformed day and night).\n" +
			"On top, the tank floor and the roof are pumped onto forms, and the boom climbs to keep up.\n\n" +
			"Your crew: $%s · %s\n%s%s" % [hud._thousands(score.total), score.rank_name(), medal_line, _people_line()] +
			Settings.branded("Start again from the pause menu, and pick Riverlight for the real job"))
		return
	var kit_line := Settings.branded("SCP kit: Putzmeister MX42 placing boom on a free-standing lattice tower, 10 sections to a 41.4 m free-stand, with SCP's self-climbing frame")
	if kit == "truck":
		kit_line = Settings.branded("You ran a truck boom. SCP actually used a Putzmeister MX42 placing boom on a 41.4 m free-standing lattice tower here.")
	_topout_text = (
		Settings.branded("Riverlight, Hamilton Reach Stage 7 · completed 2018\n") +
		"11 levels · 10,000 m³ pumped · 57 m vertical pumping\n" +
		kit_line + "\n" +
		Settings.branded("Main contractor: Watpac Construction\n\n") +
		"Your crew: $%s · %s\n%s%s" % [hud._thousands(score.total), score.rank_name(), medal_line, _people_line()] +
		"Pour it again from the pause menu · Tab to zoom further out")
	if _ink_node != null:
		# (the signed square's bare concrete, left clear of the membrane)
		_ink_node.add_child(F.box(Vector3(INK_SIZE.x + 0.3, 0.012, INK_SIZE.y + 0.3), F.color_mat(Color("a8a49b")), Vector3(0, -0.008, 0), false))
	skyline = false
	hud.show_album(_album())
	_start_fly()

## The finished roof of both wings: grey membrane, a white parapet, plant
## rooms, the lift overrun and rows of solar panels
func _build_roof() -> void:
	var top := level_y(floors())
	var roof := Node3D.new()
	roof.position.y = top
	building.add_child(roof)
	var membrane := F.color_mat(Color("a9adb1"))
	var white := F.color_mat(Color("ecebe8"))
	var plant := F.color_mat(Color("c4c9cc"))
	var solar := F.color_mat(Color("2c3e5c"))
	roof.add_child(F.box(Vector3(BW, 0.06, BD), membrane, Vector3(SC.x, 0.03, SC.z), false))
	roof.add_child(F.prism(PackedVector2Array(OTHER_WING), 0.0, 0.06, membrane))
	for side in [-1.0, 1.0]:
		roof.add_child(F.box(Vector3(BW + 0.6, 1.1, 0.25), white, Vector3(SC.x, 0.55, SC.z + side * (BD * 0.5 + 0.2))))
		roof.add_child(F.box(Vector3(0.25, 1.1, BD + 0.6), white, Vector3(SC.x + side * (BW * 0.5 + 0.2), 0.55, SC.z)))
	roof.add_child(F.prism(PackedVector2Array(OTHER_WING), 0.0, 1.1, white, false))
	var core := _core_xz()
	roof.add_child(F.box(Vector3(3.0, 3.5, 3.0), plant, Vector3(SC.x + core.x, 1.75, SC.z + core.y)))
	# (the first sits back from the front corner, clear of the signatures)
	for at in [Vector3(SC.x - 8.0, 0, SC.z - 4.0), Vector3(31.0, 0, -9.0), Vector3(44.0, 0, -13.0)]:
		roof.add_child(F.box(Vector3(6.0, 2.5, 4.0), plant, at + Vector3(0, 1.25, 0)))
	for row in 3:
		for x0 in [SC.x + 2.0, 20.0]:
			for i in 8:
				var p := F.box(Vector3(1.0, 0.05, 1.7), solar, Vector3(x0 + i * 1.1, 0.45, (SC.z - 8.0 if x0 < 15.0 else -15.0) + row * 2.4), false)
				p.rotation.x = deg_to_rad(10.0)
				roof.add_child(p)

func _people_line() -> String:
	var parts := []
	for key in score.by_person:
		parts.append("%s %s" % [key, hud._thousands(score.by_person[key])])
	return ("Earned by you: " + " · ".join(parts) + "\n") if parts.size() > 0 else ""

# ------------------------------------------------------------------ main loop

func _process(delta: float) -> void:
	_frames += 1
	if _frames == 1:
		Engine.time_scale = 1.0   # (a restart in the middle of a hit-pause)
	if _goldfx_test and phase == "pour" and int(phase_t / 3.0) != int((phase_t - delta) / 3.0):
		_gold_fx(crew.crew["poker"])
	var now_us := Time.get_ticks_usec()
	if _frame_us > 0:
		_frame_ms = lerpf(_frame_ms, (now_us - _frame_us) / 1000.0, 0.05)
	_frame_us = now_us
	phase_t += delta
	work_y = lerpf(work_y, work_target, minf(1.0, delta * 3.0))
	rig.position.y = work_y
	if Input.is_action_just_pressed("skyline"):
		if not skyline:
			skyline = true
			sky_zoom = 1
		elif sky_zoom < SKY_ZOOMS:
			sky_zoom += 1
		else:
			skyline = false
	if Input.is_action_just_pressed("restart"):
		get_tree().reload_current_scene()
		return
	if Input.is_action_just_pressed("dev_climb") and kit == "tower":
		_dev_skip(CLIMB_LEVELS[0])
	if Input.is_action_just_pressed("toggle_shake"):
		shake_on = not shake_on
		hud.toast("Screen shake %s" % ("on" if shake_on else "off"), 1.2)
	if Input.is_action_just_pressed("toggle_perf"):
		perf.toggle()
	if Input.is_action_just_pressed("cycle_look"):
		next_look()
	if Input.is_action_just_pressed("toggle_sound"):
		sfx.toggle_mute()
		hud.toast("Sound %s" % ("off" if sfx.muted else "on"), 1.2)
	_join_players()
	_swap_keys()
	_job_intros()
	_watch_fps(delta)
	if phase == "select" or phase == "roles":
		if is_instance_valid(selector):
			selector.set_join(_join_text(), phones.join_url() if phones.running else "")
		for p in players:
			p.begin_cues()
			p.animate(delta)
			p.end_frame()
		score.update(delta)
		if phase == "roles" and autotest:
			if shot_dir != "" and not _shots_taken.has("roles"):
				var pk = crew.crew["poker"]
				if pk.bot:
					pk.set_driver(crew.human_identity(1, false, "priya"))
					_shot_human = true
				_maybe_shot()
			elif not PhoneTest.hold_lobby(self):
				if _shot_human:
					crew.crew["poker"].set_driver(crew.bot_identity("gus"))
					_shot_human = false
				selector.go_site()
				if _start_level > 1:
					selector.show_floor(_start_level - 1)
		elif phase == "select" and _auto_kit != "" and phase_t > 0.3:
			if shot_dir != "" and (not _shots_taken.has("select") or ("selectlate" in _shot_only and not _shots_taken.has("selectlate"))):
				_maybe_shot()
			else:
				selector.pick(3 if bowen else (2 if tutorial else (0 if _auto_kit == "tower" else 1)))
				_auto_kit = ""
		# (golden hour on the hand of cards; the flight wears its floor's own light from the first frame.
		# It used to keep whatever was showing: golden after the hand, plain day after a change of site)
		if picking() or (is_instance_valid(selector) and selector.arriving):
			_update_daylight(delta)
		_update_camera(delta)
		_update_see_through(delta)
		return

	perf.mark("")
	pumping = false
	_human_a = false
	for p in players:
		if p.zone == "deck" and not (p.busy in ["rigger", "mate"]):
			# Standing on the wet concrete, boots just into it, not wading
			# in up to the knees
			var stand := work_y
			if pour != null and pour.visible and phase in ["pour", "screed"]:
				stand = maxf(work_y, pour.position.y + pour.height_at(_pour_local(p.position)) - BOOT_SINK)
			var was_y: float = p.position.y
			p.position.y = move_toward(was_y, stand, delta * 3.0) if absf(was_y - stand) < 1.0 else stand
		elif p.zone == "ground":
			p.position.y = 0.0
		p.begin_cues()
		# Smoko is a concept for now (docs/smoko.md): the worn-out look only
		# shows with the `--weary` dev flag
		var tired: float = 0.75 if _weary_all else 0.0
		p.weary = move_toward(p.weary, tired, delta * 0.6)
		p.speed = 6.0 * screed.speed_k(p) * poker.speed_k(p) * finish.speed_k(p) * shovel.speed_k(p) * climb.smoko.speed_k() * (HOSE_WALK_K if p.busy == "hose" else 1.0)
		if phase != "sign" and phase != "changeover":
			p.walk(delta, Callable(self, "_walkable").bind(p), cam_yaw)
			if p.stepped:
				sfx.step(_underfoot(p), 0.3 if p.bot else 1.0, p.global_position)
		if tutorial and p.zone == "deck" and p.busy == "" and not _walkable(p.position, "deck"):
			# Never left standing off the edge of the round deck
			var flat := Vector2(p.position.x, p.position.z)
			var lim := TUT_R + WALK_GAP + WALK_W - 0.35
			if flat.length() > lim and not (p.position.x >= 5.0 and absf(p.position.z) <= 1.0) and not (p.position.x <= -3.4 and p.position.z >= 3.4):
				flat = flat.limit_length(lim)
				p.position.x = flat.x
				p.position.z = flat.y
		_footprints(p)
		_cover(p, delta)
		if not p.bot_hands() and p.action_pressed():
			_human_a = true
			_a_by = p
		if phase == "changeover":
			if _changeover != null:
				_changeover.handle(p, delta)
		elif phase != "sign":
			_handle_player(p, delta)
			if not p.bot:
				trade_swap.offer(p, delta)
		p.end_frame()
	if _tower_ladder != null:
		_tower_ladder.visible = _wrap_site() and kit == "tower" and not LineScript.STAIRS
		if _tower_ladder.visible:
			_tower_ladder.rise_to(line.riser_top, section_count, LS)
	for st in stair_towers:
		st.visible = _wrap_site()
		if st.visible:
			st.rise_to(snappedf(work_y, 0.25), FH)
			st.update(players, delta, work_y)
	perf.mark("players")
	if autotest and phase == "columns" and k == 0 and OS.get_cmdline_user_args().has("--skip") and kit == "tower":
		_dev_skip(CLIMB_LEVELS[0])
	# (dev `--topout`: every floor poured, straight to the top-out)
	if autotest and phase == "columns" and k == 0 and OS.get_cmdline_user_args().has("--topout") and kit == "tower":
		_dev_skip(floors() - 1)
		_lock_slab(k, true)
		k += 1
		_top_out()
		return
	# (`--startlevel=N`, or a later floor picked on the site page)
	if phase == "columns" and k == 0 and _start_level > 1:
		_dev_skip(_start_level - 1)
	_clear_trucks_of_people()
	bots.tick(delta)
	trade_swap.tick()
	perf.mark("bots")
	if climb.active:
		climb.bot(delta)
	climb.update(delta)
	if west != null:
		west.visible = phase != "topout"
		west.update(delta, _filled_ratio() if phase == "pour" else 0.0)
	if mast != null and mast.active:
		# (the column going up on the crane: Spire's climb day, or an erection day)
		mast.update(delta)
	if spire and _spire_b != null:
		var fb := 0.0
		if phase == "pour":
			fb = _filled_ratio()
		elif phase in ["screed", "cure", "sign", "report"]:
			fb = 1.0
		_spire_b.update(delta, fb, phase, level_y(k) if phase == "columns" else deck_top(), _spire_b_head())
	perf.mark("climb")
	line.update(delta, phase == "pour")
	if spire:
		# (Ann St climbs past the site: the trucks ride its surface, not the pump pad's level)
		for t in line.trucks:
			var tn := t["node"] as Node3D
			if tn != null:
				tn.position.y = SpireSite.road_lift(tn.position.x, tn.position.z)
	perf.mark("line")
	poker.update(delta)
	screed.update(delta)
	perf.mark("poker and screed")
	_update_site_band(delta)
	finish.update(delta)
	shovel.update(delta)
	var bop = _boom_operator()
	# (the gold line on the wet edge, for a person new to the boom)
	pour.set_edge_view(clampf(gold_level(bop), 0.0, 1.0) if bop != null and humans().has(bop) and gold_level(bop) > 0.06 else 0.0)
	score.update(delta)
	perf.mark("pour views")
	var cam_right := camera.global_transform.basis.x
	var street_view: bool = band_box != null and band_box.visible
	for p in players:
		p.show_bot_cues = _cam_roles.has(p.role) or cam_test_roles().has(p.role)
		# (a person's slump call has its buttons on the close-up: not twice. Round 6)
		if not p.bot and _slump_of(p) != null:
			p.hide_world_cues = true
		if street_view and _height_group(p) == "street":
			# (the street crew's buttons sized for the band's own camera,
			# which is far closer to them than the deck view's)
			p.show_cues(cam_right, phase_t, band_cam.global_position, BAND_CUE_K)
		else:
			p.show_cues(cam_right, phase_t, camera.global_position)
	perf.mark("button cues")
	_scale_world_labels()
	perf.mark("world labels")
	if shot_dir != "":
		_maybe_shot()

	match phase:
		"columns":
			# (the tutorial starts on the job you picked: erection day is a few seconds' intro, not
			# 2.5 min as the dogger. John, 10 Dec)
			if tutorial and k == TUT_FIRST and not _erected and phase_t > 0.3:
				_erected = true
				_tut_column(TUT_COL, false, true)    # (as _on_erect_done leaves it)
				head.position = Vector3(LAT_X, TUT_COL + 0.62, 0)
				line.rebuild_riser()
				hud.toast("Erection day was yesterday: the boom went up on the crane. Today, the pour.", 4.0)
			if phase_t > 0.3 and spire and k == 0 and mast != null and _start_level <= 1 and not _erected and not OS.get_cmdline_user_args().has("--noerect"):
				# (the first day: the boom's not up yet. The X base, the column and the boom go up on
				# the crane, then the mobilisation test)
				_erected = true
				if erect == null:
					erect = MastErect.new()
					erect.game = self
					add_child(erect)
					erect.finished.connect(_on_erect_done)
				_mast_keep = mast
				mast = erect
				_change_over("pen" if spire else "erect", func():
					_set_phase("mastclimb")
					erect.start())
			var u := clampf(phase_t / (SpireFloorCycle.TIME if spire else 1.8), 0.0, 1.0)
			if spire:
				SpireScaffold.raise(u)   # (the scaffold's top lift goes up round the new deck)
				SpireFloorCycle.advance(u)
			var frame: Node3D = floor_nodes[k].get_node("Frame")
			frame.scale.y = maxf(0.01, ease(u, 0.4))
			if u >= 1.0:
				pour.visible = true
				pour.position.y = deck_top()
				pour.reset()
				work_target = deck_top()
				_set_phase("deck")
		"deck":
			if phase_t > 1.0:
				if spire and _mast_due and mast != null:
					_mast_due = false
					_change_over("spire", func():
						_set_phase("mastclimb")
						mast.start())
				elif kit == "tower" and k in climb_levels():
					_change_over("lattice", func():
						_set_phase("climb")
						_climb_kit(true)
						climb.start(sections_per_climb()))
				elif kit == "truck":
					outriggers = [0.0, 0.0, 0.0, 0.0]
					_set_phase("setup")
				else:
					_start_inspect()
		"setup":
			_update_setup(delta)
		"climb", "mastclimb":
			pass
		"inspect":
			_update_inspect(delta)
		"pour":
			_update_pour(delta)
		"screed":
			var u := clampf(phase_t / 1.6, 0.0, 1.0)
			if u < 1.0:
				pour.screed(u, delta)
			else:
				pour.screed(1.0, delta)
				pour.set_cured(clampf((phase_t - 1.6) / 0.7, 0.0, 1.0))
			if phase_t > 2.4:
				if k == floors() - 1 and not tutorial and not bowen:
					_start_sign()
				else:
					_finish_screed()
		"sign":
			_update_sign(delta)
		"cure":
			if k >= FACADE_LAG:
				for fname in ["Facade", "OtherFacade"]:
					var fac := floor_nodes[k - FACADE_LAG].get_node_or_null(fname) as Node3D
					if fac:
						fac.scale.y = maxf(0.01, clampf(phase_t / 0.8, 0.0, 1.0))
			# The slab report stays up till someone presses A
			if hud.card_waiting():
				var patient := first_day()
				hud.set_report_left(1.0 if patient else 1.0 - hud.card_age() / REPORT_AUTO, REPORT_AUTO - hud.card_age())
				var swap_by := -1
				for p in players:
					if not p.bot and p.slow_pressed():
						swap_by = p.index
				if swap_by > 0 and hud.card_age() > 1.0 and k + 1 < floors():
					pause_menu.open_on("swap", swap_by)
				elif (_human_a and hud.card_age() > 1.0) or (hud.card_age() > REPORT_AUTO and not patient):
					hud.dismiss_card()
			if phase_t > 1.4 and not hud.card_waiting():
				k += 1
				if k >= floors():
					_top_out()
				else:
					_start_floor()
		"topout":
			if _fly_on:
				_update_fly(delta)
				# (dev: the handover shots don't wait for the fly-past)
				if autotest and _handover_shots():
					_end_fly()
			elif handover != null and handover.active:
				# (A skips the handover; the next A knocks off)
				if _human_a and handover.t > 0.5:
					handover.skip()
				else:
					handover.tick(delta)
			# A (the beer button): knock off and go for a wander
			elif _human_a and phase_t > 1.0 and not autotest:
				explore.enter(_a_by)
			# (the vista shots wait for 1.5s, so hang on for them)
			var vistas: bool = "vista" in _shot_only or "vista2" in _shot_only or _next_ext() != ""
			var fly_shots: bool = "fly1" in _shot_only or "fly2" in _shot_only or "fly3" in _shot_only
			if autotest and not (_fly_on and fly_shots) and not _handover_shots() and phase_t > (2.5 + 0.3 * EXT_SHOTS.size() if vistas else 1.0):
				print("[autotest] TOPPED OUT with %d points (%s) in %d frames (kit %s)" % [score.total, score.rank_name(), _frames, kit])
				get_tree().quit(0)

	# Rest the boom when it is not pouring
	if phase != "pour":
		tip_target = tip_target.lerp(Vector3(5.0, 0, 0), minf(1.0, delta * 0.8))
	perf.mark("phase")
	tip_pos = tip_pos.lerp(tip_target, minf(1.0, delta * 4.0))
	if spire and not _spire_core.is_empty():
		_rig_bump(delta)
	if zboom != null and head != null:
		# (no nearer its own column than the boom's tucked fold brings the tip: zboom._tuck)
		var hp0 := head.global_position
		var near: float = zboom.TUCK_IN
		for which in 2:
			var tp0: Vector3 = tip_target if which == 0 else tip_pos
			var off := Vector2(tp0.x - hp0.x, tp0.z - hp0.z)
			if off.length() < near:
				var deep := near - off.length()
				off = (off.normalized() if off.length() > 0.01 else Vector2(0, 1)) * near
				if which == 0:
					tip_target = Vector3(hp0.x + off.x, tp0.y, hp0.z + off.y)
					# (a person's steered it into its own mast: a knock, the same as on the jump form.
					# A bot just works round it)
					var mop = _boom_operator()
					if phase == "pour" and deep > 0.04 and _rig_hit_t <= 0.0 and mop != null and not mop.bot_hands():
						_rig_hit_t = 1.2
						var maway := Vector3(off.x, 0, off.y).normalized()
						tip_target += maway * 0.6
						tip_kick = maway * 0.5
						BoomBumpFx.hit(self, Vector3(hp0.x + maway.x * 0.6, maxf(tp0.y, work_y + 1.5), hp0.z + maway.z * 0.6), maway, mop)
						mop.say("the mast!")
				else:
					tip_pos = Vector3(hp0.x + off.x, tp0.y, hp0.z + off.y)
	tip_kick = tip_kick.lerp(Vector3.ZERO, minf(1.0, delta * 3.0))
	_update_whip(delta)
	_update_boom()
	_update_stream()
	perf.mark("boom")
	_update_hoist(delta)
	perf.mark("hoist")
	_update_pops(delta)
	perf.mark("close-ups")
	_update_npcs(delta)
	perf.mark("npcs")
	_update_stations()
	perf.mark("stations")
	_update_signs(delta)
	perf.mark("signs")
	_update_hud()
	perf.mark("hud text")
	_update_daylight(delta)
	perf.mark("daylight")
	coach.update(delta)
	lead_hand.update(delta)
	perf.mark("coach")
	_update_camera(delta)
	perf.mark("camera")
	_update_see_through(delta)
	perf.mark("see-through")
	shake = maxf(0.0, shake - delta * 1.6)
	# A hang shows up as one phase that never ends; the whole run's budget is
	# only a backstop (a full tower runs 30 to 40 minutes, give or take the
	# trucks)
	# (phones in a test play like people, slower than the bots: more time before it counts as a hang)
	if autotest and phase_t > (14.0 if spire and SpireSite.is_transfer(k) else 8.0) * 60.0 * (2.5 if PhoneTest.on(self) else 1.0):   # (the transfer slab's a long pour)
		push_error("[autotest] stuck in phase %s at level %d (%.0fs)" % [phase, k + 1, phase_t])
		print("[autotest]   ops stage '%s' washed %s primed %s | left %s | line live %s" % [ops.stage, ops.washed, ops.primed, str(_left), line.live])
		print("[autotest]   trucks: %s" % line.dispatch_debug())
		var po = crew.crew["pump"]
		print("[autotest]   repair: job '%s' step '%s' (%d/%d) fix_i %d block_s %d clamp y %s riser top %.1f deck %.1f | pump %s at y %.1f held '%s' joint_near %d" % [line.job_kind, line._step_name(), line.fix_step, line.job_steps.size(), line.fix_i, line.block_s, str(line.clamps[line.fix_i]["pos"].y) if line.fix_i >= 0 and line.fix_i < line.clamps.size() else "-", line.riser_top, work_y, po.zone, po.position.y, po.held_kind, line.joint_near(po)])
		print("[autotest]   pumping %s hose_call %s pipe_calls %s hose_holder %s blocked %s fail_i %d fix_i %d wind_park %s bin %s" % [line.pumping, hose_call, pipe_calls(), hose_holder.role if hose_holder != null else "-", line.blocked, line.fail_i, line.fix_i, climb.wind_gust >= BOOM_WIND, ops.wants_bin()])
		for q in players:
			print("[autotest]   %s: zone %s busy '%s' held '%s' at %s" % [q.role, q.zone, q.busy, q.held_kind, q.position])
		if climb.active:
			print("[autotest]   climb stage %s pin_i %d pin_sub %s bundle %s pinsets %d" % [climb.stage, climb.pin_i, climb.pin_sub, climb.bundle_state, climb.pinsets])
		get_tree().quit(1)
	if autotest and _frames > 60 * 60 * 60:
		push_error("[autotest] timed out in phase %s at level %d" % [phase, k + 1])
		get_tree().quit(1)

## A phone wants to play. The first one takes over P1 if nobody's touched the
## keyboard; after that each new phone takes the most useful job a bot is
## doing (up to six people, P1-P6).
func join_phone():
	if autotest and not PhoneTest.on(self):
		return null
	var p1 = crew.human(1)
	if p1 != null and not p1.touched and p1.remote_id < 0:
		p1.set_driver(crew.human_identity(1, true))
		return p1
	if crew.humans().size() >= crew.MAX_PEOPLE:
		return null
	var p = crew.join(true)
	if p != null:
		hud.toast("P%d joined: %s, %s" % [p.index, p.char_name, UI.job_full(p.role).to_lower()], 2.0)
	return p

func _join_text() -> String:
	var t := ""
	var why: String = phones.problem()
	if why != "" and crew.humans().size() < crew.MAX_PEOPLE:
		t = why
		if phones.running and phones.url() != "":
			t += "\n%s · code %s" % [phones.url(), phones.room_code]
	elif phones.running and crew.humans().size() < crew.MAX_PEOPLE:
		t = "Scan to join on your phone\n(same Wi-Fi)\n%s · code %s" % [phones.url(), phones.room_code]
		# (a page that won't load is usually the firewall, or the wrong
		# network adapter: say so, and give the other addresses to try)
		var others: Array = phones.other_urls()
		if not others.is_empty():
			t += "\nNot loading? Try %s" % " or ".join(others)
		t += "\nWindows: allow Godot through the firewall"
		t += "\nGuest Wi-Fi often blocks this: try a home network or a phone hotspot"
	return t

func _join_players() -> void:
	for i in range(2, 5):
		if crew.human(i) == null and InputMap.has_action("p%d_action" % i) and Input.is_action_just_pressed("p%d_action" % i) and not autotest:
			var p = crew.join(false, i)
			if p != null:
				hud.toast("P%d joined: %s, %s" % [i, p.char_name, UI.job_full(p.role).to_lower()], 2.0)
	var open_slots: bool = crew.humans().size() < crew.MAX_PEOPLE and not autotest
	hud.set_join(_join_text() if phase != "topout" and phase != "select" and phase != "roles" else "", phones.join_url() if phones.running and open_slots and phase != "topout" else "")

## A person's first go at a job (this session; every floor while they've
## FULL HELP on): what it's for in plain words and what to watch, along the
## bottom. Not in the water tower, where the coach talks them through.
var _intro_seen := {}
func _job_intros() -> void:
	if tutorial or autotest or not (phase == "inspect" or phase == "pour"):
		return
	for p in crew.humans():
		var key := "P%d:%s" % [p.index, p.role]
		if _intro_seen.has(key) and not (is_learner(p) and int(_intro_seen[key]) != k):
			continue
		_intro_seen[key] = k
		var jc: Dictionary = UI.JOB_CARD.get(p.role, {})
		hud.job_intro("P%d · %s" % [p.index, UI.job_full(p.role).to_upper()],
			String(UI.ROLE_DO.get(p.role, "")) + ("  Watch " + String(jc["watch"]) if jc.has("watch") else ""), UI.ROLE.get(p.role, UI.GOLD))

## P1's number keys swap jobs on the fly (1 boom, 2 gate, 3 pump, 4 poker, 5 screed, 6 line hand).
func _swap_keys() -> void:
	if autotest:
		return
	for i in crew.ROLES.size():
		if Input.is_physical_key_pressed(KEY_1 + i) and not _swap_held.get(i, false):
			_swap_held[i] = true
			var role: String = crew.ROLES[i]
			if crew.assign(1, role):
				hud.toast("P1 is on the %s job" % UI.ROLE_NAME[role].to_lower(), 1.4)
		elif not Input.is_physical_key_pressed(KEY_1 + i):
			_swap_held[i] = false

var _swap_held := {}

func _update_setup(delta: float) -> void:
	if autotest and _dbg and fmod(phase_t, 3.0) < delta:
		print("[dbg] setup t=%.0f rig=%s" % [phase_t, str(outriggers)])
	# Truck boom: each outrigger out and on its pad before the boom unfolds
	var human: bool = line.human_on_ground()
	_rig_npc_t -= delta
	if not human and _rig_npc_t <= 0.0:
		for i in 4:
			if outriggers[i] < 1.0:
				outriggers[i] = minf(1.0, outriggers[i] + 0.5)
				_rig_npc_t = 1.2
				break
	line.set_outriggers(outriggers)
	var done := true
	for v in outriggers:
		if v < 1.0:
			done = false
	if done and phase_t > 0.5:
		hud.toast("Outriggers down, on pads, truck level. Boom up.", 1.8)
		_start_inspect()

func _update_inspect(delta: float) -> void:
	if not _tour.is_empty():
		phase_t = 0.0        # (the engineer and the toolbox talk wait for the tour)
		hud.brief.visible = false
		return
	# The engineer walks the deck checking steel, chairs and cover
	var t := phase_t
	engineer.position = SC + Vector3(-BW * 0.375 + BW * 0.56 * (0.5 - 0.5 * cos(t * 0.9)), work_y, -BD * 0.33 + BD * 0.66 * (0.5 - 0.5 * cos(t * 0.6)))
	engineer.rotation.y = t * 0.8
	engineer.get_node("LegL").rotation.x = sin(t * 8.0) * 0.5
	engineer.get_node("LegR").rotation.x = -sin(t * 8.0) * 0.5
	if not defect_fixed:
		defect.rotation.y += delta
	if not _brief_ok:
		var holding := false
		for p in players:
			if not p.bot and p.action_held():
				holding = true
		_brief_hold = (_brief_hold + delta) if holding and phase_t > 0.5 else maxf(0.0, _brief_hold - delta * 2.0)
		var patient := first_day()
		hud.set_toolbox(_brief_hold / BRIEF_HOLD, 1.0 if patient else 1.0 - phase_t / BRIEF_AUTO, -1.0 if patient else maxf(0.0, BRIEF_AUTO - phase_t))
		if _brief_hold >= BRIEF_HOLD or (phase_t > BRIEF_AUTO and not patient):
			_brief_ok = true
			sfx.hit("ding")
			hud.show_brief(false)
	elif hud.brief.visible and phase_t > 2.5:
		# (an all-bot crew reads it for a moment, then gets on with it)
		hud.show_brief(false)
	if defect_fixed and phase_t > 3.0 and _brief_ok and not signed:
		signed = true
		sfx.hit("ding")
		hud.toast("Engineer's signed off the steel. Pour away.", 1.8)
		_start_pour()

func _update_pour(delta: float) -> void:
	# (the pour clock starts once the line's primed and the concrete's on)
	if ops.primed:
		pour_clock += delta
	perf.mark("phase")
	ops.update(delta)
	perf.mark("pour: ops")
	_draw_hose()
	perf.mark("pour: hose")
	if autotest and fmod(phase_t, 15.0) < delta:
		# (progress, and how long a frame takes, for long pours)
		print("[autotest]   pour t=%.0f clock=%.0f fill=%.2f poured=%.1f/%.1f bay=%d/%d edge=%.0f risk=%.2f wall=%ds step=%.1fms frame=%.1fms" % [phase_t, pour_clock, _filled_ratio(), pour.poured, pour.needed(), pour.cur_bay + 1, pour.BAYS, pour.edge_left, pour.at_risk, Time.get_ticks_msec() / 1000, _step_ms, _frame_ms])
		var dv: Vector2 = pour.debug_volume()
		print("[autotest]     on slab %.1f, spilled %.1f, p90 depth %.2f m, boom held off %s, hose held off %s, pumping %.0fs" % [dv.x, pour.spilled, dv.y, str(bots.stop_t), str(bots.hose_stop_t), _pump_t])
		if OS.get_cmdline_user_args().has("--dbg"):
			var dl := _pour_local(discharge())
			print("[autotest]     goal %s tip %s disch %s under %.2f strip %s hoser %s" % [str(bots._boom_goal), str(_pour_local(tip_target)), str(dl), pour.height_at(dl), str(pour.leading_strip(pour.cur_bay)), str(hose_holder.position) if hose_holder != null else "-"])
		bots.stop_t = {}
		bots.hose_stop_t = {}
		_pump_t = 0.0
	if autotest and _dbg and fmod(pour_clock, 5.0) < delta and ops.primed:
		var ts := []
		for t in line.trucks:
			ts.append("%s(%.0f)" % [t["state"], t["load"]])
		if _filled_ratio() >= 1.0:
			print("[dbg] left vib=%.3f scr=%.3f" % [_left.x, _left.y])
		var pk = crew.crew["poker"]
		var sc = crew.crew["screed"]
		print("[dbg] poker zone=%s pos=%s tool=%s busy=%s mv=%s act=%s st=%s | screed zone=%s pos=%s tool=%s mv=%s act=%s mode=%s" % [pk.zone, str(pk.position), pk.tool, pk.busy, str(pk.ai_move), pk.ai_action, poker._state(pk)["state"], sc.zone, str(sc.position), sc.tool, str(sc.ai_move), sc.ai_action, bots._scr["mode"]])
		var lh = crew.crew["pump"]
		var pp = crew.crew["line"]
		var hh = crew.crew["hose"]
		print("[dbg] pumpop=%s mv=%s act=%s ops=%s primed=%s step_t=%.1f hose=%s busy=%s pos=%s disch=%s tip=%s want_boom=%s" % [str(lh.position), str(lh.ai_move), lh.ai_action, ops.stage, ops.primed, ops.step_t, hh.char_name, hh.busy, str(hh.position), str(discharge()), str(tip_target), str(_boom_operator() != null)])
		print("[dbg] t=%.0f cov=%.2f bay%d hopper=%.1f p=%.0f high=%s line=%s/%s y=%.1f held=%s pump=%s held=%s fail=%d fix=%d/%s blk=%s idle=%.0f hook=%s trucks=%s scr=%.2f" % [pour_clock, _filled_ratio(), pour.cur_bay, line.hopper, line.pressure, line.speed_high, lh.zone, lh.busy, lh.position.y, lh.held_kind, str(pp.position), pp.held_kind, line.fail_i, line.fix_i, line._step_name(), line.blocked, line.idle_t, line.hook["state"], ",".join(ts), pour.screed_share()])
	# The incident director: what goes wrong this pour, and when (the
	# Incidents setting in the pause menu). One at a time: the next waits
	# till the line's sound again.
	if not _incidents.is_empty() and _filled_ratio() >= float(_incidents[0]["at"]) and line.fail_i < 0 and line.fix_i < 0 and not line.blocked and not line.burst:
		var inc: Dictionary = _incidents.pop_front()
		if inc["kind"] == "block" or (autotest and OS.get_cmdline_user_args().has("--blocktest")):
			line._block(false)
		else:
			line.start_failure()
	# Weather from the briefing
	var raining: bool = cfg["rain"] and pour_clock > cfg["rain_at"] and pour_clock < cfg["rain_at"] + cfg["rain_len"]
	if raining and not pour.raining:
		# (work goes on in the rain now, and it pays double while it lasts: John, 28 Nov)
		hud.toast("Heavy rain. Everyone slows down in it: double pay while it lasts", 3.0)
	pour.raining = raining
	rain.emitting = raining
	rain.position = Vector3(SC.x + 8.0, work_y + 18.0, SC.z + 6.0)
	if cfg["gusty"] and pour_clock > cfg["gust_at"] and climb._spike_t < 0.0 and not cfg.get("gusted", false):
		cfg["gusted"] = true
		climb._spike_t = 0.0
	var wind_park: bool = climb.wind_gust >= BOOM_WIND

	var op = _boom_operator()
	# The hose hand calls the concrete on and off (holding A on the end hose):
	# the boom operator just keeps the boom over them. The boom's own A only
	# pumps with nobody on the hose, for the slurry and the washout into the
	# bin, or once a hose hand's gone quiet (so nobody stands waiting)
	var person_hose: bool = hose_holder != null and not hose_holder.bot_hands()
	# (walking the hose to the next spot isn't being quiet)
	if person_hose and not hose_call and hose_holder.move_input().length() < 0.2:
		_hose_quiet_t += delta
	else:
		_hose_quiet_t = 0.0
	var want := false
	if pipe_calls():
		want = hose_call
	elif op != null:
		want = op.action_held()
	if wind_park or not (_filled_ratio() < 1.0 or ops.wants_bin()):
		want = false
	if op == null and ops.primed and not ops.busy() and not tutorial and not bowen:
		want = false   # (nobody on the boom remote, nobody to keep the hose over the bay: no concrete. Round 4 veteran, 2 Dec)
	if _filled_ratio() >= 1.0 and ops.stage == "pour":
		ops.start_washout()
	if ops.washed or (ops.stage != "pour" and ops.stage != "" and ops.primed and not ops.busy()):
		want = false   # (washed out: screeding the slab down under full never starts the pour again. Daily clips 12 Dec)
	# High or low output is the pump operator's call (X on their belt remote).
	# A bot on the pump (or someone being covered) runs it between them, and
	# eases off when a stiff load starts to creep.
	var pump_op = crew.crew.get("pump") if crew else null
	if pump_op == null or not is_instance_valid(pump_op) or pump_op.bot_hands():
		var feeding := false
		for t in line.trucks:
			if t["state"] == "pour":
				feeding = true
		line.speed_high = (feeding or line.hopper > line.HOPPER_CAP * (0.35 if line.speed_high else 0.55)) and line.creep() < 0.35
	speed_advice = _speed_advice()
	_in_sync(op, delta)
	var q := 0.0
	if ops.primed and not ops.busy():
		q = line.run(delta, want)
	else:
		# Start-up and washout: the slurry, the last of the concrete and the
		# water, into the bin
		line.run(delta, false)
		var bq: float = ops.pump(delta, want, discharge())
		pumping = bq > 0.0
		q = 0.0
	if ops.primed and not ops.busy():
		pumping = q > 0.0
	var hose_local := _pour_local(discharge())
	if q > 0.0 and _whip > 0.2:
		# The hose whipping about: some of it's flung off in lumps, metres away
		var fling := q * 0.6 * _whip
		q -= fling
		_lump_t += delta
		var a := randf() * TAU
		var lump := hose_local + Vector3(cos(a), 0, sin(a)) * randf_range(1.5, 3.5) * _whip
		pour.deposit(lump, fling)
		if _lump_t > 0.25:
			_lump_t = 0.0
			sfx.hit("plop")
	if q > 0.0:
		pour.deposit(hose_local, q)
		# A wet load bleeds where it lands: a weak, watery patch in the slab
		if line.wet_q > 0.0:
			pour.mark_bleed(hose_local, 0.9)
		# Points for concrete placed where the pour plan wants it
		# (where the slab still needs it: heaping it onto full slab pays nothing)
		var useful := _place_worth(hose_local)
		if useful > 0.0:
			score.trickle(op, q * 5.0 * useful, "Concrete placed")
			if hose_holder != null:
				score.trickle(hose_holder, q * 3.0 * useful, "On the end hose")
	pour.set_splash(pumping and not (ops.wants_bin() and ops.over_bin(discharge())), hose_local)
	if line.pumping:
		_pump_t += delta
	perf.mark("pour: boom and hose calls")
	var t0 := Time.get_ticks_usec()
	pour.step(delta)
	_step_ms = lerpf(_step_ms, (Time.get_ticks_usec() - t0) / 1000.0, 0.05)
	perf.mark("pour: concrete step")
	pour.show_bays(true)
	perf.mark("pour: bays")


	# Not enough coming to finish? Ring the plant for another truck.
	line.top_up(pour.needed() * (1.0 - _filled_ratio()) * 1.15 + 1.0)
	_watch_dispatch(delta)

	# The slab's only done when it's full AND vibrated AND screeded
	if _filled_ratio() >= 1.0:
		if _full_at < 0.0:
			_full_at = pour_clock
			_fin_best = 9.0
			_fin_t = 0.0
		_left = pour.work_left()
		if _dbg and fmod(phase_t, 3.0) < delta:
			var sc0 = crew.crew["screed"]
			print("[left] %s | scr bot pos=%s mode=%s" % [pour.debug_left(), str(sc0.position - pour.position), str(bots._scr)])
		line.live = false   # last of it's in: the line gets washed out
		# Never stuck finishing: if the last of it stops getting smaller, the
		# concreters finish it off by hand (it costs a little)
		var left_sum := _left.x + _left.y
		if left_sum < _fin_best - 0.002:
			_fin_best = left_sum
			_fin_t = 0.0
		else:
			_fin_t += delta
		# (a person on the screed gets to finish the last of it themselves:
		# longer before the crew steps in, and every last bit counts)
		var sc_p = crew.crew.get("screed") if crew else null
		var person_scr: bool = sc_p != null and not sc_p.bot_hands()
		var stall: float = FINISH_STALL_PERSON if person_scr else FINISH_STALL
		var most: float = FINISH_MAX_PERSON if person_scr else FINISH_MAX
		if (_fin_t > stall or pour_clock - _full_at > most) and left_sum > 0.0:
			var n: int = pour.finish_by_hand()
			if n > 0:
				sfx.hit("shovel_scrape")
				hud.toast("The concreters finish the last bits by hand", 2.2)
				score.award(null, -mini(60, n), "Finished by hand")
				if autotest:
					print("[autotest]   finished %d cells by hand after %.1fs" % [n, pour_clock - _full_at])
			_left = pour.work_left()
		if _left.x <= 0.01 and _left.y <= (0.0 if person_scr else 0.02) and ops.washed:
			if autotest:
				print("[autotest]   finishing (vibrate + screed after the last load) took %.1fs" % (pour_clock - _full_at))
			_full_at = -1.0
			_fin_best = 9.0
			_fin_t = 0.0
			_finish_pour()
	else:
		_left = Vector2.ONE

var _left := Vector2.ONE
var _step_ms := 0.0
var _pump_t := 0.0
var _frame_ms := 0.0
var _frame_us := 0
var _weary_all := OS.get_cmdline_user_args().has("--weary")
var _bot_badges := OS.get_cmdline_user_args().has("--botcues")   # dev: show bots' cues in the close-ups

## The Site Band (sfx.gd): each job's part plays while that job's working,
## and keeps going a moment after, so a short pause doesn't stutter.
const BAND_HOLD := 2.5
var _band_hold := {}
var _band_tip := Vector3.ZERO

## What a footstep lands on: the street's gravel, the scaffold's grating
## round the deck, formwork ply before the reo's down, the reo mesh, or wet
## concrete once it's poured there.
func _underfoot(p) -> String:
	if p.zone != "deck":
		return "grate" if p.zone != "ground" or ops.on_grate(p.position) else "gravel"
	var local := _pour_local(p.position)
	if absf(local.x) > BW * 0.5 or absf(local.z) > BD * 0.5:
		return "grate"
	if phase in ["columns", "deck"]:
		return "ply"
	return "wet" if pour.height_at(local) > 0.02 else "mesh"

var _hoist_y := 0.0

## The machines (sounds/loop/, when it's there): each one runs while it's
## working, so you hear the site the way the crew does.
func _update_machines(delta: float) -> void:
	SoundPlace.update(self)       # (where each one is: they play from there, the camera listening)
	var on := phase == "pour"
	var idle := 0.0
	var backing := false
	if line != null:
		for t in line.trucks:
			var st: String = t["state"]
			if st == "back":
				backing = true
			if st in ["called", "approach", "back", "bay", "check", "water", "ready", "pour", "docket", "leave_wait"]:
				idle = 1.0
			elif st in ["queue", "arrive", "leave"]:
				idle = maxf(idle, 0.45)
	sfx.set_loop("truck_idle", idle)
	sfx.set_loop("truck_beeper", 1.0 if backing else 0.0)
	var primed: bool = ops != null and ops.primed
	sfx.set_loop("pump_engine", (1.0 if line != null and line.pumping else 0.4 if primed else 0.0) if on else 0.0,
		1.05 if line != null and line.pumping else 0.92)
	sfx.set_loop("concrete_pour", 0.8 if on and pumping else 0.0)
	var tip_v := (tip_pos - _band_tip).length() / maxf(delta, 0.001)
	var boom_k := clampf((tip_v - 0.25) / 2.5, 0.0, 1.0)
	sfx.set_loop("boom_hydraulics", 0.35 + 0.65 * boom_k if tip_v > 0.25 else 0.0, 0.9 + 0.25 * boom_k)
	var crane_k := 0.0
	if climb.active:
		crane_k = clampf(climb.trolley_v.length() / 1.2 + absf(climb.hoist_v) / 0.8, 0.0, 1.0)
	sfx.set_loop("crane_slew", crane_k, 0.9 + 0.2 * crane_k)
	var hv := 0.0
	if hoist_cage != null and phase != "topout":
		hv = absf(hoist_cage.position.y - _hoist_y) / maxf(delta, 0.001)
		_hoist_y = hoist_cage.position.y
	sfx.set_loop("hoist", 1.0 if hv > 0.5 else 0.0)
	sfx.set_loop("poker", sfx.rumble if on else 0.0, 0.95 + 0.15 * sfx.rumble_pitch)
	if not screed._working:
		sfx.set_loop("screed", 0.0)

## The place's own sound (sounds/amb/ and the CityCat's engines), by what's
## on screen. On site: street birds that thin out and wind that builds as the
## deck climbs, the dawn chorus on a dawn pour, rain when it's raining. The
## top-out fly-past: the river and the CityCat while the camera rides behind
## it, wind as it lifts up the tower, the city's hum far below on the roof.
## The handover: a quiet garden morning. (Knock off has its own: explore.gd.)
func _update_places() -> void:
	# (by where the camera is, not the deck: the tour down at the truck hears the street, up the riser the wind)
	var up := SoundPlace.height_k(self)
	var amb := {"morning": (1.0 - 0.6 * up) * (0.0 if is_dawn() and phase == "pour" else 1.0),
		"dawn": 1.0 if is_dawn() else 0.0, "wind": 0.25 + 0.75 * up, "rain": 1.0 if rain.emitting else 0.0,
		"river": 0.0, "city": 0.5 * up, "park": 0.0, "traffic": 0.6 * SoundPlace.street_k(self)}
	var boat := 0.0
	var boat_pitch := 1.0
	var lull := 0.0
	var quick := 1.0
	if _fly_on:
		var water := 1.0 - smoothstep(7.0, 12.0, _fly_t)
		boat = 1.0 - smoothstep(4.0, 10.0, _fly_t)
		amb["river"] = water
		amb["morning"] = 0.35 * water
		amb["dawn"] = 0.0
		amb["wind"] = 0.2 * water + 0.8 * smoothstep(8.0, 14.0, _fly_t) * (1.0 - 0.5 * smoothstep(16.0, 20.0, _fly_t))
		amb["city"] = smoothstep(12.0, 18.0, _fly_t)
	elif _arrive_snd.has("fall"):
		# (the rendered fall: the wind high up, the city coming up under it, then the site's own morning)
		var fall := float(_arrive_snd["fall"])
		var land := smoothstep(0.6, 0.97, fall)
		var high := {"wind": 0.9 - 0.5 * fall, "city": 0.6 * smoothstep(0.15, 0.7, fall)}
		for name in amb:
			amb[name] = lerpf(float(high.get(name, 0.0)), float(amb[name]), land)
		boat = 0.0
		quick = 5.0
	elif not _arrive_snd.is_empty():
		# (flying in to a tower: the flight kit's score, handing over to the site as it settles)
		var sc := Flight.score(float(_arrive_snd["t"]), ARRIVE_RIVER_T, _arrive_apex, _arrive_gate, ARRIVE_T, spire, amb)
		amb = sc["amb"]
		boat = float(sc["boat"])
		boat_pitch = float(sc["pitch"])
		lull = float(sc["lull"])
		quick = 5.0
	elif _on_river:
		# (the join, the jobs and the hand: cruising up the river behind the CityCat)
		# (under the high open: wind and the city far below, the river coming up as it goes down)
		amb["river"] = 0.8 * (1.0 - _high_a)
		amb["morning"] *= 0.3 * (1.0 - _high_a)
		amb["wind"] = 0.2 + 0.6 * _high_a
		amb["city"] = 0.35 * _high_a
		boat = 0.45 * (1.0 - _high_a)
	elif phase == "topout":
		# the site's gone quiet and the garden's in
		amb = {"morning": 1.0, "dawn": 0.0, "wind": 0.2, "rain": amb["rain"], "river": 0.15, "city": 0.3,
			"park": 0.4, "traffic": 0.0}
	for name in amb:
		sfx.set_ambience(name, amb[name])
	sfx.set_loop("citycat", boat, boat_pitch)
	sfx.lull = lull
	sfx.amb_quick = quick
	_on_river = false
	if autotest and _fly_on and fmod(_fly_t, 2.0) < get_process_delta_time():
		print("[autotest]   fly-past %.0fs: river %.2f, CityCat %.2f, city %.2f" % [_fly_t, float(amb["river"]), boat, float(amb["city"])])

func _update_site_band(delta: float) -> void:
	sfx.band_on = bool(Settings.value("band"))
	# The place itself (sounds/amb/, when it's there): a Brisbane morning on
	# the street that thins out and gets windier as the deck climbs, the dawn
	# chorus on a dawn pour, rain when it's raining
	_update_places()
	_update_machines(delta)
	sfx.band_live = phase == "pour" and ops != null and ops.primed
	# (the stroke's thump and a worn clamp's rattle)
	sfx.pumping = line != null and line.pumping and phase == "pour"
	sfx.rattle = line.wear if line != null and line.fail_i >= 0 and line.pumping else 0.0
	var tip_v := (tip_pos - _band_tip).length() / maxf(delta, 0.001)
	_band_tip = tip_pos
	var th = crew.crew.get("line")
	var truck_busy := false
	for t in line.trucks:
		if t["state"] in ["back", "check", "water"]:
			truck_busy = true
	var working := {
		"pump": line.pumping,
		"hose": hose_holder != null and hose_call,
		"poker": sfx.rumble > 0.05,
		"screed": screed._working,
		"line": truck_busy or (th != null and (th._moving or th.busy != "")),
		"boom": tip_v > 0.25,
	}
	for lane in working:
		var hold: float = _band_hold.get(lane, 0.0)
		hold = BAND_HOLD if working[lane] else maxf(0.0, hold - delta)
		_band_hold[lane] = hold
		sfx.band[lane] = 1.0 if hold > 0.0 else 0.0
	if hud != null:
		hud.set_band(sfx, sfx.band_on and phase == "pour")

func _on_whip() -> void:
	# Air in the line lets go at the hose: the end hose thrashes and sprays
	tip_kick = Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5))
	shake = maxf(shake, 0.6)
	sfx.hit("whip")
	hud.toast("HOSE WHIP! Air in the line. Keep the hopper topped up.", 2.2)
	for i in 6:
		pour.deposit(Vector3(randf_range(-BW * 0.5, BW * 0.5), 0, randf_range(-BD * 0.5, BD * 0.5)), 0.12)

## Dev shortcut (F1): finish levels instantly up to `target` so the climb
## roles (dogman and rigger) can be tried straight away.
func _dev_skip(target: int) -> void:
	if target <= k or not (phase in ["columns", "deck", "inspect", "pour"]):
		return
	for p in players:
		p.busy = ""
		p.tool = ""
	if phase == "pour":
		line.end_pour()
	hud.show_brief(false)
	engineer.visible = false
	defect.visible = false
	while k < target:
		var frame: Node3D = floor_nodes[k].get_node("Frame")
		frame.scale.y = 1.0
		if k in climb_levels():
			for i in SECTIONS_PER_CLIMB:
				_add_section()
			head.position.y = section_count * LS
		_lock_slab(k, true)
		k += 1
		_start_floor()
	line.rebuild_riser()
	work_y = level_y(k)
	work_target = level_y(k)
	for p in players:
		if p.zone == "deck":
			p.position.y = work_y
	hud.toast("%s: the floors below are poured" % (level_label(k) if spire else "Level %d" % (k + 1)), 2.0)

## Climb day: the truck hand (slinging, dogging) and the pump operator
## (rigging up the tower) harness up.
func _climb_kit(on: bool) -> void:
	F.kit(crew.crew["line"].model, "dogman", on)
	F.kit(crew.crew["pump"].model, "rigger", on)
	if not on:
		for role in ["line", "pump"]:
			F.kit(crew.crew[role].model, role)

func _on_erect_done() -> void:
	mast = _mast_keep
	if tutorial:
		_tut_column(TUT_COL, false, true)
		head.position = Vector3(LAT_X, TUT_COL + 0.62, 0)
		line.rebuild_riser()
		_set_phase("columns")
		return
	spire_col_force = -1.0
	spire_col_bare = false
	spire_col_nest = 0
	spire_col_fix = 2
	_spire_tower(level_y(k + 1) - 0.3, spire_mast_head(k))
	line.rebuild_riser()
	_set_phase("columns")

## The erection day's site (mast_erect.gd): where the column stands, and the head's height once it's up.
func erect_foot() -> Vector3:
	if tutorial:
		return Vector3(LAT_X, 0, 0)
	var m := SpireSite.mast_xz()
	return Vector3(m.x, spire_foot_y(0), m.y)

func erect_head_y() -> float:
	return TUT_COL + 0.62 if tutorial else spire_mast_head(0)

## ...how high the crane carries a load to clear everything.
func erect_clear_y() -> float:
	return (TUT_COL + 0.62 if tutorial else maxf(spire_head_y(k), spire_mast_head(0))) + 6.0

## ...and this much of the column stood so far (`bare`: nothing on its top yet).
func erect_column(stood: float, bare: bool) -> void:
	if tutorial:
		_tut_column(stood, bare, false)
		return
	var f := spire_foot_y(0)
	spire_col_force = stood
	spire_col_bare = bare
	spire_column(f + stood + 0.62, f, spire_wedge_y(0), spire_col_fix >= 1, spire_col_fix >= 2)

## ...and the deck the day's worked from (Spire: the podium's roof; the column's foot is a floor under it).
func erect_deck_y() -> float:
	return 0.0 if tutorial else level_y(0)

## The water tower: the boom's free-standing column, 11 m + 9 m on the X base (unit 531's set-up).
const TUT_COL := 20.0
var _tut_col: Node3D
var _tut_col_len := -1.0

func _tut_free_mast() -> void:
	lattice.visible = false
	for d in head_deco:
		d.visible = false
	ZBoom.paint_turret(yaw_node, true)   # (SCP's white, not the tower kit's yellow)
	_tut_column(TUT_COL, false, true)
	head.position = Vector3(LAT_X, TUT_COL + 0.62, 0)

## `length` of it stood (0: none yet); `bare`: no platform or adaptor on top; `base`: on its X base, held down.
func _tut_column(length: float, bare: bool, base: bool) -> void:
	if _tut_col == null:
		_tut_col = Node3D.new()
		_tut_col.name = "TutColumn"
		_tut_col.position = Vector3(LAT_X, 0, 0)
		add_child(_tut_col)
	for c in _tut_col.get_children():
		c.queue_free()
	_tut_col_len = length
	if base:
		_tut_col.add_child(ZBoom.xbase())
		_tut_col.add_child(ZBoom.xbase_hold(4))
	if length < 0.05:
		return
	var white := F.color_mat(Color("eceeed"))
	var red := F.color_mat(Color("d3202f"))
	var rail := F.color_mat(Color("e3e5e2"))
	var galv := F.color_mat(Color("b4bcc1"))
	_tut_col.add_child(F.box(Vector3(1.0, length, 1.0), white, Vector3(0, length * 0.5, 0)))
	for sx in [-0.16, 0.16]:
		_tut_col.add_child(F.box(Vector3(0.05, 0.3, 0.22), red, Vector3(sx, length + 0.15, 0)))
	var py := -100.0
	if not bare:
		_tut_col.add_child(F.box(Vector3(1.2, 0.26, 1.2), white, Vector3(0, length + 0.13, 0)))
		for sx in [-0.42, 0.42]:
			for sz in [-0.42, 0.42]:
				_tut_col.add_child(F.box(Vector3(0.1, 0.32, 0.24), red, Vector3(sx, length + 0.42, sz)))
		# (the work platform round the top, flush with it as on unit 531)
		py = length - 1.15
		var w := 2.5
		_tut_col.add_child(F.box(Vector3(w, 0.08, w), rail, Vector3(0.25, py, 0)))
		for side in 4:
			var along := Vector3(w, 0.06, 0.06) if side < 2 else Vector3(0.06, 0.06, w)
			var at := Vector3(0.25, 0, (w * 0.5) * (1.0 if side == 0 else -1.0)) if side < 2 else Vector3(0.25 + (w * 0.5) * (1.0 if side == 2 else -1.0), 0, 0)
			for hy in [0.55, 1.1]:
				_tut_col.add_child(F.box(along, rail, at + Vector3(0, py + hy, 0)))
		for cx in [-1.0, 1.0]:
			for cz in [-1.0, 1.0]:
				_tut_col.add_child(F.box(Vector3(0.06, 1.1, 0.06), rail, Vector3(0.25 + cx * w * 0.5, py + 0.55, cz * w * 0.5)))
		# (the ladder's cage, from 2.5 m up to the platform)
		var lx := 0.5 + 0.27
		var hy2 := 2.5
		while hy2 < py - 0.3:
			_tut_col.add_child(F.box(Vector3(0.05, 0.05, 0.84), galv, Vector3(lx + 0.72, hy2, 0.12)))
			for sz in [-0.42, 0.42]:
				_tut_col.add_child(F.box(Vector3(0.72, 0.05, 0.05), galv, Vector3(lx + 0.36, hy2, 0.12 + sz)))
			hy2 += 0.9
		for sz in [-0.42, 0.0, 0.42]:
			_tut_col.add_child(F.box(Vector3(0.04, py - 2.5, 0.04), galv, Vector3(lx + 0.72 if sz == 0.0 else lx + 0.36, 2.5 + (py - 2.5) * 0.5, 0.12 + sz)))
	ZBoom.dress_column(_tut_col, length, 0.5, 1.0, 1.0, "531", py, 0.12, false, not bare or length > TUT_COL - 0.1)

func _on_mast_done() -> void:
	_spire_tower(level_y(k + 1) - 0.3, spire_mast_head(k))
	line.rebuild_riser()
	_start_inspect()

func _on_climb_done() -> void:
	_climb_kit(false)
	climb_notes["unclipped"] += climb.unclipped
	climb_notes["wind"] += climb.wind_misses
	line.rebuild_riser()
	hud.toast("Boom's up %d section%s. Riser extended." % [sections_per_climb(), "" if sections_per_climb() == 1 else "s"], 2.0)
	_start_inspect()

# ------------------------------------------------------------------ players and stations

func _station_visible(key: String) -> bool:
	if handover != null:
		return false
	if phase == "mastclimb" and not key in ["ladder", "ladder_g"]:
		return false   # (the climb day's jobs are mast_climb.gd's)
	match key:
		"tag", "tag2":
			return climb.active and climb.stage in ["fly", "guide"]
		"boom":
			return not climb.active   # (the same spot's the dogman's on a climb day)
		"dogman":
			return kit == "tower" and climb.active
		"rigger":
			return kit == "tower"
		"ladder", "ladder_g":
			return kit == "tower"
		"rig0", "rig1", "rig2", "rig3":
			return phase == "setup" and outriggers[int(key.substr(3))] < 1.0
		"poker":
			return phase == "pour"
		"screed":
			return false   # (the screeder always has the board)
		"haul":
			return kit == "tower" and (phase == "pour" or climb.active)
		"sling", "pins":
			return kit == "tower" and climb.active
		"pinsets":
			return false
		"hose":
			return phase == "pour" and hose_holder == null
		"bin":
			return phase == "pour" and ops.wants_bin()
		"rack":
			return false   # (one spot on the racking's pump side: "spares")
		"van":
			return climb.active and climb.smoko.stage == "run"
	return true

func _station_near(p) -> String:
	var best := ""
	var best_d := 1.25
	for key in stations:
		var st: Dictionary = stations[key]
		if st["zone"] != p.zone or not _station_visible(key):
			continue
		var n: Node3D = st["node"]
		var d := Vector3(p.position.x, 0, p.position.z).distance_to(Vector3(n.global_position.x, 0, n.global_position.z))
		if d < best_d:
			best_d = d
			best = key
	return best

func _boom_operator():
	for p in players:
		if p.busy == "boom":
			return p
	return null

## Whether the boom operator should switch the pump's output, and how badly:
## {want: "high"/"low"/"", level: 0 worth it, 1 should, 2 now, why}.
## Low stretches the hopper between trucks, eases a weeping clamp and tops up
## the last of the slab gently. High keeps up when a truck's feeding and the
## wet edge is getting old.
var speed_advice := {"want": "", "level": 0, "why": ""}

## In sync: the hose hand's pumping, and a person on the boom keeps the tip
## within a metre of them. Every few seconds of it pays them both, more the
## longer the run goes.
const SYNC_R := 1.0
const SYNC_PAY_T := 4.0
var _sync_t := 0.0
var _sync_run := 0

## How much concrete landing at `local` (pour-local) is worth paying for:
## 1 in a bay that's up in the plan where at least a third of the ground round
## the hose is still short of full depth, less as it fills, 0 on full slab or
## off it.
const PLACE_R := 1.2
func _place_worth(local: Vector3) -> float:
	if pour.bay_of_x(local.x) > pour.cur_bay or absf(local.x) >= BW * 0.5 or absf(local.z) >= BD * 0.5:
		return 0.0
	if not pour.on_slab(local):
		return 0.0
	return clampf(pour.fill_need(local, PLACE_R) / 0.33, 0.0, 1.0)

func _in_sync(op, delta: float) -> void:
	if op == null or op.bot_hands() or hose_holder == null or phase != "pour":
		_sync_t = 0.0
		_sync_run = 0
		return
	if not line.pumping:
		return   # (a pause in the concrete doesn't break the run)
	var hp: Vector3 = hose_holder.global_position
	# (only while the concrete's going where the slab needs it)
	if _place_worth(_pour_local(discharge())) <= 0.0:
		_sync_t = 0.0
		return
	if Vector2(tip_pos.x - hp.x, tip_pos.z - hp.z).length() <= SYNC_R:
		_sync_t += delta
		if _sync_t >= SYNC_PAY_T:
			_sync_t = 0.0
			_sync_run += 1
			var pay := 4 + 2 * mini(_sync_run, 5)
			score.award(op, pay, "In sync on the hose")
			score.award(hose_holder, pay, "In sync on the hose")
			pop("IN SYNC" + (" x%d" % _sync_run if _sync_run > 1 else ""), hp + Vector3(0, 2.4, 0), Color("2fd3e8"))
	else:
		_sync_t = 0.0
		_sync_run = 0

## X on the pump operator's belt remote: high or low output, from anywhere
## but the truck bay (X is the bay's own there) and the ladder. The button only
## shows when it's worth switching, and flashes red when it's urgent. A creep
## on the gauge is yours to read once you know the job: the hint fades with
## the gold.
func _output_remote(p, delta: float, near: String) -> void:
	if phase != "pour" or p.bot_hands() or near == "bay" or p.zone not in ["ground", "deck"] or p.busy not in ["", "chute"]:
		return
	if not ops.primed or ops.busy():
		return
	var adv: Dictionary = speed_advice
	var creep_hint: bool = adv["why"] == "pressure creeping"
	var show_it: bool = adv["want"] != "" and (not creep_hint or gold_level(p) > 0.35)
	if show_it:
		var lv: int = adv["level"]
		p.cue("alt", ("go " + adv["want"]) if lv == 0 else ("go %s: %s" % [adv["want"].to_upper(), adv["why"]]), -1.0, lv >= 1, Vector2(-1, -1), lv >= 2)
		p.gold(creep_hint)
	if adv["want"] != "" and adv["level"] >= 1:
		_advice_t += delta
	else:
		_advice_t = 0.0
	if p.alt_pressed():
		var paid_before := int(line.stats.get("creep_caught", 0))
		line.set_output(p, not line.speed_high)
		# One payout per piece of advice that had been showing: no farming
		# it by tapping X back and forth (a caught creep pays on its own)
		if int(line.stats.get("creep_caught", 0)) == paid_before and adv["want"] == ("high" if line.speed_high else "low") and adv["level"] >= 1 and _advice_t >= 0.5 and pour_clock - _output_paid_at > 10.0:
			_output_paid_at = pour_clock
			score.award(p, 10, "Good call on the output")
		hud.toast("Pump on %s" % ("HIGH" if line.speed_high else "LOW"), 1.2)

func _speed_advice() -> Dictionary:
	var none := {"want": "", "level": 0, "why": ""}
	if phase != "pour" or line.line_down() or line.blocked:
		return none
	var feeding := false
	for t in line.trucks:
		if t["state"] == "pour":
			feeding = true
	var hop: float = line.hopper / line.HOPPER_CAP
	var fill := _filled_ratio()
	if line.speed_high:
		if not line.pumping:
			return none   # (only while it's actually pumping)
		var cr: float = line.creep()
		if cr > line.CREEP_SEEN:
			return {"want": "low", "level": 2 if cr > 0.6 else 1, "why": "pressure creeping"}
		if hop < 0.12 and not feeding:
			return {"want": "low", "level": 2, "why": "hopper emptying"}
		if hop < 0.3 and not feeding:
			return {"want": "low", "level": 1, "why": "hopper low"}
		if line.fail_i >= 0:
			return {"want": "low", "level": 1, "why": "clamp weeping"}
		if fill > 0.93:
			return {"want": "low", "level": 0, "why": "topping up"}
		return none
	if line.fail_i >= 0 or fill > 0.93:
		return none
	if feeding and hop > 0.35 or hop > 0.6:
		if pour.poured > 2.0 and pour.edge_left < pour.open_time * 0.35:
			return {"want": "high", "level": 1, "why": "wet edge"}
		if hop > 0.6:
			return {"want": "high", "level": 1, "why": "truck's feeding" if feeding else "hopper's full"}
		return {"want": "high", "level": 0, "why": ""}
	return none

## Name tags and station labels grow with the camera's distance, so they stay
## readable on a TV across the room when the camera pulls back for a big crew,
## times the "Names & labels" setting. Street labels go by the street band's
## camera while the screen is split.
func _scale_world_labels() -> void:
	var wt := float(Settings.value("world_text"))
	for p in players:
		if p.tag:
			p.tag.scale = Vector3.ONE * _label_k(p.tag.global_position) * wt
	for key in stations:
		var l: Label3D = stations[key]["label"]
		if l and l.is_inside_tree():
			l.scale = Vector3.ONE * _label_k(l.global_position) * wt
	if ops and ops.tank_label:
		ops.tank_label.scale = Vector3.ONE * _label_k(ops.tank_label.global_position) * wt
	# The pressure reading over the pump's gauge: by the street band's camera
	# while the screen is split, a touch bigger than a station name
	if line and line.gauge_label:
		var gc: Camera3D = band_cam if _split > 0.5 and band_cam else camera
		line.gauge_label.scale = Vector3.ONE * clampf(gc.global_position.distance_to(line.gauge_label.global_position) / 20.0, 1.0, 2.8) * wt

func _label_k(at: Vector3) -> float:
	var cam: Camera3D = camera
	if _split > 0.5 and at.y < 2.5 and band_cam:
		cam = band_cam
	return clampf(cam.global_position.distance_to(at) / 24.0, 1.0, 2.2)

## The camera a floating word down here is seen through (the street band's,
## when the screen's split and it's on the street), for sizing it.
func view_cam(at: Vector3) -> Camera3D:
	return band_cam if _split > 0.5 and band_cam != null and _street_label(at) else camera

## A word that pops up where something just got done, rises and fades.
func pop(text: String, at: Vector3, col := Color("7cd992")) -> void:
	var l: Label3D = null
	for c in _pops:
		if not c.visible:
			l = c
			break
	if l == null:
		l = F.label3d("", 48, Color.WHITE)
		l.layers = 2
		add_child(l)
		_pops.append(l)
	l.text = text
	l.modulate = col
	l.position = at + Vector3(0, 0.6, 0)
	# (not on top of a pop that's still up: the same words again just restart it, others stack above
	# it. Round 6, 10 Dec: five pops piled over the pump truck couldn't be read)
	# (judged on screen, not in the world: pops a few metres apart still piled up from the camera.
	# Round 6 check)
	var cam := view_cam(l.position)
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var px := vs.y / 720.0
	for _pass in 5:
		var moved := false
		for c in _pops:
			if c == l or not c.visible:
				continue
			var cl := c as Label3D
			var close: bool = cl.position.distance_to(l.position) < 1.2
			if not close and not cam.is_position_behind(cl.position) and not cam.is_position_behind(l.position):
				var d := cam.unproject_position(cl.position) - cam.unproject_position(l.position)
				close = absf(d.x) < 170.0 * px and absf(d.y) < 34.0 * px
			if not close:
				continue
			if cl.text == text:
				l.visible = false
				c.set_meta("t", 0.0)
				return
			# (stack it above: a step that's about a line of text at this distance)
			var step := 0.9 * clampf(cam.global_position.distance_to(cl.position) / 15.0, 0.5, 3.0)
			if l.position.y >= cl.position.y + step - 0.01:
				continue    # (already stacked above this one)
			l.position.y = cl.position.y + step
			moved = true
		if not moved:
			break
	l.visible = true
	l.scale = Vector3.ONE * 0.3
	l.set_meta("t", 0.0)

func _update_pops(delta: float) -> void:
	for l in _pops:
		if not l.visible:
			continue
		var t: float = l.get_meta("t") + delta
		l.set_meta("t", t)
		l.position.y += delta * 0.9
		var cam := view_cam(l.global_position)
		var k := clampf(cam.global_position.distance_to(l.global_position) / 15.0 * (BAND_CUE_K if cam == band_cam else 1.0), 0.5, 3.0)
		l.scale = Vector3.ONE * k * (0.3 + 0.9 * minf(1.0, t * 6.0) - 0.2 * minf(1.0, t * 3.0))
		l.modulate.a = clampf(1.6 - t, 0.0, 1.0)
		if t > 1.6:
			l.visible = false

## A concreter's signal: "boom over here".
func call_boom(at: Vector3) -> void:
	call_marker.position = at + Vector3(0, 2.4, 0)
	call_marker.visible = true
	call_t = 6.0
	sfx.hit("whistle:stop")

func _handle_player(p, delta: float) -> void:
	if p.zone == "hoist":
		return

	if p.busy == "hose":
		_hose_work(p, delta)
		return
	# The hose hand's radio works from anywhere
	if p.role == "hose" and ops.role() == "hose" and ops.radio(p):
		return

	if p.busy == "boom":
		if phase != "pour" or p.leave_pressed():
			p.busy = ""
			return
		# Fine control: a dead zone, then a curve so a small push is a slow
		# creep, slower still while it's pumping, and the aim never runs far
		# ahead of the hose, so it stops where you let go
		var v: Vector2 = p.move_input()
		if p.bot_hands():
			# (the bots steer it the way they always have)
			tip_target += Vector3(v.x, 0, v.y).rotated(Vector3.UP, cam_yaw) * 7.0 * delta * p.pace
			v = Vector2.ZERO
			if spire and not _spire_core.is_empty() and head != null:
				# (and work round Spire's jump form, as they do their own mast: a bot boom op
				# clanged it dozens of times a pour, -$4,000 to -$7,000, round 4 critics 2 Dec)
				tip_target = rig_clear(tip_target, head.global_position, l1, l2)[0]
		var mag := clampf((v.length() - BOOM_DEAD) / (1.0 - BOOM_DEAD), 0.0, 1.0)
		var dir := _pad_dir(v) if mag > 0.0 else Vector3.ZERO
		var wind_up := 1.0
		var spd := 0.0
		if p.remote_id >= 0 and not (p.bot_hands()):
			# A phone: the stick's only which way, the SPEED bar's how fast
			# (like the ute's gas): a creep with no bar, the top of it fast
			# enough to whip the hose
			var bar: float = (p.pedal as Vector2).x
			spd = BOOM_SPEED * BOOM_RUSH_K * maxf(BOOM_CREEP, bar * bar) if mag > 0.0 else 0.0
			wind_up = maxf(1.0, spd / BOOM_SPEED)
			spd *= BOOM_POUR_K if line.pumping else 1.0
			_boom_hold_t = 0.0
		else:
			# Held hard over for a while, it winds up: faster and faster, until
			# the hose starts to whip
			_boom_hold_t = _boom_hold_t + delta if mag > 0.85 and not (p.bot_hands()) else 0.0
			wind_up = 1.0 + (BOOM_RUSH_K - 1.0) * clampf((_boom_hold_t - BOOM_RUSH_AFTER) / BOOM_RUSH_T, 0.0, 1.0)
			spd = BOOM_SPEED * mag * mag * (BOOM_POUR_K if line.pumping else 1.0) * wind_up
		tip_target += dir * spd * delta * p.pace
		var lead := tip_target - tip_pos
		lead.y = 0.0
		var lead_max := BOOM_LEAD * wind_up * wind_up
		if lead.length() > lead_max and not (p.bot_hands()):
			tip_target = tip_pos + lead.normalized() * lead_max + Vector3(0, tip_target.y - tip_pos.y, 0)
		if mag == 0.0 and not (p.bot_hands()):
			# Let go: it settles where the hose is, no drifting on
			tip_target = tip_target.lerp(Vector3(tip_pos.x, tip_target.y, tip_pos.z), minf(1.0, delta * 6.0))
		# Over the slab (and out over the scaffold to the bin when it's wanted)
		var out_k := 1.4 if ops.wants_bin() else -0.6
		tip_target.x = clampf(tip_target.x, SC.x - BW * 0.5 - out_k, SC.x + BW * 0.5 + out_k)
		tip_target.z = clampf(tip_target.z, SC.z - BD * 0.5 - out_k, SC.z + BD * 0.5 + out_k)
		if tutorial:
			# The hose stays over the round slab
			var flat := Vector2(tip_target.x, tip_target.z).limit_length(TUT_R + (1.4 if ops.wants_bin() else -0.7))
			tip_target.x = flat.x
			tip_target.z = flat.y
		_walk_boom_op(p, delta)
		p.face(hose_end.global_position)
		# Radio remote on its belly strap, thumbs on the sticks
		p.pose_arms(Vector3(-1.05 + 0.04 * sin(phase_t * 7.0), 0, 0.42), Vector3(-1.05 - 0.04 * sin(phase_t * 6.0), 0, -0.42))
		var blocked_now: bool = climb.wind_gust >= BOOM_WIND or line.line_down() or line.tripped
		# A clamp weeping or a pipe blocked: the button itself tells you to stop
		var trouble: bool = line.fail_i >= 0 or line.blocked or line.line_down()
		if ops.wants_bin():
			# The slurry, or the washout, into the bin, not the slab
			var ob: bool = ops.over_bin(discharge())
			# (the A fills with concrete as the bin does, on the TV and the phone)
			var verb := "pump into the bin" if ob else "hose over the BIN"
			p.cue("action", verb, ops.bin_progress(), true)
			p.gold(not p.bot and ob)
			# Over the bin, the long hold gets the big A beside them: concrete
			# fills it as the bin does (the washout's starts full of water and
			# drains)
			p.big(ob)
			p.drain(ops.stage == "push")
		elif ops.boom_step(p, delta):
			pass   # (the truck boom: up in an A, or folded away, ops.gd)
		elif not ops.primed or ops.busy():
			p.say("start-up…" if not ops.primed else "washout…")
		elif pipe_calls():
			pass   # (the hose hand calls the concrete: you keep the boom over them)
		elif trouble and line.pumping:
			p.cue("action", "STOP pumping!", -1.0, true, Vector2(-1, -1), true)
		elif trouble:
			p.say("line's down: hold off")   # (the pump's already off: no red alarm. Daily clips 12 Dec)
		else:
			p.cue("action", "pump", 1.0 if line.pumping else -1.0, not blocked_now and line.hopper > 0.3 and not line.pumping)
			# Gold: the boom's over the leading strip, where the concrete's
			# wanted (from the boom tip itself: a bot on the hose works
			# around it, but where you aim is what counts)
			if not p.bot and not blocked_now and line.hopper > 0.1:
				p.gold(pour.good_pour_spot(_pour_local(hose_end.global_position)))
		if climb.wind_gust >= BOOM_WIND:
			p.say("too windy")
		elif line.line_down():
			p.say("line down!")
		elif line.hopper < 0.05:
			p.say("hopper empty")
		return

	# Carrying a part: B puts it down
	if p.held != null and p.busy == "" and p.zone in ["deck", "ground"] and p.leave_pressed() and p.held_kind != "pinsets":
		line.drop_item(p)
		return

	if phase == "mastclimb" and mast != null and mast.handle_player(p, delta):
		return
	var near := _station_near(p)
	for st in stair_towers:
		if st.visible and st.handle(p, near):
			return
	if p.role == "pump":
		_output_remote(p, delta, near)
	# The washout: the truck hand hoses the hopper down
	if p.role == "line" and line.wash.handle(p, delta):
		return
	if finish.handle_player(p, delta):
		return
	if shovel.handle_player(p, delta):
		return
	if poker.handle_player(p, delta):
		return
	if screed.handle_player(p, delta, near):
		return

	if p.zone in ["deck", "ground"] and climb.handle_player(p, delta, near, "", "", ""):
		return
	# The washout water's blown back from the pump panel (it runs down the
	# grated trench to the settling tank in its pit)
	if near == "panel" and p.role == "pump" and ops.valve(p, delta):
		return
	if line.handle_player(p, delta, near if near != "ladder_g" else "ladder"):
		return
	match near:
		"hose":
			if p.role == "hose" and p.held == null and p.tool == "" and hose_holder == null:
				p.cue("action", "take the end hose", -1.0, true)
				if p.action_pressed():
					take_hose(p)
				return

	# Hand a part straight to whoever needs it
	if p.held != null and p.busy == "" and p.held_kind != "pinsets":
		for q in players:
			var reach_zone: bool = q.zone == p.zone or (p.zone == "ground" and q.zone == "ladder" and q.position.y < 2.4)
			if q != p and reach_zone and q.held == null and q.tool in ["", "screed"] and q.role == "pump" and Vector2(q.position.x - p.position.x, q.position.z - p.position.z).length() < 1.5:
				p.cue("action", "pass " + p.held_kind, -1.0, true)
				if p.action_pressed():
					var kind: String = p.held_kind
					var pays: bool = line.part_pay_ok(kind, p)
					q.hold_item(p.release_item(), kind)
					sfx.hit("tink")
					if pays:
						score.award(p, 10, "Parts run to the line")
					q.bark("Ta!")
					p.bounce()
				return

	# A part lying within reach
	if p.held == null and p.tool in ["", "screed"]:
		var it: Dictionary = line.item_near(p)
		if not it.is_empty():
			p.cue("action", "pick up")
			if p.action_pressed():
				line.pick_up(p, it)
			return
	if p.held != null:
		p.cue("leave", "put down")

	# Inspection defect on the deck
	if phase == "inspect" and not defect_fixed and p.zone == "deck":
		var dd := Vector2(p.position.x - defect.position.x, p.position.z - defect.position.z).length()
		if dd < 1.3:
			# (two hands, Motion CHAIR: the mesh held up, the chair slid in under it; or hold A)
			p.cue("action", Motion.prompt(p, "fit chair"), _defect_prog, true)
			if p.action_held() or Motion.held(p, Motion.CHAIR):
				_defect_prog = _defect_prog + delta / 1.2 if p.action_held() else maxf(_defect_prog, Motion.slide(p) / 0.97)
				p.pose_arms(Vector3(-0.6, 0, -0.2), Vector3(-0.6 + 0.3 * sin(phase_t * 20.0), 0, 0.2))
				if _defect_prog >= 1.0:
					defect_fixed = true
					defect.visible = false
					Motion.slide_reset(p)
					pop("Bar chair in!", defect.position + Vector3(0, 0.6, 0))
					score.award(p, 30, "Defects fixed")
					sfx.hit("ding")
					p.bounce()
					hud.toast("Bar chair in. Engineer's happy.", 1.4)
			return

	match near:
		"boom":
			if phase == "pour" and _boom_operator() == null and p.held == null:
				p.cue("action", "boom remote", -1.0, true)
				if p.action_pressed():
					p.busy = "boom"
					p.bounce()
		"poker":
			if phase == "pour" and p.held == null and p.tool == "":
				p.cue("action", "take poker", -1.0, pour.at_risk > 0.01)
				if p.action_pressed():
					poker.pick_up(p)
		"screed":
			if phase == "pour" and p.held == null and p.tool == "" and screed.holder == null:
				p.cue("action", "take screed board")
				if p.action_pressed():
					screed.pick_up(p)
		"hoist", "hoist_g":
			p.cue("action", "hoist " + ("down" if near == "hoist" else "up"))
			if p.action_pressed():
				p.zone = "hoist"
				p.set_meta("hoist_to", 0.0 if near == "hoist" else -1.0)
				p.position = Vector3(hoist_x, p.position.y, HOIST_Z)
				# The cage gate: only for people (bots ride a lot, and quietly)
				if not p.bot:
					sfx.hit("clank")
				if _dbg:
					print("[hoist] t=%.1f %s %s rides %s (phase %s)" % [phase_t, p.role, "bot" if p.bot else "P%d" % p.index, near, phase])
		"rig0", "rig1", "rig2", "rig3":
			var idx := int(near.substr(3))
			# (the outrigger's hydraulic lever held over: Motion PULL on the phone's pad or the stick)
			Motion.ask(p, Motion.PULL)
			p.cue("action", "outrigger out and down" + Motion.how(p, Motion.PULL), outriggers[idx], true)
			var og := Motion.work(p, Motion.PULL, delta, 1.0)
			if og > 0.0:
				outriggers[idx] = minf(1.0, outriggers[idx] + og)
				p.pose_arms(Vector3(-0.8, 0, -0.2), Vector3(-0.8 + 0.3 * sin(phase_t * 18.0), 0, 0.2))
				if outriggers[idx] >= 1.0:
					sfx.hit("thunk")
					score.award(p, 10, "Outriggers down")
					haptic(p, "80")
					p.bounce()

func _update_hoist(delta: float) -> void:
	var rider = null
	for p in players:
		if p.zone == "hoist" and not p.has_meta("stair_s"):
			rider = p
	if rider == null:
		hoist_cage.position.y = move_toward(hoist_cage.position.y, work_y, 7.0 * delta)
		return
	var to: float = rider.get_meta("hoist_to")
	if to < 0.0:
		to = work_y
	rider.position = Vector3(hoist_x, move_toward(rider.position.y, to, 7.0 * delta), HOIST_Z)
	hoist_cage.position.y = rider.position.y
	rider.say("%d m" % int(rider.position.y))
	if absf(rider.position.y - to) < 0.01:
		if to <= 0.01:
			rider.zone = "ground"
			rider.position = Vector3(hoist_x, 0, HOIST_Z + 1.4)
		else:
			rider.zone = "deck"
			rider.position = Vector3(hoist_x, work_y, HOIST_Z - (hoist_off - WALK_MID))
		if not rider.bot:
			sfx.hit("clank")

## The boom operator walks the deck with the radio remote, keeping up with
## the boom head a few metres off to one side of it (left or right as the
## camera sees it), never in line with the pipe, so the hose hand and the
## concrete landing stay in view. They stay on the side they're on until the
## deck runs out, then cross to the other.
const BOOM_SIDE := 3.0          # m to the side of the boom head
const BOOM_WALK := 4.5          # m/s, top walking speed keeping up

func _walk_boom_op(p, delta: float) -> void:
	var head_at := hose_anchor()
	var right := camera.global_transform.basis.x if camera != null else Vector3.RIGHT
	right.y = 0.0
	right = right.normalized() if right.length() > 0.01 else Vector3.RIGHT
	var side: float = p.get_meta("boom_side") if p.has_meta("boom_side") else (1.0 if (p.position - head_at).dot(right) >= 0.0 else -1.0)
	var want := head_at + right * BOOM_SIDE * side
	if not _boom_op_spot_ok(want):
		var other := head_at - right * BOOM_SIDE * side
		if _boom_op_spot_ok(other):
			side = -side
			want = other
		else:
			want = _boom_op_clamp(want)
	p.set_meta("boom_side", side)
	var d := Vector2(want.x - p.position.x, want.z - p.position.z)
	if d.length() > 0.6:
		var step := minf(d.length() - 0.5, BOOM_WALK * delta)
		var mv := d.normalized() * step
		p.position.x += mv.x
		p.position.z += mv.y
		p._walk += delta * 10.0 * clampf(step / (3.2 * delta), 0.5, 1.4)

## On the deck (the slab or the walkway round it).
func _boom_op_spot_ok(at: Vector3) -> bool:
	return _boom_op_clamp(at).distance_to(Vector3(at.x, 0, at.z)) < 0.01

func _boom_op_clamp(at: Vector3) -> Vector3:
	if tutorial:
		var flat := Vector2(at.x, at.z).limit_length(TUT_R + WALK_MID)
		return Vector3(flat.x, 0, flat.y)
	if spire:
		# (our pour's a U round the core: anywhere people can walk, else back to the Ann St scaffold)
		if Geometry2D.is_point_in_polygon(Vector2(at.x, at.z), SpireSite.poly("walk")):
			return Vector3(at.x, 0, at.z)
		var w := walkway_point(walkway_param(Vector2(at.x, at.z)))
		return Vector3(w.x, 0, w.y)
	var fx: float = BW * 0.5 + WALK_MID
	var fz: float = BD * 0.5 + WALK_MID
	return Vector3(clampf(at.x, SC.x - fx, SC.x + fx), 0, clampf(at.z, SC.z - fz, SC.z + fz))

## Every job that needs a worker right now, for the hand signs and the bots:
## {key, pos, level 0..2, role}.
func _jobs() -> Array:
	var out: Array = []
	var up := Vector3(0, 2.3, 0)
	var add := func(key: String, pos: Vector3, level: int, role: String, text := "") -> void:
		var j := {"key": key, "pos": pos, "level": level, "role": role}
		if text != "":
			j["text"] = text
		out.append(j)
	var st_pos := func(key: String) -> Vector3:
		return (stations[key]["node"] as Node3D).global_position
	if phase == "inspect" and not defect_fixed:
		add.call("defect", defect.position + Vector3(0, 1.4, 0), 1, "screed")
	if phase == "setup":
		for i in 4:
			if outriggers[i] < 1.0:
				add.call("rig%d" % i, st_pos.call("rig%d" % i) + up, 0, "pump")
	if phase == "mastclimb" and mast != null and mast.active:
		var mj: Dictionary = mast.job()
		var ja: Vector3 = mast.job_at()
		if not mj.is_empty() and ja != Vector3.INF:
			add.call("block" if String(mj["zone"]) == "ladder" else "mastjob", ja + Vector3(0, 1.0, 0), 1, String(mj["role"]), String(mj["verb"]).trim_prefix("hold: ") if String(mj["verb"]) != "" else "the column's foot")
	if climb.active:
		var has := {}
		for q in players:
			has[q.busy] = true
		if climb.stage in ["fly", "guide"] and not has.has("dogman") and climb.dog_bot == null:
			add.call("dogman", st_pos.call("dogman") + up, 1 if climb.stage == "guide" else 0, "boom")
		if climb.tag_ready() and climb.tag_hand == null:
			add.call("tag", st_pos.call("tag") + up, 0, "poker")
		if climb.tag_ready(1) and climb.tag_hand2 == null:
			add.call("tag2", st_pos.call("tag2") + up, 0, "hose")
		if climb.smoko.stage == "run" and climb.smoko.runner != null and not climb.smoko.runner.bot:
			add.call("van", st_pos.call("van") + up, 0, "screed")
		if climb.stage in ["jack", "roll", "pin"] and not has.has("rigger"):
			add.call("rigger", st_pos.call("rigger") + up, 1, "pump")
		if climb.needs_sling() and climb.needs_gear():
			add.call("pins", st_pos.call("pins") + up, 1, "line", "LIFTING GEAR")
		elif climb.needs_sling() and climb.sling_prog <= 0.0:
			# (the hook's down and waiting either way: carrying the gear over is the job holding it up too.
			# At 0 a covered slinger with the gear in hand was handed back and stood there, and the
			# Riverlight L10 climb froze at "Crane's flying it in", 30 Nov critics)
			add.call("sling", st_pos.call("sling") + up + Vector3(0, 1.0, 0), 1 if climb.hook_ready() else 0, "line", "SLING IT" if climb.gear_out else "GEAR TO THE LAYDOWN")
		if climb.needs_pins() and not climb.pins_coming():
			add.call("pins", st_pos.call("pins") + up, 2 if climb.pin_sub == "wait" and climb.stage == "pin" else (1 if climb.stage in ["roll", "pin"] else 0), "line", "BOLT BAG")
		elif climb.needs_pins() and crew.crew["line"].held_kind == "pins":
			add.call("haul", st_pos.call("haul") + up, 1, "line", "SEND IT UP")
	if phase != "pour":
		return out
	var oj: Array = ops.job()
	if not oj.is_empty():
		add.call(oj[0], oj[1], oj[2], oj[3], oj[4])
	# The end hose, waiting for the hose hand
	if hose_holder == null and not crew.crew["hose"].bot:
		add.call("hose", hose_anchor() + Vector3(0, 1.6, 0), 1 if ops.primed else 0, "hose", "END HOSE")
	elif hose_holder != null and not hose_holder.bot and not hose_call and ops.primed and line.hopper > 1.0 and not ops.wants_bin():
		# A person holding the hose but not calling for concrete, with
		# concrete waiting in the hopper: the pour's waiting on them
		add.call("hose", hose_holder.global_position + Vector3(0, 2.2, 0), 1, "hose", "HOLD A")
	# The boom remote
	var bop = _boom_operator()
	if bop == null:
		add.call("boom", st_pos.call("boom") + up, 1 if line.hopper > 1.0 else 0, "boom")
	elif not bop.bot_hands() and phase == "pour" and ops.primed and not ops.busy() and not ops.wants_bin() \
			and line.hopper > 1.0 and not line.pumping and bots.hose_bot._idle_t > 3.0:
		# A person on the remote with the tip over nothing that wants concrete, and a full hopper
		# waiting: the pour's waiting on the boom (an idle one stalled the whole pour, 29 Nov)
		add.call("boom", bop.global_position + Vector3(0, 2.2, 0), 1, "boom")
	# Concrete going off unvibrated
	var poker_held := false
	for q in players:
		if q.tool == "poker":
			poker_held = true
	var risk_lv := 2 if pour.at_risk > 0.03 else (1 if pour.at_risk > 0.008 else 0)
	if phase == "pour" and (fmod(phase_t, 0.5) < get_process_delta_time() or _rough_left < 0.0):
		var wl: Vector2 = pour.work_left()
		_rough_left = wl.y
		_raw_left = wl.x
	if _raw_left > POKER_WAITING:
		# (a good patch of concrete down and nobody's poked it: an idle poker hand was called a
		# minute late, with two bays purple, 30 Nov critics)
		risk_lv = maxi(risk_lv, 1)
	if not poker_held and pour.poured > 1.5:
		add.call("poker", rig.position + poker.unit_local + Vector3(0, 1.9, 0), risk_lv, "poker")
	# A sign right over each patch that's getting close to going off raw
	var k_spot := 0
	for spot in pour.raw_spots(3, 3.5):
		var urg: float = spot[1]
		if urg < 0.45:
			continue
		var lv3 := 2 if urg > 0.75 else (1 if urg > 0.6 else 0)
		add.call("raw%d" % k_spot, pour.position + (spot[0] as Vector3) + Vector3(0, 1.3, 0), lv3, "poker", "VIBRATE HERE")
		k_spot += 1
	# Screeding
	if screed.holder == null and pour.poured > 6.0:
		var lv := 1 if pour.edge_left < pour.open_time * 0.35 else 0
		add.call("screed", rig.position + screed.rack_local + Vector3(0, 2.0, 0), lv, "screed")
	elif screed.holder != null and not screed.holder.bot_hands() and phase == "pour" and pour.poured > 6.0:
		# A person with the board and concrete piling up behind the poker that nobody's screeding
		# (or the wet edge nearly gone) is waited on, like anyone else: nudged, then covered. An idle
		# screeder stood at the hoist all pour while the slab went off, 30 Nov critics.
		if pour.edge_left < pour.open_time * 0.35 or _rough_left > SCREED_WAITING:
			add.call("screed", screed.holder.global_position + Vector3(0, 2.2, 0), 1, "screed", "SCREED")
	# The bay and the pump panel
	var t = line.needs_check()
	var hop: float = line.hopper / line.HOPPER_CAP
	if t != null:
		var tl := 2 if t["age"] > 80.0 or (t == line.bay_truck and hop < 0.2) else 1
		add.call("bay", (t["node"] as Node3D).position + Vector3(-2.0, 4.2, 0), tl, "line", "TOO OLD: SEND IT BACK" if t.get("too_old", false) else "CHECK THE DOCKET" if t["state"] == "docket" else (("TEST OR SKIP" if t.get("choice", false) else "SLUMP TEST") if not t["checked"] else "MAKE THE CALL"))
	elif line.too_old_queued() != null:
		add.call("bay", st_pos.call("bay") + up, 2, "line", "TOO OLD: SEND IT BACK")
	elif line.can_wave_in() and (line.bay_truck == null or line.staged == null and hop < 0.6):
		add.call("bay", st_pos.call("bay") + up, 1 if hop < 0.3 else 0, "line", "WAVE TRUCK IN")
	# (a pressure spike gets no sign: the gauge close-up and the red A over
	# the pump operator say it)
	if line.spike_on:
		pass
	elif line.tripped and not line.repair_pending():
		add.call("panel", st_pos.call("panel") + up, 1, "pump", "RESTART THE PUMP")
	elif line.live and line.idle_t > line.SET_TIME * 0.5 and not line.line_down():
		add.call("panel", st_pos.call("panel") + up, 2 if line.idle_t > line.SET_TIME * 0.75 else 1, "pump", "STROKE THE PUMP")
	# The line
	var lh = crew.crew["pump"]   # (the pump operator climbs up and fixes the line)
	# (unless a pumpy's said "Mine!": then it's their phone that says where the line wants them)
	var mine = trade_swap.claimed_by("repair") if trade_swap != null else null
	var fixer := "pump"
	if mine != null:
		lh = mine
		fixer = String(mine.role)
	if line.fail_i >= 0 or line.fix_i >= 0:
		var j: int = line.fix_i if line.fix_i >= 0 else line.fail_i
		var lv2 := 2 if line.burst or line.wear > 0.7 or mine != null else (1 if line.wear > 0.35 or line.job_kind != "" else 0)
		var at_joint: bool = line.joint_near(lh) == j
		if not at_joint or lv2 == 2:
			add.call("joint", line.clamps[j]["pos"] + Vector3(0.9, 0.9, 0.9), lv2, fixer, "C%d %s" % [j + 1, "BURST" if line.burst else ("BLOCKED PIPE" if line.job_kind == "block" else "CLAMP")])
	if line.blocked and not line.block_found:
		add.call("block", line.riser_at(maxf(2.0, line.riser_top * 0.5)) + Vector3(0.9, 0, 0.9), 2, fixer)
	var part: String = bots.part_needed()
	if part != "" and lh.held_kind != part and not line.part_coming(part, lh):
		add.call("spares" if part == "clamp" else "rack", st_pos.call("spares") + up, 2 if mine != null else 1, fixer)
	if line.hook["state"] == "up":
		add.call("hook", line.hook_node.global_position + Vector3(0.5, 0.6, 0.0), 0, fixer)
	return out

## Boots in wet concrete leave prints. Walking back over the screeded finish
## spoils it (points, and the screed has to come back), so the scaffold
## walkway round the slab is the way to get about. Once the concrete's gone
## off it doesn't matter. (The bots step lightly: prints are for people.)
const STRIDE := 0.4
const POKER_GRACE := 12.0   # s fresh finish is forgiven under a poker's boots
var _foot_toast_t := 0.0
var prints_n := [0, 0]     # this level: prints in the finish blamed, forgiven (autotest log)

func _footprints(p) -> void:
	_foot_toast_t = maxf(0.0, _foot_toast_t - get_process_delta_time())
	# (the hose hand goes where the hose takes them: the boom drags them about)
	# (nor the screeder with the board down: it takes their prints out behind them)
	# (nor a concreter working the bull float or the broom: they work their own marks out as they go; nor a pumpy with a shovel, wading out to a heap)
	var screeding: bool = (String(p.tool) in ["screed", "float", "broom"] and p.action_held()) or String(p.tool) == "shovel"
	# (nor a seat the leading hand's covering: he walks it like a bot does, and its prints went on the
	# idle person's card, x63 -$1,280, 30 Nov critics)
	if p.bot_hands() or phase != "pour" or p.zone != "deck" or p.busy in ["boom", "rigger", "mate", "dogman", "hose"] or screeding:
		p.set_meta("foot_at", p.position)
		return
	var last: Vector3 = p.get_meta("foot_at") if p.has_meta("foot_at") else p.position
	var step := Vector2(p.position.x - last.x, p.position.z - last.z)
	if step.length() < STRIDE:
		return
	p.set_meta("foot_at", p.position)
	var left: bool = not bool(p.get_meta("foot_l", false))
	p.set_meta("foot_l", left)
	var dir := step.normalized()
	var side := Vector2(-dir.y, dir.x) * (0.09 if left else -0.09)
	var at := _pour_local(Vector3(p.position.x + side.x, p.position.y, p.position.z + side.y))
	# (the poker's forgiven finish the screed only just put down round them:
	# working the purple, they can't always see what's been done behind)
	var grace: float = POKER_GRACE if p.role == "poker" else 0.0
	var fp: int = pour.footprint(at, atan2(dir.x, dir.y), grace)
	if fp >= 2:
		prints_n[fp - 2] += 1
	if fp == 2:
		score.award(p, -3, "Footprints in the finish")
		if _foot_toast_t <= 0.0:
			_foot_toast_t = 8.0
			hud.toast("Footprints in the finish! Use the scaffold walkway round the slab", 2.4)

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

## Is the game waiting on this person right now (their job's flagged, and
## they've a button to press)?
func waiting_on(p) -> bool:
	return not p.bot and int(urgent.get(p.role, 0)) >= 1 and phase in ["inspect", "pour", "climb", "mastclimb"] and (not p.cues.is_empty() or p.had_cues or where_to(p) != "")

## Where this person's job wants them (the hand sign's spot, on the ground
## under it), if it's within `reach` m of them across; else INF. The camera
## keeps it in the shot with them.
func _job_dest(p, reach: float) -> Vector3:
	if p.bot:
		return Vector3.INF
	var g: Array = go_to.get(p.role, [])
	if g.is_empty():
		return Vector3.INF
	var at: Vector3 = g[1]
	var floor_y := 0.0 if String(g[3]) == "ground" else at.y - 2.3
	at = Vector3(at.x, maxf(0.0, floor_y), at.z)
	var d := Vector2(at.x - p.position.x, at.z - p.position.z).length()
	if d < GO_NEAR or d > reach:
		return Vector3.INF
	return at

## For the phone: where this person's job needs them, when they're not there
## yet and have nothing to press ("Walk to the TRUCK BAY"), else "".
func where_to(p) -> String:
	# (holding something with only "put down" to press still needs telling where it goes (SEND IT UP),
	# and someone on a ladder with only "step off" which way to climb)
	var only_down: bool = p.cues.all(func(cu): return String(cu[1]) in ["put down", "step off"])
	if p.bot or not phase in ["inspect", "pour", "climb", "mastclimb"] or not only_down or p.busy != "":
		return ""
	var g: Array = go_to.get(p.role, [])
	if g.is_empty() or String(g[0]) == "":
		return ""
	var at: Vector3 = g[1]
	var ladder := "STAIRS" if LineScript.STAIRS else "LADDER"
	if p.zone == "ladder":
		# (up or down it: the stick, which the phone never said)
		var want_y: float = ladder_y(p, g)
		if absf(want_y - p.position.y) > 0.6:
			return "Stick %s the %s to %s" % ["UP" if want_y > p.position.y else "DOWN", ladder, ("the " + String(g[0])) if String(g[3]) != "riser" else String(g[0])]
		if String(g[3]) != "riser":
			return "B: step off, then the %s" % g[0]
		return ""
	# (right up to the spot, not just near it: some jobs only answer from 1.4 m, and inside the old
	# 3.5 m the phone went quiet with nothing to press)
	if Vector2(at.x - p.position.x, at.z - p.position.z).length() < GO_HERE:
		return ""
	match String(g[3]):
		"riser":
			return "Up the %s to %s" % ["STAIRS" if LineScript.STAIRS else "LADDER", g[0]]
		"ground":
			if p.zone == "deck":
				return "Down the %s to the %s" % ["STAIRS" if LineScript.STAIRS else "LADDER", g[0]]
		"deck":
			if p.zone == "ground":
				return "Up the LADDER, then the %s" % g[0]
	return "Walk to the %s" % g[0]

## The height on the ladder a person's job wants (go_to's sign): the job's rung up
## the riser or the column, else the deck or the ground to step off at.
func ladder_y(p, g: Array) -> float:
	var at: Vector3 = g[1]
	if String(g[3]) == "riser":
		return at.y - 1.0
	if String(g[3]) == "deck" and kit == "tower":
		return maxf(work_y, at.y - 2.3)   # (signs sit 2.3 m over their spot: the rigger's is up on the frame)
	return 0.0

## Dev shots of the pump area (--only=padtop,rack,...): [focus, distance, yaw, pitch]
const PUMP_AREA_SHOTS := {
	"padtop": [Vector3(18.0, 0.0, 7.5), 30.0, 0.0, 1.25],
	"padcam": [Vector3(17.0, 0.0, 7.0), 22.0, 0.55, 0.62],
	"rack": [Vector3(12.85, 1.2, 5.6), 9.0, 0.55, 0.45],
	"rackwest": [Vector3(12.0, 1.2, 5.0), 9.0, -1.2, 0.45],
	"pit": [Vector3(12.5, 0.0, 10.6), 10.0, 0.55, 0.62],
	"stile": [Vector3(13.6, 0.5, 2.6), 11.0, 0.55, 0.62],
	"knock": [Vector3(12.0, 5.0, 1.45), 20.0, 0.55, 0.3],
	"plug": [Vector3(12.0, 5.0, 1.45), 20.0, 0.55, 0.3],
	"trench": [Vector3(15.0, 0.0, 8.5), 17.0, 0.55, 0.7],
	"tankfull": [Vector3(13.0, 0.0, 10.0), 12.0, 0.55, 0.7],
	"backin": [Vector3(22.0, 0.0, 10.0), 30.0, 0.55, 0.8],
	"grab": [Vector3(13.6, 1.0, 5.0), 9.0, 0.55, 0.5],
	"grabgear": [Vector3(12.2, 1.0, 5.0), 8.0, -1.2, 0.4],
	"grabpins": [Vector3(12.2, 1.0, 5.0), 8.0, -1.2, 0.4],
	"gear": [Vector3(8.0, 1.0, 7.0), 14.0, 0.2, 0.5],
	"stepover": [Vector3(13.85, 0.8, 2.5), 10.0, 0.55, 0.55],
}

func _pump_area_shot() -> String:
	if line == null:
		return ""
	var want := func(key: String) -> bool: return key in _shot_only and not _shots_taken.has(key)
	if climb.active:
		for p in players:
			if want.call("gear") and p.held_kind == "gear" and not p.grabbing():
				return "gear"
			if want.call("grabgear") and p.held_kind == "gear" and p._grab_t > 0.2:
				return "grabgear"
			if want.call("grabpins") and p.held_kind == "pins" and p._grab_t > 0.3:
				return "grabpins"
	if phase != "pour":
		return ""
	if want.call("knock") and line.blocked and not line.block_found and line.tap_marks.size() >= 1:
		return "knock"
	if want.call("plug") and line.blocked and line.block_found and line.tap_marks.size() >= 2:
		return "plug"
	if want.call("trench") and ops.stage == "valve" and ops.hold > 0.3:
		return "trench"
	if want.call("tankfull") and ops.washed:
		return "tankfull"
	for t in line.trucks:
		if want.call("backin") and t["state"] == "back" and float(t["t"]) > line.SPOT_LEN * 0.5 and line.bay_truck != null and line.bay_truck != t:
			return "backin"
	for p in players:
		if want.call("grab") and p._grab_t > 0.05:
			return "grab"
		if want.call("stepover") and p.step_over > 0.4:
			return "stepover"
	if line.bay_truck == null or _filled_ratio() < 0.12:
		return ""
	for key in ["padtop", "padcam", "rack", "rackwest", "pit", "stile"]:
		if want.call(key):
			return key
	return ""

## A hand sign's place, in the words on the station there (TRUCK BAY, PUMP
## PANEL, END HOSE), and where it is: "ground", "deck" or "riser".
func _place_name(j: Dictionary) -> Array:
	var key: String = j["key"]
	if key.begins_with("ops_"):
		match String(ops.STEPS.get(key.substr(4), ["", "", "", ""])[2]):
			"panel": key = "panel"
			"valve": key = "panel"
			"bin": return ["BIN", "deck"]
			"hose": return ["END HOSE", "deck"]
	if key in ["joint", "block"]:
		return [String(j.get("text", "the riser")), "riser"]
	if key == "bay":
		return ["TRUCK BAY", "ground"]
	if key.begins_with("raw"):
		return ["purple concrete", "deck"]
	var where := "ground" if GROUND_STATIONS.has(key) else "deck"
	if stations.has(key):
		return [(stations[key]["label"] as Label3D).text, where]
	return [String(j.get("text", signs.NAMES.get(key, ""))), where]

## 0 nothing, 1 it's their turn, 2 a crewmate's called out, 3 the leading
## hand's doing this step for them.
func nudge_level(p) -> int:
	if p.bot or CabSeat.holder(self) == p:
		return 0
	if p.covering:
		return 3
	if not waiting_on(p):
		return 0
	return 2 if p.idle_in >= NUDGE_CALL else 1

func _cover(p, delta: float) -> void:
	if p.bot or p.autoplay:
		return   # (a `--play` test seat is a person at work: never nudged or covered)
	if phase == "climb" and CabSeat.holder(self) == p:
		# (in Riverlight's crane cab: a trade-mate works their chibi for as long as they're up there)
		p.idle_in = 0.0
		p.lost_t = 0.0
		if not p.covering:
			p.covering = true
			p.cover_firm = true
		return
	if phase == "mastclimb" and mast != null and mast.get("cab") == p:
		# (up in the crane cab: their own job's a trade-mate bot's, nobody covers them)
		p.idle_in = 0.0
		p.lost_t = 0.0
		if p.covering:
			p.uncover()
			lead_hand.stop(p, true)
		return
	if p.covering:
		covered_t[p.role] = float(covered_t.get(p.role, 0.0)) + delta
	_lost_check(p, delta)
	if p.raw_active() and (not p.cover_firm or firm_cover_done(p)):
		p.idle_in = 0.0
		p.set_meta("called", false)
		if p.covering:
			p.uncover()
			lead_hand.stop(p, true)
			hud.toast("P%d's back on the %s" % [p.index, ClimbHats.job_name(p.role).to_lower()], 1.4)
		return
	if not p.raw_active():
		p.idle_in += delta
	# (their job's flagged, whether or not they're near enough to see its
	# button: someone stood at the wrong end of the site still holds it up)
	var waiting: bool = waiting_on(p) or (int(urgent.get(p.role, 0)) >= 1 and phase in ["inspect", "pour", "climb", "mastclimb"])
	if p.covering and p.role == "pump" and phase == "pour" and (line.repair_pending() or line.tripped or p.zone == "ladder"):
		waiting = true   # (he sees a repair through, start to finish, and back down off the riser: a pump op
		# handed back up the ladder had no prompt while the line ran and the next spike hit, 30 Nov critics)
	if p.covering and climb.active and (p.busy in ["rigger", "dogman"] or climb.dog_bot == p):
		waiting = true   # (and a climb's rigging or dogging, till it's done)
	if p.covering and p.role == "hose" and phase == "pour" and hose_holder == p:
		waiting = true   # (once he's on the hose he stays on it till they're back)
	if p.covering and p.role == "boom" and phase == "pour" and p.busy == "boom" and ops.primed:
		waiting = true   # (and once he's on the boom, the same: the pour goes nowhere without it)
	if p.covering and p.role == "poker" and phase == "pour" and p.tool == "poker":
		waiting = true   # (the poker the same: handed back with it in hand, the purple built up again)
	if p.covering and p.role == "screed" and phase == "pour" and screed.holder == p:
		waiting = true   # (and the screed board: he keeps it going till they press something)
	if p.covering:
		# (and a step that's flagged again a moment later is the same job)
		p.cover_gap = 0.0 if waiting else p.cover_gap + delta
		waiting = waiting or p.cover_gap < 3.0
	if p.covering and not waiting:
		# That step's done: the job's theirs again
		p.uncover()
		p.set_meta("called", false)
		lead_hand.stop(p, false)
		hud.toast("%s's done that one. P%d's still on the %s." % [lead_hand.lh_name(), p.index, ClimbHats.job_name(p.role).to_lower()], 2.0)
		return
	if not waiting:
		p.set_meta("called", false)
		p.idle_in = minf(p.idle_in, 2.0)
		return
	if p.covering:
		return
	if p.idle_in > NUDGE_CALL and not bool(p.get_meta("called", false)) and not autotest_human(p):
		p.set_meta("called", true)
		slipped(p, 0.04)
		_call_out(p)
	if tutorial and not autotest:
		# (John, 29 Nov: nobody does a learner's step for them in the tutorial. The nudges stay.
		# A test run's `--human` person is idle by design, so there it's still covered, or it stalls)
		return
	if p.idle_in > COVER_AFTER and not autotest_human(p):
		_start_cover(p, false)
	elif p.lost_t > COVER_LOST and not autotest_human(p):
		# Busy, but not at the job: lost. He covers this one whatever
		# they're pressing, and their chibi goes where it's needed
		_start_cover(p, true)

func _start_cover(p, firm: bool) -> void:
	if autotest:
		print("[autotest]   %s covers P%d (%s)%s" % [lead_hand.lh_name(), p.index, p.role, " (lost)" if firm else ""])
	p.covering = true
	slipped(p, 0.08)
	p.cover_firm = firm
	if run_stats != null:
		run_stats.covered()
	p.lost_t = 0.0
	lead_hand.start(p)
	var lh: String = lead_hand.lh_name()
	hud.lead_name = lh
	if firm:
		hud.toast("%s's covering P%d: watch where your chibi goes, that's the job." % [lh, p.index], 3.0)
	else:
		hud.toast("%s's covering P%d. Press anything to take it back." % [lh, p.index], 3.0)

## A "lost" cover (firm: he walks their chibi to the job whatever they press) is done once their
## chibi's at the job: then a press takes it straight back. It used to last the whole step, so a
## person working away watched the foreman keep their seat (John, 2 Dec).
func firm_cover_done(p) -> bool:
	if not p.covering or not p.cover_firm or CabSeat.holder(self) == p:
		return false
	for j in _jobs_now:
		if j["role"] != p.role or int(j["level"]) < 1:
			continue
		var at: Vector3 = j["pos"]
		if Vector2(at.x - p.global_position.x, at.z - p.global_position.z).length() <= LOST_FAR:
			return true
	return false

## Seconds a job's been waiting on someone who's pressing things but isn't
## at it (wandering, or at the wrong station). The poker's patches and a
## spike (which follows them about) don't count: those are on them wherever
## they are.
const COVER_LOST := 40.0
var _jobs_now: Array = []   # this frame's jobs (_update_signs)
const SCREED_WAITING := 0.08   # share of the slab vibrated and waiting on the board that flags the screeder
var _rough_left := -1.0        # pour.work_left().y, twice a second
var _raw_left := 0.0           # pour.work_left().x, the same
const POKER_WAITING := 0.06    # share of the slab down and not poked that flags the poker
const LOST_FAR := 6.0       # m from the job that counts as not at it
func _lost_check(p, delta: float) -> void:
	if p.covering or phase not in ["pour", "climb"]:
		p.lost_t = 0.0
		return
	var far := false
	for j in _jobs_now:
		if j["role"] != p.role or int(j["level"]) < 1 or String(j["key"]).begins_with("raw") or j["key"] == "panel" and line.spike_on:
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
	for q in players:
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
	hud.toast(toast_text, 2.0)
	haptic(p, UI.BUZZ["turn"])

## `--human=<job>` with `--nocover` keeps a test's idle person idle.
func autotest_human(_p) -> bool:
	return autotest and OS.get_cmdline_user_args().has("--nocover")

const BOOM_SPEED := 4.5     # m/s at full stick (it was 7 with a lag: too quick to aim)
const BOOM_DEAD := 0.14     # stick dead zone
const BOOM_POUR_K := 0.7    # slower while pumping, for placing
const BOOM_LEAD := 1.15     # m the aim can run ahead of the hose (it follows at 4/s)
const BOOM_RUSH_AFTER := 1.0  # s of full stick before the boom starts to wind up
const BOOM_RUSH_T := 1.5      # s more to reach full rush
const BOOM_RUSH_K := 2.0      # full rush: twice the speed
const BOOM_CREEP := 0.03      # a phone's stick with no SPEED bar: a creep (fraction of top speed)
const WHIP_FROM := 5.2        # m/s of the boom tip where the hose starts to whip
const WHIP_FULL := 3.0        # m/s more to a full whip
var _boom_hold_t := 0.0
var _whip := 0.0              # 0..1: how hard the end hose is whipping about
var _whip_prev := Vector3.ZERO
var _lump_t := 0.0

## The boom stick, mapped onto the slab: left and right run along the slab's
## edge that reads left to right on screen, up and down from its far edge to
## its near one, whichever way the camera's turned.
func _pad_dir(v: Vector2) -> Vector3:
	var r := Vector3(1, 0, 0).rotated(Vector3.UP, cam_yaw)    # screen right, on the ground
	var d := Vector3(0, 0, 1).rotated(Vector3.UP, cam_yaw)    # screen down
	var right := Vector3(signf(r.x), 0, 0) if absf(r.x) >= absf(r.z) else Vector3(0, 0, signf(r.z))
	var down := Vector3(0, 0, signf(d.z)) if absf(r.x) >= absf(r.z) else Vector3(signf(d.x), 0, 0)
	return (right * v.x + down * v.y).normalized()

## The end hose whipping about when the boom's flung round too fast: lumps of
## concrete fly off it across the slab, and whoever's on the end gets swung
## off their feet (they hang on).
func _update_whip(delta: float) -> void:
	var v := tip_pos - _whip_prev
	v.y = 0.0
	_whip_prev = tip_pos
	var spd := v.length() / maxf(delta, 0.0001)
	# (only a person flings it round like that: the bots keep it steady)
	var person := false
	for q in players:
		if q.busy == "boom" and not q.bot_hands():
			person = true
	var want := clampf((spd - WHIP_FROM) / WHIP_FULL, 0.0, 1.0) if phase == "pour" and person else 0.0
	_whip = move_toward(_whip, want, delta * (3.0 if want > _whip else 1.2))
	var h = hose_holder
	if h != null and is_instance_valid(h) and h.busy == "hose" and _whip > 0.02:
		# A pendulum off the end of the hose, legs and arms going everywhere
		var sw := sin(phase_t * 5.5)
		h.model.position.y = 1.3 * _whip * absf(sw)
		h.model.rotation.z = 0.8 * _whip * sw
		var fl := sin(phase_t * 17.0) * _whip
		h.pose_arms(Vector3(-2.6 + 0.8 * fl, 0, -0.6 - 0.5 * fl), Vector3(-2.6 - 0.8 * fl, 0, 0.6 - 0.5 * fl))
		h.model.get_node("LegL").rotation.x = 1.1 * fl
		h.model.get_node("LegR").rotation.x = -1.1 * fl
		if _whip > 0.6 and fmod(phase_t, 1.6) < delta:
			h.bark(["Whoa!", "Easy!", "Aaagh!"][randi() % 3], 0.8)
	elif h != null and is_instance_valid(h):
		h.model.position.y = move_toward(h.model.position.y, 0.0, delta * 4.0)
		h.model.rotation.z = move_toward(h.model.rotation.z, 0.0, delta * 4.0)

var ops                         # the start-up and the washout (ops.gd)
var hose_holder = null          # the hose hand on the end hose, if anyone
var hose_call := false          # the hose hand's calling for concrete (holding A)
var _hose_segs: Array = []      # the end hose drawn to the hose hand's hands
const BOOT_SINK := 0.06         # m the crew's boots sink into the wet concrete
const HOSE_REACH := 2.0         # m the end hose reaches from under the boom tip
const HOSE_QUIET := 6.0         # s without a call before a bot boom carries on regardless
var _hose_quiet_t := 0.0
# The hose hand shouts "Pump it!" / "Stop!" only for a real start or stop: a
# quick dab to top up a gap stays quiet, and they don't shout twice in a row
const HOSE_BARK_GAP := 4.0      # s between shouts
const HOSE_BARK_RUN := 1.5      # s on (or off) before a change is worth a shout
var _hose_bark_t := 0.0         # time since the last shout
var _hose_state_t := 0.0        # time the call's been in its current state
const HOSE_WALK_K := 0.55       # walking with the hose: slow and steady

## Where the concrete comes out: the hose hand's hands on the end hose, or the
## hose hanging off the boom tip when nobody's on it.
func discharge() -> Vector3:
	if hose_holder != null and is_instance_valid(hose_holder) and hose_holder.busy == "hose":
		# The nozzle, just past the front hand, tipped down at the slab
		var f := Vector3(sin(hose_holder.model.rotation.y), 0, cos(hose_holder.model.rotation.y))
		return _hose_grip(hose_holder)[1] + f * 0.3 + Vector3(0, -0.12, 0)
	return hose_end.global_position

## Where the hose hand's hands are on the hose: [back hand, front hand].
func _hose_grip(h) -> Array:
	var back: Vector3 = h.hand_r.global_position
	var front: Vector3 = h.hand_l.global_position
	return [back, front]

## The point on the deck right under the boom tip (where the end hose hangs).
func hose_anchor() -> Vector3:
	var h := hose_end.global_position
	return Vector3(h.x, work_y, h.z)

func take_hose(p) -> void:
	hose_holder = p
	p.busy = "hose"
	p.bounce()
	sfx.hit("tink")
	(tip.get_node("Hose") as Node3D).visible = false

func drop_hose() -> void:
	if hose_holder != null and is_instance_valid(hose_holder):
		hose_holder.model.position.y = 0.0
		hose_holder.model.rotation.z = 0.0
	if hose_holder != null and is_instance_valid(hose_holder) and hose_holder.busy == "hose":
		hose_holder.busy = ""
	hose_holder = null
	hose_call = false
	if tip and tip.get_node_or_null("Hose"):
		(tip.get_node("Hose") as Node3D).visible = true
	for s in _hose_segs:
		(s as Node3D).visible = false

## True when the hose hand on the end hose is the one turning the pump on and off.
func pipe_calls() -> bool:
	if hose_holder == null or not ops.primed or ops.busy():
		return false
	var person: bool = not hose_holder.bot_hands()
	return not (person and _hose_quiet_t >= HOSE_QUIET)

## The hose hand on the end hose: walk it where it's wanted (slowly, on a
## leash from the boom tip), hold A to call the pump on, B to let go.
func _hose_work(p, delta: float) -> void:
	if phase != "pour" or p.leave_pressed():
		drop_hose()
		return
	# The end hose only reaches so far from under the boom tip: past that,
	# the boom drags you along
	var a := hose_anchor()
	var off := Vector2(p.position.x - a.x, p.position.z - a.z)
	if off.length() > HOSE_REACH:
		off = off.normalized() * HOSE_REACH
		p.position.x = a.x + off.x
		p.position.z = a.z + off.y
	# Both hands on the hose, in front at the middle: the back hand low, the
	# front one reaching out along it (the hose is drawn through them)
	var sway := 0.04 * sin(phase_t * 3.0)
	p.pose_arms(Vector3(-1.25 + sway, 0, 0.85), Vector3(-0.75 - sway, 0, -0.85))
	if ops.radio(p):
		hose_call = false
		return
	if ops.role() == "hose":
		hose_call = false
		return
	if not ops.primed or ops.busy():
		hose_call = false
		p.say("")
		return
	var was := hose_call
	hose_call = p.action_held()
	# A clamp weeping or a pipe blocked: the button itself tells you to stop
	if line.swap_due() or line.blocked or line.line_down():
		# (they said "Mine!" on the repair: off the hose and up to it)
		if not hose_call and trade_swap != null and trade_swap.claimed_by("repair") == p:
			p.cue("leave", "Mine! leave the hose, go fix the line", -1.0, true)
		else:
			p.cue("action", "STOP: let go!" if hose_call else "line trouble: hold off", -1.0, hose_call, Vector2(-1, -1), hose_call)
	else:
		p.cue("action", "hold: pump on" if not hose_call else "pumping · let go: off", 1.0 if hose_call else -1.0, _hose_quiet_t > HOSE_QUIET * 0.5)
		# Gold: you're on the spot where the concrete's wanted
		p.gold(not p.bot and pour.good_pour_spot(_pour_local(discharge())))
	_hose_bark_t += delta
	if hose_call != was:
		var held := _hose_state_t
		_hose_state_t = 0.0
		if held >= HOSE_BARK_RUN and _hose_bark_t >= HOSE_BARK_GAP:
			_hose_bark_t = 0.0
			p.bark("Pump it!" if hose_call else "Stop!", 0.9 if hose_call else 0.7)
	else:
		_hose_state_t += delta

## The end hose drawn as a sagging run from the boom tip to the hose hand's hands.
func _draw_hose() -> void:
	if hose_holder == null:
		return
	if _hose_segs.is_empty():
		for i in 10:
			var seg := F.cylinder(0.16, 1.0, F.mat("hose"), Vector3.ZERO, 8)
			add_child(seg)
			_hose_segs.append(seg)
	# (the stiff length hanging off the tip is the same hose with nobody on it: never both at once,
	# even when the boom's been rebuilt or put back on its column since the hose was picked up)
	var hang: Node3D = tip.get_node_or_null("Hose")
	if hang != null and hang.visible:
		hang.visible = false
	var a: Vector3 = tip.global_position
	# (the run ends in the back hand; the last two pieces go through the
	# front hand and out to the nozzle)
	var grip := _hose_grip(hose_holder)
	var b: Vector3 = grip[0]
	var mid := (a + b) * 0.5 + Vector3(0, -0.8, 0)
	# (whipping: the belly of the hose thrashes about)
	mid += Vector3(sin(phase_t * 9.0), 0.4 * cos(phase_t * 7.0), cos(phase_t * 8.0)) * 1.3 * _whip
	var prev := a
	var run := _hose_segs.size() - 2
	for i in _hose_segs.size():
		var q: Vector3
		if i < run:
			var u := float(i + 1) / run
			q = a.lerp(mid, u).lerp(mid.lerp(b, u), u)
		else:
			q = grip[1] if i == run else discharge()
		var seg: MeshInstance3D = _hose_segs[i]
		seg.visible = true
		var d := q - prev
		var ln := d.length()
		if ln > 0.01:
			var dir := d / ln
			var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
			seg.transform = Transform3D(Basis.looking_at(dir, up) * Basis(Vector3.RIGHT, -PI * 0.5), (prev + q) * 0.5)
			seg.scale = Vector3(1, ln + 0.05, 1)
		prev = q

var _advice_t := 0.0             # how long the output advice has been showing
var _output_paid_at := -99.0     # pour clock at the last "good call" payout

## Screen-space tidy-up of the floating labels, so nothing prints over
## anything else: the hand signs win, people's name tags step up out of each
## other's way, and station and truck labels give way (they come back when
## there's room).
func _declutter_labels() -> void:
	if camera == null or not is_inside_tree():
		return
	var items: Array = []   # [Label3D, priority, "fixed"/"nudge"/"hide"]
	if signs:
		for k in signs._signs:
			var e: Dictionary = signs._signs[k]
			if (e["root"] as Node3D).visible:
				items.append([e["cap"], 100, "fixed"])
	for p in players:
		if p.tag and p.tag.visible:
			p.tag.offset.y = 0.0
			items.append([p.tag, 80 if not p.bot else 70, "nudge"])
		if p.prompt:
			p.prompt.visible = true   # (back again whenever there's room)
			if p.prompt.text != "":
				items.append([p.prompt, 60, "hide"])
	for key in stations:
		var l: Label3D = stations[key]["label"]
		if l.visible and l.is_inside_tree() and (stations[key]["node"] as Node3D).visible:
			items.append([l, 50, "hide"])
	if line:
		for t in line.trucks:
			var dl: Label3D = (t["node"] as Node3D).get_node_or_null("Docket")
			if dl:
				dl.visible = true
				if dl.text != "":
					items.append([dl, 40, "hide"])
	# The quick "Good load" pop-ups say what just happened: they win over
	# the docket and the station names
	for pl in _pops:
		if pl.visible:
			pl.offset.y = 0.0
			items.append([pl, 85, "nudge"])
	items.sort_custom(func(a, b): return a[1] > b[1])
	var placed: Array = []
	for it in items:
		var l: Label3D = it[0]
		# (behind whichever camera shows it: _label_rect checks the right one)
		var r := _label_rect(l)
		if r.size.x <= 0.0:
			continue
		if it[2] == "fixed":
			# (a hand sign is its caption plus the hand and icon above it)
			r = Rect2(r.position.x, r.position.y - r.size.y * 2.8, r.size.x, r.size.y * 3.8)
		if _hits(r, placed):
			if it[2] == "hide":
				l.visible = false
			elif it[2] == "nudge":
				# Step a name tag up a line or two (or down, if up would put it
				# behind the HUD along the top), whichever's clear first
				var r0 := r
				var done := false
				for dir in [1.0, -1.0]:
					for k in range(1, 3):
						var rr := Rect2(r0.position - Vector2(0, r0.size.y * 1.05 * k * dir), r0.size)
						if rr.position.y < 110.0 or _hits(rr, placed):
							continue
						l.offset.y = l.font_size * 1.05 * k * dir
						r = rr
						done = true
						break
					if done:
						break
		if l.visible:
			placed.append(r)

func _hits(r: Rect2, placed: Array) -> bool:
	for q in placed:
		if r.intersects(q):
			return true
	return false

## Roughly where a floating label lands on screen (in the street band, when
## it's open and the label's down on the street).
func _label_rect(l: Label3D) -> Rect2:
	var at := l.global_position
	var cam: Camera3D = camera
	var dy := 0.0
	var ky := 1.0
	var kx := 1.0
	# (which view it's in goes by what it hangs over, not the label's own height: a truck's docket
	# floats 4 m up, over the deck on the low floors, so two dockets piled up in the street band)
	var par := l.get_parent()
	var base: Vector3 = (par as Node3D).global_position if par is Node3D and par != self else at
	if _split > 0.5 and band_cam and _street_label(base):
		cam = band_cam
		var vs: Vector2 = get_viewport().get_visible_rect().size
		var bv := Vector2(band_view.size)
		dy = vs.y - _band_h
		kx = vs.x / maxf(1.0, bv.x)
		ky = _band_h / maxf(1.0, bv.y)
	if cam.is_position_behind(at):
		return Rect2()
	var c := cam.unproject_position(at)
	var hw := l.font_size * l.pixel_size * l.global_transform.basis.get_scale().y
	var up := cam.global_transform.basis.y * hw
	var h := absf(cam.unproject_position(at + up).y - c.y) * ky
	c = Vector2(c.x * kx, c.y * ky + dy)
	if h < 1.0:
		return Rect2()
	# (a docket's two lines: as wide as the longer, as tall as both)
	var lines := l.text.split("\n")
	var longest := 1
	for ln in lines:
		longest = maxi(longest, ln.length())
	var w := h * 0.56 * float(longest)
	h *= lines.size()
	c.y -= l.offset.y / maxf(l.font_size, 1.0) * h / lines.size()
	return Rect2(c.x - w * 0.5, c.y - h * 0.5, w, h)

## A label down on the street (the truck bay, the pump), which the street
## band shows when the screen's split, rather than the deck view. (On the low
## floors the deck's barely above the street: it's how far out from the slab
## it is that tells them apart.)
func _street_label(at: Vector3) -> bool:
	if at.y < work_y * 0.5 + 1.0:
		return true
	return at.y < work_y - 1.0 and Vector2(at.x - SC.x, at.z - SC.z).length() > 17.0

var _sign_count := 0
var _full_at := -1.0   # pour clock when the last of the concrete went in
var _fin_best := 9.0   # least work left seen while finishing
var _fin_t := 0.0      # how long it's gone without getting smaller
const FINISH_STALL := 12.0   # s with no progress before the concreters finish it by hand
const FINISH_MAX := 45.0     # s after the last load, at the very most
const FINISH_STALL_PERSON := 25.0   # (a person screeding: more time to get to the last bits)
const FINISH_MAX_PERSON := 150.0
var _sign_red := false
var _sign_focus := Vector3.ZERO

func _update_signs(delta: float) -> void:
	var jobs := _jobs()
	_jobs_now = jobs
	urgent = {}
	go_to = {}
	_sign_count = jobs.size()
	_sign_red = false
	for j in jobs:
		urgent[j["role"]] = maxi(int(urgent.get(j["role"], 0)), int(j["level"]))
		var g: Array = go_to.get(j["role"], [])
		if g.is_empty() or int(j["level"]) > int(g[2]):
			var pl := _place_name(j)
			go_to[j["role"]] = [pl[0], j["pos"], int(j["level"]), pl[1]]
		if int(j["level"]) >= 1:
			if not _sign_red:
				_sign_focus = j["pos"]
			_sign_red = true
	# (the hand signs over the jobs are off, John 1 Nov: the button cues, the
	# phone tickets and the crew bar say where the work is. The job list
	# still steers the bots, the cover and the tickets)
	signs.show_jobs([], delta)

func _update_stations() -> void:
	var needed: Array = climb.needed()
	if phase == "pour":
		if _boom_operator() == null:
			needed.append("boom")
		if line.fail_i >= 0 or line.fix_i >= 0 or line.blocked:
			needed.append("ladder")
			needed.append("ladder_g")
		var step: String = line._step_name()
		if step == "kit" or (line.fail_i >= 0 and line.job_kind == ""):
			needed.append("spares")
		if step == "pipe" or (line.blocked and line.block_found and step in ["", "open", "lower"]):
			needed.append("spares")
		if line.bay_truck == null and line._next_queued() != null or line.bay_truck != null and line.bay_truck["state"] in ["bay", "check", "docket"]:
			needed.append("bay")
		if pour.at_risk > 0.01:
			needed.append("poker")
	if phase == "setup":
		for i in 4:
			needed.append("rig%d" % i)
	if climb.needs_sling():
		needed.append("sling")
	if climb.needs_pins():
		needed.append("pins" if not climb.pins_coming() else "haul")
	if climb.needs_gear():
		needed.append("pins")
	# The poker pick-up spot follows its drive unit around the deck
	(stations["poker"]["node"] as Node3D).position = poker.station_local() + Vector3(0, 0, 0)
	(stations["screed"]["node"] as Node3D).position = screed.station_local()
	# The end hose hangs under the boom tip, wherever it is
	var ha := hose_anchor() - rig.position
	(stations["hose"]["node"] as Node3D).position = Vector3(ha.x, 0, ha.z)
	# The tag lines are picked up where their ends hang, which moves with the load
	if climb.active:
		for n in 2:
			var ts: Vector3 = climb.tag_spot(n) - rig.position
			(stations[climb.TAG_KEYS[n]]["node"] as Node3D).position = Vector3(ts.x, 0, ts.z)
	if ops.wants_bin():
		needed.append("bin")
	if ops.stage == "valve":
		needed.append("panel")
	if phase == "pour" and hose_holder == null:
		needed.append("hose")
	var pulse := 1.0 + 0.18 * sin(phase_t * 6.0)
	var hs := humans()   # (once, not once per station)
	for key in stations:
		var st: Dictionary = stations[key]
		var n: Node3D = st["node"]
		n.visible = _station_visible(key)
		var ring: MeshInstance3D = st["ring"]
		var m: StandardMaterial3D = st["mat"]
		var col: Color = st["color"]
		if key.begins_with("ladder") and (line.fail_i >= 0 or line.burst):
			col = Color("ff4d4d")
		var on: bool = key in needed
		# The station's name only shows when it's wanted or someone's close
		# by: the hand signs say where the work is, so the site stays clean
		var near := false
		for h in hs:
			if h.zone == st["zone"] and Vector2(h.global_position.x - n.global_position.x, h.global_position.z - n.global_position.z).length() < 5.0:
				near = true
		(st["label"] as Node3D).visible = n.visible and (on or near)
		ring.scale = Vector3.ONE * (pulse if on else 1.0)
		# A spot right under the camera (the deck view zooms in on the bin for
		# the start-up, with the poker's spot beside it) fades out rather than
		# filling the screen; and the poker's spot is off till there's
		# concrete to vibrate
		var fade := clampf((camera.global_position.distance_to(ring.global_position) - 4.0) / 6.0, 0.0, 1.0)
		if key == "poker" and phase == "pour" and ops.busy():
			fade = 0.0
		ring.visible = fade > 0.01
		# (only when it changes: each set is a call into the renderer)
		var c := Color(col, (0.9 if on else 0.4) * fade)
		if m.albedo_color != c:
			m.albedo_color = c
		var xm: StandardMaterial3D = st["xmat"]
		var xc := Color(col, (0.35 if on else 0.15) * fade)
		if xm.albedo_color != xc:
			xm.albedo_color = xc
	# The same for the plant's own name tags and readings, now the kit round
	# the screen carries them: there for whoever's standing at it, or when
	# it's the thing that needs someone
	if hud.assembly_on:
		ops.tank_label.visible = ops.tank.visible and (ops.stage == "valve" or ops.wants_bin() or _human_near(ops.tank_label.global_position, 6.0, hs))
		line.gauge_label.visible = not phase in ["changeover", "climb", "mastclimb"] and (line.spike_on or line.spike_warn or line.tripped or _human_near(line.gauge_label.global_position, 7.0, hs))

func _human_near(at: Vector3, r: float, hs: Array) -> bool:
	for h in hs:
		if Vector2(h.global_position.x - at.x, h.global_position.z - at.z).length() < r:
			return true
	return false

func _update_npcs(delta: float) -> void:
	var on := phase == "pour"
	# The crew's own concreters stand by between pours; on the pour the poker
	# hand does all the vibrating
	var helpers := 0   # (the poker hand does all of it now, person or bot)
	for i in npcs.size():
		var n := npcs[i]
		n.visible = (on and i < helpers) or phase in ["columns", "deck", "inspect", "screed"]
		if not n.visible:
			poker.npc_idle(n)
			continue
		if not on:
			# (standing by at the Ann St edge of the deck; on Spire that edge is further back)
			n.position = Vector3(-4.0 + i * 3.0, work_y, SpireSite.front_z(-4.0 + i * 3.0) - 2.5 if spire else 3.5)
			poker.npc_idle(n)
			continue
		var goal: Vector3 = n.get_meta("goal")
		var local := _pour_local(n.position)
		local.y = 0.0
		var working: bool = n.get_meta("working", false)
		if not working and (goal.x == INF or local.distance_to(goal) < 0.3 or fmod(phase_t + i, 1.0) < delta):
			var g: Vector3 = pour.needs_vibrating(local + Vector3(i * 2.0 - 1.0, 0, 0))
			if g.x != INF:
				goal = g
				n.set_meta("goal", goal)
		var target: Vector3 = pour.position + goal
		target.y = work_y
		if goal.x == INF:
			target = Vector3(-6.0 + i * 2.0, work_y, -5.0)
		var d := target - n.position
		d.y = 0.0
		var moving: bool = d.length() > 0.35 and not working
		if moving:
			n.position += d.normalized() * minf(d.length(), 3.0 * delta)
			n.rotation.y = atan2(d.x, d.z)
		n.position.y = work_y
		n.get_node("LegL").rotation.x = sin(phase_t * 8.0 + i) * (0.5 if moving else 0.0)
		n.get_node("LegR").rotation.x = -sin(phase_t * 8.0 + i) * (0.5 if moving else 0.0)
		if _dbg and fmod(phase_t, 3.0) < delta:
			print("[dbg] npc%d pos=%s goal=%s moving=%s working=%s st=%s raw=%d h=%.2f" % [i, str(local), str(goal), moving, working, poker._state(n)["state"], pour.raw_count(local, 1.2), pour.height_at(local)])
		if not moving and goal.x != INF:
			var busy_now: bool = poker.npc_work(n, local, delta)
			n.set_meta("working", busy_now)
		else:
			n.set_meta("working", false)
	if call_t > 0.0:
		call_t -= delta
		call_marker.visible = call_t > 0.0 and phase == "pour"
		if Vector2(tip_pos.x - call_marker.position.x, tip_pos.z - call_marker.position.z).length() < 1.2:
			call_t = 0.0
			call_marker.visible = false

## Where a close-up view should look for this player's hands, or INF.
## Dev: which slump test screenshot this moment makes, if any.
func _slump_shot(st: Dictionary) -> String:
	for k in ["slump", "slumplift", "slumptape"]:
		if _shots_taken.has(k) or (not _shot_only.is_empty() and not (k in _shot_only)):
			continue
		if k == "slump" and st.get("draw", "") == "rod" and int(st["layer"]) == 1 and float(st["rods"]) > 12.0:
			return k
		if k == "slumplift" and st["step"] == "lift" and float(st["lift"]) > 0.6:
			return k
		if k == "slumptape" and st["step"] == "measure" and float(st["tape"]) > 0.07:
			return k
	return ""

## The truck this person's slump-testing (or deciding on), or null.
func _slump_of(p):
	if p == null or line == null or phase != "pour":
		return null
	var t = line.needs_check()
	# (a load that's over 90 minutes isn't tested: no slump steps for it)
	if t != null and t.get("tester") == p and line.work_focus(p).x != INF and not t.get("too_old", false):
		return t
	return null

func work_focus(p) -> Vector3:
	if line == null:
		return Vector3.INF
	var f: Vector3 = line.work_focus(p)
	if f.x != INF:
		return f
	return climb.work_focus(p)

# ------------------------------------------------------------------ boom

## The parked boom: swung to face away from the crane's path (north of the
## tower), its first arm stood up steep, the second folded back down tight
## along it.
const PARK_YAW := PI * 0.5
const PARK_A1 := 1.15        # rad (about 66 degrees)
const PARK_A2 := -(PI - 0.1)
var _park_s := 0.0
var _park_f := 0.0

# ------------------------------------------------------------------ Spire: the jump form is solid
# The boom's head stands over the jump form on its mast, and the arms come out over the form's top
# edge and down to the deck. Neither arm, nor the tip, may pass through the form: the tip can only
# come in so close, and the hose hand takes the end hose in under the form's edge from there.
const RIG_PAD := 0.45          # m the arms keep off the form (they're 0.3 m thick)
var _rig_hit_t := 0.0

## The helpers below take the boom's head (world, the slewing ring) and its two arm lengths, so the
## other crew's boom (spire_b.gd) can use them too.

## Where the form is along `dir` from the head (m, on plan): [near, far] edges of the run of it the ray
## crosses, near 0 when the head stands inside it (a mast in the core), or [] when the ray misses it.
func rig_span(hd: Vector3, dir: Vector2) -> Array:
	var hp := Vector2(hd.x, hd.z)
	var ring: PackedVector2Array = SpireSite.poly("rig")
	var near := INF
	var far := -1.0
	for da in [-0.07, 0.0, 0.07]:
		var dd: Vector2 = dir.rotated(da)
		for i in ring.size():
			var hit = Geometry2D.segment_intersects_segment(hp, hp + dd * 60.0, ring[i], ring[(i + 1) % ring.size()])
			if hit != null:
				far = maxf(far, hp.distance_to(hit))
				near = minf(near, hp.distance_to(hit))
	if far < 0.0:
		return []
	if Geometry2D.is_point_in_polygon(hp, ring):
		near = 0.0
	return [near, far]

## How far out from the head (m, on plan) the form's far edge is, looking along `dir`.
func rig_edge(hd: Vector3, dir: Vector2) -> float:
	var sp := rig_span(hd, dir)
	return (float(sp[1]) if not sp.is_empty() else 0.0) + RIG_PAD

## With the tip `d` m out from the head, do both arms clear the form (it runs from `r0` to `r` m out)?
func rig_arms_clear(hd: Vector3, la: float, lb: float, d: float, r: float, r0 := 0.6) -> bool:
	if d < r:
		return false
	var hy := hd.y + SHOULDER
	var rig: Node3D = _spire_core["rig"]
	var top := rig.global_position.y + rig.scale.y + RIG_PAD - hy     # (the form's top, from the shoulder)
	var ty := deck_top() + 1.3 + HOSE - hy
	if zboom != null:
		# (Spire's booms, ours and the other crew's, are the four-arm one: its own shape decides)
		return zboom.clears(d, ty, r0, r, top)
	var dist := clampf(sqrt(d * d + ty * ty), 1.0, la + lb - 0.05)
	var phi := atan2(ty, d)
	var a := acos(clampf((la * la + dist * dist - lb * lb) / (2.0 * la * dist), -1.0, 1.0))
	var el := Vector2(cos(phi + a), sin(phi + a)) * la
	var tp := Vector2(d, ty)
	for i in 13:
		var f := i / 12.0
		var q1 := el * f
		var q2 := el.lerp(tp, f)
		if (q1.x > r0 and q1.x < r and q1.y < top) or (q2.x > r0 and q2.x < r and q2.y < top):
			return false
	return true

## The nearest the tip may come to the head along `dir` (m, on plan), past the form.
func rig_dmin(hd: Vector3, la: float, lb: float, dir: Vector2) -> float:
	var sp := rig_span(hd, dir)
	var r := (float(sp[1]) if not sp.is_empty() else 0.0) + RIG_PAD
	var r0 := maxf(0.6, float(sp[0]) - RIG_PAD) if not sp.is_empty() else 0.6
	if sp.is_empty() or rig_arms_clear(hd, la, lb, r, r, r0):
		return r
	var lo := r
	var hi := la + lb - 0.5
	for i in 12:
		var mid := (lo + hi) * 0.5
		if rig_arms_clear(hd, la, lb, mid, r, r0):
			hi = mid
		else:
			lo = mid
	return hi

## `at` (world), kept off the form: pushed out from the head until the boom clears it, or (a head
## standing outside the form, like Spire's column in its own opening) held short of the form's near
## edge when that's the nearer way out. [point, was it moved?]
func rig_clear(at: Vector3, hd: Vector3, la: float, lb: float) -> Array:
	if _spire_core.is_empty():
		return [at, false]
	var hp := Vector2(hd.x, hd.z)
	var to := Vector2(at.x, at.z) - hp
	if to.length() < 0.01:
		to = Vector2(0, 1)
	var dir := to.normalized()
	var ring: PackedVector2Array = SpireSite.poly("rig")
	if not Geometry2D.is_point_in_polygon(hp, ring):
		# A head standing outside the form (Spire's column in its own opening): a tip over the form is
		# moved off it the shortest way, then (if it's past the form from the head) out far enough for
		# the arms to clear its top.
		var moved := false
		var q := Vector2(at.x, at.z)
		var grown: Array = Geometry2D.offset_polygon(ring, RIG_PAD, Geometry2D.JOIN_MITER)
		if not grown.is_empty() and Geometry2D.is_point_in_polygon(q, grown[0]):
			var gr: PackedVector2Array = grown[0]
			var best := q
			var bd := INF
			for i in gr.size():
				var c := Geometry2D.get_closest_point_to_segment(q, gr[i], gr[(i + 1) % gr.size()])
				if c.distance_to(q) < bd:
					bd = c.distance_to(q)
					best = c
			q = best + (best - SpireSite.centroid(ring)).normalized() * 0.05
			moved = true
		var to2 := q - hp
		var crosses := false
		if not grown.is_empty():
			var gr2: PackedVector2Array = grown[0]
			for i in gr2.size():
				if Geometry2D.segment_intersects_segment(hp, q, gr2[i], gr2[(i + 1) % gr2.size()]) != null:
					crosses = true
					break
		if crosses:
			var need2 := rig_dmin(hd, la, lb, to2.normalized())
			if to2.length() < need2:
				q = hp + to2.normalized() * need2
				moved = true
		return [Vector3(q.x, at.y, q.y), moved]
	var need := rig_dmin(hd, la, lb, dir)
	if to.length() >= need:
		return [at, false]
	var out := hp + dir * need
	return [Vector3(out.x, at.y, out.y), true]

## The boom comes up against the form and bumps off it.
func _rig_bump(delta: float) -> void:
	_rig_hit_t = maxf(0.0, _rig_hit_t - delta)
	var was := tip_target
	var res := rig_clear(tip_target, head.global_position, l1, l2)
	tip_target = res[0]
	if res[1] and phase == "pour" and was.distance_to(tip_target) > 0.04 and _rig_hit_t <= 0.0:
		# (a knock, and it springs back a touch)
		_rig_hit_t = 0.7
		var hp := head.global_position
		var away := Vector3(tip_target.x - hp.x, 0, tip_target.z - hp.z).normalized()
		tip_target += away * 0.35
		tip_kick = away * 0.5
		var op = _boom_operator()
		BoomBumpFx.hit(self, Vector3(was.x, maxf(was.y, work_y + 1.5), was.z), away, op)
		if op != null and not op.bot_hands():
			op.say("jump form!")
	tip_pos = rig_clear(tip_pos, head.global_position, l1, l2)[0]

## The four-arm boom's dead spot. Its hoses and power cable come up through the slewing ring, so it
## turns ZBoom.SLEW each way from the middle of its swing (facing the pour) and there a stop holds
## it: to get past, it has to come back round the other way. `slew` is where it's turned to, from
## the middle. A player's boom just stops (and they're told); a bot's unwinds itself.
var slew := 0.0
var _slew_mid := NAN
var _slew_unwind := 0.0      # +1/-1: coming back round off that stop
var _slew_say_t := 0.0

func _slew_stop(hp: Vector3, h: Vector2) -> Vector2:
	var dt := get_process_delta_time()
	_slew_say_t = maxf(0.0, _slew_say_t - dt)
	var want := atan2(-h.y, h.x)
	if is_nan(_slew_mid):
		_slew_mid = atan2(-(SC.z - hp.z), SC.x - hp.x)
		slew = wrapf(want - _slew_mid, -PI, PI)
	var step := wrapf(want - (_slew_mid + slew), -PI, PI)
	var op = _boom_operator()
	var human: bool = op != null and not op.bot_hands()
	if _slew_unwind != 0.0:
		# (round the long way, until where it's wanted is nearer that way than back at the stop)
		if human or step * _slew_unwind <= 0.0 or absf(slew) < 0.3:
			_slew_unwind = 0.0
		else:
			slew -= _slew_unwind * 0.5 * dt
			return _slew_put(hp, h)
	var to := slew + step
	var stop: float = zboom.slew_max   # (each make's own: the Schwing's 550 degrees, the Putzmeister's 540)
	if absf(to) <= stop:
		slew = to
		if human and absf(slew) > stop - 0.6 and _slew_say_t <= 0.0:
			_slew_say_t = 2.5
			op.say("slew stop in %d°" % int(rad_to_deg(stop - absf(slew))))
		return h
	slew = clampf(to, -stop, stop)
	if human:
		if _slew_say_t <= 1.5:
			_slew_say_t = 3.0
			sfx.hit("clank")
			op.say("SLEW STOP! back round the other way")
	else:
		_slew_unwind = signf(slew)
	return _slew_put(hp, h)

## Holds the hose on the bearing the boom's actually slewed to.
func _slew_put(hp: Vector3, h: Vector2) -> Vector2:
	var yaw := _slew_mid + slew
	yaw_node.rotation.y = yaw
	var out := Vector2(cos(yaw), -sin(yaw))
	var at := out * h.length()
	tip_pos = Vector3(hp.x + at.x, tip_pos.y, hp.z + at.y)
	tip_kick = Vector3.ZERO
	if _slew_unwind == 0.0:
		var tt := Vector2(tip_target.x - hp.x, tip_target.z - hp.z)
		var along := out * maxf(tt.dot(out), 2.0)
		tip_target = Vector3(hp.x + along.x, tip_target.y, hp.z + along.y)
	return at

func _update_boom() -> void:
	if arm1 == null:
		return
	var hp := head.global_position + Vector3(0, SHOULDER, 0)
	var tp := tip_pos + tip_kick
	var t := Vector3(tp.x, deck_top() + 1.3 + HOSE, tp.z)
	var h := Vector2(t.x - hp.x, t.z - hp.z)
	yaw_node.rotation.y = atan2(-h.y, h.x)
	if zboom != null:
		h = _slew_stop(hp, h)
	var d := h.length()
	var ty := t.y - hp.y
	var dist := clampf(sqrt(d * d + ty * ty), 1.0, l1 + l2 - 0.05)
	var phi := atan2(ty, d)
	var a := acos(clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0))
	var b := acos(clampf((l1 * l1 + l2 * l2 - dist * dist) / (2.0 * l1 * l2), -1.0, 1.0))
	var jit := 0.0
	if line and line.fail_i >= 0 and line.pumping:
		jit = 0.015 * line.wear * line.wear
	# (a boom's never still: each pump stroke lifts it a hair and lets it
	# drop, and the wind leans on it)
	var breathe := 0.0
	if line != null and line.pumping:
		breathe = 0.0035 * absf(sin(line._knock_phase * PI / 0.8))
	var gust: float = climb.wind_gust if climb != null else 20.0
	breathe += 0.0011 * (1.0 + gust / 40.0) * sin(phase_t * 0.9) + 0.0005 * sin(phase_t * 2.3 + 0.7)
	if zboom == null:
		arm1.rotation.z = phi + a + sin(phase_t * 11.0) * jit * 0.15 + breathe
		arm2.rotation.z = -(PI - b) + sin(phase_t * 12.7 + 1.0) * jit * 0.3 - breathe * 0.6
	# Packed away for a climb day: swung round off the crane's path and folded
	# up tight and steep, as a parked boom stands on a real job. (Eased, so it
	# moves there and back rather than jumping.)
	var dt := get_process_delta_time()
	_park_s = move_toward(_park_s, climb.park_slew if climb != null else 0.0, dt * 0.8)
	# (the four-arm boom folds an arm at a time: it takes its time over it)
	_park_f = move_toward(_park_f, climb.park_fold if climb != null else 0.0, dt * (0.2 if zboom != null else 0.6))
	if _park_s > 0.0 or _park_f > 0.0:
		if spire and mast != null and mast.get("parking") == true:
			yaw_node.rotation.y = mast.park_yaw(yaw_node.rotation.y, ease(_park_s, -1.6))   # (clear of the jump form)
		else:
			yaw_node.rotation.y = lerp_angle(yaw_node.rotation.y, PARK_YAW, ease(_park_s, -1.6))
		var f := ease(_park_f, -1.6)
		if zboom == null:
			arm1.rotation.z = lerpf(arm1.rotation.z, PARK_A1, f)
			arm2.rotation.z = lerpf(arm2.rotation.z, PARK_A2, f)
	if zboom != null:
		# (the real fold: up to the carry, arms 4, 3, 2 in turn, then arm 1 down onto the stack)
		zboom.hose_held = hose_holder != null and is_instance_valid(hose_holder) and hose_holder.busy == "hose"
		zboom.pose(d, ty, _park_f, sin(phase_t * 11.0) * jit * 0.15 + breathe, dt)
	else:
		tip.rotation.z = -(arm1.rotation.z + arm2.rotation.z)

var _stream_mats := {}

func _update_stream() -> void:
	# (the first spurt of concrete through, for the hose hand to call)
	var on: bool = phase == "pour" and (pumping or (ops.stage in ["concrete", "lift"] and ops.showing_sign()))
	stream.visible = on
	if not on:
		return
	var top := discharge()
	var floor_y: float = pour.position.y + pour.height_at(_pour_local(top))
	if ops.wants_bin() and ops.over_bin(top):
		floor_y = ops.bin_world().y - 0.5
	# Slurry's sandy, concrete's grey, washout water's blue
	var c = ops.stream_color()
	var want_col: Color = c if c != null else Color("6c6f73")
	if not _stream_mats.has(want_col.to_html()):
		_stream_mats[want_col.to_html()] = F.color_mat(want_col)
	stream.material_override = _stream_mats[want_col.to_html()]
	var drop := maxf(0.1, top.y - floor_y)
	stream.scale = Vector3(1.0 + sin(phase_t * 25.0) * 0.1, drop, 1.0 + cos(phase_t * 21.0) * 0.1)
	stream.position = Vector3(top.x, floor_y + drop * 0.5, top.z)

# ------------------------------------------------------------------ HUD and camera

const MAX_TICKETS := 3

## The job tickets: what needs doing right now, most urgent first.
func _tickets() -> Array:
	var out: Array = []
	if phase == "inspect" and not defect_fixed:
		out.append({"icon": "!", "text": "Fit the missing bar chair", "frac": 1.0, "color": UI.ROLE["screed"], "role": "screed", "urgent": true})
	if phase != "pour":
		return out
	# (the start-up or washout step is on the task bar, and its place has a
	# hand sign: no ticket as well)
	# The line
	if line.burst:
		out.append({"icon": "!", "text": "C%d burst · line down" % (line.fail_i + 1), "frac": 1.0 - float(line.fix_step) / maxf(1.0, line.job_steps.size()), "color": Color("ff5a5f"), "urgent": true})
	elif line.job_kind != "":
		var what := "Swap pipe section" if line.job_kind == "block" else "Swap clamp C%d" % (line.job_steps[0][1] + 1)
		out.append({"icon": "C", "text": "%s · %s" % [what, line.STEP_INFO.get(line._step_name(), "")], "frac": 1.0 - float(line.fix_step) / maxf(1.0, line.job_steps.size()), "color": UI.ROLE["pump"], "role": "pump", "urgent": line._step_name() in ["kit", "pipe"]})
	elif line.fail_i >= 0:
		out.append({"icon": "C", "text": "C%d %s · %d m up" % [line.fail_i + 1, "spitting: swap it now" if line.wear >= line.SPIT_WEAR else ("weeping: swap it now" if line.swap_due() else "weeping: swap at the changeover"), int(line.clamps[line.fail_i]["pos"].y)], "frac": 1.0 - line.wear, "color": UI.ROLE["pump"], "role": "pump", "urgent": line.swap_due()})
	if line.blocked and not line.block_found:
		out.append({"icon": "?", "text": "Blocked: tap the riser", "frac": 0.2, "color": Color("ff5a5f"), "urgent": true})
	# The boom's progress: the bay being poured filling up. (How fresh the
	# wet edge is, is on the concrete itself now: glossy, then dull and crazed.)
	if _filled_ratio() < 1.0:
		var left: float = clampf(pour.edge_left / pour.open_time, 0.0, 1.0) if pour.poured > 2.0 else 1.0
		var b: int = pour.cur_bay
		var cov: float = clampf(pour.bay_cov[b], 0.0, 1.0)
		# (the boom across the top already reads "Bay 2 of 4" with its bar:
		# the ticket only comes back when the wet edge is about to go off)
		if not hud.assembly_on or left < 0.15:
			out.append({"icon": "E", "text": "Bay %d of %d · %d%%" % [b + 1, pour.BAYS, int(cov * 100.0)], "frac": cov, "bar": UI.GREEN, "color": UI.ROLE["boom"], "role": "boom", "urgent": left < 0.15})
	if pour.at_risk > 0.01:
		out.append({"icon": "V", "text": "Going off unvibrated", "frac": 1.0 - minf(1.0, pour.at_risk * 8.0), "color": UI.ROLE["poker"], "role": "poker", "urgent": true})
	# Pump and trucks
	if line.hopper < line.HOPPER_CAP * 0.1 and line.live and ops.primed and not line.last_load_in():
		out.append({"icon": "H", "text": "Hopper running dry", "frac": line.hopper / line.HOPPER_CAP, "color": UI.ROLE["pump"], "role": "pump", "urgent": true})
	# (no ticket for a spike: the gauge close-up has it)
	if line.tripped and not line.spike_on:
		out.append({"icon": "P", "text": "Pump off · fix the line, then restart" if line.repair_pending() else "Pump off · restart at the panel", "frac": 0.5, "color": UI.ROLE["pump"], "role": "pump", "urgent": false})
	if line.live and line.idle_t > line.SET_TIME * 0.4:
		out.append({"icon": "P", "text": "Line standing still", "frac": 1.0 - line.idle_t / line.SET_TIME, "color": UI.ROLE["pump"], "role": "pump", "urgent": true})
	var chk = line.needs_check() if _filled_ratio() < 1.0 else null   # (the slab's full: no load left to test. Round 5, 8 Dec)
	if chk != null:
		var what := "Too old: send it back" if chk.get("too_old", false) else "Check the docket against the order" if chk["state"] == "docket" else ("Slump test the truck" if not chk["checked"] else "Make the call: use, water or send back?")
		out.append({"icon": "T", "text": what, "frac": 1.0 - float(chk["age"]) / line.MAX_AGE, "color": UI.ROLE["line"], "role": "line", "urgent": true})
	elif line.too_old_queued() != null:
		out.append({"icon": "T", "text": "Too old: send it back", "frac": 0.0, "color": UI.ROLE["line"], "role": "line", "urgent": true})
	elif line.can_wave_in():
		var nq = line._next_queued()
		var standby: bool = line.bay_truck != null   # one's already discharging: not urgent
		out.append({"icon": "T", "text": "Wave the next truck in", "frac": 1.0 - float(nq["age"]) / line.MAX_AGE, "color": UI.ROLE["line"], "role": "line", "urgent": not standby})
	# (trucks waiting in the queue are on the pump panel's count: a ticket is
	# only for something someone has to do)
	if pour.raining:
		out.append({"icon": "R", "text": "Heavy rain: slow going, double pay", "frac": 1.0, "color": Color("4fa3ff"), "urgent": false})
	if climb.wind_gust >= BOOM_WIND:
		out.append({"icon": "W", "text": "Boom parked in the wind", "frac": 0.3, "color": Color("9fb3c8"), "urgent": true})
	# Most urgent first, and never more than three: a to-do list, not a log
	out.sort_custom(func(a, b): return (1 if a.get("urgent", false) else 0) > (1 if b.get("urgent", false) else 0))
	return out.slice(0, MAX_TICKETS)

## H hides the HUD and the close-ups (for a clean look at the site, or a
## photo) and brings them back. The key's read by the pause menu, which runs
## when the game's paused too (pause.gd), so it works on every screen.
var hud_off := false

func toggle_hud() -> void:
	hud_off = not hud_off
	# (straight away, not next frame: the game may be paused. Knocked off,
	# the wander's hidden them already and puts them back on the way out)
	if explore == null or not explore.active:
		_update_hud_shown()

func _update_hud_shown() -> void:
	hud.visible = phase != "roles" and phase != "select" and not EXT_SHOTS.has(_shot_key_now) and not hud_off
	if _inset_layer != null:
		_inset_layer.visible = not hud_off

func _update_hud() -> void:
	_update_hud_shown()
	hud.set_tickets(_tickets(), phase_t)
	# (no docket card: the slump test and its reading are in the close-up)
	hud.show_docket({})
	if bowen:
		hud.level_label.text = Bowen.LABEL
	elif tutorial:
		hud.level_label.text = "WATER TOWER · " + ("TANK FLOOR" if k <= TUT_FIRST else "ROOF")
	else:
		hud.set_floor(k if phase != "topout" else floors() - 1, floors())
		if spire:
			# (the level's real number, then which pour of the job it is: "L36 of 34" read as if the
			# job had run past its end)
			hud.level_label.text = "%s · POUR %d/%d" % [level_label(mini(k, floors() - 1)), mini(k + 1, floors()), floors()]
	hud.set_score(score.total, score.rank_name(), score.next_rank(), score.rank_frac(), score.bump)
	# (a climb day's stages in a strip: Spire's column, the install and erection days, and Riverlight's lattice)
	var day = mast if phase == "mastclimb" and mast != null and mast.active else (climb if phase == "climb" and climb != null and climb.active else null)
	hud.set_steps(day.stages() if day != null else [], day.stage_i() if day != null else 0, day != null)
	var crew_rows: Array = []
	for p in players:
		crew_rows.append({"role": p.role, "p": p.index, "name": p.char_name, "bot": p.bot, "nudge": nudge_level(p)})
	hud.set_crew(crew_rows, phase in ["columns", "deck", "setup", "climb", "mastclimb", "inspect", "pour", "screed"] and not hud.brief.visible)
	hud.tick_pause_hint(get_process_delta_time(), phase in ["climb", "mastclimb", "inspect", "pour"] and not hud.brief.visible and not get_tree().paused)
	match phase:
		"columns":
			var cyc: float = SpireFloorCycle.TIME if spire else 1.8
			hud.set_task(SpireFloorCycle.task(phase_t / cyc) if spire else ("Build · dig and blinding" if bowen else "Build · columns and core"))
			hud.set_progress(phase_t / cyc)
		"deck":
			hud.set_task("Build · reo and forms" if bowen else "Build · formwork deck")
			hud.set_progress(1.0)
		"setup":
			var n := 0
			for v in outriggers:
				if v >= 1.0:
					n += 1
			hud.set_task("Set up · outriggers %d of 4" % n)
			hud.set_progress(n / 4.0)
		"climb":
			var t: Array = climb.hud_task()
			hud.set_task(t[0], t[1])
			hud.set_progress(t[2])
		"mastclimb":
			var mt: Array = mast.hud_task()
			hud.set_task(mt[0], mt[1], mt[3])
			hud.set_progress(mt[2])
		"inspect":
			hud.set_task("Hold point · engineer's inspection")
			hud.set_progress(clampf(phase_t / 3.0, 0.0, 1.0) if defect_fixed else 0.0)
		"pour":
			var sub := ""
			if _boom_operator() == null and not (line.tripped or line.repair_pending()):
				# (and the pump waits for them. While the line's down, the fault's the news)
				# (the boom op's there but away from the remote, say after fixing a clamp: round 5, 8 Dec)
				var bo = crew.crew.get("boom") if crew != null else null
				sub = "Pump's waiting: nobody on the boom remote" if bo == null else "Pump's waiting for %s to get back on the boom remote" % _who(bo)
			if _filled_ratio() >= 1.0:
				var parts := []
				if _left.x > 0.01:
					parts.append("vibrate %d%%" % int(ceil(_left.x * 100.0)))
				if _left.y > 0.02:
					parts.append("screed %d%%" % int(ceil(_left.y * 100.0)))
				# (the bull float and the broom: the crew carries on with them after the last load)
				var fl: float = float(pour.float_ready_n) / maxf(1.0, pour.mask_n)
				var br: float = float(pour.broom_ready_n) / maxf(1.0, pour.mask_n)
				if fl > 0.01:
					parts.append("bull float %d%%" % int(ceil(fl * 100.0)))
				if br > 0.01:
					parts.append("broom %d%%" % int(ceil(br * 100.0)))
				var tk: Array = ops.ticket()
				if not tk.is_empty():
					parts.append("washout")
				# ("Left:" first: with "to go" at the end, cut off on a TV, the list read as done. Round 5, 8 Dec)
				hud.set_task(("Finish · left: " + ", ".join(parts)) if not parts.is_empty() else "Finish", "" if tk.is_empty() else "%s · %s" % [tk[0], tk[1]], "" if tk.is_empty() else String(tk[2]))
				hud.set_progress(1.0 - clampf(maxf(_left.x * 4.0, _left.y * 4.0), 0.0, 1.0))
			elif not ops.primed:
				var tk2: Array = ops.ticket()
				hud.set_task("Start-up · prime the line", ("%s · %s" % [String(tk2[0]).replace("Start-up ", "Step "), tk2[1]]) if not tk2.is_empty() else "", "" if tk2.is_empty() else String(tk2[2]))
				hud.set_progress(float(tk2[3]) if not tk2.is_empty() else 0.0)
			else:
				hud.set_task(("%s · " % dawn_clock() if is_dawn() else "") + "Pour · " + (Bowen.task(self) if bowen else "bay %d of %d" % [pour.cur_bay + 1, pour.BAYS]), sub)
				# (with the boom reading "Bay 2 of 4", its bar is that bay filling)
				hud.set_progress(clampf(pour.bay_cov[pour.cur_bay], 0.0, 1.0) if hud.assembly_on else _filled_ratio())
		"screed", "cure":
			hud.set_task("")   # (the slab report's up)
		"sign":
			var left := 0
			for p in humans():
				if not _ink_done.get(p, false):
					left += 1
			if _ink_sealed >= 0.0:
				hud.set_task("Signed", "")
			else:
				hud.set_task("Sign the slab · %ds" % int(ceil(ink_left())), "Draw on your phone. Keyboard or pad: stick and A to draw, X when done." if left > 0 else "Pressing it in...")
			hud.set_progress(1.0 - ink_left() / INK_TIME)
		"topout":
			hud.set_task("Topped out")
			hud.set_progress(1.0)
	var in_pour := phase == "pour"
	hud.set_pump(in_pour, line.hud_info() if in_pour else {})
	if in_pour:
		hud.set_gauge(line.spike_on, line.tripped)
	if in_pour:
		hud.set_stats("%d:%02d" % [int(pour_clock) / 60, int(pour_clock) % 60], line.pressure, line.fail_i >= 0 or line.blocked)
	else:
		hud.set_stats("", line.pressure if line else 0.0, false)
	var alert := ""
	if climb.active and climb.wind_gust >= climb.WIND_STOP and climb.stage in ["fly", "guide"]:
		alert = "Over the crane's wind limit: dog everything and wait"
	hud.set_alert(alert)
	climb.hud_meter()
	if not (climb.active and climb.stage == "guide"):
		hud.set_signal("")
	hud.set_wind(climb.wind_gust, climb.wind_gust / 1.25, climb.WIND_STOP, climb.active or (in_pour and climb.wind_gust >= BOOM_WIND * 0.8))
	if hud.assembly_on:
		hud.set_assembly(assembly_state())

# ------------------------------------------------------------------ the assembly HUD

## The kit as it stands, for the drawing of it round the screen
## (assembly_hud.gd): how tall the tower is, where the deck is on it, every
## clamp up the riser and which one's in trouble, whether concrete's moving,
## the trucks and the age of their loads, and where each person's working.
func assembly_state() -> Dictionary:
	var in_pour := phase == "pour"
	var tall: float = maxf(1.0, section_count * LS)
	if spire:
		# (no tower to count sections on: the riser's up the building's face, to just over the deck)
		tall = maxf(1.0, work_y + 2.0)
	var d := {"sections": maxi(1, section_count), "deck": work_y / tall,
			"deck_tag": "" if phase == "topout" else ("DECK" if tutorial else "%s DECK" % level_label(k)),
			"wind": climb.wind_gust, "wind_stop": climb.WIND_STOP if climb.active else BOOM_WIND,
			"band": line.HOP_BAND, "clamps": [], "bad": -1, "flow": false, "down": false, "alarm": false,
			"fault": {}, "trucks": [], "hats": [], "next": _next_up()}
	# The kit as picked (kit_track.gd draws it), the boom's plate, and the step tracker (step_tracker.gd)
	d["gear"] = ("schwing" if schwing_kit() else "rs850") if spire else "liebherr"
	# (the boom's plate while it's placing concrete: on set-up and climb days it's off or folded)
	d["boom"] = {}
	if zboom != null and is_instance_valid(zboom.tip):
		d["boom_col"] = zboom.body_col
		d["boom_arms"] = zboom.lens
		if phase in ["pour", "screed"]:
			var out := Vector2(zboom.tip.global_position.x - yaw_node.global_position.x, zboom.tip.global_position.z - yaw_node.global_position.z).length()
			d["boom"] = {"model": zboom.model, "reach": zboom.lens[0] + zboom.lens[1] + zboom.lens[2] + zboom.lens[3], "out": out, "arms": zboom.lens}
	d["track"] = StepTracker.state(self, tall)
	if spire:
		var fl := []
		for py in SpireSite.PODIUM_SLABS:
			fl.append(py / tall)
		for i in k + 1:
			fl.append(level_y(i) / tall)
		d["floors"] = fl
	if kit == "tower":
		for c in line.clamps:
			(d["clamps"] as Array).append(clampf(float(c["pos"].y) / tall, 0.0, 1.0))
	if in_pour:
		d["flow"] = line.pumping
		d["bad"] = line.fix_i if line.fix_i >= 0 else line.fail_i
		d["down"] = line.burst or line.blocked or line.job_kind != "" or (line.tripped and not line.spike_on)
		d["alarm"] = line.burst or line.blocked or line.spike_on
		d["fault"] = _assembly_fault(tall)
		# The trucks: the one at the hopper, the one backed in beside it,
		# then the queue down the road; one pulling out drives off the left
		var slot := 2 if line.staged != null else 1
		for t in line.trucks:
			if t["state"] == "gone" or not is_instance_valid(t["node"]):
				continue
			var s := -1
			if t == line.bay_truck:
				s = 0
			elif t == line.staged:
				s = 1
			elif not String(t["state"]).begins_with("leave") and not t["state"] in ["turned", "road"]:
				s = slot
				slot += 1
			if s < 0:
				continue   # (sent back or pulling out: its chip goes at once. Round 7: a red TOO OLD chip hung 30 s and slid under the queue)
			(d["trucks"] as Array).append({"id": (t["node"] as Node).get_instance_id(), "slot": s, "age": float(t["age"])})
	if phase in ["columns", "deck", "setup", "climb", "mastclimb", "inspect", "pour", "screed"]:
		for role in hud.CREW_ORDER:
			var p = crew.crew.get(role) if crew != null else null
			if p == null:
				continue
			var where := "deck"
			if role == "line":
				where = "truck"
			elif role == "pump":
				where = "riser" if p.position.y > 2.0 and p.zone != "deck" else "pump"
			(d["hats"] as Array).append({"role": role, "p": p.index, "bot": p.bot, "where": where, "at": p.position.y / tall, "nudge": nudge_level(p)})
	return d

## What's wrong with the line, for the call-out at the spot it's wrong:
## {title, sub, where ("riser" or "pump"), at (share of the tower's height), btn}.
func _assembly_fault(tall: float) -> Dictionary:
	var op = crew.crew.get("pump") if crew != null else null
	var hand = crew.crew.get("line") if crew != null else null
	# (whoever's actually on the joint, with their job: "TASH: pressure off" read as a typo of
	# "TASK" (round 5, 8 Dec), and the boom op sometimes goes instead of the pump op)
	var w = line.get("_worker")
	if line.job_kind != "" and w != null and is_instance_valid(w) and w.get("role") != null:
		op = w
	elif bots != null and crew != null and bots.has_method("repair_goer"):
		# (before anyone's on it: whoever the crew sends, not always the pump op. Round 7: the box
		# named TASH (PUMP OP), then JULES (BOOM OP) climbed)
		var goer = crew.crew.get(bots.repair_goer())
		if goer != null:
			op = goer
	var op_n: String = ("%s (%s)" % [_who(op), String(UI.ROLE_NAME.get(op.role, op.role)).to_upper()]) if op != null else "PUMP OP"
	# (a person's own job gets the big red box; a bot's is a smaller grey strip: round 6, 10 Dec,
	# critics couldn't tell "SWAP CLAMP 9 · JULES (BOOM OP)" from their own job)
	var mine: bool = op != null and not op.bot
	var bad: int = line.fix_i if line.fix_i >= 0 else line.fail_i
	var at := 0.5
	if bad >= 0 and bad < line.clamps.size():
		at = clampf(float(line.clamps[bad]["pos"].y) / tall, 0.0, 1.0)
	if line.spike_on:
		return {"title": "PRESSURE SPIKE", "sub": "%s: kill the pump" % op_n, "where": "pump", "btn": "A", "mine": mine}
	if line.burst:
		return {"title": "CLAMP %d BURST" % (bad + 1), "sub": "%s: line down, fit a new clamp" % op_n, "where": "riser", "at": at, "mine": mine}
	if line.job_kind != "":
		var what := "SWAP PIPE SECTION" if line.job_kind == "block" else "SWAP CLAMP %d" % (bad + 1)
		return {"title": what, "sub": "%s: %s" % [op_n, line.STEP_INFO.get(line._step_name(), "on the job")], "where": "riser", "at": at, "mine": mine}
	if line.blocked and not line.block_found:
		return {"title": "LINE BLOCKED", "sub": "%s: tap the riser to find it" % op_n, "where": "riser", "at": 0.45, "mine": mine}
	if line.fail_i >= 0:
		# (a weep is watched till the changeover; a spit stops the pump. John, 10 Dec)
		var spit: bool = line.wear >= line.SPIT_WEAR
		var how := "pump off, climb up, fit a new clamp" if line.swap_due() else "watch it: swap it at the changeover"
		return {"title": "CLAMP %d %s" % [line.fail_i + 1, "SPITTING" if spit else "WEEPING"], "sub": "%s: %s" % [op_n, how], "where": "riser", "at": at, "mine": mine}
	if line.tripped:
		return {"title": "PUMP OFF", "sub": "%s: %s" % [op_n, "fix the line, then restart" if line.repair_pending() else "restart at the panel"], "where": "pump", "mine": mine}
	if line.hopper < line.HOPPER_CAP * 0.1 and line.live and ops.primed and not line.last_load_in():
		# (not two orders at once: the gate hand mid slump test finishes the call first. Round 6)
		var then := "finish the slump call, then wave it in" if hand != null and _slump_of(hand) != null else "get the next truck in"
		return {"title": "HOPPER RUNNING DRY", "sub": "%s: %s" % [("%s (%s)" % [_who(hand), String(UI.ROLE_NAME.get(hand.role, hand.role)).to_upper()]) if hand != null else "GATE HAND", then], "where": "pump", "mine": hand != null and not hand.bot}
	return {}

## What happens next, and when, for the boom's inner arm: so a wait always
## has a reason.
func _next_up() -> String:
	match phase:
		"columns", "deck":
			return "climb the tower" if kit == "tower" and k in climb_levels() else "engineer's inspection"
		"setup":
			return "engineer's inspection"
		"climb", "mastclimb":
			return "pour level %d" % (k + 1)
		"inspect":
			return "prime the line, then pour"
		"sign":
			return "top out"
		"pour":
			if line.burst or line.job_kind != "" or line.fail_i >= 0 and line.tripped:
				return "pump restarts once it's pinned"
			if line.blocked:
				return "pump restarts once the pipe's swapped"
			if not ops.primed:
				return "first truck, then the pour"
			if _filled_ratio() >= 1.0:
				return "slab report" if ops.washed else "wash out the line"
			var info: Dictionary = line.hud_info()
			if line.last_load_in() and line.bay_truck == null and line.staged == null:
				return "last load's in: spread what's there"
			if line.bay_truck == null and line.staged == null:
				if int(info["queue"]) > 0:
					return "truck waiting to be waved in"
				var secs := int(info["next"])
				return "next truck in %d:%02d" % [secs / 60, secs % 60]
			if line.hopper < line.HOPPER_CAP * line.HOP_BAND.x and line.staged == null and int(info["queue"]) == 0:
				var secs2 := int(info["next"])
				return "next truck in %d:%02d" % [secs2 / 60, secs2 % 60]
			if pour.cur_bay < pour.BAYS - 1:
				return "bay %d of %d" % [pour.cur_bay + 2, pour.BAYS]
			return "vibrate and screed to finish"
	return ""

## Which keyboard players are on the keys (not a pad on the same slot), so
## their cues can show the key as well as the button: "Y [F]".
var on_keys := {}

func _input(event: InputEvent) -> void:
	if (event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed():
		for pre in ["p1_", "p2_"]:
			for what in ["action", "alt", "slow", "leave", "up", "down", "left", "right"]:
				if InputMap.has_action(pre + what) and InputMap.event_is_action(event, pre + what):
					on_keys[pre] = event is InputEventKey
					return

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			rmb = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam_dist = maxf(14.0, cam_dist * 0.9)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam_dist = minf(90.0, cam_dist * 1.1)
	elif event is InputEventMouseMotion and rmb:
		var mm := event as InputEventMouseMotion
		_dog_view = false
		cam_yaw -= mm.relative.x * 0.006
		cam_pitch = clampf(cam_pitch + mm.relative.y * 0.004, 0.15, 1.25)

var _shot_only: Array = []
var _signs_at := -1.0

## Dev (`--only=handsigns`): everyone on the crew shows a different hand
## sign at once, for the screenshot. True once they've grown in.
## Dev (`--only=chute`, with `--human=pump --nocover`): the pump operator
## walks to the panel and holds Y, flicking the chute up once, for a shot of
## the signal tags.
var _chute_demo_t := -1.0
func _chute_demo() -> bool:
	var op = crew.crew.get("pump")
	if op == null or op.bot or not ops.primed or not line._pouring_truck():
		return false
	if op.covering:
		op.uncover()
		lead_hand.stop(op, true)
	op.cover_firm = false
	op.idle_in = 0.0
	op.lost_t = 0.0
	var at: Vector3 = GROUND_STATIONS["panel"]["pos"]
	if Vector2(op.position.x - at.x, op.position.z - at.z).length() > 0.8 and _chute_demo_t < 0.0:
		op.run_to = at
		return false
	if _chute_demo_t < 0.0:
		_chute_demo_t = phase_t
	var held := phase_t - _chute_demo_t
	# (an autotest person is driven like a phone: through the ai_ inputs)
	op.ai_slow = true
	op.ai_move = Vector2(0, -1) if held > 0.5 and held < 0.7 else Vector2.ZERO
	return held > 1.6 and line._chute_tag.visible
func _signs_demo() -> bool:
	if _signs_at < 0.0:
		_signs_at = phase_t
		var lines := ["On it!", "Kiri! Truck's waiting!", "Hopper's empty!", "Concrete's on!", "Ta!", "Hang on, phone!", "Stop!", "0.4 s KILL"]
		var i := 0
		for p in players:
			p.bark(lines[i % lines.size()], 4.0)
			i += 1
	return phase_t - _signs_at > 0.5
var _shot_key_now := ""   # (the HUD hides for a shot of the building)
# Dev shots of the whole building from round about (yaw, pitch, focus height,
# distance); game +z is north, +x is west
const EXT_SHOTS := {
	"ext_n": [0.0, -0.05, 12.0, 70.0], "ext_w": [PI * 0.5, -0.05, 12.0, 80.0],
	"ext_s": [PI, -0.05, 12.0, 75.0], "ext_e": [-PI * 0.5, -0.05, 12.0, 80.0],
	"ext_sw": [PI * 0.75, 0.05, 14.0, 85.0], "ext_ne": [-PI * 0.25, 0.05, 14.0, 85.0],
	"aerial": [PI * 0.9, 1.25, 0.0, 130.0],
	# Looking out from the roof (target x, z; the camera stands on the roof)
	"sky_city": [Vector2(4928, -4050)], "sky_gate": [Vector2(-1984, 14)],
	"sky_north": [Vector2(-300, 3000)], "sky_south": [Vector2(1200, -2400)],
}
func _handover_key() -> String:
	for key in HANDOVER_SHOTS:
		if key in _shot_only and not _shots_taken.has(key) and handover.t >= HANDOVER_SHOTS[key]:
			return key
	return ""

func _handover_shots() -> bool:
	for key in HANDOVER_SHOTS:
		if key in _shot_only and not _shots_taken.has(key):
			return true
	return false

func _next_ext() -> String:
	for k in EXT_SHOTS:
		if k in _shot_only and not _shots_taken.has(k):
			return k
	return ""
var _shot_cam: Array = []

func _who(p) -> String:
	return (("P%d " % p.index) if not p.bot else "") + p.char_name.to_upper()

## The hoist and the boom tower (with its riser, ladder and the boom's first
## arm) stand on the street side of the deck, right where the camera looks in. Where one's
## between the camera and someone at work, a soft-edged circle round the work
## is cut out of it (shaders/cutaway.gdshaderinc), clear in the middle and
## fading back to solid at the rim; the rest of it stays as it is.
const STREET_CUT_R := 11.0    # m, the circle cut out of Spire's neighbours round someone on the street
const CUT_R_STREET := 9.0     # ...and the barriers' own circle round someone behind Spire's road barriers,
const CUT_BACK_STREET := 6.0  # set this far back from the street behind them
const CUT_R := 4.0            # m, the see-through circle round each bit of work
const CUT_R_STACK := 7.0      # ...round someone on the ladder up Spire's column, or in the passage to it
const SLOT_SPAN := 10.0       # m above and below a climber the section slot opens the building's floors
const CUT_R_TOUR := 10.0      # ...and round what the equipment tour's camera is following
var _scr_cut := Vector3.INF    # the nearest concrete a screeder's still to do (world)
var _scr_cut_t := 0.0
const CUT_R_CLOSE := 1.1      # ...and round what a close-up's on
var _close_targets: Array = []   # what the close-ups looked at this frame
const TOON_CUT := preload("res://shaders/toon_cut.gdshader")
const OUTLINE_CUT := preload("res://shaders/outline_cut.gdshader")
var _cut_mats := {}           # a part's own material -> its cut-away copy
var _pod_nodes: Array = []    # Spire: the podium's slabs, columns and face (cut away round the line's stack)
var _cut_made := {}           # the cut-away copies themselves (for a quick look-up)
var _cut_sent: Array = []     # the circles last sent to them, and how many there were
var _cut_t := 0.0
var cam_clear := CamClear.new()   # keeps the camera out of the boom, its tower and the crane mast
var _boom_fade := BoomFade.new()   # the boom and its tower: cut only round a person's own chibi (boom_fade.gd)

func _update_see_through(delta: float) -> void:
	if hoist_mast == null:
		return
	# A real hoist mast is extended a section at a time as the building goes
	# up, a little past the deck, not to the full height from day one
	var mast_h := maxf(4.0, work_y + 3.5)
	var secs := int(ceil(mast_h / HOIST_SEC))
	while hoist_mast.get_child_count() < secs:
		var s := F.prop("HoistMastSection", {}, F.TOWERS)
		s.position.y = hoist_mast.get_child_count() * HOIST_SEC
		hoist_mast.add_child(s)
	for i in hoist_mast.get_child_count():
		(hoist_mast.get_child(i) as Node3D).visible = i < secs
	# (the tower grows a section a level, the riser's rebuilt after a climb:
	# every so often, give any new parts the cut-away material)
	_cut_t -= delta
	if _cut_t <= 0.0:
		_cut_t = 0.5
		# (not the boom or the tower it stands on: John, 28 Nov. They stay solid.)
		var roots: Array = [hoist_mast, hoist_cage]
		if _spire_mast != null:
			roots += [_spire_fixings, _spire_pen_rail]
		if spire and LineScript.STACK:
			# (the line and its ladder go up through the building: the podium's slabs and columns, its
			# Ann St face and the finished floors over it are all cut away round anyone working on them)
			if _pod_nodes.is_empty() and _spire_world != null:
				for nm in ["SLAB_*", "COLUMNS_*", "FORMWORK_*"]:   # (the formply under the podium roof: it hid everything under level 6)
					_pod_nodes += _spire_world.find_children(nm, "MeshInstance3D", true, false)
			roots += _pod_nodes
			for c in get_children():
				if String(c.name).begins_with("PodiumFace"):
					roots.append(c)
			# (the floors and the perimeter scaffold take the deck's section cut as well: below)
		if _spire_street != null:
			# (the water-filled barriers stand between the camera and the truck bay)
			roots += _spire_street.barriers
		if climb != null:
			# (the climbing frame, the section on the hook or set down on the
			# deck, and the tower crane's mast)
			roots.append(climb.platform)
			roots.append(climb.load)
			if climb.crane_slew != null:
				roots.append(climb.crane_slew.get_parent())
		if line != null:
			roots += line.ladder_rails + line.brackets + [line.ladder_rungs]
			for sec in line.sections:
				roots.append(sec["node"])
			# (not the clamps: they're the work in the close-up, and the cut dithered the wedge
			# grey. John, 4 Dec)
		for r in roots:
			if r != null and is_instance_valid(r):
				_give_cut(r)
		if _wrap_site():
			# (Riverlight: the walkway's rails and the screens round both wings take the see-through
			# circle, so whoever's behind them, on the tower's ladder or the hoist, still shows)
			for r in _rect_rails + stair_towers + [_tower_ladder]:
				if r != null and is_instance_valid(r):
					_give_cut(r)
		if spire:
			# (the deck's section cut, DeckSection: the perimeter scaffold with its blue edge screens, and
			# the floors under the deck)
			for r in _rect_rails + floor_nodes:
				if r != null and is_instance_valid(r):
					_give_cut(r, true)
	# The work: whatever the close-ups are on (a small circle: they're right
	# up close), then anyone on the deck and where the concrete's going in
	# (those not on a climb day, when the climbing frame and riser are the work)
	var ps: Array = []
	for q in _close_targets:
		if ps.size() < 2:
			ps.append(Vector4(q.x, q.y, q.z, CUT_R_CLOSE))
	_close_targets.clear()
	if _tour.has("look"):
		# (the equipment tour: whatever the camera's following, seen through the building in front of it)
		var tl: Vector3 = _tour["look"]
		ps.append(Vector4(tl.x, tl.y, tl.z, CUT_R_TOUR))
	if not stair_towers.is_empty():
		# (anyone on the stairs or the boom tower's ladder: the rails, the screens and the cage round
		# them fade, so you watch them climb)
		for p in humans():
			if (p.has_meta("stair_s") or p.zone == "ladder") and ps.size() < 4:
				ps.append(Vector4(p.position.x, p.position.y + 1.0, p.position.z, CUT_R))
	if spire and LineScript.STACK:
		# (anyone on the ladder up the column's stack, or in the passage to it under the podium: and the
		# column itself while it's being climbed)
		for p in humans():
			if ps.size() < 4 and (p.zone == "ladder" or (p.zone == "ground" and p.position.z < SpireSite.face_z(p.position.x) - 0.3)):
				ps.append(Vector4(p.position.x, p.position.y + 1.0, p.position.z, CUT_R_STACK))
		if mast != null and mast.active:
			# (the job inside the building, whoever's on it, and the column's foot while it's lifted)
			for cp in mast.cut_points():
				if ps.size() < 4:
					ps.append(cp)
	if not climb.active:
		for p in humans():
			if p.zone == "deck" and ps.size() < 5:
				ps.append(Vector4(p.position.x, p.position.y + 1.0, p.position.z, CUT_R))
		if phase == "pour" and ps.size() < 6:
			var d := discharge()
			ps.append(Vector4(d.x, d.y, d.z, CUT_R))
	# The concrete still to screed nearest a screeder: seen through the boom
	# tower too, not just where they're standing
	_scr_cut_t -= delta
	if _scr_cut_t <= 0.0:
		_scr_cut_t = 0.4
		_scr_cut = Vector3.INF
		if phase == "pour" and pour != null:
			for p in humans():
				if p.tool == "screed" and p.zone == "deck":
					var l: Vector3 = pour.needs_screed(_pour_local(p.position), Vector3(1e6, 0, 1e6), 0.0)
					if l.x != INF:
						_scr_cut = pour.position + l
					break
	if _scr_cut.x != INF and ps.size() < 6:
		ps.append(Vector4(_scr_cut.x, _scr_cut.y + 0.5, _scr_cut.z, CUT_R))
	if spire:
		# The buildings across Ann St stand between the camera and anyone down at the pump, the
		# truck bay or on the stairs: they're cut away in a wide circle round each of them
		var sp: Array = []
		for p in humans():
			if p.zone != "deck" and sp.size() < 6:
				sp.append(Vector4(p.position.x, p.position.y + 1.0, p.position.z, STREET_CUT_R))
		SpireSite.street_cut(sp)
	if _spire_street != null:
		_barrier_cut()
	_boom_fade.update(self, delta)
	var n := ps.size()
	while ps.size() < 6:
		ps.append(Vector4.ZERO)
	# (only when the circles have moved, or there are new parts to tell)
	var slot := _section_slot()
	var near: Array = DeckSection.params(spire and not skyline and phase != "roles" and phase != "select", cam_yaw, rig.position.y, FH)
	var sent := [n, ps, _cut_made.size(), slot, near]
	if sent == _cut_sent:
		return
	_cut_sent = sent
	for m in _cut_mats.values() + _near_mats.values():
		if _bar_mats.has(m):
			continue      # (the barriers keep their own circles)
		(m as ShaderMaterial).set_shader_parameter("cut_n", n)
		(m as ShaderMaterial).set_shader_parameter("cut_p", ps)
		(m as ShaderMaterial).set_shader_parameter("cut_slot", slot[0])
		(m as ShaderMaterial).set_shader_parameter("cut_slot_y", slot[1])
		(m as ShaderMaterial).set_shader_parameter("cut_near", near[0])
		(m as ShaderMaterial).set_shader_parameter("cut_near2", near[1])

## Spire's section view: the building's floors, columns, face and edge screens are cut away in a slot
## from the Ann St face in to the boom's column, so the column, its ladder and the line up beside it
## show like a section drawing, with the floors left in behind them and either side. On for the whole
## height under the deck on a climb day, and round anyone on the ladder the rest of the time (they
## see through the floors above and below them, not just a circle). [slot, heights] for the shader.
var slot_on := false
func _section_slot() -> Array:
	slot_on = false
	if not spire or not LineScript.STACK or skyline:
		return [Vector4.ZERO, Vector3.ZERO]
	var m := SpireSite.mast_xz()
	var y0 := INF
	var y1 := -INF
	if mast != null and mast.active and not mast.open_air:
		y0 = SLOT_FLOOR
		y1 = work_y - 0.45
	for p in humans():
		if p.zone == "ladder":
			y0 = minf(y0, p.position.y - SLOT_SPAN)
			y1 = maxf(y1, p.position.y + SLOT_SPAN)
	if not _tour.is_empty() and _tour.has("look"):
		var tl: Vector3 = _tour["look"]
		if absf(tl.x - m.x) < 3.0 and absf(tl.z - m.y) < 3.0:
			y0 = minf(y0, tl.y - SLOT_SPAN)
			y1 = maxf(y1, tl.y + SLOT_SPAN)
	if y0 == INF:
		return [Vector4.ZERO, Vector3.ZERO]
	# (never the ground storey, where the passage, the winch and the racking are; never the deck)
	y0 = maxf(y0, SLOT_FLOOR)
	y1 = minf(y1, work_y - 0.45)
	if y1 - y0 < 1.0:
		return [Vector4.ZERO, Vector3.ZERO]
	slot_on = true
	# (quantised, so the materials aren't all written to every frame of a climb)
	y0 = snappedf(y0, 0.25)
	y1 = snappedf(y1, 0.25)
	var front := SpireSite.face_z(m.x) + 3.0
	return [Vector4(m.x - SLOT_HALF, m.x + SLOT_HALF + 1.0, m.y + 0.8, 1.0), Vector3(y0, y1, front)]

const SLOT_HALF := 4.5        # m either side of the column the slot's cut
const SLOT_FLOOR := 3.4       # m: it starts above the ground storey

## Dev: which west wing screenshot this moment of the pour makes, if any.
const WEST_SHOTS := {"west1": 0.08, "west2": 0.3, "west3": 0.55, "west4": 0.7, "west5": 0.95}
func _west_shot() -> String:
	for key in WEST_SHOTS:
		if key in _shot_only and not _shots_taken.has(key) and west.progress >= WEST_SHOTS[key]:
			return key
	if "westlift" in _shot_only and not _shots_taken.has("westlift") and west.lifting():
		return "westlift"
	return ""

## Dev: whether the work's showing through `at` (on the hoist or tower) on screen.
func _cut_showing(at: Vector3) -> bool:
	var d := discharge()
	if camera.is_position_behind(at) or camera.is_position_behind(d):
		return false
	var near: bool = camera.global_position.distance_to(at) < camera.global_position.distance_to(d) - 3.0
	return near and camera.unproject_position(at).distance_to(camera.unproject_position(d)) < 60.0

## Swaps the cut-away copy of its own material onto `n` and everything under it.
## (the modelled parts are painted a surface at a time, each its own colour:
## each surface gets its own cut-away copy)
## Spire: the road barriers stand between the camera and anyone in the work zone. They have circles
## of their own: wide, and set back behind each player (away from the street), so the whole run of
## barriers in front of them is properly clear and not just thinned out.
var _bar_sent: Array = []
func _barrier_cut() -> void:
	var bp: Array = []
	for p in humans():
		if p.zone != "deck" and p.position.y < 2.5 and bp.size() < 6:
			bp.append(Vector4(p.position.x, p.position.y + 0.5, p.position.z - CUT_BACK_STREET, CUT_R_STREET))
	var n := bp.size()
	while bp.size() < 6:
		bp.append(Vector4.ZERO)
	var mats: Array = []
	for b in _spire_street.barriers:
		if b != null and is_instance_valid(b):
			_cut_mats_of(b, mats)
	var sent := [n, bp, mats.size()]
	if sent == _bar_sent:
		return
	_bar_sent = sent
	for m in mats:
		(m as ShaderMaterial).set_shader_parameter("cut_n", n)
		(m as ShaderMaterial).set_shader_parameter("cut_p", bp)
		_bar_mats[m] = true

## The cut-away materials (and their outline passes) on a node and its children.
func _cut_mats_of(n: Node, out: Array) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var list: Array = [mi.material_override]
		if mi.mesh != null:
			for i in mi.mesh.get_surface_count():
				list.append(mi.get_surface_override_material(i))
		for m in list:
			while m != null and _cut_made.has(m) and not out.has(m):
				out.append(m)
				m = (m as Material).next_pass
	for ch in n.get_children():
		_cut_mats_of(ch, out)
var _bar_mats := {}

var _near_mats := {}          # a part's own material -> its copy that also takes the deck's section cut
## Riverlight's tower job (not its tutorials): its screens and walkway take the see-through circle.
func _wrap_site() -> bool:
	return RiverlightDeck.on and not spire and not tutorial and not bowen

func _give_cut(n: Node, near := false) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).material_override == null and (n as MeshInstance3D).mesh != null:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var s := mi.get_surface_override_material(i)
			var cut := _cut_of(s if s != null else mi.mesh.surface_get_material(i), near)
			if cut != null:
				mi.set_surface_override_material(i, cut)
	elif n is GeometryInstance3D:
		var gi := n as GeometryInstance3D
		var src: Material = gi.material_override
		if src == null:
			var mesh: Mesh = null
			if gi is MeshInstance3D:
				mesh = (gi as MeshInstance3D).mesh
			elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh != null:
				mesh = (gi as MultiMeshInstance3D).multimesh.mesh
			if mesh != null and mesh.get_surface_count() > 0:
				src = mesh.surface_get_material(0)
		var cut := _cut_of(src, near)
		if cut != null:
			gi.material_override = cut
	for ch in n.get_children():
		_give_cut(ch, near)

func _cut_of(src: Material, near := false) -> Material:
	if src == null:
		return null
	if _cut_made.has(src):
		return src
	var made: Dictionary = _near_mats if near else _cut_mats
	if made.has(src):
		return made[src]
	if not (src is ShaderMaterial and (src as ShaderMaterial).shader == F.TOON):
		return null
	var m := ShaderMaterial.new()
	m.shader = TOON_CUT
	for k in ["albedo", "emission_color", "rim_amount", "vc_ao"]:
		var v = (src as ShaderMaterial).get_shader_parameter(k)
		if v != null:
			m.set_shader_parameter(k, v)
	var nxt := src.next_pass
	if nxt is ShaderMaterial and (nxt as ShaderMaterial).shader == F.OUTLINE:
		var o := ShaderMaterial.new()
		o.shader = OUTLINE_CUT
		for k in ["color", "thickness"]:
			var v = (nxt as ShaderMaterial).get_shader_parameter(k)
			if v != null:
				o.set_shader_parameter(k, v)
		m.next_pass = o
		made[nxt] = o
		_cut_made[o] = true
	if near:
		m.set_shader_parameter("near_on", true)
		if m.next_pass != null:
			(m.next_pass as ShaderMaterial).set_shader_parameter("near_on", true)
	made[src] = m
	_cut_made[m] = true
	return m

## Render layer for words only the close-ups show (the slump reading): the
## deck view and the street band leave them out, so they're not said twice.
const CLOSE_ONLY := 1 << 10
const TIGHT_MIN := 15.0      # m: the closest the mid-pour deck view comes in
var _tight := 0.0            # 0 whole slab .. 1 framed on the crew and the wet edge

func _update_camera(delta: float) -> void:
	_update_camera_views(delta)
	_pace_views()
	if _card_cam.size() >= 6:
		_card_shoot(delta)
	if _spire_shots != "":
		_spire_shoot()

## Dev, for the tower cards' pictures (assets/cards): `--nopick --site=<site> --cardcam=x,y,z,lx,ly,lz[,fov]`
## holds the camera there over the floor pick's own tower with nothing drawn over it, in the pick's
## golden light; `--cardfloor=N` builds it to that floor (from 0); `--cardart=<file.png>` saves the view
## cut to a card picture's shape and quits. With `--tutorial` it's the water tower, partway through its pour.
var _card_cam := PackedFloat64Array()
var _card_art := ""
var _card_day := false         # `--cardlight=day`: the floor's own light, not the pick's golden hour
var _light_snap := false
var _card_floor := -1
var _card_t := 0.0
var _card_view := ""           # `--cardview=<file.jpg>`: saves the whole view from --cardcam (not a card's cut) and quits

func _card_shoot(delta: float) -> void:
	if not is_instance_valid(selector):
		if not tutorial and not bowen:
			return
	elif phase == "roles":
		if phase_t > 0.5:
			selector.go_site()
			if bowen:
				selector.pick(3)
			elif tutorial:
				selector.pick(2)
			elif _card_floor >= 0:
				selector.show_floor(_card_floor)
		return
	else:
		selector.visible = false
	for n in find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false          # (the HUD, the toolbox talk, anything else drawn over it)
	for n in find_children("*", "Label3D", true, false):
		(n as Label3D).visible = false              # (name tags and signs' floating words)
	_card_t += delta
	camera.h_offset = 0.0
	camera.v_offset = 0.0
	camera.position = Vector3(_card_cam[0], _card_cam[1], _card_cam[2])
	camera.look_at(Vector3(_card_cam[3], _card_cam[4], _card_cam[5]), Vector3.UP)
	if _card_cam.size() > 6:
		camera.fov = _card_cam[6]
	if _card_cam.size() > 7:
		camera.far = _card_cam[7]         # (dev: a cut through the city, looking down: what stands above a height)
	if _roof_file != "":
		_roof_shoot()
		return
	if _card_view != "" and _card_t > 9.0:
		var vimg := get_viewport().get_texture().get_image()
		vimg.convert(Image.FORMAT_RGB8)
		vimg.save_jpg(_card_view, 0.9)
		print("[cardview] " + _card_view)
		_card_view = ""
		get_tree().quit()
		return
	if _card_art != "" and _card_t > 9.0:
		var img := get_viewport().get_texture().get_image()
		var w := img.get_width()
		var h := mini(img.get_height(), int(round(w * 176.0 / 268.0)))
		w = int(round(h * 268.0 / 176.0))
		img = img.get_region(Rect2i((img.get_width() - w) / 2, (img.get_height() - h) / 2, w, h))
		img.save_png(_card_art)
		print("[cardart] " + _card_art)
		_card_art = ""
		get_tree().quit()

## Dev, for the hand of cards' backdrops (assets/cards/roof_*.jpg): `--nopick --site=<site> --roofshot=<file.jpg>`
## (with `--tutorial` for the water tower) stands on top of the finished building looking out, the
## roof's own set under the camera (roof_set.gd), in the pick's golden light; saves the whole view and
## quits. `--roofcam=x,y,z,lx,ly,lz[,fov]` moves it (game coordinates).
var _roof_file := ""
var _roof_cam := PackedFloat64Array()
var _roof_set: Node3D = null

## [camera, look at, fov]: Spire over its pool to the Story Bridge's main span; Riverlight down
## Hamilton Reach; the water tower from its tank top over the reach.
func _roof_pose() -> Array:
	if _roof_cam.size() >= 6:
		return [Vector3(_roof_cam[0], _roof_cam[1], _roof_cam[2]), Vector3(_roof_cam[3], _roof_cam[4], _roof_cam[5]), _roof_cam[6] if _roof_cam.size() > 6 else 50.0]
	if spire:
		var c := SpireSite.centroid(SpireSite.poly("plate"))
		var lv := SpireSite.levels()
		var roof := SpireSite.top_y(lv.size() - 1)
		var br := SpireSite.g([487.9, -73.6])        # (the main span's middle, layout.STORY_BRIDGE)
		# (aimed to the right of the bridge, so it sits left of centre over the pool's edge, as in the photo)
		return [Vector3(c.x, roof + RoofSet.EYE, c.y), Vector3(br.x + 108.0, 70.0, br.y - 74.0), 44.0]
	# (Hamilton: both look up the reach to the city's towers on the skyline, stood off to the side of
	# the hoist's mast; Riverlight from the rail at its roof's edge, the water tower off its tank top)
	var top := level_y(TUT_LAST + 1) if tutorial else level_y(floors())
	if tutorial:
		return [Vector3(-21.0, top + RoofSet.EYE, -21.0), Vector3(418.0, 6.0, -440.0), 46.0]
	return [Vector3(SC.x - 14.6, top + RoofSet.EYE, SC.z - 14.3), Vector3(420.0, -18.0, -430.0), 50.0]

func _roof_shoot() -> void:
	var p := _roof_pose()
	camera.position = p[0]
	camera.look_at(p[1], Vector3.UP)
	camera.fov = p[2]
	if _roof_set == null:
		_roof_set = RoofSet.build(self, p[0], p[1], "pool" if spire else ("tank" if tutorial else "terrace"))
		print("[roofshot] cam=%s look=%s" % [str(p[0]), str(p[1])])
	if _card_t > 9.0:
		var img := get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.save_jpg(_roof_file, 0.9)
		print("[roofshot] " + _roof_file)
		_roof_file = ""
		get_tree().quit()

## Dev: `--spireshots=<dir>` (with --site=spire) saves a set of views of the Spire site partway through
## the first pour it plays (`--spirefill=0.5` for later in the pour), then quits: for checking the
## layout from the air, from Ann St and from the deck without playing to each spot.
var _spire_shots := ""
var _spire_shot_i := -1
var _spire_shot_wait := 0
func _spire_views() -> Array:
	var c := SpireSite.centroid(SpireSite.poly("plate"))
	var dk := deck_top()
	var at := Vector3(c.x, dk, c.y)
	var bc: Vector3 = _spire_b.crew_centre() if _spire_b != null else at
	return [
		["air_ann", at + Vector3(10, 55, 62), at],
		["air_top", at + Vector3(0.1, 75, 3), at],
		["air_back", at + Vector3(-25, 45, -60), at],
		["air_east", at + Vector3(-70, 35, 20), at],
		["air_west", at + Vector3(70, 30, 25), at],
		["pump_far", Vector3(-4, 24, 46), Vector3(20, 1, 4)],
		["bay_low", Vector3(22, 3.2, 13), Vector3(21, 0.8, 4)],
		["pump_far2", Vector3(30, 30, 55), Vector3(20, 1, 4)],
		["street", Vector3(26, 12, 17), Vector3(10, 3, 0)],
		["street_low", Vector3(32, 2.5, 13), Vector3(6, 6, -2)],
		["zone", Vector3(16, 15, 16.5), Vector3(15, 0, 3)],
		["taper", Vector3(-27, 8, 14), Vector3(-8, 0, 4)],
		["bay", Vector3(30, 6, 13), Vector3(22, 1, 3)],
		["zone_w", Vector3(-34, 7, 12), Vector3(0, 1, 4)],
		["zone_e", Vector3(48, 8, 13), Vector3(18, 1, 3)],
		["gate", Vector3(11, 5, 12), Vector3(11, 1.5, 1)],
		["stairs", Vector3(24, 13, 12), Vector3(13, 9, -2)],
		["roof", Vector3(23, base_y + 7, 7), Vector3(13, base_y + 1.5, -3.5)],
		["road_w", Vector3(2, 4, 12), Vector3(-34, -1, 15)],
		["crane", at + Vector3(14, 95, 85), at + Vector3(10, 34, 0)],
		["hsw_far", at + Vector3(0, 30, 0), Vector3(SpireSite.g([560.0, -60.0]).x, -15.0, SpireSite.g([560.0, -60.0]).y)],
		["bridge_far", at + Vector3(0, 30, 0), Vector3(SpireSite.g([470.0, -200.0]).x, 0.0, SpireSite.g([470.0, -200.0]).y)],
		["street_e", Vector3(-22, 6, 14), Vector3(2, 6, -1)],
		["podium", Vector3(4, base_y * 0.5 + 4, 18), Vector3(4, base_y * 0.6, -4)],
		["deck_a", Vector3(4, dk + 16, SpireSite.front_z(4.0) + 16), Vector3(0, dk, SpireSite.front_z(0.0) - 8)],
		["deck_tower", Vector3(22, dk + 7, 6), Vector3(10, dk, -5)],
		["deck_hoist", Vector3(-14, dk + 6, 5), Vector3(-6, dk, -5)],
		["deck_b", at + Vector3(-18, 18, -32), at + Vector3(0, 0, -10)],
		["crew_b", bc + Vector3(-5, 6, -8), bc],
		["crew_b_high", bc + Vector3(-10, 14, -16), bc],
		["far", at + Vector3(120, 90, 190), at],
		# (the boom's column, its opening and the line coming up through the slabs to it)
		["mast", Vector3(SpireSite.mast_xz().x + 9, dk + 8, SpireSite.mast_xz().y + 13), Vector3(SpireSite.mast_xz().x, dk + 4, SpireSite.mast_xz().y)],
		["mast_deck", Vector3(SpireSite.mast_xz().x + 4, dk + 3, SpireSite.mast_xz().y + 5), Vector3(SpireSite.mast_xz().x + 0.5, dk + 0.5, SpireSite.mast_xz().y)],
		["stack", Vector3(SpireSite.mast_xz().x + 10, base_y * 0.6, 24), Vector3(SpireSite.mast_xz().x, base_y * 0.5, SpireSite.mast_xz().y)],
		["line_in", Vector3(LineScript.PIPE_IN.x + 9, 5, 11), Vector3(LineScript.PIPE_IN.x, 1, -3)],
		# (the placing boom itself: side on, and from above the pour)
		["boom", head.global_position + Vector3(34, 6, 12), head.global_position + Vector3(0, -2, 8)],
		["boom_west", head.global_position + Vector3(-30, 8, 20), head.global_position + Vector3(0, -2, 6)],
		["mast_b", Vector3(SpireSite.mast_xz(false).x - 12, dk + 9, SpireSite.mast_xz(false).y - 16), Vector3(SpireSite.mast_xz(false).x, dk + 4, SpireSite.mast_xz(false).y)],
		["mast_b_deck", Vector3(SpireSite.mast_xz(false).x - 5, dk + 3.5, SpireSite.mast_xz(false).y - 6), Vector3(SpireSite.mast_xz(false).x - 0.5, dk + 0.6, SpireSite.mast_xz(false).y)],
		["boom_head", head.global_position + Vector3(7, 5, -6), head.global_position + Vector3(0, 1.5, 2)],
	]

var mast_shot := ""        # dev (--spireshots on a climb day): a moment of it to shoot (mast_climb.gd sets it)
var _mast_shot_i := 0

func _mast_shoot() -> void:
	RenderingServer.render_loop_enabled = true
	for c in get_children():
		if c is CanvasLayer:
			(c as CanvasLayer).visible = false
	var m := SpireSite.mast_xz()
	var foot: float = mast.foot0 + mast.lifted
	var mid: float = (foot + mast.from_head + mast.lifted) * 0.5
	var views := [
		["wide", Vector3(m.x + 16, mid + 6, m.y + 22), Vector3(m.x, mid, m.y)],
		["foot", Vector3(m.x + 4.5, foot + 2.5, m.y + 6), Vector3(m.x, foot + 0.5, m.y)],
		["top", Vector3(m.x + 7, work_y + 9, m.y + 9), Vector3(m.x, work_y + 2, m.y)],
	]
	var v: Array = views[_mast_shot_i / 4]
	camera.h_offset = 0.0
	camera.look_at_from_position(v[1], v[2], Vector3.UP)
	_mast_shot_i += 1
	if _mast_shot_i % 4 == 0:
		DirAccess.make_dir_recursive_absolute(_spire_shots)
		get_viewport().get_texture().get_image().save_png(_spire_shots.path_join("climb_%s_%s.png" % [mast_shot, v[0]]))
		if _mast_shot_i >= views.size() * 4:
			_mast_shot_i = 0
			mast_shot = ""

func _spire_shoot() -> void:
	if spire and phase == "mastclimb" and mast_shot != "":
		_mast_shoot()
		return
	if not spire or phase != "pour" or _filled_ratio() < _spire_shot_fill:
		RenderingServer.render_loop_enabled = false     # (no drawing till then: software GL is slow)
		return
	RenderingServer.render_loop_enabled = true
	var views := _spire_views()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--spireonly="):
			var want := arg.substr(12).split(",")
			views = views.filter(func(v): return want.has(v[0]))
	if _spire_shot_i < 0:
		_spire_shot_i = 0
		_spire_shot_wait = 0
	for c in get_children():
		if c is CanvasLayer:
			(c as CanvasLayer).visible = false
	if _spire_shot_i >= views.size():
		get_tree().quit()
		return
	var v: Array = views[_spire_shot_i]
	camera.h_offset = 0.0
	camera.look_at_from_position(v[1], v[2], Vector3.UP)
	_spire_shot_wait += 1
	if _spire_shot_wait >= 4:
		DirAccess.make_dir_recursive_absolute(_spire_shots)
		get_viewport().get_texture().get_image().save_png(_spire_shots.path_join("%s.png" % v[0]))
		_spire_shot_i += 1
		_spire_shot_wait = 0
var _spire_shot_fill := 0.3

func _update_camera_views(delta: float) -> void:
	# Who's up top and who's down on the street. While the deck's low, one
	# camera takes in everyone. Once it's up past SPLIT_Y with people at both
	# heights, the screen splits: the deck on top, a street band along the
	# bottom. Anyone partway up the ladder gets a marker on the line between
	# the two, and their own close-up while they work.
	var up: Array = []
	var down: Array = []
	var mid: Array = []
	var cab_p = CabSeat.holder(self)
	for p in humans():
		if p == cab_p:
			continue   # (up in the crane cab: the camera stays on the load, as the doggers see it)
		match _height_group(p):
			"deck": up.append(p)
			"street": down.append(p)
			_: mid.append(p)
	# Split when the deck and the street are far apart, by height (up the
	# building) or by distance (the truck bay's 20 m from the deck even on
	# level 1): one camera over both shrinks everyone to specks
	var apart := false
	if not up.is_empty() and not down.is_empty():
		var ua := Vector3.ZERO
		for p in up:
			ua += p.position
		ua /= up.size()
		var da := Vector3.ZERO
		for p in down:
			da += p.position
		da /= down.size()
		# (once it's split it stays split till they're well back together:
		# on the line, it used to open and close over and over)
		var slack := 0.8 if _split > 0.0 else 1.0
		apart = work_y >= SPLIT_Y * slack or ua.distance_to(da) > SPLIT_DIST * slack
	# (and not while the slab report's up: it needs the whole screen)
	var split_on: bool = Settings.value("split")
	var want_split := split_on and apart and not skyline and not (phase in ["roles", "select", "topout", "screed", "sign", "cure"])
	_split = move_toward(_split, 1.0 if want_split else 0.0, delta * 1.4)
	var split_e := ease(_split, -1.8)
	var main_follow: Array = []
	var away: Array = []
	if want_split or _split > 0.5:
		main_follow = up
		away = mid
	else:
		# One camera for all: everyone in frame while it's low enough
		# (with the split turned off, one camera pulls back over everyone)
		main_follow = up + down if (not apart or not split_on) else up
		for p in humans():
			if not main_follow.has(p) and p != cab_p:
				away.append(p)
		if main_follow.is_empty() and not away.is_empty():
			main_follow = [away[0]]
			away.remove_at(0)
	var focus := Vector3(SC.x * 0.5, work_y + 3.0, SC.z * 0.5)
	var spread := 0.0
	# What the deck view has to keep in: the people up there, and the bin
	# while the boom's putting slurry or washout in it
	var pts: Array = []
	for p in main_follow:
		pts.append(p.position)
	if phase == "pour" and ops != null and ops.wants_bin() and not main_follow.is_empty() and main_follow[0].zone == "deck":
		pts.append(ops.bin_world())
	# A climb day: the camera's on the climb only when someone it follows is
	# working it (or nobody's playing). Anyone else (the screeder off on the
	# smoko run, the truck hand at the laydown and the pin bags) is followed
	# like any other day, with where their job wants them kept in the shot.
	var climb_frame := false
	if climb.active:
		climb_frame = main_follow.is_empty()
		for p in main_follow:
			if p.busy in ["rigger", "mate", "dogman"] or p.busy in climb.TAG_KEYS:
				climb_frame = true
		if not climb_frame:
			for p in main_follow:
				var dest := _job_dest(p, 30.0 if p.zone == "deck" else 45.0)
				if dest.x != INF:
					pts.append(dest)
				# (up on the deck, the section coming in stays in the shot too)
				if _height_group(p) == "deck" and climb.focus_point().distance_to(p.position) < 26.0:
					pts.append(climb.focus_point())
	# Mid-pour, the deck view's on the crew and the wet edge (where the hose
	# is putting it in), not the whole slab: the whole slab's for the start
	# and the end
	var tight: bool = phase == "pour" and ops != null and ops.primed and _filled_ratio() < 1.0 and not ops.busy() \
			and not climb.active and not main_follow.is_empty() and main_follow[0].zone == "deck"
	_tight = move_toward(_tight, 1.0 if tight else 0.0, delta * 0.5)
	if tight:
		pts.append(discharge())
	if pts.size() > 0:
		var avg := Vector3.ZERO
		for q in pts:
			avg += q
		avg /= pts.size()
		for q in pts:
			spread = maxf(spread, (q - avg).length())
		focus = focus.lerp(avg + Vector3(0, 2.5, 0), lerpf(0.72, 1.0, _tight) if main_follow[0].zone == "deck" else 1.0)
	# Closer in on the people playing: one person gets a tighter shot, a few
	# get pulled back just enough to keep them all in
	var dist := maxf(cam_dist * 0.82, spread * 1.6 + 10.0) if pts.size() > 1 else cam_dist * 0.82
	# (tight: only as far back as the crew and the hose need, chibis big)
	var close_d := clampf(spread * 1.5 + 9.0, TIGHT_MIN * cam_dist / 32.0, cam_dist * 0.82)
	dist = lerpf(dist, minf(dist, close_d), ease(_tight, -1.8))
	# (split, the deck view's only the top two-thirds of the screen: back off
	# a little so its near edge isn't lost behind the street band)
	dist *= 1.0 + 0.22 * ease(_split, -1.8)
	# (never so far out that the crew are specks on a TV)
	dist = minf(dist, maxf(DIST_MAX if split_on else 70.0, cam_dist * 0.82))   # (the mouse wheel can still pull back)
	if climb_frame:
		focus = focus.lerp(climb.focus_point(), 0.65)
		dist = minf(cam_dist, 27.0)
	var mast_view := false
	if phase == "mastclimb" and mast != null and mast.active:
		# (Spire's climb day: on whatever's happening now: the crane's load, the job up on the column or
		# down the ladder, the column's foot while it's lifted; whoever's followed stays in the shot)
		var mf: Array = mast.focus()
		if main_follow.is_empty() and cab_p != null and mast.has_method("cab_focus"):
			mf = mast.cab_focus()   # (only the cab's person playing: the hook and the load, not the ladder)
		var gap: float = (focus - (mf[0] as Vector3)).length() if not main_follow.is_empty() else 0.0
		# (someone a long way from it, down on the street or halfway up the ladder, keeps their own
		# camera: half way between them and the job shows neither. John, 22 Nov)
		if mf.size() > 3 and bool(mf[3]) and main_follow.all(func(q): return q.position.y < work_y - 1.0):
			# (the install day's legs, pads and wedges on the floor below: right in on them, when everyone
			# followed is down there under the deck. Anyone up on the deck stays in the shot: a top rigger
			# or a dogger swapped in mid-job was left off screen, 28 Nov role swap test)
			focus = mf[0]
			dist = float(mf[1])
			mast_view = bool(mf[2])
		elif gap < MAST_VIEW_GAP:
			focus = focus.lerp(mf[0], 0.6 if not main_follow.is_empty() else 1.0)
			dist = clampf(maxf(float(mf[1]), gap * 1.1 + spread * 1.2 + 8.0), 12.0, 44.0)
			mast_view = bool(mf[2])
	if mast_view != _mast_view_was:
		# (jobs inside the building: round to look straight in along the section slot, and low, so
		# the floors over the job don't hide it)
		if mast_view:
			_yaw_before_mast = cam_yaw
			_pitch_before_mast = cam_pitch
		else:
			cam_yaw = _yaw_before_mast
			cam_pitch = _pitch_before_mast
		_mast_view_was = mast_view
	if mast_view:
		cam_yaw = lerp_angle(cam_yaw, 0.06, minf(1.0, delta * 2.0))
		cam_pitch = lerpf(cam_pitch, 0.2, minf(1.0, delta * 2.0))
	var guiding: bool = climb_frame and climb.stage == "guide"
	if guiding and not _dog_view and climb.stage_t < 0.1:
		_dog_view = true
		_yaw_before = cam_yaw
		_pitch_before = cam_pitch
	if _dog_view:
		if guiding:
			# From the south-south-east: the load, the tower and the dogman
			# (and their hand signals) side by side, nothing in front of them
			cam_yaw = lerp_angle(cam_yaw, 0.3, minf(1.0, delta * 2.0))
			cam_pitch = lerpf(cam_pitch, 0.5, minf(1.0, delta * 2.0))
			# Framed on the dogman, the load and the landing together, and
			# back far enough that none of them ever leaves the shot
			var fr: Array = climb.guide_frame()
			focus = fr[0]
			dist = clampf(float(fr[1]) * 2.4 + 9.0, 18.0, 42.0)
		else:
			cam_yaw = _yaw_before
			cam_pitch = _pitch_before
			_dog_view = false
	if phase == "select" or phase == "roles":
		focus = Vector3(4, 10, 0) + (Vector3(SC.x, 0, SC.z) if not tutorial else Vector3.ZERO) * 0.5
		dist = 60.0 if tutorial else 72.0
		if _menu_yaw == INF:
			_menu_yaw = cam_yaw
		var sel_ok: bool = is_instance_valid(selector)
		if phase == "roles" and sel_ok and selector.page == "tower":
			# The tower pick: a slow turn round the site, the card over the bottom left
			# a 3/4 view of the tower, its whole height in the right half of the screen, beside the card
			var tower := Vector3(SC.x, 0, SC.z)
			var high := 14.0
			if spire:
				var pc := SpireSite.centroid(SpireSite.poly("plate"))
				tower = Vector3(pc.x, 0, pc.y)
				high = level_y(0) + 14.0      # the podium, the deck and the core with its jump form
			dist = 60.0 + high * 1.7
			var look_y := high * 0.5
			var want_pitch := 0.3
			if spire:
				# (Spire's deck is down among taller neighbours: from above their roofs, 33 degrees down)
				dist = 150.0
				look_y = level_y(0)
				want_pitch = 0.58
			var right := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
			focus = tower + Vector3(0, look_y, 0) - right * dist * (0.3 if spire else 0.2)
			cam_pitch = lerpf(cam_pitch, want_pitch, minf(1.0, delta * 1.5))
			cam_yaw += delta * 0.05
		elif phase == "roles" and sel_ok:
			# The cold open: in from high over the river, then a slow turn
			# around the site behind the hat rack
			var e: float = selector.open_e
			dist = lerpf(190.0, dist, ease(clampf(selector.open_t / (selector.OPEN_T + 0.7), 0.0, 1.0), -2.2))
			focus.y = lerpf(18.0, focus.y, e)
			if not autotest:
				cam_yaw += delta * 0.045
		elif phase == "select" and sel_ok:
			# The site page: side on from the street, close on the deck of
			# the floor picked (the induction: back out over the whole site)
			var fp: int = selector.floor_pick()
			cam_yaw = lerp_angle(cam_yaw, 0.0 if fp >= 0 else _menu_yaw, minf(1.0, delta * 2.5))
			if fp >= 0:
				focus = Vector3(1.6, _menu_deck_y(fp) + 0.5, -4.0 + ((SpireSite.front_z(1.6) - 2.0) if spire else 0.0))
				dist = 21.0
	if phase == "sign":
		# (straight down onto the wet square they're signing)
		focus = ink_centre()
		dist = 9.0
	var pitch := cam_pitch
	if spire and not skyline:
		# (mid-pour, the section tilt: lower, looking in across the deck's section cut. DeckSection)
		pitch = DeckSection.pitch(cam_pitch, _tight)
	if phase == "select" and is_instance_valid(selector) and selector.floor_pick() >= 0:
		# (side on, so the floors read one above the other)
		pitch = lerpf(cam_pitch, 0.07, ease(_menu_shift, -1.8))
	if skyline:
		var top := maxf(head.position.y, level_y(k + 1))
		# (the whole of Riverlight, both wings)
		focus = (Vector3.ZERO if tutorial else -REAL_ORIGIN) + Vector3(0, top * 0.45, -8.0)
		dist = maxf(110.0, top * 2.4)
		if handover != null and sky_zoom == 1:
			# The handover: round to the street side, over the forecourt
			# where the hardstand was, the tower behind it
			cam_yaw = lerp_angle(cam_yaw, 0.32, minf(1.0, delta * 1.2))
			cam_pitch = lerpf(cam_pitch, 0.4, minf(1.0, delta * 1.2))
			pitch = cam_pitch
			focus = Vector3(18.0, top * 0.22, 2.0)
			dist = 62.0
		elif sky_zoom == 2:
			# the neighbourhood: the estate, the park, the golf course, the reach
			focus.y = top * 0.2
			dist = 420.0
			pitch = maxf(cam_pitch, 0.55)
		elif sky_zoom >= 3:
			# out over the river: Bulimba, the Gateway Bridge, the city up the river
			focus.y = 0.0
			dist = 1500.0
			pitch = maxf(cam_pitch, 0.75)
	cam_focus = cam_focus.lerp(focus, minf(1.0, delta * 2.5))
	if not skyline and phase in ["pour", "climb", "mastclimb", "columns", "deck", "inspect"]:
		# (never inside the boom, its tower or the crane's mast: in past them, or up over them. cam_clear.gd)
		var fit: Vector2 = cam_clear.fit(self, delta, cam_focus, cam_yaw, pitch, dist)
		dist *= fit.x
		pitch = minf(1.35, pitch + fit.y)
	var off := Vector3(sin(cam_yaw) * cos(pitch), sin(pitch), cos(cam_yaw) * cos(pitch)) * dist
	var want := cam_focus + off
	camera.position = camera.position.lerp(want, minf(1.0, delta * (8.0 if cam_clear.blocked_by != "" else 3.0))) if _frames > 2 else want
	if not _shot_cam.is_empty():
		cam_focus = _shot_cam[0]
		camera.position = cam_focus + off.normalized() * float(_shot_cam[1])
	camera.look_at(cam_focus, Vector3.UP)
	if _fly_on and _shot_cam.is_empty():
		_fly_camera()
	if not _tour.is_empty() and _shot_cam.is_empty():
		if phase == "inspect":
			_tour_camera(delta, want)
		else:
			_tour_end()
	_film_stay(delta, phase == "select" and _shot_cam.is_empty())
	if _shot_cam.is_empty() and (phase == "roles" or phase == "select") and is_instance_valid(selector):
		if not TowerHand.arrival.is_empty() and (selector.page == "arrive" or selector.arriving):
			_hand_veil_set(0.0)
			_arrive_camera(delta, want)
		elif selector.page == "tower" or (selector.page == "crew" and selector.wants_tower_page()):
			_hand_camera(delta)      # (the join, the jobs and the hand: up the river, no site yet)
		else:
			_hand_veil_set(0.0)
		# (the Brisbane fly-over behind the crew page, from when the high open's still eases off)
		var film_on: bool = selector.page == "crew" and selector.wants_tower_page() and TowerHand.arrival.is_empty() and _high_done and (_high == null or _high_t >= _high_hold)
		if (film_on or _open_film != null) and OpenFilm.available():
			if _open_film == null:
				_open_film = OpenFilm.new()
			if not _open_film.update(self, delta, film_on):
				_open_film = null
	else:
		_hand_veil_set(0.0)
	# The deck view shifts up into the top part of the screen as the band opens
	# (on the equipment tour, by how far off the thing it's looking at is)
	camera.v_offset = -0.34 * split_e * float(_tour.get("look_d", camera.position.distance_to(cam_focus))) * tan(deg_to_rad(camera.fov * 0.5))
	_menu_shift = move_toward(_menu_shift, 1.0 if phase == "select" else 0.0, delta * 1.6)
	camera.h_offset = 0.0
	_menu_frame_crew(delta)
	_update_menu_floors(delta)
	_update_photo()
	_update_band(delta, down, mid, split_e)
	# Shake is a smooth low wobble, capped, and can be turned off with F2
	var w: float = line.wear if line and line.fail_i >= 0 and line.pumping else 0.0
	var s_amt := minf(0.22, shake * 0.22 + w * w * 0.05) if shake_on else 0.0
	if s_amt > 0.0:
		var t := phase_t
		camera.position += Vector3(sin(t * 9.1 + 0.3) + 0.5 * sin(t * 17.3), sin(t * 8.3 + 1.7) + 0.5 * sin(t * 15.1 + 0.4), sin(t * 7.7 + 2.9)) * s_amt * 0.6

	# Picture-in-picture: close-ups of hands at work first (a clamp being
	# remade, a pin being driven, a slump test), then anyone off the deck
	var views: Array = []
	for p in humans():
		var f: Vector3 = work_focus(p)
		# (the street band already has the street close: no pop-up needed)
		if f.x != INF and not (_split > 0.5 and _height_group(p) == "street" and _slump_of(p) == null):
			views.append({"p": p, "focus": f, "close": true})
	# A failing clamp or a blocked pipe halfway up the tower gets its own view,
	# when it's a person who has to go and fix it (a bot's work gets none)
	var pump_op = crew.crew.get("pump")
	if phase == "pour" and line != null and pump_op != null and not pump_op.bot:
		var j: int = line.fix_i if line.fix_i >= 0 else line.fail_i
		var spot := Vector3.INF
		var what := ""
		if j >= 0:
			spot = line.clamps[j]["pos"]
			what = "C%d %s" % [j + 1, "BURST" if line.burst else ("BLOCKED PIPE" if line.job_kind == "block" else ("WEEPING" if line.job_kind == "" else "BEING SWAPPED"))]
		elif line.blocked and line.block_found and line.block_s >= 0:
			spot = line.clamps[line.block_s]["pos"]
			what = "BLOCKED PIPE above C%d" % (line.block_s + 1)
		if spot.x != INF:
			var seen := false
			for v in views:
				if (v["focus"] as Vector3).distance_to(spot) < 1.0:
					seen = true
			if not seen:
				views.push_front({"p": null, "focus": spot, "close": true, "label": "%s · %d m up" % [what, int(spot.y)]})
	if autotest and crew.humans().is_empty():
		away.clear()
	for p in away:
		var already := false
		for v in views:
			if v["p"] == p:
				already = true
		if not already:
			views.append({"p": p, "focus": p.position + Vector3(0, 1.2, 0), "close": false})
	# Each close-up is a zoom-in that pops up over the spot where the work is,
	# in whichever view shows it (the deck view, or the street band when
	# split), sized to the screen, kept inside that view and clear of the
	# others and of the pump. Anyone off the screen gets a small view in the
	# deck view's bottom right corner instead.
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var ph := clampf(vs.y * 0.2, 120.0, 230.0)
	var taken: Array = []
	# (a fault's call-out on the kit round the screen is never covered)
	if hud.assembly_on and hud.assembly.fault_rect.has_area():
		taken.append(hud.assembly.fault_rect.grow(40.0))
	var pump_spot := _pop_spot(line.PUMP_POS + Vector3(0, 1.5, 0), true) if line != null else {}
	if not pump_spot.is_empty() and pump_spot["seen"]:
		taken.append(Rect2(pump_spot["pt"] - Vector2(110, 90), Vector2(220, 170)))
	# (and never over the people themselves: the slump close-up sat on P1. Round 6)
	for hp in humans():
		var head: Vector3 = (hp as Node3D).global_position + Vector3(0, 1.0, 0)
		if not camera.is_position_behind(head):
			taken.append(Rect2(camera.unproject_position(head) - Vector2(80, 130), Vector2(160, 220)))
	var corner_x := vs.x - 16.0
	for i in insets.size():
		var inset: Dictionary = insets[i]
		var box: SubViewportContainer = inset["box"]
		box.visible = i < views.size() and not skyline and phase != "roles" and phase != "select"
		var guide = inset["guide"]
		guide.visible = false
		if not box.visible:
			inset["key"] = null
			continue
		var v: Dictionary = views[i]
		var slump_view: bool = v["close"] and _slump_of(v["p"]) != null
		var sz := Vector2(ph * 1.6, ph) * (1.2 if slump_view else 1.0)
		var r := Rect2()
		if v["close"]:
			var street: bool = (v["focus"] as Vector3).y < 2.5 if v["p"] == null else _height_group(v["p"]) == "street"
			var spot := _pop_spot(v["focus"], street)
			var region: Rect2 = spot["region"]
			var gh := 0.0
			if slump_view:
				var sl = _slump_of(v["p"])
				guide.steps = line.slump.GUIDE.map(func(g): return g[1])
				guide.at = line.slump.guide_index(sl)
				guide.text = line.slump.guide_text(sl)
				guide.accent = UI.ROLE.get(v["p"].role, Color.WHITE)
			# (a short view: the zoom-in shrinks to fit inside it)
			for pass_i in 2:
				gh = guide.fit(sz.x) if slump_view else 0.0
				var k := minf(1.0, minf(region.size.y / (sz.y + gh), region.size.x / sz.x))
				if k >= 0.999:
					break
				sz *= k
			var whole := _place_pop(spot["pt"], Vector2(sz.x, sz.y + gh), region, taken)
			taken.append(whole)
			r = Rect2(whole.position + Vector2(0, gh), sz)
			if slump_view:
				guide.position = whole.position
				guide.visible = true
		else:
			sz = Vector2(ph * 1.3, ph * 0.8)
			var bottom := vs.y - 16.0 - _band_h
			r = Rect2(Vector2(corner_x - sz.x, bottom - sz.y), sz)
			corner_x -= sz.x + 14.0
			taken.append(r)
		box.set_anchors_preset(Control.PRESET_TOP_LEFT)
		box.position = r.position
		box.size = r.size
		(inset["badge"] as Control).position = Vector2(6, sz.y - 76)
		inset["badge"].max_w = sz.x - 12.0
		var p = v["p"]
		var cam: Camera3D = inset["cam"]
		var target: Vector3 = v["focus"]
		var eye: Vector3
		var lab: Label = inset["label"]
		# Close-ups leave out the floating labels and glyphs (layer 2); the
		# small views of someone off screen keep the name tags but not the
		# button glyphs (layer 4), which are sized for the main camera and
		# would fill the view: the badge in the corner shows the button
		cam.cull_mask = (1 | CLOSE_ONLY) if v["close"] else (0xFFFFF & ~8 & ~CLOSE_ONLY)
		cam.fov = 42.0 if v["close"] else 55.0
		if v["close"]:
			# Look at the work from outside, a couple of metres off
			var out := Vector3(target.x - LAT_X, 0, target.z)
			if out.length() < 0.3:
				out = Vector3(0.3, 0, 1.0)
			eye = target + out.normalized() * 2.4 + Vector3(0, 0.9, 0)
			var sl = _slump_of(p)
			if sl != null:
				# The slump test: low and side on, cone, tape and all
				eye = line.slump.eye(sl)
			elif climb.active and climb.stage == "pin":
				# Side on to the hammer swing, from the hammer-arm side
				eye = climb.close_eye(target, p)
			elif p != null and p.zone == "ladder" and line.fix_i >= 0 and line.joint_near(p) == line.fix_i:
				# A clamp job: further out and off to the side, the wedge side of the clamp
				# square on and the worker's hammer arm beside it, not their face (John, 4 Dec)
				eye = target + Vector3(-1.2, 1.0, 2.0)
			elif p != null and p.zone == "ladder":
				eye = target + Vector3(-0.5, 0.45, 1.6)
			elif p != null and p.zone == "ground":
				eye = target + Vector3(-0.3, 1.1, 1.9)
			lab.text = v.get("label", _who(p) if p != null else "")
			if sl != null:
				lab.text = line.slump.caption(sl)
		else:
			eye = target + Vector3(-4.0, 8.5, -9.0)
			if p.zone == "hoist":
				eye = target + Vector3(6.0, 3.0, 7.0)
			if p.zone == "ladder":
				eye = target + Vector3(6.5, 1.0, 5.5)
			var where := {"ladder": "  ·  %d m up" % int(p.position.y), "hoist": "  ·  %d m" % int(p.position.y)}
			lab.text = _who(p) + where.get(p.zone, "")
		# The name chip wraps rather than running off the side of the box
		var cap_w := sz.x - 44.0
		var cap_font: Font = lab.get_theme_font("font")
		if cap_font.get_string_size(lab.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x > cap_w:
			lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lab.custom_minimum_size.x = cap_w
		else:
			lab.autowrap_mode = TextServer.AUTOWRAP_OFF
			lab.custom_minimum_size.x = 0.0
		(inset["chip_node"] as Control).reset_size()
		# (the slump test's guide strip on top says it all: no name chip)
		(inset["chip_node"] as Control).visible = not slump_view
		# Framed in the colour of the job it's watching (the pump operator's colour, who fixes it, for a
		# failing clamp or pipe)
		var role_col: Color = UI.ROLE.get(p.role, Color.WHITE) if p != null else UI.ROLE["pump"]
		# (only when it changes: setting a style box re-lays its panel out)
		if (inset["frame"] as StyleBoxFlat).border_color != role_col:
			(inset["frame"] as StyleBoxFlat).border_color = role_col
		if (inset["chip"] as StyleBoxFlat).bg_color != role_col:
			(inset["chip"] as StyleBoxFlat).bg_color = role_col
		(inset["icon"] as TextureRect).texture = Icons.texture(p.role if p != null else "pump", 64)
		# The player's own button cue, for timing what they see in here
		var badge = inset["badge"]
		badge.dot_color = role_col
		# (every button they have, stacked: the truck hand's A, X and B)
		var list: Array = []
		if p != null and (not p.bot or _bot_badges):
			for cu in p.cues:
				var one: Array = (cu as Array).duplicate()
				if slump_view and list.is_empty() and p.cues.size() == 1:
					one[1] = ""   # (just the button: the guide strip says the step. Not at the call: A is "use it", one of three)
				list.append(one)
		badge.show_cues(list)
		var key := str(v["close"]) + str(p)
		if climb.active and climb.stage == "pin" and v["close"]:
			key += climb.cut_key(p)   # cut to the new angle when the job changes
		if v["close"] and _slump_of(p) != null:
			key += "slump" + str(line.slump.step_of(_slump_of(p)) in ["measure", "done"])
		if inset.get("key") != key or cam.position.distance_to(eye) > 20.0:
			cam.position = eye
		else:
			cam.position = cam.position.lerp(eye, minf(1.0, delta * 4.0))
		inset["key"] = key
		cam.look_at(target, Vector3.UP)
		# Close-ups clip away only what's right at the lens (a hard hat going
		# past); the tower, the riser or the hoist in front of the work get the
		# soft see-through circle round it instead (_update_see_through)
		cam.near = clampf(cam.position.distance_to(target) - 1.2, 0.05, 1.4) if v["close"] else 0.05
		if v["close"] and _slump_of(p) != null:
			cam.near = 0.3   # (nothing in the way: the whole plate's in shot)
		if v["close"]:
			if p != null and p.zone == "ladder" and line.fix_i >= 0 and line.joint_near(p) == line.fix_i:
				# (a clamp swap: the riser pipe the clamp's on is the work too, so the cut starts in
				# front of it instead of dotting it grey. John, 4 Dec)
				_close_targets.append(target + (cam.position - target).normalized() * 0.9)
			else:
				_close_targets.append(target)
	_update_gauge_pop()

# ------------------------------------------------------------------ autotest

const PAUSE_SHOTS := {"smoko0": ["main", 0], "smoko1": ["main", 1], "smoko2": ["main", 2], "smoko5": ["main", 5],
	"smokoset": ["settings", 1], "smokoset2": ["settings", 12], "smokosound": ["sound", 2], "smokoswap": ["swap", 0]}

func _next_pause_shot() -> String:
	for key in PAUSE_SHOTS:
		if key in _shot_only and not _shots_taken.has(key):
			return key
	return ""

func _maybe_shot() -> void:
	# Dev only. Rendering is switched off between shots so a software
	# renderer can fast-forward through the level.
	var key := ""
	var p2 = crew.crew["line"]
	var pp = crew.crew["pump"]
	var p3 = crew.crew["poker"]
	var sc = crew.crew["screed"]
	if "startevery" in _shot_only and phase == "pour" and ops != null and ops.STEPS.has(ops.stage) and not _shots_taken.has("every_start%d_%03d" % [k, int(phase_t)]):
		key = "every_start%d_%03d" % [k, int(phase_t)]
	elif "binevery" in _shot_only and ops != null and ops.wants_bin() and not _shots_taken.has("every_bin%d_%03d" % [k, int(phase_t / 1.5)]):
		key = "every_bin%d_%03d" % [k, int(phase_t / 1.5)]
	elif "every" in _shot_only and phase in ["setup", "pour", "climb", "mastclimb"] and not _shots_taken.has("every_%s_%03d" % [phase, int(phase_t / 6.0)]):
		key = "every_%s_%03d" % [phase, int(phase_t / 6.0)]
	elif "spike" in _shot_only and line != null and line.spike_on and line.spike_t > 0.25 and not _shots_taken.has("spike"):
		key = "spike"
	elif "midpour" in _shot_only and phase == "pour" and _tight > 0.95 and _filled_ratio() > 0.35 and not _shots_taken.has("midpour"):
		key = "midpour"
	elif "trans1" in _shot_only and _split > 0.2 and _split < 0.5 and not _shots_taken.has("trans1"):
		key = "trans1"
	elif "trans2" in _shot_only and _split > 0.45 and _split < 0.75 and not _shots_taken.has("trans2"):
		key = "trans2"
	elif "trans3" in _shot_only and _split > 0.75 and _split < 0.98 and not _shots_taken.has("trans3"):
		key = "trans3"
	elif "handsigns" in _shot_only and phase == "pour" and _filled_ratio() > 0.12 and not _shots_taken.has("handsigns") and _signs_demo():
		key = "handsigns"
	elif "split" in _shot_only and phase == "pour" and _split >= 1.0 and _filled_ratio() > 0.3 and not _shots_taken.has("split"):
		key = "split"
	elif "docket" in _shot_only and phase == "pour" and line != null and line.needs_check() != null and line.needs_check()["checked"] and line.needs_check()["state"] == "bay" and line.right_call(line.needs_check()) != "use" and not _shots_taken.has("docket"):
		key = "docket"
	elif "tutorial" in _shot_only and tutorial and phase == "pour" and _filled_ratio() > 0.45 and not _shots_taken.has("tutorial"):
		key = "tutorial"
	elif "tag2" in _shot_only and climb.active and climb.stage == "guide" and climb._steady_t > 1.0 and not _shots_taken.has("tag2"):
		key = "tag2"
	elif "dogin" in _shot_only and climb.active and climb.stage == "guide" and climb.stage_t > 9.0 and not _shots_taken.has("dogin"):
		key = "dogin"
	elif "handson" in _shot_only and climb.active and climb.stage == "guide" and climb.hands and not _shots_taken.has("handson"):
		key = "handson"
	elif "smokovan" in _shot_only and climb.active and climb.smoko._buy > 0.8 and not _shots_taken.has("smokovan"):
		key = "smokovan"
	elif "smokohand" in _shot_only and climb.active and climb.smoko.stage == "back" and sc.zone == "deck" and climb.smoko.owed.size() < 5 and not _shots_taken.has("smokohand"):
		key = "smokohand"
	elif "climbwash" in _shot_only and climb.active and line.wash.climb_dirty and climb.stage == "fly" and not _shots_taken.has("climbwash"):
		key = "climbwash"
	elif "sling" in _shot_only and climb.needs_sling() and climb.sling_prog > 0.5 and not _shots_taken.has("sling"):
		key = "sling"
	elif "layout" in _shot_only and phase == "pour" and line != null and line.bay_truck != null and line.staged != null and _filled_ratio() > 0.2 and not _shots_taken.has("layout"):
		key = "layout"
	elif _pump_area_shot() != "":
		key = _pump_area_shot()
	elif "startup" in _shot_only and ops != null and ops.stage == "slurry_out" and ops.left < ops.SLURRY * 0.6 and not _shots_taken.has("startup"):
		key = "startup"
	elif "spray" in _shot_only and lead_hand.who != null and lead_hand.shouting() and not _shots_taken.has("spray"):
		key = "spray"
	elif "spray2" in _shot_only and _shots_taken.has("spray") and lead_hand.who != null and lead_hand.shouting() and lead_hand.on_t > 9.0 and not _shots_taken.has("spray2"):
		key = "spray2"
	elif "agebay" in _shot_only and phase == "pour" and line.needs_check() != null and not line.needs_check()["checked"] and line.needs_check()["state"] == "bay" and not _shots_taken.has("agebay"):
		key = "agebay"
	elif "chute" in _shot_only and phase == "pour" and _chute_demo() and not _shots_taken.has("chute"):
		key = "chute"
	elif "oldload" in _shot_only and phase == "pour" and line.too_old_queued() != null and not _shots_taken.has("oldload"):
		key = "oldload"
	elif "washout" in _shot_only and ops != null and ops.stage == "push" and ops.left < ops.WATER * 0.8 and not _shots_taken.has("washout"):
		key = "washout"
	elif "tank" in _shot_only and ops != null and ops.stage == "valve" and ops.hold > 0.4 and not _shots_taken.has("tank"):
		key = "tank"
	elif "hose" in _shot_only and phase == "pour" and hose_holder != null and line.pumping and _filled_ratio() > 0.3 and not _shots_taken.has("hose"):
		key = "hose"
	elif "pinbag" in _shot_only and line != null and line.hook["kind"] == "pins" and line.hook["y"] > 4.0 and not _shots_taken.has("pinbag"):
		key = "pinbag"
	elif "staff" in _shot_only and screed != null and screed._spin_t > 1.0 and phase in ["pour", "climb", "inspect"] and not _shots_taken.has("staff"):
		key = "staff"
	elif "remote" in _shot_only and phase == "pour" and line != null and line.fix_i >= 0 and line._step_name() == "depress" and line.reversing_seen and not _shots_taken.has("remote"):
		key = "remote"
	elif "highlow" in _shot_only and phase == "pour" and speed_advice["want"] != "" and speed_advice["level"] >= 1 and _filled_ratio() > 0.2 and not _shots_taken.has("highlow"):
		key = "highlow"
	elif "cut" in _shot_only and phase == "pour" and _cut_showing(Vector3(head.position.x, head.position.y - 2.0, head.position.z)) and not _shots_taken.has("cut"):
		key = "cut"
	elif "cuthoist" in _shot_only and phase == "pour" and _cut_showing(Vector3(hoist_mast.position.x, work_y, hoist_mast.position.z)) and not _shots_taken.has("cuthoist"):
		key = "cuthoist"
	elif west != null and phase == "pour" and _west_shot() != "":
		key = _west_shot()
	elif phase == "pour" and crane_day.shot_key(_shot_only, _shots_taken) != "":
		key = crane_day.shot_key(_shot_only, _shots_taken)
	elif phase == "select":
		# (asked for by name, it waits for the camera to get to the floor)
		if not _shots_taken.has("select"):
			key = "select" if not ("select" in _shot_only) or phase_t > 3.0 else ""
		elif "selectlate" in _shot_only and selector.site_dawdle() > 0.92:
			# (the mound over the edge, just before it starts itself)
			key = "selectlate"
	elif phase == "roles" and wants_cold_open():
		key = "coldopen" if selector.open_t > 3.5 else ""
	elif phase == "roles":
		key = "roles" if not ("roles" in _shot_only) or selector.crew_t > 1.2 else ""
	elif climb.active and climb.stage == "wreck" and climb.stage_t > 0.25:
		key = "wreck"
	elif phase == "pour" and line.hook["state"] == "rising" and line.hook["y"] > 3.0 and not _shots_taken.has("haul"):
		key = "haul"
	elif phase == "pour" and k == 1 and _filled_ratio() > 0.6 and "pause" in _shot_only and not _shots_taken.has("pause"):
		key = "pause"
	elif phase == "pour" and _filled_ratio() > 0.6 and _next_pause_shot() != "":
		key = _next_pause_shot()
	elif phase == "pour" and k == 1 and _filled_ratio() > 0.45:
		key = "pour"
	elif phase == "pour" and line.fail_i >= 0 and line.wear > 0.2 and not _shots_taken.has("clamp"):
		key = "clamp"
	elif phase == "pour" and p2 != null and p2.zone == "ladder" and line.fix_i >= 0 and line._step_name() == "depress" and line.joint_near(p2) == line.fix_i and "depress" in _shot_only:
		key = "depress"
	elif phase == "pour" and p2 != null and p2.zone == "ladder" and line.job_kind != "" and line._step_name() in ["clean", "kit", "close"]:
		key = "ladder"
	elif phase == "pour" and p3.tool == "poker" and poker._state(p3)["state"] == "in" and poker._state(p3)["t"] > 0.5 and k >= 2 and _filled_ratio() > 0.35:
		key = "poker"
	elif phase == "pour" and line.needs_check() != null and line.needs_check()["state"] == "check" and line.needs_check().has("sl") and _slump_shot(line.needs_check()["sl"]) != "":
		key = _slump_shot(line.needs_check()["sl"])
	elif phase == "pour" and line.bay_truck != null and line.bay_truck["state"] == "pour" and line.staged != null and k >= 2:
		key = "trucks"
	elif phase == "pour" and sc.tool == "screed" and sc.action_held() and k >= 1 and _filled_ratio() > 0.5:
		key = "screed"
	elif phase == "pour" and k >= 1 and _sign_count >= 3 and _sign_red:
		key = "signs"
	elif phase == "screed" and k == 2 and phase_t > 0.9:
		key = "grade"
	elif phase == "inspect" and k == 1 and phase_t > 1.0:
		key = "inspect"
	elif phase == "cure" and k == 1 and phase_t > 0.5 and "report" in _shot_only:
		key = "report"
	elif climb.active and climb.stage == "guide" and k == 3 and climb.stage_t > 4.0:
		key = "guide"
	elif climb.active and climb.stage == "pin" and k == 3 and climb.bolts.pass_n == 2 and climb.pin_sub == "torque" and climb.winding and climb.power > 0.45:
		key = "pin"
	elif climb.active and climb.stage == "pin" and k == 3 and climb.bolts.pass_n == 3 and climb.pin_sub == "mark" and float(climb.bolts.job_of_key("rigger").get("mark", 0.0)) > 0.3:
		key = "strike"
	elif climb.active and climb.stage == "pin" and k >= 3 and climb.pin_sub == "align" and absf(float(climb.bolts.job_of_key("rigger").get("lever", 0.0))) > 0.3:
		key = "align"
	elif climb.active and climb.stage == "jack" and k == 9 and climb.lifted > 2.0:
		key = "jack"
	elif "dawn1" in _shot_only and phase == "pour" and is_dawn() and _filled_ratio() > 0.06 and not _shots_taken.has("dawn1"):
		key = "dawn1"
	elif "dawn2" in _shot_only and phase == "pour" and is_dawn() and _filled_ratio() > 0.5 and not _shots_taken.has("dawn2"):
		key = "dawn2"
	elif "dawn3" in _shot_only and phase == "pour" and is_dawn() and _filled_ratio() > 0.93 and not _shots_taken.has("dawn3"):
		key = "dawn3"
	elif "sign" in _shot_only and phase == "sign" and phase_t > 2.5 and not _shots_taken.has("sign"):
		key = "sign"
	elif "signed" in _shot_only and phase == "sign" and _ink_sealed >= 0.0 and phase_t - _ink_sealed > 0.6 and not _shots_taken.has("signed"):
		key = "signed"
	elif "lastreport" in _shot_only and phase == "cure" and k == floors() - 1 and phase_t > 0.5 and not _shots_taken.has("lastreport"):
		key = "lastreport"
	elif _fly_on and "fly1" in _shot_only and _fly_t > 3.5 and not _shots_taken.has("fly1"):
		key = "fly1"
	elif _fly_on and "fly2" in _shot_only and _fly_t > 10.0 and not _shots_taken.has("fly2"):
		key = "fly2"
	elif _fly_on and "fly3" in _shot_only and _fly_t > 20.0 and not _shots_taken.has("fly3"):
		key = "fly3"
	elif handover != null and _handover_key() != "":
		key = _handover_key()
	elif phase == "topout" and phase_t > 1.5 and "vista" in _shot_only and not _shots_taken.has("vista"):
		key = "vista"
	elif phase == "topout" and phase_t > 1.5 and "vista2" in _shot_only and not _shots_taken.has("vista2"):
		key = "vista2"
	elif phase in ["pour", "topout"] and (phase == "topout" and phase_t > 1.5 or phase == "pour" and _filled_ratio() > 0.4 and not "ext_at_end" in _shot_only) and _next_ext() != "":
		key = _next_ext()
	elif phase == "topout" and phase_t > 0.6:
		key = "topout"
	elif phase == "changeover" and phase_t > 1.2 and not _shots_taken.has("changeover"):
		key = "changeover"
	if key != "" and not _shot_only.is_empty() and not (key in _shot_only) and not key.begins_with("every"):
		_shots_taken[key] = true
	var want := key != "" and not _shots_taken.has(key)
	if not want:
		_shot_wait = 0
		_shot_cam = []
		RenderingServer.render_loop_enabled = false
		return
	RenderingServer.render_loop_enabled = true
	# Frame the shot on whoever's doing the thing, the way one person playing
	# that job would see it
	var subject = null
	match key:
		"poker": subject = p3
		"screed": subject = sc
		"trucks", "remote": subject = pp
		"slump", "slumplift", "slumptape": subject = null   # (the game's own view, close-up and all)
		"staff": subject = sc
		"haul": subject = line.hook_node
		"ladder", "clamp": subject = p2
		"signs": subject = crew.crew["boom"]
	_shot_cam = []
	if subject != null and _cam_roles.is_empty():   # (with --cam, shoot the game's own camera)
		var dist := 15.0 if key in ["poker", "screed"] else 19.0
		_shot_cam = [subject.global_position + Vector3(0, 1.2, 0), dist]
	if key == "layout":
		_shot_cam = [Vector3(19.5, 0.0, 7.0), 24.0]
	if PUMP_AREA_SHOTS.has(key):
		var pa: Array = PUMP_AREA_SHOTS[key]
		_shot_cam = [pa[0], pa[1]]
		cam_yaw = pa[2]
		cam_pitch = pa[3]
		hud.visible = false
	if key in ["startup", "washout"] and _cam_roles.is_empty():
		_shot_cam = [ops.bin_world() + Vector3(-1.5, -0.5, 1.0), 12.0]
	if key == "hose":
		_shot_cam = [hose_holder.global_position + Vector3(0, 1.0, 0), 11.0]
	if key == "wreck" and climb.load != null:
		_shot_cam = [climb.load.global_position + Vector3(0, 2.0, 0), 24.0]
	if key == "signs":
		_shot_cam = [_sign_focus + Vector3(0, -1.0, 0), 17.0]
	if _weary_all and key == "poker":
		_shot_cam = [crew.crew["poker"].global_position + Vector3(0, 1.0, 0), 6.0]
	if key in ["pin", "strike", "align"] and climb._rigger != null and OS.get_cmdline_user_args().has("--closeshots"):
		_shot_cam = [climb._rigger.global_position + Vector3(0, 0.9, 0), 5.0]
	if key.begins_with("west"):
		# (the other wing from above its north side, or close on the crane's load)
		cam_yaw = 0.35 if key != "westlift" else 0.9
		cam_pitch = 0.62 if key != "westlift" else 0.3
		var wf := Vector3(31.0, west.position.y + 2.0, -9.0)
		if key == "westlift":
			wf = west.lift_focus()
		_shot_cam = [wf, 40.0 if key != "westlift" else 22.0]
		hud.visible = false
	if key.begins_with("crane"):
		_shot_cam = crane_day.shot_cam(key)
		hud.visible = false
	if key in ["vista", "vista2"]:
		# Out over the river from the top: downstream to the Gateway Bridge,
		# then upstream to the city
		cam_yaw = 1.4 if key == "vista" else -0.99
		cam_pitch = 0.08
		_shot_cam = [-REAL_ORIGIN + Vector3(0, 30, 0), 60.0]
	if EXT_SHOTS.has(key) and EXT_SHOTS[key].size() == 1:
		var t: Vector2 = EXT_SHOTS[key][0]
		var roof := level_y(floors()) + 8.0
		cam_yaw = atan2(-t.x, -t.y)
		cam_pitch = -0.02
		_shot_cam = [-REAL_ORIGIN + Vector3(t.x, roof + t.length() * 0.02, t.y), t.length()]
		_shot_key_now = key
		hud.visible = false
	elif EXT_SHOTS.has(key):
		var e: Array = EXT_SHOTS[key]
		cam_yaw = e[0]
		cam_pitch = e[1]
		_shot_cam = [-REAL_ORIGIN + Vector3(0, e[2], 0), e[3]]
		_shot_key_now = key
		hud.visible = false
	if key == "pause":
		pause_menu.visible = true
		pause_menu._build_page("main")
	if PAUSE_SHOTS.has(key):
		# (dev: a Smoko page with a row picked, to check nothing moves)
		pause_menu.visible = true
		if pause_menu._page != PAUSE_SHOTS[key][0] or _shot_wait == 0:
			pause_menu._build_page(PAUSE_SHOTS[key][0])
		pause_menu._select(PAUSE_SHOTS[key][1])
	_shot_wait += 1
	if _shot_wait < (8 if key == "align" else (7 if key == "strike" else (2 if key.begins_with("trans") else 4))):
		return
	_shots_taken[key] = true
	_shot_wait = 0
	var img := get_viewport().get_texture().get_image()
	if pause_menu.visible:
		pause_menu.visible = false
	_shot_key_now = ""
	img.save_png(shot_dir.path_join(key + ".png"))
	print("[autotest] saved screenshot ", key)

