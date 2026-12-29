class_name Depot
extends Node3D
## Your firm's yard, along the inside of the hoarding: some cones to begin
## with, and by the end a crane you can see from every street. What's in it
## comes from Look.

const HI := Color("ffc42e")
## Where each part goes along the yard, and how big it is to walk into.
const PARTS := {
	"cones": [Vector3(0, 0, -7), Vector3.ZERO],
	"skip": [Vector3(0.2, 0, 0), Vector3(2.2, 1.5, 4.4)],
	"cabin": [Vector3(-0.4, 0, 8), Vector3(2.7, 2.7, 6.2)],
	"floodlights": [Vector3(1.6, 0, 13.2), Vector3(0.5, 5, 0.5)],
	"second_skip": [Vector3(0.2, 0, 27), Vector3(2.2, 1.5, 4.4)],
	"crane": [Vector3(-0.4, 0, 33.5), Vector3(2.0, 6, 2.0)],
	"office": [Vector3(-0.4, 2.75, 8), Vector3(2.7, 2.7, 6.2)],
}
const BRICKS_AT := Vector3(-1.4, 0, 16.5)
const CRANE_TALL := 27.0

var _up := {}
var _board: Label3D
var _fills: Array[Node3D] = []
var _bricks: MultiMeshInstance3D
var _jib: Node3D


func _ready() -> void:
	_bricks = MultiMeshInstance3D.new()
	_bricks.multimesh = MultiMesh.new()
	_bricks.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_bricks.multimesh.mesh = Kit.box_mesh(Vector3(0.95, 0.5, 0.95), "inside_brick")
	var at: Array[Transform3D] = []
	for i in 24:
		# Two rows of four pallets, three high.
		@warning_ignore("integer_division")
		at.append(Transform3D(Basis(Vector3.UP, 0.06 * sin(i * 7.0)), BRICKS_AT + Vector3((i % 2) * 1.3, 0.3 + 0.52 * (i / 8), (i % 8) / 2 * 1.4)))
	Batch.fill(_bricks.multimesh, at)
	_bricks.multimesh.visible_instance_count = 0
	add_child(_bricks)


func _process(delta: float) -> void:
	if _jib:
		_jib.rotation.y += delta * 0.07


## `at_once` for what was already there when you arrived.
func show_look(l: Look, at_once := false) -> void:
	for id in l.depot:
		if not _up.has(id):
			_raise(id, at_once)
	_bricks.multimesh.visible_instance_count = l.bricks
	for f in _fills:
		f.position.y = lerpf(0.25, 1.15, l.skip_full)
	if _board:
		_board.text = "%d DOWN\n%d TO GO" % [l.down, l.left]


func has(id: String) -> bool:
	return _up.has(id)


