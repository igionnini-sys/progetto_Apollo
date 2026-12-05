extends Node3D
const Controls = preload("res://scripts/utilities/controls.gd")
const World = preload("res://scripts/environment/test_world.gd")
const FollowCamera = preload("res://scripts/vehicles/follow_camera.gd")
const PracticeMission = preload("res://scripts/gameplay/practice_mission.gd")
const Hud = preload("res://scripts/ui/hud.gd")
const FpsCounter = preload("res://scripts/ui/fps_counter.gd")
const AdaptiveResolution = preload("res://scripts/utilities/adaptive_resolution.gd")
const Audio = preload("res://scripts/utilities/audio.gd")
const Apollo = preload("res://scenes/vehicles/apollo.tscn")
const VolpianoWorld = preload("res://scripts/environment/volpiano_world.gd")
const RouteMission = preload("res://scripts/gameplay/route_mission.gd")
const FreeRoamMission = preload("res://scripts/gameplay/free_roam_mission.gd")
const ParkMission = preload("res://scripts/gameplay/park_mission.gd")
const WashVisual = preload("res://scripts/gameplay/wash_visual.gd")
const ChristmasMission = preload("res://scripts/gameplay/christmas_mission.gd")
const ChristmasEnvironment = preload("res://scripts/environment/christmas_environment.gd")
const ChristmasVehicle = preload("res://scripts/vehicles/christmas_vehicle.gd")
const WashMission = preload("res://scripts/gameplay/wash_mission.gd")
const DeliveryMission = preload("res://scripts/gameplay/delivery_mission.gd")
const GinoModel = preload("res://scripts/vehicles/gino_fiorino.gd")
const StoryMission = preload("res://scripts/gameplay/story_mission.gd")
const Dialogue = preload("res://scripts/gameplay/dialogue_player.gd")
const CutscenePlayer = preload("res://scripts/gameplay/cutscene_player.gd")
const IntroPlayer = preload("res://scripts/ui/intro_player.gd")
const SaveStore = preload("res://scripts/utilities/save_store.gd")
const Atmosphere = preload("res://scripts/environment/atmosphere.gd")
const GraphicsLevels = preload("res://scripts/utilities/graphics_levels.gd")
const Quality = preload("res://scripts/utilities/quality.gd")
const DisplayOptions = preload("res://scripts/utilities/display_options.gd")
const Materials = preload("res://scripts/utilities/materials.gd")
const LoadingScreen = preload("res://scripts/ui/loading_screen.gd")
## Telecamera del lavaggio, nel riferimento di Apollo: a destra e dietro, verso il lato con le macchie.
const WASH_CAMERA_OFFSET := Vector3(9.0, 4.0, 6.0)
const WASH_CAMERA_LOOK := Vector3(0.0, 1.25, 0.0)
var save_store: RefCounted
var sun: DirectionalLight3D
var environment: Environment
var garage_camera: Camera3D
var garage_active: bool = false
var garage_display: Node3D
var selected_free_roam: bool = false
var free_roam_start_transform: Transform3D
var selected_christmas: bool = false
var christmas_environment: Node3D
var selected_wash: bool = false
var wash_step: int = 0
var wash_done: Array[bool] = [false, false, false, false, false]
var wash_arrival_visible: bool = false
var wash_visual: Node3D
var wash_start_transform: Transform3D
var selected_story: String = ""
var selected_race: String = ""   # livello di Gino (consegne): id dei dati in data/levels/
var race_intro_done: bool = false
var race_start_transform: Transform3D
var gino: Node3D
var story_state: String = "menu"
var dialogue: Node
var cutscene: Node
var use_volpiano: bool = false
var selected_park: String = ""
var world: Node3D
var park_camera: Camera3D
var search_open: bool = false
var park_found: bool = false
var vehicle: CharacterBody3D
var camera_rig: Node3D
var mission: Node
var hud: CanvasLayer
var fps_counter: CanvasLayer
var adaptive_resolution: Node
var audio: Node
var in_menu: bool = true
var started: bool = false
var resume_ok: bool = false
var delivery_result: Dictionary = {}
var intro: CanvasLayer
var intro_for_tests: bool = false
var changing_environment: bool = false
var wash_sticker_new: bool = false
var story_new_rewards: Array[String] = []
var christmas_badge_new: bool = false

