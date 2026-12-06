extends CanvasLayer
## Resta sopra entrambe le scene durante il cambio di ambiente.

const ChristmasLoadingBackground = preload("res://scripts/ui/christmas_loading_background.gd")
var christmas: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 200
	var background := ColorRect.new()
	background.color = Color("08192d") if christmas else Color("0e262e")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(background)
	if christmas:
		var decorations := ChristmasLoadingBackground.new()
		decorations.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		decorations.mouse_filter = Control.MOUSE_FILTER_IGNORE
		background.add_child(decorations)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.add_child(center)
	var frame := PanelContainer.new()
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = Color("12352f") if christmas else Color(0.10, 0.23, 0.28, 0.96)
	frame_style.border_color = Color("e9bd67") if christmas else Color(1.0, 0.83, 0.49, 0.62)
	frame_style.set_border_width_all(3)
	frame_style.set_corner_radius_all(32)
	frame_style.shadow_color = Color(0.0, 0.04, 0.07, 0.45)
	frame_style.shadow_size = 32
	frame_style.shadow_offset = Vector2(0, 10)
	frame_style.content_margin_left = 64
	frame_style.content_margin_right = 64
	frame_style.content_margin_top = 44
	frame_style.content_margin_bottom = 44
	frame.add_theme_stylebox_override("panel", frame_style)
	center.add_child(frame)
	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 14)
	frame.add_child(content)

	var icon_center := CenterContainer.new()
	content.add_child(icon_center)
	var icon := TextureRect.new()
	icon.texture = preload("res://assets/apollo_icon.svg")
	icon.custom_minimum_size = Vector2(190, 190)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_center.add_child(icon)

	var bold := FontVariation.new()
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 0.7
	var eyebrow := Label.new()
	eyebrow.text = "UNA NOTTE MAGICA" if christmas else "UN PICCOLO VIAGGIO, UNA GRANDE AVVENTURA"
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eyebrow.add_theme_font_size_override("font_size", 18)
	eyebrow.add_theme_color_override("font_color", Color("eccb82"))
	content.add_child(eyebrow)
	var title := Label.new()
	title.text = "SPECIALE NATALE" if christmas else "APOLLO"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", bold)
	title.add_theme_font_size_override("font_size", 54)
	title.add_theme_color_override("font_color", Color("fffaf0"))
	content.add_child(title)
	var message := Label.new()
	message.text = "Prepariamo la magia…" if christmas else "Prepariamo il viaggio…"
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.add_theme_font_size_override("font_size", 28)
	message.add_theme_color_override("font_color", Color("ffd27a"))
	content.add_child(message)
	var hint := Label.new()
	hint.text = "Apollo si prepara ad aiutare Babbo Natale" if christmas else "Apollo sta scaldando il motore per partire"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 21)
	hint.add_theme_color_override("font_color", Color("b8d8d6"))
	content.add_child(hint)

func finish_when_drawn() -> void:
	# Anche se la nuova scena apre un dialogo in pausa, la schermata si chiude.
	await get_tree().process_frame
	await get_tree().process_frame
	queue_free()
