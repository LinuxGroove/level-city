class_name City
extends RefCounted
## The whole of Saltmere as plain data: 334 lots in six districts, holding
## between them exactly the things the catalogue counts.

const SEED := 51
## What each city after Saltmere is called, and how much dearer it is.
const NAMES := ["Saltmere", "Brinewick", "Coldharbour", "Tinmouth", "Marlow Quay", "Ashby Deep"]
const DEARER := 1.15

var lots: Array[Lot] = []
var number := 0            ## 0 for Saltmere.


func _init(p_number := 0) -> void:
	number = p_number
	Catalog.set_prices(pow(DEARER, number))
	for d in Catalog.data().districts.size():
		var shells: Array[Dictionary] = []
		for b: Dictionary in Catalog.buildings_in(d):
			for i in int(b.count):
				shells.append(b)
		var things := Catalog.things_in(d)
		for n in shells.size():
			var lot := Lot.new()
			lot.index = lots.size()
			lot.number = n
			lot.seed = SEED + number
			lot.building = shells[n]
			for t: Dictionary in things:
				# The same share-out as the balance script's, so the counts add up.
				@warning_ignore("integer_division")
				var k := int(t.count) * (n + 1) / shells.size() - int(t.count) * n / shells.size()
				if k > 0:
					lot.counts[t.id] = k
			lots.append(lot)
	Letters.share_out(lots, SEED + number)


func name() -> String:
	return NAMES[number % NAMES.size()]


func in_district(d: int) -> Array[Lot]:
	return lots.filter(func(l: Lot): return l.district() == d)


func standing() -> int:
	return lots.filter(func(l: Lot): return not l.down).size()


## How much of a district's worth is gone, 0 to 1.
func district_done(d: int) -> float:
	var all := 0.0
	var left := 0.0
	for l in in_district(d):
		var w := l.worth()
		all += w
		left += l.worth_left() if l.touched() else w
	return 1.0 - left / all


func to_dict() -> Dictionary:
	var out := {}
	for l in lots:
		if l.touched():
			out[str(l.index)] = l.to_dict()
	return out


func from_dict(d: Dictionary) -> void:
	for k: String in d:
		if int(k) < lots.size():
			lots[int(k)].from_dict(d[k])
