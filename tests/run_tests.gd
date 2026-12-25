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
func _site(place := 0) -> Site:
	Game.progress.district = maxi(place, Game.progress.district)
	Game.progress.place = place
	LGSettings.register_defaults(GameConfig.SETTING_DEFAULTS)
	LGInput.register_actions(GameConfig.ACTIONS, 0.2)
	Game.progress.notes = {"opening": true, "dot_start": true, "dot_market": true}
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
		var dmg := Rules.damage(tool, thing, int(c.strength_level), int(c.tune), float(c.wind))
		var ok: bool = near(dmg, c.damage) and (Rules.blocked_by(tool, thing, int(c.strength_level), float(c.wind)) == "") == c.breaks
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
			var outside: bool = t.get("outside", false)
			check(outside or (absf(p.x) < HousePlan.HALF_W and absf(p.z) < HousePlan.HALF_D), "house %d: %s is indoors" % [l.number, t.id])
		var s := Structure.new(l)
		a += s.supports.size()
		check(s.needed() >= 8 and s.needed() < s.supports.size(), "house %d stands on enough walls" % l.number)
	check(a > 0, "supports counted")
	var again := HousePlan.new(Game.city.lots[7])
	check(again.things == Game.city.lots[7].get_plan().things, "a house is the same every time")


func _test_shop_plans() -> void:
	for l in Game.city.in_district(1):
		var plan := l.get_plan()
		var n := {}
		for t in plan.things:
			n[t.id] = n.get(t.id, 0) + 1
			var p: Vector3 = t.xform.origin
			check(t.get("outside", false) or absf(p.x) < plan.half.x and absf(p.z) < plan.half.y, "shop %d: %s is indoors" % [l.number, t.id])
		check(n == l.counts, "shop %d holds what it should" % l.number)
		var s := Structure.new(l)
		check(s.needed() >= 8 and s.needed() < s.supports.size(), "shop %d stands on enough walls" % l.number)


## Everything the catalogue counts has a place in the later districts, on its
## own lot, and what holds each building up adds up.
func _test_big_plans() -> void:
	for d in range(2, 6):
		for l in Game.city.in_district(d):
			var plan := l.get_plan() as BigPlan
			var n := {}
			var room: float = Street.PLACES[d].pitch / 2.0
			for i in plan.things.size():
				var t: Dictionary = plan.things[i]
				n[t.id] = n.get(t.id, 0) + 1
				check(t.on < i, "%s %d: %s stands on something placed before it" % [l.building.name, l.number, t.id])
				check(absf(t.xform.origin.x) < room and absf(t.xform.origin.z) < Street.PLACES[d].setback + 2.1, "%s %d: %s is on its own lot" % [l.building.name, l.number, t.id])
			check(n == l.counts, "%s %d holds what it should" % [l.building.name, l.number])
			var s := Structure.new(l)
			check(s.needed() >= 5 and s.needed() < s.supports.size(), "%s %d stands on enough" % [l.building.name, l.number])


## No two lots of a district overlap, or reach the hoarding.
func _test_lots_fit() -> void:
	for d in Catalog.BUILT:
		var seen: Array[Rect2] = []
		for l in Game.city.in_district(d):
			var at := Street.lot_xform(d, l.number).origin
			var half := l.get_plan().half
			var r := Rect2(Vector2(at.x, at.z) - half, half * 2)
			check(seen.all(func(o: Rect2): return not o.intersects(r)), "district %d: lot %d has its own ground" % [d, l.number])
			check(Street.bounds(d).grow(-3).encloses(r), "district %d: lot %d is on the site" % [d, l.number])
			seen.append(r)


