## The concrete line, street to boom, run the way a pour day runs:
##   - Agitator trucks queue on the road. The truck hand waves one back to
##     the hopper, does a slump test (the chute keeps running on trust while
##     they test), adds the allowed water to a stiff load or rejects an old or
##     wet one, then lets it discharge.
##   - The pump operator watches the gauge: when the pressure spikes they kill
##     the pump (points for how fast), then restart it.
##   - The pump pushes concrete up a steel riser of 3 m pipe sections with a
##     wedge clamp at every joint (hammered shut, safety pin through the
##     wedge), bracketed to the tower. The truck
##     hand climbs the tower ladder to reach them.
##   - A worn clamp weeps grout and knocks on every stroke. Swap it before it
##     bursts: fetch a clamp kit from the spares bin, stop the pump, reverse the
##     pressure off, pull the safety pin, knock the wedge out with the hammer and
##     open the clamp, knock the old grout out of the groove, fit
##     the new gasket and clamp, close it and hammer the wedge home, safety pin
##     through the wedge. If it bursts, the pump
##     trips and nothing pumps until the joint is remade.
##   - Concrete left standing in the line goes off and blocks a section. Tap
##     along the riser (ring = clear, thud = packed), then replace that pipe
##     section: open the clamps at both ends, lower the plugged pipe, fit a new
##     3 m pipe from the rack, close and pin both clamps.
##   - Two trucks can stand at the pump: one discharging into the hopper and
##     the next backed in alongside, already tested, so the hopper never waits.
##   - Run the hopper dry on high and the pump sucks air; when it reaches the
##     hose, the hose whips.
##   - Parts can be carried by the line hand, handed over, dropped by the joint,
##     or sent up the tower on the haul rope while the line hand gets the joint
##     open, so a repair can run in parallel.
extends Node3D

signal whip

const Trades := preload("res://scripts/trades.gd")
const BoomTruck := preload("res://scripts/boom_truck.gd")
const BoomClamp := preload("res://scripts/boom_clamp.gd")
const F := preload("res://scripts/factory.gd")
const Terrain := preload("res://scripts/terrain.gd")
const LookFx := preload("res://scripts/look_fx.gd")
const Settings := preload("res://scripts/settings.gd")
const ClampMate := preload("res://scripts/clamp_mate.gd")
const PumpChecks := preload("res://scripts/pump_checks.gd")

const PIPE := 3.0                        # standard 3 m pipe lengths: a clamp at every joint
static var RISER := Vector3(12.0, 0, 1.45)
static var LADDER := Vector3(13.35, 0, 0.7)   # where a climber hangs on the tower ladder
static var LADDER_FOOT := Vector3(13.9, 0, 1.5)   # where they step off it, just over the pipe step-over
# Spire: there's no pipe tower. The riser's bracketed to the building: up the podium's Ann St face,
# back across the podium's roof (STEP_Y) to the tower's slab edge (STEP_DZ further in), and up that,
# a bracket at every floor. The way up beside it is a scaffold stair, climbed like the ladder: hold
# up and they walk up it flight by flight.
static var STAIRS := false
## Spire: the line rides up the boom's column through the slabs' openings (use_site), with a caged
## ladder beside it; PIPE_IN is where the ground line turns in through the podium to the stack.
static var STACK := false
static var COLUMN := false       # the water tower: the line and the ladder ride a free-standing square column (use_column)
static var PIPE_IN := Vector3.INF
static var RAMP := Vector3.INF          # (Spire: where the ground line crosses the footpath from the pump)
static var STEP_Y := 1.0e9
static var STEP_DZ := 0.0
const STAIR_RUN := 2.0          # m along the face each flight runs
const STAIR_RISE := 1.5         # m each flight climbs (two to a 3 m pipe: a landing by every joint)

## Where the riser is at height `y` (Spire: set back above the podium's roof).
static func riser_at(y: float) -> Vector3:
	return Vector3(RISER.x, y, RISER.z + (STEP_DZ if y > STEP_Y + 0.35 else 0.0))

## Where someone on the ladder (or the stairs) is at height `y`.
static func climb_at(y: float) -> Vector3:
	if not STAIRS:
		return Vector3(LADDER.x + 0.45, y, LADDER.z)
	# (zig-zag flights, with the landings at the riser end level with each joint's working height;
	# across the podium's roof on a gangway)
	var u := fposmod((y + 0.4) / (STAIR_RISE * 2.0), 1.0)
	var tri := 1.0 - absf(u * 2.0 - 1.0)
	return Vector3(LADDER.x - 0.35 + STAIR_RUN * tri, y, LADDER.z + STEP_DZ * smoothstep(STEP_Y, STEP_Y + 1.2, y))

## Which way the stairs run at height `y`: +1 away from the riser, -1 back to it.
static func stair_dir(y: float) -> float:
	return 1.0 if fposmod((y + 0.4) / (STAIR_RISE * 2.0), 1.0) < 0.5 else -1.0
# The pump, its hopper and both trucks stand on one line at 45 degrees to the
# street: the pump's nose to the tower, the hopper at its street end and the
# trucks backed in behind it. DIR is that line (pump to trucks) and SIDE is
# across it, towards the street (the pump panel's side).
# (These are the site's layout: Riverlight's yard here, and Spire's kerbside
# work zone on Ann St from use_site. They're set once, before anything's built.)
static var PUMP_YAW := -PI * 0.25
static var DIR := Vector3(0.70710678, 0, 0.70710678)
static var SIDE := Vector3(-0.70710678, 0, 0.70710678)
static var PUMP_POS := Vector3(17.667, 0, 4.067)
static var HOPPER := Vector3(20.0, 0, 6.4)      # PUMP_POS + DIR * 3.3
static var BAY := Vector3(23.253, 0, 9.653)     # the truck pump's single truck (HOPPER + DIR * 4.6)
# Twin feed (tower kit): both trucks back in side by side behind the hopper,
# rears just short of it, each with a chute extension angled into it.
static var BAY_A2 := Vector3(24.879, 0, 9.016)  # HOPPER + DIR * 5.3 - SIDE * 1.6
static var BAY_B := Vector3(22.616, 0, 11.279)  # HOPPER + DIR * 5.3 + SIDE * 1.6
const EXIT_Z := 19.4                      # the far lane, for trucks heading back to the plant
static var HAUL := Vector3(10.7, 0, 1.3)      # the haul rope hangs down the far side of the riser from the ladder
# The parts racking: pallet racking with a board down its middle, in line
# with the tower and a touch to the right. The pump operator's side (pipes
# and clamp kits) faces the pump; the winch side (pin bags, lifting gear)
# faces the haul rope.
static var RACKING := Vector3(12.85, 0, 5.0)
const PIPE_R := 0.11          # m: the line's radius (fatter than the real 0.067, to read on a TV)
const RACK_LEN := 3.3
# The pipe step-over: where the walkway crosses the ground line to the ladder
# (the ground line runs out from the pump's nose clear of the west wing's
# corner, so the step-over and the ladder's foot are in the open, then turns
# in to the riser at PIPE_TURN)
static var PIPE_TURN := Vector3(12.4, 0, 2.95)
static var STEP_OVER := Vector3(13.85, 0, 2.53)
static var STEP_YAW := 0.27               # (the stile, square to the pipe)
const QUEUE_X := 10.0
const ROAD_Z := 15.6
# Where the pump operator bot waits, off the panel (in the pump's frame)
static var PANEL_WAIT := Vector3(-0.6, 0, 1.2)
# ...and where the truck hand bot stands by, off the bay's spot
static var BAY_WAIT := Vector3(0.7, 0, 0.8)
# The slump test's spot by the bay
static var SLUMP_AT := Vector3(17.58, 0, 10.35)

# ---- Spire: the kerbside work zone on Ann St (how a CBD pour is really set up).
# One kerb lane is barricaded: the line pump stands in it by the riser, its
# hopper downstream, and ONE truck at a time backs a short way onto it, facing
# the way the traffic runs (+x). The next truck stands ready in the lane
# upstream of the pump; nothing queues in the street. A called truck pulls out
# round the pump along the next lane (the traffic controller holds the traffic),
# stops past the bay and reverses in; it drives out forwards and away up Ann St.
static var KERB := false
const KERB_Z := 3.5            # the pump's line, down the middle of the kerb lane
const KERB_EDGE := 6.3         # the barrier line: the lane line and a working strip
const KERB_PASS := 7.9         # the lane a called truck pulls round the pump in
const KERB_READY := Vector3(-2.5, 0, KERB_Z)   # the ready truck, upstream of the pump
const KERB_IN_X := -62.0       # where trucks come into view, down Ann St
const KERB_OUT_X := 112.0      # ...and where they're gone, up it
const KERB_HOPPER := 8.0       # m3: the one bay means a gap at every truck change, so the hopper carries the pump through it
const KERB_LOAD_K := 1.5       # ...and the loads are bigger, so there are fewer changes
const KERB_TRUST_K := 1.6      # ...and the chute runs faster on trust while the slump's tested
const KERB_CALL_M3 := 3.0      # m3 left in the truck on the hopper when the next can be called round

## The water tower's boom stands on a free-standing 1 m square column at `c` (on its X base): one red
## pipe in the column's +x face and the galvanised ladder over it, as on Spire's.
static func use_column(c: Vector2) -> void:
	COLUMN = true
	RISER = Vector3(c.x + 0.5 - 0.11, 0, c.y)      # (in the V: rs850.gd pipe_x)
	LADDER = Vector3(c.x + 0.62, 0, c.y)

## Sets the site's layout. Riverlight: the yard, at 45 degrees. Spire: along the kerb.
static func use_site(kerb: bool, wall_z := 0.0, roof_y := 1.0e9, set_back := 0.0, stack := Vector2.INF) -> void:
	KERB = kerb
	COLUMN = false
	STACK = kerb and stack.x != INF
	STAIRS = kerb and not STACK
	STEP_Y = roof_y if STAIRS else 1.0e9
	STEP_DZ = set_back if STAIRS else 0.0
	HOPPER_CAP = KERB_HOPPER if kerb else 5.0
	RISER = Vector3(12.0, 0, wall_z + 0.3) if kerb else Vector3(12.0, 0, 1.45)
	LADDER = Vector3(13.35, 0, wall_z + 0.75) if kerb else Vector3(13.35, 0, 0.7)
	LADDER_FOOT = Vector3(13.9, 0, wall_z + 1.9) if kerb else Vector3(13.9, 0, 1.5)
	HAUL = Vector3(10.7, 0, wall_z + 0.6) if kerb else Vector3(10.7, 0, 1.3)
	PIPE_IN = Vector3.INF
	if STACK:
		# Spire (John, 21 Nov): the line goes up through the slabs' openings on the boom's square column,
		# the way it did at The Tannery. Its pipe's in the column's +x face, the caged ladder over it
		# (a climber faces -x, onto the column), the haul rope down the opening's far corner. The ground
		# line runs from the pump along the podium's wall on the footpath, turns in through the podium at
		# the column's x and meets the 90 degree bend under the stack on the ground floor.
		var h := 0.95 * 0.5
		# (John's photo of unit 531, 24 Nov: ONE red pipe up the column, sat in the V recess down its
		# face, and the galvanised ladder bolted over it. Not a pipe beside the ladder.)
		# (John, 23 Dec: right inside the V, on the column's own middle line, not on its edge.)
		RISER = Vector3(stack.x + h - 0.11, 0, stack.y)
		LADDER = Vector3(stack.x + h + 0.12, 0, stack.y)
		LADDER_FOOT = Vector3(LADDER.x + 0.6, 0, stack.y + 1.45)
		HAUL = Vector3(stack.x + 1.2, 0, stack.y - 0.42)
		PIPE_IN = Vector3(RISER.x, 0, wall_z + 0.22)
	if kerb:
		PUMP_YAW = 0.0
		DIR = Vector3(1, 0, 0)
		SIDE = Vector3(0, 0, 1)
		PUMP_POS = Vector3(18.9, 0, KERB_Z)
		RACKING = Vector3(12.85, 0, maxf(4.1, wall_z + 4.2))
		# (the ground line crosses the footpath square, at the end of the site gate, then runs along
		# the podium's wall behind the stairs to the riser's foot)
		PIPE_TURN = Vector3(15.4, 0, wall_z + 0.55)
		STEP_OVER = Vector3(15.68, 0, 1.2)
		STEP_YAW = -1.43
		RAMP = STEP_OVER
		if STACK:
			# (along the footpath the line's tight in against the podium's wall, out of the walkers' way)
			PIPE_TURN.z = PIPE_IN.z
			# (the crew step over the ground line on the footpath where they turn in for the ladder)
			STEP_OVER = Vector3(LADDER_FOOT.x + 0.15, 0, PIPE_IN.z)
			STEP_YAW = 0.0
			# (John, 22 Nov: the parts racking's inside, on the ground floor beside the winch's haul rope)
			RACKING = Vector3(LADDER_FOOT.x + 3.6, 0, stack.y + 3.7)
		PANEL_WAIT = Vector3(-0.9, 0, 0.1)
		BAY_WAIT = Vector3(-0.5, 0, 0.2)
	else:
		PUMP_YAW = -PI * 0.25
		DIR = Vector3(0.70710678, 0, 0.70710678)
		SIDE = Vector3(-0.70710678, 0, 0.70710678)
		PUMP_POS = Vector3(17.667, 0, 4.067)
		RACKING = Vector3(12.85, 0, 5.0)
		PIPE_TURN = Vector3(12.4, 0, 2.95)
		STEP_OVER = Vector3(13.85, 0, 2.53)
		STEP_YAW = 0.27
		PANEL_WAIT = Vector3(-0.6, 0, 1.2)
		BAY_WAIT = Vector3(0.7, 0, 0.8)
	HOPPER = PUMP_POS + DIR * 3.3
	BAY = HOPPER + DIR * 4.6
	BAY_A2 = HOPPER + DIR * 5.3 - SIDE * 1.6
	BAY_B = HOPPER + DIR * 5.3 + SIDE * 1.6
	SLUMP_AT = pf(4.6, 2.3) if kerb else Vector3(17.58, 0, 10.35)

# The site road runs across the lot north of Riverlight (vacant in 2017) from
# MacArthur Avenue, where the trucks come in, to Angora Road, where they leave:
# out of the site road's mouth and left into Angora's southbound lane (keeping
# left, as in Brisbane), then off down it the way it runs
const MACARTHUR_X := -28.0
const ANGORA_DIR := Vector3(0.534, 0, -0.846)
const ANGORA_LANE := Vector3(49.35, 0, 15.25)   # the southbound lane's middle, level with the site road
const TURN_T := 2.6                             # s to swing out of the mouth into the lane
var _traffic: Node                              # the street traffic (scripts/cars.gd), to wait for a gap
var _traffic_looked := false
# Concrete supply rate. Volumes are game scale: Riverlight's east wing (about
# 3.4x the old 16 x 12 slab) takes the same truckloads in the same time,
# because each game m³ out of the hose covers pour.vol_k times more deck
# (pour.gd, worked out from the slab's area). To speed the whole pour up or
# slow it down, change these: load size, chute and pump output; truck spacing
# is `interval` in start_pour. On a big slab main._start_pour closes the
# trucks up (BIG_SLAB_TRUCKS), sends bigger loads (BIG_SLAB_LOAD, so fewer
# changeovers at the bay) and gives the concrete a longer open time.
static var HOPPER_CAP := 5.0             # m³ (game scale; Spire's one-bay kerb set-up runs a bigger hopper: use_site)
const TRUCK_LOAD := 8.0                  # m³, a typical agitator load
var _wave_k := 0.0     # how far a waved-in call has got (Motion WAVE): 1 and the truck comes
var _hook_k := 0.0     # how far the kit's hooked onto the rope (Motion CLIP): 1 and it goes up
var load_m3 := TRUCK_LOAD                # this pour's loads (bigger on a big slab: main._start_pour)
const DISCHARGE := 1.8                   # m³/s out of the chute
const PUMP_Q := 1.15                     # m³/s at the hose on high
const LOW := 0.55                        # output on low, as a share of high
const WEAR_TIME := 18.0                  # s of pumping on high before a spitting clamp lets go
## A weeping clamp is watched, and its seal changed at the next truck changeover; only once it
## starts spitting does the pump have to stop there and then (John, 10 Dec: "weep waits, burst
## stops", as on site).
const WEEP_TIME := 90.0                  # s of pumping on high for a weep to work up to a spit
const SPIT_WEAR := 0.6
const SET_TIME := 40.0                   # s concrete can stand still in the line before it blocks
const CLIMB_SPEED := 4.5                 # m/s on the ladder
const MAX_AGE := 90.0                    # minutes from batching: the usual guideline
const AGE_WARN := 65.0                   # minutes: the age tag turns amber, it'll go over soon
# The slump test (AS 1012.3.1) against the order (AS 1379): a 100 mm pump mix,
# ±20 mm for an order in the 80 to 110 mm band. The plant holds back some
# water, written on the docket, that may be added on site (then mix and test
# again).
const SPEC_SLUMP := 100.0
const SLUMP_TOL := 20.0
const WATER_HELD := 10.0                 # L/m³ the plant held back
const SLUMP_PER_L := 4.5                 # mm of slump each L/m³ of water adds
const SlumpScript := preload("res://scripts/slump.gd")
const WashDown := preload("res://scripts/wash_down.gd")
var wash: Node3D
# The truck hand's other jobs on each load: spotting the truck back onto the
# hopper (hold A to wave it on, let go on the mark), checking the docket of
# a load that isn't due a test against the order (now and then it's the
# wrong mix), and keeping the changeovers tight (a streak while the hopper
# never runs low between trucks)
const SPOT_LEN := 2.4                    # s of reversing, waved on the whole way
const SPOT_SLOW := 0.8                   # past this share of the way it creeps
const FIT_T := 0.6        # s: a part pushed home on the phone pad or stick (Motion PUSH; a press of A still does it)
const SPOT_BAND := Vector2(0.95, 1.035)  # let go in here: the chute's over the hopper
const SPOT_M := 8.0                      # m of the back-in the readout counts down (the last bit of it)
const SPOT_BUMP := 1.06                  # this far and it backs into the hopper
const DOCKET_T := 12.0                   # s the driver waits on a docket before starting anyway
const SPOT_WAIT := 5.0                   # s a spotted truck sits waiting before the driver backs in alone
const MIX_WRONG := 0.1                   # chance a load that isn't tested is the wrong mix
# Skipping a test (tower): the first load's always tested; after that the
# truck hand can wave a load on untested. Each skip in a row makes a bad one
# more likely, and a test puts it back to the start.
const SKIP_RISK := 0.1                   # chance the first skipped load is bad
const SKIP_RISK_MAX := 0.5
const ORDER := {"mpa": 40, "stone": 20, "site": "Riverlight"}
# Once the sample's taken the driver keeps the chute running on trust, slowly,
# while the test's done: the pour keeps moving. Only so much goes in before
# the call, and a bad load caught has put that much in already.
const TRUST_Q := 0.6                     # m³/s into the hopper while the test runs
const TRUST_M3 := 2.0                    # m³ at most before the driver holds the chute
var _backed_in := 0
var skips := 0                # loads waved on untested since the last test
var _skip_told := false       # the first choice of the night says what skipping costs
# Radio ahead: after the call the truck hand tells the pump and the boom what's
# coming (stick: up GOOD ONE, left BIT STIFF, right WET ONE, down NOT TESTED).
# A radio that's right pays both the truck hand and the pump operator.
const RADIO := {"up": "GOOD ONE", "left": "BIT STIFF", "right": "WET ONE", "down": "NOT TESTED"}
const RADIO_T := 5.0                     # s to radio before the moment's gone
const RADIO_PAY := 8
var _radio_t = null           # the load being radioed (the truck)
var _radio_left := 0.0
var _radio_ready := false     # the stick's come back to the middle since the call
var radio_label: Label3D
# Reading the creep: a stiff (or old) load in the line on high output pushes
# the pressure up for a few seconds before it packs solid. Dropping to LOW
# while it creeps lets it through: CAUGHT EARLY, worth more than a fast kill.
const CREEP_SEEN := 0.15                 # creep the gauge shows before a catch counts
const CREEP_PAY := 50
var _creep_caught := false
# Keep the hopper: on a person's pump the driver runs the chute to the pump
# operator's signals (hold Y at the panel, stick up faster, down slower), to
# keep the hopper between the two lines. Fast at the brim slops over. A bot
# pump operator (or nobody) leaves the driver to run it himself.
const CHUTE := [0.0, 0.5, 1.0, 1.55]     # x PUMP_Q: stop, slow, steady, fast
const CHUTE_NAME := ["STOP", "SLOW", "STEADY", "FAST"]
const HOP_BAND := Vector2(0.4, 0.85)     # the two lines, as a share of the hopper
const BAND_PAY_T := 8.0                  # s between the lines for each trickle of pay
var chute := 2
var _flick_ok := true
var _band_t := 0.0
var _band_ok := false   # the pump operator's signalled this truck's chute (so the band's their doing)
var _spill_t := 0.0
var _spill_paid := false
var _chute_shown_at := -1.0
const CHUTE_R := [0.0, 0.08, 0.14, 0.22]  # the stream's thickness at each chute speed, m
const CHUTE_COL := ["ff4d4d", "7fb2ff", "4cd964", "ff9f1a"]
var _chute_tag: Label3D                  # the truck's chute speed, over the chute, while signalling
var _hop_tag: Label3D                    # how full the hopper is, over it, while signalling
var _chute_pulse := 0.0                  # the chute tag's bump when it changes
var slump: Node
const AGE_RATE := 0.75                   # docket minutes per game second
const SAFE_BAR := 6.0                    # below this the line can be opened
# Nobody gets stuck: a TV room can't sit watching a line that never comes back.
const FIND_AUTO := 30.0      # s a blockage hides before the line hand hears it
const JOB_MAX := 80.0        # s a repair can drag before the leading hand helps finish it
# A riser clamp is turned so its lugs and wedge face the close-up camera (it looks from +z)
# and the wedge's head points at the ladder (+x), where the hammer comes from (John, 4 Dec)
const RISER_CLAMP_YAW := PI * 0.5
const PLANT := "res://assets/plant/plant.glb"
const PIN_T := 0.9           # s holding A to push a safety pin home
# Pressure spikes: the line starts to pack (a stone bridge, a dry patch) and
# the needle jumps. The pump operator kills the pump on the belt remote; the
# faster they react, the more it's worth. Too slow and it packs solid.
const SPIKE_LIMIT := 3.0     # s of pumping into a spike before it blocks
const SPIKE_BAR := 232.0     # where the needle goes
const SPIKE_WARN := 0.5      # s of warning: the gauge close-up pops up just before
const QUIET_WARN := 2.5      # the quiet level's one spike: the needle creeps up this long first
const RESTART_HOLD := 0.8    # s holding A at the panel to restart
const RESTART_AUTO := 16.0   # s tripped before the leading hand restarts it
## [reaction under s, points, label]
const SPIKE_PAY := [[0.5, 40, "Lightning stop"], [1.0, 25, "Quick stop"], [1.8, 15, "Pump stopped"], [99.0, 5, "Pump stopped, just"]]

const STEP_INFO := {
	"depress": "reverse to 0 bar",
	"open": "open the clamp",
	"clean": "clean groove",
	"kit": "fit new clamp",
	"close": "do the clamp up",
	"pin": "safety pin",
	"lower": "lower old pipe",
	"pipe": "fit new pipe",
}

var game
var kit := "tower"

# Pump and line state
var hopper := 0.0
var pressure := 0.0
var speed_high := true
var pumping := false
var reversing := false
var reversing_seen := false   # (dev: someone's used the belt remote, for a screenshot)
var idle_t := 0.0
var live := false            # concrete in the line (primed and not washed out)
var air := 0.0
var air_travel := -1.0
var _prime_t := 0.0
var bad_volume := 0.0        # m³ of a bad load still in the hopper
var bad_kind := ""
var _bad_pumped := 0.0
var wet_q := 0.0             # m³ of a wet load out of the hose this frame: a weak patch where it lands
var spike_on := false
var spike_t := 0.0           # s the current spike has run (while pumping)
var tripped := false         # killed on a spike: off until the pump operator restarts it
var _spike_in := 14.0        # s of pumping till the next spike
var _restart_t := 0.0
var _tripped_t := 0.0

# Joints (each a clamp) and the pipe sections between them
var boomclamp = null         # the boom truck's tip clamp (boom_clamp.gd), or null
var clamps: Array = []       # {pos, node, ha, hb, pin, crust, gasket, label, mat, pinned, present, open, crust_amt}
var sections: Array = []     # {a, b, node, plug}
var riser_top := 0.0
var fail_i := -1             # weeping clamp
var wear := 0.0
var burst := false
var blocked := false
var block_s := -1            # blocked section (between joints s and s+1)
var block_found := false
var job_kind := ""           # "clamp", "burst" or "block"
var job_steps: Array = []    # [op, joint]
var fix_step := 0
var turned_stale := 0       # loads sent off from the queue for their age (run_stats.gd's "stale" check)
var fix_i := -1              # joint the current step is at, -1 if no job
var fix_prog := 0.0
var _over_t := 0.0
var _knock_phase := 0.0

# Parts lying around
var items: Array = []        # {node, kind, zone}
var _junk: Array = []        # lowered plugged pipes: [node, age]

# Trucks
var trucks: Array = []
var bay_truck = null         # the truck discharging into the hopper (or backing in to)
var staged = null            # the next one, backed in alongside
var _arrive_t := 0.0
var interval := 8.0
var late_extra := 0.0
var ordered := 0.0           # m³ ordered for this pour
var needed_m3 := 48.0
var stats := {}

# Visuals
var ground_pipe: MeshInstance3D
var ground_pipe2: MeshInstance3D   # ...its second leg, in to the riser
var _pipe_bend: MeshInstance3D
var ground_pipe3: MeshInstance3D   # Spire: in through the podium from the footpath to the stack's foot
var _pipe_bends: Array[MeshInstance3D] = []   # Spire: the bends where it turns in, and up the stack
var brackets: Array[MeshInstance3D] = []
var ladder_rails: Array[MeshInstance3D] = []
var ladder_rungs: MultiMeshInstance3D
var pump_unit: Node3D
var gauge_needle: Node3D
var gauge_label: Label3D      # the reading over the gauge, sized for the TV (main scales it)
var gauge_face: Node3D        # the dial, for the gauge close-up camera to look at
var spike_warn := false       # a spike's half a second off: the gauge close-up pops up
var _spike_cause := ""        # "clamp" or "block": what set this spike off ("" a random one)
var _pending_cause := ""      # a failure's spike, half a second away
var _kill_show_t := 0.0       # s the close-up stays up after a kill, to see it drop
var hopper_fill: MeshInstance3D
var hopper_label: Label3D
var spot_label: Label3D        # over a spotted truck's tail: how far to go, and when to stop
var _spot_shown := false
var spot_marks := {}           # slot -> {node, mat}: the painted stop line behind each bay
var drips: CPUParticles3D
var burst_fx: CPUParticles3D
var grout_spray: CPUParticles3D
var chunks: CPUParticles3D
var sparkle: CPUParticles3D
var beacon: Label3D
var tap_label: Label3D
var _tap_t := 0.0
var flying: Node3D
var _fly_v := Vector3.ZERO
var _fly_to = null           # a player the old clamp flies to
var chute_stream: MeshInstance3D
var slump_cone: Node3D
var npc_op: Node3D
var _npc_t := 0.0
var _spawning := false
var legs: Array[Node3D] = []
var _lowering = null         # {node, t, from}
var _hop_splash: CPUParticles3D = null
var hook := {"kind": "", "node": null, "y": 0.0, "to": 0.0, "state": "down"}
var hook_node: Node3D
var haul_rope: MeshInstance3D
var _haul_beam: Node3D
var _worker = null           # whoever did the last repair step
var _job_t := 0.0            # how long the current repair has run
var _blocked_t := 0.0        # how long the current blockage has gone unfound
var _block_burst := false    # this blockage has already blown a joint once
var _nagged := false

# ------------------------------------------------------------------ build

## A spot in the pump's own frame: `along` from the pump towards the trucks,
## `across` towards the street.
static func pf(along: float, across: float, up := 0.0) -> Vector3:
	return PUMP_POS + DIR * along + SIDE * across + Vector3(0, up, 0)

## An offset given in the pump's own frame (x along it to the trucks, z across
## it to the panel side), turned into the world's.
static func rot(v: Vector3) -> Vector3:
	return DIR * v.x + SIDE * v.z + Vector3(0, v.y, 0)

## A ground point in the pump's frame: (along, across).
static func in_pf(p: Vector3) -> Vector2:
	var d := p - PUMP_POS
	return Vector2(d.x * DIR.x + d.z * DIR.z, d.x * SIDE.x + d.z * SIDE.z)

var tap_marks := {}          # riser pipe -> {dull, node}: the chalk on each pipe knocked this blockage
var tap_hint: Label3D        # "? knock" by the next pipe to try
var racking: Node3D          # the parts racking
var rack_gear: Node3D        # the chain sling on its hook (gone while it's out on a lift)

