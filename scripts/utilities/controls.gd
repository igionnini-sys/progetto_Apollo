extends RefCounted
## Mappature disponibili anche nei test senza impostazioni dell'editor.

static func setup() -> void:
	# Le azioni UI predefinite includono la tastiera, ma non necessariamente il controller.
	# Conserva le associazioni esistenti: A conferma nei menu e nei dialoghi.
	var confirm := InputEventJoypadButton.new()
	confirm.button_index = JOY_BUTTON_A
	if not InputMap.action_has_event("ui_accept", confirm):
		InputMap.action_add_event("ui_accept", confirm)
	bind("accelerate", [KEY_W, KEY_UP], JOY_BUTTON_A)
	bind("reverse", [KEY_S, KEY_DOWN], JOY_BUTTON_B)
	bind("left", [KEY_A, KEY_LEFT], JOY_BUTTON_DPAD_LEFT)
	bind("right", [KEY_D, KEY_RIGHT], JOY_BUTTON_DPAD_RIGHT)
	bind("brake", [KEY_SPACE], JOY_BUTTON_X)
	bind("reset", [KEY_R], JOY_BUTTON_Y)
	bind("pause", [KEY_ESCAPE], JOY_BUTTON_START)
	bind("lights", [KEY_L], JOY_BUTTON_RIGHT_SHOULDER)
	bind("horn", [KEY_H], JOY_BUTTON_LEFT_SHOULDER)
	bind("camera", [KEY_C], JOY_BUTTON_RIGHT_STICK)
	bind("zoom_in", [KEY_PAGEUP])
	bind("zoom_out", [KEY_PAGEDOWN])
	# Sterzo analogico con lo stick sinistro; grilletti per acceleratore e retro; stick destro verticale per la distanza della camera.
	bind_axis("left", JOY_AXIS_LEFT_X, -1.0)
	bind_axis("right", JOY_AXIS_LEFT_X, 1.0)
	bind_axis("accelerate", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	bind_axis("reverse", JOY_AXIS_TRIGGER_LEFT, 1.0)
	bind_axis("zoom_in", JOY_AXIS_RIGHT_Y, -1.0)
	bind_axis("zoom_out", JOY_AXIS_RIGHT_Y, 1.0)

## True se l'ultimo comando ricevuto viene da un controller: i suggerimenti a schermo cambiano di conseguenza.
static var gamepad: bool = false
static var touch_mode: bool = false
static var touch_actions: Dictionary = {}

static func use_touch() -> bool:
	return OS.has_feature("android") or "--touch-controls" in OS.get_cmdline_user_args()

static func set_touch_action(action: String, down: bool) -> void:
	if down:
		touch_actions[action] = true
	else:
		touch_actions.erase(action)

static func clear_touch() -> void:
	touch_actions.clear()

static func pressed(action: String) -> bool:
	return touch_actions.has(action) or Input.is_action_pressed(action)

static func axis(negative: String, positive: String) -> float:
	var negative_strength := maxf(Input.get_action_strength(negative), 1.0 if touch_actions.has(negative) else 0.0)
	var positive_strength := maxf(Input.get_action_strength(positive), 1.0 if touch_actions.has(positive) else 0.0)
	return positive_strength - negative_strength

## Da chiamare con ogni evento di input (main.gd): tiene traccia dell'ultimo dispositivo usato.
## Il rumore degli stick fermi (sotto 0,5) non conta come uso del controller.
static func note_event(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		gamepad = true
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		gamepad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		gamepad = false

static func accelerate_hint() -> String:
	return "ACCELERA" if touch_mode else ("A o grilletto destro" if gamepad else "W")

static func reverse_hint() -> String:
	return "R" if touch_mode else ("LT o B" if gamepad else "S")

static func brake_hint() -> String:
	return "FRENO" if touch_mode else ("X" if gamepad else "Spazio")

## Vibrazione breve, solo se si sta giocando con il controller e "Movimenti ridotti" è spento.
static func rumble(weak: float, strong: float, seconds: float) -> void:
	var pads := Input.get_connected_joypads()
	if not gamepad or pads.is_empty():
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.get_meta("apollo_reduced_motion", false):
		return
	Input.start_joy_vibration(pads[0], clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), seconds)

static func bind_axis(action: String, axis: int, direction: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = direction
	InputMap.action_add_event(action, event)

static func bind(action: String, keys: Array, button: int = -1) -> void:
	if InputMap.has_action(action):
		InputMap.erase_action(action)
	InputMap.add_action(action, 0.18)
	for key in keys:
		var event := InputEventKey.new()
		event.physical_keycode = key
		InputMap.action_add_event(action, event)
	if button >= 0:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		InputMap.action_add_event(action, event)
