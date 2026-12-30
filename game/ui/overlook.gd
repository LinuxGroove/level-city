class_name Overlook
extends CanvasLayer
## The district from the air, and how to get about up there.

signal closed

var camera: OrbitCamera


func _init() -> void:
	layer = 18
	camera = OrbitCamera.new()


## Rises from where you're standing.
func start(place: int, from: Vector3, facing: float) -> void:
	camera.bounds = Street.bounds(place)
	camera.start(from, facing, 0.2, 14)
	camera.go(Vector3(from.x, 0, from.z), facing + 0.5, 0.62, 78)


func _ready() -> void:
	add_child(camera)
	camera.make_current()
	var pad := LGInput.is_gamepad()
	var p := SiteTheme.plate()
	p.add_child(SiteTheme.label("Right stick: turn   Triggers: zoom   B: back down" if pad else "Drag: turn   Right drag: move   Wheel: zoom   Esc: back down", 17, SiteTheme.TEXT, false))
	add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH


func _input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("clipboard") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	closed.emit()
	queue_free()
