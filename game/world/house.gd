class_name House
extends Node3D
## One house in the world. From a distance it's a single mesh with a box
## round it. Open it (when the player gets close) and every panel and every
## thing inside becomes something you can hit; close it and only what's
## changed is kept, in its Lot.

## The dust has settled.
signal fell(house: House, result: Dictionary)

## The share of a panel's damage a wall that holds nothing up takes.
const LIGHT_PANEL := 0.4
const GLASS := {"id": "window_glass", "name": "Window glass", "material": "glass", "class": "any", "strength": 0, "integrity": 4,
	"value": 0, "district": 0, "building": false}
const ROOM_COLOURS := ["plaster", "plaster_blue", "plaster_green", "plaster_rose"]
## Shelves you can reach into, so what's on them can be hit: boxes as
## [size, middle].
const HOLLOW := {
	"bookcase": [[Vector3(1.24, 2.16, 0.05), Vector3(0, 1.08, -0.15)], [Vector3(0.06, 2.16, 0.36), Vector3(-0.59, 1.08, 0)],
		[Vector3(0.06, 2.16, 0.36), Vector3(0.59, 1.08, 0)], [Vector3(1.24, 0.13, 0.36), Vector3(0, 0.07, 0)],
		[Vector3(1.24, 0.05, 0.36), Vector3(0, 0.645, 0)], [Vector3(1.24, 0.05, 0.36), Vector3(0, 0.965, 0)],
		[Vector3(1.24, 0.05, 0.36), Vector3(0, 1.295, 0)], [Vector3(1.24, 0.05, 0.36), Vector3(0, 1.625, 0)],
		[Vector3(1.24, 0.06, 0.36), Vector3(0, 2.13, 0)]],
	"dining_table": [[Vector3(2.56, 0.12, 0.99), Vector3(0, 0.67, 0)], [Vector3(0.2, 0.62, 0.8), Vector3(-0.95, 0.31, 0)],
		[Vector3(0.2, 0.62, 0.8), Vector3(0.95, 0.31, 0)]],
	"dead_tree": [[Vector3(0.45, 4.2, 0.45), Vector3(0, 2.1, 0)]],
	"parasol": [[Vector3(0.16, 2.0, 0.16), Vector3(0, 1.0, 0)], [Vector3(1.8, 0.6, 2.1), Vector3(0, 2.15, 0)], [Vector3(1.5, 0.12, 1.7), Vector3(0, 0.55, 0)],
		[Vector3(0.9, 0.12, 1.0), Vector3(0, 0.06, 0)]],
	"entrance_arch": [[Vector3(0.9, 4.4, 1.0), Vector3(-1.55, 2.2, 0.3)], [Vector3(0.9, 4.4, 1.0), Vector3(1.55, 2.2, 0.3)], [Vector3(4.0, 1.2, 1.2), Vector3(0, 3.85, 0.3)]],
	"gantry_crane": [[Vector3(1.6, 5.3, 1.6), Vector3(0, 2.65, 1.6)], [Vector3(1.4, 1.2, 5.4), Vector3(0, 4.6, 0)]],
	"conveyor": [[Vector3(3.0, 0.6, 1.3), Vector3(0, 0.3, 0)]],
	"front_steps": [[Vector3(2.0, 0.1, 1.28), Vector3(0, 0.17, 0.6), 0.36]],
	"fire_escape": [[Vector3(4.8, 0.2, 1.95), Vector3(0, 0.05, 0.97)], [Vector3(4.8, 1.1, 0.1), Vector3(0, 0.55, 1.9)]],
	"market_stall": [[Vector3(1.76, 0.95, 0.89), Vector3(0, 0.48, 0)], [Vector3(1.76, 0.4, 0.89), Vector3(0, 2.3, 0)],
		[Vector3(0.1, 2.1, 0.8), Vector3(-0.82, 1.05, 0)], [Vector3(0.1, 2.1, 0.8), Vector3(0.82, 1.05, 0)]],
	"traffic_light": [[Vector3(0.3, 3.8, 0.3), Vector3(0, 1.9, -1.0)], [Vector3(0.4, 1.0, 1.9), Vector3(0, 3.3, 0.1)]],
}

## Fixed down, or part of the building: never picked up. Nor is anything longer
## than TOO_LONG.
const FIXED := ["room_wall", "interior_door", "toilet", "bathtub", "kitchen_cabinet", "bathroom_mirror", "dead_tree", "tree_stump",
	"awning", "shop_window", "shop_sign", "shopfront_wall", "letterbox", "bollard", "office_glazing", "core_wall", "brick_wall"]
## Walls inside, which break as brickwork: the skins of the pieces, or "" for
## the room's own colour.
const PARTITIONS := {"room_wall": "", "brick_wall": "MI_RedBrick", "core_wall": "MI_Concrete"}
const TOO_LONG := 1.4
## The stairs: where they start and how far they run along x, and where their
## middle is and how wide they are along z.
const STAIRS_FOOT := 3.05
const STAIRS_RUN := 2.95
const STAIRS_Z := -1.1
const STAIRS_WIDE := 1.0
## Panels that go when the building does, and not before.
## How far a break can shake something else loose, and how long that takes.
const SHAKES := 4.0
const SHAKES_AFTER := 0.14
const HELD_UP := ["floor", "roof", "post", "cornice", "mass"]

