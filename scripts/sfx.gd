## Synthesised site audio, so the prototype needs no sound files: the pump's
## stroke thump, a worn clamp's rattle, the dogman's whistle and one-shot hits.
extends AudioStreamPlayer

const PerfClock := preload("res://scripts/perf.gd")

const Settings := preload("res://scripts/settings.gd")

# ------------------------------------------------------------------ the mix
# Three volumes, set in Smoko (settings vol_site, vol_band, vol_alerts):
# the site (machines, tools, the place), the Site Band, and alerts (a burst,
# an alarm sign, the emergency whistle). An alert also dips the rest for a
# moment, so it's heard over the band.
const ALERTS := ["bang", "buzz", "sign_alarm", "whistle:emergency"]
const DUCK := 0.55          # how far the site and band dip under an alert
const DUCK_T := 1.6         # s it takes them to come back
var _duck := 0.0
## The river flights (scripts/flight.gd): `lull` 0..1 holds every loop right down for the float at
## the top of the arc; `amb_quick` lets the places' beds change that many times faster than a site's
## slow drift, so a bridge can pass overhead in a second or two.
var lull := 0.0
var _lull := 0.0
var amb_quick := 1.0
var _g_site := 1.0
var _g_band := 1.0
var _g_alert := 1.0

# Recorded sounds: drop res://sounds/sfx/<kind>.ogg (or .wav, .mp3) into the
# project and hit(kind) plays it instead of the made-up one. Ambience loops
# go in res://sounds/amb/<name>.ogg and main fades them with set_ambience();
# machine loops in res://sounds/loop/<name>.ogg with set_loop(); footsteps in
# res://sounds/step/<surface>_<1..4>.ogg with step(). (tools/sounds/ makes them.)
const KINDS := ["bang", "clank", "thunk", "buzz", "ding", "clang", "tink", "hiss", "knock", "ring", "thud",
	"beep", "whip", "scrape", "plop", "chime", "birds", "sign_chat", "sign_call", "sign_alarm", "sign_gold",
	"sign_thanks", "sign_slip", "air_brake", "chute_rattle", "shovel_scrape", "poker_glug", "horn", "radio",
	"bleep", "bleep_s", "pump_stroke"]
var _hit_samples := {}      # kind -> AudioStreamPlayer
var _loops := {}            # "amb/<name>" or "loop/<name>" -> {"pl": AudioStreamPlayer or null, "want", "lv", "fade", "db"}
## How loud each machine loop sits against the rest, dB (they're all levelled
## to the same loudness by tools/sounds/tidy_sounds.sh).
const LOOP_DB := {"truck_idle": -5.0, "truck_beeper": -4.0, "pump_engine": -2.0, "boom_hydraulics": -3.0,
	"crane_slew": -4.0, "hoist": -8.0, "concrete_pour": 0.0, "poker": -3.0, "screed": 0.0, "citycat": -2.0}
const STEP_DB := -9.0

# ------------------------------------------------------------------ where sounds are
# A machine loop in SPATIAL, a hit with a place (hit(kind, at), or SPOT_KINDS at the spot
# sound_place.gd keeps for it) and a footstep with a place play in the world from there:
# quieter and duller the further they are from the camera (the listener), and left or right
# on screen. Everything else (the place's beds, the band, the score's dings, the hand sign
# bleeps, the radio) is for the players, not the place, and plays flat.
const SPATIAL := ["truck_idle", "truck_beeper", "pump_engine", "boom_hydraulics", "crane_slew", "hoist",
	"concrete_pour", "poker", "screed", "clamp_rattle"]
## Hits that always come from the same machine, when no place is given: kind -> spot name
const SPOT_KINDS := {"bang": "line", "hiss": "line", "knock": "line", "ring": "line", "air_brake": "truck",
	"chute_rattle": "truck", "whip": "hose", "plop": "hose", "scrape": "screed", "poker_glug": "poker",
	"horn": "crane", "shovel_scrape": "hopper", "pump_stroke": "pump"}
## Hits that are the game talking to the players: always flat
const FLAT_KINDS := ["ding", "chime", "buzz", "bleep", "bleep_s", "radio", "sign_chat", "sign_call", "sign_alarm",
	"sign_gold", "sign_thanks", "sign_slip", "birds"]
const UNIT := 22.0          # m: as loud as it always was out to here (about the game camera's distance)
## Where each machine and spot is now (sound_place.gd): name -> Vector3. "work" is where the action is,
## for a tool's hit that doesn't say where it is.
var spots := {}
var _pos_pl: Array = []     # AudioStreamPlayer3D, taken in turn, for placed hits and footsteps
var _pos_i := 0
var _steps := {}            # surface -> [AudioStream, ...]
var _step_pl: Array = []    # a few players taken in turn, so steps can overlap
var _step_i := 0

const RATE := 22050.0

# Dogman whistle code as taught on Australian sites (John's Ascent Training
# cheat sheet). Short is a short sharp blast, long a long one:
#   stop        short                  hoist up    short short
#   hoist down  long, trailing off     trolley in  short short short   (a luffer's boom up)
#   trolley out two double-peak blasts (four shorts, a luffer's boom down)
#   slew left   long short             slew right  long short short    (the crane driver's left and right)
# Emergency stop is one long held blast.
const CODES := {
	"stop": ["short"],
	"hoist": ["short", "short"],
	"lower": ["trail"],
	"trolley_in": ["short", "short", "short"],
	"trolley_out": ["double", "double"],
	"slew_left": ["long", "short"],
	"slew_right": ["long", "short", "short"],
	"emergency": ["held"],
}
## Each blast: [s it sounds, s before the next one starts, trails off]
## (the made-up whistle's timing; the recorded one is a little slower, BLAST_NEXT)
const BLAST := {"short": [0.14, 0.25, false], "long": [0.8, 1.0, false], "trail": [1.2, 1.2, true],
	"double": [0.24, 0.42, false], "held": [1.5, 1.5, false]}
