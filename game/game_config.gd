class_name GameConfig
extends RefCounted
## Game-wide constants: identity, version, input map and setting defaults.

## The one place the game's name is written, apart from project.godot.
const TITLE := "Level Best"
const GAME_ID := "level-best"

## This round's own questions at the end of a play test (LGPlaytest).
const PLAYTEST := {
	"questions": [
		{"id": "first_minutes", "text": "How did your first few minutes with bare hands feel?", "kind": "text"},
		{"id": "hits", "text": "How good does it feel to hit things?", "kind": "rating"},
		{"id": "collapse", "text": "If you brought a house down, how was it?", "kind": "text"},
		{"id": "stuck", "text": "Was there a time you didn't know what to break or buy next?", "kind": "text"},
	],
}

const SETTING_DEFAULTS := {
	"online": {
		"enabled": true,
		"host": OnlineServer.HOST,
		"port": OnlineServer.PORT,
		"scheme": OnlineServer.SCHEME,
		"server_key": OnlineServer.SERVER_KEY,
	},
	"video": {
		"quality": Quality.HIGH,
	},
	"play": {
		"invert_look": false,
		"mouse_sensitivity": 0.25,
		"stick_sensitivity": 2.0,
		# Lean gently towards the nearest thing you can break.
		"aim_help": true,
		"hit_numbers": true,
		"numbers": Num.SHORT,
		# Comfort: all off or calm unless you ask for them.
		"bob": 0.0,
		"shake": 0.0,
		"fov": 80.0,
		"rumble": true,
		"guns": true,
	},
}

## Every in-game action, with keyboard and controller bindings (see LGInput).
const ACTIONS := {
	"forward": ["key:W", "axis:ly-"],
	"back": ["key:S", "axis:ly+"],
	"left": ["key:A", "axis:lx-"],
	"right": ["key:D", "axis:lx+"],
	"look_left": ["axis:rx-"],
	"look_right": ["axis:rx+"],
	"look_up": ["axis:ry-"],
	"look_down": ["axis:ry+"],
	"jump": ["key:Space", "joy:a"],
	"swing": ["mouse:left", "axis:rt+"],
	"heavy": ["mouse:right", "axis:lt+"],
	"use": ["key:E", "joy:x"],
	"reload": ["key:R"],
	"survey": ["key:Q", "joy:y"],
	"tool_next": ["mouse:wheel_down", "joy:rb"],
	"tool_back": ["mouse:wheel_up", "joy:lb"],
	"tool_1": ["key:1"], "tool_2": ["key:2"], "tool_3": ["key:3"], "tool_4": ["key:4"], "tool_5": ["key:5"],
	"tool_6": ["key:6"], "tool_7": ["key:7"], "tool_8": ["key:8"], "tool_9": ["key:9"],
	"clipboard": ["key:Tab", "joy:back"],
	# A page of the clipboard each: see Clipboard.PAGES.
	"page_me": ["key:U"], "page_tools": ["key:T"], "page_machines": ["key:V"], "page_plans": ["key:L"], "page_notes": ["key:N"], "page_map": ["key:M"],
	"page_name": ["key:P"], "page_awards": ["key:K"], "page_settings": ["key:O"],
	"buy_amount": ["key:B", "joy:x"],
	"pause": ["key:Escape", "joy:start"],
}


static func version() -> String:
	return LGVersion.current()
