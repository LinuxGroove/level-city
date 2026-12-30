class_name Carry
extends Node3D
## What you've picked up, held in front of you, and the arc it'll take if you
## throw it. A child of the camera.

const SPEED := 11.5
const DOTS := 16
const EVERY := 0.05

var house: House
var index := -1
var aiming := false
var _mesh: MeshInstance3D
var _dots: MultiMeshInstance3D


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_mesh = MeshInstance3D.new()
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	var ball := SphereMesh.new()
	ball.radius = 0.025
	ball.height = 0.05
	ball.radial_segments = 8
	ball.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = SiteTheme.YELLOW
	ball.material = mat
	_dots = MultiMeshInstance3D.new()
	_dots.multimesh = MultiMesh.new()
	_dots.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_dots.multimesh.mesh = ball
	_dots.multimesh.instance_count = DOTS
	_dots.top_level = true
	_dots.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dots.visible = false
	add_child(_dots)


func full() -> bool:
	return index >= 0


func row() -> Dictionary:
	return Catalog.thing(house.lot.plan.things[index].id)


static func can_take(body: Node3D) -> bool:
	if body == null or not is_instance_valid(body) or not body.has_meta("thing"):
		return false
	var h: House = body.get_meta("house")
	return not h.falling and h.loose(body.get_meta("thing")) and Game.progress.can_lift(h.row_of(body))


func take(body: Node3D) -> void:
	house = body.get_meta("house")
	index = body.get_meta("thing")
	var id: String = house.lot.plan.things[index].id
	house.lift(index)
	var size := House._size(id)
	_mesh.mesh = Kit.thing(id)
	_mesh.position = Vector3(0, -0.24 - size.y * 0.5, -0.42 - size.z * 0.5) - House._middle(id)
	_mesh.visible = true
	Fx.at.play("swing", global_position, -20.0, 0.8)


func _let_go() -> void:
	index = -1
	house = null
	aiming = false
	_mesh.visible = false
	_dots.visible = false


## Where it leaves your hands, and how fast. Close to a wall, it starts nearer you.
func _launch() -> Array:
	var eye := global_position
	var ahead := -global_basis.z
	var q := PhysicsRayQueryParameters3D.create(eye, eye + ahead * 1.0, Layers.WORLD | Layers.STRUCTURE | Layers.THINGS)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var out: float = 0.6 if hit.is_empty() else clampf(eye.distance_to(hit.position) - 0.4, 0.0, 0.6)
	return [eye + ahead * out - global_basis.y * 0.08, ahead * SPEED + Vector3.UP * 1.2]


func throw() -> Thrown:
	var go := _launch()
	var t := Thrown.make(house, index)
	house.get_parent().add_child(t)
	var turn := Basis(Vector3.UP, global_rotation.y)
	t.global_transform = Transform3D(turn, go[0] - turn * House._middle(house.lot.plan.things[index].id))
	t.linear_velocity = go[1]
	t.angular_velocity = -global_basis.x * randf_range(3, 6)
	t.reset_physics_interpolation()
	Fx.at.play("swing", global_position, -12.0, 0.75)
	_let_go()
	return t


## Puts it on whatever flat thing is in front of you. False if it won't go there.
func put_down() -> bool:
	if not house.is_open or house.falling:
		return false
	var space := get_world_3d().direct_space_state
	var mask := Layers.WORLD | Layers.STRUCTURE | Layers.THINGS
	var eye := global_position
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye - global_basis.z * Player.REACH * float(Game.progress.boosts().reach), mask))
	if hit.is_empty() or hit.normal.y < 0.7:
		var flat := Vector3(-global_basis.z.x, 0, -global_basis.z.z).normalized()
		var reach: float = 1.1 if hit.is_empty() else minf(1.1, Vector2(hit.position.x - eye.x, hit.position.z - eye.z).length() - 0.4)
		var over: Vector3 = eye + flat * reach
		hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(over, over + Vector3.DOWN * 2.6, mask))
	if hit.is_empty() or hit.normal.y < 0.7:
		return false
	var id: String = house.lot.plan.things[index].id
	var at := Transform3D(Basis(Vector3.UP, global_rotation.y), hit.position + Vector3.UP * 0.005)
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = (House._size(id) * 0.9).max(Vector3.ONE * 0.03)
	q.shape = box
	q.transform = at * Transform3D(Basis.IDENTITY, House._middle(id) + Vector3.UP * (House._size(id).y * 0.05 + 0.01))
	q.collision_mask = mask
	if not space.intersect_shape(q, 1).is_empty():
		return false
	var on := -1
	if hit.collider.has_meta("thing") and hit.collider.get_meta("house") == house:
		on = hit.collider.get_meta("thing")
	house.set_down(index, at, on)
	Fx.at.play("step_wood", at.origin, -8.0)
	_let_go()
	return true


func _process(_delta: float) -> void:
	_dots.visible = aiming and full()
	if not _dots.visible:
		return
	var go := _launch()
	var down := Vector3.DOWN * float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	var space := get_world_3d().direct_space_state
	var was: Vector3 = go[0]
	var stopped := false
	for i in DOTS:
		var t := EVERY * (i + 1)
		var p: Vector3 = go[0] + go[1] * t + down * t * t / 2.0
		if not stopped:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(was, p, Layers.WORLD | Layers.STRUCTURE | Layers.THINGS))
			if not hit.is_empty():
				p = hit.position
				_dots.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 3.0), p))
				stopped = true
				was = p
				continue
		_dots.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * (0.001 if stopped else 1.0)), p))
		was = p
