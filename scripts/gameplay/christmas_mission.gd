extends "res://scripts/gameplay/route_mission.gd"
## Viaggio di andata e ritorno: nessun cronometro punitivo per la notte di Natale.
const G = preload("res://scripts/utilities/geometry.gd")
const Star = preload("res://scripts/gameplay/story_star.gd")
const Materials = preload("res://scripts/utilities/materials.gd")
const DestinationBeacon = preload("res://scripts/gameplay/destination_beacon.gd")
const Batch = preload("res://scripts/environment/town_batch.gd")
const Track = preload("res://scripts/gameplay/race_track.gd")
const PICKUP_SPACING_METRES := 150.0
const FINAL_APPROACH_METRES := 85.0
## Babbo Natale «aspetta in giardino»: ricompare quando Apollo, al ritorno, è a questa distanza da casa.
const SANTA_VISIBLE_METRES := 60.0
## Posti possibili per il regalo, rispetto a Babbo Natale (-z = davanti a lui), dal preferito.
const GIFT_SPOTS: Array[Vector3] = [Vector3(1.5, 0, -0.6), Vector3(-1.5, 0, -0.6), Vector3(1.4, 0, 0.9), Vector3(-1.4, 0, 0.9), Vector3(0, 0, -1.7), Vector3(0, 0, 1.7)]
var christmas_mode: bool = true
var outbound_count: int = 0
var pickup_stages: Array[int] = []
var halfway_pickup: int = -1
var arrow_segments: Array[Node3D] = []
var pickups: Array[Node3D] = []
var presents_collected: int = 0
var stardust_collected: int = 0
var presents_total: int = 0
var stardust_total: int = 0
var route_arrows: Node3D
var festive_lights: Node3D
var route_start: Vector3
var marker: Node3D
var marker_label: Label3D
var gift: Node3D
var santa: Node3D
signal collected_item(is_present: bool, halfway: bool)

func configure_route(home: Vector3, original_outbound_count: int, public_start: Vector3) -> void:
	route_start = home
	var original: Array[Vector3] = points.duplicate()
	var route: Array[Vector3] = [home]
	route.append_array(original)
	var track := Track.new()
	track.setup(route, false)
	var outward := Track.new()
	outward.setup(route.slice(0, original_outbound_count + 1), false)
	# Distribuisci le raccolte su tutto il giro, lasciando libero il cortile
	# alla partenza e durante il parcheggio finale.
	var first := maxf(80.0, outward.project(public_start) + 65.0)
	var last := track.length - FINAL_APPROACH_METRES
	var intervals := maxi(1, roundi((last - first) / PICKUP_SPACING_METRES))
	var targets: Array[float] = []
	halfway_pickup = -1
	for i in range(intervals + 1):
		var distance := lerpf(first, last, float(i) / intervals)
		if halfway_pickup == -1 and distance >= track.length * 0.5:
			halfway_pickup = i
		targets.append(distance)
	points.clear()
	pickup_stages.clear()
	var target_index := 0
	for i in original.size():
		var segment_end: float = track.cumulative[i + 1]
		while target_index < targets.size() and targets[target_index] <= segment_end:
			var position: Vector3 = track.sample(targets[target_index]).position
			if points.is_empty() or points[-1].distance_to(position) > 1.0:
				points.append(position if segment_end - targets[target_index] > 1.0 else original[i])
			pickup_stages.append(points.size() - 1)
			target_index += 1
		if points.is_empty() or points[-1].distance_to(original[i]) > 0.1:
			points.append(original[i])
		if i + 1 == original_outbound_count:
			outbound_count = points.size()

