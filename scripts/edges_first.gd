## Edges first, up to the pink nail, then the gap between: how the boom operator on the Bowen Hills
## footing told the line hand to pour it (John was there, 1 Dec 2026). The concrete goes along the
## forms first, up to the height the pink nails mark, and only then into the middle.
##
## pour.gd asks this (pour.rule) where concrete's wanted: the band along the forms until it's up to
## the nail, then anywhere. Concrete put in the middle before the edges are up counts as out of
## sequence on the slab report. bowen.gd turns it on.
extends RefCounted

const BAND := 0.7          # m in from the forms that counts as the edge
const UP_SHARE := 0.9      # this much of the edge band up to the nail and the edges are done
const TELL_GAP := 6.0      # s between "edges first" reminders
const SLOP := 0.6          # m past the band the splash and the flow can't help going: not out of sequence

var game
var pour
var band := PackedByteArray()   # 1 in the band along the forms
var n_band := 0
var _deep := PackedByteArray()  # 1 well into the middle (past the band and the slop)
var up := false                 # the edges are up to the nail: the middle's open
var _t := 0.0
var _told_t := -99.0
var _say_at := -1.0      # game s left until the plan is said, after the first concrete
var _started := false

func _init(g) -> void:
	game = g
	pour = g.pour
	band = _within(maxi(1, int(round(BAND / pour.dx))))
	for v in band:
		n_band += v
	var near := _within(int(round((BAND + SLOP) / pour.dx)))
	_deep.resize(near.size())
	for i in near.size():
		_deep[i] = 1 if pour.mask[i] == 1 and near[i] == 0 else 0

## 1 for each slab cell within `k` cells of the forms.
func _within(k: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(pour.NX * pour.NZ)
	for iz in pour.NZ:
		for ix in pour.NX:
			var i: int = iz * pour.NX + ix
			if pour.mask[i] == 0:
				continue
			var near := false
			for oz in range(-k, k + 1):
				for ox in range(-k, k + 1):
					if ox * ox + oz * oz > k * k:
						continue
					var jx: int = ix + ox
					var jz: int = iz + oz
					if jx < 0 or jz < 0 or jx >= pour.NX or jz >= pour.NZ or pour.mask[jz * pour.NX + jx] == 0:
						near = true
						break
				if near:
					break
			if near:
				out[i] = 1
	return out

## The level the nail marks (the slab's finished height), less a little for the screed to take.
func full() -> float:
	return pour.SLAB * 0.85

func in_band(local: Vector3) -> bool:
	var i := _cell_of(local)
	return i >= 0 and band[i] == 1

func _cell_of(local: Vector3) -> int:
	var ix := int((local.x + pour.bw * 0.5) / pour.dx)
	var iz := int((local.z + pour.bd * 0.5) / pour.dx)
	if ix < 0 or ix >= pour.NX or iz < 0 or iz >= pour.NZ:
		return -1
	return iz * pour.NX + ix

## Share of the edge band that's up to the nail.
func share_up() -> float:
	if n_band == 0:
		return 1.0
	var ok := 0
	var f := full()
	for i in band.size():
		if band[i] == 1 and pour.h[i] >= f:
			ok += 1
	return float(ok) / float(n_band)

## Is concrete wanted in cell `i` now?
func wanted(i: int) -> bool:
	return up or band[i] == 1

## Where the hose should go next while the edges are going up: the lowest spot along the forms,
## the nearest of them to the hose. INF once the edges are up (then the pour's own plan runs).
func next_point(from: Vector3) -> Vector3:
	if up:
		return Vector3(INF, 0, 0)
	var f := full()
	var best := 1e9
	var bi := -1
	for i in band.size():
		if band[i] == 0 or pour.reach[i] == 0 or pour.h[i] >= f:
			continue
		var score: float = pour.h[i]
		if from.x != INF:
			score += 0.03 * pour.cell_center(i).distance_to(Vector3(from.x, 0, from.z))
		if score < best:
			best = score
			bi = i
	if bi < 0:
		return Vector3(INF, 0, 0)
	return pour.cell_center(bi)

## Concrete out of the hose at `local`: into the middle before the edges are up is out of sequence.
func placed(local: Vector3, volume: float) -> void:
	if not _started:
		_started = true
		# (said once the "Line primed" call has had its turn, not on top of it: round 6 bowen_hopper,
		# the two covered each other at the moment the concrete first came)
		_say_at = 3.2
	if up:
		return
	var i := _cell_of(local)
	if i < 0 or _deep[i] == 0:
		return
	pour.out_of_seq += volume
	var now := Time.get_ticks_msec() * 0.001
	if now - _told_t > TELL_GAP:
		_told_t = now
		game.pop("edges first: up to the pink nail", pour.global_position + local + Vector3(0, 1.2, 0), Color("ff4fa3"))

func step(dt: float) -> void:
	if _say_at > 0.0:
		_say_at -= dt
		if _say_at <= 0.0:
			game.hud.toast("Edges first: along the forms up to the pink nails, then fill the gap between", 3.0)
	if up:
		return
	_t += dt
	if _t < 0.5:
		return
	_t = 0.0
	if share_up() >= UP_SHARE:
		up = true
		game.hud.toast("Edges are up to the pink nails: now fill the gap between", 2.4)
		game.sfx.hit("ding")
