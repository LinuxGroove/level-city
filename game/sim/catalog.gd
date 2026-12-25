class_name Catalog
extends RefCounted
## Everything that breaks and everything you can buy, from data/catalog.json
## (written by tools/export_data.py from the balance script; don't edit it).

## How many of the districts can be worked in so far.
const BUILT := 6
## Tools with nothing to do until a later district is built.
const NOT_YET := []

static var _data := {}
static var _dearer := 1.0
static var _things := {}
static var _tools := {}
static var _upgrades := {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/catalog.json"))
		for t: Dictionary in _data.things + _data.buildings:
			_things[t.id] = t
		for t: Dictionary in _data.tools:
			_tools[t.id] = t
		for u: Dictionary in _data.upgrades:
			_upgrades[u.id] = u
		if _dearer != 1.0:
			for row: Dictionary in _data.things + _data.buildings:
				row.value = roundf(row.value * _dearer)
			for row: Dictionary in _data.tools + _data.upgrades:
				row.price = roundf(row.price * _dearer)
			for row: Dictionary in _data.districts:
				row.permit = roundf(row.permit * _dearer)
	return _data


## Later cities pay more and cost more, all by the same share.
static func set_prices(dearer: float) -> void:
	if dearer != _dearer:
		_dearer = dearer
		_data = {}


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


static func district(i: int) -> Dictionary:
	return data().districts[i]


static func things_in(district_index: int) -> Array:
	return data().things.filter(func(t): return int(t.district) == district_index)


static func buildings_in(district_index: int) -> Array:
	return data().buildings.filter(func(t): return int(t.district) == district_index)
