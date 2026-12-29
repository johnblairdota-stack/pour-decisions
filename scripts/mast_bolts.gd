## The joint between two Liebherr HC tower sections, done up the real way
## (John, 3 Dec 2026, thread "Match the real Liebherr tower sections"; passes
## after the 4 Dec critics). Each corner leg of both sections ends in two bolt sleeves,
## and two high-tensile bolts go up through each pair of sleeves: 8 a joint.
##
## The section sits down ONCE, at the first corner: inch the frame's rams till
## the new section's sleeves sit on the old ones and the holes line up, then
## the podger. After that the work goes in passes, as on site:
##   PASS 1  every bolt in and nipped up, a corner at a time: the corner's bolt
##           set off the tray, podger the holes true, then each bolt up through
##           (Motion STAB, or A) and its nut run down and nipped (TWIST, or hold A)
##   PASS 2  torque, across the diagonals like wheel nuts (ORDER[2]): the
##           hydraulic wrench on the nut, hold while its pump runs and the dial
##           climbs, let go in the green (Motion TORQUE, or hold A). Short of
##           it: hold again. Past it: over-tight, back it off and do it again.
##   PASS 3  a paint-pen stripe across nut, bolt end and sleeve (PULL, or hold A)
##   WALK-ROUND  before the boom settles: any bolt with no paint mark is ringed
##           on the tower and the chart, and someone goes back to mark it.
## A second person (a player at the rigger's frame, or the poker hand's bot
## once the tag lines are off) bolts the opposite corners: SIDE.
## Liebherr's torque figure is only in the crane's assembly manual, which isn't
## public, so the dial reads "set torque", not a number.
## PAY RULE: a corner pays once for being drifted true, a bolt once when it's
## torqued in the green and once when it's marked. Nothing for spinning,
## re-torquing, an over-tight bolt or a mark the walk-round had to ask for.
extends Node3D

const F := preload("res://scripts/factory.gd")
const Motion := preload("res://scripts/motion.gd")
const BoltChart := preload("res://scripts/bolt_chart.gd")

const PER := 2              # bolts per corner
## A corner's two bolts go through sleeves on the post's two outer faces: SLEEVE long and SLEEVE_R round,
## OUT out from the middle of the face, ALONG along it (tools/blender/liebherr.py has the same numbers)
const SLEEVE := 0.17
const SLEEVE_R := 0.066
const OUT := 0.044          # out past the tower's face
const ALONG := 0.155        # in from the tower's corner
const HALF := (OUT + ALONG) * 0.5 * 1.41421   # half the gap between a corner's two bolts
const N := 8                # bolts per joint
const NUT_T := 1.3          # s of held A (or a few thumb circles) to run a nut down and nip it up
const TORQUE_T := 1.6       # s of the wrench's pump running for the dial to reach full scale
const OVER := 1.12          # the dial past here: it's over-tight on its own
const MARK_T := 0.45        # s of drawing the paint pen across
const BOLT_T := 0.3         # s the bolt takes to slide up through
const PODGER_T := 0.45
const MISS := [0.12, 0.06, 0.02]   # a bot forgetting a paint mark, by bot tier
const SECURED_T := 1.8      # s SECTION SECURED shows before the boom settles
const WALK_SPEED := 2.2     # m/s round the frame's platform between corners
const KEYS := ["rigger", "mate"]
## Whose corners are whose when two are bolting: always on opposite corners
## (climb._corner: 0 and 1 are opposite, so are 2 and 3)
const SIDE := {"rigger": [0, 2], "mate": [1, 3]}
## Bolt b is corner b / 2, bolt b % 2 on it. Pass 1 and 3 go corner by corner;
## the torque goes across the diagonals: one bolt a corner, round, then the second.
const ORDER := {1: [0, 1, 2, 3, 4, 5, 6, 7], 2: [0, 2, 4, 6, 1, 3, 5, 7], 3: [0, 1, 2, 3, 4, 5, 6, 7]}

var climb
var corners: Array = []     # per corner: dir, leg, base, lower, upper, hole_mat, bolts[], nuts[], marks[]
var kits: Array = []        # per job slot (KEYS): wrench, glow, needle, arm, pen, podger
var rings: Array = []       # per bolt: the walk-round's ring and arrow
var chart: Control

var st: Array = []          # per bolt: 0 none, 1 in and nipped, 2 torqued, 3 marked
var skipped: Array = []     # torqued, but a bot walked past without the paint pen
var asked: Array = []       # sent back by the walk-round: marked properly this time
var ready_c: Array = []     # per corner: drifted true, bolts can go in
var set_on: Array = []      # per corner: its bolt set's off the tray
var seated := false
var pass_n := 1
var jobs := {}              # "rigger" / "mate" -> the job dict (_new_job)
var walk: Array = []        # bolts the walk-round found bare
var secured_t := -1.0
var over_tight := 0
var _alert := ""
var _miss_test := OS.get_cmdline_user_args().has("--missmark")

