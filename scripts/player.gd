## A co-op player: a chibi that walks the working deck, climbs the tower
## ladder, works the pump at ground level, carries parts, and uses stations.
##
## Controls are four face buttons and a stick, like a phone controller:
##   A = use / pick up / hold to work     B = drop / step off / leave
##   X = second action                    Y = special (slowly, emergency)
## What to press is shown as a pulsing button glyph over the player's head,
## with a ring that fills for hold actions.
extends Node3D

const CrewInfo := preload("res://scripts/roster.gd")
const F := preload("res://scripts/factory.gd")
const LookFx := preload("res://scripts/look_fx.gd")
const Icons := preload("res://scripts/icons.gd")
const CUE := preload("res://shaders/cue.gdshader")
const PILL := preload("res://shaders/pill.gdshader")
const UI := preload("res://scripts/ui.gd")
const Trades := preload("res://scripts/trades.gd")
const BALLOON := preload("res://shaders/balloon.gdshader")
const HandSigns := preload("res://scripts/hand_signs.gd")
const Settings := preload("res://scripts/settings.gd")
const GOLD := Color("ffd23f")

## Cue words the TV leaves off (the phone still shows them): a pressure
## spike is said once, by the gauge close-up with its A and this red A.
const TV_QUIET := ["KILL THE PUMP"]

const BTN := {"action": "A", "leave": "B", "alt": "X", "slow": "Y"}
const BTN_COLORS := {"A": Color("3fe0c5"), "B": Color("ff5a5f"), "X": Color("9b6bff"), "Y": Color("ffc23d")}
## The keyboard key behind each button, for people playing on the keys
const KEYS := {"p1_": {"A": "Space", "B": "Q", "X": "E", "Y": "F"}, "p2_": {"A": "Enter", "B": "Shift", "X": "Ctrl", "Y": "/"}}

var index := 1
var prefix := "p1_"
var tag_color := Color("4fa3ff")
var speed := 6.0
var busy := ""            # station this player is locked into, "" when free
var zone := "deck"        # "deck", "ladder", "ground" or "hoist"
var tool := ""            # "poker" while carrying the vibrator
var held: Node3D = null   # a part being carried (clamp kit, pipe)
var held_kind := ""
var model: Node3D
var hand_r: Node3D
var hand_l: Node3D
var tag: Label3D
var prompt: Label3D       # short status only (heights, counts); actions use cues
var _walk := 0.0
var stepped := false        # a foot came down this frame (main plays the footstep)
## How worn out this crew member is, 0 (fresh) to 1 (cooked). Prototype for
## the smoko mechanic: they slouch, the head hangs and lolls, eyes go heavy,
## arms dangle, sweat drips and they walk slower.
var weary := 0.0
var show_bot_cues := false   # dev: draw a bot's cues as if a person were playing it
var _sweat: CPUParticles3D
var _phase := randf() * 6.0
var _bounce := 0.0
var _moving := false
var run_to := Vector3.INF    # a job running this player somewhere on its own (set each frame)

# Virtual input: the test bot and phone controllers drive these instead of
# the keyboard, so every input source goes through the same code paths.
var ai := false
var ai_move := Vector2.ZERO
var look := Vector2.ZERO        # a phone's second stick, for the camera when knocked off (explore.gd)
var look_drag := Vector2.ZERO   # a phone's look swipe since last frame, in screen widths (explore.gd eats it)
var pedal := Vector2.ZERO       # a phone's pedals when knocked off: x gas, y brake, 0..1
var ai_action := false
var ai_alt := false
var ai_slow := false
var ai_leave := false
var _ai_prev := {"action": false, "alt": false, "slow": false, "leave": false}
var remote_id := -1       # phone controller connection, -1 if none
var touched := false
var char_id := ""
var char_name := ""      # someone has used the keyboard or pad for this player
var bot := false          # a crew bot is driving the virtual input
var role := "":           # the job this chibi does: boom, line, pump, poker, screed, hose
	set(v):
		role = v
		trade = Trades.of_role(v)
		task = String(Trades.ROLE_TASK.get(v, ""))
## The trade this chibi works for the day (trades.gd: "pumpy", "concreter"),
## and the task in it they're on. Each person still starts on their job's task
## and stays there; later stages let them move between their trade's tasks.
var trade := ""
var task := ""
var hurry := false        # bots run for urgent work
var pace := 1.0           # a bot's stick, scaled by how sharp the bots are working (bronze/silver/gold)
## A person who's gone quiet while their job waits gets covered by a crewmate
## (the job's bot brain drives them) until they touch their controls again
var covering := false
var autoplay := false   # test runs' `--play=<job>`: a person whose hands are the bot brain, working from the start
var cover_firm := false   # covered because they were lost, not idle: it's his till the step's done
var cover_gap := 0.0      # seconds their covered job's been unflagged
var lost_t := 0.0         # seconds their job's waited while they were busy somewhere else
var idle_in := 0.0        # seconds since this person last touched their controls
var ring: MeshInstance3D  # a coloured disc under a person's feet
var bubble: Label3D       # a short spoken line ("Clamp coming up!")
var _balloons: Array = []   # {node, t, life, base, phase}: speech balloons floating up
var pts_frac := 0.0       # fractional points still to be awarded (continuous work)

# Button cues, rebuilt every frame by whoever handles this player
var cues: Array = []      # [button, verb, progress, urgent]
var _cue_nodes: Array = []

