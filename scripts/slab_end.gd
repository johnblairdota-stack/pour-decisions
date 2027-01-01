extends RefCounted

## The end of each pour, moved out of main.gd: someone on the street takes a
## photo as the last load goes in, the slab is graded and its report written,
## the floor is locked in, and after the last floor the tower tops out.
## `m` is the game (main.gd); everything else it reads lives there.

const Main := preload("res://scripts/main.gd")
const UI := preload("res://scripts/ui.gd")
const Trades := preload("res://scripts/trades.gd")
const Settings := preload("res://scripts/settings.gd")
const Story := preload("res://scripts/story.gd")
const Wallet := preload("res://scripts/wallet.gd")
const F := preload("res://scripts/factory.gd")
const Bowen := preload("res://scripts/bowen.gd")
const RiverlightDeck := preload("res://scripts/riverlight_deck.gd")
const SpireSite := preload("res://scripts/spire_site.gd")
const DAY_LIMIT := 220.0      # s on the pour clock before you're past the noise curfew

var m: Main
## Someone on the street gets a photo as the last load goes in: the crew
## where they stood, the slab still wet. It goes on the slab report, and
## it's kept for that floor on the floor pick page.
var _photo_vp: SubViewport
var _photo_cam: Camera3D
var _photo_wait := -1      # frames till the picture can be read back
var _photo_k := -1
var _photos := {}           # level -> this run's photo of its pour
var _other_stacks: Node3D


func _init(main: Main) -> void:
	m = main


## Every floor's photo for the top-out album: this run's, or the last one
## saved for that floor.
func _album() -> Array:
	var out: Array = []
	for i in m.floors():
		var tex: Texture2D = _photos.get(i)
		if tex == null and FileAccess.file_exists(Settings.photo_path(i, m.photo_tower())):
			var img := Image.load_from_file(Settings.photo_path(i, m.photo_tower()))
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
		if tex != null:
			out.append({"tex": tex, "caption": "L%d · %s" % [i + 1, Story.title(i)]})
	return out


func take_photo() -> void:
	if m.tutorial or DisplayServer.get_name() == "headless":
		return
	if _photo_vp == null:
		_photo_vp = SubViewport.new()
		_photo_vp.size = Vector2i(720, 480)
		_photo_vp.world_3d = m.get_viewport().world_3d
		_photo_vp.msaa_3d = Viewport.MSAA_2X
		_photo_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		m.add_child(_photo_vp)
		_photo_cam = Camera3D.new()
		_photo_cam.fov = 52.0
		_photo_cam.far = 900.0
		_photo_cam.cull_mask = 1
		_photo_vp.add_child(_photo_cam)
		_photo_cam.current = true
	var deck := m.deck_top()
	_photo_cam.look_at_from_position(Vector3(m.SC.x + 5.0, deck + 12.0, m.SC.z + m.BD * 0.5 + 10.0), Vector3(m.SC.x, deck + 0.4, m.SC.z - 1.0))
	_photo_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_photo_wait = 2
	_photo_k = m.k


func update_photo() -> void:
	if _photo_wait < 0:
		return
	_photo_wait -= 1
	if _photo_wait >= 0:
		return
	var img: Image = _photo_vp.get_texture().get_image()
	if img == null or img.is_empty():
		return
	var tex := ImageTexture.create_from_image(img)
	_photos[_photo_k] = tex
	m.hud.set_slab_photo(tex, "Bowen Hills · the footing" if m.bowen else "Level %d · %s" % [_photo_k + 1, Story.title(_photo_k)])
	# (test runs leave the crew's own photos alone, as they do its medals)
	if not m.autotest:
		var path := Settings.photo_path(_photo_k, m.photo_tower())
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		img.save_png(path)


