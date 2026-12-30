class_name Fx
extends Node3D
## Dust, sparks, money and noise. One in the world at a time (Fx.at).

const SOUNDS := {
	"glass": ["impactGlass_light", "impactGlass_medium"], "ceramic": ["impactPlate_light", "impactPlate_medium", "impactGlass_medium"],
	"wood": ["impactWood_medium", "impactPlank_medium", "impactWood_heavy"], "metal": ["impactMetal_medium", "impactTin_medium"],
	"brick": ["impactMining", "stoneHit"], "plaster": ["impactSoft_heavy", "impactMining"], "paper": ["impactSoft_medium"],
	"bounce": ["impactGeneric_light"], "punch": ["impactPunch_medium"], "swing": ["woosh"], "money": ["chips-stack-"],
	"collapse": ["stonesHit", "impactMining", "stoneDragHit"], "buy": ["confirmation"], "pistol": ["pistol"], "shotgun": ["shotgun"], "assault_rifle": ["rifle"], "long_rifle": ["long_rifle"], "blast": ["blast"],
	"grind": ["grind"], "knock": ["knock"], "ram": ["ram"], "arm": ["arm"], "reload": ["reload"], "no": ["error"],
	"step_wood": ["footstep_wood"], "step_concrete": ["footstep_concrete"], "step_grass": ["footstep_grass"],
}
const PLAYERS := 14
## Numbers in the air at once. The oldest gives way.
const NUMBERS := 36
## What flies off each material when it's hit: colour, how it shines (sparks
## bloom), how many, how big.
const CHIPS := {
	"glass": ["d6f0f5", 0.0, 16, 0.6], "ceramic": ["efe9dc", 0.0, 14, 0.7], "wood": ["b07d4c", 0.0, 14, 0.9], "metal": ["ffb45a", 5.0, 18, 0.45],
	"brick": ["a5563d", 0.0, 18, 1.0], "plaster": ["ddd2bd", 0.0, 14, 0.9], "paper": ["efe6d2", 0.0, 12, 1.1], "cheer": ["ffc42e", 1.6, 34, 0.9],
}
const CHIP_SETS := 14

static var at: Fx
static var _files := {}

var _players: Array[AudioStreamPlayer3D] = []
var _next := 0
var _dust: Array[GPUParticles3D] = []
var _next_dust := 0
var _chips: Array[GPUParticles3D] = []
var _next_chips := 0
var _numbers: Array[Dictionary] = []
var _next_number := 0
var _sparks: GPUParticles3D


func _enter_tree() -> void:
	at = self


func _exit_tree() -> void:
	if at == self:
		at = null


func _ready() -> void:
	for i in PLAYERS:
		var p := AudioStreamPlayer3D.new()
		p.bus = &"SFX"
		p.unit_size = 6.0
		p.max_distance = 90.0
		add_child(p)
		_players.append(p)
	for i in 10:
		var d := _make_dust()
		add_child(d)
		_dust.append(d)
	for i in CHIP_SETS:
		var c := _make_chips()
		add_child(c)
		_chips.append(c)
	for i in NUMBERS:
		_numbers.append({"label": _make_number(), "age": INF, "life": 1.0, "from": Vector3.ZERO, "way": Vector3.ZERO, "size": 1.0})
	_sparks = _make_sparks()
	add_child(_sparks)


## One of the recordings for `kind`, at random.
static func sample(kind: String) -> AudioStream:
	if not _files.has(kind):
		var found: Array[AudioStream] = []
		for f in ResourceLoader.list_directory("res://assets/audio"):
			for stem: String in SOUNDS.get(kind, []):
				if f.begins_with(stem) and (f.ends_with(".ogg") or f.ends_with(".wav")):
					found.append(load("res://assets/audio/" + f))
		_files[kind] = found
	return null if _files[kind].is_empty() else _files[kind].pick_random()