func setup(i: int, color: Color) -> void:
	index = i
	prefix = "p%d_" % i
	tag_color = color
	model = F.chibi(Color("ff7a1a"), color)
	add_child(model)
	# (a blob shadow at their feet, on Lite: look_fx.gd)
	var blob := LookFx.blob(Vector2(1.0, 1.0))
	add_child(blob)
	add_child(LookFx.contact(Vector2(0.55, 0.55)))
	hand_r = Node3D.new()
	hand_r.position = Vector3(0, -F.HAND, 0)
	model.get_node("ArmR").add_child(hand_r)
	hand_l = Node3D.new()
	hand_l.position = Vector3(0, -F.HAND, 0)
	model.get_node("ArmL").add_child(hand_l)
	tag = F.label3d("P%d" % i, 50, color)
	tag.font = UI.font("head")
	tag.position = Vector3(0, 2.2, 0)
	add_child(tag)
	prompt = F.label3d("", 30, Color.WHITE)
	prompt.position = Vector3(0, 2.0, 0)
	add_child(prompt)
	# Three glyph slots: two from cue(), plus a third a station can add by hand
	# (the truck bay's B: send it back)
	for k in 3:
		var n := Node3D.new()
		var quad := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.95, 0.95)
		quad.mesh = qm
		var m := ShaderMaterial.new()
		m.shader = CUE
		m.render_priority = 30
		quad.material_override = m
		quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(quad)
		var letter := F.label3d("A", 64, Color("0f1b2d"))
		letter.font = UI.font("head")
		letter.outline_size = 0
		letter.render_priority = 31
		letter.pixel_size = 0.0085
		n.add_child(letter)
		# The verb tag: a dark pill with the job's dot, the words on it
		var pill := MeshInstance3D.new()
		pill.mesh = QuadMesh.new()
		var pm := ShaderMaterial.new()
		pm.shader = PILL
		pm.render_priority = 30
		pill.material_override = pm
		pill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(pill)
		var verb := F.label3d("", 44, Color.WHITE)
		verb.font = UI.font("head")
		verb.outline_size = 0
		verb.position = Vector3(0.75, 0, 0)
		verb.render_priority = 31
		n.add_child(verb)
		n.visible = false
		add_child(n)
		# (layer 4: the main views show them; the close-ups and the small
		# views of someone off screen leave them out and show the badge)
		for v in [quad, letter, verb, pill]:
			v.layers = 8
		# Gold: 14 star sparks the moment it goes gold, then a trickle
		var sp := _star_sparks(14, 0.55, true)
		var tr := _star_sparks(5, 0.5, false)
		sp.layers = 8
		tr.layers = 8
		n.add_child(sp)
		n.add_child(tr)
		_cue_nodes.append({"node": n, "mat": m, "letter": letter, "verb": verb, "pill": pill, "pmat": pm, "sparks": sp, "trickle": tr, "pressed_at": -9.0, "was_down": false})
	tag.layers = 2
	prompt.layers = 2
	ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	# (wide and bold: a person finds their own chibi by it at a glance)
	tm.inner_radius = 0.58
	tm.outer_radius = 0.82
	tm.rings = 28
	tm.ring_segments = 4
	ring.mesh = tm
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = color
	ring.material_override = rmat
	ring.scale = Vector3(1, 0.15, 1)
	ring.position.y = 0.05
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	bubble = F.label3d("", 34, Color("0f1b2d"))
	bubble.outline_size = 0
	bubble.modulate = Color("0f1b2d")
	bubble.position = Vector3(0, 2.75, 0)
	bubble.layers = 2
	bubble.render_priority = 20
	var bg := MeshInstance3D.new()
	bg.name = "BubbleBg"
	bg.mesh = QuadMesh.new()
	var bgm := ShaderMaterial.new()
	bgm.shader = BALLOON
	bgm.render_priority = 19
	bg.material_override = bgm
	bg.layers = 2
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bg.position = Vector3(0, 0, -0.01)
	bubble.no_depth_test = true
	bubble.add_child(bg)
	bubble.visible = false
	add_child(bubble)
	_sweat = CPUParticles3D.new()
	_sweat.amount = 6
	_sweat.lifetime = 0.7
	_sweat.emitting = false
	_sweat.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	_sweat.emission_sphere_radius = 0.2
	_sweat.direction = Vector3(0, 1, 0)
	_sweat.spread = 50.0
	_sweat.initial_velocity_min = 0.4
	_sweat.initial_velocity_max = 0.8
	_sweat.gravity = Vector3(0, -5, 0)
	var dm := SphereMesh.new()
	dm.radius = 0.035
	dm.height = 0.09
	dm.radial_segments = 6
	dm.rings = 3
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.6, 0.85, 1.0, 0.85)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.material = dmat
	_sweat.mesh = dm
	_sweat.position = Vector3(0, 1.68, 0)
	model.add_child(_sweat)

static var _star_tex: Texture2D

## The Site Kit's gold star sparks (the phone throws the same ones).
func _star_sparks(amount: int, life: float, burst: bool) -> CPUParticles3D:
	var sp := CPUParticles3D.new()
	sp.amount = amount
	sp.lifetime = life
	sp.emitting = false
	sp.one_shot = burst
	sp.explosiveness = 1.0 if burst else 0.0
	sp.local_coords = true
	sp.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	sp.emission_sphere_radius = 0.42
	sp.direction = Vector3(0, 1, 0)
	sp.spread = 180.0
	sp.initial_velocity_min = 1.4 if burst else 0.5
	sp.initial_velocity_max = 2.4 if burst else 0.9
	sp.damping_min = 2.0
	sp.damping_max = 3.0
	sp.gravity = Vector3(0, -1.5, 0)
	sp.angle_min = 0.0
	sp.angle_max = 90.0
	sp.angular_velocity_min = -240.0
	sp.angular_velocity_max = 240.0
	sp.scale_amount_min = 0.7
	sp.scale_amount_max = 1.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	sp.scale_amount_curve = curve
	var qm := QuadMesh.new()
	qm.size = Vector2(0.16, 0.16)
	var spm := StandardMaterial3D.new()
	spm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	spm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spm.albedo_color = UI.GOLD
	if _star_tex == null:
		_star_tex = UI.star_texture(48)
	spm.albedo_texture = _star_tex
	spm.no_depth_test = true
	spm.render_priority = 32
	qm.material = spm
	sp.mesh = qm
	sp.layers = 2
	return sp

# ------------------------------------------------------------------ who's driving

## Who is driving this chibi: a person (keyboard, pad or phone) or a bot.
func driver() -> Dictionary:
	return {"index": index, "prefix": prefix, "color": tag_color, "ai": ai, "bot": bot, "remote_id": remote_id, "touched": touched, "char": char_id, "autoplay": autoplay}

func set_driver(d: Dictionary) -> void:
	index = d["index"]
	prefix = d["prefix"]
	tag_color = d["color"]
	ai = d["ai"]
	bot = d["bot"]
	remote_id = d["remote_id"]
	touched = d["touched"]
	autoplay = bool(d.get("autoplay", false))   # (a test run's --play seat: the person's, so it goes where they go)
	if d.get("char", "") != "":
		set_char(d["char"])
	ai_move = Vector2.ZERO
	ai_action = false
	ai_alt = false
	ai_slow = false
	ai_leave = false
	_ai_prev = {"action": false, "alt": false, "slow": false, "leave": false}
	hurry = false
	refresh_tag()

## Becomes one of the named crew (look and name).
func set_char(id: String) -> void:
	char_id = id
	var info: Dictionary = CrewInfo.char_info(id)
	char_name = info["name"]
	F.dress(model, info)
	refresh_tag()

## The climb-day stations a player's tag names while they're on them.
const BUSY_TAG := {"dogman": "DOGMAN", "tag": "LINE 1", "tag2": "LINE 2", "rigger": "RIGGER", "mate": "BOLTING"}
var _tag_busy := ""

## Button -> key name for someone playing on this keyboard (no phone, no
## pad plugged in), so help can say which key; empty otherwise.
func key_names() -> Dictionary:
	if bot or remote_id > 0 or not Input.get_connected_joypads().is_empty() or not KEYS.has(prefix):
		return {}
	var k: Dictionary = KEYS[prefix].duplicate()
	k["stick"] = "WASD" if prefix == "p1_" else "arrows"
	return k

