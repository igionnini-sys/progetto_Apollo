extends Node
## Diagnosi delle prestazioni per le build di prova su telefono. Inattiva ovunque tranne con la feature `apollo_diag`
## (preset di esportazione) o l'argomento `--diag` (prova sul computer). Scrive nel log righe `DIAG|…` da leggere
## con `adb logcat -s godot`.
##
## Appena la guida è attiva esegue un ciclo di fasi a camera ferma: base, senza ombre del sole, 3D al 50%, senza MSAA,
## tutto ridotto. Il confronto dice dove si spende il tempo: se gli FPS salgono molto con il 3D al 50% conta il lavoro
## per pixel (GPU), se non salgono nemmeno con tutto ridotto il limite è la CPU (script, fisica, preparazione dei disegni).
## Durante il ciclo la risoluzione adattiva è sospesa; alla fine si ripristina tutto e restano i log periodici.
const Quality = preload("res://scripts/utilities/quality.gd")

const LOG_SECONDS := 2.0
const START_DELAY := 6.0
const SETTLE := 2.0
const MEASURE := 6.0
const ROUNDS := 2
## Fotogrammi più lunghi (caricamenti, compilazione shader) esclusi dalle medie.
const HITCH_MS := 250.0
const PHASES := [
	{"name": "base", "shadows": true, "half": false, "msaa": true},
	{"name": "senza ombre", "shadows": false, "half": false, "msaa": true},
	{"name": "3D al 50%", "shadows": true, "half": true, "msaa": true},
	{"name": "senza MSAA", "shadows": true, "half": false, "msaa": false},
	{"name": "tutto ridotto", "shadows": false, "half": true, "msaa": false},
]

var game: Node
var viewport_rid: RID
var label: Label
var log_clock := 0.0
var window := {}
## Stato del ciclo: -1 in attesa, da 0 la fase corrente (contando i giri), -2 finito.
var step := -1
var step_clock := 0.0
var phase_samples := {}
var phase := {}
var original := {}

func _ready() -> void:
	if not (OS.has_feature("apollo_diag") or "--diag" in OS.get_cmdline_user_args()):
		queue_free()
		return
	viewport_rid = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport_rid, true)
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	label = Label.new()
	label.position = Vector2(24, 140)
	label.add_theme_font_size_override("font_size", 30)
	label.add_theme_color_override("font_color", Color("ffe08a"))
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	layer.add_child(label)
	reset_window()
	print("DIAG|avvio|%s|%s|%s" % [OS.get_model_name(), RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method()])

func _process(delta: float) -> void:
	var frame_ms := delta * 1000.0
	sample(window, frame_ms)
	if step >= 0 and step_clock >= SETTLE:
		sample(phase_samples, frame_ms)
	log_clock += delta
	if log_clock >= LOG_SECONDS:
		log_clock = 0.0
		write_periodic()
	if not is_instance_valid(game):
		find_game()
		return
	advance_cycle(delta)

func find_game() -> void:
	game = null
	step = -1
	step_clock = 0.0
	for node in get_tree().root.get_children():
		if node != self and "mission" in node and "vehicle" in node and "sun" in node:
			game = node
	label.text = ""

func driving() -> bool:
	var mission: Variant = game.get("mission")
	return mission is Node and is_instance_valid(mission) and mission.get("active") == true

func advance_cycle(delta: float) -> void:
	if step == -2:
		return
	if step == -1:
		if not driving():
			step_clock = 0.0
			return
		step_clock += delta
		label.text = "DIAGNOSI tra %d s: fermati e non toccare nulla" % ceili(START_DELAY - step_clock)
		if step_clock >= START_DELAY:
			original = {
				"shadows": game.sun.shadow_enabled,
				"scale": get_viewport().scaling_3d_scale,
				"msaa": get_viewport().msaa_3d,
				"base": Quality.render_scale(get_window().size, int(game.save_store.settings.get("resolution", 0))),
			}
			# Sospesa fermando il nodo: set_enabled(false) emetterebbe level_changed e il gioco la riattiverebbe subito.
			original.adaptive_level = Quality.adaptive_level
			if "adaptive_resolution" in game and is_instance_valid(game.adaptive_resolution):
				game.adaptive_resolution.set_process(false)
			start_step(0)
		return
	step_clock += delta
	if step_clock >= SETTLE + MEASURE:
		finish_step()
		if step + 1 < PHASES.size() * ROUNDS:
			start_step(step + 1)
		else:
			end_cycle()

