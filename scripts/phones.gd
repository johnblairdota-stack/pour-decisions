## Phones as controllers, the way couch party games on a TV do it.
##
## The game runs a tiny web server on the local network. Each player opens the
## address shown on screen on their phone (same Wi-Fi), and gets a controller
## page: a stick on the left and A / B / X / Y on the right. The page talks to
## the game over a WebSocket. The buttons a player is being asked to press
## pulse on their phone as well as on the TV.
##
##   http://<this computer's address>:8080   the controller page
##   ws://<this computer's address>:8081     controller input
##
## Messages from a phone (text): "hello <token>", "m <x> <y>", "d <A|B|X|Y|MENU>",
## "u <A|B|X|Y>", and for picking jobs "pick <job>", "lock", "unlock",
## "char <1|-1>" (in the lobby) and "swap <job>" (on site, to a job a bot's
## doing), and for signing the top slab "ink <x> <y>" (0..1 across your
## square), "inkup", "inkclr" and "inkok". To a phone: "p <player number> <colour hex>",
## "c <button:verb:hold progress:urgent:gold,...>", "v <ms pattern>", "full",
## and "J <json>" for the rest: {t: state} lobby / site / play / pause,
## {t: roster} who's on each job, {t: state, s: sign, left} signing the slab, {t: card} your job ticket, {t: now} the
## ticket's live step, {t: gauge} the pump gauge (pump operator), {t: nudge}
## how long the game's been waiting on you, {t: toast} a short note.
## The token lets a phone that drops out reconnect to the same chibi.
##
## The room code: four digits kept with this computer's settings, in the QR's
## address (?k=1234) and shown under it. A phone has to send it with its hello
## ("hello <token> <code>"), so only someone who can see the TV gets a seat;
## a phone that types the address in without it gets "code" back and asks.
## The page remembers it, so a home-screen copy keeps working.
extends Node

const Settings := preload("res://scripts/settings.gd")
## (a socket that hasn't said hello by now is dropped)
const HELLO_TIMEOUT := 12.0
## A phone that loaded the page this long ago and never reached the game
## (the controller socket) means something's blocking it: say so on the TV.
const STUCK_AFTER := 8.0

const PerfClock := preload("res://scripts/perf.gd")

const Wallet := preload("res://scripts/wallet.gd")
const CashArt := preload("res://scripts/cash_art.gd")
const Trades := preload("res://scripts/trades.gd")
const MastClimb := preload("res://scripts/mast_climb.gd")
const ClimbPhone := preload("res://scripts/climb_phone.gd")
const CabSeat := preload("res://scripts/cab_seat.gd")
const CabHands := preload("res://scripts/cab_hands.gd")
const ClimbHats := preload("res://scripts/climb_hats.gd")
const UtePreview := preload("res://scripts/ute_preview.gd")
const PhoneTest := preload("res://scripts/phone_test.gd")
## Phones with the wallet shop's turning ute at once (each is a small
## off-screen render)
const MAX_PREVIEWS := 4

const PORTS := [[8080, 8081], [8090, 8091], [8180, 8181], [18080, 18081]]
const VIRTUAL := ["virtualbox", "vmware", "vethernet", "hyper-v", "wsl", "docker", "loopback", "bluetooth", "tailscale", "zerotier", "hamachi", "vpn", "tap-", "tun"]
const MIN_TAP_MS := 90         # a tap counts as held at least this long
const PAGE := preload("res://scripts/controller_page.gd")
const UI := preload("res://scripts/ui.gd")

var game
var http := TCPServer.new()
var ws_server := TCPServer.new()
var _http_conns: Array = []     # [StreamPeerTCP, buffer, age]
var clients: Array = []         # {ws, token, player, last_cues}
var tokens := {}                # token -> player
static var carry := {}          # token -> role, kept over a reload to the other site (the tower pick)

func save_carry() -> void:
	carry = {}
	for tk in tokens:
		var p = tokens[tk]
		if p != null and is_instance_valid(p) and not p.bot:
			carry[tk] = p.role
var address := ""
var addresses: Array = []       # every LAN address, best first
var http_port := 8080
var ws_port := 8081
var running := false
var _cue_t := 0.0
var room_code := ""
var _page_hits := {}            # phone address -> seconds since it loaded the page, till it connects

func start(owner_game) -> void:
	game = owner_game
	# (if something else on the computer has the usual ports, try the next pair)
	for pair in PORTS:
		http = TCPServer.new()
		ws_server = TCPServer.new()
		var e1 := http.listen(pair[0])
		var e2 := ws_server.listen(pair[1])
		if e1 == OK and e2 == OK:
			http_port = pair[0]
			ws_port = pair[1]
			running = true
			break
		http.stop()
		ws_server.stop()
	addresses = _lan_addresses()
	address = addresses[0] if not addresses.is_empty() else ""
	room_code = String(Settings.value("room_code"))
	if room_code.length() != 4 or not room_code.is_valid_int():
		var b := Crypto.new().generate_random_bytes(2)
		room_code = str(1000 + (b[0] * 256 + b[1]) % 9000)
		Settings.put("room_code", room_code)
	if game.autotest:
		print("[phones] listening: %s (running %s, also %s) code %s ws %d" % [url(), running, str(addresses.slice(1)), room_code, ws_port])

func url() -> String:
	return "http://%s:%d" % [address, http_port] if address != "" else ""

## The address the QR carries: the page plus the room code.
func join_url() -> String:
	return url() + "/?k=" + room_code if address != "" else ""

## Why phones can't join, in plain words for the TV ("" when they can).
func problem() -> String:
	if not running:
		return "Phones can't join: another program on this computer is using the game's network ports. Close other games or servers, then restart Pour Decisions."
	if address == "":
		return "Phones can't join: this computer isn't on a network. Connect it to the Wi-Fi (or Ethernet) and restart the game."
	for ip in _page_hits:
		if float(_page_hits[ip]) > STUCK_AFTER:
			return "A phone opened the page but can't reach the game. Allow Godot through the Windows firewall (private networks), then reload the page on the phone."
	return ""

## The other addresses this computer has, for when the first doesn't load.
func other_urls() -> Array:
	var out: Array = []
	for a in addresses.slice(1, 3):
		out.append("http://%s:%d" % [a, http_port])
	return out

