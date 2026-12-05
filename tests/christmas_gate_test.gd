extends SceneTree
## Fine della missione di Natale guidando davvero: Apollo arriva da Via Trento da entrambi i lati,
## curva nel cancello senza passare dal punto guida in mezzo alla strada e parcheggia nel cortile.
## Richiede la casa locale: godot --headless -s tests/christmas_gate_test.gd -- --with-home
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if condition:
		print("OK: " + message)
	else:
		failures += 1
		push_error(message)

func release_all() -> void:
	for action in ["accelerate", "reverse", "brake", "left", "right"]:
		Input.action_release(action)

func steer_towards(vehicle: CharacterBody3D, target: Vector3) -> void:
	var direction := target - vehicle.global_position
	var angle := angle_difference(vehicle.rotation.y, atan2(-direction.x, -direction.z))
	Input.action_release("left")
	Input.action_release("right")
	if absf(angle) > 0.03:
		Input.action_press("left" if angle > 0.0 else "right", clampf(absf(angle) * 2.5, 0.0, 1.0))

func drive_home(main: Node3D, side: float) -> bool:
	main.start()
	while main.story_state == "christmas_intro":
		main.dialogue.advance()
	var mission: Node = main.mission
	var vehicle: CharacterBody3D = main.vehicle
	var home: Node3D = main.world.home
	for item: Node3D in mission.pickups:
		item.set_meta("collected", true)
		item.hide()
	mission.presents_collected = mission.presents_total
	mission.stardust_collected = mission.stardust_total
	mission.stage = mission.points.size() - 2
	mission._update_route_arrows()
	mission._update_marker()
	var yard: Vector3 = mission.points[-1]
	var street: Vector3 = mission.points[-2]
	var inward := ((yard - street) * Vector3(1, 0, 1)).normalized()
	var along := inward.cross(Vector3.UP) * side
	# Corsia dal lato del cancello: la curva stretta resta lontana dal punto guida sulla mezzeria.
	var start := street - along * 26.0 + inward * 1.8
	start.y = 0.2
	vehicle.global_position = start
	vehicle.rotation = Vector3(0, atan2(-along.x, -along.z), 0)
	vehicle.velocity = Vector3.ZERO
	vehicle.speed = 0.0
	vehicle.reset_physics_interpolation()
	vehicle.max_speed = 5.0
	await physics_frame
	var closest_to_street := INF
	var turned := false
	for frame in 1500:
		closest_to_street = minf(closest_to_street, Vector2(vehicle.global_position.x - street.x, vehicle.global_position.z - street.z).length())
		var gate_mouth := home.global_position - inward * 1.5
		# Inizia a curvare presto e taglia l'angolo verso l'imbocco del cancello.
		if not turned and (vehicle.global_position - street).dot(along) > -7.5:
			turned = true
		var target := yard if turned and (vehicle.global_position - gate_mouth).dot(inward) > -0.5 else (gate_mouth if turned else street + inward * 1.8 + along * 4.0)
		steer_towards(vehicle, target)
		var to_yard := Vector2(vehicle.global_position.x - yard.x, vehicle.global_position.z - yard.z).length()
		if to_yard < 2.5:
			release_all()
			Input.action_press("brake")
		else:
			Input.action_press("accelerate")
		if mission.finished:
			release_all()
			print("Lato %+.0f: missione finita al frame %d, minima distanza dal punto in strada %.2f m" % [side, frame, closest_to_street])
			return closest_to_street > 1.3
		await physics_frame
	release_all()
	print("Lato %+.0f: NON finita. stadio %d/%d pos %s distanza cortile %.2f, minima dal punto in strada %.2f" % [side, mission.stage, mission.points.size() - 1, vehicle.global_position, Vector2(vehicle.global_position.x - yard.x, vehicle.global_position.z - yard.z).length(), closest_to_street])
	return false

func run() -> void:
	Engine.time_scale = 4.0
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	main.selected_christmas = true
	root.add_child(main)
	await process_frame
	if main.world.home == null:
		push_error("Il collaudo richiede --with-home")
		quit(1)
		return
	for side in [1.0, -1.0]:
		var ok: bool = await drive_home(main, side)
		check(ok, "Arrivando da un lato (%+.0f) e curvando larghi o stretti nel cancello la missione si conclude" % side)
		paused = false
	print("ESITO CANCELLO NATALE: %d errori" % failures)
	Engine.time_scale = 1.0
	main.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures == 0 else 1)
