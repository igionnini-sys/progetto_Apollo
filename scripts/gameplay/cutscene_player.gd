extends Node
## Cutscene 3D economiche: una Camera3D che scorre su "binari" (posizione e sguardo interpolati) definiti nei dati.
## Le inquadrature sono relative a un'àncora (Transform3D) fornita da chi avvia la scena, per esempio Apollo o Gino:
## x = destra, y = alto, -z = davanti all'àncora. Nessuna animazione di personaggi, nessuna fisica.
##
## Modalità:
##  - "lines": la scena segue le battute; ogni inquadratura ha "from_line" e cambia quando il dialogo raggiunge quella riga.
##  - "timed": le inquadrature si susseguono da sole, ognuna per la sua "duration" (secondi).
## Con "Movimenti ridotti" la camera resta ferma sul punto di partenza di ogni inquadratura.
signal shot_started(index: int)
signal finished

const FILES := ["res://data/cutscenes/level1.json", "res://data/cutscenes/level2.json", "res://data/cutscenes/level3.json", "res://data/cutscenes/level4.json"]
const BAR_HEIGHT := 0.07

var camera: Camera3D
var scenes: Dictionary = {}
var shots: Array = []
var anchors: Dictionary = {}
var mode: String = "lines"
var reduced_motion: bool = false
var current_shot: int = -1
var scene_id: String = ""
var active: bool = false
var _pan: Tween
var _chain: Tween
var _bars: CanvasLayer
var _bar_nodes: Array[ColorRect] = []
var slide: TextureRect
var previous_slide: TextureRect
var _slide_fade: Tween
var _slide_textures: Dictionary = {}
var illustrations: bool = true

func has_slides() -> bool:
	return is_instance_valid(slide) and slide.visible

static func load_library() -> Dictionary:
	var library: Dictionary = {}
	for path: String in FILES:
		if FileAccess.file_exists(path):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if parsed is Dictionary:
				library.merge(parsed)
	return library

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	scenes = load_library()

func has_scene(id: String) -> bool:
	return scenes.has(id)

func lines_count(id: String) -> int:
	return int(scenes[id].get("lines", 0)) if scenes.has(id) else 0

## Avvia la scena `id`. `anchor_set` associa i nomi usati nei dati a un Transform3D globale.
func play(id: String, anchor_set: Dictionary, reduced: bool = false, illustrated: bool = true) -> bool:
	stop()
	if not scenes.has(id):
		push_warning("Cutscene sconosciuta: " + id)
		return false
	var data: Dictionary = scenes[id]
	scene_id = id
	shots = data.shots
	mode = str(data.get("mode", "lines"))
	anchors = anchor_set
	reduced_motion = reduced
	illustrations = illustrated
	camera = Camera3D.new()
	camera.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(camera)
	camera.current = true
	_make_bars()
	active = true
	current_shot = -1
	if mode == "timed":
		_chain = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		for i in shots.size():
			_chain.tween_callback(_begin_shot.bind(i))
			_chain.tween_interval(float(shots[i].get("duration", 4.0)))
		_chain.tween_callback(func(): finished.emit())
	else:
		show_line(0)
	return true

## Modalità "lines": mostra l'inquadratura prevista per la riga di dialogo `line`.
func show_line(line: int) -> void:
	if not active or mode != "lines":
		return
	var wanted := 0
	for i in shots.size():
		if int(shots[i].get("from_line", 0)) <= line:
			wanted = i
	if wanted != current_shot:
		_begin_shot(wanted)

func stop() -> void:
	active = false
	current_shot = -1
	for t: Tween in [_pan, _chain]:
		if t:
			t.kill()
	_pan = null
	_chain = null
	if is_instance_valid(camera):
		camera.queue_free()
	camera = null
	if is_instance_valid(_bars):
		_bars.queue_free()
	_bars = null
	_bar_nodes.clear()
	if _slide_fade:
		_slide_fade.kill()
	_slide_fade = null
	slide = null
	previous_slide = null
	_slide_textures.clear()