## This computer's addresses on the local network, best guess first: the
## Wi-Fi or Ethernet adapter, not a virtual one (VirtualBox, Hyper-V, WSL,
## VPNs), which a phone on the Wi-Fi can't reach.
func _lan_addresses() -> Array:
	var scored: Array = []
	for itf in IP.get_local_interfaces():
		var nm: String = (String(itf.get("friendly", "")) + " " + String(itf.get("name", ""))).to_lower()
		var virtual := false
		for word in VIRTUAL:
			if nm.contains(word):
				virtual = true
		for a in itf.get("addresses", []):
			var ip := String(a)
			if ip.contains(":") or ip.begins_with("127.") or ip.begins_with("169.254."):
				continue
			var score := 0
			if ip.begins_with("192.168."):
				score += 30
			elif ip.begins_with("10."):
				score += 20
			elif ip.begins_with("172."):
				score += 10
			if nm.contains("wi-fi") or nm.contains("wifi") or nm.contains("wlan") or nm.contains("wireless"):
				score += 50
			elif nm.contains("ethernet") or nm.begins_with("eth") or nm.begins_with("en"):
				score += 40
			if virtual:
				score -= 100
			scored.append([score, ip])
	scored.sort_custom(func(x, y): return x[0] > y[0])
	var out: Array = []
	for e in scored:
		if not out.has(e[1]):
			out.append(e[1])
	return out

## (timed for the F4 readout's list of what the frame went on)
func _notification(what: int) -> void:
	# (the playtest log keeps each move till it's over: write out the last ones on the way out)
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		MoveLog.flush()

func _process(delta: float) -> void:
	var _t0 := Time.get_ticks_usec()
	_frame_work(delta)
	PerfClock.took("phones", _t0)

func _frame_work(delta: float) -> void:
	if not running:
		return
	_serve_http(delta)
	_serve_ws(delta)
	_release_taps()
	_send_previews(delta)
	_cue_t -= delta
	if _cue_t <= 0.0:
		_cue_t = 0.1
		for c in clients:
			_send_cues(c)

# ------------------------------------------------------------------ the page

func _serve_http(delta: float) -> void:
	while http.is_connection_available():
		_http_conns.append([http.take_connection(), PackedByteArray(), 0.0])
	for ip in _page_hits:
		_page_hits[ip] = float(_page_hits[ip]) + delta
	for hc in _http_conns:
		var conn: StreamPeerTCP = hc[0]
		hc[2] += delta
		conn.poll()
		if conn.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			hc[2] = 99.0
			continue
		var n := conn.get_available_bytes()
		if n > 0:
			var got: Array = conn.get_data(n)
			if got[0] == OK:
				hc[1].append_array(got[1])
		var text: String = (hc[1] as PackedByteArray).get_string_from_utf8()
		if text.contains("\r\n\r\n"):
			var first := text.get_slice("\r\n", 0)
			var path := first.get_slice(" ", 1)
			var body: PackedByteArray
			var status := "200 OK"
			var ctype := "text/html; charset=utf-8"
			if path == "/" or path.begins_with("/?") or path == "/index.html":
				body = PAGE.html(ws_port).to_utf8_buffer()
				# (watched till that phone's controller connects)
				var from := conn.get_connected_host()
				if from != "" and not _page_hits.has(from):
					_page_hits[from] = 0.0
			elif path == "/manifest.json":
				# Add it to the home screen and it opens like an app: full
				# screen, sideways, no browser bars
				ctype = "application/manifest+json"
				body = PAGE.MANIFEST.to_utf8_buffer()
			elif path == "/icon.png":
				ctype = "image/png"
				body = _icon_png()
			elif path.begins_with("/font/") and FONTS.has(path.substr(6)):
				# The Site Kit's Barlow, the same as the TV's
				ctype = "font/ttf"
				body = _font_bytes(path.substr(6))
			else:
				status = "404 Not Found"
				ctype = "text/plain"
				body = "not found".to_utf8_buffer()
			var cache := "max-age=86400" if ctype == "font/ttf" else "no-store"
			var head := "HTTP/1.1 %s\r\nContent-Type: %s\r\nContent-Length: %d\r\nCache-Control: %s\r\nConnection: close\r\n\r\n" % [status, ctype, body.size(), cache]
			conn.put_data(head.to_utf8_buffer())
			conn.put_data(body)
			hc[2] = 98.0
	for hc in _http_conns:
		if hc[2] > 5.0:
			(hc[0] as StreamPeerTCP).disconnect_from_host()
	_http_conns = _http_conns.filter(func(hc): return hc[2] <= 5.0)

var _icon_cache := PackedByteArray()
const FONTS := {"head.ttf": "res://fonts/BarlowCondensed-ExtraBold.ttf", "body.ttf": "res://fonts/Barlow-SemiBold.ttf"}
var _font_cache := {}

func _font_bytes(name: String) -> PackedByteArray:
	if not _font_cache.has(name):
		_font_cache[name] = FileAccess.get_file_as_bytes(FONTS[name]) if FileAccess.file_exists(FONTS[name]) else PackedByteArray()
	return _font_cache[name]

## The home-screen icon: a yellow hard hat on the night sky, drawn here so
## there's no file to ship.
func _icon_png() -> PackedByteArray:
	if not _icon_cache.is_empty():
		return _icon_cache
	var n := 192
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color("06060a"))
	var c := Vector2(n * 0.5, n * 0.56)
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var dome: bool = p.y < c.y and p.distance_to(c) < n * 0.34
			var brim: bool = absf(p.y - c.y) < n * 0.045 and absf(p.x - c.x) < n * 0.42
			if dome or brim:
				img.set_pixel(x, y, Color("ffc23d"))
			elif absf(p.y - (c.y + n * 0.2)) < n * 0.035 and absf(p.x - c.x) < n * 0.3:
				img.set_pixel(x, y, Color("27c4ac"))
	_icon_cache = img.save_png_to_buffer()
	return _icon_cache

# ------------------------------------------------------------------ controllers

func _serve_ws(delta: float) -> void:
	while ws_server.is_connection_available():
		var ws := WebSocketPeer.new()
		ws.accept_stream(ws_server.take_connection())
		clients.append({"ws": ws, "token": "", "player": null, "last_cues": "", "downs": {}, "ups": {}, "held": {}, "age": 0.0})
	for c in clients:
		var ws: WebSocketPeer = c["ws"]
		ws.poll()
		var state := ws.get_ready_state()
		# (a half-open socket, or one that never says hello, isn't kept)
		c["age"] = float(c.get("age", 0.0)) + delta
		if c["player"] == null and float(c["age"]) > HELLO_TIMEOUT and state != WebSocketPeer.STATE_CLOSED:
			ws.close()
			c["dead"] = true
			continue
		if state == WebSocketPeer.STATE_OPEN:
			while ws.get_available_packet_count() > 0:
				_on_message(c, ws.get_packet().get_string_from_utf8())
		elif state == WebSocketPeer.STATE_CLOSED:
			_release(c)
			c["dead"] = true
	clients = clients.filter(func(c): return not c.get("dead", false))