func refresh_tag() -> void:
	if tag == null:
		return
	_hat_icon()
	# (on a climb-day station the job's on the tag too, for as long as they're on it)
	var job: String = BUSY_TAG.get(busy, "")
	_tag_busy = busy
	if bot:
		tag.text = char_name.to_lower() + ("  · " + job.to_lower() if job != "" else "")
		tag.modulate = Color(0.85, 0.9, 0.97, 0.75)
		tag.font_size = 30
		ring.visible = false
	else:
		tag.text = "P%d · %s" % [index, job if job != "" else char_name]
		tag.modulate = tag_color
		tag.font_size = 44
		ring.visible = true
		(ring.material_override as StandardMaterial3D).albedo_color = tag_color

var hat_icon := ""        # a climb-day trade's icon instead of the job's (climb_hats.gd), or ""

## The job's icon on the front of the hard hat, so the job reads even where
## the hat's colour doesn't.
func _hat_icon() -> void:
	if model == null or role == "":
		return
	var head: Node3D = model.get_node_or_null("Head")
	if head == null:
		return
	var s: Sprite3D = head.get_node_or_null("HatIcon")
	if s == null:
		s = Sprite3D.new()
		s.name = "HatIcon"
		# Big on the hat
		# (always turned to the camera, painted over the dome, so it reads
		# whichever way they're facing)
		s.pixel_size = 0.0068
		s.position = Vector3(0, 0.27, 0.0)
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.no_depth_test = true
		s.render_priority = 3
		s.shaded = false
		s.double_sided = false
		head.add_child(s)
	s.texture = Icons.outlined(hat_icon if hat_icon != "" else role, 96)
	s.modulate = Color.WHITE
## Said out loud, as a hand sign (hand_signs.gd): a round sign over their
## head with a picture and a word, its colour by how much it matters, and
## a bleep for each kind. Never a voice: the couch does the talking. One
## sign per head; a new one replaces the last.
func bark(text: String, seconds := 1.8) -> void:
	var world := get_parent()
	if world == null:
		return
	var sg: Dictionary = HandSigns.read(text)
	var kind: String = sg["kind"]
	# (a bot's chatter holds off while a person has something urgent on,
	# or the screen's already got its fill of signs: alarms still go up)
	if bot and kind != "alarm" and world.has_method("bots_quiet") and world.bots_quiet():
		return
	var st: Dictionary = HandSigns.KINDS[kind]
	var b: Label3D = bubble.duplicate()
	var word: String = sg["word"]
	b.text = word
	b.font = UI.font("head")
	b.font_size = int(st["size"])
	b.modulate = st["ink"]
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var px := b.font.get_string_size(word, HORIZONTAL_ALIGNMENT_CENTER, -1, b.font_size) if word != "" else Vector2(0, b.font_size)
	# The picture on the left, the word after it, in a pill round both
	var ic_px := float(b.font_size) * 1.5
	var has_icon: bool = sg["icon"] != ""
	var gap := 0.12 if word != "" and has_icon else 0.0
	var ic := ic_px * b.pixel_size if has_icon else 0.0
	var pad := Vector2(0.14, 0.12)
	var box := Vector2(ic + gap + px.x * b.pixel_size, maxf(ic, px.y * b.pixel_size)) + pad * 2.0
	var tail := 0.16
	# (the label's origin is the middle of its text: push the text right so
	# the whole sign, picture and word, is centred on it)
	b.offset = Vector2((ic + gap) * 0.5 / b.pixel_size, 0)
	var bg: MeshInstance3D = b.get_node("BubbleBg")
	var qm := QuadMesh.new()
	qm.size = Vector2(box.x, box.y + tail)
	bg.mesh = qm
	bg.position = Vector3(0, -tail * 0.5, -0.01)
	var mat: ShaderMaterial = (bg.material_override as ShaderMaterial).duplicate()
	mat.set_shader_parameter("size", box)
	mat.set_shader_parameter("tail", tail)
	mat.set_shader_parameter("radius", box.y * 0.5)
	mat.set_shader_parameter("fill", st["fill"])
	mat.set_shader_parameter("edge", sg.get("edge", st["edge"]))
	mat.set_shader_parameter("edge_w", 0.05)
	bg.material_override = mat
	if has_icon:
		var spr := Sprite3D.new()
		spr.texture = HandSigns.icon(sg["icon"], kind)
		spr.pixel_size = ic / 96.0
		spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		spr.no_depth_test = true
		spr.render_priority = 21
		spr.layers = 2
		spr.shaded = false
		spr.position = Vector3(-box.x * 0.5 + pad.x + ic * 0.5, 0, 0.01)
		b.add_child(spr)
	b.visible = true
	world.add_child(b)
	b.global_position = global_position + Vector3(0, 2.6, 0)
	var life: float = maxf(float(st["life"]), seconds if kind in ["alarm", "slip", "call"] else 0.0)
	# One sign per head: the last one goes
	for old in _balloons:
		if is_instance_valid(old["node"]):
			(old["node"] as Node).queue_free()
	_balloons.clear()
	_balloons.append({"node": b, "mat": mat, "h": box.y + tail, "t": 0.0, "life": life + 0.3, "base": b.global_position, "phase": randf() * TAU, "kind": kind})
	var sfx = world.get("sfx")
	if sfx != null:
		sfx.hit("sign_" + kind)

func _update_balloons(delta: float, cam_pos: Vector3) -> void:
	# Each balloon sits above the newer ones under it, however many lines
	# they run to, so a long line never covers a short one
	var stack := 0.0
	for i in range(_balloons.size() - 1, -1, -1):
		var en: Dictionary = _balloons[i]
		en["stack"] = stack
		stack += float(en.get("h", 0.6)) + 0.08
	for e in _balloons.duplicate():
		var b: Label3D = e["node"]
		if not is_instance_valid(b):
			_balloons.erase(e)
			continue
		e["t"] = float(e["t"]) + delta
		var t: float = e["t"]
		var life: float = e["life"]
		var bk := clampf(b.global_position.distance_to(cam_pos) / 15.0, 0.8, 2.2) if cam_pos != Vector3.ZERO else 1.0
		# Floats up with a little bob, the way a balloon does, following its owner
		var base: Vector3 = global_position + Vector3(0, 2.4 + 0.25 * bk, 0)
		var sway := Vector3(0.12 * sin(t * 2.2 + float(e["phase"])), 0, 0)
		if e.get("kind", "") == "alarm":
			# (an alarm shakes)
			sway = Vector3(0.06 * sin(t * 47.0), 0.03 * sin(t * 39.0), 0)
		var rise := maxf(minf(0.55 * t, 0.5), float(e.get("stack", 0.0)))
		e["rise"] = lerpf(float(e.get("rise", rise)), rise, minf(1.0, delta * 10.0))
		b.global_position = base + Vector3(0, float(e["rise"]) + float(e.get("h", 0.6)) * 0.5, 0) * bk + sway * bk
		var grow := minf(1.0, t * 7.0)
		var k := bk * (0.5 + 0.5 * grow)
		if t > life - 0.14:
			# Pop!
			var u := (t - (life - 0.14)) / 0.14
			k *= 1.0 + 0.6 * u
			b.modulate.a = 1.0 - u
			(e["mat"] as ShaderMaterial).set_shader_parameter("alpha", 1.0 - u)
			if not e.has("popped"):
				e["popped"] = true
				_pop_burst(b.global_position)
		b.scale = Vector3.ONE * k
		if t >= life:
			b.queue_free()
			_balloons.erase(e)

