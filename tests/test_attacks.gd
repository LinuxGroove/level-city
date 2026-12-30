extends TestSuite
## Trying to break it: numbers with no end, clicks and saves at the worst
## moment, and what's left behind after a hundred cities. Each of these failed
## once, or is a promise the rest of the game leans on.


# --- Numbers with no end ---------------------------------------------------------

## Every number in a save, however deep.
func _numbers(v: Variant) -> Array:
	if v is float or v is int:
		return [v]
	var out := []
	if v is Dictionary:
		for k: Variant in v:
			out.append_array(_numbers(v[k]))
	elif v is Array:
		for x: Variant in v:
			out.append_array(_numbers(x))
	return out


func _finite(s: Session) -> bool:
	return _numbers(s.to_dict()).all(func(n: Variant) -> bool: return is_finite(n))


## The last city there is, with everything bought and more of it than anyone
## could have, broken from end to end.
func _test_the_end_of_the_numbers() -> void:
	var d := {"version": 4, "career": {"city": 1000, "points": 1e9, "perks": {}, "stats": {"earned": 1e75, "things": 1e75}},
		"progress": {"money": 1e75, "earned": 1e75, "rubble": 1e75, "district": 5, "levels": {}, "tools": {}}, "city": {}}
	for p: Dictionary in Catalog.perks():
		d.career.perks[p.id] = 1e9
	for u: Dictionary in Catalog.upgrades():
		d.progress.levels[u.id] = 1e9
	for t: Dictionary in Catalog.tools():
		d.progress.tools[t.id] = 1e9
	var s: Session = SaveCodec.from_text(JSON.stringify(d)).session
	s.surge.begin(1e9)
	for i in 60:
		s.break_thing(s.city.in_district(5)[0], i)
	for l in s.city.in_district(5):
		l.walls_gone = {}
		for i in Structure.new(l).supports:
			s.break_panel(l, i)
	s.tick(20.0)
	s.away(1e300)
	check(_finite(s), "nothing overflows")
	check(s.progress.money == Progress.MOST and s.progress.rubble <= Progress.MOST, "money stops at the most there is")
	check(is_finite(s.a_minute()) and is_finite(Forecast.pace(s.progress, Forecast.stock(s.city, 0))), "nor do the forecasts")
	for t: Dictionary in Catalog.tools():
		check(is_finite(s.progress.damage_to(Catalog.thing("skyscraper"), t.id)) and s.progress.tool_price(t.id) < Progress.MOST, "%s has a price you could pay" % t.name)
	for u: Dictionary in Catalog.upgrades():
		check(s.progress._upgrade_price_at(int(u.levels) - 1, u.id) < Progress.MOST, "so does the last of %s" % u.name)
	check(_finite(SaveCodec.from_text(SaveCodec.to_text(s, 1.0)).session), "and it can be saved and loaded")


func _test_numbers_that_are_not() -> void:
	var s := Game.session
	for n: float in [NAN, INF, -INF, -5.0]:
		s.progress.receive(n)
		s.tick(n)
		s.away(n)
		s.career.count("earned", n)
		s.career.reach("tools", n)
		s.progress.pay(n)
	check(s.progress.money == 0.0 and s.clock == 0.0 and _finite(s) and s.career.stats.values().all(func(v: float) -> bool: return v >= 0.0), "nonsense is worth nothing")
	check(not s.progress._spend(NAN) and not s.progress._spend(-1.0), "and buys nothing")
	check(Num.price(INF) != "$0" and Num.money(NAN) == "$0", "a price nobody could pay never reads as free")
	check(SaveCodec.from_text("[".repeat(100000)).has("error"), "a save a hundred thousand brackets deep is refused")


# --- Buying as many as you can ------------------------------------------------------

