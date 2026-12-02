extends SceneTree
## Prova multitocco e guida con il gioco reale; avviare con -- --touch-controls.
const Controls = preload("res://scripts/utilities/controls.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if condition:
		print("OK: " + message)
	else:
		failures += 1
		push_error(message)

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func touch(control: Control, index: int, action: String, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.pressed = down
	event.position = root.get_final_transform() * (control.get_global_transform_with_canvas() * control.regions[action].get_center())
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func drag(control: Control, index: int, action: String) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = root.get_final_transform() * (control.get_global_transform_with_canvas() * control.regions[action].get_center())
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap_button(control: Control, index: int) -> void:
	var point: Vector2 = root.get_final_transform() * (control.get_global_transform_with_canvas() * (control.size * 0.5))
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = index
		event.pressed = pressed
		event.position = point
		Input.parse_input_event(event)
		if DisplayServer.get_name() == "headless":
			# In headless i Button non ricevono l'emulazione mouse dal tocco.
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = pressed
			click.position = point
			click.global_position = point
			Input.parse_input_event(click)
		Input.flush_buffered_events()

func run() -> void:
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	if main.hud.touch_controls == null:
		push_error("Eseguire il test con -- --touch-controls")
		quit(1)
		return
	var pad: Control = main.hud.touch_controls
	check(not pad.active and not pad.visible, "Comandi nascosti nel menu")
	main.start()
	await frames(3)
	check(pad.active, "Comandi visibili durante la guida")
	check(pad.regions.left.size.x >= 190 and pad.regions.accelerate.size.y >= 190, "Comandi principali più grandi e con ampia area tattile")
	check(not pad.regions.left.intersects(pad.regions.right) and not pad.regions.brake.intersects(pad.regions.accelerate), "I comandi di guida non si sovrappongono")
	check(main.hud.dialogue_label.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER, "Testo di guida centrato su Android")
	var top_panel: PanelContainer = main.hud.mission_label.get_parent().get_parent()
	main.hud.mission_label.text = "SCUOLA  ·  ★ 3 / 3  ·  € 145,20 / 145,20"
	await process_frame
	check(not top_panel.get_rect().intersects(main.hud.driving_controls_toggle.get_rect()), "Pannello missione non si sovrappone al pulsante Nascondi comandi")
	var start: Vector3 = main.vehicle.global_position
	touch(pad, 0, "accelerate", true)
	touch(pad, 1, "left", true)
	check(Controls.pressed("accelerate") and Controls.pressed("left"), "Acceleratore e sterzo premuti contemporaneamente")
	await frames(60)
	check(main.vehicle.global_position.distance_to(start) > 1.0 and absf(main.vehicle.steering) > 0.5, "Apollo avanza e sterza usando due dita")
	touch(pad, 1, "left", false)
	check(Controls.pressed("accelerate") and not Controls.pressed("left"), "Rilasciare lo sterzo mantiene l'acceleratore")
	touch(pad, 0, "accelerate", false)
	touch(pad, 2, "brake", true)
	await frames(70)
	check(absf(main.vehicle.speed) < 1.0, "Il freno touch arresta Apollo")
	touch(pad, 2, "brake", false)
	touch(pad, 3, "reverse", true)
	await frames(40)
	check(main.vehicle.speed < -0.5, "La retromarcia touch funziona")
	touch(pad, 3, "reverse", false)
	var previous_lights: bool = main.vehicle.lights_on
	touch(pad, 4, "lights", true)
	check(main.vehicle.lights_on != previous_lights, "Il pulsante Fari cambia le luci")
	touch(pad, 4, "lights", false)
	touch(pad, 7, "left", true)
	touch(pad, 8, "left", true)
	touch(pad, 7, "left", false)
	check(Controls.pressed("left"), "Un secondo dito mantiene premuto lo stesso comando")
	drag(pad, 8, "right")
	check(not Controls.pressed("left") and Controls.pressed("right"), "Trascinare il dito cambia direzione")
	touch(pad, 8, "right", false)
	touch(pad, 9, "accelerate", true)
	main.hud.driving_controls_toggle.pressed.emit()
	check(pad.controls_hidden and not pad.visible and not Controls.pressed("accelerate"), "Nascondere i comandi rilascia l'acceleratore")
	touch(pad, 10, "accelerate", true)
	check(not Controls.pressed("accelerate"), "I comandi nascosti non intercettano il tocco")
	main.hud.driving_controls_toggle.pressed.emit()
	check(not pad.controls_hidden and pad.visible and not Controls.pressed("accelerate"), "I comandi si possono mostrare di nuovo senza accelerare")
	touch(pad, 5, "accelerate", true)
	main.menu()
	await process_frame
	await process_frame
	check(not pad.active and not Controls.pressed("accelerate"), "La pausa rilascia tutti i comandi")
	main.resume_game()
	await process_frame
	await process_frame
	check(pad.active and not Controls.pressed("accelerate"), "Riprendendo non rimane acceleratore premuto")
	touch(pad, 6, "accelerate", true)
	pad.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not Controls.pressed("accelerate"), "La perdita del focus rilascia i comandi")
	main.story_state = "intro"
	main.play_cutscene("level1_intro")
	main.dialogue.begin("intro")
	check(main.hud.dialogue_view_toggle.visible and main.hud.card.visible, "La cutscene mostra il pulsante per nascondere il testo")
	check((main.hud.content.get_child(2) as Label).horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER, "Battuta della cutscene centrata")
	var line_before: int = main.dialogue.index
	tap_button(main.hud.dialogue_view_toggle, 11)
	check(not main.hud.card.visible and main.hud.dialogue_view_toggle.text == "Mostra testo" and main.dialogue.index == line_before, "La scena si libera dal testo senza avanzare il dialogo")
	tap_button(main.hud.dialogue_view_toggle, 12)
	check(main.hud.card.visible and main.hud.dialogue_view_toggle.text == "Nascondi testo" and main.dialogue.index == line_before, "Il testo ritorna sulla stessa battuta")
	main.hud.dialogue_requested.emit()
	check(main.dialogue.index == line_before + 1 and main.hud.card.visible, "Avanti continua il dialogo dopo averlo ripristinato")
	main.menu()
	check(not main.hud.dialogue_view_toggle.visible and main.hud.card.visible, "Il menu non eredita il testo nascosto")
	paused = false
	main.free()
	await process_frame
	await process_frame
	OS.delay_msec(100)
	Controls.clear_touch()
	print("ESITO TOUCH: %d errori" % failures)
	quit(failures)
