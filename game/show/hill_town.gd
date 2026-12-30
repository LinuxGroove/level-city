class_name HillTown
extends Node3D
## New Saltmere, up on the hill where everybody went. It grows, and its windows
## light, as the old city comes down.

const HILL := Vector3(-520, -6, 420)
const SIZE := Vector3(330, 105, 240)

var _homes: Array[MultiMesh] = []


func _ready() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 334
	var walls: Array[Transform3D] = []
	var roofs: Array[Transform3D] = []
	var windows: Array[Transform3D] = []
	for i in Look.HOMES[1]:
		# The first are close together; later ones spread down the slope.
		var spread := 0.45 + 0.75 * i / float(Look.HOMES[1])
		var p := Vector2(r.randfn(0, 80), r.randfn(0, 34)) * spread + Vector2(0, -70)
		var up := HILL.y + SIZE.y * sqrt(maxf(0.0, 1.0 - Vector2(p.x / SIZE.x, p.y / SIZE.z).length_squared()))
		var at := Transform3D(Basis(Vector3.UP, 0.75 + r.randf_range(-0.3, 0.3)), Vector3(HILL.x + p.x, up + 2.0, HILL.z + p.y))
		var big := Vector3(r.randf_range(10, 14), r.randf_range(8, 11), r.randf_range(10, 13))
		walls.append(at * Transform3D(Basis.from_scale(big), Vector3.ZERO))
		roofs.append(at * Transform3D(Basis.from_scale(Vector3(big.x * 1.12, 4.5, big.z * 1.12)), Vector3(0, big.y / 2 + 2.2, 0)))
		windows.append(at * Transform3D(Basis.from_scale(Vector3(big.x * 0.55, big.y * 0.3, big.z * 1.03)), Vector3(0, 0.6, 0)))
	var roof := PrismMesh.new()
	roof.material = Depot.paint(Color("b4583f"), 0.9, 0.0)
	var light := BoxMesh.new()
	light.material = Depot.lit(Color("ffcf7a"), 5.0)
	for kind: Array in [[Kit.box_mesh(Vector3.ONE, "skirting"), walls], [roof, roofs], [light, windows]]:
		_homes.append(Street.many(self, kind[0], kind[1]).multimesh)


func show_look(l: Look, _at_once := false) -> void:
	for m in _homes:
		m.visible_instance_count = l.homes


func homes() -> int:
	return _homes[0].visible_instance_count
