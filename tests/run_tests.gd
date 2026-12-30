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
	check(Num.money(0) == "$0" and Num.money(1234.9) == "$1,234" and Num.money(12_345) == "$12,345"
			and Num.money(1_250_000) == "$1.25M" and Num.money(51.3e9) == "$51.3B", "money reads right")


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
	check(Num.money(p.money) == "$44" and not p._spend(45.0) and p._spend(44.99) and p.money == 0.0, "a cent short is short")
	check(not p._spend(NAN) and not p._spend(-10.0) and p.money == 0.0, "nothing sells for less than nothing")
	check(Num.money(259_600) == "$259K" and Num.price(259_600) == "$260K" and Num.price(999_950) == "$1.00M" and Num.money(999_999) == "$999K"
			and Num.money(1_150_000) == "$1.15M" and Num.price(1_150_000) == "$1.15M" and Num.money(1.5e13) == "$15.0T" and Num.money(NAN) == "$0", "money rounds down and prices up")
	var r := RandomNumberGenerator.new()
	r.seed = 2
	var tight := true
	for i in 5000:
		var v := roundf(pow(10.0, r.randf_range(1, 12)))
		tight = tight and _amount(Num.money(v)) <= v and _amount(Num.price(v)) >= v and _amount(Num.price(v)) - _amount(Num.money(v)) <= v * 0.011 + 1.0
	check(tight, "whatever the amount")
	p.levels = {"crew": 8, "salvage_rate": 28}
	check(p.worth(100.0) == p.pay(100.0), "the tag says what you're paid")


func _amount(text: String) -> float:
	text = text.trim_prefix("$").replace(",", "")
	for i in range(Num.NAMES.size() - 1, -1, -1):
		if text.ends_with(Num.NAMES[i]):
			return float(text.trim_suffix(Num.NAMES[i])) * pow(1000.0, i + 1)
	return float(text)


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


# --- What lasts, and what doesn't -----------------------------------------------

func _all_down(share := 1.0) -> void:
	Game.progress.district = Catalog.BUILT - 1
	for d in Catalog.BUILT:
		var lots := Game.city.in_district(d)
		for l in lots.slice(0, ceili(lots.size() * share)):
			l.down = true


func _test_boosts_add_up() -> void:
	var cases: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/boost_cases.json"))
	var wrong := 0
	for c: Dictionary in cases:
		var awards := {}
		for a: String in c.awards:
			awards[a] = true
		var got := Boosts.of(c.levels, awards, c.perks, c.surge)
		for k: String in c.boosts:
			wrong += 0 if near(got[k], c.boosts[k]) else 1
		var career := Career.new()
		career.city = int(c.city)
		wrong += 0 if career.points_for(c.done) == int(c.points) else 1
	check(cases.size() >= 80 and wrong == 0, "%d boosts differ from the balance script" % wrong)
	check(int(Catalog.data().built) == Catalog.BUILT and Catalog.data().not_yet == Catalog.NOT_YET, "and it plays the districts the game has")
	for list: Array in [Catalog.awards(), Catalog.perks(), Catalog.upgrades()]:
		for row: Dictionary in list:
			for k: String in row.get("gives", row.get("mark", {})):
				check(Catalog.data().boosts.has(k), "%s gives a boost there is" % row.name)
	check(Catalog.awards().all(func(a): return a.stat in Career.STATS), "and every award counts something that's counted")


func _test_marks() -> void:
	var p := Game.progress
	var plate := Catalog.thing("dinner_plate")
	p.levels["strength"] = 9
	var before := p.damage_to(plate)
	p.levels["strength"] = 10
	check(p.damage_to(plate) > before * 1.09 * 1.19, "the tenth level of Strength does more than the ninth")
	p.levels = {"salvage_rate": 7}
	check(near(p.worth(100.0), Rules.cents(156.0 * 1.12)), "and so does the seventh of Salvage")
	check(not p.upgrade_open("depot") and not p.buy_upgrade("depot"), "the depot waits for Market Row")


