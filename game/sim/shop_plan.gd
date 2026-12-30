class_name ShopPlan
extends HousePlan
## A corner shop on Market Row, in the same terms as HousePlan: 16 m wide and
## 12 m deep, with a 4 m street level and a storey nobody can get up to. Two
## sides are plain brick and hold it up. The other two are the shopfront:
## glass, awnings and signs that are worth breaking for themselves.
##
##   back    | stockroom              | store     |
##           |------ --------------------------|
##           | shop floor        | arcade         |
##   street  | glass   door   glass | glass   (+x: glass, then wall)

const GROUND := 4.0
const LOOKS := [
	{"plain": "Brick_Plain_4", "upper": "Brick_Plain_3", "window": "Brick_Window_Trim"},
	{"plain": "WhiteBrick_Plain_4", "upper": "WhiteBrick_Plain_3", "window": "WhiteBrick_Window"},
	{"plain": "Brick_Plain_4", "upper": "Brick_Plain_3", "window": "Brick_Window_Trim", "pale": true},
]
## Who had the place: their sign, its size, and their awning.
const NAMES := [
	{"sign": "Prop_Sign_Bakery", "scale": 0.48, "awning": "Prop_Awning_Bakery"},
	{"sign": "Prop_Sign_Deli", "scale": 0.6, "awning": "Prop_Awning"},
	{"sign": "Prop_Sign_Carmines", "scale": 0.47, "awning": "Prop_Awning_Carmines"},
	{"sign": "Prop_Sign_JadeGarden", "scale": 0.62, "awning": "Prop_Awning_Pub"},
	{"sign": "Prop_Sign_Mays", "scale": 0.82, "awning": "Prop_Awning"},
]
const SPOTS_IN := {
	"shop_window": [[-6, 0, 6, 0, 0], [2, 0, 6, 0, 0], [6, 0, 6, 0, 0], [8, 0, 4, 90, 0], [8, 0, 0, 90, 0]],
	"awning": [[2, 0, 6, 0, 0], [-6, 0, 6, 0, 0], [8, 0, 4, 90, 0]],
	"shop_sign": [[-2, 3.35, 6.06, 0, 0], [8.06, 3.35, 0, 90, 0]],
	"cash_register": [[-6.1, 0, 1.9, 0, 0], [-6.1, 0, 3.9, 0, 0]],
	"chest_freezer": [[-6.6, 0, -1.1, 0, 0], [6.4, 0, -5.0, 0, 0]],
	"bread_display": [[1.9, 0, 3.9, 0, 0], [-6.7, 0, 0.4, 90, 0]],
	"stocked_shelf": [[-3.2, 0, 1.3, 0, 0], [-1.3, 0, 1.3, 0, 0], [1.7, 0, -1.0, 0, 0], [3.4, 0, -4.9, 0, 0], [-6.6, 0, -4.9, 0, 0], [-4.6, 0, -4.9, 0, 0]],
	"shopping_basket": [[0.6, 0, 5.1, 0, 0, "", 3], [1.25, 0, 5.15, 12, 0, "", 3]],
	"arcade_machine": [[3.75, 0, -0.9, 90, 0], [3.75, 0, 0.5, 90, 0]],
	"pinball_table": [[5.6, 0, -0.95, 0, 0]],
	"vending_machine": [[7.1, 0, -1.2, -90, 0], [-1.6, 0, -5.1, 0, 0]],
	"claw_machine": [[6.7, 0, 3.6, 0, 0]],
	"garden_boulder": [[-3.4, 0, -8.6, 40, 0], [4.5, 0, -8.8, 190, 0]],
}
## The pavement in front: a cafe one side of the door, a greengrocer the other.
const SPOTS_OUT := {
	"traffic_cone": [[-0.9, 0, 12.4, 0, 0], [0.5, 0, 12.5, 30, 0]],
	"cafe_table": [[2.6, 0, 8.7, 0, 0], [6.4, 0, 8.7, 0, 0]],
	"cafe_chair": [[1.5, 0, 8.7, 90, 0], [3.7, 0, 8.8, -90, 0], [5.3, 0, 8.6, 84, 0], [7.5, 0, 8.7, -95, 0]],
	"parasol": [[2.6, 0, 10.6, 0, 0], [6.4, 0, 10.6, 0, 0]],
	"fruit_crate": [[-5.0, 0, 7.0, 0, 0], [-5.95, 0, 7.0, 4, 0], [-6.9, 0, 7.0, -3, 0]],
	"shopping_trolley": [[0.3, 0, 7.0, 80, 0]],
	"bottle_bank": [[9.0, 0, -4.4, 90, 0]],
	"market_stall": [[-5.4, 0, 10.4, 0, 0]],
	"market_lamp": [[-2.6, 0, 12.3, 90, 0]],
}

