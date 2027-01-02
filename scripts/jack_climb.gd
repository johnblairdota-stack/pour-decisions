## Spire's climb day by HYDRAULIC JACKING instead of the tower crane (picked on Spire's card with the
## boom kit, or `--climb=jack`). The boom stays on top, folded; the mast climbs itself, 480 mm a stroke,
## off the bottom floor, and a pipe goes in under it every pipe length as on the crane day
## (mast_climb.gd runs the day and pipe_install.gd the pipes; this file is the jacking's steps, words and
## the cylinders you see).
##
## Schwing SPB (operating manual 02/2014, "climbing with the hydraulic climbing device"): the lifting
## arms pinned to TWO climbing cylinders standing on the lowest floor frame, their lifting pins in the
## climbing rails' holes; extend fully; the supporting pins in through the mast both sides above the
## frame, with the safety latch; lower it onto them; retract fully; the lifting pins to the next hole;
## again. About 480 mm a stroke. The power pack drives it.
## Putzmeister RS 850 (spec sheet CP 4524-1 US, PB-RS-850): ONE climbing rail on the climbing column, a
## chain hoist pulls the climbing cylinder up it; the upper carriage's catch grips the rail; the cylinder
## lifts the whole system; the pivoting pawl holds it while the cylinder retracts; again; the column
## sits on its extending feet after. Its stroke isn't published: Schwing's 480 mm is used (an estimate).
##
## Who does what (nobody idles while the mast's going up):
##   pump    the cylinder valve, on the ladder at the bottom frame: hold to extend, hold to retract; and
##           as the mast's foot climbs past the cylinders' reach, the gear's carried up to the next floor
##           frame (the manual's "move the climbing gear up", every floor or so of a 3-floor climb)
##   poker   the lifting pins (the upper catch), into the rail's next hole every stroke
##   line    the supporting pins (the pawl): out before it lifts, in before it comes down; then, at
##           each pipe, they call the mast down onto it as on the crane day
##   screed  the power pack on the deck: on at the start, off at the end
##   hose    the wedges, the feet and the pipes, as on the crane day
##   boom    folds the boom first and does the mobilisation check last
const F := preload("res://scripts/factory.gd")
const SchwingSteel := preload("res://scripts/schwing_steel.gd")

const STROKE := 0.48        # m a stroke (Schwing brochure: 19 in)
const CYCLE := ["grip", "pins_out", "extend", "fit_pipe", "pins_in", "retract", "jacks_up"]
const REACH := 0.9          # m: once the mast's foot is this far above the frame the cylinders stand on,
                            # its rails' lowest holes are out of their reach: the gear goes up a floor

## The day's steps in order, for each kit (mast_climb.gd's STEP_ORDER on a jacking day).
static func order(schwing: bool) -> Array:
	if schwing:
		return ["park", "power_on", "rig_jacks", "wedges_out", "low_wedges_out"] + CYCLE + ["frames", "wedges_in", "low_wedges_in", "unrig_jacks", "power_off", "check"]
	return ["park", "power_on", "rig_jacks", "wedges_out", "feet_in"] + CYCLE + ["feet_out", "wedges_in", "unrig_jacks", "power_off", "check"]

## What each job does on a jacking day (the phone's job card).
const JOB := {
	"boom": "on the remote: folds the boom before it climbs, and unfolds it for the check at the end",
	"pump": "at the bottom floor frame: rigs the climbing cylinders, then the valve, extend and retract, a stroke at a time",
	"poker": "at the climbing rail: the lifting pins into the next hole every stroke",
	"hose": "down the ladder in the openings: wedges, feet or floor frames, and each pipe under the mast",
	"line": "at the bottom floor frame: the supporting pins (or pawl) out and in every stroke, and calls the mast down onto each pipe",
	"screed": "on the deck: the power pack on and off"}

const ROLE := {"power_on": "screed", "rig_jacks": "pump", "grip": "poker", "pins_out": "line", "extend": "pump", "pins_in": "line",
	"retract": "pump", "jacks_up": "pump", "unrig_jacks": "pump", "power_off": "screed"}
