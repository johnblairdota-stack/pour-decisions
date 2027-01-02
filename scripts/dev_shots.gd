extends RefCounted

## Dev only, moved out of main.gd: the `--shots=DIR --only=...` screenshots
## taken during a test run, and the demos set up for them. `m` is the game
## (main.gd).

const Main := preload("res://scripts/main.gd")
const HANDOVER_SHOTS := {"handover0": 0.2, "handover1": 3.8, "handover2": 8.0, "handover": 9.0}   # dev: s into the handover
## Dev shots of the pump area (--only=padtop,rack,...): [focus, distance, yaw, pitch]
const PUMP_AREA_SHOTS := {
	"padtop": [Vector3(18.0, 0.0, 7.5), 30.0, 0.0, 1.25],
	"padcam": [Vector3(17.0, 0.0, 7.0), 22.0, 0.55, 0.62],
	"rack": [Vector3(12.85, 1.2, 5.6), 9.0, 0.55, 0.45],
	"rackwest": [Vector3(12.0, 1.2, 5.0), 9.0, -1.2, 0.45],
	"pit": [Vector3(12.5, 0.0, 10.6), 10.0, 0.55, 0.62],
	"stile": [Vector3(13.6, 0.5, 2.6), 11.0, 0.55, 0.62],
	"knock": [Vector3(12.0, 5.0, 1.45), 20.0, 0.55, 0.3],
	"plug": [Vector3(12.0, 5.0, 1.45), 20.0, 0.55, 0.3],
	"trench": [Vector3(15.0, 0.0, 8.5), 17.0, 0.55, 0.7],
	"tankfull": [Vector3(13.0, 0.0, 10.0), 12.0, 0.55, 0.7],
	"backin": [Vector3(22.0, 0.0, 10.0), 30.0, 0.55, 0.8],
	"grab": [Vector3(13.6, 1.0, 5.0), 9.0, 0.55, 0.5],
	"grabgear": [Vector3(12.2, 1.0, 5.0), 8.0, -1.2, 0.4],
	"grabpins": [Vector3(12.2, 1.0, 5.0), 8.0, -1.2, 0.4],
	"gear": [Vector3(8.0, 1.0, 7.0), 14.0, 0.2, 0.5],
	"stepover": [Vector3(13.85, 0.8, 2.5), 10.0, 0.55, 0.55],
	"pumpside": [Vector3(18.4, 1.3, 4.9), 11.0, -0.7, 0.3],
	"pumpback": [Vector3(20.0, 1.3, 6.4), 9.0, 1.3, 0.5],
	# (the pump op's checks, pump_checks.gd: the rock on the grate, the water box filling, the grease block)
	"rockon": [Vector3(19.6, 1.1, 6.6), 7.0, -0.7, 0.55],
	"waterbox": [Vector3(18.6, 1.0, 6.0), 6.0, -0.7, 0.35],
	"greasing": [Vector3(19.0, 1.0, 6.2), 6.0, -0.7, 0.35],
}
## Dev: which west wing screenshot this moment of the pour makes, if any.
const WEST_SHOTS := {"west1": 0.08, "west2": 0.3, "west3": 0.55, "west4": 0.7, "west5": 0.95}
const PAUSE_SHOTS := {"smoko0": ["main", 0], "smoko1": ["main", 1], "smoko2": ["main", 2], "smoko5": ["main", 5],
	"smokoset": ["settings", 1], "smokoset2": ["settings", 12], "smokosound": ["sound", 2], "smokoswap": ["swap", 0]}

var m: Main
var _shot_wait := 0
var _signs_at := -1.0
## Dev (`--only=handsigns`): everyone on the crew shows a different hand
## sign at once, for the screenshot. True once they've grown in.
## Dev (`--only=chute`, with `--human=pump --nocover`): the pump operator
## walks to the panel and holds Y, flicking the chute up once, for a shot of
## the signal tags.
var _chute_demo_t := -1.0


func _init(main: Main) -> void:
	m = main


