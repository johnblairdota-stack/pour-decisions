## The joint between two Liebherr HC tower sections, done up the real way
## (John, 3 Dec 2026, thread "Match the real Liebherr tower sections").
## Each corner leg of both sections ends in a flange, and two high-tensile
## bolts go up through each pair of flanges: 8 bolts a joint. Per corner the
## rigger first inches the frame till the new section sits down on the old one
## and drifts the holes true with the podger (climb.gd), then for each bolt:
##   1. BOLT IN  push it up through both flanges from below (Motion STAB, or A)
##   2. NUT ON   run the nut down and nip it up (Motion TWIST, or hold A)
##   3. TORQUE   the hydraulic torque wrench on the nut: hold while its pump
##               runs, the dial climbs, let go when it's in the green (Motion
##               SWING, or hold A). Let go short and it holds where it got to:
##               hold again. Past the green it's over-tight: back it off and
##               start that bolt's torque again.
##   4. MARK     a paint-pen stripe across nut, bolt end and flange (Motion
##               PULL, or hold A): the walk-round reads the marks.
## Corners go across the diagonal, like wheel nuts (climb._corner's order).
## Liebherr's torque figure is only in the crane's assembly manual, which isn't
## public, so the dial reads "set torque", not a number.
## PAY RULE: a bolt pays once, when it's torqued in the green and once when
## it's marked. Nothing for spinning, re-torquing or an over-tight bolt.
extends Node3D

const F := preload("res://scripts/factory.gd")
const Motion := preload("res://scripts/motion.gd")

const PER := 2              # bolts per corner
const NUT_T := 1.3          # s of held A (or a few thumb circles) to run a nut down and nip it up
const TORQUE_T := 1.6       # s of the wrench's pump running for the dial to reach full scale
const OVER := 1.12          # the dial past here: it's over-tight on its own
const MARK_T := 0.45        # s of drawing the paint pen across
const BOLT_T := 0.3         # s the bolt takes to slide up through
const MISS := [0.12, 0.06, 0.02]   # a bot rigger forgetting a paint mark, by bot tier

var climb
var corners: Array = []     # per corner: dir, base, lower, upper, hole_mat, bolts[], nuts[], marks[]
var wrench: Node3D
var wrench_glow: StandardMaterial3D
var pen: Node3D

var bolt_i := 0             # which of this corner's two bolts
var nut := 0.0              # 0 = nut at the top of the thread, 1 = nipped up
var mark := 0.0
var _bolt_t := -1.0
var unmarked := 0           # bolts left without their paint mark (the walk-round finds them)
var over_tight := 0         # times a bolt went past the green this climb

