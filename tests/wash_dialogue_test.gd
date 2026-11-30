extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	main.selected_wash = true
	root.add_child(main)
	await process_frame
	while main.story_state == "wash_intro":
		main.dialogue.advance()
	var children := ["Calimero", "Svelto", "Lindo", "Marsiglia"]
	for i in 4:
		main.mission.waiting = true
		main.hud.show_wash_question()
		assert((main.hud.content.get_child(1) as Label).text.contains(children[i]))
		main.answer_wash(main.mission.current_question().answer)
		var chat: String = main.dialogue.drive_text
		assert(not chat.is_empty())
		main.continue_wash_drive()
		await process_frame
		assert(main.hud.dialogue_label.text == chat)
		var expected := 2 if i in [0, 3] else 3
		for j in expected:
			assert(main.dialogue.drive_text == main.dialogue.format_line(main.dialogue.lines["wash_chat_%d_%d" % [i + 1, j]]))
			main.dialogue._next_drive_line()
	main.show_wash_activity()
	main.begin_wash()
	for i in 5:
		main.advance_wash()
	var text: String = (main.hud.content.get_child(2) as Label).text
	assert(text.contains("rosso splendente") and text.contains("Bianco, nonno! Bianco!"))
	print("OK: nomi degli indovinelli, dialoghi in viaggio e durante il lavaggio")
	main.queue_free()
	await process_frame
	quit()