func _on_message(c: Dictionary, msg: String) -> void:
	if game._dbg:
		print("[phones] %s -> %s" % [msg, c["player"].char_name if c["player"] != null else "-"])
	var parts := msg.split(" ")
	if parts.is_empty():
		return
	# (nothing but a hello counts till the phone's given the room code)
	if parts[0] != "hello" and c["player"] == null:
		return
	match parts[0]:
		"hello":
			var ws: WebSocketPeer = c["ws"]
			if parts.size() < 3 or parts[2] != room_code:
				ws.send_text("code")
				ws.close()
				return
			_page_hits.erase(ws.get_connected_host())
			# (a token the phone didn't make properly gets one made here)
			var token := parts[1]
			if token.length() < 8:
				token = Crypto.new().generate_random_bytes(8).hex_encode()
				ws.send_text("t " + token)
			c["token"] = token
			var p = tokens.get(token)
			if (p == null or not is_instance_valid(p)) and carry.has(token):
				p = game.crew.crew.get(carry[token])
				carry.erase(token)
			if p == null or not is_instance_valid(p):
				p = game.join_phone()
			if p == null:
				ws.send_text("full")
				ws.close()
				return
			# A phone the game's never seen starts on FULL HELP (it might be a
			# guest on a regular's hat); a returning one keeps what it had
			var seen: Array = (Settings.value("phones_seen") as Array).duplicate() if Settings.value("phones_seen") is Array else []
			if not tokens.has(token) and not seen.has(token):
				game.set_learner(p.index, true)
				seen.append(token)
				Settings.put("phones_seen", seen.slice(maxi(0, seen.size() - 60)))
			tokens[token] = p
			c["player"] = p
			p.ai = true
			p.remote_id = 1
			(c["ws"] as WebSocketPeer).send_text("p %d %s" % [p.index, p.tag_color.to_html(false)])
		"pick", "lock", "unlock", "char", "swap", "start", "new":
			_on_pick(c, parts)
			return
		"buy":
			# The wallet's shop: a ute, or kit for the ute they drive
			var bp = c["player"]
			if bp != null and parts.size() >= 2:
				var why: String = Wallet.buy(bp.char_id, parts[1])
				if why == "":
					var what: Dictionary = Wallet.ute(parts[1]) if not Wallet.ute(parts[1]).is_empty() else Wallet.item(parts[1])
					game.hud.toast("%s bought a %s" % [bp.char_name, String(what.get("name", "")).to_lower()], 2.0)
					game.sfx.hit("ding")
				(c["ws"] as WebSocketPeer).send_text("J " + JSON.stringify({"t": "bought", "id": parts[1], "why": why}))
				if why == "" and c.has("preview"):
					if Wallet.ute(parts[1]).is_empty():
						c["pv_id"] = ""
						var w := Wallet.of(bp.char_id)
						(c["preview"] as UtePreview).installed(String(w.get("ute", "")), Wallet.kit_on(bp.char_id), parts[1])
					else:
						_show_preview(c)
			return
		"uneed":
			# (the phone was told to show a turn it no longer holds: draw it again)
			if parts.size() >= 2 and c.has("preview"):
				(c.get("pv_have", {}) as Dictionary).erase(parts[1])
				(c["preview"] as UtePreview).forget()
				_show_preview(c)
			return
		"preview":
			# (what the wallet shop's showing: its tab and the item picked)
			c["pv_tab"] = parts[1] if parts.size() >= 2 else ""
			c["pv_id"] = parts[2] if parts.size() >= 3 else ""
			_show_preview(c)
			return
		"dbg":
			# (test runs only: what the game did with this phone's input, scripts/phone_test.gd)
			if PhoneTest.on(game):
				(c["ws"] as WebSocketPeer).send_text("J " + JSON.stringify(PhoneTest.probe(game, c["player"])))
			return
		"order":
			# A smoko order on climb days (scripts/smoko_run.gd)
			if c["player"] != null and parts.size() >= 2 and game.climb != null:
				game.climb.smoko.pick(c["player"], parts[1])
			return
		"wallet":
			# (the wallet's open: the chibi stands still meanwhile)
			if c["player"] != null:
				var open := parts.size() >= 2 and parts[1] == "1"
				c["player"].set_meta("wallet_open", open)
				if open:
					_show_preview(c)
				else:
					_drop_preview(c)
			return
		"ink":
			if parts.size() >= 3 and c["player"] != null:
				game.ink_point(c["player"], Vector2(parts[1].to_float(), parts[2].to_float()))
		"inkup":
			game.ink_up(c["player"])
		"inkclr":
			game.ink_clear(c["player"])
		"inkok":
			game.ink_done(c["player"])
		"m":
			var p = c["player"]
			if game.pause_menu.visible:
				game.pause_menu.phone_y = parts[2].to_float() if parts.size() >= 3 else 0.0
				return
			if p != null and parts.size() >= 3:
				# (their thumb itself, for a seat that isn't their chibi: lattice_cab.gd)
				p.set_meta("phone_stick", Vector2(parts[1].to_float(), parts[2].to_float()).limit_length(1.0))
			if p != null and p.cover_firm and not game.firm_cover_done(p):
				return   # (he's got this one till it's done)
			if p != null and p.covering:
				_uncover(c, p)
			if p != null:
				p.idle_in = 0.0
			if p != null and parts.size() >= 3:
				p.ai_move = Vector2(parts[1].to_float(), parts[2].to_float()).limit_length(1.0)
		"r":
			# the second stick, knocked off: the camera
			var p = c["player"]
			if p != null and parts.size() >= 3:
				p.look = Vector2(parts[1].to_float(), parts[2].to_float()).limit_length(1.0)
		"rd":
			# knocked off: a swipe on the phone turns the camera (screen widths moved)
			var p = c["player"]
			if p != null and parts.size() >= 3:
				p.look_drag += Vector2(parts[1].to_float(), parts[2].to_float())
		"pd":
			# knocked off, in a ute: the phone's gas and brake pedals
			var p = c["player"]
			if p != null and parts.size() >= 3:
				p.pedal = Vector2(clampf(parts[1].to_float(), 0.0, 1.0), clampf(parts[2].to_float(), 0.0, 1.0))
		"g":
			# The phone's move pad (motion.gd): "g strike 1|0" or "g twist <radians>"
			var p = c["player"]
			if parts.size() >= 4 and parts[1] == "pads" and parts[2] == "crane":
				c["pads"] = parts[3] == "1"   # (kept on the connection too: a new chibi for a new day gets it)
			if CabHands.phone_msg(p, parts):
				# (the crane's levers and the dogman's radio: cab_hands.gd. A lever off its
				# home is a hand on the job, the same as the stick)
				if p != null and CabHands.busy(p) and not (p.cover_firm and not game.firm_cover_done(p)):
					if p.covering:
						_uncover(c, p)
					p.idle_in = 0.0
				if p != null and parts[1] == "crane" and CabSeat.holder(game) == p:
					# (the hoist lever's X and A too, for the steps that still ask for them:
					# Spire's column lift and the pipe fit)
					var hv := float(p.get_meta("cab_hoist", 0.0))
					_set_button(p, "X", hv > 0.05)
					_set_button(p, "A", hv < -0.05)
				return
			if p != null and parts.size() >= 3 and not (p.cover_firm and not game.firm_cover_done(p)):
				if p.covering:
					_uncover(c, p)
				p.idle_in = 0.0
				Motion.phone_event(p, parts[1], parts[2].to_float())
		"ml":
			# The phone's side of a move for the playtest log (move_log.gd): a fix-it word, a nudge...
			if parts.size() >= 2:
				MoveLog.phone(c["player"], parts[1], " ".join(parts.slice(2)))
				if parts[1] == "fix":
					WorkPace.botch(c["player"], " ".join(parts.slice(2)))   # (a move done wrong costs a little: work_pace.gd)
		"dash":
			# knocked off, in a ute: a tap on the phone's dash (drive, lock, air)
			if c["player"] != null and parts.size() >= 2 and game.explore != null:
				game.explore.dash(c["player"], parts[1])
		"d", "u":
			var p = c["player"]
			if parts.size() >= 2 and parts[1] == "MENU":
				# The phone's menu button pauses (and unpauses) the game
				if parts[0] == "d":
					game.pause_menu.toggle(p.index if p != null else -1)
				return
			if game.pause_menu.visible:
				if parts[0] == "d" and parts.size() >= 2:
					game.pause_menu.phone_button(parts[1], p.index if p != null else -1)
				return
			if parts.size() >= 2:
				var held: Dictionary = c["held"]
				if parts[0] == "d":
					held[parts[1]] = true
				else:
					held.erase(parts[1])
				if p != null:
					p.set_meta("phone_held", held)
			if p != null and p.cover_firm and not game.firm_cover_done(p):
				return
			if p != null and p.covering:
				_uncover(c, p)
			if p != null:
				p.idle_in = 0.0
			if p != null and parts.size() >= 2:
				var on: bool = parts[0] == "d"
				var b: String = parts[1]
				# A quick tap's down and up often arrive in the same frame
				# (phones bundle Wi-Fi packets), so the game would never see
				# it: a tapped button stays down for at least MIN_TAP_MS
				var now := Time.get_ticks_msec()
				var downs: Dictionary = c["downs"]
				var ups: Dictionary = c["ups"]
				if on:
					downs[b] = now
					ups.erase(b)
				elif now - int(downs.get(b, 0)) < MIN_TAP_MS:
					ups[b] = int(downs.get(b, 0)) + MIN_TAP_MS
					return
				_set_button(p, b, on)

