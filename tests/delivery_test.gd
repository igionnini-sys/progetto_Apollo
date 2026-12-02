extends SceneTree
## Integrazione livello 2 · Le consegne di Gino: mondo, presentazione, conto alla rovescia, cassette che cadono,
## raccolta, consegne (troppo veloce, frutta sbagliata, mancata, riuscita), arrivo, stelle e salvataggio.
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

func put_apollo(main: Node3D, spot: Vector3, speed: float = 0.0) -> void:
	main.vehicle.global_position = spot + Vector3.UP * 0.15
	main.vehicle.speed = speed

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	main.use_volpiano = true
	main.selected_race = "level2_race"
	root.add_child(main)
	await frames(5)
	var mission = main.mission
	check(paused and main.story_state == "intro" and not mission.active, "Presentazione delle consegne: gioco in pausa con la camera della cutscene")
	check(main.park_camera != null and main.park_camera.current and main.dialogue.current_text.begins_with("Gino"), "Cutscene 3D e prima battuta di Gino")
	# Aprire il menu durante l'introduzione non deve offrire Riprendi (evita il blocco) né saltare la presentazione.
	main.menu()
	check(not main.resume_ok and not main.race_intro_done and not main.cutscene.active, "Menu durante intro consegne: niente Riprendi e presentazione conservata")
	main.start()
	check(paused and main.story_state == "intro" and main.cutscene.scene_id == "level2_intro", "Riavvio dopo uscita dall'intro riparte dalla presentazione")
	var lines_count: int = main.dialogue.sequence.size()
	for i in lines_count:
		main.dialogue.advance()
	# La partenza lanciata si spiega nel pannello del conto alla rovescia, con il tasto del dispositivo in uso.
	var countdown_hint: String = mission.instructions()
	check(not "{accelerate}" in countdown_hint and "tieni premuto W" in countdown_hint, "Hint accelerazione dinamico nel conto alla rovescia")
	check(main.audio.sfx_clips.has("countdown_tick") and main.audio.sfx_clips.has("countdown_go"), "Suoni del conto alla rovescia pronti")
	check(not paused and main.story_state == "driving" and main.race_intro_done and mission.active and main.park_camera == null, "Fine presentazione: parte il conto alla rovescia")
	main.menu()
	check(main.resume_ok, "Pausa durante le consegne permette di riprendere")
	main.resume_game()
	check(not paused and main.story_state == "driving", "Ripresa dalla pausa ripristina lo stato di guida")
	check(mission.track.length > 900.0, "Percorso caricato: %.0f m" % mission.track.length)
	check(mission.stops.size() == 5 and mission.crates.size() == 5, "Cinque clienti e cinque cassette")
	check(mission.pads.size() >= 3, "Strisce turbo create: %d" % mission.pads.size())
	check(mission.roof_height > 2.0 and mission.roof_height < 3.2, "Tetto di Apollo misurato a %.2f m" % mission.roof_height)
	for i in mission.stops.size():
		var stop: Node3D = mission.stops[i]
		var crate: Node3D = mission.crates[i]
		check(crate.fruit == stop.fruit and crate.distance < stop.distance - 40.0, "La cassetta di %s cade prima di %s" % [crate.fruit, stop.customer])
	main.save_store.settings.race_assist = 1.0
	main.apply_settings()
	var sample_stop: Node3D = mission.stops[0]
	check(is_equal_approx(mission.gino.pace, 1.0) and mission.delivery_limit() < 7.0 and is_equal_approx((sample_stop.ring.mesh as TorusMesh).outer_radius, sample_stop.radius), "Aiuto con Gino = Sfida: Gino più svelto, consegna più lenta e cerchio visivo aggiornato")
	main.save_store.settings.race_assist = 0.0
	main.apply_settings()
	check(mission.gino.pace < 0.9 and mission.delivery_limit() > 8.0 and is_equal_approx((sample_stop.ring.mesh as TorusMesh).outer_radius, sample_stop.radius), "Più aiuto: Gino più calmo e cerchio visivo allargato")
	main.save_store.settings.race_assist = 0.5
	main.apply_settings()
	check(not mission.running and not main.vehicle.enabled, "Apollo fermo durante il conto alla rovescia")
	var gap: float = main.gino.global_position.distance_to(main.vehicle.global_position)
	check(gap >= 2.5 and gap < 6.0, "Apollo e Gino partono affiancati senza sovrapporsi (%.1f m)" % gap)
	while mission.countdown > 0.4:
		await physics_frame
	Input.action_press("accelerate")
	for i in 60:
		await physics_frame
		if mission.running:
			break
	await frames(2)
	check(mission.running and main.vehicle.enabled, "Via! dopo 3 secondi")
	check(mission.launch_result == "lanciata" and main.vehicle.effects.is_boosting(), "Partenza lanciata: acceleratore premuto in tempo dà il turbo")
	# Anche tenendo giù l'acceleratore dopo la partenza lanciata, entro pochi secondi Gino è davanti a fare strada.
	await frames(240)
	Input.action_release("accelerate")
	check(mission.gino.distance > mission.player_distance + 5.0, "Gino fa strada davanti ad Apollo (%.0f m contro %.0f m)" % [mission.gino.distance, mission.player_distance])
	var pad: Dictionary = mission.pads[1]
	main.vehicle.effects = main.vehicle.Effects.new()
	put_apollo(main, pad.position)
	await frames(3)
	check(main.vehicle.effects.is_boosting(), "Passare sulla striscia turbo attiva il turbo")
	main.start()
	await frames(2)
	mission.countdown = 0.0
	await frames(2)
	check(mission.running and mission.player_distance < 5.0, "Si ricomincia dalla partenza")
	# Cassetta: cade dal tetto di Gino quando lui passa sulla buca.
	var first: Node3D = mission.crates[0]
	check(first.state == "on_van" and not first.visible, "Le cassette partono sul tetto di Gino")
	mission.gino.distance = first.distance + 1.0
	await frames(2)
	check(first.state == "falling" and first.visible, "Gino passa sulla buca: la cassetta di %s cade" % first.fruit)
	await frames(70)
	check(first.state == "road", "La cassetta atterra sulla strada")
	put_apollo(main, first.landing)
	await frames(2)
	check(mission.cargo == ["arance"] and first.state == "taken", "Apollo raccoglie la cassetta passandoci sopra")
	check(mission.cargo_visual.get_child_count() == 1, "La cassetta viaggia sul tetto di Apollo")
	# Consegna: troppo veloce, poi piano.
	var bar: Node3D = mission.stops[0]
	put_apollo(main, bar.global_position, 14.0)
	await frames(2)
	check(bar.state == "waiting" and bar.warned_fast and mission.cargo.size() == 1, "Troppo veloce nel cerchio: niente consegna e un avviso")
	put_apollo(main, bar.global_position, 3.0)
	await frames(2)
	check(bar.state == "done" and mission.cargo.is_empty() and mission.delivered_count() == 1, "Piano nel cerchio: consegna fatta a %s" % bar.customer)
	await frames(60)
	check(mission.flying.is_empty() and is_instance_valid(bar.delivered_crate), "La cassetta vola ai piedi del cartello")
	# Frutta sbagliata (nessuna mela a bordo), poi cliente superato.
	var nonna: Node3D = mission.stops[1]
	mission.cargo.assign(["uva"])
	put_apollo(main, nonna.global_position, 2.0)
	await frames(2)
	check(nonna.state == "waiting" and nonna.warned_fruit and mission.cargo == ["uva"], "Frutta sbagliata: il cliente aspetta la sua")
	put_apollo(main, mission.track.sample(nonna.distance + 20.0)["position"])
	await frames(3)
	check(nonna.state == "missed", "Cliente superato: ci pensa Gino")
	# Tetto pieno: la cassetta resta sulla strada e il pannello del carico resta entro lo schermo.
	mission.cargo.assign(["arance", "pomodori", "banane"])
	await process_frame
	var meter_panel: PanelContainer = main.hud.status_label.get_parent().get_parent()
	check(meter_panel.get_rect().end.x <= 1920.0, "Pannello carico con 3 cassette resta dentro il bordo destro (%.0f px)" % meter_panel.get_rect().end.x)
	# Riposizionamento (R) e fuori pista mantengono Apollo lungo il percorso anziché rimandarlo a 0 m.
	var mid_spot: Vector3 = mission.track.sample(420.0)["position"]
	put_apollo(main, mid_spot)
	await frames(2)
	main.vehicle.reset_vehicle()
	check(main.vehicle.global_position.distance_to(mid_spot) < 12.0, "Tasto R riposiziona Apollo sul percorso (non alla partenza)")
	var mid_right: Vector3 = (mission.track.sample(420.0)["direction"] as Vector3).cross(Vector3.UP)
	main.vehicle.enabled = true
	put_apollo(main, mid_spot + mid_right * 35.0)
	await frames(2)
	check(main.vehicle.global_position.distance_to(mid_spot) < 12.0, "Fuori pista oltre 25 m riporta automaticamente Apollo sulla strada")
	mission.cargo.assign(["uva", "mele", "banane"])
	var third: Node3D = mission.crates[2]
	if third.state == "on_van":
		third.drop(third.landing + Vector3.UP * 3.0)
	await frames(70)
	put_apollo(main, third.landing)
	await frames(2)
	check(third.state == "road" and mission.cargo.size() == 3, "Tetto pieno: la cassetta resta sulla strada")
	mission.cargo.assign(["uva"])
	await frames(2)
	check(third.state == "taken" and mission.cargo.size() == 2, "Fatto posto: la cassetta si raccoglie")
	# Arrivo: Apollo percorre i punti fino a Via Pinetti.
	for i in range(1, mission.track.points.size()):
		put_apollo(main, mission.track.points[i])
		await frames(2)
		if mission.finished:
			break
	check(mission.finished, "Arrivo in Via Pinetti")
	check(main.gino.roof_crates.all(func(c: Node3D) -> bool: return not c.visible), "Dopo tutte le cadute il tetto di Gino è vuoto")
	while main.story_state == "delivery_ending":
		main.dialogue.advance()
	var has_wash_btn := false
	for node in main.hud.content.get_children():
		if node is Button and "autolavaggio" in node.text.to_lower():
			has_wash_btn = true
	check(has_wash_btn, "Schermata risultati offre passaggio diretto alla Missione 3")
	var pad_node: Node3D = mission.pads[0].node
	pad_node.arrows[0].visible = false
	set_meta("apollo_reduced_motion", true)
	pad_node._process(0.016)
	check(pad_node.arrows.all(func(a: MeshInstance3D) -> bool: return a.visible), "Movimenti ridotti mantiene tutte le frecce delle strisce turbo visibili")
	set_meta("apollo_reduced_motion", false)
	check(mission.delivered_count() == 1 and mission.stars == 0, "Una consegna su cinque: nessuna stella (%d)" % mission.stars)
	var results: Dictionary = main.save_store.gino_results
	check(results.runs == 1 and results.best_deliveries == 1 and not "gino_helper" in main.save_store.achievements, "Giro registrato nel salvataggio, senza traguardi")
	check(mission.compute_stars(5, 5, 60.0) == 3 and mission.compute_stars(5, 5, 400.0) == 2 \
		and mission.compute_stars(3, 5, 60.0) == 1 and mission.compute_stars(2, 5, 60.0) == 0, "Stelle: 3 entro il tempo, 2 tutte, 1 con tre consegne")
	main.start()
	await frames(2)
	var all_reset: bool = mission.cargo.is_empty() and mission.cargo_visual.get_child_count() == 0
	for stop in mission.stops:
		all_reset = all_reset and stop.state == "waiting" and not is_instance_valid(stop.delivered_crate)
	for crate in mission.crates:
		all_reset = all_reset and crate.state == "on_van" and not crate.is_processing()
	all_reset = all_reset and main.gino.roof_crates.all(func(c: Node3D) -> bool: return c.visible)
	check(all_reset, "Un altro giro: clienti, cassette, tetto di Gino e carico tornano come all'inizio")
	# Fisica e grafica di Gino: ruote sull'asfalto, nessuno scatto in curva, ruote che sterzano, niente compenetrazione.
	mission.countdown = 0.0
	await frames(2)
	main.vehicle.enabled = false
	put_apollo(main, mission.track.sample(150.0)["position"])
	mission.gino.distance = 160.0
	mission.gino.speed = 0.0
	await frames(3)
	var low := INF
	var inverse: Transform3D = main.gino.global_transform.affine_inverse()
	for node in main.gino.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		low = minf(low, ((inverse * mesh_node.global_transform) * mesh_node.get_aabb()).position.y)
	var tyre_y: float = main.gino.global_position.y + low
	check(absf(tyre_y - main.world.ROAD_Y) < 0.03, "Gomme di Gino sull'asfalto: %.3f m (asfalto %.3f m)" % [tyre_y, main.world.ROAD_Y])
	check(mission.potholes.size() == 5, "Una buca per ogni cassetta nella corsia di Gino")
	for pad_entry in mission.pads:
		check(absf((pad_entry.node as Node3D).global_position.y - main.world.ROAD_Y) < 0.01, "Striscia turbo appoggiata sull'asfalto")
		break
	# Curva secca a 190 m: Gino a 10 m/s, spostamento fra due frame mai molto più del passo.
	var worst := 0.0
	var max_steer := 0.0
	mission.gino.distance = 165.0
	await frames(1)
	var last: Vector3 = main.gino.global_position
	# Gino guida da solo; il passo visibile non deve mai superare di molto l'avanzamento lungo il percorso.
	var last_distance: float = mission.gino.distance
	for i in 300:
		put_apollo(main, mission.track.sample(mission.gino.distance - 30.0)["position"])
		await frames(1)
		var now: Vector3 = main.gino.global_position
		var advanced: float = mission.gino.distance - last_distance
		if advanced > 0.02:
			worst = maxf(worst, Vector2(now.x - last.x, now.z - last.z).length() / advanced)
		last = now
		last_distance = mission.gino.distance
		max_steer = maxf(max_steer, absf(main.gino.wheels[0].rotation.y))
	check(mission.gino.distance > 195.0, "Gino supera la curva a 190 m (%.0f m)" % mission.gino.distance)
	check(worst < 1.6, "Nessuno scatto di Gino nella curva a 190 m (passo visibile fino a %.2f volte l'avanzamento)" % worst)
	check(max_steer > 0.15 and is_zero_approx(main.gino.wheels[2].rotation.y), "In curva Gino sterza solo le ruote anteriori (%.2f rad)" % max_steer)
	# Apollo tampona Gino fermo a 12 m/s: non lo attraversa e l'urto viene contato.
	mission.gino.distance = 420.0
	mission.gino.speed = 0.0
	mission.gino.lane = 0.0
	mission.collision_count = 0
	await frames(2)
	var overlap := 0.0
	var forward: Vector3 = -main.gino.global_basis.z
	put_apollo(main, main.gino.global_position - forward * 9.0)
	main.vehicle.look_at(main.vehicle.global_position + forward, Vector3.UP)
	for i in 60:
		main.vehicle.global_position += forward * 12.0 / 60.0
		main.vehicle.speed = 12.0
		mission.gino.speed = 0.0
		await frames(1)
		var local: Vector3 = main.gino.global_transform.affine_inverse() * main.vehicle.global_position
		overlap = maxf(overlap, minf(mission.HIT_LENGTH - absf(local.z), mission.HIT_WIDTH - absf(local.x)))
	check(overlap < 0.25, "Apollo non entra dentro Gino: sovrapposizione massima %.2f m" % overlap)
	check(mission.collision_count >= 1, "Il tamponamento conta come urto")
	main.start()
	await frames(2)
	# Giro automatico: Apollo segue la strada a 13 m/s, si sposta sulla corsia delle cassette e rallenta ai clienti.
	mission.countdown = 0.0
	await frames(2)
	main.vehicle.enabled = false
	var drop_gaps: Array[float] = []
	mission.crate_dropped.connect(func(_fruit: String): drop_gaps.append(mission.gino.distance - mission.player_distance))
	var s := 0.0
	var dt := 1.0 / 60.0
	var guard := 0
	while not mission.finished and guard < 60 * 200:
		guard += 1
		var speed := 13.0
		var lane := 0.0
		for crate in mission.crates:
			if crate.state != "taken" and crate.distance - s < 45.0 and crate.distance - s > -3.0:
				lane = crate.lane
		for stop in mission.stops:
			if stop.state == "waiting" and absf(stop.distance - s) < 22.0:
				lane = mission.STOP_LANE
				if absf(stop.distance - s) < 8.0:
					speed = 5.0
		s += speed * dt
		var here: Dictionary = mission.track.sample(s)
		put_apollo(main, (here["position"] as Vector3) + (here["direction"] as Vector3).cross(Vector3.UP) * lane, speed)
		main.vehicle.look_at(main.vehicle.global_position + (here["direction"] as Vector3), Vector3.UP)
		await physics_frame
	check(mission.finished and mission.delivered_count() == 5, "Giro automatico: tutte e cinque le consegne in una passata (%d)" % mission.delivered_count())
	check(mission.stars == 3 and mission.run_time < mission.par_seconds(), "Guida pulita a 13 m/s: tre stelle in %.0f s (limite %.0f s)" % [mission.run_time, mission.par_seconds()])
	var drop_gap := 999.0
	for g in drop_gaps:
		drop_gap = minf(drop_gap, g)
	check(drop_gaps.size() == 5 and drop_gap > 5.0, "Le cassette cadono da Gino davanti ad Apollo (distacco minimo %.0f m)" % drop_gap)
	check("gino_helper" in main.save_store.achievements and "gino_express" in main.save_store.achievements, "Traguardi Aiutante di Gino e Consegna lampo")
	check(main.save_store.best_time_for(mission.run_mode) > 0.0 and main.delivery_result.record == main.save_store.best_time_for(mission.run_mode), "Record salvato e mostrato per la modalità del giro (%s)" % mission.run_mode)
	# Il limite della terza stella è fissato alla partenza: la guida tranquilla attivata durante il giro non lo allarga.
	var strict_par: float = mission.current_par()
	mission.running = true
	main.vehicle.max_speed = 10.0
	mission.configure(mission.track.points, mission.assist)
	check(is_equal_approx(mission.current_par(), strict_par) and mission.par_seconds() > strict_par, "Cambiare modalità durante il giro non allarga il limite della terza stella")
	main.vehicle.max_speed = 15.0
	var store = load("res://scripts/utilities/save_store.gd").new()
	store.memory_only = true
	var gained: Array = store.record_delivery(5, 5, 3, 95.0)
	check(gained == ["gino_helper", "gino_express"] and store.gino_results.best_time == 95.0, "Tutto consegnato in tempo: due traguardi e record")
	check(store.record_delivery(5, 5, 2, 130.0).is_empty() and store.gino_results.best_time == 95.0, "Un tempo peggiore non sostituisce il record")
	store.record_delivery(2, 5, 0, 80.0)
	check(store.gino_results.best_time == 95.0 and store.gino_results.best_stars == 3, "Senza tutte le consegne il tempo non vale come record")
	store.record_delivery(5, 5, 3, 100.0, "normal")
	store.record_delivery(5, 5, 2, 140.0, "normal_tranquilla")
	check(store.best_time_for("normal") == 100.0 and store.best_time_for("normal_tranquilla") == 140.0 and store.best_time_for("challenge") == 0.0,
		"Record di tempo separati per modalità")
	var reloaded = load("res://scripts/utilities/save_store.gd").new()
	reloaded.apply_document({"gino_results": {"best_times": {"normal": 88.0, "turbo": 10.0, "challenge": "x", "more_help": -4.0}}})
	check(reloaded.gino_results.best_times == {"normal": 88.0}, "Record per modalità non validi vengono ripuliti")
	reloaded = load("res://scripts/utilities/save_store.gd").new()
	reloaded.apply_document({"gino_results": {"runs": "x", "best_stars": 9, "best_deliveries": -5, "best_time": 1e12}, "achievements": ["gino_helper", "beat_gino"]})
	check(reloaded.gino_results.runs == 0 and reloaded.gino_results.best_stars == 3 and reloaded.gino_results.best_deliveries == 0 \
		and reloaded.gino_results.best_time == 3600.0 and reloaded.achievements == ["gino_helper"], "Risultati non validi e traguardi della vecchia gara vengono ripuliti")
	main.free()
	print("Verifiche consegne: %s" % ("OK" if failures == 0 else "%d FALLITE" % failures))
	quit(failures)
