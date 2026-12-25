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

static var at: Fx
static var _files := {}

var _players: Array[AudioStreamPlayer3D] = []
var _next := 0
var _dust: Array[GPUParticles3D] = []
var _next_dust := 0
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
	var l := Label3D.new()
	l.text = "+" + Rules.money(amount) + ("  clean break!" if clean else "")
	l.font = SiteTheme.sign_font
	l.font_size = 40
	l.outline_size = 10
	l.pixel_size = 0.0022 * (1.35 if clean else 1.0 + 0.25 * (chain - 1.0))
	l.modulate = Color("ffe27a") if clean else Color("ffc42e")
	l.outline_modulate = Color(0.08, 0.09, 0.14, 0.9)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	add_child(l)
	l.global_position = where + Vector3(randf_range(-0.1, 0.1), 0.12, randf_range(-0.1, 0.1))
	var t := l.create_tween().set_parallel()
	t.tween_property(l, "position:y", l.position.y + 0.55, 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.55)
	t.tween_property(l, "outline_modulate:a", 0.0, 0.35).set_delay(0.55)
	t.chain().tween_callback(l.queue_free)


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
	m.angle_min = -180
	m.angle_max = 180
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1))
	var gt := CurveTexture.new()
	gt.curve = grow
	m.scale_curve = gt
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.0))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	fade.add_point(0.12, Color(1, 1, 1, 1))
	var ft := GradientTexture1D.new()
	ft.gradient = fade
	m.color_ramp = ft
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
