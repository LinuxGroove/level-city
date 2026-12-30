class_name Mats
extends RefCounted
## Every material in the game, by the name the models give it. The packs come
## from different hands (textured, flat coloured, a shared palette), so this is
## where they're brought to one look.

const CITY := "res://assets/city/materials/%s.tres"
const PROPS := "res://assets/props/T_%s_%s.webp"
const NATURE := "res://assets/nature/%s.webp"

## Flat colours: colour, roughness, metallic.
const FLAT := {
	"wood": ["8a5f3c", 0.75, 0.0], "woodDark": ["5d3d27", 0.75, 0.0], "metal": ["9aa0a5", 0.45, 0.35],
	"metalLight": ["d9dcdc", 0.5, 0.0], "metalMedium": ["b3b8ba", 0.45, 0.25], "metalDark": ["3c4145", 0.5, 0.4],
	"carpetWhite": ["e9e6df", 0.35, 0.0], "_defaultMat": ["dfdcd4", 0.4, 0.0],
	"Wood": ["6b4a32", 0.95, 0.0], "LightWood": ["b98f5f", 0.9, 0.0], "Green": ["5b7a3c", 0.95, 0.0],
	"Grey": ["8d8c89", 0.95, 0.0], "Black": ["3b3c3f", 0.95, 0.0], "White": ["c9c8c2", 0.9, 0.0],
	"Red": ["a8322b", 0.6, 0.0], "Pole": ["7c8387", 0.5, 0.6], "Green.002": ["2f3d3a", 0.5, 0.5],
	"handle": ["9a6a3c", 0.7, 0.0], "grip": ["22252b", 0.9, 0.0], "iron": ["4a4e55", 0.55, 0.75], "steel": ["aeb5bc", 0.46, 0.85],
	"hands": ["d6a184", 0.65, 0.0], "gloves": ["8b8578", 0.9, 0.0], "forearms": ["e0762a", 0.9, 0.0], "sleeves": ["e0762a", 0.9, 0.0],
	"jacket": ["e08a1e", 0.8, 0.0], "trousers": ["2f3850", 0.9, 0.0], "boots": ["4a3323", 0.7, 0.0], "head": ["c98f70", 0.65, 0.0],
	"MI_Hair_1": ["3a2a20", 0.9, 0.0], "MI_Hair_2": ["55311f", 0.9, 0.0], "MI_Eyes": ["1d1a18", 0.2, 0.0],
	"MI_Ornaments": ["55504a", 0.6, 0.6],
	"plaster": ["cfc3ac", 0.92, 0.0], "plaster_blue": ["9fb0b6", 0.92, 0.0], "plaster_green": ["a9b394", 0.92, 0.0],
	"plaster_rose": ["c9a597", 0.92, 0.0], "skirting": ["ece6d8", 0.6, 0.0],
	"inside_wood": ["c49a68", 0.9, 0.0], "inside_ceramic": ["e3ded2", 0.8, 0.0], "inside_glass": ["bcd3d6", 0.15, 0.0],
	"inside_paper": ["e8dfc8", 0.95, 0.0], "inside_circuit": ["3c5c46", 0.7, 0.1], "inside_metal": ["7b8085", 0.5, 0.6],
	"inside_rock": ["8f8b84", 0.95, 0.0], "paving": ["a39d92", 0.95, 0.0], "yard": ["66686b", 0.95, 0.0],
	"gun_DarkWood": ["4a3222", 0.6, 0.0], "gun_DarkMetal": ["33363b", 0.4, 0.7], "gun_Metal": ["6d7278", 0.35, 0.8],
	"gun_Wood": ["6b4a30", 0.6, 0.0], "gun_Green": ["4e5a3c", 0.7, 0.0], "gun_Grey": ["74787c", 0.5, 0.4], "gun_Glass": ["1b2c3a", 0.1, 0.5],
	"gun_LightMetal": ["9aa0a6", 0.3, 0.85], "gun_Black": ["17181b", 0.55, 0.3], "gun_Black2": ["24262a", 0.6, 0.2],
	"inside_brick": ["9a5b45", 0.95, 0.0], "rubble": ["a08a78", 0.95, 0.0], "earth": ["6d5a42", 1.0, 0.0],
	"hivis": ["ffc42e", 0.7, 0.0],
	"gnome_blue": ["2f6fa8", 0.6, 0.0], "lamp_iron": ["2f3d3a", 0.5, 0.5], "DarkGrey": ["3a3d40", 0.6, 0.2], "Yellow": ["e0a526", 0.6, 0.0],
	"Stone": ["8a857b", 0.95, 0.0], "carpet": ["7d3f3a", 0.95, 0.0], "MI_Banner": ["b8452f", 0.9, 0.0], "bronze": ["9c6b3a", 0.35, 0.8],
	"chimney": ["8f4f3c", 0.95, 0.0], "concrete": ["98958d", 0.95, 0.0], "charge": ["c8452f", 0.6, 0.0],
}