func build(owner_game, which_kit: String) -> void:
	game = owner_game
	kit = which_kit
	ground_pipe = MeshInstance3D.new()
	add_child(ground_pipe)
	ground_pipe2 = MeshInstance3D.new()
	add_child(ground_pipe2)
	_pipe_bend = F.sphere(PIPE_R + 0.015, F.mat("pipe"), PIPE_TURN + Vector3(0, 0.6, 0))
	add_child(_pipe_bend)
	ground_pipe3 = MeshInstance3D.new()
	add_child(ground_pipe3)
	for i in 2:
		var bend := F.sphere(PIPE_R + 0.015, F.mat("pipe"), Vector3.ZERO)
		add_child(bend)
		_pipe_bends.append(bend)
	for sx in [-0.28, 0.28]:
		var rail := F.box(Vector3(0.06, 1.0, 0.06), F.mat("yellow_dark"))
		add_child(rail)
		ladder_rails.append(rail)
	ladder_rungs = MultiMeshInstance3D.new()
	add_child(ladder_rungs)

	_build_pump()
	if kit == "tower":
		_build_winch_hand()
	_build_stores()

	drips = _particles(40, 1.4, Vector3(0, -1, 0), 12.0, 0.2, 0.8, _blob(0.05, Color("8d9095")))
	grout_spray = _particles(120, 0.9, Vector3(1, 0.2, 0.6), 40.0, 3.0, 7.0, _blob(0.09, Color("9a9da1")))
	chunks = _particles(14, 1.0, Vector3(0.3, 1, 0.3), 50.0, 2.0, 4.0, _chunk_mesh())
	chunks.one_shot = true
	chunks.explosiveness = 1.0
	sparkle = _particles(30, 0.7, Vector3(0, 1, 0), 180.0, 1.5, 3.5, _star_mesh())
	sparkle.one_shot = true
	sparkle.explosiveness = 0.9
	sparkle.gravity = Vector3(0, -2, 0)
	burst_fx = _particles(240, 1.6, Vector3(0, 1, 0), 70.0, 5.0, 14.0, null)
	burst_fx.one_shot = true
	burst_fx.explosiveness = 0.95
	burst_fx.gravity = Vector3(0, -14, 0)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.16, 0.16, 0.16)
	bm.material = F.color_mat(Color("7c7f83"))
	burst_fx.mesh = bm

	beacon = F.label3d("!", 80, Color("ff4d4d"))
	beacon.layers = 2
	beacon.visible = false
	add_child(beacon)
	tap_label = F.label3d("", 52, Color.WHITE)
	tap_label.visible = false
	add_child(tap_label)
	tap_hint = F.label3d("? KNOCK", 40, Color("ffc72c"))
	tap_hint.layers = 2
	tap_hint.visible = false
	add_child(tap_hint)

	npc_op = F.chibi(Color("ff7a1a"), Color("f4f7fa"))
	F.dress(npc_op, F.CrewLook.local(7))
	F.kit(npc_op, "pump")
	npc_op.position = Vector3(20.0, 0, 9.2)
	npc_op.visible = false
	add_child(npc_op)
	# Haul rope over a gin wheel at the top of the riser, for sending parts up
	hook_node = Node3D.new()
	hook_node.add_child(F.box(Vector3(0.12, 0.18, 0.05), F.mat("red", true), Vector3(0, 0.1, 0)))
	add_child(hook_node)
	haul_rope = MeshInstance3D.new()
	var rope_mesh := CylinderMesh.new()
	rope_mesh.top_radius = 0.018
	rope_mesh.bottom_radius = 0.018
	rope_mesh.height = 1.0
	rope_mesh.radial_segments = 5
	haul_rope.mesh = rope_mesh
	haul_rope.material_override = F.color_mat(Color("d9c27a"))
	add_child(haul_rope)
	var wheel := F.cylinder(0.16, 0.06, F.mat("steel", true), Vector3.ZERO, 12)
	wheel.name = "GinWheel"
	wheel.rotation.x = PI * 0.5
	hook_node.set_meta("wheel", wheel)
	add_child(wheel)
	hook_node.visible = kit == "tower"
	haul_rope.visible = kit == "tower"
	rebuild_riser()

func _particles(n: int, life: float, dir: Vector3, spread: float, v0: float, v1: float, mesh: Mesh) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.emitting = false
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = v0
	p.initial_velocity_max = v1
	p.gravity = Vector3(0, -9, 0)
	if mesh:
		p.mesh = mesh
	add_child(p)
	return p

func _blob(r: float, c: Color) -> SphereMesh:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 6
	sm.rings = 3
	sm.material = F.color_mat(c)
	return sm

func _chunk_mesh() -> BoxMesh:
	var bm := BoxMesh.new()
	bm.size = Vector3(0.07, 0.05, 0.06)
	bm.material = F.color_mat(Color("a9a497"))
	return bm

func _star_mesh() -> BoxMesh:
	var bm := BoxMesh.new()
	bm.size = Vector3(0.06, 0.06, 0.06)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color("fff3a0")
	m.emission_enabled = true
	m.emission = Color("ffe36b")
	bm.material = m
	return bm

## A pipe clamp: the hammered WEDGE type every joint on the line uses (two
## half shells, a tapered wedge through their lugs, a red safety pin through
## the wedge, the old grout crust in the groove and the rubber gasket). See
## wedge_clamp.gd.
##
## On Spire the joints up the mast column (from the column's feet up) are 2-BOLT
## clamps, as the mast line really is; the stack below it in the penetrations,
## and every other line, has wedge clamps (John, 2 Dec).
func _make_clamp(fresh := false, bolted := false) -> Dictionary:
	return WedgeClamp.make(fresh, false, bolted)

## Is the joint at height `y` on Spire's mast column (a 2-bolt clamp)?
func _on_mast(y: float) -> bool:
	return STACK and kit == "tower" and game != null and game.spire and y >= game.spire_foot_y(game.k) - 0.3

func _set_open(c: Dictionary, u: float) -> void:
	c["open"] = u
	WedgeClamp.pose(c)

## A painted sign board on the racking's end, facing the camera (+z).
func _rack_sign(parent: Node3D, text: String, at: Vector3) -> void:
	var board := F.box(Vector3(1.0, 0.36, 0.04), F.color_mat(Color("f4f7fa"), true), at)
	parent.add_child(board)
	var l := Label3D.new()
	l.text = text
	l.font_size = 96
	l.pixel_size = 0.00165 if text.length() > 8 else 0.0024
	l.outline_size = 10
	l.outline_modulate = Color("0f1b2d")
	l.modulate = Color("0f1b2d")
	l.position = at + Vector3(0, 0, 0.025)
	l.add_to_group("rack_sign")
	parent.add_child(l)

## A round sling hung on a hook: a long loop of webbing, `drop` m down.
func _hung_sling(parent: Node3D, at: Vector3, drop: float, col: Color) -> void:
	var n := F.prop("RoundSling", {"sling": F.color_mat(col, true)})
	n.scale.y = drop
	n.position = at
	parent.add_child(n)

## A chain sling hung on a hook: the master link, and its legs down to hooks.
func _hung_chain(parent: Node3D, at: Vector3, legs: int) -> Node3D:
	var n := F.prop("HungChain%d" % legs)
	n.position = at
	parent.add_child(n)
	return n

## The parts racking: a bay of pallet racking with a board down its middle and
## a corrugated iron canopy over it. The pump operator's side (east, facing
## the pump) has 3 m pipes on the bottom rack and clamp kits on the top one;
## the winch side (west, facing the haul rope) has the pin bags on the bottom
## rack and, where a top rack would be, hooks hung with the lifting gear.
## Signs on the end that faces the street say what lives where.
func _build_stores() -> void:
	var rk := Node3D.new()
	rk.position = RACKING
	add_child(rk)
	racking = rk
	var half := RACK_LEN * 0.5
	var lo := 0.42          # the bottom rack's beams
	var hi := 1.42          # the top rack's (pump operator's side only)
	# (uprights, beams, decks, the board and the hooked rail: tools/blender/line_gear.py)
	rk.add_child(F.prop("Racking"))
	# Pump operator's side, bottom rack: 3 m pipes, lying along it
	for at in [Vector3(0.21, lo + 0.2, 0), Vector3(0.48, lo + 0.2, 0), Vector3(0.345, lo + 0.41, 0)]:
		var pp := F.prop("Pipe3m")
		pp.position = at
		pp.rotation.y = PI * 0.5
		rk.add_child(pp)
	# ...top rack: clamp kits in a row
	for i in 5:
		var c := _make_clamp(true)
		var cn: Node3D = c["node"]
		cn.position = Vector3(0.36, hi + 0.13, -1.2 + i * 0.6)
		cn.rotation = Vector3(0.0, 0.3 + i * 1.1, 0.0)
		rk.add_child(cn)
	# Winch side, bottom rack: sealed bags of tower pins
	for i in 3:
		var b := make_item("pins")
		b.position = Vector3(-0.36, lo + 0.34, -0.95 + i * 0.95)
		b.rotation = Vector3(0, PI * 0.5 + 0.15 * (i - 1), 0)
		rk.add_child(b)
	# ...and where a top rack would be, a rail of hooks with the lifting
	# gear hung on it: chain slings, round slings and a string of shackles
	var rail_y := 2.12
	rack_gear = _hung_chain(rk, Vector3(-0.28, rail_y - 0.04, 1.15), 2)
	_hung_chain(rk, Vector3(-0.28, rail_y - 0.04, 0.7), 4)
	_hung_sling(rk, Vector3(-0.28, rail_y - 0.02, 0.25), 1.15, Color("e0b400"))
	_hung_sling(rk, Vector3(-0.28, rail_y - 0.02, -0.2), 0.95, Color("7a3fb8"))
	_hung_sling(rk, Vector3(-0.28, rail_y - 0.02, -0.75), 1.25, Color("2f9e55"))
	for i in 3:
		var sh := F.prop("Shackle")
		sh.position = Vector3(-0.28, rail_y - 0.3 - i * 0.2, -1.25)
		sh.rotation = Vector3(0, PI * 0.5, PI)
		sh.scale = Vector3.ONE * 1.6
		rk.add_child(sh)
	# The canopy: a pitch of corrugated iron on four stubs, falling to the
	# winch side, a little bigger than the racking all round
	var roof := F.prop("RackRoof")
	roof.visible = not STACK      # (Spire: it's indoors, under the podium)
	roof.position = Vector3(0, 2.78, 0)
	roof.rotation.z = 0.14
	rk.add_child(roof)
	var blue := F.color_mat(Color("2f5fb3"), true)
	var d := 0.62           # each side's depth, out from the board
	for ez in ([] if STACK else [-half, half]):
		for ex in [-d, d]:
			rk.add_child(F.box(Vector3(0.06, 0.34, 0.06), blue, Vector3(ex, 2.62 + 0.14 * ex, ez)))
	# The signs, on the end that faces the camera: each beside its own shelf
	var sz := half + 0.09
	_rack_sign(rk, "LIFTING GEAR", Vector3(-0.53, 1.62, sz))
	_rack_sign(rk, "PIPE CLAMPS", Vector3(0.53, 1.62, sz))
	_rack_sign(rk, "BOLT BAG", Vector3(-0.53, 0.62, sz))
	_rack_sign(rk, "PIPES", Vector3(0.53, 0.62, sz))
	rk.visible = kit == "tower"
	# The step-over: a yellow stile over the ground line, on the walkway from
	# the racking to the ladder
	var stile := Node3D.new()
	stile.position = STEP_OVER
	stile.rotation.y = STEP_YAW
	add_child(stile)
	var ym := F.mat("yellow", true)
	stile.add_child(F.box(Vector3(0.9, 0.05, 0.5), ym, Vector3(0, 0.84, 0)))
	for sz2 in [-0.55, 0.55]:
		stile.add_child(F.box(Vector3(0.9, 0.05, 0.32), ym, Vector3(0, 0.42, sz2)))
		for sx2 in [-0.42, 0.42]:
			stile.add_child(F.box(Vector3(0.05, 0.84, 0.05), ym, Vector3(sx2, 0.42, signf(sz2) * 0.25)))
			stile.add_child(F.box(Vector3(0.05, 0.42, 0.05), ym, Vector3(sx2, 0.21, signf(sz2) * 0.69)))
	# (a handrail on the side away from the camera's view of the ladder)
	stile.add_child(F.box(Vector3(0.05, 0.9, 0.05), ym, Vector3(0.42, 1.3, -0.22)))
	stile.add_child(F.box(Vector3(0.05, 0.9, 0.05), ym, Vector3(0.42, 1.3, 0.22)))
	stile.add_child(F.box(Vector3(0.05, 0.05, 0.5), ym, Vector3(0.42, 1.75, 0)))
	stile.visible = kit == "tower" and not STAIRS

## A part to carry: a clamp kit (new clamp with its gasket) or a 3 m pipe.
func make_item(kind: String) -> Node3D:
	var n := Node3D.new()
	if kind == "pipe":
		n.add_child(F.prop("Pipe3m"))
	elif kind == "pins":
		# The joint's eight tower bolts, each with its nut, in a clear bag (mast_bolts.gd)
		n.add_child(F.prop("TowerBolts"))
		var bag := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.62, 0.5, 0.2)
		bag.mesh = bm
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.85, 0.92, 1.0, 0.32)
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.roughness = 0.1
		bag.material_override = bmat
		n.add_child(bag)
	elif kind == "gear":
		# The lifting gear off its hook: a chain sling's master link and legs,
		# looped up in the hands
		n.add_child(F.prop("HeldChain"))
	else:
		var c := _make_clamp(true)
		(c["gasket"] as Node3D).visible = true
		n.add_child(c["node"])
	n.set_meta("kind", kind)
	return n

var _exhaust: CPUParticles3D

## Exhaust off the pump's stack (on the canopy roof, tools/blender/plant.py).
func _build_exhaust() -> void:
	_exhaust = CPUParticles3D.new()
	_exhaust.position = Vector3(-0.8, 3.12, -0.6)
	_exhaust.amount = 14
	_exhaust.lifetime = 1.8
	_exhaust.emitting = false
	_exhaust.direction = Vector3.UP
	_exhaust.spread = 10.0
	_exhaust.initial_velocity_min = 0.9
	_exhaust.initial_velocity_max = 1.4
	_exhaust.gravity = Vector3(0.35, 0.4, 0.0)
	_exhaust.damping_min = 0.4
	_exhaust.damping_max = 0.8
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.35))
	grow.add_point(Vector2(1.0, 1.6))
	_exhaust.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.42, 0.42, 0.44, 0.45))
	fade.set_color(1, Color(0.62, 0.63, 0.66, 0.0))
	_exhaust.color_ramp = fade
	var m := SphereMesh.new()
	m.radius = 0.16
	m.height = 0.3
	m.radial_segments = 8
	m.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	m.material = mat
	_exhaust.mesh = m
	_exhaust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pump_unit.add_child(_exhaust)

func _build_pump() -> void:
	pump_unit = Node3D.new()
	pump_unit.position = PUMP_POS
	pump_unit.rotation.y = PUMP_YAW
	add_child(pump_unit)
	# Stationary trailer pump, modelled (tools/blender/plant.py): drawbar and
	# legs, the engine cover hard up against the hopper
	var trailer := F.prop("LinePump", {}, PLANT)
	pump_unit.add_child(trailer)
	_build_exhaust()
	var lbl := Label3D.new()
	lbl.text = Settings.brand("pumper")
	lbl.add_to_group("brand_pumper")
	lbl.font_size = 80
	lbl.pixel_size = 0.008
	lbl.modulate = Color("0f1b2d")
	lbl.outline_size = 0
	lbl.position = Vector3(0.85, 1.9, 1.02)   # (clear of the gauge)
	trailer.add_child(lbl)   # (so it goes when the boom truck hides the trailer)
	# Pressure gauge on the operator's side: a big white dial in a black rim,
	# a red band at the top of the scale and a red needle, with the reading
	# floating over it in TV-sized type
	gauge_face = Node3D.new()
	gauge_face.position = Vector3(-1.0, 1.75, 1.03)
	pump_unit.add_child(gauge_face)
	var rim := F.cylinder(0.5, 0.05, F.mat("navy"), Vector3.ZERO, 24)
	rim.rotation.x = PI * 0.5
	gauge_face.add_child(rim)
	var dial := F.cylinder(0.44, 0.05, F.mat("white"), Vector3(0, 0, 0.02), 24)
	dial.rotation.x = PI * 0.5
	gauge_face.add_child(dial)
	for i in 9:
		# Ticks round the scale, the last three in the red
		var a := 2.2 - 4.4 * float(i) / 8.0
		var tick := F.box(Vector3(0.035, 0.1 if i % 2 == 0 else 0.06, 0.02), F.mat("red") if i >= 6 else F.mat("navy"), Vector3(0, 0, 0.055))
		var arm := Node3D.new()
		arm.rotation.z = a
		arm.add_child(tick)
		tick.position = Vector3(0, 0.36, 0.055)
		gauge_face.add_child(arm)
	gauge_needle = Node3D.new()
	gauge_needle.position = Vector3(0, 0, 0.07)
	gauge_face.add_child(gauge_needle)
	gauge_needle.add_child(F.box(Vector3(0.045, 0.38, 0.02), F.mat("red"), Vector3(0, 0.17, 0)))
	gauge_needle.add_child(F.cylinder(0.06, 0.03, F.mat("navy"), Vector3(0, 0, 0.01), 10))
	(gauge_needle.get_child(1) as Node3D).rotation.x = PI * 0.5
	gauge_label = F.label3d("0 bar", 64, Color.WHITE)
	gauge_label.layers = 2   # (left out of the close-up cameras: the dial's right there)
	gauge_label.position = pf(-1.0, 1.0, 3.3)
	add_child(gauge_label)
	# Hopper: an open steel box at the rear with a grille
	var hop := Node3D.new()
	hop.position = Vector3(3.3, 0, 0)
	pump_unit.add_child(hop)
	# (the boom truck carries a black one)
	hop.add_child(F.prop("PumpHopper", {"pump_red": F.color_mat(Color("24272b"))} if kit == "truck" else {}, PLANT))
	hopper_fill = F.box(Vector3(1.5, 0.05, 1.7), F.color_mat(Color("6c6f73")), Vector3(0, 0.95, 0))
	hop.add_child(hopper_fill)
	hopper_label = F.label3d("HOPPER", 34, Color.WHITE)
	hopper_label.layers = 2
	hopper_label.position = Vector3(0, 2.8, 0)
	hop.add_child(hopper_label)
	chute_stream = F.cylinder(0.14, 1.0, F.color_mat(Color("6c6f73")), Vector3.ZERO, 8)
	chute_stream.visible = false
	add_child(chute_stream)
	_chute_tag = F.label3d("", 56, Color.WHITE)
	_chute_tag.visible = false
	add_child(_chute_tag)
	_hop_tag = F.label3d("", 48, Color.WHITE)
	_hop_tag.visible = false
	add_child(_hop_tag)
	# Spotting a truck back: a stop line painted where its tail stops, and a
	# big readout over the tail while someone's waving it on
	spot_label = F.label3d("", 64, Color.WHITE)
	spot_label.layers = 2
	spot_label.outline_size = 14
	spot_label.visible = false
	add_child(spot_label)
	# The truck hand's radio wheel, over their head while they pick
	radio_label = F.label3d("", 40, Color.WHITE)
	radio_label.layers = 2
	radio_label.outline_size = 12
	radio_label.visible = false
	add_child(radio_label)
	# The truck hand's wash-down of the hopper, at washout
	wash = WashDown.new()
	add_child(wash)
	wash.setup(self)
	if kit == "tower":
		for sl in (["A"] if KERB else ["A", "B"]):
			var pose: Array = _slot_pose(sl)
			var xf := Transform3D(Basis(Vector3.UP, _yaw_for(pose[1])), pose[0])
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = Color("ffc72c")
			# (wheel stops behind the back tyres, with a line painted between)
			var bar := Node3D.new()
			bar.add_child(F.box(Vector3(0.14, 0.02, 3.0), mat, Vector3(0, 0.01, 0), false))
			for z in [-1.2, 1.2]:
				bar.add_child(F.box(Vector3(0.3, 0.22, 0.5), mat, Vector3(-0.1, 0.11, z)))
			bar.transform = xf * Transform3D(Basis(), Vector3(-3.5, 0.0, 0))
			add_child(bar)
			spot_marks[sl] = {"node": bar, "mat": mat}
	# The slump test at the bay: cone, rod, tape, barrow (slump.gd)
	slump = SlumpScript.new()
	add_child(slump)
	# (well inside the fence, so its close-up camera, 2.5 m to the street side,
	# stays in the yard and looks back at the pump instead of through the mesh;
	# the tester's spot must stay inside the TRUCK BAY station's reach)
	slump.setup(self, SLUMP_AT)
	slump_cone = slump.root

var _stairs: Node3D
var _step_pipe: Node3D

## Spire: the riser's run back across the podium's roof to the tower's slab edge.
func _riser_step() -> void:
	if _step_pipe != null:
		_step_pipe.queue_free()
		_step_pipe = null
	if not STAIRS or riser_top < STEP_Y + 0.5:
		return
	_step_pipe = Node3D.new()
	add_child(_step_pipe)
	var y := STEP_Y + 0.35
	var a := Vector3(RISER.x, y, RISER.z)
	var b := Vector3(RISER.x, y, RISER.z + STEP_DZ)
	# (up from the roof run to the next joint above it)
	var next_y := 0.6
	while next_y <= y:
		next_y += PIPE
	for seg in [[a, b], [b, Vector3(b.x, minf(next_y, riser_top), b.z)]]:
		var m := MeshInstance3D.new()
		_step_pipe.add_child(m)
		_line(m, seg[0], seg[1], PIPE_R)
	for e in [a, b]:
		_step_pipe.add_child(F.sphere(PIPE_R + 0.015, F.mat("pipe"), e))
	# (chairs under the run across the roof)
	for k in 3:
		var c: Vector3 = a.lerp(b, (k + 0.5) / 3.0)
		_step_pipe.add_child(F.box(Vector3(0.3, 0.3, 0.12), F.mat("yellow_dark"), Vector3(c.x, STEP_Y + 0.15, c.z)))

## Spire: the scaffold stair beside the riser. Flights zig-zag up the podium's face, a gangway
## crosses the podium's roof, and they carry on up the tower's face to the deck.
func _build_stairs(top: float) -> void:
	if _stairs != null:
		_stairs.queue_free()
	_stairs = Node3D.new()
	_stairs.name = "Stairs"
	add_child(_stairs)
	var tube := F.mat("steel")
	var tread := F.mat("yellow_dark")
	var x0 := LADDER.x - 0.75
	var x1 := LADDER.x - 0.35 + STAIR_RUN + 0.4
	# The standards, in two lifts: on the footpath to the podium's roof, and off the roof up
	for part in 2:
		var y0 := 0.0 if part == 0 else STEP_Y
		var y1 := minf(top, STEP_Y + 2.2) if part == 0 else top + 1.1
		if y1 <= y0 + 0.5:
			continue
		var z := LADDER.z + (STEP_DZ if part == 1 else 0.0)
		for sx in [x0, x1]:
			for sz in [-0.55, 0.55]:
				_stairs.add_child(F.box(Vector3(0.07, y1 - y0, 0.07), tube, Vector3(sx, (y0 + y1) * 0.5, z + sz)))
	# The flights and landings (one MultiMesh of boards)
	var xf: Array[Transform3D] = []
	var rails: Array[Transform3D] = []
	var y := -0.4
	var i := 0
	while y < top:
		var ya := maxf(y, 0.0)
		var yb := minf(y + STAIR_RISE, top)
		if yb > ya + 0.05:
			var pa := climb_at(ya + 0.001)
			var pb := climb_at(yb - 0.001)
			var mid := (pa + pb) * 0.5
			var d := pb - pa
			var b := Basis(Vector3.UP, 0.0)
			if absf(d.z) > 0.3:
				# (the gangway across the roof)
				xf.append(Transform3D(Basis.from_scale(Vector3(1.0, 0.06, absf(STEP_DZ) + 1.0)), Vector3(LADDER.x + 0.3, STEP_Y + 0.5, LADDER.z + STEP_DZ * 0.5)))
			else:
				b = Basis(Vector3(0, 0, 1), atan2(d.y, d.x))
				xf.append(Transform3D(b * Basis.from_scale(Vector3(d.length(), 0.07, 0.9)), mid - Vector3(0, 0.05, 0)))
				# (a landing at the top of the flight)
				xf.append(Transform3D(Basis.from_scale(Vector3(0.7, 0.05, 1.0)), Vector3(pb.x + 0.2 * signf(d.x), pb.y - 0.03, pb.z)))
				# (handrail and mid rail down both sides of the flight, a guard rail round the landing's end,
				# and the ledgers that tie the standards at each lift)
				for sz in [-0.5, 0.5]:
					for hy in [0.5, 1.0]:
						rails.append(Transform3D(b * Basis.from_scale(Vector3(d.length(), 0.05, 0.05)), mid + Vector3(0, hy, sz)))
				for hy in [0.5, 1.0]:
					rails.append(Transform3D(Basis.from_scale(Vector3(0.05, 0.05, 1.05)), Vector3(pb.x + 0.55 * signf(d.x), pb.y + hy, pb.z)))
				for sz in [-0.55, 0.55]:
					rails.append(Transform3D(Basis.from_scale(Vector3(x1 - x0, 0.05, 0.05)), Vector3((x0 + x1) * 0.5, pb.y - 0.12, pb.z + sz)))
				for sx in [x0, x1]:
					rails.append(Transform3D(Basis.from_scale(Vector3(0.05, 0.05, 1.1)), Vector3(sx, pb.y - 0.12, pb.z)))
		y += STAIR_RISE
		i += 1
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	bm.material = tread
	mm.mesh = bm
	mm.instance_count = xf.size()
	for k in xf.size():
		mm.set_instance_transform(k, xf[k])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	_stairs.add_child(mi)
	var rm := MultiMesh.new()
	rm.transform_format = MultiMesh.TRANSFORM_3D
	var rb := BoxMesh.new()
	rb.size = Vector3.ONE
	rb.material = tube
	rm.mesh = rb
	rm.instance_count = rails.size()
	for k in rails.size():
		rm.set_instance_transform(k, rails[k])
	var ri := MultiMeshInstance3D.new()
	ri.multimesh = rm
	_stairs.add_child(ri)

## (Re)builds the riser to the boom head: 3 m sections with a clamp at every
## joint and a bracket to the tower between. Called at the start and after
## every climb, as the line is extended with the tower.
func rebuild_riser() -> void:
	var pinned := []
	for c in clamps:
		pinned.append(c["pinned"])
		(c["node"] as Node).queue_free()
		(c["label"] as Node).queue_free()
	for s in sections:
		(s["node"] as Node).queue_free()
	clamps.clear()
	sections.clear()
	var top: float = game.riser_top_y() if kit == "tower" else 0.0
	riser_top = top
	# (Spire: the caged ladder goes on up the column to the work platform round its head)
	var ladder_top: float = top + (-0.9 if STACK or COLUMN else 0.0)
	for r in ladder_rails:
		r.visible = kit == "tower" and not STAIRS
	ladder_rungs.visible = kit == "tower" and not STAIRS
	if STAIRS:
		_build_stairs(ladder_top)
	elif kit == "tower":
		var galv := F.color_mat(Color("b4bcc1"))
		for i in ladder_rails.size():
			var rr := ladder_rails[i]
			if STACK or COLUMN:
				rr.material_override = galv
			rr.position = Vector3(LADDER.x + 0.15, ladder_top * 0.5, LADDER.z + (-0.28 if i == 0 else 0.28))
			rr.scale.y = ladder_top
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var bm := BoxMesh.new()
		bm.size = Vector3(0.05, 0.05, 0.56)
		bm.material = galv if STACK or COLUMN else F.mat("yellow_dark")
		mm.mesh = bm
		var n := int(ladder_top / 0.35)
		mm.instance_count = n
		for i in n:
			mm.set_instance_transform(i, Transform3D(Basis(), Vector3(LADDER.x + 0.15, 0.3 + i * 0.35, LADDER.z)))
		ladder_rungs.multimesh = mm
	var turn := PIPE_TURN + Vector3(0, 0.6, 0)
	_line(ground_pipe, pf(-2.9, 0.0, 0.6), turn if kit == "tower" else pf(-2.91, 0.0, 0.6), PIPE_R)
	if STACK:
		# (along the podium's wall, in through it at the column's x, and the 90 degree bend at the foot
		# of the stack on the ground floor, where the line turns up through the openings)
		_line(ground_pipe2, turn, PIPE_IN + Vector3(0, 0.6, 0), PIPE_R)
		_line(ground_pipe3, PIPE_IN + Vector3(0, 0.6, 0), Vector3(RISER.x, 0.6, RISER.z), PIPE_R)
		_pipe_bends[0].position = PIPE_IN + Vector3(0, 0.6, 0)
		_pipe_bends[1].position = Vector3(RISER.x, 0.6, RISER.z)
	else:
		_line(ground_pipe2, turn, Vector3(RISER.x, 0.6, RISER.z), PIPE_R)
	ground_pipe3.visible = STACK and kit == "tower"
	for bend in _pipe_bends:
		bend.visible = STACK and kit == "tower"
	_riser_step()
	ground_pipe2.visible = kit == "tower"
	_pipe_bend.visible = kit == "tower"

	# Joints: the bend at the base, then every 3 m up the riser. In the truck
	# kit the joints are along the truck's own deck pipe, reachable from the ground.
	var want: Array[Vector3] = []
	if kit == "tower":
		var y := 0.6
		while y < top - 0.8:
			want.append(riser_at(y))
			y += PIPE
	else:
		for off in [Vector3(-2.6, 1.0, -0.75), Vector3(-1.2, 1.0, -0.75), Vector3(0.2, 1.0, -0.75)]:
			want.append(PUMP_POS + off)
	for i in want.size():
		var c := _make_clamp(false, _on_mast(want[i].y))
		var node: Node3D = c["node"]
		node.position = want[i]
		if kit == "truck":
			node.rotation.z = PI * 0.5   # horizontal pipe
		else:
			node.rotation.y = RISER_CLAMP_YAW
		add_child(node)
		var lab := F.label3d("C%d" % (i + 1), 30, Color("cfd8e3"))
		lab.position = want[i] + Vector3(0.0, 0.45, 0.45)
		lab.visible = false
		add_child(lab)
		c["pos"] = want[i]
		c["label"] = lab
		# (a 2-bolt clamp has no safety pin to leave out)
		c["pinned"] = (pinned[i] if i < pinned.size() else true) or c["bolted"]
		c["present"] = true
		c["open"] = 0.0
		c["crust_amt"] = 1.0
		clamps.append(c)
	# Sections between joints, plus the last run up to the boom
	for i in want.size():
		var a := want[i]
		var b: Vector3
		if i + 1 < want.size():
			b = want[i + 1]
		elif kit == "tower":
			b = riser_at(top)
		else:
			b = PUMP_POS + Vector3(1.6, 1.0, -0.75)
		var sm := MeshInstance3D.new()
		add_child(sm)
		if absf(a.z - b.z) > 0.5 and absf(a.x - b.x) < 0.01:
			# (the pipe that turns back across the podium's roof: up to it here; _riser_step draws
			# the run across and the rest)
			b = Vector3(a.x, STEP_Y + 0.35, a.z)
		_line(sm, a + (b - a).normalized() * 0.08, b - (b - a).normalized() * 0.08, PIPE_R)
		if STACK or COLUMN:
			sm.material_override = F.color_mat(Color("c4281c"))     # (SCP's line up the column is red)
		sections.append({"a": a, "b": b, "node": sm})
	# (the boom truck: the clamp at the boom's tip, where the end hose couples on. It's changed
	# with the boom brought down, boom_clamp.gd)
	boomclamp = null
	if kit == "truck" and game != null and game.get("bowen") == true:
		boomclamp = BoomClamp.new(self)
		boomclamp.add()
	for b in brackets:
		b.queue_free()
	brackets.clear()
	if kit == "tower":
		var by := 2.1
		while by < top - 0.5:
			# (Spire: the ladder's own bracket, across the pipe)
			var br := F.box(Vector3(0.14, 0.12, 0.55), F.mat("yellow_dark"), riser_at(by) + Vector3(0, 0, -0.38)) if not (STACK or COLUMN) \
				else F.box(Vector3(0.08, 0.1, 0.62), F.color_mat(Color("b4bcc1")), riser_at(by) + Vector3(0.32, 0, 0))
			add_child(br)
			brackets.append(br)
			by += PIPE

