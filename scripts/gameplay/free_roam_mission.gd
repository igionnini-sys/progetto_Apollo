extends "res://scripts/gameplay/practice_mission.gd"
## Esplorazione senza tappe o completamento. Il recupero conserva l'ultima sosta sulla strada.
## In giro per Volpiano ci sono 10 cassette di frutta da sfondare e 10 stelle colorate da prendere, ognuna sotto
## un fascio di luce del suo colore. Stanno sulle carreggiate delle zone abitate, sparse su tutta la mappa e lontane
## dalla partenza.
signal crate_smashed(fruit: String, count: int)
signal star_collected(color_name: String, count: int)
const Smashable = preload("res://scripts/gameplay/smashable.gd")
const Star = preload("res://scripts/gameplay/story_star.gd")
const FruitCrate = preload("res://scripts/gameplay/fruit_crate.gd")
const Materials = preload("res://scripts/utilities/materials.gd")
const FRUITS := ["arance", "mele", "banane", "uva", "pere", "limoni", "pesche", "kiwi", "fragole", "ciliegie"]
const STARS := [
	["rossa", Color("ff4040")], ["arancione", Color("ff9426")], ["gialla", Color("ffd83a")], ["verde", Color("52d44e")],
	["turchese", Color("2fe0c4")], ["azzurra", Color("5cc8ff")], ["blu", Color("3e63ff")], ["viola", Color("a256ff")],
	["rosa", Color("ff6cc6")], ["bianca", Color("f2f4ff")],
]
## Campionamento delle carreggiate, distanza minima dalla partenza e dal bordo della mappa.
const SAMPLE_METRES := 14.0
const START_CLEARANCE := 90.0
const EDGE_CLEARANCE := 45.0
## Solo vie abitate: un edificio nella stessa cella o in una vicina (celle da 40 m, quindi entro 40–80 m).
const TOWN_CELL := 40.0
const REACH := 2.6
const MESSAGE_SECONDS := 4.0
var free_roam_mode := true
var world: Node3D
var recovery_timer := 0.0
var spots: Array[Dictionary] = []
var crates: Array[Node3D] = []
var stars: Array[Node3D] = []
var beams: Dictionary = {}
var smashed_crates := 0
var collected_stars := 0
var message := ""
var message_time := 0.0

func _init() -> void:
	route_mode = true

func _process(delta: float) -> void:
	message_time = maxf(0.0, message_time - delta)

func _physics_process(delta: float) -> void:
	if not active or not is_instance_valid(world):
		return
	check_treasures()
	if not vehicle.is_on_floor():
		return
	recovery_timer += delta
	if recovery_timer < 1.0 or absf(vehicle.speed) > 0.6:
		return
	recovery_timer = 0.0
	var xy := Vector2(vehicle.global_position.x, vehicle.global_position.z)
	for segment: Array in world.town.nearby_roads(xy, 0.0):
		if Geometry2D.get_closest_point_to_segment(xy, segment[0], segment[1]).distance_to(xy) < float(segment[2]):
			vehicle.spawn_transform = vehicle.global_transform
			break

func restart() -> void:
	stage = 0
	finished = false
	parking_time = 0.0
	recovery_timer = 0.0
	place_treasures()
	changed.emit()

func instructions() -> String:
	if all_found():
		return "Avete trovato tutto! Continuate pure a esplorare Volpiano."
	var hint := nearest_hint()
	return "Segui i fasci di luce: sfonda le cassette e prendi le stelle." + ("  Più vicina: " + hint if hint != "" else "")

## L'oggetto più vicino ancora da trovare: nome, distanza e freccia rispetto al muso di Apollo.
func nearest_hint() -> String:
	if not is_instance_valid(vehicle):
		return ""
	var here := Vector2(vehicle.global_position.x, vehicle.global_position.z)
	var best: Node3D
	var best_distance := INF
	for item in crates + stars:
		if item.get("smashed") == true or item.get("collected") == true:
			continue
		var distance := here.distance_to(Vector2(item.position.x, item.position.z))
		if distance < best_distance:
			best = item
			best_distance = distance
	if best == null:
		return ""
	var forward := -vehicle.global_transform.basis.z
	var toward := Vector2(best.position.x, best.position.z) - here
	# Angolo positivo verso destra, a passi di 45°.
	var angle := atan2(forward.x * toward.y - forward.z * toward.x, forward.x * toward.x + forward.z * toward.y)
	var arrow: String = ["↑", "↗", "→", "↘", "↓", "↙", "←", "↖"][posmod(roundi(angle / (PI / 4.0)), 8)]
	return "%s, %d m %s" % [label_of(best), roundi(best_distance / 10.0) * 10 if best_distance >= 20.0 else roundi(best_distance), arrow]

