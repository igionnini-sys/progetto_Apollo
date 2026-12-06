extends SceneTree
## Profilo grafico mobile: scala di rendering, ombre e glow, blocchi spaziali della città e fusione delle mesh
## dei veicoli. Le parti sui veicoli leggono i dati delle mesh e richiedono il renderer reale (non --headless).
const Quality = preload("res://scripts/utilities/quality.gd")
const Atmosphere = preload("res://scripts/environment/atmosphere.gd")
const Batch = preload("res://scripts/environment/town_batch.gd")
const MeshMerge = preload("res://scripts/utilities/mesh_merge.gd")
var failures := 0

func check(condition: bool, message: String) -> void:
	if condition:
		print("OK: ", message)
	else:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func triangles(root: Node) -> int:
	var total := 0
	for item in root.find_children("*", "MeshInstance3D", true, false):
		var arrays: Array = (item as MeshInstance3D).mesh.surface_get_arrays(0)
		var indices: Variant = arrays[Mesh.ARRAY_INDEX]
		total += ((indices as PackedInt32Array).size() if indices != null and (indices as PackedInt32Array).size() > 0 else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return total

func lod_meshes(root: Node) -> int:
	var count := 0
	for item in root.find_children("Fuso_*", "MeshInstance3D", true, false):
		var surface: Dictionary = RenderingServer.mesh_get_surface((item as MeshInstance3D).mesh.get_rid(), 0)
		if not (surface.get("lods", []) as Array).is_empty():
			count += 1
	return count

func mesh_count(root: Node) -> int:
	return root.find_children("*", "MeshInstance3D", true, false).size()

func run() -> void:
	# Scala di rendering: solo sul mobile, mai sopra l'originale né sotto la metà.
	Quality.forced = false
	check(Quality.render_scale(Vector2i(2772, 1280)) == 1.0, "Sul desktop il rendering resta a piena risoluzione")
	Quality.forced = true
	check(is_equal_approx(Quality.render_scale(Vector2i(2772, 1280)), 900.0 / 1280.0), "Schermo 1.5K: lato corto portato a 900 px")
	check(Quality.render_scale(Vector2i(1280, 720)) == 1.0, "Schermo già piccolo: nessuna riduzione")
	check(Quality.render_scale(Vector2i(6000, 4000)) == 0.5, "Riduzione limitata alla metà")

	# Antialiasing: MSAA 2× sul mobile, sia dal progetto (Android) sia dall'applicazione del profilo.
	var max_fps := Engine.max_fps
	var screen := SubViewport.new()
	root.add_child(screen)
	Quality.apply(screen)
	check(screen.msaa_3d == Viewport.MSAA_2X and ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d.mobile") == Viewport.MSAA_2X, "Mobile: MSAA 2× sul viewport e nelle impostazioni del progetto per Android")
	screen.queue_free()
	Engine.max_fps = max_fps

	# Ombre e glow: un solo profilo leggero sul mobile, invariato sul desktop.
	var holder := Node3D.new()
	root.add_child(holder)
	var created := Atmosphere.create(holder, true)
	var env: Environment = created.environment
	var sun: DirectionalLight3D = created.sun
	Atmosphere.apply_quality(env, sun, 3, true)
	check(sun.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL and sun.directional_shadow_max_distance == Atmosphere.MOBILE_SHADOW_DISTANCE, "Mobile: una sola cascata d'ombra vicina")
	check(not env.glow_enabled and sun.light_angular_distance == 0.0 and not sun.directional_shadow_blend_splits, "Mobile: niente glow né ombre morbide, anche con il livello Ultra salvato")
	Quality.forced = false
	Atmosphere.apply_quality(env, sun, 2, true)
	check(sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS and sun.directional_shadow_max_distance == Atmosphere.SHADOW_DISTANCE, "Desktop, Alta: quattro cascate come la vecchia grafica avanzata")
	check(env.glow_enabled and sun.directional_shadow_blend_splits, "Desktop: glow e fusione delle cascate come prima")
	Atmosphere.apply_quality(env, sun, 1, true)
	check(sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "Desktop, Media: due cascate")
	holder.queue_free()

	# Guida libera: tramonto sul computer, le 11 del mattino sul mobile (ombre corte, niente bordo che le fa comparire).
	for mobile: bool in [true, false]:
		Quality.forced = mobile
		var sky_holder := Node3D.new()
		root.add_child(sky_holder)
		var light := Atmosphere.create(sky_holder, true)
		Atmosphere.apply_free_roam(light.environment, light.sun)
		var sky: ShaderMaterial = (light.environment as Environment).sky.sky_material
		var toward: Vector3 = (light.sun as DirectionalLight3D).basis.z
		var elevation := rad_to_deg(asin(toward.y))
		# Azimut da nord in senso orario: est = +X, nord = -Z.
		var azimuth := fposmod(rad_to_deg(atan2(toward.x, -toward.z)), 360.0)
		if mobile:
			check(not sky.get_shader_parameter("sunset") and absf(elevation - 55.0) < 0.5 and absf(azimuth - 145.0) < 0.5, "Mobile, Guida libera: cielo del giorno, sole alle 11 a sud-sud-est (%.0f° di altezza, azimut %.0f°)" % [elevation, azimuth])
		else:
			check(sky.get_shader_parameter("sunset") and elevation < 10.0 and toward.x < -0.9, "Desktop, Guida libera: tramonto con sole basso a ovest")
		sky_holder.queue_free()
	Quality.forced = false

	# Blocchi spaziali: gruppi grandi divisi per zona, istanze conservate, gruppi piccoli interi.
	# Profilo mobile: le ombre vengono da copie solo ombra a blocchi più piccoli.
	Quality.forced = true
	var batch := Batch.new()
	for i in 600:
		batch.add("box", Vector3(float(i % 30) * 100.0, 0.0, float(i / 30) * 100.0), Vector3.ONE, Color.WHITE)
	for i in 40:
		batch.add("box", Vector3(float(i) * 100.0, 0.0, 0.0), Vector3.ONE, Color.WHITE, 0.0, "metal")
	var parent := Node3D.new()
	root.add_child(parent)
	batch.flush(parent)
	var plain := 0
	var plain_nodes := 0
	var metal_nodes := 0
	var all_named := true
	var shadow_instances := 0
	var shadow_nodes := 0
	var visible_cast := false
	for child in parent.get_children():
		var item := child as MultiMeshInstance3D
		if str(child.name).begins_with(Batch.SHADOW_PREFIX):
			shadow_nodes += 1
			shadow_instances += item.multimesh.instance_count
			visible_cast = visible_cast or item.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			continue
		visible_cast = visible_cast or item.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		all_named = all_named and Batch.group_name(child.name) in ["Town_box_plain", "Town_box_metal"]
		if Batch.group_name(child.name) == "Town_box_plain":
			plain += (child as MultiMeshInstance3D).multimesh.instance_count
			plain_nodes += 1
		else:
			metal_nodes += 1
	check(plain == 600 and plain_nodes > 1, "Gruppo grande diviso in blocchi (%d blocchi, %d istanze)" % [plain_nodes, plain])
	check(metal_nodes == 1 and parent.has_node("Town_box_metal"), "Gruppo piccolo in un solo nodo con il nome di sempre")
	check(all_named, "Nome della forma ricavabile dal nome del blocco")
	check(shadow_instances == 640 and shadow_nodes > plain_nodes + metal_nodes and not visible_cast, "Ombre da copie solo ombra a blocchi da %d m (%d nodi, %d istanze); i blocchi visibili non proiettano" % [Batch.SHADOW_CHUNK, shadow_nodes, shadow_instances])
	var small := Batch.new()
	for i in 20:
		small.add("box", Vector3(float(i) * 0.5, 0.0, 0.0), Vector3.ONE, Color.WHITE)
	var gift := Node3D.new()
	root.add_child(gift)
	small.flush(gift)
	check(gift.get_child_count() == 1 and (gift.get_child(0) as GeometryInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "Gruppo raccolto in un blocco: nessuna copia d'ombra")
	gift.queue_free()
	Quality.forced = false
	var desktop := Batch.new()
	for i in 600:
		desktop.add("box", Vector3(float(i % 30) * 100.0, 0.0, float(i / 30) * 100.0), Vector3.ONE, Color.WHITE)
	var desktop_parent := Node3D.new()
	root.add_child(desktop_parent)
	desktop.flush(desktop_parent)
	check(desktop_parent.get_children().all(func(child: Node) -> bool: return not str(child.name).begins_with(Batch.SHADOW_PREFIX) and (child as GeometryInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON), "Desktop: nessuna copia d'ombra, i blocchi proiettano come prima")
	desktop_parent.queue_free()
	check(Batch.group_name("Town_cylinder_metal") == "Town_cylinder_metal" and Batch.group_name("Town_cone_foliage") == "Town_cone_foliage" and Batch.group_name("Town_tuft_foliage_3_4") == "Town_tuft_foliage_3_4", "Nomi senza blocco lasciati invariati")
	check(Batch.group_name("Town_box_plain_c3_-2") == "Town_box_plain", "Indice del blocco (anche negativo) tolto dal nome")
	parent.queue_free()

	# Città: cordoli in blocchi, nessuna mesh unica per tutta la mappa.
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	main.use_volpiano = true
	root.add_child(main)
	main.start()
	var kerb_nodes := 0
	var single_kerb: bool = main.world.has_node("BordurePietra")
	for child in main.world.get_children():
		if child.name.begins_with("BordurePietra_"):
			kerb_nodes += 1
	check(kerb_nodes >= 2 and not single_kerb, "Cordoli divisi in blocchi spaziali (%d blocchi)" % kerb_nodes)
	main.queue_free()
	await process_frame
	await process_frame

	if DisplayServer.get_name() == "headless":
		print("Fusione delle mesh dei veicoli saltata: richiede il renderer reale.")
	else:
		for model: Array in [["Apollo", "res://scripts/vehicles/apollo_visual.gd"], ["Gino", "res://scripts/vehicles/gino_fiorino.gd"]]:
			var vehicle := Node3D.new()
			vehicle.set_script(load(model[1]))
			root.add_child(vehicle)
			var before_meshes := mesh_count(vehicle)
			var before_triangles := triangles(vehicle)
			var wheel_count: int = vehicle.wheels.size()
			vehicle.merge_for_mobile()
			await process_frame
			var after_meshes := mesh_count(vehicle)
			check(before_triangles > 100000 and triangles(vehicle) == before_triangles, "%s: nessun triangolo perso dalla fusione (%d)" % [model[0], before_triangles])
			check(after_meshes < before_meshes * 0.4, "%s: parti ridotte da %d a %d" % [model[0], before_meshes, after_meshes])
			# I LOD arrivano da un thread: si attendono (al massimo 20 s) e non devono cambiare la mesh piena.
			var waited := 0
			while lod_meshes(vehicle) == 0 and waited < 1200:
				await process_frame
				waited += 1
			for i in 60:
				await process_frame
			check(lod_meshes(vehicle) >= 3 and triangles(vehicle) == before_triangles, "%s: LOD automatici su %d mesh fuse, mesh piena invariata" % [model[0], lod_meshes(vehicle)])
			var wheels_ok: bool = vehicle.wheels.size() == wheel_count
			for wheel: Node3D in vehicle.wheels:
				wheels_ok = wheels_ok and mesh_count(wheel) > 0 and is_instance_valid(wheel)
			check(wheels_ok, "%s: ruote ancora presenti, con le proprie parti" % model[0])
			vehicle.queue_free()
			await process_frame
		# Parti separate: un vetro (trasparente) o una parte specchiata non deve essere fusa.
		var probe := Node3D.new()
		root.add_child(probe)
		var glass := MeshInstance3D.new()
		glass.mesh = BoxMesh.new()
		var glass_material := StandardMaterial3D.new()
		glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.material_override = glass_material
		probe.add_child(glass)
		var mirrored := MeshInstance3D.new()
		mirrored.mesh = BoxMesh.new()
		mirrored.material_override = StandardMaterial3D.new()
		mirrored.scale = Vector3(-1, 1, 1)
		probe.add_child(mirrored)
		check(MeshMerge.merge_static(probe) == 0 and mesh_count(probe) == 2, "Vetri trasparenti e parti specchiate restano separati")
		probe.queue_free()
	Quality.forced = false
	print("ESITO PROFILO MOBILE: %d errori" % failures)
	quit(0 if failures == 0 else 1)
