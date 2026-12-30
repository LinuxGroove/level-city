class_name SettingsPage
extends VBoxContainer
## The settings you'd change in the middle of a game: sound, graphics, how it
## plays, and your saves.

signal loaded

const RESOLUTIONS := [[0.0, "Auto"], [0.5, "50%"], [0.67, "67%"], [1.0, "100%"]]
const SCREEN := [[true, "Full"], [false, "Window"]]


static func make(width: int) -> SettingsPage:
	var s := SettingsPage.new()
	s.add_theme_constant_override("separation", 8)
	s._head("Sound")
	for row: Array in [["All", "master"], ["Music", "music"], ["Effects", "sfx"]]:
		s.add_child(VolumeRow.make(row[0], row[1], width))
	s._head("Graphics")
	for row: Array in [["Quality", Quality.NAMES, "quality"], ["Sharpness", RESOLUTIONS, "resolution"], ["Screen", SCREEN, "fullscreen"]]:
		s.add_child(Picker.make(row[0], row[1], LGSettings.get_value("video", row[2]), func(v): LGSettings.set_value("video", row[2], v), width))
	s._head("Saves")
	var desk := SaveDesk.make(width, true, true)
	desk.loaded.connect(s.loaded.emit)
	s.add_child(desk)
	s._head("Playing")
	s.add_child(PlaySettings.make(width))
	return s


func _head(text: String) -> void:
	add_child(SiteTheme.label(text, 18, SiteTheme.YELLOW))