func _ready() -> void:
	if selected_wash or selected_christmas or selected_free_roam:
		use_volpiano = true
	save_store = SaveStore.session(get_tree())
	Controls.setup()
	DisplayOptions.apply_window(get_window(), save_store.settings)
	Quality.apply(get_viewport(), save_store.settings)
	# Cambiando la dimensione della finestra (schermo intero, trascinamento) la scala del 3D va ricalcolata.
	get_window().size_changed.connect(_on_window_resized)
	lighting()
	world = Node3D.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	world.set_script(VolpianoWorld if use_volpiano else World)
	if selected_christmas:
		world.christmas_mode = true
	if selected_wash:
		world.wash_mode = true
	if use_volpiano:
		world.free_roam_mode = selected_free_roam
		world.park_id = selected_park
		world.story_id = selected_story
		world.race_id = selected_race
	add_child(world)
	vehicle = Apollo.instantiate()
	vehicle.process_mode = Node.PROCESS_MODE_PAUSABLE
	vehicle.position = Vector3(0, 0.15, 36)
	vehicle.rotation.y = PI / 2.0
	if use_volpiano:
		vehicle.position = world.spawn
		vehicle.rotation.y = world.heading
		vehicle.recovery_radius = 6000.0 if selected_free_roam else 2000.0
		if selected_race != "":
			# Partenza affiancata: Apollo a sinistra, Gino a destra, senza sovrapporsi.
			var route: Array = world.race_data.route
			var along := Vector3(float(route[1][0]) - float(route[0][0]), 0.0, float(route[1][1]) - float(route[0][1])).normalized()
			vehicle.position -= along.cross(Vector3.UP) * 1.3
	add_child(vehicle)
	if selected_free_roam:
		free_roam_start_transform = vehicle.spawn_transform
	if selected_christmas:
		vehicle.add_child(ChristmasVehicle.new())
	if selected_wash:
		wash_start_transform = vehicle.spawn_transform
	if selected_race != "":
		race_start_transform = vehicle.spawn_transform
	if use_volpiano and world.home != null:
		world.home.vehicle = vehicle
	camera_rig = Node3D.new()
	camera_rig.process_mode = Node.PROCESS_MODE_PAUSABLE
	camera_rig.set_script(FollowCamera)
	camera_rig.target = vehicle
	add_child(camera_rig)
	mission = Node.new()
	mission.process_mode = Node.PROCESS_MODE_PAUSABLE
	mission.name = "ProvaGuida"
	mission.set_script(ParkMission if selected_park != "" else (RouteMission if use_volpiano else PracticeMission))
	if selected_free_roam:
		mission.set_script(FreeRoamMission)
		mission.world = world
	if selected_christmas:
		mission.set_script(ChristmasMission)
	if selected_wash:
		mission.set_script(WashMission)
	if selected_story != "":
		mission.set_script(StoryMission)
		mission.world = world
	if selected_park != "":
		mission.park_name = world.park_data.name
	if selected_race != "":
		mission.set_script(DeliveryMission)
	mission.vehicle = vehicle
	mission.points = world.checkpoints.duplicate()
	if selected_christmas:
		var join_node: String = str(world.christmas_route_data.outbound[0])
		mission.configure_route(world.spawn, world.christmas_outbound_count, world.point(world.data.nodes[join_node]))
		world.get_node("FrecceRotta").hide()
		world.get_node("Arrivo").hide()
	if selected_wash:
		mission.points = world.wash_points.duplicate()
		mission.configure_stops(world.wash_data.stops)
		mission.configure_route(world.data.route, world.data.nodes)
	if selected_race != "":
		gino = Node3D.new()
		gino.set_script(GinoModel)
		add_child(gino)
		mission.gino_node = gino
		mission.configure(world.race_data.route, gino_assist_name(), world.ROAD_Y)
		mission.build_level(self, world.race_data)
		mission.departed.connect(func(): vehicle.enabled = true)
	if use_volpiano and world.home != null:
		mission.departure_points = 1
	add_child(mission)
	if selected_christmas:
		christmas_environment = ChristmasEnvironment.new()
		christmas_environment.world = world
		christmas_environment.vehicle = vehicle
		christmas_environment.route.append(world.spawn)
		for i in mission.points.size():
			christmas_environment.route.append(mission.points[i])
		world.add_child(christmas_environment)
	hud = CanvasLayer.new()
	hud.set_script(Hud)
	hud.vehicle = vehicle
	hud.mission = mission
	add_child(hud)
	fps_counter = CanvasLayer.new()
	fps_counter.set_script(FpsCounter)
	add_child(fps_counter)
	adaptive_resolution = Node.new()
	adaptive_resolution.set_script(AdaptiveResolution)
	adaptive_resolution.level_changed.connect(_on_window_resized)
	add_child(adaptive_resolution)
	audio = Node.new()
	audio.set_script(Audio)
	if selected_christmas:
		audio.music_path = Audio.MISSION_FOUR_MUSIC_PATH
		audio.ending_music_path = Audio.MISSION_FOUR_ENDING_MUSIC_PATH
	elif selected_wash:
		audio.music_path = Audio.MISSION_THREE_MUSIC_PATH
	elif selected_race != "":
		audio.music_path = Audio.MISSION_TWO_MUSIC_PATH
	elif selected_story != "":
		audio.music_path = Audio.MISSION_ONE_MUSIC_PATH
	elif selected_free_roam:
		audio.music_path = Audio.FREE_ROAM_MUSIC_PATH
	add_child(audio)
	audio.vehicle = vehicle
	apply_settings()
	dialogue = Node.new()
	dialogue.set_script(Dialogue)
	add_child(dialogue)
	cutscene = Node.new()
	cutscene.set_script(CutscenePlayer)
	add_child(cutscene)
	dialogue.line_changed.connect(func():
		if story_state in ["intro", "ending", "delivery_ending", "wash_intro", "wash_ending", "christmas_intro", "christmas_ending"]:
			cutscene.show_line(dialogue.index)
			hud.show_story_dialogue()
	)
	dialogue.sequence_finished.connect(dialogue_finished)
	hud.play_requested.connect(start)
	hud.exploration_requested.connect(switch_environment)
	hud.free_roam_requested.connect(visit_free_roam)
	hud.park_requested.connect(visit_park)
	hud.search_requested.connect(search_place)
	hud.story_requested.connect(visit_story)
	hud.race_requested.connect(visit_race)
	hud.wash_requested.connect(visit_wash)
	hud.christmas_requested.connect(visit_christmas)
	if selected_christmas:
		mission.collected_item.connect(func(is_present: bool, halfway: bool):
			audio.coin()
			var lines: Array = []
			if is_present:
				lines.append("christmas_gift_%d" % (1 + (mission.presents_collected - 1) % 6))
				if mission.presents_collected == 2:
					lines.append_array(["christmas_open_gift", "christmas_not_yours"])
				if mission.presents_total - mission.presents_collected == 3:
					lines.append_array(["christmas_hungry", "christmas_almost_done"])
			if halfway:
				lines.append_array(["christmas_halfway", "christmas_panettone"])
			dialogue.queue_drive_lines(lines))
	if selected_wash:
		mission.changed.connect(func(): world.set_wash_stage(mission.stage))
		mission.question_ready.connect(show_wash_question)
		mission.wash_ready.connect(show_wash_activity)
	hud.dialogue_requested.connect(func(): dialogue.advance())
	hud.resume_requested.connect(resume_game)
	hud.restart_requested.connect(start)
	hud.menu_requested.connect(menu)
	hud.quit_requested.connect(func(): persist(); get_tree().quit())
	mission.completed.connect(finish)
	if selected_race != "":
		var Crate := DeliveryMission.Crate
		var fruit_values := func(customer: String, fruit: String) -> Dictionary:
			return {"customer": customer, "fruit": Crate.fruit_name(fruit).to_lower(), "the_fruit": Crate.fruit_with_article(fruit)}
		mission.player_boosted.connect(func(_kind: String):
			audio.boost()
			Controls.rumble(0.0, 0.5, 0.25))
		mission.collided.connect(func(strength: float):
			audio.smash()
			Controls.rumble(0.4 + 0.3 * strength, 0.8 * strength + 0.2, 0.3))
		mission.collided.connect(func(_strength: float): dialogue.bark("gino_bump"))
		mission.player_boosted.connect(func(kind: String):
			dialogue.bark("gino_launch" if kind == "lanciata" else ("gino_draft" if kind == "scia" else "gino_boost")))
		mission.crate_dropped.connect(func(fruit: String):
			audio.click()
			dialogue.bark("gino_drop", fruit_values.call("", fruit)))
		mission.crate_picked.connect(func(fruit: String):
			audio.coin()
			Controls.rumble(0.3, 0.0, 0.12)
			dialogue.bark("gino_pick", fruit_values.call("", fruit)))
		mission.delivered.connect(func(customer: String, fruit: String):
			audio.chime()
			Controls.rumble(0.5, 0.2, 0.2)
			dialogue.bark("gino_delivered", fruit_values.call(customer, fruit), true))
		mission.delivery_missed.connect(func(customer: String, fruit: String):
			dialogue.bark("gino_missed", fruit_values.call(customer, fruit), true))
		mission.delivery_hint.connect(func(kind: String, fruit: String):
			dialogue.bark("gino_" + kind, fruit_values.call("", fruit), true))
		mission.gino_waiting.connect(func(): dialogue.bark("gino_waiting"))
		mission.countdown_tick.connect(func(value: int): audio.countdown(value))
	mission.changed.connect(func(): audio.chime())
	if selected_story != "":
		mission.story_event.connect(func(key: String): dialogue.say(key, true, key == "arrival"))
		mission.coin_collected.connect(func(_count: int): audio.coin())
		mission.bill_collected.connect(func(_cents: int): audio.chime())
		mission.crate_smashed.connect(func(_count: int): audio.smash())
		mission.star_collected.connect(func(_count: int):
			audio.chime()
			save_store.journey_stars[selected_story] = maxi(_count, save_store.journey_stars[selected_story])
			persist()
			dialogue.say("star", false)
		)
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Scelta una storia o una gita dal menu: si parte subito, senza un secondo menu.
	if "--smoke-test" in OS.get_cmdline_user_args() or selected_story != "" or selected_park != "" or selected_race != "" or selected_wash or selected_christmas or selected_free_roam:
		start()
	else:
		get_tree().paused = true
		if (not save_store.memory_only or intro_for_tests) and not get_tree().has_meta("apollo_intro_shown"):
			get_tree().set_meta("apollo_intro_shown", true)
			intro = IntroPlayer.new()
			intro.music_level = save_store.settings.music
			intro.finished.connect(func(): audio.set_music_context("menu"))
			audio.set_music_context("silent", true)
			add_child(intro)

