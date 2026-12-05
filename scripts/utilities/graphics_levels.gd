extends RefCounted
## Livelli grafici del computer: Bassa, Media, Alta e Ultra (impostazione salvata `graphics`, 0–3).
## Ogni livello decide ombre del sole, occlusione ambientale (SSAO), luce riflessa (SSIL), glow, antialiasing,
## qualità dei riflessi del cielo e il dettaglio degli shader delle superfici (parametro globale `apollo_detail`).
## Sui dispositivi mobili non si applica: resta il profilo leggero unico di Quality e Atmosphere.
## Con OpenGL (PC senza Vulkan) SSAO, SSIL e gli effetti di luce Ultra non esistono; ombre, MSAA e dettaglio sì.
const Quality = preload("res://scripts/utilities/quality.gd")

const LOW := 0
const MEDIUM := 1
const HIGH := 2
const ULTRA := 3
const NAMES := ["Bassa", "Media", "Alta", "Ultra"]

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
	"Ultra: ombre morbide e definite fino a 250 m, occlusione a piena risoluzione, MSAA 4× con SMAA e il massimo dettaglio delle superfici.",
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
		text += "\nCon OpenGL (senza Vulkan) occlusione ambientale, luce riflessa e SMAA non sono disponibili."
	return text

## Livello del primo avvio: Bassa con OpenGL, Media con una GPU integrata, Alta altrimenti. Ultra mai di partenza.
static func default_level() -> int:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		return LOW
	if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
		return MEDIUM
	return HIGH

## Impostazioni globali del motore e del viewport principale. Da chiamare all'avvio e a ogni cambio di livello.
static func apply(viewport: Viewport, level: int) -> void:
	if Quality.mobile():
		return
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
static func apply_environment(env: Environment, sun: DirectionalLight3D, level: int, shadows: bool) -> void:
	var values := settings_for(level)
	var forward_plus := RenderingServer.get_current_rendering_method() == "forward_plus"
	if env != null:
		env.ssao_enabled = forward_plus and not values.ssao.is_empty()
		env.ssil_enabled = forward_plus and not values.ssil.is_empty()
		env.glow_enabled = values.glow
		if env.sky != null and env.sky.radiance_size != values.radiance:
			env.sky.radiance_size = values.radiance
	if sun != null:
		sun.shadow_enabled = shadows
		sun.light_angular_distance = values.sun_size
		sun.directional_shadow_mode = values.shadow_mode
		sun.directional_shadow_max_distance = values.shadow_distance
		sun.directional_shadow_blend_splits = values.shadow_mode != DirectionalLight3D.SHADOW_ORTHOGONAL
