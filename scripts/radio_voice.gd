## Radio calls: the sound of someone talking over a two-way radio, with no
## words (John, 28 Nov: no voices, the people on the couch do the talking; the
## words show on screen). say() picks a take by how long the line is:
## res://sounds/radio/chatter_<short|medium|long>_<1..3>.ogg (tools/sounds/).
## An answer (`after` > 0, the crane op) is pitched a touch lower, so it's
## another person. One radio: a new call cuts off the one still going.
extends Node

const RADIO_DB := -4.0
var _pl: AudioStreamPlayer
var _takes := {}            # "short", "medium", "long" -> [AudioStream, ...]
var _queue: Array = []      # [s from now, AudioStream, dB, pitch] answers waiting their turn

func _ready() -> void:
	_pl = AudioStreamPlayer.new()
	add_child(_pl)
	for k in ["short", "medium", "long"]:
		var got: Array = []
		for i in range(1, 4):
			var path := "res://sounds/radio/chatter_%s_%d.ogg" % [k, i]
			if ResourceLoader.exists(path):
				got.append(load(path))
		_takes[k] = got

static func size_of(text: String) -> String:
	var words := text.strip_edges().split(" ", false).size()
	return "short" if words <= 2 else ("medium" if words <= 5 else "long")

## There's a recording for a line like this.
func has_line(text: String) -> bool:
	return not (_takes.get(size_of(text), []) as Array).is_empty()

func _pick(text: String) -> AudioStream:
	var got: Array = _takes.get(size_of(text), [])
	return null if got.is_empty() else got.pick_random()

## Say a line on the radio now (`after` s from now: an answer, once the call's done).
func say(text: String, db: float, after := 0.0) -> void:
	var st := _pick(text)
	if st == null:
		return
	if after > 0.0:
		_queue.append([after, st, db, 0.9])
		return
	_play(st, db, randf_range(0.97, 1.05))

func _play(st: AudioStream, db: float, pitch: float) -> void:
	_pl.stop()
	_pl.stream = st
	_pl.pitch_scale = pitch
	_pl.volume_db = db + RADIO_DB
	_pl.play()

## Roughly how long a line like this takes, s (0 with no recording).
func length(text: String) -> float:
	var got: Array = _takes.get(size_of(text), [])
	return 0.0 if got.is_empty() else (got[0] as AudioStream).get_length()

func _process(delta: float) -> void:
	if _queue.is_empty():
		return
	for q in _queue:
		q[0] -= delta
	var due := _queue.filter(func(q): return q[0] <= 0.0)
	_queue = _queue.filter(func(q): return q[0] > 0.0)
	for q in due:
		_play(q[1], q[2], q[3])
