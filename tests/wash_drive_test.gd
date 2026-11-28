extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func release_controls() -> void:
	for action in ["left", "right", "accelerate", "brake"]:
		Input.action_release(action)
func run() -> void:
	Engine.time_scale = 4.0
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	main.selected_wash = true
	root.add_child(main)
	while main.story_state == "wash_intro":
		main.dialogue.advance()
	main.vehicle.max_speed = 7.0
	var last_stage := -1
	for step in 6000:
		if main.mission.stage != last_stage:
			last_stage = main.mission.stage
			print("STAGE ", last_stage, " POS ", main.vehicle.global_position)
		if main.mission.waiting:
			release_controls()
			if main.mission.stage < 4:
				main.answer_wash(main.mission.current_question().answer)
				main.continue_wash_drive()
			else:
				print("PHYSICAL DRIVE REACHED FINISH at step ", step)
				main.queue_free()
				await process_frame
				await process_frame
				Engine.time_scale = 1.0
				OS.delay_msec(100)
				quit(0)
				return
		var track = main.mission.track
		var position: Vector3 = main.vehicle.global_position
		var progress: float = track.project(position)
		var stop_progress: float = track.project(main.mission.destination())
		var target: Vector3 = track.sample(minf(progress + 8.0, stop_progress)).position
		var delta: Vector3 = target - position
		var angle: float = angle_difference(main.vehicle.rotation.y, atan2(-delta.x, -delta.z))
		Input.action_release("left")
		Input.action_release("right")
		if absf(angle) > 0.035:
			Input.action_press("left" if angle > 0 else "right", clampf(absf(angle) * 2.2, 0.0, 1.0))
		var flat: Vector3 = main.mission.destination() - position
		flat.y = 0
		var brake: bool = (flat.length() < 7.6) or (absf(angle) > 0.85 and absf(main.vehicle.speed) > 3.0)
		if brake:
			Input.action_release("accelerate")
			Input.action_press("brake")
		else:
			Input.action_release("brake")
			Input.action_press("accelerate")
		if step % 300 == 0: print("AT ",step," S ",roundi(progress)," stage ",last_stage," pos ",position," angle ",angle)
		await physics_frame
	release_controls()
	print("FAILED stage ",main.mission.stage," pos ",main.vehicle.global_position)
	main.queue_free()
	await process_frame
	await process_frame
	Engine.time_scale = 1.0
	OS.delay_msec(100)
	quit(1)
