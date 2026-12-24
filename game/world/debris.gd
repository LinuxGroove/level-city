class_name Debris
extends Node3D
## The bits that fly off. A fixed number of bodies used over and over, so a
## collapse costs no more than a cupboard does. They never touch the player.

const BUDGET := 260
const LIFE := 9.0
const SHRINK := 0.6

var _bodies: Array[RigidBody3D] = []
var _born := PackedFloat32Array()
var _next := 0
var _time := 0.0


func _ready() -> void:
	for i in BUDGET:
		var b := RigidBody3D.new()
		b.collision_layer = Layers.DEBRIS
		b.collision_mask = Layers.WORLD | Layers.STRUCTURE
		b.freeze = true
		b.visible = false
		b.can_sleep = true
		b.angular_damp = 1.2
		var pm := PhysicsMaterial.new()
		pm.bounce = 0.12
		pm.friction = 0.8
		b.physics_material_override = pm
		var c := CollisionShape3D.new()
		c.shape = BoxShape3D.new()
		c.disabled = true
		b.add_child(c)
		b.add_child(MeshInstance3D.new())
		add_child(b)
		_bodies.append(b)
		_born.append(-1.0)


## How many bits are out now.
func live() -> int:
	return _bodies.filter(func(b: RigidBody3D): return b.visible).size()


## Throws a model's pieces from where it stood. `push` is the speed they leave
## with, away from `from`; `skins` are the materials for a wall's two faces.
func burst(pieces: Array, xform: Transform3D, from: Vector3, push: float, skins := {}, share := 1.0) -> void:
	for p: Dictionary in pieces:
		if share < 1.0 and randf() > share:
			continue
		var i := _next
		_next = (_next + 1) % BUDGET
		var b := _bodies[i]
		var shape := b.get_child(0) as CollisionShape3D
		var mi := b.get_child(1) as MeshInstance3D
		var size: Vector3 = p.size * xform.basis.get_scale()
		(shape.shape as BoxShape3D).size = (size * 0.8).max(Vector3.ONE * 0.02)
		mi.mesh = p.mesh
		mi.scale = xform.basis.get_scale()
		for s in mi.get_surface_override_material_count():
			var mat: Material = p.mesh.surface_get_material(s)
			mi.set_surface_override_material(s, skins.get(mat.resource_name if mat else "", null))
		mi.reset_physics_interpolation()
		shape.disabled = false
		b.freeze = false
		b.visible = true
		b.mass = clampf(size.x * size.y * size.z * 400.0, 0.05, 60.0)
		b.global_transform = Transform3D(xform.basis.orthonormalized(), xform * p.at)
		b.reset_physics_interpolation()
		var away := b.global_position - from
		away = away.normalized() if away.length() > 0.05 else Vector3.UP
		b.linear_velocity = away * push * randf_range(0.5, 1.2) + Vector3(randf_range(-0.6, 0.6), randf_range(0.4, 1.8), randf_range(-0.6, 0.6))
		b.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
		b.sleeping = false
		_born[i] = _time - randf_range(0.0, 3.0)


func _physics_process(delta: float) -> void:
	_time += delta
	for i in BUDGET:
		var b := _bodies[i]
		if not b.visible:
			continue
		var over := _time - _born[i] - LIFE
		if over > SHRINK or b.global_position.y < -20.0:
			b.visible = false
			b.freeze = true
			(b.get_child(0) as CollisionShape3D).disabled = true
		elif over > 0.0:
			(b.get_child(1) as Node3D).scale = Vector3.ONE * maxf(0.02, 1.0 - over / SHRINK)
