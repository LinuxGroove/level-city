extends TestSuite
## Every building as a place: what's in it can be reached, and it comes down.


func _test_everything_has_a_model() -> void:
	for t: Dictionary in Catalog.data().things:
		if t.id == "room_wall":
			continue
		check(Kit.thing(t.id).get_surface_count() > 0, "%s has a model" % t.name)
		check(Kit.pieces(t.id).size() >= 5, "%s breaks into pieces" % t.name)
		check(not Fx.sound_for(t.material).is_empty() and Fx.sample(Fx.sound_for(t.material)) != null, "%s makes a noise" % t.name)
	for kind: String in Fx.SOUNDS:
		check(Fx.sample(kind) != null, "there's a recording for " + kind)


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
	await _frames(int(60 * (Session.COUNTDOWN + 2.5)))
	check(h.lot.down and not h._far_mesh.visible, "a shop comes down, awnings and all")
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
		await _frames(int(60 * (Session.COUNTDOWN + 8.0)))
		check(h.lot.down and not h._far_mesh.visible, "%s comes down" % h.lot.building.name)
		site.queue_free()
		await _frames(2)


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
	await _frames(int(60 * (Session.COUNTDOWN + 2.5)))
	check(h.lot.down and not h.is_open, "then it's down")
	check(not h.contains(site.player.global_position), "and you're outside")
	check(near(Game.progress.earned, h.lot.building.value + worth * float(Catalog.data().keep) + card), "paid for the shell and a quarter of what was in it")
	check(Game.city.standing() == 333 and inside > 0, "one fewer in the city")
	check(SaveCodec.from_text(SaveCodec.to_text(Game.session, 0.0)).session.city.lots[0].down, "and it stays down")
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
