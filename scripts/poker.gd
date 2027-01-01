## The poker vibrator, done the way the crew does it: plunge the poker
## straight down and hold it while trapped air comes up out of the concrete.
## You can see and hear it working: the surface trembles around the head and
## spits little air bubbles, the drive unit drones, and as the concrete
## compacts the bubbles stop, the drone steadies and the cream comes up glossy.
## Then lift it out slowly and move on about one and a half times its radius
## of action. Don't drag it sideways. The poker runs off a drive unit on a
## flexible shaft, so whoever's on it has to tow the unit along as the pour
## moves. Hold it in long after it's done and bleed water comes to the top.
extends Node3D

const F := preload("res://scripts/factory.gd")
const PokerFx := preload("res://scripts/poker_fx.gd")

var R := 1.5               # radius of action, m (game scale; wider on a bigger slab, set in build)
const COMPACT_T := 0.6     # s for a person to compact a spot
const NPC_T := 1.25        # the crew are a bit slower
const OVER_T := 2.5        # s held after it's done before bleed water comes up
const HOSE_LEN := 6.5      # flexible shaft length, m
const CREEP := 0.13        # walking speed while it's in the concrete (share of normal)
const LEASH := 1.3         # m you can work it along from where it went in
const GOOD_SHARE := 0.45   # gold: at least this much of the circle is raw concrete
const FULL_PAY_SHARE := 0.25   # a plunge pays in full once this much of the circle was raw

var game
var pour
var unit: Node3D
var unit_local := Vector3(1.5, 0, 4.4)    # on the deck, rig-local (set from the slab's +z edge in build)
var users := {}            # instance id -> state
var hint: Node3D           # where to plunge next, for a person holding the poker
var _hint_mat: StandardMaterial3D
var _plop_t := 0.0
## Bowen Hills: a hand-held engine poker (John: "like an adapted whipper snipper"), the little motor
## on the handle and no drive unit to tow. Worked in between the form and the bars, where it slumps
## the concrete out along the edge (bowen.gd turns it on).
var engine := false
const EDGE_PAY := 2

func build(owner_game) -> void:
	game = owner_game
	pour = game.pour
	R = 1.5 * minf(1.8, sqrt(pour.vol_k))
	# The drive unit: a little petrol motor on a skid with a pull handle
	unit = Node3D.new()
	unit.add_child(F.prop("PokerSkid"))
	# (the motor shakes while it runs: update() moves it about y = 0.3)
	var motor := Node3D.new()
	motor.name = "Motor"
	motor.position.y = 0.3
	var engine := F.prop("PokerMotor")
	engine.position.y = -0.3
	motor.add_child(engine)
	unit.add_child(motor)
	game.rig.add_child(unit)
	unit_local = Vector3(1.5, 0, game.SC.z + game.BD * 0.5 - 1.6)
	if game.spire:
		# (Spire: on pour A, inside the slab's Ann St edge)
		unit_local = Vector3(1.5, 0, game.SpireSite.front_z(1.5) - 1.6)
	unit.position = unit_local
	# The "plunge here" hint: a soft chevron bobbing over the next raw spot
	hint = Node3D.new()
	_hint_mat = StandardMaterial3D.new()
	_hint_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hint_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hint_mat.albedo_color = Color(0.77, 0.61, 1.0, 0.55)
	_hint_mat.no_depth_test = true
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.16
	cm.bottom_radius = 0.0
	cm.height = 0.3
	cm.radial_segments = 4
	cone.mesh = cm
	cone.material_override = _hint_mat
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hint.add_child(cone)
	var stem := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.06, 0.28, 0.06)
	stem.mesh = sm
	stem.material_override = _hint_mat
	stem.position.y = 0.28
	stem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hint.add_child(stem)
	hint.visible = false
	pour.add_child(hint)

## The engine poker instead of the drive unit and its shaft: the skid goes, and the poker lies
## on a bit of timber where it was, ready to pick up.
func use_engine() -> void:
	engine = true
	for c in unit.get_children():
		(c as Node3D).visible = false
	unit.add_child(F.box(Vector3(0.2, 0.08, 1.3), F.color_mat(Color("a8794a")), Vector3(0, 0.04, 0)))
	var lying := _engine_poker()
	lying.rotation.x = PI * 0.5
	lying.position = Vector3(0, 0.14, -0.55)
	unit.add_child(lying)