func label_of(item: Node3D) -> String:
	if item.has_meta("fruit"):
		return "cassetta " + of_fruit(item.get_meta("fruit"))
	return "stella " + str(item.get_meta("color_name"))

## "d'arance", "di pere": la preposizione si elide davanti a vocale.
static func of_fruit(fruit: String) -> String:
	var fruit_name := FruitCrate.fruit_name(fruit).to_lower()
	return ("d'" if fruit_name.left(1) in ["a", "e", "i", "o", "u"] else "di ") + fruit_name

func all_found() -> bool:
	return smashed_crates == crates.size() and collected_stars == stars.size() and not crates.is_empty()

func say(text: String) -> void:
	message = text
	message_time = MESSAGE_SECONDS

## Cassette e stelle nuove a ogni partenza, sempre negli stessi punti.
func place_treasures() -> void:
	for item: Node3D in crates + stars:
		item.queue_free()
	for beam: Node3D in beams.values():
		beam.queue_free()
	crates.clear()
	stars.clear()
	beams.clear()
	smashed_crates = 0
	collected_stars = 0
	message = ""
	message_time = 0.0
	if not is_instance_valid(world):
		return
	if spots.is_empty():
		spots = treasure_spots(FRUITS.size() + STARS.size())
	for i in spots.size():
		var spot: Dictionary = spots[i]
		var item := Node3D.new()
		var color: Color
		if i % 2 == 0:
			var fruit: String = FRUITS[(i / 2) % FRUITS.size()]
			item.set_script(Smashable)
			item.name = "CassettaDa" + FruitCrate.fruit_name(fruit)
			item.fruit_id = fruit
			item.crate_scale = 2.0
			item.visible_until = 260.0
			item.position = spot.position
			item.rotation.y = spot.yaw
			color = FruitCrate.fruit_color(fruit)
			item.set_meta("fruit", fruit)
			crates.append(item)
		else:
			var entry: Array = STARS[(i / 2) % STARS.size()]
			item.set_script(Star)
			item.name = "Stella" + str(entry[0]).capitalize()
			item.color = entry[1]
			item.position = spot.position + Vector3.UP * 1.5
			item.scale = Vector3.ONE * 1.5
			color = entry[1]
			item.set_meta("color_name", entry[0])
			stars.append(item)
		add_child(item)
		beams[item] = add_beam(spot.position, color)

## Colonna di luce sottile del colore dell'oggetto: si vede sopra i tetti da lontano.
func add_beam(at: Vector3, color: Color) -> MeshInstance3D:
	var beam := MeshInstance3D.new()
	beam.name = "Fascio"
	var column := CylinderMesh.new()
	column.top_radius = 1.3
	column.bottom_radius = 1.6
	column.height = 1.0
	column.radial_segments = 12
	column.rings = 1
	column.cap_top = false
	column.cap_bottom = false
	beam.mesh = column
	beam.scale = Vector3(1, 60, 1)
	beam.position = at + Vector3.UP * 30.0
	beam.material_override = Materials.shader("treasure_beam.gdshader", {"tint": color})
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	return beam