## The end-of-slab report: what an engineer, the builder and the safety
## officer would pick up on, as a quality score out of 100 that pays a bonus
## on top of the points the crew earned doing the work.
func grade() -> void:
	var d: Dictionary = m.pour.defects()
	var st: Dictionary = m.line.stats
	var ratio: float = m.pour.poured / m.pour.needed()
	var rows := []
	var acc := {"score": 100.0}
	var pen := func(label: String, pts: float) -> void:
		if pts > 0.5:
			acc["score"] -= pts
			rows.append("%s   -%d%%" % [label, int(round(pts))])
	pen.call("Cold joints: %.1f%% of the slab" % (d["cold"] * 100.0), minf(30.0, d["cold"] * 300.0))
	pen.call("Not vibrated (honeycomb): %d%%" % int(d["voids"] * 100.0), minf(20.0, maxf(0.0, d["voids"] * 100.0 - 10.0) * 0.8))
	if d["bleed"] > 0.0:
		pen.call("Bleed water (over-vibrated or a wet load): %.1f%%" % (d["bleed"] * 100.0), minf(10.0, d["bleed"] * 200.0))
	var rough: float = m.pour.rough_share()
	pen.call("Went off before it was screeded: %d%%" % int(rough * 100.0), minf(15.0, maxf(0.0, rough * 100.0 - 10.0) * 0.5))
	for row in Overpour.rows(m.pour):   # (overpour's quality cost: overpour.gd)
		pen.call(row[0], row[1])
	pen.call("Line: %d burst, %d hose whip, %d blockage" % [st["bursts"], st["whips"], st["blocks"]], st["bursts"] * 15.0 + st["whips"] * 8.0 + st["blocks"] * 6.0)
	pen.call("%d bad load accepted" % st["bad_loads"], st["bad_loads"] * 10.0)
	if m.pour.out_of_seq > 0.5:
		pen.call("Poured out of sequence: %.0f m³" % m.pour.out_of_seq, minf(15.0, maxf(0.0, m.pour.out_of_seq - 4.0) * 1.5))
	var safety := []
	var spts := 0.0
	if st["unpinned"] > 0:
		safety.append("%d clamp without safety pin" % st["unpinned"])
		spts += st["unpinned"] * 10.0
	if m.climb_notes["unclipped"] > 0:
		safety.append("%d tower bolt left without its paint mark till the walk-round" % m.climb_notes["unclipped"])
		spts += m.climb_notes["unclipped"] * 8.0
	if m.climb_notes["wind"] > 0:
		safety.append("no dog-everything call in the wind")
		spts += m.climb_notes["wind"] * 8.0
	m.climb_notes = {"unclipped": 0, "wind": 0}
	if safety.size() > 0:
		pen.call("Safety: " + ", ".join(safety), spts)
	if m.pour.hand_placed > 0:
		var m2: float = m.pour.hand_placed * m.pour.dx * m.pour.dx
		pen.call("Placed by hand beyond the boom's reach: %.0f m²" % m2, minf(45.0, m2 * 0.8))
	# (the finish: concrete that went too hard before anyone got the bull float or the broom on it)
	pen.call("Went too hard for the bull float: %d%%" % int(m.finish.missed.x * 100.0), minf(4.0, m.finish.missed.x * 15.0))
	pen.call("Went too hard for the broom: %d%%" % int(m.finish.missed.y * 100.0), minf(2.0, m.finish.missed.y * 10.0))
	if m.pour_clock > DAY_LIMIT:
		pen.call("Ran past the noise curfew", 15.0)
	var quality: float = clampf(acc["score"], 0.0, 100.0)
	var bonus := int(round(quality * 6.0))
	m.score.award(null, bonus, "Slab quality bonus (%d%%)" % int(quality))
	# A quick, clean pour earns a little extra
	if m.pour_clock < DAY_LIMIT * 0.6:
		m.score.award(null, int((DAY_LIMIT * 0.6 - m.pour_clock) * 2.0), "Finished early")
	var body := []
	body.append_array(m.score.report_rows())
	if rows.size() > 0:
		body.append("")
		body.append("Quality knocked back by:")
		body.append_array(rows)
	var fin: Vector2 = m.pour.finish_shares()
	if fin.x > 0.01:
		body.append("Bull floated %d%% of the slab, broomed %d%%%s" % [int(fin.x * 100.0), int(fin.y * 100.0), " (the crew did the last of it after the pour)" if m.finish.crew_done > 0 else ""])
	var verdict := "Engineer's happy." if quality >= 85.0 else ("Passable." if quality >= 60.0 else "The builder's not impressed.")
	var was_tier: int = m.score.bot_tier
	var kit_key := "tutorial" if m.tutorial or m.bowen else ("truck" if m.kit == "truck" else "tower")
	var medal: int = m.score.finish_slab(kit_key, m.k, m.score.active_people(), quality, m.pour_clock, m._fault_slack)
	var tg: Vector2 = m.score.targets(kit_key, m.k, m.score.active_people(), m._fault_slack)
	var note := "poured in %s  ·  silver: %d%% in %s  ·  gold: %d%% in %s" % [_mmss(m.pour_clock), int(m.score.SILVER_Q), _mmss(tg.x), int(m.score.GOLD_Q), _mmss(tg.y)]
	if medal < 2:
		# (why not the next one up: one run missed silver by 0.2 s and never said so. Round 5, 8 Dec)
		var want_q: float = m.score.SILVER_Q if medal == 0 else m.score.GOLD_Q
		var want_t: float = tg.x if medal == 0 else tg.y
		var miss := []
		if quality < want_q:
			miss.append("quality %d%% short of %d%%" % [int(quality), int(want_q)])
		if m.pour_clock > want_t:
			miss.append("%.1f s over the time" % (m.pour_clock - want_t))
		if not miss.is_empty():
			note += "\n%s missed: %s" % [m.score.MEDALS[medal + 1], " and ".join(miss)]
	if m.score.bot_tier != was_tier:
		note += "\nThe bots are working at %s pace now" % m.score.MEDALS[m.score.bot_tier].to_lower()
	if not m.tutorial:
		var nr: String = m.score.next_rank_line(m.score.level)
		if nr != "":
			note += "\n" + nr
	if m.tutorial:
		# (the coach keeps it short during the pour; the facts are here)
		note += "\nDid you know? " + ("The shaft below was cast in 3 m lifts with jump forms, and the cone up top flares out to carry the tank." if m.k == Main.TUT_FIRST else "Before any concrete goes in, slurry coats the inside of the line so the concrete slides, and the washout pushes the last of it out with water.")
	m.hud.show_slab(_slab_report(quality, verdict, medal, note, rows), -1.0 if not m.crew.humans().is_empty() and not m.autotest or "report" in m._shot_only or "lastreport" in m._shot_only else 6.0)
	_save_medal(medal)
	Wallet.save()
	if m.autotest:
		print("[autotest]   footprints in the finish: %d blamed, %d forgiven" % [m.prints_n[0], m.prints_n[1]])
		m.prints_n = [0, 0]
		print("[autotest]   trades: %s" % str(m.score.by_trade))
		print("[stakes] level %d: used %.2fx, off-spec share %.2f, botches %d, rain %s" % [m.k + 1, ratio, FloorCurve.offspec(m), WorkPace.botches(), str(m.cfg["rain"])])
		print("[autotest]   level %d: +%d pts (total %d, %s), quality %.0f, medal %s in %.1fs (silver %.0f, gold %.0f, fault slack %.0f) (bots %s) | %s | %s" % [m.k + 1, m.score.level, m.score.total, m.score.rank_name(), quality, m.score.MEDALS[medal], m.pour_clock, tg.x, tg.y, m._fault_slack, m.score.MEDALS[was_tier], " | ".join(m.score.report_rows()), " | ".join(rows)])