func restart() -> void:
	super.restart()
	presents_collected = 0
	stardust_collected = 0
	presents_total = 0
	stardust_total = 0
	for item in pickups:
		item.queue_free()
	pickups.clear()
	if is_instance_valid(gift):
		gift.queue_free()
	gift = null
	if is_instance_valid(santa):
		santa.queue_free()
	_create_santa()
	if not is_instance_valid(marker):
		marker = Node3D.new()
		marker.name = "ProssimaTappaNatalizia"
		add_child(marker)
		DestinationBeacon.add_to(marker)
		marker_label = G.label(marker, "PROSSIMO PACCO", Vector3(0, 5.6, 0), 27)
		marker_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.show()
	if not is_instance_valid(route_arrows):
		_build_route_arrows()
	if not is_instance_valid(festive_lights):
		_build_festive_lights()
	_update_route_arrows()
	for i in pickup_stages.size():
		var index := pickup_stages[i]
		var item: Node3D
		var is_present := i % 3 != 1
		if is_present:
			item = Node3D.new()
			item.name = "Pacchetto"
			G.box(item, Vector3.ZERO, Vector3(1.15, 1.15, 1.15), Color("d83e49"))
			G.box(item, Vector3(0, 0.59, 0), Vector3(1.2, 0.08, 0.22), Color("ffe08a"))
			G.box(item, Vector3(0, 0.59, 0), Vector3(0.22, 0.08, 1.2), Color("ffe08a"))
			G.box(item, Vector3(0, 0, 0.59), Vector3(0.22, 1.16, 0.08), Color("ffe08a"))
			G.box(item, Vector3(0.59, 0, 0), Vector3(0.08, 1.16, 0.22), Color("ffe08a"))
			for side in [-1.0, 1.0]:
				var loop := G.sphere(item, Vector3(side * 0.24, 0.72, 0), 0.23, Color("ffd661"))
				loop.scale = Vector3(1.0, 0.45, 0.65)
			G.sphere(item, Vector3(0, 0.73, 0), 0.13, Color("fff0ad"))
			presents_total += 1
		else:
			item = Star.new()
			item.name = "PolvereDiStelle"
			for offset in [Vector3(-0.9, 0.2, 0), Vector3(0.85, -0.2, 0.1), Vector3(0.4, 0.8, 0)]:
				var sparkle := G.sphere(item, offset, 0.13, Color("ffe280"))
				sparkle.material_override = Materials.glow(Color("ffe280"), 1.5)
			stardust_total += 1
		item.set_meta("present", is_present)
		item.set_meta("collected", false)
		item.position = points[index] + Vector3.UP * 1.2
		add_child(item)
		pickups.append(item)
	_update_pickup_visibility()
	_update_route_arrows()
	_update_marker()

func next_pickup_index() -> int:
	for i in pickups.size():
		if not pickups[i].get_meta("collected"):
			return i
	return -1

func _update_pickup_visibility() -> void:
	var next := next_pickup_index()
	for i in pickups.size():
		pickups[i].visible = i == next

func _update_marker() -> void:
	if is_instance_valid(marker):
		var next := next_pickup_index()
		marker.position = pickups[next].position if next >= 0 else points[-1]
		marker.position.y = 0.0
		marker_label.text = ("PROSSIMO PACCO" if pickups[next].get_meta("present") else "PROSSIMA STELLA") if next >= 0 else "RITORNO A CASA"

## Se Apollo ha già imboccato il segmento successivo, non chiedere di tornare
## su un nodo invisibile mancato per pochi metri. Non saltare una raccolta.
func _sync_route_progress() -> void:
	if stage >= points.size() - 1:
		return
	var next_pickup := next_pickup_index()
	var limit := mini(stage + 4, pickup_stages[next_pickup] if next_pickup >= 0 else points.size() - 1)
	if departure_points > 0:
		# L'ultimo incrocio è il cancello: lì serve passare dal punto preciso.
		limit = mini(limit, points.size() - 3)
		if stage < departure_points:
			var exit := points[0] - route_start
			exit.y = 0.0
			var travelled := (vehicle.global_position - route_start).dot(exit.normalized())
			if travelled < exit.length() - 4.0:
				return
	var pos := Vector2(vehicle.global_position.x, vehicle.global_position.z)
	var candidate := stage
	for i in range(stage + 1, limit + 1):
		var a := Vector2(points[i - 1].x, points[i - 1].z)
		var b := Vector2(points[i].x, points[i].z)
		var ab := b - a
		if ab.length_squared() < 1.0:
			continue
		var t := (pos - a).dot(ab) / ab.length_squared()
		if t > 0.05 and t < 1.05 and pos.distance_to(a + ab * clampf(t, 0.0, 1.0)) < 5.5:
			candidate = i
	if candidate > stage:
		stage = candidate
		_update_route_arrows()
		changed.emit()

