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
