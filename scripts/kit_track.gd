## The kit strip's new parts (John's picks, 11 Dec 2026), drawn onto assembly_hud.gd's canvas in its
## 900-high space:
##   - the STEP TRACKER (pick A, "the stages climb the mast"): a set-up, climb or repair day's stages
##     stand as rungs down the left of the mast, and the stage on now opens a card at its rung with
##     the step, the passes or the stroke loop inside it, the count and who's on it, joined by a line
##     to the spot on the kit being worked. Each state is a SHAPE as well as a colour: an empty ring
##     still to come, a gold diamond now, a solid disc with a tick done, a red triangle stopped.
##   - Spire's COLUMN, drawn as the kit picked on the tower card: the Putzmeister RS 850's square
##     column on its red push-out legs and wedges, or the Schwing's octagonal mast in its floor frames.
##   - the BOOM PLATE (pick R1): the boom's model, how far its tip is out and its full reach, on the
##     boom across the top.
## Its readings come from step_tracker.gd (st["track"]) and main.assembly_state() (st["gear"],
## st["boom"]).
extends RefCounted

const UI := preload("res://scripts/ui.gd")

const INK := Color("141a26")
const GOLD := Color("ffd23f")
const BONE := Color("dfe3ea")
const DIM := Color("aab2bf")
const CARD := Color(0.06, 0.08, 0.12, 0.94)
const LEG := Color("e0352b")
const CARD_W := 480.0
const ROW := 36.0
const TOP_Y := 146.0
const PLATE_W := 250.0

# ------------------------------------------------------------------ the tracker

## Draws the tracker if one's on; returns whether it did (and sets h.fault_rect to its area, for
## the close-ups to keep clear of).
static func draw_track(h) -> bool:
	var d: Dictionary = h.st.get("track", {})
	if d.is_empty():
		return false
	var names: Array = d["stages"]
	var cur: int = d["cur"]
	var xr: float = h._riser_x() - 46.0     # the rungs' right edge: the shapes sit here
	var card := _card_size(h, d)
	var rows := names.size() - 1
	var row := ROW if TOP_Y + rows * ROW + card.y < 690.0 else maxf(26.0, (690.0 - TOP_Y - card.y) / maxf(1.0, rows))
	var y := TOP_Y
	var card_rect := Rect2()
	var area := Rect2(xr - CARD_W, TOP_Y - 20.0, CARD_W + 20.0, 0.0)
	for i in names.size():
		if i == cur:
			card_rect = Rect2(xr + 18.0 - CARD_W, y - 18.0, CARD_W, card.y)
			y += card.y + 6.0
			continue
		_rung(h, String(names[i]), xr, y, i < cur, row)
		y += row
	area.size.y = y - area.position.y
	_draw_card(h, d, card_rect)
	var k: float = h.size.y / 900.0
	h.fault_rect = Rect2(area.position * k, area.size * k)
	return true

static func _rung(h, name: String, xr: float, y: float, done: bool, row: float) -> void:
	var fs := 24 if row >= 34.0 else 20
	var c := Vector2(xr, y)
	if done:
		h._disc(c, 11.0, BONE, INK, 2.0)
		_tick(h, c, 6.0, INK)
	else:
		h._c.draw_circle(c, 13.0, Color(INK, 0.8), true, -1.0, true)
		h._c.draw_arc(c, 10.0, 0.0, TAU, 28, Color.WHITE, 3.0, true)
	var room: float = CARD_W - 60.0
	name = h._clip(name, fs, room)
	h._text(Vector2(xr - 22.0 - h._tw(name, fs), y + fs * 0.36), name, fs, DIM if done else Color.WHITE, 8)

static func _tick(h, c: Vector2, s: float, col: Color) -> void:
	h._c.draw_polyline(PackedVector2Array([c + Vector2(-s, 0.0), c + Vector2(-s * 0.3, s * 0.7), c + Vector2(s, -s * 0.8)]), col, 3.0, true)

static func _diamond(h, c: Vector2, r: float, col: Color) -> void:
	h._poly(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col, INK, 2.0)

