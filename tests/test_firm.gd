extends TestSuite
## The firm: machines that work by themselves, plans that are bought once, and
## what each of them changes.


func _every_plan(p: Progress) -> void:
	for k: Dictionary in Catalog.plans():
		p.plans[k.id] = true


func _test_machines_do_what_the_script_says() -> void:
	var cases: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/boost_cases.json"))
	var wrong := 0
	for c: Dictionary in cases:
		var up := {}
		for a: String in c.plans:
			up[a] = true
		var awards := {}
		for a: String in c.awards:
			awards[a] = true
		var sum := 0.0
		for id: String in c.machines:
			sum += Rules.machine_work(Catalog.machine(id), int(c.machines[id]))
		sum *= float(Boosts.of(c.levels, awards, c.perks, c.surge, up).plant)
		wrong += 0 if near(sum / maxf(1.0, c.work), minf(1.0, c.work)) or absf(sum - c.work) <= c.work * 1e-9 else 1
	check(wrong == 0, "%d of the script's worked answers differ" % wrong)
	check(float(Catalog.data().boosts.fall_time) == Session.COUNTDOWN, "a building creaks for as long as it says")


func _test_every_plan_can_be_reached_and_does_something() -> void:
	var s := Session.new()
	var p := s.progress
	p.district = Catalog.BUILT - 1
	p.money = 1e30
	var left := Catalog.plans().size()
	for round in left:
		for k: Dictionary in Catalog.plans():
			if p.plan_open(k.id) and not p.plans.has(k.id):
				var before := p.imagine()
				check(s.buy_plan(k.id) and not s.buy_plan(k.id), "%s is bought, once" % k.name)
				check(not Forecast.changes(before, p).is_empty() or not Tips.brings(k.id).is_empty(), "and %s changes something" % k.name)
	check(p.plans.size() == left, "every plan can be got to (%d)" % p.plans.size())
	check(s.career.awards.has("drawn_up_in_full"), "and there's an award for it")
	for m: Dictionary in Catalog.machines():
		check(p.machine_open(m.id), "%s is on sale by then" % m.name)
	for u: Dictionary in Catalog.upgrades():
		check(p.upgrade_open(u.id), "%s too" % u.name)
	for row: Dictionary in Catalog.machines() + Catalog.upgrades() + Catalog.plans():
		var after: String = row.get("needs", row.get("plan", ""))
		check(after == "" or int(Catalog.plan(after).district) <= int(row.district), "%s doesn't wait for a plan from further on" % row.name)


func _test_buying_machines() -> void:
	var p := Progress.new()
	p.money = 1e6
	check(p.machine_open("labourer") and not p.machine_open("mini_digger") and not p.buy_machine("mini_digger"), "the digger waits for its plan")
	check(not p.buy_machine("nonsense") and not p.buy_plan("nonsense"), "and there's no such thing as nonsense")
	var twin := p.imagine()
	twin.money = p.money
	var deal := p.machine_deal("labourer", Deal.MOST)
	check(p.buy_machine("labourer", Deal.MOST) and p.money >= 0.0 and p.money < p.machine_price("labourer"), "Max spends what it can and no more")
	while twin.buy_machine("labourer"):
		pass
	check(twin.machines == p.machines and near(twin.money, p.money) and near(1e6 - p.money, deal.price), "the same as one at a time")
	p.machines = {"labourer": 9}
	var nine := p.work_rate()
	p.machines = {"labourer": 10}
	check(near(p.work_rate() / nine, 20.0 / 9.0), "the tenth makes every one of them twice as fast")
	p.machines = {"labourer": int(Catalog.data().machine.most)}
	p.money = 1e60
	check(not p.buy_machine("labourer", 5), "the yard fills up")