func switch_environment() -> void:
	change_environment(not use_volpiano)

func visit_free_roam() -> void:
	change_environment(true, "", "", "", false, false, true)

func visit_park(id: String) -> void:
	change_environment(true, id)

func visit_race(id: String) -> void:
	change_environment(true, "", "", id)

func visit_christmas() -> void:
	change_environment(true, "", "", "", false, true)

func visit_wash() -> void:
	change_environment(true, "", "", "", true)

func visit_story(id: String) -> void:
	if id != "school":
		return
	change_environment(true, "", id)

func change_environment(volpiano: bool, park: String = "", story: String = "", race: String = "", wash: bool = false, christmas: bool = false, free_roam: bool = false) -> void:
	if changing_environment:
		return
	changing_environment = true
	set_process_input(false)
	var loading := LoadingScreen.new()
	get_tree().root.add_child(loading)
	# Lasciamo disegnare la schermata prima della costruzione sincrona della città.
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().paused = false
	var next: Node3D = load("res://scenes/main/main.tscn").instantiate()
	next.use_volpiano = volpiano
	next.selected_park = park
	next.selected_story = story
	next.selected_race = race
	next.selected_wash = wash
	next.selected_christmas = christmas
	next.selected_free_roam = free_roam
	get_tree().root.add_child(next)
	loading.finish_when_drawn()
	queue_free()

