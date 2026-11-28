extends SceneTree
## Catture di ogni inquadratura delle cutscene dei livelli 1 e 2 (renderer reale, non headless).
## Uso: godot --path . --script tests/cutscene_capture.gd [-- l1 | l2]
func _initialize() -> void:
	call_deferred("run")

func shot(name: String) -> void:
	await create_timer(0.35).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/verifica/cutscene-" + name + ".png")

func run() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/verifica")
	root.size = Vector2i(1600, 900)
	var which := "l2" if "l2" in OS.get_cmdline_user_args() else "l1"
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	main.use_volpiano = true
	if which == "l1":
		main.selected_story = "school"
	else:
		main.selected_race = "level2_race"
	root.add_child(main)
	for i in 20:
		await process_frame
	var cs = main.cutscene
	var last := -1
	var line := 0
	# Intro: una cattura per inquadratura (all'inizio e quando la camera si è mossa).
	while main.story_state == "intro":
		if cs.current_shot != last:
			last = cs.current_shot
			await shot("%s-intro-%d-inizio" % [which, last])
			await create_timer(2.5).timeout
			await shot("%s-intro-%d-dopo" % [which, last])
		main.dialogue.advance()
		line += 1
	if which == "l1":
		# Apollo alla sosta finale, rivolto lungo l'ultimo tratto del percorso.
		var pts: Array = main.mission.points
		var heading: Vector3 = (pts[-1] - pts[-2]).normalized()
		main.vehicle.global_position = pts[-1] + Vector3.UP * 0.15
		main.vehicle.rotation.y = atan2(-heading.x, -heading.z)
		main.mission.finished = true
		main.finish()
		for i in main.dialogue.sequence.size():
			await shot("l1-outro-%d" % i)
			main.dialogue.advance()
	else:
		for won in [true, false]:
			main.mission.stars = 3 if won else 1
			main.mission.finished = true
			main.finish()
			await shot("l2-outro-%s-0" % ("win" if won else "loss"))
			main.dialogue.advance()
			main.dialogue.advance()
			await shot("l2-outro-%s-1" % ("win" if won else "loss"))
			main.dialogue.advance()
			main.start()
	quit(0)
