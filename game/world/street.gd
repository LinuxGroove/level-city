class_name Street
extends Node3D
## A district's streets with a road joining them, the gardens or the paving,
## the trees that stay, and the city on the skyline. Everything but the
## buildings, which Site puts on their lots.
##
## Maple Court is three streets of twenty houses. Market Row is four of
## sixteen shops, in pairs, brick to brick, with a gap between pairs so that
## every shop's glass side can be seen.

const PLACES := [
	{"a_side": 10, "streets": 3, "east": 60.0},
	{"a_side": 8, "streets": 4, "east": 108.0},
]
const PITCH := 12.0
## Middle to middle of two pairs of shops, and of the shops in a pair.
const PAIRS := 42.0
const PAIR := 17.0
const APART := 60.0
const SETBACK := 15.0
## The tile's pavement is this far up its own model.
const TILE := Vector3(6, 3, 6)
const TILE_DROP := -0.45
const KERB := 0.15
const START := -60.0
const WEST := -76.0
const NORTH := -33.0

var place := 0


static func streets(place_in: int) -> int:
	return PLACES[place_in].streets


## What the hoarding goes round, seen from above.
static func bounds(place_in: int) -> Rect2:
	return Rect2(WEST, NORTH, PLACES[place_in].east + 2.0 - WEST, (streets(place_in) - 1) * APART + 33.0 - NORTH)


## Where a lot is.
static func lot_xform(place_in: int, number: int) -> Transform3D:
	var row: int = PLACES[place_in].a_side * 2
	@warning_ignore("integer_division")
	var street := number / row
	var south := number % 2 == 1
	@warning_ignore("integer_division")
	var i := number % row / 2
	var x := START + PITCH * (i + 0.5)
	if place_in == 1:
		@warning_ignore("integer_division")
		x = START + PAIRS * (i / 2 + 0.5) + PAIR * (i % 2 - 0.5)
	return Transform3D(Basis(Vector3.UP, PI if south else 0.0), Vector3(x, 0, street * APART + (SETBACK if south else -SETBACK)))


## The spot by the kerb nearest to `point`, facing along the street.
static func parking_near(place_in: int, point: Vector3) -> Transform3D:
	var z := clampf(roundf(point.z / APART), 0, streets(place_in) - 1) * APART
	return Transform3D(Basis(Vector3.UP, PI / 2), Vector3(clampf(point.x, -56, PLACES[place_in].east - 8.0), -KERB, z + 0.7))


func _ready() -> void:
	_sky()
	_ground()
	_roads()
	if place == 0:
		_planting()
	else:
		_market()
	_hoarding()
	_skyline()


func _sky() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -38, 0)
	sun.light_color = Color("fff0d8")
	sun.light_energy = 1.55
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 95.0
	sun.directional_shadow_split_1 = 0.08
	sun.directional_shadow_blend_splits = true
	sun.shadow_normal_bias = 1.2
	add_child(sun)
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color("4f86bd")
	mat.sky_horizon_color = Color("c9d8e0")
	mat.ground_horizon_color = Color("c0c6c4")
	mat.ground_bottom_color = Color("6f7568")
	mat.sun_angle_max = 12.0
	var sky := Sky.new()
	sky.sky_material = mat
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_sky_contribution = 0.55
	e.ambient_light_color = Color("cdbfa8")
	e.ambient_light_energy = 0.85
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_white = 5.0
	e.tonemap_exposure = 1.25
	e.ssao_enabled = true
	e.ssao_radius = 0.8
	e.ssao_intensity = 1.6
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = Color("c3d0d6")
	e.fog_depth_begin = 60.0
	e.fog_depth_end = 900.0
	e.fog_density = 0.75
	e.fog_sky_affect = 0.0
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.12
	e.adjustment_contrast = 1.04
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)


