## The swap test's probe (tools/swaptest/run.gd). Every SWAP_EVERY seconds of a working phase
## (pour, a climb day), P1 moves to the next seat, mid-task, through the same calls as the phone's
## swap list. Each swap is checked a moment later: P1's on the new chibi, the old one's a bot, the
## hat and the phone card are the seat's for today, the camera has P1 in shot, nobody's holding a
## tool that isn't theirs today, and over the stint P1 is paid exactly what their seat earned.
## Prints "[swap] ..." lines and a summary; never touches the game's files.
extends Node

const UI := preload("res://scripts/ui.gd")
const Trades := preload("res://scripts/trades.gd")
const ClimbHats := preload("res://scripts/climb_hats.gd")

const SWAP_EVERY := 14.0
const CHECK_AFTER := 2.0
const SETTLE_AFTER := 8.0
const ROLES := ["boom", "hose", "pump", "poker", "screed", "line"]

var g
var _t := 0.0
var _i := 0
var _pending := {}          # the swap being checked: {to, at, from, phase, kind}
var _stint := {}            # P1's stint on a seat: {seat, pay0, rows0}
var results: Array = []     # [day, from, to, check, ok, note]
var _quit_k := -1
var _seen_phase := {}

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--swapquit="):
			_quit_k = int(a.substr(11))

func _p1():
	return g.crew.human(1) if g.crew != null else null

func _kind() -> String:
	if g.phones != null and g.phones.get("game") == null:
		g.phones.game = g
	return g.phones._climb_kind() if g.phones != null else ""

func _day() -> String:
	var k := _kind()
	var site: String = "spire" if g.spire else ("tower" if not g.tutorial else "water")
	if k == "":
		return site + "-pour"
	return site + "-" + {"spire": "climb", "pen": "install", "erect": "erection", "lattice": "climb"}.get(k, k)

func _working() -> bool:
	return g.phase in ["pour", "mastclimb", "climb"]

func _in_cab(p) -> bool:
	return p != null and g.phones != null and g.phones._cab_open() and g.phones._cab_holder() == p

func _process(delta: float) -> void:
	if g == null or g.crew == null:
		return
	if g.phones != null and g.phones.get("game") == null:
		g.phones.game = g   # (--nophones: the phone code's never started, but its cards still answer)
	if _quit_k >= 0 and g.k >= _quit_k and g.phase == "columns":
		_finish()
		return
	var p = _p1()
	if p == null:
		return
	_drive(p, delta)
	if not _seen_phase.has(g.phase):
		_seen_phase[g.phase] = true
	if not _working():
		_t = 0.0
		return
	_watch_cam(p, delta)
	_t += delta
	if not _pending.is_empty():
		var age: float = _t - float(_pending["at"])
		if age >= CHECK_AFTER and not bool(_pending.get("checked", false)):
			_pending["checked"] = true
			_check_now()
		if age >= SETTLE_AFTER:
			_check_settled()
			_pending = {}
	if _t >= SWAP_EVERY:
		_t = 0.0
		_next_swap()

## P1 is a person, but driven by the bots' own brain for their seat (as bots.gd tick does for a bot),
## so the job really goes on and P1 really earns.
func _drive(p, delta: float) -> void:
	if p.covering or g.phase in ["select", "roles"] or p.zone == "hoist":
		return
	var b = g.bots
	if _in_cab(p):
		return   # (mast_climb drives a person in the cab with cab_ai, as its own --cab test does)
	b._clear(p)
	p.pace = b.PACE[g.score.bot_tier]
	if g.phase == "mastclimb" and g.mast != null and g.mast.bot(p, p.role, delta):
		return
	match p.role:
		"boom": b._boom(p, delta)
		"line": b._line(p, delta)
		"pump": b._pump(p, delta)
		"poker": b._poker(p, delta)
		"screed": b._screed(p, delta)
		"hose": b._hose(p, delta)

