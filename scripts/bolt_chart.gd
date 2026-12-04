## The 8-bolt chart on the TV while a tower section's being bolted on
## (mast_bolts.gd): the joint seen from above, two bolts at each corner leg,
## and each bolt's state drawn as a SHAPE as well as a colour, so it reads
## from the couch and without colour:
##   empty ring           no bolt yet
##   ring with a dot      in, nut nipped up (pass 1)
##   solid disc           torqued (pass 2)
##   disc with a stripe   paint-marked (pass 3)
##   big ring and "!"     the walk-round found it with no paint mark
## The pass on now is written across the top, and the whole chart turns into
## SECTION SECURED once all eight are marked.
extends Control

const UI := preload("res://scripts/ui.gd")

const W := 300.0
const H := 350.0

var bolts                 # mast_bolts.gd
var _t := 0.0
var _flash := 0.0

func _init(owner_bolts) -> void:
	bolts = owner_bolts
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(W, H)
	size = Vector2(W, H)
	# (down the left side, clear of the lift gauge and the wind on the right)
	anchor_left = 0.0
	anchor_right = 0.0
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = 18.0
	offset_right = 18.0 + W
	offset_top = -H * 0.5
	offset_bottom = H * 0.5
	visible = false

func secured() -> void:
	_flash = 1.0

func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_flash = maxf(0.0, _flash - delta * 0.8)
	queue_redraw()

func _draw() -> void:
	if bolts == null or bolts.st.size() < bolts.N:
		return
	var done: bool = bolts.secured_t >= 0.0
	var bg := UI.GLASS_SOLID
	if done:
		bg = bg.lerp(UI.DONE, 0.35 + 0.4 * _flash)
	draw_style_box(_box(bg), Rect2(Vector2.ZERO, size))
	var head := UI.font("head")
	var body := UI.font("body")
	# What's on now, in big letters
	var title: String = "SECTION SECURED" if done else ("WALK-ROUND" if not bolts.walk.is_empty() else "PASS %d OF 3" % mini(bolts.pass_n, 3))
	var sub: String = "8 of 8 torqued and marked" if done else bolts.pass_word()
	var sub_col := UI.BONE
	if not done and not bolts.walk.is_empty():
		# (which bolts, in big red: the chart rings them below too)
		var names := []
		for wb in bolts.walk:
			names.append(str(int(wb) + 1))
		sub = "NO MARK: bolt " + " & ".join(names)
		sub_col = UI.ALARM
	draw_string(head, Vector2(14, 42), title, HORIZONTAL_ALIGNMENT_CENTER, W - 28, 38, UI.GOLD if not done else UI.WHITE)
	draw_string(head if sub_col == UI.ALARM else body, Vector2(14, 74), sub, HORIZONTAL_ALIGNMENT_CENTER, W - 28, 28 if sub_col == UI.ALARM else 23, sub_col)
	# The joint from above
	var c := Vector2(W * 0.5, 92 + (H - 92) * 0.5 - 6)
	var half := 88.0
	draw_rect(Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0), Color(1, 1, 1, 0.35), false, 3.0)
	for b in bolts.N:
		var at: Vector2 = c + bolts.chart_pos(b) * half
		_bolt(b, at)
	# Who's on which bolt now: a short tick under it in their colour
	for key in bolts.jobs:
		var j: Dictionary = bolts.jobs[key]
		if int(j["b"]) >= 0 and j["who"] != null:
			var at2: Vector2 = c + bolts.chart_pos(int(j["b"])) * half
			var pc: Color = UI.P_COLORS[(int(j["who"].index) - 1 + UI.P_COLORS.size()) % UI.P_COLORS.size()]
			draw_arc(at2, 25.0, 0.0, TAU, 28, pc, 4.0)
	# Bolt numbers, small, so "bolt 5" in the alert can be found here
	for b in bolts.N:
		var at3: Vector2 = c + bolts.chart_pos(b) * half
		var out: Vector2 = bolts.chart_pos(b).normalized() * 34.0
		draw_string(body, at3 + out + Vector2(-6, 7), str(b + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, UI.MUTED)

func _bolt(b: int, at: Vector2) -> void:
	var s: int = bolts.st[b]
	var r := 17.0
	var white := UI.WHITE
	if bolts.walk.has(b) and s < 3:
		# The walk-round's found this one bare: a big ring that throbs, and a "!"
		var k := 0.5 + 0.5 * sin(_t * 8.0)
		draw_arc(at, r + 6.0 + 4.0 * k, 0.0, TAU, 32, UI.ALARM, 5.0)
		draw_string(UI.font("head"), at + Vector2(-6, 11), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, UI.ALARM)
		return
	match s:
		0:
			draw_arc(at, r, 0.0, TAU, 24, Color(1, 1, 1, 0.55), 3.0)
		1:
			draw_arc(at, r, 0.0, TAU, 24, white, 3.0)
			draw_circle(at, 8.0, white)
		2:
			draw_circle(at, r, white)
		_:
			draw_circle(at, r, UI.GOLD)
			# (the paint stripe across it)
			draw_line(at + Vector2(-r - 3, r + 3), at + Vector2(r + 3, -r - 3), UI.INK, 5.0)

func _box(bg: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(14)
	sb.border_color = Color(1, 1, 1, 0.18)
	sb.set_border_width_all(2)
	return sb