func lighting() -> void:
	var created := Atmosphere.create(self, use_volpiano)
	environment = created.environment
	sun = created.sun
	if selected_christmas:
		var sky: ShaderMaterial = environment.sky.sky_material
		sky.set_shader_parameter("top_color", Color("101b3d"))
		sky.set_shader_parameter("horizon_color", Color("364a70"))
		sky.set_shader_parameter("ground_color", Color("28364a"))
		environment.fog_light_color = Color("354560")
		environment.ambient_light_energy = 0.48
		environment.set_meta(GraphicsLevels.NIGHT_META, true)
		sun.light_color = Color("a9c8ff")
		sun.light_energy = 0.55

func start() -> void:
	close_garage()
	audio.set_music_context("drive")
	search_open = false
	park_found = false
	end_cutscene()
	if selected_park != "":
		world.playground.star.hide()
		world.get_node("Arrivo").show()
	in_menu = false
	started = true
	resume_ok = false
	get_tree().paused = false
	vehicle.enabled = true
	if selected_wash:
		vehicle.spawn_transform = wash_start_transform
	if selected_free_roam:
		vehicle.spawn_transform = free_roam_start_transform
	if selected_race != "":
		vehicle.spawn_transform = race_start_transform
	vehicle.reset_vehicle()
	camera_rig.snap()
	mission.restart()
	mission.active = true
	wash_step = 0
	wash_done.fill(false)
	wash_arrival_visible = false
	if selected_race != "":
		vehicle.enabled = false
		dialogue.reset()
		story_state = "driving"
		if not race_intro_done:
			# Presentazione di Gino e delle consegne: inquadrature 3D sui due furgoni, poi conto alla rovescia.
			mission.active = false
			get_tree().paused = true
			story_state = "intro"
			play_cutscene("level2_intro")
	hud.elapsed = 0.0
	hud.overlay.hide()
	if selected_christmas:
		vehicle.lights_on = true
		mission.active = false
		vehicle.enabled = false
		get_tree().paused = true
		story_state = "christmas_intro"
		dialogue.reset()
		play_cutscene("level4_intro")
		dialogue.begin("christmas_intro")
	if selected_wash:
		world.get_node("FrecceRotta").show()
		if not is_instance_valid(wash_visual):
			wash_visual = WashVisual.new()
			vehicle.add_child(wash_visual)
		wash_visual.set_stage(0)
		wash_visual.supplies.hide()
		mission.active = false
		vehicle.enabled = false
		get_tree().paused = true
		story_state = "wash_intro"
		dialogue.reset()
		play_cutscene("level3_intro")
		dialogue.begin("wash_intro")
	if selected_story != "":
		story_new_rewards.clear()
		mission.active = false
		vehicle.enabled = false
		get_tree().paused = true
		story_state = "intro"
		dialogue.reset()
		play_cutscene("level1_intro")
		dialogue.begin("intro")
	elif selected_race != "" and story_state == "intro":
		dialogue.begin("delivery_intro")

## Punti di riferimento (Transform3D globali) usati dalle inquadrature in data/cutscenes/*.json.
func cutscene_anchors() -> Dictionary:
	var anchors := {"apollo": vehicle.global_transform}
	if is_instance_valid(gino):
		anchors["gino"] = gino.global_transform
		anchors["grid"] = Transform3D(vehicle.global_basis, (vehicle.global_position + gino.global_position) * 0.5)
	if selected_wash and world.has_node("ChiesaSantiPietroPaolo"):
		anchors["church"] = world.get_node("ChiesaSantiPietroPaolo").global_transform
	if selected_story != "" and use_volpiano:
		anchors["school"] = Transform3D(Basis.IDENTITY, world.geo(world.story_data.school_lat_lon[0], world.story_data.school_lat_lon[1]))
	if selected_christmas and is_instance_valid(mission.gift) and is_instance_valid(mission.santa):
		anchors["gift"] = christmas_gift_anchor()
	return anchors

