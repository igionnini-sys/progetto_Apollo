extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if condition:
		print("OK: " + message)
	else:
		failures += 1
		push_error(message)

func run() -> void:
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	main.intro_for_tests = true
	root.add_child(main)
	check(paused and main.intro.active and main.audio.music_context == "silent", "Filmato avviato prima del menu senza altre musiche")
	check(main.intro.video.stream is VideoStreamTheora and main.intro.video.is_playing(), "Video Theora in riproduzione")
	check(is_equal_approx(main.intro.video.volume, main.save_store.settings.music), "Volume del filmato collegato alle impostazioni")
	await create_timer(0.5).timeout
	check(main.intro.video.get_video_texture() != null, "Filmato con texture video disponibile")
	main.intro.skip_button.pressed.emit()
	check(not main.intro.active and main.audio.music_context == "menu" and paused, "Salto del filmato apre il menu")
	await process_frame
	var second: Node3D = load("res://scenes/main/main.tscn").instantiate()
	second.intro_for_tests = true
	root.add_child(second)
	check(second.intro == null and second.audio.music_context == "menu", "L'intro non riparte cambiando scena")
	second.queue_free()
	main.queue_free()
	await process_frame
	var player: CanvasLayer = load("res://scripts/ui/intro_player.gd").new()
	var events := [0]
	player.finished.connect(func(): events[0] += 1)
	root.add_child(player)
	player.video.speed_scale = 10.0
	await create_timer(12.0).timeout
	check(events[0] == 1 and not is_instance_valid(player), "La fine naturale del video apre il menu una sola volta")
	await process_frame
	var missing: CanvasLayer = load("res://scripts/ui/intro_player.gd").new()
	missing.stream_path = "res://assets/Video/inesistente.ogv"
	missing.finished.connect(func(): events[0] += 1)
	root.add_child(missing)
	await process_frame
	check(events[0] == 2, "Video assente: ritorno al menu senza bloccare il gioco")
	paused = false
	print("ESITO INTRO: %d errori" % failures)
	quit(0 if failures == 0 else 1)