const STAGES := ["FOLD + POWER", "RIG THE JACKS", "WEDGES OUT", "JACK + PIPES", "WEDGES IN", "UNRIG", "CHECK"]
const STAGE_OF := {"park": 0, "power_on": 0, "rig_jacks": 1, "wedges_out": 2, "low_wedges_out": 2, "feet_in": 2,
	"grip": 3, "pins_out": 3, "extend": 3, "fit_pipe": 3, "pins_in": 3, "retract": 3, "jacks_up": 3,
	"frames": 4, "feet_out": 4, "wedges_in": 4, "low_wedges_in": 4, "unrig_jacks": 5, "power_off": 5, "check": 6}

## The HUD's line for each step, per kit.
static func say(schwing: bool) -> Dictionary:
	var hold := "supporting pins" if schwing else "pawl"
	return {
		"power_on": "start the power pack", "power_off": "power pack off",
		"rig_jacks": ("pin the lifting arms to the 2 climbing cylinders" if schwing else "chain hoist the climbing cylinder up its rail"),
		"grip": ("lifting pins into the rails' next holes" if schwing else "upper catch into the rail"),
		"pins_out": "%s out: it's on the cylinder%s" % [hold, "s" if schwing else ""],
		"extend": "extend: the mast climbs %d mm" % int(STROKE * 1000.0),
		"pins_in": "%s in%s" % [hold, ", safety latch on" if schwing else ""],
		"retract": "retract: it sits on the %s" % hold,
		"jacks_up": "the climbing gear up to the next floor frame",
		"unrig_jacks": ("unpin the lifting arms" if schwing else "cylinder down off the rail"),
		"feet_in": "feet in off the pads", "feet_out": "feet out onto the pads"}

## The phone's words for each step, per kit (over climb_phone.SPIRE_SAY).
static func phone(schwing: bool) -> Dictionary:
	var hold := "the 2 supporting pins" if schwing else "the pawl"
	return {
		"power_on": "On the deck at the power pack. Hold A: start it",
		"power_off": "Mast's up. At the power pack, hold A: shut it down",
		"rig_jacks": ("Down to the bottom floor frame. Hold A: pin each lifting arm to its climbing cylinder" if schwing else "Down to the climbing rail. Hold A: chain hoist the climbing cylinder up the rail"),
		"grip": ("At the climbing rails. Hold A: lifting pins into the next holes" if schwing else "At the rail. Hold A: upper catch into the rail"),
		"pins_out": "At the bottom frame. Hold A: %s out" % hold,
		"extend": "At the valve. Hold A: extend the cylinder%s, the mast climbs" % ("s" if schwing else ""),
		"pins_in": "Hold A: %s in%s" % [hold, ", safety latch on" if schwing else ""],
		"retract": "At the valve. Hold A: retract, it sits down on %s" % hold,
		"jacks_up": "The mast's foot is past the cylinders' reach. Hold A: carry the gear up to the next floor frame",
		"unrig_jacks": ("Hold A: unpin the lifting arms off the cylinders" if schwing else "Hold A: let the cylinder down off the rail"),
		"fit_pipe": "On the slab where the pipes lie: pick one up, hold A to stand it in under the line, then circle the stick: 2 clamp bolts and the bracket"}

## The toast as a step starts (the stroke steps only say so on the first stroke of the day).
static func toast(schwing: bool) -> Dictionary:
	var hold := "Supporting pins" if schwing else "Pawl"
	return {
		"power_on": "Power pack on", "power_off": "Power pack off",
		"rig_jacks": ("Pin the lifting arms to the climbing cylinders" if schwing else "Climbing cylinder up its rail on the chain hoist"),
		"grip": ("Lifting pins into the rails" if schwing else "Upper catch into the rail"),
		"pins_out": "%s out" % hold, "extend": "Extend: a stroke up", "pins_in": "%s in" % hold, "retract": "Retract: down onto the %s" % hold.to_lower(),
		"jacks_up": "The climbing gear goes up a floor",
		"unrig_jacks": ("Lifting arms off" if schwing else "Cylinder down"), "fit_pipe": "Pipe in under the mast"}

