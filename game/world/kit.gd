class_name Kit
extends RefCounted
## Loads the models once each, as plain meshes with the game's materials on.

static var _meshes := {}
static var _pieces := {}


## The first mesh in a model, or the mesh itself for an OBJ.
static func mesh(path: String) -> Mesh:
	if not _meshes.has(path):
		var res: Resource = load(path)
		var m: Mesh = res as Mesh
		if m == null:
			var scene: Node = (res as PackedScene).instantiate()
			m = (scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
			scene.free()
		_dress(m)
		if path.ends_with("van.glb"):
			m.surface_set_material(0, Mats.of("van"))
		if path.contains("/Street_"):
			m = _flat_paint(m)
		_meshes[path] = m
	return _meshes[path]


## The road's painted lines stand proud of it; lay them flat.
static func _flat_paint(from: Mesh) -> Mesh:
	var out := ArrayMesh.new()
	for i in from.get_surface_count():
		var mat := from.surface_get_material(i)
		var a := from.surface_get_arrays(i)
		if mat == Mats.of("White"):
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			for k in v.size():
				v[k].y = minf(v[k].y, 0.1015)
			a[Mesh.ARRAY_VERTEX] = v
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(i, mat)
	return out


static func city(model: String) -> Mesh:
	return mesh("res://assets/city/%s.gltf" % model)


static func thing(id: String) -> Mesh:
	return mesh("res://assets/things/%s.glb" % id)


static func nature(model: String) -> Mesh:
	return mesh("res://assets/nature/%s.gltf" % model)


## A model's broken pieces: [{mesh, at, size}].
static func pieces(id: String) -> Array:
	if not _pieces.has(id):
		var scene: Node = (load("res://assets/things/%s_pieces.glb" % id) as PackedScene).instantiate()
		var out := []
		for n: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_dress(n.mesh)
			out.append({"mesh": n.mesh, "at": n.position, "size": n.mesh.get_aabb().size})
		scene.free()
		_pieces[id] = out
	return _pieces[id]


## A window without its glass or the painted-on room behind it.
static func open_window(model: String) -> Mesh:
	return _surfaces(model, false)


## Just the glass, or null.
static func pane(model: String) -> Mesh:
	return _surfaces(model, true)


static func _surfaces(model: String, glass: bool) -> Mesh:
	var key := "%s|%s" % [model, glass]
	if not _meshes.has(key):
		var from := city(model)
		var out := ArrayMesh.new()
		for i in from.get_surface_count():
			var mat := from.surface_get_material(i)
			if mat == Mats.of("MI_FakeInterior") or (mat == Mats.of("MI_Glass")) != glass:
				continue
			var st := SurfaceTool.new()
			st.append_from(from, i, Transform3D.IDENTITY)
			st.commit(out)
			out.surface_set_material(out.get_surface_count() - 1, mat)
		_meshes[key] = out if out.get_surface_count() > 0 else null
	return _meshes[key]


## Several placed meshes as one, a surface per material: [[mesh, xform], ...].
static func merged(parts: Array) -> ArrayMesh:
	var by_mat := {}
	for p: Array in parts:
		var m: Mesh = p[0]
		for i in m.get_surface_count():
			var mat := m.surface_get_material(i)
			if not by_mat.has(mat):
				by_mat[mat] = SurfaceTool.new()
			by_mat[mat].append_from(m, i, p[1])
	var out := ArrayMesh.new()
	for mat: Material in by_mat:
		by_mat[mat].commit(out)
		out.surface_set_material(out.get_surface_count() - 1, mat)
	return out


static func box_mesh(size: Vector3, mat: String) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	m.material = Mats.of(mat)
	return m


static func box_shape(parent: Node3D, size: Vector3, at: Vector3, basis := Basis.IDENTITY) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	c.transform = Transform3D(basis, at)
	parent.add_child(c)
	return c


static func _dress(m: Mesh) -> void:
	for i in m.get_surface_count():
		var mat := m.surface_get_material(i)
		var name := mat.resource_name if mat else ""
		if name in ["OUT", "IN", ""]:
			continue
		m.surface_set_material(i, Mats.of(name))