## A covered phone player's back: their crewmate lets go, and whatever
## they're holding on the phone right now carries straight on.
func _uncover(c: Dictionary, p) -> void:
	p.uncover()
	if game.lead_hand:
		game.lead_hand.stop(p, true)
	for b in c["held"]:
		_set_button(p, b, true)

## Lets go of taps once they've been down long enough to count.
func _release_taps() -> void:
	var now := Time.get_ticks_msec()
	for c in clients:
		var ups: Dictionary = c["ups"]
		for b in ups.keys():
			if now >= int(ups[b]):
				ups.erase(b)
				if c["player"] != null and is_instance_valid(c["player"]):
					_set_button(c["player"], b, false)

func _set_button(p, b: String, on: bool) -> void:
	match b:
		"A": p.ai_action = on
		"B": p.ai_leave = on
		"X": p.ai_alt = on
		"Y": p.ai_slow = on

func _release(c: Dictionary) -> void:
	_drop_preview(c)
	var p = c["player"]
	if p != null and is_instance_valid(p):
		p.ai_move = Vector2.ZERO
		p.pedal = Vector2.ZERO
		p.ai_action = false
		p.ai_alt = false
		p.ai_slow = false
		p.ai_leave = false

## Tell the phone which buttons are being asked for, so they pulse there too.
func _send_cues(c: Dictionary) -> void:
	var p = c["player"]
	if p == null or not is_instance_valid(p):
		return
	var list := []
	# The toolbox talk's on the TV: the phone's A starts the pour too
	var bh: float = game.brief_hold() if game.has_method("brief_hold") else -1.0
	if bh >= 0.0 and p.cues.is_empty():
		list.append("A:start_the_pour:%.2f:1:1:0" % snappedf(bh, 0.05))
	# (up in Riverlight's cab their chibi's cues aren't theirs: the call's own button pulses instead)
	var in_cab: bool = game.phase == "climb" and CabSeat.holder(game) == p
	if in_cab:
		var how := String(CabSeat.host(game).signal_fx.phone().get("how", ""))
		if how.begins_with("Hold X"):
			list.append("X:hoist:-1:1:1.0:0")
		elif how.begins_with("Hold A"):
			list.append("A:lower:-1:1:1.0:0")
	for cu in ([] if in_cab else p.cues):
		if cu[0] in ["A", "B", "X", "Y"]:
			var prog: float = cu[2]
			# button:verb:hold progress (-1 none):urgent:gold:alarm
			# (gold is how bright, 0..1: the assist fades as the person gets good)
			var zv: Vector2 = cu[4] if cu.size() > 4 else Vector2(-1, -1)
			var banded: bool = zv.x >= 0.0 and prog >= zv.x and prog <= zv.y
			var gl: float = 0.0 if cu[5] or not p.is_gold(cu) else (1.0 if banded else p.gold_amount(cu))
			list.append("%s:%s:%s:%d:%s:%d" % [cu[0], str(cu[1]).replace(" ", "_").replace(":", "").replace(",", ""), ("%.2f" % snappedf(prog, 0.05)) if prog >= 0.0 else "-1", 1 if (cu[3] or cu[5]) else 0, "%.1f" % gl, 1 if cu[5] else 0])
	var text := "c " + ",".join(list)
	if text != c["last_cues"]:
		c["last_cues"] = text
		(c["ws"] as WebSocketPeer).send_text(text)
	_send_state(c)

# ------------------------------------------------------------------ job ticket, lobby and swaps

func _json(c: Dictionary, key: String, d: Dictionary) -> void:
	var text := JSON.stringify(d)
	var sent: Dictionary = c.get("sent", {})
	if sent.get(key, "") == text:
		return
	sent[key] = text
	c["sent"] = sent
	(c["ws"] as WebSocketPeer).send_text("J " + text)

