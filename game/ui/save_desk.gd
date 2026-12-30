class_name SaveDesk
extends VBoxContainer
## Copying a save out, loading one in, and going back to the city before. One
## box does both. `loaded` says there's a different game in Game now, and the
## screen has to be made again.

signal loaded

const SURE_FOR := 5.0
## A second press sooner than this is a double click, not an answer.
const THINK := 0.4

var _box: TextEdit
var _news: Label
var _playing := false
var _width := 0
var _has_save := false


## `playing` is for the middle of a game: it can save now, and it asks twice
## before putting another city in this one's place.
static func make(width: int, has_save: bool, playing := false) -> SaveDesk:
	var d := SaveDesk.new()
	d._width = width
	d._playing = playing
	d._has_save = has_save
	d.add_theme_constant_override("separation", 8)
	return d


func _ready() -> void:
	_news = SiteTheme.label("Copy this somewhere safe, or paste one in its place and load it.", 16, SiteTheme.TEXT, false)
	_news.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_news.custom_minimum_size.x = _width
	_box = TextEdit.new()
	_box.name = "Code"
	_box.custom_minimum_size = Vector2(_width, 90 if _playing else 150)
	_box.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	# Tab and a controller have to be able to get past it.
	_box.tab_input_mode = false
	_box.focus_mode = Control.FOCUS_CLICK if LGInput.is_gamepad() else Control.FOCUS_ALL
	_box.add_theme_font_size_override("font_size", 15)
	_box.placeholder_text = "Paste a save here"
	_box.text = Game.export_code() if _has_save else ""
	if _playing:
		add_child(_button("Save now", _save))
	add_child(_news)
	add_child(_box)
	if _has_save:
		add_child(_button("Copy", _copy))
	var load_it := _button("Load what's in the box", Callable())
	load_it.pressed.connect(_sure.bind(load_it, _load))
	add_child(load_it)
	if Game.can_go_back():
		var back := _button("Swap back to the city before", Callable())
		back.pressed.connect(_sure.bind(back, _go_back))
		add_child(back)


func _button(text: String, action: Callable) -> Button:
	var act := func(): if action.is_valid(): action.call()
	return Glass.button(text, act, _width) if _playing else LGUi.button(text, act, _width)


func _save() -> void:
	tell("Saved." if Game.save_game() else "It couldn't be saved. Is there room for it?")


func _copy() -> void:
	_box.text = Game.export_code()    # It's moved on since the page was opened.
	DisplayServer.clipboard_set(_box.text)
	tell("Copied.")


## In the middle of a game the first press only asks.
func _sure(b: Button, action: Callable) -> void:
	if not _playing or b.get_meta("asked", false):
		action.call()
		return
	if b.has_meta("asked"):
		return
	var was := b.text
	b.set_meta("asked", false)
	get_tree().create_timer(THINK).timeout.connect(func():
		if is_instance_valid(b):
			b.set_meta("asked", true))
	b.text = "Leave this city? Press again"
	get_tree().create_timer(SURE_FOR).timeout.connect(func():
		if is_instance_valid(b):
			b.remove_meta("asked")
			b.text = was)


func _load() -> void:
	load_code(_box.text)


func load_code(code: String) -> void:
	var why := Game.import_code(code)
	if why != "":
		tell(why)
	else:
		loaded.emit()


func _go_back() -> void:
	if Game.go_back():
		loaded.emit()
	else:
		tell("That one couldn't be read.")


func tell(text: String) -> void:
	_news.text = text
	_news.add_theme_color_override("font_color", SiteTheme.YELLOW)
