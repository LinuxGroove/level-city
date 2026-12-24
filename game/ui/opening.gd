class_name Opening
extends CanvasLayer
## The story so far: six captions over six views of the empty city, then you.
## Any button goes to the next, and Skip ends it.

signal finished

const TIME := 6.5
const CAPTIONS := [
	"Saltmere. Three hundred years old, and built on a salt mine nobody mapped.",
	"Last spring, Harbour Street sank two metres in one night. Nobody was hurt.",
	"The surveyors looked. It wasn't one street. It was all of it.",
	"So everyone moved, together, to a new town up the hill. They took the cats, the bells and the good chairs.",
	"The empty city can't be left to fall on its own. Somebody has to take it down safely.",
	"That's us. Well, that's you. The truck with the tools is running late.",
]
## Where the camera is and what it looks at, one a caption.
const VIEWS := [
	[Vector3(-70, 26, 150), Vector3(40, 8, -40)], [Vector3(-52, 1.1, 0.4), Vector3(20, 3.5, -1)],
	[Vector3(-20, 34, 30), Vector3(10, 0, 32)], [Vector3(-40, 14, 40), Vector3(-520, 60, 380)],
	[Vector3(-34, 2.2, 3.5), Vector3(-40, 5.0, -15)], [Vector3(-55.5, 1.7, -3.4), Vector3(-46, 1.3, 1.0)],
]

var _camera: Camera3D
var _text: Label
var _at := -1
var _left := 0.0


func _ready() -> void:
	layer = 30
	_camera = Camera3D.new()
	_camera.fov = 60
	_camera.far = 1600
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_camera)
	_camera.make_current()
	for top: bool in [true, false]:
		var bar := ColorRect.new()
		bar.color = SiteTheme.NAVY
		add_child(bar)
		bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		bar.offset_bottom = 70 if top else 0
		bar.offset_top = 0 if top else -150
	_text = SiteTheme.label("", 25, SiteTheme.TEXT, false)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_text)
	_text.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_text.offset_top = -138
	_text.offset_bottom = -44
	_text.offset_left = 160
	_text.offset_right = -160
	var skip := SiteTheme.label("Any button: next     Esc or Menu: skip", 14, SiteTheme.DIM, false)
	add_child(skip)
	skip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE)
	skip.position.y -= 14
	_next()


func _next() -> void:
	_at += 1
	if _at >= CAPTIONS.size():
		_end()
		return
	_left = TIME
	_text.text = CAPTIONS[_at]
	_text.modulate.a = 0.0
	create_tween().tween_property(_text, "modulate:a", 1.0, 0.5)


func _end() -> void:
	set_process(false)
	set_process_input(false)
	finished.emit()
	queue_free()


func _process(delta: float) -> void:
	_left -= delta
	var v: Array = VIEWS[_at]
	var drift := (TIME - _left) / TIME - 0.5
	var from: Vector3 = v[0]
	var side: Vector3 = (v[1] - from).normalized().cross(Vector3.UP)
	_camera.look_at_from_position(from + side * drift * from.distance_to(v[1]) * 0.03, v[1])
	if _left <= 0.0:
		_next()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_end()
	elif event.is_pressed() and not event.is_echo() and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		get_viewport().set_input_as_handled()
		_next()
