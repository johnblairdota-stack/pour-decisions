extends RefCounted

## Where people can walk, moved out of main.gd: the deck, the pad and the
## ways between, kept clear of the trucks. `m` is the game (main.gd).

const Main := preload("res://scripts/main.gd")
const LineScript := preload("res://scripts/line.gd")
const RiverlightDeck := preload("res://scripts/riverlight_deck.gd")
const SpireSite := preload("res://scripts/spire_site.gd")

var m: Main


func _init(main: Main) -> void:
	m = main


func walkable(p: Vector3, zone: String, who = null) -> bool:
	if zone == "ground":
		var ok := (p.x >= 9.4 and p.x <= 33.5 and p.z >= -4.0 and p.z <= 12.5) or (p.x >= -9.5 and p.x <= 9.4 and p.z >= 6.9 and p.z <= 12.5)
		if m.spire:
			# Spire: Ann St's footpath and kerb lanes, off the podium's edge, round the hoist's
			# mast and the crane's
			ok = p.x >= -9.5 and p.x <= 33.5 and p.z <= LineScript.KERB_EDGE - 0.3 and p.z >= SpireSite.face_z(p.x) + 0.35
			if absf(p.x - (m.hoist_x - 1.25)) < 0.7 and absf(p.z - m.HOIST_Z) < 0.8:
				ok = false
			if m.climb != null and absf(p.x - m.climb.MAST.x) < 1.5 and absf(p.z - m.climb.MAST.z) < 1.5:
				ok = false
			if LineScript.STACK and p.x >= LineScript.LADDER_FOOT.x - 0.25 and p.x <= LineScript.LADDER_FOOT.x + 1.5 \
					and p.z >= SpireSite.mast_xz().y + 0.85 and p.z <= SpireSite.face_z(p.x) + 0.6:
				ok = true    # (the passage in through the podium to the column's ladder)
			var mz := SpireSite.mast_xz().y
			if LineScript.STACK and p.x >= LineScript.LADDER_FOOT.x - 0.25 and p.x <= LineScript.LADDER_FOOT.x + 6.5 \
					and p.z >= mz + 0.85 and p.z <= mz + 6.6:
				ok = true    # (and the ground floor's store room beside it: the winch and the parts racking)
		elif not m.tutorial and not m.bowen:
			# Riverlight's two wings come right up to the street: the west wing
			# east of x 14.3 and the east wing round the slab, with the boom
			# tower in the notch between them
			ok = (p.x >= Main.NOTCH_E - 0.1 and p.x <= 33.5 and p.z >= 1.9 and p.z <= 12.5) or (p.x >= 8.4 and p.x <= Main.NOTCH_E - 0.1 and p.z >= -1.2 and p.z <= 12.5) or (p.x >= -9.5 and p.x <= 8.4 and p.z >= 2.9 and p.z <= 12.5)
		if not ok:
			return false
		if m.kit == "tower" and not m.spire and absf(p.x - Main.LAT_X) < 1.4 and absf(p.z) < 1.4:
			return false
		for st in m.stair_towers:
			if st.visible and st.blocks(p):
				return false   # (a stair tower's footprint: you go up it from its street side)
		if m.spire and LineScript.STAIRS and p.x > LineScript.LADDER.x - 0.9 and p.x < LineScript.LADDER.x + 2.2 and p.z < LineScript.LADDER.z + 0.7:
			return false   # (the foot of the scaffold stairs)
		# The pump and its hopper (on their 45 degree line), and the racking
		var pfr: Vector2 = LineScript.in_pf(p)
		if pfr.x > -2.6 and pfr.x < 4.2 and absf(pfr.y) < 1.2:
			return false
		if m.kit == "tower" and absf(p.x - LineScript.RACKING.x) < 0.8 and absf(p.z - LineScript.RACKING.z) < LineScript.RACK_LEN * 0.5 + 0.15:
			return false
		if m.line and m.line.truck_blocks(p):
			return false
		return true
	if m.tutorial:
		# The round deck and its scaffold ring, the walkway in from its edge,
		# and the hoist landing
		if Vector2(p.x, p.z).length() <= Main.TUT_R + Main.WALK_GAP + Main.WALK_W - 0.3:
			return true
		if p.x >= 5.0 and p.x <= 11.0 and absf(p.z) <= 1.0:
			return true
		if p.x >= -7.1 and p.x <= -3.4 and p.z >= 3.4 and p.z <= 7.6:
			return true
	elif m.spire:
		# pour A and its scaffold (never into the jump form), the ladder tower's platform and the
		# hoist's landing
		if Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), SpireSite.poly("walk")):
			# (but not into the column's opening)
			var op := SpireSite.opening()
			return not (p.x > op[0].x - 0.25 and p.x < op[2].x + 0.25 and p.z > op[0].y - 0.25 and p.z < op[2].y + 0.25)
		if absf(p.x - m.hoist_x) <= 0.95 and p.z <= m.HOIST_Z - 0.75 and p.z >= SpireSite.front_z(p.x):
			return true
		return false
	elif RiverlightDeck.on and not m.bowen:
		# (round both wings and the boom tower's notch, never through the tower)
		return RiverlightDeck.walkable(p)
	elif absf(p.x - m.SC.x) <= m.BW * 0.5 + Main.WALK_GAP + Main.WALK_W - 0.3 and absf(p.z - m.SC.z) <= m.BD * 0.5 + Main.WALK_GAP + Main.WALK_W - 0.3:
		return true
	if p.x >= 7.0 and p.x <= 11.0 and absf(p.z) <= 1.0:
		return true
	if p.x >= 10.7 and p.x <= 14.2 and absf(p.z) <= 2.3:
		return true
	return false


