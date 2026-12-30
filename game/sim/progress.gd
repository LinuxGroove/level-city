class_name Progress
extends RefCounted
## You: money, upgrades, tools and what you've done so far.

signal changed

## More than the last of a thousand cities pays, and nowhere near overflowing.
const MOST := 1e75
## The share of what you make that's left lying about as rubble, and how many
## crew it takes to sort all of it in Session.AWAY_MOST.
const RUBBLE := 0.1
const ALL_HANDS := 8.0

## What you brought with you from other cities.
var career := Career.new()
var surging := false       ## Whether there's a surge on. Session's to say.
var money := 0.0
var earned := 0.0
var played := 0.0          ## Seconds of play.
var levels := {}           ## Upgrade id: level.
var tools := {"bare_hands": 0}   ## Tool id: tune-ups fitted.
var held := "bare_hands"
var machines := {}         ## Machine id: how many.
var plans := {}            ## Plan id: true.
var work := 0.0            ## How far the machines are into the building they're on, in what it's worth.
var district := 0          ## The furthest one you have the permit for.
var place := 0             ## The one you're working in.
var broken := {}           ## Thing id: how many you've broken by hand.
var best_chain := 1.0
var letters := {}          ## Letters.ALL index as text: "read", "pocket" or "done".
var rubble := 0.0          ## What the crew could sort while you're away.
var mopping := 0.0         ## Seconds into the crew's next old building.
var notes := {}            ## Hints and lines already shown.
var guns := true           ## Whether guns are in the game: see allow_guns.
var _boosts := {}
var _boosts_for := []


func level(id: String) -> int:
	return int(levels.get(id, 0))


## Everything that makes you better, added up: see Boosts. Worked out again
## only when something it depends on has changed.
func boosts() -> Dictionary:
	var key := [levels.hash(), career.awards.size(), career.perks.hash(), surging, plans.size()]
	if key != _boosts_for:
		_boosts_for = key
		_boosts = Boosts.of(levels, career.awards, career.perks, surging, plans)
	return _boosts


## Strength bought here and brought with you.
func muscle() -> int:
	return level("strength") + int(boosts().strength)


## Workers, hired here and brought with you.
func crew() -> int:
	return level("crew") + int(boosts().crew)


func tool() -> Dictionary:
	return Catalog.tool(held)


func strength() -> int:
	return Rules.strength(muscle(), tool())


func damage_to(thing: Dictionary, with := "", wind := 0.0) -> float:
	var id := with if with != "" else held
	return Rules.damage(Catalog.tool(id), thing, muscle(), int(tools.get(id, 0)), wind) * _power() * (1.0 + (float(boosts().heavy) - 1.0) * wind)


func blocked_by(thing: Dictionary, wind := 0.0) -> String:
	return Rules.blocked_by(tool(), thing, muscle(), wind)


## What boosts do for a hit, against how tough this city is.
func _power() -> float:
	return float(boosts().damage) / career.toughness()


func swings_per_second() -> float:
	return Rules.swings_per_second(tool(), level("swing_speed")) * float(boosts().speed)


func wind_time() -> float:
	return Rules.wind_time(tool(), level("swing_speed")) / float(boosts().speed)


func hits(wind := 0.0) -> int:
	return Rules.hits(tool(), level("follow_through"), wind) + int(boosts().hits)


func pace() -> float:
	return Rules.pace(level("footwork")) * float(boosts().pace)


func clean_chance() -> float:
	return Rules.clean_chance(level("good_eye")) + float(boosts().clean)


func chain_max() -> float:
	return float(boosts().chain_max)


func can_lift(thing: Dictionary) -> bool:
	return Rules.can_lift(tool(), thing, muscle())


func throw_damage(thrown: Dictionary, thing: Dictionary, with := "") -> float:
	var id := with if with != "" else held
	return Rules.throw_damage(Catalog.tool(id), thrown, thing, muscle(), int(tools.get(id, 0))) * _power() * float(boosts().throw)


## The first tool you own that could break it now, or "".
func owned_tool_for(thing: Dictionary) -> String:
	for t: Dictionary in Catalog.tools():
		if tools.has(t.id) and usable(t) and Rules.blocked_by(t, thing, muscle()) == "":
			return t.id
	return ""