## Which screen the phone shows: the lobby (picking jobs), the site pick,
## the game, or the pause menu.
func screen() -> String:
	if game.pause_menu != null and game.pause_menu.visible:
		return "pause"
	if game.explore != null and game.explore.active:
		return "roam"
	if is_instance_valid(game.selector) and game.phase in ["roles", "select"] and game.selector.arriving:
		return "tower"       # (still flying in to the tower: the floor pick isn't up yet)
	if game.phase == "roles" and is_instance_valid(game.selector) and game.selector.page in ["tower", "arrive", "soon"]:
		return "tower"       # (the hand of towers: the stick and A, and a banner saying what's up)
	if game.phase == "roles":
		return "lobby"
	if game.phase == "select":
		return "site"
	if game.phase == "sign":
		return "sign"
	return "play"

## Everything the page shows besides the buttons, each sent when it changes.
func _send_state(c: Dictionary) -> void:
	var p = c["player"]
	if p == null or not is_instance_valid(p):
		return
	if c.has("pads"):
		p.set_meta("pads_crane", bool(c["pads"]))
	var scr := screen()
	var sel = game.selector if is_instance_valid(game.selector) else null
	var st := {"t": "state", "s": scr, "p": p.index, "pc": p.tag_color.to_html(false), "name": p.char_name}
	if sel != null and scr == "lobby":
		st["locked"] = bool(sel._ready_p.get(p.index, false))
		st["count"] = int(ceil(sel._count_t)) if sel._count_t > 0.0 else -1
		st["first"] = bool(sel.is_starter(p.index))
		st["new"] = game.learners.has(p.index)
	if scr == "tower":
		var hand = game.selector._tower_page
		st["tower"] = String(hand.TOWERS[hand.focus]["name"]) if hand != null else ""
		if hand != null and String(hand.TOWERS[hand.focus]["id"]) == "spire":
			st["tower"] += " · " + hand._kit_text() + " · X SWAPS IT"     # (Spire's boom kit)
		st["flying"] = game.selector.page == "arrive" or game.selector.arriving
		if game.selector.page == "soon" and game.selector._soon != null:
			st["tower"] = game.selector._soon.phone_line()      # (not open yet: coming_soon.gd)
	if scr == "sign":
		st["left"] = int(ceil(game.ink_left()))
		st["done"] = bool(game._ink_done.get(p, false))
	_json(c, "state", st)
	_json(c, "roster", roster())
	_json(c, "card", card(p.role, p))
	# (any climb or erection day, Riverlight or Spire or the water tower: no pour-day kit on the phone)
	var climb_day: bool = _climb_kind() != ""
	var now := {"t": "now", "i": -1, "verb": "", "btn": "", "climb": climb_day,
		"go": game.where_to(p) if game.has_method("where_to") and scr == "play" else "",
		"brief": game.brief_hold() if game.has_method("brief_hold") and scr == "play" else -1.0,
		"boom": p.busy == "boom" and scr == "play"}
	# A Spire crane day: their own step by step, and whose turn it is (climb_phone.gd)
	var cday: Dictionary = ClimbPhone.state(game, p) if scr == "play" else {}
	if not p.cues.is_empty() and not (game.phase == "climb" and CabSeat.holder(game) == p):
		var cu: Array = p.cues[0]
		now["btn"] = cu[0]
		now["verb"] = str(cu[1])
		if not climb_day and cday.is_empty():
			now["i"] = UI.step_for(p.role, cu[0], str(cu[1]))
		# The job wants a move, not a press: the phone shows its move pad (motion.gd)
		var mv: Dictionary = Motion.asked(p)
		if not mv.is_empty() and cu[0] == "A":
			now["move"] = mv["move"]
			now["dir"] = mv["dir"]
			now["gold"] = p.is_gold(cu)
			now["prog"] = snappedf(float(cu[2]), 0.01)
			# (the pad shows how; the ticket keeps just the step, not the "· thumb: ..." how)
			now["verb"] = str(cu[1]).get_slice(" · ", 0)
			# (the sledge's phases, WIND UP and LET GO!, are on the pad; the ticket keeps the step)
			if mv["move"] == Motion.SWING:
				now["verb"] = "swing the hammer"
			# (the slump tape: its live reading in mm and the slumped top's depth. slump.gd)
			if mv["move"] == Motion.PULL and p.has_meta("tape_mm"):
				var tm: Array = p.get_meta("tape_mm")
				now["mm"] = tm[0]
				now["mm_to"] = tm[1]
				p.remove_meta("tape_mm")
			# (a knock on the line: what it sounded like, for the pad. line.gd _heard)
			if mv["move"] == Motion.STRIKE and p.has_meta("heard"):
				now["heard"] = String(p.get_meta("heard"))
	# In the crane cab: the dogger's call as an arrow, the way to push (cab_signal.gd)
	if scr == "play" and CabSeat.holder(game) == p and CabSeat.host(game).signal_fx != null:
		var sg: Dictionary = CabSeat.host(game).signal_fx.phone()
		if not sg.is_empty():
			now["arrow"] = String(sg["arrow"])
			# (a phone on the lever pads gets the dogger's call alone: its levers say the rest)
			# (and past First Day the call's all anyone gets: the op knows their own buttons by then. The
			# critique called naming the button every time Simon Says)
			var plain: bool = bool(p.get_meta("pads_crane", false)) or (game.climb != null and game.climb.help() > 0)
			now["verb"] = String(sg["call"]) if plain else "%s · %s" % [sg["call"], sg["how"]]
			now["i"] = -1
		# (and the cab's readout under it: load, radius, wind)
		now["read"] = CabSeat.host(game).signal_fx.readout()
		# (and the numbers for the crane pads: the lever pad itself only for a phone that has it)
		var pads: Dictionary = CabSeat.host(game).signal_fx.pads()
		if not bool(p.get_meta("pads_crane", false)):
			pads.erase("move")
		now.merge(pads, true)
	# The dogman on a phone with the radio pad: hold TALK and point the call (cab_hands.gd)
	if scr == "play" and game.phase == "climb" and game.climb != null and game.climb._dogman == p and game.climb.stage == "guide" and bool(p.get_meta("pads_crane", false)):
		now["move"] = "radio"
		now["live"] = 1
		now["i"] = -1
		now["verb"] = "radio the crane onto the legs"
	# Any other radio call the game wants on the phone's radio pad (Spire's doggers: cab_hands.gd)
	var ra: Dictionary = CabHands.radio_asked(p) if scr == "play" else {}
	if not ra.is_empty() and bool(p.get_meta("pads_crane", false)) and now.get("move", "") != "radio":
		now["move"] = "radio"
		now["live"] = 1
		now["i"] = -1
		now["verb"] = String(ra["verb"])
		if is_finite(float(ra["dist"])):
			now["dist"] = int(round(float(ra["dist"])))
		if float(ra["weight"]) > 0.0:
			now["weight"] = snappedf(float(ra["weight"]), 0.1)
	if not cday.is_empty():
		now["climb"] = true
		now["i"] = int(cday["i"])
		now["go"] = String(cday["go"])
	_json(c, "now", now)
	# The truck hand's docket: the paper in their hand, big, whenever a
	# truck's at the bay (line.phone_docket)
	var dk := {"t": "docket", "on": false}
	if p.role == "line" and game.line != null and scr == "play" and not climb_day:
		var d: Dictionary = game.line.phone_docket(p)
		if not d.is_empty():
			dk = d
			dk["t"] = "docket"
			dk["on"] = true
	_json(c, "docket", dk)
	if p.role == "pump" and game.line != null and scr == "play" and not climb_day:
		var ln = game.line
		_json(c, "gauge", {"t": "gauge", "bar": int(ln.pressure / 5.0) * 5, "spike": bool(ln.spike_on), "warn": bool(ln.spike_warn), "tripped": bool(ln.tripped)})
	# The dogman's calls round the phone's stick, each the way the stick
	# pushes to make it (they turn with the TV's camera), the held one lit
	var dog := {"t": "dog", "on": false}
	var cl = game.climb
	if cl != null and cl.active and cl.stage == "guide" and p.busy == "dogman" and scr == "play":
		var calls := []
		var dirs: Dictionary = cl.call_dirs()
		for k in dirs:
			var s: Vector2 = cl.stick_of(dirs[k])
			calls.append([k, int(round(rad_to_deg(atan2(s.y, s.x)) / 5.0)) * 5])
		dog = {"t": "dog", "on": true, "c": calls, "lit": cl._call, "v": int(signf(cl._vert))}
		# The landing from above, turned to match the stick: the four spots and
		# where the load's four legs are now (each with the spot it's nearest)
		if cl.load != null:
			var lp: Vector3 = cl.load.position
			var land := Vector2(cl.LAT_X, cl.RUNWAY_Z)
			var spots := []
			var legs := []
			for k in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
				var sp: Vector2 = cl.stick_of(k * cl.LW * 0.5)
				spots.append([snappedf(sp.x, 0.05), snappedf(sp.y, 0.05)])
			for i in 4:
				# (each leg numbered for the spot it has to land on, and how near)
				var leg: Vector2 = Vector2(lp.x, lp.z) + (cl.CORNERS[i] * cl.LW * 0.5).rotated(-cl.spin)
				var rel: Vector2 = cl.stick_of(leg - land)
				var d: float = cl.leg_dist(i, Vector2(lp.x, lp.z), cl.spin)
				legs.append([snappedf(rel.x, 0.05), snappedf(rel.y, 0.05), cl.leg_spot(i) + 1, cl.near_level(d)])
			dog["spots"] = spots
			dog["legs"] = legs
	_json(c, "dog", dog)
	# A tag hand: how their line's working
	var tg := {"t": "tagline", "on": false}
	if cl != null and cl.active and p.busy in cl.TAG_KEYS:
		var n: int = cl.TAG_KEYS.find(p.busy)
		var grip: float = cl.TAG_GRIP[clampi(cl.help(), 0, 2)]
		var tension: float = cl.tag_t[n]
		var corner: Vector3 = cl._tag_corner(n) if cl.load != null else Vector3.ZERO
		var slack: float = float(cl.tag_len[n]) - (cl.tag_from[n] as Vector3).distance_to(corner)
		var word := "TOO TIGHT" if tension > grip * 0.85 else ("WORKING" if tension > 0.0 or slack < 0.3 else "SLACK")
		tg = {"t": "tagline", "on": true, "n": n + 1, "word": word, "f": snappedf(clampf(tension / grip, 0.0, 1.0), 0.05),
			"slack": snappedf(maxf(0.0, slack), 0.1), "left": int(cl.TAG_LEN - float(cl.tag_len[n]))}
	_json(c, "tagline", tg)
	if cl != null and cl.smoko != null:
		_json(c, "smoko", cl.smoko.phone_state(p))
	_json(c, "nudge", {"t": "nudge", "lvl": int(game.nudge_level(p)) if game.has_method("nudge_level") else 0,
		"lh": game.lead_hand.lh_name() if game.lead_hand else "Macca", "firm": bool(p.cover_firm)})
	_json(c, "wallet", wallet(p))
	if scr == "roam" and game.explore != null:
		_json(c, "roam", game.explore.phone_state())
	if not c.has("shop_sent"):
		c["shop_sent"] = true
		(c["ws"] as WebSocketPeer).send_text("J " + JSON.stringify({"t": "shop", "utes": Wallet.UTES, "kit": Wallet.KIT}))

