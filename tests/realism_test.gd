extends SceneTree
## Verifica strutturale della revisione del realismo grafico (si esegue anche in headless):
## shader caricabili, usura stradale sopra l'asfalto e senza collisioni, segnaletica consumata,
## ciuffi d'erba in blocchi con distanza di visibilità, tronchi con corteccia e antenne sui tetti.
## L'aspetto si controlla con `tests/realism_capture.gd`, che richiede il renderer reale.
const Batch = preload("res://scripts/environment/town_batch.gd")
const RoadSurface = preload("res://scripts/environment/road_surface.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if condition:
		print("OK: " + message)
	else:
		failures += 1
		push_error(message)

func wear_vertices(world: Node3D, seed_value: int) -> PackedVector3Array:
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	world.road_wear(builder, Vector3(0, 0, 0), Vector3(40, 0, 0), 6.4, false, false, seed_value, false)
	var arrays := builder.commit_to_arrays()
	return arrays[Mesh.ARRAY_VERTEX]

func surface_area(builder: SurfaceTool) -> float:
	var vertices: PackedVector3Array = builder.commit_to_arrays()[Mesh.ARRAY_VERTEX]
	var area := 0.0
	for i in range(0, vertices.size(), 3):
		area += (vertices[i + 1] - vertices[i]).cross(vertices[i + 2] - vertices[i]).length() * 0.5
	return area

func run() -> void:
	var shader_count := 0
	for file in DirAccess.get_files_at("res://assets/shaders"):
		if file.ends_with(".gdshader") or file.ends_with(".gdshaderinc"):
			var shader: Resource = load("res://assets/shaders/" + file)
			check(shader != null, "Shader caricato: " + file)
			shader_count += 1
	check(shader_count >= 30, "Shader originali presenti (%d)" % shader_count)
	var surfaces := RoadSurface.new()
	var main_road := SurfaceTool.new()
	var side_road := SurfaceTool.new()
	var pavement := SurfaceTool.new()
	for builder in [main_road, side_road, pavement]:
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	surfaces.ribbon(main_road, Vector3(-6, 0, 0), Vector3(6, 0, 0), 2.0, 0.0, 0)
	surfaces.ribbon(side_road, Vector3(0, 0, -6), Vector3(0, 0, 6), 2.0, 0.0, 1)
	surfaces.disc(side_road, Vector3.ZERO, 2.0, 0.0, 2)
	surfaces.add(pavement, PackedVector2Array([Vector2(-7, -7), Vector2(7, -7), Vector2(7, 7), Vector2(-7, 7)]), 0.0, 3)
	surfaces.flush()
	check(is_equal_approx(surface_area(main_road), 48.0) and is_equal_approx(surface_area(side_road), 32.0)
		and is_equal_approx(surface_area(pavement), 116.0), "Incrocio, calotta e pavimentazione coprono il suolo una volta sola")

	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	main.use_volpiano = true
	root.add_child(main)
	main.start()
	await physics_frame
	var world: Node3D = main.get_node("VolpianoOSM")

	# Usura dell'asfalto: solo grafica, appena sopra la strada, con i dati per lo shader.
	check(world.has_node("UsuraStrada"), "Usura stradale presente")
	var wear: MeshInstance3D = world.get_node("UsuraStrada")
	var arrays := wear.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var uv2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	check(vertices.size() > 600 and vertices.size() % 6 == 0, "Quad di usura generati (%d vertici)" % vertices.size())
	check(uv.size() == vertices.size() and uv2.size() == vertices.size() and colors.size() == vertices.size(), "Coordinate locali, semi-lati e tipo presenti su ogni vertice")
	var lowest := INF
	var highest := -INF
	for vertex in vertices:
		lowest = minf(lowest, vertex.y)
		highest = maxf(highest, vertex.y)
	check(is_equal_approx(lowest, highest) and lowest > world.ROAD_Y + 0.003 and lowest < world.PAINT_Y, "Usura a quota costante, sopra l'asfalto e sotto la segnaletica")
	var kinds := {}
	for color in colors:
		kinds[int(round(color.r * 4.0))] = true
	check(kinds.has(0) and kinds.has(1), "Presenti sia le tracce delle ruote sia i rappezzi")
	check(wear.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "L'usura non proietta ombre")
	check(wear.find_children("*", "CollisionObject3D", true, false).is_empty(), "L'usura non ha collisioni")
	check(wear_vertices(world, 4711) == wear_vertices(world, 4711) and wear_vertices(world, 4711) != wear_vertices(world, 4712), "Usura deterministica: stesso seme, stessa città")
	var narrow := SurfaceTool.new()
	narrow.begin(Mesh.PRIMITIVE_TRIANGLES)
	world.road_wear(narrow, Vector3.ZERO, Vector3(40, 0, 0), 2.6, false, false, 1, false)
	var narrow_arrays := narrow.commit_to_arrays()
	var narrow_vertices: Variant = narrow_arrays[Mesh.ARRAY_VERTEX] if narrow_arrays.size() > Mesh.ARRAY_VERTEX else null
	check(narrow_vertices == null or (narrow_vertices as PackedVector3Array).is_empty(), "Nessuna usura sui vicoli stretti")

	# Materiali: asfalti con lo stesso tono (niente cerchio di raccordo ai nodi) e segnaletica consumata.
	var asphalt := world.get_node("Asfalto").material_override as ShaderMaterial
	var trento := world.get_node("AsfaltoViaTrento").material_override as ShaderMaterial
	check(asphalt.get_shader_parameter("base_color") == trento.get_shader_parameter("base_color"), "Asfalto comune e di Via Trento con la stessa tinta")
	var paint := world.get_node("Segnaletica").material_override as ShaderMaterial
	check(paint != null and paint.shader.resource_path.ends_with("road_paint.gdshader"), "Segnaletica orizzontale con vernice consumata")

	# Ciuffi d'erba: forma dedicata, suddivisi in blocchi che spariscono con la distanza.
	var tuft_nodes: Array[MultiMeshInstance3D] = []
	var tuft_instances := 0
	for child in world.get_node("ArrediCittadini").get_children():
		if child is MultiMeshInstance3D and child.name.begins_with("Town_tuft_foliage"):
			tuft_nodes.append(child)
			tuft_instances += child.multimesh.instance_count
	check(tuft_nodes.size() >= 2 and tuft_instances > 2000, "Ciuffi d'erba in blocchi (%d blocchi, %d istanze)" % [tuft_nodes.size(), tuft_instances])
	var all_limited := true
	for node in tuft_nodes:
		all_limited = all_limited and node.visibility_range_end > 50.0 and node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	check(all_limited, "Ogni blocco di ciuffi ha distanza di visibilità e nessuna ombra")
	# Le forme grandi sono divise in blocchi spaziali (`_c<x>_<z>`): si contano le forme, non i blocchi.
	var shapes := {}
	for child in world.get_node("ArrediCittadini").get_children():
		if not child.name.begins_with("Town_tuft_foliage"):
			shapes[Batch.group_name(child.name)] = true
	check(shapes.size() < 80, "Forme raggruppate ancora contenute (%d, esclusi i blocchi di ciuffi)" % shapes.size())
	var chunked := 0
	for child in world.get_node("ArrediCittadini").get_children():
		if child.name.begins_with("Town_blob_foliage") or child.name.begins_with("Town_box_plain"):
			chunked += 1
	check(chunked >= 2, "Le forme più numerose sono divise in blocchi spaziali (%d blocchi di chiome e pareti)" % chunked)

	# Alberi e tetti.
	var trunks: MultiMeshInstance3D
	var crown_node: MultiMeshInstance3D
	for child in world.get_node("ArrediCittadini").get_children():
		if child is not MultiMeshInstance3D:
			continue
		if child.name.begins_with("Town_trunk_bark"):
			trunks = child
		if child.name.begins_with("Town_blob_foliage"):
			crown_node = child
	var bark := trunks.material_override as ShaderMaterial
	check(bark != null and bark.shader.resource_path.ends_with("bark.gdshader"), "Tronchi con corteccia")
	check(int(world.town.stats.get("antennas", 0)) > 0, "Antenne e parabole sui tetti vicino al percorso (%d)" % int(world.town.stats.get("antennas", 0)))
	var foliage := crown_node.material_override as ShaderMaterial
	check(foliage != null and foliage.shader.resource_path.ends_with("foliage.gdshader"), "Chiome con ammassi di foglie")
	var crown_uv: PackedVector2Array = crown_node.multimesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	check(crown_uv.has(Vector2(1.0, 0.0)) and not crown_uv.has(Vector2.ZERO)
		and foliage.get_shader_parameter("branch_texture") is Texture2D, "Chiome delle latifoglie composte da rametti con texture fotografica")

	main.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(100)
	print("ESITO REALISMO: %d errori" % failures)
	quit(0 if failures == 0 else 1)
