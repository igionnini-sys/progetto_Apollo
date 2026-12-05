extends CanvasLayer
signal play_requested
signal exploration_requested
signal free_roam_requested
signal park_requested(id: String)
signal search_requested(index: int)
signal story_requested(id: String)
signal race_requested(id: String)
signal christmas_requested
signal wash_requested
signal dialogue_requested
signal resume_requested
signal restart_requested
signal menu_requested
signal quit_requested
var vehicle: CharacterBody3D
var mission: Node
var speed_label: Label
var mission_label: Label
var guidance_label: Label
var dialogue_label: Label
var overlay: ColorRect
var card: PanelContainer
var content: VBoxContainer
var speed_lines: Control
var status_label: Label
var hint_drive: Label
var hint_extra: Label
var hints_for_gamepad: bool = false
var elapsed: float = 0.0
var base: Control
var bold: FontVariation
var card_centered: bool = true
var card_layout: String = "center"
var menu_backdrop: ShaderMaterial
var touch_controls: Control
var driving_controls_toggle: Button
var dialogue_view_toggle: Button
var dialogue_advance_button: Button
var dialogue_progress: Label
var wash_targets: Control
var wash_finger := -1
var wash_mouse_down := false
var wash_gesture_step := -1
var submenu: String = ""
## Da dove si è aperto il menu delle impostazioni: serve per tornare al posto giusto dalla pagina dello schermo.
var settings_from_pause: bool = false
var default_focus: Control = null
const Controls = preload("res://scripts/utilities/controls.gd")
const Quality = preload("res://scripts/utilities/quality.gd")
const DisplayOptions = preload("res://scripts/utilities/display_options.gd")
const GraphicsLevels = preload("res://scripts/utilities/graphics_levels.gd")
const GOLD = Color("ffd27a")
const KEYBOARD_DRIVE := "WASD / Frecce  guida    SPAZIO  frena    R  riposiziona    ESC  pausa"
const KEYBOARD_EXTRA := "L  fari     H  clacson     C  visuale     Pag↑ / Pag↓  distanza telecamera"
const PAD_DRIVE := "RT / A  accelera    LT / B  retro    Stick  sterza    X  frena    Y  riposiziona    Start  pausa"
const PAD_EXTRA := "RB  fari     LB  clacson     R3  visuale     Stick destro ↑ ↓  distanza telecamera"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Controls.touch_mode = Controls.use_touch()
	Controls.clear_touch()
	var theme := build_theme()
	base = Control.new()
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base.theme = theme
	add_child(base)
	# Vignettatura leggera: incornicia la guida senza coprire l'interfaccia.
	var vignette := ColorRect.new()
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vignette_material := ShaderMaterial.new()
	vignette_material.shader = load("res://assets/shaders/vignette.gdshader")
	vignette.material = vignette_material
	base.add_child(vignette)
	speed_lines = Control.new()
	speed_lines.set_script(load("res://scripts/ui/speed_lines.gd"))
	base.add_child(speed_lines)
	var top := panel(base, Vector2(48, 38), Vector2(640, 150))
	var title := label(top, "APOLLO  /  AUTOLAVAGGIO" if "wash_mode" in mission else ("APOLLO  /  VOLPIANO" if mission.route_mode else "APOLLO  /  IL PRIMO GIRO"), 22, Color("eccb82"))
	title.tooltip_text = "Esplorazione geografica" if mission.route_mode else "Circuito di prova della Fase 1"
	mission_label = label(top, "", 31)
	mission_label.add_theme_font_override("font", bold)
	guidance_label = label(top, "", 22, Color("c1dcdb"))
	var meter := panel(base, Vector2(1560, 38), Vector2(312, 150))
	speed_label = label(meter, "0 km/h", 50)
	speed_label.add_theme_font_override("font", bold)
	status_label = label(meter, "ANDIAMO CON CALMA", 17, Color("eccb82"))
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size.x = 256
	if "christmas_mode" in mission:
		status_label.add_theme_font_size_override("font_size", 21)
	var bottom := panel(base, Vector2(48, 878), Vector2(1320, 152))
	dialogue_label = label(bottom, "Nonno: «Allacciamo le cinture e via!»", 28, Color("eccb82"))
	dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_label.custom_minimum_size.x = 1250
	hint_drive = label(bottom, KEYBOARD_DRIVE, 24)
	hint_extra = label(bottom, KEYBOARD_EXTRA, 21, Color("c1dcdb"))
	var pause := Button.new()
	pause.text = "Pausa  Ⅱ"
	# Senza focus: con il controller A accelera e non deve premere per errore "Pausa".
	pause.focus_mode = Control.FOCUS_NONE
	pause.position = Vector2(1670, 948)
	pause.size = Vector2(200, 70)
	base.add_child(pause)
	pause.pressed.connect(func(): get_parent().toggle_pause())
	if Controls.touch_mode:
		# Pannello superiore compatto: resta sempre a sinistra del pulsante "Nascondi comandi".
		mission_label.add_theme_font_size_override("font_size", 24)
		guidance_label.add_theme_font_size_override("font_size", 20)
		for top_line: Label in [title, mission_label, guidance_label]:
			top_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			top_line.custom_minimum_size.x = 584
		# Le istruzioni da tastiera lasciano spazio ai comandi e al dialogo senza sovrapporsi ai pedali.
		bottom.get_parent().position = Vector2(496, 892)
		dialogue_label.custom_minimum_size.x = 694
		hint_drive.hide()
		hint_extra.hide()
		bottom.get_parent().size = Vector2(750, 114)
		bottom.get_parent().add_theme_stylebox_override("panel", style(Color(0.06, 0.16, 0.21, 0.74)))
		pause.text = "Ⅱ"
		pause.tooltip_text = "Pausa"
		pause.position = Vector2(1764, 212)
		pause.size = Vector2(96, 96)
		pause.add_theme_font_size_override("font_size", 36)
		var pause_style := StyleBoxFlat.new()
		pause_style.bg_color = Color(0.06, 0.16, 0.21, 0.72)
		pause_style.border_color = Color(1.0, 0.86, 0.56, 0.76)
		pause_style.set_border_width_all(3)
		pause_style.set_corner_radius_all(48)
		pause_style.shadow_color = Color(0.0, 0.04, 0.07, 0.35)
		pause_style.shadow_size = 8
		pause.add_theme_stylebox_override("normal", pause_style)
		pause.add_theme_stylebox_override("hover", pause_style)
		var pause_pressed: StyleBoxFlat = pause_style.duplicate()
		pause_pressed.bg_color = Color(0.14, 0.32, 0.38, 0.88)
		pause.add_theme_stylebox_override("pressed", pause_pressed)
		pause.add_theme_stylebox_override("hover_pressed", pause_pressed)
		touch_controls = Control.new()
		touch_controls.name = "ComandiTouch"
		touch_controls.set_script(load("res://scripts/ui/touch_controls.gd"))
		base.add_child(touch_controls)
		touch_controls.set_active(false)
		touch_controls.shortcut_requested.connect(_touch_shortcut)
		driving_controls_toggle = Button.new()
		driving_controls_toggle.name = "VisibilitaComandi"
		driving_controls_toggle.text = "Nascondi comandi"
		driving_controls_toggle.position = Vector2(775, 45)
		driving_controls_toggle.size = Vector2(370, 82)
		driving_controls_toggle.focus_mode = Control.FOCUS_NONE
		driving_controls_toggle.add_theme_font_size_override("font_size", 27)
		base.add_child(driving_controls_toggle)
		driving_controls_toggle.pressed.connect(_toggle_driving_controls)
	overlay = ColorRect.new()
	overlay.color = Color(0.035, 0.105, 0.14, 0.80)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Lo sfondo dei menu sfoca la scena; l'alfa del colore regola sfocatura e velatura.
	var backdrop := ShaderMaterial.new()
	backdrop.shader = load("res://assets/shaders/menu_backdrop.gdshader")
	overlay.material = backdrop
	menu_backdrop = backdrop
	base.add_child(overlay)
	overlay.visibility_changed.connect(func():
		if not overlay.visible and is_instance_valid(get_parent()) and not get_parent().garage_active:
			set_gameplay_visible(true)
	)
	card = PanelContainer.new()
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	card.offset_left = -490
	card.offset_right = 490
	card.offset_top = -350
	card.offset_bottom = 350
	var card_style := style(Color(0.085, 0.205, 0.255, 0.96))
	card_style.border_color = Color(1.0, 0.84, 0.50, 0.65)
	card_style.set_border_width_all(3)
	card_style.set_corner_radius_all(30)
	card_style.shadow_color = Color(0.0, 0.04, 0.07, 0.46)
	card_style.shadow_size = 34
	card_style.shadow_offset = Vector2(0, 10)
	card_style.content_margin_left = 34
	card_style.content_margin_right = 34
	card_style.content_margin_top = 26
	card_style.content_margin_bottom = 26
	card.add_theme_stylebox_override("panel", card_style)
	overlay.add_child(card)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 20)
	card.add_child(content)
	dialogue_view_toggle = Button.new()
	dialogue_view_toggle.name = "VisibilitaDialogo"
	dialogue_view_toggle.text = "Nascondi testo"
	dialogue_view_toggle.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	dialogue_view_toggle.offset_left = -340
	dialogue_view_toggle.offset_right = -45
	dialogue_view_toggle.offset_top = 72
	dialogue_view_toggle.offset_bottom = 155 if Controls.touch_mode else 135
	dialogue_view_toggle.add_theme_font_size_override("font_size", 27 if Controls.touch_mode else 23)
	overlay.add_child(dialogue_view_toggle)
	dialogue_view_toggle.pressed.connect(_toggle_dialogue_view)
	dialogue_view_toggle.hide()
	show_menu()

