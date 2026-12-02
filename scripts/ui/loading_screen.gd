extends CanvasLayer
## Resta sopra entrambe le scene durante il cambio di ambiente.

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 200
	var background := ColorRect.new()
	background.color = Color("173c43")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(background)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.add_child(center)
	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 20)
	center.add_child(content)

	var icon_center := CenterContainer.new()
	content.add_child(icon_center)
	var icon := TextureRect.new()
	icon.texture = preload("res://assets/apollo_icon.svg")
	icon.custom_minimum_size = Vector2(220, 220)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_center.add_child(icon)

	var title := Label.new()
	title.text = "APOLLO"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 54)
	title.add_theme_color_override("font_color", Color("ffd27a"))
	content.add_child(title)
	var message := Label.new()
	message.text = "Prepariamo il viaggio..."
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.add_theme_font_size_override("font_size", 30)
	message.add_theme_color_override("font_color", Color("e4efea"))
	content.add_child(message)
	var hint := Label.new()
	hint.text = "Apollo sta scaldando il motore"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 22)
	hint.add_theme_color_override("font_color", Color("a9ceca"))
	content.add_child(hint)

func finish_when_drawn() -> void:
	# Anche se la nuova scena apre un dialogo in pausa, la schermata si chiude.
	await get_tree().process_frame
	await get_tree().process_frame
	queue_free()
