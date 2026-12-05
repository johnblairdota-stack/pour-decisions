## Spire's set-up day (mast_erect.gd, "install day") when the boom kit is the Schwing SPB 35: the
## octagonal mast arrives in 6 m lengths and goes in through the slab openings on the crane.
## From Schwing's papers (see schwing_mast.gd): each joint is 16 M36 x 360 grade 10.9 bolts (M27 Allen
## key and a 36 mm socket); three floor frames, four parts each, bolted round the 1045 mm openings
## first; the mast lowered in through them; 2 supporting pins through it on the bottom frame; 8 wedges
## in the top frame and 8 in the bottom one, never the middle; the work platform (543 kg) bolted round
## its top; the boom top part on, the boom on its 4-pin quick-disconnect, and the test.
## Schwing's torque figure for the joint bolts is only in the manual's assembly table: the job says
## "torque", not a number. The order (joint, frames, lower, pins, wedges, platform) is the manual's
## slab-supported set-up as we read it.

## Who does what (the phone's job card), as mast_erect.JOBS_PEN is for the Putzmeister.
const JOBS := {
	"boom": "tests the boom on the remote: unfold, swing, emergency stop",
	"pump": "bolts the lengths together on the roof, 16 M36s a joint, nipped then torqued across the joint; the platform, the top part's 4 pins and the boom's 4, harnessed",
	"poker": "bolts the floor frames round the openings, radios the mast down to its mark, drives the 2 supporting pins and the 8 wedges top and bottom",
	"hose": "fits the split couplings on the pipe over each joint, then the bend and the power lead",
	"line": "slings each load for the crane: the lengths, the mast by its lifting eyes, the platform, the top part, the boom",
	"screed": "radios the crane to hold the weight at each joint, and the platform, the top part and the boom down onto their seats"}

const STAGES := ["JOIN ON ROOF", "FLOOR FRAMES", "LOWER IN", "PINS + WEDGES", "PLATFORM", "TOP PART", "BOOM ON", "PLUG IN", "TEST"]

## The day's steps, for erect day `e` (its _start_pen() has laid the lengths out end to end on the roof).
static func build_steps(e, length: float) -> void:
	e.steps = []
	var m: Vector3 = e._m()
	var top: float = e.col_foot + length
	var open_at: Vector3 = e._on_deck(m + Vector3(1.5, 0, 1.3))
	var nj: int = e._joint_at.size()
	# 1. bolted together lying on the roof: 16 bolts, every one in and nipped, then torqued across the joint
	for j in nj:
		var at: Vector3 = e._joint_at[j]
		var spot: Vector3 = e._on_deck(Vector3(at.x + e.GAP * 0.5, e.foot, at.z + 1.0))
		e.steps.append(e._job("strop_joint%d" % j, 0, "line", "sling the next length", 2, 0.6, "Joint %d of %d: sling the next length" % [j + 1, nj], spot + Vector3(1.6, 0, 0)))
		e.steps.append(e._job("hold_joint%d" % j, 0, "screed", "hold: radio the crane to take the weight", 1, 2.4, "Dogger: crane holds the weight at the joint", e._on_deck(Vector3(at.x - 1.2, e.foot, at.z + 2.2))))
		e.steps.append(e._job("pin_joint%d" % j, 0, "pump", "M36 bolt in, nut nipped up", 16, 0.25, "Joint %d of %d: 16 M36 bolts in, nipped up" % [j + 1, nj], spot))
		e.steps.append(e._job("torque_joint%d" % j, 0, "pump", "torque a bolt, across the joint", 16, 0.3, "Torque all 16, across the joint like wheel nuts", spot))
		e.steps.append(e._side(e._job("pipe_joint%d" % j, 0, "hose", "split coupling on the pipe joint", 1, 1.0, "Split coupling on the pipe over the joint", spot + Vector3(0.9, 0, 0)), "torque_joint%d" % j))
	# 2. the floor frames round the openings, before the mast goes through them
	e.steps.append(e._job("frames", 1, "poker", "bolt a floor frame round its opening", 3, 1.0, "3 floor frames bolted round the openings, 4 parts each", open_at))
	# 3. stood up and lowered in through the frames
	var seat := Vector3(m.x, top, m.z)
	var drop: float = (e.foot - e.col_foot) + 1.0
	e.steps.append(e._job("sling_col", 2, "line", "shackle its two lifting eyes", 2, 0.6, "Sling the mast by its lifting eyes", e._on_deck(e._col_lie.position + Vector3(-0.9, -e.LIE_Y, 0.6))))
	e.steps.append({"id": "fly_col", "kind": "fly", "stage": 2, "load": e._col_lie, "seat": seat, "hover": drop, "say": "Crane stands the mast up over the opening"})
	e.steps.append({"id": "land_col", "kind": "land", "stage": 2, "role": "poker", "zone": e.zn, "at": open_at, "verb": "hold: radio it down to the mark", "n": 1, "t": 5.0, "load": e._col_lie, "seat": seat, "hover": drop,
		"say": "At the opening: radio it down through the frames to the mark"})
	# 4. the supporting pins, and the wedges top and bottom (never the middle frame)
	e.steps.append(e._job("legs", 3, "poker", "drive a supporting pin", 2, 0.7, "Bottom frame: 2 supporting pins through the mast", null, e.col_foot + 0.2))
	e.steps.append(e._job("wedge_low", 3, "poker", "drive a bottom frame wedge", 8, 0.3, "Bottom frame: 8 wedges", null, e.col_foot + 0.2))
	e.steps.append(e._job("wedge_top", 3, "poker", "drive a top frame wedge", 8, 0.3, "Top frame: 8 wedges, none in the middle one", open_at))
	e.steps.append(e._job("unsling_col", 3, "pump", "let the hook go", 2, 0.6, "Up the ladder: hook off the lifting eyes", null, top - 1.13))
	# 5. the work platform
	var plat_seat := Vector3(m.x, top - 1.15, m.z)
	e.steps.append(e._job("sling_nest", 4, "line", "sling the work platform", 4, 0.5, "Sling the work platform", e._on_deck(e._nest_part.position + Vector3(0, 0, 1.6))))
	e.steps.append({"id": "fly_nest", "kind": "fly", "stage": 4, "load": e._nest_part, "seat": plat_seat, "say": "Crane lifts the work platform"})
	e.steps.append({"id": "land_nest", "kind": "land", "stage": 4, "role": "screed", "zone": e.zn, "at": e._dog_spot(), "verb": "hold: radio it down", "n": 1, "t": 2.2, "load": e._nest_part, "seat": plat_seat, "say": "Radio it down round the mast's top"})
	e.steps.append(e._job("nest", 4, "pump", "harness on, bolt the platform to its brackets", 4, 0.6, "Harness on: platform bolted to the mast's brackets", null, top - 1.13))
	# 6-9. the top part, the boom, plugging in, the test: as the Putzmeister's, the adaptor being the
	# boom top part
	e._steps_top(5, m, top)
	for s in e.steps:
		for k in ["say", "verb"]:
			if s.has(k):
				s[k] = String(s[k]).replace("the adaptor", "the boom top part").replace("adaptor", "top part")
	e._stage_names = STAGES.duplicate()
