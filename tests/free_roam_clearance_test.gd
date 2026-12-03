extends SceneTree
## Guida libera: nessun edificio sull'asfalto disegnato e passaggio libero fra i muri.
## Raggi perpendicolari dall'asse di ogni carreggiata contro le collisioni reali degli edifici.
const STEP := 3.0
const MIN_TOTAL := 4.8        # muro-muro: 2,05 m di furgone più margine su entrambi i lati
const REACH := 14.0
var failures := 0

func check(ok: bool, message: String) -> void:
	if ok:
		print("OK: ", message)
	else:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var started := Time.get_ticks_msec()
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	main.selected_free_roam = true
	root.add_child(main)
	await physics_frame
	await physics_frame
	var world: Node3D = main.world
	print("Caricamento guida libera: %d ms" % (Time.get_ticks_msec() - started))
	var bounds: AABB = world.map_bounds
	# Zone dei modelli dedicati: non sono ritagliate di proposito.
	var kept: Array[PackedVector2Array] = []
	for building: Dictionary in world.data.buildings:
		if int(building.id) in world.FREE_ROAD_KEEP_IDS:
			var outline := PackedVector2Array()
			for xy: Array in building.outline:
				outline.append(Vector2(xy[0], xy[1]))
			kept.append(outline)
	var space: PhysicsDirectSpaceState3D = main.vehicle.get_world_3d().direct_space_state
	var samples := 0
	var overlaps: Array = []
	var narrow: Array = []
	for road: Dictionary in world.data.roads:
		if not road.get("carriageway", road.drivable):
			continue
		var half_width: float = float(road.width) * 0.5
		for i in range(road.points.size() - 1):
			var a := Vector2(road.points[i][0], road.points[i][1])
			var b := Vector2(road.points[i + 1][0], road.points[i + 1][1])
			var length := a.distance_to(b)
			if length < 2.0:
				continue
			var tangent := (b - a) / length
			var normal := Vector2(-tangent.y, tangent.x)
			var s := 1.0
			while s < length - 0.5:
				var p := a + tangent * s
				s += STEP
				if not bounds.grow(-6.0).has_point(Vector3(p.x, 0, p.y)):
					continue
				var near_kept := false
				for outline: PackedVector2Array in kept:
					if Geometry2D.is_point_in_polygon(p, outline):
						near_kept = true
						break
					for k in outline.size():
						if Geometry2D.get_closest_point_to_segment(p, outline[k], outline[(k + 1) % outline.size()]).distance_to(p) < 9.0:
							near_kept = true
							break
					if near_kept:
						break
				if near_kept:
					continue
				samples += 1
				var origin := Vector3(p.x, 1.0, p.y)
				var distances: Array[float] = []
				for direction in [normal, -normal]:
					var ray := PhysicsRayQueryParameters3D.create(origin, origin + Vector3(direction.x, 0, direction.y) * REACH, 1, [main.vehicle.get_rid()])
					ray.hit_back_faces = true
					var hit: Dictionary = space.intersect_ray(ray)
					distances.append(REACH if hit.is_empty() else origin.distance_to(hit.position))
				if minf(distances[0], distances[1]) < half_width - 0.05:
					overlaps.append([minf(distances[0], distances[1]), half_width, road.name, road.id, p])
				if distances[0] < REACH and distances[1] < REACH and distances[0] + distances[1] < MIN_TOTAL:
					narrow.append([distances[0] + distances[1], road.name, road.id, p])
	overlaps.sort_custom(func(x, y): return x[0] < y[0])
	narrow.sort_custom(func(x, y): return x[0] < y[0])
	print("Campioni sugli assi: ", samples)
	for k in mini(8, overlaps.size()):
		print("  sovrapposizione: muro a %.2f m, mezza larghezza %.2f, %s (%s) in %s" % [overlaps[k][0], overlaps[k][1], overlaps[k][2], overlaps[k][3], overlaps[k][4]])
	for k in mini(8, narrow.size()):
		print("  passaggio stretto: %.2f m, %s (%s) in %s" % [narrow[k][0], narrow[k][1], narrow[k][2], narrow[k][3]])
	check(samples > 3000, "Campione ampio di assi stradali (%d)" % samples)
	check(overlaps.is_empty(), "Nessun muro sull'asfalto disegnato (%d campioni sovrapposti)" % overlaps.size())
	check(narrow.is_empty(), "Almeno %.1f m fra i muri lungo le carreggiate (%d campioni più stretti)" % [MIN_TOTAL, narrow.size()])
	var buildings: int = world.town_stats.buildings
	check(buildings > 3000, "Gli edifici restano la grande maggioranza (%d)" % buildings)
	var untriangulable := 0
	for outline: PackedVector2Array in world.town.footprints:
		if Geometry2D.triangulate_polygon(outline).is_empty():
			untriangulable += 1
	check(untriangulable == 0, "Ogni impronta, anche ritagliata, ha un tetto triangolabile (%d senza)" % untriangulable)
	print("Ritagli: ", world.free_road_stats, " impronte finali=", world.town.footprints.size())
	print("CLEARANCE: ", failures, " errori")
	main.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(100)
	quit(0 if failures == 0 else 1)
