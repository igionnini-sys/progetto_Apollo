extends SceneTree
## Costruzione del Fiorino di Gino dopo la revisione grafica (si esegue anche in headless):
## vernice con shader, ruote dettagliate, passaruota, abitacolo visibile dai vetri e conducente.
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if condition:
		print("OK: " + message)
	else:
		failures += 1
		push_error(message)

func meshes_named(root_node: Node, prefix: String) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for item in root_node.find_children("*", "MeshInstance3D", true, false):
		if str(item.name).begins_with(prefix):
			result.append(item)
	return result

func run() -> void:
	var gino := Node3D.new()
	gino.set_script(load("res://scripts/vehicles/gino_fiorino.gd"))
	root.add_child(gino)
	await process_frame

	var body := meshes_named(gino, "Carrozzeria")
	check(body.size() == 1 and body[0].material_override is ShaderMaterial and (body[0].material_override as ShaderMaterial).shader.resource_path.ends_with("fiorino_paint.gdshader"), "Carrozzeria con la vernice dedicata (shader)")
	var flap := meshes_named(gino, "SportelloCarburante")
	check(flap.size() == 1 and flap[0].material_override == gino.paint_flat and gino.paint_flat.get_shader_parameter("use_vertex_color") == false, "Sportello carburante in rosso (prima risultava bianco)")

	# Ruote: pneumatico con battistrada come Apollo, cerchio con fori, dadi, freno.
	check(gino.wheels.size() == 4 and meshes_named(gino, "Pneumatico").size() == 4, "Quattro ruote con pneumatico")
	var tyre_shader := (meshes_named(gino, "Pneumatico")[0].material_override as ShaderMaterial).shader.resource_path
	check(tyre_shader.ends_with("vehicle_rubber.gdshader"), "Pneumatici con lo shader del battistrada di Apollo")
	check(meshes_named(gino, "ForoCerchio").size() == 20 and meshes_named(gino, "Dado").size() == 20 and meshes_named(gino, "DiscoFreno").size() == 4, "Cerchi con cinque fori e cinque dadi, dischi dei freni")
	check(meshes_named(gino, "FeritoiaCerchio").is_empty(), "Niente più barrette nere sul cerchio")
	check(meshes_named(gino, "Pozzetto").size() == 4 and meshes_named(gino, "BordoPassaruota").size() == 4, "Quattro passaruota con fodera e bordo svasato")
	# Il passaruota posteriore sta sulla fiancata della cassa (più larga), non dietro di essa.
	var rear_well := meshes_named(gino, "Pozzetto").filter(func(item: MeshInstance3D) -> bool: return item.mesh.get_aabb().position.z + item.mesh.get_aabb().size.z * 0.5 > 0.5)
	var rear_x := 0.0
	for item: MeshInstance3D in rear_well:
		rear_x = maxf(rear_x, maxf(absf(item.mesh.get_aabb().position.x), absf(item.mesh.get_aabb().end.x)))
	check(rear_well.size() == 2 and rear_x > 0.775, "Passaruota posteriori appoggiati alla cassa (x %.3f)" % rear_x)

	# Abitacolo: tetto sottile al posto del blocco pieno, vetri trasparenti, conducente al volante.
	check(meshes_named(gino, "Abitacolo").is_empty() and meshes_named(gino, "TettoCabina").size() == 1, "Cabina vuota: tetto sottile al posto del blocco pieno")
	check(gino.window.albedo_color.a < 0.6 and gino.window_cargo.albedo_color.a > 0.9, "Vetri della cabina trasparenti, vetri della cassa fumé")
	var driver := gino.get_node_or_null("Gino_alla_guida")
	check(driver != null and is_equal_approx(driver.position.x, -0.35) and driver.scale.is_equal_approx(Vector3.ONE), "Conducente seduto al posto di guida (a sinistra), in scala reale")
	check(driver != null and meshes_named(driver, "Riccio").size() >= 12 and meshes_named(driver, "Baffo").size() == 2 and meshes_named(driver, "Occhio").size() == 2 and meshes_named(driver, "Occhiali").is_empty(), "Gino ha capelli ricci e baffi, senza occhiali")
	check(driver != null and meshes_named(driver, "Mano").size() == 2 and meshes_named(driver, "Grembiule").size() == 1 and meshes_named(driver, "Scarpa").size() == 2, "Mani sul volante, grembiule e scarpe")
	# Le mani toccano il volante: distanza dal centro del volante pari al raggio dell'anello.
	var hands := meshes_named(driver, "Mano")
	var on_wheel := hands.size() == 2
	for hand in hands:
		var offset := hand.position - Vector3(0.0, 0.124, -0.47)
		on_wheel = on_wheel and absf(offset.length() - 0.1625) < 0.01
	check(on_wheel, "Le due mani sono sull'anello del volante")
	driver.look(0.4)
	check(absf(driver.head_pivot.rotation.y) > 0.1, "La testa segue lo sterzo")
	gino.animate(5.0, 0.1, -0.3)
	check(driver.head_pivot.rotation.y < 0.0, "Gino guarda a destra quando sterza a destra")
	check(meshes_named(gino, "PavimentoCabina").size() == 1 and meshes_named(gino, "ParetePosteriore").size() == 1, "Pavimento e parete posteriore dell'abitacolo scuri")

	# Il materiale della vernice non cambia i comportamenti già verificati: stop e retromarcia.
	gino.animate(-3.0, 0.1)
	check(gino.reverse_material.emission_energy_multiplier > 1.0, "Retromarcia ancora collegata")

	gino.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(100)
	print("ESITO MODELLO GINO: %d errori" % failures)
	quit(0 if failures == 0 else 1)