func _raise(id: String, at_once: bool) -> void:
	var part := Node3D.new()
	part.name = id
	part.position = PARTS[id][0]
	add_child(part)
	_up[id] = part
	call("_make_" + id, part)
	var size: Vector3 = PARTS[id][1]
	if size != Vector3.ZERO:
		var b := StaticBody3D.new()
		b.collision_layer = Layers.WORLD | Layers.PROTECTED
		b.collision_mask = 0
		b.set_meta("protected", "That's ours")
		Kit.box_shape(b, size, Vector3(0, size.y / 2, 0))
		part.add_child(b)
	if at_once:
		return
	# Set down as if by a lorry: a drop, a bounce and some dust.
	var home := part.position
	part.position.y = home.y + 5.0
	part.scale = Vector3.ONE * 0.6
	var t := part.create_tween()
	t.tween_property(part, "position:y", home.y, 0.55).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(part, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_callback(func():
		if Fx.at:
			Fx.at.dust(part.global_position, 2.6)
			Fx.at.chips(part.global_position + Vector3.UP * 2.5, "cheer", 1.5))


# --- The parts -----------------------------------------------------------------

func _box(to: Node3D, size: Vector3, at: Vector3, mat: Material, turn := Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	m.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = at
	mi.rotation = turn
	to.add_child(mi)
	return mi


static func paint(colour: Color, rough := 0.55, metal := 0.1) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = rough
	m.metallic = metal
	return m


## Bright enough to bloom.
static func lit(colour: Color, energy: float) -> StandardMaterial3D:
	var m := paint(colour)
	m.emission_enabled = true
	m.emission = colour
	m.emission_energy_multiplier = energy
	return m


func _make_cones(to: Node3D) -> void:
	for band: Array in [[0.19, 0.0, 0.46, "e8622a", 0.0], [0.13, 0.085, 0.13, "f3f1ea", 0.2]]:
		var c := CylinderMesh.new()
		c.bottom_radius = band[0]
		c.top_radius = band[1] if band[1] > 0.0 else 0.035
		c.height = band[2]
		c.radial_segments = 14
		c.material = paint(Color(band[3]), 0.7)
		var at: Array[Transform3D] = []
		for i in 5:
			at.append(Transform3D(Basis.IDENTITY, Vector3(1.9, band[2] / 2 + band[4], i * 2.6 - 3.0)))
		Street.many(to, c, at)


func _make_skip(to: Node3D) -> void:
	var yellow := paint(Color("e0a81c"), 0.5, 0.2)
	var dark := paint(Color("2b3249"), 0.6, 0.3)
	_box(to, Vector3(1.9, 0.1, 3.4), Vector3(0, 0.2, 0), dark)
	for s: float in [-1.0, 1.0]:
		_box(to, Vector3(0.07, 1.25, 4.0), Vector3(s * 0.98, 0.8, 0), yellow, Vector3(0, 0, -s * 0.07))
		_box(to, Vector3(1.96, 1.35, 0.07), Vector3(0, 0.8, s * 1.88), yellow, Vector3(s * 0.32, 0, 0))
		_box(to, Vector3(0.13, 0.1, 4.3), Vector3(s * 1.03, 1.42, 0), dark)
		for z: float in [-1.0, 0.0, 1.0]:
			_box(to, Vector3(0.06, 1.1, 0.12), Vector3(s * 1.03, 0.8, z), dark, Vector3(0, 0, -s * 0.07))
	var fill := Node3D.new()
	to.add_child(fill)
	_fills.append(fill)
	var r := RandomNumberGenerator.new()
	r.seed = hash(to.name)
	for mat: String in ["inside_brick", "rubble", "wood"]:
		var at: Array[Transform3D] = []
		for i in 34:
			var size := Vector3(r.randf_range(0.2, 0.7), r.randf_range(0.08, 0.2), r.randf_range(0.2, 0.5))
			at.append(Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.5, 0.5), r.randf() * TAU, r.randf_range(-0.5, 0.5))).scaled_local(size),
				Vector3(r.randf_range(-0.68, 0.68), r.randf_range(-0.12, 0.14), r.randf_range(-1.45, 1.45))))
		Street.many(fill, Kit.box_mesh(Vector3.ONE, mat), at)


func _make_second_skip(to: Node3D) -> void:
	_make_skip(to)


func _make_cabin(to: Node3D) -> void:
	_hut(to, Color("33507e"))
	_box(to, Vector3(0.06, 1.15, 1.9), Vector3(1.36, 1.75, 1.5), paint(Color("171b29"), 0.7))
	_board = Label3D.new()
	_board.font = SiteTheme.sign_font
	_board.font_size = 64
	_board.pixel_size = 0.0052
	_board.modulate = HI
	_board.outline_size = 0
	_board.line_spacing = -10
	_board.position = Vector3(1.4, 1.75, 1.5)
	_board.rotation.y = PI / 2
	to.add_child(_board)


func _make_office(to: Node3D) -> void:
	_hut(to, Color("d8dce0"))
	_box(to, Vector3(0.05, 3.2, 0.05), Vector3(0, 4.2, -2.6), paint(Color("c9ced4"), 0.3, 0.8))
	_box(to, Vector3(0.03, 0.8, 1.4), Vector3(0, 5.3, -1.87), paint(HI, 0.8))


## A site hut, its long side to the street.
func _hut(to: Node3D, colour: Color) -> void:
	_box(to, Vector3(2.6, 2.4, 6.0), Vector3(0, 1.35, 0), paint(colour, 0.6, 0.2))
	var trim := paint(colour.darkened(0.45), 0.6, 0.2)
	for y: float in [0.12, 2.6]:
		_box(to, Vector3(2.72, 0.16, 6.12), Vector3(0, y, 0), trim)
	for i in 13:
		if absf(i - 9.0) > 2.2 and absf(i - 2.5) > 2.0:
			_box(to, Vector3(0.05, 2.2, 0.1), Vector3(1.31, 1.35, -2.8 + i * 0.467), trim)
	_box(to, Vector3(0.05, 1.95, 0.85), Vector3(1.32, 1.15, -2.1), paint(HI, 0.6))
	_box(to, Vector3(0.05, 0.7, 1.0), Vector3(1.32, 1.7, -0.75), lit(Color("ffc973"), 0.9))