## The slab report's contents: the medal, each hard hat's points and what
## earned them most, the crew star (the person with the most), and what's next.
func _slab_report(quality: float, verdict: String, medal: int, note: String, losses: Array) -> Dictionary:
	var crew_rows: Array = []
	var star := ""
	# (the star's earned: at least the crew's average take. A lone person used to be the
	# star every pour, even after the worst one: round 4 critics, 2 Dec)
	var avg := 0.0
	for role in UI.PICK_ORDER:
		avg += float(m.score.by_role.get(role, 0)) / UI.PICK_ORDER.size()
	var star_pts := maxi(0, int(ceil(avg)) - 1)
	for role in UI.PICK_ORDER:
		var p = m.crew.crew[role]
		var pts := int(m.score.by_role.get(role, 0))
		var why: String = m.score.top_reason(role)
		var cov := int(round(float(m.covered_t.get(role, 0.0))))
		crew_rows.append({"role": role, "trade": Trades.of_role(role), "p": p.index, "bot": p.bot, "name": p.char_name, "pts": pts, "why": why if why != "" else "Kept out of trouble",
			"covered": cov, "lh": m.lead_hand.lh_name()})
		if role == "line" and m.line.wash.clean:
			crew_rows[-1]["good"] = "Hopper hosed clean"
		if role == "hose" and m.ops.ball_caught:
			crew_rows[-1]["good"] = "Stood clear, ball in the bin"
		if not p.bot:
			crew_rows[-1]["wallet"] = int(m.score.wallet_pour.get(p.char_id, 0))
			# (and what cost them most, so a person sees their own slip)
			crew_rows[-1]["bad"] = m.score.worst_reason(role)
		# (never the star if the leading hand had to do their job for them)
		if (not p.bot or m._cam_roles.has(role)) and pts > star_pts and cov < 10:
			star_pts = pts
			star = role
	var nxt := ""
	if m.bowen:
		nxt = "Pack up: legs in, off to the next job"    # (a footing, not a tower: round 6)
	elif m.k + 1 >= m.floors():
		nxt = "Top out"
	elif m.tutorial:
		nxt = "The roof slab"
	else:
		nxt = ("Level %s" % m.level_label(m.k + 1).trim_prefix("L") if m.spire else "Level %d" % (m.k + 2)) + (" · climb day first" if (m.k + 1) in m.climb_levels() else "")
	var lvl_title := ("%s · POUR %d OF %d" % [m.level_label(m.k), m.k + 1, m.floors()]) if m.spire else "LEVEL %d" % (m.k + 1)
	return {"title": (Bowen.LABEL if m.bowen else ("WATER TOWER" if m.tutorial else lvl_title)) + " · SLAB REPORT", "points": m.score.level,
		"quality": quality, "verdict": verdict, "medal": medal, "medal_note": note, "crew": crew_rows,
		"trades": _trade_totals(crew_rows),
		"star": star, "losses": losses, "wrong": m.score.worst(3), "next": nxt, "last": m.k + 1 >= m.floors()}