## The job for a jacking step (empty: the crane day's own). `d` is the mast climb day.
static func job(d, step: String) -> Dictionary:
	var g = d.game
	var foot: float = d.jack_base
	var sw: bool = d.schwing
	match step:
		"power_on", "power_off":
			return {"role": "screed", "zone": "deck", "at": d.power_spot(), "verb": "start the power pack" if step == "power_on" else "shut the power pack down", "n": 1, "t": 1.0}
		"rig_jacks":
			return {"role": "pump", "zone": "ladder", "y": foot + 0.6, "verb": "pin a lifting arm to its cylinder" if sw else "hoist the cylinder up the rail", "n": 2 if sw else 1, "t": 0.8 if sw else 1.6}
		"unrig_jacks":
			return {"role": "pump", "zone": "ladder", "y": d.foot1 + 0.6, "verb": "unpin a lifting arm" if sw else "let the cylinder down", "n": 2 if sw else 1, "t": 0.6 if sw else 1.2}
		"grip":
			return {"role": "poker", "zone": "ladder", "y": foot + 1.2, "verb": "lifting pin into the next hole" if sw else "upper catch into the rail", "n": 2 if sw else 1, "t": 0.3}
		"pins_out":
			return {"role": "line", "zone": "ladder", "y": foot + 0.4, "verb": "pull a supporting pin" if sw else "pawl out", "n": 2 if sw else 1, "t": 0.3}
		"pins_in":
			return {"role": "line", "zone": "ladder", "y": foot + 0.4, "verb": "drive a supporting pin" if sw else "pawl in", "n": 2 if sw else 1, "t": 0.3}
		"extend":
			return {"role": "pump", "zone": "ladder", "y": foot + 0.6, "verb": "hold: extend", "n": 1, "t": d.jack_span / 0.32}
		"retract":
			return {"role": "pump", "zone": "ladder", "y": foot + 0.6, "verb": "hold: retract", "n": 1, "t": 1.0}
		"jacks_up":
			return {"role": "pump", "zone": "ladder", "y": foot + float(g.FH) + 0.6, "verb": "carry a cylinder up a floor" if sw else "carry the cylinder up a floor", "n": 2 if sw else 1, "t": 1.2}
	return {}

## A jacking day's next step after `d.step` (true: it's gone on), for the steps where it differs from
## the crane day's. `d` is the mast climb day.
static func next(d) -> bool:
	var schwing: bool = d.schwing
	match d.step:
		"park": d._go("power_on")
		"power_on": d._go("rig_jacks")
		"rig_jacks": d._go("wedges_out")
		"wedges_out":
			if schwing:
				d._go("low_wedges_out")
			else:
				d.wedged = false
				d._place_column()
				d._go("feet_in")
		"low_wedges_out", "feet_in":
			d.wedged = false
			if d.step == "feet_in":
				d.feet = false
			d._place_column()
			d._go("grip")
		"grip": d._go("pins_out")
		"pins_out":
			d.feet = false
			d._place_column()
			d._go("extend")
		"extend":
			d.lifted = d._ext0 + d.jack_span
			d._ext = d.jack_span
			d._place_column()
			d.strokes += 1
			d.game.sfx.hit("clank")
			if d.lifted >= d.lift_target() - 0.005:
				# (a pipe length and a touch up: the pipe goes in under it, and it's let down onto it)
				d.pi.begin()
				d._go("fit_pipe")
			else:
				d._go("pins_in")
		"pins_in":
			d.feet = true
			d._place_column()
			d._go("retract")
		"retract":
			d._ext = 0.0
			if d.lift_i < d.PIPES and d.foot0 + d.lifted > d.jack_base + REACH:
				d._go("jacks_up")
			elif d.lift_i >= d.PIPES:
				d.lifted = d.rise
				d._place_column()
				d._go("frames" if schwing else "feet_out")
			else:
				d._go("grip")
		"jacks_up":
			d.jack_base += float(d.game.FH)
			d._go("grip")
		"frames", "feet_out": d._go("wedges_in")
		"wedges_in":
			if schwing:
				d._go("low_wedges_in")
			else:
				d.wedged = true
				d._place_column()
				d._go("unrig_jacks")
		"low_wedges_in":
			d.wedged = true
			d._place_column()
			d._go("unrig_jacks")
		"unrig_jacks": d._go("power_off")
		"power_off":
			d.game.climb.park_stage = ""
			d._go("check")
		_:
			return false
	return true

