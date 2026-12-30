class_name Lot
extends RefCounted
## One building and what's in it: which things and panels are gone, and
## whether it has come down. No nodes; House shows it.

var index := 0              ## In the whole city.
var number := 0             ## In its district.
var letter := -1           ## Which of Letters.ALL somebody left here, or -1.
var building := {}          ## The catalogue row of the shell.
var seed := City.SEED       ## Which city it's in: decides where everything goes.
var props := 1.0            ## The share of the usual walls that has to go: see Session.ease_props.
var counts := {}            ## Thing id: how many it started with.
var gone := {}              ## HousePlan thing index: true.
var walls_gone := {}        ## HousePlan panel index: true.
var glass_gone := {}        ## HousePlan panel index: true.
var out := {}               ## Thing index: true while it's in your hands or in the air. Not saved.
var wrecked := false        ## Brought down, or about to be, by machines.
var down := false
var cleared_at := -1.0      ## Session.clock when it came down; -1 before.
var plan: HousePlan


func district() -> int:
	return int(building.district)


## What everything here is worth, shell and all, before any upgrades.
func worth() -> float:
	var v: float = building.value
	for id: String in counts:
		v += Catalog.thing(id).value * counts[id]
	return v


## What's still standing here is worth.
func worth_left() -> float:
	return 0.0 if down else float(building.value) + inside_left()


## The worth of the things not broken yet; `here` leaves out what you've carried off.
func inside_left(here := false) -> float:
	if down:
		return 0.0
	var v := 0.0
	for i in get_plan().things.size():
		if not gone.has(i) and not (here and out.has(i)):
			v += Catalog.thing(plan.things[i].id).value
	return v


func things_left(here := false) -> int:
	return 0 if down else get_plan().things.size() - gone.size() - (out.size() if here else 0)


func get_plan() -> HousePlan:
	if plan == null:
		match building.id:
			"corner_shop": plan = ShopPlan.new(self)
			"walk_up": plan = WalkUpPlan.new(self)
			"factory": plan = FactoryPlan.new(self)
			"chimney_stack": plan = ChimneyPlan.new(self)
			"office_block": plan = OfficePlan.new(self)
			"skyscraper": plan = TowerPlan.new(self)
			_: plan = HousePlan.new(self)
	return plan


## Which of its things the letter's on, or -1.
func letter_on() -> int:
	return -1 if letter < 0 else get_plan().things.find_custom(func(t: Dictionary): return t.id == Letters.ALL[letter][0])


func touched() -> bool:
	return down or not (gone.is_empty() and walls_gone.is_empty() and glass_gone.is_empty())


func to_dict() -> Dictionary:
	var out := {"gone": gone.keys(), "walls": walls_gone.keys(), "glass": glass_gone.keys(), "down": down, "cleared": cleared_at}
	if wrecked and not down:
		out.wrecked = true    # Only matters till it's been paid for.
	return out


## `now` is the city's clock.
func from_dict(d: Dictionary, now: float) -> void:
	var p := get_plan()
	gone = _set_of(d.get("gone"), p.things.size())
	walls_gone = _set_of(d.get("walls"), p.panels.size())
	glass_gone = _set_of(d.get("glass"), p.panels.size())
	down = d.get("down") is bool and d.down
	wrecked = d.get("wrecked") is bool and d.wrecked
	cleared_at = SaveCodec.number(d, "cleared", -1.0, -1.0, now)
	if down and cleared_at < 0.0:
		cleared_at = now


## The whole numbers in `a` from 0 up to `end`, as the keys of a dictionary.
static func _set_of(a: Variant, end: int) -> Dictionary:
	var out := {}
	if a is Array:
		for i: Variant in a:
			if (i is float or i is int) and is_finite(i) and i >= 0 and i < end:
				out[int(i)] = true
	return out