## Each trade's take on the slab report, in pick order: [{id, name, pts}].
## (A trade's points are its people's and bots' jobs added up.)
func _trade_totals(crew_rows: Array) -> Array:
	var out: Array = []
	for t in Trades.POUR_TRADES:
		var pts := 0
		for r in crew_rows:
			if r["trade"] == t:
				pts += int(r["pts"])
		out.append({"id": t, "name": Trades.plural(t), "pts": pts})
	return out


## Keeps the best medal for each of the building's floors, for the site page.
## Till this save's finished a slab on the building, nothing moves on by
## itself (the site page, the toolbox talk, the slab report): first-timers
## read at their own pace and press A when they're ready.
func first_day() -> bool:
	if m.autotest:
		return false
	var m = Settings.value(m.medal_key())
	return not (m is Array and not (m as Array).is_empty())


func _save_medal(medal: int) -> void:
	if m.tutorial and not m.autotest and not bool(Settings.value("tut_done")):
		Settings.put("tut_done", true)
	if m.bowen and not m.autotest:
		Settings.put("bowen_done", true)
	if m.tutorial or m.bowen or m.autotest:
		return
	var m = Settings.value(m.medal_key())
	var arr: Array = (m as Array).duplicate() if m is Array else []
	while arr.size() <= m.k:
		arr.append(-1)
	arr[m.k] = maxi(int(arr[m.k]), medal)
	Settings.put(m.medal_key(), arr)


