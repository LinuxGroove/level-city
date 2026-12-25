class_name HousePlan
extends RefCounted
## Where every panel of a rowhouse goes and what stands in which room, worked
## out from its lot, the same way every time. Plain data in the house's own
## space: x across the front, z towards the street, y up, in metres. House
## turns it into nodes.
##
## The house is 8 m wide, 12 m deep and two storeys, on the MegaKit's 2 m
## grid, under a slate roof. Half of them are mirrored.
##
##   street level                      upstairs
##   living room (-x) | hall (+x)      bedroom (-x) | bedroom (+x)
##   dining room, stairs               landing, stairs
##   kitchen (-x)     | washroom (+x)  bathroom (-x) | bedroom (+x)

const HALF_W := 4.0
const HALF_D := 6.0
const STOREY := 3.0
const ROOF_TOP := 9.0
const TREE := "dead_tree"

## What each wall is made of, one letter per 2 m from its left as you face it
## from outside: P plain, W window, D front door. A white house's windows are
## 4 m wide, a pair of Ws each.
const WALLS := {
	"front": ["WWPD", "WWWW"],
	"back": ["PWWP", "WWWW"],
	"side": ["PWWPPP", "PPPWWP"],
}
## The same for white houses, whose wide windows have to miss the room walls.
const WIDE_WALLS := {
	"front": ["WWPD", "WWWW"],
	"back": ["PWWP", "PWWP"],
	"side": ["PPWWPP", "PPWWPP"],
}
const FAMILIES := [
	{"plain": "Brick_Plain_3", "window": "Brick_Window_Trim", "door": "DoorFrame_MetalBrick"},
	{"plain": "WhiteBrick_Plain_3", "window": "WhiteBrick_Window", "door": "DoorFrame_Trim"},
	{"plain": "Brick_Plain_3", "window": "Brick_Window_Trim", "door": "DoorFrame_MetalBrick", "pale": true},
]