## Riferimento dell'inquadratura del regalo: a metà fra Babbo Natale e le gomme, con la camera dall'alto
## e di tre quarti (così uno non copre l'altro e si vedono le gomme una per una). Si provano più direzioni,
## nell'ordine che nelle prove mostrava meglio il regalo, finché nessun muro, edificio o furgone si
## mette in mezzo. Alberi e cespugli non hanno collisioni: il primo angolo è scelto per evitarli.
func christmas_gift_anchor() -> Transform3D:
	var figure: Vector3 = mission.santa.get_child(0).global_position
	var present: Vector3 = mission.gift.global_position
	var center := (figure + present) * 0.5
	var across := present - figure
	across.y = 0.0
	var right: Vector3 = across.normalized() if across.length() > 0.1 else mission.santa.global_basis.x
	# La camera sta sul lato +z del riferimento: lo scegliamo davanti a Babbo Natale, che guarda verso -z.
	if right.cross(Vector3.UP).dot(-mission.santa.global_basis.z) < 0.0:
		right = -right
	var base := Basis(right, Vector3.UP, right.cross(Vector3.UP))
	var offset := Vector3(0, 2.6, 7.0)
	for shot: Dictionary in cutscene.scenes.get("level4_outro", {}).get("shots", []):
		if str(shot.get("id", "")) == "regalo_per_apollo":
			offset = cutscene._vec(shot.get("from"), offset)
	var space: PhysicsDirectSpaceState3D = vehicle.get_world_3d().direct_space_state
	for angle: float in [-PI * 0.25, PI * 0.75, -PI * 0.5, PI * 0.25, 0.0, PI * 0.5, PI, -PI * 0.75]:
		var frame := Transform3D(base.rotated(Vector3.UP, angle), center)
		var camera_position: Vector3 = frame * offset
		var clear := true
		for target: Vector3 in [figure + Vector3.UP * 1.3, present + Vector3.UP * 1.0]:
			var query := PhysicsRayQueryParameters3D.create(target, camera_position)
			query.hit_back_faces = true
			if not space.intersect_ray(query).is_empty():
				clear = false
				break
		if clear:
			return frame
	return Transform3D(base, center)

## Nella schermata finale la camera resta sul regalo, come nell'ultima inquadratura dell'epilogo.
func show_christmas_gift_camera() -> void:
	if not is_instance_valid(mission.gift):
		return
	var view := Camera3D.new()
	add_child(view)
	if cutscene.frame_camera(view, "level4_outro", "regalo_per_apollo", cutscene_anchors()):
		park_camera = view
		park_camera.current = true
	else:
		view.queue_free()

## Avvia una cutscene 3D; la sua camera diventa `park_camera` così pausa, garage e test la trattano come le altre.
func play_cutscene(id: String) -> void:
	if cutscene.play(id, cutscene_anchors(), save_store.settings.reduced_motion, true):
		park_camera = cutscene.camera

## Chiude la cutscene (o la camera narrativa dei parchi) e rida la camera di guida.
func end_cutscene() -> void:
	var had_camera := is_instance_valid(park_camera)
	cutscene.stop()
	hud.set_gameplay_visible(true)
	if had_camera and park_camera.get_parent() == self:
		park_camera.queue_free()
	park_camera = null
	if had_camera:
		camera_rig.camera.current = true

func show_cabin() -> void:
	park_camera = Camera3D.new()
	add_child(park_camera)
	park_camera.global_transform = vehicle.global_transform
	park_camera.position = vehicle.to_global(Vector3(0, 2.15, -5.5))
	park_camera.look_at(vehicle.to_global(Vector3(0, 1.65, -1.55)))
	park_camera.h_offset = 1.25
	park_camera.current = true

func dialogue_finished() -> void:
	if selected_christmas and story_state == "christmas_intro":
		mission.santa.hide()
		story_state = "driving"
		end_cutscene()
		vehicle.enabled = true
		mission.active = true
		get_tree().paused = false
		hud.overlay.hide()
		return
	if selected_christmas and story_state == "christmas_ending":
		story_state = "complete"
		end_cutscene()
		show_christmas_gift_camera()
		audio.set_music_context("menu")
		hud.show_christmas_completed()
		return
	if selected_wash and story_state == "wash_intro":
		story_state = "driving"
		end_cutscene()
		vehicle.enabled = true
		mission.active = true
		get_tree().paused = false
		hud.overlay.hide()
		say_wash_drive_line()
		return
	if selected_wash and story_state == "wash_ending":
		story_state = "complete"
		end_cutscene()
		show_wash_camera()
		audio.set_music_context("menu")
		hud.show_wash_completed()
		return
	if selected_race != "" and story_state == "delivery_ending":
		story_state = "complete"
		end_cutscene()
		audio.set_music_context("menu")
		dialogue.lines_for_delivery(delivery_result.stars, delivery_result.stars >= 2)
		hud.show_delivery_result(delivery_result.stars, delivery_result.count, delivery_result.total, delivery_result.seconds, delivery_result.par, delivery_result.gained, delivery_result.record)
		return
	if selected_race != "" and story_state == "intro":
		race_intro_done = true
		story_state = "driving"
		end_cutscene()
		camera_rig.camera.current = true
		get_tree().paused = false
		mission.active = true
		hud.overlay.hide()
		return
	if story_state == "intro":
		story_state = "driving"
		end_cutscene()
		camera_rig.camera.current = true
		get_tree().paused = false
		vehicle.enabled = true
		mission.active = true
		hud.overlay.hide()
		dialogue.say("departure")
	elif story_state == "ending":
		story_state = "complete"
		end_cutscene()
		audio.set_music_context("menu")
		hud.show_story_completed()

func resume_game() -> void:
	if not resume_ok:
		return
	close_garage()
	audio.set_music_context("drive")
	in_menu = false
	if selected_story != "" or selected_wash or selected_race != "" or selected_christmas:
		story_state = "driving"
	if selected_wash and mission.waiting:
		# Si torna al pannello aperto prima della pausa: indovinello, chiesa o lavaggio.
		if mission.stage < mission.items.size():
			hud.show_wash_question()
		elif wash_arrival_visible:
			hud.show_wash_church_arrival()
		else:
			hud.show_wash_activity()
		return
	if selected_wash:
		vehicle.enabled = true
	get_tree().paused = false
	hud.overlay.hide()

