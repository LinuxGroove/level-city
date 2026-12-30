class_name Crew
extends Node3D
## The people you've taken on, one for each level of Crew, at work round the
## depot. They stop to cheer when a building comes down.

## Where each stands in the depot, which way they face (degrees), what they do,
## and how far along the yard they walk, if they do.
const JOBS := [
	[Vector3(2.3, 0, 1.4), -90, "TreeChopping_Loop", 0.0],
	[Vector3(3.5, 0, 5.0), 0, "Walk_Carry_Loop", 14.0],
	[Vector3(2.6, 0, 8.6), 60, "Idle_TalkingPhone_Loop", 0.0],
	[Vector3(2.2, 0, 19.0), -100, "Idle_FoldArms_Loop", 0.0],
	[Vector3(3.6, 0, 20.5), 180, "Walk_Loop", 14.0],
	[Vector3(2.3, 0, 26.0), -90, "TreeChopping_Loop", 0.0],
	[Vector3(2.4, 0, -4.5), 20, "Idle_Loop", 0.0],
	[Vector3(2.8, 0, 31.0), -60, "Idle_FoldArms_Loop", 0.0],
]
const PACE := {"Walk_Carry_Loop": 1.15, "Walk_Loop": 1.35}
const SEEN_TO := 130.0

var _people: Array[Dictionary] = []
var _busy := 1.0
var _cheering := 0.0


func size() -> int:
	return _people.size()


func show_look(l: Look, at_once := false) -> void:
	_busy = l.busy
	while _people.size() < mini(l.crew, JOBS.size()):
		_hire(_people.size(), at_once)
	for p in _people:
		p.player.speed_scale = _busy


func cheer() -> void:
	_cheering = 3.2
	for i in _people.size():
		_people[i].player.play("Celebration", 0.25, 0.9 + 0.05 * (i % 4))


func _hire(i: int, at_once: bool) -> void:
	var job: Array = JOBS[i]
	var body := person(i, job[2])
	add_child(body)
	body.position = job[0]
	body.rotation_degrees.y = job[1]
	var player: AnimationPlayer = body.get_meta("player")
	_people.append({"body": body, "player": player, "job": job, "gone": 0.0, "way": 1.0})
	if not at_once and Fx.at:
		Fx.at.chips(body.global_position + Vector3.UP * 1.9, "cheer", 0.8)
		player.play("Yes", 0.2)
		player.queue(job[2])


## Somebody in a hard hat and a bright jacket, doing something over and over.
static func person(i: int, clip: String) -> Node3D:
	var body: Node3D = (load("res://assets/people/regular_%s.glb" % ("female" if i % 2 else "male")) as PackedScene).instantiate()
	var skeleton: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		for s in m.mesh.get_surface_count():
			var part := m.mesh.surface_get_material(s).resource_name
			m.set_surface_override_material(s, Mats.of({"jacket": "hivis", "hands": "gloves"}.get(part, part)))
		m.visibility_range_end = SEEN_TO
	var on_head := BoneAttachment3D.new()
	skeleton.add_child(on_head)
	on_head.bone_name = "Head"
	on_head.add_child(_hat(i))
	var player := AnimationPlayer.new()
	skeleton.get_parent().add_child(player)
	player.add_animation_library("", load("res://assets/people/clips.res"))
	player.play(clip)
	player.seek(i * 0.37, true)
	# Nobody moves who can't be seen.
	var seen := VisibleOnScreenEnabler3D.new()
	seen.aabb = AABB(Vector3(-1, 0, -1), Vector3(2, 2.2, 2))
	body.add_child(seen)
	seen.enable_node_path = seen.get_path_to(player)
	var b := AnimatableBody3D.new()
	b.sync_to_physics = false
	b.collision_layer = Layers.PROTECTED
	b.collision_mask = 0
	b.set_meta("protected", "One of yours")
	b.set_meta("person", "Crew")    # Never shot at.
	Kit.box_shape(b, Vector3(0.5, 1.8, 0.5), Vector3(0, 0.9, 0))
	body.add_child(b)
	body.set_meta("player", player)
	return body


## A hard hat: a dome, a brim and a peak.
static func _hat(i: int) -> Node3D:
	var hat := Node3D.new()
	var mat := Depot.paint(Color(["ffc42e", "f3f1ea", "e8622a", "ffc42e"][i % 4]), 0.35)
	var dome := SphereMesh.new()
	dome.radius = 0.135
	dome.height = 0.14
	dome.is_hemisphere = true
	dome.radial_segments = 20
	dome.rings = 6
	var brim := CylinderMesh.new()
	brim.top_radius = 0.155
	brim.bottom_radius = 0.16
	brim.height = 0.015
	brim.radial_segments = 20
	for m: PrimitiveMesh in [dome, brim]:
		m.material = mat
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.visibility_range_end = 60.0
		hat.add_child(mi)
	hat.position = Vector3(0, 0.135, 0.02)
	return hat


func _process(delta: float) -> void:
	if _cheering > 0.0:
		_cheering -= delta
		if _cheering <= 0.0:
			for p in _people:
				p.player.play(p.job[2], 0.3)
		return
	for p in _people:
		var far: float = p.job[3]
		if far <= 0.0:
			continue
		p.gone += delta * p.way * PACE[p.job[2]] * _busy
		if p.gone > far or p.gone < 0.0:
			p.way = -p.way
			p.gone = clampf(p.gone, 0.0, far)
		p.body.position.z = p.job[0].z + p.gone
		p.body.rotation.y = lerp_angle(p.body.rotation.y, 0.0 if p.way > 0.0 else PI, minf(1.0, delta * 6.0))
