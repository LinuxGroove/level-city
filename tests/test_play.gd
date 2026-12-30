extends TestSuite
## You: hands, tools, guns and charges.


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
		check(p.hands._fitted[0] == j[0], "%s is in your hands, or round you" % j[0])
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
