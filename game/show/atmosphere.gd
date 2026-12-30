class_name Atmosphere
extends Node3D
## Light and air. Three lights: the sun with soft shadows, a cool fill from the
## other side so shadows keep their detail, and a low rim behind to pick out
## edges. The air starts thick with dust, and clears as the district does.

const HAZE := {"fog": Color("c9c6b8"), "begin": 45.0, "end": 760.0, "density": 0.86, "top": Color("5d87ab"), "horizon": Color("d3d2c6"), "sun": Color("ffeacb"), "warmth": 1.05}
const CLEAR := {"fog": Color("c4d6e2"), "begin": 90.0, "end": 1150.0, "density": 0.66, "top": Color("3f84cc"), "horizon": Color("cfe2ea"), "sun": Color("fff3dc"), "warmth": 1.18}
const CLEARS_IN := 4.0
## How far the light leans to the district's own, in Street.PLACES.
const LEAN := 0.6

## Which district's light it is.
var place := 0

var environment: Environment
var sun: DirectionalLight3D
var _sky: ProceduralSkyMaterial
var _clear := 0.0


func _ready() -> void:
	sun = _light(Vector3(-42, -38, 0), HAZE.sun, 1.5)
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
	sun.shadow_enabled = true
	sun.light_angular_distance = 0.6    # Shadows soften with distance, as the sun's do.
	sun.shadow_blur = 1.3
	sun.directional_shadow_max_distance = 95.0
	sun.directional_shadow_split_1 = 0.08
	sun.directional_shadow_blend_splits = true
	sun.shadow_normal_bias = 1.2
	_light(Vector3(-28, 128, 0), Color("a9c6ea"), 0.13)
	_light(Vector3(-12, -160, 0), Color("ffd8a6"), 0.16)
	_sky = ProceduralSkyMaterial.new()
	_sky.ground_horizon_color = Color("c0c6c4")
	_sky.ground_bottom_color = Color("6f7568")
	_sky.sun_angle_max = 12.0
	var sky := Sky.new()
	sky.sky_material = _sky
	var e := Environment.new()
	environment = e
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_sky_contribution = 0.55
	e.ambient_light_color = Color("cdbfa8")
	e.ambient_light_energy = 0.8
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_white = 5.0
	e.tonemap_exposure = 1.14
	e.ssao_enabled = true
	e.ssao_radius = 0.8
	e.ssao_intensity = 1.6
	# Only what's brighter than white blooms: sparks, lamps, the sun on metal.
	e.glow_enabled = true
	e.glow_intensity = 0.4
	e.glow_strength = 0.95
	e.glow_bloom = 0.0
	e.glow_hdr_threshold = 1.4
	e.glow_hdr_luminance_cap = 5.0
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_sky_affect = 0.0
	e.fog_sun_scatter = 0.12
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.04
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	_set_clear(0.0)
	add_child(_motes())
	LGSettings.changed.connect(_on_setting)
	Quality.apply(self)


func _on_setting(_section: String, key: String, _value: Variant) -> void:
	if key == "quality":
		Quality.apply(self)


func show_motes(on: bool) -> void:
	_mote.emitting = on
	_mote.visible = on


## How clean the air is, 0 to 1.
func clear_to(amount: float, at_once := false) -> void:
	if at_once or not is_inside_tree():
		_set_clear(amount)
	elif not is_equal_approx(amount, _clear):
		create_tween().tween_method(_set_clear, _clear, amount, CLEARS_IN).set_trans(Tween.TRANS_SINE)


func _set_clear(k: float) -> void:
	_clear = k
	var mix := func(key: String) -> Variant: return lerp(HAZE[key], CLEAR[key], k)
	environment.fog_light_color = mix.call("fog")
	environment.fog_depth_begin = mix.call("begin")
	environment.fog_depth_end = mix.call("end")
	environment.fog_density = mix.call("density")
	environment.adjustment_saturation = mix.call("warmth")
	var here: Dictionary = Street.PLACES[place]
	var lean := LEAN if place > 1 else 0.0    # The two above were picked for the first two.
	environment.fog_light_color = environment.fog_light_color.lerp(Color(here.haze), lean)
	_sky.sky_top_color = (mix.call("top") as Color).lerp(Color(here.sky), lean)
	_sky.sky_horizon_color = (mix.call("horizon") as Color).lerp(Color(here.haze), lean)
	sun.light_color = (mix.call("sun") as Color).lerp(Color(here.sun), lean)


func _light(turn: Vector3, colour: Color, energy: float) -> DirectionalLight3D:
	var l := DirectionalLight3D.new()
	l.rotation_degrees = turn
	l.light_color = colour
	l.light_energy = energy
	l.light_specular = 0.4
	l.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(l)
	return l


## Dust hanging in the sunlight round the camera.
func _motes() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 90
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3.ONE * -14, Vector3.ONE * 28)
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(9, 3, 9)
	m.direction = Vector3(1, 0.2, 0.3)
	m.spread = 60.0
	m.initial_velocity_min = 0.05
	m.initial_velocity_max = 0.22
	m.gravity = Vector3.ZERO
	m.scale_min = 0.5
	m.scale_max = 1.3
	m.color_ramp = Fx.fading(0.25)
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.012
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.billboard_keep_scale = true
	qm.vertex_color_use_as_albedo = true
	qm.albedo_color = Color(1.0, 0.95, 0.82, 0.5)
	q.material = qm
	p.draw_pass_1 = q
	_mote = p
	return p


var _mote: GPUParticles3D

func _process(_delta: float) -> void:
	var c := get_viewport().get_camera_3d()
	if c:
		_mote.global_position = c.global_position
