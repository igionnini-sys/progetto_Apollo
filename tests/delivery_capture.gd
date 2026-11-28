extends SceneTree
## Catture del livello 2 · Le consegne di Gino: presentazione, cassetta che cade, cliente, carico sul tetto e risultati.
## Uso: Godot --path . --script tests/delivery_capture.gd   (renderer reale, immagini in build/verifica/)
func _initialize() -> void:
	call_deferred("run")

func shot(name: String, wait: float = 0.3) -> void:
	await create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/verifica/" + name + ".png")

func put_apollo(main: Node3D, s: float, lane: float, speed: float = 0.0) -> void:
	var here: Dictionary = main.mission.track.sample(s)
	main.vehicle.global_position = (here["position"] as Vector3) + (here["direction"] as Vector3).cross(Vector3.UP) * lane + Vector3.UP * 0.15
	main.vehicle.look_at(main.vehicle.global_position + (here["direction"] as Vector3), Vector3.UP)
	main.vehicle.speed = speed
	main.camera_rig.snap()

func run() -> void:
	root.size = Vector2i(1600, 900)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/verifica"))
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	main.use_volpiano = true
	main.selected_race = "level2_race"
	root.add_child(main)
	for i in 30:
		await process_frame
	await shot("consegne-presentazione")
	while main.story_state == "intro":
		main.dialogue.advance()
	var mission = main.mission
	mission.countdown = 0.0
	await physics_frame
	await physics_frame
	main.vehicle.enabled = false
	# Gino supera la buca: la cassetta di arance vola giù davanti ad Apollo.
	var first: Node3D = mission.crates[0]
	mission.gino.distance = first.distance - 3.0
	mission.gino.speed = 9.0
	await physics_frame
	put_apollo(main, first.distance - 30.0, 0.0)
	for i in 14:
		await physics_frame
	await shot("consegne-cassetta-cade", 0.0)
	for i in 60:
		await physics_frame
	put_apollo(main, first.distance - 14.0, first.lane)
	await shot("consegne-cassetta-strada")
	# Cassetta presa: arriva al cliente con il carico sul tetto.
	put_apollo(main, first.distance, first.lane)
	await physics_frame
	await physics_frame
	var bar: Node3D = mission.stops[0]
	put_apollo(main, bar.distance - 15.0, 0.8)
	await shot("consegne-cliente")
	put_apollo(main, bar.distance, mission.STOP_LANE, 3.0)
	for i in 20:
		await physics_frame
	await shot("consegne-consegna")
	# Primi piani: gomme di Gino sull'asfalto, buca e bancarella (camera libera).
	var eye := Camera3D.new()
	main.add_child(eye)
	mission.gino.distance = 300.0
	mission.gino.speed = 0.0
	put_apollo(main, 250.0, 0.0)
	for i in 4:
		await physics_frame
	var g: Node3D = main.gino
	eye.global_position = g.to_global(Vector3(3.2, 0.45, -1.0))
	eye.look_at(g.to_global(Vector3(0, 0.35, 0.2)))
	eye.fov = 50
	eye.current = true
	await shot("consegne-gino-ruote")
	var hole: Node3D = mission.potholes[2]
	eye.global_position = hole.global_position + Vector3(2.5, 1.8, 2.5)
	eye.look_at(hole.global_position)
	await shot("consegne-buca")
	var shop: Node3D = mission.stops[2]
	eye.global_position = shop.to_global(Vector3(-4.5, 2.4, 6.5))
	eye.look_at(shop.to_global(Vector3(1.2, 1.2, 0)))
	eye.fov = 60
	await shot("consegne-bancarella")
	mission.cargo.assign([shop.fruit])
	await physics_frame
	await shot("consegne-bancarella-pronta")
	eye.queue_free()
	main.camera_rig.camera.current = true
	# Arrivo con tutte le consegne: risultati.
	for stop in mission.stops:
		if stop.state == "waiting":
			stop.mark_done()
	mission.run_time = 96.4
	put_apollo(main, mission.track.length - 1.0, 0.0)
	await physics_frame
	await physics_frame
	await create_timer(4.3).timeout
	await shot("consegne-risultato")
	quit(0)
