class_name Hands
extends Node3D
## The arms in front of the camera and the tool in them. Punches are
## Quaternius' animation clips as they come. A tool goes through three set
## poses, so it always crosses the middle of the view when it lands, and the
## arm is bent to follow it.

const PUNCHES := {
	"bare_hands": [["Punch_Jab", 0.15], ["Punch_Cross", 0.18]],
	"work_gloves": [["Punch_Jab", 0.15], ["Punch_Cross", 0.18], ["Melee_Hook", 0.27]],
	"knuckle_rig": [["Punch_Jab", 0.15], ["Punch_Cross", 0.18], ["Melee_Hook", 0.27]],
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
## How a gun sits, at the hip and aimed: the same terms, but level. The tools
## you hold against things go the same way, resting and working.
const GUN_POSES := {
	"pistol": [[Vector3(0.17, -0.17, -0.50), Vector3(1, 3, 0)], [Vector3(0.0, -0.092, -0.44), Vector3.ZERO]],
	"shotgun": [[Vector3(0.16, -0.19, -0.36), Vector3(1, 3, 0)], [Vector3(0.0, -0.105, -0.30), Vector3.ZERO]],
	"assault_rifle": [[Vector3(0.16, -0.21, -0.40), Vector3(1, 3, 0)], [Vector3(0.0, -0.155, -0.34), Vector3.ZERO]],
	"long_rifle": [[Vector3(0.17, -0.22, -0.36), Vector3(1, 3, 0)], [Vector3(0.0, -0.135, -0.30), Vector3.ZERO]],
	"angle_grinder": [[Vector3(0.22, -0.27, -0.44), Vector3(4, 8, 6)], [Vector3(0.07, -0.19, -0.56), Vector3(-4, 6, 4)]],
	"demolition_hammer": [[Vector3(0.19, -0.33, -0.34), Vector3(-2, 8, 0)], [Vector3(0.12, -0.28, -0.44), Vector3(6, 7, 0)]],
}
## Where the left hand holds a long gun, from the grip and pointing ahead, and
## where each gun's muzzle is.
const FORE_END := {"shotgun": Vector3(0, 0.005, 0.36), "assault_rifle": Vector3(0, 0.075, 0.33), "long_rifle": Vector3(0, 0.055, 0.34),
	"angle_grinder": Vector3(0, 0.15, 0.2), "demolition_hammer": Vector3(0, 0.2, 0.33)}
## How far round the fore-end that hand is, so the wrist doesn't twist.
const FORE_TURN := TAU * 2.0 / 3.0
const MUZZLES := {"pistol": Vector3(0, 0.05, 0.2), "shotgun": Vector3(0, 0.07, 0.68), "assault_rifle": Vector3(0, 0.11, 0.6), "long_rifle": Vector3(0, 0.08, 0.96)}
## The punch a wound-up fist throws, how far into it the hand is right back,
## and when it lands.
const HOOK := ["Melee_Hook", 0.04, 0.27]
const CARRY := ["Walk_Carry_Loop", 0.0]
## How much higher the arms are while carrying, and right back for a punch.
const CARRY_UP := 0.34
const WOUND_UP := 0.13
## When in a tool's swing it lands, as a share of it, and the longest that takes.
const LANDS := 0.42
const LANDS_BY := 0.42

var _player: AnimationPlayer
var _arms: Node3D
var _skeleton: Skeleton3D
var _mesh: MeshInstance3D
var _grip: BoneAttachment3D
var _tool: MeshInstance3D
var _left: MeshInstance3D        ## The left hand's, for tools that come in pairs.
var _held := ""
var _fitted := []
var _turn := 0
var _jolt := 0.0
## The right arm's three bones as the grip pose has them.
var _rest: Array[Transform3D] = []
var _left_fist := Transform3D.IDENTITY
var _rest_left: Array[Transform3D] = []
var _wound := 0.0          ## How far back a heavy swing is, 0 to 1.
var _carrying := false
var _aim := 0.0
var aiming := false
var _kick := 0.0
var _reload := 0.0
var _reload_time := 1.0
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
	var other := BoneAttachment3D.new()
	_skeleton.add_child(other)
	other.bone_name = "hand_l"
	_left = MeshInstance3D.new()
	_left.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	other.add_child(_left)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func hold(id: String) -> void:
	if id == _held:
		return
	_held = id
	_swing = -1.0
	_wound = 0.0
	_carrying = false
	_aim = 0.0
	_reload = 0.0
	_tool.visible = id == "knuckle_rig" or not PUNCHES.has(id)
	_left.visible = id == "knuckle_rig"
	if PUNCHES.has(id):
		_show_left(true)
		_pose(REST, 0.0)
		if _left.visible:
			_skeleton.force_update_all_bone_transforms()
			_tool.mesh = Kit.mesh("res://assets/tools/%s.glb" % id)
			_left.mesh = _tool.mesh
			_tool.transform = _fist()
			_left.transform = _fist("_l")
		return
	_tool.mesh = Kit.mesh("res://assets/tools/%s.glb" % id)
	_pose(GRIP[0], GRIP[1])
	_show_left(false)
	_skeleton.force_update_all_bone_transforms()
	_tool.transform = _fist()
	_rest = _arm("_r")
	if FORE_END.has(id):
		_show_left(true)
		# The left hand has no closed pose of its own, so it copies the right's.
		for b in _skeleton.get_bone_count():
			var bone := _skeleton.get_bone_name(b)
			if bone.ends_with("_r") and bone.get_slice("_", 0) in ["thumb", "index", "middle", "ring", "pinky"]:
				_skeleton.set_bone_pose_rotation(_skeleton.find_bone(bone.trim_suffix("_r") + "_l"), _skeleton.get_bone_pose_rotation(b))
		_skeleton.force_update_all_bone_transforms()
		_rest_left = _arm("_l")
		_left_fist = _fist("_l")
	reach(_at(GUN_POSES[id][0]) if GUN_POSES.has(id) else tool_pose(99.0))


## Paints the gloves and the tool for the tune-ups they've had. True if that changed.
func fit(gloves: int, tool: int) -> bool:
	var key := [_held, gloves, tool]
	if key == _fitted:
		return false
	var newer: bool = not _fitted.is_empty() and _fitted[0] == _held
	_fitted = key
	for s in _mesh.mesh.get_surface_count():
		var part := _mesh.mesh.surface_get_material(s).resource_name
		_mesh.set_surface_override_material(s, Mats.tuned("gloves", gloves) if part == "hands" and _held != "bare_hands" else Mats.of(part))
	if _tool.visible and _tool.mesh:    # Machines have none: see Machine.
		for s in _tool.mesh.get_surface_count():
			_tool.set_surface_override_material(s, Mats.tuned(_names(_tool.mesh, s), tool))
			if _left.visible:
				_left.set_surface_override_material(s, _tool.get_surface_override_material(s))
	return newer


static func _names(mesh: Mesh, s: int) -> String:
	return str(Mats.name_of(mesh.surface_get_material(s)))


func _arm(side: String) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for b: String in ["upperarm", "lowerarm", "hand"]:
		out.append(_skeleton.get_bone_global_pose(_skeleton.find_bone(b + side)))
	return out


## Where a handle goes in a closed hand, seen from its bone: through
## the curl of the fingers, thumb end up, knuckles towards the working face.
func _fist(side_of := "_r") -> Transform3D:
	var at := func(bone: String) -> Vector3:
		var hand := _skeleton.get_bone_global_pose(_skeleton.find_bone("hand" + side_of))
		return hand.affine_inverse() * _skeleton.get_bone_global_pose(_skeleton.find_bone(bone + side_of)).origin
	var middle := Vector3.ZERO
	for b: String in ["middle_01", "middle_02", "middle_03", "ring_01", "ring_02", "ring_03"]:
		middle += at.call(b) / 6.0
	var up: Vector3 = (at.call("index_02") - at.call("pinky_02")).normalized()
	var out: Vector3 = at.call("middle_01")
	var side := up.cross(out).normalized()
	return Transform3D(Basis(side, up, side.cross(up)), middle)


func _show_left(on: bool) -> void:
	_skeleton.set_bone_pose_scale(_skeleton.find_bone("clavicle_l"), Vector3.ONE if on else Vector3.ONE * 0.001)


## Swings, taking `every` seconds in all. Returns how long until it lands.
func swing(every: float) -> float:
	var wound := _wound > 0.0
	_wound = 0.0
	if not PUNCHES.has(_held):
		_lands_in = minf(every * LANDS, LANDS_BY)
		_swing = _lands_in * 0.6 if wound else 0.0    # A heavy one is already back.
		return _lands_in - _swing
	if wound:
		_player.play(HOOK[0])
		_player.seek(HOOK[1], true)
		return HOOK[2] - HOOK[1]
	var clips: Array = PUNCHES[_held]
	var c: Array = clips[_turn % clips.size()]
	_turn += 1
	var speed := maxf(1.0, _player.get_animation(c[0]).length / every * 0.92)
	_player.stop()
	_player.play(c[0], 0.05, speed)
	return c[1] / speed


## Draws back for a heavy swing: 0 not at all, 1 all the way.
func wind(amount: float) -> void:
	_wound = amount
	if amount > 0.0 and PUNCHES.has(_held):
		_pose(HOOK[0], HOOK[1] * ease(minf(1.0, amount * 2.0), 0.6))


func carry(on: bool) -> void:
	if on != _carrying:
		_carrying = on
		_wound = 0.0
		_pose(CARRY[0] if on else REST, CARRY[1] if on else 0.0)


## Both hands flung forward.
func throw() -> void:
	_carrying = false
	_player.play("OverhandThrow", 0.05, 1.6)
	_player.seek(0.3, true)


func kick(amount: float) -> void:
	_kick = maxf(_kick, amount)


func reload(seconds: float) -> void:
	_reload = seconds
	_reload_time = seconds


## Where shots seem to come from, in the world.
func muzzle() -> Vector3:
	return _tool.global_transform * MUZZLES.get(_held, Vector3.ZERO)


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
	var most := (_rest[0].origin.distance_to(_rest[1].origin) + _rest[1].origin.distance_to(_rest[2].origin)) * 0.985
	var over := hand.origin - _rest[0].origin
	if over.length() > most:
		# Lean in rather than let go.
		var lean := over.normalized() * (over.length() - most)
		_arms.translate_object_local(lean)
		hand.origin -= lean
	_bend("_r", _rest, hand, ELBOW)
	if FORE_END.has(_held):
		# Round the fore-end with the thumb ahead.
		var under := Transform3D(Basis(Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)), FORE_END[_held]) * Transform3D(Basis(Vector3.UP, FORE_TURN), Vector3.ZERO)
		_bend("_l", _rest_left, _arms.transform.affine_inverse() * tool * under * _left_fist.affine_inverse(), ELBOW * Vector3(-1, 1, 1))


