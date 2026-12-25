class_name OfficePlan
extends BigPlan
## A Midtown office block: a glazed street level behind a marble colonnade,
## twelve concrete columns that only charges will shift, and storeys of windows.

const GROUND := 4.5
const UPPER := 3.4
const LOOKS := [
	{"skin": "facade_stone", "storeys": 6}, {"skin": "facade_steel", "storeys": 8}, {"skin": "facade_glass", "storeys": 9}, {"skin": "facade_stone", "storeys": 7},
]
const SPOTS_IN := {
	"office_desk": [[-6.7, 0, -3, 0, 0], [-4.9, 0, -3, 0, 0], [-6.7, 0, 3, 0, 0], [-4.9, 0, 3, 0, 0], [4.9, 0, -3, 0, 0], [6.7, 0, -3, 0, 0], [4.9, 0, 3, 0, 0], [6.7, 0, 3, 0, 0]],
	"office_chair": [[-6.7, 0, -2.0, 180, 0], [-4.9, 0, -2.1, 170, 0], [-6.7, 0, 4.0, 190, 0], [-4.9, 0, 4.0, 180, 0], [4.9, 0, -2.0, 175, 0],
		[6.7, 0, -2.0, 186, 0], [4.9, 0, 4.0, 180, 0], [6.7, 0, 4.1, 200, 0]],
	"computer": [[-6.7, 0.77, -3.1, 0, 0, "office_desk:0"], [-4.9, 0.77, -3.1, 0, 0, "office_desk:1"], [-6.7, 0.77, 2.9, 0, 0, "office_desk:2"],
		[-4.9, 0.77, 2.9, 0, 0, "office_desk:3"], [4.9, 0.77, -3.1, 0, 0, "office_desk:4"], [6.7, 0.77, -3.1, 0, 0, "office_desk:5"],
		[4.9, 0.77, 2.9, 0, 0, "office_desk:6"], [6.7, 0.77, 2.9, 0, 0, "office_desk:7"]],
	"coffee_machine": [[-1.6, 0, -6.6, 0, 0], [1.6, 0, -6.6, 0, 0]],
	"server_screen": [[-9.0, 0, -2.2, 90, 0], [-9.0, 0, 2.2, 90, 0], [9.0, 0, -2.2, -90, 0], [9.0, 0, 2.2, -90, 0]],
	"lift_door": [[0, 0, -4.8, 0, 0], [-2.75, 0, -4.8, 0, 0], [2.75, 0, -4.8, 0, 0]],
	"entrance_arch": [[0, 0, 8, 0, 0]],
	"stone_cornice": [[0, 4.5, 10.4, 0, 0], [-2, 4.5, 10.4, 0, 0], [2, 4.5, 10.4, 0, 0], [-4, 4.5, 10.4, 0, 0], [4, 4.5, 10.4, 0, 0]],
	"air_conditioners": [[10.45, 0, -5, 90, 0], [-10.45, 0, -5, -90, 0], [10.45, 0, 2, 90, 0], [-10.45, 0, 2, -90, 0]],
	"fire_engine": [[-5.6, 0, 13.0, 90, 0]],
	"taxi": [[5.6, 0, 13.0, -90, 0]],
	"avenue_lamp": [[1.7, 0, 14.4, 90, 0]],
	"road_bridge_span": [[-6, 0, -19, 0, 0]],
}


func _build(lot: Lot, rnd: RandomNumberGenerator) -> void:
	half = Vector2(10, 8)
	ground = Vector2(10, 12)
	upstairs = GROUND
	stairs = false
	mirror = 1.0
	family = LOOKS[rnd.randi() % LOOKS.size()]
	tall = GROUND + UPPER * family.storeys
	for z: float in [-6.2, 0.4, 6.4]:
		for x: float in [-8.4, -2.9, 2.9, 8.4]:
			_mass("concrete", Vector3(0.8, GROUND, 0.8), Vector3(x, 0, z), "Concrete column", true)
	# What the glass doesn't fill: the back, the corners and the band above.
	for side: float in [-1.0, 1.0]:
		_mass("concrete", Vector3(8.6, GROUND, 0.3), Vector3(side * 5.7, 0, -7.85), "Back wall")
		_mass("concrete", Vector3(0.3, GROUND - 3.0, 16.0), Vector3(side * 9.85, 3.0, 0))
		_mass("concrete", Vector3(8.0, GROUND - 3.0, 0.3), Vector3(side * 6.0, 3.0, 7.85))
	_mass("concrete", Vector3(21.2, 0.25, 21.0), Vector3(0, GROUND, 0))
	for s: int in family.storeys:
		var top: bool = s >= int(family.storeys) - 2
		_mass(family.skin, Vector3(17.0 if top else 21.0, UPPER, 16.8 if top else 20.8), Vector3(0, GROUND + 0.25 + UPPER * s, 0))
	_mass("concrete", Vector3(5, 1.6, 4), Vector3(-3, GROUND + 0.25 + UPPER * family.storeys, -2))
	_things(lot, rnd, SPOTS_IN)
	_columns(lot.counts.get("lobby_column", 0))
	_glass(lot.counts.get("office_glazing", 0))
	_outside()


## The colonnade, front and back.
func _columns(n: int) -> void:
	var at := []
	for x: float in [2.9, 5.0, 7.2, 9.4]:
		at.append([-x, 9.6])
		at.append([x, 9.6])
	for x: float in [3.0, 6.0, 9.0]:
		at.append([-x, -9.6])
		at.append([x, -9.6])
	if n > at.size():
		push_error("There's room for %d of %d columns" % [at.size(), n])
	for a: Array in at.slice(0, n):
		things.append({"id": "lobby_column", "xform": _at(a[0], 0, a[1], 0), "on": -1, "storey": 0, "scale": Vector3(0.9, GROUND / 4.0, 0.9)})


func _glass(n: int) -> void:
	var at := []
	for i in 4:
		at.append([-9.0 + 2.0 * i, 8.0, 0.0])
		at.append([9.0 - 2.0 * i, 8.0, 0.0])
	for i in 8:
		at.append([10.0, 7.0 - 2.0 * i, 90.0])
		at.append([-10.0, 7.0 - 2.0 * i, -90.0])
	if n > at.size():
		push_error("There's room for %d of %d panes" % [at.size(), n])
	for a: Array in at.slice(0, n):
		things.append({"id": "office_glazing", "xform": _at(a[0], 0, a[1], a[2]), "on": -1, "storey": 0})