static func _triangle(h, c: Vector2, r: float) -> void:
	h._poly(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, r * 0.8), c + Vector2(-r, r * 0.8)]), UI.ALARM, Color.WHITE, 2.0)
	h._c.draw_line(c + Vector2(0, -r * 0.35), c + Vector2(0, r * 0.25), Color.WHITE, 3.0)
	h._c.draw_circle(c + Vector2(0, r * 0.52), 2.0, Color.WHITE, true, -1.0, true)

## How big the card is: the chart beside the words makes it taller.
static func _card_size(h, d: Dictionary) -> Vector2:
	var hh := 16.0 + 32.0 + 44.0 + 38.0 + 14.0
	if not (d["subs"] as Array).is_empty():
		hh += 38.0
	if not (d["bolts"] as Array).is_empty():
		hh = maxf(hh, 16.0 + 32.0 + 150.0 + 14.0)
	return Vector2(CARD_W, hh)

static func _draw_card(h, d: Dictionary, r: Rect2) -> void:
	var alarm: bool = d.get("alarm", false)
	var mine: bool = int(d.get("p", 0)) > 0
	var a: float = h._pulse(1.2)
	# The line to the spot on the kit being worked
	var tx: Vector2 = h._tower_x()
	var spot := Vector2((tx.x + tx.y) * 0.5, h._tower_y(float(d.get("at", 1.0))))
	var from := Vector2(r.end.x, r.position.y + 32.0)
	var path := PackedVector2Array([from, Vector2(from.x + 14.0, from.y), Vector2(spot.x - 26.0, spot.y), spot])
	h._c.draw_polyline(path, Color.WHITE, 7.0, true)
	h._c.draw_polyline(path, UI.ALARM if alarm else GOLD, 3.5, true)
	h._c.draw_arc(spot, 14.0 + 3.0 * a, 0.0, TAU, 32, Color.WHITE, 6.0, true)
	h._c.draw_arc(spot, 14.0 + 3.0 * a, 0.0, TAU, 32, UI.ALARM if alarm else GOLD, 3.0, true)
	h._box(r, CARD, 14.0, UI.ALARM if alarm else GOLD, 4.0)
	if mine:
		var tag := "YOUR JOB"
		var tr := Rect2(r.position.x + 16.0, r.position.y - 26.0, h._tw(tag, 22) + 24.0, 30.0)
		h._box(tr, GOLD, 8.0, Color.WHITE, 2.0)
		h._text(Vector2(tr.position.x + 12.0, tr.position.y + 23.0), tag, 22, INK)
	var x := r.position.x + 18.0
	var right := r.end.x - 18.0
	var y := r.position.y + 16.0
	# Header: the now shape, the stage (with its section), and the count
	var hc := Vector2(x + 11.0, y + 13.0)
	if alarm:
		_triangle(h, hc, 12.0)
	else:
		_diamond(h, hc, 12.0 + 1.5 * a, GOLD)
	var count: String = d.get("count", "")
	var cw: float = h._tw(count, 34) if count != "" else 0.0
	var head: String = d.get("head", "")
	var hfs: int = h._fit(head, 24, right - x - 32.0 - cw - 12.0, 18)
	h._text(Vector2(x + 32.0, y + 22.0), h._clip(head, hfs, right - x - 32.0 - cw - 12.0), hfs, UI.ALARM if alarm else GOLD)
	var bolts: Array = d.get("bolts", [])
	var chart_w := 150.0 if not bolts.is_empty() else 0.0
	if count != "":
		h._text(Vector2(right - cw, y + 26.0), count, 34, Color.WHITE)
	y += 32.0
	# The step on now, big
	var room := right - x - chart_w
	var now: String = d.get("now", "")
	var nfs: int = h._fit(now, 36, room, 24)
	h._text(Vector2(x, y + 34.0), h._clip(now, nfs, room), nfs, Color.WHITE)
	y += 44.0
	# The steps inside this stage: passes, or the jacking stroke's loop
	var subs: Array = d.get("subs", [])
	if not subs.is_empty():
		var sx := x
		var si: int = d.get("sub_i", -1)
		for i in subs.size():
			var t: String = subs[i]
			var fs := 20
			var w: float = h._tw(t, fs) + (40.0 if i < si else 20.0)
			if sx + w > x + room:
				break
			var pr := Rect2(sx, y + 4.0, w, 30.0)
			if i == si:
				h._box(pr, GOLD, 7.0, INK, 0.0)
				h._text(Vector2(sx + 10.0, y + 26.0), t, fs, INK)
			elif i < si:
				h._box(pr, Color("2a3140"), 7.0, INK, 0.0)
				_tick(h, Vector2(sx + 14.0, y + 19.0), 5.0, DIM)
				h._text(Vector2(sx + 28.0, y + 26.0), t, fs, DIM)
			else:
				h._box(pr, Color(0, 0, 0, 0), 7.0, Color("6b7486"), 2.0)
				h._text(Vector2(sx + 10.0, y + 26.0), t, fs, BONE)
			sx += w + 6.0
		y += 38.0
	# Who's on it: a hard hat and their name
	var who: String = d.get("who", "")
	if who != "":
		var hat := Vector2(x + 14.0, y + 22.0)
		var col: Color = UI.P_COLORS[(int(d["p"]) - 1) % UI.P_COLORS.size()] if mine else Color("8d97a6")
		h._c.draw_circle(hat, 12.0, col, true, -1.0, true)
		h._c.draw_rect(Rect2(hat.x - 16.0, hat.y, 32.0, 5.0), col)
		h._c.draw_rect(Rect2(hat.x - 16.0, hat.y + 5.0, 32.0, 9.0), CARD)
		var wfs: int = h._fit(who, 24, room - 40.0, 18)
		h._text(Vector2(x + 38.0, y + 28.0), h._clip(who, wfs, room - 40.0), wfs, Color.WHITE)
	if not bolts.is_empty():
		_chart(h, d, Vector2(r.end.x - 18.0 - 66.0, r.position.y + 48.0 + 74.0))