func _pop_burst(at: Vector3) -> void:
	var world := get_parent()
	if world == null:
		return
	var sp := CPUParticles3D.new()
	sp.one_shot = true
	sp.amount = 10
	sp.lifetime = 0.35
	sp.explosiveness = 1.0
	sp.spread = 180.0
	sp.initial_velocity_min = 1.2
	sp.initial_velocity_max = 2.2
	sp.gravity = Vector3.ZERO
	var m := BoxMesh.new()
	m.size = Vector3(0.05, 0.05, 0.05)
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.albedo_color = Color(1, 1, 1)
	mm.no_depth_test = true
	m.material = mm
	sp.mesh = m
	sp.layers = 2
	world.add_child(sp)
	sp.global_position = at
	sp.emitting = true
	get_tree().create_timer(0.6).timeout.connect(sp.queue_free)

# ------------------------------------------------------------------ input

## True while this person is touching their own keys or pad right now.
func raw_active() -> bool:
	if bot:
		return false
	if ai:
		# (a phone that's being covered takes itself back: phones.gd)
		if covering:
			return false
		# A phone: holding a button or the stick counts, even with no new
		# messages coming in
		return ai_action or ai_alt or ai_slow or ai_leave or ai_move.length() > 0.1
	for what in ["action", "alt", "slow", "leave"]:
		if InputMap.has_action(prefix + what) and Input.is_action_pressed(prefix + what):
			return true
	if InputMap.has_action(prefix + "left") and Input.get_vector(prefix + "left", prefix + "right", prefix + "up", prefix + "down") != Vector2.ZERO:
		return true
	# (the right stick does the moves: motion.gd)
	if Motion.right_stick(self).length() > Motion.STICK_ON:
		return true
	return false

## They're back: hand the controls straight back.
## The bot brain's working this seat's hands: a bot, Macca covering a person, or a test run's
## `--play` person.
func bot_hands() -> bool:
	return bot or covering or autoplay

func uncover() -> void:
	covering = false
	cover_firm = false
	cover_gap = 0.0
	idle_in = 0.0
	pace = 1.0
	hurry = false
	ai_move = Vector2.ZERO
	ai_action = false
	ai_alt = false
	ai_slow = false
	ai_leave = false
	_ai_prev = {"action": false, "alt": false, "slow": false, "leave": false}

func move_input() -> Vector2:
	if ai or covering:
		return ai_move.limit_length(1.0)
	var v := Input.get_vector(prefix + "left", prefix + "right", prefix + "up", prefix + "down")
	if v != Vector2.ZERO:
		touched = true
	return v

func _held(what: String) -> bool:
	if ai or covering:
		match what:
			"action": return ai_action
			"alt": return ai_alt
			"slow": return ai_slow
			"leave": return ai_leave
	var on := Input.is_action_pressed(prefix + what)
	if on:
		touched = true
	return on

func _pressed(what: String) -> bool:
	if ai or covering:
		return _held(what) and not _ai_prev[what]
	return Input.is_action_just_pressed(prefix + what)

func action_pressed() -> bool:
	return _pressed("action")

func action_held() -> bool:
	return _held("action")

func alt_pressed() -> bool:
	return _pressed("alt")

func alt_held() -> bool:
	return _held("alt")

func slow_pressed() -> bool:
	return _pressed("slow")

func slow_held() -> bool:
	return _held("slow")

func leave_pressed() -> bool:
	return _pressed("leave")

## Called once per frame after handling, so virtual presses register once.
func end_frame() -> void:
	if busy != _tag_busy:
		refresh_tag()
	if ai or covering:
		_ai_prev = {"action": ai_action, "alt": ai_alt, "slow": ai_slow, "leave": ai_leave}

# ------------------------------------------------------------------ cues

## Show a button to press. `what` is "action", "alt", "leave" or "slow" (or
## "A"/"B"/"X"/"Y"). `progress` >= 0 draws a hold ring. Up to two at once.
func cue(what: String, verb := "", progress := -1.0, urgent := false, zone := Vector2(-1, -1), alarm := false) -> void:
	_cue_added = cues.size() < 2
	if not _cue_added:
		return
	cues.append([BTN.get(what, what), verb, progress, urgent, zone, alarm, false, false])

var _cue_added := false

## A third button for a station that offers three at once (the truck bay's B:
## send it back). gold() and big() after it work on it as on cue()'s.
func extra_cue(what: String, verb := "", urgent := false) -> void:
	_cue_added = cues.size() < 3
	if _cue_added:
		cues.append([BTN.get(what, what), verb, -1.0, urgent, Vector2(-1, -1), false, false, false])

## The button just cued is this person's main call: it's drawn big, beside
## them, instead of small by the head (the same button, every state).
func big(on := true) -> void:
	if on and _cue_added and not cues.is_empty():
		cues[-1][7] = true

## The button just cued starts full of water and drains as it's held (the
## washout into the bin), where a hold normally fills with concrete.
func drain(on := true) -> void:
	if on and _cue_added and not cues.is_empty():
		cues[-1].resize(9)
		cues[-1][8] = true

static func is_drain(cu: Array) -> bool:
	return cu.size() > 8 and cu[8] is bool and cu[8]

## Is this cue drawn big?
static func is_big(cu: Array) -> bool:
	return cu.size() > 7 and cu[7] is bool and cu[7]

## The gold assist: the button just cued lights up gold when this is the
## moment (or the spot) to press it. It's a spectrum, not a switch: bright and
## sparkly for someone new to the job, fading as they get it right, back up
## if they slip (main.gold_level). A hold's own gold band (the hammer) always
## shows. The cue carries how bright (0 none .. 1 full sparkle).
func gold(on := true) -> void:
	if on and _cue_added and not cues.is_empty():
		var lvl: float = get_parent().gold_level(self) if get_parent().has_method("gold_level") else 1.0
		cues[-1][6] = lvl if lvl > GOLD_MIN else 0.0

## Below this the assist is gone: only the button itself is left.
const GOLD_MIN := 0.06