func _test_heavy_and_throw_rules() -> void:
	var p := Game.progress
	var mug := Catalog.thing("mug")
	check(p.damage_to(mug, "", 1.0) > p.damage_to(mug) * 2.4, "a heavy swing hits harder")
	var plate := Catalog.thing("dinner_plate")
	var tough: Dictionary = Catalog.things_in(0).filter(func(t): return t["class"] == "any" and int(t.strength) == 3 or t["class"] == "any" and int(t.strength) == 2)[0]
	check(p.blocked_by(tough) == "strength" and p.blocked_by(tough, 1.0) == "" and p.blocked_by(tough, 0.9) == "strength", "and breaks what's a little too tough, all the way back")
	check(Rules.hits(p.tool(), 0, 1.0) == Rules.hits(p.tool(), 0) + 1, "and one more thing")
	check(not p.can_lift(plate), "you can't lift much to start with")
	p.levels["strength"] = 8 + int(plate.strength)
	check(p.can_lift(plate), "until you're stronger")
	check(p.throw_damage(plate, mug) > p.damage_to(mug), "a thrown thing does more than a fist")
	p.tools["axe"] = 0
	p.hold("axe")
	check(not p.can_lift(plate), "and not with an axe in your hand")


func _test_permit() -> void:
	var p := Game.progress
	p.money = 1e6
	check(not Game.permit_open() and not Game.buy_permit() and not p.on_sale("pistol"), "Market Row is shut to begin with")
	for l in Game.city.in_district(0).slice(0, 32):
		l.down = true
	check(Game.permit_open() and Game.buy_permit(), "half of Maple Court opens it")
	check(is_equal_approx(p.money, 1e6 - 40000.0) and p.district == 1 and p.place == 0, "for $40,000")
	check(p.on_sale("pistol") and p.on_sale("angle_grinder") and not p.on_sale("knuckle_rig"), "and the van gets the guns in")
	check(not Game.buy_permit(), "and Old Town waits its turn")
	LGSettings.set_value("play", "guns", false)
	check(not p.on_sale("pistol") and not p.on_sale("shotgun"), "guns off takes them out of the shop")
	p.tools["pistol"] = 0
	check("pistol" not in p.rack() and p.owned_tool_for(Catalog.thing("shop_window")) == "", "and off the rack")
	LGSettings.set_value("play", "guns", true)
	check("pistol" in p.rack(), "and on puts them back")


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
	var again: Dictionary = JSON.parse_string(JSON.stringify(Game.snapshot()))
	again.progress.saved_at = was.progress.saved_at   # The clock moves on.
	check(again == was, "and is the same afterwards")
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
	for t: Dictionary in Catalog.data().things:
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
	await _reach(0)


func _test_shop_things_can_be_reached() -> void:
	await _reach(1)


func _test_old_town_things_can_be_reached() -> void:
	await _reach(2)


func _test_works_things_can_be_reached() -> void:
	await _reach(3, [0, 1, 45, 46])


func _test_midtown_things_can_be_reached() -> void:
	await _reach(4)


func _test_spires_things_can_be_reached() -> void:
	await _reach(5, [0, 1])


func _reach(place: int, lots := [0, 1, 2, 3]) -> void:
	var site := await _site(place)
	site.set_process(false)
	for n: int in lots:
		var h := site.houses[n]
		h.open()
		await _frames(2)
		var space := site.get_world_3d().direct_space_state
		for i: int in h._things:
			var body: Node3D = h._things[i]
			var id: String = h.lot.plan.things[i].id
			if h.lot.plan.things.any(func(t): return t.on == i and t.id == id):
				continue    # Under others in a pile: the top one comes first.
			# Its middle, or a solid part of what you can see through, or a
			# corner of a slab with something stood on it.
			var spots := [House._middle(id)]
			for q: Array in House.HOLLOW.get(id, []):
				spots.append(q[1])
			if id == "concrete_floor":
				spots.append_array([Vector3(1.6, 0, 1.6), Vector3(-1.6, 0, 1.6), Vector3(1.6, 0, -1.6), Vector3(-1.6, 0, -1.6)])
			var seen := false
			for spot: Vector3 in spots:
				var mid: Vector3 = body.global_transform * spot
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
		var foot: Vector3 = h.global_transform * Vector3(3.4 * m, 0.02, House.STAIRS_Z)
		check(_clear(site, h.global_transform * Vector3(3.4 * m, 0.02, 0.8), foot), "house %d: round to the foot of the stairs" % n)
		check(_clear(site, foot + Vector3(0, 0.25, 0), h.global_transform * Vector3(0.4 * m, 3.3, House.STAIRS_Z)), "house %d: up the stairs" % n)
		check(House.STAIRS_FOOT < 3.2 and House.STAIRS_Z - House.STAIRS_WIDE / 2.0 > -1.7, "house %d: the stairs stand clear of the walls" % n)
	site.queue_free()
	await _frames(2)