func _physics_process(delta: float) -> void:
	if not active or finished or points.is_empty():
		return
	if is_instance_valid(santa) and not santa.visible and stage >= outbound_count:
		var home := points[-1]
		if Vector2(vehicle.position.x - home.x, vehicle.position.z - home.z).length() < SANTA_VISIBLE_METRES:
			santa.show()
	var next := next_pickup_index()
	if next >= 0:
		var item := pickups[next]
		if Vector2(vehicle.position.x - item.position.x, vehicle.position.z - item.position.z).length() < 6.5:
			# La raccolta dipende dal contatto, anche se un incrocio intermedio
			# è stato attraversato senza passare esattamente sul nodo guida.
			if stage < pickup_stages[next]:
				stage = pickup_stages[next]
				changed.emit()
			item.set_meta("collected", true)
			item.hide()
			var is_present: bool = item.get_meta("present")
			if is_present:
				presents_collected += 1
			else:
				stardust_collected += 1
			collected_item.emit(is_present, next == halfway_pickup)
			_update_pickup_visibility()
			_update_route_arrows()
			_update_marker()
		elif stage == pickup_stages[next]:
			return
	_sync_route_progress()
	# Il riallineamento può aver raggiunto una tappa di raccolta in questo
	# stesso frame: non superarla finché l'oggetto non è stato preso.
	next = next_pickup_index()
	if next >= 0 and stage == pickup_stages[next]:
		return
	var target := destination()
	var distance := Vector2(vehicle.position.x - target.x, vehicle.position.z - target.z).length()
	# L'accesso privato richiede precisione: non tagliare la curva davanti al cancello.
	var near_gate := departure_points > 0 and stage >= points.size() - 2
	var reach := 3.0 if stage < departure_points else (1.3 if near_gate else 7.0)
	if stage < points.size() - 1 and distance < reach:
		stage += 1
		_update_route_arrows()
		changed.emit()
		_update_marker()
	elif stage == points.size() - 1:
		if distance < 5.0 and absf(vehicle.speed) < 0.4:
			parking_time += delta
			if parking_time > 1.0:
				finished = true
				marker.hide()
				route_arrows.hide()
				completed.emit()
		else:
			parking_time = 0.0
	_update_marker()

func all_collected() -> bool:
	return presents_collected == presents_total and stardust_collected == stardust_total

func instructions() -> String:
	if finished:
		return "Buon Natale, Apollo!"
	if stage < departure_points:
		return "↓  Esci dal cancello in retromarcia"
	var offset := destination() - vehicle.global_position
	var angle := angle_difference(vehicle.rotation.y, atan2(-offset.x, -offset.z))
	var arrow := "←" if angle > 0.35 else ("→" if angle < -0.35 else "↑")
	if stage == points.size() - 1:
		return "%s  Sei a casa! Fermati nel fascio di luce · %d m" % [arrow, roundi(offset.length())]
	var next := next_pickup_index()
	var goal := "Verso casa" if next < 0 else ("Prossimo: pacco" if pickups[next].get_meta("present") else "Prossima: stella")
	return "%s  %s · segui le frecce" % [arrow, goal]