var trader := {}


func _init(lot: Lot) -> void:
	super(lot)


func _build(lot: Lot, rnd: RandomNumberGenerator) -> void:
	half = Vector2(8, 6)
	tall = 7.6
	upstairs = GROUND
	stairs = false
	# Shops stand in pairs, brick to brick, with their glass sides to the gaps.
	@warning_ignore("integer_division")
	mirror = (1.0 if (lot.number / 2) % 2 == 1 else -1.0) * (-1.0 if lot.number % 2 == 1 else 1.0)
	family = LOOKS[rnd.randi() % LOOKS.size()]
	trader = NAMES[rnd.randi() % NAMES.size()]
	_bricks()
	_things(lot, rnd, SPOTS_IN)
	_shopfront(lot.counts.get("shopfront_wall", 0))
	_things(lot, rnd, SPOTS_OUT)
	for t in things:
		match t.id:
			"shop_sign":
				t.mesh = trader.sign
				t.mesh_scale = float(trader.scale)
			"awning":
				t.mesh = trader.awning


func _bricks() -> void:
	# Street level: the back, one side and the door are what it stands on.
	for i in 8:
		_panel(family.plain, "wall", _at(7.0 - 2.0 * i, 0, -6, 180), 0, 2.0, GROUND)
	for i in 6:
		_panel(family.plain, "wall", _at(-8, 0, 5.0 - 2.0 * i, -90), 0, 2.0, GROUND)
	_panel("DoorFrame_Marble", "door", _at(-2, 0, 6, 0), 0, 4.0, GROUND)
	# Steel posts carry the floor above once the glass is out.
	for p: Vector2 in [Vector2(-7.7, 5.7), Vector2(-4, 5.65), Vector2(0, 5.65), Vector2(4, 5.65), Vector2(7.65, 5.65), Vector2(7.65, 2), Vector2(7.65, -2),
			Vector2(7.65, -5.7)]:
		_panel("", "post", _at(p.x, 0, p.y, 0), 0, 0.2, GROUND)
	for side: Array in [[Vector3(-8, 0, 6), 0.0, 8, "WWPWWPWW"], [Vector3(8, 0, 6), 90.0, 6, "PWWWWP"], [Vector3(8, 0, -6), 180.0, 8, "PPWWWWPP"],
			[Vector3(-8, 0, -6), 270.0, 6, "PWWPPP"]]:
		var b := Basis(Vector3.UP, deg_to_rad(side[1]))
		var wide: bool = family.window == "WhiteBrick_Window"
		var i := 0
		while i < side[2]:
			var at: Vector3 = side[0] + b.x * (i * 2.0 + 1.0) + Vector3(0, GROUND, 0)
			if side[3][i] == "P":
				_panel(family.upper, "wall", Transform3D(b, at), 1)
			elif wide:
				_panel(family.window, "window", Transform3D(b, at + b.x), 1, 4.0)
				i += 1
			else:
				_panel(family.window, "window", Transform3D(b, at), 1)
			i += 1
		for k: int in side[2]:
			_panel("Cornice_WhiteBrick_Center", "cornice", Transform3D(b, side[0] + b.x * (k * 2.0 + 1.0) + Vector3(0, GROUND + STOREY, 0)), 2)
	for x: float in [-6.0, -2.0, 2.0, 6.0]:
		for z: float in [-4.0, 0.0, 4.0]:
			_panel("Floor_4x4", "floor", _at(x, 0, z, 0), 0, 4.0)
			_panel("Floor_4x4", "floor", _at(x, GROUND, z, 0), 1, 4.0)
			_panel("Roof_4x4", "roof", _at(x, GROUND + STOREY + 0.32, z, 0), 2, 4.0)


## The fourteen panels of painted shopfront: two outside, the rest inside.
func _shopfront(n: int) -> void:
	var at := []
	for z: float in [-3.0, -5.0]:
		at.append([8, z, 90, 1.0, true])
	for i in 8:
		if i != 3:
			at.append([-7.8 + 1.95 * (i + 0.5), -1.9, 0, 0.975, false])
	for z: float in [-1.0, 1.0, 3.0]:
		at.append([2.95, z, 90, 1.0, false])
	for x: float in [1.0, 5.0]:    # Either side of the store, with a way in at the back.
		at.append([x, -2.95, 90, 0.9, false])
	if n > at.size():
		push_error("There's room for %d of %d shopfront walls" % [at.size(), n])
	for a: Array in at.slice(0, n):
		things.append({"id": "shopfront_wall", "xform": _at(a[0], 0, a[1], a[2]), "on": -1, "storey": 0, "scale": Vector3(a[3], 1, 1), "outside": a[4]})
