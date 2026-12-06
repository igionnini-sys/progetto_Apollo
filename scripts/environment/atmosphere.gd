extends RefCounted
## Luce del mattino condivisa: cielo procedurale con Alpi, sole morbido da est e post-processing.
## SSAO, SSIL e ombre morbide richiedono Forward+; con il ripiego OpenGL vengono ignorati.
const Quality = preload("res://scripts/utilities/quality.gd")
const GraphicsLevels = preload("res://scripts/utilities/graphics_levels.gd")
const SHADOW_DISTANCE := 150.0
const MOBILE_SHADOW_DISTANCE := 60.0

static func create(parent: Node, realistic: bool = false) -> Dictionary:
	var world_environment := WorldEnvironment.new()
	world_environment.name = "Atmosfera"
	var env := Environment.new()
	var sky_material := ShaderMaterial.new()
	sky_material.shader = load("res://assets/shaders/sky.gdshader")
	if realistic:
		# Il colore sotto l'orizzonte coincide con quello della nebbia: nessuna fascia di separazione fra campagna e cielo.
		var colors := {"top_color": Color("4a78ae"), "horizon_color": Color("bccbd6"), "ground_color": Color("c0cfdb"), "mountain_color": Color("7686a0"), "hill_color": Color("8794a0")}
		for parameter: String in colors:
			sky_material.set_shader_parameter(parameter, colors[parameter])
		sky_material.set_shader_parameter("mountain_scale", 0.45)
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color("c6d7e4")
	env.ambient_light_sky_contribution = 0.20
	env.ambient_light_energy = 0.65
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.92
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_light_color = Color("79cbd0")
	# Nebbia per profondità: vicino e media distanza nitidi, campagna lontana sfumata nel cielo.
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_density = 1.0
	env.fog_depth_begin = 85.0
	env.fog_depth_end = 610.0
	env.fog_depth_curve = 1.6
	env.fog_aerial_perspective = 0.45
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.12
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.04
	env.adjustment_saturation = 1.12
	if realistic:
		# AgX conserva il dettaglio nelle superfici chiare al sole, dove ACES le brucia in bianco.
		env.tonemap_mode = Environment.TONE_MAPPER_AGX
		env.tonemap_white = 8.0
		env.adjustment_saturation = 1.22
		env.adjustment_contrast = 1.15
		env.ambient_light_sky_contribution = 0.45
		env.ambient_light_energy = 0.58
		env.tonemap_exposure = 1.05
		env.fog_light_color = Color("c0cfdb")
		env.fog_aerial_perspective = 0.0
		env.fog_depth_begin = 180.0
		env.fog_depth_end = 1600.0
		env.ambient_light_color = Color("d1dae2")
	env.glow_enabled = true
	env.glow_intensity = 0.22
	env.glow_strength = 0.8
	env.glow_bloom = 0.015
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.ssao_radius = 1.0
	env.ssao_intensity = 1.65
	env.ssao_power = 1.35
	env.ssao_detail = 0.6
	env.ssao_light_affect = 0.15
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.8
	world_environment.environment = env
	parent.add_child(world_environment)
	var sun := DirectionalLight3D.new()
	sun.name = "Sole"
	# Sole del mattino da est-sud-est: ombre lunghe e calde verso ovest.
	sun.rotation_degrees = Vector3(-43, 62, 0)
	sun.light_color = Color("ffe6cb")
	sun.light_energy = 1.4
	if realistic:
		sun.light_color = Color("fff1dc")
		sun.light_energy = 1.45
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 0.65
	sun.shadow_blur = 1.2
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_max_distance = SHADOW_DISTANCE
	parent.add_child(sun)
	return {"environment": env, "sun": sun}

static func apply_sunset(env: Environment, sun: DirectionalLight3D) -> void:
	var sky: ShaderMaterial = env.sky.sky_material
	var palette := {
		"top_color": Color("40558a"),
		"horizon_color": Color("ee9e88"),
		"ground_color": Color("c4908b"),
		"mountain_color": Color("665c7c"),
		"hill_color": Color("73647a"),
		"snow_color": Color("b0a7bd"),
		"sun_color": Color("ffbe78"),
	}
	for parameter: String in palette:
		sky.set_shader_parameter(parameter, palette[parameter])
	sky.set_shader_parameter("sunset", true)
	sky.set_shader_parameter("cloud_amount", 0.42)
	env.fog_light_color = palette.ground_color
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c5c7e4")
	env.ambient_light_energy = 0.55
	# Ovest = -X nella mappa di Volpiano.
	sun.rotation_degrees = Vector3(-7.0, -96.0, 0.0)
	sun.light_color = Color("ffc28f")
	sun.light_energy = 1.25

## Guida libera: tramonto sul computer, tarda mattinata sui dispositivi mobili. Lì l'ombra copre solo 60 m attorno
## alla camera: col sole basso del tramonto le ombre degli edifici sono più lunghe e il bordo che avanza con la camera
## le fa comparire dal nulla; col sole alto restano corte, vicino a chi le proietta.
static func apply_free_roam(env: Environment, sun: DirectionalLight3D) -> void:
	if Quality.mobile():
		apply_late_morning(sun)
	else:
		apply_sunset(env, sun)

## Le 11 del mattino a Volpiano verso metà maggio: sole a sud-sud-est (azimut 145°), alto 55°.
## Nella mappa est = +X e nord = -Z. Cielo, colori e luce restano quelli del giorno di `create`.
static func apply_late_morning(sun: DirectionalLight3D) -> void:
	sun.rotation_degrees = Vector3(-55.0, 35.0, 0.0)

## Sui dispositivi mobili esiste un solo profilo leggero, indipendente dal livello: un'unica cascata d'ombra
## vicina alla camera e niente glow. Ogni cascata in più ridisegna la scena una volta, e il glow obbliga
## a un buffer HDR a schermo intero con più passaggi di sfocatura. Sul computer decide il livello (GraphicsLevels).
static func apply_quality(env: Environment, sun: DirectionalLight3D, level: int, shadows: bool) -> void:
	if not Quality.mobile():
		GraphicsLevels.apply_environment(env, sun, level, shadows)
		return
	if env != null:
		env.ssao_enabled = false
		env.ssil_enabled = false
		env.glow_enabled = false
	if sun != null:
		sun.shadow_enabled = shadows
		sun.light_angular_distance = 0.0
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = MOBILE_SHADOW_DISTANCE
		sun.directional_shadow_blend_splits = false
