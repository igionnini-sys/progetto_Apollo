extends CanvasLayer
## Filmato iniziale: audio originale, salto facoltativo e ritorno al menu.
signal finished

const VIDEO_PATH := "res://assets/Video/apollo_the_game_intro.ogv"
var stream_path: String = VIDEO_PATH
var music_level: float = 0.35
var active: bool = true
var video: VideoStreamPlayer
var skip_button: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	var background := ColorRect.new()
	background.color = Color.BLACK
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(background)
	video = VideoStreamPlayer.new()
	video.expand = true
	video.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	video.volume_db = -80.0 if music_level <= 0.0 else linear_to_db(music_level)
	background.add_child(video)
	skip_button = Button.new()
	skip_button.text = "Salta intro  ›"
	skip_button.add_theme_font_size_override("font_size", 25)
	skip_button.add_theme_color_override("font_color", Color("fffaf0"))
	skip_button.add_theme_color_override("font_hover_color", Color("ffd27a"))
	skip_button.add_theme_color_override("font_focus_color", Color("fffaf0"))
	var pill := StyleBoxFlat.new()
	pill.bg_color = Color(0.07, 0.17, 0.22, 0.82)
	pill.border_color = Color(1.0, 0.84, 0.50, 0.50)
	pill.set_border_width_all(2)
	pill.set_corner_radius_all(20)
	pill.content_margin_left = 22
	pill.content_margin_right = 22
	pill.content_margin_top = 10
	pill.content_margin_bottom = 10
	var pill_hover: StyleBoxFlat = pill.duplicate()
	pill_hover.bg_color = Color(0.12, 0.27, 0.33, 0.92)
	pill_hover.border_color = Color("ffd27a")
	var pill_focus := StyleBoxFlat.new()
	pill_focus.draw_center = false
	pill_focus.border_color = Color("ffd27a")
	pill_focus.set_border_width_all(3)
	pill_focus.set_corner_radius_all(22)
	pill_focus.set_expand_margin_all(3)
	skip_button.add_theme_stylebox_override("normal", pill)
	skip_button.add_theme_stylebox_override("hover", pill_hover)
	skip_button.add_theme_stylebox_override("pressed", pill_hover)
	skip_button.add_theme_stylebox_override("focus", pill_focus)
	skip_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	skip_button.offset_left = -250
	skip_button.offset_right = -36
	skip_button.offset_top = -94
	skip_button.offset_bottom = -36
	skip_button.pressed.connect(finish)
	background.add_child(skip_button)
	video.finished.connect(finish)
	if ResourceLoader.exists(stream_path):
		video.stream = load(stream_path)
	if video.stream == null:
		call_deferred("finish")
		return
	video.play()
	skip_button.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if active and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")) and not event.is_echo():
		get_viewport().set_input_as_handled()
		finish()

func finish() -> void:
	if not active:
		return
	active = false
	video.stop()
	hide()
	finished.emit()
	queue_free()