## In at a shop's door, through a broken window, and to every room, on foot.
func _test_ways_through_a_shop() -> void:
	var site := await _site(1)
	site.set_process(false)
	for n in 6:
		var h := site.houses[n]
		h.open()
		await _frames(2)
		var m := h.lot.plan.mirror
		var at := func(x: float, z: float) -> Vector3: return h.global_transform * Vector3(x * m, 0.02, z)
		check(_clear(site, at.call(-2.0, 6.6), at.call(-2.0, 5.2)), "shop %d: in at the door" % n)
		var w := _index_of(h, "shop_window")
		var x: Transform3D = h._things[w].global_transform
		h._break_thing(w, h.global_position)
		await _frames(2)
		check(_clear(site, x * Vector3(0, 0.05, 0.6), x * Vector3(0, 0.05, -0.7)), "shop %d: in at the window" % n)
		check(_clear(site, at.call(-0.98, -1.2), at.call(-0.98, -2.9)), "shop %d: to the stockroom" % n)
		check(_clear(site, at.call(0.2, -4.6), at.call(2.2, -4.6)), "shop %d: and the store" % n)
		check(_clear(site, at.call(2.3, 4.7), at.call(3.8, 4.7)), "shop %d: to the arcade" % n)
	site.queue_free()
	await _frames(2)


func _test_a_shop_comes_down() -> void:
	var site := await _site(1)
	var h := site.houses[0]
	h.open()
	for i: int in h.structure.supports.slice(0, h.structure.needed()):
		h.take_out(i)
	await _frames(int(60 * (House.COUNTDOWN + 2.5)))
	check(h.lot.down and not h._far_mesh.visible and not h._far_out.visible, "a shop comes down, awnings and all")
	site.queue_free()
	await _frames(2)


## Every kind of building in the later districts comes down, and leaves nothing.
func _test_big_ones_come_down() -> void:
	for at: Array in [[2, 0], [3, 0], [3, 46], [4, 0], [5, 0]]:
		var site := await _site(at[0])
		site.set_process(false)
		var h := site.houses[at[1]]
		h.open()
		await _frames(2)
		for i: int in h.structure.supports.slice(0, h.structure.needed()):
			h.take_out(i)
		check(h.falling, "%s creaks" % h.lot.building.name)
		await _frames(int(60 * (House.COUNTDOWN + 8.0)))
		check(h.lot.down and not h._far_mesh.visible, "%s comes down" % h.lot.building.name)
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


func _index_of(h: House, id: String) -> int:
	return h.lot.get_plan().things.find_custom(func(t): return t.id == id)


func _test_heavy_swing_in_the_world() -> void:
	var site := await _site()
	var h := site.houses[0]
	Game.progress.levels["strength"] = 2
	var i := _index_of(h, "mug")
	var at := h.middle_of(h._things[i])
	site.player.global_position = Vector3(at.x, h.global_position.y + 0.05, at.z + 1.0)
	site.player.face(at)
	await _frames(3)
	Input.action_press("heavy")
	await _frames(20)
	check(site.player.wound > 0.1 and site.player.wound < 1.0, "holding draws it back")
	await _frames(80)
	check(site.player.wound == 1.0, "all the way")
	Input.action_release("heavy")
	await _frames(30)
	check(site.player.wound == 0.0 and h.lot.gone.has(i), "letting go lands it, and the mug breaks at once")
	site.queue_free()
	await _frames(2)