## Room walls: x, floor, z, yaw in degrees. The last two are left out of
## houses that have fewer.
const ROOM_WALLS := [
	[-1, 0, 2, 0], [1, 0, 2, 0], [-1, 0, -2, 0], [1, 0, -2, 0], [3, 0, -2, 0], [2, 0, 5, 90], [2, 0, 3, 90],
	[2, 0, -5, 90], [-3, 1, 2, 0], [3, 1, 2, 0], [1, 1, -2, 0], [3, 1, -2, 0], [0, 1, 5, 90], [0, 1, 3, 90],
	[-2, 1, -5, 90], [-2, 1, -3, 90], [3, 1, 4, 0], [3, 1, -4, 0],
]
## Doorways, and the doors hung in the first few of them.
const DOORWAYS := [
	[2, 0, -3, 90], [-3, 1, -2, 0], [-1, 1, 2, 0], [-1, 1, -2, 0], [3, 0, 2, 0], [-3, 0, -2, 0], [1, 1, 2, 0], [-3, 0, 2, 0],
]
## Everything else: x, height above its floor, z, yaw, floor, and what it
## stands on ("" for the floor). Each house takes as many from the front of a
## list as it has. Yaw 0 faces the street.
const SPOTS := {
	"kitchen_cabinet": [[-3.3, 0, -5.3, 0, 0], [-2.42, 0, -5.3, 0, 0], [-1.54, 0, -5.3, 0, 0], [-0.66, 0, -5.3, 0, 0],
		[-3.3, 0, 4.0, 90, 0], [0.22, 0, -5.3, 0, 0]],
	"fridge": [[1.3, 0, -5.45, 0, 0], [1.3, 0, -2.6, 180, 0]],
	"dining_table": [[-1.9, 0, 0.25, 0, 0]],
	"dining_chair": [[-2.6, 0, 1.15, 180, 0], [-1.3, 0, 1.15, 172, 0], [-2.7, 0, -0.75, 4, 0], [-1.2, 0, -0.7, -8, 0],
		[0.1, 0, 0.3, -80, 0], [-3.45, 0, 0.35, 96, 0], [1.1, 0, 5.2, 200, 0], [3.4, 0, 5.2, 215, 1]],
	"bookcase": [[-3.55, 0, 5.05, 90, 0], [3.55, 0, 2.95, -90, 1]],
	"nightstand": [[-1.2, 0, 5.55, 180, 1], [2.9, 0, -5.55, 0, 1], [0.45, 0, 4.4, 90, 1]],
	"bed": [[-2.4, 0, 4.7, 180, 1], [1.5, 0, -4.65, 0, 1]],
	"bathroom_mirror": [[-3.72, 1.15, -3.0, 90, 1], [3.72, 1.15, -4.9, -90, 0]],
	"toilet": [[-3.35, 0, -3.95, 90, 1], [3.3, 0, -4.9, -90, 0]],
	"bathtub": [[-2.95, 0, -5.3, 0, 1], [2.95, 0, -5.35, 0, 1]],
	"old_television": [[-3.3, 0.9, 4.0, 90, 0, "kitchen_cabinet:4"], [0.6, 0, 5.3, 150, 1]],
	"microwave": [[-3.3, 0.9, -5.42, 0, 0, "kitchen_cabinet:0"], [0.0, 0.73, 0.25, 10, 0, "dining_table:0"]],
	"toaster": [[-0.85, 0.9, -5.45, 0, 0, "kitchen_cabinet:3"], [-0.75, 0.9, -5.15, 12, 0, "kitchen_cabinet:3"]],
	"radio": [[-1.2, 0.91, 5.6, 180, 1, "nightstand:0"], [-0.9, 0, 5.4, 160, 0]],
	"table_lamp": [[2.9, 0.91, -5.6, 0, 1, "nightstand:1"], [1.4, 0, 5.4, 0, 0], [-3.4, 0, 2.6, 0, 1], [3.4, 0, 0.6, 0, 1]],
	"vase": [[-1.9, 0.73, 0.25, 0, 0, "dining_table:0"], [2.45, 0, 5.45, 0, 0], [-3.4, 0, 1.4, 0, 0], [-1.5, 0, -0.4, 0, 1]],
	"row_of_books": [[-3.55, 0.67, 5.05, 90, 0, "bookcase:0"], [-3.55, 0.99, 5.05, 90, 0, "bookcase:0"],
		[-3.55, 1.32, 5.05, 90, 0, "bookcase:0"], [-3.55, 1.65, 5.05, 90, 0, "bookcase:0"], [-3.55, 2.16, 5.05, 90, 0, "bookcase:0"]],
	"dinner_plate": [[-2.42, 0.9, -5.35, 0, 0, "kitchen_cabinet:1", 5], [-2.75, 0.73, 0.5, 0, 0, "dining_table:0"],
		[-1.05, 0.73, 0.5, 0, 0, "dining_table:0"], [-2.75, 0.73, 0.0, 0, 0, "dining_table:0"],
		[-1.05, 0.73, 0.0, 0, 0, "dining_table:0"], [-1.54, 0.9, -5.45, 0, 0, "kitchen_cabinet:2", 3]],
	"mug": [[-1.72, 0.9, -5.12, 30, 0, "kitchen_cabinet:2"], [-1.5, 0.9, -5.08, 80, 0, "kitchen_cabinet:2"],
		[-1.28, 0.9, -5.14, -30, 0, "kitchen_cabinet:2"], [-0.55, 0.9, -5.12, 10, 0, "kitchen_cabinet:3"],
		[-2.35, 0.73, 0.52, 60, 0, "dining_table:0"], [-1.45, 0.73, 0.02, 200, 0, "dining_table:0"],
		[-0.95, 0.91, 5.62, 0, 1, "nightstand:0"], [3.1, 0.91, -5.55, 0, 1, "nightstand:1"]],
	"wine_glass": [[-2.68, 0.9, -5.08, 0, 0, "kitchen_cabinet:1"], [-2.5, 0.9, -5.04, 0, 0, "kitchen_cabinet:1"],
		[-2.32, 0.9, -5.07, 0, 0, "kitchen_cabinet:1"], [-2.14, 0.9, -5.05, 0, 0, "kitchen_cabinet:1"],
		[-2.35, 0.73, -0.02, 0, 0, "dining_table:0"], [-1.45, 0.73, 0.52, 0, 0, "dining_table:0"],
		[-3.0, 0.9, -5.08, 0, 0, "kitchen_cabinet:0"]],
	"tree_stump": [[-2.6, 0, -9.0, 20, 0]],
	"dead_tree": [[2.9, 0, -10.6, 0, 0], [-3.6, 0, -13.2, 140, 0]],
	# The gardens, and the pavement by the road.
	"flower_pot": [[1.75, 0, 6.5, 0, 0], [-3.7, 0, 6.5, 40, 0], [0.6, 0, -6.6, 80, 0]],
	"dustbin": [[4.75, 0, 4.6, -90, 0], [4.75, 0, 3.9, -84, 0]],
	"garden_gnome": [[-4.6, 0, 7.6, 25, 0]],
	"letterbox": [[1.75, 0, 9.25, 0, 0]],
	"garden_fence": [[-5.0, 0, 8.8, 0, 0], [-3.05, 0, 8.8, 0, 0], [-1.1, 0, 8.8, 0, 0], [0.85, 0, 8.8, 0, 0], [5.0, 0, 8.8, 0, 0],
		[-1.95, 0, -14.6, 0, 0], [0.0, 0, -14.6, 0, 0], [1.95, 0, -14.6, 0, 0]],
	"garden_bench": [[-1.6, 0, 6.75, 0, 0]],
	"water_butt": [[-4.65, 0, -4.4, 0, 0]],
	"lamp_post": [[3.6, 0, 12.3, 90, 0]],
}
## How far apart things in a pile are.
const STEPS := {"dinner_plate": 0.022, "shopping_basket": 0.09}
const OUTSIDE := ["dead_tree", "tree_stump", "garden_boulder", "shop_window", "awning", "shop_sign",
	"flower_pot", "dustbin", "garden_gnome", "letterbox", "garden_fence", "garden_bench", "water_butt", "lamp_post",
	"traffic_cone", "cafe_chair", "fruit_crate", "cafe_table", "parasol", "shopping_trolley", "bottle_bank", "market_stall", "market_lamp"]