## The whole time, not just after a swap: how long P1 is out of every camera's shot.
var _out := {}               # day -> seconds out of shot
var _out_t := 0.0
var _out_run := 0.0
func _watch_cam(p, delta: float) -> void:
	_out_t += delta
	if _out_t < 0.5:
		return
	_out_t = 0.0
	if _in_cab(p):
		_out_run = 0.0
		return
	if _seen(p):
		_out_run = 0.0
		return
	_out_run += 0.5
	var d := _day()
	_out[d] = float(_out.get(d, 0.0)) + 0.5
	if _out_run == 2.0:
		print("[swap]   P1 (%s) out of shot 2 s: at %s zone %s, phase %s" % [p.role, str(p.global_position.snapped(Vector3.ONE * 0.1)), p.zone, g.phase])
		var cams: Array = []
		for cam in g.find_children("*", "Camera3D", true, false):
			var c3 := cam as Camera3D
			cams.append("%s cur=%s at %s fwd %s" % [c3.name, c3.current, str(c3.global_position.snapped(Vector3.ONE * 0.1)), str((-c3.global_transform.basis.z).snapped(Vector3.ONE * 0.01))])
		var mf: Array = g.mast.focus() if g.mast != null and g.mast.active else []
		print("[swap]     view %s work_y %.1f split %.2f mast step %s focus %s | %s" % [str(g.get_viewport().get_visible_rect().size), g.work_y, float(g.get("_split")), str(g.mast.get("step")) if g.mast else "-", str(mf), " ; ".join(cams)])

## In the shot on a 16:9 TV (headless runs have a square window, which would cut the sides off).
func _seen(p) -> bool:
	var at: Vector3 = p.global_position + Vector3(0, 1.0, 0)
	for cam in g.find_children("*", "Camera3D", true, false):
		var c3 := cam as Camera3D
		if not c3.is_inside_tree() or not c3.current or c3.global_position.length() < 0.01:
			continue
		var l: Vector3 = c3.global_transform.affine_inverse() * at
		if l.z >= -0.1 or l.z < -c3.far:
			continue
		var t := tan(deg_to_rad(c3.fov * 0.5))
		if absf(l.y / -l.z) <= t and absf(l.x / -l.z) <= t * 16.0 / 9.0:
			return true
	return false

func _seats() -> Array:
	# (seats that are a bot's on today's climb, the boom op's, aren't on the phone's swap list)
	var kind := _kind()
	var out: Array = ROLES.filter(func(r): return kind == "" or not Trades.bot_seat(r, kind))
	if g.phones != null and g.phones._cab_open():
		out.append("cab")
	return out

func _next_swap() -> void:
	var p = _p1()
	var seats := _seats()
	var from: String = "cab" if _in_cab(p) else String(p.role)
	var to := ""
	for k in range(1, seats.size() + 1):
		var cand: String = seats[(seats.find(from) + k) % seats.size()] if seats.has(from) else seats[(_i + k) % seats.size()]
		if cand != from:
			to = cand
			break
	_i += 1
	_end_stint(p, from)
	var ok := _swap(p, to)
	var np = _p1()
	print("[swap] %s t=%.0f %s -> %s (%s) held '%s' busy '%s' zone %s" % [_day(), g.phase_t, from, to, "done" if ok else "REFUSED", p.held_kind, p.busy, p.zone])
	if not ok:
		_rec(from, to, "swap accepted", false, "the swap was refused")
		return
	_pending = {"to": to, "from": from, "at": _t, "old": p, "old_pos": p.global_position, "old_busy": p.busy, "phase": g.phase, "day": _day(),
		"job": _job_mark(String(p.role))}
	_stint = {"seat": to, "p": np, "role": np.role, "pay0": int(g.score.by_person.get("P1", 0)), "rows0": _role_total(np.role), "day": _day(), "k": g.k}

