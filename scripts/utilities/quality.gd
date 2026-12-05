extends RefCounted
## Qualità di rendering: profilo leggero per i dispositivi mobili (Android) e scelta della risoluzione 3D con upscaling.
## Sul desktop il profilo mobile si prova con `--rendering-method gl_compatibility -- --mobile-profile`.
const TARGET_SHORT_SIDE := 900.0
const MAX_FPS := 60
## Antialiasing del profilo mobile. Sulle GPU a tile (Mali, Adreno) i campioni MSAA restano nella memoria del chip
## e si risolvono una volta sola: costa poco e a 900p toglie la scalettatura dei bordi. Anche in `project.godot`
## (`msaa_3d.mobile`), così vale dal primo fotogramma.
const MOBILE_MSAA := Viewport.MSAA_2X
## Valori dell'impostazione salvata `resolution` (lato corto del 3D in pixel): 0 = automatica (sul desktop piena
## risoluzione, sui dispositivi mobili 900 px), NATIVE = sempre piena risoluzione, altro = quel numero di pixel.
const AUTO := 0
const NATIVE := 100000
## Sotto questa frazione l'immagine ingrandita diventa inguardabile: limite anche per i valori salvati a mano.
const MIN_SCALE := 0.3
## Indici dell'impostazione `upscaler`; coincidono con Viewport.Scaling3DMode (bilineare, FSR 1.0, FSR 2.2).
## Godot non include DLSS: non esiste una modalità del motore da attivare.
const UPSCALER_NAMES := ["Bilineare", "FSR 1.0", "FSR 2.2"]

## Risoluzione adattiva: ogni livello riduce il 3D di un ulteriore 15%, senza scendere sotto il 45% dello schermo
## (circa 540p su un telefono 1220p) e per al massimo 4 livelli. Il livello lo sceglie AdaptiveResolution.
const ADAPTIVE_STEP := 0.85
const ADAPTIVE_FLOOR := 0.45
const ADAPTIVE_MAX_LEVEL := 4
## Livello adattivo corrente (0 = nessuna riduzione): lo scrive AdaptiveResolution, lo legge apply().
static var adaptive_level := 0

## Solo per i test: simula il profilo mobile senza argomenti da riga di comando.
static var forced := false

static func mobile() -> bool:
	return forced or OS.has_feature("mobile") or "--mobile-profile" in OS.get_cmdline_user_args()

## Frazione della risoluzione della finestra usata per il rendering 3D; interfaccia e testi restano nitidi.
static func render_scale(window_size: Vector2i, resolution: int = AUTO) -> float:
	var short := float(maxi(mini(window_size.x, window_size.y), 1))
	if resolution == NATIVE:
		return 1.0
	if resolution > 0:
		return clampf(float(resolution) / short, MIN_SCALE, 1.0)
	if not mobile():
		return 1.0
	return clampf(TARGET_SHORT_SIDE / short, 0.5, 1.0)

## Sui dispositivi mobili la risoluzione adattiva è attiva di partenza (si ferma da sola se la GPU regge); sul computer no.
static func default_adaptive() -> bool:
	return mobile()

## Scala del 3D al livello adattivo dato, partendo da quella scelta dall'utente.
static func adaptive_scale(base: float, level: int) -> float:
	return maxf(base * pow(ADAPTIVE_STEP, level), minf(base, ADAPTIVE_FLOOR))

## Livelli di riduzione possibili: 0 se la scala scelta è già vicina al minimo.
static func max_adaptive_level(base: float) -> int:
	var level := 0
	while level < ADAPTIVE_MAX_LEVEL and base * pow(ADAPTIVE_STEP, level + 1) >= ADAPTIVE_FLOOR:
		level += 1
	return level

## Upscaler che il renderer in uso sa eseguire: FSR 1.0 e 2.2 richiedono Vulkan o Direct3D 12 (Forward+);
## con OpenGL (Android e PC senza Vulkan) esiste solo il filtro bilineare.
static func available_upscalers() -> Array[int]:
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		return [0, 1, 2]
	return [0]

## Modalità di ingrandimento da usare: a piena risoluzione non c'è nulla da ingrandire, quindi si resta sul bilineare
## (nessun costo e nessun rischio di sbavature da FSR 2.2).
static func scaling_mode(scale: float, upscaler: int) -> int:
	if scale >= 0.999 or not upscaler in available_upscalers():
		return Viewport.SCALING_3D_MODE_BILINEAR
	match upscaler:
		1: return Viewport.SCALING_3D_MODE_FSR
		2: return Viewport.SCALING_3D_MODE_FSR2
	return Viewport.SCALING_3D_MODE_BILINEAR

## Frase per il menu: a che risoluzione viene disegnato il 3D e con quale upscaler.
static func summary(window_size: Vector2i, resolution: int, upscaler: int) -> String:
	var scale := render_scale(window_size, resolution)
	var rendered := Vector2i(roundi(window_size.x * scale), roundi(window_size.y * scale))
	if scale >= 0.999:
		return "Il 3D è disegnato a %d × %d, come lo schermo. L'upscaling serve scegliendo una risoluzione più bassa." % [rendered.x, rendered.y]
	return "Il 3D è disegnato a %d × %d e ingrandito a %d × %d con %s." % [rendered.x, rendered.y, window_size.x, window_size.y, UPSCALER_NAMES[scaling_mode(scale, upscaler)]]

## Come summary(), ma con la risoluzione adattiva: dice anche fin dove può scendere il 3D.
static func adaptive_summary(window_size: Vector2i, resolution: int) -> String:
	var base := render_scale(window_size, resolution)
	var lowest := adaptive_scale(base, max_adaptive_level(base))
	if lowest >= base - 0.001:
		return "Risoluzione adattiva: la risoluzione scelta è già vicina al minimo, non c'è margine per abbassarla."
	var short := mini(window_size.x, window_size.y)
	return "Risoluzione adattiva: se gli FPS calano il 3D scende da solo, fino a circa %dp, e risale quando c'è margine." % roundi(short * lowest)

## Da chiamare all'avvio, a ogni cambio di impostazioni e quando la finestra cambia dimensione.
static func apply(viewport: Viewport, settings: Dictionary = {}) -> void:
	var window_size: Vector2i = (viewport as Window).size if viewport is Window else DisplayServer.window_get_size()
	var scale := render_scale(window_size, int(settings.get("resolution", AUTO)))
	if settings.get("adaptive", false):
		scale = adaptive_scale(scale, mini(adaptive_level, max_adaptive_level(scale)))
	var mode := scaling_mode(scale, int(settings.get("upscaler", 1)))
	if viewport.scaling_3d_mode != mode:
		viewport.scaling_3d_mode = mode
	if not is_equal_approx(viewport.scaling_3d_scale, scale):
		viewport.scaling_3d_scale = scale
	if mobile():
		# Con schermi a 120 Hz un limite a 60 dà tempi di frame più regolari e meno calore.
		Engine.max_fps = MAX_FPS
		if viewport.msaa_3d != MOBILE_MSAA:
			viewport.msaa_3d = MOBILE_MSAA