func _mmss(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]


func lock_slab(level: int, instant := false) -> void:
	if m.tutorial:
		var disc := MeshInstance3D.new()
		var dm := CylinderMesh.new()
		dm.top_radius = Main.TUT_R + 0.3
		dm.bottom_radius = Main.TUT_R + 0.3
		dm.height = 0.3
		dm.radial_segments = 48
		disc.mesh = dm
		disc.material_override = F.color_mat(Color("b5b6b3"))
		disc.position.y = m.FH - 0.15
		m.floor_nodes[level].add_child(disc)
		return
	if m.bowen:
		Bowen.lock(m, m.floor_nodes[level])
		return
	if m.spire:
		var lv: Dictionary = SpireSite.levels()[clampi(level, 0, SpireSite.levels().size() - 1)]
		SpireSite.floor_slab(m.floor_nodes[level], m.FH, float(lv["slab_m"]), m.FH)
		return
	var slab := F.box(Vector3(m.BW + 0.6, 0.3, m.BD + 0.6), F.color_mat(Color("b5b6b3")), Vector3(m.SC.x, m.FH - 0.15, m.SC.z))
	m.floor_nodes[level].add_child(slab)
	_other_crew_floor(level, instant)
	# The storeys under the deck are open frame (dark, no skin yet); the
	# cladding and glass follow a few floors behind, like on the real job
	m.floor_nodes[level].add_child(F.box(Vector3(m.BW - 3.0, m.FH - 0.3, m.BD - 3.0), F.color_mat(Color("3a3f45")), Vector3(m.SC.x, (m.FH - 0.3) * 0.5, m.SC.z)))
	if level >= Main.FACADE_LAG:
		_glaze(level - Main.FACADE_LAG, instant)


## The other crew's slab for `level`, and the storey of facade under it.
func _other_crew_floor(level: int, instant: bool) -> void:
	if m.tutorial:
		return
	# (round the tower crane's slot: it stands inside this wing, riverlight_deck.gd)
	var plan := RiverlightDeck.crane_cut(PackedVector2Array(Main.OTHER_WING))
	var plate := F.prism(plan, m.FH - 0.3, 0.3, F.color_mat(Color("b5b6b3")))
	m.floor_nodes[level].add_child(plate)
	var core: Array = Geometry2D.offset_polygon(plan, -1.5)
	if not core.is_empty():
		m.floor_nodes[level].add_child(F.prism(core[0], 0.0, m.FH - 0.3, F.color_mat(Color("3a3f45")), false))
	# Their concrete's in as ours is: the deck they built during our pour
	# (west_wing.gd) goes under it
	if m.west != null and level == m.k:
		m.west.pour_done()
	if _other_stacks == null:
		_other_stacks = Node3D.new()
		m.building.add_child(_other_stacks)
		# (their edge screens are part of the wrap round both wings on the rig: riverlight_wrap.gd)
	_other_stacks.position.y = m.level_y(level + 1)
	_other_stacks.visible = m.phase != "topout"


## Clad storey `level` of both wings, a few floors behind the deck, with
## the dark recessed slot where the two wings meet
func _glaze(level: int, instant: bool) -> void:
	if m.tutorial or level < 0 or level >= m.floor_nodes.size() or m.floor_nodes[level].has_node("Facade"):
		return
	var fac := F.box(Vector3(m.BW - 0.4, m.FH - 0.3, m.BD - 0.4), F.riverlight_mat(), Vector3(m.SC.x, (m.FH - 0.3) * 0.5, m.SC.z))
	fac.name = "Facade"
	fac.scale.y = 1.0 if instant else 0.01
	m.floor_nodes[level].add_child(fac)
	# (the other wing's skin starts past the link, which stays a dark slot)
	var wall := PackedVector2Array(Main.OTHER_WING).slice(1)
	wall.append(Vector2(10.7, -1.15))
	var inset: Array = Geometry2D.offset_polygon(wall, -0.2)
	if not inset.is_empty():
		var ofac := F.prism(RiverlightDeck.crane_cut(inset[0]), 0.0, m.FH - 0.3, F.riverlight_mat(), false)
		ofac.name = "OtherFacade"
		ofac.scale.y = 1.0 if instant else 0.01
		m.floor_nodes[level].add_child(ofac)
	var slot := F.box(Vector3(3.0, m.FH - 0.3, 8.0), F.color_mat(Color("2f3538")), Vector3(9.25, (m.FH - 0.3) * 0.5, -6.6))
	m.floor_nodes[level].add_child(slot)