func _test_throwing() -> void:
	var site := await _site()
	Game.progress.levels["strength"] = 30
	var h := site.houses[0]
	var p := site.player
	var i := _index_of(h, "microwave")
	if i < 0:
		i = _index_of(h, "toaster")
	var body: StaticBody3D = h._things[i]
	check(Carry.can_take(body) and not Carry.can_take(h._things[_index_of(h, "room_wall")]), "loose things can be picked up, walls can't")
	p.carry.take(body)
	check(p.carry.full() and h.lot.out.has(i) and not h._things.has(i), "it's in your hands")
	var worth := h.lot.inside_left()
	check(is_equal_approx(worth - h.lot.inside_left(true), p.carry.row().value), "and still yours to break")
	# Down on the floor, up again, then at a wall.
	p.global_position = h.global_transform * Vector3(-2.0 * h.lot.plan.mirror, 0.05, 3.6)
	p.face(h.global_transform * Vector3(-1.4 * h.lot.plan.mirror, 0.0, 2.7))
	await _frames(3)
	p.use()
	check(not p.carry.full() and h._things.has(i) and h.lot.out.is_empty(), "it goes down where you look")
	if h._things.has(i):
		check(h._things[i].global_position.distance_to(p.global_position) < 2.5, "in front of you")
		p.carry.take(h._things[i])
	var chain := Game.chain
	p.face(h.global_transform * Vector3(-1.2 * h.lot.plan.mirror, 1.2, 2.0))
	await _frames(2)
	var t := p.throw()
	check(not p.carry.full() and is_instance_valid(t), "it's thrown")
	await _frames(60)
	check(h.lot.gone.has(i) and h.lot.out.is_empty(), "and breaks on the wall")
	check(Game.chain > chain and Game.progress.money > 0.0, "and pays")
	# Two for one: a mug at the table lamp.
	var mug := _index_of(h, "mug")
	var lamp := _index_of(h, "table_lamp")
	var at := h.middle_of(h._things[lamp])
	p.carry.take(h._things[mug])
	t = Thrown.make(h, mug)
	p.carry._let_go()
	site.add_child(t)
	t.global_position = at + Vector3(0, 0.6, 0)
	t.linear_velocity = Vector3(0, -9, 0)
	var before: int = h.lot.gone.size()
	await _frames(30)
	check(h.lot.gone.size() >= before + 2 and h.lot.gone.has(lamp) and h.lot.gone.has(mug), "both things break")
	# Its house shut meanwhile, a carried thing still breaks and pays.
	var cup := _index_of(h, "wine_glass")
	if h._things.has(cup):
		p.carry.take(h._things[cup])
		site.set_process(false)
		h.close()
		p.global_position = h.safe_spot()
		p.face(p.global_position + Vector3(0, 0.2, -1))
		await _frames(2)
		p.throw()
		await _frames(120)
		check(h.lot.gone.has(cup) and h.lot.out.is_empty(), "wherever it's thrown")
	h.open()
	var plate := _index_of(h, "dinner_plate")
	p.carry.take(h._things[plate])
	Game.progress.tools["axe"] = 0
	Game.progress.hold("axe")
	check(not p.carry.full(), "taking up a tool empties your hands")
	Game.progress.hold("bare_hands")
	if h._things.has(plate):
		p.carry.take(h._things[plate])
	site.queue_free()
	await _frames(2)
	check(h == null or not is_instance_valid(h), "the site's gone")
	check(Game.city.lots[0].out.is_empty(), "and leaving puts back what you held")


