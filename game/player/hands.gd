class_name Hands
extends Node3D
## The arms in front of the camera and the tool in them. Punches are
## Quaternius' animation clips as they come. A tool goes through three set
## poses, so it always crosses the middle of the view when it lands, and the
## arm is bent to follow it.

const PUNCHES := {
	"bare_hands": [["Punch_Jab", 0.15], ["Punch_Cross", 0.18]],
	"work_gloves": [["Punch_Jab", 0.15], ["Punch_Cross", 0.18], ["Melee_Hook", 0.27]],
}
const REST := "Punch_Jab"
## Where the right shoulder is, seen from the camera, and which way (as the
## body sees it) the elbow points.
const SHOULDER := Vector3(0.24, -0.36, -0.08)
const ELBOW := Vector3(-0.75, -0.65, -0.1)
## A frame with the right hand closed round a handle.
const GRIP := ["Sword_Regular_A", 0.25]
## Where the tool is, seen from the camera: where the hand holds it, then how
## it's turned (degrees), at rest, drawn back and landing.
const POSES := [
	[Vector3(0.30, -0.33, -0.56), Vector3(-14, 0, 12)],
	[Vector3(0.36, -0.10, -0.46), Vector3(34, 0, -14)],
	[Vector3(0.12, -0.24, -0.60), Vector3(-74, 0, 10)],
]
## When in a tool's swing it lands, as a share of it, and the longest that takes.
const LANDS := 0.42
const LANDS_BY := 0.42

var _player: AnimationPlayer
var _arms: Node3D
var _skeleton: Skeleton3D
var _mesh: MeshInstance3D
var _grip: BoneAttachment3D
var _tool: MeshInstance3D
var _held := ""
var _turn := 0
var _jolt := 0.0
## The right arm's three bones as the grip pose has them.
var _rest: Array[Transform3D] = []
var _swing := -1.0
var _lands_in := 0.3


func _ready() -> void:
	_arms = (load("res://assets/people/arms.glb") as PackedScene).instantiate()
	add_child(_arms)
	_skeleton = _arms.find_children("*", "Skeleton3D", true, false)[0]
	_mesh = _arms.find_children("*", "MeshInstance3D", true, false)[0]
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.extra_cull_margin = 4.0
	_player = AnimationPlayer.new()
	_skeleton.get_parent().add_child(_player)
	_player.add_animation_library("", load("res://assets/people/clips.res"))
	_grip = BoneAttachment3D.new()
	_skeleton.add_child(_grip)
	_grip.bone_name = "hand_r"
	_tool = MeshInstance3D.new()
	_tool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_grip.add_child(_tool)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func hold(id: String) -> void:
	if id == _held:
		return
	_held = id
	for s in _mesh.mesh.get_surface_count():
		var part := _mesh.mesh.surface_get_material(s).resource_name
		_mesh.set_surface_override_material(s, Mats.of("gloves" if part == "hands" and id != "bare_hands" else part))
	_swing = -1.0
	_tool.visible = not PUNCHES.has(id)
	if PUNCHES.has(id):
		_show_left(true)
		_pose(REST, 0.0)
		return
	_tool.mesh = Kit.mesh("res://assets/tools/%s.glb" % id)
	_pose(GRIP[0], GRIP[1])
	_show_left(false)
	_skeleton.force_update_all_bone_transforms()
	_tool.transform = _fist()
	_rest = [_skeleton.get_bone_global_pose(_skeleton.find_bone("upperarm_r")),
		_skeleton.get_bone_global_pose(_skeleton.find_bone("lowerarm_r")), _skeleton.get_bone_global_pose(_skeleton.find_bone("hand_r"))]
	reach(tool_pose(99.0))


## Where a handle goes in the closed right hand, seen from its bone: through
## the curl of the fingers, thumb end up, knuckles towards the working face.
func _fist() -> Transform3D:
	var at := func(bone: String) -> Vector3:
		var hand := _skeleton.get_bone_global_pose(_skeleton.find_bone("hand_r"))
		return hand.affine_inverse() * _skeleton.get_bone_global_pose(_skeleton.find_bone(bone)).origin
	var middle := Vector3.ZERO
	for b: String in ["middle_01_r", "middle_02_r", "middle_03_r", "ring_01_r", "ring_02_r", "ring_03_r"]:
		middle += at.call(b) / 6.0
	var up: Vector3 = (at.call("index_02_r") - at.call("pinky_02_r")).normalized()
	var out: Vector3 = at.call("middle_01_r")
	var side := up.cross(out).normalized()
	return Transform3D(Basis(side, up, side.cross(up)), middle)


