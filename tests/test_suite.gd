class_name TestSuite
extends Node
## What every test_*.gd starts from: checks, a site to stand in, and shortcuts.
## Any function called _test_something is a test, and gets a new game.

var failed := 0
var passed := 0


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


func _store(name: String) -> SaveStore:
	var dir := "user://test_%s" % name
	DirAccess.make_dir_recursive_absolute(dir)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	return SaveStore.new(SaveShelf.new(dir))


func _amount(text: String) -> float:
	text = text.trim_prefix("$").replace(",", "")
	for i in range(Num.NAMES.size() - 1, -1, -1):
		if text.ends_with(Num.NAMES[i]):
			return float(text.trim_suffix(Num.NAMES[i])) * pow(1000.0, i + 1)
	return float(text)


func _spend_freely(p: Progress) -> void:
	while true:
		var cheapest := INF
		var what := Callable()
		for u: Dictionary in Catalog.upgrades():
			if not p.maxed(u.id) and p.upgrade_open(u.id) and p.upgrade_price(u.id) < cheapest:
				cheapest = p.upgrade_price(u.id)
				what = p.buy_upgrade.bind(u.id)
		for t: Dictionary in Catalog.tools():
			if p.on_sale(t.id) and float(t.price) * 0.5 < cheapest:
				cheapest = t.price
				what = p.buy_tool.bind(t.id)
				break
		if cheapest > p.money or not what.call():
			return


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


## Takes this many houses down in the state, without playing it.
func _have_down(n: int, crew := 0) -> void:
	Game.progress.levels["crew"] = crew
	Game.progress.broken = {"mug": n * 40}
	Game.session.clock = 5000.0
	var lots := Game.city.in_district(0)
	for i in n:
		lots[i].down = true
		lots[i].cleared_at = 4000.0


func _all_down(share := 1.0) -> void:
	Game.progress.district = Catalog.BUILT - 1
	for d in Catalog.BUILT:
		var lots := Game.city.in_district(d)
		for l in lots.slice(0, ceili(lots.size() * share)):
			l.down = true


func _press(code: Key, letter := 0) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.unicode = letter if down else 0
		e.pressed = down
		get_viewport().push_input(e, true)
	await get_tree().process_frame


func _click(at: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = at
	get_viewport().push_input(m, true)
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = at
		e.pressed = down
		get_viewport().push_input(e, true)
	await get_tree().process_frame