## Esc: chiude eventuale sottomenu, apre la pausa durante la guida o riprende se il menu è già aperto.
func toggle_pause() -> void:
	if in_menu:
		if is_instance_valid(hud) and hud.close_submenu():
			return
		if resume_ok:
			resume_game()
		return
	if mission.finished or (selected_christmas and story_state != "driving") or (selected_wash and story_state == "wash_intro") or ((selected_story != "" or selected_race != "") and story_state == "intro") or (selected_story != "" and story_state != "driving"):
		return
	menu()

func menu() -> void:
	Controls.clear_touch()
	close_garage()
	if is_instance_valid(cutscene) and cutscene.active:
		end_cutscene()
	audio.set_music_context("menu")
	resume_ok = started and not in_menu and not mission.finished and not search_open \
		and (selected_story == "" or story_state == "driving") \
		and (selected_race == "" or story_state == "driving") \
		and (not selected_wash or story_state != "wash_intro") \
		and (not selected_christmas or story_state == "driving")
	story_state = "menu"
	search_open = false
	in_menu = true
	get_tree().paused = true
	hud.show_menu()

func show_wash_question() -> void:
	vehicle.enabled = false
	get_tree().paused = true
	hud.show_wash_question()

func answer_wash(index: int) -> void:
	if mission.answer(index):
		# Il riposizionamento torna all'ultima tappa, senza rifare tutto il tragitto.
		vehicle.spawn_transform = vehicle.global_transform
		audio.chime()
		say_wash_drive_line()
		var keys: Array[String] = []
		for i in 3:
			var key := "wash_chat_%d_%d" % [mission.stage, i]
			if dialogue.lines.has(key):
				keys.append(key)
		dialogue.queue_drive_lines(keys)
		hud.show_wash_obtained()
	else:
		hud.show_wash_question(true)

## Battuta della tappa in corso: dice che cosa cerchiamo e resta sotto la guida fino alla tappa dopo.
func say_wash_drive_line() -> void:
	dialogue.bark("wash_drive_%d" % mission.stage, {}, true)

func continue_wash_drive() -> void:
	hud.overlay.hide()
	vehicle.enabled = true
	get_tree().paused = false

func show_wash_activity() -> void:
	world.wash_marker.hide()
	world.get_node("Arrivo").hide()
	world.get_node("FrecceRotta").hide()
	vehicle.enabled = false
	get_tree().paused = true
	wash_step = 0
	wash_done.fill(false)
	align_for_wash()
	var view := Camera3D.new()
	add_child(view)
	# Stessa inquadratura del saluto alla chiesa nell'epilogo: i numeri restano in data/cutscenes/level3.json.
	if not world.has_node("ChiesaSantiPietroPaolo") or not cutscene.frame_camera(view, "level3_outro", "saluto_alla_chiesa", cutscene_anchors()):
		view.queue_free()
		begin_wash()
		return
	wash_arrival_visible = true
	park_camera = view
	park_camera.current = true
	hud.show_wash_church_arrival()

func begin_wash() -> void:
	wash_arrival_visible = false
	if is_instance_valid(park_camera):
		park_camera.queue_free()
		park_camera = null
	# Le macchie sono gia' visibili durante la guida, dalla partenza.
	wash_visual.set_stage(0)
	wash_visual.show_supplies(VolpianoWorld.PAINT_Y + 0.002)
	show_wash_camera()
	hud.show_wash_activity()

## Apollo si posa sull'asse della strada al punto di lavaggio. Dei due versi si preferisce quello d'arrivo,
## purché la telecamera laterale veda le macchie senza finire dentro o dietro un edificio.
## Il cambio avviene mentre la vista passa alla chiesa, quindi non si nota.
func align_for_wash() -> void:
	var track: RefCounted = mission.track
	if track.length <= 0.0:
		return
	var direction: Vector3 = track.smooth_direction(track.length, 5.0)
	var along := atan2(-direction.x, -direction.z)
	var headings := [along, along + PI]
	if absf(angle_difference(vehicle.rotation.y, along + PI)) < absf(angle_difference(vehicle.rotation.y, along)):
		headings.reverse()
	var target: Vector3 = mission.destination()
	var origin := Vector3(target.x, vehicle.global_position.y, target.z)
	var chosen: float = headings[0]
	for heading: float in headings:
		if wash_view_clear(Transform3D(Basis(Vector3.UP, heading), origin)):
			chosen = heading
			break
	vehicle.global_transform = Transform3D(Basis(Vector3.UP, chosen), origin)
	vehicle.speed = 0.0
	vehicle.steering = 0.0
	vehicle.velocity = Vector3.ZERO
	vehicle.reset_physics_interpolation()

## Vero se dalla telecamera del lavaggio si vedono il centro del furgone e tutte le macchie.
## Si contano anche le facce posteriori: una telecamera dentro un edificio ne vedrebbe l'interno, non le pareti.
func wash_view_clear(frame: Transform3D) -> bool:
	var camera_position: Vector3 = frame * WASH_CAMERA_OFFSET
	var targets: Array[Vector3] = [frame * WASH_CAMERA_LOOK]
	if is_instance_valid(wash_visual):
		var to_vehicle := vehicle.global_transform.affine_inverse()
		for spot: Node3D in wash_visual.dirt.get_children():
			targets.append(frame * (to_vehicle * spot.global_position))
	var space: PhysicsDirectSpaceState3D = vehicle.get_world_3d().direct_space_state
	for point in targets:
		var query := PhysicsRayQueryParameters3D.create(point, camera_position)
		query.exclude = [vehicle.get_rid()]
		query.hit_back_faces = true
		if not space.intersect_ray(query).is_empty():
			return false
	return true

