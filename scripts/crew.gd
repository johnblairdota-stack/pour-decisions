## The crew: one chibi per job. Each person takes a job, and bots work every
## job nobody has taken, through the same buttons a person presses. Bots go
## for the work flagged with a hand sign, and run when it turns red.
##
## Climb days use the same crew: the boom operator is the dogman, the pump
## operator rigs and pins the tower, the truck hand slings the sections and
## sends the pins up, and the poker hand holds the tag line.
extends Node

const PlayerScript := preload("res://scripts/player.gd")
const Roster := preload("res://scripts/roster.gd")
const CHARACTERS := Roster.CHARACTERS
const DEFAULT_CHAR := Roster.DEFAULT_CHAR

const ROLES := ["boom", "line", "pump", "poker", "screed", "hose"]
const JOIN_ORDER := ["boom", "hose", "poker", "line", "pump", "screed"]
const UI := preload("res://scripts/ui.gd")
const Trades := preload("res://scripts/trades.gd")
const ClimbHats := preload("res://scripts/climb_hats.gd")
const F := preload("res://scripts/factory.gd")
## Up to six people, P1-P6, each with their own tag colour (bots do the rest)
const MAX_PEOPLE := 6
const PLAYER_COLORS := UI.P_COLORS
const INFO := {
	"boom": {"name": "Boom op", "trade": "Pumpy", "hat": Color("ff7a1a"), "climb": "dogman",
		"text": "Steer the placing boom from the radio remote and pump the concrete where it's needed, bay by bay. Keep an eye on the hopper.\n\nClimb days: dogman, radioing the crane in."},
	"line": {"name": "Gate hand", "trade": "Concreter", "hat": Color("7cd992"), "climb": "slinger",
		"text": "Run the truck bay. Wave trucks in and spot them back onto the hopper, check each docket against the order, slump-test the loads that are due one, then use it, add the water held back, or send it back. Keep the changeovers tight for a streak.\n\nClimb days: sling the next section and send the pins up."},
	"pump": {"name": "Pump op", "trade": "Pumpy", "hat": Color("ff7a1a"), "climb": "rigger",
		"text": "Watch the pressure gauge. The moment it spikes, kill the pump (A): the faster you react, the more it's worth. A spike is often the line going (a clamp letting go, a plug forming): kill it, then grab the parts, climb up, fix it and restart the pump. You run the washout valve too.\n\nClimb days: rigger, pinning the new sections."},
	"poker": {"name": "Poker hand", "trade": "Concreter", "hat": Color("7cd992"), "climb": "tag line",
		"text": "Vibrate the concrete as it lands: plunge, feel it shudder, lift out when the bubbles stop, move on. Tow your drive unit along.\n\nClimb days: the tag line."},
	"hose": {"name": "Line hand", "trade": "Pumpy", "hat": Color("ff7a1a"), "climb": "",
		"text": "Runs the pour: you decide where it lands and when it flows, and the boom follows you. On the end of the rubber hose: walk it where the concrete's wanted, right into the corners the boom can't quite reach, and call the pump on and off. On the radio for the start-up: the dragon's breathing, slurry out, concrete's on."},
	"screed": {"name": "Screeder", "trade": "Concreter", "hat": Color("7cd992"), "climb": "",
		"text": "Follow the pokers with the screed board. Saw it side to side to strike the slab flat, rolling the surplus into the low spots, before it goes off.\n\nInspections: fix the defects."},
}

var game
var crew := {}                 # role -> chibi

## Characters nobody's playing yet (people or bots), in roster order.
func free_chars(except = null) -> Array:
	var used := {}
	for role in crew:
		if crew[role] != except:
			used[crew[role].char_id] = true
	var out: Array = []
	for c in CHARACTERS:
		if not used.has(c["id"]):
			out.append(c["id"])
	return out

func build(owner_game) -> void:
	game = owner_game
	for role in ROLES:
		var p := PlayerScript.new()
		game.add_child(p)
		p.setup(0, INFO[role]["hat"])
		p.role = role
		F.kit(p.model, role)
		crew[role] = p
		var d := bot_identity()
		d["char"] = DEFAULT_CHAR[role]
		p.set_driver(d)
		game.players.append(p)
	place_start()

func place_start() -> void:
	var wy: float = game.work_y
	for role in ROLES:
		var p = crew[role]
		match role:
			"boom": p.position = Vector3(5.0, wy, -2.5)
			"poker": p.position = Vector3(2.0, wy, 3.2)
			"screed": p.position = Vector3(-4.0, wy, 3.2)
			"hose": p.position = Vector3(3.0, wy, -1.0)
			"line":
				p.zone = "ground"
				p.position = game.GROUND_STATIONS["bay"]["pos"] + game.LineScript.rot(game.LineScript.BAY_WAIT)
			"pump":
				p.zone = "ground"
				p.position = game.GROUND_STATIONS["panel"]["pos"] + game.LineScript.rot(game.LineScript.PANEL_WAIT)
		if game.spire and role in ["boom", "poker", "screed", "hose"]:
			# (Spire: on pour A's deck, inside its Ann St edge)
			var sx: float = {"boom": 8.85, "poker": 3.0, "screed": -4.0, "hose": 6.0}[role]
			var inn: float = {"boom": game.WALK_MID, "poker": -2.0, "screed": -2.0, "hose": -3.0}[role]
			p.position = Vector3(sx, wy, game.SpireSite.front_z(sx) + inn)

