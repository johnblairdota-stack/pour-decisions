extends RefCounted

## The pour itself starting and finishing, moved out of main.gd: the
## briefing hold, the troubles planned for this pour (how many by level),
## the start of the pour and its finish. `m` is the game (main.gd).

const Main := preload("res://scripts/main.gd")
const Settings := preload("res://scripts/settings.gd")
const LineScript := preload("res://scripts/line.gd")
const SpireSite := preload("res://scripts/spire_site.gd")
const BIG_SLAB_TRUCKS := 1.35   # trucks come up to this much more often on a big slab
const BIG_SLAB_LOAD := 1.3      # ...carrying up to this much more each

var m: Main
var clamp_trigger := 0.5


func _init(main: Main) -> void:
	m = main


## How far through the hold to start the toolbox talk is (0..1), or -1 when
## it's not up (for the phones: "Hold A to start").
func brief_hold() -> float:
	if m._brief_ok or m.hud == null or not m.hud.brief.visible:
		return -1.0
	return clampf(m._brief_hold / Main.BRIEF_HOLD, 0.0, 1.0)


func incident_level() -> int:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--incidents="):
			return int(arg.substr(12))
	if m.autotest:
		return 1
	return int(Settings.value("incidents"))


## On Normal, how many things go wrong on the line this pour. It builds
## with the building: one a day on the low floors while everyone's finding
## their feet, three a day by the top, when the crew knows every job.
func trouble_n() -> int:
	if m.spire:
		# (34 pours and a long climb to every joint: one a day, two on every third floor higher up)
		return 2 if m.k > 8 and m.k % 3 == 0 else 1
	if m.k <= 2:
		return 1
	if m.k <= 7:
		return 2
	return 3


func _plan_incidents() -> Array:
	var lvl := incident_level()
	var out: Array = []
	if bool(m.cfg.get("quiet", false)):
		return out
	if m.tutorial:
		# The tutorial's first pour goes smoothly; the second has one weeping
		# clamp, to show the line hand's job
		if m.k == Main.TUT_LAST and lvl > 0:
			out.append({"at": 0.4, "kind": "clamp"})
		return out
	match lvl:
		0:
			pass
		1:
			# (spread through the pour, one after the other; blockages
			# only turn up once there's more than one a day)
			var n := trouble_n()
			var block_p := 0.12 * (n - 1)
			for i in n:
				var kind := "block" if randf() < block_p else "clamp"
				out.append({"at": (i + randf_range(0.2, 0.7)) / float(n) * 0.9, "kind": kind})
		2, 3:
			var per_bay: bool = lvl == 3 or m.k >= 2
			if per_bay:
				for b in m.pour.BAYS:
					var kind := "block" if randf() < (0.3 if lvl == 3 else 0.15) else "clamp"
					out.append({"at": (b + randf_range(0.15, 0.7)) / float(m.pour.BAYS), "kind": kind})
			else:
				out.append({"at": randf_range(0.2, 0.55), "kind": "clamp"})
	return out


func start_pour() -> void:
	if not m.tutorial and not m.autotest and not bool(Settings.value("tower_started")):
		Settings.put("tower_started", true)
	m.covered_t = {}
	m.pour.reset()
	# (a big slab's face is longer, so each strip takes longer to come back
	# to: the concrete stays workable for longer to match, in game time)
	m.pour.open_time = m.cfg["open"] * sqrt(m.pour.vol_k)
	if m.kit == "truck":
		m.pour.set_reach(Callable(m, "_can_reach"))
	else:
		m.pour.reach_all()
	m.pour_clock = 0.0
	m.score.start_level()
	clamp_trigger = randf_range(0.2, 0.55)
	m._incidents = _plan_incidents()
	# (the medal times get slack for the trouble planned on this floor)
	m._fault_slack = m.score.fault_slack(m._incidents) if m.kit != "truck" else 0.0
	if m.spire:
		# (Spire's riser starts 21 m up, and the transfer slab is 1250 mm deep: the medal times allow for it)
		# (pour A is half the floor, a U round the core: the boom has further to swing between its arms)
		m._fault_slack += 0.8 * float(m.score.SILVER_T.get(m.kit, 80.0)) if SpireSite.is_transfer(m.k) else 10.0
	# (and the trucks come closer together and carry more, so the pump
	# isn't kept waiting on changeovers)
	if m.spire:
		# (the 1250 mm transfer slab takes much more concrete per square metre of deck)
		if not m.pour.has_meta("vol_k0"):
			m.pour.set_meta("vol_k0", m.pour.vol_k)
		m.pour.vol_k = float(m.pour.get_meta("vol_k0")) / (1.7 if SpireSite.is_transfer(m.k) else 1.0)
		# (and it stays workable longer: retarded mix, poured in layers)
		m.pour.open_time = m.cfg["open"] * sqrt(float(m.pour.get_meta("vol_k0"))) * (1.8 if SpireSite.is_transfer(m.k) else 1.0)
	m.line.load_m3 = m.line.TRUCK_LOAD * minf(BIG_SLAB_LOAD, sqrt(m.pour.vol_k)) * (LineScript.KERB_LOAD_K if LineScript.KERB else 1.0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--trucktest=") and int(arg.substr(12)) == m.k + 1:
			m.line.force_bad = 2
			m.line.force_top_block = true
			m._incidents = [{"at": 0.05, "kind": "block"}] + m._incidents
			m._truck_test = true
	m.line.start_pour(m.pour.needed(), m.cfg)
	m.line.interval /= minf(BIG_SLAB_TRUCKS, sqrt(m.pour.vol_k))
	m.line._arrive_t = m.line.interval
	m.ops.start_pour()
	m.hud.show_brief(false)
	if m.is_dawn():
		m.hud.toast("%s · first truck, under the floodlights" % m.dawn_clock(), 3.0)
	m.engineer.visible = false
	m.defect.visible = false
	m._set_phase("pour")
	if m.kit == "truck" and not m.pour.reach_full():
		m.hud.toast("Some of this slab is out of the truck boom's reach", 2.4)


func finish_pour() -> void:
	m.pumping = false
	m.ops.end_pour()
	m.hose.drop_hose()
	m.pour.set_splash(false, Vector3.ZERO)
	m.pour.show_bays(false)
	if m.kit == "truck":
		m.pour.hand_place()
	m.line.end_pour()
	m.rain.emitting = false
	m.pour.raining = false
	m.call_marker.visible = false
	# Whoever's on a poker (crew or players) finishes off behind the last load
	var pokers := 0
	for n in m.npcs:
		if n.visible:
			pokers += 1
	for p in m.players:
		if p.tool == "poker":
			pokers += 1
	m.pour.finish_vibration(minf(1.0, 0.4 * pokers))
	m.finish.clear()
	m.shovel.clear()
	m.poker.clear()
	m.screed.clear()
	for p in m.players:
		if p.busy == "boom":
			p.busy = ""
	m.slab_end.grade()
	m.slab_end.take_photo()
	m._set_phase("screed")
