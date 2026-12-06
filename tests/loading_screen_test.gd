extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	# Il tema va impostato prima di aggiungere la schermata all'albero.
	var christmas_loading: CanvasLayer = load("res://scripts/ui/loading_screen.gd").new()
	christmas_loading.christmas = true
	root.add_child(christmas_loading)
	var labels: Array[Node] = christmas_loading.find_children("*", "Label", true, false)
	var text: Array[String] = []
	for label: Label in labels:
		text.append(label.text)
	var valid: bool = "SPECIALE NATALE" in text and "Prepariamo la magia…" in text
	valid = valid and christmas_loading.find_children("*", "Control", true, false).any(
		func(node: Node) -> bool: return node.get_script() == load("res://scripts/ui/christmas_loading_background.gd"))
	christmas_loading.queue_free()
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	main.visit_wash()
	main.visit_christmas()
	var loading: CanvasLayer = root.get_child(root.get_child_count() - 1)
	valid = valid and loading.get_script() == load("res://scripts/ui/loading_screen.gd") and not loading.christmas and paused
	for i in 5:
		await process_frame
	var next: Node = root.get_child(root.get_child_count() - 1)
	valid = valid and next.selected_wash and not next.selected_christmas and paused
	valid = valid and not is_instance_valid(loading)
	next.visit_christmas()
	var christmas_transition: CanvasLayer = root.get_child(root.get_child_count() - 1)
	valid = valid and christmas_transition.christmas
	for i in 5:
		await process_frame
	var christmas_scene: Node = root.get_child(root.get_child_count() - 1)
	valid = valid and christmas_scene.selected_christmas and not is_instance_valid(christmas_transition)
	print("CARICAMENTO MISSIONE: ", valid)
	for child in root.get_children():
		child.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(100)
	quit(0 if valid else 1)
