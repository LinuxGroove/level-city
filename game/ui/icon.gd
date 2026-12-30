class_name Icon
extends Control
## The little pictures on the side rails, drawn with a few thick lines so they
## go with the game's lettering.

const LINES := {
	"me": [[Vector2(2, 9), Vector2(10, 2), Vector2(18, 9)], [Vector2(2, 17), Vector2(10, 10), Vector2(18, 17)]],
	"tools": [[Vector2(3, 18), Vector2(12, 8)], [Vector2(6, 3), Vector2(17, 13)], [Vector2(9, 1), Vector2(19, 10)]],
	"machines": [[Vector2(1, 17), Vector2(12, 17)], [Vector2(2, 13), Vector2(11, 13), Vector2(11, 6), Vector2(5, 6), Vector2(2, 13)], [Vector2(11, 9), Vector2(15, 3), Vector2(19, 9), Vector2(17, 13)]],
	"plans": [[Vector2(3, 2), Vector2(17, 2), Vector2(17, 18), Vector2(3, 18), Vector2(3, 2)], [Vector2(7, 14), Vector2(7, 8), Vector2(13, 8), Vector2(13, 14)], [Vector2(5, 14), Vector2(15, 14)]],
	"notes": [[Vector2(2, 4), Vector2(18, 4), Vector2(18, 16), Vector2(2, 16), Vector2(2, 4)], [Vector2(2, 5), Vector2(10, 11), Vector2(18, 5)]],
	"map": [[Vector2(2, 4), Vector2(7, 2), Vector2(13, 5), Vector2(18, 2), Vector2(18, 16), Vector2(13, 18), Vector2(7, 15), Vector2(2, 18), Vector2(2, 4)], [Vector2(7, 2), Vector2(7, 15)], [Vector2(13, 5), Vector2(13, 18)]],
	"awards": [[Vector2(5, 2), Vector2(15, 2), Vector2(14, 9), Vector2(10, 12), Vector2(6, 9), Vector2(5, 2)], [Vector2(10, 12), Vector2(10, 18)], [Vector2(5, 18), Vector2(15, 18)]],
}

var what := ""
var ink := SiteTheme.TEXT:
	set(v):
		ink = v
		queue_redraw()


static func make(id: String) -> Icon:
	var i := Icon.new()
	i.what = id
	i.custom_minimum_size = Vector2(20, 20)
	i.mouse_filter = MOUSE_FILTER_IGNORE
	return i


func _draw() -> void:
	if what == "name":
		_star()
	elif what == "settings":
		_cog()
	for line: Array in LINES.get(what, []):
		draw_polyline(PackedVector2Array(line), ink, 2.4, true)


func _star() -> void:
	var p := PackedVector2Array()
	for i in 11:
		p.append(Vector2(10, 11) + Vector2.UP.rotated(i * TAU / 10.0) * (9.5 if i % 2 == 0 else 4.2))
	draw_polyline(p, ink, 2.2, true)


func _cog() -> void:
	draw_arc(Vector2(10, 10), 5.4, 0, TAU, 24, ink, 2.6, true)
	for i in 8:
		var d := Vector2.RIGHT.rotated(i * TAU / 8.0)
		draw_line(Vector2(10, 10) + d * 6.4, Vector2(10, 10) + d * 9.4, ink, 3.0, true)
