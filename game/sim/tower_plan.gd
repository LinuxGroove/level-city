class_name TowerPlan
extends BigPlan
## A skyscraper of The Spires: four storeys of curtain wall round a lobby as
## high as a church, a concrete core with eight piers in it, and a tower on top.

const LOBBY := 16.0
const BAY := 4.0
const TIER := 10.2       ## Three storeys to a mass.
const LOOKS := [
	{"skin": "facade_glass", "tiers": 6}, {"skin": "facade_steel", "tiers": 8}, {"skin": "facade_dark", "tiers": 7}, {"skin": "facade_stone", "tiers": 5},
]
const SPOTS_IN := {
	"limousine": [[-6.4, 0, 16.0, 90, 0], [6.4, 0, 16.0, -90, 0]],
	"plaza_planter": [[-7, 0, 12.6, 0, 0], [-4, 0, 12.6, 0, 0], [4, 0, 12.6, 0, 0], [7, 0, 12.6, 0, 0]],
	"plaza_lamp": [[-2.6, 0, 17.4, 90, 0], [2.6, 0, 17.4, 90, 0]],
	"boardroom_table": [[-2.4, 0, 7, 0, 0], [2.4, 0, 7, 0, 0], [-2.4, 0, -7, 0, 0], [2.4, 0, -7, 0, 0]],
	"server_rack": [[-8.6, 0, -6, 90, 0], [-8.6, 0, -2.2, 90, 0], [-8.6, 0, 2.2, 90, 0], [-8.6, 0, 6, 90, 0], [8.6, 0, -6, -90, 0], [8.6, 0, -2.2, -90, 0],
		[8.6, 0, 2.2, -90, 0], [8.6, 0, 6, -90, 0]],
	"sculpture": [[0, 0, 13.2, 0, 0], [0, 0, -13.4, 0, 0]],
}


func _build(lot: Lot, rnd: RandomNumberGenerator) -> void:
	half = Vector2(10, 10)
	upstairs = LOBBY
	stairs = false
	mirror = 1.0
	family = LOOKS[rnd.randi() % LOOKS.size()]
	tall = LOBBY + TIER * family.tiers
	for x: float in [-3.1, 3.1]:
		for z: float in [-3.1, -1.05, 1.05, 3.1]:
			_mass("concrete", Vector3(1.2, LOBBY, 1.2), Vector3(x, 0, z), "Core pier", true)
	for x: float in [-9.5, 9.5]:
		for z: float in [-9.5, 9.5]:
			_mass("metalDark", Vector3(1, LOBBY, 1), Vector3(x, 0, z))
	for i in 4:    # Over the ways in, one a side.
		var b := Basis(Vector3.UP, PI / 2 * i)
		_mass("metalDark", Vector3(2.0, LOBBY - BAY, 0.3), b * Vector3(0, 0, 9.85) + Vector3(0, BAY, 0), "", false, 90.0 * i)
	_mass("concrete", Vector3(20.4, 0.4, 20.4), Vector3(0, LOBBY, 0))
	var n: int = family.tiers
	for t in n:
		var w := 20.0 if t < n - 2 else 16.0 if t < n - 1 else 11.0
		_mass(family.skin, Vector3(w, TIER, w), Vector3(0, LOBBY + 0.4 + TIER * t, 0))
	_mass("metalDark", Vector3(0.5, 9, 0.5), Vector3(0, LOBBY + 0.4 + TIER * n, 0))
	_things(lot, rnd, SPOTS_IN)
	_frames(lot.counts.get("steel_frame", 0))
	_core(lot.counts.get("core_wall", 0))
	_bays(lot.counts.get("curtain_wall_bay", 0))
	_outside()


## Ten steel columns, each four lengths standing one on another.
func _frames(n: int) -> void:
	var first := things.size()
	for i in n:
		@warning_ignore("integer_division")
		var level := i / 10
		var k := i % 10
		@warning_ignore("integer_division")
		var x := -6.4 if k < 5 else 6.4
		things.append({"id": "steel_frame", "xform": _at(x, level * 4.0, -8.0 + 4.0 * (k % 5), 0), "on": -1 if level == 0 else first + i - 10, "storey": 0})


## The walls round the piers, open at the front and the back.
func _core(n: int) -> void:
	var at := []
	for high: float in [0.0, 4.0]:
		for z: float in [-3.0, -1.0, 1.0, 3.0]:
			at.append([4.0, high, z, 90.0])
			at.append([-4.0, high, z, -90.0])
		for x: float in [-3.0, 3.0]:
			at.append([x, high, 4.0, 0.0])
			at.append([x, high, -4.0, 180.0])
	if n > at.size():
		push_error("There's room for %d of %d core walls" % [at.size(), n])
	for a: Array in at.slice(0, n):
		things.append({"id": "core_wall", "xform": _at(a[0], a[1], a[2], a[3]), "on": -1, "storey": 0})


## The glass, four bays a side and four high, and any over in the ways in.
func _bays(n: int) -> void:
	var at: Array[Transform3D] = []
	for level in 4:
		for i in 4:
			var b := Basis(Vector3.UP, PI / 2 * i)
			for x: float in [-7.0, -3.0, 3.0, 7.0]:
				at.append(Transform3D(b, b * Vector3(x, 0, 10) + Vector3(0, level * BAY, 0)))
	for i in [2, 1, 3]:
		var b := Basis(Vector3.UP, PI / 2 * i)
		at.append(Transform3D(b, b * Vector3(0, 0, 10)))
	if n > at.size():
		push_error("There's room for %d of %d bays" % [at.size(), n])
	for i in n:
		things.append({"id": "curtain_wall_bay", "xform": at[i], "on": -1, "storey": 0, "scale": Vector3.ONE if i < 64 else Vector3(0.5, 1, 1)})
