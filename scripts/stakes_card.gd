## The result of a pressure spike, big and held, so the whole couch sees what
## the stop was worth and what a late one costs (fun/difficulty critics, rounds
## 3 and 4: "Pump stopped 1.33 s" was the only trace of a spike, small and gone
## in a second; nobody could tell a good stop from a bad one).
##
## It only watches: the spike itself, its kill and its pay stay in line.gd.
## Kill: "SPIKE KILLED · 0.42 s" / "+$40 Lightning stop · past 3 s it packs the line".
## Miss: "SPIKE MISSED" / what it did to the line (packed, cracked a joint,
## blew the clamp) and the repair that's now owed.
extends Control

const UI := preload("res://scripts/ui.gd")

const HOLD := 3.6          # s the card stays up
const FADE := 0.5          # s it fades out over

var game
var _panel: PanelContainer
var _head: Label
var _line: Label
var _t := 0.0
var _was_on := false
var _react := 0.0
var _missed := 0

func setup(g) -> void:
	game = g
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# (anchors AND offsets: anchors alone keep the old zero size, so the centred card
	# sat on x = 0 with half of it off the left edge. PC film of rl_spike, 31 Dec)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = UI.panel(Color(0.04, 0.07, 0.12, 0.9), 16, UI.EDGE, 3, Vector4(26, 12, 26, 14))
	add_child(_panel)
	UI.place(_panel, Vector2(0.5, 0.0), Vector2(0, 170))
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(box)
	_head = UI.label("", 46, UI.WHITE, 6)
	_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_head)
	_line = UI.label("", 28, UI.BONE, 5)
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_line)
	_panel.visible = false

func _process(delta: float) -> void:
	if game == null or game.line == null:
		return
	var ln = game.line
	if _t > 0.0:
		_t -= delta
		_panel.modulate.a = clampf(_t / FADE, 0.0, 1.0)
		if _t <= 0.0:
			_panel.visible = false
		_clear_of_gauge()
	if ln.spike_on:
		_react = ln.spike_t
		if not _was_on:
			_missed = int(ln.stats.get("spike_missed", 0))
		_was_on = true
		return
	if not _was_on:
		return
	# The spike's just ended: killed, or run past its limit
	_was_on = false
	if int(ln.stats.get("spike_missed", 0)) > _missed:
		_show_miss(ln)
	elif ln.tripped:
		_show_kill(ln)
	# (neither: the pour ended under it, nothing to show)

func _show_kill(ln) -> void:
	var pay := 0
	var title := ""
	for row in ln.SPIKE_PAY:
		if _react < float(row[0]):
			pay = int(row[1])
			title = String(row[2])
			break
	var col: Color = UI.GREEN if _react < 1.0 else UI.YELLOW
	var left: float = ln.SPIKE_LIMIT - _react
	_show("SPIKE KILLED  ·  %.2f s" % _react,
		"+$%d %s  ·  %.1f s more and it packs the line" % [pay, title, maxf(0.0, left)], col)
	print("[autotest]   stakes card: spike killed %.2f s +$%d" % [_react, pay])

func _show_miss(ln) -> void:
	var what := "The pump hammered on into it"
	if ln.burst:
		what = "The clamp's blown: swap it before the pump goes back on"
	elif ln.blocked:
		what = "The line's packed solid: the pipe has to come apart"
	elif ln.fail_i >= 0:
		what = "A joint's cracked and weeping: the clamp needs swapping"
	_show("SPIKE MISSED  ·  %.1f s" % _react, what, UI.ALARM)
	print("[autotest]   stakes card: spike missed (%s)" % what)

func _show(head: String, line: String, col: Color) -> void:
	UI.place(_panel, Vector2(0.5, 0.0), Vector2(0, 170))
	_head.text = head
	UI.font_color(_head, col)
	_line.text = line
	var sb := UI.style(_panel)
	if sb != null:
		sb.border_color = col
	_panel.visible = true
	_panel.modulate.a = 1.0
	# (clear of the gauge before its first frame is drawn, not a frame later: PC check, 1 Jan, saw it
	# jump down 0.1 s in)
	_panel.reset_size()
	_clear_of_gauge()
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.8, 0.8)
	create_tween().tween_property(_panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_t = HOLD
	if OS.get_cmdline_user_args().has("--autotest"):
		await get_tree().process_frame
		print("[autotest]   stakes card at x %d..%d of %d" % [int(_panel.global_position.x), int(_panel.global_position.x + _panel.size.x), int(size.x)])

## Below the pump gauge pop-up while that's still up, not under it (cloud take of rl_spike and
## tut_spike, 31 Dec: the gauge sat on the card's middle for its first second)
func _clear_of_gauge() -> void:
	var y := 170.0
	var gp = game.close_ups.gauge_pop if game.get("close_ups") != null else null
	if gp != null and is_instance_valid(gp) and gp.is_visible_in_tree():
		var g: Rect2 = gp.get_global_rect()
		var r := _panel.get_global_rect()
		if g.intersects(Rect2(r.position.x, 170.0 + global_position.y, r.size.x, r.size.y)):
			y = g.end.y - global_position.y + 12.0
	y = maxf(y, _panel.offset_top)   # (only down, once per card: it doesn't jump back up when the gauge goes)
	if absf(_panel.offset_top - y) > 0.5:
		UI.place(_panel, Vector2(0.5, 0.0), Vector2(0, y))

