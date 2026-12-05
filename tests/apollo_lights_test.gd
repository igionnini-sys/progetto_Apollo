extends SceneTree
## Luci posteriori di Apollo con guida reale: retromarcia solo quando arretra davvero, luci di posizione
## rosse accese con i fari e più intense in frenata, terzo stop solo in frenata. Si esegue anche in headless.
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if condition:
		print("OK: " + message)
	else:
		failures += 1
		push_error(message)

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func reverse_on(visual: Node3D) -> bool:
	return visual.reverse_material.emission_energy_multiplier > 1.0 and visual.reverse_lights.all(func(beam: SpotLight3D) -> bool: return beam.visible)

func reverse_off(visual: Node3D) -> bool:
	return visual.reverse_material.emission_energy_multiplier == 0.0 and visual.reverse_lights.all(func(beam: SpotLight3D) -> bool: return not beam.visible)

func run() -> void:
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.start()
	await frames(30)
	var vehicle: CharacterBody3D = main.vehicle
	var visual: Node3D = vehicle.visual
	var tails := 0
	for item in visual.find_children("*", "MeshInstance3D", true, false):
		if (item as MeshInstance3D).material_override == visual.tail_material:
			tails += 1
	check(tails == 2, "Due luci di posizione rosse, una per fanale (%d)" % tails)
	check(visual.tail_material.emission_energy_multiplier < 0.2, "Luci di posizione spente con i fari spenti")
	vehicle.lights_on = true
	await frames(2)
	check(is_equal_approx(visual.tail_material.emission_energy_multiplier, visual.TAIL_POSITION) and visual.brake_material.emission_energy_multiplier < 0.2, "Fari accesi: luci di posizione posteriori accese, terzo stop spento")
	Input.action_press("accelerate")
	await frames(90)
	Input.action_release("accelerate")
	check(vehicle.speed > 2.0, "Apollo in marcia avanti (%.1f m/s)" % vehicle.speed)
	# Freno e comando indietro mentre va avanti: stop accesi, retromarcia spenta finché non arretra.
	Input.action_press("brake")
	await frames(6)
	check(reverse_off(visual) and is_equal_approx(visual.tail_material.emission_energy_multiplier, visual.TAIL_BRAKE) and visual.brake_material.emission_energy_multiplier > 1.5, "Frenando: stop più intensi delle luci di posizione, retromarcia spenta")
	Input.action_release("brake")
	Input.action_press("reverse")
	var reverse_while_forward := false
	var started_back := false
	for step in 600:
		await physics_frame
		if vehicle.speed > 0.0 and reverse_on(visual):
			reverse_while_forward = true
		if vehicle.speed < -0.5:
			started_back = true
			break
	check(started_back and not reverse_while_forward, "Comando indietro: la retromarcia non si accende mentre il furgone va ancora avanti")
	check(reverse_on(visual), "La retromarcia si accende quando Apollo arretra davvero")
	Input.action_release("reverse")
	Input.action_press("brake")
	await frames(120)
	Input.action_release("brake")
	await frames(2)
	check(reverse_off(visual) and absf(vehicle.speed) < 0.1, "Fermo: retromarcia spenta")
	vehicle.lights_on = false
	await frames(2)
	check(visual.tail_material.emission_energy_multiplier < 0.2, "Fari spenti: luci di posizione spente")
	print("ESITO LUCI APOLLO: %d errori" % failures)
	main.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures == 0 else 1)