## Nobody ever ends up inside a truck: a truck that pulls in or out over
## someone (or someone who's been pushed into one) is shuffled out to the
## nearest clear ground, so they can always get back to work.
func clear_trucks_of_people() -> void:
	if m.line == null:
		return
	for p in m.players:
		if p.zone != "ground":
			continue
		if not m.line.truck_blocks(p.position):
			continue
		var best := Vector3.INF
		for ring in range(1, 12):
			var rad := 0.4 * ring
			for k2 in 16:
				var a := TAU * k2 / 16.0
				var q: Vector3 = p.position + Vector3(cos(a), 0, sin(a)) * rad
				if walkable(q, "ground"):
					best = q
					break
			if best != Vector3.INF:
				break
		if best != Vector3.INF:
			p.position = Vector3(best.x, p.position.y, best.z)
			if m.autotest:
				print("[autotest]   moved %s out from inside a truck" % p.role)


## The box a level's walkable area sits in, for the bots' route search.
func walk_bounds(zone: String) -> Rect2:
	if zone == "deck" and m.spire:
		# (Spire: the whole of pour A's deck and its walkway, both sides of the boom tower)
		return Rect2(m.SC.x - m.BW * 0.5 - 2.0, m.SC.z - m.BD * 0.5 - 2.0, m.BW + 4.0, 2.6 - (m.SC.z - m.BD * 0.5 - 2.0))
	if zone == "deck" and RiverlightDeck.on and not m.tutorial and not m.bowen:
		return RiverlightDeck.bounds()
	if zone == "deck":
		var x0 := m.SC.x - m.BW * 0.5 - 2.0
		return Rect2(x0, m.SC.z - m.BD * 0.5 - 2.0, Main.LAT_X + 2.6 - x0, m.BD + 4.0)
	if m.spire and LineScript.STACK:
		# (and the passage in under the podium to the column's ladder)
		var z0 := SpireSite.mast_xz().y + 0.5
		return Rect2(-9.6, z0, 43.6, 13.1 - z0)
	return Rect2(-9.6, -4.5, 43.6, 17.6)
