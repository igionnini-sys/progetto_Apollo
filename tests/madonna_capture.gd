extends SceneTree
## Piazza Madonna dalle foto: catture da strada, facciata, piazza e area giochi.
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Le catture richiedono il renderer reale")
		quit(1)
		return
	root.size = Vector2i(1600, 900)
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	main.use_volpiano = true
	main.selected_park = "madonna"
	root.add_child(main)
	main.start()
	main.vehicle.enabled = false
	main.hud.hide()
	main.world.get_node("Arrivo").hide()
	var camera := Camera3D.new()
	main.add_child(camera)
	camera.current = true
	camera.fov = 64.0
	camera.far = 1500.0
	var suffix := "-opengl" if RenderingServer.get_current_rendering_method() == "gl_compatibility" else ""
	if "--before" in OS.get_cmdline_user_args():
		suffix += "-prima"
	DirAccess.make_dir_recursive_absolute("res://build/verifica")
	for shot in [
		["sp39", Vector3(683, 3.0, -240), Vector3(691, 7.0, -293)],
		["santuario", Vector3(642, 3.0, -310), Vector3(670, 9.0, -291)],
		["piazza", Vector3(686, 2.5, -346), Vector3(687, 6.0, -291)],
		["giochi", Vector3(690, 3.2, -246), Vector3(700, 1.9, -266)],
		["alto", Vector3(735, 112, -260), Vector3(695, 0, -303)]]:
		camera.position = shot[1]
		camera.look_at(shot[2])
		await create_timer(0.6).timeout
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://build/verifica/madonna-" + shot[0] + suffix + ".png") == OK)
	main.queue_free()
	await process_frame
	await process_frame
	print("Catture Piazza Madonna completate", suffix)
	quit()
