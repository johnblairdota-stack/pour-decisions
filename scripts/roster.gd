## The named crew. Each person picks who they play; the bots are whoever's
## left. Looks are cosmetic: the hard hat stays the colour of the job.
## (build, wear and ink: crew_look.gd)
extends RefCounted

const CHARACTERS := [
	{"id": "macca", "name": "Macca", "skin": "e0a684", "hair": "6b4a2b",
		"build": "belly", "wear": ["short", "horseshoe"], "ink": {"forearmR": "old"},
		"line": "Leading hand. Seen every way a pour can go wrong, twice."},
	{"id": "tash", "name": "Tash", "skin": "d9a37a", "hair": "2b1a12",
		"build": "fem", "wear": ["ponytail"], "ink": {"sleeveL": "flora"},
		"line": "Knows every truck driver by first name."},
	{"id": "gus", "name": "Gus", "skin": "8d5a3b", "hair": "1b1410",
		"build": "gym", "wear": ["buzz", "beard"], "ink": {"sleeveL": "sleeve", "sleeveR": "sleeve2"},
		"line": "Big, quiet, never drops a clamp."},
	{"id": "priya", "name": "Priya", "skin": "b07850", "hair": "1a1210",
		"build": "fem", "wear": ["bun"], "long": true,
		"line": "Ex-site engineer. Reads the docket twice."},
	{"id": "robbo", "name": "Robbo", "skin": "ebb795", "hair": "c98a3a",
		"build": "lean", "wear": ["mullet", "wispy", "earmuffs"], "ink": {"calfL": "ibis"},
		"line": "Second-year apprentice. Fast, keen and loud."},
	{"id": "jules", "name": "Jules", "skin": "c69472", "hair": "3a2414",
		"build": "avg", "wear": ["ratstail", "stubble", "sunnies"], "ink": {"forearmL": "cocky", "calfR": "cross"},
		"line": "Clear as a bell on the radio. Dogs a load in one go."},
	{"id": "nev", "name": "Nev", "skin": "db9f7d", "hair": "c9c9c9",
		"build": "belly", "wear": ["short", "longbeard"], "long": true, "ink": {"forearmL": "old", "forearmR": "cross"},
		"line": "Forty years on the tools. Still first on site."},
	{"id": "kiri", "name": "Kiri", "skin": "6e4630", "hair": "120d0a",
		"build": "gym", "wear": ["perm", "sunnies"], "ink": {"calfL": "bands", "calfR": "cross", "sleeveR": "cocky"},
		"line": "Rigger. Doesn't love heights. Does them anyway."},
]
## Who the bots are by default, job by job.
const DEFAULT_CHAR := {"boom": "jules", "line": "kiri", "pump": "tash", "poker": "gus", "screed": "robbo", "hose": "nev"}


static func char_info(id: String) -> Dictionary:
	for c in CHARACTERS:
		if c["id"] == id:
			return c
	return CHARACTERS[0]
