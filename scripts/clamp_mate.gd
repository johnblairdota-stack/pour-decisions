extends RefCounted

## The clamp hand-over (John's pick, 30 Dec: "Tag lines and clamp hand-over"). The co-op critic,
## round 4: "P1 does all six clamp steps alone while the others stand on the deck. Give a mate the
## new clamp or gasket to pass."
##
## When a clamp swap (or a burst) starts on a tower line, one crew mate is called to bring the new
## clamp and gasket: off the racking (PIPES · CLAMPS) and up the haul rope to whoever's on the
## joint, while they take the pressure off, open it and clean the groove. The mate is the pump
## operator when the hose hand's the one climbing (the pump's stopped for the swap anyway, and the
## racking's by the pump), else the truck hand. Their job card and the station's arrow say so;
## a bot mate walks it. While the mate's on it, the one on the joint doesn't grab a kit on the way
## up and the winch labourer leaves it to them; after WAIT the labourer sends one up as before, so
## a swap never stalls on a mate who's busy. Pay: line.gd's "Parts run to the line", as for anyone
## who runs a part that's needed.
## Made by line.gd (`clamp_mate`), update() every frame; line.part_coming() asks coming().

const WAIT := 25.0          # s the mate has before the winch labourer sends one up
const F := preload("res://scripts/factory.gd")

var game
var mate = null             # who's bringing the kit (null: nobody's been called)
var _key := ""
var _t := 0.0
var _sent := false          # the kit's gone up the rope (said once a swap)
var from := ""              # who sent the kit that's on the rope now
var _tag: Label3D           # over the kit on its way up: "CLAMP KIT ↑ from TASH"


func _init(g) -> void:
	game = g


func update(delta: float) -> void:
	var line = game.line
	_draw_tag(line)
	# (called as soon as the swap's due, before the one going up reaches the kit at the ladder head)
	var want: bool = game.phase == "pour" and game.kit == "tower" and game.bots != null and not game.climb.active \
		and (line.job_kind in ["clamp", "burst"] or (line.job_kind == "" and line.fail_i >= 0 and line.swap_due())) \
		and game.bots.part_needed() == "clamp"
	if not want:
		mate = null
		_key = ""
		return
	var key := "%d:%d" % [int(line.stats.get("jobs", 0)), line.fix_i if line.fix_i >= 0 else line.fail_i]
	if key != _key:
		_key = key
		_t = 0.0
		_sent = false
		# (not if someone's already got a kit in hand, or one's on the rope)
		mate = null if _kit_out() else _pick()
		if mate != null:
			var worker = game.crew.crew.get(game.bots.repair_goer())
			var from := String(worker.char_name) if worker != null else "Pump op"
			game.hud.toast("Radio · %s: \"%s, send a clamp kit and gasket up the rope\"" % [from, String(mate.char_name)], 2.4)
			if game.autotest:
				print("[autotest]   clamp mate: %s (%s) brings the kit" % [mate.char_name, mate.role])
	_t += delta
	if mate != null and line.hook["kind"] == "clamp" and not _sent:
		_sent = true
		from = String(mate.char_name)
		game.pop("Kit's on the rope", line.hook_node.global_position + Vector3(0, 1.6, 0), Color("d9c27a"))
		if game.autotest:
			print("[autotest]   clamp mate: kit on the haul rope after %.1fs" % _t)
	if mate != null and is_instance_valid(mate) and String(mate.role) == game.bots.repair_goer():
		mate = _pick()   # (the climber's changed to the mate: the other one brings it)
	if mate != null and (not is_instance_valid(mate) or _t > WAIT):
		if game.autotest and is_instance_valid(mate):
			print("[autotest]   clamp mate: %s ran out of time, the winch hand sends it" % mate.char_name)
		mate = null


## The kit on its way up the rope, named, so whoever's on the joint (and the TV) sees who sent it.
func _draw_tag(line) -> void:
	var up: bool = from != "" and line.hook["kind"] == "clamp" and line.hook["state"] != "down"
	if _tag == null:
		if not up:
			return
		_tag = F.label3d("", 30, Color("d9c27a"))
		_tag.no_depth_test = true
		line.add_child(_tag)
	_tag.visible = up
	if up:
		_tag.text = "CLAMP KIT ↑\nfrom %s" % from.to_upper()
		_tag.global_position = line.hook_node.global_position + Vector3(0, 0.9, 0)
	elif line.hook["kind"] != "clamp":
		from = ""

## Where the TV's close-up on the hand-over looks, with its label: the kit on the rope, or the mate
## fetching it ([] when there's nothing to show).
func view() -> Array:
	var line = game.line
	if from != "" and line.hook["kind"] == "clamp" and line.hook["state"] == "rising":
		return [line.hook_node.global_position, "CLAMP KIT UP THE ROPE · from %s" % from.to_upper()]
	if mate != null and is_instance_valid(mate) and mate.bot and not _sent:
		return [mate.global_position + Vector3(0, 1.2, 0), "%s · CLAMP KIT OFF THE RACKING" % String(mate.char_name).to_upper()]
	return []

## Whether a clamp kit's on its way by the mate (to anyone but the mate themselves).
func coming(kind: String, asker) -> bool:
	return kind == "clamp" and mate != null and asker != mate


## The mate's job card text, or "" if `p` isn't the mate.
func card(p) -> String:
	if p != mate or mate == null:
		return ""
	return "Hook the clamp kit on the haul rope" if p.held_kind == "clamp" else "Clamp kit off the racking, up the rope"


## A bot mate: to the racking, a kit, to the haul rope, hook it on. True while they're on it.
func bot(p, b) -> bool:
	if p != mate or mate == null or not p.bot_hands() or p.busy != "":
		return false
	if p.zone != "ground":
		b.go(p, "ground", b._gnd("spares"), 0.5)
		return true
	if p.held != null and p.held_kind != "clamp":
		p.ai_leave = b._tap()
		return true
	var to: Vector3 = b._gnd("haul") if p.held_kind == "clamp" else b._gnd("spares")
	if b.walk(p, to, 0.5):
		p.ai_action = b._tap()
	return true


func _kit_out() -> bool:
	if game.line.hook["kind"] == "clamp":
		return true
	for q in game.players:
		if q.held_kind == "clamp":
			return true
	return false


func _pick():
	var goer: String = game.bots.repair_goer()
	var pick := "pump" if goer == "hose" else "line"
	# (not the pump op with a check in their hands, a water box half drained or the pump stopped for
	# the grate: the truck hand brings it. pump_checks.gd; PC film of PR 461)
	if pick == "pump" and game.line.pump_checks != null and game.line.pump_checks.hands_full():
		pick = "line"
	var p = game.crew.crew.get(pick)
	if p == null or not is_instance_valid(p) or p == game.line.get("_worker"):
		return null
	return p
