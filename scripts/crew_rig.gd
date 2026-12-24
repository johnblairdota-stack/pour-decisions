extends Node
## The crew's knees and hips. Everything that poses a person (walking, climbing, crouching) only turns
## LegL and LegR at the hip, or drops the whole body for a crouch. This reads those after they're done
## each frame, bends the knees to suit, and settles the hips so a boot stays on the ground.
## One per person, made by factory.gd chibi().

const THIGH := 0.457        # hip to knee, knee to the sole (tools/blender/crew.py)
const SHIN := 0.55
const LEG := THIGH + SHIN
const MAX_DROP := 0.13      # (past this they're climbing or sitting, not walking)

var _legs: Array = []       # [leg, knee]
var _body: Array = []       # [node, its own height]: everything that rides on the hips
var _head: Node3D
var _head_y := 0.0          # where the pose put the head, and where this left it
var _head_set := INF
var _drop := 0.0

func _ready() -> void:
	process_priority = 90
	var root := get_parent() as Node3D
	for s in ["L", "R"]:
		var leg := root.get_node_or_null("Leg" + s) as Node3D
		if leg != null:
			_legs.append([leg, leg.get_node("Knee" + s)])
	_head = root.get_node_or_null("Head") as Node3D
	take_hold()

## Everything that rides on the hips, back at its own height: they're about to change some of it (factory.gd dress()).
func let_go() -> void:
	for b in _body:
		(b[0] as Node3D).position.y = float(b[1])
	_body.clear()
	_drop = 0.0

## ...and found again after.
func take_hold() -> void:
	_body.clear()
	var root := get_parent() as Node3D
	for c in root.get_children():
		if c is Node3D and c != _head and (String(c.name).begins_with("Leg") or String(c.name).begins_with("Arm")
				or String(c.name).begins_with("Fit_") or String(c.name).begins_with("Kit_")):
			_body.append([c, (c as Node3D).position.y])

func _process(_delta: float) -> void:
	var root := get_parent() as Node3D
	if not root.is_visible_in_tree() or _legs.size() < 2:
		return
	# (rest_y: where it stands when it's hung off its hips instead of its feet, as off the clock. explore.gd)
	var crouch := clampf(float(root.get_meta("rest_y", 0.0)) - root.position.y, 0.0, 0.6)
	var reach := 0.0
	var sitting := true
	for l in _legs:
		var t: float = (l[0] as Node3D).rotation.x
		var k: float
		if crouch > 0.03:
			# Down on their haunches: the shin makes up what the thigh leaves
			k = -t + acos(clampf((LEG - crouch - THIGH * cos(t)) / SHIN, -1.0, 1.0))
		elif t > 0.0:
			k = t * 1.15        # the trailing leg, heel coming up
		else:
			k = 0.06 + maxf(0.0, -t - 0.45) * 1.25      # out in front it's near straight; a high step hangs the shin
		k = clampf(k, 0.0, 2.3)
		(l[1] as Node3D).rotation.x = k
		reach = maxf(reach, THIGH * cos(t) + SHIN * cos(t + k))
		if t > -0.8:
			sitting = false
	var drop := 0.0 if sitting else clampf(LEG - crouch - reach, 0.0, MAX_DROP)
	if _head != null and not is_equal_approx(_head.position.y, _head_set):
		_head_y = _head.position.y      # (someone's posed it since)
	if is_equal_approx(drop, _drop) and is_equal_approx(_head_set, _head_y - drop):
		return
	_drop = drop
	for b in _body:
		(b[0] as Node3D).position.y = float(b[1]) - drop
	if _head != null:
		_head_set = _head_y - drop
		_head.position.y = _head_set