func _test_machines_bring_buildings_down() -> void:
	var s := Session.new()
	var p := s.progress
	check(s.working_on() == null and s.work_share() == 0.0, "no machines, no work")
	p.machines = {"labourer": 30}
	var on := s.working_on()
	check(on != null and on.district() == 0 and on.letter < 0, "they start on something in your district with no card in it")
	s.yours = [on]
	check(s.working_on() != on, "but not on what you're at")
	s.yours = []
	s._on = null
	var warned := [0]
	var fell := []
	s.warned.connect(func(_l: Lot, _t: float): warned[0] += 1)
	s.fell.connect(func(_l: Lot, r: Dictionary): fell.append(r))
	var worth := on.worth()
	s.tick(worth / p.work_rate() - 1.0)
	check(warned[0] == 0 and s.work_share() > 0.9 and p.money == 0.0, "it takes as long as it's worth")
	s.tick(2.0)
	check(warned[0] == 1 and s.is_falling(on) and not on.down, "then it creaks like any other")
	s.tick(Session.COUNTDOWN)
	check(on.down and fell.size() == 1 and fell[0].machines and near(p.money, Rules.cents(on.building.value * 0.5) + Rules.cents((worth - on.building.value) * 0.5)), "and pays half (%s)" % p.money)
	check(s.career.stat("wrecked") == 1.0 and s.surge.filled == 0, "counted as theirs, not yours")
	# In a district you've left it's just gone.
	p.district = 1
	p.place = 1
	s._on = null
	var gone := [0]
	s.wrecked.connect(func(_l: Lot): gone[0] += 1)
	s.tick(worth / p.work_rate() * 3.0)
	check(gone[0] >= 2 and warned[0] == 1, "somewhere else they don't wait to be watched")


func _test_machines_in_any_size_of_step() -> void:
	var ends := []
	for step: float in [0.05, 1.0, 3600.0]:
		var s := Session.new()
		s.rng.seed = 9
		s.progress.machines = {"labourer": 40}
		var t := 0.0
		while t < 3600.0 - 1e-6:
			s.tick(step)
			t += step
		ends.append([s.city.standing(), s.progress.money, s.progress.work])
	check(ends[0][0] < 330 and ends.all(func(e: Array) -> bool: return e[0] == ends[0][0] and near(e[1], ends[0][1]) and absf(e[2] - ends[0][2]) < 0.1), "an hour is an hour: %s" % [ends])


func _test_machines_leave_the_cards() -> void:
	var s := Session.new()
	_every_plan(s.progress)
	s.progress.district = Catalog.BUILT - 1
	s.progress.machines = {"tower_eater": 100}
	s.away(1e9)
	var up := s.city.lots.filter(func(l: Lot) -> bool: return not l.down)
	check(up.size() == Letters.ALL.size() and up.all(func(l: Lot) -> bool: return l.letter >= 0), "a night of the biggest of them leaves only what has a card in it (%d)" % up.size())
	check(s.progress.work == 0.0 and s.working_on() == null, "and then they stop")
	check(is_finite(s.progress.money) and s.progress.money > 0.0, "paid for")
	s.tick(100.0)
	check(s.city.standing() == up.size(), "for good")


func _test_machines_while_away() -> void:
	var s := Session.new()
	s.progress.machines = {"labourer": 40}
	s.away(3600.0)
	check(s.city.standing() == s.city.lots.size() and s.progress.work == 0.0, "they knock off when you do")
	s.progress.plans = {"floodlit_shifts": true}
	var told := []
	s.worked_away.connect(func(n: int, paid: float): told.append([n, paid]))
	s.progress.surging = true
	var rate := s.progress.work_rate() * 0.25
	s.away(3600.0)
	var down := s.city.lots.filter(func(l: Lot) -> bool: return l.down)
	var worth := 0.0
	for l: Lot in down:
		worth += l.worth()
	check(down.size() > 1 and absf(worth + s.progress.work - rate * 3600.0) < 0.1, "with lights, a quarter of the work")
	check(told.size() == 1 and told[0][0] == down.size() and s.progress.money >= worth * 0.5 - 1.0 and s.progress.money < worth * 0.52, "at half pay, and no surge for eight hours: %s, %s of %s" % [told, s.progress.money, worth])
	check(s.progress.surging, "the surge you had is still on")


func _test_the_firm_in_a_save() -> void:
	var s := Session.new()
	var p := s.progress
	p.district = 1
	p.machines = {"labourer": 12, "mini_digger": 3}
	p.plans = {"digger_hire": true, "site_office": true}
	p.work = 34.5
	p.levels = {"foremen": 4}
	s.check_awards()
	var text := SaveCodec.to_text(s, 1.0)
	var got: Session = SaveCodec.from_text(text).session
	check(got.progress.machines == p.machines and got.progress.plans == p.plans and got.progress.work == 34.5 and got.progress.work_rate() == p.work_rate(), "it's all there")
	check(SaveCodec.to_text(got, 1.0) == text, "to the letter")
	var d: Dictionary = JSON.parse_string(text)
	d.progress.machines = {"labourer": 1e99, "mini_digger": -4, "ufo": 9, "skid_steer": "lots"}
	d.progress.plans = ["proper_boots", "second_gear", "ufo", 7, "tower_eaters", null]
	d.progress.work = NAN
	got = SaveCodec.from_text(JSON.stringify(d)).session
	check(got.progress.machines == {"labourer": 100} and got.progress.plans == {"proper_boots": true} and is_finite(got.progress.work), "and nonsense is left out: %s %s" % [got.progress.machines, got.progress.plans])
	for id: String in ["machines", "plans", "work"]:
		d.progress.erase(id)
	got = SaveCodec.from_text(JSON.stringify(d)).session
	check(got.progress.machines.is_empty() and got.progress.plans.is_empty(), "a save from before there were any loads")
	# Caught halfway down.
	s = Session.new()
	s.progress.machines = {"labourer": 50}
	var on := s.working_on()
	s.tick(on.worth() / s.progress.work_rate() + 0.5)
	check(s.is_falling(on), "one's on its way down")
	got = SaveCodec.from_text(SaveCodec.to_text(s, 1.0)).session
	s.tick(Session.COUNTDOWN)
	check(got.city.lots[on.index].down and near(got.progress.money, s.progress.money), "and pays the same if you leave before it lands")