static var _far := {}
static var _card_mesh: QuadMesh

var lot: Lot
var structure: Structure
var debris: Debris
var is_open := false
var falling := false
var _far_mesh: MeshInstance3D
var _far_body: StaticBody3D
var _inside: Node3D
var _panels := {}          ## Panel index: its StaticBody3D.
var _things := {}          ## Thing index: its StaticBody3D.
var _on := {}              ## Thing index: the index of what it stands on, or -1.
var _hp := {}              ## "p3" or "t12": damage it can still take.
var _garden: Garden
var _card: MeshInstance3D  ## The letter somebody left.


static func make(p_lot: Lot, at: Transform3D, p_debris: Debris) -> House:
	var h := House.new()
	h.lot = p_lot
	h.structure = Structure.new(p_lot)
	h.transform = at
	h.debris = p_debris
	h.name = "House%d" % p_lot.number
	return h


func _ready() -> void:
	_far_mesh = MeshInstance3D.new()
	add_child(_far_mesh)
	_far_body = StaticBody3D.new()
	_far_body.collision_layer = Layers.WORLD
	_far_body.collision_mask = 0
	var plan := lot.get_plan()
	Kit.box_shape(_far_body, Vector3(plan.half.x * 2, plan.tall, plan.half.y * 2), Vector3(0, plan.tall / 2, 0))
	add_child(_far_body)
	_garden = Garden.make(lot)
	add_child(_garden)
	Game.warned.connect(_on_warned)
	Game.fell.connect(_on_fell)
	_show_far()


func open() -> void:
	if is_open or lot.down:
		return
	is_open = true
	_far_mesh.visible = false
	Batch.at.clear(self)
	_body_on(_far_body, false)
	_inside = Node3D.new()
	add_child(_inside)
	var plan := lot.get_plan()
	for i in plan.panels.size():
		if not lot.walls_gone.has(i):
			_add_panel(i)
	for i in plan.things.size():
		if not lot.gone.has(i) and not lot.out.has(i):
			_add_thing(i)
	if plan.stairs:
		_add_stairs()
	_add_light()


func close() -> void:
	if not is_open or falling:
		return
	is_open = false
	_inside.queue_free()
	_inside = null
	_panels.clear()
	_things.clear()
	_on.clear()
	_hp.clear()
	_show_far()


## Where to stand to be well clear of it, in the world.
func safe_spot() -> Vector3:
	return global_transform * Vector3(0, 0.1, maxf(12.5, lot.get_plan().half.y + 6.5))


func contains(point: Vector3, margin := 0.0) -> bool:
	var p := to_local(point)
	return absf(p.x) < lot.get_plan().half.x + margin and absf(p.z) < lot.plan.half.y + margin and p.y < lot.plan.tall + 2.0


## The catalogue row for something the player hit, or {}.
func row_of(body: Node) -> Dictionary:
	if body.has_meta("thing"):
		return Catalog.thing(lot.plan.things[body.get_meta("thing")].id)
	if body.has_meta("panel"):
		var i: int = body.get_meta("panel")
		if lot.plan.panels[i].kind == "window" and not lot.glass_gone.has(i):
			return GLASS
		return lot.building
	return {}


## What the tag calls it.
func name_of(body: Node) -> String:
	if body.has_meta("panel"):
		var p: Dictionary = lot.plan.panels[body.get_meta("panel")]
		if row_of(body) == GLASS:
			return GLASS.name
		if _held_up(p):
			return "Comes down with the building"
		if p.get("title", "") != "":
			return p.title
		return "Load-bearing wall" if p.support else "Outer wall" if p.kind != "doorway" else "Door frame"
	return row_of(body).get("name", "")


## The middle of a thing, in the world.
func middle_of(body: Node3D) -> Vector3:
	return body.global_transform * _middle(lot.plan.things[body.get_meta("thing")].id)


func can_hit(body: Node) -> bool:
	if body.has_meta("thing"):
		return not keeping(body.get_meta("thing"))
	return not _held_up(lot.plan.panels[body.get_meta("panel")])


## Whether somebody wants something off this thing before it's broken.
func keeping(i: int) -> bool:
	return lot.letter >= 0 and Letters.keepsake(lot.letter) != "" and i == lot.letter_on() \
			and Game.progress.state_of(lot.letter) not in ["pocket", "done"]


func letter_at(body: Node) -> int:
	return lot.letter if lot.letter >= 0 and body.has_meta("thing") and body.get_meta("thing") == lot.letter_on() else -1


## You've got the keepsake: the card comes off.
func take_letter() -> void:
	if _card:
		_card.queue_free()
		_card = null


static func _held_up(p: Dictionary) -> bool:
	return p.kind in HELD_UP and p.get("title", "") == ""


