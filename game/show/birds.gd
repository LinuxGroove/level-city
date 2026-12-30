class_name Birds
extends MultiMeshInstance3D
## They come back as the buildings go. One draw; the shader does the flying.

func _ready() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Two wings. The shader flaps by how far out a corner is.
	for s: float in [-1.0, 1.0]:
		for v: Vector3 in [Vector3(0, 0, -0.22), Vector3(s * 0.62, 0, 0.1), Vector3(0, 0, 0.2)]:
			st.add_vertex(v)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://game/show/birds.gdshader")
	st.set_material(mat)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = st.commit()
	multimesh.instance_count = Look.BIRDS_MOST
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for i in Look.BIRDS_MOST:
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(r.randf_range(-45, 45), r.randf_range(17, 34), r.randf_range(0, 110))))
		multimesh.set_instance_custom_data(i, Color(r.randf(), r.randf(), r.randf(), r.randf()))
	multimesh.visible_instance_count = 0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-90, 5, -50), Vector3(180, 50, 220))


func show_look(l: Look, _at_once := false) -> void:
	multimesh.visible_instance_count = l.birds