## The cylinders (two for the Schwing, on the rails' flats; one for the Putzmeister, on its rail),
## standing on the bottom frame with their rods out `ext` m, and the lifting arm on top.
var root: Node3D
var _cyl: Array = []

func build(parent: Node3D, schwing: bool, half: float) -> void:
	root = Node3D.new()
	root.name = "Jacks"
	parent.add_child(root)
	var body := F.color_mat(Color("8f1730") if schwing else Color("2a6fd6"))   # (dark red on Schwing's photo)
	var rod := F.color_mat(Color("d9dde0"))
	var arm := F.color_mat(Color("ffc23d"))
	var sides: Array = [Vector3(0, 0, 1), Vector3(0, 0, -1)] if schwing else [Vector3(0, 0, 1)]
	for s in sides:
		var c := Node3D.new()
		c.position = s * (half + (0.24 if schwing else 0.2))
		var b := F.cylinder(0.1, 1.0, body, Vector3(0, 0.6, 0), 10)
		var r := F.cylinder(0.05, 1.0, rod, Vector3(0, 1.1, 0), 8)
		# (the Schwing's lifting arm: two slotted plates either side of the climbing rail)
		var a: Node3D = SchwingSteel.lifting_arm(-0.2) if schwing else F.box(Vector3(0.36, 0.14, 0.3), arm, Vector3(0, 1.6, -s.z * 0.08))
		if schwing:
			a.rotation.y = -PI * 0.5 * s.z
		c.add_child(b)
		c.add_child(r)
		c.add_child(a)
		root.add_child(c)
		_cyl.append([b, r, a])

## The close-up on the cylinders while they stroke: the rod going out or in and the mast riding on it
## are the whole climb, and from the main camera four strokes read as one still picture (clip review
## round 6, sp_climb_jack_stroke). {} when nothing is moving. game_camera.gd shows it as a pop-up.
static func view(mc) -> Dictionary:
	if mc.jacks == null or mc.jacks.root == null or not is_instance_valid(mc.jacks.root):
		return {}
	if not (mc.step in ["extend", "retract"]):
		return {}
	# (not till the rod moves: the step starts before the rigger works the valve, and the pop-up sat
	# on a still jack reading "0 mm" for seconds. Clip review round 8, sp_climb_jack_stroke)
	if float(mc.prog) <= 0.0:
		return {}
	var at: Vector3 = mc.jacks.root.global_position
	var ext: float = mc._ext
	var focus := at + Vector3(0, 1.2 + ext * 0.5, 0.3)
	var what := "EXTEND" if mc.step == "extend" else "RETRACT"
	return {"focus": focus, "eye": focus + Vector3(0.9, 0.35, 2.3),
			"label": "JACK %s · STROKE %d · %d OF %d mm" % [what, int(mc.strokes) + 1, int(round(ext * 1000.0)), int(round(float(mc.jack_span) * 1000.0))]}

## Where they stand (the bottom frame's top, world y) and how far out the rods are.
func pose(at: Vector3, ext: float) -> void:
	if root == null:
		return
	root.global_position = at
	for c in _cyl:
		var r: MeshInstance3D = c[1]
		var a: Node3D = c[2]
		var l := 0.3 + ext
		r.scale.y = l
		r.position.y = 1.0 + l * 0.5
		a.position.y = 1.0 + l + (0.07 if a is MeshInstance3D else 0.0)

func clear() -> void:
	if root != null and is_instance_valid(root):
		root.queue_free()
	root = null
	_cyl = []
