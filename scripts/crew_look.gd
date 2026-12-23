extends RefCounted
## What a person on the crew looks like: their build, hair, beard, ink and
## what they've got on. The parts are all in crew.glb (tools/blender/crew.py),
## the tattoos on one sheet (tools/looks/ink.py). roster.gd says who has what.
##
## A look is a dictionary:
##   build   avg, lean, gym, belly or fem
##   wear    Look_* parts (each build has the ones it uses: LOOKS in crew.py): short, buzz, mullet, perm, ratstail, ponytail, bun,
##           stubble, beard, longbeard, moustache, horseshoe, wispy, sunnies, earmuffs
##   ink     {"sleeveL": drawing, ...}, drawings by name in INK
##   long    long pants (not on the gym or lean builds)
##   skin, hair, pants, boots   colours

const INK := ["sleeve", "sleeve2", "flora", "old", "ibis", "cross", "cocky", "bands"]
const BUILDS := ["avg", "lean", "gym", "belly", "fem"]
const LONG_OK := ["avg", "belly", "fem"]

## The rest of the site: trades, spotters, slingers. Everyone's someone.
const LOCALS := [
	{"skin": "e8b48a", "hair": "2b1d14", "build": "belly", "wear": ["short", "beard"], "ink": {"forearmL": "old"}},
	{"skin": "c98e62", "hair": "1a1512", "build": "gym", "wear": ["buzz", "stubble", "sunnies"], "ink": {"sleeveL": "sleeve", "calfR": "bands"}},
	{"skin": "e3ac88", "hair": "8a5a2e", "build": "avg", "wear": ["mullet", "moustache"], "ink": {"calfR": "ibis"}},
	{"skin": "8d5a3b", "hair": "161210", "build": "avg", "wear": ["buzz"], "long": true},
	{"skin": "e3ac88", "hair": "b98a4a", "build": "fem", "wear": ["ponytail", "sunnies"], "ink": {"sleeveL": "flora"}},
	{"skin": "d9a37a", "hair": "4a3122", "build": "lean", "wear": ["ratstail", "wispy", "earmuffs"], "ink": {"calfL": "cross"}},
	{"skin": "e9b795", "hair": "a34f24", "build": "gym", "wear": ["mullet", "horseshoe"], "ink": {"sleeveL": "sleeve2", "sleeveR": "cocky"}},
	{"skin": "e6b08c", "hair": "a9a49c", "build": "belly", "wear": ["short", "horseshoe", "sunnies"], "long": true, "ink": {"forearmR": "old"}},
	{"skin": "b07850", "hair": "1a1210", "build": "fem", "wear": ["bun"], "long": true},
]

static func local(i: int) -> Dictionary:
	return LOCALS[posmod(i, LOCALS.size())]

## Whether part `nm` is on for this look: 1 on, 0 off, -1 not a part of a look (a boot, the hat, the job's kit).
static func wants(nm: String, ch: Dictionary) -> int:
	var build := String(ch.get("build", "avg"))
	if not build in BUILDS:
		build = "avg"
	var long_pants: bool = ch.get("long", false) and build in LONG_OK
	if nm.begins_with("Look_"):
		# (hair and whiskers are fitted to each build: Look_gym_beard. The rest fits everyone)
		var on: Array = ch.get("wear", ["short"])
		return int(nm.trim_prefix("Look_%s_" % build) in on or nm.trim_prefix("Look_") in on)
	if nm.begins_with("Fit_"):
		return int(nm.begins_with("Fit_%s_" % build) and not (long_pants and (nm.contains("_Thigh") or nm.contains("_Shin"))))
	if nm.begins_with("Pants_"):
		return int(long_pants and nm.begins_with("Pants_%s_" % build))
	if nm.begins_with("Ink_"):
		var where := nm.trim_prefix("Ink_%s_" % build)
		return int((ch.get("ink", {}) as Dictionary).has(where) and not (long_pants and where.begins_with("calf")))
	return -1

## Which drawing goes on an Ink_ part, or -1.
static func drawing(nm: String, ch: Dictionary) -> int:
	var where := nm.get_slice("_", 2)
	return INK.find(String((ch.get("ink", {}) as Dictionary).get(where, "")))
