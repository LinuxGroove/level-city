class_name OrbitCamera
extends Camera3D
## Looks round a point from outside. Drag to turn, wheel or triggers to zoom,
## right drag or the left stick to slide along. Everything eases to where you
## asked for, at the same rate whatever the frame rate, and it drifts by itself
## when left alone.

const EASE := 7.0
const TURN := 0.0055
const STICK := 1.8
const PITCH := Vector2(0.14, 1.35)
const IDLE := 3.5
const DRIFT := 0.035

## Where the middle can go, seen from above, and how near and far.
var bounds := Rect2(-60, -30, 120, 180)
var reach := Vector2(14, 190)
var drifts := true
## How much of the view something covers on the left, 0 to 1: the middle moves over.
var covered := 0.0
var middle := Vector3.ZERO
var yaw := 0.0
var pitch := 0.4
var distance := 60.0
var _to_middle := Vector3.ZERO
var _to_yaw := 0.0
var _to_pitch := 0.4
var _to_distance := 60.0
var _alone := IDLE


func _init() -> void:
	fov = 50
	far = 1600
	near = 0.3
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## Goes there at once.
func start(at: Vector3, p_yaw: float, p_pitch: float, p_distance: float) -> void:
	_to_middle = at
	_to_yaw = p_yaw
	_to_pitch = p_pitch
	_to_distance = p_distance
	_ask()
	middle = _to_middle
	yaw = _to_yaw
	pitch = _to_pitch
	distance = _to_distance
	_place()


## Eases there.
func go(at: Vector3, p_yaw: float, p_pitch: float, p_distance: float) -> void:
	_to_middle = at
	_to_yaw = p_yaw
	_to_pitch = p_pitch
	_to_distance = p_distance
	_ask()


func turn(by: Vector2) -> void:
	_to_yaw -= by.x
	_to_pitch += by.y
	_ask()


func zoom(by: float) -> void:
	_to_distance *= by
	_ask()


## Slides along the ground, `by` in shares of the distance.
func slide(by: Vector2) -> void:
	var side := Vector3(cos(yaw), 0, -sin(yaw))
	var ahead := Vector3(-sin(yaw), 0, -cos(yaw))
	_to_middle += (side * by.x + ahead * by.y) * _to_distance
	_ask()


func _ask() -> void:
	_alone = 0.0
	_to_pitch = clampf(_to_pitch, PITCH.x, PITCH.y)
	_to_distance = clampf(_to_distance, reach.x, reach.y)
	_to_middle.x = clampf(_to_middle.x, bounds.position.x, bounds.end.x)
	_to_middle.z = clampf(_to_middle.z, bounds.position.y, bounds.end.y)


func _unhandled_input(event: InputEvent) -> void:
	if not current:
		return
	if event is InputEventMouseMotion:
		if event.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
			slide(Vector2(-event.relative.x, event.relative.y) * 0.0016)
		elif event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			turn(event.relative * TURN)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom(0.88)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom(1.0 / 0.88)


func _process(delta: float) -> void:
	if not current:
		return
	# The right stick only, so the left one is free for a menu.
	var look := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if look.length() > 0.2:
		turn(look * STICK * delta)
	var squeeze := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT) - Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT)
	if absf(squeeze) > 0.1:
		zoom(pow(2.2, squeeze * delta))
	_alone += delta
	if drifts and _alone > IDLE:
		_to_yaw += DRIFT * delta * minf(1.0, (_alone - IDLE) / 2.0)
	follow(delta)


## Closes the same share of the gap in the same time, in however many steps.
func follow(delta: float) -> void:
	var k := 1.0 - exp(-EASE * delta)
	middle = middle.lerp(_to_middle, k)
	yaw = lerpf(yaw, _to_yaw, k)
	pitch = lerpf(pitch, _to_pitch, k)
	distance = lerpf(distance, _to_distance, k)
	_place()


func _place() -> void:
	basis = Basis.from_euler(Vector3(-pitch, yaw, 0))
	position = middle + basis.z * distance
	if covered > 0.0 and is_inside_tree():
		var shape := get_viewport().get_visible_rect().size
		h_offset = -covered * distance * tan(deg_to_rad(fov) / 2.0) * shape.x / shape.y
