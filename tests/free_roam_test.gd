extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok:
		print("OK: ", message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var menu: Node = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(menu)
	check(not menu.environment.sky.sky_material.get_shader_parameter("sunset"), "Menu con cielo diurno")
	var free_button: Button
	for child in menu.hud.content.get_children():
		if child is Button and child.text == "Guida libera - Esplora Volpiano":
			free_button = child
	check(is_instance_valid(free_button), "Guida libera accessibile dal menu")
	if not is_instance_valid(free_button):
		quit(1)
		return
	free_button.pressed.emit()
	await process_frame
	await process_frame
	await process_frame
	var main: Node3D
	for node in root.get_children():
		if "selected_free_roam" in node and node.selected_free_roam:
			main = node
	check(is_instance_valid(main), "Il pulsante avvia la guida libera")
	if not is_instance_valid(main):
		quit(1)
		return
	await physics_frame
	var world: Node3D = main.world
	var bounds: AABB = world.map_bounds
	var toward_sun: Vector3 = main.sun.basis.z
	check(main.environment.sky.sky_material.get_shader_parameter("sunset")
		and toward_sun.x < -0.9 and toward_sun.y > 0.0 and toward_sun.y < 0.25, "Guida libera al tramonto con sole basso a ovest")
	check(bounds.size.x > 2200 and bounds.size.z > 2800, "Caricato tutto il rettangolo dell'estratto OSM")
	check(main.mission.active and main.vehicle.enabled and not paused, "Guida subito attiva")
	check(not world.has_node("FrecceRotta") and not world.has_node("Arrivo"), "Nessuna rotta o traguardo obbligatori")
	check(not main.mission.finished and main.hud.mission_label.text.contains("GUIDA LIBERA"), "HUD e missione senza avanzamento a tappe")
	# The road graph and building walls can disagree: sample real car-accessible segments.
	var checked := 0
	var blocked := 0
	var space: PhysicsDirectSpaceState3D = main.vehicle.get_world_3d().direct_space_state
	for road: Dictionary in world.data.roads:
		if not bool(road.drivable):
			continue
		for i in range(road.points.size() - 1):
			var a: Vector3 = world.point(road.points[i]) + Vector3.UP
			var b: Vector3 = world.point(road.points[i + 1]) + Vector3.UP
			if not bounds.has_point(a) or not bounds.has_point(b) or a.distance_to(b) < 12.0:
				continue
			var direction: Vector3 = (b - a).normalized()
			var ray := PhysicsRayQueryParameters3D.create(a + direction * 2.0, b - direction * 2.0, 1, [main.vehicle.get_rid()])
			ray.hit_back_faces = true
			var hit: Dictionary = space.intersect_ray(ray)
			checked += 1
			if not hit.is_empty() and hit.collider.name == "EdificiCollisione":
				blocked += 1
	check(checked > 500 and blocked == 0, "Assi di un campione di strade liberi dai muri (%d segmenti)" % checked)
	var far: Vector3 = world.geo(45.1918597, 7.7734769)
	check(bounds.has_point(far), "Quartiere San Grato incluso nell'area giocabile")
	check(main.vehicle.recovery_radius > Vector2(far.x - world.spawn.x, far.z - world.spawn.z).length(), "Nessun recupero automatico nei quartieri lontani")
	var spawn: Transform3D = main.vehicle.spawn_transform
	var chunks := 0
	for child in world.get_node("ArrediCittadini").get_children():
		if "_detail_" in child.name and child.visibility_range_end > 0.0:
			chunks += 1
	check(chunks > 0, "Facciate lontane raggruppate e limitate per distanza")
	main.vehicle.global_position = far + Vector3.UP * 0.3
	main.vehicle.reset_physics_interpolation()
	for i in 12:
		await physics_frame
	check(main.vehicle.global_position.distance_to(far) < 3.0, "La fisica resta attiva lontano dalla partenza")
	main.vehicle.reset_vehicle()
	await physics_frame
	check(main.vehicle.global_position.distance_to(spawn.origin) < 2.0, "Riposizionamento iniziale funzionante")
	# Una sosta su Via San Grato diventa il nuovo punto di recupero.
	var stop := Vector3(-100, 0.25, 689)
	main.vehicle.global_position = stop
	main.vehicle.rotation.y = -PI * 0.5
	main.vehicle.velocity = Vector3.ZERO
	main.vehicle.speed = 0.0
	main.vehicle.reset_physics_interpolation()
	for i in 100:
		await physics_frame
	check(main.vehicle.spawn_transform.origin.distance_to(stop) < 2.0, "La sosta lontana aggiorna il punto di recupero")
	var drive_start: Vector3 = main.vehicle.global_position
	Input.action_press("accelerate")
	for i in 120:
		await physics_frame
	Input.action_release("accelerate")
	check(main.vehicle.global_position.distance_to(drive_start) > 3.0, "Guida fisica su una via lontana")
	main.vehicle.reset_vehicle()
	await physics_frame
	check(main.vehicle.global_position.distance_to(stop) < 2.0, "Riposizionamento all'ultima sosta sulla strada")
	# Cassette e stelle in giro per tutta Volpiano.
	var mission: Node = main.mission
	var fruits := {}
	var colors := {}
	for crate in mission.crates:
		fruits[crate.get_meta("fruit")] = true
	for star in mission.stars:
		colors[star.color.to_html()] = true
	check(mission.crates.size() == 10 and fruits.size() == 10, "10 cassette con 10 frutti diversi")
	check(mission.stars.size() == 10 and colors.size() == 10, "10 stelle di 10 colori diversi")
	var treasures: Array = mission.crates + mission.stars
	var closest := INF
	var from_start := INF
	var inside := true
	var reach := Rect2()
	for i in treasures.size():
		var a: Vector3 = treasures[i].position
		inside = inside and bounds.has_point(Vector3(a.x, 0.0, a.z))
		from_start = minf(from_start, Vector2(a.x - spawn.origin.x, a.z - spawn.origin.z).length())
		reach = Rect2(a.x, a.z, 0, 0) if i == 0 else reach.expand(Vector2(a.x, a.z))
		for j in range(i + 1, treasures.size()):
			var b: Vector3 = treasures[j].position
			closest = minf(closest, Vector2(a.x - b.x, a.z - b.z).length())
	check(inside and from_start > 80.0, "Tesori dentro la mappa e lontani dalla partenza (il più vicino a %.0f m)" % from_start)
	check(closest > 150.0 and reach.size.x > bounds.size.x * 0.6 and reach.size.y > bounds.size.z * 0.6,
		"Tesori sparsi su tutta Volpiano (distanza minima %.0f m, area %.0f x %.0f m)" % [closest, reach.size.x, reach.size.y])
	var smashed: Array = []
	var picked: Array = []
	mission.crate_smashed.connect(func(fruit: String, _count: int): smashed.append(fruit))
	mission.star_collected.connect(func(color_name: String, _count: int): picked.append(color_name))
	var first_crate: Node3D = mission.crates[0]
	main.vehicle.global_position = first_crate.position + Vector3(0.5, 0.3, 0.0)
	main.vehicle.speed = 0.0
	mission.check_treasures()
	check(smashed.is_empty(), "Da fermi la cassetta non si rompe")
	main.vehicle.speed = 6.0
	mission.check_treasures()
	check(smashed.size() == 1 and first_crate.smashed and mission.smashed_crates == 1, "Passandoci sopra la cassetta si sfonda")
	var first_star: Node3D = mission.stars[0]
	main.vehicle.global_position = first_star.position * Vector3(1, 0, 1) + Vector3(0, 0.3, 0.8)
	mission.check_treasures()
	check(picked.size() == 1 and first_star.collected and mission.collected_stars == 1, "Passandoci sotto la stella si prende")
	main.hud._process(0.0)
	check(main.hud.status_label.text.contains("1 / 10") and main.hud.dialogue_label.text.contains("Stella"), "HUD con contatori e messaggio: " + main.hud.status_label.text)
	# Come in start(): prima il furgone torna alla partenza, poi la missione rimette gli oggetti.
	main.vehicle.reset_vehicle()
	await physics_frame
	mission.restart()
	await physics_frame
	check(mission.smashed_crates == 0 and mission.collected_stars == 0 and mission.crates.size() == 10 and not mission.crates[0].smashed, "Ricomincia rimette cassette e stelle")
	if DisplayServer.get_name() != "headless":
		await create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute("res://build/verifica")
		root.get_texture().get_image().save_png("res://build/verifica/guida-libera-san-grato.png")
	main.menu()
	check(paused and main.resume_ok, "Pausa della guida libera")
	main.resume_game()
	check(not paused and main.mission.active, "Ripresa della guida libera")
	print("FREE ROAM: ", failures, " errori; bounds=", bounds, " stats=", world.town_stats)
	main.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(100)
	quit(0 if failures == 0 else 1)
