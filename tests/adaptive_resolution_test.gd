extends SceneTree
## Risoluzione adattiva: scale per livello, decisioni su finestre di FPS simulate, integrazione con la scala del 3D,
## predefinito per dispositivo e salvataggio. Le finestre di misura si passano a evaluate(): niente tempi reali.
const Quality = preload("res://scripts/utilities/quality.gd")
const Adaptive = preload("res://scripts/utilities/adaptive_resolution.gd")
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

## Un controllore già pronto a decidere (nessuna finestra di assestamento in sospeso).
func controller(base: float) -> Node:
	var node: Node = Adaptive.new()
	node.base_scale = base
	node.active = true
	node.settle = 0
	Quality.adaptive_level = 0
	return node

func feed(node: Node, fps: float, windows: int, hitch: bool = false) -> void:
	for i in windows:
		node.evaluate(fps, hitch)

func run() -> void:
	Quality.forced = false
	check(is_equal_approx(Quality.adaptive_scale(1.0, 0), 1.0) and is_equal_approx(Quality.adaptive_scale(1.0, 1), 0.85), "Livello 0 invariato, livello 1 al 85%")
	check(Quality.adaptive_scale(0.74, 9) >= 0.45 and Quality.adaptive_scale(0.4, 3) == 0.4, "Mai sotto il 45% (né sotto una scelta già più bassa)")
	check(Quality.max_adaptive_level(1.0) == 4 and Quality.max_adaptive_level(0.74) == 3 and Quality.max_adaptive_level(0.5) == 0 and Quality.max_adaptive_level(0.44) == 0, "Livelli disponibili secondo la scala scelta")

	var node := controller(1.0)
	feed(node, 40.0, 1)
	check(node.level == 0, "Un solo secondo lento non abbassa la risoluzione")
	feed(node, 62.0, 1)
	feed(node, 40.0, 1)
	check(node.level == 0, "Secondi lenti non consecutivi non contano")
	feed(node, 40.0, 1)
	check(node.level == 1 and Quality.adaptive_level == 1, "Due secondi lenti di fila: un livello in meno")
	feed(node, 30.0, 1)
	check(node.level == 1, "Subito dopo il cambio la finestra si ignora (assestamento)")
	node.free()
	# Ogni livello fa guadagnare FPS: la discesa continua finché serve.
	node = controller(1.0)
	for i in 20:
		node.evaluate(30.0 + 9.0 * node.level, false)
	check(node.level == 3, "Se ogni livello fa guadagnare FPS la discesa continua finché bastano (livello %d)" % node.level)
	node.free()

	node = controller(1.0)
	for i in 60:
		node.evaluate(20.0 + 7.0 * node.level, false)
	check(node.level == 4 and Quality.adaptive_level == 4, "Si ferma al livello massimo (%d)" % node.level)
	node.free()
	node = controller(0.44)
	feed(node, 20.0, 20)
	check(node.level == 0, "Con una risoluzione già bassa non c'è nulla da abbassare")
	node.free()

	# Collo di bottiglia che non dipende dai pixel (CPU): due abbassamenti inutili vengono annullati e si smette di provare.
	node = controller(1.0)
	feed(node, 40.0, 14)
	check(node.level == 0 and node.blocked_until > node.clock, "Senza alcun guadagno di FPS: livelli annullati e nuovi tentativi sospesi (%.0f s)" % node.block_seconds)
	var blocked_level: int = node.level
	feed(node, 40.0, 30)
	check(node.level == blocked_level, "Durante la sospensione non si abbassa più")
	feed(node, 40.0, 40)
	check(node.level == 0 and is_equal_approx(node.block_seconds, Adaptive.BLOCK_FIRST * 2.0 * 2.0) or node.level > 0, "Finita la sospensione ritenta, con attesa doppia la volta dopo")
	node.free()

	node = controller(1.0)
	feed(node, 56.0, 30)
	check(node.level == 0, "Zona intermedia (54–58 FPS): nessun cambiamento")
	feed(node, 5.0, 30, true)
	check(node.level == 0, "Fotogrammi anomali (caricamenti, ripresa dalla pausa): finestra scartata")
	node.free()

	node = controller(1.0)
	feed(node, 30.0, 2)
	feed(node, 30.0, 2)
	check(node.level == 1, "Pronto a provare la risalita (livello 1)")
	feed(node, 60.0, 7)
	check(node.level == 1, "Prima di %d secondi di FPS regolari non risale" % int(Adaptive.PROBE_FIRST))
	feed(node, 60.0, 3)
	check(node.level == 0, "Dopo gli FPS regolari prova a risalire")
	# Tentativo fallito: ricade subito, l'attesa raddoppia.
	feed(node, 30.0, 2)
	feed(node, 30.0, 2)
	check(node.level == 1 and is_equal_approx(node.probe_wait, Adaptive.PROBE_FIRST * 2.0), "Risalita fallita: ricade e aspetta il doppio (%.0f s)" % node.probe_wait)
	feed(node, 60.0, 14)
	check(node.level == 1, "Con l'attesa raddoppiata non risale dopo 14 secondi")
	feed(node, 60.0, 4)
	check(node.level == 0, "Risale dopo 16 secondi regolari")
	# Risalita riuscita: l'attesa torna quella iniziale.
	feed(node, 60.0, 25)
	node.evaluate(60.0, false)
	check(node.level == 0 and is_equal_approx(node.probe_wait, Adaptive.PROBE_FIRST), "Risalita riuscita: l'attesa si azzera")
	node.free()

	node = controller(1.0)
	feed(node, 30.0, 4)
	check(node.level >= 1, "Abbassata prima di disattivare")
	node.set_enabled(false)
	check(node.level == 0 and Quality.adaptive_level == 0 and not node.active, "Disattivando si torna alla risoluzione scelta")
	node.free()
	Quality.adaptive_level = 0

	# Predefinito per dispositivo e salvataggio.
	DirAccess.make_dir_recursive_absolute("res://build/verifica")
	var filename := "res://build/verifica/adaptive-test-save.json"
	Quality.forced = false
	var desktop := Store.new()
	desktop.path = filename
	desktop.restore()
	check(not desktop.settings.adaptive, "Computer: risoluzione adattiva spenta di partenza")
	Quality.forced = true
	var phone := Store.new()
	phone.path = filename
	phone.restore()
	check(phone.settings.adaptive, "Dispositivo mobile: risoluzione adattiva accesa di partenza")
	phone.settings.adaptive = false
	check(phone.save(), "Scelta di spegnerla salvata")
	var reopened := Store.new()
	reopened.path = filename
	reopened.restore()
	check(not reopened.settings.adaptive, "Il dispositivo mobile rispetta la scelta salvata")
	var file := FileAccess.open(filename, FileAccess.WRITE)
	file.store_string('{"version": 1, "settings": {"adaptive": "si"}}')
	file.close()
	var invalid := Store.new()
	invalid.path = filename
	invalid.restore()
	check(invalid.settings.adaptive, "Valore non valido: predefinito del dispositivo")
	Quality.forced = false
	for suffix in ["", ".bak", ".tmp", ".corrupt"]:
		if FileAccess.file_exists(filename + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(filename + suffix))

	# Integrazione: la scala del 3D segue il livello e torna indietro.
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	var settings: Dictionary = main.save_store.settings
	root.size = Vector2i(1600, 1200)
	settings.adaptive = true
	settings.resolution = 0
	main.apply_settings()
	check(is_equal_approx(root.scaling_3d_scale, 1.0), "Adattiva accesa a piena risoluzione: nessuna riduzione")
	var driver: Node = main.adaptive_resolution
	driver.settle = 0
	driver.evaluate(30.0, false)
	driver.evaluate(30.0, false)
	check(driver.level == 1 and is_equal_approx(root.scaling_3d_scale, 0.85), "Due secondi lenti: il 3D scende all'85%% (%s)" % str(root.scaling_3d_scale))
	check(Quality.summary(root.size, 0, 1) != "" and Quality.adaptive_summary(root.size, 0).contains("calano"), "Frasi del menu con la risoluzione adattiva")
	settings.adaptive = false
	main.apply_settings()
	check(is_equal_approx(root.scaling_3d_scale, 1.0) and driver.level == 0, "Spenta: il 3D torna alla risoluzione scelta")
	settings.adaptive = true
	settings.resolution = 540
	main.apply_settings()
	check(driver.level == 0, "Risoluzione scelta bassa: nessun livello disponibile")
	settings.adaptive = false
	settings.resolution = 0
	main.apply_settings()

	# Il menu ha l'interruttore e lo registra.
	main.hud.show_display_settings()
	var toggle: CheckButton = null
	for child in main.hud.content.get_children():
		if child is CheckButton and (child as CheckButton).text.begins_with("Risoluzione adattiva"):
			toggle = child
	check(toggle != null and not toggle.button_pressed, "Pagina dello schermo: interruttore Risoluzione adattiva")
	toggle.button_pressed = true
	check(main.save_store.settings.adaptive and driver.active, "Interruttore acceso: la risoluzione adattiva parte")
	toggle.button_pressed = false
	check(not main.save_store.settings.adaptive and not driver.active, "Interruttore spento: si ferma")

	main.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(100)
	Quality.adaptive_level = 0
	print("Risoluzione adattiva: ", "tutto superato" if failures == 0 else "%d errori" % failures)
	quit(1 if failures > 0 else 0)