func _test_awards() -> void:
	var got: Array[String] = []
	Game.awarded.connect(func(a: Dictionary): got.append(a.id))
	var lot := Game.city.lots[0]
	for i in 25:
		Game.session.break_thing(lot, i)
	check(got.count("first_crumbs") == 1 and Game.progress.boosts().pay > 1.01, "the 25th thing earns an award, once")
	var worth := Game.progress.worth(1000.0)
	var s: Session = SaveCodec.from_text(SaveCodec.to_text(Game.session, 1.0)).session
	check(s.career.awards.has("first_crumbs") and s.progress.worth(1000.0) == worth, "and it's still there after a load")
	Game.session.break_thing(lot, 3)
	check(Game.session.career.stat("things") == 25.0, "the same thing doesn't count twice")


func _test_surge() -> void:
	var s := Game.session
	s.rng.seed = 4
	var lot := Game.city.lots[0]
	var n := 0
	while not s.surge.on() and n < 100:
		s.break_thing(lot, n)
		n += 1
	check(n > 40 and n < 50, "a surge comes after 25 breaks with the chain full (%d in all)" % n)
	check(s.surge.on() and s.progress.surging and s.surge.filled == 0, "and empties the meter")
	var during := s.progress.worth(100.0)
	s.break_thing(lot, n)
	check(s.surge.filled == 0, "which can't fill during one")
	s.away(500.0)
	check(s.surge.on(), "being away doesn't use it up")
	s.tick(19.9)
	check(s.surge.on(), "it lasts twenty seconds")
	s.tick(0.2)
	check(not s.surge.on() and near(during, s.progress.worth(100.0) * 2.0), "and pays double while it does")
	check(s.career.stat("surges") == 1.0, "it's counted")


func _test_rush_jobs() -> void:
	var s := Game.session
	s.rng.seed = 5
	var offered: Array[Dictionary] = []
	var over: Array[bool] = []
	Game.job_offered.connect(func(j: Dictionary): offered.append(j))
	Game.job_over.connect(func(_j: Dictionary, won: bool): over.append(won))
	s.tick(10_000.0)
	check(offered.is_empty(), "nobody rings if you're not working")
	s.career.stats["things"] = 100.0
	for j in s.possible_jobs():
		check(j.id != "building", "you're not asked for a building you can't bring down")
		if j.id == "material":
			check(Game.city.in_district(0).any(func(l: Lot): return l.counts.keys().any(func(id: String):
					return Catalog.thing(id).material == j.material and s.progress.owned_tool_for(Catalog.thing(id)) != "")), "or for %s you can't break" % j.material)
	var i := 0
	while offered.is_empty() and i < 200:
		s.break_thing(Game.city.lots[2], i % 60)
		s.surge.count(Catalog.thing("mug"), 0.0, false)
		s.tick(5.0)
		i += 1
	check(offered.size() == 1, "Dot rings while you work")
	s.surge.stop()
	s.surge.offer({"id": "material", "material": "ceramic", "count": 3, "seconds": 30.0})
	var money := s.progress.money
	s.surge.count(Catalog.thing("wine_glass"), 50.0, false)
	for k in 3:
		s.surge.count(Catalog.thing("mug"), 100.0, false)
	check(over == [true] and near(s.progress.money, money + 150.0) and s.surge.on(), "a job done pays half as much again, and starts a surge: %s, %s" % [over, s.progress.money - money])
	s.surge.stop()
	s.surge.offer({"id": "things", "count": 3, "seconds": 30.0})
	s.tick(31.0)
	check(over == [true, false] and not s.surge.on(), "one that runs out pays nothing")