func style(color: Color = Color(0.08, 0.19, 0.24, 0.84)) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = color
	result.set_corner_radius_all(24)
	result.border_color = Color(1.0, 0.95, 0.85, 0.16)
	result.set_border_width_all(2)
	result.shadow_color = Color(0.0, 0.05, 0.08, 0.3)
	result.shadow_size = 14
	result.shadow_offset = Vector2(0, 6)
	result.anti_aliasing = true
	result.content_margin_left = 28
	result.content_margin_right = 28
	result.content_margin_top = 22
	result.content_margin_bottom = 22
	return result

## Pulsante in rilievo: bordo inferiore più scuro che si schiaccia alla pressione.
func button_box(color: Color, depth: int = 6) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = color
	result.set_corner_radius_all(18)
	result.border_color = color.darkened(0.35)
	result.border_width_bottom = depth
	result.anti_aliasing = true
	result.content_margin_left = 18
	result.content_margin_right = 18
	result.content_margin_top = 10 + (6 - depth)
	result.content_margin_bottom = 10
	result.shadow_color = Color(0, 0, 0, 0.22)
	result.shadow_size = 6
	result.shadow_offset = Vector2(0, 4)
	return result

func paint_button(target: Button, color: Color) -> void:
	target.add_theme_stylebox_override("normal", button_box(color))
	target.add_theme_stylebox_override("hover", button_box(color.lightened(0.12)))
	target.add_theme_stylebox_override("pressed", button_box(color.darkened(0.08), 2))
	target.add_theme_stylebox_override("hover_pressed", button_box(color.darkened(0.08), 2))

func make_disc_icon(diameter: int, fill: Color, ring: Color) -> ImageTexture:
	var img := Image.create(diameter, diameter, false, Image.FORMAT_RGBA8)
	var center := Vector2(diameter - 1, diameter - 1) * 0.5
	var outer := diameter * 0.5 - 1.0
	var inner := outer - 3.0
	for y in diameter:
		for x in diameter:
			var d := Vector2(x, y).distance_to(center)
			var alpha := clampf(outer + 0.6 - d, 0.0, 1.0)
			if alpha <= 0.0:
				continue
			var mix_t := clampf(inner + 0.5 - d, 0.0, 1.0)
			var col := ring.lerp(fill, mix_t)
			col.a *= alpha
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)

func build_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 25
	bold = FontVariation.new()
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 0.7
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_corner_radius_all(20)
	focus.border_color = Color("fff6d6")
	focus.set_border_width_all(4)
	focus.set_expand_margin_all(5)
	focus.shadow_color = Color(1.0, 0.84, 0.42, 0.55)
	focus.shadow_size = 8
	focus.anti_aliasing = true
	var teal := Color("2f8c8f")
	theme.set_stylebox("normal", "Button", button_box(teal))
	theme.set_stylebox("hover", "Button", button_box(teal.lightened(0.12)))
	theme.set_stylebox("pressed", "Button", button_box(teal.darkened(0.08), 2))
	theme.set_stylebox("hover_pressed", "Button", button_box(teal.darkened(0.08), 2))
	theme.set_stylebox("disabled", "Button", button_box(Color("5d6f73")))
	theme.set_stylebox("focus", "Button", focus)
	theme.set_font("font", "Button", bold)
	theme.set_font_size("font_size", "Button", 25)
	for key in ["font_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
		theme.set_color(key, "Button", Color("fffaf0"))
	theme.set_color("font_pressed_color", "Button", Color("ffe7b0"))
	theme.set_constant("outline_size", "Button", 4)
	theme.set_color("font_outline_color", "Button", Color(0.05, 0.15, 0.18, 0.55))
	theme.set_color("font_shadow_color", "Label", Color(0.0, 0.05, 0.08, 0.45))
	theme.set_constant("shadow_offset_x", "Label", 0)
	theme.set_constant("shadow_offset_y", "Label", 2)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.04, 0.11, 0.14, 0.65)
	track.border_color = Color(1, 1, 1, 0.18)
	track.set_border_width_all(1)
	track.set_corner_radius_all(9)
	track.content_margin_top = 7
	track.content_margin_bottom = 7
	var filled := StyleBoxFlat.new()
	filled.bg_color = Color("f2a64a")
	filled.set_corner_radius_all(9)
	filled.content_margin_top = 7
	filled.content_margin_bottom = 7
	var filled_hi := filled.duplicate() as StyleBoxFlat
	filled_hi.bg_color = Color("ffbe6b")
	theme.set_stylebox("slider", "HSlider", track)
	theme.set_stylebox("grabber_area", "HSlider", filled)
	theme.set_stylebox("grabber_area_highlight", "HSlider", filled_hi)
	theme.set_stylebox("focus", "HSlider", focus)
	theme.set_icon("grabber", "HSlider", make_disc_icon(26, Color("fff8e7"), Color("d9872e")))
	theme.set_icon("grabber_highlight", "HSlider", make_disc_icon(28, Color("ffffff"), GOLD))
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.04, 0.11, 0.14, 0.72)
	bar_bg.border_color = Color(1, 1, 1, 0.20)
	bar_bg.set_border_width_all(1)
	bar_bg.set_corner_radius_all(9)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Color("f2a64a")
	bar_fill.set_corner_radius_all(9)
	theme.set_stylebox("background", "ProgressBar", bar_bg)
	theme.set_stylebox("fill", "ProgressBar", bar_fill)
	theme.set_stylebox("focus", "CheckButton", focus)
	var toggle_off := StyleBoxFlat.new()
	toggle_off.bg_color = Color(1, 1, 1, 0.06)
	toggle_off.border_color = Color(1, 1, 1, 0.14)
	toggle_off.set_border_width_all(1)
	toggle_off.set_corner_radius_all(14)
	toggle_off.content_margin_left = 18
	toggle_off.content_margin_right = 18
	toggle_off.content_margin_top = 8
	toggle_off.content_margin_bottom = 8
	var toggle_off_hover := toggle_off.duplicate() as StyleBoxFlat
	toggle_off_hover.bg_color = Color(1, 1, 1, 0.12)
	var toggle_on := toggle_off.duplicate() as StyleBoxFlat
	toggle_on.bg_color = Color(0.18, 0.45, 0.46, 0.58)
	toggle_on.border_color = Color(1.0, 0.84, 0.50, 0.48)
	var toggle_on_hover := toggle_on.duplicate() as StyleBoxFlat
	toggle_on_hover.bg_color = Color(0.22, 0.52, 0.53, 0.68)
	theme.set_stylebox("normal", "CheckButton", toggle_off)
	theme.set_stylebox("hover", "CheckButton", toggle_off_hover)
	theme.set_stylebox("pressed", "CheckButton", toggle_on)
	theme.set_stylebox("hover_pressed", "CheckButton", toggle_on_hover)
	theme.set_font("font", "CheckButton", ThemeDB.fallback_font)
	theme.set_font_size("font_size", "CheckButton", 23)
	theme.set_constant("outline_size", "CheckButton", 0)
	theme.set_color("font_color", "CheckButton", Color("e6ecea"))
	theme.set_color("font_hover_color", "CheckButton", Color("ffffff"))
	theme.set_color("font_focus_color", "CheckButton", Color("ffffff"))
	theme.set_color("font_pressed_color", "CheckButton", Color("fff8e6"))
	theme.set_color("font_hover_pressed_color", "CheckButton", Color("ffffff"))
	return theme

func panel(parent: Control, pos: Vector2, dimensions: Vector2) -> VBoxContainer:
	var box := PanelContainer.new()
	box.position = pos
	box.size = dimensions
	box.add_theme_stylebox_override("panel", style())
	parent.add_child(box)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 6)
	box.add_child(stack)
	return stack

func label(parent: Node, text: String, size: int, color: Color = Color("fff5df")) -> Label:
	var result := Label.new()
	result.text = text
	if Controls.touch_mode:
		result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.add_theme_font_size_override("font_size", size)
	result.add_theme_color_override("font_color", color)
	parent.add_child(result)
	return result

func button(text: String, callback: Callable, target: Node = null) -> Button:
	var result := Button.new()
	result.text = text
	result.custom_minimum_size = Vector2(0, 64)
	(content if target == null else target).add_child(result)
	result.pressed.connect(func():
		if is_instance_valid(get_parent().audio):
			get_parent().audio.click()
		callback.call()
	)
	if content.get_child_count() == 4:
		result.grab_focus()
	var lower := text.to_lower()
	if lower.begins_with("menu principale") or lower.begins_with("torna al menu") or lower == "indietro" or lower == "esci":
		paint_button(result, Color("4b616b"))
	elif (target == null and content.get_child_count() == 4) or text in ["Si parte!", "Continua", "Avanti", "Salva e torna"]:
		paint_button(result, Color("ee8a3c"))
	return result

