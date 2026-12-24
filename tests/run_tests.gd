extends Node
## Headless tests:
##   godot --headless --path . tests/run_tests.tscn
##   godot --headless --path . tests/run_tests.tscn -- --only=_test_rules

var failed := 0
var passed := 0


func _ready() -> void:
	Game.saving = false
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	for m in get_method_list():
		if m.name.begins_with("_test_") and (only == "" or m.name == only):
			var before := failed
			Game.new_game()
			await call(m.name)
			print("%s %s" % ["ok  " if failed == before else "FAIL", m.name])
	print("%d checks passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed else 0)


## A Site with nobody's save behind it, and the house next to the player.
func _site() -> Site:
	LGSettings.register_defaults(GameConfig.SETTING_DEFAULTS)
	LGInput.register_actions(GameConfig.ACTIONS, 0.2)
	Game.progress.notes = {"opening": true}
	var site := Site.new()
	add_child(site)
	await _frames(2)
	return site


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## Owning everything, and strong enough to use it.
func _equip(held := "sledgehammer") -> void:
	for t: Dictionary in Catalog.tools():
		if int(t.district) == 0:
			Game.progress.tools[t.id] = 0
	Game.progress.levels["strength"] = 20
	Game.progress.hold(held)


func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		printerr("  failed: ", what)


func near(a: float, b: float) -> bool:
	return absf(a - b) <= 1e-6 * maxf(1.0, maxf(absf(a), absf(b)))


# --- The rules ---------------------------------------------------------------

func _test_rules() -> void:
	var cases: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/rules_cases.json"))
	var wrong := 0
	for c: Dictionary in cases:
		var tool := Catalog.tool(c.tool)
		var thing := Catalog.thing(c.thing)
		var dmg := Rules.damage(tool, thing, int(c.strength_level), int(c.tune))
		var ok: bool = near(dmg, c.damage) and (Rules.blocked_by(tool, thing, int(c.strength_level)) == "") == c.breaks
		if not ok or not near(Rules.payout(thing.value, c.chain, int(c.salvage), c.clean, tool.gun), c.payout):
			wrong += 1
	check(cases.size() >= 300 and wrong == 0, "%d of %d worked answers differ from the balance script" % [wrong, cases.size()])
	check(Rules.money(0) == "$0" and Rules.money(1234.9) == "$1,234" and Rules.money(12_345) == "$12,345"
			and Rules.money(1_250_000) == "$1.25M" and Rules.money(51.3e9) == "$51.3B", "money reads right")


func _test_everything_can_be_broken() -> void:
	for t: Dictionary in Catalog.data().things + Catalog.data().buildings:
		var ways: Array = Catalog.tools().filter(func(k): return int(k.district) <= int(t.district) and not k.gun \
				and Rules.blocked_by(k, t, 40) == "")
		check(not ways.is_empty(), "%s can be broken with what's sold by its district" % t.name)


func _test_progress() -> void:
	var p := Game.progress
	check(p.strength() == 1 and not p.buy_upgrade("strength"), "you start with nothing")
	p.money = 200.0
	check(p.buy_tool("work_gloves") and p.held == "work_gloves" and is_equal_approx(p.money, 50.0), "buying gloves")
	check(not p.buy_tool("work_gloves") and not p.buy_tool("pistol"), "nothing sells twice or before its district")
	check(p.buy_upgrade("strength") and p.strength() == 4 and is_equal_approx(p.money, 40.0), "buying Strength")
	check(p.blocked_by(Catalog.thing("bookcase")) == "class" and p.blocked_by(Catalog.thing("radio")) == ""
			and p.blocked_by(Catalog.thing("fridge")) == "class", "what's in the way")


# --- The city ----------------------------------------------------------------

func _test_city_counts() -> void:
	check(Game.city.lots.size() == 334, "334 buildings")
	var have := {}
	for l in Game.city.lots:
		for id: String in l.counts:
			have[id] = have.get(id, 0) + l.counts[id]
	for t: Dictionary in Catalog.data().things:
		check(have.get(t.id, 0) == int(t.count), "%s: %d of %d" % [t.name, have.get(t.id, 0), t.count])


func _test_house_plans() -> void:
	var a := 0
	for l in Game.city.in_district(0):
		var plan := l.get_plan()
		var n := {}
		for t in plan.things:
			n[t.id] = n.get(t.id, 0) + 1
		check(n == l.counts, "house %d holds what it should" % l.number)
		for i in plan.things.size():
			var t: Dictionary = plan.things[i]
			check(t.on < i, "house %d: %s stands on something placed before it" % [l.number, t.id])
			var p: Vector3 = t.xform.origin
			var outside: bool = t.id in ["dead_tree", "tree_stump"]
			check(outside or (absf(p.x) < HousePlan.HALF_W and absf(p.z) < HousePlan.HALF_D), "house %d: %s is indoors" % [l.number, t.id])
		var s := Structure.new(l)
		a += s.supports.size()
		check(s.needed() >= 8 and s.needed() < s.supports.size(), "house %d stands on enough walls" % l.number)
	check(a > 0, "supports counted")
	var again := HousePlan.new(Game.city.lots[7])
	check(again.things == Game.city.lots[7].get_plan().things, "a house is the same every time")


func _test_structure() -> void:
	var lot := Game.city.lots[0]
	var s := Structure.new(lot)
	check(s.stability() == 1.0 and not s.falls(), "a whole house stands")
	for i in s.needed() - 1:
		lot.walls_gone[s.supports[i]] = true
	check(not s.falls() and s.stability() > 0.0, "one wall short, it still stands")
	lot.walls_gone[s.supports[s.needed() - 1]] = true
	check(s.falls() and s.stability() == 0.0, "then it goes")
	check(near(s.panel_integrity() * s.needed(), lot.building.integrity), "the walls add up to the building")


func _test_saves() -> void:
	var lot := Game.city.lots[3]
	Game.progress.money = 1234.5
	Game.progress.levels["strength"] = 7
	Game.broke(lot, 4)
	lot.walls_gone[2] = true
	Game.city.lots[9].down = true
	Game.city.lots[9].cleared_at = 12.0
	var was: Dictionary = JSON.parse_string(JSON.stringify(Game.snapshot()))
	check(Game.restore(was), "a save loads")
	check(JSON.parse_string(JSON.stringify(Game.snapshot())) == was, "and is the same afterwards")
	check(Game.city.lots[3].gone.has(4) and Game.city.lots[9].down and Game.progress.level("strength") == 7, "with everything in it")
	check(not Game.restore({"version": 99}), "a save from the future is refused")


## A tireless player with no legs: breaks whatever pays best, buys whatever is
## cheapest, and has to clear Maple Court without ever getting stuck.
func _test_maple_court_can_be_cleared() -> void:
	var p := Game.progress
	var time := 0.0
	var first_house := 0.0
	var left := Game.city.in_district(0)
	for lap in 3:
		for lot: Lot in left:
			var s := Structure.new(lot)
			while not lot.down:
				_spend_freely(p)
				var best := -1
				var rate := 0.0
				for i in lot.get_plan().things.size():
					if not lot.gone.has(i):
						var t := Catalog.thing(lot.plan.things[i].id)
						var by := p.owned_tool_for(t)
						if by != "":
							var secs := 1.8 + ceilf(t.integrity / p.damage_to(t, by)) / Rules.swings_per_second(Catalog.tool(by), p.level("swing_speed"))
							if t.value / secs > rate:
								rate = t.value / secs
								best = i
				var ram := p.owned_tool_for(lot.building)
				var fell := 0.0
				if ram != "":
					fell = s.needed() * (2.0 + ceilf(s.panel_integrity() / p.damage_to(lot.building, ram))
							/ Rules.swings_per_second(Catalog.tool(ram), p.level("swing_speed"))) + 30.0
				if best >= 0 and (ram == "" or lot.building.value / fell < rate):
					time += Catalog.thing(lot.plan.things[best].id).value / rate
					Game.broke(lot, best)
				elif ram != "":
					time += fell
					Game.collapsed(lot)
					if first_house == 0.0:
						first_house = time
				else:
					break    # Next house: this one needs more than we have.
		left = left.filter(func(l: Lot): return not l.down)
	check(left.is_empty(), "%d houses can't be brought down" % left.size())
	check(first_house > 0.0 and first_house < 90.0 * 60.0, "the first house comes down after %d minutes" % (first_house / 60.0))
	check(is_equal_approx(Game.city.district_done(0), 1.0), "Maple Court is gone")
	print("     first house down at %d min, the lot at %d min" % [first_house / 60.0, time / 60.0])


func _spend_freely(p: Progress) -> void:
	while true:
		var cheapest := INF
		var what := Callable()
		for u: Dictionary in Catalog.upgrades():
			if not p.maxed(u.id) and p.upgrade_price(u.id) < cheapest:
				cheapest = p.upgrade_price(u.id)
				what = p.buy_upgrade.bind(u.id)
		for t: Dictionary in Catalog.tools():
			if p.on_sale(t.id) and float(t.price) * 0.5 < cheapest:
				cheapest = t.price
				what = p.buy_tool.bind(t.id)
				break
		if cheapest > p.money or not what.call():
			return


# --- In the world ---------------------------------------------------------------

func _test_everything_has_a_model() -> void:
	for t: Dictionary in Catalog.things_in(0):
		if t.id == "room_wall":
			continue
		check(Kit.thing(t.id).get_surface_count() > 0, "%s has a model" % t.name)
		check(Kit.pieces(t.id).size() >= 5, "%s breaks into pieces" % t.name)
		check(not Fx.sound_for(t.material).is_empty() and Fx.sample(Fx.sound_for(t.material)) != null, "%s makes a noise" % t.name)
	for kind: String in Fx.SOUNDS:
		check(Fx.sample(kind) != null, "there's a recording for " + kind)


## Bare hands on a plate, through the player's own swing.
func _test_a_swing_breaks_a_plate_and_pays() -> void:
	var site := await _site()
	var h := site.houses[0]
	check(h.is_open, "the house you're by is open")
	var plate := -1
	for i in h.lot.get_plan().things.size():
		if h.lot.plan.things[i].id == "mug":
			plate = i
			break
	var at: Vector3 = h._things[plate].global_position + Vector3.UP * 0.07
	Game.progress.levels["strength"] = 1
	site.player.global_position = Vector3(at.x, h.global_position.y + 0.05, at.z + 1.0)
	site.player.face(at)
	for i in 8:
		site.player.swing()
		await _frames(30)
		if h.lot.gone.has(plate):
			break
	check(h.lot.gone.has(plate), "the mug breaks")
	check(Game.progress.money >= 3.0, "and pays")
	check(site.debris.live() > 0, "and leaves bits")
	# A room wall is too much for bare hands.
	var before := Game.progress.money
	var wall := h._things.keys().filter(func(i): return h.lot.plan.things[i].id == "room_wall")[0] as int
	check(Game.progress.blocked_by(h.row_of(h._things[wall])) == "class", "hands bounce off a wall")
	check(Game.progress.money == before, "for nothing")
	site.queue_free()
	await _frames(2)


func _test_things_fall_when_their_table_goes() -> void:
	var site := await _site()
	_equip()
	var h := site.houses[0]
	var plan := h.lot.get_plan()
	var table := plan.things.find_custom(func(t): return t.id == "dining_table")
	var on := range(plan.things.size()).filter(func(i): return plan.things[i].on == table)
	check(on.size() >= 5, "the table is laid")
	h.hit(h._things[table], 1e6, h.global_position, h._things[table].global_position)
	await _frames(60)
	for i: int in on:
		check(h.lot.gone.has(i) or h._things[i].position.y < 0.05, "%s doesn't hang in the air" % plan.things[i].id)
	site.queue_free()
	await _frames(2)


## Everything in the first houses can be stood next to and hit.
func _test_things_can_be_reached() -> void:
	var site := await _site()
	site.set_process(false)
	for n in 4:
		var h := site.houses[n]
		h.open()
		await _frames(2)
		var space := site.get_world_3d().direct_space_state
		for i: int in h._things:
			var body: Node3D = h._things[i]
			var id: String = h.lot.plan.things[i].id
			if h.lot.plan.things.any(func(t): return t.on == i and t.id == id):
				continue    # Under others in a pile: the top one comes first.
			var mid: Vector3 = body.global_transform * House._middle(id)
			var seen := false
			for a in 16:
				for up: float in [0.0, 0.5, 1.1]:
					var from := mid + Vector3(cos(a * TAU / 16), up, sin(a * TAU / 16)).normalized() * 1.7
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, mid, Layers.WORLD | Layers.STRUCTURE | Layers.THINGS))
					if hit and hit.collider == body:
						seen = true
			check(seen, "house %d: %s can be hit from somewhere" % [n, id])
	site.queue_free()
	await _frames(2)