func _test_guns() -> void:
	var site := await _site(1)
	var h := site.houses[0]
	var p := site.player
	h.open()
	Game.progress.levels["strength"] = 3
	Game.progress.tools["pistol"] = 0
	Game.progress.tools["shotgun"] = 0
	Game.progress.hold("pistol")
	check(p.armed() and p.rounds_left() == Player.MAGS.pistol, "it's loaded")
	# At a wall: nothing.
	p.global_position = h.global_transform * Vector3(0, 0.05, -12)
	p.face(h.global_transform * Vector3(-3.0, 1.5, -6))
	await _frames(3)
	p.shoot()
	check(h._hp.is_empty() and h.lot.walls_gone.is_empty(), "guns do nothing to brick")
	# Through one pane and into what's behind.
	var w := _index_of(h, "shop_window")
	var x: Transform3D = h._things[w].global_transform
	p.global_position = x * Vector3(0.3, 0.0, 5.0)
	p.global_position.y = 0.05
	p.face(x * Vector3(0.3, 1.4, -0.1))
	await _frames(3)
	p.shoot()
	check(h.health(h._things[w]) < 1.0, "the window takes it")
	var struck := {}
	p._trace(-p.camera.global_basis.z, 1.0, struck, {})
	check(struck.size() == 2, "and lets the shot through to what's behind")
	for n in 40:
		if h.lot.gone.has(w):
			break
		p.rounds["pistol"] = 9
		p.shoot()
	var pay := Rules.payout(Catalog.thing("shop_window").value, 1.0, 0, false, true)
	check(h.lot.gone.has(w) and Game.progress.earned >= pay and pay < Catalog.thing("shop_window").value, "and breaks, for less")
	p.rounds["pistol"] = 1
	p.shoot()
	check(p._reloading > 0.0, "the last shot reloads it")
	await _frames(80)
	check(p.rounds_left() == Player.MAGS.pistol, "which doesn't take long")
	Game.progress.hold("shotgun")
	var shelf := _index_of(h, "stocked_shelf")
	var at := h.middle_of(h._things[shelf])
	var in_front: Vector3 = h._things[shelf].global_basis.z
	p.global_position = at + in_front * 2.2
	p.global_position.y = h.global_position.y + 0.05
	p.face(at)
	await _frames(3)
	for n in 6:
		if h._things.has(shelf):
			p.rounds["shotgun"] = 5
			p.shoot()
	check(h.lot.gone.has(shelf), "the shotgun takes a shelf")
	site.queue_free()
	await _frames(2)


## A thing that goes while you look at it takes its name off the screen.
func _test_the_tag_goes_with_the_thing() -> void:
	var site := await _site()
	var p := site.player
	p.set_physics_process(false)
	var seen := []
	p.looked_at.connect(func(b: Node3D): seen.append(b != null))
	var b := StaticBody3D.new()
	b.collision_layer = Layers.WORLD
	b.set_meta("protected", true)
	Kit.box_shape(b, Vector3.ONE, Vector3.ZERO)
	site.add_child(b)
	p.global_position = Vector3(0, 300, 0)
	b.global_position = p.camera.global_position - p.camera.global_basis.z * 1.2
	await _frames(3)
	p._aim()
	b.free()
	await _frames(2)
	p._aim()
	check(seen == [true, false], "looked at, then not")
	site.queue_free()
	await _frames(2)


## Everything that asks what you're looking at, just after it has gone.
func _test_using_what_has_gone() -> void:
	var site := await _site()
	var p := site.player
	p.set_physics_process(false)
	var h := site.houses[0]
	h.open()
	Game.progress.levels["strength"] = 40
	var i := h._things.keys().filter(func(n: int): return Carry.can_take(h._things[n]))[0] as int
	p.target = h._things[i]
	site.hud.show_target(p.target)
	check(Carry.can_take(p.target) and site.hud._tag.visible, "something to pick up")
	h._things[i].free()
	h._things.erase(i)
	check(p.target == null, "then there isn't")
	var asked := [0]
	p.use_pressed.connect(func(): asked[0] += 1)
	p.use()
	check(asked[0] == 1 and not p.carry.full(), "the use button goes on to the next thing it could mean")
	site.hud._hints()
	site.hud._process(0.0)
	check(not site.hud._tag.visible, "and its name's gone")
	check(not p.camera.is_physics_interpolated(), "your view turns between ticks")
	site.queue_free()
	await _frames(2)


func _test_the_scope() -> void:
	var site := await _site(2)
	_equip()
	Game.progress.tools["long_rifle"] = true
	Game.progress.held = "long_rifle"
	Game.progress.changed.emit()
	var p := site.player
	p.set_physics_process(false)
	await _frames(3)
	check(p.hands.visible and not p.scoped(), "the rifle's in your hands")
	p.hands.aiming = true
	await _frames(30)
	check(p.scoped() and not p.hands.visible and site.hud._scope.visible, "and out of the way of its scope")
	p.hands.aiming = false
	await _frames(30)
	check(p.hands.visible and not site.hud._scope.visible, "then back")
	site.queue_free()
	await _frames(2)


