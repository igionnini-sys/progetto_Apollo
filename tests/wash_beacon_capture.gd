extends SceneTree
## Anteprima della prima tappa dell'autolavaggio, senza usare il salvataggio reale.
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	main.selected_wash = true
	root.add_child(main)
	while main.story_state == "wash_intro":
		main.dialogue.advance()
	var track: RefCounted = main.mission.track
	var target_distance: float = track.project(main.mission.destination())
	var sample: Dictionary = track.sample(maxf(0.0, target_distance - 25.0))
	main.vehicle.global_position = sample.position + Vector3.UP * 0.15
	main.vehicle.rotation.y = atan2(-sample.direction.x, -sample.direction.z)
	main.camera_rig.snap()
	await create_timer(0.7).timeout
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://build/verifica")
	root.get_texture().get_image().save_png("res://build/verifica/lavaggio-fascio.png")
	main.queue_free()
	await process_frame
	await process_frame
	quit()