func build(owner_climb) -> void:
	climb = owner_climb
	var yellow := F.mat("yellow_dark", true)
	var steel := F.mat("steel", true)
	var black := F.color_mat(Color("23272c"))
	for i in climb.PINS:
		var c := {}
		var hm := StandardMaterial3D.new()
		hm.albedo_color = Color("a87408")
		hm.emission_enabled = true
		hm.emission = Color.BLACK
		c["hole_mat"] = hm
		# The bolt sleeves: a pair on the old section's top, a pair on the new one's foot. Each has a
		# collar at the joint that lights while the holes are being lined up
		for key in ["lower", "upper"]:
			var fl := Node3D.new()
			c[key] = fl
			for k in PER:
				var at := Vector3(HALF if k == 0 else -HALF, 0, 0)
				fl.add_child(F.cylinder(SLEEVE_R, SLEEVE, yellow, at, 12))
				fl.add_child(F.cylinder(SLEEVE_R + 0.006, 0.03, hm, at + Vector3(0, SLEEVE * (0.5 if key == "lower" else -0.5), 0), 12))
			fl.visible = false
			add_child(fl)
		var bs: Array = []
		var ns: Array = []
		var ms: Array = []
		for k in PER:
			# A bolt (drawn a touch bigger than an M45 so it reads on a TV): hex head
			# hard up under the lower sleeve, the shank up through both
			var b := Node3D.new()
			b.add_child(F.cylinder(0.034, SLEEVE * 2.0 + 0.12, steel, Vector3(0, SLEEVE + 0.06, 0), 8))
			b.add_child(F.cylinder(0.072, 0.05, black, Vector3(0, -0.025, 0), 6))
			b.visible = false
			add_child(b)
			bs.append(b)
			var n := F.cylinder(0.07, 0.065, black, Vector3.ZERO, 6)
			n.visible = false
			add_child(n)
			ns.append(n)
			# The paint mark: a stripe down the nut, the bolt's end and onto the sleeve
			var m := F.box(Vector3(0.03, 0.17, 0.03), F.color_mat(Color("ffd23f")))
			m.visible = false
			add_child(m)
			ms.append(m)
		c["bolts"] = bs
		c["nuts"] = ns
		c["marks"] = ms
		corners.append(c)
	for key in KEYS:
		kits.append(_build_kit())
	# The walk-round's ring round a bare nut, and an arrow down onto it
	for b in N:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.11
		tm.outer_radius = 0.16
		ring.mesh = tm
		var rm := StandardMaterial3D.new()
		rm.albedo_color = Color("ff3b2f")
		rm.emission_enabled = true
		rm.emission = Color("ff3b2f")
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ring.material_override = rm
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.visible = false
		add_child(ring)
		var arrow: Node3D = climb._arrow(Color("ff3b2f"), 0.28)
		var tag := F.label3d("NO MARK!", 64, Color("ff3b2f"))
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.outline_size = 18
		tag.no_depth_test = true
		tag.pixel_size = 0.004
		tag.visible = false
		add_child(tag)
		rings.append({"ring": ring, "arrow": arrow, "tag": tag})

## A bolting kit for one person: the hydraulic torque wrench (a red body round
## a hex socket, a big dial on top with its green window and a needle, and the
## reaction arm out against the next nut along), the paint pen and a podger.
func _build_kit() -> Dictionary:
	var kit := {}
	var w := Node3D.new()
	w.add_child(F.cylinder(0.1, 0.13, F.color_mat(Color("2b2f35")), Vector3(0, 0.065, 0), 8))
	w.add_child(F.box(Vector3(0.17, 0.18, 0.4), F.color_mat(Color("e5383b"), true), Vector3(0, 0.17, 0.17)))
	# The hose to the pump
	w.add_child(F.cylinder(0.022, 0.5, F.color_mat(Color("15171d")), Vector3(0, 0.17, 0.6), 6))
	(w.get_child(2) as Node3D).rotation.x = PI * 0.5
	# The dial: a white face tilted up toward whoever's watching, a green
	# window, a red "over" past it, and the needle
	var dial := Node3D.new()
	dial.position = Vector3(0, 0.29, 0.12)
	dial.rotation.x = -0.6
	w.add_child(dial)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color("f4f7fa")
	glow.emission_enabled = true
	glow.emission = Color.BLACK
	var face := F.cylinder(0.11, 0.02, glow, Vector3.ZERO, 20)
	dial.add_child(face)
	var green := F.color_mat(Color("2fbf5b"))
	var red := F.color_mat(Color("ff3b2f"))
	for s in 4:
		var u: float = climb.SWEET + climb.SWEET_W * (s + 0.5) / 4.0
		dial.add_child(_tick(u, green))
	for s in 2:
		dial.add_child(_tick(climb.SWEET + climb.SWEET_W + 0.06 + 0.08 * s, red))
	var needle := Node3D.new()
	needle.position = Vector3(0, 0.02, 0)
	needle.add_child(F.box(Vector3(0.014, 0.012, 0.1), F.color_mat(Color("15171d")), Vector3(0, 0, -0.045)))
	dial.add_child(needle)
	# The reaction arm: out sideways against the bolt next to it
	var arm := F.box(Vector3(0.26, 0.06, 0.07), F.color_mat(Color("2b2f35")), Vector3(-0.13, 0.04, 0))
	w.add_child(arm)
	w.visible = false
	add_child(w)
	kit["wrench"] = w
	kit["glow"] = glow
	kit["needle"] = needle
	kit["arm"] = arm
	var pen := Node3D.new()
	pen.add_child(F.cylinder(0.03, 0.26, F.color_mat(Color("ffd23f")), Vector3(0, 0.13, 0), 8))
	pen.add_child(F.cylinder(0.031, 0.06, F.color_mat(Color("15171d")), Vector3(0, 0.27, 0), 8))
	pen.visible = false
	add_child(pen)
	kit["pen"] = pen
	# Podger: a tapered steel spike for drawing the holes into line
	var podger := Node3D.new()
	var pc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 0.0
	cm.height = 0.55
	pc.mesh = cm
	pc.material_override = F.mat("steel", true)
	pc.rotation.x = -PI * 0.5
	podger.add_child(pc)
	podger.visible = false
	add_child(podger)
	kit["podger"] = podger
	return kit

## A tick on the dial's rim at dial reading u (0..OVER over -135..+135 degrees).
func _tick(u: float, m: Material) -> Node3D:
	var t := F.box(Vector3(0.025, 0.012, 0.03), m)
	var a := _dial_angle(u)
	t.position = Vector3(sin(a) * 0.085, 0.012, -cos(a) * 0.085)
	t.rotation.y = -a
	return t

static func _dial_angle(u: float) -> float:
	return deg_to_rad(-135.0 + 270.0 * clampf(u / OVER, 0.0, 1.0))

# ------------------------------------------------------------------ set-up

