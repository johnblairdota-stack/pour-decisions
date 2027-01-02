extends RefCounted

## The Spire column swinging on the hook while it's wedged (John, 2 Jan: "yes on spire wedge
## tapping": a wedge tapped while the column's still swinging fails to seat and needs another tap).
##
## On the install day (mast_erect.gd) the column hangs on the crane from the moment it's landed on
## its mark till its wedges are in; on a crane climb day (mast_climb.gd) from when it's set back on
## its feet till its wedges are in. Hanging on the hook, it never stands quite still: the wind and
## the crane move it, a few centimetres at the foot, in gusts with calm spells between. A wedge only
## seats with the column steady. Tapped while it's swinging, the wedge bounces out (no count, no
## pay, and the knock sets it swinging a bit more), and it wants another tap once it's steadied.
## Each wedge that does seat takes some of the swing out, and the legs on their pads damp it too.
##
## The prompt says "swinging, wait" in words (never colour only) while it swings, and the column is
## seen to swing. Bots mostly wait for a calm spell, but now and then rush a tap and botch it.
##
## Used by mast_erect.gd and mast_climb.gd: each makes one, calls start() when the column's hanging
## free, damp() when something takes some of the swing out, update() every frame, tap() when a wedge
## blow lands (true: it seated), and stop() once the wedges are all in.

const SpireSite := preload("res://scripts/spire_site.gd")

const PERIOD := 2.6         # s for one swing there and back
const SEAT := 0.018         # m at the foot: steadier than this and a wedge seats
const CALM := 0.006         # m the swing settles to in a calm spell
const GUST := 0.075         # m it swings in a full gust, undamped
const FOLLOW := 0.9         # how quickly the swing follows the gusts (per s)
const KNOCK := 0.03         # m a botched blow adds to the swing
const SURGE := 0.05         # m it swings in the gust that comes as someone starts on the wedges
const AGAIN := 0.35         # chance another gust comes after a wedge seats
const GIVE_UP_T := 30.0     # s on the wedges before the gusts die right off (a run that can't stall)

var game
var on := false
var amp := 0.0              # m the foot swings either way now
var damp_k := 1.0           # what's left of the gusts' swing after the legs and the wedges seated
var rush := false           # a bot's next blow won't wait for it to steady
var _t := 0.0
var _gust_t := 0.0          # where in the gust cycle it is (random start, so no two days match)
var _wedge_t := 0.0
var _seed := 0.0
var _surge_t := 0.0         # s left of a gust that's on now
var _met := ""              # the wedge step someone's already met the gust on

func _init(g) -> void:
	game = g

## The column's hanging free on the hook: it starts to swing, `a` m at the foot.
func start(a := 0.06) -> void:
	on = true
	amp = a
	damp_k = 1.0
	_t = 0.0
	_wedge_t = 0.0
	_gust_t = randf() * 40.0
	_seed = randf() * TAU
	rush = randf() < 0.4
	_surge_t = 0.0
	_met = ""

## Someone's at the wedges of step `id` to drive them: the first time, a gust (or the crane easing the
## slings) sets it swinging, so the rule's always met (PC films, 2 Jan: by the time anyone reached
## the wedges it had settled, and no one ever saw it swing).
func at_wedges(id: String) -> void:
	if not on or _met == id:
		return
	_met = id
	rush = randf() < 0.4
	_gust(randf_range(3.0, 5.0))

func _gust(t: float) -> void:
	_surge_t = t
	var wind := 1.0
	if game.climb != null:
		wind = clampf(float(game.climb.wind_gust) / 30.0, 0.8, 1.3)
	amp = maxf(amp, SURGE * wind)

## Something's taken a share of the swing out (the legs out on their pads, a wedge seated).
func damp(k: float) -> void:
	damp_k *= k
	amp *= k

## The wedges are all in: it stands still, plumb under the hook.
func stop() -> void:
	if on:
		on = false
		amp = 0.0
		_pose(0.0, 0.0)

func steady() -> bool:
	return not on or amp < SEAT