func _show_left(on: bool) -> void:
	_skeleton.set_bone_pose_scale(_skeleton.find_bone("clavicle_l"), Vector3.ONE if on else Vector3.ONE * 0.001)


## Swings, taking `every` seconds in all. Returns how long until it lands.
func swing(every: float) -> float:
	if not PUNCHES.has(_held):
		_swing = 0.0
		_lands_in = minf(every * LANDS, LANDS_BY)
		return _lands_in
	var clips: Array = PUNCHES[_held]
	var c: Array = clips[_turn % clips.size()]
	_turn += 1
	var speed := maxf(1.0, _player.get_animation(c[0]).length / every * 0.92)
	_player.stop()
	_player.play(c[0], 0.05, speed)
	return c[1] / speed


## The knock back up the arms when something gives, or doesn't.
func jolt(amount: float) -> void:
	_jolt = maxf(_jolt, amount)


func _pose(clip: String, at: float) -> void:
	_player.play(clip)
	_player.seek(at, true)
	_player.pause()


## Puts the tool at `tool`, seen from the camera, and bends the arm to it.
func reach(tool: Transform3D) -> void:
	var face := Basis(Vector3.UP, PI)
	_arms.transform = Transform3D(face, SHOULDER - face * _rest[0].origin)
	var hand := _arms.transform.affine_inverse() * tool * _tool.transform.affine_inverse()
	var upper := _rest[0].origin.distance_to(_rest[1].origin)
	var lower := _rest[1].origin.distance_to(_rest[2].origin)
	var to := hand.origin - _rest[0].origin
	var far := to.length()
	var most := (upper + lower) * 0.985
	if far > most:
		# Lean in rather than let go.
		var lean := to.normalized() * (far - most)
		_arms.translate_object_local(lean)
		hand.origin -= lean
		to -= lean
		far = most
	var along := (upper * upper - lower * lower + far * far) / (2.0 * far)
	var out := sqrt(maxf(0.0, upper * upper - along * along))
	var dir := to.normalized()
	var pole := (ELBOW - dir * ELBOW.dot(dir)).normalized()
	var elbow := _rest[0].origin + dir * along + pole * out
	var first := Basis(Quaternion((_rest[1].origin - _rest[0].origin).normalized(), (elbow - _rest[0].origin).normalized()))
	var second := Basis(Quaternion((_rest[2].origin - _rest[1].origin).normalized(), (hand.origin - elbow).normalized()))
	_skeleton.set_bone_global_pose(_skeleton.find_bone("upperarm_r"), Transform3D(first * _rest[0].basis, _rest[0].origin))
	_skeleton.set_bone_global_pose(_skeleton.find_bone("lowerarm_r"), Transform3D(second * _rest[1].basis, elbow))
	_skeleton.set_bone_global_pose(_skeleton.find_bone("hand_r"), hand)


func _process(delta: float) -> void:
	_jolt = move_toward(_jolt, 0.0, delta * 4.0)
	var knock := Vector3(0, 0.02, 0.06) * _jolt
	if PUNCHES.has(_held):
		_arms.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, -1.585, 0.06) + knock)
		if not _player.is_playing() and _player.assigned_animation != REST:
			_pose(REST, 0.0)
		return
	var x := _at(POSES[0])
	if _swing >= 0.0:
		_swing += delta
		x = tool_pose(_swing)
		if _swing > _lands_in * 2.6:
			_swing = -1.0
	reach(Transform3D(Basis.IDENTITY, knock) * x)


## Where the tool is `t` seconds into a swing.
func tool_pose(t: float) -> Transform3D:
	var back := _lands_in * 0.6
	if t < back:
		return _between(0, 1, ease(t / back, -1.8))
	if t < _lands_in:
		return _between(1, 2, ease((t - back) / (_lands_in - back), 2.4))
	return _between(2, 0, ease(clampf((t - _lands_in * 1.15) / (_lands_in * 1.45), 0.0, 1.0), -2.0))


func _between(a: int, b: int, k: float) -> Transform3D:
	return _at([POSES[a][0].lerp(POSES[b][0], k), POSES[a][1].lerp(POSES[b][1], k)])


static func _at(pose: Array) -> Transform3D:
	var turn: Vector3 = pose[1]
	return Transform3D(Basis.from_euler(turn * PI / 180.0) * Basis(Vector3.UP, PI), pose[0])