## One long tick and many short ones have to come to the same.
func _test_time_in_any_size_of_step() -> void:
	var ends: Array[String] = []
	for step: float in [0.016, 0.25, 40.0]:
		var s := Session.new()
		s.rng.seed = 6
		var lot := s.city.lots[0]
		for i in 60:
			s.break_thing(lot, i)
		var props := Structure.new(lot)
		for i in props.needed():
			s.break_panel(lot, props.supports[i])
		var t := 0.0
		while t < 40.0 - 1e-6:
			s.tick(minf(step, 40.0 - t))
			t += minf(step, 40.0 - t)
		ends.append("%.2f %s %.1f" % [s.progress.money, s.surge.on(), lot.cleared_at])
	check(ends[0] == ends[1] and ends[1] == ends[2], "a building that falls during a surge pays the same however time is cut up: %s" % [ends])


func _test_signing_for_another_city() -> void:
	var s := Game.session
	check(not s.can_sign() and s.sign_contract() == 0 and s.career.city == 1, "you can't leave a city that's standing")
	_all_down(0.55)
	check(s.can_sign(), "half the last district is enough")
	var early := s.points_now()
	_all_down()
	check(s.points_now() == 12 and early >= 5 and early < 12, "and finishing it is worth more (%d, then %d)" % [early, s.points_now()])
	var p := s.progress
	p.money = 5e6
	p.levels = {"strength": 12, "crew": 3}
	p.tools["axe"] = 2
	p.notes["opening"] = true
	s.break_thing(Game.city.lots[0], 0)
	var awards := s.career.awards.size()
	var old := Game.city.lots[1]
	check(Game.sign_contract() == 12 and Game.sign_contract() == 0, "it pays once")
	check(p.money == 0.0 and p.levels.is_empty() and p.tools == {"bare_hands": 0} and p.district == 0 and p.place == 0, "money, upgrades and tools stay behind")
	check(s.career.points == 12 and s.career.city == 2 and s.career.awards.size() >= awards and p.notes.has("opening"), "your name and awards don't")
	old.down = false
	check(s.break_thing(old, 0).paid == 0.0 and p.money == 0.0, "the old one doesn't pay any more")
	check(s.city.standing() == 334 and s.city.lots[0].get_plan().things.size() > 0, "the next city is whole")
	check(p.permit_price(1) == 200_000.0 and near(p.tool_price("work_gloves"), 750.0), "and charges five times as much")
	var same := City.new(1).lots[0].get_plan().things
	check(s.city.lots[0].plan.things.hash() != same.hash(), "with everything somewhere else")
	var back: Session = SaveCodec.from_text(SaveCodec.to_text(s, 2.0)).session
	check(back.career.city == 2 and back.city.lots[0].get_plan().things.hash() == s.city.lots[0].plan.things.hash(), "and it's the same city after a load")
	check(SaveCodec.to_text(back, 2.0) == SaveCodec.to_text(s, 2.0), "to the letter")


func _test_perks() -> void:
	var s := Game.session
	s.career.points = 30
	check(not s.buy_perk("old_muscle") and not s.buy_perk("nothing"), "a perk needs the one before it")
	check(s.buy_perk("own_gloves") and s.progress.held == "work_gloves" and s.career.points == 29, "gloves come at once")
	var price := s.progress.upgrade_price("strength")
	check(s.buy_perk("old_muscle") and s.progress.strength() == 5 and s.progress.upgrade_price("strength") == price, "strength you brought doesn't make the next level dearer")
	var props := Structure.new(Game.city.lots[0])
	var whole := props.needed()
	var each := props.panel_integrity()
	s.buy_perk("read_the_walls")
	s.buy_perk("read_the_walls")
	check(props.needed() < whole and near(props.panel_integrity(), each), "fewer walls have to go, no tougher than they were")
	var seen := [""]
	for p: Dictionary in Catalog.perks():
		check(p.needs in seen, "%s comes after what it needs" % p.name)
		seen.append(p.id)
	s.career.points = 9999
	for p: Dictionary in Catalog.perks():
		for i in 12:
			s.buy_perk(p.id)
	check(Catalog.perks().all(func(p): return p.id == "seasoned" or s.career.perk_maxed(p.id)), "every perk can be had")
	check(not s.career.perk_maxed("seasoned") and s.career.perk_cost("seasoned") == 15, "and Seasoned has no end")
	s.progress.tools["axe"] = 4
	check(s.progress.can_tune("axe"), "a fifth tune-up fits")
	s.progress.money = 1e9
	check(s.progress.buy_tune_up("axe") and not s.progress.can_tune("axe"), "and not a sixth")
	var back: Session = SaveCodec.from_text(SaveCodec.to_text(s, 2.0)).session
	check(back.progress.tools["axe"] == 5 and back.career.perks == s.career.perks, "all of it is saved")