## Every upgrade, tune-up and perk, with thousands of odd purses, in cities near
## and far: what Max costs is what one at a time costs, and one more is too many.
## Prices past 2^53 are a float's best guess, so a purse with exactly the right
## money in it can come out a level apart there. Max is still never over.
func _test_max_is_never_too_many() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var over := 0
	var short := 0
	var uneven := 0
	for n in 1500:
		var p := Progress.new()
		p.district = 5
		p.career.city = [1, 2, 7, 40, 1000][n % 5]
		p.career.perks = {"trade_prices": n % 5, "fifth_tune_up": n % 2}
		var id: String = Catalog.upgrades()[n % 8].id
		var had := r.randi_range(0, int(Catalog.upgrade(id).levels) - 1)
		p.levels[id] = had
		p.money = Rules.cents(p.upgrade_price(id) * pow(10.0, r.randf_range(-0.2, 4.0)))
		if n % 3 == 0 and p.career.city < 10:    # Just enough for a few, or a cent short.
			p.money = p.upgrade_deal(id, r.randi_range(1, 9)).price - (0.01 if n % 2 else 0.0)
		var twin := p.imagine()
		twin.money = p.money
		var purse := p.money
		var deal := p.upgrade_deal(id, Deal.MOST)
		var bought := p.buy_upgrade(id, Deal.MOST)
		over += int(p.money < 0.0 or bought and deal.price > purse)
		while twin.buy_upgrade(id):
			pass
		if twin.level(id) != p.level(id) or absf(twin.money - p.money) > purse * 1e-12 + 0.01:
			uneven += 1
		short += int(not p.maxed(id) and p.money >= p.upgrade_price(id))
	check(over == 0, "Max never spends more than you have (%d)" % over)
	check(uneven == 0, "it comes to the same as one at a time (%d)" % uneven)
	check(short == 0, "and leaves you short of the next (%d)" % short)
	var p := Game.progress
	p.money = 1e9
	check(not p.buy_upgrade("strength", -3) and p.money == 1e9, "fewer than none is none, not as many as you can")


## The card says what you'll get and what it costs. Money that came in since it
## was written doesn't make it buy more.
func _test_max_buys_what_the_card_says() -> void:
	var site := await _site()
	var p := Game.progress
	p.money = 60.0
	site.clipboard.amount = Deal.MOST
	site.clipboard.open("me")
	var card: BuyCard = site.clipboard._cards.filter(func(c: BuyCard) -> bool: return c.id == "strength")[0]
	var count := int(card.button.text.get_slice("x", 0))
	var deal := p.upgrade_deal("strength", Deal.MOST)
	check(count == int(deal.count) and count > 1, "it says how many")
	p.money = 1e6
	card.button.pressed.emit()
	check(p.level("strength") == count and p.money == 1e6 - deal.price, "and that's how many you get")
	site.queue_free()
	await _frames(2)


## The button that sold you a thing turns into another button under your finger.
func _test_a_double_click_buys_once() -> void:
	var site := await _site()
	var p := Game.progress
	p.money = 1e7
	site.player.global_position = site.van.global_position + Vector3(0, 0, 2)
	site.clipboard.amount = Deal.MOST
	site.clipboard.open("tools")
	var axe: BuyCard = site.clipboard._cards.filter(func(c: BuyCard) -> bool: return c.id == "axe")[0]
	_double_click(axe.button)
	check(p.tools.get("axe") == 0 and p.money == 1e7 - p.tool_price("axe"), "a tool, and not every tune-up it takes")
	await _frames(40)
	_double_click(axe.button)
	check(p.tools.axe == 4, "which are there when you do want them")
	for l in Game.city.in_district(0):
		l.down = true
	site.clipboard.open("map")
	var row: BuyCard = site.clipboard._cards[1]
	_double_click(row.button)
	check(p.district == 1 and p.place == 0, "a permit, and not the drive there")
	site.queue_free()
	await _frames(2)


## As the mouse does it: a button that's off takes no clicks.
func _double_click(b: Button) -> void:
	for i in 2:
		if not b.disabled:
			b.pressed.emit()


func _test_leaving_a_city_takes_two_thoughts() -> void:
	var d := SaveDesk.make(300, true, true)
	add_child(d)
	var went := [0]
	var b := Button.new()
	d.add_child(b)
	var go := d._sure.bind(b, func() -> void: went[0] += 1)
	go.call()
	go.call()
	check(went[0] == 0, "a double click isn't two thoughts")
	await get_tree().create_timer(SaveDesk.THINK + 0.05).timeout
	go.call()
	check(went[0] == 1, "a second press is")
	d.queue_free()


## A badge is a promise that there's something to buy.
func _test_badges_leave_out_guns_you_turned_off() -> void:
	var p := Game.progress
	p.district = 1
	p.money = 11_000.0
	p.tools["pistol"] = 0
	var with := Offers.count(Game.session, "tools")
	p.allow_guns(false)
	check(Offers.count(Game.session, "tools") == with - 1, "the pistol's tune-up isn't on the page, so it's not in the count")
	p.allow_guns(true)


