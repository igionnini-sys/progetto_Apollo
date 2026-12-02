extends "res://scripts/gameplay/route_mission.gd"
## Livello 2 · Le consegne di Gino. Gino fa strada sul suo Fiorino e, sulle buche, perde dal tetto le cassette
## di frutta. Apollo le raccoglie passandoci sopra (al massimo `cargo_max` sul tetto) e le consegna ai clienti
## lungo il percorso: si entra nel loro cerchio giallo andando piano, con la frutta giusta.
## Restano conto alla rovescia con partenza lanciata, strisce turbo, scia dietro Gino e urti morbidi.
## Nessuna sconfitta: si arriva sempre in Via Pinetti; le stelle dicono quante consegne e quanto in fretta.
signal countdown_tick(value: int)
signal departed
signal delivery_finished(stars: int)
signal collided(strength: float)
signal player_boosted(kind: String)   # "strisce", "lanciata", "scia"
signal crate_dropped(fruit: String)
signal crate_picked(fruit: String)
signal delivered(customer: String, fruit: String)
signal delivery_missed(customer: String, fruit: String)
signal delivery_hint(kind: String, fruit: String)   # "too_fast", "wrong_fruit", "full"
signal gino_waiting
const RaceTrack = preload("res://scripts/gameplay/race_track.gd")
const GinoDriver = preload("res://scripts/gameplay/gino_driver.gd")
const BoostPad = preload("res://scripts/gameplay/boost_pad.gd")
const Crate = preload("res://scripts/gameplay/fruit_crate.gd")
const Stop = preload("res://scripts/gameplay/delivery_stop.gd")
const PAD_RADIUS := 3.0
const LAUNCH_WINDOW := 0.9       # s prima del "Via!" in cui premere l'acceleratore
const LAUNCH_BOOST := 1.4
const DRAFT_CHARGE_TIME := 2.2   # s di scia continua per un mini-turbo
const DRAFT_BOOST := 1.0
const GINO_PAD_BOOST := 1.0
const GINO_LAUNCH_BOOST := 2.2
## Contatto fra i due furgoni: metà della somma delle lunghezze (Apollo 5,41 m, Gino 3,96 m)
## e delle larghezze di carrozzeria (2,05 m e 1,60 m; gli specchietti possono sfiorarsi).
const HIT_LENGTH := 4.68
const HIT_WIDTH := 1.82
const HIT_COOLDOWN := 0.7
const HIT_RETAIN := 0.88         # velocità mantenuta dopo l'urto
const HIT_SHARE := 0.3           # quota di velocità scambiata
const GROUND_CLEARANCE := 0.02   # come Apollo: gomme 2 cm sopra il collider, appena dentro l'asfalto visibile
const POTHOLE_LANE := 1.3        # le buche stanno nella corsia di Gino
const PICK_RADIUS := 2.4
const EARLY_DROP := 28.0         # se Apollo arriva prima di Gino, la cassetta cade comunque davanti a lui
const STOP_LANE := 1.6           # centro del cerchio del cliente, a destra dell'asse
const MISS_AFTER := 18.0         # superato il cliente di tanto senza consegnare, ci pensa Gino
const FINISH_MARGIN := 4.0
const THROW_SECONDS := 0.7
## Per livello di aiuto: velocità massima per consegnare (m/s) e raggio del cerchio (m).
const ASSIST := {
	"more_help": {"limit": 9.0, "radius": 5.0},
	"normal": {"limit": 7.5, "radius": 4.2},
	"challenge": {"limit": 6.0, "radius": 3.6},
}
var delivery_mode: bool = true
var track := RaceTrack.new()
var gino := GinoDriver.new()
var assist: String = "normal"
var countdown: float = 3.0
var running: bool = false
var player_distance: float = 0.0
var gino_node: Node3D
var pads: Array[Dictionary] = []
var crates: Array[Node3D] = []
var stops: Array[Node3D] = []
var cargo: Array[String] = []
var cargo_max: int = 3
var cargo_visual: Node3D
var roof_height: float = 2.55
var par_table: Dictionary = {"more_help": 150.0, "normal": 120.0, "challenge": 100.0}
var flying: Array[Dictionary] = []
var launch_result: String = ""   # "lanciata", "presto" oppure vuoto
var draft_charge: float = 0.0
var player_drafting: bool = false
var message: String = ""
var message_time: float = 0.0
var collision_count: int = 0
var run_time: float = 0.0
var run_par: float = 0.0         # limite per la terza stella del giro in corso (0 = non ancora partito)
var run_mode: String = ""        # modalità del giro per i record, vedi mode_key()
var stars: int = 0
var _hit_cooldown: float = 0.0
var _accel_since: float = -1.0
var _last_tick: int = -1
var _was_waiting: bool = false
var road_y: float = 0.0
var out_of_track_limit: float = 25.0
var _gino_ground: float = INF
var _gino_steer: float = 0.0
var potholes: Array[Node3D] = []