func _test_leaving_leaves_the_firm() -> void:
	var s := Session.new()
	_all_down_in(s)
	_every_plan(s.progress)
	s.progress.machines = {"labourer": 20}
	s.progress.work = 5.0
	s.yours = [s.city.lots[3]]
	check(s.sign_contract() > 0 and s.progress.machines.is_empty() and s.progress.plans.is_empty() and s.progress.work == 0.0 and s.yours.is_empty(), "the next city starts with neither")
	check(s.progress.work_rate() == 0.0 and s.working_on() == null, "and nobody at work")


func _all_down_in(s: Session) -> void:
	s.progress.district = Catalog.BUILT - 1
	for l in s.city.lots:
		l.down = true


func _test_dominoes() -> void:
	var s := Session.new()
	s.progress.plans = {"party_walls": true}
	s.progress.levels = {"dominoes": 8, "strength": 20}
	var chance := float(s.progress.boosts().domino)
	check(near(chance, 0.4), "eight levels and two marks make 40%% (%s)" % chance)
	var took := 0
	var beside := true
	for seed in 60:
		s.city = City.new()
		s._falling.clear()
		s.rng.seed = seed
		var lot := s.city.lots[4]
		s._undermine(lot)
		s.tick(Session.COUNTDOWN)
		var going := s._falling.keys()
		took += going.size()
		beside = beside and going.all(func(l: Lot) -> bool: return l in s.city.next_door(lot))
	check(took > 10 and took < 40 and beside, "about that many take next door with them (%d of 60)" % took)
	check(s.city.next_door(s.city.lots[0]) == [s.city.lots[2]], "the end of the row has one neighbour")
	check(not s.city.next_door(s.city.lots[18]).has(s.city.lots[20]), "and it isn't in the next street")


func _test_a_shaken_thing_comes_loose() -> void:
	var site := await _site()
	_equip()
	Game.progress.plans = {"loose_joints": true}
	Game.progress.levels["aftershock"] = 10
	Game.session.rng.seed = 2
	var h := site.houses[0]
	h.open()
	await _frames(2)
	var again := 0
	for n in 12:
		var i: int = h._things.keys()[0]
		h.hit(h._things[i], 1e9, h.global_position, h._things[i].global_position)
	var by_hand := h.lot.gone.size()
	await _frames(90)
	again = h.lot.gone.size() - by_hand
	check(again >= 1, "breaking twelve shook %d more loose" % again)
	h._aftershock(h.global_position)
	h.close()
	h._aftershock(h.global_position)
	check(true, "and it's safe when there's nobody home")
	site.queue_free()
	await _frames(2)


func _test_plans_change_your_hands() -> void:
	var p := Game.progress
	var site := await _site()
	_equip("bare_hands")
	var plate := Catalog.thing("dinner_plate")
	var was := [p.hits(), p.damage_to(plate, "", 1.0), p.damage_to(plate), p.throw_damage(plate, plate), site.player.reach(), p.clean_chance(), p.pace()]
	_every_plan(p)
	p.changed.emit()
	check(p.hits() == was[0] + 1 and p.pace() > was[6] and p.clean_chance() > was[5], "more hit, quicker, cleaner")
	check(p.damage_to(plate, "", 1.0) / was[1] > p.damage_to(plate) / was[2] * 1.39, "heavy swings heavier")
	check(p.throw_damage(plate, plate) > was[3] * 1.6 and near(site.player.reach(), was[4] * 1.2), "throws harder, arms longer")
	p.tools["shaped_charges"] = 0
	p.hold("shaped_charges")
	check(site.player.bag_size() == 9 and site.player.charges_left() == 9, "and half as many charges again")
	site.queue_free()
	await _frames(2)