func _line(m: MeshInstance3D, a: Vector3, b: Vector3, r: float) -> void:
	if m.mesh == null:
		var cm := CylinderMesh.new()
		cm.top_radius = r
		cm.bottom_radius = r
		cm.height = 1.0
		cm.radial_segments = 10
		m.mesh = cm
		m.material_override = F.mat("pipe")
	F.stretch(m, a, b, 0.05)

func _truck_mesh() -> Node3D:
	# The agitator, modelled (tools/blender/plant.py): cab-over cab, twin
	# drive axles, the drum on its pedestals, charging hopper and chute
	var t := Node3D.new()
	t.add_child(F.prop("Truck", {}, PLANT))
	var drum := Node3D.new()
	drum.name = "Drum"
	# (tipped up at the tail, the mouth to the charging hopper, as real
	# agitators sit)
	drum.position = Vector3(-0.6, 2.4, 0)
	drum.rotation.z = -0.2
	t.add_child(drum)
	drum.add_child(F.prop("TruckDrum", {}, PLANT))
	# A chute extension, swung out to reach the hopper when the truck's on it
	var ext := Node3D.new()
	ext.name = "ChuteExt"
	ext.position = Vector3(-4.55, 1.62, 0)
	ext.add_child(F.prop("ChuteExt", {}, PLANT))
	ext.visible = false
	t.add_child(ext)
	var lab := F.label3d("", 34, Color.WHITE)
	lab.name = "Docket"
	lab.position = Vector3(0, 4.3, 0)
	t.add_child(lab)
	# The load's age, big, above the docket: the first thing the truck hand
	# reads, before any slump test
	var age := F.label3d("", 64, Color.WHITE)
	age.name = "Age"
	age.position = Vector3(0, 6.3, 0)
	age.visible = false
	# (it gives way to a name tag or a pop it would land on: world_labels.gd)
	age.set_meta("dc_pri", 55)
	age.set_meta("dc_mode", "hide")
	age.add_to_group("tv_words")
	t.add_child(age)
	# (a blob shadow under it, on Lite: look_fx.gd)
	var blob := LookFx.blob(Vector2(9.0, 2.9))
	t.add_child(blob)
	return t


# ------------------------------------------------------------------ pour flow

## Called when a pour starts. `cfg` holds the level's outside factors.
var quiet := false           # level 1: good loads, one well-warned spike, nothing else

func start_pour(need: float, cfg: Dictionary) -> void:
	needed_m3 = need
	quiet = bool(cfg.get("quiet", false))
	interval = 9.5 * float(cfg.get("traffic", 1.0))
	late_extra = float(cfg.get("late", 0.0))
	ordered = 0.0
	_backed_in = 0
	hopper = 0.0
	speed_high = true
	idle_t = 0.0
	live = false
	_prime_t = 0.0
	air = 0.0
	air_travel = -1.0
	bad_volume = 0.0
	bad_kind = ""
	_bad_pumped = 0.0
	spike_on = false
	spike_t = 0.0
	tripped = false
	_spike_in = _spike_gap(true)
	# (the pump op's own checks this pour: prime on low, grease, water box, rock on the grate)
	if pump_checks == null:
		pump_checks = PumpChecks.new(game)
	pump_checks.start_pour()
	fail_i = -1
	wear = 0.0
	burst = false
	blocked = false
	block_found = false
	_clear_job()
	stats = {"bursts": 0, "whips": 0, "blocks": 0, "bad_loads": 0, "rejected": 0, "unpinned": 0, "jobs": 0, "spikes": 0, "spike_best": -1.0, "spike_missed": 0, "best_streak": 0, "wrong_mix_caught": 0, "skipped": 0, "skipped_bad": 0, "creep_caught": 0, "radio_right": 0, "hopper_spill": 0.0}
	skips = 0
	chute = 2
	_band_t = 0.0
	_spill_t = 0.0
	_creep_caught = false
	_radio_t = null
	if wash:
		wash.reset()
	streak = 0
	for t in trucks:
		(t["node"] as Node).queue_free()
	trucks.clear()
	bay_truck = null
	staged = null
	# The first two trucks are already waiting when the pour starts, and the
	# first has backed onto the hopper during the pre-start, so the slump test
	# can happen straight away instead of everyone watching it reverse in
	_spawn_truck(true)
	_spawn_truck(true)
	if not trucks.is_empty():
		var first: Dictionary = trucks[0]
		first["slot"] = "A"
		var pose: Array = _slot_pose("A")
		(first["node"] as Node3D).position = pose[0]
		(first["node"] as Node3D).rotation.y = _yaw_for(pose[1])
		_set_truck(first, "bay")
		# (the first load of the pour gets a slump test: do it while the
		# line's being primed)
		_backed_in = 1
		first["why"] = "first load"
	_arrive_t = interval

func end_pour() -> void:
	if pump_checks != null:
		pump_checks.end_pour()
	pumping = false
	reversing = false
	spike_on = false
	tripped = false
	live = false
	fail_i = -1
	burst = false
	blocked = false
	_clear_job()
	beacon.visible = false
	drips.emitting = false
	grout_spray.emitting = false
	# The crew remakes anything left open between pours
	for c in clamps:
		c["present"] = true
		c["drive"] = 1.0
		_set_open(c, 0.0)
		(c["node"] as Node3D).visible = true
		(c["crust"] as Node3D).visible = false
		(c["gasket"] as Node3D).visible = false
	for s in sections:
		(s["node"] as Node3D).visible = true
	for t in trucks:
		if t["state"] in ["queue", "arrive", "called"]:
			_set_truck(t, "road")
		elif t["state"] in ["bay", "check", "docket"]:
			# (a truck still at the bay with its test open: the pour's over, so it heads off too.
			# Round 7: its "use it / add water / send it back" call hung over the next build)
			_set_truck(t, "leave_wait")

## True while the line can't pump: burst, or opened up for a repair.
## The line's down while a joint's burst or any repair is under way: nobody
## pumps with a line hand on a joint.
func line_down() -> bool:
	return burst or job_kind != ""

## Seconds of pumping between spikes, by the Incidents setting.
func _spike_gap(first := false) -> float:
	var lvl: int = game.incident_level() if game and game.has_method("incident_level") else 1
	var gap: Vector2 = [Vector2(40, 60), Vector2(22, 34), Vector2(16, 26), Vector2(11, 19)][clampi(lvl, 0, 3)]
	if game and game.tutorial:
		gap = Vector2(26, 34)
	if quiet:
		# (one, once the pumping's settled in, and that's it)
		return randf_range(30.0, 40.0) if first else INF
	# (more often up the tower: a taller line, a harder push, floor_curve.gd)
	return randf_range(gap.x, gap.y) * (0.6 if first else 1.0) * FloorCurve.spike_gap(game)

## Every frame of the pour: run the spike that's on, count down to one a
## failure has set off (a clamp letting go, a plug forming), and, while the
## line's pumping steadily, to the next random one.
func _spikes(delta: float) -> void:
	if spike_on:
		spike_t += delta
		if fmod(spike_t, 0.35) < delta:
			game.sfx.hit("knock")
		if spike_t > SPIKE_LIMIT:
			_missed_spike()
		return
	if _pending_cause != "":
		_spike_in -= delta
		spike_warn = true   # (the close-up's already up: something's going)
		if _spike_in <= 0.0:
			_start_spike(_pending_cause)
			_pending_cause = ""
		return
	# Once the warning's up it's seen through: a moment off the pump button
	# (the boom moving on, the hopper dipping) doesn't take the gauge close-up
	# away and put it back, over and over
	if spike_warn and live and not tripped and not blocked and fail_i < 0 and not (game.ops and game.ops.busy()):
		_spike_in -= delta
		if _spike_in <= 0.0:
			_start_spike("")
		return
	# Random spikes only in steady pumping, with the line sound
	if not pumping or not live or tripped or blocked or fail_i >= 0 or hopper < 0.4 or (game.ops and game.ops.busy()):
		spike_warn = false
		return
	_spike_in -= delta
	# Half a second before, the gauge close-up pops up: eyes on the needle
	# (on the quiet level, longer, with the needle creeping up first)
	spike_warn = _spike_in <= (QUIET_WARN if quiet else SPIKE_WARN)
	if _spike_in <= 0.0:
		_start_spike("")

func _start_spike(cause: String) -> void:
	spike_on = true
	spike_warn = false
	spike_t = 0.0
	_spike_cause = cause
	stats["spikes"] += 1
	game.sfx.hit("hiss")
	# (the line kicks: a jolt and a breath of oil mist off the pump's rams)
	game.impact.steam(PUMP_POS + Vector3(0, 1.4, 0), Vector3(0, 1, 0), 10)
	game.impact.jolt(PUMP_POS, 0.25)
	# (said once: the gauge close-up with its A, the red A over the pump
	# operator and their phone. No banner, no ticket.)
	var op = game.crew.crew.get("pump") if game.crew else null
	if op != null:
		game.haptic(op, "80,40,80")

## Something's gone on the line (a clamp starts to let go, a plug forms): the
## needle jumps half a second later, and killing the pump is the first step
## of the repair. (Nothing to see if the pump's already off.)
func _herald(cause: String) -> void:
	if tripped or spike_on or _pending_cause != "" or game.phase != "pour":
		return
	_pending_cause = cause
	_spike_in = SPIKE_WARN

## Nobody killed it in time.
func _missed_spike() -> void:
	spike_on = false
	_kill_show_t = 0.9
	stats["spike_missed"] += 1
	_spike_in = _spike_gap()
	var cause := _spike_cause
	_spike_cause = ""
	match cause:
		"clamp":
			# Pumping on into a clamp that's letting go: it blows
			if fail_i >= 0 and not burst and job_kind == "" and not game.tutorial:
				game.hud.toast("Nobody killed the pump: the clamp's blown!", 2.4)
				_burst()
		"block":
			game.hud.toast("Nobody killed the pump: it's rammed the plug in hard!", 2.4)
			game.score.award(game.crew.crew.get("pump") if game.crew else null, -15, "Pumped into a blockage")
		_:
			# It either packs the line solid, or the hammer blows a joint's
			# gasket and that clamp starts weeping (no warning spike for
			# those: this was it)
			if stats["spike_missed"] % 2 == 1 and not blocked:
				game.hud.toast("Nobody killed the pump: the spike's packed the line!", 2.4)
				_block(false, true)
			elif fail_i < 0 and not blocked:
				game.hud.toast("Nobody killed the pump: the spike's cracked a joint!", 2.4)
				start_failure(true)
				wear = 0.4
			elif not blocked:
				_block(false, true)

## Whether the weeping clamp's swap is due now: it's spitting, or burst, or the pump's stopped
## anyway, or it's a changeover (no truck discharging).
func swap_due() -> bool:
	if fail_i < 0:
		return false
	return burst or job_kind != "" or wear >= SPIT_WEAR or not pumping or tripped or changeover()

## Between trucks: none discharging into the hopper.
func changeover() -> bool:
	for t in trucks:
		if t["state"] == "pour":
			return false
	return true

## True while a repair is still owed: the pump can't be restarted into it.
func repair_pending() -> bool:
	return blocked or burst or fail_i >= 0 or job_kind != ""

## The pump operator kills the pump on a spike. Points for how fast.
func kill_pump(p) -> void:
	if not spike_on:
		return
	var react := spike_t
	spike_on = false
	_spike_cause = ""
	_spike_in = _spike_gap()
	_kill_show_t = 0.9
	tripped = true
	_tripped_t = 0.0
	_restart_t = 0.0
	if float(stats.get("spike_best", -1.0)) < 0.0 or react < float(stats["spike_best"]):
		stats["spike_best"] = react
	for row in SPIKE_PAY:
		if react < float(row[0]):
			var at: Vector3 = PUMP_POS + Vector3(0, 3.2, 0)
			game.score.award(p, int(row[1]), "Spikes killed", at)
			# (normal size: the big result card says it on screen now, stakes_card.gd; a big word here too
			# said it twice and sat behind the gauge close-up. Clip review round 6)
			game.world_labels.pop("%s · %.2f s" % [row[2], react], at + Vector3(0, 0.8, 0), Color("7cd992") if react < 1.0 else Color("ffc72c"))
			break
	game.sfx.hit("thunk")
	# (killed: the pressure lets go in a puff, and the pump settles on its legs)
	game.impact.steam(PUMP_POS + Vector3(0, 1.4, 0), Vector3(0, 1, 0), 28)
	game.impact.steam(PUMP_POS + Vector3(0, 1.0, 0), Vector3(1, 0.4, 0), 12)
	game.impact.steam(PUMP_POS + Vector3(0, 1.0, 0), Vector3(-1, 0.4, 0), 12)
	# (a jolt through the screen and a ring on the ground at the pump: the kill lands like a hit)
	game.impact.thud(PUMP_POS, 0.8)
	game.impact.jolt(PUMP_POS, 0.5)
	if react < float(SPIKE_PAY[0][0]):
		p.bark("%.1f s KILL" % react)
	p.bounce()

## Back on after a spike: a stroke in reverse eases it, then forward again.
func restart(p) -> void:
	if not tripped or repair_pending():
		return
	tripped = false
	_restart_t = 0.0
	_spike_in = _spike_gap()
	game.sfx.hit("thunk")
	if p != null:
		game.score.award(p, 5, "Pump restarted")
		p.bounce()

func _clear_job() -> void:
	job_kind = ""
	job_steps = []
	fix_step = 0
	fix_i = -1
	fix_prog = 0.0
	_job_t = 0.0

## Runs the pump for one frame. `want` is the boom remote's pump button.
## Returns m³ delivered at the hose this frame.
func run(delta: float, want: bool) -> float:
	# (stopped at the panel to clear the grate: pump_checks.gd)
	pumping = want and not line_down() and not reversing and not tripped and not (pump_checks != null and pump_checks.stopped)
	wet_q = 0.0
	if tripped and not repair_pending():
		_tripped_t += delta
		if _tripped_t > RESTART_AUTO:
			game.hud.toast("The leading hand's restarted the pump", 1.8)
			restart(null)
	var q := 0.0
	if pumping:
		var rate: float = PUMP_Q * (1.0 if speed_high else LOW) * (pump_checks.output_k() if pump_checks != null else 1.0)
		if blocked:
			# (not while the spike it set off is still the pump operator's to
			# catch: they get their full chance before anything blows)
			_over_t += 0.0 if spike_on or _pending_cause != "" else delta
			if _over_t > 2.6 and _block_burst:
				# It's already blown a joint once: the pump's relief valve
				# cuts in at full pressure and it just stalls
				_over_t = 0.0
				game.hud.toast("Pump's maxed out against the blockage. Stop pumping!", 1.6)
			elif _over_t > 2.6:
				# Pumping into a blockage: the joint below the plug lets go
				_over_t = 0.0
				_block_burst = true
				fail_i = clampi(block_s, 0, clamps.size() - 1)
				_burst()
				return 0.0
		else:
			_over_t = 0.0
			q = minf(rate * delta, hopper)
			if hopper < 0.04:
				# Sucking air. On low the pump just stutters; on high it drags
				# air into the line, and that comes out at the hose as a whip
				air += delta * (1.0 if speed_high else 0.25)
			hopper -= q
			if q > 0.0:
				idle_t = 0.0
				if not live:
					live = true
					_prime_t = 0.0
					game.hud.toast("Priming the line with slurry", 1.4)
				_prime_t += delta
				if _prime_t < 1.0:
					q = 0.0
				if bad_volume > 0.0:
					var take := minf(bad_volume, rate * delta)
					bad_volume -= take
					if bad_kind in ["old", "stiff"] and not speed_high:
						# (gently on low: what had started to pack eases through)
						_bad_pumped = maxf(0.0, _bad_pumped - take * 0.8)
					else:
						_bad_pumped += take
					if bad_kind == "wet":
						wet_q = minf(take, q)
					if _bad_pumped > 1.4 and bad_kind in ["old", "stiff"] and not blocked:
						_block(true)
						_bad_pumped = 0.0
					if bad_volume <= 0.0:
						_bad_pumped = 0.0   # (that load's through)
						_creep_caught = false
				if air > 0.45 and air_travel < 0.0:
					air_travel = 0.0
					game.hud.toast("Hopper ran dry: air in the line!", 1.8)
				if air_travel >= 0.0:
					air_travel += delta
					if air_travel > 1.6:
						air_travel = -1.0
						air = 0.0
						stats["whips"] += 1
						game.score.award(null, -30, "Hose whip", game.hose_end.global_position)
						whip.emit()
		if fail_i >= 0 and not burst:
			# (a clamp left without its safety pin works loose faster)
			var was := wear
			var span := WEEP_TIME if wear < SPIT_WEAR else WEAR_TIME
			wear += delta / span * (1.0 if speed_high else 0.45) * (1.0 if clamps[fail_i]["pinned"] else 1.6)
			if was < SPIT_WEAR and wear >= SPIT_WEAR:
				# (it's spitting now: kill the pump, the swap can't wait for the changeover)
				game.hud.toast("C%d spitting! Kill the pump" % (fail_i + 1), 2.0)
				_herald("clamp")
			if wear >= 1.0:
				_burst()
	else:
		_over_t = 0.0
		if live and not reversing:
			# While a joint's open for repair the crew keep the line moving by
			# hand where they can, so it goes off slower (but it still goes off)
			# (not while a joint's open: the crew wash the line through)
			if job_kind == "":
				idle_t += delta
			if idle_t > SET_TIME and not blocked:
				_block(false)
	return q

## A section between two joints packs solid.
func _block(from_bad: bool, heralded := false) -> void:
	if clamps.size() < 2:
		return
	if not heralded:
		_herald("block")
	blocked = true
	block_found = false
	_block_burst = false
	_blocked_t = 0.0
	var lo := 0
	if kit == "tower" and clamps.size() > 3:
		lo = clamps.size() / 3
	block_s = randi_range(mini(lo, _fault_top() - 1), maxi(0, _fault_top() - 1))
	if force_top_block:
		force_top_block = false
		block_s = _fault_top() - 1        # (dev --trucktest: the plug in the top section)
	# On a long riser the gauge and the pump's stroke put the plug within a few pipes: the ones
	# below are chalked dull already, so it's three or four knocks to find, not thirty
	if kit == "tower" and sections.size() > 6 and block_s >= 3:
		_chalk(block_s - 3, true)
	if game.autotest:
		var ys: Array = []
		for c in clamps:
			ys.append(snappedf(float(c["pos"].y), 0.1))
		print("[autotest]   block in section %d of %d, clamps at %s, riser top %.1f, deck %.1f" % [block_s, clamps.size(), str(ys), riser_top, game.work_y])
	stats["blocks"] += 1
	stats["jobs"] += 1
	if game.get("run_stats") != null:
		game.run_stats.blocked(from_bad)
	game.score.award(null, -20, "Line blocked", clamps[block_s]["pos"] + Vector3(0, 1.5, 0))
	if game.autotest:
		print("[autotest]   BLOCKED in the section above C%d" % (block_s + 1))
	if from_bad:
		# One blockage per bad load: the crew dump what's left of it out of
		# the hopper and send the truck back, so it can't pack pipe after pipe
		var dumped := minf(hopper, bad_volume)
		hopper -= dumped
		bad_volume = 0.0
		bad_kind = ""
		_bad_pumped = 0.0
		for t in trucks:
			if t.get("bad", "") != "" and t["state"] in ["pour", "ready"]:
				t["bad"] = ""
				ordered -= float(t["load"])
				_set_truck(t, "leave_wait")
				_arrive_t = minf(_arrive_t, 2.0)
		game.hud.toast("That load's packed in the line. Blockage! The rest of it's dumped and the truck's sent back.", 2.6)
	else:
		game.hud.toast("The line sat too long and went off. Blockage!", 2.2)
	game.sfx.hit("thunk")

## The highest joint a fault can come at. Spire's line rides the boom's column on up past the deck:
## the joints up there are the climb crew's, so faults keep to the line under the deck (as they did
## when it turned in under the slab).
func _fault_top() -> int:
	var hi := clamps.size() - 1
	if boomclamp != null:
		hi = boomclamp.j - 1   # (the tip clamp is no joint in the pipe: a plug never sits past it)
	if STACK:
		while hi > 1 and float(clamps[hi]["pos"].y) > game.work_y + 1.0:
			hi -= 1
	return hi

func start_failure(heralded := false) -> void:
	if clamps.is_empty() or fail_i >= 0 or burst or blocked or job_kind != "":
		return
	# (a weep doesn't stop the pump: it's watched till the changeover. Only a spit does, below)
	# A clamp left without its safety pin goes first
	var pick := -1
	for i in clamps.size():
		if not clamps[i]["pinned"]:
			pick = i
	if pick < 0:
		var lo := 0
		var hi := _fault_top()
		if kit == "tower" and clamps.size() > 2:
			lo = mini(1, hi)
		pick = randi_range(lo, hi)
		# Dev (`--midclamp`): the one halfway up, between the deck and the street
		if OS.get_cmdline_user_args().has("--midclamp"):
			pick = clamps.size() / 2
	# (on the boom truck it's the tip clamp that weeps: the boom comes down for it, boom_clamp.gd)
	if boomclamp != null and clamps[pick]["pinned"]:
		pick = boomclamp.j
	fail_i = pick
	# (the one letting go is an old clamp: its wedge head's mushroomed out)
	WedgeClamp.set_worn(clamps[pick], true)
	wear = 0.0
	stats["jobs"] += 1
	# (says what the box and the ticket say: between trucks it's swap it now. Round 6 check)
	if boomclamp != null and pick == boomclamp.j:
		game.hud.toast("Tip clamp weeping: %s" % ("pump off, bring the boom down to swap it" if changeover() else "watch it, the boom comes down for it at the changeover"), 2.2)
	else:
		game.hud.toast(("C%d weeping: pump off, swap it now, between trucks" if changeover() else "C%d weeping: watch it, change the seal at the changeover") % (pick + 1), 2.2)

func _burst() -> void:
	if game.autotest:
		print("[autotest]   BURST at C%d (%.0f m), pressure %.0f" % [fail_i + 1, clamps[fail_i]["pos"].y, pressure])
	burst = true
	pumping = false
	stats["bursts"] += 1
	game.score.award(null, -50, "Clamp burst", clamps[fail_i]["pos"] + Vector3(0, 1.0, 0))
	var c: Dictionary = clamps[fail_i]
	var at: Vector3 = c["pos"]
	burst_fx.position = at
	burst_fx.restart()
	burst_fx.emitting = true
	c["present"] = false
	(c["node"] as Node3D).visible = false
	(c["crust"] as Node3D).visible = true
	_fly_clamp(at, null)
	_fly_v = Vector3(randf_range(2.0, 5.0), 7.0, randf_range(1.0, 4.0))
	grout_spray.position = at
	grout_spray.emitting = true
	game.shake = 1.0
	game.sfx.hit("bang")
	game.impact.splash(at, 1.0, game.impact.CONCRETE, maxf(0.0, at.y - 3.0))
	game.impact.sparks(at, Vector3.UP, 14)
	game.hud.toast("C%d BURST!" % (fail_i + 1), 2.0)
	if job_kind == "block":
		_clear_job()
	_start_job("burst", fail_i)

func _fly_clamp(at: Vector3, to) -> void:
	if flying:
		flying.queue_free()
	var c := _make_clamp()
	flying = c["node"]
	flying.position = at
	add_child(flying)
	_fly_to = to

func _start_job(kind: String, j: int) -> void:
	job_kind = kind
	_worker = null   # (whoever tapped to find a plug isn't the one doing the job: the one at the joint sets it)
	fix_step = 0
	fix_prog = 0.0
	_job_t = 0.0
	_nagged = false
	match kind:
		"burst":
			job_steps = [["clean", j], ["kit", j], ["close", j], ["pin", j]]
		"clamp":
			# (pressure off first: reverse on the belt remote till the gauge reads 0, then open.
			# A clamp opened under pressure can blow the plug out at you, John 29 Nov)
			job_steps = [["depress", j], ["open", j], ["clean", j], ["kit", j], ["close", j], ["pin", j]]
		"block":
			var u := j + 1
			job_steps = [["depress", j], ["open", j], ["open", u], ["lower", u], ["pipe", u], ["close", u], ["pin", u], ["close", j], ["pin", j]]
	# (a 2-bolt clamp up Spire's mast has no safety pin: nothing to put in)
	job_steps = job_steps.filter(func(st): return st[0] != "pin" or st[1] >= clamps.size() or not bool(clamps[st[1]].get("bolted", false)))
	fix_i = j

## The operation the current repair step needs ("" if no job).
func _step_name() -> String:
	if job_steps.is_empty() or fix_step >= job_steps.size():
		return ""
	return job_steps[fix_step][0]

func _advance() -> void:
	fix_step += 1
	fix_prog = 0.0
	if fix_step >= job_steps.size():
		_finish_job()
	else:
		fix_i = job_steps[fix_step][1]

func _finish_job() -> void:
	_job_serial += 1
	var j: int = job_steps[0][1]
	var bonus := {"clamp": [40, "Clamp swapped before it burst"], "burst": [20, "Burst joint remade"], "block": [40, "Blockage cleared"]}
	if _worker != null and bonus.has(job_kind):
		game.score.award(_worker, bonus[job_kind][0], bonus[job_kind][1], clamps[j]["pos"] + Vector3(0, 1.2, 0))
	if game.autotest:
		print("[autotest]   fixed C%d (%s), pinned %s" % [j + 1, job_kind, clamps[j]["pinned"]])
	match job_kind:
		"block":
			blocked = false
			block_found = false
			game.hud.toast("New pipe in. Line's clear.", 1.6)
		_:
			fail_i = -1
			wear = 0.0
			burst = false
			game.hud.toast("C%d remade%s" % [j + 1, "" if clamps[j]["pinned"] else " (no safety pin!)"], 1.6)
	grout_spray.emitting = false
	_celebrate(clamps[j]["pos"])
	_clear_job()
	idle_t = 0.0   # washed through while it was open
	# A burst caused by a blockage leaves the blockage to find
	if blocked and block_found:
		_start_job("block", block_s)

## Keeps a missed button from stalling the pour: the call goes out loud, then
## the crew get round it themselves (slower, and it costs points).
func _watchdog(delta: float) -> void:
	# Found but no repair under way (it was found mid another job): start it
	if blocked and block_found and job_kind == "" and block_s >= 0:
		_start_job("block", block_s)
	if blocked and not block_found and job_kind == "":
		_blocked_t += delta
		if _blocked_t > FIND_AUTO:
			block_found = true
			game.hud.toast("The pump op heard the plug: above C%d" % (block_s + 1), 2.2)
			_start_job("block", block_s)
	if job_kind == "":
		return
	_job_t += delta
	if _job_t > JOB_MAX:
		game.hud.toast("The leading hand jumps in to finish the joint", 2.2)
		_force_finish()

## Finishes the repair under way in one go, everything left as a proper job.
func _force_finish() -> void:
	var j: int = job_steps[0][1]
	if game.autotest:
		# (counted as a [check] force by run_stats.gd: nobody finished the job, the watchdog did)
		print("[check] force line at %.0f s into the pour: C%d %s finished by the watchdog on step '%s'" % [game.phase_t, j + 1, job_kind, _step_name()])
	var c: Dictionary = clamps[j]
	if not c["present"]:
		var old: Node3D = c["node"]
		var fresh := _make_clamp(true, bool(c.get("bolted", false)))
		for key in ["node", "ha", "hb", "pin", "crust", "gasket", "mat", "wedge", "mush", "worn", "drive", "bolted", "nuts"]:
			c[key] = fresh[key]
		old.queue_free()
		(c["node"] as Node3D).position = c["pos"]
		if kit == "truck" and not c.get("tip", false):
			(c["node"] as Node3D).rotation.z = PI * 0.5
		else:
			(c["node"] as Node3D).rotation.y = RISER_CLAMP_YAW
		add_child(c["node"])
		c["present"] = true
	for k in [j, j + 1]:
		if k < clamps.size():
			var ck: Dictionary = clamps[k]
			ck["crust_amt"] = 0.0
			(ck["crust"] as Node3D).visible = false
			(ck["gasket"] as Node3D).visible = false
			ck["pinned"] = true
			(ck["pin"] as Node3D).visible = true
			(ck["pin"] as Node3D).position.y = 0.0
			ck["drive"] = 1.0
			_set_open(ck, 0.0)
	if job_kind == "block" and block_s < sections.size():
		(sections[block_s]["node"] as Node3D).visible = true
	_worker = null
	_finish_job()