const BLAST_NEXT := {"short": 0.34, "long": 1.05, "trail": 1.4, "double": 0.6, "held": 2.0}
# Recorded, it's a real metal pea whistle (res://sounds/sfx/): whistle_short_<1..3>
# (a different take each blast, so a code doesn't sound copied), whistle_long
# (cut short for a slew's long, held for emergency), whistle_trail and
# whistle_double_<1..2>. A missing take is made from the others.
var _takes := {}            # "short", "long", "trail", "double" -> [AudioStream, ...]
var _whistle_pls: Array = []    # two players, so a long blast can fade while the next starts
var _wp_i := 0
var _wq: Array = []         # [s from now, blast, alert] blasts still to blow

## How long each made-up hit can be heard, s (2 s when it's not listed). The
## mixer stops working a hit out once it's past this.
const HIT_LEN := {"clank": 0.5, "tink": 0.3, "thunk": 0.9, "hiss": 0.6, "buzz": 0.2, "knock": 0.3, "thud": 0.4,
	"beep": 0.25, "horn": 1.3, "radio": 0.12, "scrape": 0.26, "plop": 0.3, "sign_chat": 0.1, "sign_call": 0.2, "sign_alarm": 0.25,
	"sign_gold": 0.3, "sign_thanks": 0.2, "sign_slip": 0.22, "bleep": 0.42, "bleep_s": 0.2, "birds": 1.4}

const BIRD_CHIRPS := [0.0, 0.16, 0.5, 0.64, 1.0, 1.12, 1.26]   # s, when each chirp of "birds" starts

var pumping := false
var rattle := 0.0           # 0..1, how hard the worn clamp is shaking
var muted := false
var rumble := 0.0           # 0..1, a poker running in the concrete
var rumble_pitch := 0.0     # 0..1, rises as the concrete compacts and stops fighting it
var _rum := 0.0
var _poker_rec := false     # a recorded poker loop's playing instead of the made-up drone
var _stroke_rec := false    # a recorded pump stroke plays on each beat instead of the made-up thump
var _rattle_rec := false    # a recorded clamp rattle loop instead of the made-up chatter
## Radio calls (scripts/radio_voice.gd): say(text) plays radio chatter sized to the line, if recorded.
var radio: Node
var _rph := 0.0
var _scr := 0.0
var _playback: AudioStreamGeneratorPlayback
var _t := 0.0
var _stroke := 0.0
var _gate := 0.0
var _events: Array = []     # [kind, age_seconds]
var _hiss := 0.0

# ------------------------------------------------------------------ the Site Band
# While the concrete's going in, the site plays a tune built out of its own
# noises, one part per job, on the pump's beat (one stroke a beat, 75 BPM):
#   pump     the stroke thump grows a kick drum
#   hose     the end hose's slap is the snare, on 2 and 4
#   poker    the drive unit's drone becomes the bass line
#   screed   the board's rasp is the hi-hat
#   line     the truck's reversing beeper plays the hook
#   boom     the boom's hydraulics hum the chords
# Each part plays only while that job's working (main sets band[lane] each
# frame), so a job that's gone quiet drops out of the mix: you hear who's idle.
# A part can be a recorded sound instead: drop res://sounds/band/<lane>.wav
# (or .ogg) into the project and it plays on that part's beats in place of
# the made-up one.
const BEAT := 0.8
const LANES := ["pump", "hose", "poker", "screed", "line", "boom"]
# Am, F, C, G: a bar each. Bass roots, and the pad's three notes.
const ROOTS := [55.0, 43.65, 65.41, 49.0]
const CHORDS := [[220.0, 261.63, 329.63], [174.61, 220.0, 261.63], [261.63, 329.63, 392.0], [196.0, 246.94, 293.66]]
# The beeper's hook over two bars of eighths (0: a rest), A minor pentatonic
const HOOK := [659.25, 0.0, 587.33, 659.25, 783.99, 0.0, 659.25, 587.33, 523.25, 0.0, 440.0, 523.25, 587.33, 0.0, 0.0, 0.0]
var band_on := true
var band := {}              # lane -> 0..1, how hard that job's working right now
var band_live := false      # the band plays at all (the concrete's on)
var _lv := PackedFloat32Array([0, 0, 0, 0, 0, 0])
var _master := 0.0
var _bt := 0.0              # the beat clock (the pump's stroke runs on it)
var _hp := 0.0              # last noise sample, for the hi-hat's high pass
var _samples := {}          # lane -> AudioStreamPlayer for a recorded part
var _recorded := PackedByteArray([0, 0, 0, 0, 0, 0])   # 1 for each of LANES that has one (so the band needn't look it up every sample)
var _queued: Array = []     # [seconds from now, lane] recorded hits waiting to sound

## How loud each part is in the mix right now (0..1), for the crew bar.
func band_level(lane: String) -> float:
	var i := LANES.find(lane)
	return _lv[i] * _master if i >= 0 else 0.0

