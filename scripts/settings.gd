## Player settings, kept between sessions (user://settings.cfg).
##   incidents   0 none · 1 normal (one per pour low down, up to four near the
##               top: main._trouble_n) · 2 busy (one per bay from
##               level 3) · 3 chaos (one per bay, blockages too, from level 1)
##   ui_scale    1.0 / 1.25 / 1.5: everything on screen, for a big TV far away
##   world_text  1.0 / 1.25 / 1.5: names, station labels and signs in the world
##   docket_help the right call on a truck docket glows (always on in the tutorial)
##   fullscreen  the game fills the screen (F11 flips it)
##   gold_mode   the gold assist (buttons light up gold when it's the moment, or
##               the spot, to press them): 0 fades as each person gets good at a
##               job and comes back if they slip · 1 locked on at full sparkle · 2 off
##   dog_help    the dogman's help on climb days: 0 First Day (the swing and turn
##               mostly damped, a quick driver, a strong grip on the tag lines,
##               the legs seat 0.35 m off) · 1 On Site · 2 Ticketed (full swing
##               and lag, a light grip, legs within 0.18 m). The ghost's always on.
##   real_names  the real company, building and equipment names, or made-up lookalikes
##   split       the screen splits (deck on top, street below) when the crew are far apart
##   band        the Site Band: the pour plays a tune out of the site's own noises
##   vol_site, vol_band, vol_alerts   the three volumes (0..1): the site, the band, alarms
##   medals      the best medal (0 bronze, 1 silver, 2 gold; -1 not poured) for
##               each of Riverlight's floors, for the site page
##   phones_seen the phones that have joined before (a new one starts on full help)
##   room_code   the four digits a phone needs to join (made on first run)
##   tut_done    this save's played the water tower (the site page stops picking it)
##   bowen_done  this save's played the boom truck tutorial (its card says DONE)
##   tower_started  this save's started a pour on the building (the water tower card goes)
##   look        the picture's style (look.gd: Site Toon, Bold Cel, Soft Clay, ...)
extends RefCounted

const PATH := "user://settings.cfg"
const INCIDENT_NAMES := ["None", "Normal", "Busy", "Chaos"]
const DOG_HELP_NAMES := ["First Day", "On Site", "Ticketed"]
const GOLD_NAMES := ["fades as you learn", "full sparkle", "off"]
const GRAPHICS_NAMES := ["Full", "Lite"]

static var data := {"incidents": 1, "ui_scale": 1.25, "world_text": 1.25, "docket_help": false, "fullscreen": false, "gold_assist": true, "gold_mode": 0, "dog_help": 0, "real_names": true, "split": true, "band": true, "vol_site": 1.0, "vol_band": 1.0, "vol_alerts": 1.0, "ver": 4, "medals": [], "medals_spire": [], "site": "riverlight", "tut_done": false, "bowen_done": false, "tower_started": false, "graphics": 0, "look": 7, "room_code": "", "phones_seen": [], "spire_kit": "scp", "spire_climb": "crane"}
static var _loaded := false

## Camera test (not saved: it's for trying out the multiplayer cameras on
## your own). The camera treats these jobs' bots as people playing, so you
## see the split screen, close-ups and framing that crew would get.
const CAM_TESTS := [
	["Off", []],
	["Deck + street", ["boom", "pump"]],
	["Deck + ladder", ["boom", "line"]],
	["Two on the deck", ["poker", "screed"]],
	["Deck, ladder + street", ["boom", "line", "pump"]],
	["Four players", ["boom", "poker", "pump", "line"]],
	["Whole crew", ["boom", "poker", "screed", "hose", "pump", "line"]],
]
static var cam_test := 0

static func ensure() -> void:
	if _loaded:
		return
	_loaded = true
	# (a tablet or phone starts on Lite, till someone picks)
	if OS.has_feature("mobile"):
		data["graphics"] = 1
	var cf := ConfigFile.new()
	# (the copy from the save before, if this one won't read: medals live here)
	if cf.load(PATH) == OK or cf.load(PATH + ".bak") == OK:
		for k in data.keys():
			data[k] = cf.get_value("game", k, data[k])
		# Settings saved before screen text defaulted to 125% (TV-sized)
		# come up to it once
		var ver := int(cf.get_value("game", "ver", 1))
		if ver < 2:
			data["ui_scale"] = maxf(float(data["ui_scale"]), 1.25)
		# Site Toon became the default look (John, 22 Nov 2026): saves from before come over to it once
		if ver < 3:
			data["look"] = 0
		# ... and Painted after it (John, 23 Dec 2026: "make everything into this new model style")
		if ver < 4:
			data["look"] = 7
		data["ver"] = 4
		# (the old on/off gold switch: off stays off)
		if not cf.has_section_key("game", "gold_mode") and not bool(data["gold_assist"]):
			data["gold_mode"] = 2

## Where the photo of a floor's last pour is kept (level 0-based). Each tower keeps its own:
## they used to share one folder, and Riverlight's floor pick showed Spire's pours.
static func photo_path(level: int, tower: String) -> String:
	return "user://photos/%s/level_%02d.png" % [tower, level + 1]

static func value(key: String):
	ensure()
	return data[key]

static func put(key: String, v) -> void:
	ensure()
	data[key] = v
	var cf := ConfigFile.new()
	for k in data.keys():
		cf.set_value("game", k, data[k])
	# (written beside it, then swapped in, keeping the last good one as .bak)
	if cf.save(PATH + ".tmp") != OK:
		return
	if FileAccess.file_exists(PATH):
		if FileAccess.file_exists(PATH + ".bak"):
			DirAccess.remove_absolute(PATH + ".bak")
		DirAccess.rename_absolute(PATH, PATH + ".bak")
	DirAccess.rename_absolute(PATH + ".tmp", PATH)

## Puts the window in or out of full screen to match the setting.
static func apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if bool(value("fullscreen")) else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)

static func toggle_fullscreen() -> void:
	put("fullscreen", not bool(value("fullscreen")))
	apply_window()

## Real names, used with permission, or clearly made-up lookalikes (for
## showing the game round without the real brands).
const REAL := {"pumper": "SCP", "site": "Riverlight", "area": "Hamilton Reach", "builder": "Watpac Construction",
	"boom": "Putzmeister MX42 placing boom"}
const LOOKALIKE := {"pumper": "PourCo", "site": "Rivermark", "area": "Harbour Reach", "builder": "a tier-one builder",
	"boom": "42 m placing boom"}

static func brand(key: String) -> String:
	return String((REAL if bool(value("real_names")) else LOOKALIKE).get(key, key))

## Swaps any real names in a line of text for the current choice.
static func branded(text: String) -> String:
	if bool(value("real_names")):
		return text
	for k in REAL:
		text = text.replace(REAL[k], LOOKALIKE[k])
	return text

static func cycle(key: String, options: Array) -> void:
	var at := options.find(value(key))
	put(key, options[(at + 1) % options.size()])
