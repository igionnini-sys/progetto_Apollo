extends SceneTree
## Anteprima del layout touch sul PC: eseguire con -- --touch-controls.
func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	main.start()
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://build/verifica")
	root.get_texture().get_image().save_png("res://build/verifica/android-touch-preview.png")
	print("Anteprima: build/verifica/android-touch-preview.png")
	quit()