## {model, kind: wall|window|door|floor|roof|doorway|post|cornice, xform, support, width, tall, storey}
var panels: Array[Dictionary] = []
## {id, xform, on: the index of the thing it stands on, or -1, storey}
## It may also have mesh and mesh_scale (a kit model to show instead), scale,
## and outside: true for what you can see from the street.
var things: Array[Dictionary] = []
var half := Vector2(HALF_W, HALF_D)   ## Half its width and depth.
var tall := 9.0
var upstairs := STOREY                ## How high the first floor is.
var stairs := true
var mirror := 1.0
var family := {}


func _init(lot: Lot) -> void:
	var rnd := RandomNumberGenerator.new()
	rnd.seed = hash([City.SEED, lot.index])
	mirror = -1.0 if rnd.randf() < 0.5 else 1.0
	_build(lot, rnd)


func _build(lot: Lot, rnd: RandomNumberGenerator) -> void:
	family = FAMILIES[rnd.randi() % FAMILIES.size()]
	_shell()
	_doorways()
	_things(lot, rnd, SPOTS)


## How far from the middle there's anything of its, each way.
func reach() -> Vector2:
	return half


func floor_y(storey: int) -> float:
	return upstairs * storey


func _at(x: float, y: float, z: float, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw * mirror)), Vector3(x * mirror, y, z))


func _panel(model: String, kind: String, xform: Transform3D, storey: int, width := 2.0, high := 3.0) -> void:
	panels.append({"model": model, "kind": kind, "xform": xform, "storey": storey, "width": width, "tall": high,
		"support": storey == 0 and kind in ["wall", "window", "door"]})


func _shell() -> void:
	for storey in 2:
		# Each wall runs left to right as seen from outside.
		_wall("front", storey, Vector3(-HALF_W, 0, HALF_D), 0.0, 4)
		_wall("side", storey, Vector3(HALF_W, 0, HALF_D), 90.0, 6)
		_wall("back", storey, Vector3(HALF_W, 0, -HALF_D), 180.0, 4)
		_wall("side", storey, Vector3(-HALF_W, 0, -HALF_D), 270.0, 6)
	for storey in 3:
		for x: float in [-2.0, 2.0]:
			for z: float in [-4.0, 0.0, 4.0]:
				if storey == 1 and z == 0.0:
					continue
				_panel("Floor_4x4", "floor", _at(x, storey * STOREY, z, 0), storey, 4.0)
	# The landing, less the two tiles over the stairs.
	for x: float in [-3.0, -1.0, 1.0, 3.0]:
		for z: float in [1.0, -1.0]:
			if not (x > 0.0 and z < 0.0):
				_panel("Floor_2x2", "floor", _at(x, STOREY, z, 0), 1)
	for side: Array in [[Vector3(-HALF_W, 0, HALF_D), 0.0, 4], [Vector3(HALF_W, 0, HALF_D), 90.0, 6],
			[Vector3(HALF_W, 0, -HALF_D), 180.0, 4], [Vector3(-HALF_W, 0, -HALF_D), 270.0, 6]]:
		var b := Basis(Vector3.UP, deg_to_rad(side[1]))
		for i: int in side[2] - 1:
			var model := "Roof_Slate_Corner" if i == 0 else "Roof_Slate_Window_1" if i % 2 == 1 else "Roof_Slate_Center"
			_panel(model, "roof", Transform3D(b, side[0] + b.x * (i * 2.0 + 1.0) + Vector3(0, 2 * STOREY, 0)), 2)
	for z: float in [-2.0, 2.0]:
		_panel("Roof_4x4", "roof", Transform3D(Basis.IDENTITY, Vector3(0, ROOF_TOP + 0.2, z)), 2, 4.0)


