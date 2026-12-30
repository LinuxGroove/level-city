extends Node
## Takes pictures of the game at set moments, to look at after a change:
##   godot --path . tools/shots.tscn -- --out=/some/folder [--only=street,kitchen]

var _out := "user://shots"
var _only := PackedStringArray()
var site: Site
var _quick := false        ## For what's over in a moment.


func _ready() -> void:
	Game.saving = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--only="):
			_only = a.trim_prefix("--only=").split(",")
	DirAccess.make_dir_recursive_absolute(_out)
	LGSettings.register_defaults(GameConfig.SETTING_DEFAULTS)
	LGInput.register_actions(GameConfig.ACTIONS, 0.2)
	LGInput.extend_ui_actions()
	SiteTheme.apply(get_tree().root)
	for m in get_method_list():
		if m.name.begins_with("shot_") and (_only.is_empty() or m.name.trim_prefix("shot_") in _only):
			await _site()
			await call(m.name)
			await _save(m.name.trim_prefix("shot_"))
			site.queue_free()
			await get_tree().process_frame
	get_tree().quit()


func _site() -> void:
	Game.new_game()
	Game.set_process(true)
	Game.progress.notes = {"opening": true, "dot_start": true}
	site = Site.new()
	add_child(site)
	await _frames(3)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Lets the game run on without drawing it, which is most of the time a
