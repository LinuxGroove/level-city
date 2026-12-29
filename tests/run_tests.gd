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
			var outside: bool = t.id in ["dead_tree", "tree_stump"]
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
	check(not Game.session.permit_open() and not Game.session.buy_permit() and not p.on_sale("pistol"), "Market Row is shut to begin with")
	for l in Game.city.in_district(0).slice(0, 32):
		l.down = true
	check(Game.session.permit_open() and Game.session.buy_permit(), "half of Maple Court opens it")
	check(is_equal_approx(p.money, 1e6 - 40000.0) and p.district == 1 and p.place == 0, "for $40,000")
	check(p.on_sale("pistol") and not p.on_sale("angle_grinder"), "and the van gets the guns in")
	check(not Game.session.buy_permit(), "there's nothing past it yet")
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
	Game.progress.money = 1234.56
	Game.progress.levels["strength"] = 7
	Game.session.tick(100.0)
	Game.session.break_thing(lot, 4)
	lot.walls_gone[2] = true
	Game.city.lots[9].down = true
	Game.city.lots[9].cleared_at = 12.0
	var text := SaveCodec.to_text(Game.session, 50.0)
	var got := SaveCodec.from_text(text)
	check(got.has("session") and got.saved_at == 50.0, "a save loads")
	var s: Session = got.session
	check(SaveCodec.to_text(s, 50.0) == text, "and is the same afterwards, to the letter")
	check(s.city.lots[3].gone.has(4) and s.city.lots[9].down and s.progress.level("strength") == 7, "with everything in it")
	var code := SaveCodec.to_code(Game.session, 50.0)
	got = SaveCodec.from_code("  " + code.insert(40, "\r\n") + "\n")
	check(got.has("session") and SaveCodec.to_text(got.session, 50.0) == text, "a copied string is the same save, folded lines and all")
	for bad: String in ["", "hello", code.left(-6), code.replace("-", "+"), code.left(60) + "A" + code.substr(61) + "AAAA", "LEVELBEST-00000000-AAAA", "LEVELBEST-x-!!!!"]:
		check(SaveCodec.from_code(bad).get("error") == SaveCodec.BROKEN, "a damaged string is refused")
	check(SaveCodec.from_text('{"version": 99}').error == SaveCodec.NEWER, "a save from the future is refused as that")


## Saves from the first builds, which had no clock.
func _test_old_saves() -> void:
	var old := {"version": 1, "progress": {"money": 45.0000001, "earned": 60.0, "played": 500.0, "levels": {"strength": 3.0}, "tools": {"bare_hands": 0.0, "axe": 1.0},
		"held": "axe", "district": 0.0, "place": 0.0, "broken": {"mug": 4.0}, "best_chain": 1.5, "notes": {"opening": true, "threw": 2.0}},
		"city": {"3": {"gone": [1.0, 4.0], "walls": [2.0], "glass": [], "down": false, "cleared": -1.0}, "5": {"gone": [], "walls": [], "glass": [], "down": true, "cleared": 200.0}}}
	var got := SaveCodec.from_text(JSON.stringify(old))
	check(got.has("session") and got.saved_at == 0.0, "a version 1 save loads")
	var s: Session = got.session
	check(s.clock == 500.0 and s.city.lots[5].cleared_at == 200.0, "gardens keep their age")
	check(s.progress.money == 45.0 and s.progress.held == "axe" and s.progress.tools["axe"] == 1 and s.progress.notes == {"opening": true, "threw": 2}, "and you keep what you had")


## Edited and damaged saves: whatever is in one, the game that comes out is sound.
func _test_saves_full_of_nonsense() -> void:
	var s := Session.from_dict({"clock": -5, "progress": {"money": 1e300, "levels": {"strength": 9999, "crew": -3, "flying": 2}, "tools": {"axe": 77, "lightsabre": 1},
		"held": "lightsabre", "district": 40, "place": 9, "best_chain": 1e9, "broken": [], "notes": {"x": []}},
		"city": {"0": {"gone": [0, -1, 1e9, "a", null], "walls": 5, "down": "yes"}, "9999": {"down": true}, "x": 3, "1": {"down": true, "cleared": 1e11}, "300": {"down": true}}})
	var p := s.progress
	check(s.clock == 0.0 and p.money == Progress.MOST and p.levels == {"strength": 40} and p.tools == {"bare_hands": 0, "axe": 4} and p.held == "bare_hands", "numbers are kept in range and unknown things dropped")
	check(p.district == Catalog.BUILT - 1 and p.place == p.district and p.best_chain == Rules.CHAIN_MAX, "and so are places")
	check(s.city.lots[0].gone == {0: true} and s.city.lots[0].walls_gone.is_empty() and not s.city.lots[0].down, "and what's broken")
	check(s.city.lots[1].cleared_at == 0.0 and not s.city.lots[300].down, "nothing is down in the future, or in a district that isn't built")
	var good := SaveCodec.to_text(Game.session, 9.0)
	var r := RandomNumberGenerator.new()
	r.seed = 1
	var sound := true
	for i in 300:
		var at := r.randi() % good.length()
		var got := SaveCodec.from_text(good.left(at) + "0123456789{}[],:\"-e"[r.randi() % 19] + good.substr(at + 1 + r.randi() % 3))
		sound = sound and (got.has("error") or is_finite(got.session.progress.money))
	check(sound, "300 saves with a slip of the pen are read or refused")