## How much of it is left, 0 to 1.
func health(body: Node) -> float:
	var full := _full_hp(body)
	return _hp.get(_key(body), full) / full


## Hits it. Returns true if that broke it.
func hit(body: Node, damage: float, from: Vector3, at: Vector3, shot := false) -> bool:
	if not _stands(body):
		return false
	var key := _key(body)
	var left: float = _hp.get(key, _full_hp(body)) - damage
	_hp[key] = left
	var row := row_of(body)
	Fx.at.play(Fx.sound_for(row.material), at, -2.0 if left <= 0.0 else -8.0)
	if left > 0.0:
		_shake(body)
		Fx.at.dust(at, 0.35)
		Fx.at.chips(at, row.material, 0.6)
		Fx.at.damage(at, damage)
		return false
	if body.has_meta("thing"):
		_break_thing(body.get_meta("thing"), from, shot)
	else:
		_break_panel(body.get_meta("panel"), from)
	return true


## Whether it's still in its place. One that broke this frame can still be found
## by a second pellet, or a blast.
func _stands(body: Node) -> bool:
	return _things.get(body.get_meta("thing")) == body if body.has_meta("thing") else _panels.get(body.get_meta("panel")) == body


func _key(body: Node) -> String:
	if body.has_meta("thing"):
		return "t%d" % body.get_meta("thing")
	return ("g%d" if row_of(body) == GLASS else "p%d") % body.get_meta("panel")


func _full_hp(body: Node) -> float:
	if body.has_meta("thing") or row_of(body) == GLASS:
		return row_of(body).integrity
	return structure.panel_integrity() * (1.0 if lot.plan.panels[body.get_meta("panel")].support else LIGHT_PANEL)


func _break_thing(i: int, from: Vector3, shot := false) -> void:
	var body: StaticBody3D = _things[i]
	_things.erase(i)
	body.queue_free()
	_shatter(i, body.global_transform, from, shot)
	_drop_all(i)


## Breaks something of this house's that isn't in its place: thrown, or in your hands.
func break_loose(i: int, x: Transform3D, from: Vector3) -> void:
	Fx.at.play(Fx.sound_for(Catalog.thing(lot.plan.things[i].id).material), x.origin, -2.0)
	_shatter(i, x, from, false)


## Whether a thing could be picked up by somebody strong enough.
func loose(i: int) -> bool:
	var id: String = lot.plan.things[i].id
	var size := _size(id)
	return id not in FIXED and not keeping(i) and maxf(size.x, maxf(size.y, size.z)) <= TOO_LONG


## Takes a thing out of its place, to be carried.
func lift(i: int) -> void:
	_things[i].queue_free()
	_things.erase(i)
	_hp.erase("t%d" % i)
	lot.out[i] = true
	_drop_all(i)


## Puts a carried thing down. When the house is next opened it's back where it
## started: only what's broken is remembered.
func set_down(i: int, at: Transform3D, on := -1) -> void:
	lot.out.erase(i)
	if is_open and not falling:
		_add_thing(i)
		_things[i].global_transform = at
		_on[i] = on


func _drop_all(from: int) -> void:
	for k: int in _things.keys():
		if _things.has(k) and _on.get(k, -1) == from:
			_drop(k)


func _shatter(i: int, x: Transform3D, from: Vector3, shot: bool) -> void:
	var t: Dictionary = lot.plan.things[i]
	var mid := x * _middle(t.id)
	if PARTITIONS.has(t.id):
		var skin := Mats.of(PARTITIONS[t.id] if PARTITIONS[t.id] != "" else _wall_colour(t.storey))
		var by := Transform3D(Basis.from_scale(Vector3(1, _size(t.id).y / 3.0, 0.5 if t.id == "room_wall" else 1.0)), Vector3(0, 0, 0.05))
		debris.burst(Kit.pieces("panel"), x * by, from, 2.2, {"OUT": skin, "IN": skin})
		Fx.at.dust(mid, 1.6, Color("d8cdb8"))
	else:
		debris.burst(Kit.pieces(t.id), x, from, 2.6)
		Fx.at.dust(mid, clampf(_size(t.id).length() * 0.45, 0.25, 1.2))
	var r := Game.session.break_thing(lot, i, shot)
	Fx.at.money(mid, r.paid, r.clean, r.chain)
	Fx.at.chips(mid, Catalog.thing(t.id).material, 1.0)
	if r.clean:
		Fx.at.chips(mid, "cheer", 0.5)
	Fx.at.play("money", mid, -12.0, 0.9 + 0.35 * (r.chain - 1.0))
	if r.get("again", false):
		create_tween().tween_callback(_aftershock.bind(mid)).set_delay(SHAKES_AFTER)


## One break shakes another loose: the nearest thing you could have broken.
func _aftershock(from: Vector3) -> void:
	if not is_open or falling:
		return
	var best := -1
	var how := SHAKES
	for i: int in _things:
		var far := middle_of(_things[i]).distance_to(from)
		if far < how and not keeping(i) and Game.progress.owned_tool_for(Catalog.thing(lot.plan.things[i].id)) != "":
			how = far
			best = i
	if best >= 0:
		Fx.at.dust(middle_of(_things[best]), 0.8)
		Fx.at.play(Fx.sound_for(Catalog.thing(lot.plan.things[best].id).material), middle_of(_things[best]), -3.0, 0.8)
		_break_thing(best, from)