func maybe_shot() -> void:
	# Dev only. Rendering is switched off between shots so a software
	# renderer can fast-forward through the level.
	var key := ""
	var p2 = m.crew.crew["line"]
	var pp = m.crew.crew["pump"]
	var p3 = m.crew.crew["poker"]
	var sc = m.crew.crew["screed"]
	if "startevery" in m._shot_only and m.phase == "pour" and m.ops != null and m.ops.STEPS.has(m.ops.stage) and not m._shots_taken.has("every_start%d_%03d" % [m.k, int(m.phase_t)]):
		key = "every_start%d_%03d" % [m.k, int(m.phase_t)]
	elif "binevery" in m._shot_only and m.ops != null and m.ops.wants_bin() and not m._shots_taken.has("every_bin%d_%03d" % [m.k, int(m.phase_t / 1.5)]):
		key = "every_bin%d_%03d" % [m.k, int(m.phase_t / 1.5)]
	elif "every" in m._shot_only and m.phase in ["setup", "pour", "climb", "mastclimb"] and not m._shots_taken.has("every_%s_%03d" % [m.phase, int(m.phase_t / 6.0)]):
		key = "every_%s_%03d" % [m.phase, int(m.phase_t / 6.0)]
	elif "spike" in m._shot_only and m.line != null and m.line.spike_on and m.line.spike_t > 0.25 and not m._shots_taken.has("spike"):
		key = "spike"
	elif "midpour" in m._shot_only and m.phase == "pour" and m._tight > 0.95 and m._filled_ratio() > 0.35 and not m._shots_taken.has("midpour"):
		key = "midpour"
	elif "trans1" in m._shot_only and m._split > 0.2 and m._split < 0.5 and not m._shots_taken.has("trans1"):
		key = "trans1"
	elif "trans2" in m._shot_only and m._split > 0.45 and m._split < 0.75 and not m._shots_taken.has("trans2"):
		key = "trans2"
	elif "trans3" in m._shot_only and m._split > 0.75 and m._split < 0.98 and not m._shots_taken.has("trans3"):
		key = "trans3"
	elif "handsigns" in m._shot_only and m.phase == "pour" and m._filled_ratio() > 0.12 and not m._shots_taken.has("handsigns") and _signs_demo():
		key = "handsigns"
	elif "split" in m._shot_only and m.phase == "pour" and m._split >= 1.0 and m._filled_ratio() > 0.3 and not m._shots_taken.has("split"):
		key = "split"
	elif "docket" in m._shot_only and m.phase == "pour" and m.line != null and m.line.needs_check() != null and m.line.needs_check()["checked"] and m.line.needs_check()["state"] == "bay" and m.line.right_call(m.line.needs_check()) != "use" and not m._shots_taken.has("docket"):
		key = "docket"
	elif "tutorial" in m._shot_only and m.tutorial and m.phase == "pour" and m._filled_ratio() > 0.45 and not m._shots_taken.has("tutorial"):
		key = "tutorial"
	elif "tag2" in m._shot_only and m.climb.active and m.climb.stage == "guide" and m.climb._steady_t > 1.0 and not m._shots_taken.has("tag2"):
		key = "tag2"
	elif "dogin" in m._shot_only and m.climb.active and m.climb.stage == "guide" and m.climb.stage_t > 9.0 and not m._shots_taken.has("dogin"):
		key = "dogin"
	elif "handson" in m._shot_only and m.climb.active and m.climb.stage == "guide" and m.climb.hands and not m._shots_taken.has("handson"):
		key = "handson"
	elif "smokovan" in m._shot_only and m.climb.active and m.climb.smoko._buy > 0.8 and not m._shots_taken.has("smokovan"):
		key = "smokovan"
	elif "smokohand" in m._shot_only and m.climb.active and m.climb.smoko.stage == "back" and sc.zone == "deck" and m.climb.smoko.owed.size() < 5 and not m._shots_taken.has("smokohand"):
		key = "smokohand"
	elif "climbwash" in m._shot_only and m.climb.active and m.line.wash.climb_dirty and m.climb.stage == "fly" and not m._shots_taken.has("climbwash"):
		key = "climbwash"
	elif "sling" in m._shot_only and m.climb.needs_sling() and m.climb.sling_prog > 0.5 and not m._shots_taken.has("sling"):
		key = "sling"
	elif "layout" in m._shot_only and m.phase == "pour" and m.line != null and m.line.bay_truck != null and m.line.staged != null and m._filled_ratio() > 0.2 and not m._shots_taken.has("layout"):
		key = "layout"
	elif m.job_plan.pump_area_shot() != "":
		key = m.job_plan.pump_area_shot()
	elif "startup" in m._shot_only and m.ops != null and m.ops.stage == "slurry_out" and m.ops.left < m.ops.SLURRY * 0.6 and not m._shots_taken.has("startup"):
		key = "startup"
	elif "spray" in m._shot_only and m.lead_hand.who != null and m.lead_hand.shouting() and not m._shots_taken.has("spray"):
		key = "spray"
	elif "spray2" in m._shot_only and m._shots_taken.has("spray") and m.lead_hand.who != null and m.lead_hand.shouting() and m.lead_hand.on_t > 9.0 and not m._shots_taken.has("spray2"):
		key = "spray2"
	elif "agebay" in m._shot_only and m.phase == "pour" and m.line.needs_check() != null and not m.line.needs_check()["checked"] and m.line.needs_check()["state"] == "bay" and not m._shots_taken.has("agebay"):
		key = "agebay"
	elif "chute" in m._shot_only and m.phase == "pour" and _chute_demo() and not m._shots_taken.has("chute"):
		key = "chute"
	elif "oldload" in m._shot_only and m.phase == "pour" and m.line.too_old_queued() != null and not m._shots_taken.has("oldload"):
		key = "oldload"
	elif "washout" in m._shot_only and m.ops != null and m.ops.stage == "push" and m.ops.left < m.ops.WATER * 0.8 and not m._shots_taken.has("washout"):
		key = "washout"
	elif "tank" in m._shot_only and m.ops != null and m.ops.stage == "valve" and m.ops.hold > 0.4 and not m._shots_taken.has("tank"):
		key = "tank"
	elif "hose" in m._shot_only and m.phase == "pour" and m.hose_holder != null and m.line.pumping and m._filled_ratio() > 0.3 and not m._shots_taken.has("hose"):
		key = "hose"
	elif "pinbag" in m._shot_only and m.line != null and m.line.hook["kind"] == "pins" and m.line.hook["y"] > 4.0 and not m._shots_taken.has("pinbag"):
		key = "pinbag"
	elif "staff" in m._shot_only and m.screed != null and m.screed._spin_t > 1.0 and m.phase in ["pour", "climb", "inspect"] and not m._shots_taken.has("staff"):
		key = "staff"
	elif "remote" in m._shot_only and m.phase == "pour" and m.line != null and m.line.fix_i >= 0 and m.line._step_name() == "depress" and m.line.reversing_seen and not m._shots_taken.has("remote"):
		key = "remote"
	elif "highlow" in m._shot_only and m.phase == "pour" and m.speed_advice["want"] != "" and m.speed_advice["level"] >= 1 and m._filled_ratio() > 0.2 and not m._shots_taken.has("highlow"):
		key = "highlow"
	elif "cut" in m._shot_only and m.phase == "pour" and m.see_through.cut_showing(Vector3(m.head.position.x, m.head.position.y - 2.0, m.head.position.z)) and not m._shots_taken.has("cut"):
		key = "cut"
	elif "cuthoist" in m._shot_only and m.phase == "pour" and m.see_through.cut_showing(Vector3(m.hoist_mast.position.x, m.work_y, m.hoist_mast.position.z)) and not m._shots_taken.has("cuthoist"):
		key = "cuthoist"
	elif m.west != null and m.phase == "pour" and _west_shot() != "":
		key = _west_shot()
	elif m.phase == "pour" and m.crane_day.shot_key(m._shot_only, m._shots_taken) != "":
		key = m.crane_day.shot_key(m._shot_only, m._shots_taken)
	elif m.phase == "select":
		# (asked for by name, it waits for the camera to get to the floor)
		if not m._shots_taken.has("select"):
			key = "select" if not ("select" in m._shot_only) or m.phase_t > 3.0 else ""
		elif "selectlate" in m._shot_only and m.selector.site_dawdle() > 0.92:
			# (the mound over the edge, just before it starts itself)
			key = "selectlate"
	elif m.phase == "roles" and m.menu_tower.wants_cold_open():
		key = "coldopen" if m.selector.open_t > 3.5 else ""
	elif m.phase == "roles":
		key = "roles" if not ("roles" in m._shot_only) or m.selector.crew_t > 1.2 else ""
	elif m.climb.active and m.climb.stage == "wreck" and m.climb.stage_t > 0.25:
		key = "wreck"
	elif m.phase == "pour" and m.line.hook["state"] == "rising" and m.line.hook["y"] > 3.0 and not m._shots_taken.has("haul"):
		key = "haul"
	elif m.phase == "pour" and m.k == 1 and m._filled_ratio() > 0.6 and "pause" in m._shot_only and not m._shots_taken.has("pause"):
		key = "pause"
	elif m.phase == "pour" and m._filled_ratio() > 0.6 and _next_pause_shot() != "":
		key = _next_pause_shot()
	elif m.phase == "pour" and m.k == 1 and m._filled_ratio() > 0.45:
		key = "pour"
	elif m.phase == "pour" and m.line.fail_i >= 0 and m.line.wear > 0.2 and not m._shots_taken.has("clamp"):
		key = "clamp"
	elif m.phase == "pour" and p2 != null and p2.zone == "ladder" and m.line.fix_i >= 0 and m.line._step_name() == "depress" and m.line.joint_near(p2) == m.line.fix_i and "depress" in m._shot_only:
		key = "depress"
	elif m.phase == "pour" and p2 != null and p2.zone == "ladder" and m.line.job_kind != "" and m.line._step_name() in ["clean", "kit", "close"]:
		key = "ladder"
	elif m.phase == "pour" and p3.tool == "poker" and m.poker._state(p3)["state"] == "in" and m.poker._state(p3)["t"] > 0.5 and m.k >= 2 and m._filled_ratio() > 0.35:
		key = "poker"
	elif m.phase == "pour" and m.line.needs_check() != null and m.line.needs_check()["state"] == "check" and m.line.needs_check().has("sl") and m._slump_shot(m.line.needs_check()["sl"]) != "":
		key = m._slump_shot(m.line.needs_check()["sl"])
	elif m.phase == "pour" and m.line.bay_truck != null and m.line.bay_truck["state"] == "pour" and m.line.staged != null and m.k >= 2:
		key = "trucks"
	elif m.phase == "pour" and sc.tool == "screed" and sc.action_held() and m.k >= 1 and m._filled_ratio() > 0.5:
		key = "screed"
	elif m.phase == "pour" and m.k >= 1 and m._sign_count >= 3 and m._sign_red:
		key = "signs"
	elif m.phase == "screed" and m.k == 2 and m.phase_t > 0.9:
		key = "grade"
	elif m.phase == "inspect" and m.k == 1 and m.phase_t > 1.0:
		key = "inspect"
	elif m.phase == "cure" and m.k == 1 and m.phase_t > 0.5 and "report" in m._shot_only:
		key = "report"
	elif m.climb.active and m.climb.stage == "guide" and m.k == 3 and m.climb.stage_t > 4.0:
		key = "guide"
	elif m.climb.active and m.climb.stage == "pin" and m.k == 3 and m.climb.bolts.pass_n == 2 and m.climb.pin_sub == "torque" and m.climb.winding and m.climb.power > 0.45:
		key = "pin"
	elif m.climb.active and m.climb.stage == "pin" and m.k == 3 and m.climb.bolts.pass_n == 3 and m.climb.pin_sub == "mark" and float(m.climb.bolts.job_of_key("rigger").get("mark", 0.0)) > 0.3:
		key = "strike"
	elif m.climb.active and m.climb.stage == "pin" and m.k >= 3 and m.climb.pin_sub == "align" and absf(float(m.climb.bolts.job_of_key("rigger").get("lever", 0.0))) > 0.3:
		key = "align"
	elif m.climb.active and m.climb.stage == "jack" and m.k == 9 and m.climb.lifted > 2.0:
		key = "jack"
	elif "dawn1" in m._shot_only and m.phase == "pour" and m.is_dawn() and m._filled_ratio() > 0.06 and not m._shots_taken.has("dawn1"):
		key = "dawn1"
	elif "dawn2" in m._shot_only and m.phase == "pour" and m.is_dawn() and m._filled_ratio() > 0.5 and not m._shots_taken.has("dawn2"):
		key = "dawn2"
	elif "dawn3" in m._shot_only and m.phase == "pour" and m.is_dawn() and m._filled_ratio() > 0.93 and not m._shots_taken.has("dawn3"):
		key = "dawn3"
	elif "sign" in m._shot_only and m.phase == "sign" and m.phase_t > 2.5 and not m._shots_taken.has("sign"):
		key = "sign"
	elif "signed" in m._shot_only and m.phase == "sign" and m._ink_sealed >= 0.0 and m.phase_t - m._ink_sealed > 0.6 and not m._shots_taken.has("signed"):
		key = "signed"
	elif "lastreport" in m._shot_only and m.phase == "cure" and m.k == m.floors() - 1 and m.phase_t > 0.5 and not m._shots_taken.has("lastreport"):
		key = "lastreport"
	elif m._fly_on and "fly1" in m._shot_only and m._fly_t > 3.5 and not m._shots_taken.has("fly1"):
		key = "fly1"
	elif m._fly_on and "fly2" in m._shot_only and m._fly_t > 10.0 and not m._shots_taken.has("fly2"):
		key = "fly2"
	elif m._fly_on and "fly3" in m._shot_only and m._fly_t > 20.0 and not m._shots_taken.has("fly3"):
		key = "fly3"
	elif m.handover != null and _handover_key() != "":
		key = _handover_key()
	elif m.phase == "topout" and m.phase_t > 1.5 and "vista" in m._shot_only and not m._shots_taken.has("vista"):
		key = "vista"
	elif m.phase == "topout" and m.phase_t > 1.5 and "vista2" in m._shot_only and not m._shots_taken.has("vista2"):
		key = "vista2"
	elif m.phase in ["pour", "topout"] and (m.phase == "topout" and m.phase_t > 1.5 or m.phase == "pour" and m._filled_ratio() > 0.4 and not "ext_at_end" in m._shot_only) and next_ext() != "":
		key = next_ext()
	elif m.phase == "topout" and m.phase_t > 0.6:
		key = "topout"
	elif m.phase == "changeover" and m.phase_t > 1.2 and not m._shots_taken.has("changeover"):
		key = "changeover"
	if key != "" and not m._shot_only.is_empty() and not (key in m._shot_only) and not key.begins_with("every"):
		m._shots_taken[key] = true
	var want := key != "" and not m._shots_taken.has(key)
	if not want:
		_shot_wait = 0
		m._shot_cam = []
		RenderingServer.render_loop_enabled = false
		return
	RenderingServer.render_loop_enabled = true
	# Frame the shot on whoever's doing the thing, the way one person playing
	# that job would see it
	var subject = null
	match key:
		"poker": subject = p3
		"screed": subject = sc
		"trucks", "remote": subject = pp
		"slump", "slumplift", "slumptape": subject = null   # (the game's own view, close-up and all)
		"staff": subject = sc
		"haul": subject = m.line.hook_node
		"ladder", "clamp": subject = p2
		"signs": subject = m.crew.crew["boom"]
	m._shot_cam = []
	if subject != null and m._cam_roles.is_empty():   # (with --cam, shoot the game's own camera)
		var dist := 15.0 if key in ["poker", "screed"] else 19.0
		m._shot_cam = [subject.global_position + Vector3(0, 1.2, 0), dist]
	if key == "layout":
		m._shot_cam = [Vector3(19.5, 0.0, 7.0), 24.0]
	if PUMP_AREA_SHOTS.has(key):
		var pa: Array = PUMP_AREA_SHOTS[key]
		m._shot_cam = [pa[0], pa[1]]
		m.cam_yaw = pa[2]
		m.cam_pitch = pa[3]
		m.hud.visible = false
	if key in ["startup", "washout"] and m._cam_roles.is_empty():
		m._shot_cam = [m.ops.bin_world() + Vector3(-1.5, -0.5, 1.0), 12.0]
	if key == "hose":
		m._shot_cam = [m.hose_holder.global_position + Vector3(0, 1.0, 0), 11.0]
	if key == "wreck" and m.climb.load != null:
		m._shot_cam = [m.climb.load.global_position + Vector3(0, 2.0, 0), 24.0]
	if key == "signs":
		m._shot_cam = [m._sign_focus + Vector3(0, -1.0, 0), 17.0]
	if m._weary_all and key == "poker":
		m._shot_cam = [m.crew.crew["poker"].global_position + Vector3(0, 1.0, 0), 6.0]
	if key in ["pin", "strike", "align"] and m.climb._rigger != null and OS.get_cmdline_user_args().has("--closeshots"):
		m._shot_cam = [m.climb._rigger.global_position + Vector3(0, 0.9, 0), 5.0]
	if key.begins_with("west"):
		# (the other wing from above its north side, or close on the crane's load)
		m.cam_yaw = 0.35 if key != "westlift" else 0.9
		m.cam_pitch = 0.62 if key != "westlift" else 0.3
		var wf := Vector3(31.0, m.west.position.y + 2.0, -9.0)
		if key == "westlift":
			wf = m.west.lift_focus()
		m._shot_cam = [wf, 40.0 if key != "westlift" else 22.0]
		m.hud.visible = false
	if key.begins_with("crane"):
		m._shot_cam = m.crane_day.shot_cam(key)
		m.hud.visible = false
	if key in ["vista", "vista2"]:
		# Out over the river from the top: downstream to the Gateway Bridge,
		# then upstream to the city
		m.cam_yaw = 1.4 if key == "vista" else -0.99
		m.cam_pitch = 0.08
		m._shot_cam = [-Main.REAL_ORIGIN + Vector3(0, 30, 0), 60.0]
	if Main.EXT_SHOTS.has(key) and Main.EXT_SHOTS[key].size() == 1:
		var t: Vector2 = Main.EXT_SHOTS[key][0]
		var roof := m.level_y(m.floors()) + 8.0
		m.cam_yaw = atan2(-t.x, -t.y)
		m.cam_pitch = -0.02
		m._shot_cam = [-Main.REAL_ORIGIN + Vector3(t.x, roof + t.length() * 0.02, t.y), t.length()]
		m._shot_key_now = key
		m.hud.visible = false
	elif Main.EXT_SHOTS.has(key):
		var e: Array = Main.EXT_SHOTS[key]
		m.cam_yaw = e[0]
		m.cam_pitch = e[1]
		m._shot_cam = [-Main.REAL_ORIGIN + Vector3(0, e[2], 0), e[3]]
		m._shot_key_now = key
		m.hud.visible = false
	if key == "pause":
		m.pause_menu.visible = true
		m.pause_menu._build_page("main")
	if PAUSE_SHOTS.has(key):
		# (dev: a Smoko page with a row picked, to check nothing moves)
		m.pause_menu.visible = true
		if m.pause_menu._page != PAUSE_SHOTS[key][0] or _shot_wait == 0:
			m.pause_menu._build_page(PAUSE_SHOTS[key][0])
		m.pause_menu._select(PAUSE_SHOTS[key][1])
	_shot_wait += 1
	if _shot_wait < (8 if key == "align" else (7 if key == "strike" else (2 if key.begins_with("trans") else 4))):
		return
	m._shots_taken[key] = true
	_shot_wait = 0
	var img := m.get_viewport().get_texture().get_image()
	if m.pause_menu.visible:
		m.pause_menu.visible = false
	m._shot_key_now = ""
	img.save_png(m.shot_dir.path_join(key + ".png"))
	print("[autotest] saved screenshot ", key)