func start_step(index: int) -> void:
	step = index
	step_clock = 0.0
	phase = PHASES[index % PHASES.size()]
	phase_samples = {}
	reset_samples(phase_samples)
	var view := get_viewport()
	game.sun.shadow_enabled = original.shadows and phase.shadows
	view.scaling_3d_scale = original.base * (0.5 if phase.half else 1.0)
	view.msaa_3d = original.msaa if phase.msaa else Viewport.MSAA_DISABLED
	label.text = "DIAGNOSI %d/%d: %s - resta fermo" % [index + 1, PHASES.size() * ROUNDS, phase.name]

func finish_step() -> void:
	var s := phase_samples
	var frames: int = s.frames
	if frames == 0:
		return
	print("DIAG|fase|%d|%s|fps %.1f|frame %.1f ms|peggiore %.0f ms|fisica %.1f ms|render cpu %.1f ms|gpu %.1f ms|disegni %d|primitive %d|3D %dp" % [
		step + 1, phase.name, 1000.0 / (s.total / frames), s.total / frames, s.worst,
		s.physics / frames, s.render_cpu / frames, s.gpu / frames,
		int(s.draws / frames), int(s.primitives / frames), height_3d()])

func end_cycle() -> void:
	step = -2
	var view := get_viewport()
	game.sun.shadow_enabled = original.shadows
	view.msaa_3d = original.msaa
	view.scaling_3d_scale = original.scale
	Quality.adaptive_level = original.adaptive_level
	if "adaptive_resolution" in game and is_instance_valid(game.adaptive_resolution):
		var adaptive: Node = game.adaptive_resolution
		adaptive.set_process(adaptive.get("active") == true)
		if adaptive.has_method("reset_measurement"):
			adaptive.reset_measurement()
	label.text = "DIAGNOSI finita: ora puoi guidare"
	print("DIAG|fine ciclo")
	get_tree().create_timer(6.0).timeout.connect(func() -> void: label.text = "")

func reset_window() -> void:
	reset_samples(window)

func reset_samples(target: Dictionary) -> void:
	for key in ["frames", "total", "worst", "physics", "render_cpu", "gpu", "draws", "primitives", "hitches"]:
		target[key] = 0.0
	target.frames = 0

func sample(target: Dictionary, frame_ms: float) -> void:
	if frame_ms > HITCH_MS:
		target.hitches += 1
		return
	target.frames += 1
	target.total += frame_ms
	target.worst = maxf(target.worst, frame_ms)
	target.physics += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	target.render_cpu += RenderingServer.viewport_get_measured_render_time_cpu(viewport_rid) + RenderingServer.get_frame_setup_time_cpu()
	target.gpu += RenderingServer.viewport_get_measured_render_time_gpu(viewport_rid)
	target.draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	target.primitives += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)

func height_3d() -> int:
	return roundi(get_viewport().get_visible_rect().size.y * get_viewport().scaling_3d_scale)

func write_periodic() -> void:
	var s := window
	var frames: int = s.frames
	if frames > 0:
		var where := ""
		if is_instance_valid(game) and is_instance_valid(game.get("vehicle")):
			var p: Vector3 = game.vehicle.global_position
			where = "|pos %d,%d|vel %.0f" % [roundi(p.x), roundi(p.z), absf(float(game.vehicle.get("speed")))]
		print("DIAG|log|fps %.1f|frame %.1f ms|peggiore %.0f ms|fisica %.1f ms|render cpu %.1f ms|gpu %.1f ms|disegni %d|primitive %d|3D %dp|scatti %d|vram %d MB%s" % [
			1000.0 / (s.total / frames), s.total / frames, s.worst, s.physics / frames,
			s.render_cpu / frames, s.gpu / frames, int(s.draws / frames), int(s.primitives / frames), height_3d(),
			int(s.hitches), int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0), where])
	reset_window()
