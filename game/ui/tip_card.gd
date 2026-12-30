class_name TipCard
extends Glass
## What buying something would do, to the decimal, next to the card you're on.
## It keeps to the top or the bottom, so the middle of the screen stays clear.
##
## It shows {"title", "text", "rows": [[name, before, after, change]], "notes": [[text, colour]]}.

const WIDTH := 288
const GAP := 10
const CLEAR := 62.0        ## Pixels kept free above and below the middle.

var _col: VBoxContainer
var _shown := {}


func _init() -> void:
	_margin = 14
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size.x = WIDTH
	visible = false
	_col = VBoxContainer.new()
	_col.add_theme_constant_override("separation", 3)
	add_child(_col)


func show_for(card: BuyCard, what: Dictionary, sheet: Rect2, left: bool) -> void:
	if what.is_empty():
		visible = false
		return
	if what != _shown:
		_shown = what
		_fill(what)
	visible = true
	size = Vector2(WIDTH, 0)
	var view := get_viewport_rect().size
	position.x = sheet.end.x + GAP if left else sheet.position.x - GAP - WIDTH
	var at := card.global_position.y
	var tall := get_combined_minimum_size().y
	var middle := view.y / 2.0
	if at + card.size.y / 2.0 < middle:
		position.y = maxf(sheet.position.y, minf(at, middle - CLEAR - tall))
	else:
		position.y = minf(maxf(at, middle + CLEAR), view.y - 20.0 - tall)


func _fill(what: Dictionary) -> void:
	for c in _col.get_children():
		_col.remove_child(c)
		c.queue_free()
	_line(what.title, 17, SiteTheme.YELLOW, true)
	if what.get("text", "") != "":
		_line(what.text, 15, SiteTheme.TEXT)
	for r: Array in what.get("rows", []):
		_line(r[0], 14, SiteTheme.DIM.lightened(0.2))
		var row := HBoxContainer.new()
		_col.add_child(row)
		var sums := SiteTheme.label("%s  >  %s" % [r[1], r[2]], 17)
		sums.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(sums)
		row.add_child(SiteTheme.label(r[3], 16, SiteTheme.RED if str(r[3]).begins_with("-") else SiteTheme.GREEN))
	for n: Array in what.get("notes", []):
		_line(n[0], 15, n[1])


func _line(text: String, size: int, ink: Color, sign := false) -> void:
	var l := SiteTheme.label(text, size, ink, sign)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = WIDTH - 28
	_col.add_child(l)
