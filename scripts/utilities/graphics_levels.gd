extends RefCounted
## Livelli grafici del computer: Bassa, Media, Alta e Ultra (impostazione salvata `graphics`, 0–3).
## Ogni livello decide ombre del sole, occlusione ambientale (SSAO), luce riflessa (SSIL), glow, antialiasing,
## qualità dei riflessi del cielo e il dettaglio degli shader delle superfici (parametro globale `apollo_detail`).
## Sui dispositivi mobili non si applica: resta il profilo leggero unico di Quality e Atmosphere.
## Con OpenGL (PC senza Vulkan) SSAO, SSIL e gli effetti di luce Ultra non esistono; ombre, MSAA e dettaglio sì.
## Solo Ultra con Forward+: illuminazione globale SDFGI (la luce rimbalza da muri e strade), nebbia volumetrica
## (raggi di sole e fasci dei fari), riflessi in screen space (SSR), ombre dei fari dei veicoli e sonda di riflessione
## nella vetrina.
const Quality = preload("res://scripts/utilities/quality.gd")

const LOW := 0
const MEDIUM := 1
const HIGH := 2
const ULTRA := 3
const NAMES := ["Bassa", "Media", "Alta", "Ultra"]
## Gruppi: luci dei veicoli (ombre solo in Ultra) e veicoli in movimento (esclusi dall'illuminazione globale).
const VEHICLE_LIGHTS := "apollo_vehicle_lights"
## Bloom del glow: quello di sempre e quello più ampio di Ultra.
const GLOW_BLOOM := 0.015
const ULTRA_GLOW_BLOOM := 0.03
## Nebbia volumetrica di Ultra: leggera (circa 90% di trasparenza a 100 m), diffonde in avanti verso il sole.
## Più densa schiarisce troppo la città vista dall'alto: oltre la lunghezza del volume vale la densità massima.
const VOLUMETRIC_DENSITY := 0.001
const VOLUMETRIC_LENGTH := 140.0

## SDFGI legge il cielo senza la tinta calda della luce ambiente: con la sola energia 1,0 la scena si scurisce.
## Il cielo letto dall'illuminazione globale è reso più neutro in sky.gdshader (passaggio della cubemap, solo Ultra).
const SDFGI_ENERGY := 1.3

## Metadato dell'ambiente per le scene notturne: niente SDFGI, che ignora la luce ambiente notturna regolata a mano
## e, leggendo un cielo scuro, spegnerebbe la scena. Restano fari con ombre, nebbia volumetrica e riflessi.
const NIGHT_META := "apollo_night"

## Ultimo livello applicato: lo leggono i veicoli e la vetrina quando vengono creati.
static var level := HIGH

## `shadow_filter` è RenderingServer.ShadowQuality (0 nette … 5 morbide al massimo). `ssao` e `ssil` sono
## [qualità, metà risoluzione] o vuoti se spenti. `detail` va agli shader: 0 come OpenGL, 3 il massimo.
## Alta coincide con la vecchia «Grafica avanzata» attiva.
const LEVELS := [
	{"shadow_mode": DirectionalLight3D.SHADOW_ORTHOGONAL, "shadow_distance": 60.0, "shadow_atlas": 2048, "shadow_filter": 1,
		"msaa": Viewport.MSAA_DISABLED, "screen_aa": Viewport.SCREEN_SPACE_AA_DISABLED, "ssao": [], "ssil": [], "glow": false,
		"sun_size": 0.0, "radiance": Sky.RADIANCE_SIZE_64, "detail": 0},
	{"shadow_mode": DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "shadow_distance": 100.0, "shadow_atlas": 4096, "shadow_filter": 2,
		"msaa": Viewport.MSAA_2X, "screen_aa": Viewport.SCREEN_SPACE_AA_DISABLED, "ssao": [RenderingServer.ENV_SSAO_QUALITY_LOW, true], "ssil": [], "glow": true,
		"sun_size": 0.0, "radiance": Sky.RADIANCE_SIZE_128, "detail": 1},
	{"shadow_mode": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, "shadow_distance": 150.0, "shadow_atlas": 4096, "shadow_filter": 3,
		"msaa": Viewport.MSAA_4X, "screen_aa": Viewport.SCREEN_SPACE_AA_DISABLED, "ssao": [RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true], "ssil": [RenderingServer.ENV_SSIL_QUALITY_LOW, true], "glow": true,
		"sun_size": 1.1, "radiance": Sky.RADIANCE_SIZE_128, "detail": 2},
	{"shadow_mode": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, "shadow_distance": 250.0, "shadow_atlas": 8192, "shadow_filter": 5,
		"msaa": Viewport.MSAA_4X, "screen_aa": Viewport.SCREEN_SPACE_AA_SMAA, "ssao": [RenderingServer.ENV_SSAO_QUALITY_HIGH, false], "ssil": [RenderingServer.ENV_SSIL_QUALITY_MEDIUM, true], "glow": true,
		"sun_size": 1.1, "radiance": Sky.RADIANCE_SIZE_256, "detail": 3},
]

const DESCRIPTIONS := [
	"Bassa: ombre nette solo vicino alla camera, niente glow né antialiasing, superfici semplificate. Per GPU integrate e portatili.",
	"Media: ombre fino a 100 m, occlusione ambientale leggera, glow e MSAA 2×.",
	"Alta: ombre morbide fino a 150 m, occlusione ambientale e luce riflessa (SSAO e SSIL), MSAA 4×.",
	"Ultra: tutto Alta più illuminazione globale (la luce rimbalza da muri e strade), raggi di sole nella nebbia, riflessi su vetri e carrozzerie, fari che proiettano ombre, ombre fino a 250 m e massimo dettaglio delle superfici.",
]

