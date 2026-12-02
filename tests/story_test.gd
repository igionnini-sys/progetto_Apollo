extends SceneTree
const Family = preload("res://scripts/characters/family_profile.gd")
var failures: int = 0
var checks: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	checks += 1
	if condition:
		print("OK: " + message)
	else:
		failures += 1
		push_error(message)

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func capture(path: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/verifica/" + path + ".png")

func next_line(main: Node3D) -> void:
	main.dialogue.advance()

func run() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/verifica")
	var family_file := "user://apollo_test_family.json"
	var file := FileAccess.open(family_file, FileAccess.WRITE)
	file.store_string('{"granddaughter":{"name":"Luna","shirt":"f0be69","hair":"colore non valido"}}')
	file.close()
	var family := Family.load_profile(family_file)
	check(family.granddaughter.name == "Luna" and family.granddaughter.shirt == "f0be69" and family.granddaughter.hair == "795b48", "Configurazione personaggi parziale e colori invalidi gestiti")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(family_file))
	set_meta("apollo_story_rewards", [])
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	main.use_volpiano = true
	main.selected_story = "school"
	root.add_child(main)
	main.visit_story("parking")
	check(not main.is_queued_for_deletion(), "La sfida parcheggio non è più accessibile")
	main.start()
	check(paused and not main.vehicle.enabled and not main.mission.active, "Introduzione ferma Apollo e la missione")
	var origin: Vector3 = main.vehicle.position
	Input.action_press("accelerate")
	await frames(30)
	Input.action_release("accelerate")
	check(main.vehicle.position.is_equal_approx(origin), "Accelerazione durante il dialogo non muove il mezzo")
	main.toggle_pause()
	check(paused and main.story_state == "intro", "Esc non aggira l'introduzione")
	check(main.vehicle.visual.passengers.size() == 2, "Due personaggi seduti modulari")
	for passenger: Node3D in main.vehicle.visual.passengers:
		check(passenger.get_node("CinturaDiagonale").visible and passenger.get_node("CinturaAddominale").visible, "Cintura diagonale e addominale presenti")
	await capture("fase5-introduzione")
	var first_line: String = main.dialogue.current_text
	next_line(main)
	check(main.dialogue.current_text != first_line and main.dialogue.index == 1, "Avanti cambia interlocutore e battuta")
	main.menu()
	main.start()
	check(main.dialogue.index == 0 and main.story_state == "intro", "Abbandono e riavvio ripartono dall'introduzione")
	while main.story_state == "intro":
		next_line(main)
	check(not paused and main.vehicle.enabled and main.mission.active and main.story_state == "driving", "Fine introduzione attiva la guida")
	check(main.mission.crates.size() >= 20 and main.mission.crates.all(func(c: Node3D) -> bool: return main.mission.clear_roadside(c.position, 0.6)), "Almeno 20 casse (evento crates_20 raggiungibile) e tutte fuori da sottopasso ed edifici")
	check(main.mission.walkers.is_empty(), "Nessun passante nella missione scuola")
	check(main.mission.coins.size() > 0 and Vector2(main.mission.coins[0].position.x - main.vehicle.position.x, main.mission.coins[0].position.z - main.vehicle.position.z).length() < 25.0, "Prima moneta già nel tratto iniziale del percorso")
	check(main.audio.sfx_pool.size() >= 4 and main.audio.sfx_clips.has("coin"), "Pool audio ed effetti pre-generati pronti")
	set_meta("apollo_reduced_motion", true)
	var coin_rot: float = main.mission.coins[0].rotation.y
	var bill_rot: float = main.mission.bills[0].rotation.y
	main.mission.coins[0]._process(0.5)
	main.mission.bills[0]._process(0.5)
	check(is_equal_approx(main.mission.coins[0].rotation.y, coin_rot) and is_equal_approx(main.mission.bills[0].rotation.y, bill_rot), "Movimenti ridotti ferma monete e banconote")
	set_meta("apollo_reduced_motion", false)
	var Controls := preload("res://scripts/utilities/controls.gd")
	var prev_pad: bool = Controls.gamepad
	var prev_touch: bool = Controls.touch_mode
	Controls.touch_mode = false
	Controls.gamepad = false
	var kb_rev: String = Controls.reverse_hint()
	Controls.gamepad = true
	var pad_rev: String = Controls.reverse_hint()
	Controls.touch_mode = true
	var touch_rev: String = Controls.reverse_hint()
	Controls.gamepad = prev_pad
	Controls.touch_mode = prev_touch
	check(kb_rev == "S" and pad_rev == "LT o B" and touch_rev == "R", "Suggerimento retromarcia adattato a tastiera, controller e touch")
	# Coda battute e priorità dell'avviso di arrivo.
	main.dialogue.clear_said_lines()
	main.dialogue.seen.erase("midway")
	main.dialogue.seen.erase("arrival")
	main.dialogue.say("midway", false)
	main.dialogue.say("coins_15", false)
	check(main.dialogue.said_queue.size() == 1, "Eventi ravvicinati vengono messi in coda")
	main.dialogue.say("arrival", false, true)
	check(main.dialogue.said_queue.is_empty() and "cerchio azzurro" in main.dialogue.current_text, "Avviso di arrivo ha priorità immediata sulla coda")
	main.dialogue.clear_said_lines()
	main.dialogue.seen.clear()
	main.toggle_pause()
	check(paused, "Pausa disponibile durante la storia")
	var menu_buttons: Array[String] = []
	for node in main.hud.content.get_children():
		if node is Button:
			menu_buttons.append(node.text)
		elif node is HBoxContainer:
			for sub in node.get_children():
				if sub is Button:
					menu_buttons.append(sub.text)
	check("Missione 2 - Le consegne di Gino" in menu_buttons and "Il nostro album" in menu_buttons, "Missioni e album raggiungibili dal menu")
	main.resume_game()
	check(not paused, "Ripresa della guida narrativa")
	# Percorrenza di tutti i segmenti con input fisico; orientamento impostato alle giunzioni.
	for i in main.mission.points.size():
		var target_radius := 0.9 if i < main.mission.departure_points else 1.5
		var target: Vector3 = main.mission.points[i]
		var offset: Vector3 = target - main.vehicle.position
		main.vehicle.rotation.y = atan2(-offset.x, -offset.z)
		var reached := false
		if "--visual-only" in OS.get_cmdline_user_args():
			var start: Vector3 = main.vehicle.position
			var steps := maxi(1, ceili(start.distance_to(target)/2.0))
			for step in range(1, steps+1):
				main.vehicle.position = start.lerp(target, float(step)/steps)
				await physics_frame
			reached = true
		else:
			main.vehicle.max_speed = 3.0
			Input.action_press("accelerate")
			for step in maxi(3600, ceili(offset.length() / 3.0 * 75.0)):
				if Vector2(main.vehicle.position.x-target.x, main.vehicle.position.z-target.z).length() < target_radius:
					reached = true
					break
				await physics_frame
			Input.action_release("accelerate")
		check(reached, "Segmento narrativo %d raggiunto" % (i+1))
		if not reached:
			break
	Input.action_press("brake")
	await frames(100)
	Input.action_release("brake")
	check(main.mission.finished and main.story_state == "ending" and paused, "Arresto finale apre l'epilogo")
	check(main.mission.collected_stars == 3, "Tre stelle raccolte lungo la strada senza uscire dal percorso")
	# Il finale «fino all'ultimo centesimo» richiede tutto: deve essere raggiungibile restando sulla strada.
	check(main.mission.money_total_cents > 0 and main.mission.money_cents == main.mission.money_total_cents and main.mission.money_result() == "win",
		"Tutto il portafoglio recuperato lungo la strada (€ %s / %s)" % [main.mission.euro(main.mission.money_cents), main.mission.euro(main.mission.money_total_cents)])
	var collected_cents: int = main.mission.money_cents
	main.mission.money_cents = main.mission.money_total_cents - main.mission.COIN_CENTS
	check(main.mission.money_result() == "ok", "Con una sola moneta mancante non si ottiene il finale «nemmeno un centesimo perso»")
	main.mission.money_cents = collected_cents
	await capture("fase5-arrivo")
	while main.story_state == "ending":
		next_line(main)
	check(main.story_state == "complete" and "school" in get_meta("apollo_story_rewards", []), "Epilogo assegna la medaglia della scuola")
	var complete_texts: Array[String] = []
	for child in main.hud.content.get_children():
		if child is Label or child is Button:
			complete_texts.append(child.text)
	check("Missione 2 - Le consegne di Gino" in complete_texts and complete_texts.any(func(t: String) -> bool: return "nuovo traguardo!" in t) and complete_texts.any(func(t: String) -> bool: return "Record: 3 / 3" in t), "Schermata finale mostra record stelle, nuovi traguardi e passaggio a Missione 2")
	await capture("fase5-completamento")
	# Una cassa sfondata sparisce dopo tre secondi ma resta della missione, che la libera al riavvio.
	var smashed: Node3D = main.mission.crates[0]
	if not smashed.smashed:
		smashed.smash(Vector3.FORWARD)
	smashed._process(3.1)
	check(is_instance_valid(smashed) and not smashed.visible and not smashed.is_processing(), "Cassa sfondata nascosta e ancora nella missione")
	var old_crates: Array[Node3D] = main.mission.crates.duplicate()
	main.start()
	check(main.mission.collected_stars == 0 and main.story_state == "intro", "Nuovo viaggio azzera le stelle e riavvia l'introduzione")
	check(main.mission.walkers.is_empty(), "Nessun passante dopo il riavvio della missione")
	check(old_crates.all(func(crate: Node3D) -> bool: return crate.is_queued_for_deletion()) and main.mission.crates.size() == old_crates.size() and main.mission.smashed_crates == 0, "Nuovo viaggio libera le vecchie casse e ne prepara di nuove")
	check(main.mission.crates.all(func(crate: Node3D) -> bool: return not crate.smashed and crate.visible), "Casse nuove intatte")
	main.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(100)
	print("ESITO STORIA: %d controlli, %d errori" % [checks, failures])
	quit(0 if failures == 0 else 1)
