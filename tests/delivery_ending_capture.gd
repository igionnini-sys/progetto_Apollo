extends SceneTree
## Catture dell'epilogo di Gino con HUD e dialoghi; renderer reale.
func _initialize() -> void:
	call_deferred("run")

func capture(path: String) -> void:
	await create_timer(0.6, true).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func run() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/verifica")
	root.size = Vector2i(1600, 900)
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	main.use_volpiano = true
	main.selected_race = "level2_race"
	root.add_child(main)
	await process_frame
	while main.story_state == "intro":
		main.dialogue.advance()
	for stop in main.mission.stops:
		stop.state = "done"
	main.mission.run_time = 81.0
	var arrival: Dictionary = main.mission.track.sample(main.mission.total_length())
	main.vehicle.global_position = arrival.position + Vector3.UP * 0.15
	main.vehicle.look_at(main.vehicle.global_position + (arrival.direction as Vector3), Vector3.UP)
	main.camera_rig.snap()
	main.mission.finished = true
	main.mission.stars = 3
	main.finish()
	await capture("res://build/verifica/gino-finale-mela.png")
	main.dialogue.advance()
	main.dialogue.advance()
	await capture("res://build/verifica/gino-finale-pomodoro.png")
	main.dialogue.advance()
	await capture("res://build/verifica/gino-finale-risultati.png")
	print("Catture finale Gino salvate in build/verifica")
	quit()
