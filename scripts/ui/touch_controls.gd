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
	# Comandi principali più grandi e comodi per i pollici; tasti secondari ai lati, lasciando libero Apollo al centro.
	regions = {
		"left": Rect2(32, h - 252, 214, 214),
		"right": Rect2(266, h - 252, 214, 214),
		"reverse": Rect2(w - 654, h - 222, 166, 166),
		"brake": Rect2(w - 468, h - 244, 198, 198),
		"accelerate": Rect2(w - 246, h - 256, 218, 218),
		"reset": Rect2(36, h - 404, 126, 126),
		"camera": Rect2(180, h - 404, 126, 126),
		"lights": Rect2(w - 306, h - 404, 126, 126),
		"horn": Rect2(w - 162, h - 404, 126, 126),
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

func button_tint(action: String) -> Color:
	match action:
		"accelerate": return Color("1e7a5a")
		"brake": return Color("a13636")
		"reverse": return Color("9d6b2b")
		"left", "right": return Color("143944")
		_: return Color("102c36")

func button_ring(action: String) -> Color:
	match action:
		"accelerate": return Color("7cf2bd")
		"brake": return Color("ff9e9e")
		"reverse": return Color("ffd27a")
		"left", "right": return Color("d8f3f0")
		_: return Color("ebd49b")

func shortcut_label(action: String) -> String:
	match action:
		"reset": return "Reset"
		"camera": return "Vista"
		"lights": return "Fari"
		"horn": return "Clacson"
		_: return ""

func _draw() -> void:
	var font := ThemeDB.fallback_font
	for action: String in regions:
		var rect: Rect2 = regions[action]
		var held := action in HELD_ACTIONS
		var down := action in fingers.values()
		var center := rect.get_center()
		var radius := minf(rect.size.x, rect.size.y) * (0.47 if held else 0.46)
		var base_col := button_tint(action)
		var ring_col := button_ring(action)
		# Ombra morbida sotto il pulsante per staccarlo dall'asfalto chiaro e dal furgone.
		draw_circle(center + Vector2(0, 5), radius + 2.0, Color(0.0, 0.04, 0.07, 0.34))
		draw_circle(center, radius, Color(base_col.r, base_col.g, base_col.b, 0.86 if down else 0.62))
		draw_circle(center, radius * 0.84, Color(1, 1, 1, 0.20 if down else 0.08))
		draw_arc(center, radius, 0.0, TAU, 64, Color(ring_col.r, ring_col.g, ring_col.b, 0.96 if down else 0.72), 4.0 if held else 3.0, true)
		draw_arc(center, radius * 0.84, 0.0, TAU, 64, Color(1, 1, 1, 0.24 if down else 0.14), 2.0, true)
		var icon_center := center if held else center + Vector2(0, -10.0)
		var icon_scale := (radius / 50.0) if held else (radius / 64.0)
		draw_set_transform(icon_center, 0.0, Vector2.ONE * icon_scale)
		draw_symbol(action, Color("fffaf0") if down else Color(1, 1, 1, 0.94))
		draw_set_transform(Vector2.ZERO)
		if not held:
			var caption := shortcut_label(action)
			var fsize := 18
			var tw := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
			draw_string(font, Vector2(center.x - tw * 0.5, center.y + radius * 0.62), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color("fff5df"))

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
