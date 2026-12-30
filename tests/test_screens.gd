extends TestSuite
## The screens, and the scenery that follows the game.


func _test_screens() -> void:
	var site := await _site()
	Game.progress.money = 5000.0
	site.player.global_position = site.van.global_position + Vector3(0, 0.3, 2.5)
	for page: Dictionary in Clipboard.PAGES:
		site.clipboard.open(page.id)
		await get_tree().process_frame
		await get_tree().process_frame
		check(site.clipboard.is_open and site.clipboard._list.get_child_count() > 0, "the %s page opens" % page.name)
	site.clipboard.open("tools")
	(site.clipboard._list.find_child("work_gloves", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	check(Game.progress.held == "work_gloves", "the van sells gloves")
	site.clipboard.close()
	check(site.player.active, "and you're back to work")
	site.pause.open()
	check(get_tree().paused, "pausing stops the game")
	site.pause._settings()
	await get_tree().process_frame
	site.pause.close()
	check(not get_tree().paused, "and carrying on starts it")
	site.queue_free()
	await _frames(2)
	var title: Node = (load("res://game/ui/title.tscn") as PackedScene).instantiate()
	add_child(title)
	await _frames(2)
	for show: Callable in [title.show_settings, title.show_about, title._ask_new, title.show_save, title.show_main]:
		show.call()
		await get_tree().process_frame
		check(title._col.find_children("*", "Button", true, false).size() > 0, "every title page has a way back")
	title.queue_free()
	await _frames(2)


func _test_look_follows_the_state() -> void:
	var before := Look.of(Game.session)
	check(before.depot == (["cones"] as Array[String]) and before.crew == 0 and before.birds == 0 and before.homes == Look.HOMES[0], "a new city has only cones")
	Game.new_game()
	for n: int in [1, 10, 30, 60]:
		_have_down(n, 8)
		var l := Look.of(Game.session)
		check(l.depot.size() > before.depot.size() and l.homes > before.homes and l.done > before.done and l.birds >= before.birds, "%d down shows" % n)
		before = l
	check(before.crew == 8 and before.here == 1.0, "and the crew are there")
	Game.progress.place = 1
	check(Look.of(Game.session).here == 0.0, "the air is as dusty as the district you're in")


func _test_showing_changes_nothing() -> void:
	_have_down(52, 8)
	var site := await _site()
	Game.progress.notes = {"opening": true, "dot_start": true, "dot_market": true}
	Game.set_process(false)    # Time off, so anything that changes was changed by the scenery.
	site.player.active = false
	var text := SaveCodec.to_text(Game.session, 0.0)
	site.showing._on_fell(Game.city.lots[0], {})    # Just the scenery: a real one is something to talk about.
	Game.bought.emit("crew")
	Game.progress_changed.emit()
	site.look_from_above()
	Fx.at.damage(Vector3.ZERO, 12)
	Fx.at.chips(Vector3.ZERO, "metal")
	await _frames(60)
	site.overlook.close()
	await _frames(3)
	check(SaveCodec.to_text(Game.session, 0.0) == text, "the scenery leaves the game exactly as it was")
	check(site.showing.crew.size() == 8 and site.showing.depot.has("crane") and site.showing.depot.has("office"), "and shows all there is")
	check(site.showing.town.homes() == site.showing.look.homes, "with the town grown to match")
	check(site.player.camera.current and site.player.active, "back down puts you back where you were")
	Game.set_process(true)
	site.queue_free()
	await _frames(2)


func _test_the_scenery_only_listens() -> void:
	var changes := RegEx.create_from_string("\\b(tick|away|break_thing|break_glass|break_panel|settle|buy_\\w+|travel|save_game|load_game|new_game|import_code|start_again|hold)\\(|Game\\.(progress|session)\\.\\w+(\\.\\w+)*\\s*[-+*]?=[^=]|Game\\.(progress|session)\\.\\w+\\.connect")
	for f in DirAccess.get_files_at("res://game/show"):
		if f.ends_with(".gd"):
			var found := changes.search(FileAccess.get_file_as_string("res://game/show/" + f))
			check(found == null, "%s only reads%s" % [f, "" if found == null else ": " + found.get_string()])


func _test_scenery_as_you_go() -> void:
	var site := await _site()
	check(site.showing.crew.size() == 0 and not site.showing.depot.has("cabin"), "nobody's there at first")
	_have_down(12, 3)
	Game.bought.emit("crew")
	await _frames(60)
	check(site.showing.crew.size() == 3 and site.showing.depot.has("cabin") and site.showing.depot.has("second_skip"), "they turn up as you buy and build")
	site.queue_free()
	await _frames(2)


func _test_camera_eases_the_same_at_any_rate() -> void:
	var ends: Array[Vector3] = []
	for rate: int in [30, 60, 144]:
		var c := OrbitCamera.new()
		c.start(Vector3.ZERO, 0, 0.4, 60)
		c.turn(Vector2(1.0, 0.2))
		c.zoom(0.5)
		for i in rate:
			c.follow(1.0 / rate)
		ends.append(c.position)
		c.free()
	check(ends[0].distance_to(ends[1]) < 0.01 and ends[1].distance_to(ends[2]) < 0.01, "the camera ends up in the same place at 30, 60 and 144 frames a second")
	var c := OrbitCamera.new()
	c.start(Vector3.ZERO, 0, 0.4, 60)
	c.turn(Vector2(0, 50))
	c.zoom(0.0001)
	c.slide(Vector2(500, 500))
	for i in 600:
		c.follow(0.016)
	check(c.position.y > 1.0 and c.distance >= c.reach.x - 0.1 and c.bounds.grow(0.1).has_point(Vector2(c.middle.x, c.middle.z)), "and can't go underground or get lost")
	c.free()


func _test_many_gardens_cost_little() -> void:
	var draws: Array[int] = []
	for n: int in [20, 60]:
		Game.new_game()
		_have_down(n)
		var site := await _site()
		await _frames(5)
		draws.append(Batch.at.draws())
		site.queue_free()
		await _frames(3)
	check(draws[1] < 140, "sixty gardens are %d draws" % draws[1])
	check(draws[1] < draws[0] * 3, "and don't grow with every garden")


func _test_numbers_run_out() -> void:
	var fx := Fx.new()
	add_child(fx)
	var before := fx.get_child_count()
	for i in 500:
		fx.damage(Vector3.ZERO, i + 1.0)
		fx.money(Vector3.ZERO, i + 1.0, i % 2 == 0, 1.5)
		fx.chips(Vector3.ZERO, ["metal", "soft", "nothing"][i % 3])
	check(fx.get_child_count() == before, "a thousand numbers use the same few labels")
	fx.queue_free()
	await _frames(2)


func _test_the_new_pages() -> void:
	var site := await _site()
	_all_down(0.6)
	Game.session.career.points = 10
	site.open_clipboard("name")
	await get_tree().process_frame
	var b: Button = site.clipboard._list.find_child("own_gloves", true, false)
	check(b != null and not b.disabled, "a perk can be bought")
	b.pressed.emit()
	await get_tree().process_frame
	check(Game.session.career.perk("own_gloves") == 1 and Game.progress.held == "work_gloves", "with a press")
	for page: String in ["awards", "sign"]:
		site.open_clipboard(page)
		await get_tree().process_frame
		check(site.clipboard._list.find_children("*", "Label", true, false).size() > 3, "the %s page has something on it" % page)
	Game.session.surge.offer({"id": "things", "count": 3, "seconds": 30.0})
	Game.session.surge.begin(5.0)
	await _frames(3)
	check(site.hud._surge._job_plate.visible and site.hud._surge._surge_plate.visible, "the surge and the job are on the screen")
	site.queue_free()
	await _frames(2)


func _test_side_sheets() -> void:
	var site := await _site()
	Game.progress.money = 5000.0
	site.hud.rails.recount()
	check(site.hud.rails.offers("me") >= 6 and site.hud.rails.offers("settings") == 0, "the rail says there's something to buy")
	var clip := site.clipboard
	var middle := site.get_viewport().get_visible_rect().size / 2.0
	for page: Dictionary in Clipboard.PAGES:
		clip.open(page.id)
		await get_tree().create_timer(0.3).timeout
		check(not clip._sheet.get_rect().grow(40).has_point(middle), "the %s page leaves the middle clear" % page.name)
		check(clip._sheet.size.x <= Clipboard.WIDTH + 1 and clip._list.size.x <= Clipboard.INSIDE + 5, "%s fits its sheet (%s, %s)" % [page.name, clip._sheet.size, clip._list.get_combined_minimum_size()])
	clip.open("me")
	check(not site.hud._centre.visible and site.hud.visible, "the sights are put away, the money isn't")
	clip._picker.pick(10)
	var card: BuyCard = clip._cards[0]
	check(card.button.text.begins_with("10x\n$") and not card.button.disabled, "ten at once: %s" % card.button.text)
	card.button.pressed.emit()
	check(Game.progress.level("strength") == 10 and card._level.text == "10", "bought with one press")
	card.button.grab_focus()
	await get_tree().process_frame
	await get_tree().process_frame
	check(clip._tip.visible and clip._tip._shown.rows.size() >= 2, "and the card you're on says what more would do")
	check(not clip._tip.get_rect().has_point(middle), "without covering the middle")
	clip._picker.pick(Deal.MOST)
	Game.progress.money = 0.0
	clip.refresh()
	check(card.button.disabled, "with no money it can't be pressed")
	site.open_clipboard("me")
	check(not clip.is_open and site.player.active and site.hud._centre.visible, "the same tab again puts it away")
	await get_tree().create_timer(0.3).timeout
	check(not clip.visible, "out of sight")
	site.queue_free()
	await _frames(2)


func _test_settings_page() -> void:
	var site := await _site()
	var clip := site.clipboard
	clip.open("settings")
	var before := float(LGSettings.get_value("audio", "music"))
	var row: VolumeRow = clip._list.find_children("*", "", true, false).filter(func(n): return n is VolumeRow)[1]
	LGSettings.set_value("audio", "music", 0.4)
	row._turn(0.4)
	row.toggle()
	check(float(LGSettings.get_value("audio", "music")) == 0.0, "music off")
	row.toggle()
	check(float(LGSettings.get_value("audio", "music")) == 0.4, "and on again as loud as it was")
	LGSettings.set_value("audio", "music", before)
	var air: Atmosphere = site.find_children("*", "", true, false).filter(func(n): return n is Atmosphere)[0]
	for q: Array in Quality.NAMES:
		LGSettings.set_value("video", "quality", q[0])
		check(air.environment.ssao_enabled == Quality.TABLE[q[0]].ssao and (clip._sheet.material != null) == (q[0] != Quality.LOW), "%s quality takes at once" % q[1])
	LGSettings.set_value("video", "quality", Quality.HIGH)
	var desk: SaveDesk = clip._list.find_children("*", "", true, false).filter(func(n): return n is SaveDesk)[0]
	var was := Game.session
	desk.load_code("junk")
	check(Game.session == was and desk._news.text != "", "junk isn't loaded, and it says so")
	var code := Game.export_code()
	Game.progress.money = 77.0
	desk.loaded.disconnect(desk.loaded.get_connections()[0].callable)    # The test isn't a scene to change.
	desk._box.text = code
	var b: Button = desk.get_children().filter(func(n): return n is Button and n.text.begins_with("Load"))[0]
	b.pressed.emit()
	check(Game.progress.money == 77.0, "one press only asks")
	await get_tree().create_timer(SaveDesk.THINK + 0.1).timeout
	b.pressed.emit()
	check(Game.progress.money == 0.0, "the second does it")
	site.queue_free()
	await _frames(2)


func _test_sheets_by_hand() -> void:
	LGInput.extend_ui_actions()
	var site := await _site()
	Game.progress.money = 5000.0
	var clip := site.clipboard
	await _press(KEY_U)
	check(clip.is_open and clip.page == "me", "U opens the upgrades")
	await get_tree().create_timer(0.3).timeout
	await _click(clip._cards[0].button.get_global_rect().get_center())
	check(Game.progress.level("strength") == 1, "a click on a price buys")
	await get_tree().process_frame
	check(clip._tip.visible, "with the tooltip up")
	await _press(KEY_B)
	check(clip.amount == 10, "B goes to ten at once")
	await _click((site.hud.rails._tabs["awards"].button as Button).get_global_rect().get_center())
	check(clip.is_open and clip.page == "awards", "a tab on the other side changes page")
	await _press(KEY_K)
	check(not clip.is_open and site.player.active, "its key again puts it away")
	await _press(KEY_TAB)
	check(clip.is_open and clip.page == "awards", "Tab goes back to the page you were on")
	await _click(site.get_viewport().get_visible_rect().size / 2.0)
	check(not clip.is_open, "and a click on the city goes back to it")
	clip.open("settings")
	await get_tree().create_timer(0.3).timeout
	var box: TextEdit = clip._list.find_child("Code", true, false)
	box.text = ""
	box.grab_focus()
	await _press(KEY_U, 117)
	await _press(KEY_K, 107)
	await _press(KEY_B, 98)
	await _press(KEY_BACKSPACE)
	check(clip.is_open and clip.page == "settings" and box.text == "uk", "typing in the save box is only typing (%s)" % box.text)
	await _press(KEY_ESCAPE)
	check(not clip.is_open and not get_tree().paused, "Esc puts it away without pausing")
	site.queue_free()
	await _frames(2)
