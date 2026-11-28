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
	skip_button.add_theme_font_size_override("font_size", 26)
	skip_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	skip_button.offset_left = -230
	skip_button.offset_right = -35
	skip_button.offset_top = -90
	skip_button.offset_bottom = -35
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
