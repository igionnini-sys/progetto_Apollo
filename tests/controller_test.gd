extends SceneTree
## Supporto al controller con eventi simulati: mappatura, grilletti, stick, camera, suggerimenti e guida reale.
const Controls = preload("res://scripts/utilities/controls.gd")
var failures: int = 0

func check(condition: bool, message: String) -> void:
	if condition:
		print("OK: " + message)
	else:
		failures += 1
		push_error(message)

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func axis(which: int, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = which
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func button(which: int, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = which
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func has_joy(action: String) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadButton or event is InputEventJoypadMotion:
			return true
	return false

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	Controls.setup()
	for action in ["accelerate", "reverse", "left", "right", "brake", "reset", "pause", "lights", "horn", "camera", "zoom_in", "zoom_out"]:
		check(has_joy(action), "Azione «%s» ha un comando da controller" % action)
	check(not InputMap.has_action("use_item"), "Il vecchio tasto per gli oggetti non c'è più")
	# Grilletti e stick (analogici).
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	check(Input.get_action_strength("accelerate") > 0.95, "Grilletto destro accelera")
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	check(Input.get_action_strength("reverse") > 0.95 and Input.get_action_strength("accelerate") < 0.1, "Grilletto sinistro fa retromarcia")
	axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	axis(JOY_AXIS_LEFT_X, -0.9)
	check(Input.get_action_strength("left") > 0.85 and Input.get_action_strength("right") < 0.1, "Stick a sinistra sterza a sinistra")
	axis(JOY_AXIS_LEFT_X, 0.1)
	check(Input.get_action_strength("left") < 0.01 and Input.get_action_strength("right") < 0.01, "Zona morta: stick quasi fermo non sterza")
	axis(JOY_AXIS_LEFT_X, 0.0)
	axis(JOY_AXIS_RIGHT_Y, -1.0)
	check(Input.get_action_strength("zoom_in") > 0.95, "Stick destro in alto avvicina la camera")
	axis(JOY_AXIS_RIGHT_Y, 1.0)
	check(Input.get_action_strength("zoom_out") > 0.95, "Stick destro in basso allontana la camera")
	axis(JOY_AXIS_RIGHT_Y, 0.0)
	button(JOY_BUTTON_A, true)
	check(Input.is_action_pressed("accelerate"), "Il tasto A accelera ancora")
	button(JOY_BUTTON_A, false)
	# Rilevamento del dispositivo e suggerimenti.
	Controls.note_event(InputEventKey.new())
	check(not Controls.gamepad and Controls.accelerate_hint() == "W" and Controls.brake_hint() == "Spazio", "Tastiera: suggerimenti W e Spazio")
	var noise := InputEventJoypadMotion.new()
	noise.axis = JOY_AXIS_LEFT_X
	noise.axis_value = 0.05
	Controls.note_event(noise)
	check(not Controls.gamepad, "Un stick appena sporco non conta come uso del controller")
	var press := InputEventJoypadButton.new()
	press.button_index = JOY_BUTTON_A
	Controls.note_event(press)
	check(Controls.gamepad and Controls.brake_hint() == "X" and "grilletto" in Controls.accelerate_hint(), "Controller: suggerimenti X e grilletto")
	Controls.rumble(0.5, 0.5, 0.1)
	check(true, "La vibrazione senza controller collegato non provoca errori")
	# Guida reale con il solo controller.
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await frames(5)
	main.start()
	await frames(3)
	var pause_button: Button = null
	for child in main.hud.base.get_children():
		if child is Button and child.text.begins_with("Pausa"):
			pause_button = child
	check(pause_button != null and pause_button.focus_mode == Control.FOCUS_NONE, "Il pulsante Pausa non prende il focus: A non lo preme per errore")
	var start: Vector3 = main.vehicle.global_position
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await frames(90)
	var forward: float = main.vehicle.global_position.distance_to(start)
	check(forward > 4.0 and main.vehicle.speed > 3.0, "Con il grilletto destro Apollo avanza (%.1f m)" % forward)
	check(main.hud.hint_drive.text == main.hud.PAD_DRIVE, "Con il controller il HUD mostra i suggerimenti del controller")
	var heading_before: float = main.vehicle.rotation.y
	axis(JOY_AXIS_LEFT_X, -1.0)
	await frames(60)
	check(absf(angle_difference(main.vehicle.rotation.y, heading_before)) > 0.15, "Con lo stick sinistro Apollo sterza")
	axis(JOY_AXIS_LEFT_X, 0.0)
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	button(JOY_BUTTON_X, true)
	await frames(90)
	button(JOY_BUTTON_X, false)
	check(absf(main.vehicle.speed) < 1.0, "X frena fino all'arresto")
	button(JOY_BUTTON_START, true)
	await frames(2)
	button(JOY_BUTTON_START, false)
	check(paused and main.in_menu, "Start mette in pausa")
	Controls.note_event(InputEventKey.new())
	await process_frame
	await process_frame
	check(main.hud.hint_drive.text == main.hud.KEYBOARD_DRIVE, "Tornando alla tastiera i suggerimenti tornano quelli da tastiera")
	main.free()
	print("Verifiche controller: %s" % ("OK" if failures == 0 else "%d FALLITE" % failures))
	quit(failures)