## Where the beat is, 0 on the beat to 1 just before the next.
func beat_phase() -> float:
	return fmod(_bt, BEAT) / BEAT

func _load_hits() -> void:
	for kind in KINDS:
		for ext in ["ogg", "wav", "mp3"]:
			var path := "res://sounds/sfx/%s.%s" % [kind, ext]
			if ResourceLoader.exists(path):
				var pl := AudioStreamPlayer.new()
				pl.stream = load(path)
				pl.max_polyphony = 4
				add_child(pl)
				_hit_samples[kind] = pl
				break

func _load_samples() -> void:
	for lane in LANES:
		for ext in ["ogg", "wav"]:
			var path := "res://sounds/band/%s.%s" % [lane, ext]
			if ResourceLoader.exists(path):
				var pl := AudioStreamPlayer.new()
				pl.stream = load(path)
				add_child(pl)
				_samples[lane] = pl
				_recorded[LANES.find(lane)] = 1
				break

## Which eighth notes of the four-bar loop each part plays on (0..31).
static func _hits_on(lane: String, step: int) -> bool:
	var e := step % 8
	match lane:
		"pump":
			return e % 2 == 0
		"hose":
			return e == 2 or e == 6
		"poker":
			return true
		"screed":
			return true
		"line":
			return HOOK[step % 16] > 0.0
		"boom":
			return e == 0
	return false

## One sample of the band at beat-clock time `bt`.
func _band_sample(bt: float) -> float:
	var s := 0.0
	var b := bt / BEAT
	var bar := int(b / 4.0) % 4
	var e8 := fmod(b * 2.0, 1.0) * BEAT * 0.5   # s since the last eighth
	var step := int(b * 2.0) % 32
	var x := fmod(b, 1.0) * BEAT                # s since the last beat
	# Kick: a falling sine on every beat
	var l := _lv[0]
	if l > 0.005 and _recorded[0] == 0:
		s += sin(TAU * (48.0 + 70.0 * exp(-x * 30.0)) * x) * exp(-x * 9.0) * 0.32 * l
	# Snare on 2 and 4: a noise burst with a body
	l = _lv[1]
	if l > 0.005 and _recorded[1] == 0 and x < 0.35 and int(b) % 2 == 1:
		s += ((randf() * 2.0 - 1.0) * exp(-x * 20.0) * 0.16 + sin(TAU * 190.0 * x) * exp(-x * 28.0) * 0.14) * l
	# Bass: a soft triangle on the chord's root in eighths, up the octave on the off-beats
	l = _lv[2]
	if l > 0.005 and _recorded[2] == 0:
		var f: float = ROOTS[bar] * (2.0 if step % 4 == 3 else 1.0)
		var ph := fmod(f * bt, 1.0)
		s += (1.0 - 4.0 * absf(ph - 0.5)) * exp(-e8 * 5.0) * 0.17 * l
	# Hi-hat: high-passed noise, the off-beats louder
	l = _lv[3]
	if l > 0.005 and _recorded[3] == 0 and e8 < 0.12:
		var n := randf() * 2.0 - 1.0
		var hp := n - _hp
		_hp = n
		s += hp * exp(-e8 * 70.0) * (0.06 if step % 2 == 1 else 0.035) * l
	# The hook, in the reversing beeper's square wave
	l = _lv[4]
	if l > 0.005 and _recorded[4] == 0:
		var hf: float = HOOK[step % 16]
		if hf > 0.0 and e8 < 0.3:
			s += (1.0 if fmod(hf * bt, 1.0) < 0.5 else -1.0) * minf(1.0, e8 * 200.0) * exp(-e8 * 7.0) * 0.035 * l
	# Pad: the chord, held, swelling in each bar
	l = _lv[5]
	if l > 0.005 and _recorded[5] == 0:
		var swell := minf(1.0, fmod(b, 4.0) * 1.5) * (1.0 - 0.3 * fmod(b, 4.0) / 4.0)
		for cf in CHORDS[bar]:
			s += sin(TAU * cf * bt) * 0.028 * swell * l
	return s * _master

## Recorded parts: work out which of their beats fall in the stretch of
## audio just made, and play each when that audio reaches the speakers.
## (The recorded pump stroke goes the same way, on every beat while pumping.)
func _queue_samples(t0: float, t1: float, latency: float) -> void:
	var band_on_now := not _samples.is_empty() and _master >= 0.05
	if not band_on_now and not (pumping and _stroke_rec):
		return
	var s0 := int(ceil(t0 / (BEAT * 0.5)))
	var s1 := int(floor(t1 / (BEAT * 0.5)))
	for st in range(s0, s1 + 1):
		if pumping and _stroke_rec and st % 2 == 0:
			_queued.append([latency + st * BEAT * 0.5 - t0, "~stroke", st])
		if not band_on_now:
			continue
		for lane in _samples:
			var i := LANES.find(lane)
			if _lv[i] > 0.1 and _hits_on(lane, st % 32):
				_queued.append([latency + st * BEAT * 0.5 - t0, lane, st])

## A recorded band part's pitch for eighth `st`: the bass follows the bar's root (recorded on A1),
## the beeper the hook (recorded on A5), the pad the chord (recorded as A minor).
static func _band_pitch(lane: String, st: int) -> float:
	var bar := int(st / 8) % 4
	match lane:
		"poker":
			return ROOTS[bar] / 55.0
		"line":
			var f: float = HOOK[st % 16]
			return f / 880.0 if f > 0.0 else 1.0
		"boom":
			return CHORDS[bar][0] / 220.0
	return 1.0