## Every later tool in the hands of somebody strong enough, on something it's for.
func _test_big_tools() -> void:
	var jobs := [["knuckle_rig", 2, "wardrobe"], ["angle_grinder", 2, "fire_escape"], ["demolition_hammer", 3, "concrete_floor"], ["assault_rifle", 4, "computer"],
		["long_rifle", 4, "avenue_lamp"], ["excavator", 4, "taxi"], ["wrecking_ball", 5, "limousine"]]
	for j: Array in jobs:
		var site := await _site(j[1])
		var h: House = site.houses.filter(func(b: House): return b.lot.counts.has(j[2]))[0]
		var p := site.player
		site.set_process(false)
		h.open()
		Game.progress.levels["strength"] = 40
		Game.progress.tools[j[0]] = 0
		Game.progress.hold(j[0])
		var i := _index_of(h, j[2])
		check(Game.progress.blocked_by(Catalog.thing(j[2])) == "", "%s can break %s" % [j[0], j[2]])
		var at: Vector3 = h.middle_of(h._things[i])
		var spots: Array = [at]
		for q: Array in House.HOLLOW.get(j[2], []):
			spots.append(h._things[i].global_transform * (q[1] as Vector3))
		if j[2] == "concrete_floor":
			spots.append_array([at + Vector3(1.6, 0, 1.6), at + Vector3(-1.6, 0, 1.6), at + Vector3(1.6, 0, -1.6), at + Vector3(-1.6, 0, -1.6)])
		var far: float = {"excavator": 4.5, "wrecking_ball": 6.5, "long_rifle": 12.0}.get(j[0], 1.9)
		var seen := false
		for spot: Vector3 in spots:
			for a in 16:
				if not seen:
					p.global_position = spot + Vector3(cos(a * TAU / 16), 0, sin(a * TAU / 16)) * far
					p.global_position.y = h.global_position.y + 0.02
					p.velocity = Vector3.ZERO
					p._physics_process(0.0)
					p._eyes = p._eyes_to
					p._process(0.0)
					p.face(spot)
					p._aim()
					seen = p.target == h._things[i]
		check(seen, "%s reaches %s" % [j[0], j[2]])
		p.set_physics_process(false)
		var hp := h.health(h._things[i]) if h._things.has(i) else 0.0
		if p.armed():
			p.shoot()
		else:
			p.swing()
			p._land()
		check(not h._things.has(i) or h.health(h._things[i]) < hp, "%s hurts %s" % [j[0], j[2]])
		check(p.machine.visible == (j[0] in Machine.KINDS) and p.hands.visible != p.machine.visible, "%s is what you see" % j[0])
		for n in 40:
			p.machine._process(1.0 / 30) if p.machine.visible else p.hands._process(1.0 / 30)
		site.queue_free()
		await _frames(2)


## An office comes down by charges on its columns, set off from outside.
func _test_charges() -> void:
	for kit: Array in [["shaped_charges", 4], ["implosion_plan", 5]]:
		var site := await _site(kit[1])
		var h := site.houses[0]
		var p := site.player
		h.open()
		Game.progress.levels["strength"] = 40
		Game.progress.tools[kit[0]] = 4
		Game.progress.hold(kit[0])
		check(p.charges_left() == Player.BAGS[kit[0]], "the bag's full")
		var goes := 0
		while not h.falling and goes < 400:
			goes += 1
			for i: int in h.structure.supports.filter(func(k: int): return h._panels.has(k)).slice(0, 4):
				var b: Node3D = h._panels[i]
				p.target = b
				p.target_point = b.global_transform * Vector3(0, 1.5, 0.4)
				p._target_out = b.global_basis.z
				p._bag[kit[0]] = 5.0
				p.stick_on()
			check(p.charges.on(h), "they're on it") if goes == 1 else null
			p.global_position = h.safe_spot()
			check(p.charges.set_off(), "and go") if goes == 1 else p.charges.set_off()
			while p.charges.going:
				p.charges._physics_process(Charges.GAP)
				await get_tree().physics_frame
			if h.structure.falls():
				break
		check(h.falling, "%s bring it down (%d goes)" % [kit[0], goes])
		check(p.charges.placed.is_empty(), "with none left over")
		await _frames(700)
		check(h.lot.down, "all the way")
		site.queue_free()
		await _frames(2)


