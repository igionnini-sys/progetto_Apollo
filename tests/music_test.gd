extends SceneTree
## Brani forniti, dissolvenze anche in pausa, volume indipendente e transizioni reali.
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
	var sound := Node.new()
	sound.set_script(load("res://scripts/utilities/audio.gd"))
	root.add_child(sound)
	check(sound.music.stream is AudioStreamMP3 and sound.music.stream.get_length() > 60 and sound.music.stream.resource_path == "res://assets/audio/songs/1a_missione.mp3", "Guida libera con il brano disponibile")
	check(sound.menu_music.stream is AudioStreamMP3 and sound.menu_music.stream.get_length() > 100 and sound.menu_music.stream.resource_path == "res://assets/audio/songs/Avvio_Gioco_Menu_Principale.mp3", "Menu con il brano di avvio fornito")
	check(sound.music.stream.loop and sound.menu_music.stream.loop and is_zero_approx(sound.music.stream.loop_offset) and is_zero_approx(sound.menu_music.stream.loop_offset), "Entrambi i brani a ciclo continuo")
	check(sound.music.playing and sound.menu_music.playing and sound.menu_music.volume_db > -80 and sound.music.volume_db == -80, "Avvio con solo tema menu udibile")
	check(sound.engine.stream is AudioStreamWAV and sound.engine.stream.loop_end == 22050, "Motore sintetico conservato")
	check(sound.ambience.stream.loop_end == 6 * 22050, "Ambiente e uccellini conservati")
	check(sound.ending_music.stream.resource_path == "res://assets/audio/songs/Level end music.mp3" and sound.ending_music.stream.loop and not sound.ending_music.playing, "Brano finale pronto senza riproduzione anticipata")
	sound.set_music_context("ending", true)
	check(sound.ending_music.playing and sound.ending_music.volume_db > -80 and sound.music.volume_db == -80 and sound.menu_music.volume_db == -80, "Solo la musica finale durante l'epilogo")
	sound.set_music_context("silent", true)
	check(sound.ending_music.volume_db == -80 and sound.music.volume_db == -80 and sound.menu_music.volume_db == -80, "Tutte le musiche silenziose durante il filmato")
	sound.set_music_context("drive", true)
	check(sound.music.volume_db > -80 and sound.menu_music.volume_db == -80, "Guida con solo brano di guida udibile")
	sound.configure({"music": 0.0, "effects": 0.65})
	check(sound.music.volume_db == -80 and sound.menu_music.volume_db == -80 and sound.player.volume_db > -80, "Mute di entrambi i temi indipendente dagli effetti")
	sound.configure({"music": 0.5, "effects": 0.0})
	check(sound.music.volume_db > -80 and sound.engine.volume_db == -80 and sound.ambience.volume_db == -80, "Volume della musica applicato senza riattivare motore e ambiente")
	paused = true
	sound.set_music_context("menu")
	await create_timer(.65).timeout
	check(sound.menu_music.volume_db > -80 and sound.music.volume_db == -80 and sound.menu_music.playing and not sound.menu_music.stream_paused, "Dissolvenza e riproduzione funzionano durante la pausa")
	sound.set_music_context("drive")
	await create_timer(.12).timeout
	check(sound.music.volume_db > -80 and sound.menu_music.volume_db > -80, "Entrambi i temi presenti durante la dissolvenza")
	sound.set_music_context("menu")
	await create_timer(.65).timeout
	check(sound.music.volume_db == -80 and sound.menu_music.volume_db > -80, "Cambio rapido converge al tema richiesto")
	sound.configure({"music": 0.0, "effects": 0.0})
	check(sound.music.volume_db == -80 and sound.menu_music.volume_db == -80, "Mute immediato anche mentre il gioco è in pausa")
	paused = false
	sound.queue_free()
	await process_frame
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	check(main.audio.music_context == "menu", "Menu iniziale seleziona il brano di avvio")
	main.start()
	check(main.audio.music_context == "drive", "Inizio partita seleziona il brano di guida")
	main.menu()
	check(main.audio.music_context == "menu" and paused, "Menu di pausa seleziona il brano di avvio")
	main.resume_game()
	check(main.audio.music_context == "drive" and not paused, "Riprendi ripristina il brano di guida")
	main.finish()
	check(main.audio.music_context == "menu", "Risultato della partita torna al tema menu")
	paused = false
	main.queue_free()
	await process_frame
	await process_frame
	for selection in [
		{"story": "school", "song": "1a_missione.mp3"},
		{"race": "level2_race", "song": "2a_missione.mp3"},
		{"park": "madonna", "song": "1a_missione.mp3"},
		{"wash": true, "song": "3a_missione.mp3"},
		{"christmas": true, "song": "Mission4.mp3", "ending": "Mission4_end.mp3"},
		{"free_roam": true, "song": "FreeRoaming Theme.mp3"},
	]:
		main = load("res://scenes/main/main.tscn").instantiate()
		main.use_volpiano = true
		main.selected_story = selection.get("story", "")
		main.selected_race = selection.get("race", "")
		main.selected_park = selection.get("park", "")
		main.selected_wash = selection.get("wash", false)
		main.selected_christmas = selection.get("christmas", false)
		main.selected_free_roam = selection.get("free_roam", false)
		root.add_child(main)
		var expected: String = "res://assets/audio/songs/" + selection.song
		check(main.audio.music_context == "drive" and main.audio.music.stream.resource_path == expected and main.audio.music.stream.loop, "Brano corretto anche nell'introduzione: " + selection.song)
		main.audio.set_music_context("menu", true)
		main.audio.set_music_context("drive", true)
		check(main.audio.music.stream.resource_path == expected and main.audio.music.playing, "Ripresa conserva il brano della missione: " + selection.song)
		if selection.has("story") or selection.has("race") or selection.has("wash") or selection.has("christmas"):
			main.finish()
			check(main.audio.music_context == "ending" and main.audio.ending_music.playing and main.cutscene.active, "Brano finale avviato durante la cutscene: " + selection.song)
			var expected_ending: String = "res://assets/audio/songs/" + selection.get("ending", "Level end music.mp3")
			check(main.audio.ending_music.stream.resource_path == expected_ending and main.audio.ending_music.stream.loop, "Brano finale corretto: " + selection.song)
			main.dialogue_finished()
			check(main.audio.music_context == "menu", "Ritorno al menu dopo la cutscene: " + selection.song)
		paused = false
		main.queue_free()
		await process_frame
		await process_frame
	# Il mixer rilascia i playback MP3 nel proprio ciclo audio.
	main = null
	sound = null
	await create_timer(.3).timeout
	OS.delay_msec(150)
	print("ESITO MUSICA: %d errori" % failures)
	quit(0 if failures == 0 else 1)
