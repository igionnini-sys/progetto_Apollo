extends SceneTree
## Verifica che il bersaglio sovrapposto al furgone riceva davvero input GUI.
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	if "--scaled-window" in OS.get_cmdline_user_args():
		root.size = Vector2i(1280, 720)
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	main.selected_wash = true
	root.add_child(main)
	while main.story_state == "wash_intro":
		main.dialogue.advance()
	for i in 4:
		main.mission.waiting = true
		main.answer_wash(main.mission.current_question().answer)
	main.mission.waiting = true
	main.vehicle.global_position = main.mission.destination() + Vector3.UP * 0.15
	main.show_wash_activity()
	main.begin_wash()
	main.advance_wash()
	await process_frame
	await process_frame
	var target: Button = main.hud.wash_targets.get_node("Macchia1")

	var point: Vector2 = target.get_global_transform_with_canvas() * (target.size * 0.5)
	if "--touch-controls" in OS.get_cmdline_user_args():
		for pressed in [true, false]:
			var event := InputEventScreenTouch.new()
			event.index = 0
			event.position = point
			event.pressed = pressed
			root.push_input(event, true)
			await process_frame
	else:
		var motion := InputEventMouseMotion.new()
		motion.position = point
		root.push_input(motion, true)
		await process_frame
		for pressed in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = point
			event.pressed = pressed
			root.push_input(event, true)
	await process_frame
	if "--touch-controls" in OS.get_cmdline_user_args():
		# Alcuni dispositivi emulano anche il mouse: lo stesso tocco non deve pulire due volte.
		for pressed in [true, false]:
			var emulated := InputEventMouseButton.new()
			emulated.button_index = MOUSE_BUTTON_LEFT
			emulated.position = point
			emulated.pressed = pressed
			root.push_input(emulated, true)
		await process_frame
	var ok: bool = main.wash_visual.spots_remaining() == 4
	print("Input GUI su macchia: ", "OK" if ok else "FALLITO", " posizione ", point)
	main.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(100)
	quit(0 if ok else 1)