## What stood on something that broke falls to the floor, and breaks if you
## could have broken it.
func _drop(i: int) -> void:
	var body: StaticBody3D = _things[i]
	var to := _floor_under(body.position.y)
	var fall: float = maxf(0.05, body.position.y - to)
	_on[i] = -1
	var t := body.create_tween()
	t.tween_property(body, "position:y", to, sqrt(2.0 * fall / 9.8)).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(func():
		if not _things.has(i):
			return
		var row := Catalog.thing(lot.plan.things[i].id)
		Fx.at.play(Fx.sound_for(row.material), body.global_position, -6.0)
		if not keeping(i) and Game.progress.owned_tool_for(row) != "" and row.integrity <= 60.0 * maxf(fall, 0.4):
			_break_thing(i, body.global_position + Vector3.UP)
		else:
			_drop_all(i))


func _floor_under(y: float) -> float:
	return lot.plan.upstairs if y > lot.plan.upstairs - 0.1 else 0.0


func _break_panel(i: int, from: Vector3) -> void:
	var p: Dictionary = lot.plan.panels[i]
	var body: StaticBody3D = _panels[i]
	var mid := body.global_transform * Vector3(0, p.tall / 2.0, -0.1)
	if p.kind == "window" and not lot.glass_gone.has(i):
		Game.session.break_glass(lot, i)
		body.queue_free()
		_panels.erase(i)
		_add_panel(i)
		debris.burst(Kit.pieces("wine_glass") + Kit.pieces("wine_glass"), body.global_transform * Transform3D(Basis.from_scale(Vector3.ONE * 3.0), Vector3(0, 1.2, -0.1)), from, 2.0)
		Fx.at.play("glass", mid, 0.0)
		return
	_panels.erase(i)
	body.queue_free()
	_scatter(p, body.global_transform, from, 2.4)
	Fx.at.dust(mid, 1.9, Color("c9b09a"))
	Fx.at.chips(mid, "brick", 1.6)
	Fx.at.play("brick", mid, 2.0, 0.8)
	Game.session.break_panel(lot, i)


## Takes a wall out whole, glass and all.
func take_out(i: int) -> void:
	if lot.plan.panels[i].kind == "window" and not lot.glass_gone.has(i):
		_break_panel(i, global_position)
	_break_panel(i, global_position)


func _scatter(p: Dictionary, x: Transform3D, from: Vector3, push: float, share := 1.0) -> void:
	if p.kind in ["doorway", "post", "cornice"]:
		return
	if p.kind == "mass":
		var skin := Mats.of(p.skin)
		var size: Vector3 = p.size.min(Vector3(9, 9, 9))
		debris.burst(Kit.pieces("panel"), x * Transform3D(Basis.from_scale(Vector3(size.x / 2.0, size.y / 3.0, maxf(1.0, size.z / 0.8))), Vector3.ZERO), from, push,
			{"OUT": skin, "IN": skin}, share)
		return
	if p.tall > 3.0 or p.kind == "door" and p.width > 2.0:
		x = x * Transform3D(Basis.from_scale(Vector3(p.width / 2.0, p.tall / 3.0, 1)), Vector3.ZERO)
	var pieces := "panel"
	if p.kind == "window":
		pieces = "panel_window_wide" if p.width > 2.0 else "panel_window"
	elif p.kind == "door":
		pieces = "panel_door"
	var out := "MI_WhiteBrick" if p.model.begins_with("White") or p.model in ["DoorFrame_Trim", "DoorFrame_Marble"] else "MI_WornBrick" if p.model.begins_with("Worn") else "MI_RedBrick_Pale" if lot.plan.family.has("pale") else "MI_RedBrick"
	debris.burst(Kit.pieces(pieces), x, from, push, {"OUT": Mats.of(out), "IN": Mats.of("MI_InteriorWall")}, share)


# --- Coming down -------------------------------------------------------------

## The countdown is the Session's. This is what it looks like.
func _on_warned(which: Lot, seconds: float) -> void:
	if which != lot or not is_inside_tree():
		return
	falling = true
	Fx.at.play("wood", global_position + Vector3.UP * 3, 4.0, 0.5)
	var t := create_tween()
	for i in 5:
		t.tween_interval(seconds / 5.0)
		t.tween_callback(func():
			Fx.at.play("wood", global_position + Vector3(randf_range(-3, 3), 4, randf_range(-4, 4)), 2.0, 0.55)
			Fx.at.dust(global_transform * Vector3(randf_range(-3, 3), 2.9, randf_range(-5, 5)), 1.5)
			if not lot.down:
				_shake(_inside))