## Walks a body through every doorway, the front door and a broken window, and up the stairs.
func _test_ways_through() -> void:
	var site := await _site()
	site.set_process(false)
	for n in 4:
		var h := site.houses[n]
		h.open()
		var windows := 0
		for i in h.lot.get_plan().panels.size():
			var p: Dictionary = h.lot.plan.panels[i]
			var kind: String = p.kind
			if kind == "window" and p.storey == 0 and windows < 2:
				windows += 1
				h._break_panel(i, h.global_position)
			elif kind not in ["door", "doorway"]:
				continue
			# Doors hang in some doorways; take them down first.
			for k: int in h._things.keys():
				if h.lot.plan.things[k].id == "interior_door":
					h._things[k].queue_free()
					h._things.erase(k)
			await _frames(2)
			var x: Transform3D = h.global_transform * p.xform
			var up: float = HousePlan.window_boxes(p.model).hole[1] + 0.04 if kind == "window" else 0.02
			check(_clear(site, x * Vector3(0, up, 0.45), x * Vector3(0, up, -0.55)), "house %d: through the %s at %s" % [n, kind, p.xform.origin])
		var m := h.lot.plan.mirror
		check(_clear(site, h.global_transform * Vector3(4.0 * m - 0.45 * m, 0.4, -1.4), h.global_transform * Vector3(0.6 * m, 2.95, -1.4)), "house %d: up the stairs" % n)
	site.queue_free()
	await _frames(2)