func top_out() -> void:
	m._set_phase("topout")
	m.hud.card.visible = false
	m.hud._card_t = 0.0
	m.skyline = true
	m.flag.visible = true
	m.flag.position = m.SC + Vector3(-m.BW * 0.5 + 2.0, m.level_y(m.floors()), -m.BD * 0.5 + 2.0)
	m.confetti.position = m.SC + Vector3(0, m.level_y(m.floors()) + 2.0, 0)
	m.confetti.restart()
	m.confetti.emitting = true
	if not m.tutorial and not m.bowen:
		for i in m.floor_nodes.size():
			_glaze(i, true)
		if _other_stacks != null:
			_other_stacks.visible = false
		if m._screens != null:
			m._screens.visible = false
		_build_roof()
	var tally := [0, 0, 0]
	for m in m.score.medals:
		tally[m] += 1
	var medal_line := "Medals: %d gold · %d silver · %d bronze\n" % [tally[2], tally[1], tally[0]]
	if m.bowen:
		m.hud.show_topout(Bowen.done_text(m, medal_line), "FOOTING POURED!")
		return
	if m.tutorial:
		m.flag.position = Vector3(0, m.level_y(m.floors()), 0)
		# (round 4 onboarding critic: the end talked about jump forms the crew never touched. Now it's
		# the steps they did, and each person's job with the one real term it taught.)
		m.hud.show_topout(
			"Water tower · tutorial done\n" +
			"You ran a real pour, start to finish: slump test the load, prime the line (slurry first, then concrete), pour it bay by bay, poke the air out, screed it flat, wash out.\n\n" +
			_learned_lines() +
			"Your crew: $%s · %s\n%s%s" % [m.hud._thousands(m.score.total), m.score.rank_name(), medal_line, people_line()] +
			Settings.branded("Next: Riverlight, the real job. Start again from the pause menu and pick its card."))
		return
	var kit_line := Settings.branded("SCP kit: Putzmeister MX42 placing boom on a free-standing lattice tower, 10 sections to a 41.4 m free-stand, with SCP's self-climbing frame")
	if m.kit == "truck":
		kit_line = Settings.branded("You ran a truck boom. SCP actually used a Putzmeister MX42 placing boom on a 41.4 m free-standing lattice tower here.")
	m._topout_text = (
		Settings.branded("Riverlight, Hamilton Reach Stage 7 · completed 2018\n") +
		"11 levels · 10,000 m³ pumped · 57 m vertical pumping\n" +
		kit_line + "\n" +
		Settings.branded("Main contractor: Watpac Construction\n\n") +
		"Your crew: $%s · %s\n%s%s" % [m.hud._thousands(m.score.total), m.score.rank_name(), medal_line, people_line()] +
		"Pour it again from the pause menu · Tab to zoom further out")
	if m.spire:
		# (Spire's own words: the Riverlight lines above are that job's)
		m._topout_text = (
			Settings.branded("Spire Residences, 550 Queen St, Brisbane\n") +
			"34 pours, from the L6 transfer slab to the roof\n" +
			Settings.branded("Placing booms on masts up through the lift core, climbing with the core's jump form\n\n") +
			"Your crew: $%s · %s\n%s%s" % [m.hud._thousands(m.score.total), m.score.rank_name(), medal_line, people_line()] +
			"Pour it again from the pause menu · Tab to zoom further out")
	if m._ink_node != null:
		# (the signed square's bare concrete, left clear of the membrane)
		m._ink_node.add_child(F.box(Vector3(Main.INK_SIZE.x + 0.3, 0.012, Main.INK_SIZE.y + 0.3), F.color_mat(Color("a8a49b")), Vector3(0, -0.008, 0), false))
	m.skyline = false
	m.hud.show_album(_album())
	m.flights.start_fly()


