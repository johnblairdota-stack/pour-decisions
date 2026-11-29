## Test phones: lets simulated phones (tools/phone/) join an autotest run and
## see what the game did with what they sent.
##
##   godot --headless --path . --fixed-fps 60 -- --autotest --phonetest=6 [--startlevel=N ...]
##
## Without the flag an autotest refuses phones (they'd hang the all-bot run in
## the lobby). With it:
## - P1 starts as the keyboard on the boom, untouched, as in a real game, so
##   the first phone takes P1 and the rest count up P2, P3...
## - the crew page waits (up to LOBBY_MAX s) till `--phonetest=N` phones have
##   joined and every person's locked in, then the run carries on as usual;
## - a phone may send "dbg" and gets back "J {t: dbg, ...}": its chibi's state
##   (job, place, the buttons the game thinks are down, covered or not, the
##   pause menu, which way to push the stick for the job's hand sign). Only a
##   test run answers it.
## The room code is in the "[phones] listening" line of the log.
extends RefCounted

const LOBBY_MAX := 150.0

## The run has test phones on (any `--phonetest` or `--phonetest=N`).
static func on(game) -> bool:
	return game.autotest and want(game) > 0

## How many test phones the run waits for in the lobby (0: not a phone test).
static func want(_game = null) -> int:
	for a in OS.get_cmdline_user_args():
		if a == "--phonetest":
			return 1
		if a.begins_with("--phonetest="):
			return maxi(1, int(a.substr(12)))
	return 0

## (main.gd, the autotest's start) P1's keyboard on the boom, as in a real game,
## and the game at a person's pace, not as fast as the computer can go.
static func setup(game) -> void:
	if game.crew.human(1) == null:
		game.crew.crew["boom"].set_driver(game.crew.human_identity(1, false))
	Engine.max_fps = 60
	print("[phonetest] waiting for %d test phone(s)" % want(game))

static var _lobby_from := -1

## The crew page holds till the test phones are in and locked (or LOBBY_MAX).
static func hold_lobby(game) -> bool:
	if not on(game):
		return false
	# (real seconds: the lobby's clock is the phones', not the game's)
	if _lobby_from < 0:
		_lobby_from = Time.get_ticks_msec()
	if Time.get_ticks_msec() - _lobby_from > LOBBY_MAX * 1000.0:
		return false
	var phones := 0
	for c in game.phones.clients:
		if c["player"] != null:
			phones += 1
	if phones < want(game):
		return true
	return not bool(game.selector._all_in)

## What a test phone gets back for "dbg".
static func probe(game, p) -> Dictionary:
	var d := {"t": "dbg", "phase": String(game.phase), "level": int(game.k) + 1, "screen": String(game.phones.screen())}
	if p == null or not is_instance_valid(p):
		return d
	d.merge({"p": p.index, "role": String(p.role), "name": String(p.char_name), "busy": String(p.busy), "zone": String(p.zone),
		"pos": [snappedf(p.position.x, 0.01), snappedf(p.position.y, 0.01), snappedf(p.position.z, 0.01)],
		"move": [snappedf(p.ai_move.x, 0.01), snappedf(p.ai_move.y, 0.01)],
		"A": bool(p.ai_action), "B": bool(p.ai_leave), "X": bool(p.ai_alt), "Y": bool(p.ai_slow),
		"bot": bool(p.bot), "ai": bool(p.ai), "remote": int(p.remote_id),
		"covering": bool(p.covering), "firm": bool(p.cover_firm), "idle": snappedf(float(p.idle_in), 0.1),
		"cues": p.cues.map(func(cu): return [String(cu[0]), String(cu[1]), snappedf(float(cu[2]), 0.01)]),
		"pour": int(game.score.wallet_pour.get(p.char_id, 0)) if game.score != null else 0})
	# Where their job's hand sign wants them, and the stick push that walks there
	# (the stick turns with the TV camera: player.walk)
	d["go"] = game.where_to(p) if game.has_method("where_to") else ""
	var g: Array = game.go_to.get(p.role, [])
	if not g.is_empty() and g.size() > 1 and g[1] is Vector3:
		var at: Vector3 = g[1]
		d["goal"] = [String(g[0]), snappedf(at.x, 0.01), snappedf(at.z, 0.01)]
		# (on the other level first: the ladder, as the TV's "Up the LADDER, then..." says)
		var want_zone := "deck" if at.y > float(game.work_y) - 0.5 and game.kit == "tower" else "ground"
		if p.zone == "ladder":
			var want_y: float = game.ladder_y(p, g)
			if absf(want_y - p.position.y) > 0.4:
				d["stick"] = [0.0, -1.0 if want_y > p.position.y else 1.0]
			d["via"] = "ladder"
		else:
			if p.zone != want_zone and p.zone in ["deck", "ground"] and game.kit == "tower" and game.bots != null:
				at = game.bots._deck("ladder") if p.zone == "deck" else game.bots._gnd("ladder_g")
				d["via"] = "ladder"
			var to := Vector3(at.x - p.position.x, 0.0, at.z - p.position.z)
			d["goal"].append(snappedf(to.length(), 0.01))
			if to.length() > 0.3:
				var v := to.normalized().rotated(Vector3.UP, -float(game.cam_yaw))
				d["stick"] = [snappedf(v.x, 0.01), snappedf(v.z, 0.01)]
	# On the boom remote: which way the tip has to go for the spot a person would
	# see on the TV (the bin at start-up and washout, else the lowest part of the bay)
	if p.busy == "boom" and game.phase == "pour" and game.pour != null and game.ops != null:
		var bin: bool = game.ops.bin_soon()
		var aim: Vector3 = game._pour_local(game.ops.bin_world()) if bin else game.pour.next_face_point(game.pour.cur_bay, game._pour_local(game.discharge()))
		var tb: Vector3 = aim - game._pour_local(game.tip_target)
		tb.y = 0.0
		var bs := (tb.normalized() * minf(1.0, tb.length() / 1.2)).rotated(Vector3.UP, -float(game.cam_yaw)) if tb.length() > 0.08 else Vector3.ZERO
		d["boom"] = {"stick": [snappedf(bs.x, 0.01), snappedf(bs.z, 0.01)], "dist": snappedf(tb.length(), 0.01), "bin": bin,
			"wants_bin": bool(game.ops.wants_bin()), "over_bin": bool(game.ops.over_bin(game.discharge()))}
	var pm = game.pause_menu
	if pm != null:
		d["pause"] = {"on": bool(pm.visible), "page": String(pm._page), "index": int(pm._index),
			"items": pm._items.map(func(it): return [String(it["action"]), (it["label"] as Label).text if it.get("label") is Label else ""])}
	if game.climb != null and game.climb.active:
		d["climb"] = {"stage": String(game.climb.stage)}
	if game.get("mast") != null and game.mast.active:
		d["mast"] = {"step": String(game.mast.step)}
	if game.get("erect") != null and game.erect.active:
		d["erect"] = {"step": String(game.erect.step)}
	return d