func _ground() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	add_child(body)
	Kit.box_shape(body, Vector3(500, 2, 500), Vector3(0, -1 - KERB, 90))
	var east: float = PLACES[place].east
	var last := (streets(place) - 1) * APART
	var rows := [[-140.0, -2.0]]
	for s in streets(place) - 1:
		rows.append([s * APART + 2.0, (s + 1) * APART - 2.0])
	rows.append([last + 2.0, last + 140.0])
	for r: Array in rows:
		for c: Array in [[-140.0, -68.0], [-64.0, east + 80.0]]:
			_slab(body, c[0], c[1], r[0], r[1])
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color("60793f")
	grass.albedo_texture = Mats._noise_texture()
	grass.uv1_triplanar = true
	grass.uv1_world_triplanar = true
	grass.uv1_scale = Vector3.ONE * 0.22
	grass.roughness = 1.0
	var paved := 39.0 if place == 1 else 0.0    # How far the paving goes past the end streets.
	var quads := [Rect2(-700, -700, 1500, 694 - paved), Rect2(-700, last + 6 + paved, 1500, 700),
		Rect2(-700, -6 - paved, 628, last + 12 + paved * 2), Rect2(east, -6 - paved, 700, last + 12 + paved * 2)]
	if place == 0:
		for s in streets(place) - 1:
			quads.append(Rect2(START, s * APART + 6, east - START, 48))
	else:
		for s in streets(place):
			for side: float in [-1.0, 1.0]:
				# Paving to the backs of the shops, then the yards.
				_flat(Rect2(START, s * APART + (6.0 if side > 0.0 else -21.5), east - START, 15.5), "paving")
				_flat(Rect2(START, s * APART + (21.5 if side > 0.0 else -45.0), east - START, 23.5 if side < 0.0 or s == streets(place) - 1 else 15.0), "yard")
	for q: Rect2 in quads:
		var m := PlaneMesh.new()
		m.size = q.size
		m.material = grass
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.position = Vector3(q.get_center().x, -0.01, q.get_center().y)
		add_child(mi)


func _flat(q: Rect2, mat: String) -> void:
	var m := PlaneMesh.new()
	m.size = q.size
	m.material = Mats.of(mat)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = Vector3(q.get_center().x, -0.008 if mat == "paving" else -0.012, q.get_center().y)
	add_child(mi)


## A block of pavement and gardens, with a kerb you can walk up.
func _slab(body: StaticBody3D, x0: float, x1: float, z0: float, z1: float) -> void:
	var pts := PackedVector3Array()
	for x: float in [x0, x1]:
		for z: float in [z0, z1]:
			var out := Vector3(-0.25 if x == x0 else 0.25, 0, -0.25 if z == z0 else 0.25)
			pts.append(Vector3(x, 0, z))
			pts.append(Vector3(x, -KERB, z) + out)
	var s := ConvexPolygonShape3D.new()
	s.points = pts
	var c := CollisionShape3D.new()
	c.shape = s
	body.add_child(c)


func _roads() -> void:
	var straight: Array[Transform3D] = []
	var cross: Array[Transform3D] = []
	var across := Basis(Vector3.UP, PI / 2).scaled(TILE)
	var plain := Basis.IDENTITY.scaled(TILE)
	var tiles := roundi((PLACES[place].east - START) / PITCH)
	for s in streets(place):
		cross.append(Transform3D(plain, Vector3(-66, TILE_DROP, s * APART)))
		for i in tiles:
			straight.append(Transform3D(plain, Vector3(-54 + PITCH * i, TILE_DROP, s * APART)))
		if s < streets(place) - 1:
			for i in 4:
				straight.append(Transform3D(across, Vector3(-66, TILE_DROP, s * APART + 12 * (i + 1))))
	many(self, Kit.mesh("res://assets/street/Street_Straight.obj"), straight)
	many(self, Kit.mesh("res://assets/street/Street_4Way.obj"), cross)
	var lamps: Array[Transform3D] = []
	var covers: Array[Transform3D] = []
	for s in streets(place):
		@warning_ignore("integer_division")
		for i in tiles / 2:
			for side: float in [-1.0, 1.0]:
				var at := Vector3(-48 + 24 * i + 12 * (side + 1) / 2, 0, s * APART + side * 2.7)
				lamps.append(Transform3D(Basis(Vector3.UP, PI / 2).scaled(Vector3.ONE * 4.6), at))
				_post(at, 0.14)
			covers.append(Transform3D(Basis.IDENTITY, Vector3(-44 + 24 * i, -KERB + 0.005, s * APART - 0.9)))
	many(self, Kit.mesh("res://assets/street/Streetlight_Double.obj"), lamps)
	many(self, Kit.city("Prop_ManholeCover"), covers)