## The engine poker: a long steel shaft with the vibrating head at the bottom, and up top the
## little orange two-stroke with its fuel tank and a loop handle, like a whipper snipper.
## Built standing up: the head's at y = 0, the motor at the top.
func _engine_poker() -> Node3D:
	return F.prop("EnginePoker")

## Deck position (rig-local) of the POKER pick-up spot: next to the unit.
func station_local() -> Vector3:
	return unit_local

func _state(who) -> Dictionary:
	var id: int = who.get_instance_id()
	if not users.has(id):
		var st := {"state": "", "t": 0.0, "done_t": 0.0, "spot": Vector3.ZERO, "bled": false, "raw0": 1}
		# The bubbles, the cream and the bleed water round the poker
		# (scripts/poker_fx.gd): the bubbles stopping is the sign it's done
		var fx: Node3D = PokerFx.new()
		fx.radius = R
		pour.add_child(fx)
		st["fx"] = fx
		users[id] = st
	return users[id]

## Gives a player the poker: the head in their hand and the shaft back to the unit.
func pick_up(p) -> void:
	p.tool = "poker"
	var prop := Node3D.new()
	prop.name = "PokerProp"
	var st := _state(p)
	st["state"] = ""
	if engine:
		# (held by the shaft below the motor, the head down in front of them)
		var ep := _engine_poker()
		ep.position = Vector3(0, -1.42, 0.05)
		prop.add_child(ep)
		p.hand_r.add_child(prop)
		game.sfx.hit("clank")
		p.bounce()
		return
	var head := F.prop("PokerHead")
	# (held by the hose, the head hanging below the hand)
	head.position = Vector3(0, -0.4, 0.05)
	prop.add_child(F.beam(Vector3.ZERO, Vector3(0, -0.4, 0.05), 0.045, F.mat("hose")))
	head.name = "Head"
	prop.add_child(head)
	p.hand_r.add_child(prop)
	# (the flexible shaft: a run of short pieces, so it can sag and lie on the deck)
	var hose := Node3D.new()
	hose.name = "PokerShaft"
	for i in SHAFT_SEGS:
		hose.add_child(F.cylinder(0.035, 1.0, F.mat("hose"), Vector3.ZERO, 6))
	game.add_child(hose)
	st["hose"] = hose
	game.sfx.hit("clank")
	p.bounce()

func put_down(p) -> void:
	p.tool = ""
	p.busy = ""
	var prop: Node = p.hand_r.get_node_or_null("PokerProp")
	if prop:
		prop.queue_free()
	var st := _state(p)
	if st.has("hose"):
		(st["hose"] as Node).queue_free()
		st.erase("hose")
	(st["fx"] as Node3D).set("rate", 0.0)
	st["state"] = ""
	p.model.position = Vector3.ZERO

## How much a lift on the bubbles fades the poker's help (a right slump call
## is 0.05; there are a lot more lifts than loads).
const LIFT_STEP := 0.012

func _crew(who) -> bool:
	return who.get("role") != null and who.get("role") != ""

