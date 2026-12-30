class_name Batch
extends Node3D
## Draws everything there are many of. Each kind of mesh in each block is one
## MultiMesh, so the number of draws depends on how many kinds there are and
## not on how many of each: a district of gardens costs what one garden does.
## One in the world at a time (Batch.at).

static var at: Batch

var _groups := {}          ## [block, mesh]: {"by": {owner: [Transform3D]}, "node", "stale"}
var _of := {}              ## Owner: the keys it has something in.


func _enter_tree() -> void:
	# Nothing in it moves between physics ticks, so there's nothing to smooth.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	at = self


func _exit_tree() -> void:
	if at == self:
		at = null


## Shows `mesh` at each of `places`, in the world, until the owner's cleared.
## `seen_to` is how far off it stops being drawn; those cast no shadow.
func put(owner_of: Variant, block: Variant, mesh: Mesh, places: Array[Transform3D], seen_to := 0.0) -> void:
	var key := [block, mesh]
	if not _groups.has(key):
		var node := MultiMeshInstance3D.new()
		node.multimesh = MultiMesh.new()
		node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		node.multimesh.mesh = mesh
		fade(node, seen_to)
		add_child(node)
		_groups[key] = {"by": {}, "node": node, "stale": true}
	var g: Dictionary = _groups[key]
	if not g.by.has(owner_of):
		g.by[owner_of] = [] as Array[Transform3D]
	g.by[owner_of].append_array(places)
	g.stale = true
	if not _of.has(owner_of):
		_of[owner_of] = {}
	_of[owner_of][key] = true


func clear(owner_of: Variant) -> void:
	for key: Array in _of.get(owner_of, {}):
		_groups[key].by.erase(owner_of)
		_groups[key].stale = true
	_of.erase(owner_of)


## How many of a mesh are up, everywhere.
func count(mesh: Mesh) -> int:
	var n := 0
	for key: Array in _groups:
		if key[1] == mesh:
			for places: Array in _groups[key].by.values():
				n += places.size()
	return n


func draws() -> int:
	return get_child_count()


## Once a frame at most, however much changed in it.
func _process(_delta: float) -> void:
	for key: Array in _groups.keys():
		var g: Dictionary = _groups[key]
		if not g.stale:
			continue
		g.stale = false
		if g.by.is_empty():
			g.node.queue_free()
			_groups.erase(key)
			continue
		var all: Array[Transform3D] = []
		for places: Array in g.by.values():
			all.append_array(places)
		fill(g.node.multimesh, all)


static func fill(mm: MultiMesh, places: Array[Transform3D]) -> void:
	mm.instance_count = places.size()
	for i in places.size():
		mm.set_instance_transform(i, places[i])


static func fade(node: GeometryInstance3D, seen_to: float) -> void:
	if seen_to > 0.0:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = seen_to
		node.visibility_range_end_margin = seen_to * 0.12
		node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
