extends SceneTree
## Parte dal cortile e usa pedali e sterzo fisici per uscire e cercare il primo pacco.
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	Engine.time_scale = 4.0
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	main.selected_christmas = true
	root.add_child(main)
	while main.story_state == "christmas_intro":
		main.dialogue.advance()
	if main.world.home == null:
		push_error("Il collaudo richiede --with-home")
		quit(1)
		return
	main.vehicle.max_speed = 5.0
	for i in 40:
		await physics_frame
	# Retromarcia diritta verso il varco.
	Input.action_press("reverse")
	for i in 240:
		var local_pos: Vector3 = main.world.home.to_local(main.vehicle.global_position)
		if local_pos.z < -2.6:
			break
		await physics_frame
	Input.action_press("right")
	for i in 220:
		var diff: float = absf(angle_difference(main.vehicle.rotation.y, 0.0))
		if diff < 0.20:
			break
		await physics_frame
	Input.action_release("right")
	Input.action_release("reverse")
	Input.action_press("brake")
	for i in 35:
		await physics_frame
	Input.action_release("brake")
	print("DOPO USCITA: stadio ", main.mission.stage, " pos ", main.vehicle.global_position, " angolo ", main.vehicle.rotation.y)
	if "--capture" in OS.get_cmdline_user_args():
		main.camera_rig.snap()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/verifica/natale-uscita-reale.png")
	# Riproduce un nodo del cancello non riconosciuto: si continua comunque
	# sulla strada verso il pacco visibile usando pedali e sterzo.
	main.mission.stage = 0
	main.mission._update_route_arrows()
	var recovered := false
	var last: Vector3 = main.vehicle.global_position
	var stuck := 0
	for i in 2000:
		if main.mission.stage > 0 and main.mission.presents_collected == 0:
			recovered = true
		if main.mission.presents_collected > 0:
			Input.action_release("accelerate")
			Input.action_release("left")
			Input.action_release("right")
			print("PRIMO PACCO RACCOLTO con pedali e sterzo, ripresa del percorso ", recovered, ", frame ", i)
			main.queue_free()
			Engine.time_scale = 1.0
			await process_frame
			await process_frame
			OS.delay_msec(150)
			quit(0 if recovered else 1)
			return
		var direction: Vector3 = main.mission.pickups[0].global_position - main.vehicle.global_position
		var angle: float = angle_difference(main.vehicle.rotation.y, atan2(-direction.x, -direction.z))
		Input.action_release("left")
		Input.action_release("right")
		if absf(angle) > 0.035:
			Input.action_press("left" if angle > 0 else "right", clampf(absf(angle) * 2.2, 0.0, 1.0))
		Input.action_press("accelerate")
		if i % 30 == 0:
			if main.vehicle.global_position.distance_to(last) < 0.3:
				stuck += 1
			else:
				stuck = 0
			last = main.vehicle.global_position
			if stuck > 12:
				print("FERMO: stadio ", main.mission.stage, " pos ", last, " target ", main.mission.destination(), " angle ", angle)
				break
		await physics_frame
	for action in ["accelerate", "reverse", "brake", "left", "right"]:
		Input.action_release(action)
	main.queue_free()
	Engine.time_scale = 1.0
	await process_frame
	await process_frame
	OS.delay_msec(150)
	quit(1)