## Puts a hand at `hand`, in the skeleton's space, elbow towards `out_to`.
func _bend(side: String, rest: Array[Transform3D], hand: Transform3D, out_to: Vector3) -> void:
	var upper := rest[0].origin.distance_to(rest[1].origin)
	var lower := rest[1].origin.distance_to(rest[2].origin)
	var to := hand.origin - rest[0].origin
	var far := minf(to.length(), (upper + lower) * 0.995)
	var along := (upper * upper - lower * lower + far * far) / (2.0 * far)
	var out := sqrt(maxf(0.0, upper * upper - along * along))
	var dir := to.normalized()
	var pole := (out_to - dir * out_to.dot(dir)).normalized()
	var elbow := rest[0].origin + dir * along + pole * out
	var first := Basis(Quaternion((rest[1].origin - rest[0].origin).normalized(), (elbow - rest[0].origin).normalized()))
	var second := Basis(Quaternion((rest[2].origin - rest[1].origin).normalized(), (hand.origin - elbow).normalized()))
	_skeleton.set_bone_global_pose(_skeleton.find_bone("upperarm" + side), Transform3D(first * rest[0].basis, rest[0].origin))
	_skeleton.set_bone_global_pose(_skeleton.find_bone("lowerarm" + side), Transform3D(second * rest[1].basis, elbow))
	_skeleton.set_bone_global_pose(_skeleton.find_bone("hand" + side), hand)