## A new section's on the frame: lay the props out on the joint at height gb
## (the old section's top) and start the bolting from the beginning.
func show_joint(gb: float) -> void:
	st.clear()
	skipped.clear()
	asked.clear()
	for b in N:
		st.append(0)
		skipped.append(false)
		asked.append(false)
	ready_c = [false, false, false, false]
	set_on = [false, false, false, false]
	seated = false
	pass_n = 1
	walk.clear()
	secured_t = -1.0
	for key in jobs.keys():
		_reset(jobs[key])
	for i in corners.size():
		var c: Dictionary = corners[i]
		var d: Vector3 = climb._corner(i)
		c["dir"] = d
		# The corner leg (the frame's posts are just outside it)
		c["leg"] = Vector3(climb.LAT_X, gb, 0) + d * (climb.LW * 0.5 * 1.414 - 0.12)
		c["base"] = (c["leg"] as Vector3) + d * 0.12
		c["mid"] = Vector3(climb.LAT_X, gb, 0) + d * ((climb.LW + OUT - ALONG) * 0.5 * 1.41421)
		for key in ["lower", "upper"]:
			var fl: Node3D = c[key]
			fl.visible = true
			fl.basis = Basis.looking_at(d, Vector3.UP)
	if chart == null and climb.game.hud != null:
		# (the HUD's built after the climb: the chart joins it the first time it's wanted)
		chart = BoltChart.new(self)
		climb.game.hud._root.add_child(chart)
	if chart != null:
		# (with the kit drawing up, the chart's in the tracker's card at the joint: kit_track.gd)
		chart.visible = not climb.game.hud.assembly_on
	update(0.0)

func hide_all() -> void:
	for c in corners:
		for key in ["lower", "upper"]:
			(c[key] as Node3D).visible = false
		for k in PER:
			(c["bolts"][k] as Node3D).visible = false
			(c["nuts"][k] as Node3D).visible = false
			(c["marks"][k] as Node3D).visible = false
	for kit in kits:
		for key in ["wrench", "pen", "podger"]:
			(kit[key] as Node3D).visible = false
	for r in rings:
		(r["ring"] as Node3D).visible = false
		(r["arrow"] as Node3D).visible = false
		(r["tag"] as Node3D).visible = false
	if chart != null:
		chart.visible = false
	walk.clear()
	_set_alert("")
	for key in jobs.keys():
		var who = jobs[key]["who"]
		if who != null:
			unpose(who)
	jobs.clear()

func _new_job() -> Dictionary:
	var j := {"b": -1, "sub": "wait", "why": "", "who": null}
	_reset(j)
	return j

func _reset(j: Dictionary) -> void:
	j["b"] = -1
	j["sub"] = "wait"
	j["why"] = ""
	j["nut"] = 0.0
	j["mark"] = 0.0
	j["power"] = 0.0
	j["winding"] = false
	j["cool"] = 0.0
	j["bolt_t"] = -1.0
	j["podger_t"] = -1.0
	j["jam"] = false
	j["mv"] = false
	j["lever"] = 0.0
	j["retry"] = 0.0
	j["click"] = 0.0
	j["then"] = ""

func _log(text: String) -> void:
	if climb.game.autotest:
		print("[autotest]   bolts: " + text)

func job(key: String) -> Dictionary:
	if not jobs.has(key):
		_log("%s on the bolts" % key)
		jobs[key] = _new_job()
		pick(key)
	return jobs[key]

## The job a player's on (by what they're busy at), or an empty one.
func job_of(p) -> Dictionary:
	if p != null and jobs.has(String(p.busy)):
		return jobs[String(p.busy)]
	return {}

## A job by key, or an empty one (read-only: doesn't start a job).
func job_of_key(key: String) -> Dictionary:
	return jobs.get(key, {})

## Someone's stepped off the frame: whatever bolt they had goes back to
## whoever's next (a bolt pushed up but not nipped drops back out).
func release(key: String) -> void:
	if not jobs.has(key):
		return
	var who = jobs[key]["who"]
	if who != null:
		unpose(who)
	jobs.erase(key)
	_kit(key)["wrench"].visible = false
	_kit(key)["pen"].visible = false
	_kit(key)["podger"].visible = false

func _kit(key: String) -> Dictionary:
	return kits[maxi(0, KEYS.find(key))]

static func corner_of(b: int) -> int:
	return b / PER

## A second pair of hands would help: the rigger's on and there's a good
## few bolts still to do.
func mate_wanted() -> bool:
	if not jobs.has("rigger") or jobs.has("mate") or secured_t >= 0.0 or not seated:
		return false
	var left := 0
	for b in N:
		if st[b] < 3:
			left += 3 - int(st[b])
	return left >= 6

# ------------------------------------------------------------------ who does what next

func _taken(c: int, key: String) -> bool:
	for other in jobs:
		if other != key and int(jobs[other]["b"]) >= 0 and corner_of(int(jobs[other]["b"])) == c:
			return true
	return false

func _need(b: int) -> bool:
	return int(st[b]) < pass_n and not (pass_n == 3 and skipped[b])

func _pass_done() -> bool:
	for b in N:
		if _need(b):
			return false
	return true

## The next bolt for this job: their own corners first, then any free one.
func pick(key: String) -> void:
	var j: Dictionary = jobs[key]
	_reset(j)
	if secured_t >= 0.0:
		j["sub"] = "done"
		return
	if not seated:
		# The section sits down once, at the first corner
		if _taken(0, key):
			j["why"] = "your mate's sitting it down"
			return
		j["b"] = 0
		_start_corner(j, 0)
		return
	if _pass_done():
		_next_pass()
		if secured_t >= 0.0:
			j["sub"] = "done"
			return
	var mine: Array = SIDE[key] if jobs.size() > 1 else [0, 1, 2, 3]
	# (the last of the torque pass is your mate's: start marking your own side's torqued nuts)
	var passes := [pass_n, 3] if pass_n == 2 else [pass_n]
	for pn in passes:
		for own in [true, false]:
			for b in ORDER[mini(pn, 3)]:
				var c := corner_of(b)
				if (c in mine) != own or _taken(c, key):
					continue
				if pn == pass_n and not _need(b):
					continue
				if pn != pass_n and (int(st[b]) != 2 or skipped[b]):
					continue
				if pn == 3 and not asked[b] and _misses(j, b):
					continue
				j["b"] = b
				match pn:
					1:
						if ready_c[c]:
							j["sub"] = "bolt"
						else:
							_start_corner(j, c)
					2:
						j["sub"] = "torque"
					_:
						# (one the walk-round sent them back to: check its torque before the mark)
						j["sub"] = "torque" if asked[b] else "mark"
				return
	if _pass_done():
		pick(key)
		return
	j["why"] = "your mate's on the last of this pass"