## The sound a catalogue material makes.
static func sound_for(material: String) -> String:
	if SOUNDS.has(material):
		return material
	return {"stone": "brick", "concrete": "brick", "masonry": "brick", "soft": "paper", "electronics": "metal"}.get(material, "wood")


func play(kind: String, where: Vector3, db := 0.0, pitch := 1.0) -> void:
	var s := sample(kind)
	if s == null:
		return
	var p := _players[_next]
	_next = (_next + 1) % PLAYERS
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch * randf_range(0.93, 1.07)
	p.global_position = where
	p.play()


func dust(where: Vector3, size := 1.0, colour := Color("cbbda6")) -> void:
	var d := _dust[_next_dust]
	_next_dust = (_next_dust + 1) % _dust.size()
	d.global_position = where
	# The particles are in world space, so scaling the emitter wouldn't size them.
	var m := d.process_material as ParticleProcessMaterial
	m.scale_min = 0.45 * size
	m.scale_max = 1.0 * size
	m.emission_box_extents = Vector3(0.22, 0.2, 0.22) * size
	m.initial_velocity_max = minf(size, 3.0)
	m.color = Color(colour, 0.5 if size < 2.0 else 0.95)
	d.lifetime = 0.9 if size < 2.0 else 3.6
	d.restart()


## What a grinder throws off metal.
func sparks(where: Vector3, out: Vector3) -> void:
	_sparks.global_position = where
	(_sparks.process_material as ParticleProcessMaterial).direction = (out + Vector3.UP * 0.6).normalized()
	_sparks.emitting = true
	_sparks.restart()


## A shot leaving the muzzle: a short, soft flash.
func flash(where: Vector3) -> void:
	var o := OmniLight3D.new()
	o.light_color = Color("ffd9a0")
	o.light_energy = 1.6
	o.omni_range = 5.0
	add_child(o)
	o.global_position = where
	var t := o.create_tween()
	t.tween_property(o, "light_energy", 0.0, 0.09)
	t.tween_callback(o.queue_free)


func money(where: Vector3, amount: float, clean: bool, chain: float) -> void:
	_number(where, "+" + Num.money(amount) + ("  clean break!" if clean else ""), Color("ffe27a") if clean else Color("ffc42e"),
		1.35 if clean else 1.0 + 0.25 * (chain - 1.0), 0.95, Vector3(randf_range(-0.1, 0.1), 0.6, randf_range(-0.1, 0.1)))


## What a hit took off something that's still standing.
func damage(where: Vector3, amount: float) -> void:
	if amount < 0.5 or not LGSettings.get_value("play", "hit_numbers", true):
		return
	var text := Num.count(maxf(1.0, amount))
	_number(where, text, Color("fff6e6"), 0.72, 0.6, Vector3(randf_range(-0.35, 0.35), 0.38, randf_range(-0.35, 0.35)))


func _number(where: Vector3, text: String, colour: Color, size: float, life: float, way: Vector3) -> void:
	var n := _numbers[_next_number]
	_next_number = (_next_number + 1) % NUMBERS
	n.age = 0.0
	n.life = life
	n.from = where + Vector3(0, 0.12, 0)
	n.way = way
	n.size = size
	var l: Label3D = n.label
	l.text = text
	l.modulate = colour
	l.visible = true


## Pops up a little too big, settles, rises and fades.
func _process(delta: float) -> void:
	for n in _numbers:
		if n.age > n.life:
			continue
		n.age += delta
		var l: Label3D = n.label
		var k: float = clampf(n.age / n.life, 0.0, 1.0)
		l.visible = k < 1.0
		l.global_position = n.from + n.way * (1.0 - (1.0 - k) * (1.0 - k))
		l.pixel_size = 0.0022 * n.size * (1.0 + 0.5 * exp(-n.age * 16.0) - 0.85 * exp(-n.age * 55.0))
		var fade := clampf((1.0 - k) / 0.35, 0.0, 1.0)
		l.modulate.a = fade
		l.outline_modulate.a = 0.9 * fade