func _play_queued(delta: float) -> void:
	for q in _queued:
		q[0] -= delta
		if q[0] <= 0.0 and q[1] == "~stroke":
			var sp: AudioStreamPlayer = _hit_samples["pump_stroke"]
			var sdb := -80.0 if muted else volume_db + 4.0 + linear_to_db(maxf(0.001, _g_site * (1.0 - DUCK * _duck)))
			if spots.has("pump"):
				_play_at(sp.stream, spots["pump"], sdb, randf_range(0.97, 1.03))
			else:
				sp.volume_db = sdb
				sp.pitch_scale = randf_range(0.97, 1.03)
				sp.play()
		elif q[0] <= 0.0:
			var pl: AudioStreamPlayer = _samples[q[1]]
			pl.pitch_scale = _band_pitch(q[1], int(q[2]))
			pl.volume_db = -80.0 if muted else linear_to_db(maxf(0.001, _lv[LANES.find(q[1])] * _master * _g_band * (1.0 - DUCK * _duck))) + volume_db + 8.0
			pl.play()
	_queued = _queued.filter(func(q): return q[0] > 0.0)

func _ready() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.12
	stream = gen
	volume_db = -14.0
	play()
	_playback = get_stream_playback() as AudioStreamGeneratorPlayback
	_load_samples()
	_load_hits()
	_poker_rec = has_loop("poker")
	_stroke_rec = _hit_samples.has("pump_stroke")
	_rattle_rec = has_loop("clamp_rattle")
	radio = preload("res://scripts/radio_voice.gd").new()
	add_child(radio)
	for blast in ["short", "long", "trail", "double"]:
		var got: Array = []
		for name in ["whistle_" + blast] + Array(range(1, 4)).map(func(i): return "whistle_%s_%d" % [blast, i]):
			for ext in ["ogg", "wav", "mp3"]:
				if ResourceLoader.exists("res://sounds/sfx/%s.%s" % [name, ext]):
					got.append(load("res://sounds/sfx/%s.%s" % [name, ext]))
					break
		_takes[blast] = got
	for i in 2:
		var pl := AudioStreamPlayer.new()
		add_child(pl)
		_whistle_pls.append(pl)

## kind: "bang", "clank", "thunk", "buzz", "ding", "clang", "tink", "hiss",
## "knock", "ring", "thud", "beep", "whip", "rain", "birds", "bleep", "bleep_s", "sign_<kind>" (hand_signs.gd),
## or "whistle:<code>" with a code from CODES
func hit(kind: String, at := Vector3.INF) -> void:
	# Never stack: a new whistle replaces the one still sounding, and the same
	# hit twice within a fraction of a second only plays once
	if kind.begins_with("whistle:") and get_parent()._dbg:
		print("[sfx] %s" % kind)
	if kind.begins_with("whistle:"):
		_events = _events.filter(func(e): return not String(e[0]).begins_with("whistle:"))
		if _blow(kind.substr(8)):
			return
	else:
		for e in _events:
			if e[0] == kind and e[1] < 0.18:
				return
	if kind in ALERTS:
		_duck = 1.0
	if _hit_samples.has(kind):
		var pl: AudioStreamPlayer = _hit_samples[kind]
		var db := -80.0 if muted else volume_db + 6.0 + linear_to_db(maxf(0.001, _g_alert if kind in ALERTS else _g_site))
		var where := _where(kind, at)
		if where.is_finite():
			_play_at(pl.stream, where, db, 1.0)
		else:
			pl.volume_db = db
			pl.play()
		_events.append(["~" + kind, 0.0])   # (only so the same hit doesn't double up)
		return
	_events.append([kind, 0.0])

## Where a hit happens: the place it was given, its machine's spot, or (a tool's hit that
## doesn't say) where the action is. INF: play it flat.
func _where(kind: String, at: Vector3) -> Vector3:
	if kind in FLAT_KINDS or kind.begins_with("sign_"):
		return Vector3.INF
	if at.is_finite():
		return at
	if SPOT_KINDS.has(kind) and spots.has(SPOT_KINDS[kind]):
		return spots[SPOT_KINDS[kind]]
	return spots.get("work", Vector3.INF)

## A player in the world: full out to UNIT m, then falling away and losing its top end with
## distance like air does, and panned (gently: everyone's on the one couch).
func _spatial() -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.unit_size = UNIT
	p.max_db = 3.0
	p.max_distance = 400.0
	p.attenuation_filter_cutoff_hz = 3500.0
	p.attenuation_filter_db = -20.0
	p.panning_strength = 0.6
	return p

func _play_at(stream: AudioStream, at: Vector3, db: float, pitch: float) -> void:
	if _pos_pl.is_empty():
		for i in 12:
			var p := _spatial()
			add_child(p)
			_pos_pl.append(p)
	var pl: AudioStreamPlayer3D = _pos_pl[_pos_i]
	_pos_i = (_pos_i + 1) % _pos_pl.size()
	pl.stream = stream
	pl.global_position = at
	pl.pitch_scale = pitch
	pl.volume_db = db
	pl.play()

## Moves a machine (or spot) to where it is now.
func place(name: String, at: Vector3) -> void:
	spots[name] = at
	var lp = _loops.get("loop/" + name, {}).get("pl")
	if lp is AudioStreamPlayer3D:
		(lp as AudioStreamPlayer3D).global_position = at