func _celebrate(at: Vector3) -> void:
	game.pop("Joint remade!", at + Vector3(0, 0.6, 0))
	sparkle.position = at
	sparkle.restart()
	sparkle.emitting = true
	game.sfx.hit("ding")

# ------------------------------------------------------------------ trucks

func _spawn_truck(waiting: bool, top_up := false) -> void:
	if ordered >= needed_m3 * 1.12 and not top_up:
		return
	var load := load_m3 if top_up else minf(load_m3, needed_m3 * 1.12 - ordered + 0.5)
	ordered += load
	# (Spire's one bay has no second truck stood by to swap in, so a bad load costs the pour far more
	# there: half as many turn up)
	# (and more of them turn up off spec the higher the tower goes: floor_curve.gd)
	var r := 1.0 if quiet else FloorCurve.load_roll(game, randf() * (2.0 if KERB else 1.0))
	var slump := randf_range(SPEC_SLUMP - 17.0, SPEC_SLUMP + 17.0)
	if force_bad > 0 and trucks.size() >= 1:
		force_bad -= 1
		r = 1.0
		slump = 170.0                          # (dev --trucktest: too wet, it goes back)
	var age := randf_range(22.0, 45.0)
	if r < 0.09:
		slump = randf_range(52.0, 70.0)        # stiff: the water held back brings it up
	elif r < 0.14:
		slump = randf_range(70.0, 77.0)        # only just stiff: read the tape carefully
	elif r < 0.17:
		slump = randf_range(135.0, 180.0)      # too wet: send it back
	elif r < 0.21:
		slump = randf_range(123.0, 130.0)      # only just wet
	if late_extra > 0.0 and randf() < 0.4:
		age += late_extra                       # stuck in traffic
	var node := _truck_mesh()
	add_child(node)
	var t := {"node": node, "state": "arrive", "t": 0.0, "age": age, "slump": slump, "load": load, "checked": false, "verdict": "", "pos": Vector3((KERB_IN_X if KERB else MACARTHUR_X) if not waiting else _slot_x(_queue_count()), 0, ROAD_Z)}
	node.position = t["pos"]
	node.position.z = _in_z(node.position.x)
	trucks.append(t)
	if waiting:
		_set_truck(t, "queue")

func _queue_count() -> int:
	var n := 0
	for t in trucks:
		if t["state"] in ["queue", "arrive"]:
			n += 1
	return n

## Queue slots run back along the road to the west of the site entrance.
func _slot_x(slot: int) -> float:
	if KERB:
		# (one stands ready in the kerb lane behind the pump; nothing queues in Ann St, but if a
		# second ever turns up it holds back down the lane)
		return KERB_READY.x - slot * 12.0
	return QUEUE_X - slot * 10.0

func _set_truck(t: Dictionary, s: String) -> void:
	var was: String = t.get("state", "")
	t["state"] = s
	t["t"] = 0.0
	if game.autotest and OS.get_cmdline_user_args().has("--trucklog"):
		print("[trucklog] %.1f truck %d %s -> %s hopper %.1f" % [game.pour_clock, (t["node"] as Node).get_instance_id() % 1000, was, s, hopper])
	if s == "back" and not game.sfx.has_loop("truck_beeper"):
		game.sfx.hit("beep")
	# The air brakes go on when it's backed in and off when it pulls out,
	# and the chute's swung down for a pour and stowed after
	if (was == "back" and s != "back") or s == "leave":
		game.sfx.hit("air_brake")
		# (a burst of air under the back wheels, and it rocks on its springs)
		var tn: Node3D = t["node"]
		for sd in [-1.0, 1.0]:
			game.impact.steam(tn.global_transform * Vector3(-3.4, 0.5, 1.2 * sd), Vector3(0, 0.3, 0) + tn.global_transform.basis.z * sd, 6)
	if s in ["pour", "leave_wait"] and was != "ready":
		game.sfx.hit("chute_rattle")
	if s == "pour":
		# A new load on the chute: the hopper's pay is for running this one
		_band_ok = false
		_band_t = 0.0
	if s == "pour" and live:
		_changeover(t)

## A new load's chute opens: if the hopper was still fed, the changeover
## streak grows (and pays more each time); if it ran low first, it's over.
func _changeover(t: Dictionary) -> void:
	var at: Vector3 = (t["node"] as Node3D).position + Vector3(0, 4.6, 0)
	var who = game.crew.crew.get("line") if game.crew else null
	if hopper > HOPPER_CAP * 0.12:
		streak += 1
		stats["best_streak"] = maxi(int(stats.get("best_streak", 0)), streak)
		if streak >= 2:
			game.pop("Tight changeover x%d" % streak, at, Color("ffd23f"))
			if who != null:
				game.score.award(who, mini(3 * streak, 15), "Tight changeovers")
	else:
		if streak >= 2:
			game.pop("Hopper ran low: streak over", at, Color("ff9a3d"))
		streak = 0

func _verdict(t: Dictionary) -> String:
	if t.get("mix_wrong", "") != "":
		return "mix"
	if t["age"] > MAX_AGE:
		return "old"
	if t["slump"] > SPEC_SLUMP + SLUMP_TOL:
		return "wet"
	if t["slump"] < SPEC_SLUMP - SLUMP_TOL:
		return "stiff"
	return "ok"

## What was ordered, for the site we're on (the docket must name this tower, not Riverlight).
func _order() -> Dictionary:
	var o := ORDER.duplicate()
	if game != null and game.spire:
		o["site"] = "Spire"
	return o

## The order against what the driver's docket says came on the truck.
func _order_lines(t: Dictionary) -> String:
	var order := _order()
	var load := order.duplicate()
	match t.get("mix_wrong", ""):
		"mpa": load["mpa"] = 32
		"stone": load["stone"] = 10
		"site": load["site"] = "Harbour St"
	# (two short lines over the truck: the load's age is on its card along the bottom, and the
	# phone's docket has the rest; cloud critics 1 Jan: the old three lines covered the trucks)
	return "ORDER   %d MPa · %d mm · %s\nDOCKET %d MPa · %d mm · %s" % [order["mpa"], order["stone"], order["site"], load["mpa"], load["stone"], load["site"]]

## The docket for the truck hand's phone: the order against what came on
## the truck at the bay (or the one they're testing), its age, the water held
## back and the slump once it's measured. Just the paper: whether it's right
## is theirs to read (with docket help on, a wrong line is marked, as on the
## TV). {} when no truck's at the bay.
func phone_docket(p) -> Dictionary:
	var t = null
	for tr in trucks:
		if tr.get("tester") == p and tr["state"] in ["bay", "check", "water", "ready", "docket"]:
			t = tr
	if t == null and bay_truck != null and bay_truck["state"] in ["bay", "check", "water", "ready", "docket"]:
		t = bay_truck
	if t == null:
		return {}
	var order := _order()
	var load := order.duplicate()
	match t.get("mix_wrong", ""):
		"mpa": load["mpa"] = 32
		"stone": load["stone"] = 10
		"site": load["site"] = "Harbour St"
	var help := assist()
	return {"order": ["%d MPa" % order["mpa"], "%d mm stone" % order["stone"], String(order["site"])],
		"docket": ["%d MPa" % load["mpa"], "%d mm stone" % load["stone"], String(load["site"])],
		"bad": [help and load["mpa"] != order["mpa"], help and load["stone"] != order["stone"], help and load["site"] != order["site"]],
		"age": int(t["age"]), "old": float(t["age"]) > MAX_AGE, "max": int(MAX_AGE),
		"water": int(WATER_HELD), "watered": bool(t.get("watered", false)),
		"slump": int(t["measured"]) if t["checked"] and t.has("measured") else -1,
		"spec": [int(SPEC_SLUMP - SLUMP_TOL), int(SPEC_SLUMP + SLUMP_TOL)]}

func docket_text(t: Dictionary) -> String:
	if t.get("eyeballed", false):
		var s0 := _order_lines(t)
		if assist() and t["state"] == "docket":
			s0 += "  ✗ wrong mix" if t.get("mix_wrong", "") != "" else "  ✓"
		return s0
	# (every load's tested on the tower: the docket's read at the call)
	var head := _order_lines(t) + "\n" if kit == "tower" else ""
	if not t["checked"]:
		var why: String = t.get("why", "")
		# (the water held back is on the phone's docket and the slump card, not over the truck)
		return (head + "Slump test: %s" % why) if why != "" else head.strip_edges()
	var s := head + "Slump %d mm" % int(t.get("measured", t["slump"]))
	if not assist():
		return s
	if t.get("mix_wrong", "") != "":
		return s + "  ✗ wrong mix"
	# (going on what was measured, as the operator would)
	match right_call(t):
		"use":
			s += "  ✓"
		"water":
			s += "  ! stiff: add the water"
		_:
			s += "  ✗ over 90 min" if t["age"] > MAX_AGE else "  ✗ send it back"
	return s

# Twin truck feed: one truck backs up to the hopper from the east (A) and the
# other from the south (B), each with its chute over the hopper, so the next
# load can go in the moment the last one's empty. Trucks only ever drive
# forwards or reverse along their own length, one manoeuvring at a time.
static func _bez(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, u: float) -> Vector3:
	var v := 1.0 - u
	return p0 * v * v * v + p1 * 3.0 * v * v * u + p2 * 3.0 * v * u * u + p3 * u * u * u

static func _bez_d(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, u: float) -> Vector3:
	var v := 1.0 - u
	return (p1 - p0) * 3.0 * v * v + (p2 - p1) * 6.0 * v * u + (p3 - p2) * 3.0 * u * u

static func _yaw_for(dir: Vector3) -> float:
	return -atan2(dir.z, dir.x)

func _slot_pose(slot: String) -> Array:
	if kit != "tower" or KERB:
		return [BAY, DIR]
	return [BAY_A2, DIR] if slot == "A" else [BAY_B, DIR]

## Which way the chute extension angles to reach the hopper (local z).
func _chute_side(t: Dictionary) -> float:
	if kit != "tower" or KERB:
		return 0.0
	return 1.0 if t.get("slot", "A") == "A" else -1.0

## The road's inbound lane swings out past the gate, clear of the cabs of the
## trucks parked at 45 degrees in it.
const LANE_OUT := 1.4
static func _lane_z(x: float) -> float:
	if KERB:
		# (out of the ready spot and round the racking and the pump in the next lane)
		return KERB_Z + (KERB_PASS - KERB_Z) * smoothstep(KERB_READY.x + 1.0, KERB_READY.x + 10.0, x)
	return ROAD_Z + LANE_OUT * smoothstep(15.0, 20.5, x)

static func _lane_yaw(x: float) -> float:
	return _yaw_for(Vector3(1.0, 0, (_lane_z(x + 0.5) - _lane_z(x - 0.5))))

## The way in to the queue: along the road (Spire: up Ann St's second lane, then in through the
## gap in the taper to the ready spot in the kerb lane).
static func _in_z(x: float) -> float:
	if KERB:
		return KERB_PASS + (KERB_Z - KERB_PASS) * smoothstep(-17.0, -7.0, x)
	return ROAD_Z

static func _in_yaw(x: float) -> float:
	return _yaw_for(Vector3(1.0, 0, (_in_z(x + 0.5) - _in_z(x - 0.5))))

## The reverse in: from the road (truck facing east) back onto the hopper.
func _back_path(slot: String) -> Array:
	# (along the lane past its own slot, then back on one 45 degree arc: `c`
	# is where the slot's line meets the lane)
	var to: Vector3 = _slot_pose(slot)[0]
	if KERB:
		# (past the bay in the next lane, then back a short way in to the kerb, straightening up
		# along it before the hopper)
		return [Vector3(to.x + 10.0, 0, KERB_PASS), Vector3(to.x + 3.5, 0, KERB_PASS), Vector3(to.x + 5.0, 0, to.z), to]
	if slot == "A" and kit == "tower":
		# (slot A swings out 2 m into the far lane first, as a driver would: on the old tight arc
		# its tail swept through the nose of a truck already on slot B. Round 6 check, 11 Dec)
		var lane := ROAD_Z + LANE_OUT
		var ca: Vector3 = to + DIR * ((lane + 2.0 - to.z) / DIR.z)
		return [Vector3(ca.x + 5.0, 0, lane), ca + Vector3(-2.0, 0, 0), ca + DIR * 1.0, to]
	var c: Vector3 = to + DIR * ((ROAD_Z + LANE_OUT - to.z) / DIR.z)
	return [c + Vector3(9.0, 0, 0), c + Vector3(1.0, 0, 0), c - DIR * 1.0, to]

## The drive out: forwards off the hopper and onto the far lane of the road.
func _leave_path(slot: String) -> Array:
	var at: Vector3 = _slot_pose(slot)[0]
	if KERB:
		# (forwards up the kerb lane past the end of the zone, then out into the traffic)
		return [at, at + DIR * 9.0, Vector3(at.x + 15.0, 0, KERB_Z), Vector3(at.x + 24.0, 0, KERB_PASS)]
	# (straight out far enough that the tail clears the truck on the other slot before the turn:
	# slot A's tail swung through slot B's cab, and B's through A's. Round 6 check, 11 Dec)
	if kit == "tower":
		return [at, at + DIR * (13.0 if slot == "A" else 7.0), Vector3(33.0, 0, EXIT_Z), Vector3(40.0, 0, EXIT_Z)]
	return [at, at + DIR * 7.0, Vector3(35.0, 0, EXIT_Z), Vector3(40.0, 0, EXIT_Z)]

## Whether a car in the street traffic is within `r` of `at` (game ground).
func _street_busy(at: Vector3, r: float) -> bool:
	if not _traffic_looked:
		_traffic_looked = true
		_traffic = get_tree().root.find_child("Traffic", true, false)
	if _traffic == null or not is_instance_valid(_traffic):
		return false
	for c in _traffic.get_children():
		if c is MeshInstance3D and (c as Node3D).global_position.distance_to(at) < r:
			return true
	return false

## Whether truck `me`, at `at` turned `yaw`, would touch another truck (plan view, a box from the
## back bumper to the cab's front, with a little room round it).
const TRUCK_BACK := 6.15     # (the agitator model's own size, measured)
const TRUCK_FRONT := 4.13
const TRUCK_HALF_W := 1.45
func truck_hits(me: Dictionary, at: Vector3, yaw: float) -> bool:
	var mine := _truck_corners(at, yaw)
	for o in trucks:
		if o == me or o.get("node") == null or not is_instance_valid(o["node"]):
			continue
		if not (o["state"] in ["approach", "back", "bay", "check", "water", "ready", "pour", "docket", "leave_wait", "leave"]):
			continue
		var on: Node3D = o["node"]
		if on.position.distance_to(at) > 14.0:
			continue
		if _boxes_meet(mine, _truck_corners(on.position, on.rotation.y)):
			return true
	return false

func _truck_corners(at: Vector3, yaw: float) -> Array:
	var fwd := Vector2(cos(yaw), -sin(yaw))     # (local +x, turned by yaw about y)
	var side := Vector2(-fwd.y, fwd.x)
	var c := Vector2(at.x, at.z)
	return [c + fwd * TRUCK_FRONT + side * TRUCK_HALF_W, c + fwd * TRUCK_FRONT - side * TRUCK_HALF_W,
		c - fwd * TRUCK_BACK - side * TRUCK_HALF_W, c - fwd * TRUCK_BACK + side * TRUCK_HALF_W]

## Two convex quads overlap (separating axis test).
static func _boxes_meet(a: Array, b: Array) -> bool:
	for poly in [a, b]:
		for i in 4:
			var e: Vector2 = (poly[(i + 1) % 4] as Vector2) - (poly[i] as Vector2)
			var n := Vector2(-e.y, e.x)
			var amin := INF
			var amax := -INF
			var bmin := INF
			var bmax := -INF
			for q in a:
				var d := n.dot(q)
				amin = minf(amin, d)
				amax = maxf(amax, d)
			for q in b:
				var d2 := n.dot(q)
				bmin = minf(bmin, d2)
				bmax = maxf(bmax, d2)
			if amax < bmin or bmax < amin:
				return false
	return true

func _yard_busy(except = null, leaving := false) -> bool:
	for t in trucks:
		if t != except and t["state"] in ["approach", "back", "leave"]:
			if KERB and leaving and t["state"] == "approach":
				continue   # (the next one's coming round in the other lane: it holds past the bay)
			return true
	return false

## Spire's one bay: whether the truck in it is nearly done (so the next can be called round to
## wait past it), or gone.
func _kerb_bay_clearing() -> bool:
	for t in trucks:
		var st: String = t["state"]
		# (while the load in the bay's being tested the next one's called round to wait past it: if
		# this one's sent back, that one backs straight in)
		if st in ["called", "approach", "back"]:
			return false
		if st in ["bay", "check", "water", "ready", "docket"]:
			continue
		if st == "pour" and float(t["load"]) > KERB_CALL_M3:
			return false
	return true

## Spire's one bay: whether a truck that's come round can back in yet.
func _kerb_bay_clear(me: Dictionary) -> bool:
	for t in trucks:
		if t == me:
			continue
		var st: String = t["state"]
		if st in ["back", "bay", "check", "water", "ready", "docket", "pour", "leave_wait"] or (st == "leave" and float(t["t"]) < 1.1):
			return false
	return true

func _slot_free(slot: String) -> bool:
	if KERB:
		return slot == "A" and _kerb_bay_clearing()
	if slot == "B" and kit != "tower":
		return false   # the truck pump's own outriggers take that side
	for t in trucks:
		if t.get("slot", "") == slot and not (t["state"] in ["leave", "road", "gone"]):
			return false
	return true

## True if this ground point is inside a truck on the site.
func truck_blocks(pt: Vector3) -> bool:
	for t in trucks:
		var n: Node3D = t["node"]
		if KERB:
			if n.position.x < -14.0 or n.position.x > 40.0:
				continue
		elif n.position.z > 13.5 and t["state"] in ["arrive", "queue", "road", "turned"]:
			continue
		var l: Vector3 = n.global_transform.affine_inverse() * Vector3(pt.x, 0.5, pt.z)
		if absf(l.x) < 4.1 and absf(l.z) < 1.4:
			return true
	return false

func _update_trucks(delta: float) -> void:
	_arrive_t -= delta
	_truck_dust(delta)
	if KERB:
		# Just in time: the next load's called up from the plant's holding yard when the ready
		# spot empties, and not before. Nothing waits in Ann St.
		if _queue_count() > 0:
			_arrive_t = maxf(_arrive_t, 1.0)
		elif live:
			_arrive_t = minf(_arrive_t, 1.0)
	if _spawning and (_arrive_t <= 0.0 and live or _arrive_t <= -6.0):
		_spawn_truck(false)
		_arrive_t = interval * randf_range(0.8, 1.25)
	var slot := 0
	var pouring = null
	for t in trucks:
		if t["state"] == "pour":
			pouring = t
	_trust_feed = null
	for t in trucks:
		var node: Node3D = t["node"]
		t["t"] += delta
		var st: String = t["state"]
		# (the first loads are timed for when the line's primed: they don't
		# count the setup and start-up against their 90 minutes. And the clock
		# stops once it's waved in: a load that's old goes back from the
		# queue, before it pulls up, never halfway through a slump test)
		if st in ["arrive", "queue"] and game.ops.primed:
			t["age"] += AGE_RATE * delta
		# (no age over the trucks while the line's being primed, when their clocks aren't running,
		# nor in the tutorial till one's getting old: round 4 onboarding critics, the ages buried
		# the start-up lesson)
		if not game.ops.primed or game.tutorial and float(t["age"]) <= AGE_WARN:
			var tag = (t["node"] as Node3D).get_node_or_null("Age")
			if tag != null:
				tag.visible = false
		else:
			_age_tag(t, st)
		if st in ["bay", "check"] and not t["checked"] and float(t["age"]) > MAX_AGE and not t.get("too_old", false):
			_went_old(t)
			st = t["state"]
		var drum: Node3D = node.get_node("Drum")
		# (the drum turns faster as the chute's opened up)
		var spin := (3.0 * maxf(0.3, CHUTE[chute]) if chute_signalled() else 3.0) if st == "pour" else 1.0
		drum.rotate_object_local(Vector3.RIGHT, delta * spin)
		var lab: Label3D = node.get_node("Docket")
		lab.text = ""
		# (it steps aside while a pressure spike is being called, so the trucks and the pump stay clear)
		lab.transparency = 1.0 if gauge_popup() else 0.0
		# (the truck at the bay carries the call: its docket reads from the
		# couch; the queue's stay small)
		var dfs := 52 if st in ["bay", "check", "water", "ready", "docket"] else 34
		if lab.font_size != dfs:
			lab.font_size = dfs
		var ext: Node3D = node.get_node("ChuteExt")
		var cside := _chute_side(t)
		ext.visible = cside != 0.0 and st in ["bay", "check", "water", "ready", "pour", "docket"]
		if ext.visible:
			ext.rotation = Vector3(0, cside * 1.07, -0.12)
			ext.scale = Vector3(1.12, 1, 1)
		var sl: String = t.get("slot", "A")
		match st:
			"turned":
				# Over 90 minutes in the queue and sent back: on along the
				# road to the exit (once the truck backing in's clear of it),
				# and away to the plant
				if t["t"] < 0.3 and _yard_busy():
					t["t"] = 0.0
				var out_x := 60.0 if KERB else 40.0
				node.position.x = move_toward(node.position.x, out_x, 12.0 * delta)
				node.position.z = _lane_z(node.position.x)
				node.rotation.y = _lane_yaw(node.position.x)
				if node.position.x >= out_x - 0.05:
					_set_truck(t, "road")
			"arrive", "queue", "called":
				var want_x := _slot_x(slot)
				slot += 1
				node.position.x = move_toward(node.position.x, want_x, 14.0 * delta)
				node.position.z = _in_z(node.position.x)
				node.rotation.y = _in_yaw(node.position.x)
				if st == "arrive" and absf(node.position.x - want_x) < 0.05:
					_set_truck(t, "queue")
				# (queued trucks' ages show to the truck hand nearby: _age_tag)
				if st == "called" and absf(node.position.x - want_x) < 0.1 and not _yard_busy():
					t["from_x"] = node.position.x
					_set_truck(t, "approach")
			"approach":
				# Drive forwards along the road past the entrance
				var path: Array = _back_path(sl)
				var to_x: float = (path[0] as Vector3).x
				var dist: float = absf(to_x - float(t["from_x"]))
				var dur := maxf(1.0, dist / 15.0)
				var u := clampf(t["t"] / dur, 0.0, 1.0)
				var ax := lerpf(t["from_x"], to_x, smoothstep(0.0, 1.0, u))
				# (never into the truck backed onto the other side of the hopper: wait for it to clear.
				# Round 6, 10 Dec: one drove its cab into the other's drum)
				if truck_hits(t, Vector3(ax, 0, _lane_z(ax)), _lane_yaw(ax)):
					t["t"] -= delta
					u = clampf(t["t"] / dur, 0.0, 1.0)
					t["held_t"] = float(t.get("held_t", 0.0)) + delta
					if game.autotest and float(t["held_t"]) > 10.0 and float(t["held_t"]) - delta <= 10.0:
						print("[autotest]   truck pulling up held 10 s: another truck's in its way")
				else:
					node.position = Vector3(ax, 0, _lane_z(ax))
					node.rotation.y = _lane_yaw(ax)
				if u >= 1.0 and (not KERB or _kerb_bay_clear(t)):
					_set_truck(t, "back")
			"back":
				# Reverse onto the hopper. Stop dead if anyone's behind it.
				var path2: Array = _back_path(sl)
				var rear: Vector3 = node.global_transform * Vector3(-5.6, 0, 0)
				var blocked := false
				var who := ""
				for q in game.players:
					if q.zone == "ground" and Vector2(q.position.x - rear.x, q.position.z - rear.z).length() < 1.8:
						blocked = true
						who += "%s(%s) at (%.1f, %.1f) " % [q.role, q.busy, q.position.x, q.position.z]
				if blocked:
					t["t"] -= delta
					t["blocked_t"] = float(t.get("blocked_t", 0.0)) + delta
					if game.autotest and float(t["blocked_t"]) > 5.0 and float(t["blocked_t"]) - delta <= 5.0:
						print("[autotest]   truck backing in stopped 5 s: rear (%.1f, %.1f), behind it: %s" % [rear.x, rear.z, who])
				else:
					t["blocked_t"] = 0.0
					if fmod(_knock_phase, 0.5) < delta and not game.sfx.has_loop("truck_beeper"):
						game.sfx.hit("beep")
				# A spotter waves it on: it only reverses while they hold A, and
				# stops where they let go. Nobody spotting (or they walk off):
				# the driver backs in on their mirrors.
				var spot = t.get("spotter")
				if spot != null and game.phase_t - float(t.get("spot_seen", -9.0)) > 1.5:
					t.erase("spotter")
					spot = null
				# (a spotter who waved it in and then stands there: the driver
				# gives up waiting and backs in on their own)
				if spot != null and float(t.get("spot_idle", 0.0)) > SPOT_WAIT:
					game.pop("Driver's backing in on their own", node.position + Vector3(0, 4.0, 0), Color("ffc72c"))
					t.erase("spotter")
					spot = null
				if fmod(t["t"], 0.6) < delta and not game.sfx.has_loop("truck_beeper"):
					game.sfx.hit("beep")
				if spot != null or t.has("su"):
					var su: float = t.get("su", 0.0)
					var moving: bool = not blocked and (spot == null or bool(t.get("spot_hold", false)))
					t["spot_idle"] = 0.0 if moving or blocked else float(t.get("spot_idle", 0.0)) + delta
					if moving:
						su += delta / SPOT_LEN * (1.0 if su < SPOT_SLOW else 0.45)
						if spot == null:
							su = minf(su, 1.0)
					t["su"] = su
					_back_pose(t, path2, su, false)
					if spot == null:
						if su >= 1.0:
							_park(t, sl)
					elif su >= SPOT_BUMP or (not moving and not blocked and su >= SPOT_BAND.x):
						_spot_rated(t, su)
						_park(t, sl)
				else:
					var u3 := clampf(t["t"] / SPOT_LEN, 0.0, 1.0)
					_back_pose(t, path2, u3, true)
					if u3 >= 1.0:
						_park(t, sl)
			"bay", "check", "water", "ready", "docket":
				if st == "docket" and game.phase_t - float(t.get("touched", game.phase_t - t["t"])) > DOCKET_T:
					t["tester"] = null
					if t.get("too_old", false):
						# Nobody's sent it back: the driver reads the age and goes
						game.pop("Driver took his old load back", node.position + Vector3(0, 3.5, 0), Color("ffc72c"))
						var who = game.crew.crew.get("line") if game.crew else null
						if who != null:
							game.score.award(who, -10, "Driver had to make the call")
						reject(t)
					else:
						# Nobody's checked it: the driver starts the chute anyway
						game.pop("Driver didn't wait for the docket check", node.position + Vector3(0, 3.5, 0), Color("ffc72c"))
						accept(t)
				if st in ["bay", "check"] and game.phase_t - float(t.get("touched", game.phase_t - t["t"])) > DRIVER_T:
					_driver_test(t)
				if st in ["bay", "check", "docket"] and pouring == null and _trust_feed == null:
					_on_trust(t, delta)
				if st == "check" and slump.step_of(t) == "fetch":
					# The tester's off to the chute with the tray for a sample
					var side := _chute_side(t)
					var chute: Vector3 = (t["node"] as Node3D).global_transform * (Vector3(-5.4, 0.0, 1.55 * side) if side != 0.0 else Vector3(-4.5, 0.0, 0))
					slump.fetch_tick(t, chute, delta)
				if st == "water" and t["t"] > 3.0:
					# The driver's added the water held back and mixed it in
					# (30 turns of the drum): now it gets tested again
					# (it doesn't always land on the order: a very stiff load can
					# stay stiff even with all of it in, so test it again)
					var need: float = clampf((SPEC_SLUMP - float(t["slump"])) / SLUMP_PER_L, 0.0, WATER_HELD)
					t["slump"] = float(t["slump"]) + need * SLUMP_PER_L * randf_range(0.6, 1.35)
					t["watered"] = true
					t["checked"] = false
					t.erase("measured")
					slump.restart(t)
					_set_truck(t, "bay")
				elif st == "ready":
					lab.text = "Tested · ready"
					lab.modulate = Color("7cd992")
					if pouring == null:
						_set_truck(t, "pour")
						pouring = t
				elif t["checked"]:
					lab.text = docket_text(t)
					var rc := right_call(t)
					lab.modulate = (Color("7cd992") if rc == "use" else (Color("ffc72c") if rc == "water" else Color("ff4d4d"))) if assist() else Color.WHITE
				else:
					# What the driver's docket says (the slump's yours to find)
					lab.text = docket_text(t)
					if t.get("choice", false) and slump.step_of(t) == "sample":
						lab.text += "\nSKIP RISK %d%%" % int(round(skip_risk() * 100.0))
					lab.modulate = Color.WHITE
			"pour":
				var flow: float = _chute_flow(t, delta) * (pump_checks.feed_k() if pump_checks != null else 1.0)
				t["load"] -= flow
				hopper += flow
				if t.get("bad", "") != "":
					bad_volume += flow
				lab.text = "%.1f m³ left" % t["load"]
				lab.modulate = Color.WHITE
				if t["load"] <= 0.01:
					_set_truck(t, "leave_wait")
			"leave_wait":
				# Chute stowed, waiting for the yard to clear before pulling out
				if not _yard_busy(t, true):
					_set_truck(t, "leave")
			"leave":
				var lp: Array = _leave_path(sl)
				var u4 := clampf(t["t"] / 2.0, 0.0, 1.0)
				var e4 := u4 * u4 * (1.5 - 0.5 * u4) / 1.0
				e4 = clampf(e4, 0.0, 1.0)
				node.position = _bez(lp[0], lp[1], lp[2], lp[3], e4)
				node.rotation.y = _yaw_for(_bez_d(lp[0], lp[1], lp[2], lp[3], clampf(e4, 0.02, 0.98)))
				if u4 >= 1.0:
					_set_truck(t, "road")
			"road":
				# Out of the mouth, left into Angora Road and away down it to
				# the plant (waiting at the mouth for a gap in the traffic)
				var p0 := Vector3(40.0, 0, EXIT_Z)
				var p3 := ANGORA_LANE + ANGORA_DIR * 10.0
				if KERB:
					# Spire: on up Ann St with the traffic, and away
					node.position.x += 11.0 * delta
					node.position.z = KERB_PASS
					node.rotation.y = 0.0
					if node.position.x > KERB_OUT_X:
						t["state"] = "gone"
				else:
					if t["t"] < 0.5 and _street_busy(ANGORA_LANE, 18.0):
						t["t"] = 0.0
					if t["t"] < TURN_T:
						var k: float = t["t"] / TURN_T
						var u := smoothstep(0.0, 1.0, k) * 0.5 + k * 0.5
						var c1 := p0 + Vector3(7.0, 0, 0)
						var c2 := p3 - ANGORA_DIR * 7.0
						node.position = _bez(p0, c1, c2, p3, u)
						node.rotation.y = _yaw_for(_bez_d(p0, c1, c2, p3, clampf(u, 0.02, 0.98)))
					else:
						node.position = p3 + ANGORA_DIR * 9.0 * (t["t"] - TURN_T)
						# (off the site pad and down Angora Road on the real ground)
						node.position.y = Terrain.y_game(node.position)
						node.rotation.y = _yaw_for(ANGORA_DIR)
					if node.position.z < -70.0:
						t["state"] = "gone"
	for t in trucks:
		if t["state"] == "gone":
			(t["node"] as Node).queue_free()
	trucks = trucks.filter(func(t): return t["state"] != "gone")
	# Which truck is feeding the hopper, and which is standing by
	bay_truck = null
	staged = null
	var at_pump: Array = []
	for t in trucks:
		if t["state"] in ["called", "approach", "back", "bay", "check", "water", "ready", "pour", "docket"]:
			at_pump.append(t)
	for t in at_pump:
		if t["state"] == "pour":
			bay_truck = t
	if bay_truck == null and not at_pump.is_empty():
		bay_truck = at_pump[0]
	for t in at_pump:
		if t != bay_truck:
			staged = t
	var feeding = _trust_feed
	for t in trucks:
		if t["state"] == "pour":
			feeding = t
	# (the stream's as thick as the chute's open: what the pump operator's
	# signals change, there to see)
	var stream_r: float = CHUTE_R[chute] if chute_signalled() else 0.14
	chute_stream.visible = feeding != null and hopper < HOPPER_CAP - 0.02 and stream_r > 0.0
	if _hop_splash == null:
		_hop_splash = _particles(30, 0.5, Vector3(0, 1, 0), 60.0, 1.0, 2.2, _blob(0.06, Color("6f7276")))
		_hop_splash.position = HOPPER + Vector3(0.3, 1.0, 0)
	_hop_splash.emitting = chute_stream.visible
	if chute_stream.visible:
		var side := _chute_side(feeding)
		var mouth: Vector3 = (feeding["node"] as Node3D).global_transform * (Vector3(-5.4, 1.35, 1.55 * side) if side != 0.0 else Vector3(-4.5, 1.6, 0))
		_line(chute_stream, mouth, HOPPER + Vector3(0.0, 1.2, 0), stream_r)
	_signal_tags(feeding, delta)