## The leaves come white, to be coloured here.
const TINT := {"Leaves_NormalTree": "86a63f", "Leaves_Pine": "56803f"}

## The upper storeys of the big buildings: wall, trim, glass, how much of it is
## glass across and up, and how metal it looks.
const FACADES := {
	"facade_stone": ["cfc3a8", "9d927a", "2a3a47", Vector2(0.5, 0.62), 0.0], "facade_steel": ["8d98a0", "5d666d", "20303d", Vector2(0.78, 0.6), 0.7],
	"facade_glass": ["3f5566", "2c3b47", "3b6277", Vector2(0.92, 0.84), 0.8], "facade_dark": ["3a3f46", "272b30", "4d6470", Vector2(0.7, 0.8), 0.8],
	"facade_shed": ["8a5a48", "5e6468", "31424e", Vector2(0.86, 0.7), 0.0],
}

static var _cache := {}


static func of(name: String) -> Material:
	if not _cache.has(name):
		_cache[name] = _make(name)
	return _cache[name]


## The name a material was made under.
static func name_of(m: Material) -> String:
	var k: Variant = _cache.find_key(m)
	return k if k else ""


## A tool's material with this many tune-ups fitted: hi-vis tape on the grip,
## then a painted handle, then a polished head, then a gilded one.
static func tuned(name: String, fitted: int) -> Material:
	var step: int = {"grip": 1, "gun_Black": 1, "gloves": 1, "gun_Black2": 2, "handle": 2, "gun_DarkWood": 2, "iron": 3, "gun_DarkMetal": 3, "steel": 3, "gun_Metal": 3, "gun_LightMetal": 3}.get(name, 9)
	if fitted < step:
		return of(name)
	var key := "%s+%d" % [name, fitted]
	if not _cache.has(key):
		var m := _flat(name)
		if name == "gloves":
			m.albedo_color = Color([ "c9a23a", "d8742c", "3d5a8c", "2b2f3d"][fitted - 1])
		elif step == 1:
			m.albedo_color = Color("ffc42e")
			m.roughness = 0.7
		elif step == 2:
			m.albedo_color = Color("29406b")
			m.roughness = 0.35
		else:
			m.albedo_color = Color("e9b44a") if fitted >= 4 and name in ["steel", "iron", "gun_Metal", "gun_LightMetal"] else m.albedo_color.lerp(Color("e4e9ee"), 0.6)
			m.roughness = 0.38
			m.metallic = 0.95
		_cache[key] = m
	return _cache[key]


