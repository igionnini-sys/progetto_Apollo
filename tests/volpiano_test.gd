extends SceneTree
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
	else:
		print("OK: " + message)

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func run() -> void:
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	main.use_volpiano = true
	root.add_child(main)
	await process_frame
	check(paused and main.hud.overlay.visible, "Menu Volpiano e pausa iniziale")
	main.start()
	await frames(60)
	check(main.vehicle.is_on_floor(), "Apollo sul terreno OSM")
	check(main.mission.points.size() > 4, "Percorso geografico caricato")
	var world: Node3D = main.world
	var trento_complete := true
	for road: Dictionary in world.data.roads:
		if road.name == "Via Trento":
			trento_complete = trento_complete and world.rendered_segments.get(str(road.id), 0) == road.points.size() - 1
			for xy: Array in road.points:
				trento_complete = trento_complete and world.map_bounds.grow(-40.0).has_point(world.point(xy))
	check(trento_complete, "Via Trento intera, tutti i segmenti renderizzati con margine dai limiti")
	# Sottopasso di Via Novara: la strada scende davvero sotto il piano della città e i muri non hanno varchi.
	var underpass = world.underpass
	var space: PhysicsDirectSpaceState3D = main.vehicle.get_world_3d().direct_space_state
	var floor_ok := true
	var walls_ok := true
	var deepest := 0.0
	for i in underpass.samples.size() - 1:
		for t: float in [0.0, 0.5]:
			var a: Dictionary = underpass.samples[i]
			var b: Dictionary = underpass.samples[i + 1]
			var p: Vector2 = (a.pos as Vector2).lerp(b.pos, t)
			var depth: float = lerpf(a.depth, b.depth, t)
			if not world.map_bounds.has_point(Vector3(p.x, 0, p.y)):
				continue
			var expected: float = underpass.GROUND - depth
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, 8.0, p.y), Vector3(p.x, -12.0, p.y), 1))
			floor_ok = floor_ok and not hit.is_empty() and absf(hit.position.y - expected) < 0.05
			deepest = maxf(deepest, depth)
			if depth > 1.0:
				var normal: Vector2 = a.normal
				for side in [-1.0, 1.0]:
					for h: float in [0.3, depth * 0.5, depth - 0.2]:
						var from := Vector3(p.x, expected + h, p.y)
						var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3(normal.x, 0, normal.y) * side * 6.0, 2)
						walls_ok = walls_ok and not space.intersect_ray(ray).is_empty()
	check(floor_ok and deepest > 4.0, "Sottopasso: fondo stradale nella trincea, %.1f m sotto il piano della città" % deepest)
	check(walls_ok, "Sottopasso: muri continui ai due lati, senza varchi")
	var clip_bounds := AABB(Vector3.ZERO, Vector3(10, 10, 10))
	var clipped: PackedVector3Array = world.clip_road(Vector3(-5, 0, 5), Vector3(15, 0, 5), clip_bounds)
	check(clipped.size() == 2 and clipped[0].is_equal_approx(Vector3(0, 0, 5)) and clipped[1].is_equal_approx(Vector3(10, 0, 5)), "Segmento che attraversa la mappa conservato anche con estremi esterni")
	check(world.clip_road(Vector3(-5, 0, -1), Vector3(15, 0, -1), clip_bounds).is_empty(), "Segmenti interamente esterni esclusi")
	var origin: Vector3 = main.vehicle.position
	Input.action_press("accelerate")
	await frames(120)
	Input.action_release("accelerate")
	check(main.vehicle.position.distance_to(origin) > 8, "Partenza percorribile con fisica reale")
	# Seguire ogni segmento con input di guida e sterzo. Verifica collisioni lungo il percorso.
	main.start()
	var targets: Array[Vector3] = []
	if not "--visual-only" in OS.get_cmdline_user_args():
		targets.assign(main.mission.points)
	for target: Vector3 in targets:
		var target_radius := 0.9 if targets.find(target) < main.mission.departure_points else 2.0
		var offset: Vector3 = target - main.vehicle.position
		main.vehicle.rotation.y = atan2(-offset.x, -offset.z)
		var reached := false
		for step in 3600:
			var distance := Vector2(main.vehicle.position.x - target.x, main.vehicle.position.z - target.z).length()
			if distance < target_radius:
				reached = true
				break
			main.vehicle.max_speed = 3.0
			Input.action_press("accelerate")
			await physics_frame
		Input.action_release("accelerate")
		check(reached, "Segmento geografico raggiunto con guida fisica")
		if not reached:
			break
	main.vehicle.speed = 0
	Input.action_press("brake")
	await frames(90)
	Input.action_release("brake")
	if not targets.is_empty():
		check(main.mission.finished, "Percorso e parcheggio completati")
	main.start()
	main.vehicle.position += Vector3(250, 0, 0)
	await frames(2)
	check(main.vehicle.position.distance_to(main.vehicle.spawn_transform.origin) > 200, "Mappa estesa oltre il limite del circuito")
	main.vehicle.reset_vehicle()
	check(main.vehicle.position.distance_to(main.vehicle.spawn_transform.origin) < 0.1, "Reset alla partenza geografica")
	DirAccess.make_dir_recursive_absolute("res://build/verifica")
	if DisplayServer.get_name() != "headless":
		main.start()
		await create_timer(1.0).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/verifica/volpiano.png")
		main.menu()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/verifica/volpiano-menu.png")
	main.switch_environment()
	await process_frame
	await process_frame
	check(paused, "Ritorno al circuito e menu")
	for child in root.get_children():
		child.queue_free()
	await process_frame
	await process_frame
	# Il mixer rilascia i playback sul proprio thread, anche con frame headless accelerati.
	OS.delay_msec(100)
	print("ESITO VOLPIANO: %d errori" % failures)
	quit(0 if failures == 0 else 1)
