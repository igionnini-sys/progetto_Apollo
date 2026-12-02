extends SceneTree
## Luci posteriori del Fiorino di Gino: retromarcia e stop, senza renderer (si esegue anche in headless).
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
	var gino := Node3D.new()
	gino.set_script(load("res://scripts/vehicles/gino_fiorino.gd"))
	root.add_child(gino)
	await process_frame
	check(gino.reverse_lights.size() == 2, "Due fasci di retromarcia, uno per fanale")
	var lenses := 0
	for item in gino.find_children("*", "MeshInstance3D", true, false):
		if (item as MeshInstance3D).material_override == gino.reverse_material:
			lenses += 1
	check(lenses == 2, "Una lente di retromarcia per ogni fanale posteriore")
	check(gino.reverse_material.emission_energy_multiplier == 0.0 and gino.reverse_lights.all(func(beam: SpotLight3D) -> bool: return not beam.visible), "Retromarcia spenta appena costruito")

	# Marcia avanti: niente retromarcia.
	for i in 6:
		gino.animate(6.0, 0.1)
	check(gino.reverse_material.emission_energy_multiplier == 0.0 and gino.reverse_lights.all(func(beam: SpotLight3D) -> bool: return not beam.visible), "Retromarcia spenta in marcia avanti")

	# Arresto, poi retromarcia: gli stop si accendono frenando ma non mentre si arretra.
	for i in 8:
		gino.animate(0.0, 0.1)
	check(gino.brake_material.emission_energy_multiplier > 1.5, "Stop accesi da fermo")
	var wheel_before: float = gino.wheels[0].rotation.x
	for i in 12:
		gino.animate(-3.0, 0.1)
	check(gino.reverse_material.emission_energy_multiplier > 1.0 and gino.reverse_lights.all(func(beam: SpotLight3D) -> bool: return beam.visible), "Lenti e fasci di retromarcia accesi andando indietro")
	check(gino.brake_material.emission_energy_multiplier < 0.5, "Gli stop restano spenti mentre arretra a velocità costante")
	check(gino.wheels[0].rotation.x - wheel_before > 5.0, "Le ruote girano al contrario in retromarcia")
	for i in 3:
		gino.animate(0.0, 0.1)
	check(gino.reverse_material.emission_energy_multiplier == 0.0 and gino.brake_material.emission_energy_multiplier > 1.5, "Fermandosi la retromarcia si spegne e gli stop si accendono")

	# Ripristino della grafica (usato quando si ricomincia il livello).
	gino.animate(-3.0, 0.1)
	gino.reset_visual()
	check(gino.reverse_material.emission_energy_multiplier == 0.0 and gino.reverse_lights.all(func(beam: SpotLight3D) -> bool: return not beam.visible), "reset_visual spegne la retromarcia")

	gino.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(100)
	print("ESITO LUCI GINO: %d errori" % failures)
	quit(0 if failures == 0 else 1)