# --- Clicks, clocks and saves at the worst moment -------------------------------------

## A purchase can finish off a building: fewer walls hold it up from now on.
func _test_a_perk_can_be_the_last_wall() -> void:
	var s := Game.session
	var site := await _site()
	var h := site.houses[0]
	h.open()
	h.structure.supports.slice(0, h.structure.needed() - 1).map(func(i: int): s.break_panel(h.lot, i))
	var far := site.houses[20]
	far.structure.supports.slice(0, far.structure.needed() - 1).map(func(i: int): s.break_panel(far.lot, i))
	var row := s.city.in_district(1)[0]
	var other := Structure.new(row)
	other.supports.slice(0, other.needed() - 1).map(func(i: int): s.break_panel(row, i))
	check(not s.is_falling(h.lot), "it's still up")
	s.career.points = 100
	s.buy_perk("own_gloves")
	check(s.buy_perk("read_the_walls", 4), "then you learn to read the walls")
	check(s.is_falling(h.lot) and s.is_falling(far.lot) and s.is_falling(row), "and they start to go")
	await _frames(int(60 * (Session.COUNTDOWN + 5.0)))
	check(h.lot.down and far.lot.down and row.down, "one you're by, one you've shut and one in another district")
	check(not h.falling and not far.falling and not far._far_mesh.visible, "and nothing's left standing in the air")
	site.queue_free()
	await _frames(2)


## Leaving in the middle of a countdown that would finish a rush job.
func _test_leaving_as_a_job_is_done() -> void:
	var site := await _site()
	var s := Game.session
	var h := site.houses[0]
	h.open()
	s.surge.offer({"id": "building", "count": 1, "seconds": 180.0})
	for i in h.structure.supports:
		s.break_panel(h.lot, i)
	check(s.is_falling(h.lot), "it's creaking")
	var panel := site.hud._surge
	site.queue_free()
	await _frames(3)
	check(h == null or not is_instance_valid(h), "you leave")
	check(s.city.lots[0].down and s.surge.on() and s.career.stat("jobs") == 1.0, "it comes down behind you, and the job's done")
	check(not is_instance_valid(panel), "with nobody there to hear it")


## The city you signed away is on the screen until the fade's over.
func _test_the_old_city_on_the_screen() -> void:
	var s := Game.session
	_all_down()
	var old := s.city
	var with: Lot = old.lots.filter(func(l: Lot) -> bool: return l.letter >= 0 and Letters.keepsake(l.letter) != "")[0]
	check(Game.sign_contract() > 0, "signed")
	s.take_keepsake(with)
	s.break_glass(with, 0)
	check(s.progress.letters.is_empty() and s.hand_in() == 0, "a keepsake from the old one doesn't count in the new one")


## Eight seconds after the last building there's an ending, if it's still down.
func _test_the_ending_waits_for_the_right_city() -> void:
	_all_down()
	var site := await _site(5)
	site._all_down()
	Game.sign_contract()
	await _frames(60 * 9)
	check(site.ending == null, "not once you've signed for another")
	site.queue_free()
	await _frames(2)


## What you're about to lose is kept as it is now, not as it was at the last
## autosave.
func _test_what_you_leave_is_kept_whole() -> void:
	var was := Game.store
	Game.store = _store("whole")
	Game.saving = true
	Game.new_game()
	Game.playing = true
	Game.progress.money = 10.0
	Game.save_game()
	var other := Session.new()
	other.progress.money = 77.0
	Game.progress.money = 500.0
	check(Game.import_code(SaveCodec.to_code(other, 0.0)) == "" and Game.progress.money == 77.0, "another city's loaded")
	Game.progress.money = 88.0
	check(Game.go_back() and Game.progress.money == 500.0, "going back finds the last of what you'd earned")
	check(Game.go_back() and Game.progress.money == 88.0, "and so does going back again")
	Game.playing = false
	Game.saving = false
	Game.store = was
	Game.new_game()


## Time you were away belongs to a string you copy, too.
func _test_a_copied_save_has_the_time_in_it() -> void:
	Game._seen = Game._now() - 3600.0
	var got := SaveCodec.from_code(Game.export_code())
	check(absf(got.session.clock - 3600.0) < 2.0, "an hour at the title is an hour")