## One frame of plunging. Returns true while the poker is in the concrete or
## being withdrawn.
func _work(who, st: Dictionary, holding: bool, delta: float, compact_t: float) -> bool:
	var fx: Node3D = st["fx"]
	match st["state"]:
		"":
			if holding:
				var local: Vector3 = st["spot"]
				if pour.height_at(local) < 0.06:
					return false
				st["state"] = "in"
				st["t"] = 0.0
				st["done_t"] = 0.0
				# (the head goes in: a ring shivers out across the surface and a few flecks jump)
				var top: Vector3 = pour.global_position + Vector3(local.x, pour.height_at(local), local.z)
				game.impact.splash(top, 0.0, game.impact.CONCRETE)
				st["bled"] = false
				st["raw0"] = maxi(1, pour.raw_count(local, R))
				# Pay follows the raw concrete this plunge really compacts:
				# none for going back into what's already been done
				var need: Vector2i = pour.poke_need(local, R)
				st["pay_raw"] = need.x
				st["pay_tot"] = maxi(1, need.y)
				st["lift_w"] = 0.0
				st["edge"] = engine and pour.rule != null and pour.rule.in_band(local)
				if need.x == 0 and _crew(who) and not who.bot and Time.get_ticks_msec() * 0.001 - float(st.get("told_at", -9.0)) > 3.0:
					st["told_at"] = Time.get_ticks_msec() * 0.001
					game.pop("already poked: find the purple", pour.global_position + local + Vector3(0, 1.2, 0), Color("b48cff"))
				fx.call("clear")
				fx.set("sheen", 0.0)
				fx.set("bleed", 0.0)
				game.sfx.hit("poker_glug")
				return true
			return false
		"in":
			st["t"] += delta
			var local: Vector3 = st["spot"]
			var left: int = pour.vibrate(local, R * 1.15, delta, compact_t)
			if left > 0:
				# (creeping along into fresh purple: that's more to be paid for)
				st["pay_raw"] = maxi(int(st.get("pay_raw", 0)), pour.poke_need(local, R).x)
			var prog: float = 1.0 - float(left) / float(st["raw0"])
			# Bubbles come hard as it goes in, slow, and stop: then lift.
			# The cream comes up as it compacts; hold on and the bleed water
			# pools on top
			fx.position = Vector3(local.x, pour.height_at(local), local.z)
			fx.set("rate", 0.0 if left == 0 else lerpf(1.0, 0.15, clampf(prog, 0.0, 1.0)))
			fx.set("sheen", clampf(prog, 0.0, 1.0))
			fx.set("bleed", clampf((st["done_t"] - OVER_T * 0.5) / (OVER_T * 0.5), 0.0, 1.0))
			if left == 0:
				if st["done_t"] == 0.0:
					game.sfx.hit("chime")
					if _crew(who):
						# Full pay once a quarter of the circle was raw; a
						# sliver pays a sliver, and nothing raw pays nothing
						var w := clampf(float(st.get("pay_raw", 0)) / (float(st.get("pay_tot", 1)) * FULL_PAY_SHARE), 0.0, 1.0)
						st["pay_raw"] = 0
						st["lift_w"] = maxf(float(st.get("lift_w", 0.0)), w)
						if w > 0.0:
							game.score.award(who, roundi(5.0 * w), "Poker")
							game.haptic(who, "30,40,30")
							if st.get("edge", false):
								game.score.award(who, EDGE_PAY, "Between the form and the bars")
				st["done_t"] += delta
				if st["done_t"] > OVER_T and not st["bled"]:
					st["bled"] = true
					pour.mark_bleed(local, R * 0.6)
					game.sfx.hit("hiss")
					if _crew(who):
						game.score.award(who, -10, "Over-vibrated")
						if game.has_method("learned"):
							game.learned(who, false)
						game.pop("bleed water!", pour.global_position + local + Vector3(0, 1.2, 0), Color("6fa8dc"))
			if not holding:
				if st["done_t"] > 0.0 and not st["bled"] and _crew(who) and float(st.get("lift_w", 0.0)) > 0.0:
					game.score.award(who, maxi(1, roundi(2.0 * float(st["lift_w"]))), "Poker")
					# (lifted on the bubbles, before the bleed: the poker's
					# real call, and what fades their help)
					if game.has_method("learned"):
						game.learned(who, true, LIFT_STEP)
				st["state"] = "out"
				st["t"] = 0.0
				fx.set("rate", 0.0)
			return true
		"out":
			st["t"] += delta
			if st["t"] > 0.35:
				st["state"] = ""
				return false
			return true
	return false

## How fast someone holding the poker can walk: a slow creep while it's in.
func speed_k(p) -> float:
	if p.tool != "poker":
		return 1.0
	return CREEP if _state(p)["state"] == "in" else 1.0