func _init() -> void:
	route_mode = true

## Si può richiamare quando cambiano le impostazioni: il percorso si costruisce una volta sola.
func configure(line: Array, assist_level: String, ground_y: float = 0.0) -> void:
	if track.points.is_empty():
		road_y = ground_y
		track.setup(line, false, ground_y)
	assist = assist_level
	gino.setup(track, assist, vehicle.max_speed if vehicle else 15.0)
	for stop in stops:
		stop.set_radius(delivery_radius())
	if running:
		note_run_settings()

## Crea cassette, clienti e strisce turbo dai dati del livello.
func build_level(parent: Node3D, data: Dictionary) -> void:
	cargo_max = int(data.get("cargo_max", 3))
	out_of_track_limit = maxf(float(data.get("out_of_track_limit_m", 25.0)), 10.0)
	var par: Variant = data.get("par_seconds", {})
	if par is Dictionary:
		for key in par:
			par_table[key] = float(par[key])
	add_pads(parent, data.get("boost_pads", []))
	for entry: Dictionary in data.get("customers", []):
		var stop := Node3D.new()
		stop.set_script(Stop)
		stop.customer = str(entry.name)
		stop.fruit = str(entry.fruit)
		stop.distance = float(entry.distance)
		stop.radius = delivery_radius()
		var direction: Vector3 = track.smooth_direction(stop.distance)
		parent.add_child(stop)
		stop.global_position = track.lane_point(stop.distance, STOP_LANE)
		stop.rotation.y = atan2(-direction.x, -direction.z)
		stops.append(stop)
	for entry: Dictionary in data.get("crates", []):
		var crate := Node3D.new()
		crate.set_script(Crate)
		crate.fruit = str(entry.fruit)
		crate.distance = float(entry.distance)
		crate.lane = float(entry.get("lane", 0.0))
		crate.landing = track.lane_point(crate.distance, crate.lane)
		parent.add_child(crate)
		crates.append(crate)
		# La buca che fa saltare la cassetta dal tetto di Gino.
		var hole := Crate.pothole()
		parent.add_child(hole)
		hole.global_position = track.lane_point(crate.distance, POTHOLE_LANE)
		hole.rotation.y = fposmod(crate.distance * 1.7, TAU)
		potholes.append(hole)
	if vehicle:
		roof_height = measure_roof()
		cargo_visual = Node3D.new()
		cargo_visual.name = "CaricoFrutta"
		vehicle.add_child(cargo_visual)

## Strisce turbo sulla strada. `entries`: elenco di {distance, position}.
func add_pads(parent: Node3D, entries: Array) -> void:
	for entry: Dictionary in entries:
		var here: Dictionary = track.sample(float(entry.distance))
		var node := Node3D.new()
		node.set_script(BoostPad)
		parent.add_child(node)
		node.global_position = here["position"]
		node.rotation.y = atan2(-here["direction"].x, -here["direction"].z)
		pads.append({"distance": float(entry.distance), "position": here["position"], "node": node, "cooldown": 0.0})