## A bot sometimes walks past a nut without the paint pen: the walk-round finds
## it. (Test only, `--missmark`: bolt 6 is always missed the first time round.)
func _misses(j: Dictionary, b: int) -> bool:
	var forced: bool = b == 5 and _miss_test
	if forced or (j["who"] != null and j["who"].bot and randf() < MISS[clampi(climb.game.score.bot_tier, 0, 2)]):
		skipped[b] = true
		return true
	return false

## A corner's bolt set off the tray, then the podger.
func _start_corner(j: Dictionary, c: int) -> void:
	if not set_on[c]:
		if climb.pinsets <= 0:
			j["sub"] = "wait"
			j["why"] = "bolts coming up the haul rope"
			return
		climb.pinsets -= 1
		set_on[c] = true
		climb.game.sfx.hit("tink")
	j["sub"] = "align" if not seated else "podger"

func _next_pass() -> void:
	pass_n += 1
	_log("pass %d (%s)" % [pass_n, ", ".join(jobs.keys())])
	match pass_n:
		2:
			climb.game.hud.toast("All 8 in and nipped up. PASS 2: torque them across the diagonals.", 2.6)
		3:
			climb.game.hud.toast("All 8 torqued. PASS 3: paint marks.", 2.4)
		4:
			_walk_round()

## Before the boom settles: round all eight, looking for the paint.
func _walk_round() -> void:
	walk.clear()
	for b in N:
		if int(st[b]) < 3:
			walk.append(b)
	if walk.is_empty():
		_secure()
		return
	# Found some bare: they're a safety note, and someone goes back for them
	_log("walk-round found %d bare: %s" % [walk.size(), str(walk)])
	climb.unclipped += walk.size()     # (a slip all the same, even caught: what it costs is a game choice, John 6 Dec)
	for b in walk:
		skipped[b] = false
		asked[b] = true
	pass_n = 3
	climb.game.sfx.hit("buzz")
	var names := []
	for b in walk:
		names.append(str(b + 1))
	_set_alert("WALK-ROUND: bolt %s %s no paint mark. Back to %s and mark %s!" % [
		" & ".join(names), "has" if walk.size() == 1 else "have", "it" if walk.size() == 1 else "them", "it" if walk.size() == 1 else "them"])

func _secure() -> void:
	secured_t = 0.0
	_log("section secured (over-tight so far %d)" % over_tight)
	walk.clear()
	_set_alert("")
	if chart != null:
		chart.secured()
	climb.game.sfx.hit("chime")
	climb.game.shake = maxf(climb.game.shake, 0.08)
	climb.game.hud.toast("SECTION SECURED: 8 of 8 bolts torqued and marked", SECURED_T + 0.6)
	climb.game.pop("SECTION SECURED", Vector3(climb.LAT_X, climb.gap_bottom() + 1.2, 0), Color("7cd992"))
	for key in jobs:
		jobs[key]["b"] = -1
		jobs[key]["sub"] = "done"

func _set_alert(text: String) -> void:
	if text == "" and _alert != "" and climb.game.hud._alert == _alert:
		climb.game.hud.set_alert("")
	elif text != "":
		climb.game.hud.set_alert(text)
	_alert = text

## The step on now for the HUD's chart line.
func pass_word() -> String:
	if not seated:
		return "sit it down at the first corner"
	match pass_n:
		1:
			return "every bolt in, nipped up"
		2:
			return "torque, across the diagonals"
	return "paint marks on every nut"

# ------------------------------------------------------------------ where things are

## Where bolt k of corner i goes through (level with the joint).
func hole(i: int, k: int) -> Vector3:
	var c: Dictionary = corners[i]
	var d: Vector3 = c["dir"]
	var s := d.cross(Vector3.UP).normalized()
	return (c["mid"] as Vector3) + s * (HALF if k == 0 else -HALF)

func bolt_pos(b: int) -> Vector3:
	return hole(corner_of(b), b % PER)

## Bolt b on the chart: the joint from above, -1..1 each way.
func chart_pos(b: int) -> Vector2:
	var d: Vector3 = climb._corner(corner_of(b))
	var s := d.cross(Vector3.UP).normalized()
	var v := Vector2(signf(d.x), signf(d.z)) * 0.8
	return v + Vector2(s.x, s.z) * (0.3 if b % PER == 0 else -0.3)

## The nut being worked by this job right now (or the hole, or the corner).
func work_point(key := "rigger") -> Vector3:
	if not jobs.has(key):
		return Vector3.INF
	var j: Dictionary = jobs[key]
	var b: int = j["b"]
	if b < 0:
		return Vector3.INF
	var c := corner_of(b)
	if j["sub"] in ["align", "podger"]:
		return (corners[c]["base"] as Vector3) + (corners[c]["dir"] as Vector3) * 0.1
	var nu: float = j["nut"] if j["sub"] in ["bolt", "nut"] else 1.0
	return bolt_pos(b) + Vector3(0, SLEEVE + 0.13 * (1.0 - nu), 0)

## The corner this job's at (or -1).
func corner_at(key: String) -> int:
	if not jobs.has(key) or int(jobs[key]["b"]) < 0:
		return -1
	return corner_of(int(jobs[key]["b"]))

## Bolts done, counting a pass's worth each (for the HUD's bar).
func progress() -> float:
	var n := 0
	for b in N:
		n += int(st[b])
	return float(n) / float(N * 3)

# ------------------------------------------------------------------ the steps

## Holes lined up (or not): the podger goes in.
func podger(key: String) -> void:
	var j: Dictionary = jobs[key]
	if j["cool"] > 0.0 or int(j["b"]) < 0:
		return
	if j["sub"] == "align" and absf(climb.hole_off) > climb.PODGER_TOL:
		# It bounces off the edge of the hole
		j["cool"] = 0.15
		j["podger_t"] = 0.0
		j["jam"] = true
		climb.game.sfx.hit("tink")
		climb.game.impact.sparks(work_point(key), Vector3.UP, 4)
		return
	var c := corner_of(int(j["b"]))
	if j["sub"] == "align":
		seated = true
		climb.hole_off = 0.0
		# (the section drops the last few mm onto its legs: a jolt through the tower)
		climb.game.impact.jolt(work_point(key), 0.25)
		climb.game.hud.toast("Sat down on all four legs. PASS 1: every bolt in and nipped up.", 2.4)
	ready_c[c] = true
	j["jam"] = false
	j["podger_t"] = 0.0
	j["cool"] = 0.15
	climb.game.sfx.hit("clank")
	if j["who"] != null:
		climb.game.score.award(j["who"], 5, "Rigging")
		climb.game.haptic(j["who"], "30")
	j["sub"] = "bolt"

