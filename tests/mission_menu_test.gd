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

func press_pad(btn: JoyButton) -> void:
	for down in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = btn
		ev.pressed = down
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await process_frame

func run() -> void:
	set_meta("apollo_story_rewards", ["school", "parking"])
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	main.hud.show_menu()
	await process_frame
	var buttons := button_texts(main.hud.content)
	var expected := ["Missione 1 - Missione Scuola", "Missione 2 - Le consegne di Gino", "Missione 3 - L'autolavaggio di Apollo", "Missione 4 - Speciale Natale", "Guida libera - Esplora Volpiano", "Il nostro album", "Apollo da vicino", "Impostazioni", "Esci"]
	var valid: bool = not main.hud.speed_label.is_visible_in_tree()
	for title: String in expected:
		valid = valid and buttons.has(title)
	for title: String in buttons:
		valid = valid and not ("Parcheggio" in title or "gite" in title or "storie" in title)
	# Verifica navigazione completa con D-pad del controller su tutto il menu principale.
	var focused := func() -> String:
		var owner := root.gui_get_focus_owner()
		return owner.text if owner is Button else ""
	valid = valid and focused.call() == "Missione 1 - Missione Scuola"
	await press_pad(JOY_BUTTON_DPAD_RIGHT)
	valid = valid and focused.call() == "Missione 2 - Le consegne di Gino"
	await press_pad(JOY_BUTTON_DPAD_DOWN)
	valid = valid and focused.call() == "Missione 4 - Speciale Natale"
	await press_pad(JOY_BUTTON_DPAD_LEFT)
	valid = valid and focused.call() == "Missione 3 - L'autolavaggio di Apollo"
	await press_pad(JOY_BUTTON_DPAD_DOWN)
	valid = valid and focused.call() == "Guida libera - Esplora Volpiano"
	await press_pad(JOY_BUTTON_DPAD_DOWN)
	valid = valid and focused.call() == "Il nostro album"
	await press_pad(JOY_BUTTON_DPAD_RIGHT)
	valid = valid and focused.call() == "Apollo da vicino"
	await press_pad(JOY_BUTTON_DPAD_DOWN)
	valid = valid and focused.call() == "Esci"
	await press_pad(JOY_BUTTON_DPAD_LEFT)
	valid = valid and focused.call() == "Impostazioni"
	await press_pad(JOY_BUTTON_DPAD_DOWN)
	valid = valid and focused.call() == "Missione 1 - Missione Scuola"
	# Verifica colori coerenti Missioni 1-3 e decorazione natalizia su Missione 4.
	var row12: Node = main.hud.content.get_child(3)
	var row34: Node = main.hud.content.get_child(4)
	var c1: Color = (row12.get_child(0).get_theme_stylebox("normal") as StyleBoxFlat).bg_color
	var c2: Color = (row12.get_child(1).get_theme_stylebox("normal") as StyleBoxFlat).bg_color
	var c3: Color = (row34.get_child(0).get_theme_stylebox("normal") as StyleBoxFlat).bg_color
	var m4_btn: Button = row34.get_child(1)
	valid = valid and c1 == c2 and c2 == c3 and m4_btn.has_node("DecoroNatale")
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
	# Sottomenu in pausa: Esc torna al menu conservando `resume_ok` e chiudendo la vetrina.
	main.show_garage(1)
	valid = valid and main.garage_active and main.hud.submenu == "garage"
	main.toggle_pause()
	valid = valid and not main.garage_active and main.in_menu and main.resume_ok and main.hud.submenu == ""
	main.hud.show_collection()
	valid = valid and main.hud.submenu == "album"
	main.toggle_pause()
	valid = valid and main.in_menu and main.resume_ok and main.hud.submenu == ""
	main.visit_story("parking")
	valid = valid and not main.changing_environment
	print("MISSION MENU ", buttons, " PAUSE CARD ", card_rect, " VALID ", valid)
	main.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(100)
	quit(0 if valid else 1)