## However far you go, prices, pay and toughness stay numbers, and what a point
## of reputation buys keeps up.
func _test_the_thousandth_city() -> void:
	var c := Career.new()
	for a: Dictionary in Catalog.awards():
		c.awards[a.id] = true
	var easier := true
	var last := 0.0
	for n in range(1, 1001):
		c.city = n
		while c.can_buy_perk("good_name") or c.can_buy_perk("old_hands") or c.can_buy_perk("second_wind") or c.can_buy_perk("seasoned"):
			for id: String in ["good_name", "old_hands", "second_wind", "seasoned"]:
				c.buy_perk(id)
		var power: float = Boosts.of({}, c.awards, c.perks).damage / c.toughness()
		if n % 100 == 0:
			easier = easier and power > 1.0 and power >= last * 0.95
			last = power
		c.points += c.points_for([1.0, 1.0])
	check(easier, "a tireless traveller is never left behind")
	var p := Progress.new()
	p.career.city = 1000
	p.pay(1e6)
	check(is_finite(p.money) and p.money > 1e60 and p.money < Progress.MOST and p.buy_upgrade("strength"), "money still works in city 1,000")
	check(Num.money(p.money).length() < 12, "and still fits: %s" % Num.money(p.money))


func _test_careers_full_of_nonsense() -> void:
	var c := Career.new()
	c.from_dict({"city": 1e99, "points": -4, "perks": {"seasoned": 5, "own_gloves": 77, "wings": 1}, "awards": ["one_down", 4, "moon"], "stats": {"things": INF, "earned": "x", "jobs": 3, "luck": 7}})
	check(c.city == Career.CITIES_MOST and c.points == 0 and c.perks == {"own_gloves": 3} and c.awards == {"one_down": true} and c.stats == {"jobs": 3.0}, "a career is put right as well")


func _test_version_two_saves() -> void:
	var old := {"version": 2, "saved_at": 5.0, "clock": 900.0, "progress": {"money": 10.0, "earned": 200000.0, "levels": {"swing_speed": 3.0, "footwork": 12.0, "good_eye": 2.0, "strength": 9.0},
		"tools": {"bare_hands": 0.0}, "best_chain": 2.0, "broken": {"mug": 300.0, "rowhouse": 2.0}}, "city": {}}
	var s: Session = SaveCodec.from_text(JSON.stringify(old)).session
	check(s.progress.levels == {"strength": 9, "swing_speed": 6, "footwork": 24, "good_eye": 4}, "split upgrades keep what they were worth")
	check(near(Rules.swings_per_second(Catalog.tool("bare_hands"), 6), 1.6 * 1.12), "to the same speed")
	check(s.career.stat("things") == 300.0 and s.career.stat("buildings") == 2.0 and s.career.awards.has("one_down") and s.career.awards.has("six_figures"), "and what you'd done counts")
	check(s.career.city == 1 and s.career.points == 0, "in the first city")