func _process(delta: float) -> void:
	_jolt = move_toward(_jolt, 0.0, delta * 4.0)
	_kick = move_toward(_kick, 0.0, delta * 6.0)
	_reload = maxf(0.0, _reload - delta)
	_aim = move_toward(_aim, 1.0 if aiming else 0.0, delta * 7.0)
	# All the way back, it trembles.
	var strain := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * (0.002 if _wound >= 1.0 else 0.0)
	var knock := Vector3(0, 0.02, 0.06) * _jolt + strain
	if PUNCHES.has(_held):
		_arms.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, -1.585 + (CARRY_UP if _carrying else WOUND_UP * _wound), 0.06 + 0.04 * _wound) + knock)
		if not _player.is_playing() and _wound <= 0.0 and not _carrying and _player.assigned_animation != REST:
			_pose(REST, 0.0)
		return
	if GUN_POSES.has(_held):
		reach(_gun_pose(knock))
		return
	var x := _at(POSES[0])
	if _wound > 0.0:
		x = _between(0, 1, ease(_wound, 0.5) * 1.12)
	elif _swing >= 0.0:
		_swing += delta
		x = tool_pose(_swing)
		if _swing > _lands_in * 2.6:
			_swing = -1.0
	reach(Transform3D(Basis.IDENTITY, knock) * x)


func _gun_pose(knock: Vector3) -> Transform3D:
	var p: Array = GUN_POSES[_held]
	var k := ease(_aim, -1.6)
	var down := sin(PI * clampf(_reload / _reload_time, 0.0, 1.0))
	var at: Vector3 = (p[0][0] as Vector3).lerp(p[1][0], k) + Vector3(0, 0.03, 0.07) * _kick + Vector3(0, -0.1, 0.03) * down + knock
	var turn: Vector3 = (p[0][1] as Vector3).lerp(p[1][1], k) + Vector3(11, 0, 0) * _kick + Vector3(-28, 0, 22) * down
	return _at([at, turn])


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
