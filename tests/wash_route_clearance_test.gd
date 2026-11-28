extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	main.selected_wash = true
	root.add_child(main)
	while main.story_state == "wash_intro":
		main.dialogue.advance()
	await physics_frame
	var track: RefCounted = main.mission.track
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.05, 2.4, 5.413)
	var collisions: Array = []
	var s := 0.0
	while s < track.length:
		var sample: Dictionary = track.sample(s)
		var forward: Vector3 = sample.direction
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape
		query.collision_mask = 1
		query.exclude = [main.vehicle.get_rid()]
		query.transform = Transform3D(Basis.looking_at(forward, Vector3.UP), sample.position + Vector3.UP * 1.25)
		var hits: Array = main.vehicle.get_world_3d().direct_space_state.intersect_shape(query, 8)
		for hit in hits:
			var node: Node = hit.collider
			if node.name != "Prato":
				collisions.append([roundi(s), str(node.get_path())])
		s += 4.0
	print("ROUTE LENGTH ", track.length, " collision samples ", collisions.size())
	for issue in collisions.slice(0, 40): print("BLOCK ", issue)
	var church_present: bool = main.world.has_node("ChiesaSantiPietroPaolo")
	print("CHURCH PRESENT ", church_present)
	main.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(100)
	quit(0 if collisions.is_empty() and church_present else 1)
