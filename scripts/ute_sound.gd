## The ute's recorded sounds in free roam (res://sounds/loop/ute_*.ogg,
## tyre_squeal.ogg and res://sounds/sfx/ute_crash.ogg, made by tools/sounds/).
## explore.gd hands over how hard each part is going every frame; a part with
## a recording plays it here and explore leaves its made-up one out.
## (Volumes only move when they've changed by half a dB: see sfx._set_db.)
extends Node

## part -> file in res://sounds/loop
const LOOPS := {"engine": "ute_engine", "squeal": "tyre_squeal", "whine": "ute_motor_whine",
	"winch": "ute_winch", "mud": "ute_mud", "scrape": "ute_scrape", "hiss": "ute_air_hiss"}
## How loud each part sits, dB at full
const DB := {"engine": -6.0, "squeal": -8.0, "whine": -12.0, "winch": -8.0, "mud": -6.0, "scrape": -8.0, "hiss": -12.0}
## The engine recording's idle, rpm (pitch 1.0 there)
const IDLE_RPM := 800.0

var _pl := {}               # part -> AudioStreamPlayer
var _crash: AudioStreamPlayer
var _last_thud := 0.0

func _ready() -> void:
	for part in LOOPS:
		var path := "res://sounds/loop/%s.ogg" % LOOPS[part]
		if not ResourceLoader.exists(path):
			continue
		var st: AudioStream = load(path)
		if st is AudioStreamOggVorbis:
			(st as AudioStreamOggVorbis).loop = true
		var p := AudioStreamPlayer.new()
		p.stream = st
		p.volume_db = -80.0
		add_child(p)
		p.play()
		p.seek(randf() * st.get_length())
		_pl[part] = p
	if ResourceLoader.exists("res://sounds/sfx/ute_crash.ogg"):
		_crash = AudioStreamPlayer.new()
		_crash.stream = load("res://sounds/sfx/ute_crash.ogg")
		_crash.max_polyphony = 3
		add_child(_crash)

## There's a recording for this part (so explore leaves the made-up one out).
func has(part: String) -> bool:
	return _pl.has(part) or (part == "thud" and _crash != null)

## How hard each part is going, 0..1 (`level`), the engine's rpm and the
## master volume of explore's own player, dB.
func update(level: Dictionary, rpm: float, thud: float, master_db: float, muted: bool) -> void:
	for part in _pl:
		var p: AudioStreamPlayer = _pl[part]
		var lv := clampf(float(level.get(part, 0.0)), 0.0, 1.0)
		var db := -80.0 if muted or lv <= 0.001 else master_db + float(DB[part]) + linear_to_db(lv)
		if absf(p.volume_db - db) >= 0.5 or (db <= -79.0) != (p.volume_db <= -79.0):
			p.volume_db = db
	if _pl.has("engine"):
		var want := clampf(rpm / IDLE_RPM, 0.5, 4.0)
		var p: AudioStreamPlayer = _pl["engine"]
		if absf(p.pitch_scale - want) > 0.01:
			p.pitch_scale = want
	if _pl.has("whine"):
		var w: AudioStreamPlayer = _pl["whine"]
		var wp := clampf(0.6 + rpm / 4000.0, 0.5, 2.5)
		if absf(w.pitch_scale - wp) > 0.01:
			w.pitch_scale = wp
	# A knock: something new hit the ute this frame
	if _crash != null and thud > _last_thud + 0.2 and not muted:
		_crash.volume_db = master_db - 2.0 + linear_to_db(clampf(thud, 0.1, 1.0))
		_crash.pitch_scale = randf_range(0.92, 1.08)
		_crash.play()
	_last_thud = thud