func _next_pause_shot() -> String:
	for key in PAUSE_SHOTS:
		if key in m._shot_only and not m._shots_taken.has(key):
			return key
	return ""


func _west_shot() -> String:
	for key in WEST_SHOTS:
		if key in m._shot_only and not m._shots_taken.has(key) and m.west.progress >= WEST_SHOTS[key]:
			return key
	if "westlift" in m._shot_only and not m._shots_taken.has("westlift") and m.west.lifting():
		return "westlift"
	return ""


func _handover_key() -> String:
	for key in HANDOVER_SHOTS:
		if key in m._shot_only and not m._shots_taken.has(key) and m.handover.t >= HANDOVER_SHOTS[key]:
			return key
	return ""


func handover_shots() -> bool:
	for key in HANDOVER_SHOTS:
		if key in m._shot_only and not m._shots_taken.has(key):
			return true
	return false


func next_ext() -> String:
	for k in Main.EXT_SHOTS:
		if k in m._shot_only and not m._shots_taken.has(k):
			return k
	return ""


func _chute_demo() -> bool:
	var op = m.crew.crew.get("pump")
	if op == null or op.bot or not m.ops.primed or not m.line._pouring_truck():
		return false
	if op.covering:
		op.uncover()
		m.lead_hand.stop(op, true)
	op.cover_firm = false
	op.idle_in = 0.0
	op.lost_t = 0.0
	var at: Vector3 = m.GROUND_STATIONS["panel"]["pos"]
	if Vector2(op.position.x - at.x, op.position.z - at.z).length() > 0.8 and _chute_demo_t < 0.0:
		op.run_to = at
		return false
	if _chute_demo_t < 0.0:
		_chute_demo_t = m.phase_t
	var held := m.phase_t - _chute_demo_t
	# (an autotest person is driven like a phone: through the ai_ inputs)
	op.ai_slow = true
	op.ai_move = Vector2(0, -1) if held > 0.5 and held < 0.7 else Vector2.ZERO
	return held > 1.6 and m.line._chute_tag.visible


func _signs_demo() -> bool:
	if _signs_at < 0.0:
		_signs_at = m.phase_t
		var lines := ["On it!", "Kiri! Truck's waiting!", "Hopper's empty!", "Concrete's on!", "Ta!", "Hang on, phone!", "Stop!", "0.4 s KILL"]
		var i := 0
		for p in m.players:
			p.bark(lines[i % lines.size()], 4.0)
			i += 1
	return m.phase_t - _signs_at > 0.5
