extends SceneTree
## Guida automatica fisica: usa pedali e fissa la direzione verso la prossima tappa.
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	Engine.time_scale = 8.0
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	main.selected_christmas = true
	root.add_child(main)
	while main.story_state == "christmas_intro":
		main.dialogue.advance()
	main.vehicle.max_speed = 7.0
	if "--last-only" in OS.get_cmdline_user_args():
		for item: Node3D in main.mission.pickups:
			item.set_meta("collected", true)
		main.mission.presents_collected = main.mission.presents_total
		main.mission.stardust_collected = main.mission.stardust_total
		main.mission.stage = main.mission.points.size() - 5
		main.vehicle.global_position = main.mission.points[main.mission.stage - 1] + Vector3.UP * 0.15
	var last_stage := -1
	var stuck := 0
	for frame in 18000:
		var stage: int = main.mission.stage
		if stage != last_stage:
			last_stage = stage
			stuck = 0
		elif frame > 0:
			stuck += 1
		if main.mission.finished:
			for action in ["accelerate", "reverse", "brake"]:
				Input.action_release(action)
			print("GUIDA FISICA COMPLETATA: ", stage, " tappe, ", frame, " frame")
			main.queue_free()
			Engine.time_scale = 1.0
			await process_frame
			await process_frame
			OS.delay_msec(150)
			quit(0)
			return
		if stuck > 500:
			print("GUIDA FERMA: tappa ", stage, " posizione ", main.vehicle.position, " obiettivo ", main.mission.destination())
			for c in main.vehicle.get_slide_collision_count():
				var hit: KinematicCollision3D = main.vehicle.get_slide_collision(c)
				print("URTO: ", hit.get_collider().get_path(), " normale ", hit.get_normal())
			print("ULTIMI PUNTI: ", main.mission.points.slice(-5))
			break
		var direction: Vector3 = main.mission.destination() - main.vehicle.global_position
		direction.y = 0.0
		var departure: bool = stage < main.mission.departure_points
		if direction.length() > 0.01:
			main.vehicle.rotation.y = atan2(-direction.x, -direction.z) + (PI if departure else 0.0)
		if stage == main.mission.points.size() - 1 and direction.length() < 3.8:
			Input.action_release("accelerate")
			Input.action_release("reverse")
			Input.action_press("brake")
		else:
			Input.action_release("brake")
			Input.action_release("accelerate" if departure else "reverse")
			Input.action_press("reverse" if departure else "accelerate")
		await physics_frame
	for action in ["accelerate", "reverse", "brake"]:
		Input.action_release(action)
	main.queue_free()
	Engine.time_scale = 1.0
	await process_frame
	await process_frame
	OS.delay_msec(150)
	quit(1)
