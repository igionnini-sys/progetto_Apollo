extends SceneTree
const Track = preload("res://scripts/gameplay/race_track.gd")
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	main.selected_christmas = true
	root.add_child(main)
	while main.story_state == "christmas_intro":
		main.dialogue.advance()
	# Se la casa locale e presente, aspettiamo lapertura automatica del cancello.
	if main.world.home != null:
		for frame in 100:
			await physics_frame
	else:
		await physics_frame
	var line: Array = [main.mission.route_start]
	for i in main.mission.points.size():
		line.append(main.mission.points[i])
	var track := Track.new()
	track.setup(line, false)
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.05, 2.4, 5.413)
	var collisions: Array = []
	var distance := 0.0
	while distance < track.length:
		var sample: Dictionary = track.sample(distance)
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape
		query.collision_mask = 3
		query.exclude = [main.vehicle.get_rid()]
		query.transform = Transform3D(Basis.looking_at(sample.direction, Vector3.UP), sample.position + Vector3.UP * 1.25)
		for hit in main.vehicle.get_world_3d().direct_space_state.intersect_shape(query, 8):
			var node: Node = hit.collider
			if node.name != "Prato":
				collisions.append([roundi(distance), str(node.get_path())])
		distance += 4.0
	print("PERCORSO NATALE: ", roundi(track.length), " m; ostacoli: ", collisions.size())
	for issue in collisions.slice(0, 40): print("OSTACOLO ", issue)
	main.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(100)
	quit(0 if collisions.is_empty() else 1)
