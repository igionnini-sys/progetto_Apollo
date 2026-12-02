extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func button_texts(node: Node) -> Array[String]:
	var result: Array[String] = []
	for child in node.get_children():
		if child is Button:
			result.append(child.text)
		result.append_array(button_texts(child))
	return result

func run() -> void:
	set_meta("apollo_story_rewards", ["school", "parking"])
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	main.hud.show_menu()
	var buttons := button_texts(main.hud.content)
	var expected := ["Missione 1 - Missione Scuola", "Missione 2 - Le consegne di Gino", "Missione 3 - L'autolavaggio di Apollo", "Missione 4 - Speciale Natale", "Guida libera - Esplora Volpiano"]
	var valid := true
	for title: String in expected:
		valid = valid and buttons.has(title)
	for title: String in buttons:
		valid = valid and not ("Parcheggio" in title or "gite" in title or "storie" in title)
	main.resume_ok = true
	main.hud.show_menu()
	var pause_buttons := button_texts(main.hud.content)
	for title: String in expected:
		valid = valid and pause_buttons.has(title)
	valid = valid and pause_buttons.has("Riprendi") and pause_buttons.has("Ricomincia")
	await process_frame
	await process_frame
	var card_rect: Rect2 = main.hud.card.get_global_rect()
	var viewport_rect := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	valid = valid and viewport_rect.encloses(card_rect)
	# The pause card must also fit when both optional save messages are shown.
	main.save_store.last_error = "Messaggio di salvataggio"
	main.save_store.achievements.append("apollo_splendente")
	main.hud.show_menu()
	await process_frame
	await process_frame
	valid = valid and viewport_rect.encloses(main.hud.card.get_global_rect())
	main.visit_story("parking")
	valid = valid and not main.changing_environment
	print("MISSION MENU ", buttons, " PAUSE CARD ", card_rect, " VALID ", valid)
	main.queue_free()
	await process_frame
	quit(0 if valid else 1)
