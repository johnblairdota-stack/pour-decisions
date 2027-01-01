## The Brisbane fly-over behind the crew page (John, 29 Nov): once the high open's still has had its
## look, the film of the 1:1 Brisbane model (tools/city/flyover.py, with its place tags baked in by
## flyover_labels.py) plays full screen behind the join code and the trade and seat pick, under every
## page. It cross-fades in as the still eases off, loops (dipping to the live river cruise for a
## moment at the seam), and fades off as the crew moves on to the tower cards. It's only a
## background: nothing waits on it, so there's nothing to skip.
## Not on test runs (main.gd only asks for it when the crew page leads on to the tower cards).
## The film: assets/open/brisbane_flyover.ogv, made from the project's
## brisbane_flyover_popups_v2_28nov.mp4 with
##   ffmpeg -i <mp4> -an -c:v libtheora -q:v 3 -pix_fmt yuv420p brisbane_flyover.ogv
## (1280 x 720, 24 fps, 27 s, about 15 MB: the same size and rate as the Spire fly-in's film).
extends RefCounted

const VIDEO := "res://assets/open/brisbane_flyover.ogv"
const LEN := 27.0         # s, the film's length (if the stream can't say)
const IN_T := 2.0         # s: it fades up over this
const OUT_T := 1.0        # s: and off over this when the crew moves on
const SEAM_T := 0.8       # s: the dip at the loop's seam, each side

var layer: CanvasLayer
var _clip: Control
var _v: VideoStreamPlayer
var _a := 0.0             # how much of it's up
var _len := LEN

static func available() -> bool:
	return ResourceLoader.exists(VIDEO)

## Each frame on the front end. `want`: the crew page is up and the high open's going or gone.
## Returns false once it has faded off and freed itself (main.gd drops it then).
func update(parent: Node, delta: float, want: bool) -> bool:
	if layer == null:
		if not want:
			return false
		_make(parent)
	_a = move_toward(_a, 1.0 if want else 0.0, minf(delta, 0.1) / (IN_T if want else OUT_T))
	if not _v.is_playing():
		_v.play()       # (off the end: round again)
	var p := _v.stream_position
	var seam := smoothstep(0.0, SEAM_T, p) * (1.0 - smoothstep(_len - SEAM_T, _len, p))
	_v.modulate.a = _a * seam
	_fit()
	if _a <= 0.0 and not want:
		layer.queue_free()
		layer = null
		return false
	return true

func _make(parent: Node) -> void:
	layer = CanvasLayer.new()
	layer.layer = -1        # (under every page, over the high open's still and the 3D)
	parent.add_child(layer)
	_clip = Control.new()
	_clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_clip)
	_v = VideoStreamPlayer.new()
	_v.add_to_group("film")   # (the replay recorder eases off while one plays: replay_rec.gd)
	_v.stream = load(VIDEO)
	_v.expand = true
	_v.volume_db = -80.0    # (it's silent: the place's own sound plays under it)
	_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_v.modulate.a = 0.0
	_clip.add_child(_v)
	_v.play()
	var l := _v.get_stream_length()
	if l > 1.0:
		_len = l
	_fit()

## Fitted to cover the screen, kept 16:9 and centred (a 16:10 screen loses a little each side).
func _fit() -> void:
	var vs: Vector2 = _clip.size
	if vs.x <= 0.0 or vs.y <= 0.0:
		return
	var s := maxf(vs.x / 16.0, vs.y / 9.0)
	_v.size = Vector2(16.0, 9.0) * s
	_v.position = (vs - _v.size) * 0.5
