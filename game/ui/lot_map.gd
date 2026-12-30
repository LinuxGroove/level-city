class_name LotMap
extends Control
## The district from above: every lot, coloured by what's left of it.

var site: Site


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var place := Game.progress.place
	var bounds := Street.bounds(place)
	var from := bounds.position
	var span := bounds.size
	var k := minf(size.x / span.x, (size.y - 40) / span.y)
	var off := Vector2((size.x - span.x * k) / 2, 0)
	var at := func(p: Vector3) -> Vector2: return off + (Vector2(p.x, p.z) - from) * k
	draw_rect(Rect2(off, span * k), Color("384a34"))
	var long: float = Street.PLACES[place].east + 72.0
	for s in Street.streets(place):
		draw_rect(Rect2(at.call(Vector3(-72, 0, s * Street.apart(place) - 2)), Vector2(long, 4) * k), Color("596070"))
	draw_rect(Rect2(at.call(Vector3(-68, 0, 0)), Vector2(4, (Street.streets(place) - 1) * Street.apart(place)) * k), Color("596070"))
	for lot in Game.city.in_district(place):
		var c: Vector2 = at.call(Street.lot_xform(place, lot.number).origin)
		var half := lot.get_plan().half
		var box := Rect2(c - half * k, half * 2 * k)
		if lot.down:
			draw_rect(box, Color("7ddc84"), false, 2.0)
		else:
			var left := lot.worth_left() / lot.worth() if lot.touched() else 1.0
			draw_rect(box, Color("c9714f").lerp(Color("ffc42e"), clampf((1.0 - left) * 1.6, 0.0, 1.0)))
	var on := Game.session.working_on()
	if on and on.district() == place:
		draw_arc(at.call(Street.lot_xform(place, on.number).origin), 9, 0, TAU, 24, SiteTheme.YELLOW, 2.5, true)
	if site and site.player:
		draw_circle(at.call(site.van.global_position), 5, Color("f3f1ea"))
		var me: Vector2 = at.call(site.player.global_position)
		var f := -site.player.global_basis.z
		var dir := Vector2(f.x, f.z).normalized()
		draw_colored_polygon(PackedVector2Array([me + dir * 11, me + dir.rotated(2.5) * 8, me + dir.rotated(-2.5) * 8]), Color("6fd0ff"))
	var y := span.y * k + 18
	for line: String in ["Red: untouched.  Yellow: started.  Green: gone.", "White dot: the van.  Blue: you.  Ring: your machines."]:
		draw_string(SiteTheme.text_font, Vector2(0, y), line, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, SiteTheme.DIM.lightened(0.2))
		y += 18