## Dust kicked up off the hardstand by a truck's back wheels while it's moving (each truck's
## speed from where it was last frame).
func _truck_dust(delta: float) -> void:
	if delta <= 0.0:
		return
	for t in trucks:
		var node: Node3D = t["node"]
		if not is_instance_valid(node) or not node.visible:
			continue
		var at := node.global_position
		var was: Vector3 = t.get("_dust_at", at)
		t["_dust_at"] = at
		var v := (at - was).length() / delta
		if v < 0.8 or v > 30.0 or at.y > 1.0:
			continue
		t["_dust_t"] = float(t.get("_dust_t", 0.0)) - delta
		if float(t["_dust_t"]) > 0.0:
			continue
		t["_dust_t"] = clampf(0.5 / v, 0.08, 0.4)
		var sd := 1.0 if randf() < 0.5 else -1.0
		game.impact.dust(node.global_transform * Vector3(-3.2, 0.0, 1.15 * sd), clampf(v * 0.12, 0.35, 0.8))

## The chute running on trust while the slump test's done (from the moment
## the sample's in the barrow until the call, up to TRUST_M3).
var _trust_feed = null
var streak := 0               # changeovers in a row with the hopper still fed
func _on_trust(t: Dictionary, delta: float) -> void:
	# (a docket being read: the driver's already started the chute)
	if t["state"] != "docket" and (t["checked"] or not t.has("sl") or slump.step_of(t) == "sample"):
		return
	var room := TRUST_M3 - float(t.get("trust_m3", 0.0))
	var flow := minf(TRUST_Q * (KERB_TRUST_K if KERB else 1.0) * delta, minf(minf(t["load"], room), HOPPER_CAP - hopper))
	if flow <= 0.0:
		return
	_trust_feed = t
	t["load"] -= flow
	t["trust_m3"] = float(t.get("trust_m3", 0.0)) + flow
	hopper += flow
	# A wet load bleeds where it lands (half the harm, mixed with good concrete
	# in the hopper). A stiff or old one caught in time is diluted enough not
	# to pack the line: it costs points at the call instead (reject).
	if _verdict(t) in ["wet", "mix"]:
		bad_volume += flow * 0.5
		bad_kind = "wet"

## Dev `--trucktest=<level>`: on that level (1-based) the first two loads after the first are too wet
## (sent back at the slump test) and the line blocks early: the case that used to strand a pour.
var force_bad := 0
var force_top_block := false

## The dispatcher, for the log: what's ordered, what's coming, and every truck's state.
func dispatch_debug() -> String:
	var st: Array = []
	for t in trucks:
		var n: Node3D = t["node"]
		st.append("%s:%.1f@(%.0f,%.0f)%s" % [t["state"], float(t["load"]), n.position.x, n.position.z, (" slot " + String(t["slot"])) if t.has("slot") else ""])
	var th = game.crew.crew.get("line") if game.crew else null
	if th != null:
		st.append("truck hand %s busy '%s' at (%.1f, %.1f)" % [th.zone, th.busy, th.position.x, th.position.z])
	return "needed %.1f ordered %.1f coming %.1f hopper %.1f queue %d arrive_t %.1f spawning %s live %s | %s" % [
		needed_m3, ordered, coming(), hopper, _queue_count(), _arrive_t, _spawning, live, ", ".join(st)]

## Concrete on its way: in the hopper, at the bay and on the road.
func coming() -> float:
	var v := hopper
	for t in trucks:
		if not (t["state"] in ["leave", "leave_wait", "road"]):
			v += t["load"]
	return v

## Every load for the slab is ordered and none is on the road or in the queue: no "next truck" is
## coming, so the HUD mustn't count down to one (round 5, 8 Dec: the countdown kept going back up)
func last_load_in() -> bool:
	if ordered < needed_m3 * 1.12:
		return false
	for t in trucks:
		if not (t["state"] in ["leave", "leave_wait", "road", "pour", "docket"]):
			return false
	return true

## Called by the game with what the slab still needs: order another truck if
## what's coming won't finish it (the plant batches it on the phone call).
func top_up(remaining: float) -> void:
	if coming() < remaining and _queue_count() == 0:
		_spawn_truck(false, true)

func _next_queued() -> Variant:
	for t in trucks:
		if t["state"] == "queue":
			return t
	return null

## A truck at the pump waiting on its docket and slump test, or a decision.
## Which loads get a slump test, the way a site runs it: the first load of
## the pour, then a sample through it (every third load here), and any load
## that looks wrong at the chute or whose docket says it's old.
func _wants_test(t: Dictionary) -> bool:
	# (sampling goes by volume: the truck pump's smaller slabs only need the
	# first; and its one spot at the hopper can't spare the time)
	if _backed_in == 1:
		t["why"] = "first load"
		return true
	if kit == "tower":
		# (every load, as routine, unless the truck hand chooses to skip it)
		t["choice"] = true
		return true
	match _verdict(t):
		"stiff", "wet":
			# (the driver can see it's off, not which way: that's the test)
			t["why"] = "looks off at the chute"
			return true
		"old":
			t["why"] = "docket says it's old"
			return true
	return false

## Nobody's come to test or call this load: the driver does it (agitator
## drivers often do the slump test), and makes the call by the book. It
## costs the crew: the truck hand's job went undone.
const DRIVER_T := 20.0
func _driver_test(t: Dictionary) -> void:
	t["touched"] = game.phase_t
	if not t["checked"]:
		t["checked"] = true
		t["measured"] = roundf(float(t["slump"]) / 5.0) * 5.0
		t["state"] = "bay"
		game.pop("Driver did the slump test", (t["node"] as Node3D).position + Vector3(0, 3.5, 0), Color("ffc72c"))
		return
	var who = game.crew.crew.get("line") if game.crew else null
	if who != null:
		game.score.award(who, -10, "Driver had to make the call")
	t["tester"] = null
	match right_call(t):
		"use":
			accept(t)
		"water":
			_set_truck(t, "water")
		_:
			reject(t)

## How likely the next load waved on untested is a bad one.
func skip_risk() -> float:
	return clampf(SKIP_RISK * (skips + 1), SKIP_RISK, SKIP_RISK_MAX)

## The truck hand skips the test: the load goes straight in on trust. Whether
## it's any good is rolled now, at the risk the truck hand was shown.
func skip_test(p, t: Dictionary) -> void:
	var bad := randf() < skip_risk()
	skips += 1
	stats["skipped"] += 1
	t.erase("choice")
	t["checked"] = true
	t["eyeballed"] = true
	t["skipped"] = true
	if bad:
		stats["skipped_bad"] += 1
		var r := randf()
		if r < 0.5:
			t["slump"] = randf_range(52.0, 72.0)
		elif r < 0.8:
			t["slump"] = randf_range(135.0, 175.0)
		else:
			t["slump"] = randf_range(SPEC_SLUMP - 12.0, SPEC_SLUMP + 12.0)
			t["mix_wrong"] = ["mpa", "stone"][randi() % 2]
	elif t.get("mix_wrong", "") == "":
		t["slump"] = randf_range(SPEC_SLUMP - 15.0, SPEC_SLUMP + 15.0)
	game.pop("Waved on: not tested", (t["node"] as Node3D).position + Vector3(0, 3.5, 0), Color("ffc23d"))
	accept(t)

## How far a stiff load has packed into the line on high (0 to 1, where it
## blocks). Nothing while the line's already blocked.
func creep() -> float:
	if bad_volume <= 0.0 or not bad_kind in ["old", "stiff"] or blocked:
		return 0.0
	return clampf(_bad_pumped / 1.4, 0.0, 1.0)

## High or low output: the pump operator's call, on the belt remote (X).
## Dropping to low while a stiff load creeps is CAUGHT EARLY.
func set_output(p, high: bool) -> void:
	if high == speed_high:
		return
	speed_high = high
	if not high and creep() > CREEP_SEEN and not _creep_caught and p != null:
		_creep_caught = true
		stats["creep_caught"] += 1
		var at: Vector3 = PUMP_POS + Vector3(0, 3.2, 0)
		game.score.award(p, CREEP_PAY, "Caught the creep early", at)
		game.pop("CAUGHT EARLY", at + Vector3(0, 0.8, 0), Color("7cd992"))
		game.sfx.hit("thunk")

## True when the driver runs the chute to the pump operator's signals: a
## person on the pump. A bot (or someone covered) leaves it to the driver.
func chute_signalled() -> bool:
	var op = game.crew.crew.get("pump") if game.crew else null
	return op != null and is_instance_valid(op) and not op.bot_hands() and not game.tutorial

## m³ out of the chute this frame. The driver tops the hopper up himself,
## unless a person's on the pump: then he runs it at their signal, easing off
## at the brim, except on FAST, where it slops over.
func _chute_flow(t: Dictionary, delta: float) -> float:
	var room := maxf(0.0, HOPPER_CAP - hopper)
	if not chute_signalled():
		return minf(DISCHARGE * delta, minf(t["load"], room))
	var flow := minf(PUMP_Q * CHUTE[chute] * delta, t["load"])
	var fill := hopper / HOPPER_CAP
	var op = game.crew.crew.get("pump")
	if fill >= HOP_BAND.x and fill <= HOP_BAND.y and pumping and _band_ok:
		_band_t += delta
		if _band_t >= BAND_PAY_T:
			_band_t = 0.0
			game.score.award(op, 2, "Kept the hopper between the lines")
	if flow > room:
		if chute == CHUTE.size() - 1:
			# Over the brim: it spills down the side of the pump
			var lost := flow - room
			stats["hopper_spill"] += lost
			t["load"] -= lost
			_spill_t += delta
			if not _spill_paid:
				_spill_paid = true
				game.pop("Hopper's spilling over!", PUMP_POS + Vector3(0, 3.0, 0), Color("ff4d4d"))
				game.score.award(op, -8, "Hopper spilled over")
				game.sfx.hit("plop")
				game.impact.splash(HOPPER + Vector3(0.9, 0.05, 0), 0.8, game.impact.CONCRETE, 0.02)
			if _spill_t > 2.0:
				# The driver eases it back himself
				chute = 2
				game.hud.toast("Driver's eased the chute back", 1.4)
		flow = room
	else:
		_spill_t = 0.0
		if fill < HOP_BAND.y - 0.1:
			_spill_paid = false
	return flow

func _pouring_truck() -> bool:
	for t in trucks:
		if t["state"] == "pour":
			return true
	return false

## Holding Y at the panel: signalling the driver. The stick flicks the chute
## up (faster) or down (slower), one step a flick. While Y's held they stand
## still at the panel (between trucks too: the stick's the signal, not a walk),
## and the chute's speed and the hopper's fill show big over each.
func _chute_signal(p, delta: float) -> bool:
	if p.bot_hands() or not chute_signalled():
		if p.busy == "chute":
			_end_chute(p)
		return false
	var feeding := _pouring_truck()
	var fill := hopper / HOPPER_CAP
	if p.slow_held():
		p.busy = "chute"   # (stands still: the stick's the signal now)
		if feeding:
			_band_ok = true
		var v: Vector2 = p.move_input()
		var was := chute
		if _flick_ok and v.y < -0.6:
			chute = mini(CHUTE.size() - 1, chute + 1)
			_flick_ok = false
		elif _flick_ok and v.y > 0.6:
			chute = maxi(0, chute - 1)
			_flick_ok = false
		elif absf(v.y) < 0.3:
			_flick_ok = true
		if chute != was:
			game.sfx.hit("tink")
			_chute_pulse = 1.0
		var right := fill >= HOP_BAND.x and fill <= HOP_BAND.y
		var whose := "truck chute" if feeding else "next truck's chute"
		p.cue("slow", "%s %s · stick up faster, down slower" % [whose, CHUTE_NAME[chute].to_lower()], -1.0, feeding and not right)
		p.gold(not p.bot and feeding and right)
		game.hud.show_meter(true, "HOPPER · TRUCK CHUTE %s" % CHUTE_NAME[chute], "", HOP_BAND.x, HOP_BAND.y - HOP_BAND.x, fill, "Y")
		_chute_shown_at = game.phase_t
		# Arm up and rolling for faster, flat hand patting down for slower
		var up := chute >= 2
		p.pose_arms(Vector3(-2.6 if up else -1.2, 0, -0.2), Vector3(-0.3, 0, 0.2 + (0.15 * sin(game.phase_t * 9.0) if up else 0.0)))
		p.say("%d%%" % int(fill * 100.0))
		return true
	if p.busy == "chute":
		_end_chute(p)
	if not feeding:
		return false
	var off := fill < HOP_BAND.x or fill > HOP_BAND.y
	p.cue("slow", "signal the truck chute", -1.0, off)
	return false

## While the pump operator's signalling (holding Y): the chute's speed over the
## truck's chute, and the hopper's fill over the hopper, green between the
## lines, so what the stick changes is there in the world.
func _signal_tags(feeding, delta: float) -> void:
	var op = game.crew.crew.get("pump") if game.crew else null
	var on: bool = op != null and is_instance_valid(op) and op.busy == "chute"
	_chute_tag.visible = on
	_hop_tag.visible = on
	_chute_pulse = maxf(0.0, _chute_pulse - delta * 3.0)
	if not on:
		return
	var at := HOPPER + Vector3(0, 4.2, 0)
	if feeding != null:
		var side := _chute_side(feeding)
		at = (feeding["node"] as Node3D).global_transform * (Vector3(-5.4, 1.35, 1.55 * side) if side != 0.0 else Vector3(-4.5, 1.6, 0)) + Vector3(0, 2.4, 0)
	_chute_tag.position = at
	_chute_tag.text = ("CHUTE: %s" if feeding != null else "NEXT TRUCK: %s") % CHUTE_NAME[chute]
	_chute_tag.modulate = Color(CHUTE_COL[chute])
	_chute_tag.scale = Vector3.ONE * (1.0 + 0.35 * _chute_pulse)
	var fill := hopper / HOPPER_CAP
	_hop_tag.position = HOPPER + Vector3(0, 2.6, 0)
	_hop_tag.text = "HOPPER %d%%" % int(fill * 100.0)
	_hop_tag.modulate = Color("4cd964") if fill >= HOP_BAND.x and fill <= HOP_BAND.y else (Color("ff4d4d") if fill > HOP_BAND.y else Color("ffc72c"))

func _end_chute(p) -> void:
	p.busy = ""
	_chute_shown_at = -1.0
	game.hud.show_meter(false)

## The call's made: the truck hand radios the pump and the boom what's coming.
## A bot (or the docket) radios on its own, straight away.
func _start_radio(t: Dictionary) -> void:
	var who = t.get("tester")
	if who != null and is_instance_valid(who) and not who.bot_hands() and not game.tutorial:
		_radio_t = t
		_radio_left = RADIO_T
		_radio_ready = false
		who.busy = "radio"
		return
	var honest := "NOT TESTED" if t.get("skipped", false) or not t.get("checked", false) else _true_radio(t)
	_send_radio(null, t, honest)

## What a tested load really is, as a radio call.
func _true_radio(t: Dictionary) -> String:
	match _verdict(t):
		"ok": return RADIO["up"]
		"stiff", "old": return RADIO["left"]
	return RADIO["right"]

func _radio(p, _delta: float) -> void:
	var t: Dictionary = _radio_t if _radio_t != null else {}
	if t.is_empty():
		p.busy = ""
		return
	radio_label.visible = true
	radio_label.position = p.global_position + Vector3(0, 3.1, 0)
	radio_label.text = "▲ GOOD ONE\n◀ BIT STIFF      WET ONE ▶\n▼ NOT TESTED"
	# (the wheel's over their head; the stick picks, B lets it go)
	p.cue("leave", "flick the stick to radio · B: no radio", _radio_left / RADIO_T)
	p.pose_arms(Vector3(-2.4, 0, -0.5), Vector3(-0.3, 0, 0.2))
	var v: Vector2 = p.move_input()
	var pick := ""
	if v.length() < 0.3:
		_radio_ready = true
	elif _radio_ready and v.length() > 0.6:
		if absf(v.x) > absf(v.y):
			pick = RADIO["right"] if v.x > 0.0 else RADIO["left"]
		else:
			pick = RADIO["down"] if v.y > 0.0 else RADIO["up"]
	if pick != "":
		_send_radio(p, t, pick)
	if pick != "" or p.leave_pressed():
		p.busy = ""
		_radio_t = null
		radio_label.visible = false

## The radio goes out: a pill over the pump operator and the boom operator,
## and a buzz on the pump operator's phone. Right pays both.
func _send_radio(p, t: Dictionary, said: String) -> void:
	game.sfx.say(said)
	var col := Color("7cd992") if said == RADIO["up"] else (Color("ffc23d") if said in [RADIO["left"], RADIO["down"]] else Color("6cc6ff"))
	var crew = game.crew.crew if game.crew else {}
	var shown := false
	var popped: Array = []
	for role in ["pump", "boom"]:
		var q = crew.get(role)
		if q != null and is_instance_valid(q) and q != p:
			# (once over two ops standing together: the boom truck's ops stand side by side. Round 6)
			var near := false
			for at in popped:
				if (at as Vector3).distance_to(q.global_position) < 8.0:
					near = true
			if near:
				continue
			game.pop("RADIO: " + said, q.global_position + Vector3(0, 2.6, 0), col)
			popped.append(q.global_position)
			shown = true
			break    # (one pop for one call: two still showed on the boom truck. Round 6 check)
	if not shown:
		game.pop("RADIO: " + said, PUMP_POS + Vector3(0, 3.6, 0), col)
	var op = crew.get("pump")
	game.haptic(op, "40,60,40")
	if p == null:
		return
	var right := (said == RADIO["down"]) if t.get("skipped", false) else (said == _true_radio(t))
	if right:
		stats["radio_right"] += 1
		game.score.award(p, RADIO_PAY, "Radioed it right")
		if op != null and op != p:
			game.score.award(op, RADIO_PAY, "Radioed it right")

func needs_check() -> Variant:
	for t in [bay_truck, staged]:
		if t != null and t["state"] in ["bay", "check", "docket"]:
			return t
	return null

## True if there's a truck on the road and a free side of the hopper for it
## (and its load isn't too old: that one's sent back first, too_old_queued).
func can_wave_in() -> bool:
	var nq = _next_queued()
	if nq == null or float(nq["age"]) > MAX_AGE:
		return false
	return _slot_free("A") or _slot_free("B")

## The next truck in the queue if its load's over 90 minutes: the truck hand
## sends it back from there, before it pulls up.
func too_old_queued() -> Variant:
	var nq = _next_queued()
	if nq != null and float(nq["age"]) > MAX_AGE:
		return nq
	return null

## Send the old load at the front of the queue back to the plant (a person or
## a bot at the bay, B). A replacement's ordered straight away.
func turn_away(t: Dictionary, who = null) -> void:
	if game.autotest:
		print("[autotest]   turned away from the queue: age %.0f" % float(t["age"]))
		turned_stale += 1
	game.pop("Too old: sent back", (t["node"] as Node3D).position + Vector3(0, 6.6, 0), Color("ffc23d"))
	game.sfx.hit("buzz")
	if who != null:
		game.score.award(who, 15, "Bad loads turned away")
	stats["rejected"] += 1
	stats["old_turned"] = int(stats.get("old_turned", 0)) + 1
	game.hud.toast("Over 90 minutes. Truck sent back to the plant.", 1.6)
	ordered -= t["load"]
	_set_truck(t, "turned")
	_arrive_t = minf(_arrive_t, 2.0)

## Bay actions shared by a person and the bots: call the next truck in. It
## pulls up and reverses onto whichever side of the hopper is free.
func wave_in(spotter = null) -> bool:
	if not can_wave_in():
		return false
	var t = _next_queued()
	t["slot"] = "A" if _slot_free("A") else "B"
	if spotter != null:
		# A person waving it on: they spot it all the way back (_bay)
		t["spotter"] = spotter
		t["spot_seen"] = game.phase_t
	_set_truck(t, "called")
	return true

## The load's age in big numbers over the truck from the queue until it's
## tested: white, amber when it'll be over 90 minutes soon, red once it is
## (the clock stops when it's waved in).
func _age_tag(t: Dictionary, st: String) -> void:
	var tag: Label3D = (t["node"] as Node3D).get_node_or_null("Age")
	if tag == null:
		return
	var a := float(t["age"])
	var show: bool = st in ["queue", "called", "approach", "back", "bay", "check", "water", "docket"] and not (t["checked"] and not t.get("too_old", false))
	tag.visible = show
	if not show:
		return
	if a > MAX_AGE:
		tag.text = "%d MIN · TOO OLD" % int(a)
		tag.modulate = Color("ff4d4d")
	else:
		# (in words as well as amber: colour alone doesn't read across a room)
		tag.text = ("%d MIN · GOING OFF" % int(a)) if a > AGE_WARN else ("%d MIN" % int(a))
		tag.modulate = Color("ffc72c") if a > AGE_WARN else Color.WHITE

## An untested load's gone past 90 minutes on the hopper (waiting, or part way
## through its slump test): the test stops, and it goes back.
func _went_old(t: Dictionary) -> void:
	slump.restart(t)
	t["checked"] = true
	t["eyeballed"] = true
	t["too_old"] = true
	t["why"] = "docket says it's old"
	t.erase("choice")
	_set_truck(t, "docket")
	t["touched"] = game.phase_t
	game.pop("Over 90 min: send it back (B)", (t["node"] as Node3D).position + Vector3(0, 6.6, 0), Color("ff4d4d"))
	game.sfx.hit("buzz")

## The truck's on the hopper: it's due a slump test, or the truck hand checks
## its docket against the order (now and then it's the wrong mix).
func _park(t: Dictionary, sl: String) -> void:
	var node: Node3D = t["node"]
	var pose: Array = _slot_pose(sl)
	node.position = pose[0]
	node.rotation.y = _yaw_for(pose[1])
	t.erase("spotter")
	_set_truck(t, "bay")
	if float(t["age"]) > MAX_AGE:
		# Over the age on the docket: no slump test, it just goes back
		t["checked"] = true
		t["eyeballed"] = true
		t["too_old"] = true
		t["why"] = "docket says it's old"
		_set_truck(t, "docket")
		return
	_backed_in += 1
	if _wants_test(t):
		# (now and then the plant's sent the wrong mix: it's on the docket,
		# and it goes back whatever the slump reads)
		if kit == "tower" and _backed_in > 1 and not quiet and randf() < MIX_WRONG:
			t["mix_wrong"] = ["mpa", "stone", "site"][randi() % 3]
		return
	t["checked"] = true
	t["eyeballed"] = true
	if _backed_in > 1 and not quiet and randf() < MIX_WRONG:
		t["mix_wrong"] = ["mpa", "stone", "site"][randi() % 3]
		t["why"] = "wrong mix"
	_set_truck(t, "docket")

## Where a reversing truck is, `u` of the way back (past 1: into the hopper).
func _back_pose(t: Dictionary, path: Array, u: float, eased: bool) -> void:
	var node: Node3D = t["node"]
	var e := smoothstep(0.0, 1.0, u) if eased else minf(u, 1.0)
	node.position = _bez(path[0], path[1], path[2], path[3], e)
	if u > 1.0:
		var back: Vector3 = ((path[3] as Vector3) - _bez(path[0], path[1], path[2], path[3], 0.97)).normalized()
		node.position += back * (u - 1.0) * 12.0
	var tan := _bez_d(path[0], path[1], path[2], path[3], clampf(e, 0.02, 0.98))
	node.rotation.y = _yaw_for(-tan)

## How well the spotter stopped it.
func _spot_rated(t: Dictionary, u: float) -> void:
	var p = t.get("spotter")
	var at: Vector3 = (t["node"] as Node3D).position + Vector3(0, 4.0, 0)
	if u >= SPOT_BUMP:
		game.pop("Whoa! Backed into the hopper", at, Color("ff4d4d"))
		game.sfx.hit("clank")
		if p != null:
			game.score.award(p, -10, "Trucks spotted in")
		return
	var err := absf(u - 1.0)
	if err < 0.015:
		game.pop("Spot on!", at, Color("ffd23f"))
		if p != null:
			game.score.award(p, 15, "Trucks spotted in")
	elif err < 0.035:
		game.pop("Good stop", at, Color("7cd992"))
		if p != null:
			game.score.award(p, 8, "Trucks spotted in")
	else:
		game.pop("Close enough", at, Color("ffffff"))
		if p != null:
			game.score.award(p, 3, "Trucks spotted in")

func accept(t: Dictionary) -> void:
	var v := _verdict(t)
	var at: Vector3 = (t["node"] as Node3D).position + Vector3(0, 3.5, 0)
	game.pop("Good load" if v == "ok" else ("Wrong mix going in!" if v == "mix" else "Bad load!"), at, Color("7cd992") if v == "ok" else Color("ff4d4d"))
	var who = t.get("tester")
	if who != null and not (v == "ok" and t.get("skipped", false)):
		# (a good load waved on untested was luck, not a call: no pay for it,
		# while a bad one still costs)
		game.score.award(who, 15 if v == "ok" else -25, "Good loads in" if v == "ok" else "Bad load accepted")
	if v != "ok":
		# (a weaker mix in the slab: a weak patch where it lands, like a wet one)
		t["bad"] = "wet" if v == "mix" else v
		bad_kind = t["bad"]
		stats["bad_loads"] += 1
		game.hud.toast("Bad load going in the pump...", 1.6)
	t["accepted"] = true
	_start_radio(t)
	var other_pouring := false
	for o in trucks:
		if o != t and o["state"] == "pour":
			other_pouring = true
	_set_truck(t, "ready" if other_pouring else "pour")