## The people and their jobs, kept over a reload to the other site (the tower pick): role -> identity.
static var carry := {}

func save_carry() -> void:
	carry = {}
	for role in ROLES:
		var p = crew[role]
		if not p.bot:
			carry[role] = {"index": p.index, "prefix": p.prefix, "color": p.tag_color, "ai": p.ai, "bot": false,
				"remote_id": p.remote_id, "touched": p.touched, "char": p.char_id}

## After a reload: everyone back on the jobs they picked (bots on the rest). True if there was any.
func restore_carry() -> bool:
	if carry.is_empty():
		return false
	for role in ROLES:
		if not carry.has(role) and not crew[role].bot:
			crew[role].set_driver(bot_identity())
	for role in carry:
		crew[role].set_driver(carry[role])
	carry = {}
	return true

## A bot driver. `keep` is the character it takes over as (a person leaving a
## job leaves their character with them, so the bot picks up a free one).
func bot_identity(keep := "") -> Dictionary:
	var ch := keep
	if ch == "":
		var free := free_chars()
		ch = free[0] if not free.is_empty() else CHARACTERS[0]["id"]
	return {"index": 0, "prefix": "p0_", "color": Color.WHITE, "ai": true, "bot": true, "remote_id": -1, "touched": false, "char": ch}

static func human_identity(i: int, remote: bool, ch := "") -> Dictionary:
	return {"index": i, "prefix": "p%d_" % i, "color": PLAYER_COLORS[i - 1], "ai": remote, "bot": false, "remote_id": 1 if remote else -1, "touched": false, "char": ch}

## Person `i` steps to the next character along (dir +1/-1). If a bot is
## playing that character, the bot takes the person's old one.
func cycle_char(i: int, dir: int) -> void:
	var p = human(i)
	if p == null:
		return
	var ids: Array = []
	for c in CHARACTERS:
		ids.append(c["id"])
	var at := ids.find(p.char_id)
	for k in range(1, ids.size()):
		var want: String = ids[(at + dir * k + ids.size() * 2) % ids.size()]
		var holder = null
		for role in ROLES:
			if crew[role].char_id == want:
				holder = crew[role]
		if holder != null and not holder.bot:
			continue   # another person's playing them
		if holder != null:
			holder.set_char(p.char_id)
		p.set_char(want)
		return

func humans() -> Array:
	var out: Array = []
	for role in ROLES:
		if not crew[role].bot:
			out.append(crew[role])
	out.sort_custom(func(a, b): return a.index < b.index)
	return out

func human(i: int):
	for role in ROLES:
		var p = crew[role]
		if not p.bot and p.index == i:
			return p
	return null

func is_bot(role: String) -> bool:
	return crew[role].bot

## Everyone working `trade` today (trades.gd id), people and bots, in pick order.
func in_trade(trade: String) -> Array:
	var out: Array = []
	for role in Trades.roles(trade):
		if crew.has(role):
			out.append(crew[role])
	return out

## The people (not bots) working `trade` today.
func humans_in(trade: String) -> Array:
	return in_trade(trade).filter(func(p): return not p.bot)

## The first seat in `trade` a bot's sitting in ("" when the trade's full of
## people): where a person picking that trade starts.
func free_seat(trade: String) -> String:
	for p in in_trade(trade):
		if p.bot:
			return p.role
	return ""

## Moves person `i` onto the chibi doing `role` (if no other person has it).
## Their old chibi goes back to a bot.
func assign(i: int, role: String) -> bool:
	if bot_only(role):
		return false
	var to = crew[role]
	if not to.bot:
		return to.index == i
	var from = human(i)
	var ident: Dictionary = from.driver() if from != null else {}
	if from == null:
		return false
	# The person keeps their character; the bot they swap with moves over
	var bot_char: String = to.char_id
	from.set_driver(bot_identity(bot_char))
	to.set_driver(ident)
	if game.phones:
		game.phones.retarget(from, to)
	return true

## Whether `role` is a bot's seat today (trades.gd CLIMB_BOT): the boom op on Spire's climb, install
## and erection days, from the crews' change-over page on. Nobody can swap onto it.
func bot_only(role: String) -> bool:
	var kind := String(ClimbHats.on)
	var co = game.get("_changeover") if game != null else null
	if co != null and is_instance_valid(co):
		kind = String(co.kind)
	return Trades.bot_seat(role, kind)

## A new person: they get the most useful job nobody's doing.
func join(remote: bool, want_index := -1):
	var free := ""
	for role in JOIN_ORDER:
		if crew[role].bot and not bot_only(role):
			free = role
			break
	if free == "":
		return null
	var idx := want_index
	if idx < 0:
		# (the lowest free number, so phones count up P2, P3, P4... in order)
		for i in range(2, MAX_PEOPLE + 1):
			if human(i) == null:
				idx = i
				break
	if idx < 0 or human(idx) != null:
		return null
	crew[free].set_driver(human_identity(idx, remote, crew[free].char_id))
	return crew[free]

## Person `i` steps to the next job along (dir +1/-1) that nobody else has.
func cycle(i: int, dir: int) -> void:
	var p = human(i)
	if p == null:
		return
	# (in trade order, as the hat rack shows them)
	var order: Array = UI.PICK_ORDER
	var at := order.find(p.role)
	for k in range(1, order.size()):
		var role: String = order[(at + dir * k + order.size() * 2) % order.size()]
		if crew[role].bot:
			assign(i, role)
			return