## software renderer takes.
func _frames(n: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in n:
		await get_tree().physics_frame
	await get_tree().process_frame


func _save(name: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 2 if _quick else 9:    # A reflection probe takes a few frames to look round.
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(name + ".png"))
	_quick = false
	print("saved ", name)


## Stands you in the first house's own space, looking at a point in it.
func _stand(at: Vector3, look: Vector3, settle := 30) -> void:
	var h := site.houses[0]
	var m := Vector3(h.lot.get_plan().mirror, 1, 1)
	site.player.global_position = h.global_transform * (at * m)
	site.player.face(h.global_transform * (look * m))
	site._open_near()
	await _frames(settle)


func _kit(tools: Array, held: String, strength := 0, money := 0.0) -> void:
	for t: String in tools:
		Game.progress.tools[t] = 0
	Game.progress.levels["strength"] = strength
	Game.progress.money = money
	Game.progress.hold(held)
	Game.progress_changed.emit()


func shot_street() -> void:
	await _frames(20)


func shot_front() -> void:
	await _stand(Vector3(1.5, 0.1, 13), Vector3(-0.5, 4, 0))


func shot_kitchen() -> void:
	await _stand(Vector3(0.2, 0.1, -2.9), Vector3(-2.3, 0.9, -5.3))


func shot_dining() -> void:
	await _stand(Vector3(1.0, 0.1, 1.2), Vector3(-2, 0.7, 0))


func shot_living() -> void:
	await _stand(Vector3(1.2, 0.1, 2.6), Vector3(-3, 0.9, 4.6))


func shot_stairs() -> void:
	await _stand(Vector3(-2.6, 0.1, -1.0), Vector3(2.5, 1.6, -1.4))


func shot_bedroom() -> void:
	await _stand(Vector3(-0.6, 3.1, 2.8), Vector3(-2.6, 3.7, 5.2))


func shot_smash() -> void:
	_kit([], "bare_hands", 2, 38)
	await _stand(Vector3(-2.3, 0.1, -4.1), Vector3(-2.4, 0.95, -5.1), 10)
	for i in 3:
		site.player.swing()
		await _frames(18)


func shot_sledge() -> void:
	_kit(["work_gloves", "axe", "pickaxe", "sledgehammer"], "sledgehammer", 12, 4182)
	await _stand(Vector3(0.6, 0.1, 3.5), Vector3(-0.6, 1.4, 2.0), 10)
	for i in 3:
		site.player.swing()
		await _frames(int(60 / 0.9) + 2)
	site.player.swing()
	await _frames(30)


func shot_pickaxe() -> void:
	_kit(["work_gloves", "axe", "pickaxe"], "pickaxe", 9, 640)
	await _stand(Vector3(-1.2, 0.1, 2.6), Vector3(-3.4, 1.0, 5.0), 10)
	site.player.swing()
	await _frames(12)


func shot_axe() -> void:
	_kit(["work_gloves", "axe"], "axe", 9, 640)
	await _stand(Vector3(0.9, 0.1, 1.4), Vector3(-1.6, 0.8, 0.4), 10)


func shot_survey() -> void:
	await _stand(Vector3(3.5, 0.1, 12), Vector3(-0.5, 2, 0))
	site.survey(true)
	await _frames(4)


func _drop(wait: int) -> void:
	_kit(["work_gloves", "axe", "pickaxe", "sledgehammer"], "sledgehammer", 14, 9120)
	await _stand(Vector3(3, 0.1, 16.5), Vector3(0, 3.5, 0), 10)
	var h := site.houses[0]
	for i: int in h.structure.supports.slice(0, h.structure.needed()):
		h.take_out(i)
	await _frames(int(Session.COUNTDOWN * 60) + wait)


func shot_falling() -> void:
	await _drop(55)


func shot_dust() -> void:
	await _drop(110)


func shot_rubble() -> void:
	await _drop(60 * 8)


func shot_greened() -> void:
	for i in 6:
		site.houses[i * 2].lot.down = true
		site.houses[i * 2].lot.cleared_at = [-2000.0, -100.0, -700.0][i % 3]
		Game.session.clock = 1.0
		site.houses[i * 2].lot.cleared_at = 0.0
		site.houses[i * 2].queue_free()
	Game.session.clock = 5000.0
	for i in 6:
		var lot := site.houses[i * 2].lot
		lot.cleared_at = 5000.0 - [2000.0, 100.0, 700.0][i % 3]
		var h := House.make(lot, Street.lot_xform(0, lot.number), site.debris)
		site.houses[i * 2] = h
		site.add_child(h)
	site.player.global_position = Vector3(-58, 0.1, 3)
	site.player.face(Vector3(-30, 1.5, -12))
	await _frames(20)


func shot_clipboard() -> void:
	_kit(["work_gloves", "axe"], "axe", 5, 640)
	site.player.global_position = site.van.global_position + Vector3(0, 0.3, 3)
	site.player.face(site.van.global_position + Vector3.UP)
	await _frames(5)
	site.clipboard.open("me")
	await _frames(5)


func shot_shop() -> void:
	await shot_clipboard()
	site.clipboard.open("tools")
	await _frames(5)


func shot_map() -> void:
	await shot_clipboard()
	for i: int in [0, 1, 2, 5]:
		Game.city.lots[i].down = true
	site.clipboard.open("map")
	await _frames(5)


## Drawn all the way, since particles only move when they're drawn. Run it with
## --fixed-fps 10 or it takes an age.
func shot_dustcloud() -> void:
	await _stand(Vector3(3, 0.1, 16.5), Vector3(0, 3.5, 0), 4)
	RenderingServer.render_loop_enabled = true
	await get_tree().process_frame
	site.houses[0].hide()
	for k in 12:
		Fx.at.dust(site.houses[0].global_transform * Vector3(randf_range(-5, 5), randf_range(0.5, 3.0), randf_range(-7, 7)), 7.0, Color("cdbda8"))
	for i in 6:
		await RenderingServer.frame_post_draw


func shot_save() -> void:
	await shot_title()
	(get_child(get_child_count() - 1) as Node).show_save()
	await _frames(5)


func shot_title() -> void:
	site.queue_free()
	Game.new_game()
	var title: Node = (load("res://game/ui/title.tscn") as PackedScene).instantiate()
	site = title.get_child(0) as Site if title.get_child_count() else null
	add_child(title)
	await _frames(3)
	site = title.get_child(0)
	site.tree_exited.connect(title.queue_free)


func shot_opening() -> void:
	var o := Opening.new()
	site.hud.visible = false
	site.add_child(o)
	await _frames(20)


# --- Heavy swings, throwing, guns, and Market Row -------------------------------

func _row(at: Vector3, look: Vector3, n := 0) -> void:
	site.queue_free()
	await get_tree().process_frame
	Game.new_game()
	Game.progress.notes = {"opening": true, "dot_start": true, "dot_market": true}
	Game.progress.district = 1
	Game.progress.place = 1
	Game.progress.money = 61250.0
	Game.progress.levels = {"strength": 16}
	for t: String in ["work_gloves", "axe", "pickaxe", "sledgehammer"]:
		Game.progress.tools[t] = 1
	Game.progress.hold("sledgehammer")
	site = Site.new()
	add_child(site)
	await _frames(3)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var h := site.houses[n]
	var m := h.lot.plan.mirror
	site.player.global_position = h.global_transform * (at * Vector3(m, 1, 1))
	site.player.face(h.global_transform * (look * Vector3(m, 1, 1)))
	await _frames(20)


func shot_wound() -> void:
	await shot_kitchen()
	_kit(["work_gloves", "axe", "pickaxe", "sledgehammer"], "sledgehammer", 9, 900)
	await _frames(3)
	site.player.set_physics_process(false)
	site.player.wind(0.8)
	await _frames(2)


func shot_fist() -> void:
	await shot_kitchen()
	site.player.set_physics_process(false)
	site.player.wind(0.8)
	await _frames(2)


func shot_carry() -> void:
	await shot_dining()
	_kit(["work_gloves"], "work_gloves", 16, 900)
	var h := site.houses[0]
	var i := h.lot.plan.things.find_custom(func(t): return t.id == "dining_chair")
	site.player.carry.take(h._things[i])
	site.player.hands.carry(true)
	Input.action_press("heavy")
	await _frames(4)
	Input.action_release("heavy")
	site.player.set_physics_process(false)


## The same in a later district, near its nth building.
func _district(place: int, at: Vector3, look: Vector3, n := 0, tools := []) -> void:
	site.queue_free()
	await get_tree().process_frame
	Game.new_game()
	Game.progress.notes = {"opening": true, "dot_start": true, "dot_market": true, "dot_place_%d" % place: true}
	Game.progress.district = place
	Game.progress.place = place
	Game.progress.money = [0, 61e3, 820e3, 6.2e6, 48e6, 910e6][place]
	Game.progress.levels = {"strength": [0, 16, 20, 24, 30, 38][place]}
	for t: String in ["work_gloves", "axe", "pickaxe", "sledgehammer"] + tools:
		Game.progress.tools[t] = 0
	Game.progress.held = tools[-1] if not tools.is_empty() else "sledgehammer"
	site = Site.new()
	add_child(site)
	await _frames(3)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var h := site.houses[n]
	site.van.visible = false
	site.player.global_position = h.global_transform * at
	site.player.face(h.global_transform * look)
	site._open_near()
	await _frames(20)


func shot_oldtown() -> void:
	await _district(2, Vector3(9, 0.1, 16.5), Vector3(-1, 4.0, 4), 2)


func shot_flat() -> void:
	await _district(2, Vector3(-1, 0.1, 4.6), Vector3(-1.6, 1.2, -2), 2)


func shot_works() -> void:
	await _district(3, Vector3(15, 0.1, 18), Vector3(0, 4.0, 4), 2)


func shot_hall() -> void:
	await _district(3, Vector3(-1.5, 0.1, 7.0), Vector3(1.0, 1.6, -3), 2)


func shot_chimney() -> void:
	await _district(3, Vector3(12, 0.1, 17), Vector3(0, 9.0, 0), 46)


func shot_midtown() -> void:
	await _district(4, Vector3(15, 0.1, 20), Vector3(0, 9.0, 2), 2)


func shot_office() -> void:
	await _district(4, Vector3(0, 0.1, 6.6), Vector3(-2.0, 1.2, -3), 2)


func shot_canal() -> void:
	await _district(4, Vector3(4, 0.1, -13.0), Vector3(-7, 0.6, -19), 2)


func shot_spires() -> void:
	await _district(5, Vector3(17, 0.1, 24), Vector3(-2, 17.0, 0), 2)


func shot_lobby() -> void:
	await _district(5, Vector3(0.6, 0.1, 9.4), Vector3(-2.5, 3.6, 0), 2)


## Something in your hands, as you'd see it.
func _holding(id: String, place := 2, at := Vector3(-1, 0.1, 4.6), look := Vector3(-1.6, 1.2, -2)) -> void:
	await _district(place, at, look, 2, [id])
	site.player.set_physics_process(false)


func shot_tool_rifle() -> void:
	await _holding("assault_rifle")


func shot_tool_long() -> void:
	await _holding("long_rifle")
	site.player.hands.aiming = true
	await _frames(20)


func shot_tool_grinder() -> void:
	await _holding("angle_grinder")
	site.player.hands.aiming = true
	await _frames(20)


func shot_tool_breaker() -> void:
	await _holding("demolition_hammer")


func shot_tool_rig() -> void:
	await _holding("knuckle_rig")


func shot_tool_charges() -> void:
	await _holding("shaped_charges", 4, Vector3(-1.5, 0.1, 3.4), Vector3(-2.9, 1.5, 0.8))
	site.player._aim()
	site.player.stick_on()
	await _frames(40)


func shot_tool_plan() -> void:
	await _holding("implosion_plan", 4, Vector3(-1.5, 0.1, 3.4), Vector3(-2.9, 1.5, 0.8))


func shot_tool_excavator() -> void:
	await _holding("excavator", 4, Vector3(3.0, 0.1, 18.5), Vector3(5.6, 1.0, 13))
	site.player.set_physics_process(true)
	await _frames(60)


func shot_tool_ball() -> void:
	await _holding("wrecking_ball", 4, Vector3(3.0, 0.1, 20), Vector3(0.0, 2.6, 8))
	site.player.set_physics_process(true)
	await _frames(60)


func shot_people() -> void:
	site.player.global_position = site.van.global_transform * Vector3(-6.5, 0.1, 0.8)
	site.player.face(site.van.global_transform * Vector3(-1.5, 1.2, 0.0))
	await _frames(40)


func shot_letter() -> void:
	var h: House = site.houses.filter(func(b: House): return b.lot.letter == 0)[0]
	h.open()
	var at: Vector3 = h.middle_of(h._things[h.lot.letter_on()])
	site.player.global_position = at + (h.global_position - at).normalized() * 1.5
	site.player.global_position.y = h.global_position.y + h.lot.plan.floor_y(h.lot.plan.things[h.lot.letter_on()].storey) + 0.05
	site.player.face(at)
	await _frames(20)


func _ended(steps: int) -> void:
	for l in Game.city.lots:
		l.down = true
		l.cleared_at = -5000.0
	for k in [1, 3, 5, 8]:
		Game.progress.letters[str(k)] = "done"
	site.queue_free()
	await get_tree().process_frame
	site = Site.new()
	add_child(site)
	await _frames(3)
	site.end()
	for i in steps:
		site.ending._next()
	await _frames(10)


func shot_ending() -> void:
	await _ended(1)


func shot_hill_sign() -> void:
	await _ended(3)


func shot_credits() -> void:
	await _ended(4)
	site.ending._roll.position.y = 40


func shot_offer() -> void:
	await _ended(3)
	site.ending._offer()


func shot_market() -> void:
	await _row(Vector3(16, 0.1, 13.5), Vector3(-2, 2.6, 2))


func shot_shopfront() -> void:
	await _row(Vector3(-1.0, 0.1, 13.5), Vector3(0.5, 2.6, 0), 2)


func shot_shopside() -> void:
	await _row(Vector3(14, 0.1, 9), Vector3(6, 2.2, 0), 4)


func shot_shopfloor() -> void:
	await _row(Vector3(1.8, 0.05, 5.0), Vector3(-4, 1.0, 0))


func shot_shopfloor2() -> void:
	await _row(Vector3(-6.9, 0.05, 5.0), Vector3(2, 1.0, 0), 1)


func shot_arcade() -> void:
	await _row(Vector3(4.2, 0.05, 5.0), Vector3(5.6, 1.0, 0), 1)


func shot_stockroom() -> void:
	await _row(Vector3(0.2, 0.05, -2.6), Vector3(-4, 0.9, -4.6))


func _gun(id: String, aim: bool) -> void:
	await _row(Vector3(3.5, 0.05, 11), Vector3(2, 1.5, 6), 2)
	Game.progress.tools[id] = 0
	Game.progress.hold(id)
	await _frames(3)
	if aim:
		Input.action_press("heavy")
	await _frames(20)
	Input.action_release("heavy")
	site.player.set_physics_process(false)
	site.player.hands.aiming = aim


func shot_pistol() -> void:
	await _gun("pistol", false)


func shot_pistol_aimed() -> void:
	await _gun("pistol", true)


func shot_shotgun() -> void:
	await _gun("shotgun", false)


func shot_shotgun_aimed() -> void:
	await _gun("shotgun", true)


func shot_rowmap() -> void:
	await _row(Vector3(0, 0.1, 13), Vector3(0, 2, 0))
	Game.progress.levels["crew"] = 1
	for i: int in [0, 1, 5]:
		Game.city.in_district(1)[i].down = true
	site.clipboard.open("map")
	await _frames(5)


func shot_rowtools() -> void:
	await shot_rowmap()
	site.player.global_position = site.van.global_position + Vector3(0, 0.3, 3)
	site.clipboard.open("tools")
	await _frames(5)


# --- How the place changes ------------------------------------------------------

## The district with this many buildings down, and what goes with it.
func _progressed(place: int, down: int, crew: int) -> void:
	site.queue_free()
	await get_tree().process_frame
	Game.new_game()
	Game.progress.notes = {"opening": true, "dot_start": true, "dot_market": true}
	Game.progress.district = place
	Game.progress.place = place
	Game.progress.levels = {"crew": crew, "strength": 10}
	Game.progress.broken = {"mug": down * 40}
	Game.session.clock = 9000.0
	var lots := Game.city.in_district(place)
	for i in down:
		var lot := lots[(i * 7) % lots.size()]
		lot.down = true
		lot.cleared_at = 9000.0 - [2000.0, 300.0, 900.0, 20.0][i % 4]
	site = Site.new()
	add_child(site)
	await _frames(12)


func _above(at: Vector3, yaw: float, pitch: float, away: float) -> void:
	site.look_from_above()
	site.overlook.camera.drifts = false
	site.overlook.camera.start(at, yaw, pitch, away)
	await _frames(6)


func shot_above_early() -> void:
	await _above(Vector3(-20, 0, 40), -0.6, 0.45, 105)


func shot_above_late() -> void:
	await _progressed(0, 45, 8)
	await _above(Vector3(-20, 0, 40), -0.6, 0.45, 105)


func shot_depot_early() -> void:
	await _above(Vector3(-70, 0, 24), 1.2, 0.32, 30)


func shot_depot_late() -> void:
	await _progressed(0, 52, 8)
	await _above(Vector3(-70, 0, 24), 1.2, 0.32, 30)


func shot_crew() -> void:
	await _progressed(0, 52, 8)
	site.player.global_position = Vector3(-65.0, 0.1, 22)
	site.player.face(Vector3(-71, 1.2, 18.5))
	await _frames(20)


func shot_hill() -> void:
	await _progressed(0, 45, 8)
	site.player.global_position = Vector3(-50, 0.1, 34)
	site.player.face(Vector3(-520, 70, 330))
	await _frames(5)


## Drawn as it happens, since particles only move when they're drawn.
func shot_hit() -> void:
	_kit(["work_gloves", "axe", "pickaxe", "sledgehammer"], "sledgehammer", 6, 4182)
	await _stand(Vector3(-2.3, 0.1, -3.9), Vector3(-2.4, 0.95, -5.1), 10)
	RenderingServer.render_loop_enabled = true
	for i in 3:
		site.player.swing()
		await _drawn(4)
	_quick = true


func shot_sparks() -> void:
	_kit(["work_gloves", "axe", "pickaxe", "sledgehammer"], "sledgehammer", 14, 4182)
	await _stand(Vector3(3, 0.1, 16.5), Vector3(0, 2.0, 5), 10)
	RenderingServer.render_loop_enabled = true
	var i := 0
	for kind: String in ["metal", "glass", "wood", "cheer"]:
		Fx.at.chips(site.player.camera.global_transform * Vector3(-1.2 + 0.8 * i, 0.2, -2.0), kind, 1.0)
		i += 1
		Fx.at.damage(site.player.camera.global_transform * Vector3(-1.6 + 0.8 * i, 0.1, -2.0), 9.0 * i * i)
	_quick = true


func _drawn(n: int) -> void:
	for i in n:
		await RenderingServer.frame_post_draw


func shot_tuned() -> void:
	_kit(["work_gloves", "axe", "pickaxe", "sledgehammer"], "sledgehammer", 14, 4182)
	Game.progress.tools["sledgehammer"] = 4
	Game.progress.tools["work_gloves"] = 2
	Game.progress_changed.emit()
	await _stand(Vector3(3, 0.1, 16.5), Vector3(0, 2.6, 5), 20)


# --- Awards, reputation and surges ----------------------------------------------

func _travelled() -> void:
	await _progressed(1, 44, 3)
	var c := Game.session.career
	c.stats = {"things": 4307.0, "buildings": 104.0, "clean": 38.0, "full_chains": 21.0, "surges": 9.0, "jobs": 4.0, "earned": 41_200_000.0, "tools": 5.0, "kinds": 34.0, "districts": 1.0, "cities": 1.0}
	c.city = 2
	c.points = 7
	c.perks = {"own_gloves": 1, "old_muscle": 2, "good_name": 2, "old_hands": 1}
	Game.progress.money = 48_213_000.0
	Game.session.check_awards()


func shot_name() -> void:
	await _travelled()
	site.clipboard.open("name")
	await _frames(4)


func shot_name_more() -> void:
	await shot_name()
	site.clipboard._scroll.scroll_vertical = 330


func shot_awards() -> void:
	await _travelled()
	site.clipboard.open("awards")
	await _frames(4)


func shot_sign() -> void:
	await _travelled()
	site.clipboard.open("sign")
	await _frames(4)


func shot_me_scientific() -> void:
	await _travelled()
	Num.style = Num.SCIENTIFIC
	site.clipboard.open("me")
	await _frames(4)


func shot_surge() -> void:
	Num.style = Num.SHORT
	_kit(["work_gloves", "axe", "pickaxe", "sledgehammer"], "sledgehammer", 14, 4182)
	await _stand(Vector3(3, 0.1, 16.5), Vector3(0, 2.0, 5), 10)
	Game.session.surge.offer({"id": "material", "material": "ceramic", "count": 8, "seconds": 75.0})
	Game.session.surge.job.done = 3
	Game.session.surge.begin(20.0)
	Game.awarded.emit(Catalog.awards()[1])
	await _frames(6)


# --- The glass --------------------------------------------------------------------

## Somebody busy, with a sheet open and one of its cards picked out.
func _sheet(page: String, card := "", scroll := 0) -> void:
	await _stand(Vector3(3, 0.1, 16.5), Vector3(0, 2.0, 5), 10)
	Game.session._took(5400.0)
	Game.session.tick(200.0)
	Game.session.surge.stop()
	site.clipboard.open(page)
	await _frames(4)
	site.clipboard._scroll.scroll_vertical = scroll
	for c: BuyCard in site.clipboard._cards:
		if c.id == card:
			c.button.grab_focus()
	site.hud.rails.recount()
	await get_tree().create_timer(0.4).timeout


func shot_glass_hud() -> void:
	Num.style = Num.SHORT
	_kit(["work_gloves", "axe", "pickaxe"], "pickaxe", 9, 6182)
	await _sheet("me")
	site.clipboard.close()
	await _frames(20)
	site.hud.rails.recount()


func shot_glass_upgrades() -> void:
	_kit(["work_gloves", "axe", "pickaxe"], "pickaxe", 9, 6182)
	await _sheet("me", "swing_speed")
	site.clipboard._picker.pick(10)
	await _frames(4)


func shot_glass_tools() -> void:
	_kit(["work_gloves", "axe", "pickaxe"], "pickaxe", 9, 26182)
	await _sheet("tools", "sledgehammer")


func shot_glass_name() -> void:
	await _travelled()
	await _sheet("name", "good_name", 90)


func shot_glass_settings() -> void:
	_kit(["work_gloves", "axe"], "axe", 5, 640)
	await _sheet("settings")


func shot_glass_low() -> void:
	LGSettings.set_value("video", "quality", Quality.LOW, false)
	_kit(["work_gloves", "axe"], "axe", 5, 640)
	await _sheet("map")


## A firm that's been going for a while.
func _firm(kinds: Array, plans: Array, money := 2.4e6) -> void:
	for i in kinds.size():
		Game.progress.machines[kinds[i]] = 23 - i * 6
	for id: String in plans:
		Game.progress.plans[id] = true
	_kit(["work_gloves", "axe", "pickaxe", "sledgehammer"], "sledgehammer", 18, money)
	Game.session.yours = []
	Game.session._on = null
	Game.session.tick(0.1)
	Game.progress.work = Game.session.working_on().worth() * 0.43
	site.showing.refresh()


func shot_glass_machines() -> void:
	_firm(["labourer", "mini_digger", "skid_steer"], ["digger_hire", "skid_steers"], 90_000.0)
	await _sheet("machines", "mini_digger")


func shot_glass_plans() -> void:
	_firm(["labourer", "mini_digger"], ["digger_hire", "proper_boots", "wider_swing"], 5_000.0)
	await _sheet("plans", "site_office")


func shot_machines_small() -> void:
	await _at_work(["labourer", "mini_digger", "skid_steer"], 9.0)


func shot_machines_middling() -> void:
	await _at_work(["bulldozer", "crane_and_ball", "blasting_team"], 14.0)


func shot_machines_big() -> void:
	await _at_work(["high_reach_rig", "tower_eater"], 18.0)


## Stands you in the road, watching them.
func _at_work(kinds: Array, back: float) -> void:
	Game.set_process(false)    # They'd be done with it before the picture was.
	_firm(kinds, [])
	Game.progress.work = 0.0
	var h := site.houses[Game.session.working_on().number]
	site.player.global_position = h.global_transform * Vector3(back * 0.35, 0.1, h.lot.get_plan().half.y + back)
	site.set_process(false)
	site.player.face(h.global_transform * Vector3(0, 2.6, h.lot.plan.half.y))
	await _frames(25)
	site.showing.refresh()
	await _frames(20)


## Every model of the later districts side by side, to check their colours.
func shot_lineup() -> void:
	var x := 0.0
	var z := 0.0
	for t: Dictionary in Catalog.things_in(1) + Catalog.things_in(2) + Catalog.things_in(3) + Catalog.things_in(4) + Catalog.things_in(5):
		var mi := MeshInstance3D.new()
		mi.mesh = Kit.thing(t.id)
		var box := mi.mesh.get_aabb()
		if x + box.size.x > 46.0:
			x = 0.0
			z -= 6.5
		site.add_child(mi)
		mi.global_position = Vector3(300 + x - box.position.x, 0.02, z)
		x += box.size.x + 0.8
	var cam := Camera3D.new()
	site.add_child(cam)
	cam.global_position = Vector3(323, 17, 24)
	cam.look_at(Vector3(323, 0, -8))
	cam.make_current()
	site.hud.visible = false