## What's in this person's wallet: {t, name, cash, pour (this slab), banked,
## utes, ute (the one they drive), kit (on it)}.
func wallet(p) -> Dictionary:
	var w: Dictionary = Wallet.of(p.char_id)
	var pour := 0
	if game.score != null:
		pour = int(game.score.wallet_pour.get(p.char_id, 0))
	return {"t": "wallet", "name": p.char_name, "cash": int(w.get("cash", 0)), "pour": pour, "banked": int(w.get("banked", 0)),
		"utes": w.get("utes", []), "ute": w.get("ute", ""), "kit": Wallet.kit_on(p.char_id),
		# (the wallet's art, fatter the more's in it: thin at the start, full at $500,000)
		"purse": CashArt.wallet_svg(clampf(log(float(w.get("cash", 0)) + 1.0) / log(500001.0), 0.0, 1.0))}

## Who's on every job: {t, r: [{id, name, col, line, p (0: a bot), pc, who, lock}]}.
func roster() -> Dictionary:
	var out: Array = []
	var sel = game.selector if is_instance_valid(game.selector) else null
	var kind := _climb_kind()
	for role in UI.PICK_ORDER:
		var q = game.crew.crew[role]
		var e := {"id": role, "name": UI.job_full(role), "trade": UI.trade(role), "seat": UI.ROLE_NAME[role], "col": UI.ROLE[role].to_html(false), "line": UI.ROLE_DO[role], "ask": UI.ROLE_ASK[role]}
		if kind != "":
			# (a climb day: the swap list shows today's trades and seats, riggers and doggers, not the
			# pour-day hats)
			var tr := Trades.climb_trade(role, kind)
			e["name"] = Trades.climb_full(role, kind)
			e["trade"] = Trades.trade_name(tr) if tr != "" else ""
			e["seat"] = String(((Trades.CLIMB_SEAT[kind] as Dictionary).get(role, ["", role]) as Array)[1])
			if Trades.COL.has(tr):
				e["col"] = (Trades.COL[tr] as Color).to_html(false)
			var does := MastClimb.climb_job(game, role) if kind == "spire" else String(UI.ROLE_CLIMB.get(role, "")).trim_prefix("Climb days: ")
			if kind in ["pen", "erect"] and game.get("erect") != null:
				# (install and erection days: that day's own jobs, not Riverlight's)
				does = String((game.erect.JOBS_PEN if kind == "pen" else game.erect.JOBS).get(role, ""))
			# (never the pour-day line under a climb seat: "Calling dogger · drag a board...")
			e["line"] = (does.left(1).to_upper() + does.substr(1)) if does != "" else "Today: " + String(e["seat"]).to_lower()
			if Trades.bot_seat(role, kind):
				e["line"] = "A bot's seat today: it packs the boom"
				e["botseat"] = true   # (the swap list shows it, but not as a job to pick: John saw it offered, 30 Nov)
		e.merge({
			"p": 0 if q.bot else q.index, "pc": q.tag_color.to_html(false), "who": q.char_name,
			"lock": (not q.bot) and sel != null and bool(sel._ready_p.get(q.index, false))})
		if game.crew.bot_only(role):
			e["botseat"] = true
		if kind != "":
			var ctr := Trades.climb_trade(role, kind)
			e["icon"] = ctr if ctr in ["rigger", "dogger", "crane"] else role
		out.append(e)
	if _cab_open():
		# (Spire's column climb: the crane cab's a seat too, and it isn't a chibi. Whoever's in it
		# leaves their own job to a trade-mate bot)
		var op = _cab_holder()
		if op != null:
			for e in out:
				if int(e["p"]) == op.index:
					e["p"] = 0
					e["who"] = "covering for P%d" % op.index
		out.append({"id": "cab", "name": "Crane op · Cab", "trade": Trades.trade_name("crane"), "seat": "Cab", "icon": "crane",
			"col": (Trades.COL["crane"] as Color).to_html(false), "line": "Drive the tower crane on the doggers' radio calls",
			"ask": "", "p": op.index if op != null else 0, "pc": op.tag_color.to_html(false) if op != null else "ffffff",
			"who": op.char_name if op != null else "the crane's own driver", "lock": false})
	return {"t": "roster", "r": out}