## How bright this cue's gold assist is (0 when there's none).
static func gold_amount(cu: Array) -> float:
	return float(cu[6]) if cu.size() > 6 and cu[6] is float else (1.0 if cu.size() > 6 and cu[6] is bool and cu[6] else 0.0)

## Is this cue gold right now (in its hold band, or flagged by the assist)?
static func is_gold(cu: Array) -> bool:
	var zv: Vector2 = cu[4] if cu.size() > 4 else Vector2(-1, -1)
	if zv.x >= 0.0 and float(cu[2]) >= zv.x and float(cu[2]) <= zv.y:
		return true
	return gold_amount(cu) > GOLD_MIN

var _was_gold := [false, false, false]
var _gold_wait := [0.0, 0.0, 0.0]   # how long each cue's sat gold without a press

## A short status line under the head (a height, a count), not an action.
func say(text: String) -> void:
	prompt.text = text

func begin_cues() -> void:
	# (last frame's: the cover check runs after this clears them)
	had_cues = not cues.is_empty()
	MoveLog.note(self)   # (the playtest log reads the step a move was for before they're cleared)
	hide_world_cues = false
	cues.clear()
	prompt.text = ""


## Head-cue sizes (times the camera's distance scale): small by the head, big
## for a main call beside the body.
const SMALL_K := 0.55
const BIG_K := 1.0
## A person's own small cues are bigger than a bot's: the verb by P1 was the smallest text on
## screen, about 5 px on a 1080p TV (clip review, 30 Dec). A bot's stay small, so they don't crowd.
const MY_SMALL_K := 0.8
var had_cues := false
var hide_world_cues := false   # a station asks for its buttons on the phone only, not floating here (re-set each frame)

func show_cues(cam_right: Vector3, t: float, cam_pos := Vector3.ZERO, cam_k := 1.0) -> void:
	# Keep glyphs a steady size on screen however far away the camera is
	var k_size := 1.0
	bubble.visible = false
	if ring.visible:
		# (it breathes, so a person's own ring stands out from the scenery)
		var rs := 1.0 + 0.1 * (0.5 + 0.5 * sin(t * TAU / 1.6))
		ring.scale = Vector3(rs, 0.15, rs)
	_update_balloons(get_process_delta_time(), cam_pos)
	if (bot and not show_bot_cues) or hide_world_cues:
		for c in _cue_nodes:
			(c["node"] as Node3D).visible = false
		return
	if cam_pos != Vector3.ZERO:
		k_size = clampf(global_position.distance_to(cam_pos) / 15.0 * cam_k, 0.5 if cam_k != 1.0 else 0.9, 3.2)
	var on_keys: bool = not ai and not bot and KEYS.has(prefix) and bool(get_parent().on_keys.get(prefix, prefix == "p1_"))
	# A main call (big) stacks down beside the body, centred on it; small
	# ones sit just beside the head, so the name tag above stays readable
	var sk := SMALL_K if bot else MY_SMALL_K
	var n_cues := mini(cues.size(), _cue_nodes.size())
	var any_big := false
	var span := 0.0
	for k in n_cues:
		any_big = any_big or is_big(cues[k])
		span += (BIG_K if is_big(cues[k]) else sk) * 1.05 * k_size
	var y_at := (1.0 + span * 0.5) if any_big else (1.5 + 0.725 * sk * k_size)
	for k in _cue_nodes.size():
		var c: Dictionary = _cue_nodes[k]
		var n: Node3D = c["node"]
		n.visible = k < cues.size()
		if not n.visible:
			_was_gold[k] = false
			(c["trickle"] as CPUParticles3D).emitting = false
			continue
		var cu: Array = cues[k]
		var btn: String = cu[0]
		var alarm: bool = cu.size() > 5 and cu[5]
		var gk := k_size * (BIG_K if is_big(cu) else sk)
		y_at -= 0.525 * gk
		n.position = Vector3(0, y_at, 0) + cam_right * (0.45 + 0.55 * gk)
		y_at -= 0.525 * gk
		# Alarm: a hard shake, 0.15 s a cycle
		if alarm:
			var w := t * TAU / UI.SHAKE_T
			n.position += Vector3(sin(w), sin(w * 0.8 + 1.0), 0) * 0.05 * gk
		n.scale = Vector3.ONE * gk
		var m: ShaderMaterial = c["mat"]
		var col: Color = UI.ALARM if alarm else BTN_COLORS.get(btn, Color.WHITE)
		var lip: Color = col.darkened(0.45) if alarm else UI.LIP.get(btn, col.darkened(0.45))
		m.set_shader_parameter("color", col)
		m.set_shader_parameter("lip", lip)
		m.set_shader_parameter("progress", cu[2])
		m.set_shader_parameter("drain", 1.0 if is_drain(cu) else 0.0)
		m.set_shader_parameter("zone", cu[4] if cu.size() > 4 else Vector2(-1, -1))
		var in_zone: bool = is_gold(cu) and not alarm
		# (the assist, as against a hold's own gold band, which is always full)
		var zv: Vector2 = cu[4] if cu.size() > 4 else Vector2(-1, -1)
		var banded: bool = zv.x >= 0.0 and float(cu[2]) >= zv.x and float(cu[2]) <= zv.y
		var gl: float = 1.0 if banded else gold_amount(cu)
		var assisted: bool = in_zone and not banded
		# The spectrum: full sparkle (rings, sparks, a shower, a buzz) for
		# someone new; the extras drop away as they get good, till only a
		# gold face is left, then nothing but the button
		m.set_shader_parameter("assist", clampf(gl * 1.4 - 0.4, 0.0, 1.0) if assisted else 0.0)
		m.set_shader_parameter("gold_on", (0.35 + 0.65 * gl) if in_zone else 0.0)
		var tr: CPUParticles3D = c["trickle"]
		tr.emitting = in_zone and gl > 0.45
		if in_zone and not _was_gold[k]:
			if gl > 0.3:
				(c["sparks"] as CPUParticles3D).restart()
			if not bot and gl > 0.2:
				# A little buzz in the hand the moment it goes gold
				get_parent().haptic(self, UI.BUZZ["gold"])
		_was_gold[k] = in_zone
		# Getting it right while it's gold fades the assist; leaving it
		# sitting gold brings it back
		if assisted and not bot:
			_gold_wait[k] += get_process_delta_time()
			if _gold_wait[k] > 4.0:
				_gold_wait[k] = -999.0
				if get_parent().has_method("slipped"):
					get_parent().slipped(self, 0.02)
		else:
			_gold_wait[k] = 0.0
		# The press squash: 90 ms down onto the lip, then a springy overshoot
		var what: String = BTN.find_key(btn) if BTN.values().has(btn) else ""
		var down := what != "" and not bot and _held(what)
		if down and not c["was_down"]:
			c["pressed_at"] = t
			if assisted and get_parent().has_method("gold_hit"):
				get_parent().gold_hit(self)
		c["was_down"] = down
		var since: float = t - float(c["pressed_at"])
		if since < 0.0:
			# (the clock's the phase's, and it went back to 0 when the phase
			# changed: a press from before that is long gone, not in the future,
			# or the bounce below blows the button up to fill the screen)
			c["pressed_at"] = -9.0
			since = t + 9.0
		var squash := 0.0
		var press_k := 1.0
		if since < 0.09:
			squash = since / 0.09
			press_k = 1.0 - 0.12 * squash
		elif since < 0.6:
			squash = maxf(0.0, 1.0 - (since - 0.09) / 0.08)
			press_k = 1.0 - 0.12 * cos((since - 0.09) * 22.0) * exp(-(since - 0.09) * 12.0)
		if down and float(cu[2]) >= 0.0:
			squash = maxf(squash, 0.6)
		m.set_shader_parameter("squash", squash)
		# Motion: ready breathes, press-now pulses, gold beats fast
		var period := UI.BREATHE_T
		var amp := UI.BREATHE_S - 1.0
		if alarm:
			period = UI.SHAKE_T * 2.0
			amp = 0.08
		elif in_zone:
			period = UI.GOLD_T
			amp = 0.03 + 0.07 * gl
		elif cu[3]:
			period = UI.URGENT_T
			amp = UI.URGENT_S - 1.0
		var pl := 0.5 - 0.5 * cos(t * TAU / period + k)
		m.set_shader_parameter("pulse", (0.7 + 0.3 * pl) if alarm or in_zone else (0.25 + 0.5 * pl * (1.0 if cu[3] else 0.4)))
		m.set_shader_parameter("scale_mul", (1.0 + amp * pl) * press_k * gk * ((1.0 + 0.18 * gl) if in_zone else 1.0))
		var letter: Label3D = c["letter"]
		letter.text = btn
		letter.position = Vector3(0, 0.035 * (1.0 - 0.7 * squash), 0.01)
		letter.modulate = Color("2a1d00") if in_zone else (Color.WHITE if alarm else UI.GLYPH_INK.get(btn, Color("0f1b2d")))
		letter.scale = Vector3.ONE * (1.0 + amp * pl) * press_k * (1.18 if in_zone else 1.0)
		var verb: Label3D = c["verb"]
		var words: String = "" if TV_QUIET.has(cu[1]) else cu[1]
		if in_zone and words != "":
			words = words.to_upper()
		if on_keys:
			var key: String = KEYS[prefix].get(btn, "")
			words = ("%s  [%s]" % [words, key]) if words != "" else "[%s]" % key
		verb.text = words
		verb.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		verb.modulate = Color("ff6b5f") if alarm else (UI.GOLD if in_zone else UI.BONE)
		# The pill under the words, sized to them, with the job's dot
		var pill: MeshInstance3D = c["pill"]
		pill.visible = words != ""
		if words != "":
			var tw := UI.font("head").get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, verb.font_size).x * verb.pixel_size
			var h := verb.font_size * verb.pixel_size * 1.25
			var left := 0.58
			var bw := tw + h * 1.35
			verb.position = cam_right * (left + h * 0.95)
			pill.position = cam_right * (left + bw * 0.5) + Vector3(0, 0, -0.01)
			# (to the left of the body when the words would run into the step list down the right of the
			# screen. Round 6 sp_install_legs: "push a leg out" and "tap the pin on gold" ran under it)
			if not bot and _cue_left(k, n.position, cam_right, (left + bw) * gk, 0.45 + 0.55 * gk):
				n.position -= cam_right * (0.45 + 0.55 * gk) * 2.0
				# (and never off the left edge: slid back in till its far end fits. PC check of 448 with 441,
				# Spire install day: "DRIVE A CORNER WEDGE 1/4" read "RIVE A CORNER")
				n.position += cam_right * _cue_shift[k]
				verb.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				# (the pill's job dot is at its far end now: the words keep clear of it. Cloud QA 31 Dec,
				# "SPRAY THE HOPPER" read "PRAY")
				verb.position = -cam_right * (left + h * 0.4)
				pill.position = -cam_right * (left + bw * 0.5) + Vector3(0, 0, -0.01)
			(pill.mesh as QuadMesh).size = Vector2(bw, h) * gk
			var pm: ShaderMaterial = c["pmat"]
			pm.set_shader_parameter("box", Vector2(bw, h))
			pm.set_shader_parameter("dot_color", UI.ALARM if alarm else UI.ROLE.get(role, tag_color))
			pm.set_shader_parameter("edge", Color(UI.GOLD, 0.9) if in_zone else (Color(UI.ALARM, 0.9) if alarm else Color(0, 0, 0, 0)))