## The person on the poker. Returns true (they're always handled while holding it).
##
## Hold A to put it in and keep holding: you can creep it along a little way
## (slowly, LEASH metres from where it went in) while it works. When you can't
## go any further, or the purple's all gone, let go and walk on.
func handle_player(p, delta: float) -> bool:
	if p.tool != "poker":
		return false
	var st := _state(p)
	if game.phase != "pour":
		put_down(p)
		return true
	var local: Vector3 = p.position - pour.position
	local.y = 0.0
	var at_end := false
	if st["state"] == "in" and st.has("origin"):
		# On the leash: it won't come any further from where it went in
		var o: Vector3 = st["origin"]
		var off := local - o
		if off.length() > LEASH:
			off = off.normalized() * LEASH
			local = o + off
			p.position.x = pour.position.x + local.x
			p.position.z = pour.position.z + local.z
		at_end = off.length() > LEASH - 0.12
	var was: String = st["state"]
	if st["state"] in ["", "in"]:
		st["spot"] = local + Vector3(sin(p.model.rotation.y), 0, cos(p.model.rotation.y)) * 0.45
	# (hold A, or push the right stick down / hold the phone's pad: motion.gd)
	var busy_now := _work(p, st, Motion.held(p, Motion.STEADY), delta, COMPACT_T / WorkPace.rain_k())   # (slower in heavy rain: work_pace.gd)
	if was == "" and st["state"] == "in":
		st["origin"] = local
	p.busy = "plunge" if busy_now else ""
	var prop: Node3D = p.hand_r.get_node_or_null("PokerProp")
	match st["state"]:
		"in":
			var left: int = pour.raw_count(st["spot"], R)
			st["raw0"] = maxi(int(st["raw0"]), left)
			if left > 0:
				st["done_t"] = 0.0
			var prog := 1.0 - float(left) / float(st["raw0"])
			var done: bool = left == 0
			# The bubbles are the timer: when they stop, lift. New to the job,
			# the button fills gold as they slow and says when; that fades
			# with the gold, and then it's the bubbles. (It won't reach any
			# further on the leash: that still goes red.)
			var tell: bool = p.bot or game.gold_level(p) > 0.35
			if at_end and not done:
				Motion.ask(p, Motion.STEADY)
				p.cue("action", "let go", clampf(prog, 0.0, 1.0), true, Vector2(-1, -1), not p.bot)
			else:
				Motion.ask(p, Motion.STEADY)
				p.cue("action", "bubbles stopped: lift slowly" if done and tell else "hold still till the bubbles stop", clampf(prog, 0.0, 1.0) if tell else -1.0, false)
				p.gold(not p.bot and tell)
			# Leaning on it with both hands; the whole chibi buzzes with it
			var buzz := (1.0 - prog * 0.6) * 0.025
			p.model.position = Vector3(sin(game.phase_t * 83.0), 0, cos(game.phase_t * 71.0)) * buzz
			p.pose_arms(Vector3(-0.55, 0, -0.05), Vector3(-0.4 + 0.06 * sin(game.phase_t * 70.0), 0, 0.08))
			# Bent over the shaft, knees in, weight on it
			p.lean(0.36, 0.7)
			p.crouch(0.08)
			if prop:
				var dip := clampf(st["t"] * 3.0, 0.0, 1.0)
				prop.position = Vector3(sin(game.phase_t * 90.0) * 0.012, -0.25 * dip, 0)
			if fmod(st["t"], 0.3) < delta:
				game.haptic(p, "70" if not done else "25")
		"out":
			p.model.position = Vector3.ZERO
			p.pose_arms(Vector3(-0.9, 0, -0.1), Vector3(-0.9, 0, 0.1))
			# Straightening up as it comes out, slowly
			p.lean(0.36 * clampf(1.0 - st["t"] / 0.35, 0.0, 1.0), 0.7)
			if prop:
				prop.position = Vector3(0, -0.25 * (1.0 - st["t"] / 0.35), 0)
		_:
			p.model.position = Vector3.ZERO
			if prop:
				prop.position = Vector3.ZERO
			var raw: int = pour.raw_count(st["spot"], R)
			if raw > 0:
				Motion.ask(p, Motion.STEADY)
				p.cue("action", "plunge" + Motion.how(p, Motion.STEADY), -1.0, true)
				# Gold: a good spot, the circle well into the purple
				if not p.bot:
					p.gold(pour.raw_share(st["spot"], R) >= GOOD_SHARE)
			p.pose_arms(Vector3(-0.8, 0, -0.2), Vector3(-0.8, 0, 0.2))
			p.lean(0.14)     # (over the poker, looking for the next spot)
			if engine:
				# (the engine's in your hands: nothing to tow)
				if p.slow_pressed():
					game.call_boom(p.position)
				if p.leave_pressed():
					put_down(p)
					return true
				_draw_hose(p, st)
				return true
			# Tow the drive unit along behind you
			var ud := _unit_world()
			var dist := Vector2(p.position.x - ud.x, p.position.z - ud.z).length()
			if p.alt_held():
				var to: Vector3 = p.position - game.rig.position
				to.y = 0.0
				var dir: Vector3 = to - unit_local
				if dir.length() > 1.4:
					unit_local += dir.normalized() * minf(dir.length() - 1.4, 3.2 * delta)
					unit.position = unit_local
			if p.slow_pressed():
				game.call_boom(p.position)
			if p.leave_pressed():
				put_down(p)
				return true
			# Walk further than the shaft reaches and you drag the unit along
			if dist > HOSE_LEN:
				var pull := Vector3(p.position.x - ud.x, 0, p.position.z - ud.z).normalized() * (dist - HOSE_LEN)
				unit_local += pull
				unit_local.x = clampf(unit_local.x, game.SC.x - game.BW * 0.5 + 0.4, game.SC.x + game.BW * 0.5 - 0.4)
				unit_local.z = clampf(unit_local.z, game.SC.z - game.BD * 0.5 + 0.4, game.SC.z + game.BD * 0.5 - 0.4)
				unit.position = unit_local
	_draw_hose(p, st)
	return true

