extends TestSuite
## The rules, the plans and the money, with no nodes.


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
	check(not Game.session.permit_open() and not Game.session.buy_permit() and not p.on_sale("pistol"), "Market Row is shut to begin with")
	for l in Game.city.in_district(0).slice(0, 32):
		l.down = true
	check(Game.session.permit_open() and Game.session.buy_permit(), "half of Maple Court opens it")
	check(is_equal_approx(p.money, 1e6 - 40000.0) and p.district == 1 and p.place == 0, "for $40,000")
	check(p.on_sale("pistol") and p.on_sale("angle_grinder") and not p.on_sale("knuckle_rig"), "and the van gets the guns in")
	check(not Game.session.buy_permit(), "and Old Town waits its turn")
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


func _test_letters() -> void:
	for n in [1, 2, 3]:
		var city := City.new(n)
		var with := city.lots.filter(func(l: Lot): return l.letter >= 0)
		check(with.size() == Letters.ALL.size(), "every card's left somewhere")
		check(with.all(func(l: Lot): return l.letter_on() >= 0), "on something that's there")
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
	Game.session._collapse(last.lot, 0.0)
	check(Game.progress.state_of(last.lot.letter) == "done", "the crew find what's buried")
	check(site.dot.who == "Dot" and site.dot.get_parent() == site.van, "Dot's by the van")
	site.clipboard.open("notes")
	check(site.clipboard._list.get_child_count() == 4, "the clipboard keeps the cards")
	site.queue_free()
	await _frames(2)


func _test_crew_work() -> void:
	Game.new_game()
	var p := Game.progress
	var s := Game.session
	p.rubble = 1000.0
	s.away(8 * 3600.0)
	check(p.money == 0.0 and Game.sorted == 0.0, "no crew, no sorting")
	p.levels["crew"] = 4
	s.away(4 * 3600.0)
	check(p.money == 250.0 and p.rubble == 750.0 and Game.sorted == 250.0, "half the crew, half the night, a quarter of it")
	s.away(-500.0)
	check(p.money == 250.0, "turning the clock back pays nothing")
	p.levels["crew"] = 8
	s.away(1e9)
	check(p.money == 1000.0 and p.rubble == 0.0, "never more than there is")
	p.district = 2
	p.place = 2
	var had := p.money
	s.tick(Session.MOP_UP + 1.0)
	var down := Game.city.lots.filter(func(l: Lot): return l.down)
	check(down.size() == 1 and down[0].district() == 0 and down[0].letter < 0 and p.money > had, "the crew finish off an old district")
	s.tick(Session.MOP_UP - 2.0)
	check(Game.city.standing() == Game.city.lots.size() - 1, "in their own time")
	for l in Game.city.in_district(2):
		l.down = true
	check(s.permit_price() == 0.0 and s.buy_permit(), "a district that's all down opens the next for nothing")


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


func _test_buying_many_costs_the_same() -> void:
	for want: int in [1, 10, 100, Deal.MOST]:
		var a := Progress.new()
		a.district = 1
		a.money = 3.3e6
		for u: Dictionary in Catalog.upgrades():
			if u.plan != "":
				a.plans[u.plan] = true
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