func paint_christmas_button(target: Button) -> void:
	var base_red := Color("b42c33")
	for pair in [["normal", base_red, 6], ["hover", base_red.lightened(0.12), 6], ["pressed", base_red.darkened(0.10), 2], ["hover_pressed", base_red.darkened(0.10), 2]]:
		var box := button_box(pair[1], pair[2])
		box.border_color = Color("ffd27a")
		box.border_width_left = 2
		box.border_width_right = 2
		box.border_width_top = 2
		box.border_width_bottom = pair[2]
		target.add_theme_stylebox_override(pair[0], box)
	var deco := Control.new()
	deco.name = "DecoroNatale"
	deco.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deco.draw.connect(func():
		var w := deco.size.x
		var h := deco.size.y
		var snow := Color(1.0, 0.98, 0.94, 0.82)
		var gold := Color(1.0, 0.86, 0.46, 0.92)
		# Fiocchi di neve leggeri a sinistra e a destra del testo.
		for flake in [[Vector2(24.0, h * 0.46), 7.5], [Vector2(42.0, h * 0.28), 4.0], [Vector2(w - 26.0, h * 0.50), 7.5], [Vector2(w - 44.0, h * 0.70), 4.0]]:
			var c: Vector2 = flake[0]
			var r: float = flake[1]
			for k in 3:
				var a := float(k) * PI / 3.0
				var v := Vector2(cos(a), sin(a)) * r
				deco.draw_line(c - v, c + v, snow, 1.5, true)
		# Rametto di agrifoglio (due foglioline verdi + bacche rosse/oro) in basso a sinistra.
		var leaf_l := PackedVector2Array([Vector2(18, h - 12), Vector2(28, h - 18), Vector2(36, h - 10), Vector2(26, h - 7)])
		var leaf_r := PackedVector2Array([Vector2(36, h - 10), Vector2(46, h - 17), Vector2(54, h - 9), Vector2(44, h - 7)])
		deco.draw_colored_polygon(leaf_l, Color("2f8a4e"))
		deco.draw_colored_polygon(leaf_r, Color("3aa05b"))
		deco.draw_circle(Vector2(36, h - 11), 2.8, Color("ff5252"))
		deco.draw_circle(Vector2(32, h - 8), 2.3, Color("ffd27a"))
		# Stelline dorate a destra.
		for s_pos in [Vector2(w - 18.0, 14.0), Vector2(w - 36.0, 18.0)]:
			deco.draw_line(s_pos + Vector2(-4, 0), s_pos + Vector2(4, 0), gold, 1.6, true)
			deco.draw_line(s_pos + Vector2(0, -4), s_pos + Vector2(0, 4), gold, 1.6, true)
	)
	target.add_child(deco)

## Collega esplicitamente i vicini di focus per righe da 1 o 2 controlli (D-pad e stick del controller).
func wire_focus_grid(rows: Array) -> void:
	var valid_rows: Array = []
	for row in rows:
		var clean: Array[Control] = []
		for item in row:
			if item is Control and is_instance_valid(item) and item.focus_mode != Control.FOCUS_NONE:
				clean.append(item)
		if not clean.is_empty():
			valid_rows.append(clean)
	if valid_rows.is_empty():
		return
	var flat: Array[Control] = []
	for r in valid_rows.size():
		var row: Array[Control] = valid_rows[r]
		var prev_row: Array[Control] = valid_rows[(r - 1 + valid_rows.size()) % valid_rows.size()]
		var next_row: Array[Control] = valid_rows[(r + 1) % valid_rows.size()]
		for c in row.size():
			var ctrl: Control = row[c]
			flat.append(ctrl)
			var up_target: Control = prev_row[mini(c, prev_row.size() - 1)]
			var down_target: Control = next_row[mini(c, next_row.size() - 1)]
			ctrl.focus_neighbor_top = ctrl.get_path_to(up_target)
			ctrl.focus_neighbor_bottom = ctrl.get_path_to(down_target)
			if not ctrl is HSlider:
				if row.size() > 1:
					var left_target: Control = row[(c - 1 + row.size()) % row.size()]
					var right_target: Control = row[(c + 1) % row.size()]
					ctrl.focus_neighbor_left = ctrl.get_path_to(left_target)
					ctrl.focus_neighbor_right = ctrl.get_path_to(right_target)
				else:
					ctrl.focus_neighbor_left = ctrl.get_path_to(ctrl)
					ctrl.focus_neighbor_right = ctrl.get_path_to(ctrl)
	for i in flat.size():
		flat[i].focus_previous = flat[i].get_path_to(flat[(i - 1 + flat.size()) % flat.size()])
		flat[i].focus_next = flat[i].get_path_to(flat[(i + 1) % flat.size()])
	default_focus = flat[0]
	flat[0].grab_focus()

func clear_card(title: String, subtitle: String, eyebrow: String = "UN PICCOLO VIAGGIO, UNA GRANDE AVVENTURA") -> void:
	submenu = ""
	default_focus = null
	if is_instance_valid(wash_targets):
		wash_targets.get_parent().remove_child(wash_targets)
		wash_targets.queue_free()
		wash_targets = null
	if is_instance_valid(dialogue_view_toggle):
		dialogue_view_toggle.hide()
	card.show()
	overlay.material = menu_backdrop
	# Nasconde i pannelli di guida sotto la sfocatura del menu; tornano quando `overlay` si chiude.
	set_gameplay_visible(false)
	content.add_theme_constant_override("separation", 16)
	# Altezza adattata al contenuto, sempre centrata sullo schermo.
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.offset_left = -490
	card.offset_right = 490
	card.offset_top = 0
	card.offset_bottom = 0
	card_centered = true
	card_layout = "center"
	fit_card.call_deferred()
	overlay.color.a = 0.80
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	overlay.show()
	label(content, eyebrow, 19, Color("ffd27a"))
	var heading := label(content, title, 50, Color("fffaf0"))
	heading.add_theme_font_override("font", bold)
	heading.add_theme_constant_override("outline_size", 10)
	heading.add_theme_color_override("font_outline_color", Color(0.04, 0.12, 0.16, 0.8))
	var description := label(content, subtitle, 24, Color("e6f2f0"))
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.custom_minimum_size.x = 860
	var divider := StyleBoxFlat.new()
	divider.draw_center = false
	divider.border_color = Color(1.0, 0.84, 0.50, 0.22)
	divider.border_width_bottom = 2
	divider.content_margin_bottom = 10
	description.add_theme_stylebox_override("normal", divider)

func close_submenu() -> bool:
	if submenu == "":
		return false
	if submenu == "settings":
		if not get_parent().persist():
			(content.get_child(2) as Label).text = get_parent().save_store.last_error
			return true
	elif submenu == "display":
		if not get_parent().persist():
			(content.get_child(2) as Label).text = get_parent().save_store.last_error
			return true
		show_settings(settings_from_pause)
		return true
	elif submenu == "garage":
		get_parent().close_garage()
	show_menu()
	return true

func current_activity_name() -> String:
	var main: Node = get_parent()
	if main.selected_christmas:
		return "Missione 4 · Speciale Natale"
	if main.selected_wash:
		return "Missione 3 · L'autolavaggio di Apollo"
	if main.selected_race != "":
		return "Missione 2 · Le consegne di Gino"
	if main.selected_story != "":
		return "Missione 1 · Missione Scuola"
	if "free_roam_mode" in mission:
		return "Guida libera · Esplora Volpiano"
	if main.selected_park != "":
		return "Gita · " + str(mission.park_name)
	return "Circuito di prova"

