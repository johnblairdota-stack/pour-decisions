## The boom truck card's fly-in (John, 28 Dec 2026: film the fly-ins; Bowen Hills had none). A film
## through the Blender model of Brisbane (tools/blender/spire/render_film.py tower=bowen): out of the
## cloud over the city and down to the dig beside the Showgrounds, off Gregory Tce. It plays over the
## card's picture before the job's built. When it lands (or a person presses A), `landed` fires, the
## job is built behind its last frame, and the film fades off onto the dig.
## Bowen Hills has no floor pick and its dig isn't in the model, so nothing flies under the film: it
## ends looking down over the lot from the street, and the game's own camera takes it from there.
extends CanvasLayer

const PATH := "res://assets/fly/bowen.ogv"
const IN_T := 0.6       # s: the film fades up over the card's picture
const OUT_T := 1.2      # s: it fades off onto the dig once the job's built
const SKIP_T := 0.4     # s in before A skips it (so the A that played the card doesn't)

signal landed

var game = null
var _video: VideoStreamPlayer
var _t := 0.0
var _out := -1.0        # s since it started fading off (-1: still playing)
var _landed := false

static func ready() -> bool:
	return ResourceLoader.exists(PATH)

func _ready() -> void:
	layer = 91                # (over the card's picture, which tower_hand.gd leaves up on 90)
	_video = VideoStreamPlayer.new()
	_video.add_to_group("film")   # (the replay recorder eases off while one plays: replay_rec.gd)
	_video.stream = load(PATH)
	_video.expand = true
	_video.volume_db = -80.0
	_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_video.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_video.modulate.a = 0.0
	_video.finished.connect(_land)
	add_child(_video)
	_video.play()

func _process(delta: float) -> void:
	_t += minf(delta, 0.1)
	if _out < 0.0:
		_video.modulate.a = clampf(_t / IN_T, 0.0, 1.0)
		if _t > SKIP_T and game != null and bool(game.get("_human_a")):
			_land()
		return
	# (the job's built behind it by now: the card's picture under it goes at once, the film fades off)
	_out += minf(delta, 0.1)
	_video.modulate.a = 1.0 - clampf(_out / OUT_T, 0.0, 1.0)
	if _out >= OUT_T:
		queue_free()

## Landed or skipped: hold the frame on the screen, and the job's built behind it.
func _land() -> void:
	if _landed:
		return
	_landed = true
	_video.paused = true
	_video.modulate.a = 1.0
	landed.emit()
	# (a frame for the job to build in before it starts to fade)
	await get_tree().process_frame
	_out = 0.0