func _test_numbers_read_right() -> void:
	for row: Array in [[0, "$0"], [999, "$999"], [99_999, "$99,999"], [100_000, "$100K"], [1_234_567, "$1.23M"], [12_345_678, "$12.3M"], [1e15, "$1.00Qa"], [1.15e18, "$1.15Qi"],
			[2.5e21, "$2.50Sx"], [9.99e35, "$999Dc"], [1e36, "$1.00e36"], [4.56e60, "$4.56e60"]]:
		check(Num.money(row[0]) == row[1], "%s reads %s, not %s" % [row[0], row[1], Num.money(row[0])])
	check(Num.price(999.5e12) == "$1.00Qa" and Num.price(999.9e33) == "$1.00e36" and Num.count(4307) == "4,307" and Num.plain(1.8) == "1.8" and Num.plain(24.0) == "24", "at the edges as well")
	LGSettings.set_value("play", "numbers", Num.SCIENTIFIC)
	check(Num.money(1_234_567) == "$1.23e6" and Num.price(1_234_567) == "$1.24e6" and Num.price(9.999e8) == "$1.00e9" and Num.money(1234) == "$1,234", "scientific when you ask for it")
	LGSettings.set_value("play", "numbers", Num.SHORT)
	check(Num.money(1e6) == "$1.00M", "and back")
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var fair := true
	for i in 3000:
		var v := pow(10.0, r.randf_range(5, 70))
		for style: String in [Num.SHORT, Num.SCIENTIFIC]:
			Num.style = style
			fair = fair and _amount(Num.money(v)) <= v * 1.000001 and _amount(Num.price(v)) >= v * 0.999999 and _amount(Num.price(v)) <= v * 1.011
	Num.style = Num.SHORT
	check(fair, "money rounds down and prices up at any size, either way")


func _test_other_cities_are_sound() -> void:
	for number: int in [2, 3, 9]:
		var city := City.new(number)
		var bad := 0
		for l: Lot in city.in_district(0).slice(0, 25) + city.in_district(1).slice(0, 25):
			var n := 0
			for id: String in l.counts:
				n += l.counts[id]
			bad += 0 if l.get_plan().things.size() == n else 1
		check(bad == 0, "%d buildings in city %d are missing things" % [bad, number])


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


# --- Buying in bulk, forecasts and the side sheets ----------------------------------

func _test_buying_many_costs_the_same() -> void:
	for want: int in [1, 10, 100, Deal.MOST]:
		var a := Progress.new()
		a.district = 1
		a.money = 3.3e6
		var b := a.imagine()
		b.money = a.money
		for u: Dictionary in Catalog.upgrades():
			var deal := a.upgrade_deal(u.id, want)
			var had := a.money
			var did := a.buy_upgrade(u.id, want)
			check(did == bool(deal.able), "%s x%d does what its price says" % [u.name, want])
			if did:
				for i in int(deal.count):
					b.buy_upgrade(u.id)
				check(a.level(u.id) == int(deal.count) and near(had - a.money, deal.price), "and takes just that")
			if did and want == Deal.MOST:
				check(a.maxed(u.id) or a.money < a.upgrade_price(u.id), "Max leaves nothing over that would buy another")
		check(near(a.money, b.money) and a.levels == b.levels, "x%d comes to the same as one at a time" % want)
	var p := Progress.new()
	check(not p.upgrade_deal("strength", Deal.MOST).able and p.upgrade_deal("strength", Deal.MOST).count == 1, "with no money, Max shows the price of one")
	p.levels["strength"] = 37
	p.money = 1e12
	check(p.upgrade_deal("strength", 100).count == 3 and p.buy_upgrade("strength", 100) and p.level("strength") == 40, "it stops at the last level")
	check(not p.buy_upgrade("strength", 100) and p.upgrade_deal("strength", 10).count == 0, "and sells no more")
	check(p.buy_tool("work_gloves") and p.buy_tune_up("work_gloves", 100) and int(p.tools["work_gloves"]) == 4, "tune-ups come by the lot too")
	var c := Career.new()
	for k: Dictionary in Catalog.perks():
		if k.id != "seasoned":
			c.perks[k.id] = int(k.levels)
	c.points = 100
	var deal := c.perk_deal("seasoned", Deal.MOST)
	check(c.buy_perk("seasoned", Deal.MOST) and c.points == 100 - int(deal.price) and c.points < c.perk_cost("seasoned") and c.points >= 0, "and perks, never past what you have")


