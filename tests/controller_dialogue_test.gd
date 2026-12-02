extends SceneTree

const Controls = preload("res://scripts/utilities/controls.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if condition:
		print("OK: ", message)
	else:
		failures += 1
		push_error(message)

func press_a() -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_A
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame

func advance_sequence(main: Node3D, state: String) -> void:
	var count: int = main.dialogue.sequence.size()
	for i in count:
		if main.story_state != state:
			check(false, "Dialogo terminato prima della battuta %d" % (i + 1))
			return
		var before: int = main.dialogue.index
		await press_a()
		if i < count - 1:
			check(main.story_state == state and main.dialogue.index == before + 1, "A avanza una sola battuta (%s %d)" % [state, i + 1])
	check(main.story_state != state, "A conferma l'ultima battuta di " + state)

func run() -> void:
	Controls.setup()
	var confirm := InputEventJoypadButton.new()
	confirm.button_index = JOY_BUTTON_A
	var count_before := InputMap.action_get_events("ui_accept").size()
	Controls.setup()
	check(InputMap.action_has_event("ui_accept", confirm) and InputMap.action_get_events("ui_accept").size() == count_before, "A conferma senza duplicare le associazioni")
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	check(InputMap.action_has_event("ui_accept", enter), "Invio continua a confermare")
	for selection: Dictionary in [{"story": "school"}, {"race": "level2_race"}, {"wash": true}, {"christmas": true}]:
		var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
		main.use_volpiano = true
		main.selected_story = selection.get("story", "")
		main.selected_race = selection.get("race", "")
		main.selected_wash = selection.get("wash", false)
		main.selected_christmas = selection.get("christmas", false)
		root.add_child(main)
		await process_frame
		var intro_state: String = main.story_state
		check(intro_state in ["intro", "wash_intro", "christmas_intro"], "Introduzione pronta per " + str(selection))
		await advance_sequence(main, intro_state)
		if main.selected_story == "school":
			main.finish()
			await process_frame
			check(main.story_state == "ending", "Epilogo scuola pronto")
			await advance_sequence(main, "ending")
			check(main.story_state == "complete", "Epilogo confermato con il controller")
		paused = false
		main.queue_free()
		await process_frame
		await process_frame
	print("ESITO DIALOGHI CONTROLLER: ", failures, " errori")
	quit(0 if failures == 0 else 1)