## The finished roof of both wings: grey membrane, a white parapet, plant
## rooms, the lift overrun and rows of solar panels
func _build_roof() -> void:
	var top := m.level_y(m.floors())
	var roof := Node3D.new()
	roof.position.y = top
	m.building.add_child(roof)
	var membrane := F.color_mat(Color("a9adb1"))
	var white := F.color_mat(Color("ecebe8"))
	var plant := F.color_mat(Color("c4c9cc"))
	var solar := F.color_mat(Color("2c3e5c"))
	roof.add_child(F.box(Vector3(m.BW, 0.06, m.BD), membrane, Vector3(m.SC.x, 0.03, m.SC.z), false))
	roof.add_child(F.prism(PackedVector2Array(Main.OTHER_WING), 0.0, 0.06, membrane))
	for side in [-1.0, 1.0]:
		roof.add_child(F.box(Vector3(m.BW + 0.6, 1.1, 0.25), white, Vector3(m.SC.x, 0.55, m.SC.z + side * (m.BD * 0.5 + 0.2))))
		roof.add_child(F.box(Vector3(0.25, 1.1, m.BD + 0.6), white, Vector3(m.SC.x + side * (m.BW * 0.5 + 0.2), 0.55, m.SC.z)))
	roof.add_child(F.prism(PackedVector2Array(Main.OTHER_WING), 0.0, 1.1, white, false))
	var core := m._core_xz()
	roof.add_child(F.box(Vector3(3.0, 3.5, 3.0), plant, Vector3(m.SC.x + core.x, 1.75, m.SC.z + core.y)))
	# (the first sits back from the front corner, clear of the signatures)
	for at in [Vector3(m.SC.x - 8.0, 0, m.SC.z - 4.0), Vector3(31.0, 0, -9.0), Vector3(44.0, 0, -13.0)]:
		roof.add_child(F.box(Vector3(6.0, 2.5, 4.0), plant, at + Vector3(0, 1.25, 0)))
	for row in 3:
		for x0 in [m.SC.x + 2.0, 20.0]:
			for i in 8:
				var p := F.box(Vector3(1.0, 0.05, 1.7), solar, Vector3(x0 + i * 1.1, 0.45, (m.SC.z - 8.0 if x0 < 15.0 else -15.0) + row * 2.4), false)
				p.rotation.x = deg_to_rad(10.0)
				roof.add_child(p)


## The tutorial's end: each person, their job, and the real term it taught them.
const LEARNED := {"boom": "the placing boom: keep the hose over the bay",
	"pump": "the spike stop: kill the pump on a red needle",
	"line": "the slump test: cone, rod, measure, call it",
	"hose": "the end hose: hold it through start-up, slurry into the bin, not the slab",
	"poker": "the poker: vibrate the air out, in and out slow",
	"screed": "the screed: strike it off flat to the levels"}

func _learned_lines() -> String:
	var rows := []
	for p in m.crew.humans():
		rows.append("P%d · %s · %s" % [p.index, UI.ROLE_NAME.get(p.role, p.role), LEARNED.get(p.role, "")])
	return ("\n".join(rows) + "\n\n") if not rows.is_empty() else ""

func people_line() -> String:
	var parts := []
	for key in m.score.by_person:
		parts.append("%s %s" % [key, m.hud._thousands(m.score.by_person[key])])
	return ("Earned by you: " + " · ".join(parts) + "\n") if parts.size() > 0 else ""