func _store(name: String) -> SaveStore:
	var dir := "user://test_%s" % name
	DirAccess.make_dir_recursive_absolute(dir)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	return SaveStore.new(SaveShelf.new(dir))


func _test_the_shelf() -> void:
	var st := _store("shelf")
	var s := Session.new()
	check(st.load().found == SaveStore.NOTHING, "an empty shelf has nothing on it")
	s.progress.money = 1.0
	st.save(s, 100.0, 0.0)
	s.progress.money = 2.0
	st.save(s, 200.0, 10.0)
	check(st.load().session.progress.money == 2.0 and st.load().found == SaveStore.FINE, "the newest save is the one that loads")
	s.progress.money = 3.0
	for i in 5:
		st.save(s, 300.0 + i, 20.0 + i)
	check(SaveCodec.from_text(st.shelf.read(SaveStore.OLDER[0])).session.progress.money == 1.0, "quick autosaves don't push the older copies out")
	st.shelf.write(SaveStore.SAVE, "{\"half a sa")
	var got := st.load()
	check(got.found == SaveStore.OLDER_COPY and got.session.progress.money == 1.0, "a broken save falls back to a copy")
	check(st.shelf.read("save.json.broken") == "{\"half a sa", "and is kept")
	st.save(s, 400.0, 1000.0)
	check(SaveCodec.from_text(st.shelf.read(SaveStore.OLDER[0])).has("session"), "a broken save never replaces a good copy")
	st.shelf.write(SaveStore.SAVE, '{"version": 99, "progress": {"money": 7}}')
	check(st.load().found == SaveCodec.NEWER and st.shelf.read("save.json.newer") != "", "a newer game's save is kept, and not passed over")
	check(not SaveStore.new(SaveShelf.new("user://no/such/place")).save(s, 1.0, 1.0), "a save that can't be written says so")


## Loading, starting again and going back, through Game.
func _test_changing_cities() -> void:
	Game.store = _store("game")
	Game.saving = true
	var heard := [0]
	Game.progress_changed.connect(func(): heard[0] += 1)
	Game.progress.money = 50.0
	Game.save_game()
	var code := Game.export_code()
	Game.start_again()
	Game.save_game()
	check(Game.progress.money == 0.0 and Game.can_go_back(), "starting again starts from nothing")
	check(Game.go_back() and Game.progress.money == 50.0, "and can be taken back")
	Game.start_again()
	check(Game.import_code("junk") != "" and Game.progress.money == 0.0, "a bad string changes nothing")
	check(Game.import_code(code) == "" and Game.progress.money == 50.0 and Game.load_game() == SaveStore.FINE and Game.progress.money == 50.0, "a good one loads, and is saved")
	heard[0] = 0
	Game.progress.pay(5.0)
	check(heard[0] == 1, "screens that were listening still are")
	Game.saving = false
	Game.store = null


## The same time in one step or many comes to the same thing.
func _test_time() -> void:
	var ends := []
	for steps: int in [1, 7, 60, 1200]:
		var s := Session.new()
		var lot := s.city.lots[0]
		var props := Structure.new(lot)
		var warned := [0]
		s.warned.connect(func(_l, _s): warned[0] += 1)
		for i in props.needed():
			s.break_panel(lot, props.supports[i])
		check(warned[0] == 1 and s.is_falling(lot) and not lot.down, "the last wall starts the countdown")
		for i in steps:
			s.tick(20.0 / steps)
		check(lot.down and s.chain == 1.0 and near(lot.cleared_at, Session.COUNTDOWN), "it's down on time, and the chain's over, in %d steps" % steps)
		ends.append([s.progress.money, roundf(s.clock * 1000.0), roundf(s.progress.played * 1000.0)])
	check(ends.all(func(e): return e == ends[0]), "however many steps it took")
	var s := Session.new()
	for bad: float in [NAN, INF, -INF, -5.0, 0.0]:
		s.tick(bad)
		check(s.away(bad) == 0.0, "time that isn't time is ignored")
	check(s.clock == 0.0, "all of it")
	for i in 40:
		s.break_thing(s.city.lots[0], i)
	check(s.chain == 2.0 and s.progress.best_chain == 2.0, "the chain tops out at exactly 2")
	var was := s.progress.money
	check(s.break_thing(s.city.lots[0], 0).paid == 0.0 and s.progress.money == was, "nothing pays twice")
	var chain_left := s.chain_left
	check(s.away(3600.0) == 3600.0 and s.clock == 3600.0 and s.progress.played == 0.0, "time away moves the city's clock")
	check(s.chain_left == chain_left and s.progress.money == was, "but nothing else")
	check(s.away(1e9) == Session.AWAY_MOST, "eight hours of it at most")
	var now := Game._now()
	Game._seen = now - 100.0
	Game._catch_up(now, 0.02)
	check(near(Game.session.clock, 99.98), "a gap no frame covers is time away")
	Game._catch_up(now - 5000.0)
	Game._catch_up(now - 4999.0, 0.016)
	check(near(Game.session.clock, 99.98), "a clock set back, or a slow frame, is not")


