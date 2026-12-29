extends RefCounted

## Spire's fly-past after the top-out (Riverlight's comes up the river behind a CityCat:
## open_flights.gd). Spire stands in the CBD with towers all round, so the camera stays over
## Ann St, the open side (the game's +z), close in to the tower's face: it starts low over the
## street looking up the face, climbs it while it swings round towards the signed corner, and
## lands over the signatures at 18 s like Riverlight's. Any A skips it, the same as there.

## [s, camera, as an offset from the slab's centre (x along Ann St, y as a share of the roof's
## height, z out over Ann St)]. The z stays inside the street: past about 34 m are the buildings
## on the far side.
const KEYS := [[0.0, Vector3(-46.0, 0.12, 30.0)], [6.0, Vector3(-30.0, 0.45, 31.0)],
	[12.0, Vector3(-6.0, 0.92, 29.0)], [18.0, Vector3.ZERO]]
const ROOF_UP := 18.0      # m over the roof at 12 s, so the last swing in looks down on it


## Where the camera is t s in (game coordinates).
static func point(game, t: float) -> Vector3:
	var top: float = game.level_y(game.floors())
	var keys := []
	for k in KEYS:
		var o: Vector3 = k[1]
		keys.append(game.SC + Vector3(o.x, game.base_y + (top - game.base_y) * o.y, o.z))
	keys[2] = keys[2] + Vector3(0.0, ROOF_UP * 0.5, 0.0)
	keys[keys.size() - 1] = game.slab_sign.ink_centre() + Vector3(-2.5, 10.0, 7.0)
	var i := 0
	while i < KEYS.size() - 2 and t > float(KEYS[i + 1][0]):
		i += 1
	var u := clampf((t - float(KEYS[i][0])) / (float(KEYS[i + 1][0]) - float(KEYS[i][0])), 0.0, 1.0)
	var p0: Vector3 = keys[maxi(0, i - 1)]
	var p1: Vector3 = keys[i]
	var p2: Vector3 = keys[i + 1]
	var p3: Vector3 = keys[mini(keys.size() - 1, i + 2)]
	# (Catmull-Rom, so it never stops dead at a key)
	var u2 := u * u
	var u3 := u2 * u
	return 0.5 * (2.0 * p1 + (p2 - p0) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u2 + (3.0 * p1 - p0 - 3.0 * p2 + p3) * u3)


## What it looks at: up the tower's face, then onto the signatures.
static func look(game, t: float) -> Vector3:
	var top: float = game.level_y(game.floors())
	var face: Vector3 = game.SC + Vector3(0.0, lerpf(game.base_y + (top - game.base_y) * 0.45, top, smoothstep(0.0, 12.0, t)), game.BD * 0.5)
	return face.lerp(game.slab_sign.ink_centre(), smoothstep(12.0, 17.0, t))
