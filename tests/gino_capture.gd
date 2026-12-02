extends SceneTree
## Catture di Gino in studio (renderer reale) e controllo di costruzione.
var camera: Camera3D

func _initialize() -> void:
	call_deferred("run")

func shot(name: String, location: Vector3, target: Vector3, fov: float = 40.0) -> void:
	camera.position = location
	camera.look_at(target)
	camera.fov = fov
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/verifica/gino-" + name + ".png")

func run() -> void:
	root.size = Vector2i(1400, 900)
	DirAccess.make_dir_recursive_absolute("res://build/verifica")
	var studio := Node3D.new()
	root.add_child(studio)
	var gino := Node3D.new()
	gino.set_script(load("res://scripts/vehicles/gino_fiorino.gd"))
	studio.add_child(gino)
	camera = Camera3D.new()
	studio.add_child(camera)
	camera.current = true
	preload("res://scripts/vehicles/vehicle_studio.gd").setup(studio, camera)
	await shot("anteriore", Vector3(-4.2, 2.2, -5.2), Vector3(0, 1.0, 0))
	await shot("fianco", Vector3(6.5, 1.6, 0), Vector3(0, 1.0, 0), 38.0)
	await shot("posteriore", Vector3(4.2, 2.4, 5.4), Vector3(0, 1.0, 0.3))
	await shot("frontale", Vector3(0, 1.3, -5.0), Vector3(0, 0.95, -1.0), 36.0)
	await shot("tre-quarti-basso", Vector3(-3.4, 0.9, -3.6), Vector3(0, 0.9, 0.0), 40.0)
	await shot("cabina", Vector3(-3.0, 1.45, -1.5), Vector3(-0.3, 1.2, -0.2), 36.0)
	await shot("autista-laterale", Vector3(-2.3, 1.38, -0.15), Vector3(-0.35, 1.25, -0.15), 24.0)
	await shot("autista-parabrezza", Vector3(-1.1, 1.62, -2.3), Vector3(-0.35, 1.22, -0.2), 26.0)
	# Figura isolata, senza furgone intorno, per giudicare volto, capelli e proporzioni.
	var solo := Node3D.new()
	solo.set_script(load("res://scripts/characters/gino_figure.gd"))
	solo.position = Vector3(8.0, 0.0, 0.0)
	studio.add_child(solo)
	# Lo studio mostra solo il livello 2: i nodi aggiunti dopo setup() vanno spostati a mano.
	for item in solo.find_children("*", "VisualInstance3D", true, false):
		item.layers = 2
	await shot("figura", Vector3(8.0, 0.36, -0.95), Vector3(8.0, 0.2, -0.1), 34.0)
	await shot("figura-tre-quarti", Vector3(8.55, 0.4, -0.75), Vector3(8.0, 0.22, -0.12), 34.0)
	solo.queue_free()
	await shot("ruota-posteriore", Vector3(2.6, 0.55, 2.9), Vector3(0.7, 0.35, 1.13), 38.0)
	await shot("ruota-anteriore", Vector3(-2.6, 0.55, -2.9), Vector3(-0.7, 0.4, -1.17), 38.0)
	# Retromarcia in penombra: lenti bianche e fasci sulla pavimentazione.
	for node in studio.get_children():
		if node is Light3D:
			node.light_energy *= 0.06
	camera.environment.ambient_light_energy = 0.055
	camera.environment.background_color = Color("19212b")
	camera.environment.background_energy_multiplier = 0.20
	gino.animate(0.0, 0.1)
	await shot("notte-retro-spenta", Vector3(-1.9, 1.3, 5.0), Vector3(0, 0.7, 2.0), 44.0)
	for i in 12:
		gino.animate(-3.0, 0.1)
	await shot("notte-retro-accesa", Vector3(-1.9, 1.3, 5.0), Vector3(0, 0.7, 2.0), 44.0)
	print("Gino costruito: %d ruote" % gino.wheels.size())
	quit(0 if gino.wheels.size() == 4 else 1)