## Up through both sleeves.
func bolt_in(key: String) -> void:
	var j: Dictionary = jobs[key]
	if j["bolt_t"] >= 0.0 or j["cool"] > 0.0:
		return
	j["bolt_t"] = 0.0
	climb.game.sfx.hit("tink")

## The nut, run down and nipped up: share of it done this frame.
func turn_nut(key: String, amount: float) -> void:
	var j: Dictionary = jobs[key]
	if amount <= 0.0 or j["sub"] != "nut":
		return
	var was: float = j["nut"]
	j["nut"] = minf(1.0, was + amount)
	if was < 0.7 and j["nut"] >= 0.7:
		climb.game.sfx.hit("tink")
	if j["nut"] >= 1.0:
		climb.game.sfx.hit("clank")
		st[int(j["b"])] = 1
		pick(key)

## The wrench's pump stops: where did the dial get to?
func torque_release(key: String) -> void:
	var j: Dictionary = jobs[key]
	if not j["winding"]:
		return
	j["winding"] = false
	var pw: float = j["power"]
	var at := work_point(key)
	if pw >= climb.SWEET and pw <= climb.SWEET + climb.SWEET_W:
		# (no pop-up: the click, the kick, the dial in the green and the chart say it)
		climb.game.sfx.hit("clang")
		climb.game.shake = maxf(climb.game.shake, 0.06)
		# (the wrench breaks over: a fleck of mill scale off the nut)
		climb.game.impact.steam(at, Vector3.UP, 3, Color(0.55, 0.5, 0.45, 0.5))
		var b: int = j["b"]
		if j["who"] != null:
			if not asked[b]:
				climb.game.score.award(j["who"], 5, "Bolts torqued and marked")
			climb.game.haptic(j["who"], "90")
		st[b] = maxi(int(st[b]), 2)
		if asked[b]:
			# (checked: the wrench clicked without the nut turning. Now the mark)
			j["then"] = "mark"
			climb.game.pop("torque checked", at + Vector3(0, 0.45, 0), Color("7cd992"))
		# (the wrench clicks off: it stays on the nut a beat, dial in the green, before it moves on)
		j["click"] = 0.35
		j["cool"] = 0.35
	elif pw > climb.SWEET + climb.SWEET_W:
		over(key)
	# (short of the green the wrench holds where it got to: hold again)

## Past the green: over-tight. Back it off and torque it again.
func over(key: String) -> void:
	var j: Dictionary = jobs[key]
	j["winding"] = false
	j["power"] = 0.0
	j["cool"] = 0.4
	over_tight += 1
	climb.game.sfx.hit("tink")
	climb.game.hud.toast("Over-tight! Back it off and torque it again. Too tight is as bad as loose.", 1.8)

## The paint mark.
func draw_mark(key: String, amount: float) -> void:
	var j: Dictionary = jobs[key]
	if amount <= 0.0 or j["sub"] != "mark":
		return
	j["mark"] = minf(1.0, float(j["mark"]) + amount)
	if j["mark"] >= 1.0:
		var b: int = j["b"]
		var paid: bool = not asked[b]
		if j["who"] != null and paid:
			climb.game.score.award(j["who"], 5, "Bolts torqued and marked")
		st[b] = 3
		if not paid:
			climb.game.pop("marked", work_point(key) + Vector3(0, 0.4, 0), Color("ffd23f"))
		climb.game.sfx.hit("tink")
		if walk.has(b):
			walk.erase(b)
			if walk.is_empty():
				_set_alert("")
		pick(key)

# ------------------------------------------------------------------ a person on the job