static func _make(name: String) -> Material:
	if name.begins_with("MI_Trim_") and name.get_slice("_", 2) in ["Furniture", "Metal", "Cloth", "Props"]:
		return _orm("Trim_" + name.get_slice("_", 2), name.ends_with("_Vertex"))
	if FACADES.has(name):
		return _facade(FACADES[name], 1.5 if name == "facade_shed" else 3.4)
	if name == "MI_InteriorRoof":
		return _mottled("plaster")    # The kit's ceilings are bare brick.
	if ResourceLoader.exists(CITY % name):
		return load(CITY % name)
	if name.begins_with("Bark") or name in ["Leaves", "Leaves_NormalTree", "Leaves_TwistedTree", "Leaves_Pine", "Flowers", "Grass"]:
		return _plant(name)
	match name:
		"MI_Glass", "glass", "colormap", "Glass.002", "Glass", "material-glass":
			return _glass(Color(0.72, 0.86, 0.9, 0.28) if name != "colormap" else Color(0.82, 0.93, 0.95, 0.42))
		"MI_FakeInterior":
			var m := StandardMaterial3D.new()
			m.albedo_color = Color("1f262d")
			m.roughness = 0.12
			m.metallic = 0.3
			return m
		"lamp":
			var m := _flat("carpetWhite")
			m.albedo_color = Color("f2dcae")
			return m
		"Light.002", "Light":
			var m := _flat("carpetWhite")
			m.albedo_color = Color("fff3d0")
			return m
		"market", "arcade", "suburb", "shops", "roads", "industry", "factory":
			var m := StandardMaterial3D.new()
			m.albedo_texture = load("res://assets/things/%s.webp" % name)
			m.roughness = 0.6
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			return m
		"Rocks":
			var m := StandardMaterial3D.new()
			m.albedo_texture = load(NATURE % "Rocks")
			m.roughness = 0.95
			return m
		"van":
			var m := StandardMaterial3D.new()
			m.albedo_texture = load("res://assets/street/cars.webp")
			m.roughness = 0.45
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			return m
	if name.begins_with("plaster") or name in ["wood", "woodDark", "carpetWhite", "Grey", "Black", "White", "rubble", "earth", "inside_brick", "Wood", "paving", "yard", "chimney", "concrete", "Stone"]:
		return _mottled(name)
	if not FLAT.has(name):
		push_warning("No material called " + name)
		return _flat("metalMedium")
	return _flat(name)


static func _facade(f: Array, storey: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://game/world/facade.gdshader")
	m.set_shader_parameter("wall", Color(f[0]))
	m.set_shader_parameter("trim", Color(f[1]))
	m.set_shader_parameter("glass", Color(f[2]))
	m.set_shader_parameter("pane", f[3])
	m.set_shader_parameter("metal", f[4])
	m.set_shader_parameter("bay", Vector2(2.0, storey))
	return m


static func _flat(name: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(FLAT[name][0])
	m.roughness = FLAT[name][1]
	m.metallic = FLAT[name][2]
	return m


## A flat colour with a little dirt and unevenness in the surface, laid on by
## position, so the untextured models sit with the textured ones.
static func _mottled(name: String) -> StandardMaterial3D:
	var m := _flat(name)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = name in ["Grey", "Black", "White", "earth", "paving", "yard"]
	m.uv1_scale = Vector3.ONE * (0.35 if name in ["Grey", "Black", "White", "earth", "paving", "yard"] or name.begins_with("plaster") else 1.4)
	m.albedo_texture = _noise_texture()
	return m


static func _noise_texture() -> Texture2D:
	if not _cache.has("*noise"):
		var n := FastNoiseLite.new()
		n.seed = 5
		n.frequency = 0.012
		n.fractal_octaves = 5
		var img := n.get_seamless_image(256, 256)
		for y in 256:
			for x in 256:
				var v := 0.84 + 0.2 * img.get_pixel(x, y).r
				img.set_pixel(x, y, Color(v, v, v))
		img.generate_mipmaps()
		_cache["*noise"] = ImageTexture.create_from_image(img)
	return _cache["*noise"]


static func _orm(set_name: String, vertex: bool) -> ORMMaterial3D:
	var m := ORMMaterial3D.new()
	m.albedo_texture = load(PROPS % [set_name, "BaseColor"])
	m.orm_texture = load(PROPS % [set_name, "ORM"])
	m.normal_enabled = true
	m.normal_texture = load(PROPS % [set_name, "Normal"])
	m.vertex_color_use_as_albedo = vertex
	return m


static func _plant(name: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var file: String = {"Leaves_TwistedTree": "Leaves", "Leaves_Pine": "Leaf_Pine"}.get(name, name)
	m.albedo_texture = load(NATURE % file)
	m.roughness = 0.95
	if not name.begins_with("Bark"):
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.4
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.backlight_enabled = true
		m.backlight = Color(0.25, 0.32, 0.12)
		m.albedo_color = Color(TINT.get(name, "ffffff"))
	return m


static func _glass(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.metallic = 0.2
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
