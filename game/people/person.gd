class_name Person
extends StaticBody3D
## Dot: a body in work clothes and a hard hat, doing one thing on a loop.
## Nothing you do can touch them. The crew are game/show/crew.gd's.

const BODIES := ["regular_female", "regular_male"]
const HATS := {"Dot": "f4f1e8"}

var who := "Crew"
var clip := "Idle_Loop"
var _player: AnimationPlayer


static func make(p_who: String, body: int, p_clip: String) -> Person:
	var p := Person.new()
	p.who = p_who
	p.clip = p_clip
	p.collision_layer = Layers.WORLD | Layers.PROTECTED
	p.collision_mask = 0
	p.set_meta("protected", true)
	p.set_meta("person", p_who)
	var c := CollisionShape3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.3
	s.height = 1.8
	c.shape = s
	c.position.y = 0.9
	p.add_child(c)
	var scene: Node3D = (load("res://assets/people/%s.glb" % BODIES[body % 2]) as PackedScene).instantiate()
	p.add_child(scene)
	for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var part := m.mesh.surface_get_material(i).resource_name
			m.set_surface_override_material(i, Mats.of("gloves" if part == "hands" else part))
	var skeleton: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	p._player = AnimationPlayer.new()
	skeleton.get_parent().add_child(p._player)
	p._player.add_animation_library("", load("res://assets/people/clips.res"))
	var head := BoneAttachment3D.new()
	skeleton.add_child(head)
	head.bone_name = "Head"
	head.add_child(_hat(HATS.get(p_who, "ffc42e")))
	return p


static func _hat(colour: String) -> Node3D:
	var hat := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(colour)
	mat.roughness = 0.35
	var dome := SphereMesh.new()
	dome.radius = 0.128
	dome.height = 0.135
	dome.is_hemisphere = true
	dome.radial_segments = 20
	var brim := CylinderMesh.new()
	brim.top_radius = 0.15
	brim.bottom_radius = 0.155
	brim.height = 0.014
	brim.radial_segments = 20
	for m: PrimitiveMesh in [dome, brim]:
		m.material = mat
		var mi := MeshInstance3D.new()
		mi.mesh = m
		hat.add_child(mi)
	hat.scale.z = 1.14
	hat.position = Vector3(0, 0.155, 0.012)
	return hat


func _ready() -> void:
	_player.play(clip)
	_player.seek(randf() * _player.current_animation_length, true)
	_player.animation_finished.connect(_again)


func _again(_clip: String) -> void:
	_player.play(clip, 0.3)


## Not all at once.
func cheer() -> void:
	var t := create_tween()
	t.tween_interval(randf() * 0.7)
	t.tween_callback(_player.play.bind("Celebration", 0.2))