## A crew member's call on the radio (scripts/radio_voice.gd): the radio's click, then the
## muffled sound of them talking (no words: those are on screen). `after` s from now for an
## answer. Nothing but the click if there's no recording.
func say(text: String, after := 0.0) -> void:
	if radio == null or muted:
		return
	if after <= 0.0:
		hit("radio")
	if radio.has_line(text):
		_duck = maxf(_duck, 0.5)
	radio.say(text, volume_db + 8.0 + linear_to_db(maxf(0.001, _g_alert)), after + (0.12 if after <= 0.0 else 0.0))

## A whistle code on the recorded whistle (false if there's no recording).
func _blow(code: String) -> bool:
	if _takes.get("short", []).is_empty() or not CODES.has(code):
		return false
	_wq.clear()
	for pl in _whistle_pls:
		(pl as AudioStreamPlayer).stop()
	var alert := ("whistle:" + code) in ALERTS
	if alert:
		_duck = 1.0
	var t := 0.0
	for blast in CODES[code]:
		_wq.append([t, blast, alert])
		t += float(BLAST_NEXT[blast])
	return true

func _play_blasts(delta: float) -> void:
	var due: Array = []
	for q in _wq:
		q[0] -= delta
		if q[0] <= 0.0:
			due.append(q)
	_wq = _wq.filter(func(q): return q[0] > 0.0)
	for q in due:
		_play_blast(q[1], q[2])
	# (a cut blast fades out where it's cut, and a trail fades as it goes)
	for pl in _whistle_pls:
		var p := pl as AudioStreamPlayer
		if not p.playing or not p.has_meta("cut"):
			continue
		# (timed here, not off the stream, so it holds with any audio driver)
		var at: float = float(p.get_meta("age", 0.0)) + delta
		p.set_meta("age", at)
		var cut: Vector2 = p.get_meta("cut")
		var k := clampf(1.0 - (at - cut.x) / cut.y, 0.0, 1.0)
		if k <= 0.0:
			p.stop()
		else:
			_set_db(p, float(p.get_meta("db")) + linear_to_db(maxf(0.001, k)))

func _play_blast(blast: String, alert: bool) -> void:
	var takes: Array = _takes.get(blast, [])
	var cut := Vector2(-1, 0)             # [s in to start fading, s the fade takes]
	if takes.is_empty():
		match blast:
			"held":
				takes = _takes.get("long", [])
			"trail":
				# (the long take, let go early and dying away)
				takes = _takes.get("long", [])
				cut = Vector2(0.45, 0.75)
			"double":
				# (two shorts close together)
				_play_blast("short", alert)
				_wq.append([0.13, "short", alert])
				return
	if blast == "long":
		cut = Vector2(0.75, 0.12)
	if takes.is_empty():
		takes = _takes["short"]
	var p: AudioStreamPlayer = _whistle_pls[_wp_i]
	_wp_i = (_wp_i + 1) % _whistle_pls.size()
	p.stream = takes.pick_random()
	p.pitch_scale = randf_range(0.98, 1.02)
	var db := -80.0 if muted else volume_db + 4.0 + linear_to_db(maxf(0.001, _g_alert if alert else _g_site))
	p.volume_db = db
	p.set_meta("db", db)
	p.set_meta("age", 0.0)
	if cut.x >= 0.0:
		p.set_meta("cut", cut)
	elif p.has_meta("cut"):
		p.remove_meta("cut")
	p.play()

## Off the clock (knock off): every machine stops and the band packs up,
## leaving the place's own sounds. (main sets them all again when the job's back on.)
func hush_site() -> void:
	for id in _loops:
		if String(id).begins_with("loop/"):
			_loops[id]["want"] = 0.0
	pumping = false
	rattle = 0.0
	rumble = 0.0
	band_live = false

## How loud an ambience loop (res://sounds/amb/<name>.ogg) should be, 0..1.
## Nothing happens if the file isn't there.
func set_ambience(name: String, level: float) -> void:
	_set_loop("amb", name, level, 0.4, 4.0)

## How hard a machine's running (res://sounds/loop/<name>.ogg), 0..1; it
## fades there in about a third of a second. `pitch` revs it up or down.
func set_loop(name: String, level: float, pitch := 1.0) -> void:
	_set_loop("loop", name, level, 3.0, 2.0 + float(LOOP_DB.get(name, 0.0)))
	var pl = _loops["loop/" + name]["pl"]
	if pl != null:
		pl.pitch_scale = lerpf(pl.pitch_scale, pitch, 0.1)

## There's a recording for this machine loop (so the made-up one can stay quiet).
func has_loop(name: String) -> bool:
	if not _loops.has("loop/" + name):
		set_loop(name, 0.0)
	return _loops["loop/" + name]["pl"] != null

