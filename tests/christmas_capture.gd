extends SceneTree
## Catture riproducibili senza modificare il salvataggio reale.
const Track = preload("res://scripts/gameplay/race_track.gd")
func _initialize() -> void:
	call_deferred("run")

func capture(name: String) -> void:
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/verifica/natale-" + name + ".png")

func run() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/verifica")
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	main.selected_christmas = true
	root.add_child(main)
	await capture("introduzione")
	while main.story_state == "christmas_intro":
		main.dialogue.advance()
	# La prima raccolta è sulla strada, dopo il raccordo privato.
	var line: Array = [main.mission.route_start]
	for point: Vector3 in main.mission.points:
		line.append(point)
	var track := Track.new()
	track.setup(line, false)
	var s: float = maxf(0.0, track.cumulative[main.mission.pickup_stages[0] + 1] - 22.0)
	var index := 0
	while index + 1 < track.cumulative.size() - 1 and track.cumulative[index + 1] < s:
		index += 1
	var sample: Dictionary = track.sample(s)
	main.mission.stage = index
	main.mission._update_route_arrows()
	main.vehicle.position = sample.position + Vector3.UP * 0.15
	var direction: Vector3 = sample.direction
	main.vehicle.rotation.y = atan2(-direction.x, -direction.z)
	main.vehicle.speed = 0
	main.camera_rig.snap()
	main.mission._update_marker()
	await capture("percorso")
	for item: Node3D in main.mission.pickups:
		item.set_meta("collected", true)
	main.mission.presents_collected = main.mission.presents_total
	main.mission.stardust_collected = main.mission.stardust_total
	main.mission._update_pickup_visibility()
	main.mission.stage = main.mission.outbound_count
	main.mission._update_route_arrows()
	main.vehicle.position = main.mission.points[main.mission.outbound_count]
	direction = main.mission.points[main.mission.outbound_count + 1] - main.vehicle.position
	main.vehicle.rotation.y = atan2(-direction.x, -direction.z)
	main.camera_rig.snap()
	main.mission._update_marker()
	await capture("ritorno")
	main.mission.finished = true
	main.finish()
	await capture("epilogo")
	main.dialogue.advance()
	await capture("regalo")
	main.queue_free()
	await process_frame
	await process_frame
	quit()