func _make_floodlights(to: Node3D) -> void:
	var pole := paint(Color("8a9098"), 0.4, 0.7)
	_box(to, Vector3(0.9, 0.25, 0.9), Vector3(0, 0.12, 0), paint(Color("8d8c89"), 0.9, 0.0))
	_box(to, Vector3(0.12, 7.0, 0.12), Vector3(0, 3.6, 0), pole)
	_box(to, Vector3(0.1, 0.1, 1.9), Vector3(0, 7.0, 0), pole)
	for z: float in [-0.7, 0.0, 0.7]:
		_box(to, Vector3(0.24, 0.42, 0.52), Vector3(0.1, 7.05, z), paint(Color("22252b"), 0.6, 0.3), Vector3(0, 0, -0.5))
		_box(to, Vector3(0.03, 0.34, 0.44), Vector3(0.225, 6.98, z), lit(Color("fff2cf"), 4.0), Vector3(0, 0, -0.5))


## Mast and jib out of one box, some hundreds of times over: two draws.
func _make_crane(to: Node3D) -> void:
	var bar := BoxMesh.new()
	bar.material = paint(HI, 0.5, 0.25)
	_box(to, Vector3(2.4, 0.5, 2.4), Vector3(0, 0.25, 0), paint(Color("8d8c89"), 0.95, 0.0))
	Street.many(to, bar, _lattice(CRANE_TALL, 1.1, 0.13))
	_jib = Node3D.new()
	_jib.position.y = CRANE_TALL
	_jib.rotation.y = 0.5
	to.add_child(_jib)
	# The same lattice laid on its side: long ahead, short behind.
	var over: Array[Transform3D] = []
	for arm: Array in [[21.0, -PI / 2], [7.0, PI / 2]]:
		for x in _lattice(arm[0], 0.85, 0.1):
			over.append(Transform3D(Basis(Vector3.BACK, arm[1]), Vector3(0, 0.5, 0)) * x)
	Street.many(_jib, bar, over)
	_box(_jib, Vector3(1.4, 1.5, 1.1), Vector3(0.2, -0.3, 1.0), paint(Color("33507e"), 0.3, 0.3))
	_box(_jib, Vector3(2.0, 1.8, 1.0), Vector3(-6.0, -0.6, 0), paint(Color("8d8c89"), 0.95, 0.0))
	_box(_jib, Vector3(0.05, 9.0, 0.05), Vector3(14, -4.5, 0), paint(Color("22252b")))
	_box(_jib, Vector3(0.5, 0.6, 0.5), Vector3(14, -9.2, 0), paint(Color("c8402c"), 0.5, 0.3))
	_box(_jib, Vector3(0.25, 0.25, 0.25), Vector3(20.9, 1.1, 0), lit(Color("ff4a30"), 3.5))


## An upright of four legs, cross braced: a unit box stretched to each bar.
static func _lattice(tall: float, wide: float, thick: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var h := wide / 2
	for x: float in [-h, h]:
		for z: float in [-h, h]:
			out.append(Transform3D(Basis.from_scale(Vector3(thick, tall, thick)), Vector3(x, tall / 2, z)))
	var steps := roundi(tall / wide)
	var up := tall / steps
	var long := Vector2(wide, up).length()
	var lean := atan2(wide, up)
	for i in steps:
		var y := up * (i + 0.5)
		var s := 1.0 if i % 2 else -1.0
		for side: float in [-h, h]:
			out.append(Transform3D(Basis(Vector3.BACK, lean * s) * Basis.from_scale(Vector3(thick, long, thick) * Vector3(0.6, 1, 0.6)), Vector3(0, y, side)))
			out.append(Transform3D(Basis(Vector3.RIGHT, lean * s) * Basis.from_scale(Vector3(thick, long, thick) * Vector3(0.6, 1, 0.6)), Vector3(side, y, 0)))
	return out
