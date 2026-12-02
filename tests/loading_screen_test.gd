extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	main.visit_wash()
	main.visit_christmas()
	var loading: CanvasLayer = root.get_child(root.get_child_count() - 1)
	var valid: bool = loading.get_script() == load("res://scripts/ui/loading_screen.gd") and paused
	for i in 5:
		await process_frame
	var next: Node = root.get_child(root.get_child_count() - 1)
	valid = valid and next.selected_wash and not next.selected_christmas and paused
	valid = valid and not is_instance_valid(loading)
	print("CARICAMENTO MISSIONE: ", valid)
	for child in root.get_children():
		child.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(100)
	quit(0 if valid else 1)