func build(owner_climb) -> void:
	climb = owner_climb
	var yellow := F.mat("yellow_dark", true)
	var steel := F.mat("steel", true)
	var black := F.color_mat(Color("23272c"))
	for i in climb.PINS:
		var c := {}
		var hm := StandardMaterial3D.new()
		hm.albedo_color = Color("101418")
		hm.emission_enabled = true
		hm.emission = Color.BLACK
		c["hole_mat"] = hm
		# The flanges: the old section's top (painted) and the new one's foot
		c["lower"] = F.box(Vector3(0.42, 0.06, 0.42), yellow)
		c["upper"] = F.box(Vector3(0.42, 0.06, 0.42), steel)
		for key in ["lower", "upper"]:
			var fl: Node3D = c[key]
			for k in PER:
				var hole := F.cylinder(0.04, 0.065, hm, Vector3(0, 0, 0), 10)
				hole.set_meta("k", k)
				fl.add_child(hole)
			fl.visible = false
			add_child(fl)
		var bolts: Array = []
		var nuts: Array = []
		var marks: Array = []
		for k in PER:
			# A bolt: hex head under the flange, the shank up through it
			var b := Node3D.new()
			b.add_child(F.cylinder(0.026, 0.3, steel, Vector3(0, 0.15, 0), 8))
			b.add_child(F.cylinder(0.055, 0.04, black, Vector3(0, -0.02, 0), 6))
			b.visible = false
			add_child(b)
			bolts.append(b)
			var n := F.cylinder(0.052, 0.05, black, Vector3.ZERO, 6)
			n.visible = false
			add_child(n)
			nuts.append(n)
			# The paint mark: a stripe down the nut, the bolt's end and onto the flange
			var m := F.box(Vector3(0.02, 0.13, 0.025), F.color_mat(Color("ffd23f")))
			m.visible = false
			add_child(m)
			marks.append(m)
		c["bolts"] = bolts
		c["nuts"] = nuts
		c["marks"] = marks
		corners.append(c)
	# The hydraulic torque wrench: a red body round a hex socket, its reaction
	# arm against the next nut along, and a glow on the dial end
	wrench = Node3D.new()
	wrench.add_child(F.cylinder(0.075, 0.1, F.color_mat(Color("2b2f35")), Vector3(0, 0.05, 0), 8))
	wrench.add_child(F.box(Vector3(0.12, 0.13, 0.3), F.color_mat(Color("e5383b"), true), Vector3(0, 0.12, 0.13)))
	wrench_glow = StandardMaterial3D.new()
	wrench_glow.albedo_color = Color("3a4048")
	wrench_glow.emission_enabled = true
	wrench_glow.emission = Color.BLACK
	wrench.add_child(F.cylinder(0.05, 0.03, wrench_glow, Vector3(0, 0.2, 0.22), 12))
	wrench.add_child(F.box(Vector3(0.05, 0.05, 0.22), F.color_mat(Color("2b2f35")), Vector3(0, 0.03, -0.14)))
	wrench.visible = false
	add_child(wrench)
	# The paint pen
	pen = Node3D.new()
	pen.add_child(F.cylinder(0.018, 0.16, F.color_mat(Color("ffd23f")), Vector3(0, 0.08, 0), 8))
	pen.visible = false
	add_child(pen)

## Lays the props out on the joint at height gb (the old section's top).
func show_joint(gb: float) -> void:
	bolt_i = 0
	nut = 0.0
	mark = 0.0
	_bolt_t = -1.0
	for i in corners.size():
		var c: Dictionary = corners[i]
		var d: Vector3 = climb._corner(i)
		c["dir"] = d
		# The corner leg (the frame's posts are just outside it)
		c["leg"] = Vector3(climb.LAT_X, gb, 0) + d * (climb.LW * 0.5 * 1.414 - 0.12)
		c["base"] = (c["leg"] as Vector3) + d * 0.12
		for key in ["lower", "upper"]:
			var fl: Node3D = c[key]
			fl.visible = true
			fl.basis = Basis.looking_at(d, Vector3.UP)
		for k in PER:
			(c["bolts"][k] as Node3D).visible = false
			(c["nuts"][k] as Node3D).visible = false
			(c["marks"][k] as Node3D).visible = false
	update(0.0)

func hide_all() -> void:
	for c in corners:
		for key in ["lower", "upper"]:
			(c[key] as Node3D).visible = false
		for k in PER:
			(c["bolts"][k] as Node3D).visible = false
			(c["nuts"][k] as Node3D).visible = false
			(c["marks"][k] as Node3D).visible = false
	wrench.visible = false
	pen.visible = false

## Where bolt k of corner i goes through (on the joint's face, flange level).
func hole(i: int, k: int) -> Vector3:
	var c: Dictionary = corners[i]
	var d: Vector3 = c["dir"]
	var s := d.cross(Vector3.UP).normalized()
	return (c["base"] as Vector3) + d * 0.05 + s * (0.11 if k == 0 else -0.11)

## The nut being worked right now, or the hole if it's not on yet.
func work_point() -> Vector3:
	var i: int = climb.pin_i
	if i >= corners.size():
		return Vector3.INF
	var h := hole(i, bolt_i)
	return h + Vector3(0, 0.06 + 0.12 * (1.0 - nut), 0)

# ------------------------------------------------------------------ the steps

## The rigger's taken hold of the next bolt.
func start_bolt() -> void:
	nut = 0.0
	mark = 0.0
	_bolt_t = -1.0
	climb.pin_sub = "bolt"

