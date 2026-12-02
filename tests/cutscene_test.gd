extends SceneTree
## Cutscene dei livelli 1 e 2: inquadrature agganciate alle battute, scene a tempo, pulizia della camera.
var failures: int = 0

func check(condition: bool, message: String) -> void:
	if condition:
		print("OK: " + message)
	else:
		failures += 1
		push_error(message)

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	# Dati: ogni scena a battute copre tutte le righe del dialogo.
	var library: Dictionary = preload("res://scripts/gameplay/cutscene_player.gd").load_library()
	check(library.size() == 9, "Nove cutscene caricate (%d)" % library.size())
	# Livello 1: introduzione.
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	main.use_volpiano = true
	main.selected_story = "school"
	root.add_child(main)
	await frames(5)
	var cs = main.cutscene
	check(cs.active and cs.scene_id == "level1_intro" and main.park_camera == cs.camera and cs.camera.current, "Livello 1: intro con camera della cutscene")
	check(cs.current_shot == 0, "Prima inquadratura alla prima battuta")
	check(cs.has_slides() and cs.slide.texture != null, "Livello 1: illustrazione caricata a schermo intero")
	check(not main.hud.speed_label.is_visible_in_tree() and main.hud.overlay.material == null, "Slideshow: HUD di guida nascosto e immagini senza sfocatura")
	main.menu()
	check(main.hud.overlay.material == main.hud.menu_backdrop and not cs.active and main.park_camera == null, "Menu dopo slideshow: sfondo del menu ripristinato e cutscene chiusa")
	main.start()
	var seen := [0]
	for i in main.dialogue.sequence.size() - 1:
		main.dialogue.advance()
		if cs.current_shot != seen[-1]:
			seen.append(cs.current_shot)
	check(seen == [0, 1, 2, 3], "Le inquadrature cambiano con le battute: %s" % str(seen))
	main.dialogue.advance()
	check(not cs.active and main.park_camera == null and main.story_state == "driving", "Fine intro: cutscene chiusa e camera di guida")
	check(not cs.has_slides() and main.hud.speed_label.is_visible_in_tree(), "Fine slideshow: illustrazione rimossa e HUD ripristinato")
	# Movimenti ridotti: nessun movimento di camera.
	main.save_store.settings.reduced_motion = true
	cs.play("level1_intro", main.cutscene_anchors(), true)
	check(cs.has_slides() and cs.slide.modulate.a == 1.0 and cs._slide_fade == null, "Movimenti ridotti: illustrazione subito visibile senza dissolvenza")
	var start_position: Vector3 = cs.camera.global_position
	await create_timer(0.5).timeout
	check(cs.camera.global_position.is_equal_approx(start_position), "Movimenti ridotti: camera ferma")
	cs.stop()
	cs.play("level1_intro", main.cutscene_anchors(), true, false)
	check(not cs.has_slides() and cs.camera.current, "Illustrazioni disattivate: il parcheggio conserva la camera 3D")
	var original_image: String = cs.scenes.level1_intro.shots[0].image
	cs.scenes.level1_intro.shots[0].image = "res://assets/cutscenes/missing.png"
	cs.play("level1_intro", main.cutscene_anchors(), true)
	check(not cs.has_slides() and cs.camera.current, "Immagine mancante: ritorno alla camera 3D")
	cs.scenes.level1_intro.shots[0].image = original_image
	cs.stop()
	main.save_store.settings.reduced_motion = false
	# Con i movimenti la camera si sposta.
	cs.play("level1_intro", main.cutscene_anchors(), false)
	var before: Vector3 = cs.camera.global_position
	paused = true
	await create_timer(0.6).timeout
	check(not cs.camera.global_position.is_equal_approx(before), "Camera in movimento anche con il gioco in pausa")
	paused = false
	cs.stop()
	# Livello 1: epilogo.
	main.mission.finished = true
	for ratio in [1.0, 0.6, 0.0]:
		main.mission.money_cents = roundi(main.mission.money_total_cents * ratio)
		main.finish()
		check(main.story_state == "ending" and cs.scene_id == "level1_outro" and cs.camera.current and cs.has_slides(), "Livello 1: epilogo illustrato per risultato %s" % main.mission.money_result())
		check(cs.shots.size() == 2 and "Immagine 1 / 2" in main.hud.dialogue_progress.text, "Epilogo: contatore delle due immagini")
		for i in 4:
			main.dialogue.advance()
		check(cs.current_shot == 0 and main.dialogue.index == 4, "Saluto a Ludo e risultato del portafoglio prima del passaggio")
		main.dialogue.advance()
		check(cs.current_shot == 1 and cs.has_slides() and "Immagine 2 / 2" in main.hud.dialogue_progress.text, "Le gatte salgono su Apollo dopo il risultato")
		check(main.hud.card.anchor_left == 1.0, "Gatte: dialogo laterale per lasciare visibili gradino e passeggeri")
		check(main.story_state == "ending" and paused and not main.vehicle.enabled, "La cutscene delle gatte aspetta Avanti con Apollo fermo")
		while main.story_state == "ending":
			main.dialogue.advance()
		check(main.story_state == "complete" and not cs.active and main.park_camera == null and "school" in get_meta("apollo_story_rewards", []), "Dopo il passaggio: risultati, cutscene chiusa e ricompensa della scuola")
	main.start()
	check(cs.scene_id == "level1_intro" and cs.current_shot == 0, "Rigiocando dopo l'epilogo si riparte dall'introduzione")
	main.queue_free()
	await frames(3)
	# Livello 2: introduzione e arrivo.
	main = load("res://scenes/main/main.tscn").instantiate()
	main.use_volpiano = true
	main.selected_race = "level2_race"
	root.add_child(main)
	await frames(5)
	cs = main.cutscene
	check(cs.active and cs.scene_id == "level2_intro" and cs.mode == "lines", "Livello 2: intro con cutscene")
	var anchors: Dictionary = main.cutscene_anchors()
	check(anchors.has("gino") and anchors.has("grid"), "Àncore di Gino e della griglia")
	check(cs.camera.global_position.distance_to(main.gino.global_position) < 12.0, "La prima inquadratura è vicina a Gino")
	var level2_seen := [0]
	for i in main.dialogue.sequence.size() - 1:
		main.dialogue.advance()
		if cs.current_shot != level2_seen[-1]:
			level2_seen.append(cs.current_shot)
			if cs.current_shot == 2:
				check(main.hud.card.anchor_left == 1.0, "Retro di Apollo: dialogo laterale per lasciare visibile l'illustrazione")
	check(level2_seen == [0, 1, 2, 3], "Quattro immagini per sette battute: %s" % str(level2_seen))
	check(cs.has_slides(), "Livello 2: illustrazione della partenza prima del Via")
	check(main.hud.card.anchor_left == 0.0 and main.hud.card.anchor_right == 1.0, "Partenza: dialogo ripristinato nella fascia inferiore")
	main.dialogue.advance()
	check(not cs.active and main.park_camera == null and not paused, "Fine intro: parte il conto alla rovescia")
	for all_done in [true, false]:
		main.mission.stars = 3 if all_done else 1
		main.mission.finished = true
		main.finish()
		var expected := "level2_outro_all" if all_done else "level2_outro_some"
		check(cs.active and cs.scene_id == expected and cs.mode == "lines", "Arrivo illustrato: %s" % expected)
		check(main.story_state == "delivery_ending" and cs.current_shot == 0 and cs.has_slides() and paused, "La mela si vede prima dei risultati")
		check(main.hud.overlay.visible and main.hud.overlay.material == null, "Il dialogo non sfoca l'illustrazione")
		main.dialogue.advance()
		check(cs.current_shot == 0, "La mela resta visibile durante la seconda battuta")
		main.dialogue.advance()
		check(cs.current_shot == 1 and main.dialogue.current_text == main.dialogue.format_line(main.dialogue.lines.delivery_ending[2]), "Apollo sporco e battuta finale")
		check(main.story_state == "delivery_ending" and main.hud.overlay.visible, "Il finale aspetta la conferma prima dei risultati")
		main.dialogue.advance()
		check(main.story_state == "complete" and not cs.active and main.hud.overlay.visible, "Dopo l'ultima battuta si mostrano i risultati")
		main.start()
		check(not cs.active and main.park_camera == null, "Si riprova: cutscene chiusa")
	main.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(100)
	print("Cutscene: %d errori" % failures)
	quit(1 if failures > 0 else 0)
