class_name Quality
extends RefCounted
## What each graphics quality leaves out. The look the game was made for is
## HIGH; the others drop what costs most and is missed least.

const LOW := "low"
const MEDIUM := "medium"
const HIGH := "high"
const NAMES := [[LOW, "Low"], [MEDIUM, "Medium"], [HIGH, "High"]]
const TABLE := {
	LOW: {"msaa": Viewport.MSAA_DISABLED, "ssao": false, "glow": false, "shadows": 45.0, "blend": false, "atlas": 2048, "motes": false},
	MEDIUM: {"msaa": Viewport.MSAA_2X, "ssao": false, "glow": true, "shadows": 70.0, "blend": false, "atlas": 4096, "motes": true},
	HIGH: {"msaa": Viewport.MSAA_2X, "ssao": true, "glow": true, "shadows": 95.0, "blend": true, "atlas": 4096, "motes": true},
}


static func level() -> String:
	var v := str(LGSettings.get_value("video", "quality", HIGH))
	return v if TABLE.has(v) else HIGH


static func apply(air: Atmosphere) -> void:
	var q: Dictionary = TABLE[level()]
	air.environment.ssao_enabled = q.ssao
	air.environment.glow_enabled = q.glow
	air.sun.directional_shadow_max_distance = q.shadows
	air.sun.directional_shadow_blend_splits = q.blend
	air.show_motes(q.motes)
	air.get_viewport().msaa_3d = q.msaa
	RenderingServer.directional_shadow_atlas_set_size(q.atlas, true)
