class_name WalkUpPlan
extends BigPlan
## An Old Town walk-up: four storeys of brick over flats with their walls
## still up, fire escapes down the front, and the cars nobody came back for.
## Street level is what you can get into, and what the rest stands on.
##
##   room    | hall | room
##   --------|      |----------
##   room    | door | room         (+z: the street)

const STOREYS := 4
const LOOKS := [
	{"plain": "Brick_Plain_3", "window": "Brick_Window_Trim", "door": "DoorFrame_MetalBrick"},
	{"plain": "WornBrick_Plain_3", "window": "Brick_Window_Trim", "door": "DoorFrame_MetalBrick"},
	{"plain": "WhiteBrick_Plain_3", "window": "WhiteBrick_Window", "door": "DoorFrame_Trim"},
	{"plain": "Brick_Plain_3", "window": "Brick_Window_Trim", "door": "DoorFrame_MetalBrick", "pale": true},
]
const SPOTS_IN := {
	"road_sign": [[-1.3, 0, 12.5, 0, 0], [-7.0, 0, 8.8, 90, 0]],
	"traffic_light": [[7.6, 0, 13.6, 0, 0], [-7.6, 0, 13.6, 0, 0]],
	"bollard": [[-7.2, 0, 10.2, 0, 0], [7.2, 0, 10.2, 0, 0], [0.4, 0, 9.9, 0, 0]],
	"street_lamp": [[1.3, 0, 12.5, 90, 0], [7.1, 0, -8.2, 0, 0], [-7.1, 0, -8.2, 0, 0]],
	"dumpster": [[-4.4, 0, -8.6, 0, 0], [1.4, 0, -8.6, 180, 0]],
	"stone_planter": [[-4.2, 0, 7.6, 0, 0], [4.7, 0, 7.6, 0, 0]],
	"fire_escape": [[3.4, 3, 6, 0, 0], [3.4, 6, 6, 0, 0], [3.4, 9, 6, 0, 0], [3.4, 3, -6, 180, 0]],
	"family_car": [[-4.4, 0, 11.5, 90, 0], [4.1, 0, 11.5, -90, 0]],
	"front_steps": [[-1, 0, 6, 0, 0], [-1, 0, -6, 180, 0], [1.9, 0, 6, 0, 0]],
	"delivery_van": [[4.6, 0, -11.4, 8, 0]],
	"sofa": [[3.6, 0, 5.2, 180, 0], [-4.6, 0, 0.75, 0, 0]],
	"washing_machine": [[5.2, 0, -5.2, -90, 0], [-5.3, 0, -5.2, 90, 0]],
	"wardrobe": [[5.3, 0, 1.4, -90, 0], [-5.3, 0, 3.4, 90, 0]],
}


func _build(lot: Lot, rnd: RandomNumberGenerator) -> void:
	half = Vector2(6, 6)
	tall = STOREYS * STOREY + 0.8
	stairs = false
	mirror = 1.0
	family = LOOKS[rnd.randi() % LOOKS.size()]
	for s in STOREYS:
		if s == 0:
			_round("WWDPWW", "PWWWWP", "WWPDWW", "PWWWWP", s, 0.0)
		else:
			_round("WWPPWW", "PWWWWP", "WWPPWW", "PWWWWP", s, s * STOREY)
		_tiles("Floor_4x4", "floor", s * STOREY, s)
	_tiles("Roof_4x4", "roof", STOREYS * STOREY + 0.32, STOREYS)
	for side: Array in [[Vector3(-6, 0, 6), 0.0], [Vector3(6, 0, 6), 90.0], [Vector3(6, 0, -6), 180.0], [Vector3(-6, 0, -6), 270.0]]:
		var b := Basis(Vector3.UP, deg_to_rad(side[1]))
		for i in 6:
			_panel("Cornice_WhiteBrick_Center", "cornice", Transform3D(b, side[0] + b.x * (i * 2.0 + 1.0) + Vector3(0, STOREYS * STOREY, 0)), STOREYS)
	_things(lot, rnd, SPOTS_IN)
	_partitions(lot.counts.get("brick_wall", 0))
	_outside()


## The flats' walls, either side of the hall and across; the last few are what's
## left of the yard's.
func _partitions(n: int) -> void:
	var at := []
	for x: float in [-2.05, 0.05]:
		for z: float in [-4.9, -3.0, -1.0, 3.0, 4.9]:    # A way in at z 1.
			at.append([x, z, 90.0 if x < 0.0 else -90.0, 0.9 if absf(z) > 4.0 else 1.0])
	for x: float in [-4.95, -3.05, 1.1, 3.1, 4.95]:
		at.append([x, 0.0, 0.0, 0.9 if absf(x) > 4.0 else 1.0])
	for x: float in [-5.0, -3.0, 0.6]:
		at.append([x, -14.0, 180.0, 1.0])
	if n > at.size():
		push_error("There's room for %d of %d brick walls" % [at.size(), n])
	for a: Array in at.slice(0, n):
		things.append({"id": "brick_wall", "xform": _at(a[0], 0, a[1], a[2]), "on": -1, "storey": 0, "scale": Vector3(a[3], 1, 1)})
