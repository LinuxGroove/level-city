class_name PauseMenu
extends CanvasLayer
## The pause menu. The game stops, and saves, while it's up.

signal closed

const WIDTH := 500

var _col: VBoxContainer
var _panel: PanelContainer
var _was_mouse := Input.MOUSE_MODE_CAPTURED


func _init() -> void:
	layer = 40
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.05, 0.09, 0.65)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	_panel = PanelContainer.new()
	centre.add_child(_panel)
	_col = VBoxContainer.new()
	_col.add_theme_constant_override("separation", 10)
	_panel.add_child(_col)
	LGScreenFit.center(_panel)


func open() -> void:
	if visible or get_tree().paused:
		return
	_was_mouse = Input.mouse_mode
	visible = true
	get_tree().paused = true
	LGAudio.pause_game(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.save_game()
	_main()


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = false
	LGAudio.pause_game(false)
	if _was_mouse == Input.MOUSE_MODE_CAPTURED:
		closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		close()


func _clear(title: String) -> void:
	for c in _col.get_children():
		_col.remove_child(c)
		c.queue_free()
	_col.add_child(LGUi.label(title, "HeaderMedium"))


func _main() -> void:
	_clear("Tea break")
	_col.add_child(LGUi.button("Back to work", close, WIDTH))
	_col.add_child(LGUi.button("Settings", _settings, WIDTH))
	_col.add_child(LGPlaytestButton.make(WIDTH))
	_col.add_child(LGUi.button("Back to the title", _leave, WIDTH))
	LGUi.focus_first(_col)


func _settings() -> void:
	_clear("Settings")
	settings_into(_col, WIDTH, _main)


## Both sets of settings in a scrolling list with a Back button.
static func settings_into(col: VBoxContainer, width: int, back: Callable) -> void:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(width + 20, 470)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	col.add_child(scroll)
	var both := VBoxContainer.new()
	both.add_theme_constant_override("separation", 8)
	scroll.add_child(both)
	both.add_child(PlaySettings.quality(width))
	both.add_child(PlaySettings.make(width))
	both.add_child(SettingsPanel.new())
	col.add_child(LGUi.button("Back", back, width))
	LGUi.focus_first(both)


func _leave() -> void:
	visible = false
	get_tree().paused = false
	LGAudio.pause_game(false)
	LGScenes.change_scene("res://game/ui/title.tscn")
