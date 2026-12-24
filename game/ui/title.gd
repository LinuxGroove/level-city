extends Node
## The title screen, over Maple Court as you left it.

const WIDTH := 460
const SHADE_RIGHT := 0.46
const VIEW := [Vector3(-58, 5.2, 4.6), Vector3(10, 5.5, -9)]
const ABOUT := "%s is a LinuxGroove game about taking down a city that everyone has already left.\n\nThe models are by Quaternius and Kenney (CC0). It's made with Godot.\n\nWhen it starts, the game sends one anonymous launch ping: the game's id, its version and your system, with a random install number. Set DO_NOT_TRACK=1 to turn it off."

var _col: VBoxContainer
var _camera: Camera3D
var _time := 0.0


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	if Game.saving and Game.has_save():
		Game.load_game()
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
	if Game.saving and Game.has_save():
		_col.add_child(LGUi.button("Back to work  ·  " + Rules.money(Game.progress.money), _play, WIDTH))
		_col.add_child(LGUi.button("Start again", _ask_new, WIDTH))
	else:
		_col.add_child(LGUi.button("Start work", _new, WIDTH))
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
	_text("Every house you've knocked down goes back up, and your money and tools go. Your last save is kept beside the new one until you've saved twice more.")
	_col.add_child(LGUi.button("Keep my city", show_main, WIDTH))
	var b := LGUi.button("Start again", _new, WIDTH)
	b.theme_type_variation = "DangerButton"
	_col.add_child(b)
	LGUi.focus_first(_col)


func _new() -> void:
	Game.new_game()
	_play()


func show_settings() -> void:
	_clear("Settings")
	PauseMenu.settings_into(_col, WIDTH, show_main)


func show_about() -> void:
	_clear("About")
	_text(ABOUT % GameConfig.TITLE)
	_col.add_child(LGUi.button("Back", show_main, WIDTH))
	LGUi.focus_first(_col)