## Altezza del tetto di Apollo nello spazio del veicolo, per appoggiarci le cassette.
func measure_roof() -> float:
	var top := -INF
	var inverse: Transform3D = vehicle.global_transform.affine_inverse()
	for node in vehicle.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh == null or not mesh_node.is_visible_in_tree():
			continue
		var box: AABB = (inverse * mesh_node.global_transform) * mesh_node.get_aabb()
		top = maxf(top, box.end.y)
	return clampf(top, 1.8, 3.2) if is_finite(top) else 2.55

func delivery_limit() -> float:
	return float(ASSIST.get(assist, ASSIST["normal"]).limit)

func delivery_radius() -> float:
	return float(ASSIST.get(assist, ASSIST["normal"]).radius)

## Tempo per la terza stella: più largo in "Guida tranquilla", dove Apollo va più piano.
func par_seconds() -> float:
	var base: float = par_table.get(assist, par_table.get("normal", 120.0))
	var max_speed: float = vehicle.max_speed if vehicle else 15.0
	return base * clampf(15.0 / maxf(max_speed, 1.0), 1.0, 1.5)

## Modalità per i record di tempo: livello di aiuto, più "tranquilla" quando Apollo è limitato.
func mode_key() -> String:
	var gentle: bool = vehicle != null and vehicle.max_speed < 15.0
	return assist + ("_tranquilla" if gentle else "")

## Fissa limite e modalità alla partenza; se le impostazioni cambiano durante il giro (per esempio in pausa)
## conserva il limite più severo, così attivare la guida tranquilla prima dell'arrivo non regala la stella.
func note_run_settings() -> void:
	var par := par_seconds()
	if run_par <= 0.0 or par < run_par:
		run_par = par
		run_mode = mode_key()

## Limite del giro in corso; prima della partenza vale quello delle impostazioni attuali.
func current_par() -> float:
	return run_par if run_par > 0.0 else par_seconds()

func restart() -> void:
	super.restart()
	countdown = 3.0
	running = false
	player_distance = 0.0
	launch_result = ""
	collision_count = 0
	run_time = 0.0
	run_par = 0.0
	run_mode = ""
	stars = 0
	_hit_cooldown = 0.0
	draft_charge = 0.0
	player_drafting = false
	message = ""
	message_time = 0.0
	_accel_since = -1.0
	_last_tick = -1
	_was_waiting = false
	gino.reset()
	if vehicle:
		gino.player_max_speed = vehicle.max_speed
	for pad in pads:
		pad.cooldown = 0.0
	for crate in crates:
		crate.reset_crate()
	for stop in stops:
		stop.reset_stop()
		stop.show_labels(0.0)
	for item in flying:
		item.node.queue_free()
	flying.clear()
	_gino_ground = INF
	_gino_steer = 0.0
	if gino_node and gino_node.has_method("reset_visual"):
		gino_node.reset_visual()
	cargo.clear()
	refresh_cargo()
	place_gino(0.0)

func total_length() -> float:
	return track.length

func delivered_count() -> int:
	var count := 0
	for stop in stops:
		if stop.state == "done":
			count += 1
	return count

func customers_total() -> int:
	return stops.size()

func say(text: String, seconds: float = 2.5) -> void:
	message = text
	message_time = seconds

func _physics_process(delta: float) -> void:
	if not active or finished:
		return
	if not running:
		count_down(delta)
		return
	message_time = maxf(message_time - delta, 0.0)
	run_time += delta
	var projected := track.project(vehicle.global_position)
	update_player_distance(projected)
	var player_lateral := track.lateral(vehicle.global_position, player_distance)
	update_recovery_spot(projected)
	var gino_before := gino.distance
	gino.step(delta, player_distance, player_lateral)
	if gino.waiting and not _was_waiting:
		gino_waiting.emit()
	_was_waiting = gino.waiting
	apply_pads(delta, gino_before)
	apply_draft(delta, player_lateral)
	place_gino(delta)
	apply_collision(delta, player_lateral)
	drop_crates()
	pick_crates()
	serve_customers()
	move_flying(delta)
	if player_distance >= track.length - FINISH_MARGIN:
		finish_run()

