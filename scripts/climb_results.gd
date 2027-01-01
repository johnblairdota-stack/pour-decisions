## A climb day's results card (blind climb-day critique, 29 Nov: "the days end with no payoff or
## results card; the Spire climb goes straight into a dense pour briefing"). When a climb,
## install or erection day ends, a card comes up for a few seconds before the pour's briefing:
## how long the day took, and for each person playing, their seat, what they earned on the day,
## how long a crewmate had to cover them, and any time they walked under a load.
##
## climb.gd owns it and calls update() every frame; it watches the phase come and go.
extends RefCounted

const ClimbHats := preload("res://scripts/climb_hats.gd")
const UI := preload("res://scripts/ui.gd")
const Trades := preload("res://scripts/trades.gd")
const CabSeat := preload("res://scripts/cab_seat.gd")

const CARD_T := 9.0          # s the card stays up
const DAY_PHASES := ["climb", "mastclimb"]

var game
var _on := false
var _t := 0.0
var _kind := ""
var _cash0 := {}             # "P1" -> by_person at the start
var _role0 := {}             # role -> by_role at the start (bots too: the test log's seat-by-seat pay)
var _cover := {}             # "P1" -> s the leading hand covered them today (by person: the hats
                             # come off before the card, so the seat they were covered on is gone by then)
var _seat := {}              # "P1" -> the seat they had, read while the hats were on
var under := {}              # "P1" -> times walked under a load (drop_zone.gd)

func setup(owner_game) -> void:
	game = owner_game

func update(delta: float) -> void:
	var day: bool = String(game.phase) in DAY_PHASES
	if day and not _on:
		_begin()
	elif day:
		_t += delta
		if ClimbHats.on != "":
			_kind = ClimbHats.on
			var cab_p = CabSeat.holder(game)
			for p in game.crew.humans():
				_seat["P%d" % p.index] = "Crane op" if p == cab_p else ClimbHats.job_name(p.role)
		for p in game.crew.humans():
			if p.get("covering"):
				_cover["P%d" % p.index] = float(_cover.get("P%d" % p.index, 0.0)) + delta
	elif _on:
		_end()

func _begin() -> void:
	_on = true
	_t = 0.0
	_kind = ""
	_seat = {}
	under = {}
	_cash0 = game.score.by_person.duplicate()
	_role0 = game.score.by_role.duplicate()
	_cover = {}

## Someone's walked under a load (drop_zone.gd).
func walked_under(p) -> void:
	var key := "P%d" % p.index
	under[key] = int(under.get(key, 0)) + 1

func _end() -> void:
	_on = false
	var people: Array = game.crew.humans()
	if game.autotest and _t >= 5.0:
		# (every seat's pay for the day, bot or person: how even the climb day's work is)
		var seats: Array = []
		for role in game.crew.crew:
			var got := int(game.score.by_role.get(role, 0)) - int(_role0.get(role, 0))
			seats.append("%s $%d" % [Trades.climb_seat(role, _kind) if _kind != "" else String(role), got])
		print("[autotest]   climb seat pay: %s" % " / ".join(seats))
	if people.is_empty() or _t < 5.0:
		return   # (an all-bot crew, or a day that never really ran: nothing to show)
	var head := "%s DONE · %d:%02d" % [_day_name(), int(_t) / 60, int(_t) % 60]
	var lines: Array = []
	for p in people:
		var key := "P%d" % p.index
		var cash := int(game.score.by_person.get(key, 0)) - int(_cash0.get(key, 0))
		var cov := int(round(float(_cover.get(key, 0.0))))
		var bits: Array = ["%s %s · %s" % [key, String(p.char_name).to_upper(), String(_seat.get(key, UI.ROLE_NAME.get(p.role, p.role))).to_upper()],
			("+$%d" % cash) if cash >= 0 else ("-$%d" % -cash)]
		bits.append("covered %ds" % cov if cov > 0 else "no cover needed")
		var u := int(under.get(key, 0))
		if u > 0:
			bits.append("under a load %dx" % u)
		lines.append("   ".join(bits))
	if game.autotest:
		print("[autotest]   climb results: %s | %s" % [head, " / ".join(lines)])
	game.hud.job_intro(head, "\n".join(lines), UI.GOLD, CARD_T, false, true)

func _day_name() -> String:
	match _kind:
		"lattice", "spire": return "CLIMB DAY"
		"pen": return "INSTALL DAY"
		"erect": return "ERECTION DAY"
	return "CRANE DAY"
