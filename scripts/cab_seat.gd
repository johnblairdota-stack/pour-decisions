## The tower crane's cab as a seat a person can take on a climb day. Two days
## have one: Spire's column climb (mast_climb.gd keeps it) and Riverlight's
## lattice climb (lattice_cab.gd, under climb.gd). Everything that offers the
## seat (the phone's swap list, the change-over page, Smoko's swap page) or
## asks who's in it (the camera, the leading hand) comes through here, so it
## doesn't care which day it is.
##
## A host has: cab (the person, or null), take_cab(p), leave_cab(),
## signal_fx (cab_signal.gd: the dogger's call as an arrow), active.
extends RefCounted

## The day's cab host for a climb `kind` ("spire", "lattice"), running or not. Null if that day has none.
static func host_for(game, kind: String):
	if kind == "spire" and game.get("mast") != null and game.mast.has_method("take_cab"):
		return game.mast
	if kind == "lattice" and game.get("climb") != null and game.climb.get("cab_seat") != null:
		return game.climb.cab_seat
	return null

## The host of the climb that's running now, or null.
static func host(game):
	if game.phase == "mastclimb" and game.get("mast") != null and game.mast.has_method("take_cab") and bool(game.mast.active):
		return game.mast
	if game.phase == "climb" and game.get("climb") != null and game.climb.get("cab_seat") != null and bool(game.climb.active):
		return game.climb.cab_seat
	return null

## Who's in the cab now, or null.
static func holder(game):
	var h = host(game)
	var p = h.cab if h != null else null
	return p if p != null and is_instance_valid(p) else null

## Smoko's job ticket for the person in the cab (their own pour job's a bot's while they're up there).
static func ticket(p, width: float) -> PanelContainer:
	var UI = load("res://scripts/ui.gd")
	var Trades = load("res://scripts/trades.gd")
	var col: Color = Trades.COL["crane"]
	var ink := Color("1d1a14")
	var card: PanelContainer = UI.panel(UI.PAPER, 10, col.darkened(0.15), 0, Vector4(14, 10, 14, 12))
	UI.style(card).border_width_top = 6
	UI.style(card).border_color = col
	card.custom_minimum_size = Vector2(width, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	card.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	v.add_child(top)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", -2)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(names)
	names.add_child(UI.head(String(Trades.trade_name("crane")).to_upper(), 15, Color("6b6252")))
	names.add_child(UI.head("CAB", 24, ink))
	top.add_child(UI.ptag(p.index, 16))
	top.add_child(UI.head(p.char_name, 16, Color("6b6252")))
	for line in ["Drive the tower crane on the doggers' radio calls. It only moves while you hold what they call.",
			"STICK  push toward the call's arrow: slew left / right, trolley out / in",
			"X  hold: hoist        A  hold: lower",
			"ALL STOP means let go, now. The crane goes where you send it."]:
		var l: Label = UI.label(line, 16, ink, 0)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(width - 28, 0)
		v.add_child(l)
	return card
