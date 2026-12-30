class_name Scope
extends Control
## Looking down the long rifle: a round view with fine cross hairs, and dark
## round it. The rifle itself is out of the way while it shows.

const DARK := Color(0.02, 0.02, 0.03)
const STEPS := 64


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	resized.connect(queue_redraw)


func _draw() -> void:
	var mid := size / 2.0
	var r := size.y * 0.46
	var far := size.length()
	# A ring from the edge of the view out past the corners.
	draw_arc(mid, r + far / 2.0, 0.0, TAU, STEPS, DARK, far)
	draw_arc(mid, r, 0.0, TAU, STEPS, DARK, size.y * 0.012, true)
	for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_line(mid + way * r * 0.03, mid + way * r * 0.55, DARK, 1.0)
		draw_line(mid + way * r * 0.55, mid + way * r, DARK, maxf(2.0, size.y * 0.005))