func _make_number() -> Label3D:
	var l := Label3D.new()
	l.font = SiteTheme.sign_font
	l.font_size = 40
	l.outline_size = 10
	l.outline_modulate = Color(0.08, 0.09, 0.14, 0.9)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.visible = false
	l.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(l)
	return l


## Splinters, shards or sparks, by the catalogue's material. "cheer" is for good news.
func chips(where: Vector3, material: String, size := 1.0) -> void:
	var c: Array = CHIPS[material if CHIPS.has(material) else sound_for(material) if CHIPS.has(sound_for(material)) else "wood"]
	var p := _chips[_next_chips]
	_next_chips = (_next_chips + 1) % _chips.size()
	p.global_position = where
	p.amount_ratio = clampf(c[2] / float(p.amount) * minf(size, 1.0), 0.1, 1.0)
	var m := p.process_material as ParticleProcessMaterial
	m.scale_min = 0.5 * c[3]
	m.scale_max = 1.3 * c[3] * maxf(1.0, size)
	m.initial_velocity_max = 3.4 + size
	m.emission_sphere_radius = 0.08 * size
	var look := p.material_override as StandardMaterial3D
	look.albedo_color = Color(c[0])
	look.emission_enabled = c[1] > 0.0
	look.emission = Color(c[0])
	look.emission_energy_multiplier = c[1]
	p.restart()


func _make_chips() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 34
	p.lifetime = 0.8
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 0.97
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3.ONE * -5, Vector3.ONE * 10)
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.direction = Vector3.UP
	m.spread = 85.0
	m.initial_velocity_min = 1.0
	m.gravity = Vector3(0, -9.8, 0)
	m.particle_flag_align_y = true    # Point the way they fly.
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(0.6, 0.9))
	shrink.add_point(Vector2(1, 0))
	var st := CurveTexture.new()
	st.curve = shrink
	m.scale_curve = st
	p.process_material = m
	var chip := PrismMesh.new()
	chip.size = Vector3(0.045, 0.06, 0.02)
	p.draw_pass_1 = chip
	var look := StandardMaterial3D.new()
	look.roughness = 0.5
	p.material_override = look
	return p


## Fades in by `by`, a share of its life, and out over the rest.
static func fading(by: float) -> GradientTexture1D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(by, Color.WHITE)
	var t := GradientTexture1D.new()
	t.gradient = g
	return t


func _make_sparks() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 18
	p.lifetime = 0.35
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 0.5
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3.ONE * -3, Vector3.ONE * 6)
	var m := ParticleProcessMaterial.new()
	m.spread = 32.0
	m.initial_velocity_min = 2.0
	m.initial_velocity_max = 5.0
	m.gravity = Vector3(0, -9.8, 0)
	p.process_material = m
	var dot := BoxMesh.new()
	dot.size = Vector3(0.008, 0.008, 0.03)
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color("ffb648")
	dot.material = hot
	p.draw_pass_1 = dot
	return p


func _make_dust() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 14
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 0.92
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3.ONE * -12, Vector3.ONE * 24)
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(0.22, 0.2, 0.22)
	m.direction = Vector3.UP
	m.spread = 80.0
	m.initial_velocity_min = 0.2
	m.initial_velocity_max = 1.0
	m.damping_min = 0.8
	m.damping_max = 1.6
	m.gravity = Vector3(0, 0.1, 0)
	m.scale_min = 0.35
	m.scale_max = 0.9
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1))
	var gt := CurveTexture.new()
	gt.curve = grow
	m.scale_curve = gt
	m.color_ramp = fading(0.12)
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.8
	var qm := StandardMaterial3D.new()
	qm.albedo_texture = load("res://assets/particles/smoke_04.webp")
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.billboard_keep_scale = true
	qm.vertex_color_use_as_albedo = true
	qm.roughness = 1.0
	qm.proximity_fade_enabled = true
	qm.proximity_fade_distance = 0.4
	q.material = qm
	p.draw_pass_1 = q
	return p
