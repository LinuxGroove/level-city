class_name Fleet
extends Node3D
## Your machines at work in front of the building they're on: the biggest few
## kinds you own, pulling at the front of it. When that building's in another
## district, so are they. Look says which building and which machines.

## How many kinds turn out for one building.
const MOST := 3
const SEEN_TO := 170.0
const HEARD_TO := 70.0
## Metres between two of them.
const GAP := 1.6
## How big each kind is beside the digger you can buy, how wide it is to walk
## into and how far from the wall it stands.
const KINDS := {
	"labourer": [1.0, 0.8, 0.9], "mini_digger": [0.55, 1.8, 3.2], "skid_steer": [0.6, 1.8, 2.6], "bulldozer": [0.95, 3.0, 3.4],
	"high_reach_rig": [1.5, 4.0, 7.0], "crane_and_ball": [1.25, 3.4, 8.0], "blasting_team": [1.0, 1.0, 1.4], "tower_eater": [2.1, 5.4, 9.5],
}

var _rigs := {}            ## Machine id: {"node", "kind", "parts", "beat"}
var _out: Array[String] = []
var _at := -1
var _time := 0.0
var _knock := 0.0


func _ready() -> void:
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF


## The ones out on the job, and where it is.
func out() -> Array[String]:
	return _out