## Where this person's floating prompt pills are on the screen (px), for the close-ups to keep off:
## with a pill flipped left of the body (next to the step tracker) the close-up box sat over "nut on"
## (PC film of PR 458 with 448, 2 Jan).
func cue_screen_rects(cam: Camera3D) -> Array:
	var out: Array = []
	if cam == null:
		return out
	var right := cam.global_transform.basis.x
	var up := cam.global_transform.basis.y
	for c in _cue_nodes:
		var n: Node3D = c["node"]
		var pill: MeshInstance3D = c["pill"]
		if not n.is_visible_in_tree() or not pill.visible:
			continue
		var sz: Vector2 = (pill.mesh as QuadMesh).size
		var at := pill.global_position
		var r := Rect2()
		var first := true
		# (the pill, and the button at its near end)
		for q in [at - right * sz.x * 0.5, at + right * sz.x * 0.5, n.global_position]:
			for dy in [-1.0, 1.0]:
				var w: Vector3 = q + up * dy * maxf(sz.y, 0.25) * 0.6
				if cam.is_position_behind(w):
					continue
				var s := cam.unproject_position(w)
				if first:
					r = Rect2(s, Vector2.ZERO)
					first = false
				else:
					r = r.expand(s)
		if not first:
			out.append(r.grow(8.0))
	return out

## Which side a cue's words go: `at` is the button (local), `reach` how far the pill runs past it
## (world m). Left once their end would pass SIDE_R of the screen, back right once it is clear of
## SIDE_BACK, so a cue doesn't flick from side to side.
const SIDE_R := 0.78
const SIDE_BACK := 0.72
var _cue_left_on := [false, false, false]
var _cue_shift := [0.0, 0.0, 0.0]   # m a flipped pill slides back right to keep its far end on screen
const EDGE_PX := 10.0