## What breaking something of this value pays you.
func worth(value: float, chain := 1.0, clean := false, shot := false) -> float:
	var up := boosts()
	return Rules.cents(Rules.payout(value * career.scale(), chain, level("salvage_rate"), clean, shot, float(up.clean_pay))
			* Rules.crew_bonus(crew()) * Rules.depot_bonus(level("depot")) * float(up.pay))


## Everything that multiplies what you're paid, but for the city, the chain and
## luck: x1 for somebody with nothing.
func pay_rate() -> float:
	return Rules.payout(1.0, 1.0, level("salvage_rate")) * Rules.crew_bonus(crew()) * Rules.depot_bonus(level("depot")) * float(boosts().pay)


## Somebody just like you, outside a surge, to try things out on: see Forecast.
func imagine() -> Progress:
	var p := Progress.new()
	p.career.city = career.city
	p.career.awards = career.awards
	p.career.perks = career.perks.duplicate()
	p.levels = levels.duplicate()
	p.tools = tools.duplicate()
	p.held = held
	p.machines = machines.duplicate()
	p.plans = plans.duplicate()
	p.district = district
	p.place = place
	p.guns = guns
	return p


func pay(value: float, chain := 1.0, clean := false, shot := false) -> float:
	var got := receive(worth(value, chain, clean, shot))
	rubble = minf(Rules.cents(rubble + got * RUBBLE), MOST)
	return got


## Takes money as it is, with nothing added.
func receive(got: float) -> float:
	if not is_finite(got) or got <= 0.0:
		return 0.0
	got = Rules.cents(got)
	# Rounded every time, so odd fractions of a cent never pile up.
	money = minf(Rules.cents(money + got), MOST)
	earned = minf(Rules.cents(earned + got), MOST)
	changed.emit()
	return got


func upgrade_price(id: String) -> float:
	return _upgrade_price_at(level(id), id)


func _upgrade_price_at(owned: int, id: String) -> float:
	return _cost(Rules.upgrade_price(Catalog.upgrade(id), owned))


## What `want` more levels come to, or as many as you can afford: see Deal.
func upgrade_deal(id: String, want := 1) -> Dictionary:
	return Deal.of(_upgrade_price_at.bind(id), level(id), int(Catalog.upgrade(id).levels), want, money)


func tool_price(id: String) -> float:
	return _cost(Catalog.tool(id).price)


func tune_price(id: String) -> float:
	return _tune_price_at(int(tools[id]), id)


func _tune_price_at(fitted: int, id: String) -> float:
	return _cost(Rules.tune_price(Catalog.tool(id), fitted))


func tune_deal(id: String, want := 1) -> Dictionary:
	return Deal.of(_tune_price_at.bind(id), int(tools[id]), int(boosts().tune_ups), want, money)


func permit_price(d: int) -> float:
	return float(Catalog.district(d).permit) * career.scale()


## A price in this city, with what your name takes off.
func _cost(price: float) -> float:
	return ceilf(price * career.scale() * float(boosts().price) - 1e-6)


func maxed(id: String) -> bool:
	return level(id) >= int(Catalog.upgrade(id).levels)


## Some upgrades turn up with a later district, and some with a plan.
func upgrade_open(id: String) -> bool:
	var u := Catalog.upgrade(id)
	return int(u.district) <= district and (u.plan == "" or plans.has(u.plan))


func buy_upgrade(id: String, want := 1) -> bool:
	if maxed(id) or not upgrade_open(id):
		return false
	var deal := upgrade_deal(id, want)
	if not deal.able or not _spend(deal.price):
		return false
	levels[id] = level(id) + int(deal.count)
	changed.emit()
	return true


# --- The firm: machines and plans ----------------------------------------------

func machine(id: String) -> int:
	return int(machines.get(id, 0))


func machine_open(id: String) -> bool:
	var m := Catalog.machine(id)
	return not m.is_empty() and int(m.district) <= district and (m.plan == "" or plans.has(m.plan))


func machines_owned() -> int:
	var n := 0
	for id: String in machines:
		n += int(machines[id])
	return n


## What so many of one kind get through in a second, in what the city's worth.
func work_of(id: String, count := machine(id)) -> float:
	return Rules.machine_work(Catalog.machine(id), count) * float(boosts().plant) / career.toughness()


