extends SceneTree
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if condition:
		print("OK: " + message)
	else:
		failures += 1
		push_error(message)

func run() -> void:
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	main.use_volpiano = true
	root.add_child(main)
	main.start()
	await physics_frame
	var world: Node3D = main.get_node("VolpianoOSM")
	var stats: Dictionary = world.town_stats
	print("CITTA: ", stats)
	check(stats.buildings > 50 and stats.windows > 100, "Facciate generate sulle impronte OSM")
	check(int(stats.get("basic_facades", 0)) > 100, "Finestre e dettagli anche sugli edifici lontani dalla missione")
	check(int(stats.get("neighborhood_furniture", 0)) > 10, "Arredi distribuiti nei quartieri oltre il percorso")
	# Una casa a nord della scuola interseca la SP3 nei dati originali: deve
	# restare presente, ma senza occupare la carreggiata o il suo margine.
	var source_building: Dictionary = {}
	for building: Dictionary in world.data.buildings:
		if int(building.id) == 215468953:
			source_building = building
	var original := PackedVector2Array()
	for xy: Array in source_building.get("outline", []):
		original.append(Vector2(xy[0], xy[1]))
	if not original.is_empty():
		original.remove_at(original.size() - 1)
	var old_segments: Array = world.race_segments.duplicate()
	world.race_segments.clear()
	for line: Array in world.trieste.lines:
		for i in range(line.size() - 1):
			world.race_segments.append([line[i], line[i + 1], 3.8])
	var clipped: Array = world.clear_trieste_outline(original)
	var road_clear: bool = not clipped.is_empty() and world.race_blocks(original)
	for piece: PackedVector2Array in clipped:
		road_clear = road_clear and not world.race_blocks(piece)
	for footprint: PackedVector2Array in world.town.footprints:
		road_clear = road_clear and not world.race_blocks(footprint)
	world.race_segments = old_segments
	check(road_clear, "Via Trieste libera dagli edifici, conservando la casa oltre la scuola")
	check(int(world.free_road_stats.clipped) > 0, "Corridoi carrabili applicati anche alla città della missione scuola")
	var block := PackedVector2Array([Vector2(-7, -7), Vector2(7, -7), Vector2(7, 7), Vector2(-7, 7)])
	var lane := PackedVector2Array([Vector2(-3, -1), Vector2(3, -1), Vector2(3, 1), Vector2(-3, 1)])
	var pieces: Array = world.subtract_road(block, lane)
	var area := 0.0
	var closed_lane_clear := pieces.size() == 2
	for piece: PackedVector2Array in pieces:
		area += absf(world.signed_area(piece))
		closed_lane_clear = closed_lane_clear and Geometry2D.intersect_polygons(piece, lane).is_empty() and not Geometry2D.triangulate_polygon(piece).is_empty()
	check(closed_lane_clear and is_equal_approx(area, 184.0), "Un vicolo interamente contenuto nell'isolato lascia due impronte valide")
	var rows: PackedFloat32Array = world.town.facade_rows(7.7, 3, 1.55, 2.95, 1.48)
	check(rows.size() == 2 and rows[-1] + 1.48 <= 7.7, "Le cornici dell'ultimo piano restano sotto la gronda anche con altezze intermedie")
	check(world.has_node("CortiliStimati") and world.has_node("ParcheggiOSM") and not world.urban_ground.is_empty(), "Cortili stimati e parcheggi mappati visibili")
	check(stats.landmarks == 4, "Municipio, chiesa, santuario e plesso scolastico nelle impronte reali")
	check(world.has_node("PiazzaMadonnaDelleGrazie/Autobloccanti") and world.has_node("SantuarioMadonnaDelleGrazie/CupolaRame") and world.has_node("Parco_madonna/AreaGiochiFoto"), "Piazza Madonna e area giochi visibili anche nell'esplorazione della città")
	check(stats.trees > 0 and stats.lamps > 0 and stats.benches > 0, "Verde e arredi cittadini presenti")
	check(stats.crossings > 0, "Attraversamenti derivati dai punti OSM")
	check(stats.signals == 2 and stats.cars == 0 and stats.street_signs == 0, "Semafori mappati, nessuna auto parcheggiata e nessuna targa con il nome della via")
	# I ciuffi d'erba sono divisi in blocchi spaziali da 80 m (visibili fino a 150 m): contano a parte.
	var tuft_chunks := 0
	var planters := 0
	var plant_meshes := 0
	for decoration in world.get_node("ArrediCittadini").get_children():
		if decoration.name.begins_with("Town_tuft_"):
			tuft_chunks += 1
		elif decoration.name.begins_with("Town_planter_terracotta"):
			planters += decoration.multimesh.instance_count
		elif decoration.name.begins_with("Town_planter_leaves_"):
			plant_meshes += decoration.multimesh.instance_count
	check(planters > 0 and planters == plant_meshes, "Vaso e foglie modellati per ciascuna fioriera")
	check(stats.batches - tuft_chunks < 80 and stats.instances > stats.batches * 10, "Dettagli ripetuti raggruppati con MultiMesh (%d forme + %d blocchi di ciuffi)" % [stats.batches - tuft_chunks, tuft_chunks])
	check(not world.town.clear_position(main.vehicle.position, 1.0), "Esclusione decorazioni dalla carreggiata")
	# L'indice spaziale deve conservare i risultati della ricerca completa, anche ai bordi delle celle.
	var index: Dictionary = world.town.road_index
	var probes: Array = []
	var indexed: Array = []
	var random := RandomNumberGenerator.new()
	random.seed = 20261018
	for i in 80:
		var pos: Vector3 = main.vehicle.position + Vector3(random.randf_range(-160, 160), 0, random.randf_range(-160, 160))
		if i % 3 == 0:
			pos.x = floorf(pos.x / 32.0) * 32.0
		var radius: float = [0.12, 1.1, 3.9, 4.1][i % 4]
		probes.append([pos, radius])
		indexed.append([world.town.clear_position(pos, radius), world.town.faces_street(pos, Vector3.RIGHT), world.town.faces_street(pos, Vector3.FORWARD)])
	world.town.road_index = {}
	var equivalent := true
	for i in probes.size():
		var pos: Vector3 = probes[i][0]
		var radius: float = probes[i][1]
		var full := [world.town.clear_position(pos, radius), world.town.faces_street(pos, Vector3.RIGHT), world.town.faces_street(pos, Vector3.FORWARD)]
		equivalent = equivalent and full == indexed[i]
	world.town.road_index = index
	check(equivalent, "Indice spaziale equivalente alla ricerca completa per arredi e facciate")
	check(world.get_node("MunicipioVolpiano").position.distance_to(world.geo(45.201835, 7.775600)) < 0.01, "Municipio conserva coordinate geografiche")
	check(world.get_node("ChiesaSantiPietroPaolo").position.distance_to(world.geo(45.201633, 7.775481)) < 0.01, "Chiesa conserva coordinate geografiche")
	check(world.get_node("PlessoViaTrieste").position.distance_to(world.geo(45.1993144, 7.781281)) < 0.01, "Plesso sul punto mappa della scuola, senza attivare accesso carrabile")
	var school: RefCounted = world.town.school_model
	var school_node: Node3D = world.get_node("PlessoViaTrieste")
	check(school_node.has_node("CopertureLamiera") and school_node.has_node("InsegnaVerde") and school_node.get_node("Benvenuti").text == "BENVENUTI", "Scuola dalle foto: copertura dedicata e insegna sull'ingresso")
	var roof: MeshInstance3D = school_node.get_node("CopertureLamiera")
	var roof_arrays: Array = roof.mesh.surface_get_arrays(0)
	var roof_vertices: PackedVector3Array = roof_arrays[Mesh.ARRAY_VERTEX]
	var roof_normals: PackedVector3Array = roof_arrays[Mesh.ARRAY_NORMAL]
	var low := INF
	var high := -INF
	var sound := roof.global_transform.is_equal_approx(Transform3D.IDENTITY)
	for i in roof_vertices.size():
		low = minf(low, roof_vertices[i].y)
		high = maxf(high, roof_vertices[i].y)
		sound = sound and roof_vertices[i].is_finite() and roof_normals[i].y > 0.0
	check(sound and high - low > 0.5, "Falde non piatte, normali verso l'alto e vertici nelle coordinate del mondo")
	check(school_node.get_node("Benvenuti").global_position.distance_to(school.at(0, 3.35, 4.04)) < 0.02, "L'insegna segue l'ingresso invece di fluttuare sopra l'edificio")
	check(not world.town.clear_position(school.at(0, 0, 10), 0.1), "Piazzale riservato: esclusi siepi e arredi automatici davanti all'ingresso")
	var clear_forecourt := true
	var frontage := PackedVector2Array()
	var entrance: Vector3 = school.at(0, 0, 10)
	for candidate: PackedVector2Array in world.town.reserved_frontages:
		if Geometry2D.is_point_in_polygon(Vector2(entrance.x, entrance.z), candidate):
			frontage = candidate
	var tuft_nodes: Array[MultiMeshInstance3D] = []
	for child in world.get_node("ArrediCittadini").get_children():
		if child is MultiMeshInstance3D and (child.name.begins_with("Town_tuft_") or child.name.begins_with("Town_cone_foliage")):
			tuft_nodes.append(child)
	check(not tuft_nodes.is_empty(), "Ciuffi d'erba presenti in blocchi spaziali")
	for tufts_node in tuft_nodes:
		var tufts: MultiMesh = tufts_node.multimesh
		for i in tufts.instance_count:
			var p := tufts.get_instance_transform(i).origin
			clear_forecourt = clear_forecourt and not Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), frontage)
	check(clear_forecourt, "Nessun ciuffo d'erba attraversa il piazzale asfaltato")
	await physics_frame
	check(world.town.parked_colliders.is_empty(), "Nessun collider di auto parcheggiate")
	if DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute("res://build/verifica")
		await create_timer(1.0).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/verifica/fase3-guida.png")
		main.hud.hide()
		main.vehicle.enabled = false
		var camera := Camera3D.new()
		main.add_child(camera)
		camera.current = true
		camera.far = 1500
		for shot in [
			["panorama", Vector3(100, 65, -200), Vector3(280, 0, -300)],
			["chiesa", Vector3(174, 9, -402), Vector3(195, 7, -402)],
			["municipio", Vector3(205, 10, -402), Vector3(204, 4, -430)],
			["scuola", Vector3(605, 25, -145), Vector3(680, 0, -135)]]:
			camera.position = shot[1]
			camera.look_at(shot[2])
			await create_timer(0.4).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://build/verifica/fase3-%s.png" % shot[0])
	main.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(100)
	print("ESITO CITTA: %d errori" % failures)
	quit(0 if failures == 0 else 1)
