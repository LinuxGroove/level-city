extends Node
## The title screen, over Maple Court as you left it.

const WIDTH := 460
const SHADE_RIGHT := 0.46
const VIEW := [Vector3(-58, 5.2, 4.6), Vector3(10, 5.5, -9)]
const ABOUT := "%s is a LinuxGroove game about taking down a city that everyone has already left.\n\nThe models are by Quaternius and Kenney (CC0). It's made with Godot.\n\nWhen it starts, the game sends one anonymous launch ping: the game's id, its version and your system, with a random install number. Set DO_NOT_TRACK=1 to turn it off."

const NEWS := {
	SaveStore.OLDER_COPY: "Your last save couldn't be read, so this is an earlier copy. The unreadable one has been kept.",
	SaveCodec.BROKEN: "Your save couldn't be read. It's been kept, in case it can be mended.",
	SaveCodec.NEWER: "Your save is from a newer version of the game. Update the game to carry on with it. A copy has been kept.",
}

var _col: VBoxContainer
var _camera: Camera3D
var _time := 0.0
var _found := SaveStore.NOTHING    ## What was on the shelf.


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	if Game.saving:
		_found = Game.load_game()
	var site := Site.new()
	site.empty = true
	add_child(site)
	_camera = Camera3D.new()
	_camera.fov = 58
	_camera.far = 1600
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_camera)
	_camera.look_at_from_position(VIEW[0], VIEW[1])
	_camera.make_current()
	var layer := CanvasLayer.new()
	add_child(layer)
	var ui := Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(ui)
	var shade := ColorRect.new()
	shade.color = Color(SiteTheme.NAVY, 0.88)
	ui.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.anchor_right = SHADE_RIGHT
	var edge := ColorRect.new()
	edge.color = SiteTheme.YELLOW
	ui.add_child(edge)
	edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	edge.anchor_left = SHADE_RIGHT
	edge.anchor_right = SHADE_RIGHT
	edge.offset_right = 10
	var version := LGUi.label("v%s" % GameConfig.version(), "DimLabel")
	ui.add_child(version)
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	_col = LGUi.centered_column(ui, WIDTH)
	_col.get_parent().anchor_right = SHADE_RIGHT
	LGScreenFit.center(_col)
	show_main()


func _process(delta: float) -> void:
	_time += delta
	_camera.look_at_from_position(VIEW[0] + Vector3(sin(_time * 0.07) * 2.0, 0, 0), VIEW[1])


func _clear(title := "") -> void:
	for c in _col.get_children():
		_col.remove_child(c)
		c.queue_free()
	if title != "":
		_col.add_child(LGUi.label(title, "HeaderMedium"))


func _text(text: String) -> void:
	var l := SiteTheme.label(text, 19, SiteTheme.TEXT, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = WIDTH
	_col.add_child(l)


func show_main() -> void:
	_clear()
	var name := SiteTheme.label(GameConfig.TITLE.replace(" ", "\n"), 104, SiteTheme.YELLOW)
	name.add_theme_constant_override("line_spacing", -26)
	_col.add_child(name)
	_col.add_child(SiteTheme.label("%d buildings left to knock down" % Game.city.standing(), 18, SiteTheme.DIM, false))
	_col.add_child(Control.new())
	if _found in NEWS:
		_text(NEWS[_found])
	if _playable():
		_col.add_child(LGUi.button("Back to work  ·  " + Rules.money(Game.progress.money), _play, WIDTH))
		_col.add_child(LGUi.button("Start again", _ask_new, WIDTH))
	else:
		_col.add_child(LGUi.button("Start work", _new, WIDTH))
	_col.add_child(LGUi.button("Copy or load a save", show_save, WIDTH))
	_col.add_child(LGUi.button("Settings", show_settings, WIDTH))
	_col.add_child(LGUi.button("About", show_about, WIDTH))
	var quit := LGUi.button("Quit", LGScenes.quit, WIDTH)
	quit.theme_type_variation = "DangerButton"
	_col.add_child(quit)
	LGUi.focus_first(_col)


func _play() -> void:
	LGScenes.change_scene("res://game/world/site.tscn")


func _ask_new() -> void:
	_clear("Start again?")
	_text("Every house you've knocked down goes back up, and your money and tools go. This city is kept under \"Copy or load a save\" until you next do this.")
	_col.add_child(LGUi.button("Keep my city", show_main, WIDTH))
	var b := LGUi.button("Start again", _new, WIDTH)
	b.theme_type_variation = "DangerButton"
	_col.add_child(b)
	LGUi.focus_first(_col)


func _new() -> void:
	Game.start_again()
	_play()


func _playable() -> bool:
	return _found in [SaveStore.FINE, SaveStore.OLDER_COPY]


## The save as a string, to copy out or paste in. One box does both.
func show_save(line := "") -> void:
	_clear("Copy or load a save")
	_text(line if line != "" else "Copy this somewhere safe, or paste one in its place and load it.")
	var box := TextEdit.new()
	box.name = "Code"
	box.custom_minimum_size = Vector2(WIDTH, 150)
	box.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	# Tab and a controller have to be able to get past it.
	box.tab_input_mode = false
	box.focus_mode = Control.FOCUS_CLICK if LGInput.is_gamepad() else Control.FOCUS_ALL
	box.placeholder_text = "Paste a save here"
	box.text = Game.export_code() if _playable() else ""
	_col.add_child(box)
	if _playable():
		_col.add_child(LGUi.button("Copy", func(): DisplayServer.clipboard_set(Game.export_code()), WIDTH))
	_col.add_child(LGUi.button("Load what's in the box", func(): _load(box.text), WIDTH))
	if Game.can_go_back():
		_col.add_child(LGUi.button("Swap back to the city before", _go_back, WIDTH))
	_col.add_child(LGUi.button("Back", show_main, WIDTH))
	for b: Node in _col.get_children():
		if b is Button:
			b.grab_focus()
			break


func _load(code: String) -> void:
	var why := Game.import_code(code)
	if why != "":
		show_save(why)
	else:
		_again()


func _go_back() -> void:
	if Game.go_back():
		_again()
	else:
		show_save("That one couldn't be read.")


## The title again, over the city as it is now.
func _again() -> void:
	LGScenes.change_scene("res://game/ui/title.tscn")


func show_settings() -> void:
	_clear("Settings")
	PauseMenu.settings_into(_col, WIDTH, show_main)


func show_about() -> void:
	_clear("About")
	_text(ABOUT % GameConfig.TITLE)
	_col.add_child(LGUi.button("Back", show_main, WIDTH))
	LGUi.focus_first(_col)
