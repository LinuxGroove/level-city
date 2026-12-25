class_name ChimneyPlan
extends FactoryPlan
## A chimney stack in its yard. Blow enough of the foot away and it falls over,
## towards the side that went.

const SIDES := 8
const FOOT := 4.0
const SPOTS_YARD := {
	"conveyor": [[-12, 0, -6, 0, 0], [-8.8, 0, -6, 0, 0], [8.8, 0, -6, 0, 0], [12, 0, -6, 0, 0], [-12, 0, 6.4, 0, 0], [12, 0, 6.4, 0, 0]],
	"control_screen": [[-7, 0, -3.4, 0, 0], [7, 0, -3.4, 0, 0], [0, 0, -7, 0, 0]],
	"glass_pipe": [[-14, 0, 3.8, 0, 0], [-10, 0, 3.4, 0, 0], [10, 0, 3.4, 0, 0], [14, 0, 3.8, 0, 0], [-6, 0, 4, 0, 0]],
	"machine_press": [[-9, 0, 0, 0, 0], [9, 0, 0, 0, 0], [-11.6, 0, 0.2, 0, 0]],
	"hopper": [[-14.6, 0, 0.6, 0, 0], [14.6, 0, 0.6, 0, 0]],
	"road_slab": [[-12, -0.36, -12, 0, 0], [12, -0.36, -12, 0, 0], [-7, -0.36, -13, 0, 0], [7, -0.36, -13, 0, 0]],
	"robot_arm": [[-6, 0, 0, 0, 0], [6, 0, 0, 0, 0]],
	"storage_tank": [[-12.4, 0, 10.6, 0, 0], [12.4, 0, 10.6, 0, 0]],
	"gantry_crane": [[0, 0, -12, 90, 0]],
	"packing_crate": [[-6.4, 0, 9, 0, 0], [-4.8, 0, 9, 4, 0], [4.4, 0, 9, 0, 0], [6, 0, 9, -4, 0], [7.6, 0, 9, 0, 0]],
	"giant_cog": [[-13.4, 0, -2.6, 0, 0], [13.4, 0, -2.6, 0, 0]],
	"floodlight": [[3.5, 0, 14.0, 90, 0]],
}


func _build(lot: Lot, rnd: RandomNumberGenerator) -> void:
	half = Vector2(2.8, 2.8)
	ground = Vector2(14, 11)
	tall = 27.0
	upstairs = tall
	stairs = false
	mirror = 1.0
	topples = true
	family = {}
	for i in SIDES:
		var a := 360.0 / SIDES * i
		var out := Basis(Vector3.UP, deg_to_rad(a)).z
		_mass("chimney", Vector3(2.16, FOOT, 0.7), out * 2.25, "Foot of the chimney", true, a, "MI_RedBrick")
	for i in 3:
		_mass("chimney", Vector3(1, 7.0, 1), Vector3(0, FOOT + 7.0 * i, 0))
		panels[-1].stack = [2.6 - 0.32 * i, 2.6 - 0.32 * (i + 1)]
	_mass("concrete", Vector3(1, 0.8, 1), Vector3(0, FOOT + 21.0, 0))
	panels[-1].stack = [1.95, 1.95]
	_things(lot, rnd, SPOTS_YARD)
	var at: Array[Vector2] = []
	for z: float in [-8, -4, 0, 4]:
		for x: float in [-14, -10, -6, 6, 10, 14]:
			at.append(Vector2(x, z))
	_lay(lot.counts.get("concrete_floor", 0), at)
	_outside()
