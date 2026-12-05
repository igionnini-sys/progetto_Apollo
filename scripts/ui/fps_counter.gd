extends CanvasLayer
## Contatore dei fotogrammi al secondo, attivabile dalle impostazioni (chiave salvata `show_fps`).
## Sta in un livello proprio, sopra HUD e menu, e continua ad aggiornarsi anche in pausa: così l'effetto di una
## modifica grafica si vede subito dalle impostazioni. Non intercetta mai il mouse né il tocco.
const REFRESH_SECONDS := 0.5
## Estremo destro del contatore nelle coordinate 1920 × 1080 dell'interfaccia: lascia libero il pannello
## della velocità (da x = 1560) e il pulsante «Nascondi comandi» dei dispositivi touch (fino a x = 1145).
const RIGHT_EDGE := 1536.0
const TOP := 10.0

var label: Label
var active := false
var frames := 0
var window_start_usec := 0
var last_frame_usec := 0
var worst_usec := 0

func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	label = Label.new()
	label.name = "Fps"
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color("e6ecea"))
	var backdrop := StyleBoxFlat.new()
	backdrop.bg_color = Color(0.06, 0.16, 0.21, 0.78)
	backdrop.set_corner_radius_all(10)
	backdrop.content_margin_left = 14
	backdrop.content_margin_right = 14
	backdrop.content_margin_top = 5
	backdrop.content_margin_bottom = 5
	label.add_theme_stylebox_override("normal", backdrop)
	add_child(label)
	visible = false
	set_process(false)

## Chiamata a ogni applicazione delle impostazioni: non fa nulla se lo stato non cambia, così muovere un cursore
## non azzera la misura in corso.
func set_enabled(enabled: bool) -> void:
	if enabled == active:
		return
	active = enabled
	visible = enabled
	set_process(enabled)
	frames = 0
	worst_usec = 0
	window_start_usec = Time.get_ticks_usec()
	last_frame_usec = window_start_usec
	if enabled:
		show_text("FPS …", Color("e6ecea"))

func _process(_delta: float) -> void:
	# Tempo reale: non dipende da Engine.time_scale né dalla pausa.
	var now := Time.get_ticks_usec()
	worst_usec = maxi(worst_usec, now - last_frame_usec)
	last_frame_usec = now
	frames += 1
	var elapsed := (now - window_start_usec) / 1000000.0
	if elapsed < REFRESH_SECONDS:
		return
	var fps := frames / elapsed
	show_text(describe(fps, 1000.0 / maxf(fps, 0.001), worst_usec / 1000.0, rendered_height()), color_for(fps))
	frames = 0
	worst_usec = 0
	window_start_usec = now

## «60 FPS · 16,7 ms · picco 21 ms»: media, tempo medio del fotogramma e fotogramma più lento dell'intervallo.
## Se il 3D è disegnato a una risoluzione ridotta (scelta o adattiva) aggiunge una seconda riga «3D 720p»: su una riga
## sola il pannello arriverebbe sotto il pulsante «Nascondi comandi» dei dispositivi touch.
static func describe(fps: float, frame_ms: float, worst_ms: float, render_height: int = 0) -> String:
	var text := "%d FPS  ·  %s ms  ·  picco %d ms" % [roundi(fps), ("%.1f" % frame_ms).replace(".", ","), roundi(worst_ms)]
	if render_height > 0:
		text += "\n3D %dp" % render_height
	return text

## Lato corto del 3D in pixel se è ridotto rispetto alla finestra, altrimenti 0 (piena risoluzione: non serve dirlo).
func rendered_height() -> int:
	var viewport := get_viewport()
	if viewport.scaling_3d_scale >= 0.999:
		return 0
	var window_size: Vector2i = (viewport as Window).size if viewport is Window else Vector2i(viewport.get_visible_rect().size)
	return roundi(mini(window_size.x, window_size.y) * viewport.scaling_3d_scale)

## Verde se fluido, ambra se a scatti, rosso se pesante.
static func color_for(fps: float) -> Color:
	if fps >= 55.0:
		return Color("9be29b")
	return Color("ffd27a") if fps >= 30.0 else Color("ff8a7a")

func show_text(text: String, color: Color) -> void:
	label.text = text
	label.add_theme_color_override("font_color", color)
	# Il bordo destro resta fermo mentre la larghezza del testo cambia.
	label.reset_size()
	label.position = Vector2(RIGHT_EDGE - label.size.x, TOP)