func _clear(site: Site, from: Vector3, to: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.28
	s.height = 1.78
	q.shape = s
	q.collision_mask = Layers.WORLD | Layers.STRUCTURE
	q.margin = 0.0
	q.transform.origin = from + Vector3.UP * 0.92
	q.motion = to - from
	return site.get_world_3d().direct_space_state.cast_motion(q)[0] > 0.99


func _test_a_house_comes_down() -> void:
	var site := await _site()
	_equip()
	var h := site.houses[0]
	var inside := h.lot.things_left()
	var worth := h.lot.inside_left()
	site.player.global_position = h.global_position + Vector3(0, 0.1, 0)
	for i: int in h.structure.supports.slice(0, h.structure.needed()):
		h.take_out(i)
	check(h.falling and not h.lot.down, "it creaks first")
	h.close()
	check(h.is_open, "and can't be put away meanwhile")
	await _frames(int(60 * (House.COUNTDOWN + 2.5)))
	check(h.lot.down and not h.is_open, "then it's down")
	check(not h.contains(site.player.global_position), "and you're outside")
	check(near(Game.progress.earned, h.lot.building.value + worth * float(Catalog.data().keep)), "paid for the shell and a quarter of what was in it")
	check(Game.city.standing() == 333 and inside > 0, "one fewer in the city")
	check(Game.restore(JSON.parse_string(JSON.stringify(Game.snapshot()))) and Game.city.lots[0].down, "and it stays down")
	site.queue_free()
	await _frames(2)


func _test_far_houses_keep_their_holes() -> void:
	var site := await _site()
	var h := site.houses[0]
	var wall := h.structure.supports[0]
	var whole := h._far_mesh.mesh
	h.take_out(wall)
	h.close()
	check(h._far_mesh.visible and h._far_mesh.mesh != whole, "the hole shows from the street")
	h.open()
	check(not h._panels.has(wall) and h.lot.walls_gone.has(wall), "and is there when you come back")
	site.queue_free()
	await _frames(2)


func _test_screens() -> void:
	var site := await _site()
	Game.progress.money = 5000.0
	site.player.global_position = site.van.global_position + Vector3(0, 0.3, 2.5)
	for page: Array in Clipboard.PAGES:
		site.open_clipboard(page[0])
		await get_tree().process_frame
		await get_tree().process_frame
		check(site.clipboard.visible and not site.player.active, "the %s page opens" % page[1])
	site.open_clipboard("tools")
	site.clipboard._buy("work_gloves", Game.progress.buy_tool.bind("work_gloves"))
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
	for show: Callable in [title.show_settings, title.show_about, title._ask_new, title.show_main]:
		show.call()
		await get_tree().process_frame
		check(title._col.find_children("*", "Button", true, false).size() > 0, "every title page has a way back")
	title.queue_free()
	await _frames(2)