func show_menu() -> void:
	var main: Node = get_parent()
	var resumable: bool = main.resume_ok
	var store: RefCounted = main.save_store
	if resumable:
		clear_card("APOLLO  ·  PAUSA", "In corso: %s.\nRiprendi il viaggio quando vuoi o scegli un'altra destinazione." % current_activity_name(), "PAUSA DI GIOCO")
	else:
		clear_card("APOLLO", "Scegli un'avventura o esplora liberamente Volpiano insieme al nonno e alla nipotina.")
	content.add_theme_constant_override("separation", 12)
	(content.get_child(1) as Label).add_theme_font_size_override("font_size", 52)
	var focus_rows: Array = []
	if resumable:
		var resume_btn := button("Riprendi", func(): resume_requested.emit())
		paint_button(resume_btn, Color("ee8a3c"))
		var restart_btn := button("Ricomincia", func(): restart_requested.emit())
		paint_button(restart_btn, Color("2f8c8f"))
		focus_rows.append([resume_btn])
		focus_rows.append([restart_btn])
	var row_12 := HBoxContainer.new()
	row_12.add_theme_constant_override("separation", 14)
	content.add_child(row_12)
	var m1 := button("Missione 1 - Missione Scuola", func():
		if main.selected_story == "school":
			play_requested.emit()
		else:
			story_requested.emit("school")
	, row_12)
	var m2 := button("Missione 2 - Le consegne di Gino", func(): race_requested.emit("level2_race"), row_12)
	var row_34 := HBoxContainer.new()
	row_34.add_theme_constant_override("separation", 14)
	content.add_child(row_34)
	var m3 := button("Missione 3 - L'autolavaggio di Apollo", func(): wash_requested.emit(), row_34)
	var m4 := button("Missione 4 - Speciale Natale", func(): christmas_requested.emit(), row_34)
	for m_btn: Button in [m1, m2, m3, m4]:
		m_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m_btn.custom_minimum_size = Vector2(440, 62)
		m_btn.add_theme_font_size_override("font_size", 23)
	# Colori coerenti per tutte le missioni ordinarie; tocco festivo per lo Speciale Natale.
	paint_button(m1, Color("2f8c8f"))
	paint_button(m2, Color("2f8c8f"))
	paint_button(m3, Color("2f8c8f"))
	paint_christmas_button(m4)
	focus_rows.append([m1, m2])
	focus_rows.append([m3, m4])
	if store != null:
		m1.tooltip_text = "Stelle raccolte: %d / 3" % store.journey_stars.school
		m2.tooltip_text = "Miglior risultato: %d / 3 stelle" % int(store.gino_results.get("best_stars", 0))
		m3.tooltip_text = "Completata ★" if "apollo_splendente" in store.achievements else "Raccogli l'occorrente e lava Apollo"
		m4.tooltip_text = "Completata ★" if "natale" in store.achievements else "Aiuta Babbo Natale a ritrovare i regali"
	var free_btn := button("Guida libera - Esplora Volpiano", func(): free_roam_requested.emit())
	free_btn.custom_minimum_size.y = 60
	paint_button(free_btn, Color("2a6f8f"))
	focus_rows.append([free_btn])
	var extras := HBoxContainer.new()
	extras.add_theme_constant_override("separation", 14)
	content.add_child(extras)
	var album_button := button("Il nostro album", show_collection, extras)
	var garage_button := button("Apollo da vicino", func(): main.show_garage(0), extras)
	for extra_btn: Button in [album_button, garage_button]:
		extra_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		extra_btn.custom_minimum_size = Vector2(440, 58)
		paint_button(extra_btn, Color("3b6472"))
	focus_rows.append([album_button, garage_button])
	var system_row := HBoxContainer.new()
	system_row.add_theme_constant_override("separation", 14)
	content.add_child(system_row)
	var settings_button := button("Impostazioni", func(): show_settings(resumable), system_row)
	var quit_button := button("Esci", func(): quit_requested.emit(), system_row)
	for sys_btn: Button in [settings_button, quit_button]:
		sys_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sys_btn.custom_minimum_size = Vector2(440, 56)
	paint_button(settings_button, Color("4a5f69"))
	paint_button(quit_button, Color("4a5f69"))
	focus_rows.append([settings_button, quit_button])
	wire_focus_grid(focus_rows)
	var notices: PackedStringArray = PackedStringArray()
	if store != null and (store.recovered or not store.last_error.is_empty()):
		notices.append("Recuperata la copia di sicurezza." if store.last_error.is_empty() else store.last_error)
	if store != null and "apollo_splendente" in store.achievements:
		notices.append("★ Adesivo sbloccato: Apollo Splendente")
	if not notices.is_empty():
		var notice_lbl := label(content, "   ·   ".join(notices), 19, Color("eccb82"))
		notice_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var input_hint := "Tocca i pulsanti per guidare" if Controls.touch_mode else ("Controller: RT/A accelera · LT/B retro · X frena · Y riposiziona · Start pausa" if Controls.gamepad else "Tastiera: WASD/Frecce guida · Spazio frena · R riposiziona · L fari · H clacson · Esc pausa")
	if mission.route_mode:
		input_hint += "  ·  © OpenStreetMap contributors (ODbL 1.0)"
	var footer_lbl := label(content, input_hint, 18, Color("b8d8d6"))
	footer_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func show_wash_question(wrong: bool = false) -> void:
	var entry: Dictionary = mission.current_question()
	var prompt: String = entry.question
	if wrong:
		prompt += "\nNon importa, rileggi con calma e riprova!"
	var children := ["Calimero", "Svelto", "Lindo", "Marsiglia"]
	clear_card("Indovinello di " + children[mission.stage], "Per ottenere: %s\n%s" % [entry.item, prompt], "INDOVINELLO  ·  TAPPA %d DI 4" % (mission.stage + 1))
	for i in entry.choices.size():
		var choice: int = i
		var answer_button := button(str(entry.choices[i]), func(): get_parent().answer_wash(choice))
		# Tutte le alternative hanno lo stesso aspetto; il bordo indica solo il focus.
		paint_button(answer_button, Color("2f8c8f"))
		if i == 0:
			answer_button.grab_focus()
	button("Menu principale", func(): menu_requested.emit())

func show_wash_obtained() -> void:
	clear_card("Ben fatto!", "Hai ottenuto: " + str(mission.collected.back()) + "!\nRaccolti %d / %d: " % [mission.collected.size(), mission.items.size()] + ", ".join(mission.collected))
	button("Continua", func(): get_parent().continue_wash_drive())
	button("Menu principale", func(): menu_requested.emit())

func show_wash_church_arrival() -> void:
	clear_card("La chiesa di Volpiano", "Siamo arrivati vicino alla chiesa! Con tutti gli oggetti raccolti possiamo preparare il nostro punto di lavaggio.")
	button("Prepariamo il lavaggio", func(): get_parent().begin_wash())
	button("Menu principale", func(): menu_requested.emit())
	park_layout()
	# Apollo e' fermo: senza i pannelli di guida la scena resta libera.
	set_gameplay_visible(false)

func show_wash_activity() -> void:
	var texts := [
		["Sapone", "Passa sulle zone segnate per insaponare Apollo.", "Insapona una zona"],
		["Spugna", "Strofina le macchie con la spugna.", "Strofina una zona"],
		["Acqua", "Passa sulle zone insaponate per risciacquarle.", "Sciacqua una zona"],
		["Asciugamano", "Asciuga le gocce per far brillare Apollo.", "Asciuga una zona"],
	]
	var main: Node = get_parent()
	var step: Array = texts[main.wash_step]
	var completed: int = main.wash_done.count(true)
	var instructions: String = step[1] + "\nTocca o trascina il dito sulle zone luminose."
	if main.wash_step == 1:
		for line: Dictionary in main.dialogue.lines.wash_scrub:
			instructions += "\n" + main.dialogue.format_line(line)
	clear_card(step[0], instructions)
	(content.get_child(0) as Label).text = "LAVAGGIO DI APOLLO  ·  %d / 4" % (main.wash_step + 1)
	label(content, "ZONE  %d / 5" % completed, 24, Color("bde5df"))
	var progress := ProgressBar.new()
	progress.max_value = 5
	progress.value = completed
	progress.show_percentage = false
	progress.custom_minimum_size.y = 18
	content.add_child(progress)
	button(step[2], func(): main.advance_wash())
	button("Menu principale", func(): menu_requested.emit())
	park_layout()
	set_gameplay_visible(false)
	show_wash_targets()

## Bersagli sovrapposti alle macchie 3D; il pulsante nel pannello resta disponibile per il controller.
func show_wash_targets() -> void:
	var main: Node = get_parent()
	wash_targets = Control.new()
	wash_targets.name = "BersagliMacchie"
	wash_targets.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wash_targets.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(wash_targets)
	for i in main.wash_visual.dirt.get_child_count():
		var spot: Node3D = main.wash_visual.dirt.get_child(i)
		if main.wash_done[i] or main.park_camera.is_position_behind(spot.global_position):
			continue
		var target := Control.new()
		target.set_script(load("res://scripts/ui/wash_target.gd"))
		target.stage = main.wash_step
		target.name = "Macchia%d" % (i + 1)
		target.set_meta("spot_index", i)
		target.mouse_filter = Control.MOUSE_FILTER_IGNORE
		target.size = Vector2(88, 88)
		var screen: Vector2 = main.park_camera.unproject_position(spot.global_position)
		target.position = overlay.get_global_transform_with_canvas().affine_inverse() * screen - target.size * 0.5
		wash_targets.add_child(target)

func _input(event: InputEvent) -> void:
	if overlay.visible and is_instance_valid(default_focus) and default_focus.is_visible_in_tree() and get_viewport().gui_get_focus_owner() == null:
		if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down") or event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
			default_focus.grab_focus()
			get_viewport().set_input_as_handled()
			return
	if not is_instance_valid(wash_targets) or not overlay.visible:
		wash_finger = -1
		wash_mouse_down = false
		return
	var main: Node = get_parent()
	var point := Vector2.ZERO
	var moving := false
	if event is InputEventScreenTouch:
		if event.pressed and wash_finger == -1:
			wash_finger = event.index
			wash_gesture_step = main.wash_step
			point = event.position
			moving = true
		elif not event.pressed and event.index == wash_finger:
			wash_finger = -1
	elif event is InputEventScreenDrag and event.index == wash_finger:
		point = event.position
		moving = true
	elif not Controls.touch_mode and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		wash_mouse_down = event.pressed
		if event.pressed:
			wash_gesture_step = main.wash_step
			point = event.position
			moving = true
	elif not Controls.touch_mode and event is InputEventMouseMotion and wash_mouse_down:
		point = event.position
		moving = true
	if not moving or wash_gesture_step != main.wash_step:
		return
	var local_point: Vector2 = overlay.get_global_transform_with_canvas().affine_inverse() * point
	for target: Control in wash_targets.get_children():
		if target.visible and local_point.distance_to(target.position + target.size * 0.5) <= 50.0:
			main.wash_area(int(target.get_meta("spot_index")))
			get_viewport().set_input_as_handled()
			return