## Whether the crane cab's a seat a person can take right now (Spire's column climb, and the crews'
## change-over before it), and who's in it.
func _cab_open() -> bool:
	var co = game.get("_changeover")
	if co != null and is_instance_valid(co):
		return co._cab_open()
	return CabSeat.host(game) != null

func _cab_holder():
	var co = game.get("_changeover")
	if co != null and is_instance_valid(co):
		return co.cab if co.cab != null and is_instance_valid(co.cab) else null
	return CabSeat.holder(game)

## A phone takes the cab (`on`) or gives it up, on the change-over page or during the climb.
func _set_cab(p, on: bool) -> void:
	var co = game.get("_changeover")
	if co != null and is_instance_valid(co):
		co.cab = p if on else null
		return
	var h = CabSeat.host(game)
	if h == null:
		return
	if on:
		h.take_cab(p)
	else:
		h.leave_cab()
	ClimbHats.apply(game, _climb_kind(), h.cab)

## Today's climb seats (trades.gd CLIMB_SEAT's key), or "" on a pour day.
func _climb_kind() -> String:
	var co = game.get("_changeover")
	if co != null and is_instance_valid(co):
		return String(co.kind)   # (the crews' change-over page is up: the day's seats already)
	if game.get("erect") != null and game.erect.active:
		return game.erect.seat_kind()
	if game.get("mast") != null and game.mast.active:
		return "spire"
	if game.climb != null and game.climb.active:
		return "lattice"
	if ClimbHats.on != "" and game.phase in ["climb", "mastclimb"]:
		return ClimbHats.on   # (between a day's start and its first step)
	return ""

## A job's ticket: its goal, its steps, what to watch for, climb days.
func card(role: String, who = null) -> Dictionary:
	var jc: Dictionary = UI.JOB_CARD.get(role, {})
	var kind := _climb_kind()
	if who != null and _cab_open() and _cab_holder() == who:
		# (in the crane cab: not the job their chibi's left to a bot)
		return {"t": "card", "role": "cab", "icon": "crane", "name": "Crane op · Cab", "trade": Trades.trade_name("crane"),
			"col": (Trades.COL["crane"] as Color).to_html(false), "goal": "Drive the tower crane on the doggers' radio calls.",
			# (a phone on the lever pads has its labels on the levers: no how-to lines to read twice)
			"steps": [] if bool(who.get_meta("pads_crane", false)) else [["X", "hold: HOIST UP, on the dogger's call"], ["A", "hold: LOWER, on the call"],
				["stick", "push: SLEW LEFT / RIGHT, TROLLEY OUT / IN, on the call"]],
			"watch": "ALL STOP means let go, now. The crane goes where you send it, so watch the millimetres.", "climb": "", "climbsteps": []}
	if kind != "":
		# (a climb day: today's trade and seat, not the pour-day hat)
		var tr := Trades.climb_trade(role, kind)
		var does := MastClimb.climb_job(game, role) if kind == "spire" else String(UI.ROLE_CLIMB.get(role, "")).trim_prefix("Climb days: ")
		if kind in ["pen", "erect"] and game.get("erect") != null:
			does = String((game.erect.JOBS_PEN if kind == "pen" else game.erect.JOBS).get(role, does))
		var mine: Dictionary = ClimbPhone.state(game, who) if who != null else {}
		if not mine.is_empty():
			return {"t": "card", "role": role, "icon": tr if tr in ["rigger", "dogger", "crane"] else role, "name": String(((Trades.CLIMB_SEAT.get(kind, {}) as Dictionary).get(role, ["", Trades.climb_full(role, kind)]) as Array)[1]),
				"trade": Trades.trade_name(tr) if tr != "" else "", "col": (Trades.COL[tr] as Color).to_html(false) if Trades.COL.has(tr) else UI.ROLE.get(role, Color.WHITE).to_html(false),
				"goal": does.left(1).to_upper() + does.substr(1), "steps": mine["steps"], "watch": "", "climb": "", "climbsteps": []}
		return {"t": "card", "role": role, "icon": tr if tr in ["rigger", "dogger", "crane"] else role, "name": String(((Trades.CLIMB_SEAT.get(kind, {}) as Dictionary).get(role, ["", Trades.climb_full(role, kind)]) as Array)[1]),
			"trade": Trades.trade_name(tr) if tr != "" else "", "col": (Trades.COL[tr] as Color).to_html(false) if Trades.COL.has(tr) else UI.ROLE.get(role, Color.WHITE).to_html(false),
			"goal": (does.left(1).to_upper() + does.substr(1)) if does != "" else jc.get("goal", ""), "steps": UI.how(role, "climb") if kind == "lattice" else [], "watch": "",
			"climb": "", "climbsteps": []}
	return {"t": "card", "role": role, "name": UI.job_full(role), "trade": UI.trade(role), "col": UI.ROLE.get(role, Color.WHITE).to_html(false),
		"goal": jc.get("goal", ""), "steps": UI.how(role), "watch": jc.get("watch", ""),
		"climb": ("Climb days: %s, %s" % [Trades.climb_full(role, "spire"), MastClimb.climb_job(game, role)]) if game.spire else UI.ROLE_CLIMB.get(role, ""),
		"climbsteps": UI.how(role, "climb")}