func _test_letters() -> void:
	for n in 3:
		var city := City.new(n)
		var with := city.lots.filter(func(l: Lot): return l.letter >= 0)
		check(with.size() == Letters.ALL.size(), "every card's left somewhere")
		check(with.all(func(l: Lot): return l.letter_on() >= 0), "on something that's there")
	City.new()
	check(Letters.keepsakes() == 12, "twelve keepsakes")
	var site := await _site()
	Game.progress.levels["strength"] = 30
	# A wish: break it, and they write back.
	var wish: House = site.houses.filter(func(h: House): return h.lot.letter >= 0 and Letters.keepsake(h.lot.letter) == "")[0]
	wish.open()
	check(wish._card != null, "there's a card to see")
	var i := wish.lot.letter_on()
	site.hud.show_target(wish._things[i])
	check(Game.progress.state_of(wish.lot.letter) == "read", "looking at it reads it")
	wish.hit(wish._things[i], 1e9, Vector3.ZERO, Vector3.ZERO)
	check(Game.progress.state_of(wish.lot.letter) == "done", "breaking it does what they asked")
	# A keepsake: safe till it's in your pocket, and paid at the van.
	var h: House = site.houses.filter(func(b: House): return b.lot.letter >= 0 and Letters.keepsake(b.lot.letter) != "")[0]
	h.open()
	var b: Node3D = h._things[h.lot.letter_on()]
	check(not h.can_hit(b) and not h.loose(h.lot.letter_on()), "nothing you do can hurt it first")
	site.player.target = b
	site._use()
	check(Game.progress.state_of(h.lot.letter) == "pocket" and h.can_hit(b), "take it, and it can go")
	var had := Game.progress.money
	h.hit(b, 1e9, Vector3.ZERO, Vector3.ZERO)
	check(Game.progress.state_of(h.lot.letter) == "pocket", "breaking what it was on doesn't post it")
	site.player.target = null
	site.player.global_position = site.van.global_position + Vector3(0, 0, 2)
	site._use()
	check(Game.progress.state_of(h.lot.letter) == "done" and Game.progress.money > had and Game.progress.sent() == 1, "the van does")
	# One that's buried is found.
	var last: House = site.houses.filter(func(q: House): return q.lot.letter >= 0 and Game.progress.state_of(q.lot.letter) == "")[0]
	Game.collapsed(last.lot)
	check(Game.progress.state_of(last.lot.letter) == "done", "the crew find what's buried")
	check(site.people.size() == 1 and site.people[0].who == "Dot", "Dot's by the van")
	Game.progress.levels["crew"] = 3
	Game.progress.changed.emit()
	check(site.people.size() == 4, "and so are the crew")
	site.clipboard.open("notes")
	check(site.clipboard._list.get_child_count() == 4, "the clipboard keeps the cards")
	site.queue_free()
	await _frames(2)


func _test_crew_work() -> void:
	Game.new_game()
	var p := Game.progress
	p.rubble = 1000.0
	check(p.sort_rubble(8 * 3600.0) == 0.0, "no crew, no sorting")
	p.levels["crew"] = 4
	check(absf(p.sort_rubble(4 * 3600.0) - 250.0) < 0.01 and absf(p.rubble - 750.0) < 0.01, "half the crew, half the night, a quarter of it")
	check(p.sort_rubble(-500.0) == 0.0, "turning the clock back pays nothing")
	p.levels["crew"] = 8
	check(p.sort_rubble(1e9) == 750.0 and p.rubble == 0.0, "never more than there is")
	p.district = 2
	p.place = 2
	var had := p.money
	Game._mop_up(Game.MOP_UP + 1.0)
	var down := Game.city.lots.filter(func(l: Lot): return l.down)
	check(down.size() == 1 and down[0].district() == 0 and down[0].letter < 0 and p.money > had, "the crew finish off an old district")
	Game._mop_up(Game.MOP_UP - 1.0)
	check(Game.city.standing() == Game.city.lots.size() - 1, "in their own time")
	for l in Game.city.in_district(2):
		l.down = true
	check(Game.permit_price() == 0.0 and Game.buy_permit(), "a district that's all down opens the next for nothing")