func work_rate() -> float:
	var sum := 0.0
	for id: String in machines:
		sum += work_of(id)
	return sum


## What that pays a second.
func machine_pay(work_done := work_rate()) -> float:
	return work_done * haul() * career.scale() * pay_rate()


## The share of a building's worth you get when machines bring it down.
func haul() -> float:
	return minf(1.0, float(boosts().haul))


func machine_price(id: String) -> float:
	return _machine_price_at(machine(id), id)


func _machine_price_at(owned: int, id: String) -> float:
	return _cost(Rules.machine_price(Catalog.machine(id), owned) * float(boosts().machine_price))


func machine_deal(id: String, want := 1) -> Dictionary:
	return Deal.of(_machine_price_at.bind(id), machine(id), int(Catalog.data().machine.most), want, money)


func buy_machine(id: String, want := 1) -> bool:
	if not machine_open(id):
		return false
	var deal := machine_deal(id, want)
	if not deal.able or not _spend(deal.price):
		return false
	machines[id] = machine(id) + int(deal.count)
	changed.emit()
	return true


## Whether the plan before it has been bought, and you've got that far.
func plan_open(id: String) -> bool:
	var p := Catalog.plan(id)
	return not p.is_empty() and int(p.district) <= district and (p.needs == "" or plans.has(p.needs))


func plan_price(id: String) -> float:
	return _cost(float(Catalog.plan(id).price) * float(boosts().plan_price))


## Session.buy_plan is the one to call: some plans change what holds a building up.
func buy_plan(id: String) -> bool:
	if plans.has(id) or not plan_open(id) or not _spend(plan_price(id)):
		return false
	plans[id] = true
	changed.emit()
	return true


func on_sale(id: String) -> bool:
	return not tools.has(id) and id not in Catalog.NOT_YET and usable(Catalog.tool(id)) and int(Catalog.tool(id).district) <= district


## Guns can be turned off in the settings, and then they're not in the game.
func usable(t: Dictionary) -> bool:
	return guns or not t.gun


func allow_guns(on: bool) -> void:
	guns = on
	if not usable(tool()):
		held = "bare_hands"
	changed.emit()


func buy_permit(d: int, price := permit_price(d)) -> bool:
	if d != district + 1 or not _spend(price):
		return false
	district = d
	changed.emit()
	return true


func buy_tool(id: String) -> bool:
	if not on_sale(id) or not _spend(tool_price(id)):
		return false
	tools[id] = 0
	held = id
	changed.emit()
	return true


func can_tune(id: String) -> bool:
	return id != "bare_hands" and tools.has(id) and int(tools[id]) < int(boosts().tune_ups)


func buy_tune_up(id: String, want := 1) -> bool:
	if not can_tune(id):
		return false
	var deal := tune_deal(id, want)
	if not deal.able or not _spend(deal.price):
		return false
	tools[id] = int(tools[id]) + int(deal.count)
	changed.emit()
	return true


## The tools your name gets you before you've earned a thing.
func take_start_tools() -> void:
	for id: String in Catalog.data().start_tools.slice(0, int(boosts().start_tools)):
		if not tools.has(id):
			tools[id] = 0
			held = id
	changed.emit()


## Everything a new city takes away. Your career and the hints you've had stay.
func start_city() -> void:
	money = 0.0
	earned = 0.0
	levels = {}
	tools = {"bare_hands": 0}
	held = "bare_hands"
	machines = {}
	plans = {}
	work = 0.0
	district = 0
	place = 0
	broken = {}
	best_chain = 1.0
	letters = {}
	rubble = 0.0
	mopping = 0.0
	take_start_tools()


func hold(id: String) -> void:
	if tools.has(id) and held != id and usable(Catalog.tool(id)):
		held = id
		changed.emit()


## The tools you own, in the order they're sold.
func rack() -> Array[String]:
	var out: Array[String] = []
	for t: Dictionary in Catalog.tools():
		if tools.has(t.id) and usable(t):
			out.append(t.id)
	return out


## A letter's reached a new state.
func mark(k: int, state: String) -> void:
	letters[str(k)] = state
	changed.emit()


func state_of(k: int) -> String:
	return letters.get(str(k), "")


