class_name Garden
extends Node3D
## What's round a house, and what grows where one stood. A lot goes green by
## itself once its house is down: rubble, then grass, then saplings, then trees.

const RUBBLE_GONE := 45.0
const GRASS := 60.0
const SAPLINGS := 600.0
const TREES := 1800.0

var lot: Lot
var half := Vector2(4, 6)
var _age := -2.0
var _grown: Node3D
var _since := 0.0


static func make(p_lot: Lot) -> Garden:
	var g := Garden.new()
	g.lot = p_lot
	g.half = p_lot.get_plan().half
	return g


func _process(delta: float) -> void:
	_since += delta
	if lot.down and _since > 5.0 and not (get_parent() as House).falling:
		_since = 0.0
		refresh()


## Builds what this lot looks like at its age, if that's changed.
func refresh() -> void:
	var age := -1.0 if not lot.down else stage(Game.session.clock - maxf(0.0, lot.cleared_at))
	if age == _age:
		return
	_age = age
	if _grown:
		_grown.queue_free()
		_grown = null
	if age < 0.0:
		return
	_grown = Node3D.new()
	add_child(_grown)
	var r := RandomNumberGenerator.new()
	r.seed = hash([lot.index, "garden"])
	if age == 0.0:
		_strew("rubble", 260, r)
		_strew("inside_brick", 200, r)
		return
	_strew("inside_brick", 24, r)
	_scatter("Grass_Common_Short", 90, 0.35, 0.6, r)
	_scatter("Grass_Wispy_Tall", 26, 0.35, 0.55, r)
	_scatter("Flower_3_Group", 7, 0.3, 0.5, r)
	if age >= 2.0:
		var big := age >= 3.0
		for i in 4:
			var m := _show(Kit.nature(["CommonTree_1", "CommonTree_3", "CommonTree_5", "Pine_2"][r.randi() % 4]))
			m.position = Vector3(r.randf_range(-1, 1) * (half.x - 1.0), 0, -4.5 + 3.0 * i + r.randf_range(-0.8, 0.8))
			m.rotation.y = r.randf() * TAU
			m.scale = Vector3.ONE * r.randf_range(0.8, 1.0) * (0.95 if big else 0.28)
	if age >= 2.0:
		_scatter("Bush_Common", 5, 0.4, 0.8, r)


static func stage(age: float) -> float:
	return 0.0 if age < RUBBLE_GONE else 1.0 if age < SAPLINGS else 2.0 if age < TREES else 3.0


func _show(m: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	_grown.add_child(mi)
	return mi


func _many(m: Mesh, at: Array[Transform3D]) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	_grown.add_child(mi)


func _scatter(model: String, n: int, small: float, large: float, r: RandomNumberGenerator) -> void:
	var at: Array[Transform3D] = []
	for i in n:
		var s := r.randf_range(small, large)
		at.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * s), Vector3(r.randf_range(-1, 1) * (half.x - 0.2), 0, r.randf_range(-1, 1) * (half.y - 0.2))))
	_many(Kit.nature(model), at)


## Broken masonry, heaped towards the middle.
func _strew(mat: String, n: int, r: RandomNumberGenerator) -> void:
	var at: Array[Transform3D] = []
	var heavy := n >= 200
	n = roundi(n * half.x / 4.0)    # As thick on a wider lot.
	for i in n:
		var p := Vector3(r.randfn(0, half.x / 2.0), 0, r.randfn(0, 2.9)).clamp(Vector3(-half.x - 1, 0, -7), Vector3(half.x + 1, 0, 7))
		var heap := maxf(0.0, 1.0 - Vector2(p.x / (half.x + 0.5), p.z / 6.5).length())
		p.y = r.randf() * heap * 1.1 * (1.0 if heavy else 0.12)
		var size := Vector3(r.randf_range(0.15, 0.7), r.randf_range(0.1, 0.24), r.randf_range(0.15, 0.5))
		at.append(Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.6, 0.6), r.randf() * TAU, r.randf_range(-0.6, 0.6))).scaled_local(size), p))
	_many(Kit.box_mesh(Vector3.ONE, mat), at)
