## Elbow room: two of the crew never stand inside each other. After everyone's moved each frame, any
## two people on the same level closer than a body's width are eased apart, the one with a job in
## their hands (on the hose, in the poker, on the board) moved least. Nobody's pushed off where they
## can walk. (The animator critic, round 4: "Nev and Gus stand inside each other at the hose".)
extends RefCounted

const ROOM := 0.62        # m between two people's middles
const EASE := 5.0         # how quickly they part (1/s)
const BUSY_K := 0.25      # the one working moves this much of their share

static func spread(game, delta: float) -> void:
	var people: Array = []
	for p in game.players:
		if p.visible and p.zone in ["deck", "ground"] and not (p.busy in ["rigger", "mate"]) and p.held_kind != "pipe":
			people.append(p)
	var n := people.size()
	for i in n:
		var a = people[i]
		for j in range(i + 1, n):
			var b = people[j]
			if a.zone != b.zone or absf(a.position.y - b.position.y) > 0.8:
				continue
			var d := Vector2(b.position.x - a.position.x, b.position.z - a.position.z)
			var ln := d.length()
			if ln >= ROOM:
				continue
			var dir := d / ln if ln > 0.01 else Vector2(cos(float(i + j)), sin(float(i + j)))
			var gap := (ROOM - ln) * minf(1.0, delta * EASE)
			var ka: float = BUSY_K if a.busy != "" else 1.0
			var kb: float = BUSY_K if b.busy != "" else 1.0
			var sum := ka + kb
			_nudge(game, a, -dir * gap * ka / sum)
			_nudge(game, b, dir * gap * kb / sum)


static func _nudge(game, p, by: Vector2) -> void:
	var to: Vector3 = p.position + Vector3(by.x, 0, by.y)
	if game.walk_area.walkable(to, p.zone, p):
		p.position = to