func show_look(l: Look, at_once := false) -> void:
	var want: Array[String] = []
	if l.work_at >= 0:
		want = l.machines.slice(0, MOST)
	if want == _out and l.work_at == _at:
		return
	for id in _out:
		_rigs[id].node.visible = false
		_solid(_rigs[id].node, false)
	_out = want
	_at = l.work_at
	set_process(not want.is_empty())
	if want.is_empty():
		return
	var place := Game.progress.place
	var lot: Lot = Game.city.in_district(place)[_at]
	var x := Street.lot_xform(place, _at)
	var wide := -GAP
	for id in want:
		wide += KINDS[id][1] + GAP
	var along := -wide / 2.0
	for id in want:
		if not _rigs.has(id):
			_rigs[id] = _build(id)
			add_child(_rigs[id].node)
		var n: Node3D = _rigs[id].node
		n.transform = x * Transform3D(Basis(Vector3.UP, PI), Vector3(along + KINDS[id][1] / 2.0, 0, lot.get_plan().half.y + KINDS[id][2]))
		_rigs[id].home = n.position
		along += KINDS[id][1] + GAP
		n.visible = true
		_solid(n, true)
		if not at_once:
			var full := n.basis
			n.basis = full.scaled(Vector3.ONE * 0.3)
			n.create_tween().tween_property(n, "basis", full, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			if Fx.at:
				Fx.at.dust(n.global_position, 1.6)


static func _solid(n: Node3D, on: bool) -> void:
	for b: CollisionObject3D in n.find_children("*", "CollisionObject3D", true, false):
		b.process_mode = PROCESS_MODE_INHERIT if on else PROCESS_MODE_DISABLED


func _process(delta: float) -> void:
	_time += delta
	for id in _out:
		_move(_rigs[id], _time + float(_rigs[id].beat))
	_knock -= delta
	if _knock > 0.0 or Fx.at == null or _out.is_empty():
		return
	_knock = 0.9
	var eye := get_viewport().get_camera_3d()
	var r: Dictionary = _rigs[_out[int(_time) % _out.size()]]
	var wall: Vector3 = r.node.global_transform * Vector3(0, 1.6, KINDS[r.kind][2] * 0.8)
	if eye and eye.global_position.distance_to(wall) < HEARD_TO:
		Fx.at.dust(wall, 1.4, Color("c9b09a"))
		Fx.at.play("brick", wall, -12.0, 0.7)


## Each works in its own way, over and over.
func _move(r: Dictionary, t: float) -> void:
	var beat := t * 1.9
	var p: Dictionary = r.parts
	match r.kind:
		"mini_digger", "high_reach_rig", "tower_eater":
			# Up, in, and down the wall.
			var high: float = {"mini_digger": 2.6, "high_reach_rig": 5.0, "tower_eater": 5.2}[r.kind]
			Machine.bend(p.boom, p.stick, p.bucket, Vector3(0, 1.35, 0.5), Vector3(0.3 * sin(beat * 0.5), high + 1.4 * sin(beat), 4.6 + 0.8 * cos(beat)))
		"skid_steer":
			p.arms.rotation.x = -0.35 - 0.35 * sin(beat)
			r.node.position = r.home + r.node.basis.z.normalized() * 0.5 * sin(beat * 0.5)
		"bulldozer":
			r.node.position = r.home + r.node.basis.z.normalized() * 1.1 * sin(beat * 0.45)
		"crane_and_ball":
			var tip := Vector3(0, 8.2, 3.6)
			var swing := 0.75 * sin(beat * 0.6)
			var ball := tip + Vector3(0, -cos(swing), sin(swing)) * 5.6
			var up := (tip - ball).normalized()
			p.ball.transform = Transform3D(Basis(Quaternion(Vector3.UP, up)), ball)
			p.rope.transform = Transform3D(Basis(Quaternion(Vector3.UP, up)) * Basis.from_scale(Vector3(1, 5.6, 1)), (tip + ball) / 2.0)


# --- Building them ---------------------------------------------------------------

## Every one faces along its own +z.
func _build(id: String) -> Dictionary:
	var node := Node3D.new()
	node.name = id
	var parts := {}
	var size: float = KINDS[id][0]
	if id in ["labourer", "blasting_team"]:
		node.add_child(Crew.person(2 if id == "labourer" else 1, "TreeChopping_Loop" if id == "labourer" else "Idle_TalkingPhone_Loop"))
		if id == "blasting_team":
			_box(node, Vector3(0.7, 0.45, 0.45), Vector3(0.75, 0.23, 0.2), "charge")
			_box(node, Vector3(0.72, 0.08, 0.47), Vector3(0.75, 0.49, 0.2), "grip")
	else:
		var rig := Node3D.new()
		rig.scale = Vector3.ONE * size
		node.add_child(rig)
		_hull(rig, id == "bulldozer")
		match id:
			"mini_digger", "high_reach_rig", "tower_eater":
				for part: String in ["boom", "stick", "bucket"]:
					parts[part] = _model(rig, part)
			"skid_steer":
				var arms := Node3D.new()
				arms.position = Vector3(0, 1.5, -0.6)
				rig.add_child(arms)
				for s: float in [-1.0, 1.0]:
					_box(arms, Vector3(0.16, 0.22, 2.9), Vector3(s * 0.95, 0, 1.45), "hivis")
				_model(arms, "bucket").transform = Transform3D(Basis.from_scale(Vector3(2.4, 1.0, 1.2)), Vector3(0, 0, 2.9))
				parts.arms = arms
			"bulldozer":
				_box(rig, Vector3(3.2, 1.2, 0.18), Vector3(0, 0.75, 2.5), "steel")
				_box(rig, Vector3(3.2, 0.2, 0.4), Vector3(0, 0.2, 2.62), "iron")
				for s: float in [-1.0, 1.0]:
					_box(rig, Vector3(0.16, 0.2, 1.6), Vector3(s * 1.2, 0.6, 1.7), "iron")
			"crane_and_ball":
				var jib := _model(rig, "jib")
				jib.transform = Transform3D(Basis.looking_at(Vector3(0, 6.8, 3.3), Vector3.UP, true), Vector3(0, 1.4, 0.3))
				parts.ball = _model(rig, "ball")
				var rope := CylinderMesh.new()
				rope.top_radius = 0.04
				rope.bottom_radius = 0.04
				rope.height = 1.0
				rope.radial_segments = 6
				rope.material = Mats.of("iron")
				parts.rope = _show(rig, rope)
		var b := StaticBody3D.new()
		b.collision_layer = Layers.WORLD | Layers.PROTECTED
		b.collision_mask = 0
		b.set_meta("protected", "One of yours, hard at work")
		Kit.box_shape(b, Vector3(2.4, 2.8, 3.4) * size, Vector3(0, 1.4, -0.2) * size)
		node.add_child(b)
	var r := {"node": node, "kind": id, "parts": parts, "beat": _rigs.size() * 1.3, "home": Vector3.ZERO}
	_move(r, 0.0)
	return r


## Tracks, an engine and a cab, all in one mesh.
func _hull(to: Node3D, low: bool) -> void:
	var parts := []
	var put := func(size: Vector3, at: Vector3, mat: String): parts.append([Kit.box_mesh(size, mat), Transform3D(Basis.IDENTITY, at)])
	for s: float in [-1.0, 1.0]:
		put.call(Vector3(0.5, 0.7, 3.3), Vector3(s * 0.98, 0.37, 0), "grip")
		put.call(Vector3(0.52, 0.22, 2.5), Vector3(s * 0.98, 0.37, 0), "iron")
	put.call(Vector3(2.0, 0.3, 2.2), Vector3(0, 0.85, 0), "iron")
	put.call(Vector3(2.3, 0.9, 1.5), Vector3(0, 1.4, -1.0), "hivis")
	put.call(Vector3(1.9, 0.12, 0.9), Vector3(0, 1.9, -1.1), "grip")
	var x := 0.0 if low else -0.72
	put.call(Vector3(1.0, 1.5, 1.4), Vector3(x, 1.75, 0.45), "gun_Glass")
	put.call(Vector3(1.12, 0.12, 1.55), Vector3(x, 2.54, 0.45), "hivis")
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.2, 1.12]:
			put.call(Vector3(0.09, 1.5, 0.09), Vector3(x + s * 0.49, 1.75, z), "hivis")
	_show(to, Kit.merged(parts))


func _box(to: Node3D, size: Vector3, at: Vector3, mat: String) -> void:
	_show(to, Kit.box_mesh(size, mat)).position = at


func _model(to: Node3D, id: String) -> MeshInstance3D:
	return _show(to, Kit.mesh("res://assets/tools/%s.glb" % id))


func _show(to: Node3D, mesh: Mesh) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.visibility_range_end = SEEN_TO
	to.add_child(m)
	return m
