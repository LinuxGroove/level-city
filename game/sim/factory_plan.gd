class_name FactoryPlan
extends BigPlan
## One hall of The Works, on twelve steel posts: brick below, windows above,
## and a line of machines nobody switched off. The walls only keep the rain out.

const EAVES := 7.0
const LOOKS := [
	{"plain": "WornBrick_Plain_3", "plain_4": "WornBrick_Plain_4", "window": "Brick_Window_Trim"},
	{"plain": "Brick_Plain_3", "plain_4": "Brick_Plain_4", "window": "Brick_Window_Trim"},
]
const SPOTS_IN := {
	"conveyor": [[-4.6, 0, -3.4, 0, 0], [-1.5, 0, -3.4, 0, 0], [1.6, 0, -3.4, 0, 0], [4.7, 0, -3.4, 0, 0], [-6.0, 0, 3.3, 0, 0], [6.0, 0, 3.3, 0, 0]],
	"control_screen": [[-5.6, 0, -1.2, 180, 0], [5.4, 0, -1.2, 180, 0], [-3.4, 0, 6.8, 180, 0]],
	"glass_pipe": [[7.9, 0, -2.0, 0, 0], [7.9, 0, -0.4, 0, 0], [7.9, 0, 1.2, 0, 0], [-8.6, 0, 2.0, 0, 0], [8.7, 0, 5.2, 0, 0]],
	"machine_press": [[-7.4, 0, -5.7, 0, 0], [7.4, 0, -5.9, 0, 0], [-7.9, 0, -1.2, 90, 0]],
	"hopper": [[-4.2, 0, -6.2, 0, 0], [4.2, 0, -6.2, 0, 0]],
	"road_slab": [[-5.5, -0.36, 11.4, 90, 0], [5.5, -0.36, 11.4, 90, 0], [13.4, -0.36, -4, 0, 0], [-13.4, -0.36, -4, 0, 0]],
	"robot_arm": [[-1.5, 0, -1.5, 0, 0], [1.6, 0, -1.6, 0, 0]],
	"storage_tank": [[12.6, 0, -9.5, 90, 0], [-12.6, 0, -9.5, 90, 0]],
	"gantry_crane": [[0, 0, 2.7, 0, 0]],
	"packing_crate": [[4.0, 0, 6.6, 0, 0], [5.6, 0, 6.6, 5, 0], [7.1, 0, 6.7, 0, 0], [-5.4, 0, 6.6, 0, 0], [-7.0, 0, 6.6, -6, 0]],
	"giant_cog": [[-8.4, 0, 4.8, 0, 0], [8.2, 0, -3.7, 0, 0]],
	"floodlight": [[9.5, 0, 14.0, 90, 0]],
}


func _build(lot: Lot, rnd: RandomNumberGenerator) -> void:
	half = Vector2(10, 8)
	tall = 9.2
	upstairs = EAVES
	stairs = false
	mirror = 1.0
	family = LOOKS[rnd.randi() % LOOKS.size()]
	for z: float in [-6.9, 0.0, 6.9]:
		for x: float in [-9.1, -3.0, 3.0, 9.1]:
			_mass("metalDark", Vector3(0.42, EAVES, 0.42), Vector3(x, 0, z), "Steel post", true, 0.0, "metalMedium")
	_round("PPPP..PPPP", "PPPPPPPP", "PPPP..PPPP", "PPPPPPPP", 0, 0.0, 4.0)
	_round("WWWWWWWWWW", "WWWWWWWW", "WWWWWWWWWW", "WWWWWWWW", 1, 4.0)
	for p in panels:
		if p.kind != "mass":
			p.support = false
	for z: float in [-6.9, 0.0, 6.9]:
		_mass("metalDark", Vector3(19.4, 0.4, 0.3), Vector3(0, EAVES - 0.4, z))
	_mass("concrete", Vector3(20.3, 0.5, 16.3), Vector3(0, EAVES, 0))
	for x: float in [-6.0, 0.0, 6.0]:
		_mass("facade_shed", Vector3(3.0, 1.5, 14.0), Vector3(x, EAVES + 0.5, 0))
	_things(lot, rnd, SPOTS_IN)
	_slabs(lot.counts.get("concrete_floor", 0))
	_outside()


## The floor itself, slab by slab, and a couple more by the loading door.
func _slabs(n: int) -> void:
	var at: Array[Vector2] = []
	for z in 4:
		for x in 5:
			at.append(Vector2(-8 + 4 * x, -6 + 4 * z))
	at.append_array([Vector2(13.4, 2), Vector2(-13.4, 2)])
	_lay(n, at)


func _lay(n: int, at: Array[Vector2]) -> void:
	if n > at.size():
		push_error("There's room for %d of %d floors" % [at.size(), n])
	for p in at.slice(0, n):
		things.append({"id": "concrete_floor", "xform": _at(p.x, 0.02, p.y, 0), "on": -1, "storey": 0})