func count_down(delta: float) -> void:
	countdown -= delta
	var tick := ceili(countdown)
	if tick != _last_tick and tick >= 0:
		_last_tick = tick
		countdown_tick.emit(tick)
	# Partenza lanciata: acceleratore premuto negli ultimi istanti, non prima.
	if Controls.pressed("accelerate"):
		if _accel_since < 0.0:
			_accel_since = countdown
	else:
		_accel_since = -1.0
	if countdown > 0.0:
		return
	running = true
	note_run_settings()
	# Gino parte sempre sgommando: deve fare strada anche se Apollo azzecca la partenza lanciata.
	gino.effects.boost(GINO_LAUNCH_BOOST)
	if Controls.pressed("accelerate") and _accel_since >= 0.0:
		if _accel_since <= LAUNCH_WINDOW:
			launch_result = "lanciata"
			vehicle.effects.boost(LAUNCH_BOOST)
			say("Partenza lanciata! Turbo!")
			player_boosted.emit("lanciata")
		else:
			launch_result = "presto"
			say("Troppo presto! Aspetta il Via!")
	else:
		say("Via! Segui Gino", 1.8)
	departed.emit()

## Le cassette cadono dal tetto di Gino quando passa sulla buca; se Apollo è già lì vicino cadono comunque.
func drop_crates() -> void:
	var dropped_any := false
	for crate in crates:
		if crate.state != "on_van":
			continue
		var hit_pothole: bool = gino.distance >= crate.distance
		if hit_pothole or player_distance >= crate.distance - EARLY_DROP:
			var from: Vector3 = gino_node.to_global(Vector3(0, 2.1, 1.6)) if gino_node else crate.landing + Vector3.UP * 3.0
			crate.landing.y = surface_height(crate.landing)
			crate.drop(from)
			if hit_pothole and gino_node and gino_node.has_method("jolt"):
				gino_node.jolt()
			crate_dropped.emit(crate.fruit)
			dropped_any = true
	if dropped_any and gino_node and gino_node.has_method("set_visible_crates"):
		var remaining := 0
		for crate in crates:
			if crate.state == "on_van":
				remaining += 1
		gino_node.set_visible_crates(remaining)

func pick_crates() -> void:
	for crate in crates:
		if not crate.can_be_taken():
			continue
		var flat: Vector3 = vehicle.global_position - crate.global_position
		flat.y = 0.0
		if flat.length() > PICK_RADIUS:
			continue
		if cargo.size() >= cargo_max:
			if message_time == 0.0:
				say("Apollo è pieno: prima consegna!", 2.0)
				delivery_hint.emit("full", crate.fruit)
			continue
		crate.take()
		cargo.append(crate.fruit)
		refresh_cargo()
		say("Presa! Cassetta di " + Crate.fruit_name(crate.fruit), 2.0)
		crate_picked.emit(crate.fruit)

## Consegna: dentro il cerchio, con la frutta giusta e andando piano.
func serve_customers() -> void:
	for stop in stops:
		stop.show_labels(player_distance)
		stop.set_ready(stop.fruit in cargo)
		if stop.state != "waiting":
			continue
		if player_distance > stop.distance + MISS_AFTER:
			stop.mark_missed()
			say("Niente paura: quella consegna la fa Gino", 2.5)
			delivery_missed.emit(stop.customer, stop.fruit)
			continue
		var flat: Vector3 = vehicle.global_position - stop.global_position
		flat.y = 0.0
		if flat.length() > stop.radius:
			continue
		if not stop.fruit in cargo:
			if not stop.warned_fruit:
				stop.warned_fruit = true
				say("Qui vogliono: " + Crate.fruit_name(stop.fruit), 2.5)
				delivery_hint.emit("wrong_fruit", stop.fruit)
			continue
		if absf(vehicle.speed) > delivery_limit():
			if not stop.warned_fast:
				stop.warned_fast = true
				say("Troppo veloce! Rallenta nel cerchio", 2.2)
				delivery_hint.emit("too_fast", stop.fruit)
			continue
		cargo.erase(stop.fruit)
		refresh_cargo()
		stop.mark_done()
		throw_crate(stop)
		say("Consegnata! %s ringrazia" % stop.customer, 2.5)
		delivered.emit(stop.customer, stop.fruit)

