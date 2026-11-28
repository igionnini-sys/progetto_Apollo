extends Control
## Comandi indipendenti per ogni dito; i menu continuano a usare la normale UI Godot.
signal shortcut_requested(action: String)

const Controls = preload("res://scripts/utilities/controls.gd")
const HELD_ACTIONS := ["left", "right", "reverse", "brake", "accelerate"]
var fingers: Dictionary = {}
var active := false
var controls_hidden := false
var regions: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(layout_buttons)
	layout_buttons()

func layout_buttons() -> void:
	var w := size.x
	var h := size.y
	regions = {
		"left": Rect2(35, h - 230, 190, 190),
		"right": Rect2(240, h - 230, 190, 190),
		"reverse": Rect2(w - 635, h - 230, 190, 190),
		"brake": Rect2(w - 430, h - 230, 190, 190),
		"accelerate": Rect2(w - 225, h - 230, 190, 190),
		"reset": Rect2(w * 0.5 - 400, h - 365, 190, 110),
		"camera": Rect2(w * 0.5 - 200, h - 365, 190, 110),
		"lights": Rect2(w * 0.5, h - 365, 190, 110),
		"horn": Rect2(w * 0.5 + 200, h - 365, 190, 110),
	}
	queue_redraw()

func set_active(value: bool) -> void:
	if active == value:
		return
	active = value
	visible = value and not controls_hidden
	if not value:
		release_all()

func set_controls_hidden(value: bool) -> void:
	controls_hidden = value
	visible = active and not value
	if value:
		release_all()

func release_all() -> void:
	fingers.clear()
	Controls.clear_touch()
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		release_all()

func _input(event: InputEvent) -> void:
	if not active or controls_hidden or get_tree().paused:
		return
	if event is InputEventScreenTouch:
		var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		handle_touch(event.index, event.pressed and not event.canceled, point)
	elif event is InputEventScreenDrag and fingers.has(event.index):
		var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		move_finger(event.index, point)

func action_at(point: Vector2) -> String:
	for action: String in regions:
		if (regions[action] as Rect2).has_point(point):
			return action
	return ""

func handle_touch(index: int, down: bool, point: Vector2) -> void:
	if not down:
		fingers.erase(index)
		refresh_actions()
		return
	var action := action_at(point)
	if action in HELD_ACTIONS:
		fingers[index] = action
		refresh_actions()
	elif not action.is_empty():
		shortcut_requested.emit(action)

func move_finger(index: int, point: Vector2) -> void:
	var action := action_at(point)
	if action in HELD_ACTIONS:
		fingers[index] = action
	else:
		fingers[index] = ""
	refresh_actions()

func refresh_actions() -> void:
	for action: String in HELD_ACTIONS:
		Controls.set_touch_action(action, action in fingers.values())
	queue_redraw()

func _draw() -> void:
	for action: String in regions:
		var rect: Rect2 = regions[action]
		var held := action in HELD_ACTIONS
		var down := action in fingers.values()
		var center := rect.get_center()
		var radius := minf(rect.size.x, rect.size.y) * (0.47 if held else 0.43)
		# Una zona tattile generosa rimane attiva anche oltre il cerchio visibile.
		draw_circle(center, radius, Color(0.05, 0.10, 0.12, 0.30 if down else 0.19))
		draw_circle(center, radius * 0.82, Color(1, 1, 1, 0.16 if down else 0.05))
		draw_arc(center, radius, 0.0, TAU, 64, Color(1, 1, 1, 0.70 if down else 0.36), 3.0, true)
		draw_arc(center, radius * 0.80, 0.0, TAU, 64, Color(1, 1, 1, 0.16), 2.0, true)
		draw_set_transform(center, 0.0, Vector2.ONE * radius / 50.0)
		draw_symbol(action, Color(1, 1, 1, 0.95 if down else 0.76))
		draw_set_transform(Vector2.ZERO)

## Simboli vettoriali originali, leggibili anche senza testo sullo schermo.
func draw_symbol(action: String, color: Color) -> void:
	match action:
		"left", "right":
			var direction := -1.0 if action == "left" else 1.0
			draw_colored_polygon(PackedVector2Array([Vector2(direction * 21, 0), Vector2(-direction * 10, -22), Vector2(-direction * 10, 22)]), color)
		"accelerate":
			# Pedale lungo con intagli: distinto dal freno corto e largo.
			draw_colored_polygon(PackedVector2Array([Vector2(-12, -27), Vector2(9, -30), Vector2(14, 27), Vector2(-10, 29)]), color)
			for y in [-15.0, 0.0, 15.0]:
				draw_line(Vector2(-6, y), Vector2(8, y - 1), Color(0.16, 0.23, 0.24, color.a), 3.0, true)
		"brake":
			draw_colored_polygon(PackedVector2Array([Vector2(-25, -17), Vector2(25, -17), Vector2(22, 19), Vector2(-22, 19)]), color)
			for y in [-7.0, 5.0]:
				draw_line(Vector2(-16, y), Vector2(16, y), Color(0.16, 0.23, 0.24, color.a), 3.0, true)
		"reverse":
			var font := ThemeDB.fallback_font
			var width := font.get_string_size("R", HORIZONTAL_ALIGNMENT_LEFT, -1, 42).x
			var baseline := (font.get_ascent(42) - font.get_descent(42)) / 2.0
			draw_string(font, Vector2(-width / 2.0, baseline), "R", HORIZONTAL_ALIGNMENT_LEFT, -1, 42, color)
		"reset":
			draw_arc(Vector2.ZERO, 22, -PI * 0.35, PI * 1.15, 32, color, 4.0, true)
			draw_colored_polygon(PackedVector2Array([Vector2(-24, -22), Vector2(-27, -4), Vector2(-9, -9)]), color)
		"camera":
			draw_rect(Rect2(-25, -16, 50, 32), color, false, 4.0, true)
			draw_rect(Rect2(-15, -22, 17, 6), color)
			draw_arc(Vector2(2, 0), 9, 0, TAU, 28, color, 4.0, true)
		"lights":
			draw_arc(Vector2(-7, 0), 18, -PI / 2.0, PI / 2.0, 24, color, 4.0, true)
			draw_line(Vector2(-7, -18), Vector2(-7, 18), color, 4.0, true)
			for y in [-13.0, 0.0, 13.0]:
				draw_line(Vector2(17, y), Vector2(29, y + 4), color, 4.0, true)
		"horn":
			draw_colored_polygon(PackedVector2Array([Vector2(-24, -8), Vector2(-11, -8), Vector2(3, -19), Vector2(3, 19), Vector2(-11, 8), Vector2(-24, 8)]), color)
			draw_arc(Vector2(6, 0), 13, -0.8, 0.8, 16, color, 4.0, true)
			draw_arc(Vector2(6, 0), 23, -0.8, 0.8, 16, color, 4.0, true)