func reject(t: Dictionary) -> void:
	if game.autotest:
		print("[autotest]   rejected: slump %.0f measured %s age %.0f why %s watered %s" % [float(t["slump"]), str(t.get("measured", "-")), float(t["age"]), str(t.get("why", _verdict(t))), str(t.get("watered", false))])
	game.pop("Rejected", (t["node"] as Node3D).position + Vector3(0, 3.5, 0), Color("ffc23d"))
	var who = t.get("tester")
	if who != null:
		game.score.award(who, 15 if _verdict(t) != "ok" else -20, "Bad loads turned away" if _verdict(t) != "ok" else "Good load rejected")
	stats["rejected"] += 1
	if _verdict(t) == "mix":
		stats["wrong_mix_caught"] += 1
	var in_already: float = t.get("trust_m3", 0.0)
	if in_already > 0.3 and _verdict(t) != "ok":
		if who != null:
			game.score.award(who, -int(roundf(in_already * 4.0)), "Bad concrete in before the call")
		game.hud.toast("Chute stopped. %.1f m³ went in before the call. Truck sent back." % in_already, 2.0)
	else:
		game.hud.toast("Load rejected. Truck sent back to the plant.", 1.6)
	ordered -= t["load"]
	_set_truck(t, "leave_wait")
	# Order a replacement straight away
	_arrive_t = minf(_arrive_t, 2.0)

# ------------------------------------------------------------------ per frame


# ------------------------------------------------------------------ per frame

func update(delta: float, in_pour: bool) -> void:
	if _hammer_node != null and is_instance_valid(_hammer_node) and _hammer_node.visible and Engine.get_process_frames() - _hammer_frame > 2:
		_hammer_node.visible = false
	if _hammer_p != null and (_hammer_node == null or not _hammer_node.visible):
		# (back in on the ladder, easing, not a snap: the halves shut by hand between blows)
		var m: Node3D = _hammer_p.get("model") if is_instance_valid(_hammer_p) else null
		if m == null:
			_hammer_p = null
		else:
			var home := Vector3(0.0, m.position.y, 0.0)
			m.position = m.position.lerp(home, minf(1.0, delta * 5.0))
			if m.position.distance_to(home) < 0.01:
				m.position = home
				_hammer_p = null
	_knock_phase += delta
	if boomclamp != null:
		boomclamp.update(delta)
	_spawning = in_pour
	_update_trucks(delta)
	if in_pour:
		_watchdog(delta)
		_spikes(delta)
	elif spike_on or spike_warn or _pending_cause != "":
		spike_on = false
		spike_warn = false
		_pending_cause = ""
	var static_p := 12.0 + riser_top * 0.3
	var target := pressure
	if burst:
		target = 0.0
	elif reversing:
		# (reversing bleeds it off even with the pump tripped, so a repair
		# never waits on a restart)
		target = 0.0
	elif job_kind != "" and _step_name() == "depress":
		# Stopped, but the line's still under pressure till someone reverses it off
		target = maxf(pressure, static_p)
	elif tripped or job_kind != "":
		# Killed (or a joint's being worked on): the line bleeds off to nothing
		target = 0.0
	elif spike_on:
		target = SPIKE_BAR
	elif pumping and blocked:
		target = 240.0
	elif pumping:
		target = (55.0 + riser_top * 1.1) * (1.0 if speed_high else 0.72)
		target += 85.0 * creep()
		if fail_i >= 0:
			target += 55.0 * wear
		if quiet and spike_warn and _pending_cause == "":
			target += 90.0 * clampf(1.0 - _spike_in / QUIET_WARN, 0.0, 1.0)
	elif live:
		target = minf(pressure, static_p + 8.0)
	else:
		target = 0.0
	pressure = lerpf(pressure, target, minf(1.0, delta * (7.0 if spike_on else (3.0 if reversing or pumping or tripped else 1.2))))
	if reversing and pressure > SAFE_BAR and fmod(_knock_phase, 0.5) < delta:
		game.sfx.hit("hiss")
	reversing = false   # held each frame by whoever is on the panel
	gauge_needle.rotation.z = 2.2 - 4.4 * clampf(pressure / 250.0, 0.0, 1.0)
	_kill_show_t = maxf(0.0, _kill_show_t - delta)
	if gauge_label:
		if spike_on:
			gauge_label.text = "%d bar" % int(pressure)
			gauge_label.modulate = Color("ff5a5f") if fmod(_knock_phase, 0.3) < 0.18 else Color.WHITE
		elif tripped:
			gauge_label.text = "PUMP OFF  %d bar" % int(pressure)
			gauge_label.modulate = Color("ffc23d")
		elif creep() > CREEP_SEEN:
			# A stiff load packing in: the needle climbs, and keeps climbing
			gauge_label.text = "%d bar ▲" % int(pressure)
			gauge_label.modulate = Color("ffc23d")
		else:
			gauge_label.text = "%d bar" % int(pressure)
			gauge_label.modulate = Color("ff5a5f") if pressure > 180.0 else Color.WHITE
		# (no pump on a climb or erection day: no "0 bar" hanging over the truck all day)
		if game.phase in ["changeover", "climb", "mastclimb"]:
			gauge_label.visible = false
		elif not gauge_label.visible and not game.hud.assembly_on:
			gauge_label.visible = true

	if wash:
		wash.update(delta)
	# The chute signals' close-up only shows while someone's holding Y
	if _chute_shown_at >= 0.0 and game.phase_t - _chute_shown_at > 0.15:
		_chute_shown_at = -1.0
		game.hud.show_meter(false)
		for q in game.players:
			if q.busy == "chute":
				q.busy = ""
	if _radio_t != null:
		_radio_left -= delta
		var who = _radio_t.get("tester")
		if _radio_left <= 0.0 or who == null or not is_instance_valid(who) or who.busy != "radio" or not in_pour:
			if who != null and is_instance_valid(who) and who.busy == "radio":
				who.busy = ""
			_radio_t = null
			radio_label.visible = false

	# The slump cone only stands out while a load is being tested
	if (needs_check() == null or not in_pour) and not _fetching():
		slump_cone.visible = false
	# The spotting readout only shows while someone's waving a truck back
	if not _spot_shown:
		spot_label.visible = false
		for k in spot_marks:
			(spot_marks[k]["mat"] as StandardMaterial3D).albedo_color = Color("ffc72c")
	_spot_shown = false

	# Hopper visual
	var fill := clampf(hopper / HOPPER_CAP, 0.0, 1.0)
	hopper_fill.position.y = 0.95 + fill * 0.8
	hopper_fill.visible = hopper > 0.02
	# The level's on the HUD; over the hopper it only speaks up when it's low
	# (not in the start-up: an empty hopper's normal before the first load)
	hopper_label.text = "LOW" if fill < 0.2 and in_pour and game.ops != null and game.ops.primed else ""
	hopper_label.modulate = Color("ff4d4d")
	# Pump body thumps with each stroke, and shivers on the idle between
	var stroke_u := absf(sin(_knock_phase * PI / 0.8)) if pumping else 0.0
	var idle_u := 0.006 * sin(_knock_phase * 57.0) if in_pour and not pumping else 0.0
	pump_unit.position = PUMP_POS + Vector3(0, stroke_u * 0.03 + idle_u, 0)
	# (the diesel's breath out the stack: a lazy wisp on the idle, a puff
	# with every stroke when it's working)
	if _exhaust != null:
		_exhaust.emitting = in_pour
		_exhaust.speed_scale = 1.8 if pumping else 1.0

	# Clamps: the weeping one drips, knocks each stroke and glows
	beacon.visible = false
	drips.emitting = false
	for i in clamps.size():
		var c: Dictionary = clamps[i]
		var m: ShaderMaterial = c["mat"]
		var node: Node3D = c["node"]
		var lab: Label3D = c["label"]
		var hot := i == fail_i and not burst and fix_step <= 1
		var w := wear if hot else 0.0
		var base: Vector3 = c["pos"]
		if hot:
			var pulse := 0.5 + 0.5 * sin(_knock_phase * (5.0 + 16.0 * w))
			m.set_shader_parameter("albedo", Color("8f9aa6").lerp(Color("ff4d4d"), minf(1.0, 0.3 + w)))
			m.set_shader_parameter("emission_color", Color(1.0, 0.25, 0.15) * (0.4 + 1.6 * w) * pulse)
			var shake_amt := 0.03 * w * (1.0 if pumping else 0.2)
			node.position = base + Vector3(sin(_knock_phase * 31.0), 0, cos(_knock_phase * 27.0)) * shake_amt
			drips.position = base
			drips.emitting = true
			if pumping and fmod(_knock_phase, 0.8) < delta:
				game.sfx.hit("knock")
		elif i == fix_i and job_kind != "":
			# The joint being worked on glows softly so it reads in a close-up
			m.set_shader_parameter("emission_color", Color(1.0, 0.85, 0.3) * (0.25 + 0.2 * sin(_knock_phase * 6.0)))
			node.position = base
		else:
			m.set_shader_parameter("emission_color", Color.BLACK)
			node.position = base
		(c["pin"] as Node3D).visible = c["pinned"] or (i == fix_i and _step_name() == "pin")
		var show_label := false
		for p in game.players:
			if p.zone == "ladder" and absf(p.position.y + 1.0 - base.y) < 4.0:
				show_label = true
		lab.visible = show_label and i != fail_i and i != fix_i
	var mark := fix_i if fix_i >= 0 else fail_i
	# (no "! C4" over the boom truck's tip clamp once the boom's coming down to it: the job card
	# names it, and the marker piled up on the people there. PC check of PR 459)
	if mark >= 0 and in_pour and not (boomclamp != null and mark == boomclamp.j and boomclamp.down > 0.0):
		var mp: Vector3 = clamps[mark]["pos"]
		beacon.visible = true
		beacon.position = mp + Vector3(0.6, 0.9 + 0.15 * sin(_knock_phase * 8.0), 0.6)
		beacon.text = "! C%d" % (mark + 1)
	elif blocked and not block_found and in_pour and kit == "tower":
		beacon.visible = true
		beacon.position = riser_at(riser_top * 0.5) + Vector3(0.8, 0, 0.6)
		beacon.text = "? tap"

	# The old clamp: flies off in a burst, or into the line hand's hand on a swap
	if flying and flying.visible:
		if _fly_to != null:
			var hp: Vector3 = _fly_to.global_position + Vector3(0, 1.0, 0)
			flying.position = flying.position.lerp(hp, minf(1.0, delta * 6.0))
			flying.scale = flying.scale.lerp(Vector3.ONE * 0.2, minf(1.0, delta * 4.0))
			if flying.position.distance_to(hp) < 0.15:
				flying.visible = false
		else:
			_fly_v.y -= 14.0 * delta
			flying.position += _fly_v * delta
			flying.rotation += Vector3(9, 5, 7) * delta
			if flying.position.y < 0.0:
				flying.visible = false
	# A plugged pipe being lowered on a rope to the ground
	if _lowering != null:
		var lw: Dictionary = _lowering
		lw["t"] += delta
		var node: Node3D = lw["node"]
		var u := clampf(lw["t"] / 1.6, 0.0, 1.0)
		var from: Vector3 = lw["from"]
		node.position = from.lerp(Vector3(from.x + 1.2, 0.2, from.z + 1.0), ease(u, 0.6))
		node.rotation.z = lerpf(0.0, PI * 0.5, u)
		if u >= 1.0:
			_junk.append([node, 0.0])
			_lowering = null
			game.sfx.hit("thunk")
	for jk in _junk:
		jk[1] += delta
		if jk[1] > 8.0:
			(jk[0] as Node3D).position.y -= delta * 0.3
	for jk in _junk:
		if jk[1] > 10.0:
			(jk[0] as Node).queue_free()
	_junk = _junk.filter(func(jk): return jk[1] <= 10.0)
	# The knock test: chalk on the pipes till the line's clear, and a nudge
	# to the next pipe up while the plug's still to be found
	if not blocked and not tap_marks.is_empty():
		_clear_chalk()
	tap_hint.visible = blocked and not block_found and kit == "tower" and not sections.is_empty()
	if tap_hint.visible:
		var ns := tap_next()
		var nmid: float = (float(sections[ns]["a"].y) + float(sections[ns]["b"].y)) * 0.5
		tap_hint.position = riser_at(nmid) + Vector3(0.9, 0.12 * sin(_knock_phase * 4.0), 0.5)
	_step_overs()
	if _tap_t > 0.0:
		_tap_t -= delta
		tap_label.modulate.a = clampf(_tap_t, 0.0, 1.0)
		tap_label.position.y += delta * 0.4
		tap_label.visible = _tap_t > 0.0

	if not burst:
		grout_spray.emitting = false
	_update_hook(delta)
	if clamp_mate == null:
		clamp_mate = ClampMate.new(game)
	clamp_mate.update(delta)
	if pump_checks != null:
		pump_checks.update(delta)
	_update_winch_hand(delta)
	_update_npc(delta, in_pour)

# ------------------------------------------------------------------ players

func human_on_ground() -> bool:
	for p in game.players:
		if p.zone == "ground":
			return true
	return false

## Joint within reach of this player, or -1.
func joint_near(p) -> int:
	var best := -1
	var best_d := 1.1
	for i in clamps.size():
		var cp: Vector3 = clamps[i]["pos"]
		var d := 99.0
		if p.zone == "ladder":
			d = absf(p.position.y + 1.0 - cp.y) * 0.75
		elif p.zone == "ground" and cp.y < 3.0:
			d = Vector2(p.position.x - cp.x, p.position.z - cp.z).length() - 0.8
		if d < best_d:
			best_d = d
			best = i
	return best

## Where to point a close-up camera for this player's hands, or INF.
func work_focus(p) -> Vector3:
	if game.phase != "pour":
		return Vector3.INF
	if fix_i >= 0 and joint_near(p) == fix_i and fix_step > 0:
		# (a little toward the ladder, where the hammer swings, and low, so the clamp sits in
		# the top of the box clear of the button cue: John, 4 Dec)
		return clamps[fix_i]["pos"] + Vector3(0.3, -0.35, 0.0)
	var bay_at: Vector3 = game.GROUND_STATIONS["bay"]["pos"]
	var t = needs_check()
	if p.zone == "ground" and t != null and t.get("tester") == p and Vector2(p.position.x - bay_at.x, p.position.z - bay_at.z).length() < 1.6:
		return slump.focus(t)
	return Vector3.INF

## Ground stations, parts, the ladder and on-ladder work. Returns true if handled.
func handle_player(p, delta: float, near: String) -> bool:
	# A pressure spike: the pump operator kills it on the belt remote (A),
	# wherever they are, street, deck or halfway up the riser. Every tenth
	# of a second counts.
	if p.role == "pump" and spike_on and p.busy in ["", "rigger", "chute"]:
		if p.busy == "chute":
			_end_chute(p)
		p.cue("action", "KILL THE PUMP", -1.0, true, Vector2(-1, -1), true)
		if p.action_pressed():
			kill_pump(p)
		return true
	if p.busy == "radio":
		_radio(p, delta)
		return true
	if p.zone == "ladder":
		_ladder(p, delta)
		return true
	# Joints reachable from where they stand (the base bend, or the truck's deck pipe)
	if p.zone == "ground" and p.busy == "":
		var j := joint_near(p)
		if j >= 0 and _joint_work(p, j, delta):
			return true
		if j >= 0 and blocked and not block_found and kit != "tower":
			# (on the tower the riser's knocked from the ladder, the bottom
			# pipe from its bottom rung: nothing to press at its foot)
			Motion.ask(p, Motion.STRIKE)
			p.cue("action", "tap the pipe, listen" + Motion.how(p, Motion.STRIKE))
			# (no gold on the blocked joint: the player finds it by ear, joint by joint)
			if Motion.hit(p) > 0.0:
				_worker = p
				_tap(clamps[j]["pos"].y, j)
				p.bounce()
			return true
	# (a rock on the hopper's grate, lifted off with the pump stopped: pump_checks.gd)
	if near != "panel" and pump_checks != null and pump_checks.at_hopper(p, delta):
		return true
	match near:
		"ladder":
			if kit != "tower":
				return false
			# (a pumpy going down from the deck to a clamp takes a kit off the hook at the ladder head:
			# the spares on the ground are the pump op's way up)
			var kit_here: bool = p.zone == "deck" and game.bots != null and game.bots.part_needed() == "clamp" and p.held == null \
				and p.tool == "" and not p.grabbing() and Trades.of_role(p.role) == "pumpy" and not part_coming("clamp", p)
			p.cue("action", "climb · take the clamp kit" if kit_here else "climb")
			if p.action_pressed():
				if kit_here:
					p.grab(make_item("clamp"), "clamp", "high", p.global_position + Vector3(0.3, 1.5, 0))
					game.sfx.hit("clank")
				p.zone = "ladder"
				p.position = climb_at(p.position.y)
				p.face(riser_at(p.position.y))
			return true
		"pins":
			# The racking's winch side: the lifting gear off its hooks before
			# the first lift of a climb day, then a pin bag off the bottom rack
			if kit != "tower" or p.held != null or not (p.tool in ["", "screed"]) or p.grabbing():
				return false
			if game.climb.needs_gear():
				p.cue("action", "take the lifting gear", -1.0, true)
				if p.action_pressed():
					rack_gear.visible = false
					p.grab(make_item("gear"), "gear", "hook", racking.global_position + Vector3(-0.3, 1.9, 1.15))
					game.sfx.hit("clank")
				return true
			if game.climb.needs_pins():
				p.cue("action", "take a pin bag", -1.0, true)
				if p.action_pressed():
					p.grab(make_item("pins"), "pins", "low", racking.global_position + Vector3(-0.4, 0.75, clampf(p.position.z - RACKING.z, -1.0, 1.0)))
					game.sfx.hit("tink")
				return true
			return false
		"spares", "rack":
			# The racking's pump side: A takes what the job on needs, off the
			# shelf it lives on (a pipe from the bottom rack for a plug,
			# else a clamp kit from the top one)
			if p.held != null or not (p.tool in ["", "screed"]) or p.grabbing():
				return false
			var want: String = game.bots.part_needed() if game.bots != null else ""
			if want == "" and game.climb != null and game.climb.active:
				return false   # (a climb day with nothing to repair: no clamp kit to pulse for)
			if want == "":
				want = "clamp"
			p.cue("action", "take " + ("a clamp kit" if want == "clamp" else "a pipe"), -1.0, game.bots != null and game.bots.part_needed() != "" and p.role == game.bots.repair_goer())
			if p.action_pressed():
				var rz := clampf(p.position.z - RACKING.z, -1.0, 1.0)
				if want == "pipe":
					p.grab(make_item("pipe"), "pipe", "low", racking.global_position + Vector3(0.45, 0.8, 0))
				else:
					p.grab(make_item("clamp"), "clamp", "high", racking.global_position + Vector3(0.4, 1.65, rz))
				game.sfx.hit("clank")
			return true
		"haul":
			if kit != "tower":
				return false
			if p.held != null and not p.grabbing() and p.held_kind in ["clamp", "pipe", "pins"] and hook["kind"] == "" and hook["state"] == "down":
				# (hooked onto the rope: Motion CLIP, slide the hook through and snap it shut; or a press)
				Motion.ask(p, Motion.CLIP)
				p.cue("action", "hook it on, send it up" + Motion.how(p, Motion.CLIP), -1.0, true)
				_hook_k += Motion.work(p, Motion.CLIP, get_process_delta_time(), 0.6) if not p.bot_hands() else 0.0
				if p.action_pressed() or _hook_k >= 1.0:
					_hook_k = 0.0
					send_up(p)
				return true
			return false
		"bay":
			_bay(p, delta)
			return true
		"panel":
			_panel(p, delta)
			return true
	return false

## Clips the part someone's carrying onto the haul rope and hauls it up to the
## joint being worked (or the line hand, wherever they are on the ladder).
func send_up(p) -> void:
	var kind: String = p.held_kind
	# (decided before it's on the hook, or it'd count as already coming)
	var pays: bool = (game.climb.needs_pins() and not _pins_on_way(p)) if kind == "pins" else part_pay_ok(kind, p)
	var it: Node3D = p.release_item()
	if it == null:
		return
	_hook_on(it)
	if hook["kind"] == "pins":
		# Up to the climbing frame's walkway, for the rigger
		hook["to"] = clampf(game.climb.platform_spot().y + 1.0, 1.0, riser_top - 0.3)
		hook["state"] = "rising"
		game.sfx.hit("clank")
		if pays:
			game.score.award(p, 10, "Pins sent up", HAUL + Vector3(0, 2.0, 0))
		p.pose_arms(Vector3(-2.7, 0, -0.2), Vector3(-2.2, 0, 0.2))
		p.bounce()
		return
	_hook_up()
	if pays:
		game.score.award(p, 10, "Parts run to the line", HAUL + Vector3(0, 2.0, 0))
	elif not p.bot:
		game.pop("nobody needs a %s yet" % kind, HAUL + Vector3(0, 2.6, 0), Color("ffc23d"))
	p.pose_arms(Vector3(-2.7, 0, -0.2), Vector3(-2.2, 0, 0.2))
	p.bounce()

## Another bag of pins already on its way up (on the hook, or in someone else's hands).
func _pins_on_way(p) -> bool:
	if hook["kind"] == "pins":
		return true
	for q in game.players:
		if q != p and q.held_kind == "pins":
			return true
	return false

func _hook_on(it: Node3D) -> void:
	hook["kind"] = it.get_meta("kind")
	hook["node"] = it
	if it.get_parent() != null:
		it.get_parent().remove_child(it)
	add_child(it)
	hook["y"] = 1.0

## Hauls what's on the hook up to the joint being worked (or to whoever's on the way up).
func _hook_up() -> void:
	var j := fix_i if fix_i >= 0 else fail_i
	if blocked and block_found and block_s >= 0 and fix_i < 0:
		j = block_s
	var to := riser_top * 0.5
	if j >= 0:
		to = float(clamps[j]["pos"].y) - 0.2
	else:
		for q in game.players:
			if q.zone == "ladder":
				to = q.position.y + 1.0
	hook["to"] = clampf(to, 1.0, riser_top - 0.8)
	hook["state"] = "rising"
	game.sfx.hit("clank")

# ------------------------------------------------------------------ the winch hand
# A labourer (not one of the crew of six) who minds the haul rope. When the line needs a new clamp
# or pipe and nobody's bringing one, they take it off the racking and send it up to the joint, so
# whoever's on the riser never has to come back down for the part.
var _winch: Node3D
var _winch_label: Label3D
var _winch_state := "idle"
var _winch_item: Node3D
var _winch_kind := ""
var _winch_t := 0.0

func _winch_home() -> Vector3:
	return HAUL + (Vector3(1.0, 0, 0.9) if KERB else Vector3(0.2, 0, 1.9))

func _build_winch_hand() -> void:
	_winch = F.chibi(Color("ff8a1f"), Color("f4f7fa"))
	F.dress(_winch, F.CrewLook.local(6))
	_winch.name = "WinchHand"
	_winch.scale = Vector3.ONE * 0.95
	_winch.position = _winch_home()
	add_child(_winch)
	_winch_label = F.label3d("WINCH", 26, Color("d9c27a"))
	_winch_label.position = Vector3(0, 2.3, 0)
	_winch.add_child(_winch_label)

## The part the line's short of that nobody has in hand or on the rope ("" if none).
func _winch_want() -> String:
	if game.phase != "pour" or game.bots == null:
		return ""
	var kind: String = game.bots.part_needed()
	if kind == "" or part_coming(kind, null):
		return ""
	if hook["kind"] != "" or hook["state"] != "down":
		return ""
	return kind

func _update_winch_hand(delta: float) -> void:
	if _winch == null:
		return
	_winch.visible = kit == "tower" and game.phase in ["pour", "screed", "inspect", "deck", "columns"] and not game.climb.active
	if not _winch.visible:
		if _winch_item != null:
			_winch_item.queue_free()
			_winch_item = null
		_winch_state = "idle"
		_winch_kind = ""
		return
	var home := _winch_home()
	var rack := RACKING + Vector3(-0.9 if STACK else 0.9, 0, -0.2)
	var rope := HAUL + Vector3(0.0, 0, 0.75)
	var to := home
	_winch_t += delta
	match _winch_state:
		"idle":
			var kind := _winch_want()
			if kind != "" and _winch_t > 0.8:
				_winch_kind = kind
				_winch_state = "to_rack"
				game.pop("%s coming up the rope" % ("Pipe" if kind == "pipe" else "Clamp kit"), _winch.position + Vector3(0, 2.9, 0), Color("d9c27a"))
			elif kind == "":
				_winch_t = 0.0
		"to_rack":
			to = rack
			if _winch.position.distance_to(rack) < 0.25:
				_winch_item = make_item(_winch_kind)
				_winch.add_child(_winch_item)
				_winch_item.position = Vector3(0, 1.15, 0.45)
				_winch_item.rotation = Vector3(0, PI * 0.5, 0) if _winch_kind == "pipe" else Vector3.ZERO
				game.sfx.hit("clank")
				_winch_state = "to_rope"
		"to_rope":
			to = rope
			if _winch.position.distance_to(rope) < 0.25:
				if hook["kind"] == "" and hook["state"] == "down" and game.bots.part_needed() == _winch_kind:
					_hook_on(_winch_item)
					_hook_up()
				else:
					_winch_item.queue_free()      # (not wanted after all: back on the racking)
				_winch_item = null
				_winch_kind = ""
				_winch_state = "idle"
				_winch_t = 0.0
	var at := _winch.position
	if STACK:
		# (Spire: in and out of the building by the passage beside the ground line, over its step-over)
		var inner := Vector3(STEP_OVER.x, 0, PIPE_IN.z - 0.5)
		var outer := Vector3(STEP_OVER.x, 0, PIPE_IN.z + 0.7)
		var at_in := at.z < PIPE_IN.z - 0.1
		var to_in := to.z < PIPE_IN.z - 0.1
		# (line up on the passage first, then straight through it)
		var lined := absf(at.x - STEP_OVER.x) < 0.2
		if at_in and not to_in:
			to = outer if lined and at.z > inner.z - 0.2 else inner
		elif to_in and not at_in:
			to = inner if lined and at.z < outer.z + 0.2 else outer
	var step := Vector3(to.x - at.x, 0, to.z - at.z)
	var walking := step.length() > 0.05
	if walking:
		var v := step.normalized() * minf(3.2 * delta, step.length())
		_winch.position = Vector3(at.x + v.x, 0, at.z + v.z)
		_winch.rotation.y = atan2(v.x, v.z)
	elif _winch_state == "idle":
		# (watching the rope)
		var look := HAUL - _winch.position
		_winch.rotation.y = lerp_angle(_winch.rotation.y, atan2(look.x, look.z), 6.0 * delta)
	var sw := 0.6 * sin(_winch_t * 9.0) if walking else 0.0
	var carrying := _winch_item != null
	(_winch.get_node("ArmL") as Node3D).rotation.x = -1.3 if carrying else sw
	(_winch.get_node("ArmR") as Node3D).rotation.x = -1.3 if carrying else -sw
	(_winch.get_node("LegL") as Node3D).rotation.x = -sw
	(_winch.get_node("LegR") as Node3D).rotation.x = sw

func _take_hook(p) -> void:
	var it: Node3D = hook["node"]
	if it == null:
		return
	if it.get_parent():
		it.get_parent().remove_child(it)
	p.hold_item(it, hook["kind"])
	hook["kind"] = ""
	hook["node"] = null
	hook["state"] = "lowering"
	game.sfx.hit("tink")

## The part someone needs, sent up the rope or lying by the joint: take it.
func _take_nearby_part(p, want: String, at: Vector3) -> bool:
	if hook["kind"] == want and hook["state"] == "up" and p.zone == "ladder" and absf(hook["y"] - (p.position.y + 1.0)) < 1.8:
		p.cue("action", "take " + want, -1.0, true)
		if p.action_pressed():
			_take_hook(p)
		return true
	for e in items:
		if e["kind"] == want and e["zone"] == p.zone:
			var n: Node3D = e["node"]
			if Vector2(n.global_position.x - at.x, n.global_position.z - at.z).length() < 2.2 and Vector2(n.global_position.x - p.position.x, n.global_position.z - p.position.z).length() < 2.4:
				var op := _step_name()
				if op in ["kit", "pipe"]:
					p.cue("action", "take " + want, -1.0, true)
					if p.action_pressed():
						pick_up(p, e)
					return true
	return false

## Is a part of this kind on its way to the line hand (by someone other than
## `asker`): on the rope, in someone's hands, or lying by the joint?
## Whether running a `kind` part to the line right now earns pay: the job on
## needs one, none's on its way already, and this job's part hasn't been
## paid for yet. A part nobody needs is just a walk with it.
var _part_paid_key := ""
var _job_serial := 0
func part_pay_ok(kind: String, giver) -> bool:
	if game.bots == null or game.bots.part_needed() != kind or part_coming(kind, giver):
		return false
	var key := "%s:%d:%d" % [kind, fix_i if fix_i >= 0 else fail_i, _job_serial]
	if key == _part_paid_key:
		return false
	_part_paid_key = key
	return true

var clamp_mate             # a crew mate bringing the clamp kit to a swap (clamp_mate.gd)
var pump_checks            # the pump op's checks: prime on low, grease, water box, rock on the grate (pump_checks.gd)
func part_coming(kind: String, asker) -> bool:
	if hook["kind"] == kind or _winch_kind == kind:
		return true
	if clamp_mate != null and clamp_mate.coming(kind, asker):
		return true
	for q in game.players:
		if q != asker and q.held_kind == kind:
			return true
	var j := fix_i if fix_i >= 0 else fail_i
	if j >= 0:
		var at: Vector3 = clamps[j]["pos"]
		for e in items:
			var n: Node3D = e["node"]
			if e["kind"] == kind and Vector2(n.global_position.x - at.x, n.global_position.z - at.z).length() < 2.2:
				return true
	return false