## The joint from above, small: each bolt's state as a shape (as bolt_chart.gd draws it big).
static func _chart(h, d: Dictionary, c: Vector2) -> void:
	var half := 52.0
	var bolts: Array = d["bolts"]
	if d.get("octagon", false):
		# (the Schwing's octagonal flange, flats square to the screen: its bolts pair up at the corners)
		var oct := PackedVector2Array()
		for i in 9:
			var a := PI / 8.0 + i * PI / 4.0
			oct.append(c + Vector2(cos(a), sin(a)) * half / cos(PI / 8.0) * 0.82)
		h._c.draw_polyline(oct, Color(1, 1, 1, 0.45), 3.0, true)
	else:
		h._c.draw_rect(Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0), Color(1, 1, 1, 0.45), false, 3.0)
	var xy: Array = d.get("bolt_xy", [])
	var walk: Array = d.get("walk", [])
	var mine: Array = d.get("mine_bolts", [])
	for b in bolts.size():
		if b >= xy.size():
			break
		var at: Vector2 = c + (xy[b] as Vector2) * half
		var s: int = int(bolts[b])
		var r := 6.0 if bolts.size() > 8 else 10.0
		if mine.has(b):
			# (a person's own bolts, when two share the joint: a gold ring round each, as well as its state)
			h._c.draw_arc(at, r + 5.0, 0.0, TAU, 24, GOLD, 3.0, true)
		if walk.has(b) and s < 3:
			h._c.draw_arc(at, r + 4.0, 0.0, TAU, 24, UI.ALARM, 4.0, true)
			h._text(at + Vector2(-4.0, 8.0), "!", 22, UI.ALARM)
			continue
		match s:
			0:
				h._c.draw_arc(at, r, 0.0, TAU, 20, Color(1, 1, 1, 0.6), 2.5, true)
			1:
				h._c.draw_arc(at, r, 0.0, TAU, 20, Color.WHITE, 2.5, true)
				h._c.draw_circle(at, 4.0, Color.WHITE, true, -1.0, true)
			2:
				h._c.draw_circle(at, r, Color.WHITE, true, -1.0, true)
			_:
				h._c.draw_circle(at, r, GOLD, true, -1.0, true)
				h._c.draw_line(at + Vector2(-r - 2.0, r + 2.0), at + Vector2(r + 2.0, -r - 2.0), INK, 3.5, true)

# ------------------------------------------------------------------ Spire's column, per kit

