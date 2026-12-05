extends SceneTree
## Contatore FPS: interruttore nelle impostazioni, salvataggio, aggiornamento del testo e comportamento in pausa.
const FpsCounter = preload("res://scripts/ui/fps_counter.gd")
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

func fps_toggle(main: Node3D) -> CheckButton:
	for child in main.hud.content.get_children():
		if child is CheckButton and (child as CheckButton).text.contains("FPS"):
			return child
	return null

func run() -> void:
	check(FpsCounter.describe(59.6, 16.78, 31.2) == "60 FPS  ·  16,8 ms  ·  picco 31 ms", "Testo: FPS, tempo medio con la virgola e picco")
	check(FpsCounter.describe(59.6, 16.78, 31.2, 720).ends_with("3D 720p") and not FpsCounter.describe(59.6, 16.78, 31.2).contains("3D"), "Se il 3D è ridotto compare la risoluzione su una seconda riga")
	check(FpsCounter.color_for(60.0) != FpsCounter.color_for(40.0) and FpsCounter.color_for(40.0) != FpsCounter.color_for(12.0), "Colore diverso per fluido, a scatti e pesante")
	check(Store.DEFAULTS.show_fps == false, "Contatore spento per impostazione predefinita")

	DirAccess.make_dir_recursive_absolute("res://build/verifica")
	var filename := "res://build/verifica/fps-test-save.json"
	var store := Store.new()
	store.path = filename
	store.restore()
	check(not store.settings.show_fps, "Primo avvio: contatore spento")
	store.settings.show_fps = true
	check(store.save(), "Salvataggio con il contatore acceso")
	var reopened := Store.new()
	reopened.path = filename
	reopened.restore()
	check(reopened.settings.show_fps, "Riapertura conserva il contatore acceso")
	var file := FileAccess.open(filename, FileAccess.WRITE)
	file.store_string('{"version": 1, "settings": {"show_fps": "si"}}')
	file.close()
	var invalid := Store.new()
	invalid.path = filename
	invalid.restore()
	check(not invalid.settings.show_fps, "Valore non valido: contatore spento")
	for suffix in ["", ".bak", ".tmp", ".corrupt"]:
		if FileAccess.file_exists(filename + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(filename + suffix))

	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	var counter: CanvasLayer = main.fps_counter
	check(counter != null and not counter.visible, "Partita nuova: contatore nascosto")
	check(counter.layer > main.hud.layer, "Contatore sopra HUD e menu")
	check(counter.label.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Il contatore non intercetta mouse né tocco")
	check(counter.process_mode == Node.PROCESS_MODE_ALWAYS, "Il contatore continua anche in pausa")

	main.hud.show_settings()
	var toggle := fps_toggle(main)
	check(toggle != null and not toggle.button_pressed, "Impostazioni: interruttore Contatore FPS spento")
	var toggles: Array = []
	for child in main.hud.content.get_children():
		if child is CheckButton:
			toggles.append(child)
	var reachable := true
	for item: CheckButton in toggles:
		reachable = reachable and not item.focus_neighbor_bottom.is_empty() and not item.focus_neighbor_top.is_empty()
	check(toggles.size() >= 4 and reachable, "Tutti gli interruttori raggiungibili con tastiera e controller (%d)" % toggles.size())

	toggle.button_pressed = true
	check(main.save_store.settings.show_fps and counter.visible and counter.is_processing(), "Interruttore acceso: contatore visibile e attivo subito")
	# Il contatore misura il tempo reale: con --fixed-fps i fotogrammi sono più rapidi del tempo simulato, quindi si
	# attende in tempo reale la prima misura invece di contare i fotogrammi.
	var started := Time.get_ticks_msec()
	while counter.label.text.contains("…") and Time.get_ticks_msec() - started < 3000:
		await process_frame
	var text: String = counter.label.text
	check(text.contains("FPS") and not text.contains("…") and text.contains("ms"), "Mostra una misura entro pochi istanti: «%s»" % text)
	var right_edge: float = counter.label.position.x + counter.label.size.x
	check(absf(right_edge - FpsCounter.RIGHT_EDGE) < 2.0, "Bordo destro fermo a x = %d" % int(FpsCounter.RIGHT_EDGE))

	# Muovere un'altra impostazione non azzera la misura in corso.
	main.apply_settings()
	check(not counter.label.text.contains("…"), "Riapplicare le impostazioni non azzera la misura")

	paused = true
	var frames_before: int = counter.frames
	await create_timer(0.3).timeout
	check(counter.is_processing() and (counter.frames != frames_before or counter.label.text != text), "In pausa il contatore continua a misurare")
	paused = false

	toggle.button_pressed = false
	check(not main.save_store.settings.show_fps and not counter.visible and not counter.is_processing(), "Interruttore spento: contatore nascosto e fermo")

	main.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(100)
	print("Contatore FPS: ", "tutto superato" if failures == 0 else "%d errori" % failures)
	quit(1 if failures > 0 else 0)