func _set_loop(folder: String, name: String, level: float, fade: float, db: float) -> void:
	var id := folder + "/" + name
	if not _loops.has(id):
		var pl = null
		for ext in ["ogg", "wav", "mp3"]:
			var path := "res://sounds/%s/%s.%s" % [folder, name, ext]
			if ResourceLoader.exists(path):
				var st: AudioStream = load(path)
				if st is AudioStreamOggVorbis:
					(st as AudioStreamOggVorbis).loop = true
				elif st is AudioStreamMP3:
					(st as AudioStreamMP3).loop = true
				elif st is AudioStreamWAV:
					(st as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
					(st as AudioStreamWAV).loop_end = int((st as AudioStreamWAV).get_length() * (st as AudioStreamWAV).mix_rate)
				pl = _spatial() if folder == "loop" and name in SPATIAL else AudioStreamPlayer.new()
				pl.stream = st
				pl.volume_db = -80.0
				add_child(pl)
				if pl is AudioStreamPlayer3D and spots.has(name):
					(pl as AudioStreamPlayer3D).global_position = spots[name]
				pl.play()
				# (each loop starts somewhere different, so two never line up)
				pl.seek(randf() * st.get_length())
				break
		_loops[id] = {"pl": pl, "want": 0.0, "lv": 0.0, "fade": fade, "db": db}
	_loops[id]["want"] = clampf(level, 0.0, 1.0)

## One footstep on `surface` ("ply", "mesh", "grate", "gravel", "wet"),
## `loud` 0..1. Silent if there are no recordings for it.
func step(surface: String, loud := 1.0, at := Vector3.INF) -> void:
	if not _steps.has(surface):
		var got: Array = []
		for i in range(1, 5):
			for ext in ["ogg", "wav", "mp3"]:
				var path := "res://sounds/step/%s_%d.%s" % [surface, i, ext]
				if ResourceLoader.exists(path):
					got.append(load(path))
					break
		_steps[surface] = got
	var got: Array = _steps[surface]
	if got.is_empty() or muted or loud <= 0.0:
		return
	if _step_pl.is_empty():
		for i in 4:
			var p := AudioStreamPlayer.new()
			add_child(p)
			_step_pl.append(p)
	if at.is_finite():
		_play_at(got.pick_random(), at, volume_db + STEP_DB + linear_to_db(maxf(0.001, loud * _g_site * (1.0 - DUCK * _duck))),
			randf_range(0.9, 1.1))
		return
	var pl: AudioStreamPlayer = _step_pl[_step_i]
	_step_i = (_step_i + 1) % _step_pl.size()
	pl.stream = got.pick_random()
	pl.pitch_scale = randf_range(0.9, 1.1)
	pl.volume_db = volume_db + STEP_DB + linear_to_db(maxf(0.001, loud * _g_site * (1.0 - DUCK * _duck)))
	pl.play()

func _update_mix(delta: float) -> void:
	_g_site = float(Settings.value("vol_site"))
	_g_band = float(Settings.value("vol_band"))
	_g_alert = float(Settings.value("vol_alerts"))
	_lull = move_toward(_lull, clampf(lull, 0.0, 1.0), delta * 5.0)
	var dip := (1.0 - DUCK * _duck) * (1.0 - 0.8 * _lull)
	for id in _loops:
		var a: Dictionary = _loops[id]
		a["lv"] = move_toward(float(a["lv"]), float(a["want"]), delta * float(a["fade"]) * (amb_quick if (id as String).begins_with("amb/") else 1.0))
		if a["pl"] != null:
			_set_db(a["pl"], -80.0 if muted else volume_db + float(a["db"]) + linear_to_db(maxf(0.0001, float(a["lv"]) * _g_site * dip)))

## Turns a player up or down, but only when it's really moved (half a dB).
## (Every change hands Godot's audio thread a fresh copy of the player's bus
## volumes and bins the old copy two frames later, whether the audio thread
## has finished reading it or not. Setting every loop's volume every frame
## made thousands of those a second, and now and then the audio thread read
## one already binned and the game crashed. Held loops now make none.)
static func _set_db(pl: Node, db: float) -> void:
	var now: float = pl.get("volume_db")
	if absf(now - db) >= 0.5 or (db <= -79.0) != (now <= -79.0):
		pl.set("volume_db", db)

## One soft-edged beep of `f` Hz, `len` s long, starting `at` s into a hit
## (a square wave when `hard`, for alarms).
static func _pip(a: float, at: float, f: float, len: float, hard := false) -> float:
	var u := a - at
	if u < 0.0 or u > len:
		return 0.0
	var env := minf(1.0, u * 400.0) * minf(1.0, (len - u) * 200.0)
	var w := sin(TAU * f * u)
	return (signf(w) * 0.6 if hard else w) * env

func toggle_mute() -> void:
	muted = not muted
	volume_db = -80.0 if muted else -14.0
	for lane in _samples:
		(_samples[lane] as AudioStreamPlayer).volume_db = -80.0

## How loud the made-up whistle is `a` s into a code, 0..1.
func _whistle_on(code: String, a: float) -> float:
	var t := 0.0
	for blast in CODES.get(code, []):
		var b: Array = BLAST[blast]
		var u: float = a - t
		if u >= 0.0 and u < float(b[0]):
			if blast == "double":
				# (two peaks in the one breath: it dips but never stops)
				return 0.45 + 0.55 * absf(sin(u / float(b[0]) * TAU))
			return 1.0 - u / float(b[0]) if b[2] else 1.0
		t += float(b[1])
	return 0.0

## (timed for the F4 readout's list of what the frame went on)
func _process(delta: float) -> void:
	var _t0 := Time.get_ticks_usec()
	_frame_work(delta)
	PerfClock.took("sound", _t0)

func _frame_work(delta: float) -> void:
	if _playback == null:
		return
	if _rattle_rec:
		set_loop("clamp_rattle", rattle)
	_update_mix(delta)
	_play_queued(delta)
	_play_blasts(delta)
	var n := _playback.get_frames_available()
	if n <= 0:
		return
	_playback.push_buffer(_mix(n))

## The next `n` samples of the made-up sounds and the band.
func _mix(n: int) -> PackedVector2Array:
	var buf := PackedVector2Array()
	buf.resize(n)
	var dt := 1.0 / RATE
	var r2 := rattle * rattle
	# The parts ease in and out over about a second, and the whole band
	# fades with the pour
	var want_m := 1.0 if band_on and band_live else 0.0
	var tgt := PackedFloat32Array()
	for lane in LANES:
		tgt.append(clampf(float(band.get(lane, 0.0)), 0.0, 1.0))
	# (what's already buffered plays before this stretch does)
	_queue_samples(_bt, _bt + n * dt, maxf(0.0, (0.12 * RATE - n) / RATE))
	# Each hit's kind is looked at once for the stretch, not every sample:
	# [kind, age, a whistle, its code, an alert]. (A recorded hit's "~"
	# marker makes no sound here, so it's left out.)
	var hits: Array = []
	for e in _events:
		var kind: String = e[0]
		if kind.begins_with("~"):
			continue
		if float(e[1]) > float(HIT_LEN.get(kind, 2.0)):
			continue
		var whistle := kind.begins_with("whistle:")
		hits.append([kind, float(e[1]), whistle, kind.substr(8) if whistle else "", kind in ALERTS])
	# Nothing sounding at all (a quiet menu, a pause between jobs): hand back
	# silence without going through it sample by sample
	if hits.is_empty() and not pumping and rattle <= 0.01 and _rum <= 0.005 and (_poker_rec or rumble <= 0.0) \
			and _master <= 0.002 and want_m == 0.0:
		_t += n * dt
		_bt += n * dt
		_stroke = fmod(_bt, BEAT)
		_duck = maxf(0.0, _duck - n * dt / DUCK_T)
		buf.fill(Vector2.ZERO)
		for e in _events:
			e[1] += n * dt
		_events = _events.filter(func(e): return e[1] < 2.0)
		return buf
	for f in n:
		_t += dt
		_bt += dt
		var s := 0.0
		if f % 64 == 0:
			_master += (want_m - _master) * 0.01
			for i in 6:
				_lv[i] += (tgt[i] - _lv[i]) * 0.012
		var sb := 0.0
		var sa := 0.0
		if _master > 0.002:
			sb = _band_sample(_bt)
		if pumping:
			# (on the beat clock, so the band's kick lands on the stroke)
			_stroke = fmod(_bt, BEAT)
		if pumping and not _stroke_rec:
			# The stroke's thump, with its 2nd and 3rd harmonics so TV and
			# laptop speakers (which can't play 46 Hz) still carry it, and a
			# short hydraulic "chuff" on top
			# (each part's left out once it has died away to nothing, which
			# is most of the stroke: this loop is the dearest script in a frame)
			if _stroke < 0.55:
				var env := exp(-_stroke * 13.0)
				s += (sin(TAU * 46.0 * _stroke) * 0.3 + sin(TAU * 92.0 * _stroke) * 0.2 + sin(TAU * 138.0 * _stroke) * 0.12) * env
				if _stroke < 0.16:
					s += (randf() * 2.0 - 1.0) * sin(TAU * 1400.0 * _stroke) * exp(-_stroke * 55.0) * 0.14
					s += (randf() * 2.0 - 1.0) * exp(-_stroke * 45.0) * 0.05
		if rattle > 0.01 and not _rattle_rec:
			# A loose clamp chatters in bursts; keep it audible, never harsh
			var want := 0.5 + 0.5 * sin(TAU * (6.0 + rattle * 9.0) * _t)
			_gate += (want - _gate) * 0.002
			s += (randf() * 2.0 - 1.0) * _gate * r2 * 0.16
			# ...and clicks you can hear on any speaker: metal on metal
			var click := exp(-fmod(_t * (6.0 + rattle * 9.0) * 2.0, 1.0) * 30.0)
			s += sin(TAU * 420.0 * _t) * click * r2 * 0.14
		# The poker: a petrol drive unit droning, the head chattering in the mix
		_rum += ((0.0 if _poker_rec else rumble) - _rum) * 0.0008
		if _rum > 0.005:
			_rph += dt * (95.0 + 75.0 * rumble_pitch)
			var saw := fmod(_rph, 1.0) * 2.0 - 1.0
			var chatter := 0.6 + 0.4 * sin(TAU * (23.0 - 9.0 * rumble_pitch) * _t)
			s += (saw * 0.07 + (randf() * 2.0 - 1.0) * 0.025 * (1.0 - rumble_pitch)) * _rum * chatter
		for e in hits:
			var a: float = e[1] + f * dt
			var kind: String = e[0]
			if e[2]:
				var wa := _whistle_on(e[3], a)
				if wa > 0.0:
					var w := sin(TAU * (2850.0 + 60.0 * sin(TAU * 32.0 * a)) * a) * 0.07 * wa
					if e[4]:
						sa += w
					else:
						s += w
				continue
			var s0 := s
			match kind:
				"bang":
					s += ((randf() * 2.0 - 1.0) * 0.6 + sin(TAU * 38.0 * a) * 0.3 + sin(TAU * 110.0 * a) * 0.3) * exp(-a * 4.5)
				"clank":
					s += (sin(TAU * 780.0 * a) + 0.6 * sin(TAU * 1270.0 * a)) * exp(-a * 16.0) * 0.3
				"clang":
					s += (sin(TAU * 420.0 * a) + 0.7 * sin(TAU * 1130.0 * a) + 0.4 * sin(TAU * 1870.0 * a)) * exp(-a * 5.0) * 0.28
				"tink":
					s += sin(TAU * 2600.0 * a) * exp(-a * 30.0) * 0.18
				"thunk":
					s += (sin(TAU * 70.0 * a) * 0.45 + sin(TAU * 140.0 * a) * 0.25 + sin(TAU * 210.0 * a) * 0.1) * exp(-a * 9.0)
				"hiss":
					if a < 0.6:
						_hiss += ((randf() * 2.0 - 1.0) - _hiss) * 0.3
						s += _hiss * (0.6 - a) * 0.25
				"buzz":
					if a < 0.2:
						s += (1.0 if fmod(a * 110.0, 1.0) < 0.5 else -1.0) * 0.1
				"knock":
					s += (sin(TAU * 140.0 * a) + 0.5 * sin(TAU * 360.0 * a)) * exp(-a * 28.0) * 0.35
				"ring":
					s += (sin(TAU * 1650.0 * a) + 0.6 * sin(TAU * 2480.0 * a)) * exp(-a * 6.0) * 0.16
				"thud":
					s += (sin(TAU * 90.0 * a) * 0.35 + sin(TAU * 180.0 * a) * 0.2) * exp(-a * 22.0)
				"beep":
					if a < 0.25:
						s += (1.0 if fmod(a * 1100.0, 1.0) < 0.5 else -1.0) * 0.035
				"horn":
					# The tower crane's warning horn, far up: two long blasts of a hoarse two-tone
					if a < 0.5 or (a > 0.75 and a < 1.25):
						var hb := fmod(a, 0.75)
						var env := minf(1.0, hb * 30.0) * minf(1.0, (0.5 - hb) * 20.0)
						s += ((1.0 if fmod(a * 415.0, 1.0) < 0.5 else -1.0) * 0.5 + (1.0 if fmod(a * 523.0, 1.0) < 0.5 else -1.0) * 0.5) * env * 0.04
				"radio":
					# A two-way radio's squelch click before a call
					if a < 0.12:
						s += (randf() * 2.0 - 1.0) * exp(-a * 25.0) * 0.06
				"whip":
					s += ((randf() * 2.0 - 1.0) * 0.5 * exp(-a * 7.0) + sin(TAU * 55.0 * a) * 0.4 * exp(-a * 5.0))
				"scrape":
					if a < 0.26:
						_scr += ((randf() * 2.0 - 1.0) - _scr) * 0.08
						s += _scr * sin(a / 0.26 * PI) * 0.22
				"plop":
					s += sin(TAU * (520.0 - 900.0 * a) * a) * exp(-a * 30.0) * 0.12
				"chime":
					s += (sin(TAU * 1568.0 * a) * 0.14 + sin(TAU * 2093.0 * a) * 0.08) * exp(-a * 6.0)
				"sign_chat":
					# Hand-sign bleeps: a pip for a chat line...
					s += _pip(a, 0.0, 1760.0, 0.06) * 0.07
				"sign_call":
					# ...two rising pips when someone's being called...
					s += (_pip(a, 0.0, 1320.0, 0.07) + _pip(a, 0.11, 1760.0, 0.07)) * 0.08
				"sign_alarm":
					# ...three quick hard ones for an alarm...
					s += (_pip(a, 0.0, 2200.0, 0.05, true) + _pip(a, 0.08, 2200.0, 0.05, true) + _pip(a, 0.16, 2200.0, 0.05, true)) * 0.06
				"sign_gold":
					# ...a little rising run for a big moment...
					s += (_pip(a, 0.0, 1318.5, 0.07) + _pip(a, 0.07, 1661.2, 0.07) + _pip(a, 0.14, 1975.5, 0.12)) * 0.08
				"sign_thanks":
					# ...a soft two-tone "ta"...
					s += (_pip(a, 0.0, 1568.0, 0.06) + _pip(a, 0.09, 1174.7, 0.09)) * 0.07
				"sign_slip":
					# ...and a crackle of static for a bot that's switched off
					if a < 0.22:
						s += (randf() * 2.0 - 1.0) * (0.5 + 0.5 * sin(TAU * 31.0 * a)) * 0.035
				"birds":
					# A few quick rising chirps, the way the lorikeets
					# turn up once the site goes quiet
					for c0 in BIRD_CHIRPS:
						var u: float = a - c0
						if u > 0.0 and u < 0.09:
							s += sin(TAU * (3000.0 + 9000.0 * u) * u) * sin(u / 0.09 * PI) * 0.06
				"ding":
					s += sin(TAU * 988.0 * a) * exp(-a * 3.5) * 0.2 + sin(TAU * 1318.0 * a) * exp(-a * 4.0) * 0.14
				"bleep", "bleep_s":
					# The TV censor's 1 kHz bleep over the leading hand's language
					var bl := 0.42 if kind == "bleep" else 0.2
					if a < bl:
						s += sin(TAU * 1000.0 * a) * minf(1.0, minf(a, bl - a) * 120.0) * 0.2
			if e[4]:
				sa += s - s0
				s = s0
		var dip := 1.0 - DUCK * _duck
		_duck = maxf(0.0, _duck - dt / DUCK_T)
		s = (s * _g_site + sb * _g_band) * dip + sa * _g_alert
		# Soft limiter so stacked sounds never clip into a wall of noise
		s = tanh(s * 1.1) * 0.85
		buf[f] = Vector2(s, s)
	for e in _events:
		e[1] += n * dt
	_events = _events.filter(func(e): return e[1] < 2.0)
	return buf
