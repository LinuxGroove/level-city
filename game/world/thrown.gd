class_name Thrown
extends RigidBody3D
## A thing you've thrown. It breaks at the first knock above a brisk walking
## pace, and so may whatever it hit.

const BREAKS_AT := 4.0
## How long something has to lie still before it's just a thing on the floor.
const SETTLES := 0.6

var house: House
var index := -1
var with := ""             ## The hands that threw it.
var _last := Vector3.ZERO
var _done := false
var _still := 0.0


static func make(h: House, i: int) -> Thrown:
	var t := Thrown.new()
	t.house = h
	t.index = i
	t.with = Game.progress.held
	t.collision_layer = Layers.DEBRIS
	t.collision_mask = Layers.WORLD | Layers.STRUCTURE | Layers.THINGS
	t.continuous_cd = true
	t.contact_monitor = true
	t.max_contacts_reported = 4
	var id: String = h.lot.plan.things[i].id
	var size := House._size(id).max(Vector3.ONE * 0.05)
	Kit.box_shape(t, size, House._middle(id))
	t.mass = clampf(size.x * size.y * size.z * 120.0, 0.3, 40.0)
	var m := MeshInstance3D.new()
	m.mesh = Kit.thing(id)
	t.add_child(m)
	t.body_entered.connect(t._on_hit)
	return t


func _physics_process(delta: float) -> void:
	_last = linear_velocity
	_still = _still + delta if _last.length() < 0.15 else 0.0
	if _done:
		return
	if global_position.y < -5.0 or house.lot.down and _still > SETTLES:
		_break()
	elif _still > SETTLES:
		_done = true
		house.set_down(index, Transform3D(Basis(Vector3.UP, global_rotation.y), Vector3(global_position.x, _lowest(), global_position.z)))
		queue_free()


func _lowest() -> float:
	var box := House._size(house.lot.plan.things[index].id)
	var mid := global_transform * House._middle(house.lot.plan.things[index].id)
	var b := global_basis
	return mid.y - (absf(b.x.y) * box.x + absf(b.y.y) * box.y + absf(b.z.y) * box.z) / 2.0


func _on_hit(body: Node) -> void:
	if not _done and _last.length() >= BREAKS_AT:
		_done = true
		# Not while physics is still handing out contacts.
		_smash.call_deferred(body)


func _smash(body: Node) -> void:
	var at := global_position
	var row := Catalog.thing(house.lot.plan.things[index].id)
	_break()
	if not is_instance_valid(body) or body.is_queued_for_deletion() or not body.has_meta("house"):
		return
	var h: House = body.get_meta("house")
	if h.falling or not h.can_hit(body):
		return
	var damage := Game.progress.throw_damage(row, h.row_of(body), with)
	if damage > 0.0:
		h.hit(body, damage, at - _last.normalized(), at)


func _break() -> void:
	_done = true
	house.break_loose(index, global_transform, global_position - _last.normalized())
	queue_free()