## One person's bolting, every frame: where they stand, the cue, the buttons
## and moves, and their pose. key is "rigger" or "mate".
func handle(p, key: String, delta: float) -> void:
	var j := job(key)
	j["who"] = p
	if j["sub"] == "wait":
		j["retry"] = float(j["retry"]) - delta
		if j["retry"] <= 0.0:
			pick(key)
			j["retry"] = 0.3
	_stand(p, j, delta)
	match j["sub"]:
		"wait":
			p.say("waiting: " + String(j["why"]) if j["why"] != "" else "waiting on the bolts")
		"done":
			p.say("section secured")
		"align":
			var v: Vector2 = p.move_input()
			# (or the podger's handle rocked on the phone's pad, or the right stick: Motion LEVER)
			var lv := Motion.lever(p) if not p.bot_hands() else 0.0
			if absf(lv) > absf(v.y):
				v.y = lv
			if absf(v.y) > 0.3:
				climb._inch(-v.y, delta)
			j["lever"] = move_toward(float(j["lever"]), clampf(-v.y, -1.0, 1.0) if absf(v.y) > 0.3 else 0.0, delta * 5.0)
			if absf(climb.hole_off) <= climb.PODGER_TOL:
				# The podger: one push into the holes (Motion STAB)
				Motion.ask(p, Motion.STAB)
				p.cue("action", "podger in" + Motion.how(p, Motion.STAB), -1.0, true)
				p.gold(not p.bot)
				p.say("holes lined up")
			else:
				p.say("stick %s: sit it down till the holes line up" % ("up" if climb.hole_off < 0.0 else "down"))
				# (the phone's pad: the podger's tip in the offset holes, rocked the way
				# that closes them; progress is how near they are)
				Motion.ask(p, Motion.LEVER, -1 if climb.hole_off < 0.0 else 1)
				if not p.bot:
					p.cue("action", "line up the holes" + Motion.how(p, Motion.LEVER), clampf(1.0 - absf(climb.hole_off) / 0.12, 0.0, 1.0), false)
			if p.action_pressed() or Motion.stab(p):
				podger(key)
				p.bounce()
		"podger":
			# Already sat down: just drift this corner's holes true
			Motion.ask(p, Motion.STAB)
			p.cue("action", "podger the holes true" + Motion.how(p, Motion.STAB), -1.0, true)
			p.gold(not p.bot)
			if p.action_pressed() or Motion.stab(p):
				podger(key)
				p.bounce()
		"bolt":
			# Push the bolt up through both sleeves (Motion STAB: flick up)
			Motion.ask(p, Motion.STAB)
			p.cue("action", "bolt in" + Motion.how(p, Motion.STAB), -1.0, true)
			p.gold(not p.bot)
			if p.action_pressed() or Motion.stab(p):
				bolt_in(key)
				p.bounce()
		"nut":
			# Run the nut down and nip it up (Motion TWIST: circles, or hold A)
			Motion.ask(p, Motion.TWIST)
			turn_nut(key, Motion.work(p, Motion.TWIST, delta, NUT_T))
			var how_n := Motion.how(p, Motion.TWIST)
			p.cue("action", ("nip it up" if j["nut"] >= 0.7 else "nut on") + (how_n if how_n != "" else " (hold)"), j["nut"], true)
		"torque":
			# The hydraulic wrench: hold while the pump runs, let go in the
			# green (A, the right stick held back, or a thumb held on the
			# phone's dial: Motion TORQUE)
			if j["click"] > 0.0:
				p.cue("action", "torqued: click!", 1.0, false)
			else:
				Motion.ask(p, Motion.TORQUE)
				var mv: bool = not p.bot_hands() and not p.action_held() and Motion.held(p, Motion.TORQUE)
				var on: bool = p.action_held() or mv
				if on and not j["winding"] and j["cool"] <= 0.0 and (p.action_pressed() or (mv and not j["mv"]) or p.bot):
					j["winding"] = true
				elif j["winding"] and not on:
					torque_release(key)
					p.bounce()
				j["mv"] = mv
				var pw: float = j["power"]
				var in_zone: bool = pw >= climb.SWEET and pw <= climb.SWEET + climb.SWEET_W
				var how := Motion.how(p, Motion.TORQUE)
				var word := "let go!" if j["winding"] and in_zone else ("torquing…" if j["winding"] else ("hold: torque it" if pw <= 0.01 else "hold again: not there yet"))
				p.cue("action", word + ("" if j["winding"] else how), pw, in_zone, Vector2(climb.SWEET, climb.SWEET + climb.SWEET_W))
		"mark":
			# The paint pen across nut, bolt and sleeve (Motion PULL: drag down)
			Motion.ask(p, Motion.PULL)
			var drawn := Motion.work(p, Motion.PULL, delta, MARK_T)
			if drawn <= 0.0 and not p.bot_hands() and Motion.held(p, Motion.PULL):
				drawn = delta / MARK_T
			draw_mark(key, drawn)
			var how_m := Motion.how(p, Motion.PULL)
			p.cue("action", "paint mark" + (how_m if how_m != "" else " (hold)"), j["mark"], true)
	pose(p, key)

## Stands them on the frame's platform outside the corner they're working,
## walking round it (not through the tower) to the next corner.
func _stand(who, j: Dictionary, delta: float) -> void:
	var b: int = j["b"]
	if b < 0 or corners.is_empty() or not corners[0].has("dir"):
		return
	var c := corner_of(b)
	var l: Dictionary = corners[c]
	var d: Vector3 = l["dir"]
	var side := d.cross(Vector3.UP).normalized()
	var spot: Vector3 = (l["base"] as Vector3) + d * 0.6 + side * (0.55 if b % PER == 0 else -0.55) + Vector3(0, -climb.PLATFORM_DROP, 0)
	who.visible = true
	var m: Node3D = who.model if who.get("model") != null else who
	var centre := Vector3(climb.LAT_X, spot.y, 0)
	var at: Vector3 = who.position
	var gap := Vector2(at.x - spot.x, at.z - spot.z).length()
	if absf(at.y - spot.y) > 1.5:
		# (up the tower's ladder to it, not popped onto the platform: round 5, 8 Dec. frame_climb.gd)
		if not FrameClimb.toward(climb.game, who, spot, delta):
			return
		at = who.position
		gap = Vector2(at.x - spot.x, at.z - spot.z).length()
	if gap > 6.0:
		who.position = spot
	elif gap > 0.05:
		# Round the platform: swing round the tower's middle, closing in on the spot
		var r0 := Vector2(at.x - centre.x, at.z - centre.z)
		var r1 := Vector2(spot.x - centre.x, spot.z - centre.z)
		var da := wrapf(r1.angle() - r0.angle(), -PI, PI)
		var rad := maxf(r0.length(), 0.5)
		var step := minf(absf(da), WALK_SPEED * delta / rad) * signf(da)
		var ang := r0.angle() + step
		var nr := move_toward(r0.length(), r1.length(), WALK_SPEED * delta)
		var nxt := centre + Vector3(cos(ang), 0, sin(ang)) * nr
		if absf(da) < 0.05:
			nxt = at.move_toward(spot, WALK_SPEED * delta)
		var moved := nxt - at
		who._walk += moved.length() * 9.0
		who.position = Vector3(nxt.x, spot.y, nxt.z)
		if moved.length() > 0.002:
			m.rotation.y = atan2(moved.x, moved.z)
			return
	var look: Vector3 = (l["base"] as Vector3) - who.position
	m.rotation.y = atan2(look.x, look.z)

# ------------------------------------------------------------------ poses