## Punti sulle carreggiate il più distanti possibile fra loro e dalla partenza (campionamento del punto più lontano):
## coprono tutta la mappa senza ammucchiarsi. Gli estremi dei segmenti (incroci) restano liberi.
func treasure_spots(count: int) -> Array[Dictionary]:
	var bounds: AABB = world.map_bounds
	var limits := Rect2(bounds.position.x + EDGE_CLEARANCE, bounds.position.z + EDGE_CLEARANCE,
		bounds.size.x - EDGE_CLEARANCE * 2.0, bounds.size.z - EDGE_CLEARANCE * 2.0)
	var start := Vector2(world.spawn.x, world.spawn.z)
	var built := {}
	for outline: PackedVector2Array in world.town.footprints:
		for corner in outline:
			built[Vector2i((corner / TOWN_CELL).floor())] = true
	var candidates: Array[Vector2] = []
	var yaws: PackedFloat32Array = []
	for road: Dictionary in world.data.roads:
		if not road.get("carriageway", road.drivable):
			continue
		for i in range(road.points.size() - 1):
			var a := Vector2(float(road.points[i][0]), float(road.points[i][1]))
			var b := Vector2(float(road.points[i + 1][0]), float(road.points[i + 1][1]))
			var steps := floori(a.distance_to(b) / SAMPLE_METRES)
			for k in range(1, steps):
				var p := a.lerp(b, float(k) / steps)
				if limits.has_point(p) and p.distance_to(start) > START_CLEARANCE and near_houses(p, built):
					candidates.append(p)
					yaws.append(atan2(b.x - a.x, b.y - a.y))
	var nearest := PackedFloat32Array()
	nearest.resize(candidates.size())
	for i in candidates.size():
		nearest[i] = candidates[i].distance_to(start)
	var chosen: Array[Dictionary] = []
	while chosen.size() < count:
		var best := -1
		for i in candidates.size():
			if nearest[i] > 0.0 and (best < 0 or nearest[i] > nearest[best]):
				best = i
		if best < 0:
			break
		var p := candidates[best]
		nearest[best] = 0.0
		if not clear_spot(p):
			continue
		chosen.append({"position": Vector3(p.x, 0.0, p.y), "yaw": yaws[best]})
		for i in candidates.size():
			if nearest[i] > 0.0:
				nearest[i] = minf(nearest[i], candidates[i].distance_to(p))
	return chosen

func near_houses(p: Vector2, built: Dictionary) -> bool:
	var cell := Vector2i((p / TOWN_CELL).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			if built.has(cell + Vector2i(x, y)):
				return true
	return false

## Fuori da edifici, cortili riservati e sottopasso (dove la strada scende sotto il piano della città).
func clear_spot(p: Vector2) -> bool:
	if "underpass" in world and world.underpass != null and world.underpass.near_walls(Vector3(p.x, 0.0, p.y), 6.0):
		return false
	for frontage: PackedVector2Array in world.town.reserved_frontages:
		if Geometry2D.is_point_in_polygon(p, frontage):
			return false
	for outline: PackedVector2Array in world.town.footprints:
		if Geometry2D.is_point_in_polygon(p, outline):
			return false
		for i in outline.size():
			if Geometry2D.get_closest_point_to_segment(p, outline[i], outline[(i + 1) % outline.size()]).distance_to(p) < 1.5:
				return false
	return true

func check_treasures() -> void:
	var here: Vector3 = vehicle.global_position
	for crate in crates:
		if crate.smashed:
			continue
		var gap: Vector3 = here - crate.position
		if Vector2(gap.x, gap.z).length() < REACH and absf(gap.y) < 3.0 and absf(vehicle.speed) > 1.0:
			crate.smash(Vector3(-gap.x, 0, -gap.z).normalized() + Vector3(-vehicle.global_transform.basis.z) * 0.5)
			beams[crate].hide()
			smashed_crates += 1
			var fruit: String = crate.get_meta("fruit")
			say("Cassetta %s sfondata!  %d / %d" % [of_fruit(fruit), smashed_crates, crates.size()])
			if smashed_crates == crates.size():
				say("Tutte le cassette sfondate! Che macedonia, Apollo!")
			celebrate_if_done()
			crate_smashed.emit(fruit, smashed_crates)
	for star in stars:
		if star.collected:
			continue
		var offset: Vector3 = here - star.position
		if Vector2(offset.x, offset.z).length() < REACH and absf(offset.y) < 3.0:
			star.collect()
			beams[star].hide()
			collected_stars += 1
			var color_name: String = star.get_meta("color_name")
			say("Stella %s presa!  %d / %d" % [color_name, collected_stars, stars.size()])
			if collected_stars == stars.size():
				say("Tutte le stelle raccolte! Il cielo di Volpiano è vostro!")
			celebrate_if_done()
			star_collected.emit(color_name, collected_stars)

func celebrate_if_done() -> void:
	if all_found():
		say("Bravissimi! Avete trovato tutte le cassette e tutte le stelle di Volpiano!")
