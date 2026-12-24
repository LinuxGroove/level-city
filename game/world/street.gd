class_name Street
extends Node3D
## Maple Court: three streets of twenty houses with a road joining them, the
## gardens, the trees that stay, and the city on the skyline. Everything but
## the houses, which Site puts on their lots.

const HOUSES_A_SIDE := 10
const PITCH := 12.0
const STREETS := 3
const APART := 60.0
const SETBACK := 15.0
## The tile's pavement is this far up its own model.
const TILE := Vector3(6, 3, 6)
const TILE_DROP := -0.45
const KERB := 0.15
const WEST := -76.0
const EAST := 62.0
const NORTH := -33.0
const SOUTH := 153.0


## Where a Maple Court lot is.
static func lot_xform(number: int) -> Transform3D:
	@warning_ignore("integer_division")
	var street := number / (HOUSES_A_SIDE * 2)
	var i := number % (HOUSES_A_SIDE * 2)
	@warning_ignore("integer_division")
	var x := -54.0 + PITCH * (i / 2)
	var south := i % 2 == 1
	return Transform3D(Basis(Vector3.UP, PI if south else 0.0), Vector3(x, 0, street * APART + (SETBACK if south else -SETBACK)))


## The spot by the kerb nearest to `point`, facing along the street.
static func parking_near(point: Vector3) -> Transform3D:
	var z := clampf(roundf(point.z / APART), 0, STREETS - 1) * APART
	return Transform3D(Basis(Vector3.UP, PI / 2), Vector3(clampf(point.x, -56, 52), -KERB, z + 0.7))


func _ready() -> void:
	_sky()
	_ground()
	_roads()
	_planting()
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
	Kit.box_shape(body, Vector3(400, 2, 400), Vector3(0, -1 - KERB, 60))
	var rows := [[-140.0, -2.0], [2.0, 58.0], [62.0, 118.0], [122.0, 260.0]]
	for r: Array in rows:
		for c: Array in [[-140.0, -68.0], [-64.0, 140.0]]:
			_slab(body, c[0], c[1], r[0], r[1])
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color("60793f")
	grass.albedo_texture = Mats._noise_texture()
	grass.uv1_triplanar = true
	grass.uv1_world_triplanar = true
	grass.uv1_scale = Vector3.ONE * 0.22
	grass.roughness = 1.0
	var quads := [Rect2(-60, 6, 120, 48), Rect2(-60, 66, 120, 48), Rect2(-700, -700, 1500, 694), Rect2(-700, 126, 1500, 700),
		Rect2(-700, -6, 628, 132), Rect2(60, -6, 700, 132)]
	for q: Rect2 in quads:
		var m := PlaneMesh.new()
		m.size = q.size
		m.material = grass
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.position = Vector3(q.get_center().x, -0.01, q.get_center().y)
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
	for s in STREETS:
		cross.append(Transform3D(plain, Vector3(-66, TILE_DROP, s * APART)))
		for i in HOUSES_A_SIDE:
			straight.append(Transform3D(plain, Vector3(-54 + PITCH * i, TILE_DROP, s * APART)))
		if s < STREETS - 1:
			for i in 4:
				straight.append(Transform3D(across, Vector3(-66, TILE_DROP, s * APART + 12 * (i + 1))))
	many(self, Kit.mesh("res://assets/street/Street_Straight.obj"), straight)
	many(self, Kit.mesh("res://assets/street/Street_4Way.obj"), cross)
	var lamps: Array[Transform3D] = []
	var covers: Array[Transform3D] = []
	for s in STREETS:
		for i in 5:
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
	for s in STREETS:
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


## The hoarding round the whole job, and what stops you walking off it.
func _hoarding() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD | Layers.PROTECTED
	body.collision_mask = 0
	add_child(body)
	var mid := Vector3((WEST + EAST) / 2, 0, (NORTH + SOUTH) / 2)
	var size := Vector3(EAST - WEST, 0, SOUTH - NORTH)
	for w: Array in [[Vector3(size.x, 2.2, 0.08), Vector3(mid.x, 1.0, NORTH)], [Vector3(size.x, 2.2, 0.08), Vector3(mid.x, 1.0, SOUTH)],
			[Vector3(0.08, 2.2, size.z), Vector3(WEST, 1.0, mid.z)], [Vector3(0.08, 2.2, size.z), Vector3(EAST, 1.0, mid.z)]]:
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
