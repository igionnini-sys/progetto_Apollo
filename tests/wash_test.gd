extends SceneTree
const WashMission = preload("res://scripts/gameplay/wash_mission.gd")
var errors: Array[String] = []
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, text: String) -> void:
	if not ok:
		errors.append(text)
		push_error(text)
	else:
		print("OK: ", text)
func run() -> void:
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	main.selected_wash = true
	root.add_child(main)
	await process_frame
	check(paused and main.hud.overlay.visible and main.cutscene.scene_id == "level3_intro" and main.story_state == "wash_intro", "Cutscene introduttiva visibile")
	check(not main.vehicle.enabled and not main.mission.active, "Intro ferma il gioco")
	check(is_instance_valid(main.wash_visual) and main.wash_visual.dirt.visible and main.wash_visual.other_dirt.visible, "Macchie presenti fin dalla partenza")
	check(not main.wash_visual.supplies.visible, "Occorrente nascosto durante il viaggio")
	check(main.cutscene.has_slides() and main.cutscene.slide.texture != null, "Illustrazione iniziale caricata")
	main.toggle_pause()
	check(main.cutscene.active and paused, "La pausa non salta l'introduzione")
	main.menu()
	check(not main.resume_ok and main.hud.overlay.visible, "Uscita dall'intro torna al menu senza saltarla")
	main.start()
	check(main.story_state == "wash_intro" and main.dialogue.index == 0, "Ripartenza dall'inizio dell'intro")
	var seen_intro := [main.cutscene.current_shot]
	while main.story_state == "wash_intro":
		main.dialogue.advance()
		if main.cutscene.active and main.cutscene.current_shot != seen_intro[-1]:
			seen_intro.append(main.cutscene.current_shot)
	check(seen_intro == [0, 1, 2, 3] and not main.cutscene.active, "Quattro immagini e partenza al termine")
	check(not paused and main.mission.points.size() == 5, "Percorso con quattro tappe e arrivo")
	check(", ".join(main.mission.items) == "sapone, spugna, secchio d'acqua, asciugamano" and main.mission.stop_streets.size() == 5, "Oggetti e vie presi dalle tappe del percorso")
	check(main.dialogue.current_text.contains("sapone"), "Battuta di guida verso il sapone")
	await process_frame
	check(main.hud.dialogue_label.text == main.dialogue.current_text, "La battuta di guida compare sotto la guida")
	check(main.use_volpiano and main.world.home == null and main.world.data.route[0] == "837373613", "Partenza pubblica su Via Trento")
	check(main.mission.instructions().substr(0, 1) in ["\u2191", "\u2190", "\u2192"], "Indicazione di direzione leggibile")
	var wash_beam := main.world.wash_marker.get_node_or_null("FascioDiLuce") as MeshInstance3D
	var original_beam := main.world.get_node("Arrivo").get_child(2) as MeshInstance3D
	check(is_instance_valid(wash_beam) and wash_beam.mesh is CylinderMesh and wash_beam.scale == original_beam.scale and wash_beam.material_override == original_beam.material_override and main.world.wash_marker.get_child_count() == 2, "Le soste usano lo stesso fascio dell'arrivo senza disco giallo")
	for i in 4:
		main.vehicle.global_position = main.mission.destination() + Vector3.UP * 0.2
		main.vehicle.speed = 0.0
		await physics_frame
		await physics_frame
		check(paused and main.mission.waiting and main.mission.stage == i, "Domanda alla tappa %d" % (i + 1))
		check(main.world.wash_marker.position.is_equal_approx(main.mission.destination()), "Segnale sulla prossima tappa")
		if i == 0:
			check(main.mission.current_question().choices.size() == 3, "Indovinello con tre risposte")
			var first_style: StyleBoxFlat = main.hud.content.get_child(3).get_theme_stylebox("normal")
			var other_style: StyleBoxFlat = main.hud.content.get_child(4).get_theme_stylebox("normal")
			check(first_style.bg_color == other_style.bg_color, "Le risposte hanno lo stesso colore")
			main.menu()
			main.resume_game()
			check(paused and main.mission.waiting and main.hud.overlay.visible, "Ripresa dalla domanda")
			check(main.audio.music_context == "drive" and main.story_state == "driving", "Dopo la pausa sulla domanda torna la musica di guida")
		var answer: int = main.mission.current_question().answer
		main.answer_wash((answer + 1) % 3)
		check(main.mission.stage == i and main.mission.collected.size() == i, "Risposta errata permette di riprovare")
		main.answer_wash(answer)
		check(main.mission.stage == i + 1 and main.mission.collected.size() == i + 1, "Risposta corretta consegna oggetto")
		var next_goal: String = main.mission.items[i + 1] if i + 1 < main.mission.items.size() else "chiesa"
		check(main.dialogue.current_text.contains(next_goal), "Dopo l'oggetto %d la battuta indica: %s" % [i + 1, next_goal])
		if i == 1:
			var checkpoint: Vector3 = main.vehicle.global_position
			main.vehicle.global_position += Vector3(45, 0, 0)
			main.vehicle.reset_vehicle()
			check(main.vehicle.global_position.distance_to(checkpoint) < 0.01 and main.mission.stage == 2, "Riposizionamento all'ultima tappa senza perdere gli oggetti")
		if i == 0:
			main.menu()
			main.resume_game()
			check(not paused and main.vehicle.enabled and main.story_state == "driving", "Ripresa dopo il premio")
		else:
			main.continue_wash_drive()
	check(not paused and main.audio.music_context == "drive", "Musica di guida verso il lavaggio")
	check(not main.world.wash_marker.visible and main.world.get_node("Arrivo").visible and main.world.wash_marker.position.is_equal_approx(main.mission.destination()), "Alla chiesa è visibile soltanto il fascio di arrivo")
	# Arrivo di traverso e qualche metro prima del punto: Apollo deve posarsi sull'asse della strada.
	var track: RefCounted = main.mission.track
	var along: Vector3 = track.smooth_direction(track.length, 5.0)
	var route_heading := atan2(-along.x, -along.z)
	main.vehicle.rotation.y = route_heading + PI / 2.0
	main.vehicle.global_position = main.mission.destination() - along * 2.0 + Vector3.UP * 0.2
	main.vehicle.speed = 0.0
	await physics_frame
	await physics_frame
	check(paused and main.mission.waiting and main.wash_step == 0, "Arrivo al lavaggio")
	var arrival_offset: Vector3 = main.vehicle.global_position - main.mission.destination()
	arrival_offset.y = 0.0
	check(arrival_offset.length() < 0.01 and absf(sin(angle_difference(main.vehicle.rotation.y, route_heading))) < 0.001, "Al lavaggio Apollo si allinea all'asse della strada")
	var body_shape := BoxShape3D.new()
	body_shape.size = Vector3(2.05, 2.4, 5.413)
	var body_query := PhysicsShapeQueryParameters3D.new()
	body_query.shape = body_shape
	body_query.collision_mask = 1
	body_query.exclude = [main.vehicle.get_rid()]
	body_query.transform = Transform3D(main.vehicle.global_basis, main.vehicle.global_position * Vector3(1, 0, 1) + Vector3.UP * 1.25)
	var overlaps := 0
	for hit: Dictionary in main.vehicle.get_world_3d().direct_space_state.intersect_shape(body_query, 8):
		if hit.collider.name != "Prato":
			overlaps += 1
	check(overlaps == 0, "Al punto di lavaggio Apollo non tocca edifici")
	check(not main.world.wash_marker.visible and not main.world.get_node("Arrivo").visible, "Segnali nascosti all'arrivo")
	check(not main.world.get_node("FrecceRotta").visible, "Frecce di guida nascoste nella scena di lavaggio")
	check(main.wash_arrival_visible and main.park_camera.current, "Vista della chiesa all'arrivo")
	var church_shot: Dictionary = {}
	for shot: Dictionary in main.cutscene.scenes.level3_outro.shots:
		if shot.id == "saluto_alla_chiesa":
			church_shot = shot
	var church_frame: Transform3D = main.world.get_node("ChiesaSantiPietroPaolo").global_transform
	var shot_from := Vector3(church_shot.from[0], church_shot.from[1], church_shot.from[2])
	check(church_shot.id == "saluto_alla_chiesa" and main.park_camera.global_position.is_equal_approx(church_frame * shot_from) \
		and is_equal_approx(main.park_camera.fov, church_shot.fov) and is_equal_approx(main.park_camera.h_offset, church_shot.h_offset), "Vista della chiesa presa dall'inquadratura dell'epilogo")
	check(main.hud.card.visible and not main.hud.speed_label.is_visible_in_tree() and not main.hud.dialogue_label.is_visible_in_tree(), "Vista della chiesa senza pannelli di guida")
	main.menu()
	main.resume_game()
	check(main.wash_arrival_visible and main.park_camera.current, "Ripresa dalla vista della chiesa")
	check(not main.hud.speed_label.is_visible_in_tree() and main.audio.music_context == "drive", "Ripresa della chiesa con musica di guida e senza pannelli")
	main.begin_wash()
	check(main.world.wash_marker.position.is_equal_approx(main.mission.destination()), "Segnale sull'autolavaggio")
	check(is_instance_valid(main.wash_visual) and main.park_camera.current, "Vista del lavaggio e macchie visibili")
	check(not main.hud.speed_label.is_visible_in_tree() and not main.hud.dialogue_label.is_visible_in_tree(), "Lavaggio senza pannelli di guida")
	# Le facce posteriori contano: una telecamera dentro un edificio ne attraverserebbe le pareti.
	var camera_position: Vector3 = main.park_camera.global_position
	var space: PhysicsDirectSpaceState3D = main.vehicle.get_world_3d().direct_space_state
	var blocked := 0
	for spot: Node3D in main.wash_visual.dirt.get_children():
		var ray := PhysicsRayQueryParameters3D.create(camera_position, spot.global_position)
		ray.exclude = [main.vehicle.get_rid()]
		ray.hit_back_faces = true
		if not space.intersect_ray(ray).is_empty():
			blocked += 1
	check(blocked == 0, "La telecamera del lavaggio vede le cinque macchie senza edifici in mezzo")
	check(main.wash_visual.supplies.visible and main.wash_visual.supplies.get_child_count() >= 5, "Sapone, spugna, secchio e asciugamano presenti nel punto di lavaggio")
	check(main.wash_visual.dirt.visible and not main.wash_visual.foam_active, "Apollo sporco all'arrivo")
	for i in 5:
		main.advance_wash()
	check(main.wash_visual.dirt.visible and main.wash_visual.foam_active, "Il sapone aggiunge la schiuma")
	main.menu()
	main.resume_game()
	check(paused and main.wash_step == 1 and main.park_camera.current, "Ripresa della fase di lavaggio")
	check(main.audio.music_context == "drive" and not main.hud.speed_label.is_visible_in_tree(), "Ripresa del lavaggio con musica di guida e senza pannelli")
	check(main.hud.wash_targets.get_child_count() == 5, "Cinque bersagli visibili sul furgone")
	main.wash_area(3)
	check(main.wash_step == 1 and main.wash_visual.spots_remaining() == 4 and not main.wash_visual.dirt.get_child(3).visible, "Il bersaglio rimuove una sola macchia")
	main.scrub_wash(3)
	check(main.wash_visual.spots_remaining() == 4, "La stessa macchia non viene contata due volte")
	main.menu()
	main.resume_game()
	check(main.wash_step == 1 and main.wash_visual.spots_remaining() == 4 and main.hud.wash_targets.get_child_count() == 4, "Pausa conserva le macchie pulite")
	for i in 4:
		main.advance_wash()
	check(main.wash_step == 2 and not main.wash_visual.dirt.visible and main.wash_visual.foam_active, "Il pulsante pulisce le altre macchie")
	check(main.hud.wash_targets.get_child_count() == 5, "Cinque zone per il risciacquo")
	for i in 5:
		main.advance_wash()
	check(not main.wash_visual.foam_active and main.wash_visual.droplets.visible, "Risciacquo con gocce")
	for i in 5:
		main.advance_wash()
	check(main.wash_visual.shine.visible and not main.wash_visual.droplets.visible, "Asciugatura e brillantezza")
	check(main.mission.finished and paused and main.hud.overlay.visible, "Quattro azioni completano la missione")
	check(main.story_state == "wash_ending" and main.cutscene.scene_id == "level3_outro" and main.cutscene.current_shot == 0, "Cutscene finale avviata")
	check(main.cutscene.has_slides() and main.cutscene.slide.texture.resource_path.contains("level3-02-splendente"), "Illustrazione finale caricata")
	check(main.audio.music_context == "ending" and main.audio.ending_music.playing, "Durante l'epilogo suona la musica di fine livello")
	var seen_outro := [0]
	while main.story_state == "wash_ending":
		main.dialogue.advance()
		if main.cutscene.active and main.cutscene.current_shot != seen_outro[-1]:
			seen_outro.append(main.cutscene.current_shot)
			check(main.cutscene.has_slides() and main.cutscene.camera.current and not main.hud.speed_label.is_visible_in_tree(), "Epilogo illustrato senza pannelli di guida")
	check(seen_outro == [0, 1, 2] and not main.cutscene.active and main.park_camera.current, "Epilogo e ritorno alla schermata premio")
	var completed_text := ""
	for node in main.hud.content.get_children():
		if node is Label:
			completed_text += node.text + "\n"
	check("Hai sbloccato l'adesivo" in completed_text and main.dialogue.format_line({"speaker": "granddaughter", "text": "Ce l'abbiamo fatta insieme!"}) in completed_text,
		"Premio: battuta con il nome del profilo e adesivo annunciato al primo completamento")
	main.wash_sticker_new = false
	main.hud.show_wash_completed()
	var replay_text := ""
	for node in main.hud.content.get_children():
		if node is Label:
			replay_text += node.text + "\n"
	check("già nel vostro album" in replay_text and not "Hai sbloccato" in replay_text, "Rigiocando, l'adesivo non viene annunciato di nuovo")
	check(main.audio.music_context == "menu", "La musica del menu parte con la schermata premio")
	await process_frame
	check(not main.hud.speed_label.is_visible_in_tree() and not main.hud.guidance_label.text.to_lower().contains("fermati") and main.mission.instructions().begins_with("Apollo splende"), "Schermata premio senza indicazioni di guida")
	check("apollo_splendente" in main.save_store.achievements, "Adesivo sbloccato al completamento")
	main.menu()
	var badge_found := false
	for node in main.hud.content.get_children():
		if node is Label and "Apollo Splendente" in node.text:
			badge_found = true
	check(badge_found, "Adesivo visibile nel menu")
	main.start()
	check(not main.mission.finished and main.mission.collected.is_empty() and paused, "Ricomincia azzera la missione")
	check(is_instance_valid(main.wash_visual) and main.wash_visual.dirt.visible and main.wash_visual.spots_remaining() == 5 and main.cutscene.active and main.cutscene.scene_id == "level3_intro", "Ricomincia ripristina le macchie e la cutscene")
	check(main.vehicle.global_position.distance_to(main.wash_start_transform.origin) < 0.01, "Ricomincia torna a Via Trento")
	while main.story_state == "wash_intro":
		main.dialogue.advance()
	check(main.world.wash_marker.visible and not main.world.get_node("Arrivo").visible, "Ricomincia riattiva solo il segnale della prima tappa")
	check(main.hud.speed_label.is_visible_in_tree() and main.hud.dialogue_label.is_visible_in_tree(), "Ricomincia riporta i pannelli di guida")
	check(main.mission.riddle_bank.size() == 27, "I 27 indovinelli sono caricati")
	check(main.mission.riddle_bank.all(func(entry: Dictionary) -> bool: return not int(entry.id) in [22, 25]), "Tolti l'indovinello del cacciatore e quello del pipistrello")
	var riddle_file := "user://apollo_test_riddles.json"
	var riddles := FileAccess.open(riddle_file, FileAccess.WRITE)
	riddles.store_string('[{"id": 1, "question": "Rotto"')
	riddles.close()
	var fallback: Array = WashMission.load_riddles(riddle_file, 4)
	check(fallback.size() == 4 and fallback[0].choices.count(fallback[0].correct) == 1, "File degli indovinelli danneggiato: si gioca con quelli di riserva")
	check(WashMission.load_riddles("user://apollo_indovinelli_assenti.json", 4).size() == 4, "File degli indovinelli mancante: si gioca con quelli di riserva")
	var partial: Array = []
	for n in 5:
		partial.append({"id": n + 1, "question": "Domanda %d" % n, "correct": "A", "choices": ["A", "B", "C"]})
	partial[2].correct = "Z"
	riddles = FileAccess.open(riddle_file, FileAccess.WRITE)
	riddles.store_string(JSON.stringify(partial))
	riddles.close()
	var filtered: Array = WashMission.load_riddles(riddle_file, 4)
	check(filtered.size() == 4 and filtered.all(func(entry: Dictionary) -> bool: return int(entry.id) != 3), "Un indovinello senza risposta giusta viene scartato")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(riddle_file))
	main.mission.riddle_deck.clear()
	var visited := {}
	var deck_valid := true
	for run_index in 6:
		main.mission.restart()
		var current := {}
		for entry: Dictionary in main.mission.selected_questions:
			deck_valid = deck_valid and not current.has(entry.id) and not visited.has(entry.id)
			deck_valid = deck_valid and entry.choices.size() == 3 and entry.choices[entry.answer] == entry.correct
			current[entry.id] = true
			visited[entry.id] = true
	check(deck_valid and visited.size() == 24, "Sei partite senza ripetizioni e risposte corrette abbinate")
	main.mission.restart()
	var boundary_ids := {}
	for entry: Dictionary in main.mission.selected_questions:
		boundary_ids[entry.id] = true
	check(boundary_ids.size() == 4 and visited.has(main.mission.selected_questions[0].id) == false, "Cambio del mazzo senza ripetizioni nella partita")
	set_meta("apollo_reduced_motion", true)
	var reduced_visual := Node3D.new()
	reduced_visual.set_script(load("res://scripts/gameplay/wash_visual.gd"))
	main.vehicle.add_child(reduced_visual)
	reduced_visual.set_stage(3)
	check(reduced_visual.effect_tween == null and reduced_visual.droplets.position == Vector3.ZERO, "Movimenti ridotti evita le animazioni")
	reduced_visual.set_stage(4)
	check(reduced_visual.effect_tween == null and reduced_visual.shine.scale == Vector3.ONE, "Movimenti ridotti mostra la brillantezza statica")
	reduced_visual.queue_free()
	set_meta("apollo_reduced_motion", false)
	main.menu()
	var restart_button: Button = main.hud.content.get_child(4)
	check(restart_button.text == "Ricomincia", "Ricomincia presente durante la missione")
	restart_button.pressed.emit()
	check(main.selected_wash and main.mission.stage == 0 and main.mission.collected.is_empty(), "Ricomincia riavvia l'autolavaggio")
	check(main.world.get_node("FrecceRotta").visible and not main.wash_visual.supplies.visible, "Le frecce tornano e gli attrezzi spariscono alla ripartenza")
	print("ESITO: %d errori" % errors.size())
	main.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(100)
	quit(0 if errors.is_empty() else 1)
