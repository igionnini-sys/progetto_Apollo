extends SceneTree
## Catture per la revisione del realismo: --tag=NOME le salva in build/verifica/realismo/.
## --graphics=0…3 sceglie il livello grafico (Bassa, Media, Alta, Ultra); senza, resta quello predefinito.
## --no-photos spegne le texture fotografiche: con Alta riproduce la grafica precedente, per i confronti.

var TAG := "base"
var GRAPHICS := -1
var NO_PHOTOS := false

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tag="):
			TAG = a.substr(6)
		elif a.begins_with("--graphics="):
			GRAPHICS = int(a.substr(11))
		elif a == "--no-photos":
			NO_PHOTOS = true
	call_deferred("run")

func shot(filename: String) -> void:
	await create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png("res://build/verifica/realismo/" + TAG + "-" + filename + ".png")
	assert(result == OK, "Cattura grafica non salvata")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Le catture richiedono il renderer reale.")
		quit(1)
		return
	root.size = Vector2i(1600, 900)
	DirAccess.make_dir_recursive_absolute("res://build/verifica/realismo")
	var suffix := "fwd"
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		suffix = "gl"
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	main.use_volpiano = true
	root.add_child(main)
	if GRAPHICS >= 0:
		main.save_store.settings.graphics = GRAPHICS
		main.apply_settings()
	if NO_PHOTOS:
		var materials: Script = load("res://scripts/utilities/materials.gd")
		for material: Variant in materials.cache.values():
			if material is ShaderMaterial:
				(material as ShaderMaterial).set_shader_parameter("photo_enabled", false)
	main.start()
	main.vehicle.enabled = false
	var counts := {}
	var triangles := 0
	for node in main.world.get_node("ArrediCittadini").get_children():
		if node is MultiMeshInstance3D:
			var kind: String = node.name.get_slice("_", 1)
			counts[kind] = int(counts.get(kind, 0)) + node.multimesh.instance_count
			triangles += node.multimesh.instance_count * (node.multimesh.mesh.get_faces().size() / 3)
	print("Istanze per forma: ", counts, " triangoli totali ~", triangles)
	await shot("guida-" + suffix)
	main.hud.hide()
	var camera := Camera3D.new()
	main.add_child(camera)
	camera.current = true
	camera.fov = 62.0
	camera.far = 1600.0
	# Stessa strada e stesso Apollo: vista bassa per valutare materiali e facciate.
	camera.position = main.vehicle.position + Basis(Vector3.UP, main.vehicle.rotation.y) * Vector3(-3.2, 2.8, -8.0)
	camera.look_at(main.vehicle.position + Vector3.UP * 2.6)
	await shot("strada-" + suffix)
	camera.position = main.vehicle.position + Basis(Vector3.UP, main.vehicle.rotation.y) * Vector3(-4.2, 2.65, -7.5)
	camera.look_at(main.vehicle.position + Vector3.UP * 1.5)
	camera.fov = 48.0
	camera.h_offset = -0.5
	await shot("apollo-dettagli-" + suffix)
	main.vehicle.lights_on = true
	await shot("apollo-fari-" + suffix)
	main.vehicle.lights_on = false
	# Dettaglio di un ingresso vicino alla partenza, dal lato esterno della facciata.
	var portals: Array[Transform3D] = main.world.town.entrances
	if not portals.is_empty():
		var nearest := INF
		var frame := Transform3D.IDENTITY
		for candidate: Transform3D in portals:
			var distance := candidate.origin.distance_squared_to(main.vehicle.global_position)
			if distance < nearest:
				nearest = distance
				frame = candidate
		var outward := frame.basis.z.normalized()
		var ray := PhysicsRayQueryParameters3D.create(frame.origin, frame.origin + outward * 0.6)
		if not main.world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			outward = -outward
		camera.position = frame.origin + outward * 5.0 + frame.basis.x.normalized() * 2.0 + Vector3.UP
		camera.look_at(frame.origin + Vector3.UP * 0.9)
		camera.fov = 58.0
		camera.h_offset = 0.0
		await shot("facciate-" + suffix)
	# Asfalto da vicino, come lo vede chi guida: tracce, crepe, rappezzi.
	var basis := Basis(Vector3.UP, main.vehicle.rotation.y)
	camera.fov = 55.0
	camera.position = main.vehicle.position + basis * Vector3(-1.2, 1.5, -6.0)
	camera.look_at(main.vehicle.position + basis * Vector3(-2.0, 0.0, 6.0))
	await shot("asfalto-" + suffix)
	# Prato e ciuffi d'erba: un ciuffo a una ventina di metri, osservato dalla parte di Apollo.
	camera.fov = 60.0
	var tufts: Array[Vector3] = []
	for node in main.world.get_node("ArrediCittadini").get_children():
		if node.name.begins_with("Town_tuft_foliage"):
			for i in node.multimesh.instance_count:
				var origin: Vector3 = node.multimesh.get_instance_transform(i).origin
				if origin.distance_to(main.vehicle.position) > 12.0:
					tufts.append(origin)
	tufts.sort_custom(func(x: Vector3, y: Vector3) -> bool: return x.distance_squared_to(main.vehicle.position) < y.distance_squared_to(main.vehicle.position))
	var lawn: Vector3 = tufts[mini(25, tufts.size() - 1)]
	var toward: Vector3 = (main.vehicle.position - lawn).normalized()
	camera.position = Vector3(lawn.x + toward.x * 2.2, 0.8, lawn.z + toward.z * 2.2)
	camera.look_at(lawn + Vector3(0, 0.1, 0))
	await shot("erba-" + suffix)
	# Chioma ampia vicina ad Apollo, vista dal lato della strada.
	var big_crowns: Array[Vector3] = []
	for crowns in main.world.get_node("ArrediCittadini").get_children():
		if not (crowns is MultiMeshInstance3D and crowns.name.begins_with("Town_blob_foliage")):
			continue
		for i in crowns.multimesh.instance_count:
			var t: Transform3D = crowns.multimesh.get_instance_transform(i)
			if t.basis.get_scale().x >= 3.0 and t.origin.distance_to(main.vehicle.position) > 12.0:
				big_crowns.append(t.origin)
	big_crowns.sort_custom(func(x: Vector3, y: Vector3) -> bool: return x.distance_squared_to(main.vehicle.position) < y.distance_squared_to(main.vehicle.position))
	var tree_pos: Vector3 = big_crowns[mini(2, big_crowns.size() - 1)]
	var away: Vector3 = main.vehicle.position - tree_pos
	away.y = 0.0
	away = away.normalized()
	camera.position = Vector3(tree_pos.x + away.x * 9.0, 1.7, tree_pos.z + away.z * 9.0)
	camera.look_at(Vector3(tree_pos.x, tree_pos.y - 0.6, tree_pos.z))
	await shot("albero-" + suffix)
	# Tetti da media quota: antenne, parabole, comignoli.
	camera.fov = 55.0
	camera.position = main.vehicle.position + basis * Vector3(-14.0, 17.0, 6.0)
	camera.look_at(main.vehicle.position + basis * Vector3(-4.0, 6.0, 40.0))
	await shot("tetti-" + suffix)
	camera.fov = 62.0
	camera.h_offset = 0.0
	camera.position = Vector3(100, 65, -200)
	camera.look_at(Vector3(280, 0, -300))
	await shot("panorama-" + suffix)
	# Intera Via Trento, comprese le porzioni che prima venivano eliminate dal diorama.
	var north := INF
	var south := -INF
	for road: Dictionary in main.world.data.roads:
		if road.name != "Via Trento":
			continue
		for xy: Array in road.points:
			north = minf(north, float(xy[1]))
			south = maxf(south, float(xy[1]))
	camera.far = 3000.0
	camera.position = Vector3(-400, 900, (north + south) * 0.5 + 450)
	camera.look_at(Vector3(135, 0, (north + south) * 0.5))
	# La vista tecnica dall'alto deve mostrare i limiti, senza foschia a 1 km di quota.
	main.environment.fog_enabled = false
	await shot("via-trento-intera-" + suffix)
	main.environment.fog_enabled = true
	for z in [380.0, 850.0]:
		var nearest := INF
		var street_point := Vector3.ZERO
		for road: Dictionary in main.world.data.roads:
			if road.name != "Via Trento":
				continue
			for i in range(road.points.size() - 1):
				var a := Vector2(road.points[i][0], road.points[i][1])
				var b := Vector2(road.points[i + 1][0], road.points[i + 1][1])
				var p := Geometry2D.get_closest_point_to_segment(Vector2(140, z), a, b)
				if p.distance_squared_to(Vector2(140, z)) < nearest:
					nearest = p.distance_squared_to(Vector2(140, z))
					street_point = Vector3(p.x, 0, p.y)
		camera.position = street_point + Vector3(0, 2.4, 8)
		camera.look_at(street_point + Vector3(0, 1.8, -35))
		await shot("via-trento-%d-" % int(z) + suffix)
		camera.position = street_point + Vector3(0.6, 1.15, 5.0)
		camera.look_at(street_point + Vector3(0.0, 0.0, -9.0))
		await shot("asfalto-%d-" % int(z) + suffix)
	main.queue_free()
	await process_frame
	await process_frame
	print("Catture stile salvate: ", suffix)
	quit()