func _unit_world() -> Vector3:
	return game.rig.position + unit_local

const SHAFT_SEGS := 9
const SHAFT_LEN := 5.0      # m of shaft let out when they're close to the drive unit

## The shaft from the drive unit to the hand: slack, it drops to the deck and lies there in a lazy
## curve; pulled out near its length it comes up off the deck and runs straighter. (The animator
## critic: "the poker cable is a dead-straight taut line".)
func _draw_hose(p, st: Dictionary) -> void:
	if not st.has("hose"):
		return
	var a := _unit_world() + Vector3(-0.36, 0.3, 0)
	var b: Vector3 = p.hand_r.global_position
	var hose: Node3D = st["hose"]
	var d := b - a
	var ln := d.length()
	if ln < 0.05:
		return
	# (it's let out as they go, so there's always a little more of it than the straight line)
	var run := maxf(SHAFT_LEN, ln * 1.08)
	var slack := sqrt(maxf(run * run - ln * ln, 0.0)) * 0.5
	var floor_y: float = minf(p.global_position.y, a.y - 0.3) + 0.04
	var flat := Vector3(d.x, 0, d.z)
	var side := flat.cross(Vector3.UP).normalized() if flat.length() > 0.01 else Vector3.RIGHT
	var wig := minf(slack * 0.25, 0.35)
	var prev := a
	var n := hose.get_child_count()
	for i in n:
		var u := float(i + 1) / n
		var q := a.lerp(b, u)
		q.y = maxf(q.y - slack * 4.0 * u * (1.0 - u), floor_y)
		# (where it lies on the deck it wanders a little, the way a hose does)
		q += side * wig * sin(u * PI * 2.0) * (1.0 - absf(2.0 * u - 1.0))
		var seg := hose.get_child(i) as MeshInstance3D
		var sd := q - prev
		var sl := sd.length()
		if sl > 0.001:
			var dir := sd / sl
			var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
			seg.global_transform = Transform3D(Basis.looking_at(dir, up) * Basis(Vector3.RIGHT, -PI * 0.5), (prev + q) * 0.5)
			seg.scale = Vector3(1, sl + 0.02, 1)
		prev = q

## A crew concreter standing at `local`: plunge, wait for the bubbles to stop,
## lift out. Returns true while they're busy at this spot.
func npc_work(n: Node3D, local: Vector3, delta: float) -> bool:
	var st := _state(n)
	if st["state"] == "":
		st["spot"] = local
	var raw: int = pour.raw_count(st["spot"], R)
	if st["state"] == "" and raw == 0:
		return false
	var want: bool = st["state"] != "in" or raw > 0
	if st["state"] == "in" and st["t"] > 4.0:
		want = false
	var busy_now := _work(n, st, want, delta, NPC_T / WorkPace.rain_k())
	var al: Node3D = n.get_node("ArmL")
	var ar: Node3D = n.get_node("ArmR")
	if st["state"] == "in":
		al.rotation = Vector3(-0.6, 0, -0.1)
		ar.rotation = Vector3(-0.35 + 0.05 * sin(game.phase_t * 70.0), 0, 0.1)
	return busy_now