## A pose for each step, so the steps read apart from across the room: lean
## in and lever the podger; crouch and push the bolt up from under the sleeve;
## both hands at the nut, head down, spinning it; stood back on the wrench's
## handle; bent right over with the paint pen.
func pose(who, key: String) -> void:
	var j: Dictionary = jobs[key]
	var m: Node3D = who.model if who.get("model") != null else who
	var al: Node3D = m.get_node("ArmL")
	var ar: Node3D = m.get_node("ArmR")
	var b: int = j["b"]
	var sub: String = j["sub"]
	var t: float = climb._t
	var lean := 0.0
	var crouch := 0.0
	if b < 0 or sub in ["wait", "done"]:
		al.rotation = Vector3(-0.3, 0, -0.25)
		ar.rotation = Vector3(-0.3, 0, 0.25)
		if sub == "done":
			# Section secured: a thumbs up, arm high
			ar.rotation = Vector3(-2.6, 0, 0.3)
		_body(m, 0.0, 0.0)
		return
	var c := corner_of(b)
	var d: Vector3 = corners[c]["dir"]
	var base: Vector3 = corners[c]["base"]
	var at := work_point(key)
	var kit: Dictionary = _kit(key)
	match sub:
		"align", "podger":
			# Both hands on the podger bar, levering
			var pg: Node3D = kit["podger"]
			var top: Vector3 = pg.global_transform * Vector3(0, 0, 0.27) if pg.visible else base + Vector3(0, 0.4, 0)
			_aim(al, top)
			_aim(ar, top + Vector3(0, 0.05 * sin(t * 9.0), 0))
			lean = 0.12
		"bolt":
			# Crouched, the bolt pushed up from under the sleeve
			crouch = 1.0
			var under: Vector3 = bolt_pos(b) + Vector3(0, -SLEEVE - 0.26 + 0.2 * clampf(float(j["bolt_t"]) / BOLT_T, 0.0, 1.0), 0)
			_aim(ar, under)
			_aim(al, base + d * 0.15 + Vector3(0, -0.05, 0))
			lean = 0.05
		"nut":
			# Both hands at the nut, spinning it on
			_aim(ar, at + Vector3(0.05 * sin(t * 14.0), 0.02, 0.05 * cos(t * 14.0)))
			_aim(al, at + Vector3(-0.05 * sin(t * 14.0), 0.0, -0.05 * cos(t * 14.0)))
			lean = 0.15
		"torque":
			# Stood back, both hands on the wrench's handle; a jolt when it clicks
			var w: Node3D = kit["wrench"]
			var grip: Vector3 = w.global_transform * Vector3(0, 0.22, 0.38) if w.visible else at
			var jolt := 0.04 * sin(t * 50.0) if j["winding"] else 0.0
			_aim(al, grip + Vector3(0, jolt, 0))
			_aim(ar, grip + Vector3(0, 0.06 - jolt, 0))
			lean = -0.12 if j["winding"] else 0.05
			if j["click"] > 0.0:
				lean = -0.2
		"mark":
			# Bent right over the nut with the pen, the other hand on the sleeve
			var pen: Node3D = kit["pen"]
			_aim(ar, pen.global_position if pen.visible else at)
			_aim(al, base + d * 0.25 + Vector3(0, 0.05, 0))
			lean = 0.22
	_body(m, lean, crouch)

func _body(m: Node3D, lean: float, crouch: float) -> void:
	m.rotation.x = lean
	m.position.y = -0.28 * crouch
	if m.has_node("LegL"):
		(m.get_node("LegL") as Node3D).rotation.x = -1.1 * crouch
		(m.get_node("LegR") as Node3D).rotation.x = -0.7 * crouch

## Back to standing, off the frame.
func unpose(who) -> void:
	var m: Node3D = who.model if who.get("model") != null else who
	if m == null:
		return
	_body(m, 0.0, 0.0)

## Points an arm (its pivot is the shoulder, the arm hangs along -Y) so the
## hand, or whatever's in it, reaches toward `target`.
static func _aim(arm: Node3D, target: Vector3) -> void:
	var dir := target - arm.global_position
	if dir.length() < 0.01:
		return
	var y := -dir.normalized()
	var x := y.cross(Vector3.UP)
	if x.length() < 0.01:
		x = Vector3.RIGHT
	x = x.normalized()
	var z := x.cross(y).normalized()
	arm.global_basis = Basis(x, y, z)

# ------------------------------------------------------------------ every frame