func _test_the_firms_pages() -> void:
	var site := await _site()
	var clip := site.clipboard
	Game.progress.money = 5000.0
	Game.progress.changed.emit()
	site.hud.rails.recount()
	check(site.hud.rails.offers("machines") == 1 and site.hud.rails.offers("plans") == 4, "the rails say there's something to buy")
	for id: String in ["machines", "plans", "settings"]:
		var tab: Rect2 = (site.hud.rails._tabs[id].button as Button).get_global_rect()
		check(get_viewport().get_visible_rect().encloses(tab), "the %s tab's on the screen" % id)
	await _press(KEY_V)
	check(clip.is_open and clip.page == "machines" and clip._cards.size() == 2, "V: what they're doing, and the one kind on sale")
	check(not clip._cards[0].button.visible, "the first only tells you")
	clip._cards[1].button.pressed.emit()
	check(Game.progress.machine("labourer") == 1 and clip._cards[1]._level.text == "1", "a labourer's hired")
	clip._picker.pick(10)
	check(Tips.machine("labourer", 10).rows.size() >= 1 and clip._cards[1]._mark.text != "", "and the card says what ten would do")
	await _press(KEY_L)
	check(clip.page == "plans", "L: the plans")
	var had := Game.progress.plans.size()
	var first: BuyCard = clip._cards[0]
	check(first.id == "proper_boots", "the cheapest first")
	await get_tree().create_timer(0.3).timeout
	await _click(first.button.get_global_rect().get_center())
	await _click(clip._cards[0].button.get_global_rect().get_center())
	check(Game.progress.plans.size() == had + 1, "a double click buys one plan, not the one that took its place (%d)" % Game.progress.plans.size())
	await get_tree().create_timer(BuyCard.REST + 0.1).timeout
	check(not clip._cards[0].button.disabled, "and then you can buy the next")
	for k: Dictionary in Catalog.plans():
		Tips.plan(k.id)
	_every_plan(Game.progress)
	Game.progress.district = Catalog.BUILT - 1
	Game.progress.money = 1e30
	for m: Dictionary in Catalog.machines():
		Game.progress.machines[m.id] = 99
	for page: String in ["machines", "plans", "me", "awards"]:
		clip.open(page)
		await get_tree().process_frame
		await get_tree().process_frame
		check(clip._list.size.x <= Clipboard.INSIDE + 5, "%s fits with everything on it (%s)" % [page, clip._list.size.x])
	site.queue_free()
	await _frames(2)


func _test_the_fleet() -> void:
	var site := await _site()
	var fleet := site.showing.fleet
	check(fleet.out().is_empty(), "nothing parked before you've bought any")
	for m: Dictionary in Catalog.machines():
		Game.progress.machines = {m.id: 1}
		site.showing.refresh()
		check(fleet.out() == [m.id] and fleet._rigs[m.id].node.visible, "%s turns out" % m.name)
		await _frames(3)
	var lot := Game.session.working_on()
	check(lot != null and Site.distance_to(site.houses[lot.number], fleet._rigs["tower_eater"].node.global_position) < 12.0, "in front of the building it's on")
	for m: Dictionary in Catalog.machines():
		Game.progress.machines[m.id] = 3
	site.showing.refresh()
	check(fleet.out().size() == Fleet.MOST and fleet.out()[0] == "tower_eater", "the biggest few, when there are more")
	Game.progress.machines = {}
	site.showing.refresh()
	check(fleet.out().is_empty() and not fleet._rigs["tower_eater"].node.visible, "and home again")
	# One comes down in front of you, and one while you're away.
	Game.progress.machines = {"tower_eater": 1}
	Game.session._on = null
	lot = Game.session.working_on()
	var h := site.houses[lot.number]
	Game.session.tick(lot.worth() / Game.progress.work_rate() + 0.01)
	check(Game.session.is_falling(lot), "it creaks")
	Game.session.tick(Session.COUNTDOWN)
	check(lot.down and h._far_body.collision_layer == 0 or not h._far_mesh.visible, "and it's gone from the street")
	check(not site.hud._card.visible, "with no card for what you didn't do")
	_every_plan(Game.progress)
	var up := Game.city.standing()
	Game.session.away(60.0)
	check(Game.city.standing() < up and site.houses.all(func(b: House) -> bool: return not b.lot.down or not b._far_mesh.visible), "what went while you were away isn't there either")
	check(Game.away_work[0] == 0, "and Dot's told you")
	site.queue_free()
	await _frames(2)