func show_wash_camera() -> void:
	park_camera = Camera3D.new()
	add_child(park_camera)
	park_camera.global_position = vehicle.to_global(WASH_CAMERA_OFFSET)
	park_camera.look_at(vehicle.to_global(WASH_CAMERA_LOOK))
	park_camera.fov = 45.0
	park_camera.h_offset = 2.2
	park_camera.current = true

func scrub_wash(index: int) -> void:
	if wash_step != 1:
		return
	wash_area(index)

func wash_area(index: int) -> void:
	if wash_step < 0 or wash_step > 3 or index < 0 or index >= wash_done.size() or wash_done[index]:
		return
	wash_done[index] = true
	wash_visual.wash_spot(wash_step, index)
	audio.chime()
	if not wash_done.has(false):
		complete_wash_step()
	else:
		hud.show_wash_activity()

func advance_wash() -> void:
	# Alternativa ai gesti per tastiera e controller.
	for i in wash_done.size():
		if not wash_done[i]:
			wash_area(i)
			return

func complete_wash_step() -> void:
	wash_step += 1
	wash_done.fill(false)
	if is_instance_valid(wash_visual):
		wash_visual.set_stage(wash_step)
	if wash_step >= 4:
		mission.finish_wash()
	else:
		hud.show_wash_activity()

func finish() -> void:
	vehicle.enabled = false
	# Il brano conclusivo accompagna l'epilogo; il menu riprende dopo i dialoghi.
	audio.set_music_context("ending" if selected_story != "" or selected_race != "" or selected_wash or selected_christmas else "menu")
	audio.complete()
	get_tree().paused = true
	if selected_christmas:
		mission.santa.show()
		# Le gomme nuove compaiono accanto a Babbo Natale: l'epilogo le inquadra e restano nella schermata finale.
		mission.show_gift()
		christmas_badge_new = not "natale" in save_store.achievements
		if christmas_badge_new:
			save_store.achievements.append("natale")
		persist()
		story_state = "christmas_ending"
		play_cutscene("level4_outro")
		dialogue.begin("christmas_ending")
	elif selected_wash:
		# La schermata finale annuncia lo sblocco solo la prima volta.
		wash_sticker_new = not "apollo_splendente" in save_store.achievements
		if wash_sticker_new:
			save_store.achievements.append("apollo_splendente")
		persist()
		end_cutscene()
		story_state = "wash_ending"
		play_cutscene("level3_outro")
		dialogue.begin("wash_ending")
	elif selected_story != "":
		story_state = "ending"
		play_cutscene("level1_outro")
		story_new_rewards.clear()
		var result: String = mission.money_result()
		for id in (["wallet", "all_money"] if result == "win" else (["wallet"] if result == "ok" else [])):
			if not id in save_store.achievements:
				save_store.achievements.append(id)
				story_new_rewards.append(id)
		# La medaglia vale anche se si torna al menu durante l'epilogo, come i traguardi del portafoglio.
		var rewards: Array = get_tree().get_meta("apollo_story_rewards", [])
		if not selected_story in rewards:
			rewards.append(selected_story)
			story_new_rewards.append(selected_story)
		get_tree().set_meta("apollo_story_rewards", rewards)
		persist()
		dialogue.begin("ending", "ending_" + result, "ending_cats")
	elif selected_park != "":
		search_open = true
		world.get_node("Arrivo").hide()
		park_camera = Camera3D.new()
		add_child(park_camera)
		park_camera.position = world.playground.global_position + Vector3(18, 23, 24)
		park_camera.look_at(world.playground.global_position + Vector3.UP)
		park_camera.current = true
		park_camera.h_offset = 8.0
		if selected_park == "madonna":
			# I palazzi reali sono più alti: osserviamo i giochi dal lato aperto della piazza.
			park_camera.position = world.playground.global_position + Vector3(-13, 16, 19)
			park_camera.look_at(world.playground.global_position + Vector3.UP * 1.8)
			park_camera.h_offset = 5.0
		hud.show_park_search()
	elif selected_race != "":
		var stars: int = mission.stars
		var count: int = mission.delivered_count()
		var total: int = mission.customers_total()
		var seconds: float = mission.run_time
		var mode: String = mission.run_mode if mission.run_mode != "" else mission.mode_key()
		var gained: Array = save_store.record_delivery(count, total, stars, seconds, mode)
		persist()
		delivery_result = {"stars": stars, "count": count, "total": total, "seconds": seconds, "par": mission.current_par(), "gained": gained,
			"record": save_store.best_time_for(mode)}
		story_state = "delivery_ending"
		# Due stelle o più vuol dire tutte le consegne fatte.
		var outro := "level2_outro_all" if stars >= 2 else "level2_outro_some"
		play_cutscene(outro)
		dialogue.begin("delivery_ending")
	else:
		hud.show_completed()

func park_rewards() -> Array:
	return get_tree().get_meta("apollo_park_rewards", [])