## Mantiene i bersagli sulle macchie anche se la finestra cambia dimensione.
func update_wash_target_positions() -> void:
	var main: Node = get_parent()
	if not is_instance_valid(main.wash_visual) or not is_instance_valid(main.park_camera):
		return
	for target: Control in wash_targets.get_children():
		var spot: Node3D = main.wash_visual.dirt.get_child(int(target.get_meta("spot_index")))
		target.visible = not main.park_camera.is_position_behind(spot.global_position)
		if target.visible:
			var screen: Vector2 = main.park_camera.unproject_position(spot.global_position)
			target.position = overlay.get_global_transform_with_canvas().affine_inverse() * screen - target.size * 0.5

func show_wash_completed() -> void:
	var main: Node = get_parent()
	# Il nome viene dal profilo, come nelle altre battute; lo sblocco si annuncia solo la prima volta.
	var cheer: String = main.dialogue.format_line({"speaker": "granddaughter", "text": "Ce l'abbiamo fatta insieme!"})
	var sticker := "Hai sbloccato l'adesivo: Apollo Splendente!" if main.wash_sticker_new else "L'adesivo Apollo Splendente è già nel vostro album."
	clear_card("APOLLO SPLENDE!", cheer + "\n" + sticker)
	button("Un altro giro!", func(): restart_requested.emit())
	button("Menu principale", func(): menu_requested.emit())
	show_save_warning()
	park_layout()
	set_gameplay_visible(false)

func album_box(unlocked: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.18, 0.36, 0.39, 0.65) if unlocked else Color(1.0, 1.0, 1.0, 0.05)
	box.border_color = Color(1.0, 0.84, 0.50, 0.52) if unlocked else Color(1.0, 1.0, 1.0, 0.12)
	box.set_border_width_all(2 if unlocked else 1)
	box.set_corner_radius_all(16)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 12
	box.content_margin_bottom = 12
	return box

