extends SceneTree
## Schermo intero, risoluzione e upscaling: calcolo della scala, scelte del menu, salvataggio e pagina delle impostazioni.
## La parte che tocca la finestra reale è in tests/display_window_test.gd (richiede il renderer reale).
const Quality = preload("res://scripts/utilities/quality.gd")
const DisplayOptions = preload("res://scripts/utilities/display_options.gd")
const Store = preload("res://scripts/utilities/save_store.gd")
var failures := 0

func check(condition: bool, message: String) -> void:
	if condition:
		print("OK: ", message)
	else:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func reopen(path: String, text: String) -> Store:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	var store := Store.new()
	store.path = path
	store.restore()
	return store

func run() -> void:
	Quality.forced = false
	var monitor := Vector2i(2560, 1440)
	check(Quality.render_scale(monitor) == 1.0, "Desktop, automatica: piena risoluzione")
	check(is_equal_approx(Quality.render_scale(monitor, 1080), 0.75), "1080p su schermo 1440p: tre quarti")
	check(Quality.render_scale(Vector2i(1920, 1080), 1440) == 1.0, "Risoluzione più alta dello schermo: mai oltre il 100%")
	check(Quality.render_scale(Vector2i(3840, 2160), 540) == 0.3, "Riduzione limitata al 30%")
	check(Quality.render_scale(monitor, Quality.NATIVE) == 1.0, "Nativa: piena risoluzione")
	Quality.forced = true
	check(is_equal_approx(Quality.render_scale(Vector2i(2712, 1220)), 900.0 / 1220.0), "Mobile, automatica: 900 px di lato corto")
	check(Quality.render_scale(Vector2i(2712, 1220), Quality.NATIVE) == 1.0, "Mobile, nativa: piena risoluzione")
	check(is_equal_approx(Quality.render_scale(Vector2i(2712, 1220), 720), 720.0 / 1220.0), "Mobile, 720p: lato corto a 720 px")
	Quality.forced = false

	var method := RenderingServer.get_current_rendering_method()
	var available := Quality.available_upscalers()
	check(str(available) == ("[0, 1, 2]" if method == "forward_plus" else "[0]"), "Upscaler disponibili secondo il renderer (%s): %s" % [method, str(available)])
	check(Quality.scaling_mode(1.0, 2) == Viewport.SCALING_3D_MODE_BILINEAR, "A piena risoluzione nessun upscaler (niente sbavature di FSR 2.2)")
	check(Quality.scaling_mode(0.6, 0) == Viewport.SCALING_3D_MODE_BILINEAR, "Bilineare scelto: bilineare")
	if method == "forward_plus":
		check(Quality.scaling_mode(0.6, 1) == Viewport.SCALING_3D_MODE_FSR and Quality.scaling_mode(0.6, 2) == Viewport.SCALING_3D_MODE_FSR2, "FSR 1.0 e 2.2 con Forward+")
	else:
		check(Quality.scaling_mode(0.6, 2) == Viewport.SCALING_3D_MODE_BILINEAR, "Senza Vulkan FSR ricade sul bilineare")
	check(Quality.UPSCALER_NAMES.size() == 3 and Quality.UPSCALER_NAMES[1] == "FSR 1.0", "Nomi degli upscaler in ordine di indice")
	check(Quality.summary(Vector2i(2560, 1440), 0, 1).contains("2560 × 1440") and Quality.summary(Vector2i(2560, 1440), 720, 0).contains("1280 × 720"), "Frase del menu con le dimensioni reali")

	check(str(DisplayOptions.choices(monitor)) == "[0, 1080, 900, 720, 540]", "Scelte per 1440p: automatica e quelle più basse")
	check(DisplayOptions.choices(Vector2i(3840, 2160))[1] == 1440 and DisplayOptions.choices(Vector2i(3840, 2160)).size() == 6, "Scelte per 4K: da 1440p in giù")
	check(str(DisplayOptions.choices(Vector2i(1366, 768))) == "[0, 720, 540]", "Scelte per un portatile 1366 × 768")
	Quality.forced = true
	check(str(DisplayOptions.choices(Vector2i(2712, 1220))) == "[0, 100000, 1080, 720, 540]", "Scelte su Android: 900p automatica, nativa e più basse")
	check(DisplayOptions.label(0, Vector2i(2712, 1220)) == "Automatica · 900p" and DisplayOptions.label(Quality.NATIVE, Vector2i(2712, 1220)) == "Nativa · 1220p", "Etichette su Android")
	Quality.forced = false
	check(DisplayOptions.label(0, monitor) == "Nativa · 2560 × 1440" and DisplayOptions.label(1080, monitor) == "1080p", "Etichette sul desktop")
	check(DisplayOptions.step(0, monitor) == 1080 and DisplayOptions.step(540, monitor) == 0 and DisplayOptions.step(720, monitor, -1) == 900, "Cambio di scelta circolare, avanti e indietro")
	check(DisplayOptions.step(2160, monitor) == 0, "Valore salvato non più disponibile: riparte dalla prima scelta")
	check(DisplayOptions.window_size_for(1080, Vector2i(2560, 1392)) == Vector2i(1920, 1080), "Finestra 1080p sullo schermo grande: 1920 × 1080")
	var fitted := DisplayOptions.window_size_for(720, Vector2i(1366, 728))
	check(fitted.y <= 728 - DisplayOptions.WINDOW_MARGIN and absf(float(fitted.x) / fitted.y - 16.0 / 9.0) < 0.01, "Finestra troppo grande ridotta per starci, stesse proporzioni (%s)" % str(fitted))

	DirAccess.make_dir_recursive_absolute("res://build/verifica")
	var filename := "res://build/verifica/display-test-save.json"
	var fresh := Store.new()
	fresh.path = filename
	fresh.restore()
	check(not fresh.settings.fullscreen and fresh.settings.resolution == 0 and fresh.settings.upscaler == 1, "Predefiniti: finestra, risoluzione automatica, FSR 1.0")
	fresh.settings.fullscreen = true
	fresh.settings.resolution = 1080
	fresh.settings.upscaler = 2
	check(fresh.save(), "Salvataggio delle scelte di schermo")
	var reopened := Store.new()
	reopened.path = filename
	reopened.restore()
	check(reopened.settings.fullscreen and reopened.settings.resolution == 1080 and reopened.settings.upscaler == 2 and reopened.settings.resolution is int, "Riapertura conserva schermo intero, risoluzione e upscaler")
	var wrong := reopen(filename, '{"version": 1, "settings": {"fullscreen": "si", "resolution": 7, "upscaler": 9}}')
	check(not wrong.settings.fullscreen and wrong.settings.resolution == 0 and wrong.settings.upscaler == 1, "Valori fuori scala o di tipo sbagliato: predefiniti")
	var odd := reopen(filename, '{"version": 1, "settings": {"resolution": 1080.5, "upscaler": "FSR"}}')
	check(odd.settings.resolution == 0 and odd.settings.upscaler == 1, "Decimali e testo rifiutati")
	var native := reopen(filename, '{"version": 1, "settings": {"resolution": 100000, "upscaler": 0}}')
	check(native.settings.resolution == Quality.NATIVE and native.settings.upscaler == 0, "Nativa e bilineare accettati")
	for suffix in ["", ".bak", ".tmp", ".corrupt"]:
		if FileAccess.file_exists(filename + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(filename + suffix))

	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	main.hud.show_settings()
	var display_button: Button = null
	for child in main.hud.content.get_children():
		if child is Button and (child as Button).text.contains("risoluzione"):
			display_button = child
	check(display_button != null, "Impostazioni: pulsante verso Schermo, risoluzione e upscaling")
	display_button.pressed.emit()
	check(main.hud.submenu == "display" and main.hud.content.get_child(1).text == "Schermo e grafica", "Si apre la pagina dello schermo")
	var fullscreen: CheckButton = null
	var buttons: Array[Button] = []
	for child in main.hud.content.get_children():
		if child is CheckButton:
			if (child as CheckButton).text == "Schermo intero":
				fullscreen = child
		elif child is Button:
			buttons.append(child)
	check((fullscreen != null) == DisplayOptions.can_change_window(), "Interruttore Schermo intero presente solo sul computer")
	var resolution_button: Button = null
	var upscaler_button: Button = null
	for item in buttons:
		if item.text.contains("Risoluzione"):
			resolution_button = item
		elif item.text.contains("Upscaling"):
			upscaler_button = item
	check(resolution_button != null and (upscaler_button != null) == (Quality.available_upscalers().size() > 1), "Risoluzione sempre presente, upscaling solo dove FSR è disponibile")
	var before: int = main.save_store.settings.resolution
	resolution_button.pressed.emit()
	check(main.save_store.settings.resolution != before or DisplayOptions.choices(DisplayServer.screen_get_size()).size() == 1, "Il pulsante cambia la risoluzione")
	main.save_store.settings.resolution = 0
	if upscaler_button != null:
		upscaler_button.pressed.emit()
		check(main.save_store.settings.upscaler == 2 and upscaler_button.text.contains("FSR 2.2"), "Il pulsante passa a FSR 2.2")
		upscaler_button.pressed.emit()
		upscaler_button.pressed.emit()
		check(main.save_store.settings.upscaler == 1, "Dopo FSR 2.2 e bilineare si torna a FSR 1.0")
	if fullscreen != null:
		fullscreen.button_pressed = true
		check(main.save_store.settings.fullscreen, "Interruttore: schermo intero registrato nelle impostazioni")
		fullscreen.button_pressed = false
		check(not main.save_store.settings.fullscreen, "Interruttore: ritorno alla finestra")
	var reachable := true
	for item in buttons:
		reachable = reachable and not item.focus_neighbor_bottom.is_empty()
	check(reachable, "Pulsanti raggiungibili con tastiera e controller")
	check(main.hud.close_submenu() and main.hud.submenu == "settings", "Indietro (o Esc) riporta alle impostazioni")
	main.save_store.settings.resolution = 0

	main.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(100)
	print("Schermo e risoluzione: ", "tutto superato" if failures == 0 else "%d errori" % failures)
	quit(1 if failures > 0 else 0)
