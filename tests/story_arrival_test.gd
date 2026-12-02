extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	main.use_volpiano = true
	main.selected_story = "school"
	root.add_child(main)
	main.start()
	for i in 100:
		if main.story_state != "intro":
			break
		main.dialogue.advance()
	if main.story_state != "driving":
		push_error("L'introduzione non è terminata")
		quit(1)
		return
	var mission: Node = main.mission
	var old_signal_index: int = main.world.data.route.find("921141638") - 1
	mission.stage = old_signal_index
	main.vehicle.position = mission.points[old_signal_index]
	main.vehicle.speed = 3.0
	mission._physics_process(0.1)
	var passed_without_stopping: bool = old_signal_index >= 0 and mission.stage > old_signal_index
	var no_signals: bool = main.world.town_stats.signals == 0
	main.vehicle.position = mission.points[-1]
	main.vehicle.speed = 0.0
	for i in 100:
		await physics_frame
	var school_finished: bool = mission.finished and main.story_state == "ending"
	main.hud.show_story_completed()
	var result_buttons: Array[String] = []
	for child in main.hud.content.get_children():
		if child is Button:
			result_buttons.append(child.text)
	var no_extra: bool = result_buttons == ["Missione 2 - Le consegne di Gino", "Un altro viaggio", "Menu principale"]
	print("PASSED WITHOUT STOPPING ", passed_without_stopping, " NO SIGNALS ", no_signals, " SCHOOL FINISHED ", school_finished, " RESULT BUTTONS ", result_buttons)
	main.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(100)
	quit(0 if school_finished and no_extra and passed_without_stopping and no_signals else 1)
