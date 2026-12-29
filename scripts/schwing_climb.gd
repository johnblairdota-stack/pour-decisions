## Spire's climb day on the crane (mast_climb.gd) when the boom kit is the Schwing SPB 35 on its
## octagonal mast (main.schwing_kit()). The crane lift is the same: boom off, top part off, hook on the
## two lifting eyes, up a pipe length at a time. What's different is how the mast is held in the slabs
## (Schwing SPB operating manual, 02/2014):
##   - three floor frames, each four parts bolted round the 1045 mm opening, with guide rollers on the
##     mast's flats;
##   - the mast's weight sits on two eccentric supporting pins through it, above the bottom frame;
##   - 8 wedges in the top frame and 8 in the bottom frame. NEVER in the middle one;
##   - once it's up, the frames are carried up and bolted round the new openings before the pins go back
##     in and the wedges are driven.
## The steps that differ from the Putzmeister's, and the words for them. Everything else in the day is
## mast_climb.gd's.

const ORDER := ["park", "harness", "boom_hook", "boom_pins", "boom_off", "adaptor_hook", "adaptor_pins", "adaptor_off", "hook_down", "shackle",
	"wedges_out", "low_wedges_out", "feet_in", "lift", "send_pipe", "fit_pipe", "frames", "feet_out", "wedges_in", "low_wedges_in",
	"unshackle", "adaptor_on", "adaptor_in", "boom_on", "harness2", "boom_in", "check"]

## The HUD's line for each step (merged over mast_climb.STEP_SAY).
const SAY := {
	"adaptor_hook": "crane takes the boom top part's weight", "adaptor_pins": "4 boom top part pins out", "adaptor_off": "crane lifts the boom top part off", "adaptor_on": "crane brings the boom top part back",
	"adaptor_in": "4 boom top part pins in", "shackle": "shackle lifting eyes 1 and 2",
	"wedges_out": "8 wedges out of the top floor frame", "low_wedges_out": "8 wedges out of the bottom floor frame",
	"feet_in": "2 supporting pins out", "frames": "floor frames up round the new openings",
	"feet_out": "2 supporting pins in: the mast sits on them", "wedges_in": "8 wedges into the top floor frame",
	"low_wedges_in": "8 wedges into the bottom floor frame (none in the middle one)"}
const ROLE := {"low_wedges_out": "hose", "frames": "hose", "low_wedges_in": "hose"}
const STAGES := ["BOOM OFF", "TOP PART OFF", "HOOK ON", "WEDGES + PINS OUT", "LIFT + PIPES", "FRAMES, PINS + WEDGES", "BOOM ON", "CHECK"]
const STAGE_OF := {"low_wedges_out": 3, "frames": 5, "low_wedges_in": 5}

## The toast as each step starts (merged over mast_climb._go's).
const TOAST := {
	"adaptor_pins": "Off the boom: boom top part pins out", "adaptor_off": "Top dogger: call the boom top part off",
	"adaptor_on": "Top dogger: boom top part back on", "adaptor_in": "Pin the boom top part", "shackle": "Shackle the lifting eyes",
	"wedges_out": "Top floor frame: wedges out", "low_wedges_out": "Bottom floor frame: wedges out",
	"feet_in": "Supporting pins out: the mast hangs on the hook", "frames": "Floor frames up: bolt them round the new openings",
	"feet_out": "Supporting pins in", "wedges_in": "Top floor frame: wedges in", "low_wedges_in": "Bottom floor frame: wedges in, none in the middle"}

## The phone's words for each step (over climb_phone.SPIRE_SAY).
const PHONE := {
	"adaptor_pins": "Boom's gone. Hold A: knock out the boom top part's 4 pins",
	"adaptor_in": "Top part's back on. Hold A: drive its 4 pins in",
	"shackle": "Up the ladder to the top of the mast. Hold A: shackle lifting eyes 1 and 2",
	"wedges_out": "Down the ladder to the top floor frame. Hold A: knock its 8 wedges out",
	"low_wedges_out": "Down to the bottom floor frame. Hold A: knock its 8 wedges out",
	"feet_in": "At the bottom frame. Hold A: pull the 2 supporting pins out of the mast",
	"frames": "Mast's up. Hold A: carry each floor frame up and bolt it round its new opening",
	"feet_out": "At the bottom frame. Hold A: drive the 2 supporting pins through the mast",
	"wedges_in": "Up to the top floor frame. Hold A: drive its 8 wedges",
	"low_wedges_in": "Down to the bottom frame. Hold A: drive its 8 wedges (none in the middle frame)",
	"unshackle": "Wedges are in. Up top again, hold A: shackles off",
	"adaptor_on": "Tap A: call the boom top part back on",
	"adaptor_off": "Tap A: call the crane to take the boom top part off"}

## What the opening rigger's job is on a Schwing climb day (the phone's job card).
const HOSE_JOB := "down the ladder in the openings: floor frame wedges and supporting pins, the frames up, and each pipe under the mast"

## The job for `step` where the Schwing's differs (empty: mast_climb.job()'s own). `d` is the mast climb day.
static func job(d, step: String) -> Dictionary:
	var g = d.game
	match step:
		"wedges_out":
			if g.spire_free(g.k - 1):
				return {}   # (its first climb: on the cross frame, the hold-down nuts)
			return {"role": "hose", "zone": "ladder", "y": d.wedge0, "verb": "knock out a top frame wedge", "n": 8, "t": 0.4}
		"low_wedges_out":
			return {"role": "hose", "zone": "ladder", "y": d.foot0 + 0.1, "verb": "knock out a bottom frame wedge", "n": 8, "t": 0.4}
		"feet_in":
			if g.spire_free(g.k - 1):
				return {"role": "hose", "zone": "ladder", "y": d.foot0 + 0.1, "verb": "unbolt the mast off the cross frame", "n": 1, "t": 1.4}
			return {"role": "hose", "zone": "ladder", "y": d.foot0 + 0.1, "verb": "pull a supporting pin", "n": 2, "t": 0.8}
		"frames":
			return {"role": "hose", "zone": "ladder", "y": d.wedge1, "verb": "bolt a floor frame round its opening", "n": 3, "t": 1.0}
		"feet_out":
			return {"role": "hose", "zone": "ladder", "y": d.foot1 + 0.1, "verb": "drive a supporting pin", "n": 2, "t": 0.8}
		"wedges_in":
			return {"role": "hose", "zone": "ladder", "y": d.wedge1, "verb": "drive a top frame wedge", "n": 8, "t": 0.4}
		"low_wedges_in":
			return {"role": "hose", "zone": "ladder", "y": d.foot1 + 0.1, "verb": "drive a bottom frame wedge", "n": 8, "t": 0.4}
		"shackle":
			var j: Dictionary = d.job_base()
			j["verb"] = "shackle the lifting eyes"
			return j
		"adaptor_pins":
			var j: Dictionary = d.job_base()
			j["verb"] = "knock out a top part pin"
			return j
		"adaptor_in":
			var j: Dictionary = d.job_base()
			j["verb"] = "pin the boom top part"
			return j
	return {}

## The step after `step` where the Schwing's day goes its own way ("" for mast_climb's own).
static func next(step: String, first: bool) -> String:
	match step:
		"wedges_out":
			return "feet_in" if first else "low_wedges_out"
		"low_wedges_out":
			return "feet_in"
		"frames":
			return "feet_out"
		"wedges_in":
			return "low_wedges_in"
		"low_wedges_in":
			return "unshackle"
	return ""