## The phone's swap list, as phones.gd _on_pick "swap" does it (without the toasts).
func _swap(p, role: String) -> bool:
	var ph = g.phones
	if ph._cab_open():
		var op = ph._cab_holder()
		if role == "cab":
			if op == null:
				ph._set_cab(p, true)
				return true
			return op == p
		if op == p:
			ph._set_cab(p, false)
			if g.crew.crew.has(role) and g.crew.crew[role] == p:
				return true
	if not g.crew.crew.has(role) or not g.crew.crew[role].bot:
		return false
	return g.crew.assign(1, role)

## A climb day's step right now: [is it this seat's, step, count, progress], [] on a pour.
func _job_mark(role: String) -> Array:
	if g.phase != "mastclimb" or g.mast == null or not g.mast.active:
		return []
	var j: Dictionary = g.mast.job()
	return [String(j.get("role", "")) == role, String(g.mast.step), int(g.mast.get("count") if g.mast.get("count") != null else 0), float(g.mast.get("prog") if g.mast.get("prog") != null else 0.0)]

func _role_total(role: String) -> int:
	var n := 0
	for why in (g.score.role_rows.get(role, {}) as Dictionary):
		n += int(g.score.role_rows[role][why])
	return n

## Pay: over the stint, P1's money must be exactly what their seat's chibi earned.
func _end_stint(p, from: String) -> void:
	if _stint.is_empty():
		return
	var paid: int = int(g.score.by_person.get("P1", 0)) - int(_stint["pay0"])
	var earned: int = _role_total(String(_stint["role"])) - int(_stint["rows0"])
	var ok := paid == earned
	if String(_stint["day"]) != _day() or int(_stint.get("k", g.k)) != g.k:
		ok = true   # (the level rolled over: role_rows start again)
	results.append([String(_stint["day"]), from, "(stint)", "pay to the right person", ok, "P1 paid %d, seat earned %d" % [paid, earned]])
	if not ok:
		print("[swap]   FAIL pay: P1 paid %d, seat %s earned %d" % [paid, String(_stint["role"]), earned])
	_stint = {}

func _rec(from: String, to: String, what: String, ok: bool, note := "") -> void:
	results.append([String(_pending.get("day", _day())), from, to, what, ok, note])
	if not ok:
		print("[swap]   FAIL %s -> %s: %s %s" % [from, to, what, note])

func _check_now() -> void:
	var to: String = _pending["to"]
	var from: String = _pending["from"]
	var p = _p1()
	var kind := _kind()
	# 1. P1's on the new seat, the old chibi's a bot
	if to == "cab":
		_rec(from, to, "in the seat", _in_cab(p), "cab holder %s" % str(g.phones._cab_holder()))
	else:
		_rec(from, to, "in the seat", p != null and p.role == to and not _in_cab(p), "P1 on %s" % (p.role if p else "nobody"))
	var old = _pending["old"]
	if to != "cab":
		_rec(from, to, "bot takes the old seat", old != null and old.bot, "")
	# 2. the hat: the seat's trade colour today
	if to != "cab" and p != null:
		var want: Color = UI.ROLE[to]
		if kind != "":
			var tr := Trades.climb_trade(to, kind)
			want = Trades.COL[tr] if Trades.COL.has(tr) else UI.ROLE[to]
		var got: Color = ClimbHats.color_of(to)
		var hud_c: Color = g.hud._crew[to]["hat"].color if g.hud._crew.has(to) else got
		_rec(from, to, "hat colour", got.is_equal_approx(want) and hud_c.is_equal_approx(want), "want %s chibi %s TV %s" % [want.to_html(false), got.to_html(false), hud_c.to_html(false)])
	elif to == "cab":
		var cr: Color = ClimbHats.color_of(p.role)
		_rec(from, to, "hat colour", cr.is_equal_approx(Trades.COL["crane"]), "cab hat %s" % cr.to_html(false))
	# 3. the phone: the seat's name and a step list
	var c: Dictionary = g.phones.card(p.role, p)
	var want_name := "Crane op · Cab" if to == "cab" else (Trades.climb_full(to, kind) if kind != "" else UI.job_full(to))
	# (a climb day's card names the seat, with the trade beside it: "Line hand", trade "Pumpy")
	var got_name := String(c.get("name", ""))
	if kind != "" and to != "cab" and String(c.get("trade", "")) != "":
		got_name = String(c["trade"]) + " · " + got_name
	_rec(from, to, "phone name", got_name == want_name or String(c.get("name", "")) == want_name, "phone says '%s', want '%s'" % [got_name, want_name])
	var steps: Array = c.get("steps", [])
	_rec(from, to, "phone steps", steps.size() > 0, "%d steps" % steps.size())
	# 4. tools: nobody's holding a tool that isn't theirs today
	_tools(from, to, kind)