func _test_forecasts_come_true() -> void:
	var p := Game.progress
	p.district = 1
	p.money = 1e9
	p.levels = {"strength": 9, "salvage_rate": 6}
	var before := p.to_dict().duplicate(true)
	var after := p.imagine()
	after.levels["strength"] = 10
	var said := Forecast.changes(p, after)
	Forecast.pace(after, Forecast.stock(Game.city, 0))
	Tips.upgrade("strength", 10)
	Tips.tool("axe", 1)
	Tips.perk("good_name", 1)
	check(JSON.stringify(p.to_dict()) == JSON.stringify(before), "looking ahead changes nothing")
	var plate := Catalog.thing("dinner_plate")
	var want := after.damage_to(plate)
	p.buy_upgrade("strength")
	check(p.damage_to(plate) == want, "and what it says is what you get")
	check(said.any(func(r: Array): return r[0] == "Strength" and r[1] == "10" and r[2] == "11"), "with the strength it says: %s" % [said])
	check(said.any(func(r: Array): return r[0] == "Damage" and r[3] == "+30.8%"), "and the mark counted in: %s" % [said])
	p.levels["salvage_rate"] = 6
	after = p.imagine()
	after.levels["salvage_rate"] = 7
	var rows := Forecast.changes(p, after)
	var gain := p.pay_rate()
	var paid := p.worth(1000.0)
	p.buy_upgrade("salvage_rate")
	check(rows.size() == 1 and rows[0][3] == Forecast.share(p.pay_rate() / gain - 1.0) and near(p.worth(1000.0) / paid, p.pay_rate() / gain), "money too: %s" % [rows])
	var here := Forecast.stock(Game.city, 0)
	check(here.size() > 20 and Forecast.pace(p, here) > 0.0, "there's something here to go by")
	for u: Dictionary in Catalog.upgrades():
		after = p.imagine()
		after.levels[u.id] = p.level(u.id) + 1
		check(Forecast.pace(after, here) >= Forecast.pace(p, here), "%s never makes you slower" % u.name)
	check(Forecast.payback(300.0, 100.0, 0.5) == 6.0 and Forecast.payback(300.0, 0.0, 0.5) == INF, "a price over what it adds")


func _test_what_you_earn_a_minute() -> void:
	var s := Session.new()
	check(s.a_minute() == 0.0, "nobody can say yet")
	for i in 600:
		s._took(10.0)
		s.tick(1.0)
	check(absf(s.a_minute() - 600.0) < 8.0, "ten a second is 600 a minute (%.1f)" % s.a_minute())
	for i in 1200:
		s.tick(1.0)
	check(s.a_minute() < 10.0, "and it fades when you stop")


func _test_badges() -> void:
	var s := Game.session
	check(Offers.count(s, "me") == 0 and Offers.count(s, "name") == 0 and Offers.count(s, "settings") == 0, "nothing glows when you're broke")
	s.progress.money = 11.0
	check(Offers.count(s, "me") == 1, "one thing for eleven dollars")
	s.progress.money = 150.0
	check(Offers.count(s, "tools") == 1, "gloves")
	_all_down(0.6)
	check(Offers.count(s, "name") == 1, "another city to sign for")
	s.career.points = 1
	check(Offers.count(s, "name") == 4, "and a perk on each branch")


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
	b.pressed.emit()
	check(Game.progress.money == 0.0, "the second does it")
	site.queue_free()
	await _frames(2)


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
