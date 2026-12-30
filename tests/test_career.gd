extends TestSuite
## Reputation, perks, awards, surges and one city after another.


func _test_the_ending_and_the_next_city() -> void:
	Game.new_game()
	for l in Game.city.lots:
		l.down = true
	for k in Letters.ALL.size():
		Game.progress.letters[str(k)] = "done"
	Game.progress.district = Catalog.BUILT - 1
	var site := await _site(Catalog.BUILT - 1)
	site.end()
	check(site.ending != null and not site.player.active, "it ends")
	for i in Ending.CAPTIONS.size():
		site.ending._next()
	check(site.ending._roll != null and Ending.lines().size() > 40, "the credits roll")
	site.ending._offer()
	check(site.ending._page != null and Game.session.points_now() == 36, "and there's another one, and what this one was worth")
	site.ending._stay()
	check(site.ending == null and site.player.active, "you can stay")
	site.queue_free()
	await _frames(2)
	check(Game.sign_contract() == 36 and Game.session.career.city == 2 and Game.city.standing() == Game.city.lots.size(), "or go: another city, all of it standing")
	check(Game.progress.letters.is_empty() and Game.progress.rubble == 0.0 and Game.progress.mopping == 0.0, "with its own cards and rubble")


func _test_boosts_add_up() -> void:
	var cases: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/boost_cases.json"))
	var wrong := 0
	for c: Dictionary in cases:
		var awards := {}
		for a: String in c.awards:
			awards[a] = true
		var plans := {}
		for a: String in c.plans:
			plans[a] = true
		var got := Boosts.of(c.levels, awards, c.perks, c.surge, plans)
		for k: String in c.boosts:
			wrong += 0 if near(got[k], c.boosts[k]) else 1
		var career := Career.new()
		career.city = int(c.city)
		wrong += 0 if career.points_for(c.done) == int(c.points) else 1
	check(cases.size() >= 80 and wrong == 0, "%d boosts differ from the balance script" % wrong)
	check(int(Catalog.data().built) == Catalog.BUILT and Catalog.data().not_yet == Catalog.NOT_YET, "and it plays the districts the game has")
	for list: Array in [Catalog.awards(), Catalog.perks(), Catalog.upgrades(), Catalog.plans()]:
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


func _test_signing_for_another_city() -> void:
	var s := Game.session
	check(not s.can_sign() and s.sign_contract() == 0 and s.career.city == 1, "you can't leave a city that's standing")
	_all_down(0.55)
	check(s.can_sign(), "half the last district is enough")
	var early := s.points_now()
	_all_down()
	check(s.points_now() == 36 and early >= 12 and early < 36, "and finishing it is worth more (%d, then %d)" % [early, s.points_now()])
	var p := s.progress
	p.money = 5e6
	p.levels = {"strength": 12, "crew": 3}
	p.tools["axe"] = 2
	p.notes["opening"] = true
	s.break_thing(Game.city.lots[0], 0)
	var awards := s.career.awards.size()
	var old := Game.city.lots[1]
	check(Game.sign_contract() == 36 and Game.sign_contract() == 0, "it pays once")
	check(p.money == 0.0 and p.levels.is_empty() and p.tools == {"bare_hands": 0} and p.district == 0 and p.place == 0, "money, upgrades and tools stay behind")
	check(s.career.points == 36 and s.career.city == 2 and s.career.awards.size() >= awards and p.notes.has("opening"), "your name and awards don't")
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