func _planting() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 12
	var trees := {}
	var tufts: Array[Transform3D] = []
	var flowers: Array[Transform3D] = []
	var hedge: Array[Transform3D] = []
	const HOUSES_A_SIDE := 10
	for s in streets(place):
		for i in HOUSES_A_SIDE + 1:
			for side: float in [-1.0, 1.0]:
				var x := -60.0 + PITCH * i
				var at := Vector3(x, 0, s * APART + side * 5.0)
				if i > 0 and i < HOUSES_A_SIDE:
					var kind: String = ["CommonTree_1", "CommonTree_3", "CommonTree_5"][r.randi() % 3]
					if not trees.has(kind):
						trees[kind] = [] as Array[Transform3D]
					trees[kind].append(_spun(at, r, 0.68, 0.86))
					_post(at, 0.22)
				for k in 6:
					hedge.append(_spun(Vector3(x, -0.05, s * APART + side * (21.8 + k * 1.35)), r, 0.62, 0.78))
		for i in 2400:
			var side := -1.0 if i % 2 else 1.0
			var x := r.randf_range(-59.5, 59.5)
			var near := absf(fposmod(x + 60.0, PITCH) - PITCH / 2)
			var z := r.randf_range(6.4, 29.5)
			if near < 4.6 and z < 21.6 and (z > 8.6 or near < 3.6 and near > 1.4):
				continue
			tufts.append(_spun(Vector3(x, 0, s * APART + side * z), r, 0.12, 0.26))
		for i in 90:
			var x := -54.0 + PITCH * (r.randi() % HOUSES_A_SIDE) + (r.randf_range(4.4, 5.6) if r.randf() < 0.5 else r.randf_range(-5.6, -4.4))
			flowers.append(_spun(Vector3(x, 0, s * APART + (1.0 if r.randf() < 0.5 else -1.0) * r.randf_range(9.5, 20)), r, 0.22, 0.4))
	for kind: String in trees:
		many(self, Kit.nature(kind), trees[kind])
	many(self, Kit.nature("Grass_Common_Short"), tufts, 70.0)
	many(self, Kit.nature("Flower_3_Group"), flowers, 80.0)
	many(self, Kit.nature("Bush_Common"), hedge)


## Market Row: trees in the pavement, planters by the gaps, and weeds coming up
## through the yards.
func _market() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 21
	var trees: Array[Transform3D] = []
	var weeds: Array[Transform3D] = []
	var bushes: Array[Transform3D] = []
	var planters: Array[Transform3D] = []
	var east: float = PLACES[place].east
	for s in streets(place):
		for side: float in [-1.0, 1.0]:
			for i in 5:
				# At the gaps between pairs, clear of anybody's glass.
				var at := Vector3(clampf(START + PAIRS * i, START + 2.0, east - 2.0), 0, s * APART + side * 7.4)
				trees.append(_spun(at, r, 0.62, 0.78))
				_post(at, 0.22)
				for k: float in [-1.6, 1.6]:
					var b := Vector3(at.x + k, 0, s * APART + side * 11.5)
					if b.x > START and b.x < east:
						planters.append(Transform3D(Basis.IDENTITY, b + Vector3(0, 0.2, 0)))
						bushes.append(_spun(b + Vector3(0, 0.3, 0), r, 0.3, 0.4))
			for i in 260:
				weeds.append(_spun(Vector3(r.randf_range(START, east), 0, s * APART + side * r.randf_range(22, 29.5)), r, 0.12, 0.34))
	many(self, Kit.nature("CommonTree_3"), trees)
	many(self, Kit.nature("Grass_Common_Short"), weeds, 70.0)
	many(self, Kit.nature("Bush_Common"), bushes)
	many(self, Kit.box_mesh(Vector3(1.1, 0.55, 1.1), "Grey"), planters)