## 1. Up through both flanges.
func bolt_in() -> void:
	if _bolt_t >= 0.0 or climb.cool > 0.0:
		return
	_bolt_t = 0.0
	climb.game.sfx.hit("tink")

## 2. The nut, run down and nipped up: share of it done this frame.
func turn_nut(amount: float) -> void:
	if amount <= 0.0:
		return
	var was := nut
	nut = minf(1.0, nut + amount)
	if was < 0.7 and nut >= 0.7:
		climb.game.sfx.hit("tink")
	if nut >= 1.0:
		climb.game.sfx.hit("clank")
		climb.power = 0.0
		climb.winding = false
		climb.pin_sub = "torque"

## 3. The wrench's pump stops: where did the dial get to?
func torque_release() -> void:
	if not climb.winding:
		return
	climb.winding = false
	var pw: float = climb.power
	var at := work_point()
	if pw >= climb.SWEET and pw <= climb.SWEET + climb.SWEET_W:
		climb.game.pop("TORQUED", at + Vector3(0, 0.45, 0), Color("7cd992"))
		climb.game.sfx.hit("clang")
		climb.game.shake = maxf(climb.game.shake, 0.06)
		if climb._rigger != null:
			climb.game.score.award(climb._rigger, 5, "Bolts torqued and marked")
			climb.game.haptic(climb._rigger, "90")
		climb.power = 0.0
		climb.cool = 0.2
		mark = 0.0
		climb.pin_sub = "mark"
		# (a bot rigger sometimes walks off without the paint pen: the walk-round finds it)
		var r = climb._rigger
		if r != null and r.bot and randf() < MISS[clampi(climb.game.score.bot_tier, 0, 2)]:
			unmarked += 1
			_next_bolt()
	elif pw > climb.SWEET + climb.SWEET_W:
		over()
	# (short of the green the wrench holds where it got to: hold again)

## Past the green: over-tight. Back it off and torque it again.
func over() -> void:
	climb.winding = false
	climb.power = 0.0
	climb.cool = 0.4
	over_tight += 1
	climb.game.sfx.hit("tink")
	climb.game.hud.toast("Over-tight! Back it off and torque it again. Too tight is as bad as loose.", 1.8)

## 4. The paint mark.
func draw_mark(amount: float) -> void:
	if amount <= 0.0:
		return
	mark = minf(1.0, mark + amount)
	if mark >= 1.0:
		if climb._rigger != null:
			climb.game.score.award(climb._rigger, 5, "Bolts torqued and marked")
		var c: Dictionary = corners[climb.pin_i]
		(c["marks"][bolt_i] as Node3D).visible = true
		climb.game.pop("marked", work_point() + Vector3(0, 0.4, 0), Color("ffd23f"))
		_next_bolt()

func _next_bolt() -> void:
	bolt_i += 1
	nut = 0.0
	mark = 0.0
	if bolt_i < PER:
		start_bolt()
		return
	bolt_i = 0
	climb.corner_done()

# ------------------------------------------------------------------ every frame