func _cue_left(k: int, at: Vector3, cam_right: Vector3, reach: float, off: float) -> bool:
	if k >= _cue_left_on.size():
		return false
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var end := global_position + at + cam_right * reach
	if cam.is_position_behind(end):
		return false
	var w: float = get_viewport().get_visible_rect().size.x
	var es := cam.unproject_position(end)
	var x := es.x / w
	var far := global_position + at - cam_right * (off * 2.0 + reach)
	_cue_shift[k] = _left_fit(cam, global_position + at, far, off * 2.0 + reach)
	# (a day's step tracker up the mast: its left edge is the line, and the pill flips to keep off it
	# even over a mate, as the tracker can't move. PC round 8, sp_install_legs and sp_install_joint)
	var world := get_parent()
	var edge: float = world.hud.words_edge(es.y - 24.0, es.y + 24.0) if world != null and world.get("hud") != null and world.hud.has_method("words_edge") else INF
	if edge != INF:
		if _cue_left_on[k]:
			_cue_left_on[k] = es.x > edge - 0.06 * w
		else:
			_cue_left_on[k] = es.x > edge and cam.unproject_position(far).x / w > 0.02
		return _cue_left_on[k]
	if _cue_left_on[k]:
		_cue_left_on[k] = x > SIDE_BACK and _left_clear(cam, at, far)
	elif x > SIDE_R:
		# (only if it fits on the left: not off the left edge instead, and not over a mate)
		_cue_left_on[k] = cam.unproject_position(far).x / w > 0.06 and _left_clear(cam, at, far)
	return _cue_left_on[k]

## How far (m, along the camera's right) a flipped pill has to slide right so its far end `far` stays
## EDGE_PX inside the screen's left edge; 0 when it fits. `span` is the m from the button to `far`.
func _left_fit(cam: Camera3D, near: Vector3, far: Vector3, span: float) -> float:
	if cam.is_position_behind(far) or cam.is_position_behind(near):
		return 0.0
	var fx := cam.unproject_position(far).x
	if fx >= EDGE_PX:
		return 0.0
	var px := absf(cam.unproject_position(near).x - fx)
	if px < 1.0:
		return 0.0
	return (EDGE_PX - fx) * span / px

## True when no other crew member stands where the flipped pill would go. PC round 7, rl_boom: the
## boom op's "steer: keep over Nev" flipped onto Nev, the very person it names, and hid its dot.
func _left_clear(cam: Camera3D, at: Vector3, far: Vector3) -> bool:
	var world := get_parent()
	if world == null or world.get("players") == null:
		return true
	var a := cam.unproject_position(global_position + at)
	var b := cam.unproject_position(far)
	for q in world.players:
		if q == self or not is_instance_valid(q) or not (q as Node3D).is_visible_in_tree():
			continue
		var qp: Vector3 = (q as Node3D).global_position
		for hy in [0.4, 1.2]:
			var pos := qp + Vector3(0, hy, 0)
			if cam.is_position_behind(pos):
				continue
			var s := cam.unproject_position(pos)
			if s.x > b.x - 30.0 and s.x < a.x and absf(s.y - a.y) < 70.0:
				return false
	return true

# ------------------------------------------------------------------ carrying

## A pick-up off the racking: a reach (down to the bottom rack, up to the
## top one, or up to a hook), the thing comes away in the hands and is
## carried off. `from` is where it sits (world).
const GRAB_T := 0.75
var _grab_t := -1.0
var _grab_style := ""
var _grab_from := Vector3.ZERO     # in the model's space
var _grab_to := Vector3.ZERO
var _grab_rot := Vector3.ZERO
var step_over := 0.0               # 0..1: how far into stepping over the ground pipe (line.gd)
var step_high := 0.0               # ...at the stile, where it's a climb up and over
var _lifted := false

func grabbing() -> bool:
	return _grab_t >= 0.0

func grab(item: Node3D, kind: String, style: String, from: Vector3) -> void:
	face(from)
	hold_item(item, kind)
	_grab_to = item.position
	_grab_rot = item.rotation
	_grab_from = model.global_transform.affine_inverse() * from
	item.position = _grab_from
	if kind == "pipe":
		# (lying along the rack, as it was)
		item.rotation = Vector3(0, 0, 0)
	_grab_t = 0.0
	_grab_style = style
	_bounce = 0.0

## The reach and lift, over the top of the walk cycle. Returns the body's
## lift off the ground (m).
func _grab_anim(delta: float) -> float:
	_grab_t += delta
	var u := clampf(_grab_t / GRAB_T, 0.0, 1.0)
	# In to the shelf by 0.35, hands on it till 0.45, then away with it
	var reach := smoothstep(0.0, 0.35, u) * (1.0 - smoothstep(0.55, 1.0, u))
	var take := smoothstep(0.45, 1.0, u)
	var lift := 0.0
	var arm := -1.2
	match _grab_style:
		"low":
			# Knees bent and a lean in to the bottom rack
			model.rotation.x = 0.55 * reach
			lift = -0.22 * reach
			arm = lerpf(-1.2, -0.75, reach)
			model.get_node("LegL").rotation.x = -0.5 * reach
			model.get_node("LegR").rotation.x = 0.35 * reach
		"high":
			# Up on the toes to the top rack
			lift = 0.1 * reach
			arm = lerpf(-1.2, -2.35, reach)
			(model.get_node("Head") as Node3D).rotation.x = -0.3 * reach
		_:
			# Up to the hook: lifted off it before it comes away
			lift = 0.14 * reach
			arm = lerpf(-1.2, -2.75, reach)
			(model.get_node("Head") as Node3D).rotation.x = -0.4 * reach
	if held != null:
		var from := _grab_from + (Vector3(0, 0.14 * smoothstep(0.3, 0.45, u), 0) if _grab_style == "hook" else Vector3.ZERO)
		held.position = from.lerp(_grab_to, take)
		if held_kind == "pipe":
			# Slid off the rack, then swung up across the shoulders
			held.rotation = Vector3(0, 0, lerp_angle(0.0, _grab_rot.z, take))
			arm = lerpf(arm, -2.7, take)
		pose_arms(Vector3(arm, 0, 0.2 - 0.45 * reach), Vector3(arm, 0, -0.2 + 0.45 * reach))
	if u >= 1.0:
		_grab_t = -1.0
		if held != null:
			held.position = _grab_to
			held.rotation = _grab_rot
		model.rotation.x = 0.0
		bounce()
	return lift

func hold_item(item: Node3D, kind: String) -> void:
	held = item
	held_kind = kind
	if item.get_parent():
		item.get_parent().remove_child(item)
	model.add_child(item)
	if kind == "pipe":
		# (across the back of the shoulders, like a yoke)
		item.position = Vector3(0.0, 1.57, -0.13)
		item.rotation = Vector3(0, 0, PI * 0.5)
	else:
		item.position = Vector3(0, 1.12, 0.52)
		item.rotation = Vector3.ZERO
	bounce()