## A save at any point in a fall, a purchase or a night away is a sound one, and
## loading it neither loses nor doubles what was earned.
func _test_a_save_at_every_moment() -> void:
	var s := Game.session
	s.progress.levels = {"crew": 4, "strength": 20}
	s.progress.district = 3
	s.progress.place = 3
	s.career.points = 50
	var bad := []
	var last := [0.0]
	var look := func(what: String) -> void:
		var now := Game.session
		var back: Session = SaveCodec.from_text(SaveCodec.to_text(now, 1.0)).session
		# A load finishes what was started, so it may have more, and never less.
		if back.progress.earned < now.progress.earned or now.progress.earned < last[0] or back.city.standing() > now.city.standing():
			bad.append(what)
		last[0] = now.progress.earned
	s.earned.connect(func(_a: float, _w: Dictionary): look.call("earned"))
	s.fell.connect(func(_l: Lot, _r: Dictionary): look.call("fell"))
	s.mopped.connect(func(_l: Lot): look.call("mopped"))
	s.answered.connect(func(_k: int, _p: float, _f: bool): look.call("answered"))
	s.rubble_sorted.connect(func(_a: float): look.call("sorted"))
	var lot: Lot = s.city.in_district(3).filter(func(l: Lot) -> bool: return l.letter >= 0)[0]
	for i in 12:
		s.break_thing(lot, i)
	for i in Structure.new(lot).supports:
		s.break_panel(lot, i)
	for n in 8:
		s.tick(1.7)
		s.away(1000.0)
		s.buy_perk("own_gloves")
	s.tick(Session.MOP_UP * 2.0)
	check(bad.is_empty(), "sound every time %s" % [bad])


# --- What's left behind ----------------------------------------------------------------

## A thing already broken, hit again before the frame's out: two pellets, or a
## blast and a swing.
func _test_hitting_what_has_just_broken() -> void:
	var site := await _site()
	var h := site.houses[0]
	h.open()
	var i := _index_of(h, "mug")
	var body: Node3D = h._things[i]
	check(h.hit(body, 1e9, Vector3.ZERO, Vector3.ZERO), "it breaks")
	var money := Game.progress.money
	check(not h.hit(body, 1e9, Vector3.ZERO, Vector3.ZERO) and Game.progress.money == money, "once")
	var wall: Node3D = h._panels[h.structure.supports[0]]
	while h._panels.get(h.structure.supports[0]) == wall:
		h.hit(wall, 1e9, Vector3.ZERO, Vector3.ZERO)
	check(not h.hit(wall, 1e9, Vector3.ZERO, Vector3.ZERO), "and so does a wall")
	site.queue_free()
	await _frames(2)


## City after city, with every page opened and things broken in each: nodes,
## meshes, materials and listeners are back to where they were.
func _test_nothing_is_left_behind() -> void:
	var before := []
	for n in 9:
		_all_down()
		check(Game.sign_contract() > 0, "city %d" % (n + 2))
		var site := await _site([0, 2, 5][n % 3])
		var h := site.houses[n]
		h.open()
		for i in 5:
			if h._things.has(i) and h.can_hit(h._things[i]):
				h.hit(h._things[i], 1e9, Vector3.ZERO, Vector3.ZERO)
		for p: Dictionary in Clipboard.PAGES:
			site.clipboard.open(p.id)
			await _frames(1)
		site.survey(true)
		site.clipboard.close()
		site.look_from_above()
		await _frames(3)
		var seen: WeakRef = weakref(Game.city)
		site.queue_free()
		site = null
		await _frames(4)
		var now := _held()
		if n in [2, 5]:
			before.append(now)
		if n == 8:
			for k: String in now:
				check(now[k] <= maxf(before[0][k], before[1][k]) + (3 if k in ["objects"] else 0), "%s: %d, then %d, then %d" % [k, before[0][k], before[1][k], now[k]])
		if n == 7:
			Game.new_game()
			await _frames(1)
			check(seen.get_ref() == null, "an old city's gone when nobody's in it")


func _held() -> Dictionary:
	var listening := 0
	for from: Object in [Game, LGSettings, LGInput]:
		for sig: Dictionary in from.get_signal_list():
			listening += from.get_signal_connection_list(sig.name).size()
	return {"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT), "nodes outside the tree": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		"resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), "objects": Performance.get_monitor(Performance.OBJECT_COUNT), "listeners": listening}
