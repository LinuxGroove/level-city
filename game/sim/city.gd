class_name City
extends RefCounted
## The whole of Saltmere as plain data: 334 lots in six districts, holding
## between them exactly the things the catalogue counts.

## The first city's. Each one after it has the next.
const SEED := 51

var lots: Array[Lot] = []


func _init(number := 1) -> void:
	for d in Catalog.data().districts.size():
		var shells: Array[Dictionary] = []
		for b: Dictionary in Catalog.buildings_in(d):
			for i in int(b.count):
				shells.append(b)
		var things := Catalog.things_in(d)
		for n in shells.size():
			var lot := Lot.new()
			lot.index = lots.size()
			lot.seed = SEED + number - 1
			lot.number = n
			lot.building = shells[n]
			for t: Dictionary in things:
				# The same share-out as the balance script's, so the counts add up.
				@warning_ignore("integer_division")
				var k := int(t.count) * (n + 1) / shells.size() - int(t.count) * n / shells.size()
				if k > 0:
					lot.counts[t.id] = k
			lots.append(lot)
	Letters.share_out(lots, SEED + number - 1)


func in_district(d: int) -> Array[Lot]:
	return lots.filter(func(l: Lot): return l.district() == d)


## The lots either side of one, along the same side of the same street.
func next_door(lot: Lot) -> Array[Lot]:
	var row: int = Street.PLACES[lot.district()].a_side * 2
	var out: Array[Lot] = []
	for by: int in [-2, 2]:
		var n := lot.number + by
		@warning_ignore("integer_division")
		if n >= 0 and n / row == lot.number / row and lot.index + by < lots.size() and lots[lot.index + by].district() == lot.district():
			out.append(lots[lot.index + by])
	return out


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


## `now` is the city's clock.
func from_dict(d: Dictionary, now: float) -> void:
	for l in lots:
		if l.district() < Catalog.BUILT and d.get(str(l.index)) is Dictionary:
			l.from_dict(d[str(l.index)], now)
