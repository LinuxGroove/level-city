extends Node
## What a view costs to draw, at the start of a district and at its end:
##   godot --path . tools/measure.tscn [-- --place=1] [--down=0.5]
## Draw calls and triangles are the same on any machine. The times are this
## machine's own, so compare them only with each other.

const VIEWS := {"street": [Vector3(-49, 1.7, -3.2), Vector3(20, 2, 0)], "above": [Vector3(-90, 70, 130), Vector3(0, 0, 60)]}

var site: Site


func _ready() -> void:
	Game.saving = false
	LGSettings.register_defaults(GameConfig.SETTING_DEFAULTS)
	LGInput.register_actions(GameConfig.ACTIONS, 0.2)
	SiteTheme.apply(get_tree().root)
	var place := 1 if "--place=1" in OS.get_cmdline_user_args() else 0
	var stages := [0.0, 0.5, 1.0]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--down="):
			stages = [a.trim_prefix("--down=").to_float()]
	for down: float in stages:
		await _measure(place, down)
	get_tree().quit()


func _measure(place: int, share: float) -> void:
	Game.new_game()
	Game.progress.district = place
	Game.progress.place = place
	Game.progress.notes = {"opening": true, "dot_start": true, "dot_market": true}
	if share > 0.0:
		Game.progress.levels = {"crew": 8 if share == 1.0 else 3, "strength": 20}
	Game.session.clock = 9000.0
	var lots := Game.city.in_district(place)
	for i in int(lots.size() * share):
		lots[i].down = true
		lots[i].cleared_at = 100.0 + 120.0 * i
	site = Site.new()
	add_child(site)
	RenderingServer.render_loop_enabled = false
	for i in 20:
		await get_tree().process_frame
	var t := Time.get_ticks_usec()
	for i in 60:
		await get_tree().process_frame
	var idle := (Time.get_ticks_usec() - t) / 60000.0
	var camera := Camera3D.new()
	camera.far = 1600
	add_child(camera)
	camera.make_current()
	for view: String in VIEWS:
		camera.look_at_from_position(VIEWS[view][0], VIEWS[view][1])
		RenderingServer.render_loop_enabled = true
		for i in 3:
			await RenderingServer.frame_post_draw
		print("%3d%% down  %-7s %5d draw calls  %5d objects  %6.2fM triangles  %d nodes  %.2f ms a frame before drawing" % [share * 100, view,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), idle])
		RenderingServer.render_loop_enabled = false
	camera.queue_free()
	site.queue_free()
	await get_tree().process_frame
