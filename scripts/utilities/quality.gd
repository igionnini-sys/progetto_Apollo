extends RefCounted
## Profilo grafico leggero per i dispositivi mobili (Android): un solo livello, pensato per GPU di fascia media.
## Sul desktop si prova con `--rendering-method gl_compatibility -- --mobile-profile`.
const TARGET_SHORT_SIDE := 900.0
const MAX_FPS := 60

## Solo per i test: simula il profilo mobile senza argomenti da riga di comando.
static var forced := false

static func mobile() -> bool:
	return forced or OS.has_feature("mobile") or "--mobile-profile" in OS.get_cmdline_user_args()

## Frazione della risoluzione nativa usata per il rendering 3D; interfaccia e testi restano nitidi.
static func render_scale(window_size: Vector2i) -> float:
	if not mobile():
		return 1.0
	return clampf(TARGET_SHORT_SIDE / float(maxi(mini(window_size.x, window_size.y), 1)), 0.5, 1.0)

## Da chiamare una volta all'avvio della scena principale.
static func apply(viewport: Viewport) -> void:
	if not mobile():
		return
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = render_scale(DisplayServer.window_get_size())
	# Con schermi a 120 Hz un limite a 60 dà tempi di frame più regolari e meno calore.
	Engine.max_fps = MAX_FPS
