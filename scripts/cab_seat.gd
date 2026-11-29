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