func _wall(which: String, storey: int, corner: Vector3, yaw: float, slots: int) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	var wide: bool = family.window == "WhiteBrick_Window"
	var letters: String = (WIDE_WALLS if wide else WALLS)[which][storey]
	if (which == "front" and mirror < 0.0) or (yaw == 270.0) != (mirror < 0.0 and which == "side"):
		letters = letters.reverse()
	var i := 0
	while i < slots:
		var at := corner + b.x * (i * 2.0 + 1.0) + Vector3(0, storey * STOREY, 0)
		match letters[i]:
			"W" when wide:
				_panel(family.window, "window", Transform3D(b, at + b.x), storey, 4.0)
				i += 1
			"W":
				_panel(family.window, "window", Transform3D(b, at), storey)
			"D":
				_panel(family.door, "door", Transform3D(b, at), storey)
			_:
				_panel(family.plain, "wall", Transform3D(b, at), storey)
		i += 1


func _doorways() -> void:
	for d: Array in DOORWAYS:
		_panel("", "doorway", _at(d[0], d[1] * STOREY, d[2], d[3]), d[1])


## Puts a lot's things where `spots` has them, leaving out any it doesn't list.
## A save knows each by its place in `things`, so new kinds go on the end.
func _things(lot: Lot, rnd: RandomNumberGenerator, spots: Dictionary) -> void:
	var first := {}
	for id: String in _order(lot.counts):
		if not (spots.has(id) or id in ["room_wall", "interior_door"]):
			continue
		first[id] = things.size()
		var n: int = lot.counts[id]
		var before := things.size()
		if id == "room_wall" or id == "interior_door":
			for s: Array in (ROOM_WALLS if id == "room_wall" else DOORWAYS).slice(0, n):
				things.append({"id": id, "xform": _at(s[0], s[1] * STOREY, s[2], s[3]), "on": -1, "storey": s[1]})
		else:
			for s: Array in spots.get(id, []):
				var on := -1
				if s.size() > 5 and s[5] != "":
					var ref: PackedStringArray = str(s[5]).split(":")
					on = first[ref[0]] + int(ref[1])
				for k: int in (s[6] if s.size() > 6 else 1):
					if things.size() - before == n:
						break
					var wobble := rnd.randf_range(-6, 6) if on >= 0 and id != "row_of_books" else 0.0
					things.append({"id": id, "xform": _at(s[0], floor_y(s[4]) + s[1] + k * float(STEPS.get(id, 0.022)), s[2], s[3] + wobble),
						"on": things.size() - 1 if k > 0 else on, "storey": s[4],
						"outside": id in OUTSIDE})
		if things.size() - before != n:
			push_error("House %d has room for %d of %d %s" % [lot.index, things.size() - before, n, id])


## Things that other things stand on come first.
static func _order(counts: Dictionary) -> Array:
	var under := ["kitchen_cabinet", "dining_table", "nightstand", "bookcase"]
	return under.filter(func(k): return counts.has(k)) + counts.keys().filter(func(k): return k not in under)


## Which panels are holes you could walk or climb through once broken, and
## where the glass is, from data/panels.json.
static var _windows := {}


static func window_boxes(model: String) -> Dictionary:
	if _windows.is_empty():
		_windows = JSON.parse_string(FileAccess.get_file_as_string("res://data/panels.json"))
	return _windows.get(model, {})