func _make_bars() -> void:
	_bars = CanvasLayer.new()
	_bars.layer = 0
	_bars.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_bars)
	# Immagini sotto le bande e sotto l'HUD; nessuna interazione viene intercettata.
	slide = TextureRect.new()
	slide.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	slide.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	slide.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	slide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slide.hide()
	_bars.add_child(slide)
	previous_slide = slide.duplicate()
	_bars.add_child(previous_slide)
	_bars.move_child(previous_slide, 0)
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color(0.02, 0.03, 0.04)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_left = 0.0
		bar.anchor_right = 1.0
		bar.anchor_top = 0.0 if top else 1.0 - BAR_HEIGHT
		bar.anchor_bottom = BAR_HEIGHT if top else 1.0
		_bars.add_child(bar)
		_bar_nodes.append(bar)

func _vec(value: Variant, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	if value is Array and value.size() == 3:
		return Vector3(float(value[0]), float(value[1]), float(value[2]))
	return fallback

func _begin_shot(index: int) -> void:
	if not active or index < 0 or index >= shots.size():
		return
	current_shot = index
	if _pan:
		_pan.kill()
	var shot: Dictionary = shots[index]
	_show_slide(str(shot.get("image", "")))
	camera.fov = float(shot.get("fov", 55.0))
	camera.h_offset = float(shot.get("h_offset", 0.0))
	_apply(shot, 0.0)
	if not reduced_motion and float(shot.get("duration", 0.0)) > 0.0 and shot.has("to"):
		_pan = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_pan.tween_method(func(t: float): _apply(shot, t), 0.0, 1.0, float(shot.duration)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	shot_started.emit(index)

func _show_slide(path: String) -> void:
	if _slide_fade:
		_slide_fade.kill()
	_slide_fade = null
	if not illustrations or path.is_empty() or not ResourceLoader.exists(path):
		slide.hide()
		previous_slide.hide()
		return
	if not _slide_textures.has(path):
		_slide_textures[path] = load(path)
	var texture: Texture2D = _slide_textures[path]
	if texture == null:
		slide.hide()
		return
	if slide.visible and slide.texture == texture:
		slide.modulate.a = 1.0
		previous_slide.hide()
		return
	previous_slide.texture = slide.texture
	previous_slide.visible = slide.visible and not reduced_motion
	previous_slide.modulate.a = 1.0
	slide.texture = texture
	slide.show()
	slide.modulate.a = 1.0 if reduced_motion else 0.0
	if not reduced_motion:
		_slide_fade = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_slide_fade.tween_property(slide, "modulate:a", 1.0, 0.35)
		_slide_fade.tween_callback(previous_slide.hide)

## Posiziona la camera al punto `t` (0..1) dell'inquadratura.
func _apply(shot: Dictionary, t: float) -> void:
	if is_instance_valid(camera):
		_place(camera, shot, t, anchors)

func _place(target_camera: Camera3D, shot: Dictionary, t: float, anchor_set: Dictionary) -> void:
	var frame: Transform3D = anchor_set.get(str(shot.get("anchor", "apollo")), Transform3D.IDENTITY)
	var from := _vec(shot.get("from"))
	var to := _vec(shot.get("to"), from)
	var look := _vec(shot.get("look"))
	var look_to := _vec(shot.get("look_to"), look)
	var position: Vector3 = frame * from.lerp(to, t)
	var target: Vector3 = frame * look.lerp(look_to, t)
	if position.distance_to(target) < 0.05:
		target = position + Vector3.FORWARD
	target_camera.global_position = position
	target_camera.look_at(target, Vector3.UP)

## Mette `target_camera` ferma sul punto di partenza dell'inquadratura `shot_id`, senza avviare la scena:
## serve alle viste di gioco che riprendono un'inquadratura delle cutscene.
func frame_camera(target_camera: Camera3D, scene: String, shot_id: String, anchor_set: Dictionary) -> bool:
	for shot: Dictionary in scenes.get(scene, {}).get("shots", []):
		if str(shot.get("id", "")) == shot_id:
			target_camera.fov = float(shot.get("fov", 55.0))
			target_camera.h_offset = float(shot.get("h_offset", 0.0))
			_place(target_camera, shot, 0.0, anchor_set)
			return true
	push_warning("Inquadratura sconosciuta: %s / %s" % [scene, shot_id])
	return false