## La cassetta vola dal tetto di Apollo ai piedi del cartello del cliente.
func throw_crate(stop: Node3D) -> void:
	var node := Crate.build(stop.fruit)
	stop.get_parent().add_child(node)
	var from: Vector3 = vehicle.to_global(Vector3(0, roof_height, 0.8))
	node.global_position = from
	var to: Vector3 = stop.doorstep()
	to.y = surface_height(to)
	flying.append({"node": node, "from": from, "to": to, "t": 0.0, "stop": stop})

func move_flying(delta: float) -> void:
	for i in range(flying.size() - 1, -1, -1):
		var item: Dictionary = flying[i]
		item.t = minf(float(item.t) + delta / THROW_SECONDS, 1.0)
		var t: float = item.t
		item.node.global_position = (item.from as Vector3).lerp(item.to, t) + Vector3.UP * sin(PI * t) * 1.8
		item.node.rotation.y = t * TAU * 0.5
		if t >= 1.0:
			item.node.queue_free()
			if is_instance_valid(item.stop):
				item.stop.show_delivered_crate(item.to)
			flying.remove_at(i)

## Le cassette raccolte viaggiano in fila sul tetto di Apollo.
func refresh_cargo() -> void:
	if not is_instance_valid(cargo_visual):
		return
	for child in cargo_visual.get_children():
		child.queue_free()
	for i in cargo.size():
		var crate := Crate.build(cargo[i], 0.9)
		crate.position = Vector3(0, roof_height + 0.02, 0.3 + i * 0.7)
		crate.rotation.y = PI * 0.5 + (i - 1) * 0.04
		cargo_visual.add_child(crate)

## Strisce turbo: Apollo ci passa sopra, Gino le prende quando le supera.
func apply_pads(delta: float, gino_before: float) -> void:
	for pad in pads:
		pad.cooldown = maxf(pad.cooldown - delta, 0.0)
		var offset: Vector3 = vehicle.global_position - (pad.position as Vector3)
		offset.y = 0.0
		if pad.cooldown == 0.0 and offset.length() < PAD_RADIUS:
			pad.cooldown = 1.5
			vehicle.effects.boost()
			player_boosted.emit("strisce")
		if gino_before < pad.distance and gino.distance >= pad.distance and absf(gino.lane) < 2.5:
			gino.effects.boost(GINO_PAD_BOOST)

## Scia: dietro a Gino e quasi nella sua corsia, un piccolo bonus e un turbo dopo qualche secondo.
func apply_draft(delta: float, player_lateral: float) -> void:
	var gap := gino.distance - player_distance
	player_drafting = not gino.arrived and gap > 3.0 and gap < 16.0 and absf(gino.lane - player_lateral) < 1.9
	if player_drafting:
		vehicle.effects.draft()
		draft_charge += delta
		if draft_charge >= DRAFT_CHARGE_TIME:
			draft_charge = 0.0
			vehicle.effects.boost(DRAFT_BOOST)
			say("Scia! Turbo!")
			player_boosted.emit("scia")
	else:
		draft_charge = maxf(draft_charge - delta * 2.0, 0.0)