func _toast(c: Dictionary, msg: String) -> void:
	(c["ws"] as WebSocketPeer).send_text("J " + JSON.stringify({"t": "toast", "msg": msg}))

## The phone's own job picking: in the lobby, tap a job then hold to lock in;
## on site, swap to a job a bot's doing.
func _on_pick(c: Dictionary, parts: PackedStringArray) -> void:
	var p = c["player"]
	if p == null or not is_instance_valid(p):
		return
	var crew = game.crew
	var sel = game.selector if is_instance_valid(game.selector) else null
	var role := parts[1] if parts.size() > 1 else ""
	match parts[0]:
		"pick":
			if sel == null or screen() != "lobby" or not crew.crew.has(role):
				return
			if bool(sel._ready_p.get(p.index, false)):
				return
			if not crew.crew[role].bot and crew.crew[role] != p:
				_toast(c, "P%d has that job" % crew.crew[role].index)
				return
			crew.assign(p.index, role)
			game.sfx.hit("tink")
		"lock", "unlock":
			if sel != null and screen() == "lobby":
				sel.set_ready(p.index, parts[0] == "lock")
		"start":
			if sel != null and screen() == "lobby":
				sel.phone_start(p.index)
		"new":
			# "First time on the tools tonight?": full help, learnt fresh this
			# session whoever's hat it is (main.learners)
			if screen() == "lobby":
				game.set_learner(p.index, role == "1")
				game.sfx.hit("ding" if role == "1" else "tink")
		"char":
			if sel != null and screen() == "lobby" and not bool(sel._ready_p.get(p.index, false)):
				crew.cycle_char(p.index, 1 if role != "-1" else -1)
				game.sfx.hit("tink")
		"swap":
			if screen() != "play":
				return
			if _cab_open():
				var op = _cab_holder()
				if role == "cab":
					if op != null and op != p:
						_toast(c, "P%d's in the cab" % op.index)
					elif op == null:
						_set_cab(p, true)
						game.sfx.hit("tink")
						vibrate(p, UI.BUZZ["done"])
					return
				if op == p:
					# (out of the cab: back on their own chibi's job, or across to another one)
					_set_cab(p, false)
					if crew.crew.has(role) and crew.crew[role] == p:
						game.sfx.hit("tink")
						return
			if not crew.crew.has(role):
				return
			if crew.bot_only(role):
				_toast(c, "A bot's seat today")
				return
			if not crew.crew[role].bot:
				_toast(c, "%s's taken" % UI.job_full(role))
				return
			var me: int = p.index
			if crew.assign(me, role):
				var q = crew.human(me)
				game.hud.toast("P%d is on the %s job" % [me, UI.ROLE_NAME[role].to_lower()], 1.6)
				if q != null:
					vibrate(q, UI.BUZZ["done"])

## Control of a chibi moved to another one (a person swapped jobs).
func retarget(old_p, new_p) -> void:
	for token in tokens:
		if tokens[token] == old_p:
			tokens[token] = new_p
	for c in clients:
		if c["player"] == old_p:
			c["player"] = new_p
			c["last_cues"] = ""
			c["sent"] = {}
			(c["ws"] as WebSocketPeer).send_text("p %d %s" % [new_p.index, new_p.tag_color.to_html(false)])

## A buzz in this person's hand (phones that support it): ms, or a pattern "40,30,40".
func vibrate(p, pattern: String) -> void:
	for c in clients:
		if c["player"] == p:
			(c["ws"] as WebSocketPeer).send_text("v " + pattern)

# ------------------------------------------------------------------ the wallet shop's turning ute

## Shows this phone's turning ute: on the Utes tab the one they've picked
## (with their kit if it's theirs), otherwise the ute they drive with the
## kit they've picked as a preview.
func _show_preview(c: Dictionary) -> void:
	var p = c["player"]
	if p == null or not is_instance_valid(p):
		return
	if not c.has("preview"):
		if clients.filter(func(o): return o.has("preview")).size() >= MAX_PREVIEWS:
			return
		var pv := UtePreview.new()
		add_child(pv)
		c["preview"] = pv
	var w := Wallet.of(p.char_id)
	var tab: String = c.get("pv_tab", "")
	var id: String = c.get("pv_id", "")
	var ute: String = w.get("ute", "")
	var kit: Array = Wallet.kit_on(p.char_id)
	var look := ""
	if tab == "utes" and not Wallet.ute(id).is_empty():
		ute = id
		kit = Array((w.get("kit", {}) as Dictionary).get(id, [])) if (w.get("utes", []) as Array).has(id) else []
	elif tab in ["4x4", "camping"]:
		look = id
	if ute == "":
		ute = String(Wallet.UTES[0]["id"])   # (no ute yet: see it on a Hilux)
	(c["preview"] as UtePreview).show_ute(ute, kit, look, c.get("pv_have", {}))

func _drop_preview(c: Dictionary) -> void:
	if c.has("preview"):
		(c["preview"] as Node).queue_free()
		c.erase("preview")

## The turning ute's set goes to the phone once, an angle at a time as it's drawn,
## and the phone spins through it itself.
func _send_previews(_delta: float) -> void:
	for c in clients:
		if not c.has("preview"):
			continue
		var pv: UtePreview = c["preview"]
		var ws: WebSocketPeer = c["ws"]
		if ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
			continue
		# (a slow phone gets the rest next frame, not a pile-up)
		for _i in 6:
			if ws.get_current_outbound_buffered_amount() > 48000:
				break
			var m := pv.next_message()
			if m == "":
				break
			ws.send_text(m)
		if pv.done() and pv.sent_all() and not (c.get("pv_have", {}) as Dictionary).has(pv.key_id()):
			var have: Dictionary = c.get("pv_have", {})
			have[pv.key_id()] = true
			c["pv_have"] = have
