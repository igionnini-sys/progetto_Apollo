extends SceneTree
## Finestra reale: risoluzione in finestra, schermo intero e scala del 3D. Richiede il renderer reale e per un
## istante cambia la finestra del computer che esegue il test: da lanciare senza --headless.
const Quality = preload("res://scripts/utilities/quality.gd")
const DisplayOptions = preload("res://scripts/utilities/display_options.gd")
var failures := 0

func check(condition: bool, message: String) -> void:
	if condition:
		print("OK: ", message)
	else:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func settle() -> void:
	for i in 12:
		await process_frame
	await create_timer(0.3).timeout

## Il sistema operativo cambia la finestra con un certo ritardo (più lungo se il computer è carico): si attende
## la condizione fino a 5 secondi invece di contare i fotogrammi.
func wait_until(condition: Callable) -> void:
	var started := Time.get_ticks_msec()
	while not condition.call() and Time.get_ticks_msec() - started < 5000:
		await process_frame
	await settle()

func run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Il test della finestra richiede il renderer reale.")
		quit(1)
		return
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await settle()
	var settings: Dictionary = main.save_store.settings
	var window: Window = root
	var screen: Vector2i = DisplayServer.screen_get_size(window.current_screen)
	check(window.mode == Window.MODE_WINDOWED, "Si parte in finestra")
	check(root.scaling_3d_scale == 1.0 and root.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR, "Impostazioni predefinite: 3D a piena risoluzione, nessun upscaler")

	var options := DisplayOptions.choices(screen)
	var small := 720 if 720 in options else options[options.size() - 1]
	settings.resolution = small
	main.apply_settings()
	await wait_until(func(): return absi(window.size.y - small) <= 1)
	check(window.mode == Window.MODE_WINDOWED and absi(window.size.y - small) <= 1, "Risoluzione %dp in finestra: finestra alta %d px" % [small, window.size.y])
	check(root.scaling_3d_scale == 1.0, "In finestra alla risoluzione scelta il 3D non viene ingrandito")

	# Ingrandendo la finestra a mano il 3D resta alla risoluzione scelta e viene ingrandito dall'upscaler.
	var upscalers := Quality.available_upscalers()
	settings.upscaler = upscalers[upscalers.size() - 1]
	window.size = Vector2i(roundi(small * 2 * 16.0 / 9.0), small * 2)
	main.apply_settings()
	await settle()
	check(is_equal_approx(root.scaling_3d_scale, 0.5), "Finestra doppia: 3D disegnato a metà (%s)" % str(root.scaling_3d_scale))
	check(root.scaling_3d_mode == Quality.scaling_mode(0.5, int(settings.upscaler)) and root.scaling_3d_mode != Viewport.SCALING_3D_MODE_BILINEAR or upscalers.size() == 1, "Upscaler applicato (%d)" % root.scaling_3d_mode)
	if upscalers.size() > 2:
		check(root.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2, "FSR 2.2 attivo")
	settings.upscaler = 0
	main.apply_settings()
	check(root.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR and is_equal_approx(root.scaling_3d_scale, 0.5), "Bilineare: stessa scala, filtro semplice")

	settings.fullscreen = true
	main.apply_settings()
	await wait_until(func(): return window.mode == Window.MODE_FULLSCREEN)
	check(window.mode == Window.MODE_FULLSCREEN, "Schermo intero attivato")
	var expected := Quality.render_scale(window.size, small)
	check(is_equal_approx(root.scaling_3d_scale, expected) and expected <= 1.0, "In schermo intero il 3D usa la risoluzione scelta (scala %.2f)" % root.scaling_3d_scale)

	settings.fullscreen = false
	main.apply_settings()
	await wait_until(func(): return window.mode == Window.MODE_WINDOWED and absi(window.size.y - small) <= 1)
	check(window.mode == Window.MODE_WINDOWED and absi(window.size.y - small) <= 1, "Ritorno in finestra alla risoluzione scelta (%s)" % str(window.size))
	check(is_equal_approx(root.scaling_3d_scale, 1.0), "Di nuovo a piena risoluzione")

	# Ripristino dello stato di partenza.
	settings.resolution = 0
	settings.upscaler = 1
	main.apply_settings()
	main.queue_free()
	await process_frame
	await process_frame
	print("Finestra reale: ", "tutto superato" if failures == 0 else "%d errori" % failures)
	quit(1 if failures > 0 else 0)