## The hoarding round the whole job, and what stops you walking off it.
func _hoarding() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD | Layers.PROTECTED
	body.collision_mask = 0
	add_child(body)
	var round_it := bounds(place)
	var mid := Vector3(round_it.get_center().x, 0, round_it.get_center().y)
	var size := Vector3(round_it.size.x, 0, round_it.size.y)
	var south := round_it.end.y
	var east := round_it.end.x
	for w: Array in [[Vector3(size.x, 2.2, 0.08), Vector3(mid.x, 1.0, NORTH)], [Vector3(size.x, 2.2, 0.08), Vector3(mid.x, 1.0, south)],
			[Vector3(0.08, 2.2, size.z), Vector3(WEST, 1.0, mid.z)], [Vector3(0.08, 2.2, size.z), Vector3(east, 1.0, mid.z)]]:
		Kit.box_shape(body, w[0] + Vector3(0.3, 12, 0.3), w[1] + Vector3(0, 6, 0))
		for band: Array in [[1.7, 0.95, "2b3f63"], [0.36, 2.02, "ffc42e"]]:
			var m := BoxMesh.new()
			m.size = Vector3(w[0].x, band[0], w[0].z)
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(band[2])
			mat.roughness = 0.8
			m.material = mat
			var mi := MeshInstance3D.new()
			mi.mesh = m
			mi.position = Vector3(w[1].x, band[1], w[1].z)
			add_child(mi)


## The rest of Saltmere, and the hill everyone moved to.
func _skyline() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 334
	var at: Array[Transform3D] = []
	for i in 420:
		var a := r.randf_range(-0.35, PI + 0.5)
		var d := r.randf_range(150, 640)
		var tall := remap(d, 130, 620, 9, 46) * r.randf_range(0.6, 1.4)
		if d > 380 and r.randf() < 0.3:
			tall *= r.randf_range(1.8, 3.2)
		var w := r.randf_range(12, 26)
		at.append(Transform3D(Basis(Vector3.UP, r.randf_range(-0.1, 0.1)).scaled(Vector3(w, tall, r.randf_range(12, 26))),
			Vector3(cos(a) * d * 1.05, tall / 2, 60 - sin(a) * d)))
	var box := BoxMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://game/world/skyline.gdshader")
	box.material = mat
	many(self, box, at)
	var hill := SphereMesh.new()
	hill.radius = 1.0
	hill.height = 1.0
	hill.is_hemisphere = true
	hill.radial_segments = 48
	var green := StandardMaterial3D.new()
	green.albedo_color = Color("6d8a58")
	green.roughness = 1.0
	hill.material = green
	var hills: Array[Transform3D] = []
	for h: Array in [[Vector3(-520, -6, 420), Vector3(330, 105, 240)], [Vector3(-760, -6, 160), Vector3(300, 80, 260)],
			[Vector3(-180, -6, 700), Vector3(420, 60, 200)], [Vector3(420, -6, 760), Vector3(500, 46, 220)]]:
		hills.append(Transform3D(Basis.from_scale(h[1]), h[0]))
	many(self, hill, hills)
	# New Saltmere, small and white on its slope.
	var town: Array[Transform3D] = []
	for i in 70:
		var p := Vector2(r.randfn(0, 80), r.randfn(0, 34))
		var rel := Vector2(p.x / 330.0, (p.y - 70) / 240.0)
		town.append(Transform3D(Basis.from_scale(Vector3(9, 7, 9)), Vector3(-520 + p.x, -6 + 105 * sqrt(maxf(0, 1 - rel.length_squared())) + 2, 420 + p.y - 70)))
	many(self, Kit.box_mesh(Vector3.ONE, "skirting"), town)


func _post(at: Vector3, radius: float) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = Layers.WORLD | Layers.PROTECTED
	b.collision_mask = 0
	b.set_meta("protected", true)
	var c := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = radius
	s.height = 4.0
	c.shape = s
	c.position.y = 2.0
	b.add_child(c)
	b.position = at
	add_child(b)


static func _spun(at: Vector3, r: RandomNumberGenerator, small: float, large: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(small, large)), at)


static func many(parent: Node3D, m: Mesh, at: Array[Transform3D], seen_to := 0.0) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	if seen_to > 0.0:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