## Hands the held item back to the caller (to drop or use). Returns it.
func release_item() -> Node3D:
	var it := held
	held = null
	held_kind = ""
	_grab_t = -1.0
	if it and it.get_parent():
		it.get_parent().remove_child(it)
	return it

# ------------------------------------------------------------------ movement and animation

## Moves on the XZ plane. `walkable` is a Callable(Vector3, String) -> bool.
## `cam_yaw` turns stick input into camera-relative movement.
func walk(delta: float, walkable: Callable, cam_yaw: float) -> void:
	var v := move_input()
	# (on the hose, or on a tag line, they walk it themselves)
	if (busy != "" and not (busy in ["hose", "tag", "tag2"])) or zone == "ladder" or zone == "hoist" or _grab_t >= 0.0:
		v = Vector2.ZERO
	var dir := Vector3(v.x, 0, v.y).rotated(Vector3.UP, cam_yaw)
	var run := run_to != Vector3.INF
	if run:
		var to := Vector3(run_to.x - position.x, 0, run_to.z - position.z)
		dir = to.normalized() if to.length() > 0.15 else Vector3.ZERO
	run_to = Vector3.INF
	var sp := speed * (0.7 if held_kind == "pipe" else 1.0) * (1.3 if hurry or run else 1.0) * (1.0 - 0.35 * weary) * pace * WorkPace.move_k() * (1.0 - (0.3 + 0.25 * step_high) * step_over)
	stepped = false
	if dir.length() > 0.05:
		var step := dir * sp * delta
		var p := position
		if walkable.call(p + Vector3(step.x, 0, 0), zone):
			p.x += step.x
		if walkable.call(p + Vector3(0, 0, step.z), zone):
			p.z += step.z
		position = p
		model.rotation.y = lerp_angle(model.rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * 12.0))
		_moving = true
		var was := floori(_walk / PI)
		_walk += delta * (15.0 if hurry else 11.0)
		stepped = floori(_walk / PI) != was
	else:
		_moving = false
		_walk = lerpf(_walk, roundf(_walk / PI) * PI, minf(1.0, delta * 8.0))
	# Running for something urgent: lean into it
	model.rotation.x = lerpf(model.rotation.x, (0.22 if hurry and _moving else 0.0) + 0.2 * weary, minf(1.0, delta * 8.0))
	animate(delta)

func animate(delta: float) -> void:
	_phase += delta
	var s := sin(_walk)
	model.get_node("LegL").rotation.x = s * 0.46
	model.get_node("LegR").rotation.x = -s * 0.46
	var head: Node3D = model.get_node("Head")
	head.position.y = F.HEAD_Y + absf(s) * 0.02 + sin(_phase * 3.0) * 0.02 * (1.0 - weary) - 0.03 * weary
	# Worn out: the head hangs and lolls slowly side to side, eyes half shut
	head.rotation.z = sin(_phase * 1.7) * 0.06 * (1.0 - weary) + sin(_phase * 0.8) * 0.2 * weary
	head.rotation.x = 0.42 * weary + sin(_phase * 0.55) * 0.06 * weary
	var lid := 1.0 - 0.75 * weary * (0.85 + 0.15 * sin(_phase * 0.4))
	if fmod(_phase, 3.7) < 0.12:
		lid = 0.1   # a slow blink
	for e in ["EyeL", "EyeR"]:
		if head.has_node(e):
			(head.get_node(e) as Node3D).scale = Vector3(1.0, lid, 1.0)
	if _sweat:
		_sweat.emitting = weary > 0.45
	if busy == "" and zone != "ladder" and tool == "":
		if held_kind == "pipe":
			pose_arms(Vector3(0.2, 0, -1.72), Vector3(0.2, 0, 1.72))
		elif held != null:
			pose_arms(Vector3(-1.05, 0, 0.1), Vector3(-1.05, 0, -0.1))
		else:
			# Arms swing as you walk; worn out, they just hang and dangle
			var dangle := sin(_phase * 1.1) * 0.08 * weary
			pose_arms(Vector3(-s * 0.5 * (1.0 - 0.6 * weary) + 0.25 * weary + dangle, 0, -0.12 + 0.05 * weary), Vector3(s * 0.5 * (1.0 - 0.6 * weary) + 0.25 * weary - dangle, 0, 0.12 - 0.05 * weary))
	# Over the ground pipe: knees right up, arms out for balance, and at the
	# stile a climb up onto its tread and down the far side
	var lift := 0.0
	if step_over > 0.0 and zone == "ground":
		var k := smoothstep(0.0, 1.0, step_over)
		model.get_node("LegL").rotation.x = lerpf(s * 0.46, -0.55 + s * 1.15, k)
		model.get_node("LegR").rotation.x = lerpf(-s * 0.46, -0.55 - s * 1.15, k)
		lift = k * (0.1 + 0.45 * step_high) + absf(s) * 0.06 * k
		if busy == "" and tool == "" and held == null:
			pose_arms(Vector3(-s * 0.3, 0, -0.25 - 0.75 * k), Vector3(s * 0.3, 0, 0.25 + 0.75 * k))
	if _grab_t >= 0.0:
		lift = _grab_anim(delta)
	if lift != 0.0 or _lifted:
		model.position.y = lift
		_lifted = lift != 0.0
	# Squash and stretch after an action (and a slump when worn out)
	_bounce = maxf(0.0, _bounce - delta * 4.0)
	var b := sin(_bounce * PI) * 0.05
	var slump := 0.025 * weary
	model.scale = Vector3(1.0 + b + slump * 0.5, 1.0 - b - slump, 1.0 + b + slump * 0.5)

## Down on their haunches by `d` m, over the top of whatever the legs are doing (the knees follow:
## crew_rig.gd). Call it every frame it's wanted, after animate(); they stand up again by themselves.
func crouch(d: float) -> void:
	model.position.y -= d
	model.get_node("LegL").rotation.x = clampf((model.get_node("LegL") as Node3D).rotation.x * 0.6 - d * 2.8, -1.5, 0.6)
	model.get_node("LegR").rotation.x = clampf((model.get_node("LegR") as Node3D).rotation.x * 0.6 - d * 1.9, -1.5, 0.6)
	_lifted = true

func bounce() -> void:
	_bounce = 1.0

func set_arms(left_x: float, right_x: float, left_z := -0.25, right_z := 0.25) -> void:
	model.get_node("ArmL").rotation = Vector3(left_x, 0, left_z)
	model.get_node("ArmR").rotation = Vector3(right_x, 0, right_z)

## Full control of both arms, for hand signals: (x, y, z) Euler per arm.
func pose_arms(left: Vector3, right: Vector3) -> void:
	model.get_node("ArmL").rotation = left
	model.get_node("ArmR").rotation = right

func face(world_point: Vector3) -> void:
	var d := world_point - global_position
	if Vector2(d.x, d.z).length() > 0.01:
		model.rotation.y = atan2(d.x, d.z)