static func clamp_level(level: int) -> int:
	return clampi(level, LOW, ULTRA)

static func settings_for(level: int) -> Dictionary:
	return LEVELS[clamp_level(level)]

static func label(level: int) -> String:
	return NAMES[clamp_level(level)]

## Frase per il menu; con OpenGL avverte che gli effetti che richiedono Vulkan non ci sono.
static func describe(level: int) -> String:
	var text: String = DESCRIPTIONS[clamp_level(level)]
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		text += "\nCon OpenGL (senza Vulkan) occlusione ambientale, luce riflessa, SMAA, texture fotografiche e gli effetti di luce Ultra non sono disponibili."
	return text

## Livello del primo avvio: Bassa con OpenGL, Media con una GPU integrata, Alta altrimenti. Ultra mai di partenza.
static func default_level() -> int:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		return LOW
	if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
		return MEDIUM
	return HIGH

## Impostazioni globali del motore e del viewport principale. Da chiamare all'avvio e a ogni cambio di livello.
static func apply(viewport: Viewport, new_level: int) -> void:
	if Quality.mobile():
		return
	level = clamp_level(new_level)
	var values := settings_for(level)
	RenderingServer.directional_shadow_atlas_set_size(values.shadow_atlas, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(values.shadow_filter)
	RenderingServer.positional_soft_shadow_filter_set_quality(values.shadow_filter)
	if not values.ssao.is_empty():
		RenderingServer.environment_set_ssao_quality(values.ssao[0], values.ssao[1], 0.5, 2, 50.0, 300.0)
	if not values.ssil.is_empty():
		RenderingServer.environment_set_ssil_quality(values.ssil[0], values.ssil[1], 0.5, 4, 50.0, 300.0)
	RenderingServer.global_shader_parameter_set("apollo_detail", float(values.detail))
	if viewport != null:
		viewport.msaa_3d = values.msaa
		viewport.screen_space_aa = values.screen_aa

## Ambiente e sole del livello. SSAO e SSIL solo con Forward+; `shadows` resta l'interruttore separato.
static func ultra_lighting(chosen: int) -> bool:
	return chosen >= ULTRA and not Quality.mobile() and RenderingServer.get_current_rendering_method() == "forward_plus"

static func apply_environment(env: Environment, sun: DirectionalLight3D, chosen: int, shadows: bool) -> void:
	var values := settings_for(chosen)
	var forward_plus := RenderingServer.get_current_rendering_method() == "forward_plus"
	var ultra := ultra_lighting(chosen)
	if env != null:
		env.ssao_enabled = forward_plus and not values.ssao.is_empty()
		env.ssil_enabled = forward_plus and not values.ssil.is_empty()
		env.glow_enabled = values.glow
		env.glow_bloom = ULTRA_GLOW_BLOOM if ultra else GLOW_BLOOM
		env.sdfgi_enabled = ultra and not env.get_meta(NIGHT_META, false)
		if ultra:
			env.sdfgi_use_occlusion = true
			env.sdfgi_read_sky_light = true
			env.sdfgi_cascades = 6
			env.sdfgi_min_cell_size = 0.2
			env.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_50_PERCENT
			env.sdfgi_bounce_feedback = 0.5
			env.sdfgi_energy = SDFGI_ENERGY
		env.volumetric_fog_enabled = ultra
		if ultra:
			env.volumetric_fog_density = VOLUMETRIC_DENSITY
			env.volumetric_fog_albedo = Color(0.92, 0.94, 0.97)
			env.volumetric_fog_anisotropy = 0.55
			env.volumetric_fog_length = VOLUMETRIC_LENGTH
			env.volumetric_fog_ambient_inject = 0.0
			env.volumetric_fog_sky_affect = 0.0
		env.ssr_enabled = ultra
		if ultra:
			env.ssr_max_steps = 64
			env.ssr_fade_in = 0.15
			env.ssr_fade_out = 2.0
			env.ssr_depth_tolerance = 0.2
		if env.sky != null and env.sky.radiance_size != values.radiance:
			env.sky.radiance_size = values.radiance
	if sun != null:
		sun.shadow_enabled = shadows
		sun.light_angular_distance = values.sun_size
		sun.directional_shadow_mode = values.shadow_mode
		sun.directional_shadow_max_distance = values.shadow_distance
		sun.directional_shadow_blend_splits = values.shadow_mode != DirectionalLight3D.SHADOW_ORTHOGONAL

## Luce di un veicolo appena creata: entra nel gruppo e proietta ombre solo in Ultra.
static func configure_vehicle_light(light: Light3D) -> void:
	light.add_to_group(VEHICLE_LIGHTS)
	light.shadow_enabled = ultra_lighting(level)

## Un veicolo si muove: per l'illuminazione globale è dinamico (riceve la luce rimbalzata ma non la blocca),
## altrimenti SDFGI lascerebbe la sua sagoma dove è passato.
static func configure_vehicle(root: Node) -> void:
	for item in root.find_children("*", "GeometryInstance3D", true, false):
		(item as GeometryInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC

## Dopo un cambio di livello: aggiorna le luci dei veicoli già in scena.
static func apply_lights(tree: SceneTree) -> void:
	var ultra := ultra_lighting(level)
	for light in tree.get_nodes_in_group(VEHICLE_LIGHTS):
		(light as Light3D).shadow_enabled = ultra