## Every frame. `wedging`: someone's on the wedges now (so the give-up clock runs).
func update(delta: float, wedging := false) -> void:
	if not on:
		return
	_t += delta
	_gust_t += delta
	if wedging:
		_wedge_t += delta
	# (gusts come and go: two slow waves that only add up to a real gust now and then, with calm spells
	# between long enough for a couple of blows. Stronger when the climb's wind is up)
	var g := maxf(0.0, sin(_gust_t * 0.42) * 0.7 + sin(_gust_t * 0.19 + 1.7) * 0.6)
	var wind := 1.0
	if game.climb != null:
		wind = clampf(float(game.climb.wind_gust) / 30.0, 0.6, 1.4)
	var want := CALM + GUST * clampf(g, 0.0, 1.0) * wind * damp_k
	if _surge_t > 0.0:
		_surge_t -= delta
		want = maxf(want, SURGE)
	if _wedge_t > GIVE_UP_T:
		want = CALM
		_surge_t = 0.0
	amp = lerpf(amp, want, clampf(FOLLOW * delta, 0.0, 1.0))
	var w := TAU / PERIOD
	_pose(amp * sin(_t * w), amp * 0.45 * sin(_t * w * 1.31 + _seed))

## A wedge blow's landed. True if it seated; false if it bounced out because the column's swinging
## (and the knock sets it swinging a bit more).
func tap() -> bool:
	if steady():
		if on:
			if game.autotest:
				print("[autotest]     wedge seated: column steady, %.0f mm at the foot" % (amp * 1000.0))
			damp(0.9)
			# (and now and then another gust catches it before the next one)
			if randf() < AGAIN and _wedge_t < GIVE_UP_T:
				_gust(randf_range(2.0, 3.0))
		return true
	amp += KNOCK
	rush = false
	return false

## Whether a bot on the wedges should swing at it now: when it's steady, or if it's rushing.
func bot_go() -> bool:
	return steady() or rush

## The "DIDN'T SEAT" pop at `at`, slid sideways off any HUD card it would print under, and in off the
## screen's edge (PC films, 2 Jan: the job card's edge cut it off, and it's the words that explain the
## rule). The pops step round each other but not round the cards, so it's moved here, once, as it's made.
func miss_pop(at: Vector3) -> void:
	const TEXT := "DIDN'T SEAT · STILL SWINGING"
	game.pop(TEXT, at, Color("ffc72c"))
	var wl = game.world_labels
	if wl == null or game.hud == null or not game.hud.has_method("keep_out_rects"):
		return
	var l: Label3D = null
	for c in wl._pops:
		if c.visible and c.text == TEXT:
			l = c
	if l == null:
		return
	var cam: Camera3D = game.view_cam(l.global_position)
	var vs: Vector2 = game.get_viewport().get_visible_rect().size
	var screen := Rect2(Vector2.ZERO, vs).grow(-8.0)
	var rects: Array = game.hud.keep_out_rects()
	# (judged at its full size: it's made small and grows)
	var k := clampf(cam.global_position.distance_to(l.global_position) / 15.0, 0.5, 3.0)
	var s0 := l.scale
	l.scale = Vector3.ONE * k
	var right := cam.global_transform.basis.x
	var from := l.position
	for _i in 16:
		var r: Rect2 = wl._label_rect(l)
		if r.size.x <= 0.0:
			break
		var dir := 0.0
		for q in rects:
			if r.grow(6.0).intersects(q):
				dir = signf(r.get_center().x - (q as Rect2).get_center().x)
				if dir == 0.0:
					dir = 1.0 if r.get_center().x < vs.x * 0.5 else -1.0
				break
		if dir == 0.0 and not screen.encloses(r):
			dir = 1.0 if r.get_center().x < vs.x * 0.5 else -1.0
		if dir == 0.0:
			break
		l.position += right * dir * 0.3 * k
	l.scale = s0
	if game.autotest:
		print("[autotest]     wedge miss pop slid %.1f m clear of the HUD (%d cards)" % [l.position.distance_to(from), rects.size()])

## The column (main.gd's _spire_mast, its origin at the foot) turned about its top, which stays on the
## hook, so its foot is off by (x, z) m.
func _pose(x: float, z: float) -> void:
	var n: Node3D = game._spire_mast
	if n == null or not is_instance_valid(n):
		return
	var l: float = maxf(1.0, float(game._col_len))
	var top: Vector3 = n.position + n.basis * Vector3(0, l, 0)
	# (the top's always over the opening's middle, under the hook)
	var m: Vector2 = SpireSite.mast_xz()
	top = Vector3(m.x, top.y, m.y)
	var b := Basis.IDENTITY
	if x != 0.0 or z != 0.0:
		# (the column's axis from the top down to the displaced foot)
		var down := Vector3(x, -l, z).normalized()
		b = Basis(Quaternion(Vector3.DOWN, down))
	n.basis = b
	n.position = top - b * Vector3(0, l, 0)