func _update_hook(delta: float) -> void:
	if kit != "tower":
		return
	# Whoever's on the ground keeps the part at the line hand's hands
	if hook["kind"] == "pins" and hook["state"] == "up":
		# The rigger reaches over and takes the bag off the hook
		var bag = hook["node"]
		if bag != null:
			(bag as Node).queue_free()
		hook["node"] = null
		hook["kind"] = ""
		hook["state"] = "lowering"
		game.climb.pins_arrived()
	if hook["state"] in ["rising", "up"] and hook["kind"] != "pins":
		# (it follows whoever's going to the joint: with two on the ladder it used to chase both and
		# end up at the foot. Daily clips 12 Dec, L10)
		var goer_role: String = game.bots.repair_goer() if game.bots != null and game.bots.has_method("repair_goer") else ""
		var on_ladder: Array = []
		for q in game.players:
			if q.zone == "ladder":
				on_ladder.append(q)
		var follow = null
		for q in on_ladder:
			if q.role == goer_role:
				follow = q
		if follow == null and on_ladder.size() == 1:
			follow = on_ladder[0]
		for q in ([follow] if follow != null else []):
			if q.zone == "ladder":
				hook["to"] = clampf(q.position.y + 0.9, 1.0, riser_top - 0.8)
				# Up already: it just follows them along the ladder, quietly
				if hook["state"] == "up":
					hook["y"] = move_toward(hook["y"], hook["to"], 4.0 * tall_k() * delta)
	# A part left hanging that nobody needs gets lowered back down
	if hook["state"] == "up":
		hook["idle"] = float(hook.get("idle", 0.0)) + delta
		var need := ""
		if job_kind in ["clamp", "burst"] or (job_kind == "" and fail_i >= 0):
			need = "clamp"
		elif job_kind == "block":
			need = "pipe"
		if hook["kind"] != need and hook["idle"] > 4.0:
			var it2 = hook["node"]
			if it2 != null:
				(it2 as Node).queue_free()
			hook["node"] = null
			hook["kind"] = ""
			hook["state"] = "lowering"
	else:
		hook["idle"] = 0.0
	match hook["state"]:
		"rising":
			hook["y"] = move_toward(hook["y"], hook["to"], 4.0 * tall_k() * delta)
			# The gin wheel ticking over, only while it's hauling up
			if fmod(_knock_phase, 0.4) < delta and hook["to"] - hook["y"] > 0.5:
				game.sfx.hit("tink")
			if absf(hook["y"] - hook["to"]) < 0.01:
				hook["state"] = "up"
		"lowering":
			hook["y"] = move_toward(hook["y"], 0.3, 6.0 * tall_k() * delta)
			if hook["y"] <= 0.31:
				hook["state"] = "down"
		"down":
			hook["y"] = 0.3
	var sway := 0.06 * sin(_knock_phase * 2.3) if hook["state"] != "down" else 0.0
	hook_node.position = HAUL + Vector3(sway, hook["y"], 0)
	var it = hook["node"]
	if it != null:
		(it as Node3D).position = hook_node.position + Vector3(0, -0.35, 0.0)
		(it as Node3D).rotation = Vector3(0, 0, PI * 0.5) if hook["kind"] == "pipe" else Vector3(0, _knock_phase, 0)
	var top := Vector3(HAUL.x, riser_top + 0.6, HAUL.z)
	_line(haul_rope, top, hook_node.position + Vector3(0, 0.2, 0), 0.015)
	var wheel: Node3D = hook_node.get_meta("wheel")
	wheel.position = top + Vector3(0, 0.12, 0)
	if absf(STEP_DZ) > 0.5:
		# (Spire: the tower's set back from the podium's face, so the wheel hangs off a needle beam
		# run out from the deck, with a prop under it)
		if _haul_beam == null:
			_haul_beam = Node3D.new()
			_haul_beam.add_child(F.box(Vector3(0.14, 0.18, absf(STEP_DZ) + 2.2), F.mat("yellow_dark"), Vector3(0, 0, 0)))
			_haul_beam.add_child(F.box(Vector3(0.1, 1.6, 0.1), F.mat("steel"), Vector3(0, -0.9, STEP_DZ * 0.5 - 0.5 * signf(STEP_DZ))))
			add_child(_haul_beam)
		_haul_beam.position = top + Vector3(0, 0.36, STEP_DZ * 0.5 + 1.0 * signf(STEP_DZ) * 0.5)
	if hook["state"] in ["rising", "lowering"]:
		wheel.rotate_object_local(Vector3.UP, delta * 12.0)

## Drops whatever the player is carrying at their feet.
func drop_item(p) -> void:
	var it: Node3D = p.release_item()
	if it == null:
		return
	var kind: String = it.get_meta("kind")
	var parent: Node3D = game.rig if p.zone == "deck" else self
	parent.add_child(it)
	it.position = p.position - parent.position + Vector3(0, 0.25, 0)
	it.rotation = Vector3(0, 0, PI * 0.5) if kind == "pipe" else Vector3.ZERO
	items.append({"node": it, "kind": kind, "zone": p.zone})
	game.sfx.hit("thunk")

## A part lying within reach of this player, or {}.
func item_near(p) -> Dictionary:
	for e in items:
		if e["zone"] != p.zone:
			continue
		var n: Node3D = e["node"]
		var d := Vector2(n.global_position.x - p.position.x, n.global_position.z - p.position.z).length()
		if d < 1.3:
			return e
	return {}

func pick_up(p, e: Dictionary) -> void:
	items.erase(e)
	p.hold_item(e["node"], e["kind"])
	game.sfx.hit("tink")

var extra_stops: Array = []   # more heights the ladder catches you at (Spire's climb day jobs)

const LADDER_OFF_T := 1.2   # s holding down at the foot of the ladder before you're stepped off

## A tall riser's climbed (and the haul rope runs) faster, so the trip never takes much longer
## than Riverlight's top floors do: up to 2.5 times on Spire's top levels.
func tall_k() -> float:
	return clampf(riser_top / 36.0, 1.0, 2.5)

func _ladder(p, delta: float) -> void:
	var v: Vector2 = p.move_input()
	var top := maxf(0.0, riser_top - 1.6)
	var work: float = game.work_y
	if kit == "tower" and game.deck_open():
		top = maxf(top, work)   # the ladder always reaches the deck
	var sp := CLIMB_SPEED * tall_k() * (0.6 if p.held_kind == "pipe" else 1.0)
	var climbing := absf(v.y) > 0.3
	# Magnetic stops: the joint being worked (or about to be), the deck and
	# the ground. Let go of the stick anywhere near one and you're pulled to
	# the exact working height; climb past one and you catch there for a
	# moment, so you never have to fiddle about lining up.
	var stops: Array = [0.0]
	if kit == "tower" and game.deck_open():
		stops.append(work)
	for es in extra_stops:
		stops.append(clampf(float(es), 0.0, top))
	var jt := fix_i if fix_i >= 0 else fail_i
	if jt >= 0:
		stops.append(clampf(float(clamps[jt]["pos"].y) - 1.0, 0.0, top))
	if blocked and block_found and block_s >= 0:
		stops.append(clampf(float(clamps[block_s]["pos"].y) - 1.0, 0.0, top))
	if blocked and not block_found and kit == "tower":
		# (the next pipe to knock: it catches you at the right rung)
		stops.append(clampf(tap_stop(tap_next()), 0.0, top))
	var detent: float = p.get_meta("ladder_detent", 0.0)
	if p.ai:
		stops = []   # bots climb to the exact height anyway
	if climbing:
		var y0: float = p.position.y
		# (a bot eases onto its rung: at full speed a tall ladder's step is bigger than the height it's
		# after, and it would hunt up and down for ever)
		var y1: float = clampf(y0 - signf(v.y) * sp * (minf(1.0, absf(v.y)) if p.ai else 1.0) * delta, 0.0, top)
		if detent > 0.0:
			p.set_meta("ladder_detent", detent - delta)
			y1 = y0
		else:
			for st in stops:
				if st > 0.01 and (y0 - st) * (y1 - st) < 0.0 and absf(y0 - st) > 0.001:
					y1 = st   # caught at the stop
					p.set_meta("ladder_detent", 0.3)
					game.sfx.hit("clank")
					break
		p.position.y = y1
	else:
		p.set_meta("ladder_detent", 0.0)
		var best := INF
		for st in stops:
			if absf(st - p.position.y) < 1.8 and absf(st - p.position.y) < absf(best - p.position.y):
				best = st
		if best != INF:
			p.position.y = move_toward(p.position.y, best, 3.0 * delta)
	var ph: float = p.position.y * 3.0
	if STAIRS and climbing:
		# (walking up the flights, a hand on the rail)
		p.pose_arms(Vector3(-0.9 + 0.3 * sin(ph * 1.6), 0, -0.2), Vector3(0.4 * sin(ph * 1.6), 0, 0.2))
		p.model.get_node("LegL").rotation.x = 0.7 * sin(ph * 1.6)
		p.model.get_node("LegR").rotation.x = -0.7 * sin(ph * 1.6)
	elif climbing:
		p.pose_arms(Vector3(-2.6 + 0.5 * sin(ph), 0, -0.3), Vector3(-2.6 - 0.5 * sin(ph), 0, 0.3))
		p.model.get_node("LegL").rotation.x = 0.5 * sin(ph)
		p.model.get_node("LegR").rotation.x = -0.5 * sin(ph)
	else:
		p.pose_arms(Vector3(-2.5, 0, -0.3), Vector3(-1.4, 0, 0.4))
	var cl := climb_at(p.position.y)
	p.position.x = cl.x
	p.position.z = cl.z
	p.model.rotation.y = -PI * 0.5
	if STAIRS and climbing:
		# (facing the way the flight runs: up it, or back down it)
		p.model.rotation.y = PI * 0.5 * stair_dir(p.position.y) * (1.0 if v.y < 0.0 else -1.0)
	var at_deck: bool = absf(p.position.y - work) < 0.5 and kit == "tower" and game.deck_open()
	var at_ground: bool = p.position.y < 0.5
	# Still pushing down at the foot of the ladder: you're stepped off it
	var down_t: float = p.get_meta("ladder_down", 0.0)
	down_t = down_t + delta if at_ground and p.position.y < 0.05 and v.y > 0.3 else 0.0
	p.set_meta("ladder_down", down_t)
	if down_t >= LADDER_OFF_T:
		p.set_meta("ladder_down", 0.0)
		p.zone = "ground"
		p.position = LADDER_FOOT
		return
	p.say("%d m" % int(round(p.position.y)))
	var j := joint_near(p)
	var at_job: bool = j >= 0 and job_kind != "" and j == fix_i
	# (the part on the rope is offered to whoever's going to the joint; anyone else can still step
	# off with B at the foot or the deck. Daily clips 12 Dec: the pump op was trapped at the foot)
	var goer_role: String = game.bots.repair_goer() if game.bots != null and game.bots.has_method("repair_goer") else p.role
	if not climbing and not at_job and p.held == null and hook["kind"] != "" and hook["state"] == "up" and absf(hook["y"] - (p.position.y + 1.0)) < 1.6 \
			and (p.role == goer_role or not p.bot):
		p.cue("action", "take " + ("clamp" if hook["kind"] == "clamp" else "pipe"), -1.0, true)
		if p.action_pressed():
			_take_hook(p)
		if not (at_deck or at_ground):
			return
	if not climbing and j >= 0 and _joint_work(p, j, delta):
		return
	if blocked and not block_found and not climbing:
		var here := _tap_section(p.position.y + 1.0)
		Motion.ask(p, Motion.STRIKE)
		p.cue("action", "knock the pipe" + Motion.how(p, Motion.STRIKE), -1.0, not tap_marks.has(here))
		p.gold(not p.bot and here == tap_next())
		if Motion.hit(p) > 0.0:
			_worker = p
			_tap(p.position.y + 1.0)
			p.pose_arms(Vector3(-2.5, 0, -0.3), Vector3(-1.9, 0, 0.9))
			p.bounce()
	if at_deck:
		p.cue("leave", "step off")
	elif at_ground:
		p.cue("leave", "step off")
	if p.leave_pressed():
		if at_deck:
			p.zone = "deck"
			p.position = game.deck_pos("ladder") + Vector3(0, work, 0)
		elif at_ground:
			p.zone = "ground"
			# (onto the street side of the ladder, clear of the west wing)
			p.position = LADDER_FOOT

## Stepping over the ground line: anyone crossing the pipe on the street lifts
## their knees over it, and at the stile by the ladder they climb up and over.
func _step_overs() -> void:
	if kit != "tower":
		return
	var run: Array[Vector3] = [pf(-2.9, 0.0), PIPE_TURN, Vector3(RISER.x, 0, RISER.z)]
	if STACK:
		run = [pf(-2.9, 0.0), PIPE_TURN, PIPE_IN, Vector3(RISER.x, 0, RISER.z)]
	for p in game.players:
		var k := 0.0
		var high := 0.0
		if p.zone == "ground":
			var q: Vector3 = Vector3(p.position.x, 0, p.position.z)
			var d := 99.0
			for i in run.size() - 1:
				var ab: Vector3 = run[i + 1] - run[i]
				var u := clampf((q - run[i]).dot(ab) / ab.length_squared(), 0.0, 1.0)
				d = minf(d, (q - (run[i] + ab * u)).length())
			k = clampf(1.0 - d / 0.7, 0.0, 1.0)
			high = clampf(1.0 - absf(q.x - STEP_OVER.x) / 0.7, 0.0, 1.0)
		if k > 0.75 and p.step_over <= 0.75 and not p.bot:
			game.sfx.hit("tink" if high > 0.3 else "knock")
		p.step_over = k
		p.step_high = high

## Which riser pipe a knock at height `y` lands on (0 = the bottom one).
func _tap_section(y: float) -> int:
	return clampi(int(floor((y - 0.6) / PIPE)), 0, maxi(0, sections.size() - 1))

## The next pipe worth knocking, working up from the bottom: the one above
## the highest pipe that's sounded dull (the bottom pipe to start with).
func tap_next() -> int:
	var s := 0
	for k in tap_marks:
		if tap_marks[k]["dull"]:
			s = maxi(s, int(k) + 1)
	return mini(s, maxi(0, sections.size() - 1))

## Where to hang on the ladder to knock pipe `s`: the bottom rung for the
## bottom pipe, else level with its middle.
func tap_stop(s: int) -> float:
	return 0.0 if s <= 0 else 1.1 + PIPE * s

## A chalk mark on a knocked pipe, there till the line's clear again.
func _chalk(s: int, dull: bool) -> void:
	if tap_marks.has(s):
		return
	var mid := 2.1 + PIPE * s
	if s < sections.size():
		mid = (float(sections[s]["a"].y) + float(sections[s]["b"].y)) * 0.5
	var lab := F.label3d("✗ DULL" if dull else "✓ RINGS", 30, Color("eef0e8") if dull else Color("7cd992"))
	lab.position = riser_at(mid) + Vector3(-0.75, 0, 0.45)
	add_child(lab)
	tap_marks[s] = {"dull": dull, "node": lab}

func _clear_chalk() -> void:
	for k in tap_marks:
		(tap_marks[k]["node"] as Node).queue_free()
	tap_marks.clear()

## Knock the pipe. On the riser it's worked from the bottom up: every pipe
## from the pump to the plug is packed and sounds dull, and above the plug
## the line's drained and rings. So the first pipe that rings puts the plug
## in the last dull one below it. (The truck pump's deck pipe: a knock at
## the joint by the plug thuds.)
func _tap(y: float, j := -1) -> void:
	_tap_t = 1.4
	tap_label.visible = true
	if j >= 0:
		var near_block: bool = blocked and block_s >= 0 and block_s + 1 < clamps.size() and (j == block_s or j == block_s + 1)
		tap_label.position = clamps[j]["pos"] + Vector3(0, 0.6, -0.5)
		if near_block:
			_tap_found(tap_label.position)
		else:
			game.sfx.hit("ring")
			tap_label.text = "ring"
			tap_label.modulate = Color("7cd992")
			_heard("ring")
		return
	var s := _tap_section(y)
	var dull: bool = blocked and block_s >= 0 and s <= block_s
	var at := riser_at(y) + Vector3(-0.4, 0, 0.7)
	tap_label.position = at
	_chalk(s, dull)
	if dull:
		game.sfx.hit("thunk")
		tap_label.text = "dull…"
		tap_label.modulate = Color("eef0e8")
		_heard("dull")
	else:
		game.sfx.hit("ring")
		tap_label.text = "RINGS!"
		tap_label.modulate = Color("7cd992")
		_heard("ring")
	if not blocked or block_found:
		return
	# Dull below and ringing right above it: that's the plug
	var hi_dull := -1
	var lo_ring := sections.size()
	for k in tap_marks:
		if tap_marks[k]["dull"]:
			hi_dull = maxi(hi_dull, int(k))
		else:
			lo_ring = mini(lo_ring, int(k))
	if hi_dull >= 0 and lo_ring <= hi_dull + 1:
		var mid: float = (float(sections[hi_dull]["a"].y) + float(sections[hi_dull]["b"].y)) * 0.5
		_tap_found(riser_at(mid) + Vector3(-0.4, 0, 0.7))

## What the knock sounded like, for the knocker's phone pad: ring, dull or found (phones.gd "heard")
func _heard(what: String) -> void:
	if _worker != null and is_instance_valid(_worker):
		_worker.set_meta("heard", "%s:%d" % [what, Time.get_ticks_msec()])

func _tap_found(at: Vector3) -> void:
	_heard("found")
	game.sfx.hit("thud")
	# (the hammer's dead note on the plug: no ring, a puff of dried grout off the pipe)
	game.impact.steam(at, Vector3.UP, 5, Color(0.7, 0.68, 0.64, 0.55))
	tap_label.position = at
	tap_label.text = "THUD: PLUG'S HERE"
	tap_label.modulate = Color("ff4d4d")
	_tap_t = 2.2
	block_found = true
	if _worker != null:
		game.score.award(_worker, 25, "Blockage found by tap test", at + Vector3(0, 0.5, 0))
	if game.autotest:
		print("[autotest]   tap test found the plug above C%d" % (block_s + 1))
	if job_kind == "":
		_start_job("block", block_s)

## Work on joint `j` if it needs work. Returns true if it took the controls.
## The lump hammer in the worker's right hand for every hammer job at the joint
## (wedge out, grout, halves down, wedge home): each blow is a full swing, up
## over the shoulder and down onto the clamp, so it reads on the TV (John, 4 Dec).
var _hammer_node: Node3D
var _hammer_p = null   # (who's leaning out with it)
var _hammer_frame := -10
var _blow_t := 9.0
func _hammer(p, hit: bool, target: Vector3) -> void:
	# (a lump hammer, held at the worker's right hand and swung so its head lands ON the part
	# being hit: the wedge, a half, the grout. John, 4 Dec: in the clip it swung at thin air)
	if _hammer_node != null and not is_instance_valid(_hammer_node):
		_hammer_node = null
	if _hammer_node == null:
		_hammer_node = Node3D.new()
		_hammer_node.top_level = true
		var handle: Node3D = F.prop("HammerHandle")
		handle.name = "Handle"
		_hammer_node.add_child(handle)
		# (the head's long axis lies in the swing: its faces strike)
		var head: Node3D = F.prop("HammerHead")
		head.name = "Head"
		_hammer_node.add_child(head)
		add_child(_hammer_node)
	var hand: Node3D = p.hand_r if p.get("hand_r") != null else null
	if hand == null or not hand.is_inside_tree():
		return
	_hammer_node.visible = true
	_hammer_frame = Engine.get_process_frames()
	var dt := get_process_delta_time()
	# (a held A keeps hitting at a steady pace: a new blow once the last one's back up)
	var was_t := _blow_t
	if hit and _blow_t > 0.32:
		_blow_t = 0.0
		was_t = -1.0
	else:
		_blow_t += dt
	var raise: float   # 0 = the head on the target, up to 1.7 rad cocked back over the shoulder
	var arm: float
	# (the swing speeds up all the way in, the head sits on the steel a beat after the hit so the
	# blow reads as landing, then comes back up)
	if _blow_t < 0.12:
		var e := _blow_t / 0.12
		raise = lerpf(1.7, 0.0, e * e)
		arm = lerpf(-2.9, -1.0, e * e)
	elif _blow_t < 0.16:
		raise = 0.0
		arm = -1.0
	elif _blow_t < 0.32:
		raise = lerpf(0.0, 1.7, (_blow_t - 0.16) / 0.16)
		arm = lerpf(-1.0, -2.6, (_blow_t - 0.16) / 0.16)
	else:
		raise = 1.7
		arm = -2.6
	p.pose_arms(Vector3(-1.3, 0, -0.25), Vector3(arm, 0, 0.3))
	# (the ladder's a long arm from the riser: the worker leans out off it towards the clamp,
	# so the blows can land. update() puts them back when the hammer's put away)
	var model: Node3D = p.get("model")
	if model != null:
		var flat := Vector3(target.x - p.global_position.x, 0.0, target.z - p.global_position.z)
		var lean := flat.normalized() * clampf(flat.length() - 1.1, 0.0, 0.6)
		var goal: Vector3 = p.global_transform.basis.inverse() * lean
		goal.y = model.position.y
		model.position = model.position.lerp(goal, minf(1.0, dt * 6.0))
		_hammer_p = p
	var grip: Vector3 = hand.global_position
	var to := target - grip
	if to.length() < 0.05:
		return
	# (a far target, the half round the back of the pipe: the grip leans out after it, a
	# little, so the head still lands on it rather than short)
	if to.length() > 0.9:
		grip += to.normalized() * minf(to.length() - 0.9, 0.35)
		to = target - grip
	# (the handle's as long as the reach to the target, within reason, so the head lands on it)
	var reach := clampf(to.length(), 0.35, 1.05)
	var fwd := to.normalized()
	var k := fwd.cross(Vector3.UP)
	if k.length() < 0.05:
		k = Vector3.RIGHT
	k = k.normalized()
	var dir := fwd.rotated(k, raise)
	var y := -dir
	var z := k.cross(y).normalized()
	_hammer_node.global_transform = Transform3D(Basis(k, y, z), grip)
	var handle_n: Node3D = _hammer_node.get_node("Handle")
	handle_n.scale = Vector3(1.0, reach - 0.07, 1.0)
	handle_n.position = Vector3(0, -(reach - 0.07) * 0.5, 0)
	(_hammer_node.get_node("Head") as Node3D).position = Vector3(0, -reach, 0)
	# (the blow lands: sparks off the steel back towards the swing, a nudge of the screen)
	if was_t < 0.12 and _blow_t >= 0.12:
		game.impact.sparks(target, (grip - target).normalized() + Vector3.UP * 0.6, 8)
		game.impact.jolt(target, 0.06)

## Where on clamp `c` the hammer lands: the wedge's head (driving it home) or its thin end
## (knocking it out), half A or B's back (seating them, breaking the grout), or the joint.
func _hit_point(c: Dictionary, what: String) -> Vector3:
	var w: Node3D = c.get("wedge")
	if w != null and is_instance_valid(w) and w.is_inside_tree():
		if what == "head":
			return w.global_transform * Vector3(0, 0.17, 0)
		if what == "tip":
			return w.global_transform * Vector3(0, -0.15, 0)
	var r := WedgeClamp.R
	if what in ["a", "b"]:
		# (each half on its own side of the pipe, the camera side of it, well apart on screen: A on
		# the ladder side, B across on the far side, so the two blows read as two halves. John, 4 Dec)
		var h: Node3D = c["ha"] if what == "a" else c["hb"]
		if h.is_inside_tree():
			var hinge := Vector3(r, 0, 0)
			var at := Vector3(-r * 0.3, 0.07, r * 0.95) if what == "a" else Vector3(-r * 0.6, 0.07, -r * 0.8)
			return h.global_transform * (at - hinge)
	return c["pos"]

