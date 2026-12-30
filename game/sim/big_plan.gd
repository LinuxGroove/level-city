class_name BigPlan
extends HousePlan
## What the buildings past Market Row have in common: masses (plain boxes for
## columns, beams and whole upper storeys) beside the kit's panels, and grids
## of things worked out rather than listed.
##
## A mass is a panel with kind "mass", its size in `size`, its material in
## `model` and, if it can be broken, the material of its rubble in `skin`.

## How far from the middle its things reach, for opening it in time.
var ground := Vector2.ZERO
var topples := false         ## Falls over like a tree instead of straight down.


func reach() -> Vector2:
	return ground.max(half)


func _mass(mat: String, size: Vector3, at: Vector3, title := "", support := false, yaw := 0.0, skin := "MI_Concrete") -> void:
	panels.append({"model": mat, "kind": "mass", "xform": Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), at), "storey": 0 if at.y < 1.0 else 1,
		"width": size.x, "tall": size.y, "size": size, "support": support, "skin": skin, "title": title})


## A wall of kit panels, left to right from outside: one letter per 2 m, P
## plain, W window, D door and a dot for a gap. A wide window takes two Ws.
func _run(letters: String, corner: Vector3, yaw: float, storey: int, high := 3.0) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	var wide: bool = family.window == "WhiteBrick_Window"
	var i := 0
	while i < letters.length():
		var at := corner + b.x * (i * 2.0 + 1.0)
		match letters[i]:
			"W" when wide:
				_panel(family.window, "window", Transform3D(b, at + b.x), storey, 4.0)
				i += 1
			"W":
				_panel(family.window, "window", Transform3D(b, at), storey)
			"D":
				_panel(family.door, "door", Transform3D(b, at), storey)
			"P":
				_panel(family.plain if high < 3.5 else family.plain_4, "wall", Transform3D(b, at), storey, 2.0, high)
		i += 1


## The four walls of a storey at height `y`: front, right, back, left.
func _round(front: String, right: String, back: String, left: String, storey: int, y: float, high := 3.0) -> void:
	_run(front, Vector3(-half.x, y, half.y), 0.0, storey, high)
	_run(right, Vector3(half.x, y, half.y), 90.0, storey, high)
	_run(back, Vector3(half.x, y, -half.y), 180.0, storey, high)
	_run(left, Vector3(-half.x, y, -half.y), 270.0, storey, high)


## Square tiles over the whole of it.
func _tiles(model: String, kind: String, y: float, storey: int) -> void:
	for i in int(half.x / 2.0):
		for k in int(half.y / 2.0):
			_panel(model, kind, Transform3D(Basis.IDENTITY, Vector3(-half.x + 2.0 + 4.0 * i, y, -half.y + 2.0 + 4.0 * k)), storey, 4.0)


## Marks everything past the walls as seen from the street.
func _outside() -> void:
	for t in things:
		var p: Vector3 = t.xform.origin
		t.outside = absf(p.x) > half.x - 0.35 or absf(p.z) > half.y - 0.35