func update(delta: float) -> void:
	var off: float = climb.hole_off
	for i in corners.size():
		var c: Dictionary = corners[i]
		if not c.has("dir"):
			continue
		var d: Vector3 = c["dir"]
		var base: Vector3 = c["base"]
		var s := d.cross(Vector3.UP).normalized()
		(c["lower"] as Node3D).position = base + Vector3(0, -0.03, 0)
		# Until it's sat down and drifted true, the new section's flange sits
		# up off the old one (drawn a touch larger than life so you can see it)
		var o := off * 2.5 if i == climb.pin_i else 0.0
		(c["upper"] as Node3D).position = base + Vector3(0, 0.03 + maxf(o, 0.0), 0) + s * minf(o, 0.0)
		for key in ["lower", "upper"]:
			for h in (c[key] as Node3D).get_children():
				if h.has_meta("k"):
					h.position = Vector3(0.11 if int(h.get_meta("k")) == 0 else -0.11, 0, -0.05)
		var hm: StandardMaterial3D = c["hole_mat"]
		if i == climb.pin_i and climb.pin_sub == "align":
			var lined: bool = absf(off) <= climb.PODGER_TOL
			hm.emission = (Color(0.2, 0.9, 0.4) if lined else Color(1.0, 0.25, 0.15)) * (0.6 + 0.4 * sin(climb._t * 8.0))
		else:
			hm.emission = Color.BLACK
		# Bolts and nuts already done on this corner (and every corner before it)
		for k in PER:
			var done: bool = i < climb.pin_i or (i == climb.pin_i and k < bolt_i)
			var cur: bool = i == climb.pin_i and k == bolt_i and climb.pin_sub in ["bolt", "nut", "torque", "mark"]
			var bolt: Node3D = c["bolts"][k]
			var nn: Node3D = c["nuts"][k]
			var hp := hole(i, k)
			var up := 1.0 if done else 0.0
			var nu := 1.0 if done else 0.0
			if cur:
				up = 0.0
				if climb.pin_sub != "bolt":
					up = 1.0
				elif _bolt_t >= 0.0:
					up = clampf(_bolt_t / BOLT_T, 0.0, 1.0)
				nu = nut
			bolt.visible = done or (cur and (climb.pin_sub != "bolt" or _bolt_t >= 0.0))
			bolt.position = hp + Vector3(0, -0.24 + 0.17 * up, 0)
			nn.visible = done or (cur and climb.pin_sub != "bolt")
			nn.position = hp + Vector3(0, 0.085 + 0.14 * (1.0 - nu), 0)
			nn.rotation.y = nu * TAU * 3.0
			var mk: Node3D = c["marks"][k]
			mk.position = hp + Vector3(0, 0.07, 0) + d * 0.055
			mk.basis = Basis.looking_at(-d, Vector3.UP)
			if cur and climb.pin_sub == "mark":
				mk.visible = mark > 0.05
				mk.scale = Vector3(1, maxf(0.05, mark), 1)
			elif not done:
				mk.visible = false
	# The bolt sliding up
	if _bolt_t >= 0.0:
		_bolt_t += delta
		if _bolt_t >= BOLT_T and climb.pin_sub == "bolt":
			_bolt_t = -1.0
			nut = 0.0
			climb.pin_sub = "nut"
			climb.game.sfx.hit("tink")
	# The wrench sits on the nut while it's being torqued; its dial glows
	# green in the window and red once it's past it
	var on_nut: bool = climb.pin_sub == "torque" and climb.pin_i < corners.size()
	wrench.visible = on_nut and climb.stage == "pin"
	if wrench.visible:
		var c2: Dictionary = corners[climb.pin_i]
		var d2: Vector3 = c2["dir"]
		wrench.position = hole(climb.pin_i, bolt_i) + Vector3(0, 0.06, 0)
		wrench.basis = Basis.looking_at(d2, Vector3.UP)
		var pw: float = climb.power
		if pw >= climb.SWEET and pw <= climb.SWEET + climb.SWEET_W:
			wrench_glow.emission = Color(0.3, 1.0, 0.45) * 1.6
		elif pw > climb.SWEET + climb.SWEET_W:
			wrench_glow.emission = Color(1.0, 0.2, 0.1) * 1.4
		elif climb.winding:
			wrench_glow.emission = Color(1.0, 0.8, 0.2) * (0.3 + pw)
		else:
			wrench_glow.emission = Color.BLACK
		# (it judders a little while the pump's running)
		if climb.winding:
			wrench.position += Vector3(0.004 * sin(climb._t * 60.0), 0, 0)
	pen.visible = climb.pin_sub == "mark" and climb.stage == "pin" and climb.pin_i < corners.size()
	if pen.visible:
		var c3: Dictionary = corners[climb.pin_i]
		var d3: Vector3 = c3["dir"]
		pen.position = hole(climb.pin_i, bolt_i) + d3 * 0.07 + Vector3(0, 0.14 - 0.13 * mark, 0)
		pen.basis = Basis(d3.cross(Vector3.UP).normalized(), 0.5)
