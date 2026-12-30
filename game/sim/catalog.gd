class_name Catalog
extends RefCounted
## Everything that breaks and everything you can buy, from data/catalog.json
## (written by tools/export_data.py from the balance script; don't edit it).

## How many of the districts can be worked in so far.
const BUILT := 6
## Tools with nothing to do until a later district is built.
const NOT_YET: Array[String] = []

static var _data := {}
static var _things := {}
static var _tools := {}
static var _upgrades := {}
static var _perks := {}
static var _machines := {}
static var _plans := {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/catalog.json"))
		for t: Dictionary in _data.things + _data.buildings:
			_things[t.id] = t
		for t: Dictionary in _data.tools:
			_tools[t.id] = t
		for u: Dictionary in _data.upgrades:
			_upgrades[u.id] = u
		for p: Dictionary in _data.perks:
			_perks[p.id] = p
		for m: Dictionary in _data.machines:
			_machines[m.id] = m
		for p: Dictionary in _data.plans:
			_plans[p.id] = p
	return _data


## A breakable thing or a whole building, by id.
static func thing(id: String) -> Dictionary:
	data()
	return _things.get(id, {})


static func tool(id: String) -> Dictionary:
	data()
	return _tools.get(id, {})


static func upgrade(id: String) -> Dictionary:
	data()
	return _upgrades.get(id, {})


static func tools() -> Array:
	return data().tools


static func upgrades() -> Array:
	return data().upgrades


static func perk(id: String) -> Dictionary:
	data()
	return _perks.get(id, {})


static func perks() -> Array:
	return data().perks


static func machine(id: String) -> Dictionary:
	data()
	return _machines.get(id, {})


static func machines() -> Array:
	return data().machines


static func plan(id: String) -> Dictionary:
	data()
	return _plans.get(id, {})


static func plans() -> Array:
	return data().plans


static func awards() -> Array:
	return data().awards


static func district(i: int) -> Dictionary:
	return data().districts[i]


static func things_in(district_index: int) -> Array:
	return data().things.filter(func(t): return int(t.district) == district_index)


static func buildings_in(district_index: int) -> Array:
	return data().buildings.filter(func(t): return int(t.district) == district_index)