func search_place(index: int) -> void:
	if not search_open or park_found or index < 0 or index > 2:
		return
	if index != world.playground.hiding_place:
		hud.show_park_search("Qui ci sono solo sorrisi! Prova un altro nascondiglio.")
		return
	park_found = true
	world.playground.star.show()
	var rewards := park_rewards()
	if not selected_park in rewards:
		rewards.append(selected_park)
	get_tree().set_meta("apollo_park_rewards", rewards)
	persist()
	audio.chime()
	hud.show_park_reward()

func _input(event: InputEvent) -> void:
	if is_instance_valid(intro) and intro.active:
		return
	Controls.note_event(event)
	if in_menu and is_instance_valid(hud) and hud.submenu != "" and not event.is_echo():
		var pad_back: bool = event is InputEventJoypadButton and event.button_index == JOY_BUTTON_B and event.pressed
		if event.is_action_pressed("ui_cancel") or pad_back:
			if hud.close_submenu():
				get_viewport().set_input_as_handled()
				return
	if event.is_action_pressed("pause") and not event.is_echo():
		toggle_pause()
	if event.is_action_pressed("horn") and not event.is_echo() and not get_tree().paused:
		audio.horn()

func persist() -> bool:
	var success: bool = save_store.save(get_tree())
	if not success and is_instance_valid(hud):
		hud.dialogue_label.text = save_store.last_error
	return success

## "Aiuto con Gino": 0 = Più aiuto, 0,5 = Normale, 1 = Sfida. La chiave salvata resta `race_assist`.
func gino_assist_name() -> String:
	var value: float = save_store.settings.race_assist
	return "more_help" if value < 0.25 else ("challenge" if value > 0.75 else "normal")

func _on_window_resized() -> void:
	if save_store != null:
		update_adaptive_resolution()
		Quality.apply(get_viewport(), save_store.settings)

## La risoluzione adattiva parte dalla scala scelta dall'utente: se cambia (risoluzione, finestra) si ricalcola.
func update_adaptive_resolution() -> void:
	if is_instance_valid(adaptive_resolution):
		var settings: Dictionary = save_store.settings
		adaptive_resolution.set_enabled(settings.adaptive, Quality.render_scale(get_window().size, int(settings.resolution)))

func apply_settings() -> void:
	var settings: Dictionary = save_store.settings
	get_tree().set_meta("apollo_reduced_motion", settings.reduced_motion)
	if is_instance_valid(vehicle):
		vehicle.max_speed = 10.0 if settings.gentle else 15.0
	if selected_race != "" and is_instance_valid(mission):
		mission.configure(world.race_data.route, gino_assist_name(), world.ROAD_Y)
	if is_instance_valid(camera_rig):
		camera_rig.sensitivity = settings.camera
		camera_rig.reduced_motion = settings.reduced_motion
	GraphicsLevels.apply(get_viewport(), int(settings.graphics))
	GraphicsLevels.apply_lights(get_tree())
	Atmosphere.apply_quality(environment, sun, int(settings.graphics), settings.shadows)
	Materials.set_reduced_motion(settings.reduced_motion)
	DisplayOptions.apply_window(get_window(), settings)
	update_adaptive_resolution()
	Quality.apply(get_viewport(), settings)
	if is_instance_valid(fps_counter):
		fps_counter.set_enabled(settings.show_fps)
	if is_instance_valid(audio):
		audio.configure(settings)

func show_garage(view_index: int = 0) -> void:
	garage_active = true
	get_tree().paused = true
	if not is_instance_valid(garage_camera):
		garage_display = Node3D.new()
		garage_display.process_mode = Node.PROCESS_MODE_ALWAYS
		garage_display.position = Vector3(0, 5000, 0)
		add_child(garage_display)
		var preview := Node3D.new()
		preview.set_script(load("res://scripts/vehicles/apollo_visual.gd"))
		garage_display.add_child(preview)
		garage_camera = Camera3D.new()
		add_child(garage_camera)
		preload("res://scripts/vehicles/vehicle_studio.gd").setup(garage_display, garage_camera, sun)
	var clamped_view := clampi(view_index, 0, 2)
	var positions := [Vector3(6.5, 3.3, -7.2), Vector3(10.5, 2.5, 0), Vector3(-6.3, 3.2, 7.4)]
	garage_camera.position = garage_display.to_global(positions[clamped_view])
	garage_camera.look_at(garage_display.to_global(Vector3(0, 1.1, 0)))
	garage_camera.h_offset = 2.0
	garage_camera.fov = 43
	garage_camera.current = true
	hud.show_garage(clamped_view)

func close_garage() -> void:
	if not garage_active:
		return
	garage_active = false
	if is_instance_valid(garage_camera):
		garage_camera.queue_free()
	garage_camera = null
	if is_instance_valid(garage_display):
		garage_display.queue_free()
	garage_display = null
	apply_settings()
	hud.set_gameplay_visible(not hud.overlay.visible)
	if is_instance_valid(park_camera):
		park_camera.current = true
	elif is_instance_valid(camera_rig):
		camera_rig.camera.current = true

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		Controls.clear_touch()
		if OS.has_feature("android") and started and not get_tree().paused and is_instance_valid(hud):
			toggle_pause()
	if what == NOTIFICATION_WM_CLOSE_REQUEST and save_store != null:
		persist()