## Il regalo di Babbo Natale per Apollo: quattro gomme nuove impilate, con nastri e fiocco dorati.
## Sta accanto a Babbo Natale, nel primo punto libero da muri, cancello e furgone.
func show_gift() -> void:
	if is_instance_valid(gift):
		gift.queue_free()
	gift = Node3D.new()
	gift.name = "QuattroGommeInRegalo"
	get_parent().add_child(gift)
	var figure: Vector3 = santa.get_child(0).global_position
	var chosen: Vector3 = santa.global_basis * GIFT_SPOTS[0] + figure
	for spot: Vector3 in GIFT_SPOTS:
		var candidate: Vector3 = santa.global_basis * spot + figure
		if gift_spot_clear(candidate):
			chosen = candidate
			break
	gift.global_transform = Transform3D(santa.global_basis, chosen)
	# Gomme a ciambella, con il foro e il battistrada scuro: impilate si riconoscono una per una.
	var rubber := Materials.plastic(Color("1d2126"), 0.92)
	for i in 4:
		var shape := TorusMesh.new()
		shape.inner_radius = 0.3
		shape.outer_radius = 0.58
		shape.rings = 40
		shape.ring_segments = 14
		var tire := MeshInstance3D.new()
		tire.name = "Gomma%d" % (i + 1)
		tire.mesh = shape
		tire.material_override = rubber
		tire.position = Vector3(0, 0.15 + 0.29 * i, 0)
		gift.add_child(tire)
	# Nastri incrociati sopra la pila e lungo i fianchi, poi il fiocco.
	var top := 0.15 + 0.29 * 3 + 0.15
	G.box(gift, Vector3(0, top, 0), Vector3(1.22, 0.05, 0.16), Color("f1c85a"))
	G.box(gift, Vector3(0, top, 0), Vector3(0.16, 0.05, 1.22), Color("f1c85a"))
	for side in [-1.0, 1.0]:
		G.box(gift, Vector3(0, top * 0.5, side * 0.59), Vector3(0.16, top, 0.04), Color("f1c85a"))
		G.box(gift, Vector3(side * 0.59, top * 0.5, 0), Vector3(0.04, top, 0.16), Color("f1c85a"))
		var loop := G.sphere(gift, Vector3(side * 0.2, top + 0.1, 0), 0.19, Color("ffd661"))
		loop.scale = Vector3(1.0, 0.45, 0.65)
	G.sphere(gift, Vector3(0, top + 0.11, 0), 0.1, Color("fff0ad"))

## Vero se la pila di gomme in `center` non entra in edifici, muri, cancello o nel furgone parcheggiato.
func gift_spot_clear(center: Vector3) -> bool:
	if vehicle == null or not vehicle.is_inside_tree():
		return true
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.4, 1.5, 1.4)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	# Sopra il marciapiede: il terreno non conta come ostacolo.
	query.transform = Transform3D(Basis.IDENTITY, center + Vector3.UP * 1.15)
	return vehicle.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func _create_santa() -> void:
	santa = Node3D.new()
	santa.name = "BabboNatale"
	get_parent().add_child(santa)
	santa.global_transform = vehicle.global_transform
	var figure := Node3D.new()
	figure.position = Vector3(2.8, 0, -2.6)
	santa.add_child(figure)
	G.sphere(figure, Vector3(0, 1.1, 0), 0.56, Color("b92330"))
	G.cylinder(figure, Vector3(0, 0.9, 0), 0.54, 0.17, Color("222630"))
	G.sphere(figure, Vector3(0, 1.92, 0), 0.34, Color("efc8ae"))
	G.sphere(figure, Vector3(0, 1.71, -0.22), 0.30, Color("f3f1e8"))
	G.cylinder(figure, Vector3(0, 2.23, 0), 0.36, 0.12, Color("f3f1e8"))
	var hat := G.cylinder(figure, Vector3(0, 2.43, 0), 0.24, 0.36, Color("b92330"))
	(hat.mesh as CylinderMesh).top_radius = 0.04
	G.sphere(figure, Vector3(0, 2.63, 0), 0.12, Color("f3f1e8"))
	for side in [-1, 1]:
		G.sphere(figure, Vector3(side * 0.37, 0.25, -0.12), 0.22, Color("292c32"))
		G.sphere(figure, Vector3(side * 0.58, 1.25, 0), 0.19, Color("f3f1e8"))