## Spire's column down through the top floors, in front of the scaffold stairs: the RS 850's square
## column on its red legs and wedges, or the Schwing's octagonal mast in its floor frames.
static func draw_column(h) -> void:
	var gear: String = h.st.get("gear", "")
	if gear != "rs850" and gear != "schwing":
		return
	var floors: Array = h.st.get("floors", [])
	if floors.size() < 2:
		return
	var sorted := floors.duplicate()
	sorted.sort()
	var tx: Vector2 = h._tower_x()
	var cx := (tx.x + tx.y) * 0.5
	var top: float = h.TOP - 8.0
	var held := sorted.slice(maxi(0, sorted.size() - 3), sorted.size())   # the column spans the top floors
	var bottom: float = h._tower_y(float(sorted[maxi(0, sorted.size() - 4)]))
	if bottom - top < 30.0:
		return   # (the set-up day: the column's still lying on the roof, above the deck being drawn)
	var schwing := gear == "schwing"
	var hw := 11.0 if schwing else 8.0
	h._box(Rect2(cx - hw, top, hw * 2.0, bottom - top), Color("eef0ee") if schwing else BONE, 2.0, INK, 3.0)
	if schwing:
		# (two of the octagon's faces catching the light, so it reads round, not square)
		for fx in [-4.0, 4.0]:
			h._c.draw_line(Vector2(cx + fx, top + 3.0), Vector2(cx + fx, bottom - 3.0), Color("9aa3b2"), 2.0)
	for f in held:
		if float(f) > 1.0:
			continue
		var y: float = h._tower_y(float(f))
		if schwing:
			# The floor frame round the opening, wedged at both sides
			h._box(Rect2(cx - 26.0, y - 5.0, 52.0, 10.0), Color("3a4252"), 2.0, INK, 2.0)
			for s in [-1.0, 1.0]:
				h._poly(PackedVector2Array([Vector2(cx + s * hw, y - 5.0), Vector2(cx + s * (hw + 7.0), y - 5.0), Vector2(cx + s * hw, y - 14.0)]), GOLD, INK, 1.5)
		else:
			# The red push-out legs on their pads, a wedge over each
			for s in [-1.0, 1.0]:
				h._box(Rect2(cx + (hw if s > 0 else -hw - 18.0), y - 9.0, 18.0, 6.0), LEG, 1.0, INK, 1.5)
				h._poly(PackedVector2Array([Vector2(cx + s * hw, y - 9.0), Vector2(cx + s * (hw + 6.0), y - 9.0), Vector2(cx + s * hw, y - 16.0)]), GOLD, INK, 1.5)

# ------------------------------------------------------------------ the boom plate (R1)

## The boom's model, its tip's reach out and its full reach, as a plate at the inner end of the
## boom (`x1`: the arm's end). Returns the room it takes, for the words on the boom to keep off.
static func draw_plate(h, x1: float) -> float:
	var b: Dictionary = h.st.get("boom", {})
	if b.is_empty():
		return 0.0
	var r := Rect2(x1 - 24.0 - PLATE_W, h.ARM_Y + 4.0, PLATE_W, 46.0)
	h._box(r, INK, 7.0, INK, 0.0)
	var model: String = b.get("model", "")
	var full: float = b.get("reach", 0.0)
	var out: float = clampf(b.get("out", 0.0), 0.0, full)
	var nums := "%.1f / %.0f m" % [out, full]
	var nfs := 22
	var nw: float = h._tw(nums, nfs)
	var mfs: int = h._fit(model, 22, PLATE_W - 30.0 - nw, 16)
	h._text(Vector2(r.position.x + 10.0, r.position.y + 25.0), h._clip(model, mfs, PLATE_W - 30.0 - nw), mfs, Color.WHITE)
	h._text(Vector2(r.end.x - 10.0 - nw, r.position.y + 25.0), nums, nfs, GOLD)
	var bar := Rect2(r.position.x + 10.0, r.position.y + 33.0, PLATE_W - 20.0, 7.0)
	h._c.draw_rect(bar, Color("3a4252"))
	if full > 0.0:
		h._c.draw_rect(Rect2(bar.position, Vector2(bar.size.x * out / full, bar.size.y)), Color.WHITE)
	return PLATE_W + 24.0