func npc_idle(n: Node3D) -> void:
	var st := _state(n)
	(st["fx"] as Node3D).set("rate", 0.0)
	st["state"] = ""

## Pour-local spot a poker-width on from `from` that's still raw, or INF.
func next_spot(from: Vector3) -> Vector3:
	var best := 1e9
	var out := Vector3(INF, 0, 0)
	var g: Vector3 = pour.needs_vibrating(from)
	if g.x == INF:
		return out
	# Prefer a spot about 1.5 R away, overlapping the last
	for k in 12:
		var ang := k * TAU / 12.0
		var c := from + Vector3(cos(ang), 0, sin(ang)) * R * 1.4
		var raw: int = pour.raw_count(c, R * 0.7)
		if raw > 3:
			var d := c.distance_to(g)
			if engine and pour.rule != null and pour.rule.in_band(c):
				d -= 0.5   # (the engine poker's handy in between the form and the bars)
			if d < best:
				best = d
				out = c
	return out if out.x != INF else g

func update(delta: float) -> void:
	# The surface trembles round every poker that's in, and the drone follows
	# the nearest one a person is working
	var shiver: Array = []
	var loud := 0.0
	var pitch := 0.0
	var ll = pour.smat.get_shader_parameter("low_light") if pour.smat else null
	var dim: float = float(ll) if ll != null else 0.0
	for id in users:
		var st: Dictionary = users[id]
		var fx: Node3D = st["fx"]
		fx.set("low_light", dim)
		if st["state"] != "in":
			# Lifted out: the cream and any puddle settle back into the slab
			fx.set("rate", 0.0)
			fx.set("sheen", move_toward(float(fx.get("sheen")), 0.0, delta * 0.8))
			fx.set("bleed", move_toward(float(fx.get("bleed")), 0.0, delta * 0.4))
		if st["state"] == "in" and shiver.size() < 4:
			var sp: Vector3 = st["spot"]
			var prog := 1.0 - float(pour.raw_count(sp, R)) / float(maxi(1, st["raw0"]))
			shiver.append(Vector4(sp.x, sp.z, 1.0 - prog * 0.7, 0.0))
			var who = instance_from_id(id)
			var k := 0.45
			if who != null and who.get("bot") == false:
				k = 1.0
			if k > loud:
				loud = k
				pitch = prog
	pour.set_shiver(shiver)
	game.sfx.rumble = loud if game.phase == "pour" else 0.0
	game.sfx.rumble_pitch = pitch
	if loud > 0.0:
		_plop_t -= delta
		if _plop_t <= 0.0 and pitch < 0.95:
			_plop_t = randf_range(0.08, 0.3) + pitch * 0.4
			game.sfx.hit("plop")
	var motor: Node3D = unit.get_node("Motor")
	motor.position.y = 0.3 + (0.012 * sin(game.phase_t * 80.0) if game.phase == "pour" else 0.0)
	# The hint for a person holding the poker
	hint.visible = false
	for p in game.players:
		if p.tool == "poker" and not p.bot and _state(p)["state"] == "":
			var local: Vector3 = p.position - pour.position
			local.y = 0.0
			var spot := next_spot(local)
			if spot.x != INF:
				hint.visible = true
				hint.position = Vector3(spot.x, pour.height_at(spot) + 0.45 + 0.12 * sin(game.phase_t * 5.0), spot.z)
				_hint_mat.albedo_color.a = 0.35 + 0.25 * sin(game.phase_t * 5.0)
			break

func clear() -> void:
	hint.visible = false
	for p in game.players:
		if p.tool == "poker":
			put_down(p)
	for id in users:
		var fx: Node3D = users[id]["fx"]
		fx.set("rate", 0.0)
		fx.set("sheen", 0.0)
		fx.set("bleed", 0.0)
		fx.call("clear")
		users[id]["state"] = ""
	pour.set_shiver([])
	game.sfx.rumble = 0.0
