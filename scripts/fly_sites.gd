## Where a fly-in film's cameras are in the game (scripts/fly_film.gd). A film's cameras are in the
## Brisbane model's own metres (x east, y north of Spire's origin, z AHD: tools/blender/spire/
## render_film.py); each site here turns those into its own game metres. (Spire's is main._spire_local.)
extends RefCounted

## Riverlight: the game's map frame (data/riverlight_osm.json: x west, z north, turned 14.4 degrees,
## its origin at Riverlight's centroid), then main.REAL_ORIGIN, and the ground at AHD 3.5.
const RL_AT := Vector2(5404.10, 2140.61)     # Riverlight's centroid, the model's metres
const RL_TURN := 14.4                        # degrees
const RL_ORIGIN := Vector3(-15.8, 0, 9.5)    # main.REAL_ORIGIN
const RL_DATUM := 3.5                        # m AHD at the game's y = 0 (data/terrain.json)

static func riverlight(p: Vector3) -> Vector3:
	var e := p.x - RL_AT.x
	var n := p.y - RL_AT.y
	var a := deg_to_rad(RL_TURN)
	return Vector3(-(e * cos(a) - n * sin(a)), p.z - RL_DATUM, e * sin(a) + n * cos(a)) - RL_ORIGIN