func update(delta: float) -> void:
	if corners.is_empty() or st.size() < N or not corners[0].has("dir"):
		return
	# Timers, the bolts sliding up and the wrenches' pumps
	for key in jobs.keys():
		var j: Dictionary = jobs[key]
		j["cool"] = maxf(0.0, float(j["cool"]) - delta)
		if j["bolt_t"] >= 0.0:
			j["bolt_t"] = float(j["bolt_t"]) + delta
			if j["bolt_t"] >= BOLT_T and j["sub"] == "bolt":
				j["bolt_t"] = -1.0
				j["nut"] = 0.0
				j["sub"] = "nut"
				climb.game.sfx.hit("tink")
		if j["winding"] and j["sub"] == "torque":
			j["power"] = float(j["power"]) + delta / TORQUE_T
			if j["power"] > OVER:
				over(key)
		if j["click"] > 0.0:
			j["click"] = float(j["click"]) - delta
			if j["click"] <= 0.0:
				if j.get("then", "") == "mark":
					j["then"] = ""
					j["mark"] = 0.0
					j["sub"] = "mark"
				else:
					pick(key)
		if j["podger_t"] >= 0.0:
			j["podger_t"] = float(j["podger_t"]) + delta
			if j["podger_t"] >= PODGER_T:
				j["podger_t"] = -1.0
	if secured_t >= 0.0:
		secured_t += delta
		if secured_t >= SECURED_T and climb.stage == "pin":
			climb.bolted()
			return
	var off: float = climb.hole_off
	var on_bolt := {}       # bolt -> the job working it
	for key in jobs:
		if int(jobs[key]["b"]) >= 0:
			on_bolt[int(jobs[key]["b"])] = jobs[key]
	for i in corners.size():
		var c: Dictionary = corners[i]
		var d: Vector3 = c["dir"]
		var s := d.cross(Vector3.UP).normalized()
		var mid: Vector3 = c["mid"]
		(c["lower"] as Node3D).position = mid + Vector3(0, -SLEEVE * 0.5, 0)
		# Until it's sat down, the new section's sleeves hang up off the old
		# ones (drawn a touch larger than life so you can see it)
		var o := off * 2.5 if not seated else 0.0
		(c["upper"] as Node3D).position = mid + Vector3(0, SLEEVE * 0.5 + maxf(o, 0.0), 0) + s * minf(o, 0.0)
		var hm: StandardMaterial3D = c["hole_mat"]
		hm.emission = Color.BLACK
		for k in PER:
			var b := i * PER + k
			var sb: int = st[b]
			var j: Dictionary = on_bolt.get(b, {})
			var sub: String = j.get("sub", "")
			if sub == "align":
				var lined: bool = absf(off) <= climb.PODGER_TOL
				hm.emission = (Color(0.2, 0.9, 0.4) if lined else Color(1.0, 0.25, 0.15)) * (0.6 + 0.4 * sin(climb._t * 8.0))
			var bolt: Node3D = c["bolts"][k]
			var nn: Node3D = c["nuts"][k]
			var hp := hole(i, k)
			var up := 1.0 if sb >= 1 else 0.0
			var nu := 1.0 if sb >= 1 else 0.0
			var going := false
			if sub == "bolt" and j["bolt_t"] >= 0.0:
				up = clampf(float(j["bolt_t"]) / BOLT_T, 0.0, 1.0)
				going = true
			elif sub == "nut":
				up = 1.0
				nu = j["nut"]
				going = true
			bolt.visible = sb >= 1 or going
			bolt.position = hp + Vector3(0, -SLEEVE - 0.24 * (1.0 - up), 0)
			nn.visible = sb >= 1 or sub == "nut"
			nn.position = hp + Vector3(0, SLEEVE + 0.033 + 0.12 * (1.0 - nu), 0)
			nn.rotation.y = nu * TAU * 3.0
			var mk: Node3D = c["marks"][k]
			mk.position = hp + Vector3(0, SLEEVE + 0.01, 0) + d * 0.068
			mk.basis = Basis.looking_at(-d, Vector3.UP)
			if sub == "mark":
				mk.visible = float(j["mark"]) > 0.05
				mk.scale = Vector3(1, maxf(0.05, float(j["mark"])), 1)
			else:
				mk.visible = sb >= 3
				mk.scale = Vector3.ONE
			# The walk-round's ring and arrow on a bare nut
			var rg: Dictionary = rings[b]
			var bare: bool = walk.has(b) and sb < 3
			(rg["ring"] as Node3D).visible = bare
			(rg["arrow"] as Node3D).visible = bare
			(rg["tag"] as Node3D).visible = bare
			if bare:
				var pulse := 1.0 + 0.2 * sin(climb._t * 8.0)
				(rg["ring"] as Node3D).position = hp + Vector3(0, SLEEVE + 0.04, 0)
				(rg["ring"] as Node3D).scale = Vector3.ONE * pulse
				var ar: Node3D = rg["arrow"]
				ar.position = hp + Vector3(0, SLEEVE + 0.38 + 0.08 * sin(climb._t * 6.0), 0)
				climb._point(ar, Vector3.DOWN)
				(rg["tag"] as Node3D).position = hp + Vector3(0, 0.85, 0)
	# Each person's kit: the podger, the wrench and the pen
	for n in KEYS.size():
		var key: String = KEYS[n]
		var kit: Dictionary = kits[n]
		var j: Dictionary = jobs.get(key, {})
		var b: int = j.get("b", -1)
		var sub: String = j.get("sub", "")
		var pg: Node3D = kit["podger"]
		var w: Node3D = kit["wrench"]
		var pen: Node3D = kit["pen"]
		pg.visible = false
		w.visible = false
		pen.visible = false
		if b < 0 or climb.stage != "pin":
			continue
		var c := corner_of(b)
		var d: Vector3 = corners[c]["dir"]
		var sa := d.cross(Vector3.UP).normalized()
		var top := hole(c, 0)
		if sub in ["align", "podger"] and j["podger_t"] < 0.0:
			# The podger's tip in the first bolt hole, levered
			pg.visible = true
			var lift := maxf(off, 0.0) * 2.5 if sub == "align" else 0.0
			pg.position = top + Vector3(0, SLEEVE + 0.26 + lift, 0)
			var lv: float = j["lever"]
			pg.basis = Basis(sa, lv * 0.3 + 0.04 * sin(climb._t * 9.0) * absf(lv)) * Basis.looking_at(Vector3.DOWN, d)
		elif j["podger_t"] >= 0.0:
			# Driven down through the holes (or bouncing off a misaligned one)
			var u: float = float(j["podger_t"]) / PODGER_T
			var depth_in := sin(clampf(u, 0.0, 1.0) * PI) * (0.06 if j["jam"] else 0.27)
			pg.visible = true
			pg.position = top + Vector3(0, SLEEVE + 0.29 - depth_in, 0)
			pg.basis = Basis.looking_at(Vector3.DOWN, d)
		if sub == "torque":
			# On the nut, its reaction arm against the bolt beside it; the
			# needle climbs, the face glows green in the window and red past it
			w.visible = true
			w.position = bolt_pos(b) + Vector3(0, SLEEVE + 0.02, 0)
			var kk := b % PER
			w.basis = Basis.looking_at(-d, Vector3.UP) * Basis(Vector3.UP, PI if kk == 1 else 0.0)
			var pw: float = 1.0 if j["click"] > 0.0 else float(j["power"])
			if j["click"] > 0.0:
				pw = clampf(climb.SWEET + climb.SWEET_W * 0.5, 0.0, OVER)
			(kit["needle"] as Node3D).rotation.y = -_dial_angle(pw)
			var glow: StandardMaterial3D = kit["glow"]
			if pw >= climb.SWEET and pw <= climb.SWEET + climb.SWEET_W:
				glow.emission = Color(0.3, 1.0, 0.45) * (1.6 if j["click"] > 0.0 else 1.0)
			elif pw > climb.SWEET + climb.SWEET_W:
				glow.emission = Color(1.0, 0.2, 0.1) * 1.2
			else:
				glow.emission = Color.BLACK
			# (it judders while the pump's running, and kicks when it clicks off)
			if j["winding"]:
				w.position += Vector3(0.005 * sin(climb._t * 60.0), 0, 0.005 * cos(climb._t * 55.0))
			if j["click"] > 0.0:
				w.position.y += 0.02 * float(j["click"]) / 0.35
		if sub == "mark":
			pen.visible = true
			var u2: float = j["mark"]
			pen.position = bolt_pos(b) + d * 0.09 + Vector3(0, SLEEVE + 0.14 - 0.17 * u2, 0)
			pen.basis = Basis(sa, 0.5)