## A save made while a house was creaking brings it down when it loads.
func _test_saved_while_falling() -> void:
	var lot := Game.city.lots[0]
	var props := Structure.new(lot)
	Game.session.tick(1000.0)
	for i in props.needed():
		Game.session.break_panel(lot, props.supports[i])
	var s: Session = SaveCodec.from_text(SaveCodec.to_text(Game.session, 1.0)).session
	check(s.city.lots[0].down and s.progress.money > 0.0 and s.city.lots[0].cleared_at == 1000.0, "it's down, paid for, and rubble")
	check(Garden.stage(s.clock - s.city.lots[0].cleared_at) == 0.0, "with nothing growing yet")


func _test_money() -> void:
	var p := Progress.new()
	for i in 10_000:
		p.pay(0.1)
	check(p.money == 1000.0 and p.earned == 1000.0, "ten thousand ten cents are exactly $1,000")
	p.money = 44.99
	check(Rules.money(p.money) == "$44" and not p._spend(45.0) and p._spend(44.99) and p.money == 0.0, "a cent short is short")
	check(not p._spend(NAN) and not p._spend(-10.0) and p.money == 0.0, "nothing sells for less than nothing")
	check(Rules.money(259_600) == "$259K" and Rules.price(259_600) == "$260K" and Rules.price(999_950) == "$1.00M" and Rules.money(999_999) == "$999K"
			and Rules.money(1_150_000) == "$1.15M" and Rules.price(1_150_000) == "$1.15M" and Rules.money(1.5e13) == "$15.0T" and Rules.money(NAN) == "$0", "money rounds down and prices up")
	var r := RandomNumberGenerator.new()
	r.seed = 2
	var tight := true
	for i in 5000:
		var v := roundf(pow(10.0, r.randf_range(1, 12)))
		tight = tight and _amount(Rules.money(v)) <= v and _amount(Rules.price(v)) >= v and _amount(Rules.price(v)) - _amount(Rules.money(v)) <= v * 0.011 + 1.0
	check(tight, "whatever the amount")
	p.levels = {"crew": 8, "salvage_rate": 28}
	check(p.worth(100.0) == p.pay(100.0), "the tag says what you're paid")


func _amount(text: String) -> float:
	var by: float = {"K": 1e3, "M": 1e6, "B": 1e9, "T": 1e12}.get(text.right(1), 1.0)
	return roundf(float(text.replace("$", "").replace(",", "").rstrip("KMBT")) * by)


func _test_guns_can_be_turned_off() -> void:
	var p := Game.progress
	p.tools["pistol"] = 0
	p.hold("pistol")
	p.allow_guns(false)
	check(p.held == "bare_hands" and "pistol" not in p.rack(), "it's out of your hands and off the rack")
	p.hold("pistol")
	check(p.held == "bare_hands", "and can't be picked up")
	p.allow_guns(true)
	p.hold("pistol")
	check(p.held == "pistol", "until they're back")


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
					Game.session.break_thing(lot, best)
				elif ram != "":
					time += fell
					Game.session._collapse(lot, 0.0)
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
	for t: Dictionary in Catalog.things_in(0) + Catalog.things_in(1):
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


func _reach(place: int) -> void:
	var site := await _site(place)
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
	await _frames(int(60 * (Session.COUNTDOWN + 2.5)))
	check(h.lot.down and not h.is_open, "then it's down")
	check(not h.contains(site.player.global_position), "and you're outside")
	check(near(Game.progress.earned, h.lot.building.value + worth * float(Catalog.data().keep)), "paid for the shell and a quarter of what was in it")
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
	for show: Callable in [title.show_settings, title.show_about, title._ask_new, title.show_save, title._load.bind("junk"), title.show_main]:
		show.call()
		await get_tree().process_frame
		check(title._col.find_children("*", "Button", true, false).size() > 0, "every title page has a way back")
	title.queue_free()
	await _frames(2)


# --- What it looks like ---------------------------------------------------------

## Takes this many houses down in the state, without playing it.
func _have_down(n: int, crew := 0) -> void:
	Game.progress.levels["crew"] = crew
	Game.progress.broken = {"mug": n * 40}
	Game.session.clock = 5000.0
	var lots := Game.city.in_district(0)
	for i in n:
		lots[i].down = true
		lots[i].cleared_at = 4000.0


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
	Game.fell.emit(Game.city.lots[0], {"building": 1.0, "buried": 0, "buried_pay": 0.0, "by_hand": 0})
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