func _test_the_ending_and_the_next_city() -> void:
	Game.new_game()
	for l in Game.city.lots:
		l.down = true
	for k in Letters.ALL.size():
		Game.progress.letters[str(k)] = "done"
	var plain: float = Catalog.tool("axe").price
	var worth: float = Catalog.thing("wine_glass").value
	var site := await _site()
	site.end()
	check(site.ending != null and not site.player.active, "it ends")
	for i in Ending.CAPTIONS.size():
		site.ending._next()
	check(site.ending._roll != null and Ending.lines().size() > 40, "the credits roll")
	site.ending._offer()
	check(Game.progress.reputation == 18, "six districts and twelve keepsakes")
	site.ending._fill()
	for id: String in Progress.PERKS:
		site.ending._take(id)
	check(Game.progress.perks.size() == 4 and Game.progress.reputation == 0, "which buys the lot")
	check(Game.earn_reputation() == 0, "once")
	site.ending._stay()
	check(site.ending == null and site.player.active, "you can stay")
	site.leaving = true
	site.queue_free()
	await _frames(2)
	Game.next_city()
	var p := Game.progress
	check(Game.city.number == 1 and Game.city.standing() == Game.city.lots.size(), "another city, all of it standing")
	check(p.held == "work_gloves" and p.level("crew") == 3 and p.most_tune_ups() == 5 and p.kept == 12 and p.past.size() == 1, "with what you've earned")
	check(Catalog.tool("axe").price == roundf(plain * City.DEARER) and Catalog.thing("wine_glass").value >= worth, "at the new prices")
	Game.bump_chain()
	check(Game.chain_left == Rules.CHAIN_TIME + Rules.CHAIN_LONGER, "and a longer chain")
	p.tools["axe"] = 4
	p.money = 1e6
	check(p.buy_tune_up("axe") and not p.can_tune("axe"), "a fifth tune-up")
	var d: Dictionary = JSON.parse_string(JSON.stringify(Game.snapshot()))
	Game.new_game()
	check(Catalog.tool("axe").price == plain, "Saltmere's prices are its own")
	check(Game.restore(d) and Game.city.number == 1 and Game.progress.perks.size() == 4 and Catalog.tool("axe").price > plain, "and it's all in the save")
	Game.new_game()


func _test_a_house_comes_down() -> void:
	var site := await _site()
	_equip()
	var h := site.houses[0]
	var inside := h.lot.things_left()
	var worth := h.lot.inside_left()
	var card := Letters.pay(h.lot.letter, 0) if h.lot.letter >= 0 else 0.0   # Whoever wrote pays too.
	site.player.global_position = h.global_position + Vector3(0, 0.1, 0)
	for i: int in h.structure.supports.slice(0, h.structure.needed()):
		h.take_out(i)
	check(h.falling and not h.lot.down, "it creaks first")
	h.close()
	check(h.is_open, "and can't be put away meanwhile")
	await _frames(int(60 * (House.COUNTDOWN + 2.5)))
	check(h.lot.down and not h.is_open, "then it's down")
	check(not h.contains(site.player.global_position), "and you're outside")
	check(near(Game.progress.earned, h.lot.building.value + worth * float(Catalog.data().keep) + card), "paid for the shell and a quarter of what was in it")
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


func _test_import_check() -> void:
	var c: GDScript = load("res://game/import_check.gd")
	check(c.missing().is_empty(), "everything is imported")
	var dir := "user://import_check"
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir + "/wall.gltf.import", FileAccess.WRITE)
	f.store_string("[deps]\n\ndest_files=[\"res://.godot/imported/nothing.scn\"]\n")
	f.close()
	check(c.missing(dir) == PackedStringArray([dir + "/wall.gltf"]), "a model with no imported copy is found")
	DirAccess.remove_absolute(dir + "/wall.gltf.import")
	DirAccess.remove_absolute(dir)