## Contatto fra Apollo e Gino, nel sistema di riferimento di Gino: i due furgoni non si compenetrano mai.
## Si separano lungo l'asse con la sovrapposizione minore; davanti/dietro chi tampona rallenta alla velocità
## dell'altro. Al primo contatto c'è anche l'urto morbido (scambio di velocità, suono, battuta).
## Mai testacoda e mai blocco: Gino rientra da solo nella sua corsia; all'arrivo è parcheggiato e non si urta.
func apply_collision(delta: float, _player_lateral: float) -> void:
	_hit_cooldown = maxf(_hit_cooldown - delta, 0.0)
	if gino.arrived:
		return
	var frame: Transform3D = gino_frame()
	var local: Vector3 = frame.affine_inverse() * vehicle.global_position
	var along := -local.z           # >0: Apollo davanti a Gino
	var across := local.x           # >0: Apollo alla destra di Gino
	var pen_along := HIT_LENGTH - absf(along)
	var pen_across := HIT_WIDTH - absf(across)
	if pen_along <= 0.0 or pen_across <= 0.0:
		return
	var forward: Vector3 = -frame.basis.z
	var right: Vector3 = frame.basis.x
	var apollo_speed: float = vehicle.speed
	var gino_speed: float = gino.speed
	if pen_along < pen_across:
		if along < 0.0:
			# Apollo tampona Gino: torna indietro del necessario e non lo attraversa.
			vehicle.global_position -= forward * pen_along
			vehicle.speed = minf(vehicle.speed, gino.speed)
		else:
			# Gino tampona Apollo: è Gino a restare dietro.
			gino.distance -= pen_along
			gino.speed = minf(gino.speed, maxf(vehicle.speed, 0.0))
	else:
		var side := 1.0 if across >= 0.0 else -1.0
		vehicle.global_position += right * side * pen_across * 0.5
		gino.lane = clampf(gino.lane - side * pen_across * 0.5, -gino.LANE_LIMIT, gino.LANE_LIMIT)
	if _hit_cooldown > 0.0:
		return
	_hit_cooldown = HIT_COOLDOWN
	collision_count += 1
	vehicle.speed = lerpf(vehicle.speed, gino_speed, HIT_SHARE) * HIT_RETAIN
	gino.speed = lerpf(gino.speed, apollo_speed, HIT_SHARE) * HIT_RETAIN
	say("Piano con Gino!", 1.2)
	collided.emit(clampf(absf(apollo_speed - gino_speed) / 10.0 + 0.3, 0.0, 1.0))

## Trasformazione di Gino sul percorso (anche senza il suo modello, per test e logica).
func gino_frame() -> Transform3D:
	if gino_node:
		return gino_node.global_transform
	return Transform3D(Basis.looking_at(track.smooth_direction(gino.distance), Vector3.UP), track.lane_point(gino.distance, gino.lane))

## Quota del collider del terreno sotto `point` (raggio verso il basso sul mondo fisso), oppure `fallback`.
func collider_height(point: Vector3, fallback: float) -> float:
	if not is_inside_tree() or vehicle == null:
		return fallback
	var space := vehicle.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 2.0, point + Vector3.DOWN * 3.0, 1, [vehicle.get_rid()])
	var hit := space.intersect_ray(query)
	return (hit.position as Vector3).y if not hit.is_empty() else fallback

## Quota a cui posare un oggetto: sopra il collider, ma mai sotto l'asfalto visibile.
func surface_height(point: Vector3) -> float:
	return maxf(collider_height(point, road_y), road_y) + 0.005

## Gino segue la sua corsia con direzione levigata (niente scatti ai vertici del percorso), poggia le ruote
## a terra come Apollo (raggio verso il basso + 2 cm) e sterza le ruote anteriori secondo la curva davanti.
func place_gino(delta: float) -> void:
	if gino_node == null:
		return
	var direction := track.smooth_direction(gino.distance)
	var spot := track.lane_point(gino.distance, gino.lane)
	var ground := collider_height(spot, road_y - GROUND_CLEARANCE) + GROUND_CLEARANCE
	_gino_ground = ground if not is_finite(_gino_ground) or delta == 0.0 else lerpf(_gino_ground, ground, 1.0 - exp(-20.0 * delta))
	spot.y = _gino_ground
	gino_node.global_transform = Transform3D(Basis.looking_at(direction, Vector3.UP), spot)
	var ahead := track.smooth_direction(gino.distance + 3.5)
	var steer := clampf(direction.signed_angle_to(ahead, Vector3.UP) * 1.4, -0.55, 0.55)
	_gino_steer = steer if delta == 0.0 else lerpf(_gino_steer, steer, 1.0 - exp(-8.0 * delta))
	if gino_node.has_method("animate"):
		gino_node.animate(gino.speed, delta, _gino_steer)