## Straight down, now.
func _on_fell(which: Lot, result: Dictionary) -> void:
	if which != lot or not is_inside_tree():
		return
	if not is_open:    # Too far off to have an inside: it's just not there any more.
		falling = false
		_show_far()
		fell.emit(self, result)
		return
	falling = true
	var lean := structure.lean()
	# Street level goes first.
	for i: int in _panels:
		var p: Dictionary = lot.plan.panels[i]
		if p.support:
			_scatter(p, _panels[i].global_transform, global_position + Vector3.UP * 2.0, 3.5, 0.45)
			_panels[i].visible = false
		elif p.kind == "post":
			_panels[i].visible = false
	for b: Node in _inside.get_children():
		if b is CollisionObject3D:
			_body_on(b, false)
	var outside := 0
	for i: int in _things:
		var t: Dictionary = lot.plan.things[i]
		if t.storey == 0:
			_things[i].visible = false
			if t.get("outside", false) and not PARTITIONS.has(t.id) and outside < 8:
				outside += 1
				debris.burst(Kit.pieces(t.id), _things[i].global_transform, global_position, 2.0, {}, 0.4)
	for k in 5:
		Fx.at.dust(global_transform * Vector3(randf_range(-1, 1) * lot.plan.half.x, 1.0, randf_range(-1, 1) * lot.plan.half.y), 5.0, Color("cdbda8"))
	Fx.at.play("collapse", global_position, 8.0, 0.6)
	var plan := lot.plan
	var topples: bool = plan is BigPlan and (plan as BigPlan).topples
	if topples and lean == Vector3.ZERO:
		lean = Vector3.FORWARD
	# A tall one goes further down and takes longer over it.
	var sink := 0.0 if topples else plan.tall if plan.tall > 11.0 else 2.4 + plan.upstairs
	var time := 3.2 if topples else 1.35 * sqrt(maxf(sink, 5.4) / 5.4)
	var axis := Vector3.UP.cross(lean)
	var t := create_tween()
	t.set_parallel()
	t.tween_property(_inside, "position:y", -sink, time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	for k in int(time / 0.35):    # Dust all the way down.
		t.tween_callback(func():
			Fx.at.dust(global_transform * Vector3(randf_range(-1, 1) * plan.half.x, randf_range(0.5, 4.0), randf_range(-1, 1) * plan.half.y), 7.0 + sink * 0.08, Color("cdbda8"))
			Fx.at.play("collapse", global_position, 6.0, randf_range(0.45, 0.65))).set_delay(0.35 * k)
	if topples:
		var over := func(a: float): _inside.basis = Basis(axis.normalized(), a)
		t.tween_method(over, 0.0, PI / 2.0 - 0.06, time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	elif axis.length() > 0.1:
		var tilt := func(a: float): _inside.basis = Basis(axis.normalized(), a)
		t.tween_method(tilt, 0.0, 0.24 if plan.tall < 20.0 else 0.09, time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.chain().tween_callback(func():
		var n := 0
		for i: int in _panels:
			var p: Dictionary = lot.plan.panels[i]
			if _panels[i].visible and p.kind in ["wall", "window", "mass"] and n < 26:
				n += 1
				var x: Transform3D = _panels[i].global_transform
				x.origin.y = maxf(x.origin.y, global_position.y + 0.3)    # Never under the road.
				_scatter(p, x, global_position + Vector3(0, 0.5, 0), 4.5, 0.6)
		for k in 7:
			Fx.at.dust(global_transform * Vector3(randf_range(-5, 5), randf_range(0.5, 3.0), randf_range(-7, 7)), 7.0, Color("cdbda8"))
		for k in 4:
			Fx.at.play("collapse", global_position + Vector3(randf_range(-4, 4), 1, randf_range(-5, 5)), 8.0, 0.55 + 0.1 * k)
		_inside.queue_free()
		_inside = null
		_panels.clear()
		_things.clear()
		_on.clear()
		is_open = false
		falling = false
		_show_far()
		fell.emit(self, result))


## It went while you were away: there's just nothing there.
func gone() -> void:
	if falling or is_open:
		return
	_show_far()


# --- Building it -------------------------------------------------------------

func _show_far() -> void:
	Batch.at.clear(self)
	_far_mesh.visible = false
	_body_on(_far_body, not lot.down)
	_garden.refresh()
	if lot.down:
		return
	var plan := lot.get_plan()
	# What stands outside or hangs on the front.
	for i in plan.things.size():
		var t: Dictionary = plan.things[i]
		if t.get("outside", false) and not lot.gone.has(i):
			_batch(_model(t), t.xform * _model_at(t))
	var key := "%s|%s|%s" % [lot.building.id, plan.family, plan.mirror]
	var worn := not (lot.walls_gone.is_empty() and lot.glass_gone.is_empty())
	if worn or not _far.has(key):
		var parts := []
		for i in plan.panels.size():
			var p: Dictionary = plan.panels[i]
			if lot.walls_gone.has(i) or p.kind == "doorway":
				continue
			if p.kind == "post":
				parts.append([_post_mesh(p), p.xform * Transform3D(Basis.IDENTITY, Vector3(0, p.tall / 2.0, 0))])
				continue
			if p.kind == "mass":
				parts.append([_mass_mesh(p), p.xform])
				continue
			var m := Kit.open_window(p.model) if lot.glass_gone.has(i) else Kit.city(p.model)
			parts.append([m, p.xform])
		var mesh := _tinted(Kit.merged(parts), plan)
		if worn:
			_far_mesh.mesh = mesh
			_far_mesh.visible = true
			return
		_far[key] = mesh
	# A whole house looks like every other of its kind, so they're drawn
	# together. A street has too few shops of a kind for that to pay: apart, the
	# ones out of sight are left out.
	if lot.district() == 0:
		_batch(_far[key], Transform3D.IDENTITY)
	else:
		_far_mesh.mesh = _far[key]
		_far_mesh.visible = true


func _batch(mesh: Mesh, x: Transform3D) -> void:
	Batch.at.put(self, Street.block(lot.district(), lot.number), mesh, [global_transform * x] as Array[Transform3D])


static func _tinted(mesh: ArrayMesh, plan: HousePlan) -> ArrayMesh:
	if plan.family.has("pale"):
		for i in mesh.get_surface_count():
			if mesh.surface_get_material(i) == Mats.of("MI_RedBrick"):
				mesh.surface_set_material(i, Mats.of("MI_RedBrick_Pale"))
	return mesh


func _body(x: Transform3D, layer: int) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	b.transform = x
	b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return b


func _show(parent: Node3D, mesh: Mesh, at := Transform3D.IDENTITY) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = at
	parent.add_child(mi)
	return mi


func _add_panel(i: int) -> void:
	var p: Dictionary = lot.plan.panels[i]
	var b := _body(p.xform, Layers.STRUCTURE)
	b.set_meta("panel", i)
	b.set_meta("house", self)
	_panels[i] = b
	match p.kind:
		"window":
			var w := HousePlan.window_boxes(p.model)
			var mi := _show(b, Kit.open_window(p.model))
			_pale(mi)
			if not lot.glass_gone.has(i):
				_show(b, Kit.pane(p.model))
				Kit.box_shape(b, Vector3(p.width, 3, 0.2), Vector3(0, 1.5, -0.1))
			else:
				for q: Array in w.boxes:
					Kit.box_shape(b, Vector3(q[2] - q[0], q[3] - q[1], 0.2), Vector3((q[0] + q[2]) / 2, (q[1] + q[3]) / 2, -0.1))
		"door":
			_pale(_show(b, Kit.city(p.model)))
			var way := 0.58 if p.width < 3.0 else 1.0
			var side: float = p.width / 2.0 - way
			for s: float in [-1.0, 1.0]:
				Kit.box_shape(b, Vector3(side, p.tall, 0.2), Vector3(s * (way + side / 2.0), p.tall / 2.0, -0.1))
			Kit.box_shape(b, Vector3(way * 2.0, p.tall - 2.2, 0.2), Vector3(0, (p.tall + 2.2) / 2.0, -0.1))
		"doorway":
			var ends := _ends(p.xform)
			for s: float in [-1.0, 1.0]:
				var out := ends.y if s > 0.0 else -ends.x
				_show(b, Kit.box_mesh(Vector3(out - 0.58, 3, 0.1), _wall_colour(p.storey)), Transform3D(Basis.IDENTITY, Vector3(s * (out + 0.58) / 2, 1.5, 0)))
				_show(b, Kit.box_mesh(Vector3(0.08, 2.28, 0.15), "skirting"), Transform3D(Basis.IDENTITY, Vector3(s * 0.57, 1.14, 0)))
				Kit.box_shape(b, Vector3(0.45, 3, 0.12), Vector3(s * 0.775, 1.5, 0))
			_show(b, Kit.box_mesh(Vector3(1.16, 0.72, 0.1), _wall_colour(p.storey)), Transform3D(Basis.IDENTITY, Vector3(0, 2.64, 0)))
			_show(b, Kit.box_mesh(Vector3(1.22, 0.08, 0.15), "skirting"), Transform3D(Basis.IDENTITY, Vector3(0, 2.27, 0)))
			Kit.box_shape(b, Vector3(1.16, 0.75, 0.12), Vector3(0, 2.62, 0))
		"floor":
			b.collision_layer = Layers.WORLD | Layers.STRUCTURE
			_show(b, Kit.city(p.model))
			Kit.box_shape(b, Vector3(p.width, 0.1, p.width), Vector3(0, -0.05, 0))
		"roof":
			_pale(_show(b, Kit.city(p.model)))
			if p.model == "Roof_4x4":
				Kit.box_shape(b, Vector3(4, 0.1, 4), Vector3(0, -0.25, 0))
			else:
				Kit.box_shape(b, Vector3(2, 0.1, 3.6), Vector3(0, 1.5, -1.0), Basis(Vector3.RIGHT, -atan2(3.0, 2.0)))
		"post":
			_show(b, _post_mesh(p), Transform3D(Basis.IDENTITY, Vector3(0, p.tall / 2.0, 0)))
			Kit.box_shape(b, Vector3(p.width, p.tall, p.width), Vector3(0, p.tall / 2.0, 0))
		"cornice":
			_show(b, Kit.city(p.model))
		"mass":
			_show(b, _mass_mesh(p))
			var size: Vector3 = p.size
			if p.has("stack"):
				size = Vector3(p.stack[0] * 1.8, size.y, p.stack[0] * 1.8)
			Kit.box_shape(b, size, Vector3(0, size.y / 2.0, 0))
		_:
			_pale(_show(b, Kit.city(p.model)))
			Kit.box_shape(b, Vector3(p.width, p.tall, 0.2), Vector3(0, p.tall / 2.0, -0.1))
	_inside.add_child(b)


static func _mass_mesh(p: Dictionary) -> Mesh:
	return Kit.mass(p.size, p.model, p.get("stack", []))


static func _post_mesh(p: Dictionary) -> Mesh:
	return Kit.box_mesh(Vector3(p.width, p.tall, p.width), "metalDark")


func _pale(mi: MeshInstance3D) -> void:
	if lot.plan.family.has("pale"):
		for s in mi.mesh.get_surface_count():
			if mi.mesh.surface_get_material(s) == Mats.of("MI_RedBrick"):
				mi.set_surface_override_material(s, Mats.of("MI_RedBrick_Pale"))


func _wall_colour(storey: int) -> String:
	return ROOM_COLOURS[(lot.index + storey) % ROOM_COLOURS.size()]


## Where a room wall's two ends are along it: short of 1 m where it meets an
## outer wall, so it doesn't come out the other side.
static func _ends(x: Transform3D) -> Vector2:
	var out := Vector2(-1, 1)
	for s: float in [-1.0, 1.0]:
		var p := x * Vector3(s, 0, 0)
		if absf(p.x) > HousePlan.HALF_W - 0.05 or absf(p.z) > HousePlan.HALF_D - 0.05:
			out[0 if s < 0.0 else 1] = s * 0.81
	return out


func _add_thing(i: int) -> void:
	var t: Dictionary = lot.plan.things[i]
	var x: Transform3D = t.xform
	_on[i] = t.on
	if t.on >= 0 and (lot.gone.has(t.on) or lot.out.has(t.on)):
		x.origin.y = lot.plan.floor_y(t.storey)
		_on[i] = -1
	var b := _body(x, Layers.THINGS)
	b.set_meta("thing", i)
	b.set_meta("house", self)
	_things[i] = b
	if t.id == "room_wall":
		var ends := _ends(x)
		var wide := ends.y - ends.x
		var mid := (ends.x + ends.y) / 2
		_show(b, Kit.box_mesh(Vector3(wide, 3, 0.1), _wall_colour(t.storey)), Transform3D(Basis.IDENTITY, Vector3(mid, 1.5, 0)))
		_show(b, Kit.box_mesh(Vector3(wide, 0.12, 0.13), "skirting"), Transform3D(Basis.IDENTITY, Vector3(mid, 0.06, 0)))
		Kit.box_shape(b, Vector3(2, 3, 0.1), Vector3(0, 1.5, 0))
	else:
		_show(b, _model(t), _model_at(t))
		if HOLLOW.has(t.id):
			for q: Array in HOLLOW[t.id]:
				var by: Vector3 = t.get("scale", Vector3.ONE)
				Kit.box_shape(b, q[0] * by, q[1] * by, Basis(Vector3.RIGHT, q[2] if q.size() > 2 else 0.0))
		else:
			var by: Vector3 = t.get("scale", Vector3.ONE)
			Kit.box_shape(b, _size(t.id).max(Vector3.ONE * 0.05) * by, _middle(t.id) * by)
	if lot.letter >= 0 and Game.progress.state_of(lot.letter) not in ["pocket", "done"] and i == lot.letter_on():
		_card = _letter_card(t)
		b.add_child(_card)
	_inside.add_child(b)


## A card stood on top of the thing it's about, turned to whoever's looking.
static func _letter_card(t: Dictionary) -> MeshInstance3D:
	if _card_mesh == null:
		var img := Image.create(40, 28, false, Image.FORMAT_RGB8)
		img.fill(Color("fff6dc"))
		img.fill_rect(Rect2i(0, 0, 40, 3), Color("ffc42e"))
		for row: Array in [[8, 30], [13, 26], [18, 31], [23, 16]]:
			img.fill_rect(Rect2i(5, row[0], row[1], 2), Color("54607c"))
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = ImageTexture.create_from_image(img)
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_card_mesh = QuadMesh.new()
		_card_mesh.size = Vector2(0.2, 0.14)
		_card_mesh.material = mat
	var m := MeshInstance3D.new()
	m.mesh = _card_mesh
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Never higher than you'd notice, or up in a ceiling.
	var top := _middle(t.id).y + _size(t.id).y / 2.0 + 0.1
	m.position = Vector3(_middle(t.id).x, minf(top, 1.65), _middle(t.id).z)
	if top > 1.65:
		m.position.z += _size(t.id).z / 2.0 + 0.12
	return m


## A thing's model, and how it sits: a shop's sign is its own, in the same size.
static func _model(t: Dictionary) -> Mesh:
	return Kit.city(t.mesh) if t.has("mesh") else Kit.thing(t.id)


static func _model_at(t: Dictionary) -> Transform3D:
	return Transform3D(Basis.from_scale(t.get("scale", Vector3.ONE) * float(t.get("mesh_scale", 1.0))), Vector3.ZERO)


## Daylight indoors: a reflection probe keeps the sky off the walls, and soft
## lamps stand in for what comes through the windows.
func _add_light() -> void:
	var probe := ReflectionProbe.new()
	var plan := lot.plan
	probe.size = Vector3(plan.half.x * 2, plan.tall, plan.half.y * 2)
	probe.position = Vector3(0, plan.tall / 2 - 0.05, 0)
	probe.origin_offset = Vector3(0, 1.85 - plan.tall / 2, 1.0)
	probe.interior = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color("d8c8ae")
	probe.ambient_color_energy = 0.5
	probe.intensity = 0.6
	_inside.add_child(probe)
	var lamps: Array[Vector3] = []
	if plan is BigPlan:
		var high := minf(plan.upstairs - 0.8, 6.0)
		for x: float in [-0.5, 0.5]:
			for z: float in [-0.5, 0.5]:
				lamps.append(Vector3(x * plan.half.x, high, z * plan.half.y))
	for x: float in [] if plan is BigPlan else ([0.0] if plan.stairs else [-4.6, 0.8, 5.4]):
		for z: float in ([-4.0, 0.0, 4.0] if plan.stairs else [-3.9, 2.4]):
			lamps.append(Vector3(x * plan.mirror, 2.3 if plan.stairs else 3.0, z))
			if plan.stairs:
				lamps.append(Vector3(x, plan.upstairs + 2.3, z))
	for at: Vector3 in lamps:
		var o := OmniLight3D.new()
		o.position = at
		o.omni_range = 5.5 if plan.stairs else 6.5 if not plan is BigPlan else maxf(8.0, plan.half.x * 1.3)
		o.light_energy = 0.55
		o.light_color = Color("ffe9c8")
		o.light_specular = 0.0
		_inside.add_child(o)


## A flight up the middle room to the landing, standing clear of the walls:
## room to turn at the foot, and a hand's breadth down the side.
func _add_stairs() -> void:
	var b := _body(Transform3D.IDENTITY, Layers.WORLD)
	var m := lot.plan.mirror
	const STEPS := 16
	const TREAD := STAIRS_RUN / STEPS
	const RISE := HousePlan.STOREY / STEPS
	const TOP := STAIRS_FOOT - STAIRS_RUN
	for i in STEPS:
		var h := RISE * (i + 1)
		var x := STAIRS_FOOT - TREAD * (i + 0.5)
		_show(b, Kit.box_mesh(Vector3(TREAD + 0.03, 0.05, STAIRS_WIDE), "wood"), Transform3D(Basis.IDENTITY, Vector3(x * m, h - 0.025, STAIRS_Z)))
		_show(b, Kit.box_mesh(Vector3(0.03, RISE, STAIRS_WIDE - 0.06), "skirting"), Transform3D(Basis.IDENTITY, Vector3((x + TREAD / 2) * m, h - RISE / 2, STAIRS_Z)))
	var length := Vector2(STAIRS_RUN, HousePlan.STOREY).length()
	var slope := Basis(Vector3.FORWARD, atan2(HousePlan.STOREY, STAIRS_RUN) * m)
	var middle := (STAIRS_FOOT + TOP) / 2.0 * m
	for s: float in [-1.0, 1.0]:
		_show(b, Kit.box_mesh(Vector3(length, 0.3, 0.05), "woodDark"), Transform3D(slope, Vector3(middle, 1.4, STAIRS_Z + s * (STAIRS_WIDE / 2 - 0.01))))
	Kit.box_shape(b, Vector3(length + 0.1, 0.1, STAIRS_WIDE), Vector3(middle, 1.46, STAIRS_Z), slope)
	_inside.add_child(b)


static func _size(id: String) -> Vector3:
	return Vector3(2, 3, 0.1) if id == "room_wall" else Kit.thing(id).get_aabb().size


static func _middle(id: String) -> Vector3:
	return Vector3(0, 1.5, 0) if id == "room_wall" else Kit.thing(id).get_aabb().get_center()


static func _body_on(b: CollisionObject3D, on: bool) -> void:
	for c in b.get_children():
		if c is CollisionShape3D:
			c.set_deferred("disabled", not on)


## A knock you can see.
func _shake(what: Node3D) -> void:
	if what == null or what.has_meta("shaking"):
		return
	what.set_meta("shaking", true)
	var home := what.position
	var t := what.create_tween()
	for k: float in [1.0, -0.7, 0.4]:
		t.tween_property(what, "position", home + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * 0.018 * k, 0.035)
	t.tween_property(what, "position", home, 0.04)
	t.tween_callback(what.remove_meta.bind("shaking"))