## Mostra solo il tratto imminente: niente frecce opposte o tappe future sovrapposte.
func _build_route_arrows() -> void:
	route_arrows = Node3D.new()
	route_arrows.name = "FrecceProssimoTratto"
	add_child(route_arrows)
	for i in points.size():
		var segment := Node3D.new()
		segment.name = "Tratto%03d" % i
		route_arrows.add_child(segment)
		arrow_segments.append(segment)
		var batch := Batch.new()
		var a: Vector3 = route_start if i == 0 else points[i - 1]
		var b: Vector3 = points[i]
		var delta := b - a
		delta.y = 0.0
		if delta.length() < 0.1:
			continue
		var direction := delta.normalized()
		var yaw := atan2(-direction.x, -direction.z)
		var count := maxi(1, ceili(delta.length() / 8.0))
		for step in count:
			var tip := a.lerp(b, float(step) / count)
			tip.y = -0.044
			for side in [-1.0, 1.0]:
				var arm_yaw: float = yaw + side * 0.65
				batch.add("box", tip + Basis(Vector3.UP, arm_yaw) * Vector3(0, 0, 0.36), Vector3(0.22, 0.04, 0.95), Color("ffc94d"), arm_yaw, "marker")
		batch.flush(segment)

func _update_route_arrows() -> void:
	if not is_instance_valid(route_arrows):
		return
	route_arrows.show()
	var ahead := 0.0
	var next := next_pickup_index()
	var last_segment := pickup_stages[next] if next >= 0 else points.size() - 1
	for i in arrow_segments.size():
		var show := i >= stage and i <= last_segment and ahead < 65.0
		arrow_segments[i].visible = show
		if show:
			var from: Vector3 = route_start if i == 0 else points[i - 1]
			ahead += from.distance_to(points[i])

## Ghirlande sospese sulla carreggiata, senza collisioni e raggruppate in due mesh.
func _build_festive_lights() -> void:
	festive_lights = Node3D.new()
	festive_lights.name = "LuciDiNatale"
	add_child(festive_lights)
	var batch := Batch.new()
	var previous := route_start
	var to_next := 35.0
	var colors := [Color("ffd56a"), Color("ff6257"), Color("7ad9da"), Color("fff0aa")]
	for i in points.size():
		var next: Vector3 = points[i]
		var direction := next - previous
		direction.y = 0.0
		var length := direction.length()
		if length > 0.1:
			var along := direction / length
			var across := along.cross(Vector3.UP)
			while to_next <= length:
				var center := previous + along * to_next
				center.y = 5.9
				var yaw := atan2(-along.x, -along.z)
				batch.add("box", center, Vector3(8.0, 0.035, 0.035), Color("384d3b"), yaw, "plain")
				for bulb in 13:
					var offset := (float(bulb) - 6.0) * 0.61
					var bulb_pos := center + across * offset - Vector3.UP * (0.16 + 0.25 * (1.0 - absf(offset) / 3.66))
					batch.add("sphere", bulb_pos, Vector3.ONE * 0.22, colors[bulb % colors.size()], 0.0, "glow")
				# Un fiocco rosso al centro completa le luminarie sospese.
				for side_sign in [-1.0, 1.0]:
					batch.add("sphere", center + across * side_sign * 0.32 - Vector3.UP * 0.44, Vector3(0.6, 0.30, 0.22), Color("c94047"))
				batch.add("sphere", center - Vector3.UP * 0.44, Vector3.ONE * 0.22, Color("ffd56a"), 0.0, "glow")
				to_next += 38.0
			to_next -= length
		previous = next
	batch.flush(festive_lights)