func sent() -> int:
	return letters.keys().filter(func(k: String): return letters[k] == "done" and Letters.keepsake(int(k)) != "").size()


## What the crew make of the rubble in this share of the longest time away.
func sort_rubble(share: float) -> float:
	var got := Rules.cents(rubble * clampf(share, 0.0, 1.0) * minf(1.0, crew() / ALL_HANDS))
	rubble = maxf(0.0, Rules.cents(rubble - got))
	return receive(got)


func count_broken(id: String) -> void:
	broken[id] = int(broken.get(id, 0)) + 1


## Counts something you've done, for hints that stop after a few times.
func tally(id: String) -> void:
	notes[id] = int(notes.get(id, 0)) + 1


## True the first time it's asked about `id`, for lines that show once.
func first_time(id: String) -> bool:
	if notes.has(id):
		return false
	notes[id] = true
	return true


func to_dict() -> Dictionary:
	return {"money": money, "earned": earned, "played": played, "levels": levels, "tools": tools, "held": held,
		"district": district, "place": place, "broken": broken, "best_chain": best_chain, "notes": notes,
		"letters": letters, "rubble": rubble, "mopping": mopping, "machines": machines, "plans": plans.keys(), "work": work}


## Takes only what makes sense: known things, and numbers in their range.
func from_dict(d: Dictionary) -> void:
	money = Rules.cents(SaveCodec.number(d, "money", 0.0, 0.0, MOST))
	earned = Rules.cents(SaveCodec.number(d, "earned", 0.0, 0.0, MOST))
	played = SaveCodec.number(d, "played", 0.0, 0.0, 1e12)
	best_chain = SaveCodec.number(d, "best_chain", 1.0, 1.0, chain_max())
	district = int(SaveCodec.number(d, "district", 0, 0, Catalog.BUILT - 1))
	plans = {}
	var drawn: Variant = d.get("plans")
	for p: Dictionary in Catalog.plans():    # Each comes after the one it needs.
		if drawn is Array and p.id in drawn and plan_open(p.id):
			plans[p.id] = true
	machines = {}
	var had := SaveCodec.dictionary(d, "machines")
	for m: Dictionary in Catalog.machines():
		var n := int(SaveCodec.number(had, m.id, 0, 0, int(Catalog.data().machine.most)))
		if n > 0:
			machines[m.id] = n
	work = SaveCodec.number(d, "work", 0.0, 0.0, 1e12)
	levels = {}
	had = SaveCodec.dictionary(d, "levels")
	for u: Dictionary in Catalog.upgrades():
		var n := int(SaveCodec.number(had, u.id, 0, 0, int(u.levels)))
		if n > 0:
			levels[u.id] = n
	tools = {"bare_hands": 0}
	had = SaveCodec.dictionary(d, "tools")
	for t: Dictionary in Catalog.tools():
		if had.has(t.id) and t.id != "bare_hands":
			tools[t.id] = int(SaveCodec.number(had, t.id, 0, 0, int(boosts().tune_ups)))
	held = str(d.get("held", ""))
	if not tools.has(held):
		held = "bare_hands"
	broken = {}
	had = SaveCodec.dictionary(d, "broken")
	for id: String in had:
		if not Catalog.thing(id).is_empty():
			broken[id] = int(SaveCodec.number(had, id, 0, 0, 1e9))
	notes = {}
	had = SaveCodec.dictionary(d, "notes")
	for id: String in had:
		notes[id] = true if had[id] is bool else int(SaveCodec.number(had, id, 0, 0, 1e9))
	letters = {}
	had = SaveCodec.dictionary(d, "letters")
	for k in Letters.ALL.size():
		if had.get(str(k)) in ["read", "pocket", "done"]:
			letters[str(k)] = had[str(k)]
	rubble = Rules.cents(SaveCodec.number(d, "rubble", 0.0, 0.0, MOST))
	mopping = SaveCodec.number(d, "mopping", 0.0, 0.0, Session.MOP_UP)
	place = int(SaveCodec.number(d, "place", 0, 0, district))
	changed.emit()


func _spend(price: float) -> bool:
	if not is_finite(price) or price < 0.0 or money < price:
		return false
	money = Rules.cents(money - price)
	return true
