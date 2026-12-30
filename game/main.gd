extends Node
## Boots the game: settings, input map, theme and window, then the title.
##
## Developer shortcuts (after `--`):
##   --play               straight into Maple Court, as a new game that isn't saved
##   --money=5000         with this much
##   --place=1            in Market Row, with its permit
##   --playtest           record a play test (see LGPlaytest)
##   --set=section/key=value   any setting, for one run

const ImportCheck := preload("res://game/import_check.gd")


func _ready() -> void:
	var missing := ImportCheck.missing()
	if not missing.is_empty():
		printerr(ImportCheck.message(missing), "\n\nThe first missing: ", missing[0])
		add_child(ImportCheck.screen(missing))
		return
	LGSettings.register_defaults(GameConfig.SETTING_DEFAULTS)
	LGLaunchPing.send(GameConfig.GAME_ID)
	LGPlaytest.setup(GameConfig.GAME_ID, GameConfig.PLAYTEST)
	LGInput.register_actions(GameConfig.ACTIONS, float(LGSettings.get_value("input", "stick_deadzone", 0.2)))
	LGInput.extend_ui_actions()
	SiteTheme.apply(get_tree().root)
	get_window().title = GameConfig.TITLE
	var args := OS.get_cmdline_user_args()
	if "--play" in args:
		Game.saving = false
		for a in args:
			if a.begins_with("--money="):
				Game.progress.money = float(a.trim_prefix("--money="))
			elif a.begins_with("--place="):
				Game.progress.place = clampi(int(a.trim_prefix("--place=")), 0, Catalog.BUILT - 1)
				Game.progress.district = Game.progress.place
		LGScenes.change_scene("res://game/world/site.tscn")
		return
	LGScenes.change_scene("res://game/ui/title.tscn")
