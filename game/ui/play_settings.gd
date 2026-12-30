class_name PlaySettings
extends VBoxContainer
## The game's own settings, for the pause menu and the title.

const LOOK := [[0.12, "Slow"], [0.25, "Normal"], [0.4, "Quick"], [0.6, "Fast"]]
const STICK := [[1.2, "Slow"], [2.0, "Normal"], [3.0, "Fast"]]
const AMOUNT := [[0.0, "Off"], [0.5, "Gentle"], [1.0, "Full"]]
const NUMBERS := [[Num.SHORT, "1.25M"], [Num.SCIENTIFIC, "1.25e6"]]
const FOV := [[70.0, "Narrow"], [80.0, "Normal"], [95.0, "Wide"]]


static func make(width := 480) -> PlaySettings:
	var p := PlaySettings.new()
	p.add_theme_constant_override("separation", 8)
	for r: Array in [["Look speed", LOOK, "mouse_sensitivity"], ["Stick speed", STICK, "stick_sensitivity"], ["Invert look", SettingsPanel.ON_OFF, "invert_look"],
			["Aim help", SettingsPanel.ON_OFF, "aim_help"], ["Hit numbers", SettingsPanel.ON_OFF, "hit_numbers"], ["Big numbers", NUMBERS, "numbers"], ["Head bob", AMOUNT, "bob"], ["Camera shake", AMOUNT, "shake"],
			["Field of view", FOV, "fov"], ["Rumble", SettingsPanel.ON_OFF, "rumble"], ["Guns", SettingsPanel.ON_OFF, "guns"]]:
		p.add_child(LGCycler.make(r[0], r[1], LGSettings.get_value("play", r[2]), func(v): LGSettings.set_value("play", r[2], v), width))
	return p


## The one graphics setting the shared list doesn't have.
static func quality(width: int) -> LGCycler:
	return LGCycler.make("Graphics", Quality.NAMES, Quality.level(), func(v): LGSettings.set_value("video", "quality", v), width)
