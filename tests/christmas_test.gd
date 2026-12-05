extends SceneTree
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if ok:
		print("OK: ", message)
	else:
		failures += 1
		push_error(message)

func run() -> void:
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	main.selected_christmas = true
	root.add_child(main)
	await process_frame
	check(main.story_state == "christmas_intro" and paused and not main.vehicle.enabled and not main.has_node("BabboNatale"), "La missione si apre senza il modello 3D di Babbo Natale")
	check(main.cutscene.has_slides() and main.cutscene.current_shot == 0, "Introduzione illustrata")
	main.dialogue.advance()
	check(main.cutscene.current_shot == 1 and main.cutscene.has_slides(), "L'atterraggio in giardino segue il dispetto di Grimi")
	while main.dialogue.index < 4:
		main.dialogue.advance()
	check(main.cutscene.current_shot == 2 and main.cutscene.has_slides(), "Il risveglio di Apollo mostra la propria illustrazione")
	while main.dialogue.index < 6:
		main.dialogue.advance()
	check(main.cutscene.current_shot == 3 and main.cutscene.has_slides() and "Fefo" in main.dialogue.current_text, "Ludo invita Fefo nella nuova scena illustrata")
	main.dialogue.advance()
	check(main.cutscene.current_shot == 3 and "panett" in main.dialogue.current_text, "Il pensiero del nonno resta nella stessa scena")
	main.dialogue.advance()
	check(main.cutscene.current_shot == 3 and "pensi sempre a mangiare" in main.dialogue.current_text, "Ludo risponde al nonno")
	main.dialogue.advance()
	check(main.cutscene.current_shot == 4 and main.cutscene.has_slides(), "Tutti partono dopo il dialogo")
	while main.story_state == "christmas_intro":
		main.dialogue.advance()
	check(main.mission.active and main.vehicle.enabled and not paused, "Il dialogo avvia la guida")
	var mission: Node = main.mission
	var winter: Node3D = main.christmas_environment
	check(is_instance_valid(winter) and winter.tree_positions.size() >= 4 and winter.snow_positions.size() >= 10, "Abeti addobbati e spruzzate di neve lungo la strada")
	check(winter.tree_positions.all(func(p: Vector3) -> bool: return main.world.town.clear_position(p, 1.4)) and winter.snow_positions.all(func(p: Vector3) -> bool: return main.world.town.clear_position(p, 0.7)), "Decorazioni fuori da strade e facciate")
	var snow_ground := main.world.get_node("Prato").material_override as ShaderMaterial
	var snow_road := main.world.get_node("Asfalto").material_override as ShaderMaterial
	var snow_roof := main.world.get_node("Tetti").material_override as ShaderMaterial
	check(snow_ground.shader.resource_path.ends_with("winter_surface.gdshader") and snow_road.get_shader_parameter("surface") == 2
		and snow_roof.get_shader_parameter("winter"), "Neve continua su terreno e tetti, con materiale della carreggiata battuta")
	var lamps := winter.get_node("LuciLampioni")
	var first_lens := lamps.sources[0] as Vector3
	lamps.update_lights(first_lens)
	var rim := main.world.get_node("ArrediCittadini/Town_box_street_lamp").material_override as StandardMaterial3D
	check(lamps.sources.size() == main.world.town.street_lamps.size() and rim.emission_enabled
		and lamps.lights[0].visible and lamps.lights[0].light_energy > 0.0
		and lamps.lights[0].global_position.distance_to(first_lens) < 0.06, "Lampioni natalizi con lenti emissive e fasci reali sulle strade vicine")
	check(winter.snowfall.emitting, "Nevicata leggera attiva")
	set_meta("apollo_reduced_motion", true)
	winter._update_snow()
	check(not winter.snowfall.emitting and not winter.snowfall.visible, "Movimenti ridotti ferma e nasconde la nevicata")
	set_meta("apollo_reduced_motion", false)
	winter._update_snow()
	check(winter.snowfall.emitting and winter.snowfall.visible, "Nevicata ripristinata dopo movimenti ridotti")
	var christmas_beam := mission.marker.get_node_or_null("FascioDiLuce") as MeshInstance3D
	var original_beam := main.world.get_node("Arrivo").get_child(2) as MeshInstance3D
	check(is_instance_valid(christmas_beam) and christmas_beam.mesh is CylinderMesh and christmas_beam.scale == original_beam.scale and christmas_beam.material_override == original_beam.material_override and mission.marker.get_child_count() == 2, "La tappa usa il fascio delle prime missioni senza disco giallo")
	check(mission.outbound_count >= 40 and mission.route_arrows.visible and not main.world.get_node("FrecceRotta").visible, "Solo le frecce della missione sono visibili")
	var outbound_arrows: bool = mission.arrow_segments.slice(0, mission.outbound_count).all(func(segment: Node3D) -> bool: return segment.visible)
	var return_arrows: bool = mission.arrow_segments.slice(mission.outbound_count).any(func(segment: Node3D) -> bool: return segment.visible)
	check(outbound_arrows and not return_arrows and mission.festive_lights.get_child_count() > 0, "Frecce su tutta l'andata fin dalla partenza, come nelle altre missioni, e luminarie generate")
	var decorations := main.vehicle.get_node_or_null("AddobbiNataliziApollo") as Node3D
	check(is_instance_valid(decorations) and decorations.get_child_count() == 1 and decorations.has_node("GhirlandaPosteriore"), "Solo la ghirlanda posteriore decora Apollo")
	check(mission.presents_total >= 12 and mission.stardust_total > 3, "Più regali e stelle sono pronti lungo il giro")
	var distance_along_route := 0.0
	var previous: Vector3 = mission.route_start
	var pickup_distances: Array[float] = []
	var return_gifts := 0
	for i in mission.points.size():
		var point: Vector3 = mission.points[i]
		distance_along_route += previous.distance_to(point)
		previous = point
		var pickup: int = mission.pickup_stages.find(i)
		if pickup >= 0:
			pickup_distances.append(distance_along_route)
			if i >= mission.outbound_count and mission.pickups[pickup].get_meta("present"):
				return_gifts += 1
	check(return_gifts >= 6 and pickup_distances.size() == mission.pickups.size(), "Il rientro contiene almeno sei regali e ogni raccolta ha una tappa distinta")
	var longest_gap := 0.0
	for i in range(1, pickup_distances.size()):
		longest_gap = maxf(longest_gap, pickup_distances[i] - pickup_distances[i - 1])
	var final_approach := distance_along_route - pickup_distances[-1]
	check(longest_gap <= 165.0 and final_approach >= 60.0 and final_approach <= 100.0, "Raccolte a intervalli regolari fino all'approccio finale")
	check(mission.pickups[0].position.distance_to(main.world.point(main.world.data.nodes[str(main.world.christmas_route_data.outbound[0])])) >= 50.0, "Il primo pacco si trova dopo la partenza sulla strada pubblica")
	if main.world.home != null:
		var first: Vector3 = mission.pickups[0].position
		check(not Geometry2D.is_point_in_polygon(Vector2(first.x, first.z), main.world.home.world_outline()), "Il primo pacco non è nel cortile o dietro la casa")
		var road_start: Vector3 = main.world.point(main.world.data.nodes[str(main.world.christmas_route_data.outbound[0])])
		var road_next: Vector3 = main.world.point(main.world.data.nodes[str(main.world.christmas_route_data.outbound[1])])
		var from_gate: Vector3 = mission.points[1] - mission.points[0]
		check(from_gate.normalized().dot((road_next - road_start).normalized()) > 0.99, "Dal cancello il percorso imbocca subito Via Trento nel verso del primo pacco")
		check(not str(main.world.christmas_route_data.outbound[0]) in main.world.data.route.slice(0, main.world.christmas_outbound_count + 1), "Il nodo alle spalle del cancello non genera frecce opposte")
	check(mission.pickups[0].visible and not mission.pickups[1].visible and mission.marker.position.is_equal_approx(mission.pickups[0].position * Vector3(1, 0, 1)), "Il fascio e il solo oggetto visibile indicano il prossimo pacco")
	check(mission.arrow_segments[mission.pickup_stages[0] + 1].visible and mission.arrow_segments[mission.outbound_count - 1].visible, "Le frecce proseguono oltre il prossimo pacco fino alla fine dell'andata")
	main.hud._process(0.0)
	check("PACCHI %d" % mission.presents_total in main.hud.status_label.text and "STELLE %d" % mission.stardust_total in main.hud.status_label.text and "pacco" in main.hud.dialogue_label.text, "Conteggio degli oggetti mancanti e prossimo obiettivo leggibili")
	# Anche se l'uscita o un nodo invisibile non sono stati riconosciuti, il
	# pacco visibile si deve prendere passando sopra con Apollo.
	main.vehicle.global_position = mission.pickups[0].global_position
	mission._physics_process(0.1)
	check(mission.presents_collected == 1 and mission.next_pickup_index() == 1 and mission.stage > mission.pickup_stages[0], "Il primo pacco si raccoglie anche con una tappa guida arretrata")
	main.hud._process(0.0)
	check("Evviva" in main.hud.dialogue_label.text, "Ludo festeggia il regalo raccolto durante la guida")
	main.start()
	while main.story_state == "christmas_intro":
		main.dialogue.advance()
	# La soglia della raccolta è più piccola di quella dei nodi guida: non
	# bisogna superare la tappa quando il veicolo è ancora fuori dal raggio.
	var first_stage: int = mission.pickup_stages[0]
	var approach: Vector3 = (mission.points[first_stage] - mission.points[first_stage - 1]).normalized()
	mission.stage = first_stage - 1
	main.vehicle.position = mission.points[first_stage] - approach * 6.75
	mission._physics_process(0.1)
	check(mission.stage <= first_stage and mission.presents_collected == 0, "Un nodo riallineato non permette di saltare il primo pacco")
	main.start()
	while main.story_state == "christmas_intro":
		main.dialogue.advance()
	# Andare direttamente a casa non deve completare la missione.
	main.vehicle.position = mission.points[-1]
	mission._physics_process(2.0)
	check(not mission.finished, "Il ritorno diretto non salta il percorso")
	# Il primo pacco è una tappa obbligatoria: passare lontano non lo raccoglie.
	for i in range(mission.pickup_stages[0]):
		main.vehicle.position = mission.points[i]
		mission._physics_process(0.1)
	var pickup_stage: int = mission.stage
	main.vehicle.position = mission.points[pickup_stage] + Vector3(30, 0, 30)
	mission._physics_process(0.1)
	check(mission.stage == pickup_stage and mission.presents_collected == 0, "Non si può saltare il pacco da raccogliere")
	# Ogni obiettivo viene raccolto lungo i segmenti nell'ordine indicato.
	for i in range(pickup_stage, mission.outbound_count):
		main.vehicle.position = mission.points[i]
		mission._physics_process(0.1)
	var next_pickup: int = mission.next_pickup_index()
	check(next_pickup >= 0 and mission.pickup_stages[next_pickup] >= mission.outbound_count, "Dopo l'andata restano oggetti da trovare sul ritorno")
	var whole_return: bool = mission.arrow_segments.slice(mission.outbound_count).all(func(segment: Node3D) -> bool: return segment.visible)
	check(not mission.arrow_segments[0].visible and whole_return, "Al rientro si vedono le frecce di tutto il ritorno e non più quelle dell'andata")
	check(next_pickup >= 0 and mission.marker.position.is_equal_approx(mission.pickups[next_pickup].position * Vector3(1, 0, 1)), "Il fascio indica ancora un oggetto durante il rientro")
	var home_gate: bool = main.world.home != null
	for i in range(mission.outbound_count, mission.points.size() - (2 if home_gate else 1)):
		main.vehicle.position = mission.points[i]
		mission._physics_process(0.1)
	if home_gate:
		# Curva stretta nel cancello: il punto guida in mezzo alla strada resta a più di 1,3 m.
		var yard: Vector3 = mission.points[-1]
		var street: Vector3 = mission.points[-2]
		var inward := (yard - street) * Vector3(1, 0, 1)
		main.vehicle.position = street + inward.normalized().rotated(Vector3.UP, 0.6) * 2.5
		mission._physics_process(0.1)
		check(mission.stage == mission.points.size() - 2, "Fuori dal cancello il punto in strada resta da raggiungere")
		main.vehicle.position = yard - inward.normalized() * 5.0 + inward.normalized().cross(Vector3.UP) * 1.4
		mission._physics_process(0.1)
		check(mission.stage == mission.points.size() - 1, "Entrando dal cancello con qualunque curva Apollo punta al parcheggio finale")
	check(mission.all_collected(), "Il giro di ritorno completa la raccolta prima del parcheggio")
	check(not main.has_node("BabboNatale"), "Nessun modello 3D di Babbo Natale al ritorno")
	var heard: Array[String] = []
	while not main.dialogue.drive_text.is_empty():
		heard.append(main.dialogue.drive_text)
		main.dialogue._process(4.6)
	var celebrations := heard.filter(func(line: String) -> bool: return "Evviva" in line)
	var panettone := heard.find(main.dialogue.format_line(main.dialogue.lines.christmas_halfway))
	check(celebrations.size() == mission.presents_total and heard.size() == mission.presents_total + 6 and "posso aprirlo" in heard[2] and "non fare il furbo" in heard[3] and panettone > 3 and "solo a mangiare" in heard[panettone + 1], "Ludo festeggia ogni regalo e gli scambi restano in ordine")
	var hungry := heard.find(main.dialogue.format_line(main.dialogue.lines.christmas_hungry))
	check(hungry > panettone and hungry == heard.size() - 5 and "non lamentarti" in heard[hungry + 1], "Nonno e Ludo parlano quando mancano tre regali")
	check(mission.marker.visible and mission.marker.position.is_equal_approx(mission.points[-1] * Vector3(1, 0, 1)), "Il fascio finale indica casa")
	main.hud._process(0.0)
	check("PACCHI 0" in main.hud.status_label.text and "STELLE 0" in main.hud.status_label.text and "vi aspetta a casa" in main.hud.dialogue_label.text, "Il conteggio e l'arrivo sono indicati chiaramente")
	main.vehicle.position = mission.points[-1]
	main.vehicle.speed = 0
	mission._physics_process(1.1)
	check(mission.finished and main.story_state == "christmas_ending" and paused, "Il parcheggio a casa avvia l'epilogo")
	check(not main.has_node("BabboNatale") and "natale" in main.save_store.achievements, "Il premio è salvato senza creare Babbo Natale in 3D")
	check(main.cutscene.has_slides() and main.cutscene.current_shot == 0, "Epilogo illustrato del ritorno a casa")
	main.dialogue.advance()
	check(main.cutscene.current_shot == 1 and main.cutscene.has_slides(), "Il panettone accompagna l'illustrazione finale")
	while main.story_state == "christmas_ending" and main.dialogue.index < 3:
		main.dialogue.advance()
	check(main.cutscene.current_shot == 2 and main.cutscene.has_slides() and "olio motore" in main.dialogue.current_text,
		"Ludo mostra il regalo per Apollo nella scena illustrata in casa")
	main.dialogue.advance()
	check(main.cutscene.current_shot == 2 and "Fefo" in main.dialogue.current_text, "Fefo e il regalo restano nella scena finale")
	while main.story_state == "christmas_ending":
		main.dialogue.advance()
	check(main.story_state == "complete", "Il dialogo porta alla schermata finale")
	var final_text := ""
	for node in main.hud.content.get_children():
		if node is Label:
			final_text += node.text + "\n"
	check("olio motore" in final_text and "Hai ottenuto il traguardo" in final_text, "La schermata finale nomina il regalo e il traguardo appena ottenuto")
	var store = load("res://scripts/utilities/save_store.gd").new()
	store.path = "user://apollo_christmas_test_save.json"
	store.achievements = ["natale"]
	var wrote: bool = store.save()
	store.achievements = []
	store.restore()
	check(wrote and "natale" in store.achievements, "Il premio sopravvive al caricamento del salvataggio")
	for suffix in ["", ".bak", ".tmp", ".corrupt"]:
		if FileAccess.file_exists(store.path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(store.path + suffix))
	main.start()
	check(main.story_state == "christmas_intro" and mission.presents_collected == 0 and mission.stardust_collected == 0, "Ricomincia azzera raccolta e dialogo")
	check(mission.route_arrows.visible and mission.arrow_segments[0].visible and not mission.arrow_segments[-1].visible, "Ricomincia ripristina le frecce dell'andata")
	main.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(100)
	print("ESITO NATALE: ", failures, " errori")
	quit(0 if failures == 0 else 1)
