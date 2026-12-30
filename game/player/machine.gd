class_name Machine
extends Node3D
## The excavator and the wrecking ball, seen from the cab: the arm reaches for
## whatever you hit, wherever it is. A child of the camera that turns with you
## but doesn't tip when you look up and down.

const KINDS := ["excavator", "wrecking_ball"]
## How high your eyes are in the cab, with nothing overhead.
const EYES := 2.7
## How far each reaches, and when in a swing it lands, as a share of it.
const REACHES := {"excavator": 6.5, "wrecking_ball": 8.8}
const LANDS := 0.42
const LANDS_BY := 1.0
## Where the arm is fixed, seen from your eyes, and how long its parts are.
const FOOT := Vector3(1.0, -1.1, -0.9)
const BOOM := 3.9
const STICK := 3.2
const JIB_FOOT := Vector3(1.3, -0.9, -0.8)
const JIB := 7.5
const JIB_WAY := Vector3(-0.02, 0.52, -0.85)
## Where the bucket's teeth, or the ball, are at rest and drawn back.
const REST := {"excavator": Vector3(0.9, -0.9, -4.0), "wrecking_ball": Vector3(1.2, -0.3, -7.0)}
const BACK := {"excavator": Vector3(0.7, 1.1, -3.6), "wrecking_ball": Vector3(2.6, 0.5, -4.2)}

var kind := ""
var _cab: MeshInstance3D
var _parts := {}
var _cable: MeshInstance3D
var _aim := Vector3.ZERO   ## What's being hit, in the world.
var _swing := -1.0
var _lands_in := 0.5
var _wound := 0.0
var _at := Vector3.ZERO    ## The teeth or the ball now, seen from your eyes.


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cab = _part("cab")
	for p: String in ["boom", "stick", "bucket", "jib", "ball"]:
		_parts[p] = _part(p)
	var rope := CylinderMesh.new()
	rope.top_radius = 0.035
	rope.bottom_radius = 0.035
	rope.height = 1.0
	rope.radial_segments = 8
	rope.material = Mats.of("iron")
	_cable = MeshInstance3D.new()
	_cable.mesh = rope
	add_child(_cable)
	hold("")


func _part(id: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Kit.mesh("res://assets/tools/%s.glb" % id)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m


func hold(id: String) -> void:
	kind = id if id in KINDS else ""
	visible = kind != ""
	set_process(visible)
	_swing = -1.0
	_wound = 0.0
	for p: String in _parts:
		_parts[p].visible = (p in ["jib", "ball"]) == (kind == "wrecking_ball")
	_cable.visible = kind == "wrecking_ball"
	if visible:
		_at = REST[kind]
		_process(0.0)


func wind(amount: float) -> void:
	_wound = amount


## Swings at a point in the world, taking `every` seconds in all. Returns how
## long until it lands.
func swing(every: float, at: Vector3) -> float:
	_aim = at
	_lands_in = minf(every * LANDS, LANDS_BY)
	_swing = _lands_in * 0.5 if _wound > 0.0 else 0.0
	_wound = 0.0
	return _lands_in - _swing


func _process(delta: float) -> void:
	rotation.x = -(get_parent() as Node3D).rotation.x
	var rest: Vector3 = REST[kind]
	var back: Vector3 = BACK[kind]
	var to := rest
	if _wound > 0.0:
		to = rest.lerp(back, ease(_wound, 0.5))
	elif _swing >= 0.0:
		_swing += delta
		var goal := to_local(_aim)
		if _swing < _lands_in * 0.5:
			to = rest.lerp(back, ease(_swing / (_lands_in * 0.5), -1.8))
		elif _swing < _lands_in:
			to = back.lerp(goal, ease((_swing - _lands_in * 0.5) / (_lands_in * 0.5), 2.2))
		else:
			var k := clampf((_swing - _lands_in) / (_lands_in * 1.2), 0.0, 1.0)
			to = goal.lerp(rest, ease(k, -2.0))
			if k >= 1.0:
				_swing = -1.0
	_at = to
	if kind == "excavator":
		_reach(to)
	else:
		_hang(to)


func _reach(teeth: Vector3) -> void:
	bend(_parts.boom, _parts.stick, _parts.bucket, FOOT, teeth)


## Bends a boom that stands on `foot`, and its stick, so the teeth are at `teeth`.
static func bend(boom: Node3D, stick: Node3D, bucket: Node3D, foot: Vector3, teeth: Vector3) -> void:
	var flat := Vector3(teeth.x - foot.x, 0, teeth.z - foot.z).normalized()
	var wrist := teeth - flat * 0.5 + Vector3.UP * 0.65
	var over := wrist - foot
	var far := clampf(over.length(), 1.2, (BOOM + STICK) * 0.995)
	var dir := over.normalized()
	wrist = foot + dir * far
	var along := (BOOM * BOOM - STICK * STICK + far * far) / (2.0 * far)
	var out := sqrt(maxf(0.0, BOOM * BOOM - along * along))
	var side := dir.cross(Vector3.UP).normalized()
	var elbow := foot + dir * along + side.cross(dir) * out
	_point(boom, foot, elbow)
	_point(stick, elbow, wrist)
	bucket.transform = Transform3D(Basis.looking_at(flat, Vector3.UP, true), wrist)


func _hang(ball: Vector3) -> void:
	var tip := JIB_FOOT + JIB_WAY.normalized() * JIB
	_point(_parts.jib, JIB_FOOT, tip)
	var up := (tip - ball).normalized()
	var turn := Basis(Quaternion(Vector3.UP, up))
	# The face of the ball lands on it, not the middle.
	_parts.ball.transform = Transform3D(turn, ball)
	var hook := ball + up * 0.84
	_cable.transform = Transform3D(turn * Basis.from_scale(Vector3(1, hook.distance_to(tip), 1)), (hook + tip) / 2.0)


static func _point(m: Node3D, from: Vector3, to: Vector3) -> void:
	m.transform = Transform3D(Basis.looking_at(to - from, Vector3.UP, true), from)