func show_collection() -> void:
	var store: RefCounted = get_parent().save_store
	var rewards: Array = get_tree().get_meta("apollo_story_rewards", [])
	var school_stars: int = int(store.journey_stars.school)
	var gino_stars: int = int(store.gino_results.get("best_stars", 0))
	var gino_best: float = float(store.gino_results.get("best_time", 0.0))
	var gained: Array = store.achievements
	clear_card("Il nostro album", "Stelle, record e traguardi restano con Apollo anche dopo la chiusura.", "COLLEZIONE E RICORDI")
	submenu = "album"
	content.add_theme_constant_override("separation", 14)
	var summary_row := HBoxContainer.new()
	summary_row.add_theme_constant_override("separation", 14)
	content.add_child(summary_row)
	var school_card := PanelContainer.new()
	school_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	school_card.add_theme_stylebox_override("panel", album_box("school" in rewards or school_stars > 0))
	summary_row.add_child(school_card)
	var school_col := VBoxContainer.new()
	school_col.add_theme_constant_override("separation", 4)
	school_card.add_child(school_col)
	label(school_col, "MISSIONE 1 · SCUOLA", 18, Color("eccb82"))
	label(school_col, "★".repeat(school_stars) + "☆".repeat(3 - school_stars) + "   %d / 3 stelle" % school_stars, 24, GOLD if school_stars > 0 else Color("c1dcdb"))
	label(school_col, ("★ Medaglia: Compagni di viaggio" if "school" in rewards else "☆ Medaglia: Compagni di viaggio"), 20, Color("fff5df") if "school" in rewards else Color("9ab5b8"))
	var gino_card := PanelContainer.new()
	gino_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gino_card.add_theme_stylebox_override("panel", album_box(gino_stars > 0))
	summary_row.add_child(gino_card)
	var gino_col := VBoxContainer.new()
	gino_col.add_theme_constant_override("separation", 4)
	gino_card.add_child(gino_col)
	label(gino_col, "MISSIONE 2 · CONSEGNE DI GINO", 18, Color("eccb82"))
	label(gino_col, "★".repeat(gino_stars) + "☆".repeat(3 - gino_stars) + "   %d / 3 stelle" % gino_stars, 24, GOLD if gino_stars > 0 else Color("c1dcdb"))
	label(gino_col, ("Miglior tempo: %s s" % decimal(gino_best)) if gino_best > 0.0 else "Completa tutte le consegne per il record", 20, Color("fff5df") if gino_best > 0.0 else Color("9ab5b8"))
	label(content, "TRAGUARDI SBLOCCATI  ·  %d / %d" % [gained.size(), store.ACHIEVEMENTS.size()], 21, Color("eccb82"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 10)
	content.add_child(grid)
	var items := [
		["wallet", "Portafoglio salvato", "Missione 1 · almeno 60%"],
		["all_money", "Nemmeno un centesimo perso", "Missione 1 · tutto il denaro"],
		["gino_helper", "Aiutante di Gino", "Missione 2 · 5 consegne su 5"],
		["gino_express", "Consegna lampo", "Missione 2 · 3 stelle nel tempo"],
		["apollo_splendente", "Adesivo Apollo Splendente", "Missione 3 · furgone pulito"],
		["natale", "Aiutante di Babbo Natale", "Missione 4 · regali ritrovati"],
	]
	for entry in items:
		var unlocked: bool = entry[0] in gained
		var tile := PanelContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.add_theme_stylebox_override("panel", album_box(unlocked))
		grid.add_child(tile)
		var box_col := VBoxContainer.new()
		box_col.add_theme_constant_override("separation", 2)
		tile.add_child(box_col)
		label(box_col, ("★  " if unlocked else "☆  ") + str(entry[1]), 22, GOLD if unlocked else Color("b4c9cb"))
		label(box_col, str(entry[2]), 17, Color("d8ecea") if unlocked else Color("88a3a7"))
	var back_btn := button("Torna al menu", show_menu)
	default_focus = back_btn
	back_btn.grab_focus()

func show_story_dialogue() -> void:
	var storyteller: Node = get_parent().dialogue
	clear_card("Speciale Natale" if get_parent().selected_christmas else ("L'autolavaggio di Apollo" if get_parent().selected_wash else ("Le consegne di Gino" if get_parent().selected_race != "" else "Missione Scuola")), storyteller.current_text)
	# Nelle cutscene la battuta non ha il filetto divisorio dei menu.
	(content.get_child(2) as Label).remove_theme_stylebox_override("normal")
	# Una riga di comandi evita che i pulsanti occupino metà dell'illustrazione.
	(content.get_child(1) as Label).hide()
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	content.add_child(actions)
	dialogue_progress = label(actions, "%d / %d" % [storyteller.index+1, storyteller.sequence.size()], 18, Color("c1dcdb"))
	dialogue_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dialogue_progress.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dialogue_advance_button = button("Si parte!" if get_parent().story_state in ["intro", "wash_intro", "christmas_intro"] and storyteller.index == storyteller.sequence.size()-1 else "Avanti", func(): dialogue_requested.emit(), actions)
	var menu_button := button("Menu principale", func(): menu_requested.emit(), actions)
	for action: Button in [dialogue_advance_button, menu_button]:
		action.custom_minimum_size = Vector2(200 if action == dialogue_advance_button else 235, 76 if Controls.touch_mode else 54)
		action.add_theme_font_size_override("font_size", 27 if Controls.touch_mode else 22)
	dialogue_advance_button.grab_focus()
	(content.get_child(2) as Label).add_theme_font_size_override("font_size", 32 if Controls.touch_mode else 28)
	content.add_theme_constant_override("separation", 6)
	if get_parent().cutscene.has_slides():
		set_gameplay_visible(false)
		# L'illustrazione copre i pannelli di guida ma resta sotto ai comandi del dialogo.
		# I titoli possono contenere i segnaposto della famiglia, come le battute.
		(content.get_child(0) as Label).text = storyteller.fill(str(get_parent().cutscene.scenes[get_parent().cutscene.scene_id].title))
		dialogue_progress.text = "Immagine %d / %d · %d / %d" % [get_parent().cutscene.current_shot + 1, get_parent().cutscene.shots.size(), storyteller.index + 1, storyteller.sequence.size()]
		var shot: Dictionary = get_parent().cutscene.shots[get_parent().cutscene.current_shot]
		if shot.get("dialogue_layout", "bottom") == "side":
			park_layout()
		else:
			slide_layout()
		overlay.material = null
		overlay.color.a = 0.0
	else:
		park_layout()
		if get_parent().selected_wash or get_parent().selected_christmas:
			set_gameplay_visible(false)
	dialogue_view_toggle.text = "Nascondi testo"
	dialogue_view_toggle.show()

func slide_layout() -> void:
	# Fascia in basso: lascia visibili i volti anche nelle immagini della cabina.
	card_centered = false
	card_layout = "slide"
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	card.offset_left = 300
	card.offset_right = -300
	card.offset_top = -230
	card.offset_bottom = -24
	content.add_theme_constant_override("separation", 6)
	for child in content.get_children():
		if child is Label:
			child.custom_minimum_size.x = 0
			child.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	(content.get_child(0) as Label).add_theme_font_size_override("font_size", 18)
	fit_slide_card.call_deferred()

func fit_slide_card() -> void:
	if card_layout != "slide" or not get_parent().cutscene.has_slides():
		return
	card.offset_left = 300
	card.offset_right = -300
	card.offset_bottom = -24
	# Il testo va misurato dopo che il contenitore ha applicato la nuova larghezza.
	await get_tree().process_frame
	if card_layout != "slide" or not get_parent().cutscene.has_slides():
		return
	card.offset_top = -24 - card.get_combined_minimum_size().y

func show_story_completed() -> void:
	var main: Node = get_parent()
	var new_rewards: Array = main.story_new_rewards
	var best_stars: int = main.save_store.journey_stars.school
	clear_card("MISSIONE COMPIUTA!", "Grazie Apollo! Anche oggi siamo arrivati a scuola!", "MISSIONE 1 COMPLETATA")
	label(content, "Stelle del viaggio: %d / 3  ·  Record: %d / 3" % [mission.collected_stars, best_stars], 28, Color("eccb82"))
	label(content, "Soldi ritrovati: € %s su %s" % [mission.euro(mission.money_cents), mission.euro(mission.money_total_cents)], 26, Color("ffd27a"))
	label(content, "Casse sfondate: %d / %d" % [mission.smashed_crates, mission.crates.size()], 22, Color("c1dcdb"))
	var result: String = mission.money_result()
	label(content, ("★ Portafoglio salvato" + ("  ·  nuovo traguardo!" if "wallet" in new_rewards else "")) if result != "lose" else "☆ Portafoglio da recuperare", 25, Color("eccb82"))
	label(content, ("★ Nemmeno un centesimo perso" + ("  ·  nuovo traguardo!" if "all_money" in new_rewards else "")) if result == "win" else "☆ Nemmeno un centesimo perso", 25, Color("eccb82"))
	label(content, "★ Compagni di viaggio" + ("  ·  nuova medaglia!" if "school" in new_rewards else ""), 26, Color("eccb82"))
	button("Missione 2 - Le consegne di Gino", func(): race_requested.emit("level2_race"))
	button("Un altro viaggio", func(): restart_requested.emit())
	button("Menu principale", func(): menu_requested.emit())
	show_save_warning()

func show_pause() -> void:
	show_menu()

func show_parks() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map/parks.json"))
	var count: int = get_parent().park_rewards().size()
	clear_card("Le gite di Apollo", "Scegli una gita con viaggio rapido.\nParcheggia e cerca la stella fra i giochi!\nStelle trovate: %d / %d · raccolta salvata" % [count, catalog.parks.size()], "ESPLORAZIONE DEI PARCHI")
	submenu = "parks"
	for park: Dictionary in catalog.parks:
		var id: String = park.id
		var found: bool = id in get_parent().park_rewards()
		button(("★  " if found else "☆  ") + str(park.name), func(): park_requested.emit(id))
	button("Indietro", show_menu)
	if count > 0:
		label(content, "★  Adesivo: Apollo Esploratore", 22, Color("eccb82"))
	label(content, "© OpenStreetMap contributors · ODbL 1.0", 18, Color("c1dcdb"))

func show_park_search(message: String = "La stella si è nascosta! Dove guardiamo? Nessuna fretta.") -> void:
	var hint: String = ["Indizio: cerca vicino alla discesa più divertente!", "Indizio: cerca dove si vola avanti e indietro!", "Indizio: cerca dove il nonno si riposa!"][get_parent().world.playground.hiding_place]
	clear_card("La Stella Perduta", message + "\n" + hint)
	button("Vicino allo scivolo", func(): search_requested.emit(0))
	button("Vicino all'altalena", func(): search_requested.emit(1))
	button("Vicino alla panchina", func(): search_requested.emit(2))
	button("Scegli un'altra gita", show_parks)
	label(content, "Apollo resta fermo fuori dal parco.", 20, Color("c1dcdb"))
	park_layout()

func show_park_reward() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map/parks.json"))
	clear_card("UNA STELLA PER APOLLO!", "Che bella scoperta!\nAdesivo sbloccato: Apollo Esploratore\nStelle della raccolta: %d / %d" % [get_parent().park_rewards().size(), catalog.parks.size()])
	var badge := label(content, "★  APOLLO ESPLORATORE", 28, Color("f2d392"))
	var badge_style := style()
	badge_style.bg_color = Color("426c66")
	badge_style.border_color = Color("d5bc88")
	badge_style.set_border_width_all(2)
	badge.add_theme_stylebox_override("normal", badge_style)
	button("Un altro parco!", show_parks)
	button("Rigioca questa gita", func(): restart_requested.emit())
	button("Menu principale", func(): menu_requested.emit())
	park_layout()
	show_save_warning()

func show_save_warning() -> void:
	if not get_parent().save_store.last_error.is_empty():
		var warning := label(content, get_parent().save_store.last_error, 20, Color("eccb82"))
		warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

## Ricalcola l'altezza della scheda dopo il cambio di contenuto.
func fit_card() -> void:
	if not card_centered:
		return
	card.offset_top = 0
	card.offset_bottom = 0
	card.reset_size()
	card.offset_top = -card.size.y / 2.0
	card.offset_bottom = card.size.y / 2.0

## Pannello laterale: larghezza fissa a destra, altezza adattata e centrata.
func fit_side_card() -> void:
	if card_layout != "side":
		return
	card.offset_top = 0
	card.offset_bottom = 0
	card.offset_left = -680
	card.offset_right = -30
	card.reset_size()
	card.offset_left = -30 - card.size.x
	card.offset_top = -card.size.y / 2.0
	card.offset_bottom = card.size.y / 2.0

func park_layout() -> void:
	card_centered = false
	card_layout = "side"
	card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	card.offset_left = -680
	card.offset_right = -30
	card.offset_top = -340
	card.offset_bottom = 340
	overlay.color.a = 0.15
	for child in content.get_children():
		if child is Label:
			child.custom_minimum_size.x = 540
			child.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	(content.get_child(1) as Label).add_theme_font_size_override("font_size", 38)
	fit_side_card.call_deferred()

## `record`: record della modalità del giro; negativo = record assoluto (chiamate senza modalità).
func show_delivery_result(stars: int, delivered: int, total: int, seconds: float = 0.0, par: float = 0.0, gained: Array = [], record: float = -1.0) -> void:
	var talk: String = get_parent().dialogue.current_text
	var heading := "TUTTO CONSEGNATO!" if delivered >= total else "CONSEGNE FATTE: %d SU %d" % [delivered, total]
	clear_card(heading, talk if talk != "" else "Grazie dell'aiuto! Gino è contentissimo.", "MISSIONE 2 COMPLETATA")
	label(content, "★".repeat(stars) + "☆".repeat(3 - stars), 54, GOLD)
	var results: Dictionary = get_parent().save_store.gino_results
	var best: float = float(results.best_time) if record < 0.0 else record
	label(content, "Tempo: %s s (per la terza stella: %d s)%s" % [decimal(seconds), roundi(par), ("  ·  Record: %s s" % decimal(best)) if best > 0.0 else ""], 24, Color("eccb82"))
	var best_stars: int = results.best_stars
	label(content, "Consegne: %d / %d  ·  Miglior risultato: %d %s" % [delivered, total, best_stars, "stella" if best_stars == 1 else "stelle"], 22, Color("c1dcdb"))
	if "gino_helper" in gained:
		label(content, "★ Aiutante di Gino  ·  nuovo traguardo!", 26, Color("eccb82"))
	if "gino_express" in gained:
		label(content, "★ Consegna lampo  ·  nuovo traguardo!", 26, Color("eccb82"))
	button("Missione 3 - L'autolavaggio di Apollo", func(): wash_requested.emit())
	button("Un altro giro di consegne!", func(): restart_requested.emit())
	button("Menu principale", func(): menu_requested.emit())
	show_save_warning()

## Numero con un decimale e la virgola, come si scrive in italiano: 95,3.
static func decimal(value: float) -> String:
	return ("%.1f" % value).replace(".", ",")

func show_christmas_completed() -> void:
	var main: Node = get_parent()
	var badge := "Hai ottenuto il traguardo: Aiutante di Babbo Natale!" if main.christmas_badge_new else "Il traguardo Aiutante di Babbo Natale è già nel vostro album."
	clear_card("BUON NATALE, APOLLO!", "Avete ritrovato i regali e la polvere di stelle: Babbo Natale può ripartire per le sue consegne!\nE per Apollo ci sono quattro gomme nuove con il fiocco.\n" + badge, "MISSIONE 4 COMPLETATA")
	button("Un altro giro di Natale!", func(): restart_requested.emit())
	button("Menu principale", func(): menu_requested.emit())
	show_save_warning()
	# Con la camera sul regalo il pannello va di lato, così le gomme e Babbo Natale restano visibili.
	if is_instance_valid(main.park_camera) and main.park_camera.current:
		park_layout()
		set_gameplay_visible(false)

func show_completed() -> void:
	clear_card("ESPLORAZIONE COMPLETATA!" if mission.route_mode else "GIRO COMPLETATO!", "Bravo pilota! Apollo è pronto per la prossima avventura.\nHai superato tutte le tappe e parcheggiato con cura.", "TRAGUARDO RAGGIUNTO")
	button("Un altro giro!", func(): restart_requested.emit())
	button("Menu principale", func(): menu_requested.emit())

func _process(delta: float) -> void:
	if is_instance_valid(wash_targets):
		update_wash_target_positions()
	if not is_instance_valid(vehicle):
		return
	if is_instance_valid(touch_controls):
		var driving_visible := not overlay.visible and not get_tree().paused
		touch_controls.set_active(driving_visible)
		driving_controls_toggle.visible = driving_visible
	if hints_for_gamepad != Controls.gamepad:
		hints_for_gamepad = Controls.gamepad
		hint_drive.text = PAD_DRIVE if hints_for_gamepad else KEYBOARD_DRIVE
		hint_extra.text = PAD_EXTRA if hints_for_gamepad else KEYBOARD_EXTRA
	speed_label.text = "%d km/h" % roundi(absf(vehicle.speed) * 3.6)
	var boosting: bool = vehicle.effects.is_boosting()
	speed_lines.intensity = 1.0 if boosting else (0.3 if vehicle.effects.draft_time > 0.0 else 0.0)
	if "christmas_mode" in mission:
		mission_label.text = "SPECIALE NATALE"
		status_label.text = "MANCANO\nPACCHI %d  ·  STELLE %d" % [mission.presents_total - mission.presents_collected, mission.stardust_total - mission.stardust_collected]
	elif "wash_mode" in mission:
		status_label.text = "OGGETTI  -  %d / %d" % [mission.collected.size(), mission.items.size()]
		mission_label.text = "L'AUTOLAVAGGIO DI APOLLO"
	elif "delivery_mode" in mission:
		status_label.text = "TURBO!" if boosting else ("SCIA · RISUCCHIO" if mission.player_drafting else mission.cargo_text())
		mission_label.text = "CONSEGNE  ·  %d / %d  ·  %d / %d m" % [mission.delivered_count(), mission.customers_total(),
			mini(roundi(mission.player_distance), roundi(mission.total_length())), roundi(mission.total_length())]
	elif mission.story_mode:
		var story_title := "SCUOLA" if Controls.touch_mode else "MISSIONE SCUOLA"
		mission_label.text = story_title + "  ·  ★ %d / 3" % mission.collected_stars
		mission_label.text += "  ·  € %s / %s" % [mission.euro(mission.money_cents), mission.euro(mission.money_total_cents)]
		status_label.text = "BANCONOTE  ·  %d / %d" % [mission.collected_bills, mission.bills.size()]
	elif mission.park_mode:
		mission_label.text = "GITA  ·  " + str(mission.park_name)
	elif "free_roam_mode" in mission:
		mission_label.text = "GUIDA LIBERA  ·  VOLPIANO"
		status_label.text = "ESPLORA CON CALMA"
	else:
		mission_label.text = "VOLPIANO  ·  %d / %d" % [mission.stage + 1, mission.points.size()] if mission.route_mode else "PROVA DI GUIDA  ·  %d / 4" % mini(mission.stage + 1, 4)
	guidance_label.text = mission.instructions()
	if "christmas_mode" in mission:
		var next: int = mission.next_pickup_index()
		var talker: Node = get_parent().dialogue
		if is_instance_valid(talker) and not talker.drive_text.is_empty():
			dialogue_label.text = talker.drive_text
		elif next < 0:
			dialogue_label.text = "Tutti raccolti! Babbo Natale vi aspetta a casa."
		else:
			var object_name := "un pacco" if mission.pickups[next].get_meta("present") else "una stella"
			dialogue_label.text = "Segui le frecce: il prossimo oggetto è %s." % object_name
	elif "wash_mode" in mission and not get_parent().dialogue.drive_text.is_empty():
		dialogue_label.text = get_parent().dialogue.drive_text
	elif mission.story_mode or "wash_mode" in mission:
		var save_error: String = get_parent().save_store.last_error if get_parent().save_store != null else ""
		dialogue_label.text = save_error if not save_error.is_empty() else (get_parent().dialogue.current_text if is_instance_valid(get_parent().dialogue) else "")
	elif "delivery_mode" in mission:
		var talker: Node = get_parent().dialogue
		dialogue_label.text = talker.current_text if is_instance_valid(talker) and talker.bark_active() else "Passa sulle cassette cadute da Gino · consegna entrando piano nel cerchio giallo · strisce azzurre = turbo"
	elif not get_tree().paused:
		elapsed += delta
		var lines := ["Nonno: «Allacciamo le cinture e via!»", "Nipotina: «Si parte con Apollo!»", "Nonno: «Piano piano, comandante. Ci godiamo il viaggio!»"]
		dialogue_label.text = lines[mini(int(elapsed / 7), 2)]

func _touch_shortcut(action: String) -> void:
	if get_tree().paused or not vehicle.enabled:
		return
	match action:
		"reset": vehicle.reset_vehicle()
		"lights": vehicle.lights_on = not vehicle.lights_on
		"camera": get_parent().camera_rig.alternate = not get_parent().camera_rig.alternate
		"horn": get_parent().audio.horn()

func _toggle_driving_controls() -> void:
	if not is_instance_valid(touch_controls):
		return
	touch_controls.set_controls_hidden(not touch_controls.controls_hidden)
	driving_controls_toggle.text = "Mostra comandi" if touch_controls.controls_hidden else "Nascondi comandi"

func _toggle_dialogue_view() -> void:
	card.visible = not card.visible
	dialogue_view_toggle.text = "Nascondi testo" if card.visible else "Mostra testo"
	if card.visible and is_instance_valid(dialogue_advance_button):
		dialogue_advance_button.grab_focus()
	else:
		dialogue_view_toggle.grab_focus()

func show_settings(from_pause: bool = false) -> void:
	clear_card("Viaggiamo a modo tuo", "Regola audio, visuale e stile di guida. I cambiamenti si applicano subito.", "IMPOSTAZIONI DI GIOCO")
	submenu = "settings"
	content.add_theme_constant_override("separation", 12)
	(content.get_child(1) as Label).add_theme_font_size_override("font_size", 42)
	var settings: Dictionary = get_parent().save_store.settings
	setting_slider("Musica", "music", 0, 1, 0.05)
	setting_slider("Effetti e motore", "effects", 0, 1, 0.05)
	setting_slider("Reattività camera", "camera", 1, 6, 0.5)
	# Il livello grafico (Bassa … Ultra) è nella pagina «Grafica e schermo»; le ombre restano un interruttore a parte.
	var toggles := [["gentle", "Guida tranquilla · massimo 36 km/h"], ["reduced_motion", "Movimenti ridotti · camera e giochi"], ["shadows", "Ombre del sole"]]
	toggles.append(["show_fps", "Contatore FPS · in alto sullo schermo"])
	var toggle_buttons: Array = []
	for pair in toggles:
		var key: String = pair[0]
		var toggle := CheckButton.new()
		toggle.text = pair[1]
		toggle.custom_minimum_size.y = 46
		toggle.button_pressed = settings[key]
		content.add_child(toggle)
		toggle_buttons.append(toggle)
		toggle.toggled.connect(func(value: bool):
			settings[key] = value
			get_parent().apply_settings()
		)
	var assist_button := Button.new()
	assist_button.custom_minimum_size.y = 52
	paint_button(assist_button, Color("355c6c"))
	var assist_names := ["Più aiuto", "Normale", "Sfida"]
	var refresh_assist := func():
		assist_button.text = "‹   Aiuto con Gino: " + assist_names[roundi(float(settings.race_assist) * 2.0)] + "   ›"
	refresh_assist.call()
	assist_button.pressed.connect(func():
		if is_instance_valid(get_parent().audio):
			get_parent().audio.click()
		settings.race_assist = float((roundi(float(settings.race_assist) * 2.0) + 1) % 3) / 2.0
		refresh_assist.call()
		get_parent().apply_settings()
	)
	content.add_child(assist_button)
	var display_button := Button.new()
	display_button.custom_minimum_size.y = 52
	display_button.text = ("Schermo, risoluzione e upscaling" if Quality.mobile() else "Qualità grafica, schermo e risoluzione") + "   ›"
	paint_button(display_button, Color("355c6c"))
	display_button.pressed.connect(func():
		if is_instance_valid(get_parent().audio):
			get_parent().audio.click()
		show_display_settings(from_pause)
	)
	content.add_child(display_button)
	var save_btn := button("Salva e torna", func():
		if get_parent().persist():
			if from_pause:
				show_pause()
			else:
				show_menu()
		else:
			(content.get_child(2) as Label).text = get_parent().save_store.last_error
	)
	var settings_rows: Array = []
	for i in range(3, 6):
		settings_rows.append([content.get_child(i).get_child(1)])
	for toggle in toggle_buttons:
		settings_rows.append([toggle])
	settings_rows.append([assist_button])
	settings_rows.append([display_button])
	settings_rows.append([save_btn])
	wire_focus_grid(settings_rows)

## Schermo intero, risoluzione e upscaling. Il computer può scegliere la finestra; su Android resta la risoluzione 3D.
func show_display_settings(from_pause: bool = false) -> void:
	var subtitle := "Schermo intero, risoluzione e upscaling." if Quality.mobile() else "Qualità grafica, schermo intero, risoluzione e upscaling."
	clear_card("Schermo e grafica", subtitle + " I cambiamenti si applicano subito.", "IMPOSTAZIONI DI GIOCO")
	submenu = "display"
	settings_from_pause = from_pause
	content.add_theme_constant_override("separation", 12)
	(content.get_child(1) as Label).add_theme_font_size_override("font_size", 42)
	var main: Node = get_parent()
	var settings: Dictionary = main.save_store.settings
	var screen: Vector2i = DisplayServer.screen_get_size(get_window().current_screen)
	var rows: Array = []
	var info := Label.new()
	var refresh_info := func():
		info.text = Quality.summary(get_window().size, int(settings.resolution), int(settings.upscaler))
		if settings.adaptive:
			info.text += "\n" + Quality.adaptive_summary(get_window().size, int(settings.resolution))
	# Livello grafico: solo sul computer (sui dispositivi mobili il profilo leggero è unico).
	if not Quality.mobile():
		var graphics_button := Button.new()
		graphics_button.custom_minimum_size.y = 52
		paint_button(graphics_button, Color("355c6c"))
		var graphics_info := Label.new()
		var refresh_graphics := func():
			graphics_button.text = "‹   Qualità grafica: " + GraphicsLevels.label(int(settings.graphics)) + "   ›"
			graphics_info.text = GraphicsLevels.describe(int(settings.graphics))
		graphics_button.tooltip_text = "Bassa, Media, Alta o Ultra: ombre, occlusione ambientale, luce riflessa, antialiasing e dettaglio delle superfici"
		graphics_button.pressed.connect(func():
			if is_instance_valid(main.audio):
				main.audio.click()
			settings.graphics = (int(settings.graphics) + 1) % GraphicsLevels.NAMES.size()
			refresh_graphics.call()
			main.apply_settings()
		)
		content.add_child(graphics_button)
		rows.append([graphics_button])
		graphics_info.add_theme_font_size_override("font_size", 21)
		graphics_info.add_theme_color_override("font_color", Color("c1dcdb"))
		graphics_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		graphics_info.custom_minimum_size.x = 860
		content.add_child(graphics_info)
		refresh_graphics.call()
	if DisplayOptions.can_change_window():
		var fullscreen := CheckButton.new()
		fullscreen.text = "Schermo intero"
		fullscreen.custom_minimum_size.y = 46
		fullscreen.button_pressed = settings.fullscreen
		content.add_child(fullscreen)
		rows.append([fullscreen])
		fullscreen.toggled.connect(func(value: bool):
			settings.fullscreen = value
			main.apply_settings()
			# La finestra cambia dimensione dopo qualche istante: la frase si aggiorna quando è pronta.
			await get_tree().create_timer(0.4).timeout
			if submenu == "display" and is_instance_valid(info):
				refresh_info.call()
		)
	var resolution_button := Button.new()
	resolution_button.custom_minimum_size.y = 52
	paint_button(resolution_button, Color("355c6c"))
	var refresh_resolution := func():
		resolution_button.text = "‹   Risoluzione: " + DisplayOptions.label(int(settings.resolution), screen) + "   ›"
	refresh_resolution.call()
	resolution_button.tooltip_text = "In finestra cambia la dimensione della finestra; in schermo intero il 3D viene disegnato a questa risoluzione"
	resolution_button.pressed.connect(func():
		if is_instance_valid(main.audio):
			main.audio.click()
		settings.resolution = DisplayOptions.step(int(settings.resolution), screen)
		refresh_resolution.call()
		main.apply_settings()
		await get_tree().create_timer(0.3).timeout
		if submenu == "display" and is_instance_valid(info):
			refresh_info.call()
	)
	content.add_child(resolution_button)
	rows.append([resolution_button])
	var upscalers := Quality.available_upscalers()
	if upscalers.size() > 1:
		var upscaler_button := Button.new()
		upscaler_button.custom_minimum_size.y = 52
		paint_button(upscaler_button, Color("355c6c"))
		var refresh_upscaler := func():
			upscaler_button.text = "‹   Upscaling: " + Quality.UPSCALER_NAMES[int(settings.upscaler)] + "   ›"
		refresh_upscaler.call()
		upscaler_button.tooltip_text = "Come si ingrandisce il 3D quando è disegnato a una risoluzione più bassa dello schermo · FSR 2.2 è il più nitido ma può lasciare scie sugli oggetti in movimento"
		upscaler_button.pressed.connect(func():
			if is_instance_valid(main.audio):
				main.audio.click()
			var position: int = upscalers.find(int(settings.upscaler))
			settings.upscaler = upscalers[(position + 1) % upscalers.size()]
			refresh_upscaler.call()
			main.apply_settings()
			refresh_info.call()
		)
		content.add_child(upscaler_button)
		rows.append([upscaler_button])
	var adaptive := CheckButton.new()
	adaptive.text = "Risoluzione adattiva · il 3D si abbassa da solo se gli FPS calano"
	adaptive.custom_minimum_size.y = 46
	adaptive.button_pressed = settings.adaptive
	content.add_child(adaptive)
	rows.append([adaptive])
	adaptive.toggled.connect(func(value: bool):
		settings.adaptive = value
		main.apply_settings()
		refresh_info.call()
	)
	info.add_theme_font_size_override("font_size", 21)
	info.add_theme_color_override("font_color", Color("c1dcdb"))
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size.x = 860
	content.add_child(info)
	refresh_info.call()
	var note := "Il filtro bilineare è l'unico disponibile con OpenGL (Android e PC senza Vulkan): FSR richiede Vulkan o Direct3D 12." if upscalers.size() <= 1 else "FSR 1.0 è nitido e leggero; FSR 2.2 è più nitido ma può lasciare scie sugli oggetti in movimento."
	var hint := label(content, note, 19, Color("a9c6c4"))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = 860
	var back := button("Indietro", func():
		if main.persist():
			show_settings(settings_from_pause)
		else:
			(content.get_child(2) as Label).text = main.save_store.last_error
	)
	rows.append([back])
	wire_focus_grid(rows)
	# I testi a capo trovano la loro altezza solo dopo il primo disegno: la scheda si ricalcola un fotogramma dopo.
	get_tree().process_frame.connect(fit_card, CONNECT_ONE_SHOT)

func setting_slider(title: String, key: String, minimum: float, maximum: float, increment: float) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	content.add_child(row)
	var caption := label(row, title, 23)
	caption.custom_minimum_size.x = 250
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = increment
	slider.value = get_parent().save_store.settings[key]
	slider.custom_minimum_size = Vector2(340, 42)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.tooltip_text = title + " · usa anche le frecce o il controller"
	row.add_child(slider)
	var readout := label(row, "", 23, GOLD)
	readout.custom_minimum_size.x = 84
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var display := func(value: float): readout.text = str(snappedf(value, 0.1)) if key == "camera" else "%d%%" % roundi(value * 100)
	display.call(slider.value)
	slider.value_changed.connect(func(value: float):
		get_parent().save_store.settings[key] = value
		get_parent().apply_settings()
		display.call(value)
	)

func show_garage(view_index: int = 0) -> void:
	clear_card("Il nostro Apollo", "FIAT Ducato · 2010 · X250 L2H2\n2.2 MultiJet · 100 PS / 74 kW · 4HV Euro 4\nLunghezza 5,41 m · Passo 3,45 m · H 2,52 m", "LA VETRINA DI APOLLO")
	submenu = "garage"
	content.add_theme_constant_override("separation", 12)
	var views := ["Vista anteriore", "Fianco e porta scorrevole", "Vista posteriore"]
	var garage_rows: Array = []
	var active_btn: Button = null
	for i in views.size():
		var idx := i
		var view_btn := button(views[i], func(): get_parent().show_garage(idx))
		paint_button(view_btn, Color("ee8a3c") if i == view_index else Color("2f8c8f"))
		garage_rows.append([view_btn])
		if i == view_index:
			active_btn = view_btn
	label(content, "Modello 3D con materiali realistici", 19, Color("eccb82"))
	label(content, "Base: 2014 Fiat Ducato / razor24 (CC BY 4.0) · Adattamento APOLLO: X250 L2H2", 16, Color("b8ccd0"))
	var license_btn := button("Autore e licenza del modello", func(): OS.shell_open("https://sketchfab.com/3d-models/8a651ad182414bb0a8b6c6d8d5bd7c01"))
	license_btn.custom_minimum_size.y = 50
	license_btn.add_theme_font_size_override("font_size", 21)
	paint_button(license_btn, Color("385965"))
	garage_rows.append([license_btn])
	var back_btn := button("Torna al menu", func():
		get_parent().close_garage()
		show_menu()
	)
	garage_rows.append([back_btn])
	wire_focus_grid(garage_rows)
	if active_btn != null:
		default_focus = active_btn
		active_btn.grab_focus()
	park_layout()
	set_gameplay_visible(false)

func set_gameplay_visible(value: bool) -> void:
	for child in base.get_children():
		if child != overlay and child != touch_controls and child is CanvasItem:
			child.visible = value