func _check_settled() -> void:
	var to: String = _pending["to"]
	var from: String = _pending["from"]
	var p = _p1()
	# 5. the camera's got P1 (in the cab: it's on the load, as the doggers see it)
	if to != "cab" and p != null:
		var seen := _seen(p)
		_rec(from, to, "camera has P1", seen, "P1 at %s zone %s" % [str(p.global_position.snapped(Vector3.ONE * 0.1)), p.zone])
	# 6. the old seat's task carries on. A climb day: if the step on now was the old seat's, it's
	# moved on (or is moving: count / progress). A pour: if they were mid-task (busy), the bot's
	# still at it or has moved off to the next thing.
	var old = _pending["old"]
	if to != "cab" and old != null:
		var moved: float = old.global_position.distance_to(_pending["old_pos"])
		var mark: Array = _pending["job"]
		if not mark.is_empty():
			if bool(mark[0]):
				var now := _job_mark(String(old.role))
				var going: bool = now.is_empty() or now[1] != mark[1] or now[2] != mark[2] or float(now[3]) != float(mark[3]) or moved > 0.3
				_rec(from, to, "old seat carries on", old.bot and going, "climb step %s was theirs: now %s" % [mark[1], str(now.slice(1))])
		elif String(_pending["old_busy"]) != "":
			_rec(from, to, "old seat carries on", old.bot and (old.busy != "" or moved > 0.3), "was busy '%s', now '%s', moved %.1f m" % [_pending["old_busy"], old.busy, moved])
	_tools(from, to, _kind())

func _tools(from: String, to: String, kind: String) -> void:
	var bad: Array = []
	for role in ROLES:
		var q = g.crew.crew[role]
		if q.tool != "" and (kind != "" or q.tool != role):
			bad.append("%s holds %s" % [role, q.tool])
	if g.screed != null and g.screed.board != null:
		var par: Node = g.screed.board.get_parent()
		for role in ROLES:
			var q = g.crew.crew[role]
			if par == q.model and g.screed.board.visible and (role != "screed" or kind != ""):
				bad.append("screed board on the %s" % role)
	_rec(from, to, "tools", bad.is_empty(), ", ".join(bad))

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE or what == NOTIFICATION_WM_CLOSE_REQUEST:
		_summary()

var _done := false
func _finish() -> void:
	_summary()
	get_tree().quit()

func _exit_tree() -> void:
	_summary()

func _summary() -> void:
	if _done:
		return
	_done = true
	var by := {}
	for r in results:
		var key := "%s|%s" % [r[0], r[3]]
		if not by.has(key):
			by[key] = [0, 0, []]
		by[key][0] += 1
		if not r[4]:
			by[key][1] += 1
			if (by[key][2] as Array).size() < 4:
				by[key][2].append("%s->%s: %s" % [r[1], r[2], r[5]])
	print("[swap] SUMMARY (%d checks)" % results.size())
	for d in _out:
		print("[swap]   %s  P1 out of every camera's shot for %.1f s in all" % [d, float(_out[d])])
	for key in by:
		print("[swap]   %s  %d checks, %d fail %s" % [key, by[key][0], by[key][1], "; ".join(by[key][2])])
