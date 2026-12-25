class_name Charges
extends Node3D
## Charges stuck to things, and setting them off one after another in the order
## they went on. A child of the player, but it stays where they were put.

signal changed

## How far each kind reaches, and the gap between one going off and the next.
const RADIUS := {"shaped_charges": 3.0, "implosion_plan": 6.5}
const GAP := 0.28

var player: Player
var placed := []           ## {"tool", "body", "house", "node"}
var going := false
var _next := 0.0


func _ready() -> void:
	top_level = true


## Sticks one on `body` at `where`, flat against it.
func place(body: Node3D, where: Vector3, out: Vector3) -> void:
	var m := MeshInstance3D.new()
	m.mesh = Kit.mesh("res://assets/tools/shaped_charges.glb")
	add_child(m)
	var up := Vector3.UP if absf(out.y) < 0.9 else Vector3.FORWARD
	m.global_transform = Transform3D(Basis.looking_at(out, up, true), where)
	placed.append({"tool": Game.progress.held, "body": body, "house": body.get_meta("house"), "node": m})
	Fx.at.play("arm", where, -4.0)
	changed.emit()


## Whether anything's stuck to this house, so it stays open however far you step back.
func on(h: House) -> bool:
	return placed.any(func(c: Dictionary): return c.house == h)


func set_off() -> bool:
	if placed.is_empty() or going:
		return false
	going = true
	_next = 0.0
	return true


func _physics_process(delta: float) -> void:
	if not going:
		return
	_next -= delta
	if _next > 0.0:
		return
	_next = GAP
	_blast(placed.pop_front())
	going = not placed.is_empty()
	changed.emit()


func _blast(c: Dictionary) -> void:
	var at: Vector3 = c.node.global_position
	c.node.queue_free()
	Fx.at.play("blast", at, 6.0)
	Fx.at.flash(at)
	Fx.at.dust(at, 4.0)
	player.shake(1.0)
	var tool := Catalog.tool(c.tool)
	var ball := SphereShape3D.new()
	ball.radius = RADIUS[c.tool]
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.transform.origin = at
	q.collision_mask = Layers.THINGS | Layers.STRUCTURE
	var found := []
	for r: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 128):
		var b: Node3D = r.collider
		if b in found or not b.has_meta("house"):
			continue
		var house: House = b.get_meta("house")
		if house.can_hit(b) and not house.falling and Rules.blocked_by(tool, house.row_of(b), Game.progress.level("strength")) == "":
			found.append(b)
	# What it's stuck to first, then whatever's nearest.
	var how := func(b: Node3D) -> float: return -1.0 if is_instance_valid(c.body) and b == c.body else b.global_position.distance_squared_to(at)
	found.sort_custom(func(a: Node3D, b: Node3D): return how.call(a) < how.call(b))
	for b: Node3D in found.slice(0, Rules.hits(tool, Game.progress.level("follow_through"))):
		if is_instance_valid(b) and not b.is_queued_for_deletion() and not (b.get_meta("house") as House).falling:
			var house: House = b.get_meta("house")
			house.hit(b, Game.progress.damage_to(house.row_of(b), c.tool), at, b.global_position)
