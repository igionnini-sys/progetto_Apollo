extends SceneTree
## Anteprima del dialogo Android, con e senza testo: -- --touch-controls.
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
	main.mission.finished = true
	main.mission.stars = 3
	main.finish()
	await capture("res://build/verifica/android-dialogo.png")
	main.hud.dialogue_view_toggle.pressed.emit()
	await capture("res://build/verifica/android-scena-senza-testo.png")
	main.hud.dialogue_view_toggle.pressed.emit()
	main.dialogue.advance()
	main.dialogue.advance()
	await capture("res://build/verifica/android-dialogo-pomodoro.png")
	print("Anteprime Android salvate in build/verifica")
	quit()
