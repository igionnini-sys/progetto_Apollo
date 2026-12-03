extends SceneTree
## Viste dei punti dove le impronte OSM stringevano o coprivano la strada, in guida libera.
## Uso: godot --path . --script tests/free_roam_clearance_capture.gd -- --suffix=prima
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Le catture richiedono il renderer reale")
		quit(1)
		return
	var suffix := "dopo"
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--suffix="):
			suffix = argument.trim_prefix("--suffix=")
	root.size = Vector2i(1600, 900)
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	main.selected_free_roam = true
	root.add_child(main)
	await physics_frame
	main.vehicle.enabled = false
	main.hud.hide()
	var camera := Camera3D.new()
	main.add_child(camera)
	camera.current = true
	camera.fov = 62.0
	camera.far = 1800.0
	DirAccess.make_dir_recursive_absolute("res://build/verifica/guida-libera")
	# [nome, centro, direzione di marcia per la vista a livello strada]
	for spot in [
		["strettoia-314428374", Vector2(125, -351), Vector2(1, 0.06)],
		["carlo-alberto", Vector2(366, -316), Vector2(0, 1)],
		["vercelli", Vector2(40, 1063), Vector2(1, 0.28)],
		["merlini", Vector2(191, -509), Vector2(1, 0)],
		["san-guglielmo", Vector2(161, -512), Vector2(1, 0.1)],
		["circonvallazione", Vector2(300, -140), Vector2(1, 0)],
		["chiesa", Vector2(194, -404), Vector2(0, 1)],
		["municipio", Vector2(203, -426), Vector2(1, 0)]]:
		var center: Vector2 = spot[1]
		var direction: Vector2 = (spot[2] as Vector2).normalized()
		camera.position = Vector3(center.x - direction.y * 22.0, 30.0, center.y + direction.x * 22.0 + 14.0)
		camera.look_at(Vector3(center.x, 0.0, center.y))
		await create_timer(0.8).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/verifica/guida-libera/%s-%s-alto.png" % [spot[0], suffix])
		camera.position = Vector3(center.x - direction.x * 14.0, 2.2, center.y - direction.y * 14.0)
		camera.look_at(Vector3(center.x + direction.x * 10.0, 1.4, center.y + direction.y * 10.0))
		await create_timer(0.8).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/verifica/guida-libera/%s-%s-strada.png" % [spot[0], suffix])
	main.queue_free()
	await process_frame
	await process_frame
	print("Catture guida libera completate: ", suffix)
	quit()