func _joint_work(p, j: int, delta: float) -> bool:
	# A weeping clamp can be swapped before it goes
	if j == fail_i and job_kind == "" and not burst:
		if not swap_due():
			# (weeping: watch it, the seal's changed at the changeover)
			p.say("weeping: swap it at the changeover")
			return true
		p.cue("action", "pump off, swap clamp", -1.0, true)
		p.gold(not p.bot)
		if p.action_pressed():
			# (the crew stop the pump for the swap: it's restarted once the joint's made)
			if pumping:
				pumping = false
				tripped = true
			_start_job("clamp", j)
			_worker = p
			p.bounce()
		return true
	if job_kind == "" or j != fix_i:
		return false
	var c: Dictionary = clamps[j]
	p.face(c["pos"])
	if boomclamp != null and boomclamp.holds_job(p, j):
		return true
	var op := _step_name()
	_worker = p
	var want := "pipe" if job_kind == "block" else "clamp"
	# Carrying the wrong part up here? It goes back in the pouch / down the rope
	if p.held != null and p.held_kind != want and op in ["depress", "kit", "pipe", "clean"]:
		var spare: Node3D = p.release_item()
		if spare:
			spare.queue_free()
	# A part sent up on the haul rope, or left by the joint, can be taken here
	if p.held == null and op in ["depress", "kit", "pipe"]:
		if _take_nearby_part(p, want, c["pos"]):
			return true
	match op:
		"depress":
			# Still under pressure: the clamp can't come off yet. Hold A on the belt
			# remote to run the pump in reverse till the gauge reads 0
			if pressure <= SAFE_BAR:
				# (the gauge reads what the bark says: it said 0 bar with 6 still showing. Round 6)
				pressure = 0.0
				p.bark("0 bar. Safe to open.", 1.4)
				game.sfx.hit("clank")
				_advance()
				return true
			p.cue("action", "reverse: pressure off · %d bar" % int(pressure), 1.0 - clampf(pressure / 60.0, 0.0, 1.0), true)
			p.gold(not p.bot)
			p.pose_arms(Vector3(-0.4, 0, -0.3), Vector3(-0.4, 0, 0.3))
			if p.action_held():
				reversing = true
				reversing_seen = true
			elif fmod(_knock_phase, 1.0) < delta:
				grout_spray.position = c["pos"]
				grout_spray.amount = 4
				grout_spray.restart()
				grout_spray.emitting = true
		"open":
			# A wedge clamp comes off as on site: the safety pin out of the wedge
			# (pull it), the wedge knocked back across the lugs with the hammer (it
			# stays captive in one lug), a few smacks on the halves to break the set
			# grout's grip, then the halves swung open by hand.
			var pin_n: Node3D = c["pin"]
			var bolted: bool = c.get("bolted", false)
			if c["pinned"] and not bolted:
				Motion.ask(p, Motion.PULL)
				p.cue("action", "pull the safety pin" + Motion.how(p, Motion.PULL), fix_prog, true)
				if Motion.held(p, Motion.PULL):
					fix_prog = minf(1.0, fix_prog + delta / 0.45)
					p.pose_arms(Vector3(-1.5, 0, -0.2), Vector3(-1.2, 0, 0.3))
				pin_n.position.y = fix_prog * 0.14
				if fix_prog >= 1.0:
					c["pinned"] = false
					pin_n.visible = false
					pin_n.position.y = 0.0
					game.sfx.hit("tink")
					fix_prog = 0.0
			elif bolted and float(c.get("drive", 1.0)) > 0.0:
				# The mast's 2-bolt clamp: undo both nuts (TWIST anticlockwise)
				Motion.ask(p, Motion.TWIST, -1)
				p.cue("action", "undo the 2 bolts" + Motion.how(p, Motion.TWIST), 1.0 - float(c["drive"]), true)
				var undo: float = Motion.work(p, Motion.TWIST, delta, 0.9)
				if undo > 0.0:
					c["drive"] = maxf(0.0, float(c["drive"]) - undo)
					WedgeClamp.pose(c)
					p.pose_arms(Vector3(-1.6, 0, -0.2), Vector3(-1.6 + 0.4 * sin(_knock_phase * 9.0), 0, 0.3))
			elif float(c.get("drive", 1.0)) > 0.0:
				# Hammer it up from underneath till it's free of the lugs
				Motion.ask(p, Motion.STRIKE, -1)
				p.cue("action", "knock the wedge out" + Motion.how(p, Motion.STRIKE), 1.0 - float(c["drive"]), true)
				if not p.bot:
					p.gold(Motion.ring_closed(p))
				var up: float = Motion.work(p, Motion.STRIKE, delta, 0.9)
				_hammer(p, up > 0.0, _hit_point(c, "tip"))
				if up > 0.0:
					var before: float = c["drive"]
					c["drive"] = maxf(0.0, before - up)
					WedgeClamp.pose(c)
					if floor(before * 4.0) != floor(float(c["drive"]) * 4.0):
						game.sfx.hit("tink")
						game.haptic(p, "25")
						p.bounce()
			elif float(c.get("crack", 0.0)) < 1.0:
				# Smack the halves to break the grout that's set in the joint
				Motion.ask(p, Motion.STRIKE, 1)
				p.cue("action", "smack the clamp: break the grout" + Motion.how(p, Motion.STRIKE), float(c.get("crack", 0.0)), true)
				if not p.bot:
					p.gold(Motion.ring_closed(p))
				var cr: float = Motion.work(p, Motion.STRIKE, delta, 0.8)
				_hammer(p, cr > 0.0, _hit_point(c, "b"))
				if cr > 0.0:
					var was_c: float = c.get("crack", 0.0)
					c["crack"] = minf(1.0, was_c + cr)
					if floor(was_c * 3.0) != floor(float(c["crack"]) * 3.0):
						game.sfx.hit("tink")
						game.haptic(p, "25")
						chunks.position = c["pos"]
						chunks.restart()
						chunks.emitting = true
						p.bounce()
			else:
				# Wedge free, grout broken: the halves come apart by hand
				fix_prog = minf(1.0, fix_prog + delta / 0.35)
				p.pose_arms(Vector3(-1.7, 0, -0.4), Vector3(-1.7, 0, 0.4))
				_set_open(c, fix_prog)
				if fix_prog >= 1.0:
					c["crack"] = 0.0
					game.sfx.hit("clank")
					p.bounce()
					game.score.award(p, 5, "Line repairs", c["pos"] + Vector3(0, 0.8, 0))
					game.haptic(p, "60")
					if job_kind == "clamp":
						# The old clamp comes off into the line hand's pouch
						c["present"] = false
						(c["node"] as Node3D).visible = false
						(c["crust"] as Node3D).visible = true
						_fly_clamp(c["pos"], p)
					grout_spray.position = c["pos"]
					grout_spray.amount = 120
					grout_spray.restart()
					grout_spray.emitting = true
					_advance()
		"close":
			# Halves shut round the gasket by hand, the wedge dropped in the lugs,
			# then hammered DOWN till the gap between the halves is closed up.
			# (Blows past home do nothing: the job pays once, when it's tight.)
			var bolts: bool = c.get("bolted", false)
			if float(c["open"]) > 0.0:
				p.cue("action", "halves shut, bolts in" if bolts else "halves shut, wedge in", 1.0 - float(c["open"]))
				c["drive"] = 0.0
				c["seat"] = 0.0
				_set_open(c, maxf(0.0, float(c["open"]) - delta / 0.35))
				p.pose_arms(Vector3(-1.7, 0, -0.4), Vector3(-1.7, 0, 0.4))
			elif float(c.get("seat", 1.0)) < 1.0:
				# Hammer both halves down tight onto the pipe's collars before the wedge
				# (or the bolts) go in: they sit proud and crooked till they're seated
				Motion.ask(p, Motion.STRIKE, 1)
				var side := "this half" if float(c["seat"]) < 0.5 else "the other half"
				p.cue("action", "hammer %s down tight" % side + Motion.how(p, Motion.STRIKE), float(c["seat"]), true)
				if not p.bot:
					p.gold(Motion.ring_closed(p))
				var st: float = Motion.work(p, Motion.STRIKE, delta, 1.0)
				_hammer(p, st > 0.0, _hit_point(c, "a" if float(c["seat"]) < 0.5 else "b"))
				if st > 0.0:
					var was_s: float = c["seat"]
					c["seat"] = minf(1.0, was_s + st)
					WedgeClamp.pose(c)
					if floor(was_s * 4.0) != floor(float(c["seat"]) * 4.0):
						game.sfx.hit("tink")
						game.haptic(p, "25")
						p.bounce()
			elif bolts:
				# The mast's 2-bolt clamp: do both nuts up (TWIST clockwise)
				Motion.ask(p, Motion.TWIST, 1)
				p.cue("action", "do up the 2 bolts" + Motion.how(p, Motion.TWIST), float(c["drive"]), true)
				var tight: float = Motion.work(p, Motion.TWIST, delta, 1.1)
				if tight > 0.0:
					c["drive"] = minf(1.0, float(c["drive"]) + tight)
					WedgeClamp.pose(c)
					p.pose_arms(Vector3(-1.6, 0, -0.2), Vector3(-1.6 + 0.4 * sin(_knock_phase * 9.0), 0, 0.3))
					if float(c["drive"]) >= 1.0:
						game.sfx.hit("clank")
						game.score.award(p, 5, "Line repairs", c["pos"] + Vector3(0, 0.8, 0))
						game.haptic(p, "60")
						_advance()
			else:
				Motion.ask(p, Motion.STRIKE, 1)
				var gap_mm := int(round((1.0 - float(c["drive"])) * 12.0))
				p.cue("action", "drive the wedge home · gap %d mm" % gap_mm + Motion.how(p, Motion.STRIKE), float(c["drive"]), true)
				if not p.bot:
					p.gold(Motion.ring_closed(p))
				var down: float = Motion.work(p, Motion.STRIKE, delta, 1.1)
				_hammer(p, down > 0.0, _hit_point(c, "head"))
				if down > 0.0:
					var was: float = c["drive"]
					c["drive"] = minf(1.0, was + down)
					WedgeClamp.pose(c)
					if floor(was * 4.0) != floor(float(c["drive"]) * 4.0):
						game.sfx.hit("tink")
						game.haptic(p, "25")
						p.bounce()
					if float(c["drive"]) >= 1.0:
						game.sfx.hit("clank")
						game.score.award(p, 5, "Line repairs", c["pos"] + Vector3(0, 0.8, 0))
						game.haptic(p, "60")
						_advance()
		"clean":
			Motion.ask(p, Motion.STRIKE)
			p.cue("action", "knock grout" + Motion.how(p, Motion.STRIKE), 1.0 - float(c["crust_amt"]), true)
			if not p.bot:
				p.gold(Motion.ring_closed(p))
			var blow: float = Motion.hit(p)
			_hammer(p, blow > 0.0, c["pos"])
			if blow > 0.0:
				c["crust_amt"] = maxf(0.0, c["crust_amt"] - 0.25 * blow)
				var cr: Node3D = c["crust"]
				cr.scale = Vector3(1.0, maxf(0.05, c["crust_amt"]), 1.0)
				cr.position = c["pos"]
				chunks.position = c["pos"]
				chunks.restart()
				chunks.emitting = true
				game.sfx.hit("tink")
				game.haptic(p, "25")
				p.bounce()
				if c["crust_amt"] <= 0.0:
					game.score.award(p, 5, "Line repairs", c["pos"] + Vector3(0, 0.8, 0))
					cr.visible = false
					_advance()
		"kit":
			if p.held_kind != "clamp":
				p.cue("!", "need clamp kit", -1.0, true)
				p.say("waiting on a clamp…" if part_coming("clamp", p) else "spares bin ↓")
			else:
				# (round the joint and pinch it shut: Motion PINCH, two thumbs or L2 + R2;
				# let go part way and it springs open again. Or a press of A)
				var pk := Motion.pinch(p) if not p.bot_hands() else 0.0
				p.cue("action", Motion.prompt(p, "fit clamp"), pk if pk > 0.0 else -1.0)
				c["fit_k"] = pk / 0.95
				if p.action_pressed() or float(c["fit_k"]) >= 1.0:
					# (pinched shut, it goes on closed: the next step is hammering the halves down)
					var pinched := float(c["fit_k"]) >= 1.0
					c["fit_k"] = 0.0
					var it: Node3D = p.release_item()
					it.queue_free()
					# Fresh clamp and gasket go on, open, ready to close
					var old: Node3D = c["node"]
					var fresh := _make_clamp(true, bool(c.get("bolted", false)))
					for key in ["node", "ha", "hb", "pin", "crust", "gasket", "mat", "wedge", "mush", "worn", "drive", "bolted", "nuts"]:
						c[key] = fresh[key]
					old.queue_free()
					(c["node"] as Node3D).position = c["pos"]
					if kit == "truck":
						(c["node"] as Node3D).rotation.z = PI * 0.5
					else:
						(c["node"] as Node3D).rotation.y = RISER_CLAMP_YAW
					add_child(c["node"])
					(c["gasket"] as Node3D).visible = true
					c["present"] = true
					c["pinned"] = false
					c["crust_amt"] = 1.0
					c["drive"] = 0.0
					c["seat"] = 0.0
					_set_open(c, 0.0 if pinched else 1.0)
					game.sfx.hit("clank")
					game.haptic(p, "50,30,50")
					game.score.award(p, 10, "Line repairs", c["pos"] + Vector3(0, 0.8, 0))
					p.bounce()
					_advance()
		"lower":
			# Down on its rope, hand over hand (Motion HAUL), or hold A
			p.cue("action", Motion.prompt(p, "lower old pipe"), fix_prog)
			var lw: float = Motion.work(p, Motion.HAUL, delta, 0.8)
			if lw > 0.0:
				fix_prog = minf(1.0, fix_prog + lw)
				p.pose_arms(Vector3(-2.0, 0, -0.3), Vector3(-2.0, 0, 0.3))
				if fix_prog >= 1.0:
					var sec: Dictionary = sections[block_s]
					(sec["node"] as Node3D).visible = false
					var old := make_item("pipe")
					var plug := F.cylinder(0.14, 0.4, F.color_mat(Color("8f949b")), Vector3(1.35, 0, 0), 8)
					plug.rotation.z = PI * 0.5
					old.add_child(plug)
					old.rotation.z = PI * 0.5
					add_child(old)
					var mid: Vector3 = (sec["a"] + sec["b"]) * 0.5
					old.position = mid
					_lowering = {"node": old, "t": 0.0, "from": mid}
					game.sfx.hit("clank")
					game.score.award(p, 10, "Line repairs", mid)
					p.bounce()
					_advance()
		"pipe":
			if p.held_kind != "pipe":
				p.cue("!", "need new pipe", -1.0, true)
				p.say("waiting on a pipe…" if part_coming("pipe", p) else "pipe rack ↓")
			else:
				p.cue("action", Motion.prompt(p, "fit pipe"))
				c["fit_k"] = float(c.get("fit_k", 0.0)) + (delta / FIT_T if not p.bot_hands() and Motion.held(p, Motion.PUSH) and not p.action_held() else 0.0)
				if p.action_pressed() or float(c["fit_k"]) >= 1.0:
					c["fit_k"] = 0.0
					var it2: Node3D = p.release_item()
					it2.queue_free()
					(sections[block_s]["node"] as Node3D).visible = true
					game.sfx.hit("clank")
					game.haptic(p, "50,30,50")
					game.score.award(p, 15, "Line repairs", c["pos"] + Vector3(0, 0.8, 0))
					p.bounce()
					_advance()
		"pin":
			# The safety pin through the hole in the wedge's narrow end (Motion
			# CLIP: slide it through, flick it over; holding A or X still does it
			# at the old pace). B skips it to get the line back sooner: that
			# clamp's the next to let go, and it's a safety mark on the report.
			var pin: Node3D = c["pin"]
			Motion.ask(p, Motion.CLIP)
			var cm: Dictionary = Motion.clip(p)
			var thread: float = cm["thread"]
			if p.action_held() or p.alt_held():
				fix_prog = minf(1.0, fix_prog + delta / PIN_T)
			elif thread > 0.0:
				fix_prog = maxf(fix_prog, thread * 0.7)
				if cm["snap"]:
					fix_prog = 1.0
			else:
				fix_prog = maxf(0.0, fix_prog - delta)
			pin.visible = true
			pin.position.y = (1.0 - fix_prog) * 0.2
			var through: bool = thread >= 1.0 and fix_prog < 1.0
			var how := Motion.how(p, Motion.CLIP)
			p.cue("action", ("flick it over" if through else ("safety pin through the wedge" + ("" if how != "" else " (hold)"))) + how, fix_prog, true)
			p.gold(through and not p.bot)
			p.cue("leave", "skip the pin")
			if fix_prog >= 1.0:
				Motion.clip_reset(p)
				c["pinned"] = true
				pin.position.y = 0.0
				game.sfx.hit("tink")
				game.score.award(p, 10, "Safety pins in", c["pos"] + Vector3(0, 0.8, 0))
				p.bounce()
				(c["gasket"] as Node3D).visible = false
				_advance()
			elif p.leave_pressed():
				Motion.clip_reset(p)
				c["pinned"] = false
				pin.visible = false
				pin.position.y = 0.0
				stats["unpinned"] += 1
				game.pop("No safety pin!", c["pos"] + Vector3(0, 0.8, 0), Color("ff4d4d"))
				(c["gasket"] as Node3D).visible = false
				_advance()

	return true

## Someone's off at a chute with the slump tray (the rig stays shown: the
## tray's in their hands).
func _fetching() -> bool:
	var t = needs_check()
	return t != null and slump.step_of(t) == "fetch"

## The readout over a spotted truck's tail while it backs in: the gap to the
## stop line in big type, white, then amber as it creeps, then a flashing
## green STOP when the chute's over the hopper (and red past it). The stop
## line on the ground lights the same.
func _spot_show(t: Dictionary, su: float, in_band: bool, past: bool) -> void:
	var node: Node3D = t["node"]
	var gap := maxf(0.0, (SPOT_BAND.x - su) * SPOT_M)
	var flash := 0.5 + 0.5 * sin(game.phase_t * 18.0)
	var col := Color.WHITE
	if past:
		spot_label.text = "WHOA!"
		col = Color("ff4d4d")
	elif in_band:
		spot_label.text = "STOP!"
		col = Color("4dff88").lerp(Color.WHITE, flash * 0.5)
	elif su >= SPOT_SLOW:
		spot_label.text = "slow… %.1f m" % gap
		col = Color("ffc72c")
	else:
		spot_label.text = "back %.1f m" % gap
	spot_label.modulate = col
	spot_label.scale = Vector3.ONE * (1.25 + 0.1 * flash if in_band else 1.0)
	spot_label.global_position = node.global_transform * Vector3(-5.4, 3.6, 0)
	spot_label.visible = true
	_spot_shown = true
	var m = spot_marks.get(t.get("slot", "A"))
	if m != null:
		(m["mat"] as StandardMaterial3D).albedo_color = col if (in_band or past) else Color("ffc72c")

## The truck bay: wave the next truck back, check the docket, slump test,
## water or reject. With a truck already discharging, the next one backs in
## alongside and gets tested there, ready to go the moment the first is empty.
func _bay(p, delta: float) -> void:
	if not _fetching():
		slump_cone.visible = false
	# Spotting a truck back: hold A to wave it on, let go on the mark
	for tr in trucks:
		if tr.get("spotter") == p and tr["state"] in ["called", "approach"]:
			tr["spot_seen"] = game.phase_t   # (still here, waiting for it to come round)
		if tr["state"] == "back" and tr.get("spotter") == p:
			tr["spot_seen"] = game.phase_t
			# (beckoning it back, the hand pulled toward you again and again: Motion WAVE dir -1,
			# or hold A; stop on the mark)
			if not p.bot_hands():
				Motion.ask(p, Motion.WAVE, -1)
			tr["spot_hold"] = Motion.held(p, Motion.WAVE)
			var su: float = tr.get("su", 0.0)
			p.face((tr["node"] as Node3D).position)
			var in_band: bool = su >= SPOT_BAND.x and su <= SPOT_BAND.y
			var past: bool = su > SPOT_BAND.y
			p.cue("action", "LET GO: STOP IT!" if in_band else ("too far!" if past else ("beckon it back" + Motion.how(p, Motion.WAVE) if Motion.how(p, Motion.WAVE) != "" else "hold: beckon it back")), su / SPOT_BUMP, true, Vector2(SPOT_BAND.x, SPOT_BAND.y) / SPOT_BUMP, past)
			p.big()
			if not p.bot:
				_spot_show(tr, su, in_band, past)
				if in_band and not bool(tr.get("spot_rang", false)):
					tr["spot_rang"] = true
					game.sfx.hit("ding")
					game.haptic(p, "40")
			if tr["spot_hold"]:
				var w := sin(tr["t"] * 8.0)
				p.pose_arms(Vector3(-2.6 + 0.4 * w, 0, -0.3), Vector3(-2.6 - 0.4 * w, 0, 0.3))
			else:
				p.pose_arms(Vector3(-3.0, 0, -0.9), Vector3(-3.0, 0, 0.9))
			return
	var t = needs_check()
	if t == null:
		var old = too_old_queued()
		if old != null:
			# The next load's over 90 minutes: send it back from the queue
			p.face((old["node"] as Node3D).position)
			p.cue("leave", "too old: send it back", -1.0, true)
			p.gold(true)
			p.big()
			if p.leave_pressed() and p.held == null:
				turn_away(old, p)
				p.pose_arms(Vector3(-2.8, 0, -0.3), Vector3(-2.8, 0, 0.3))
				p.bounce()
		elif can_wave_in():
			# (an arm waved over and over, not a button: Motion WAVE on the phone's pad or the stick)
			Motion.ask(p, Motion.WAVE, -1)   # (beckon: come on in)
			p.cue("action", "wave truck in" + Motion.how(p, Motion.WAVE), _wave_k if _wave_k > 0.0 else -1.0, bay_truck == null or bay_truck["load"] < load_m3 * 0.6)
			# Gold: now's the time, so the next one's on before the hopper runs low
			p.gold(not p.bot and (bay_truck == null or bay_truck["load"] < load_m3 * 0.6))
			p.big()
			if not p.bot_hands() and Motion.held(p, Motion.WAVE) and not p.action_held():
				_wave_k = minf(1.0, _wave_k + get_process_delta_time() / 0.9)
			if p.action_pressed() or _wave_k >= 1.0:
				_wave_k = 0.0
				wave_in(p)
				p.pose_arms(Vector3(-2.8, 0, -0.3), Vector3(-2.8, 0, 0.3))
				p.bounce()
				game.score.award(p, 5, "Trucks waved in")
		elif bay_truck != null and bay_truck["state"] == "back":
			p.face((bay_truck["node"] as Node3D).position)
			p.pose_arms(Vector3(-2.6 + 0.4 * sin(bay_truck["t"] * 8.0), 0, -0.3), Vector3(-2.6 - 0.4 * sin(bay_truck["t"] * 8.0), 0, 0.3))
		elif bay_truck != null and bay_truck["state"] == "pour":
			pass   # (the truck's own label shows what's left)
		return
	p.face((t["node"] as Node3D).position)
	t["tester"] = p
	t["touched"] = game.phase_t
	if t.get("too_old", false):
		# Too old on the docket: the one thing to do is send it back
		p.cue("leave", "too old: send it back", -1.0, true)
		p.gold(true)
		p.big()
		if p.leave_pressed() and p.held == null:
			decide(p, t, "reject")
		return
	if t["state"] == "docket":
		# Not due a test: check the docket against the order (it's on the
		# truck). A pours it, B sends a wrong mix back.
		var ok: bool = right_call(t) == "use"
		# (the right one goes gold, whichever it is: sending a wrong mix
		# back is a good call, not an alarm)
		p.cue("action", "docket's right: pour it", -1.0, ok)
		p.gold(ok)
		p.big()
		p.extra_cue("leave", "wrong mix: send it back", not ok)
		p.gold(not ok)
		p.big()
		if p.action_pressed():
			decide(p, t, "use")
		elif p.leave_pressed() and p.held == null:
			decide(p, t, "reject")
		return
	if t.get("choice", false) and not t["checked"]:
		if p.bot_hands() or slump.step_of(t) != "sample" or t.has("trust_m3"):
			t.erase("choice")   # (a bot, or a test already under way: test it)
		else:
			# Test it, or skip the test and take the risk (shown, and it climbs
			# with every load skipped in a row)
			var pct := int(round(skip_risk() * 100.0))
			p.cue("action", "slump test it", -1.0, true)
			p.big()
			p.cue("slow", "skip test · %d%% risk" % pct, -1.0, false, Vector2(-1, -1), pct >= int(SKIP_RISK_MAX * 100.0))
			p.big()
			if not _skip_told:
				_skip_told = true
				game.hud.toast("Test it (A) or skip the test (Y). Every load you skip makes a bad one more likely.", 3.0)
			if p.slow_pressed():
				skip_test(p, t)
				p.bounce()
				return
			if not p.action_pressed():
				return
			t.erase("choice")
	if not t["checked"]:
		# The slump test, by hand, in its own close-up (slump.gd)
		t["state"] = "check"
		var done: bool = slump.work(p, t, delta)
		# A wave to the next driver doesn't stop the test (X): they back in
		# on the free side while you work
		if can_wave_in():
			var hungry: bool = bay_truck == null or bay_truck == t or float(bay_truck["load"]) < load_m3 * 0.85
			p.cue("alt", "wave the next truck in", -1.0, hungry)
			p.gold(not p.bot and hungry)
			if (p.alt_pressed() and not p.bot) or ((p.bot_hands()) and hungry):
				wave_in()
				game.score.award(p, 5, "Trucks waved in")
		if done:
			t["checked"] = true
			t["state"] = "bay"
			skips = 0
			game.score.award(p, 10, "Slump tests")
			# A bot just uses a good load; a person makes the call
			if p.bot and right_call(t) == "use":
				accept(t)
		return
	slump._show(t)
	if t["state"] != "bay":
		return
	# The call: A uses the load, X adds the water held back, B sends it back,
	# drawn big beside the truck hand. Your reading points the way: the right
	# call goes gold, whichever button it is (fading as you learn the job).
	# (Read the tape wrong and it points the wrong way: it goes on the
	# reading, not the truth.)
	var right := right_call(t)
	p.cue("action", "use it", -1.0, right == "use")
	p.gold(right == "use")
	p.big()
	p.cue("alt", "add water", -1.0, right == "water")
	p.gold(right == "water")
	p.big()
	p.extra_cue("leave", "send it back", right == "reject")
	p.gold(right == "reject")
	p.big()
	if p.action_pressed():
		decide(p, t, "use")
	elif p.alt_pressed():
		decide(p, t, "water")
	elif p.leave_pressed() and p.held == null:
		decide(p, t, "reject")

## Docket help (a setting): the right call on a docket glows, and the docket
## says what's wrong with a load. Always on in the tutorial.
func assist() -> bool:
	return game.tutorial or bool(Settings.value("docket_help"))

## What a good pump operator does with this load.
func right_call(t: Dictionary) -> String:
	# (on what was measured: read the tape wrong and the "right" call is wrong)
	if t.get("mix_wrong", "") != "":
		return "reject"
	if t["age"] > MAX_AGE:
		return "reject"
	var m: float = t.get("measured", t["slump"])
	if m > SPEC_SLUMP + SLUMP_TOL:
		return "reject"
	if m < SPEC_SLUMP - SLUMP_TOL:
		return "reject" if t.get("watered", false) else "water"
	return "use"

## The pump operator's call on a tested load, right or wrong. A wrong call
## plays out later: a weak patch in the slab, a blockage, or a short pour.
func decide(p, t: Dictionary, call: String) -> void:
	var v := _verdict(t)
	# (a person's right call is what fades their help; a wrong one brings it
	# back. Judged on what they measured, as the gold is.)
	if game.has_method("learned") and not (call == "water" and t.get("watered", false)):
		game.learned(p, call == right_call(t))
	var at: Vector3 = (t["node"] as Node3D).position + Vector3(0, 3.5, 0)
	p.bounce()
	match call:
		"use":
			accept(t)
		"reject":
			reject(t)
		"water":
			if t.get("watered", false):
				# The plant only held back so much, and it's all in
				game.pop("That's all the water they held back", at, Color("ff4d4d"))
				game.score.award(p, -5, "Water added past the docket")
				return
			match v:
				"stiff":
					# Within the docket's allowance: the driver adds it and mixes
					_set_truck(t, "water")
					game.score.award(p, 10, "Good loads in")
				"ok":
					# A good load watered down is a wet load now
					t["slump"] = randf_range(160.0, 180.0)
					game.pop("Too much water!", at, Color("ff4d4d"))
					game.score.award(p, -10, "Water added to a good load")
				"wet":
					t["slump"] = minf(230.0, float(t["slump"]) + 20.0)
					game.pop("Even wetter", at, Color("ff4d4d"))
					game.score.award(p, -10, "Water added to a wet load")
				"old":
					game.pop("Water won't save an old load", at, Color("ff4d4d"))
					game.score.award(p, -5, "Water added to an old load")
			game.sfx.hit("plop")

func _panel(p, delta: float) -> void:
	p.face(PUMP_POS)
	# Starting the pump, the slurry and the washout water come first
	if p.role == "pump" and game.ops.panel(p, delta):
		return
	if tripped and repair_pending():
		# Killed on a spike that something on the line set off: fix it first
		p.cue("action", "fix the line first", -1.0, false)
		p.say("%d bar" % int(pressure))
		return
	if tripped:
		# Killed on a spike: hold A to ease it back and start it again
		_restart_t = _restart_t + delta if p.action_held() else maxf(0.0, _restart_t - delta * 2.0)
		p.cue("action", "restart the pump", _restart_t / RESTART_HOLD, true)
		p.gold(not p.bot)
		p.say("%d bar" % int(pressure))
		if _restart_t >= RESTART_HOLD:
			restart(p)
		return
	if _chute_signal(p, delta):
		return
	var want_stroke: bool = live and idle_t > SET_TIME * 0.4 and not line_down()
	# (the pump op's own checks between the calls: pump_checks.gd; a line standing long comes first)
	if pump_checks != null and pump_checks.panel(p, delta, want_stroke and idle_t > SET_TIME * 0.6):
		return
	if want_stroke:
		# Nothing to drop the pressure for: A strokes the pump instead
		p.cue("action", "stroke", -1.0, true)
		p.gold(not p.bot and idle_t > SET_TIME * 0.6)
		if p.action_pressed():
			game.score.award(p, 5, "Strokes to keep the line moving")
			stroke()
			p.bounce()
		p.say("%d bar" % int(pressure))
		return
	p.say("%d bar" % int(pressure))

## A couple of strokes to keep the concrete in the line moving during a wait.
func stroke() -> void:
	if burst or (fix_i >= 0 and fix_step > 0):
		return
	if hopper < 0.1:
		game.hud.toast("Nothing in the hopper to stroke", 1.2)
		return
	hopper -= 0.1
	idle_t = 0.0
	game.sfx.hit("thunk")

# ------------------------------------------------------------------ NPC pump operator

func human_at_panel() -> bool:
	for p in game.players:
		var at: Vector3 = game.GROUND_STATIONS["panel"]["pos"]
		if p.zone == "ground" and Vector2(p.position.x - at.x, p.position.z - at.z).length() < 1.4:
			return true
	return false

func _update_npc(delta: float, in_pour: bool) -> void:
	# The pump operator is always crew now (a person or a bot)
	npc_op.visible = false
	if npc_op != null:
		return
	# The crew's pump operator runs the bay when no player is on the ground,
	# and always steps in to drop the pressure if nobody's at the panel
	var needs_reverse := fix_i >= 0 and _step_name() == "depress" and pressure > SAFE_BAR and not human_at_panel()
	var active := in_pour and (not human_on_ground() or needs_reverse)
	npc_op.visible = active
	if not active:
		return
	_npc_t -= delta
	var goal := Vector3(20.0, 0, 9.2)
	# Drop the pressure for a line hand who needs it
	if needs_reverse:
		goal = Vector3(19.0, 0, 8.8)
		if _npc_t <= 0.0:
			reversing = true
	elif bay_truck == null and _next_queued() != null:
		goal = Vector3(25.2, 0, 9.4)
		if _npc_t <= 0.0:
			wave_in()
			_npc_t = 1.4
	elif bay_truck != null and bay_truck["state"] in ["bay", "check", "docket"]:
		goal = Vector3(25.2, 0, 9.4)
		var t: Dictionary = bay_truck
		if _npc_t <= 0.0:
			if t["state"] == "docket":
				if right_call(t) == "use":
					accept(t)
				else:
					reject(t)
				_npc_t = 1.2
			elif not t["checked"]:
				t["checked"] = true
				_npc_t = 1.6
			else:
				match _verdict(t):
					"ok":
						accept(t)
					"stiff":
						_set_truck(t, "water")
					_:
						reject(t)
				_npc_t = 1.0
	elif bay_truck != null and bay_truck["state"] == "water" and bay_truck["t"] > 2.4:
		bay_truck["slump"] = randf_range(90.0, 110.0)
		if _verdict(bay_truck) == "ok":
			accept(bay_truck)
		else:
			reject(bay_truck)
	elif live and idle_t > SET_TIME * 0.55 and not line_down():
		goal = Vector3(19.0, 0, 8.8)
		if _npc_t <= 0.0:
			stroke()
			_npc_t = 2.0
	else:
		if _npc_t < -0.5:
			_npc_t = 0.0
	npc_op.position = npc_op.position.move_toward(goal, 4.0 * delta)
	var d := goal - npc_op.position
	if d.length() > 0.1:
		npc_op.rotation.y = atan2(d.x, d.z)

## Truck kit: the boom rides on the pump truck, which has a cab and four
## outriggers that have to go out onto pads before the boom unfolds (boom_truck.gd).
func add_truck_boom_body() -> void:
	# (the pads and dunnage go down on the side facing the slab)
	var to_slab: Vector3 = game.SC - PUMP_POS
	BoomTruck.build(pump_unit, legs, 1.0 if to_slab.dot(SIDE) >= 0.0 else -1.0)
	set_outriggers([0.0, 0.0, 0.0, 0.0])

var _leg_was: Array = []
func set_outriggers(v: Array) -> void:
	_leg_was.resize(legs.size())
	for i in legs.size():
		var u := clampf(v[i], 0.0, 1.0)
		BoomTruck.pose_leg(legs[i], u)
		# (a pad dropped on its pink mark, then the foot coming down hard on it: a thump, dust off the
		# ground, and the truck takes its weight)
		var was = _leg_was[i]
		if was != null and game != null and game.impact != null:
			var foot := (legs[i].get_node("Foot") as Node3D).global_position
			foot.y = 0.02
			if float(was) < 0.55 and u >= 0.55:
				game.impact.dust(foot, 0.5)
			elif float(was) < 0.999 and u >= 0.999:
				game.impact.thud(foot, 0.45)
		_leg_was[i] = u


## What the HUD needs to show about the pump and trucks.
func hud_info() -> Dictionary:
	var q := 0
	var ages: Array = []
	for t in trucks:
		if t["state"] in ["queue", "arrive"]:
			q += 1
			ages.append(t["age"])
	var names := {"called": "pulling up", "approach": "pulling up", "back": "backing in", "bay": "needs a slump test", "check": "slump test, feeding", "water": "adding water", "pour": "discharging", "leave_wait": "pulling out", "leave": "pulling out", "ready": "tested, ready"}
	var bay := ""
	if bay_truck != null:
		bay = names.get(bay_truck["state"], "")
		if bay_truck["state"] == "bay" and bay_truck["checked"]:
			bay = "waiting on a call"
	var stand := ""
	if staged != null:
		stand = names.get(staged["state"], "")
		if staged["state"] == "bay" and staged["checked"]:
			stand = "waiting on a call"
	return {"hopper": hopper / HOPPER_CAP, "startup": game.ops != null and not game.ops.primed, "high": speed_high, "queue": q, "bay": bay, "standby": stand, "next": maxf(0.0, _arrive_t), "ages": ages}

## The gauge close-up wants to be on screen: just before a spike, through it,
## and a moment after (to see the needle drop).
func gauge_popup() -> bool:
	return spike_warn or spike_on or _kill_show_t > 0.0

## Where the gauge close-up camera looks, and from where.
func gauge_target() -> Vector3:
	return gauge_face.global_position

func gauge_eye() -> Vector3:
	return gauge_face.global_position + gauge_face.global_transform.basis * Vector3(0.15, 0.25, 1.9)
