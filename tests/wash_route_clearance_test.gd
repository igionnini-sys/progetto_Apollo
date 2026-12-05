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
	# Anche i bordi della carreggiata devono rimanere liberi, non solo la
	# striscia centrale larga quanto il furgone.
	var world: Node = main.world
	var road_widths: Dictionary = {}
	for road: Dictionary in world.data.roads:
		var width: float = float(road.width) if road.get("carriageway", road.drivable) else 3.0
		for i in range(road.points.size() - 1):
			var a := Vector2(road.points[i][0], road.points[i][1])
			var b := Vector2(road.points[i + 1][0], road.points[i + 1][1])
			road_widths[[a, b]] = maxf(float(road_widths.get([a, b], 0.0)), width)
			road_widths[[b, a]] = maxf(float(road_widths.get([b, a], 0.0)), width)
	var road_issues: Array = []
	for entry: Array in world.race_segments:
		var a: Vector2 = entry[0]
		var b: Vector2 = entry[1]
		var half_width: float = float(road_widths.get([a, b], 6.0)) * 0.5
		if float(entry[2]) < half_width:
			road_issues.append([a, b, half_width, entry[2]])
	for outline: PackedVector2Array in world.town.footprints:
		if world.race_blocks(outline):
			road_issues.append(["impronta sulla carreggiata", outline])
	# Gli edifici spostati per le prove conservano forma e ingombro. Gli altri
	# possono essere ritagliati ai bordi delle strade, come nelle altre modalit?.
	var first_building := 0 if world.home == null else 2
	var built: Array = world.town.footprints.slice(first_building, first_building + int(world.town_stats.buildings))
	for actual: PackedVector2Array in built:
		if world.road_obstructed(actual):
			road_issues.append(["impronta sulla rete carrabile", actual[0]])
	var moved_count := 0
	var max_move := 0.0
	for building: Dictionary in world.data.buildings:
		if int(building.id) in world.FIXED_LANDMARK_IDS:
			continue
		var original := PackedVector2Array()
		var inside := true
		for xy: Array in building.outline:
			inside = inside and world.map_bounds.has_point(Vector3(xy[0], 0, xy[1]))
			original.append(Vector2(xy[0], xy[1]))
		if not inside or original.size() < 4:
			continue
		original.remove_at(original.size() - 1)
		if Geometry2D.triangulate_polygon(original).is_empty():
			continue
		for expected: PackedVector2Array in world.clear_trieste_outline(original):
			if not world.race_blocks(expected):
				continue
			var moved := false
			for actual: PackedVector2Array in built:
				if actual.size() != expected.size():
					continue
				var offset: Vector2 = actual[0] - expected[0]
				if offset.length() <= 0.01 or offset.length() > 40.01:
					continue
				var matches := true
				for i in expected.size():
					if (actual[i] - expected[i]).distance_to(offset) > 0.001:
						matches = false
						break
				if matches:
					moved = true
					moved_count += 1
					max_move = maxf(max_move, offset.length())
					break
			if not moved:
				road_issues.append(["edificio del percorso non ricollocato", building.id])
	if moved_count == 0:
		road_issues.append(["nessun edificio riposizionato"])
	print("BUILDINGS ", built.size(), " MOVED ", moved_count, " MAX MOVE ", max_move)
	print("ROAD CLEARANCE ISSUES ", road_issues.size())
	for issue in road_issues.slice(0, 10): print("ROAD BLOCK ", issue)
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
	quit(0 if collisions.is_empty() and road_issues.is_empty() and church_present else 1)