## Aggiorna il punto di riposizionamento (tasto R) sull'asse della strada lungo il percorso e rientra se troppo fuori pista.
func update_recovery_spot(projected: float) -> void:
	if vehicle == null or track.length <= 0.0:
		return
	var nearest: Vector3 = track.sample(projected)["position"]
	var off_track := Vector2(vehicle.global_position.x - nearest.x, vehicle.global_position.z - nearest.z).length()
	if off_track < 4.5 and player_distance > 12.0:
		var direction := track.smooth_direction(player_distance)
		var safe_pos := track.smooth_position(player_distance)
		safe_pos.y = surface_height(safe_pos) + 0.15
		vehicle.spawn_transform = Transform3D(Basis.looking_at(direction, Vector3.UP), safe_pos)
	elif vehicle.enabled and off_track > out_of_track_limit:
		vehicle.reset_vehicle()
		say("Rientriamo in strada!", 2.0)

## L'avanzamento non torna indietro (si può fare retromarcia per una cassetta senza perdere i metri fatti).
func update_player_distance(projected: float) -> void:
	player_distance = maxf(player_distance, projected)

## Stelle: 1 con almeno 3 consegne su 5, 2 con tutte, 3 con tutte entro il tempo.
func compute_stars(count: int, total: int, seconds: float) -> int:
	if total == 0:
		return 0
	if count >= total:
		return 3 if seconds <= current_par() else 2
	return 1 if count * 5 >= total * 3 else 0

func finish_run() -> void:
	for stop in stops:
		if stop.state == "waiting":
			stop.mark_missed()
	stars = compute_stars(delivered_count(), customers_total(), run_time)
	finished = true
	delivery_finished.emit(stars)
	completed.emit()

func cargo_text() -> String:
	if cargo.is_empty():
		return "CARICO VUOTO"
	var names: Array[String] = []
	for fruit in cargo:
		names.append(Crate.fruit_name(fruit))
	return "CARICO: " + " · ".join(names)

## Prossimo cliente ancora da servire, oppure null.
func next_stop() -> Node3D:
	for stop in stops:
		if stop.state == "waiting":
			return stop
	return null

func instructions() -> String:
	if finished:
		return "Consegne fatte: %d su %d" % [delivered_count(), customers_total()]
	if not running:
		return "Pronti… %d  ·  tieni premuto %s appena prima del Via!" % [maxi(ceili(countdown), 1), Controls.accelerate_hint()]
	if message_time > 0.0:
		return message
	var stop := next_stop()
	if stop != null:
		var metres := maxi(roundi(stop.distance - player_distance), 0)
		if stop.fruit in cargo:
			return "→ %s vuole %s · %d m · entra piano nel cerchio giallo" % [stop.customer, Crate.fruit_name(stop.fruit), metres]
		for crate in crates:
			if crate.fruit == stop.fruit and crate.state in ["falling", "road"]:
				return "Raccogli la cassetta di %s sulla strada · %d m" % [Crate.fruit_name(crate.fruit), maxi(roundi(crate.distance - player_distance), 0)]
		if gino.waiting:
			return "Gino ti aspetta più avanti: raggiungilo!"
		return "Segui Gino: perde le cassette sulle buche"
	return "Tutto consegnato! Arrivo in Via Pinetti · %d m" % maxi(roundi(track.length - player_distance), 0)
