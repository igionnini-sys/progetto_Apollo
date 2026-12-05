extends Node3D
## Volpiano offline su impronte OSM; quote e facciate non censite restano stimate.
## Strade, muri e tetti sono unificati in poche mesh per lasciare margine agli effetti grafici.
const G = preload("res://scripts/utilities/geometry.gd")
const Materials = preload("res://scripts/utilities/materials.gd")
const DestinationBeacon = preload("res://scripts/gameplay/destination_beacon.gd")
const Meshes = preload("res://scripts/utilities/meshes.gd")
const TownStyle = preload("res://scripts/environment/town_style.gd")
const Batch = preload("res://scripts/environment/town_batch.gd")
const RoadSurface = preload("res://scripts/environment/road_surface.gd")
const Playground = preload("res://scripts/environment/playground.gd")
const TrentoReference = preload("res://scripts/environment/trento_reference.gd")
const NovaraUnderpass = preload("res://scripts/environment/novara_underpass.gd")
const TriesteStreet = preload("res://scripts/environment/trieste_street.gd")
const HomeDeparture = preload("res://scripts/environment/home_departure.gd")
const MadonnaSquare = preload("res://scripts/environment/madonna_square.gd")
## Quote delle superfici rispetto al terreno (sommità a -0,1 m).
const SIDEWALK_Y = -0.085
const ROAD_Y = -0.07
const PAINT_Y = -0.064
## Usura sovrapposta all'asfalto: sopra l'asfalto di Via Trento (+2 mm), sotto la segnaletica.
const WEAR_Y = -0.0655
## Ciuffi aggiuntivi vicino alle strade di dettaglio: tentativi per metro lineare e tetto massimo.
const DENSE_GREENERY_PER_METER := 12.0
const DENSE_GREENERY_LIMIT := 26000
var free_roam_mode: bool = false
var kerb_cells: Dictionary = {}
var christmas_mode: bool = false
var christmas_route_data: Dictionary = {}
var christmas_outbound_count: int = 0
var wash_mode: bool = false
var wash_data: Dictionary = {}
var wash_points: Array[Vector3] = []
var wash_marker: Node3D
var story_id: String = ""
var story_data: Dictionary = {}
var park_id: String = ""
var race_id: String = ""
var race_data: Dictionary = {}
var race_segments: Array = []   # [a, b, semilarghezza + margine] del percorso della gara
const RACE_BUILDING_MARGIN := 0.7
var park_data: Dictionary = {}
var playground: Node3D
var town = TownStyle.new()
var trento = TrentoReference.new()
var underpass = NovaraUnderpass.new()
var trieste = TriesteStreet.new()
var madonna = MadonnaSquare.new()
var home: Node3D
var home_config: Dictionary = {}
var town_stats: Dictionary = {}
var checkpoints: Array[Vector3] = []
var spawn: Vector3
var heading: float
var data: Dictionary
var map_bounds: AABB
var rendered_segments: Dictionary = {}
var urban_ground: Array[PackedVector2Array] = []
## Ogni carreggiata resta libera dai muri per metà larghezza più un margine,
## e comunque per almeno FREE_ROAD_MIN_HALF per lato (Apollo è largo 2,05 m).
const FREE_ROAD_MARGIN := 0.75
const FREE_ROAD_MIN_HALF := 2.5
const FREE_ROAD_MIN_THICKNESS := 1.0
const FREE_ROAD_CELL := 32.0
const KERB_CELL := 240.0
## I modelli dedicati conservano l'ancoraggio geografico durante l'allestimento del lavaggio.
const FIXED_LANDMARK_IDS := [417795500, 897476177, 897476179, 215468999, 215468969, 215469008, 215469040]
var free_road_corridors: Array = []   # [Rect2, PackedVector2Array]
var free_road_index: Dictionary = {}
var free_road_stats := {"clipped": 0, "removed": 0, "pieces": 0, "msec": 0}

func point(value: Array, height: float = 0.0) -> Vector3:
	return Vector3(float(value[0]), height, float(value[1]))

func _ready() -> void:
	name = "VolpianoOSM"
	var map_path := "res://data/map/volpiano.json"
	if FileAccess.file_exists("res://local/volpiano.private.json"):
		map_path = "res://local/volpiano.private.json"
	data = JSON.parse_string(FileAccess.get_file_as_string(map_path))
	if christmas_mode:
		christmas_route_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/map/christmas_route.json"))
		data.route = christmas_route_data.outbound.duplicate()
	if wash_mode:
		wash_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/map/wash_route.json"))
		data.route = wash_data.route
		for stop: Dictionary in wash_data.stops:
			wash_points.append(point(data.nodes[str(stop.node)]))
	if story_id != "":
		story_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/map/story_route.json"))
		data.route = story_data.route
	if race_id != "":
		race_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/%s.json" % race_id))
		data.route = race_data.route_nodes
	if park_id != "":
		var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map/parks.json"))
		for park: Dictionary in catalog.parks:
			if park.id == park_id:
				park_data = park
		data.route = park_data.route
	if park_id == "" and race_id == "" and not wash_mode:
		home_config = HomeDeparture.resolve(data, HomeDeparture.load_settings(get_tree()))
		if not home_config.is_empty() and HomeDeparture.attach_route(data, home_config):
			home = HomeDeparture.new()
			home.settings = home_config
			home.winter = christmas_mode
			home.position = point(home_config.origin)
			home.rotation.y = deg_to_rad(float(home_config.get("yaw_degrees", 0.0)))
			add_child(home)
			town.footprints.append(home.world_outline())
			town.footprints.append(home.lane_world_outline())
	if christmas_mode:
		# Il rientro attraversa il centro e non ripercorre le strade dell'andata.
		var join_index: int = data.route.find(str(christmas_route_data.outbound[0]))
		var home_prefix: Array = data.route.slice(0, join_index) if home != null and join_index > 0 else []
		# Se il cancello sbocca già sul primo segmento, non obbligare Apollo a
		# raggiungere il nodo alle sue spalle e poi invertire la marcia.
		if home_prefix.size() == 2 and str(home_prefix[0]) == "home_spawn" and str(home_prefix[1]) == "home_street":
			var street: Array = data.nodes["home_street"]
			var start: Array = data.nodes[str(christmas_route_data.outbound[0])]
			var next: Array = data.nodes[str(christmas_route_data.outbound[1])]
			var p := Vector2(float(street[0]), float(street[1]))
			var a := Vector2(float(start[0]), float(start[1]))
			var b := Vector2(float(next[0]), float(next[1]))
			var projected := Geometry2D.get_closest_point_to_segment(p, a, b)
			var t := (projected - a).dot(b - a) / maxf((b - a).length_squared(), 0.001)
			if projected.distance_to(p) < 1.0 and t > 0.02 and t < 0.98:
				data.route = home_prefix + christmas_route_data.outbound.slice(1)
		christmas_outbound_count = data.route.size() - 1
		data.route.append_array(christmas_route_data["return"].slice(1))
		home_prefix.reverse()
		data.route.append_array(home_prefix)
	trento.prepare(data.roads)
	trento.clear_pasubio_buildings(data.buildings)
	underpass.prepare(data.roads)
	trieste.prepare(data.roads)
	town.reference = trento
	town.batch.spatial_details_enabled = free_roam_mode
	town.batch.winter = christmas_mode
	town.register_roads(data.roads)
	town.square = madonna
	madonna.prepare(data, town)
	if race_id != "" or wash_mode or christmas_mode:
		prepare_race_clearance()
	prepare_road_clearance()
	var route: Array = data.route
	for id in route:
		var checkpoint := point(data.nodes[id])
		# Nel sottopasso la tappa sta sull'asfalto in fondo alla trincea: monete e banconote non restano in aria.
		checkpoint.y = -underpass.depth_at(checkpoint)
		checkpoints.append(checkpoint)
		town.detail_route.append(Vector2(data.nodes[id][0], data.nodes[id][1]))
	spawn = checkpoints[0] + Vector3.UP * 0.15
	var forward := checkpoints[1] - checkpoints[0]
	heading = atan2(-forward.x, -forward.z)
	if home != null:
		# Come nella realtà: Apollo è parcheggiato nel cortile con il muso verso casa e esce in retromarcia.
		heading += PI
	checkpoints.remove_at(0)
	var bounds := AABB(spawn, Vector3.ZERO)
	for target in checkpoints:
		bounds = bounds.expand(target)
	bounds = bounds.grow(160.0)
	# Via Trento attraversa il margine meridionale della vecchia finestra sulla rotta.
	# Comprendere TUTTI i suoi tratti, con spazio per edifici e camera alle estremità.
	if park_id == "":
		for road: Dictionary in data.roads:
			if road.name == "Via Trento":
				for xy: Array in road.points:
					var p := point(xy)
					bounds = bounds.expand(p - Vector3(65, 0, 65))
					bounds = bounds.expand(p + Vector3(65, 0, 65))
	# Include l'intera impronta del plesso pubblico, che ricade al margine del diorama.
	for building: Dictionary in data.buildings:
		if park_id == "" and int(building.id) == 215468999:
			for xy: Array in building.outline:
				bounds = bounds.expand(point(xy) + Vector3(12, 0, 12))
	if park_id != "":
		var center := geo(park_data.lat, park_data.lon)
		bounds = AABB(center - Vector3(100, 100, 100), Vector3(200, 200, 200))
	if park_id in ["", "madonna"]:
		bounds = madonna.expand_bounds(bounds)
	if free_roam_mode:
		var bbox: Array = data.metadata.bbox
		var north_west := geo(float(bbox[2]), float(bbox[1]))
		var south_east := geo(float(bbox[0]), float(bbox[3]))
		bounds = AABB(Vector3(north_west.x, -160.0, north_west.z), Vector3(south_east.x - north_west.x, 320.0, south_east.z - north_west.z))
	map_bounds = bounds
	# Il prato ha il buco della trincea del sottopasso, dove la strada scende sotto il piano della città.
	var ground: MeshInstance3D
	if underpass.active():
		ground = underpass.build_ground(self, bounds)
	else:
		ground = G.box(self, bounds.get_center() * Vector3(1, 0, 1) - Vector3.UP * 0.6,
			Vector3(bounds.size.x, 1, bounds.size.z), Color("90ab78"), true)
	ground.name = "Prato"
	ground.material_override = Materials.snow_cover() if christmas_mode else Materials.shader("ground.gdshader", {"grass_light": Color("879e68"), "grass_dark": Color("5f7a4f"), "grass_dry": Color("aaa07a"), "flowers": 0.12})
	# Campagna canavesana fuori dal diorama: solo visiva, senza collisioni. È una cornice attorno al diorama,
	# non un piano unico: dentro la trincea del sottopasso si vedrebbe come un soffitto verde.
	var countryside := MeshInstance3D.new()
	countryside.name = "Campagna"
	countryside.mesh = countryside_frame(bounds, 4500.0, -0.3)
	countryside.material_override = Materials.snow_cover() if christmas_mode else Materials.grass(true)
	countryside.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(countryside)
	# Limiti del diorama come siepi: recupero prevedibile senza cadute infinite.
	for side in [-1, 1]:
		G.box(self, Vector3(bounds.get_center().x + side * bounds.size.x / 2, 1, bounds.get_center().z), Vector3(1.4, 2.2, bounds.size.z), Color("698f73"), true).material_override = Materials.hedge(christmas_mode)
		G.box(self, Vector3(bounds.get_center().x, 1, bounds.get_center().z + side * bounds.size.z / 2), Vector3(bounds.size.x, 2.2, 1.4), Color("698f73"), true).material_override = Materials.hedge(christmas_mode)
	build_roads(bounds)
	var landmark_ids := build_buildings(bounds)
	build_urban_ground(bounds)
	town.landmarks(self, landmark_ids)
	madonna.add(self, bounds)
	decorate(bounds)
	trento.add_boundaries(self, bounds)
	trento.add_pasubio(self, bounds)
	underpass.add(self, bounds)
	trieste.add(self, bounds)
	decorate_neighborhoods(bounds)
	if christmas_mode:
		add_route_lamps(bounds)
	scatter_greenery(bounds)
	var decorations := Node3D.new()
	decorations.name = "ArrediCittadini"
	add_child(decorations)
	town.batch.flush(decorations)
	town.add_collisions(self)
	town_stats = town.stats
	town_stats["instances"] = town.batch.instance_count
	var batch_names := {}
	for child in decorations.get_children():
		batch_names[Batch.group_name(child.name)] = true
	town_stats["batches"] = batch_names.size()
	town_stats["batch_nodes"] = decorations.get_child_count()
	town_stats["trento_reference"] = trento.stats
	town_stats["madonna_reference"] = madonna.stats
	if not free_roam_mode:
		route_markers(route)
		arrival_marker()
	if wash_mode:
		$Arrivo/Etichetta.text = "ZONA CHIESA - LAVAGGIO"
		build_wash_marker()
	if story_id != "":
		$Arrivo/Etichetta.text = "SOSTA FINALE · POI A PIEDI"
	if park_id != "":
		$Arrivo/Etichetta.text = "SOSTA PER IL PARCO"
		playground = Node3D.new()
		playground.set_script(Playground)
		playground.park_data = park_data
		playground.position = geo(park_data.lat, park_data.lon)
		add_child(playground)

## Cornice di campagna larga `reach` metri attorno al diorama (sovrapposta di 2 m sotto il prato).
func countryside_frame(bounds: AABB, reach: float, y: float) -> ArrayMesh:
	var inner := Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z).grow(-2.0)
	var outer := inner.grow(reach)
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for band in [Rect2(outer.position, Vector2(outer.size.x, inner.position.y - outer.position.y)),
			Rect2(outer.position.x, inner.end.y, outer.size.x, outer.end.y - inner.end.y),
			Rect2(outer.position.x, inner.position.y, inner.position.x - outer.position.x, inner.size.y),
			Rect2(inner.end.x, inner.position.y, outer.end.x - inner.end.x, inner.size.y)]:
		var a := Vector3(band.position.x, y, band.position.y)
		var b := Vector3(band.end.x, y, band.position.y)
		var c := Vector3(band.end.x, y, band.end.y)
		var d := Vector3(band.position.x, y, band.end.y)
		Meshes.triangle(builder, a, b, c, Vector3.UP)
		Meshes.triangle(builder, a, c, d, Vector3.UP)
	return builder.commit()

func geo(lat: float, lon: float) -> Vector3:
	var origin: Array = data.metadata.origin
	var scale_factor: float = data.metadata.scale
	return Vector3(deg_to_rad(lon - float(origin[1])) * 6371000.0 * cos(deg_to_rad(origin[0])), 0,
		-deg_to_rad(lat - float(origin[0])) * 6371000.0) * scale_factor

func surface_node(builder: SurfaceTool, node_name: String, material: Material, shadows: bool = false) -> MeshInstance3D:
	var arrays := builder.commit_to_arrays()
	var vertices: Variant = arrays[Mesh.ARRAY_VERTEX] if arrays.size() > Mesh.ARRAY_VERTEX else null
	if not vertices is PackedVector3Array or (vertices as PackedVector3Array).is_empty():
		return null
	var result := MeshInstance3D.new()
	result.name = node_name
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	result.mesh = mesh
	result.material_override = material
	if not shadows:
		result.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(result)
	return result

func ribbon(builder: SurfaceTool, a: Vector3, b: Vector3, half_width: float, y: float) -> void:
	var direction := Vector3(b.x - a.x, 0, b.z - a.z)
	if direction.length() < 0.01:
		return
	var side := Vector3(direction.z, 0, -direction.x).normalized() * half_width
	var start := Vector3(a.x, y, a.z)
	var finish := Vector3(b.x, y, b.z)
	Meshes.triangle(builder, start + side, finish + side, finish - side, Vector3.UP)
	Meshes.triangle(builder, start + side, finish - side, start - side, Vector3.UP)

func junction_key(value: Array) -> Vector2i:
	return Vector2i(roundi(float(value[0]) * 2.0), roundi(float(value[1]) * 2.0))

## Clipping parametrico: conserva anche segmenti con entrambi gli estremi fuori mappa.
func clip_road(a: Vector3, b: Vector3, bounds: AABB) -> PackedVector3Array:
	var start := 0.0
	var finish := 1.0
	for axis in [0, 2]:
		var delta: float = b[axis] - a[axis]
		if absf(delta) < 0.00001:
			if a[axis] < bounds.position[axis] or a[axis] > bounds.end[axis]:
				return PackedVector3Array()
			continue
		var low: float = (bounds.position[axis] - a[axis]) / delta
		var high: float = (bounds.end[axis] - a[axis]) / delta
		start = maxf(start, minf(low, high))
		finish = minf(finish, maxf(low, high))
		if start >= finish:
			return PackedVector3Array()
	return PackedVector3Array([a.lerp(b, start), a.lerp(b, finish)])

func sidewalks(surfaces: RefCounted, builder: SurfaceTool, a: Vector3, b: Vector3,
		width: float, profile: String, walk_width: float, priority: int) -> void:
	if a.is_equal_approx(b):
		return
	var direction := (b - a).normalized()
	var side := Vector3(direction.z, 0, -direction.x)
	for sign_side in [-1.0, 1.0]:
		if profile in ["no", "none", "separate"] or (profile == "left" and sign_side < 0) or (profile == "right" and sign_side > 0):
			continue
		var offset: Vector3 = side * sign_side * (width * 0.5 + walk_width * 0.5)
		var uv_frame := Transform3D(Basis(direction, Vector3.UP, -side), a + offset).inverse()
		surfaces.ribbon(builder, a + offset, b + offset, walk_width * 0.5, SIDEWALK_Y, priority, uv_frame)
		surfaces.disc(builder, a + offset, walk_width * 0.5, SIDEWALK_Y, priority + 1, uv_frame)
		surfaces.disc(builder, b + offset, walk_width * 0.5, SIDEWALK_Y, priority + 1, uv_frame)

func junction_distances(points: Array, usage: Dictionary) -> PackedVector2Array:
	var distances := PackedVector2Array()
	distances.resize(points.size())
	var distance := 50.0
	for i in points.size():
		if i > 0:
			distance += point(points[i]).distance_to(point(points[i - 1]))
		if usage[junction_key(points[i])] >= 3:
			distance = 0.0
		distances[i].x = distance
	distance = 50.0
	for i in range(points.size() - 1, -1, -1):
		if i < points.size() - 1:
			distance += point(points[i]).distance_to(point(points[i + 1]))
		if usage[junction_key(points[i])] >= 3:
			distance = 0.0
		distances[i].y = distance
	return distances

func build_roads(bounds: AABB) -> Array:
	# Incroci: punti condivisi da più vie, dove la segnaletica orizzontale si interrompe.
	var usage: Dictionary = {}
	for road: Dictionary in data.roads:
		if not road.get("carriageway", road.drivable):
			continue
		var count: int = road.points.size()
		for i in count:
			var key := junction_key(road.points[i])
			usage[key] = usage.get(key, 0) + (1 if i == 0 or i == count - 1 else 2)
	var asphalt := SurfaceTool.new()
	var walk := SurfaceTool.new()
	var trento_walk := SurfaceTool.new()
	var trento_asphalt := SurfaceTool.new()
	var footpath := SurfaceTool.new()
	var wash_paving := SurfaceTool.new()
	var wash_red_walk := SurfaceTool.new()
	var paint := SurfaceTool.new()
	var road_wear_builder := SurfaceTool.new()
	for builder in [asphalt, walk, trento_walk, trento_asphalt, footpath, wash_paving, wash_red_walk, paint, road_wear_builder]:
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var signs: Array = []
	var surfaces := RoadSurface.new()
	for road: Dictionary in data.roads:
		var rendered := false
		var carriageway: bool = road.get("carriageway", road.drivable)
		var width: float = road.width if carriageway else 3.0
		var photo_street: bool = (road.name == "Via Trento" and road.get("highway", "") == "tertiary") or road.name == "Via Pasubio" or int(road.id) == 125508945 or road.name == "Via Trieste"
		var historic_street: bool = wash_mode and road.name == "Via Umberto Primo"
		var road_surface: SurfaceTool = wash_paving if historic_street else (trento_asphalt if photo_street else asphalt)
		# La carreggiata ritaglia i marciapiedi. Nei raccordi, le superfici dedicate hanno precedenza.
		var road_priority := 0 if historic_street else (2 if photo_street else 4)
		var distances := junction_distances(road.points, usage) if christmas_mode and carriageway else PackedVector2Array()
		for i in road.points.size():
			var a := point(road.points[i])
			if not bounds.has_point(a) or (int(road.id) == NovaraUnderpass.UNDERPASS_ID and underpass.active()):
				continue
			if carriageway:
				surfaces.disc(road_surface, a, width / 2.0, ROAD_Y, road_priority + 1)
			else:
				surfaces.disc(footpath, a, width / 2.0, SIDEWALK_Y, 12)
		for i in range(road.points.size() - 1):
			var a := point(road.points[i])
			var b := point(road.points[i + 1])
			var start := a
			var end := b
			var clipped := clip_road(a, b, bounds)
			if clipped.is_empty():
				continue
			a = clipped[0]
			b = clipped[1]
			rendered_segments[str(road.id)] = int(rendered_segments.get(str(road.id), 0)) + 1
			rendered = true
			if int(road.id) == NovaraUnderpass.UNDERPASS_ID and underpass.active():
				continue  # carreggiata in discesa, segnaletica e collisioni: novara_underpass.gd
			if not carriageway:
				surfaces.ribbon(footpath, a, b, width / 2.0, SIDEWALK_Y, 11)
				continue
			var walk_width: float = (1.6 if road.name == "Via Trieste" else float(trento.catalog.sidewalk_width_estimate)) if photo_street else 1.15
			sidewalks(surfaces, trento_walk if photo_street else walk, a, b, width, road.get("sidewalk", "both"), walk_width, 7 if photo_street else 9)
			if wash_mode and road.name == "Via Circonvallazione" and int(road.id) in [125664126, 675472716]:
				var along := (b - a).normalized()
				var side := Vector3(along.z, 0, -along.x)
				var path_offset := side * (width * 0.5 + 0.4)
				surfaces.ribbon(wash_red_walk, a + path_offset, b + path_offset, 0.38, SIDEWALK_Y, 6)
			var junction_a: bool = usage.get(junction_key(road.points[i]), 0) >= 3
			var junction_b: bool = usage.get(junction_key(road.points[i + 1]), 0) >= 3
			var road_uv := Transform3D.IDENTITY
			var junctions := Vector2(50, 50)
			if christmas_mode and a.distance_squared_to(b) >= 0.0001:
				var along := (b - a).normalized()
				var lateral := along.cross(Vector3.UP) * (width * 0.5)
				road_uv = Transform3D(Basis(along, Vector3.UP, lateral), a).affine_inverse()
				junctions = Vector2(distances[i].x + start.distance_to(a), distances[i + 1].y + end.distance_to(a))
			surfaces.ribbon(road_surface, a, b, width / 2.0, ROAD_Y, road_priority, road_uv, junctions)
			if not historic_street and not christmas_mode:
				road_wear(road_wear_builder, a, b, width, junction_a, junction_b, int(road.id) * 131 + i, int(road.get("oneway", 0)) != 0)
			var kerb_clear_a: float = width / 2.0 + 2.0 if junction_a else 0.0
			var kerb_clear_b: float = width / 2.0 + 2.0 if junction_b else 0.0
			kerb_edges(a, b, width / 2.0, kerb_clear_a, kerb_clear_b, road.get("sidewalk", "both"))
			if int(road.get("oneway", 0)) == 0 and road.get("highway", "tertiary") in ["primary", "secondary", "tertiary"]:
				var clear_a: float = width / 2.0 + 3.0 if junction_a else 0.0
				var clear_b: float = width / 2.0 + 3.0 if junction_b else 0.0
				center_dashes(paint, a, b, clear_a, clear_b)
				var seg_len := a.distance_to(b)
				if (photo_street or width >= 5.5) and seg_len > clear_a + clear_b + 0.4:
					var direction := (b - a).normalized()
					var side := Vector3(direction.z, 0, -direction.x)
					for sign_side in [-1.0, 1.0]:
						var offset: Vector3 = side * sign_side * (width * 0.5 - 0.18)
						ribbon(paint, a + direction * clear_a + offset, b - direction * clear_b + offset, 0.042, PAINT_Y)
					# Linee di arresto trasversali prima degli incroci principali.
					if junction_a and seg_len > clear_a + 4.0:
						var stop_a := a + direction * (clear_a + 0.35)
						ribbon(paint, stop_a - side * (width * 0.46), stop_a - side * 0.12, 0.16, PAINT_Y)
					if junction_b and seg_len > clear_b + 4.0:
						var stop_b := b - direction * (clear_b + 0.35)
						ribbon(paint, stop_b + side * 0.12, stop_b + side * (width * 0.46), 0.16, PAINT_Y)
		if rendered and road.name != "":
			signs.append(road)
	surfaces.flush()
	var snowy_paving := Materials.snow_cover(Materials.SNOW_PAVING) if christmas_mode else null
	var snowy_road := Materials.snow_cover(Materials.SNOW_ROAD) if christmas_mode else null
	surface_node(walk, "Marciapiedi", snowy_paving if christmas_mode else Materials.paving(Color("bdbbb2"), 0.67, true))
	surface_node(footpath, "Percorsi", snowy_paving if christmas_mode else Materials.paving(Color("e6d3a8"), 0.45))
	surface_node(wash_paving, "PavimentazioneViaUmberto", Materials.paving(Color("92877f"), 0.18))
	surface_node(wash_red_walk, "PercorsoRossoCirconvallazione", Materials.paving(Color("b56e5f"), 0.38))
	surface_node(asphalt, "Asfalto", snowy_road if christmas_mode else Materials.shader("asphalt.gdshader", {"base_color": Color("5f6569"), "wear": 0.55}))
	surface_node(trento_walk, "AutobloccantiViaTrento", snowy_paving if christmas_mode else Materials.paving(Color("b69f90"), 0.24, true))
	surface_node(trento_asphalt, "AsfaltoViaTrento", snowy_road if christmas_mode else Materials.shader("asphalt.gdshader", {"base_color": Color("5f6569"), "wear": 0.85}))
	surface_node(road_wear_builder, "UsuraStrada", Materials.shader("road_wear.gdshader"))
	surface_node(paint, "Segnaletica", Materials.road_paint(Color("f4efe0"), christmas_mode))
	for cell: Vector2i in kerb_cells:
		surface_node(kerb_cells[cell], "BordurePietra_%d_%d" % [cell.x, cell.y], Materials.shader("kerb.gdshader", {"winter": christmas_mode}), true)
	kerb_cells.clear()
	return signs

## Quad di usura per lo shader road_wear: tipo 0 tracce, 1 rappezzo, 2 tombino, 3 caditoia.
## Lo shader non ha facce da orientare (cull_disabled): basta una coppia di triangoli piani.
func wear_quad(builder: SurfaceTool, center: Vector3, along: Vector3, side: Vector3, half_along: float, half_side: float, kind: int, seed_value: float) -> void:
	var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for index in [0, 1, 2, 0, 2, 3]:
		var corner: Vector2 = corners[index]
		builder.set_normal(Vector3.UP)
		builder.set_color(Color(float(kind) / 4.0, seed_value, 0.0, 1.0))
		builder.set_uv(Vector2(corner.y * half_side, corner.x * half_along))
		builder.set_uv2(Vector2(half_side, half_along))
		builder.add_vertex(Vector3(center.x, WEAR_Y, center.z) + along * corner.x * half_along + side * corner.y * half_side)

## Usura dell'asfalto di un segmento: tracce delle ruote, qualche scavo rappezzato, tombini e caditoie.
## Solo estetica e deterministica (seme = identificativo della strada): la città è identica a ogni avvio.
func road_wear(builder: SurfaceTool, a: Vector3, b: Vector3, width: float, junction_a: bool, junction_b: bool, seed_value: int, oneway: bool) -> void:
	if width < 3.2:
		return
	var length := a.distance_to(b)
	var clear_a: float = width / 2.0 + 2.5 if junction_a else 0.6
	var clear_b: float = width / 2.0 + 2.5 if junction_b else 0.6
	var run := length - clear_a - clear_b
	if run < 2.5:
		return
	var direction := (b - a).normalized()
	var side := Vector3(direction.z, 0, -direction.x)
	var start := a + direction * clear_a
	var tag := float(posmod(seed_value, 997)) / 997.0
	var lanes: Array[float] = [0.0]
	if not oneway and width >= 5.0:
		lanes = [-width * 0.25, width * 0.25]
	for lane in lanes:
		for wheel in [-0.78, 0.78]:
			wear_quad(builder, start + direction * run * 0.5 + side * (lane + wheel), direction, side, run * 0.5, 0.36, 0, fposmod(tag + lane * 0.1 + wheel * 0.07, 1.0))
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	# Scavi per i sottoservizi: strisce trasversali o rappezzi lungo una corsia.
	for slot in int(run / 14.0):
		if random.randf() > 0.32:
			continue
		var at := random.randf_range(1.0, maxf(1.1, run - 1.0))
		if random.randf() < 0.6:
			var half_along := random.randf_range(0.3, 0.6)
			if at + half_along < run:
				wear_quad(builder, start + direction * at, direction, side, half_along, width * 0.5 - 0.12, 1, tag)
		else:
			var half_along := random.randf_range(1.5, 3.5)
			var lateral := random.randf_range(-width * 0.25, width * 0.25)
			var half_side := random.randf_range(0.5, 0.9)
			if at > half_along and at + half_along < run:
				wear_quad(builder, start + direction * at + side * lateral, direction, side, half_along, half_side, 1, tag)
	if run > 7.0 and random.randf() < 0.3:
		var lateral := random.randf_range(-width * 0.22, width * 0.22)
		wear_quad(builder, start + direction * random.randf_range(2.0, run - 2.0) + side * lateral, direction, side, 0.34, 0.34, 2, tag)
	if run > 9.0 and random.randf() < 0.3:
		var edge := (width * 0.5 - 0.32) * (1.0 if random.randf() < 0.5 else -1.0)
		wear_quad(builder, start + direction * random.randf_range(2.0, run - 2.0) + side * edge, direction, side, 0.2, 0.3, 3, tag)

## Cordoli in pietra di Luserna con smusso e cunetta di scolo a filo asfalto; incroci aperti.
## Cordoli in blocchi spaziali: una sola mesh per tutta la città verrebbe elaborata per intero a ogni frame.
func kerb_builder(pos: Vector3) -> SurfaceTool:
	var cell := Vector2i(floori(pos.x / KERB_CELL), floori(pos.z / KERB_CELL))
	if not kerb_cells.has(cell):
		var builder := SurfaceTool.new()
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		kerb_cells[cell] = builder
	return kerb_cells[cell]

func kerb_edges(a: Vector3, b: Vector3, half_width: float, clear_a: float, clear_b: float, profile: String = "both") -> void:
	var length := a.distance_to(b)
	if length < clear_a + clear_b + 0.4:
		return
	var direction := (b - a).normalized()
	var side := Vector3(direction.z, 0, -direction.x)
	for sign_side in [-1.0, 1.0]:
		if profile in ["no", "none", "separate"] or (profile == "left" and sign_side < 0) or (profile == "right" and sign_side > 0):
			continue
		var offset: Vector3 = side * sign_side
		# Cunetta scura continua alla base del cordolo per staccare asfalto e pietra.
		var g0 := a + direction * clear_a + offset * (half_width - 0.12)
		var g1 := a + direction * (length - clear_b) + offset * (half_width - 0.12)
		var gy := ROAD_Y + 0.003
		var groove := kerb_builder((g0 + g1) * 0.5)
		groove.set_color(Color("505352"))
		Meshes.triangle(groove, Vector3(g0.x, gy, g0.z), Vector3(g1.x, gy, g1.z), Vector3(g1.x, gy, g1.z) + offset * 0.15, Vector3.UP)
		Meshes.triangle(groove, Vector3(g0.x, gy, g0.z), Vector3(g1.x, gy, g1.z) + offset * 0.15, Vector3(g0.x, gy, g0.z) + offset * 0.15, Vector3.UP)
		var t := clear_a
		while t < length - clear_b - 0.02:
			var stop := minf(t + 1.06, length - clear_b)
			var start := a + direction * (t + 0.015) + offset * (half_width + 0.02)
			var end := a + direction * stop + offset * (half_width + 0.02)
			var p := Vector3(start.x, -0.012, start.z)
			var q := Vector3(end.x, -0.012, end.z)
			var r := q + offset * 0.20
			var s := p + offset * 0.20
			var stone_tone := Color("ccc9bc").darkened(float(posmod(int(t * 10.0), 5)) * 0.022)
			var builder := kerb_builder(start)
			builder.set_color(stone_tone)
			Meshes.triangle(builder, p, q, r, Vector3.UP)
			Meshes.triangle(builder, p, r, s, Vector3.UP)
			var lower := Vector3.UP * (SIDEWALK_Y + 0.012)
			builder.set_color(stone_tone.darkened(0.14))
			Meshes.triangle(builder, p, p + lower, q + lower, -offset)
			Meshes.triangle(builder, p, q + lower, q, -offset)
			Meshes.triangle(builder, s, r + lower, s + lower, offset)
			Meshes.triangle(builder, s, r, r + lower, offset)
			t += 1.09

func center_dashes(builder: SurfaceTool, a: Vector3, b: Vector3, clear_a: float, clear_b: float) -> void:
	var length := a.distance_to(b)
	var direction := (b - a) / maxf(length, 0.001)
	var t := 1.0
	while t + 2.5 < length:
		var start := t
		var finish := t + 2.5
		t += 5.5
		if start < clear_a or finish > length - clear_b:
			continue
		ribbon(builder, a + direction * start, a + direction * finish, 0.07, PAINT_Y)

func signed_area(outline: PackedVector2Array) -> float:
	var total := 0.0
	for i in outline.size():
		var p := outline[i]
		var q := outline[(i + 1) % outline.size()]
		total += p.x * q.y - q.x * p.y
	return total * 0.5

## Gara: segmenti del percorso con la semilarghezza reale della strada più un margine.
func prepare_race_clearance() -> void:
	var widths: Dictionary = {}
	for road: Dictionary in data.roads:
		for i in range(road.points.size() - 1):
			var a := Vector2(road.points[i][0], road.points[i][1])
			var b := Vector2(road.points[i + 1][0], road.points[i + 1][1])
			if wash_mode:
				var width: float = float(road.width) if road.get("carriageway", road.drivable) else 3.0
				widths[[a, b]] = maxf(float(widths.get([a, b], 0.0)), width)
				widths[[b, a]] = maxf(float(widths.get([b, a], 0.0)), width)
			else:
				widths[[a, b]] = float(road.width)
				widths[[b, a]] = float(road.width)
	race_segments.clear()
	for i in range(data.route.size() - 1):
		var a := Vector2(data.nodes[data.route[i]][0], data.nodes[data.route[i]][1])
		var b := Vector2(data.nodes[data.route[i + 1]][0], data.nodes[data.route[i + 1]][1])
		# Proteggere tutta la superficie visibile, non soltanto il passaggio del furgone.
		var clearance: float = float(widths.get([a, b], 6.0)) * 0.5 + RACE_BUILDING_MARGIN
		race_segments.append([a, b, clearance])

## Verifica se un'impronta invade la carreggiata del percorso o il suo margine.
func race_blocks(outline: PackedVector2Array) -> bool:
	var box := outline_bounds(outline)
	for entry: Array in race_segments:
		var a: Vector2 = entry[0]
		var b: Vector2 = entry[1]
		var clearance: float = entry[2]
		var segment_box := Rect2(a.min(b), (a - b).abs()).grow(clearance)
		if not box.intersects(segment_box, true):
			continue
		if Geometry2D.is_point_in_polygon(a, outline) or Geometry2D.is_point_in_polygon(b, outline):
			return true
		for i in outline.size():
			var c := outline[i]
			var d := outline[(i + 1) % outline.size()]
			if Geometry2D.segment_intersects_segment(a, b, c, d) != null:
				return true
			var closest_on_edge := Geometry2D.get_closest_point_to_segment(a, c, d)
			var nearest := minf(minf(a.distance_to(closest_on_edge), b.distance_to(Geometry2D.get_closest_point_to_segment(b, c, d))),
				minf(c.distance_to(Geometry2D.get_closest_point_to_segment(c, a, b)), d.distance_to(Geometry2D.get_closest_point_to_segment(d, a, b))))
			if nearest < clearance:
				return true
	return false

func outline_bounds(outline: PackedVector2Array) -> Rect2:
	return Meshes.polygon_bounds(outline)

func translated_outline(outline: PackedVector2Array, offset: Vector2) -> PackedVector2Array:
	var result := PackedVector2Array()
	for p in outline:
		result.append(p + offset)
	return result

## Cerca la posizione libera più vicina senza modificare forma e dimensioni.
func relocate_wash_building(outline: PackedVector2Array, entries: Array, current: int) -> PackedVector2Array:
	var fallback := PackedVector2Array()
	var first_clear_distance := 0.0
	var smallest_overlap := INF
	var neighbours: Array = []
	var search_bounds := outline_bounds(outline).grow(45.0)
	for i in entries.size():
		if i == current:
			continue
		var other: PackedVector2Array = entries[i][1]
		var other_bounds := outline_bounds(other)
		if search_bounds.intersects(other_bounds):
			neighbours.append([other, other_bounds])
	for step in range(1, 81):
		var distance := float(step) * 0.5
		# Evita di spostare la casa in un altro isolato per separare impronte adiacenti.
		if not fallback.is_empty() and distance > first_clear_distance + 2.0:
			break
		for direction in 24:
			var angle := TAU * float(direction) / 24.0
			var candidate := translated_outline(outline, Vector2(cos(angle), sin(angle)) * distance)
			if race_blocks(candidate) or road_obstructed(candidate):
				continue
			if fallback.is_empty():
				fallback = candidate
				first_clear_distance = distance
			var candidate_bounds := outline_bounds(candidate)
			var overlap_area := 0.0
			for neighbour: Array in neighbours:
				if candidate_bounds.intersects(neighbour[1]):
					for intersection: PackedVector2Array in Geometry2D.intersect_polygons(candidate, neighbour[0]):
						overlap_area += absf(signed_area(intersection))
			if overlap_area < smallest_overlap:
				smallest_overlap = overlap_area
				fallback = candidate
			if overlap_area < 0.001:
				return candidate
	# In un isolato molto fitto conserva comunque la casa e la strada libera.
	if not fallback.is_empty():
		return fallback
	push_warning("Impossibile arretrare un edificio dalla strada entro 40 metri")
	return outline

## Larghezza semplificata della SP3: ritaglia solo le parti delle impronte che
## entrano nella strada. I dati OSM di partenza rimangono invariati.
func clear_trieste_outline(outline: PackedVector2Array) -> Array[PackedVector2Array]:
	var pieces: Array[PackedVector2Array] = [outline]
	var clearance := TriesteStreet.ROAD_WIDTH * 0.5 + 0.7
	for line: Array in trieste.lines:
		for i in range(line.size() - 1):
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			var tangent := (b - a).normalized()
			if tangent.length_squared() < 0.5:
				continue
			var side := Vector2(-tangent.y, tangent.x) * clearance
			var start := a - tangent * clearance
			var finish := b + tangent * clearance
			var corridor := PackedVector2Array([start + side, finish + side, finish - side, start - side])
			var road_box := outline_bounds(corridor)
			var remaining: Array[PackedVector2Array] = []
			for piece: PackedVector2Array in pieces:
				if not outline_bounds(piece).intersects(road_box, true) or Geometry2D.intersect_polygons(piece, corridor).is_empty():
					remaining.append(piece)
				else:
					for clipped: PackedVector2Array in Geometry2D.clip_polygons(piece, corridor):
						if clipped.size() >= 3 and absf(signed_area(clipped)) > 1.0:
							remaining.append(clipped)
			pieces = remaining
			if pieces.is_empty():
				return pieces
	return pieces

## Un corridoio a stadio attorno a ogni segmento di carreggiata, indicizzato per cella.
## Si usano segmenti singoli (senza buchi) e le stesse calotte tonde dei dischi d'incrocio.
func prepare_road_clearance() -> void:
	var started := Time.get_ticks_msec()
	free_road_corridors.clear()
	free_road_index.clear()
	for road: Dictionary in data.roads:
		if not road.get("carriageway", road.drivable):
			continue
		var clearance := maxf(float(road.width) * 0.5 + FREE_ROAD_MARGIN, FREE_ROAD_MIN_HALF)
		for i in range(road.points.size() - 1):
			var a := Vector2(float(road.points[i][0]), float(road.points[i][1]))
			var b := Vector2(float(road.points[i + 1][0]), float(road.points[i + 1][1]))
			if a.distance_to(b) < 0.01:
				continue
			for corridor: PackedVector2Array in Geometry2D.offset_polyline(PackedVector2Array([a, b]), clearance, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND):
				var box := outline_bounds(corridor)
				var index := free_road_corridors.size()
				free_road_corridors.append([box, corridor])
				for x in range(floori(box.position.x / FREE_ROAD_CELL), floori(box.end.x / FREE_ROAD_CELL) + 1):
					for y in range(floori(box.position.y / FREE_ROAD_CELL), floori(box.end.y / FREE_ROAD_CELL) + 1):
						var key := Vector2i(x, y)
						if not free_road_index.has(key):
							free_road_index[key] = []
						free_road_index[key].append(index)
	free_road_stats.msec += Time.get_ticks_msec() - started

func nearby_road_corridors(box: Rect2) -> Dictionary:
	var candidates: Dictionary = {}
	for x in range(floori(box.position.x / FREE_ROAD_CELL), floori(box.end.x / FREE_ROAD_CELL) + 1):
		for y in range(floori(box.position.y / FREE_ROAD_CELL), floori(box.end.y / FREE_ROAD_CELL) + 1):
			for index: int in free_road_index.get(Vector2i(x, y), []):
				if not candidates.has(index) and box.intersects(free_road_corridors[index][0], true):
					candidates[index] = true
	return candidates

func road_obstructed(outline: PackedVector2Array) -> bool:
	for index: int in nearby_road_corridors(outline_bounds(outline)):
		if overlaps_road(outline, free_road_corridors[index][1]):
			return true
	return false

func overlaps_road(outline: PackedVector2Array, corridor: PackedVector2Array) -> bool:
	for overlap: PackedVector2Array in Geometry2D.intersect_polygons(outline, corridor):
		if absf(signed_area(overlap)) > 0.01:
			return true
	return false

## Un corridoio interamente racchiuso richiede due pezzi semplici per costruire muri e tetti.
func subtract_road(piece: PackedVector2Array, corridor: PackedVector2Array) -> Array[PackedVector2Array]:
	return Meshes.subtract_polygon(piece, corridor)

## Toglie dall'impronta la parte che cade nei corridoi e scarta i frammenti sottili.
func clear_road_outline(outline: PackedVector2Array) -> Array[PackedVector2Array]:
	var started := Time.get_ticks_msec()
	var candidates := nearby_road_corridors(outline_bounds(outline))
	var pieces: Array[PackedVector2Array] = [outline]
	var changed := false
	for index: int in candidates:
		var entry: Array = free_road_corridors[index]
		var corridor: PackedVector2Array = entry[1]
		var remaining: Array[PackedVector2Array] = []
		for piece: PackedVector2Array in pieces:
			if not outline_bounds(piece).intersects(entry[0], true) or not overlaps_road(piece, corridor):
				remaining.append(piece)
				continue
			changed = true
			for clipped: PackedVector2Array in subtract_road(piece, corridor):
				if clipped.size() >= 3 and absf(signed_area(clipped)) > 2.0 and not Geometry2D.triangulate_polygon(clipped).is_empty() and not Geometry2D.offset_polygon(clipped, -FREE_ROAD_MIN_THICKNESS * 0.5).is_empty():
					remaining.append(clipped)
		pieces = remaining
		if pieces.is_empty():
			break
	free_road_stats.msec += Time.get_ticks_msec() - started
	if changed:
		free_road_stats.clipped += 1
		free_road_stats.pieces += pieces.size()
		if pieces.is_empty():
			free_road_stats.removed += 1
	return pieces

func build_buildings(bounds: AABB) -> Dictionary:
	var walls := SurfaceTool.new()
	walls.begin(Mesh.PRIMITIVE_TRIANGLES)
	var roofs := SurfaceTool.new()
	roofs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var landmark_ids: Dictionary = {}
	var facade_entries: Array = []
	var building_entries: Array = []
	var scale_factor: float = data.metadata.scale
	for building: Dictionary in data.buildings:
		if home != null and home.replaces(int(building.id)):
			continue
		var outline := PackedVector2Array()
		var inside := true
		for xy: Array in building.outline:
			inside = inside and bounds.has_point(point(xy))
			outline.append(Vector2(xy[0], xy[1]))
		if not inside or outline.size() < 4:
			continue
		outline.remove_at(outline.size() - 1)
		if Geometry2D.triangulate_polygon(outline).is_empty():
			continue
		for clipped: PackedVector2Array in clear_trieste_outline(outline):
			building_entries.append([building, clipped])
	if wash_mode:
		for i in building_entries.size():
			var outline: PackedVector2Array = building_entries[i][1]
			if not int(building_entries[i][0].id) in FIXED_LANDMARK_IDS and race_blocks(outline):
				building_entries[i][1] = relocate_wash_building(outline, building_entries, i)
	var clear_entries: Array = []
	for entry: Array in building_entries:
		for piece: PackedVector2Array in clear_road_outline(entry[1]):
			clear_entries.append([entry[0], piece])
	for entry: Array in clear_entries:
		var building: Dictionary = entry[0]
		var outline: PackedVector2Array = entry[1]
		if not wash_mode and race_blocks(outline):
			continue
		town.footprints.append(outline)
		var h: float = town.height(building)
		add_walls(walls, faces, outline, h, town.wall_color(building))
		if not int(building.id) in [215468999, 215468969]:
			add_roof(roofs, outline, h, building)
		facade_entries.append([outline, building, h])
		if int(building.id) == 417795500:
			landmark_ids[417795500] = {"origin": geo(45.201633, 7.775481), "scale": scale_factor}
		if int(building.id) == 897476177:
			landmark_ids[897476177] = {"origin": geo(45.201835, 7.775600), "scale": scale_factor}
		if int(building.id) == 215468999:
			landmark_ids[215468999] = {"origin": geo(45.1993144, 7.781281), "scale": scale_factor}
	# Tutte le impronte devono essere note prima di collocare i piccoli piazzali.
	for entry: Array in facade_entries:
		town.facade(entry[0], entry[1], entry[2])
	surface_node(walls, "Edifici", Materials.walls(), true)
	surface_node(roofs, "Tetti", Materials.roofs(christmas_mode), true)
	# Collider concavo generato dalle stesse impronte, senza rettangoli sopra le strade.
	var body := StaticBody3D.new()
	body.name = "EdificiCollisione"
	var collision := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	collision.shape = shape
	body.add_child(collision)
	add_child(body)
	return landmark_ids

## Piazzali OSM e piccole fasce stimate attorno agli edifici: sotto strade e marciapiedi.
## Le aree speciali (piazza, scuola, cortile di partenza) restano ai modelli dedicati.
func build_urban_ground(bounds: AABB) -> void:
	var lots := SurfaceTool.new()
	var parking := SurfaceTool.new()
	var paving := SurfaceTool.new()
	var frontages := SurfaceTool.new()
	for builder in [lots, parking, paving, frontages]:
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var surfaces := RoadSurface.new()
	var boundary := PackedVector2Array([
		Vector2(bounds.position.x, bounds.position.z), Vector2(bounds.end.x, bounds.position.z),
		Vector2(bounds.end.x, bounds.end.z), Vector2(bounds.position.x, bounds.end.z)])
	for building: Dictionary in data.buildings:
		if int(building.id) in [215468969, 215468999, 215469008, 215469040] or (home != null and home.replaces(int(building.id))):
			continue
		var outline := PackedVector2Array()
		for xy: Array in building.outline:
			outline.append(Vector2(float(xy[0]), float(xy[1])))
		if outline.size() < 4:
			continue
		outline.remove_at(outline.size() - 1)
		var center := Vector2.ZERO
		for p in outline:
			center += p
		center /= outline.size()
		if not bounds.has_point(Vector3(center.x, 0, center.y)):
			continue
		# Solo edifici vicini alla viabilità: non trasformare la campagna in pavimento.
		var near_road := false
		for segment: Array in town.nearby_roads(center, 0.0):
			if Geometry2D.get_closest_point_to_segment(center, segment[0], segment[1]).distance_to(center) < 30.0:
				near_road = true
				break
		if not near_road:
			continue
		for patch: PackedVector2Array in Geometry2D.offset_polygon(outline, 3.0):
			add_urban_polygon(surfaces, lots, patch, boundary, 3)
	for area: Dictionary in data.get("surfaces", []):
		var outline := PackedVector2Array()
		for xy: Array in area.outline:
			outline.append(Vector2(float(xy[0]), float(xy[1])))
		if outline.size() < 4:
			continue
		outline.remove_at(outline.size() - 1)
		add_urban_polygon(surfaces, parking if area.kind == "parking" else paving, outline, boundary, 0 if area.kind == "parking" else 1)
	for frontage: PackedVector2Array in town.paved_frontages:
		add_urban_polygon(surfaces, frontages, frontage, boundary, 2)
	surfaces.flush()
	var snowy_paving := Materials.snow_cover(Materials.SNOW_PAVING) if christmas_mode else null
	surface_node(lots, "CortiliStimati", snowy_paving if christmas_mode else Materials.paving(Color("aaa79c"), 0.8))
	surface_node(parking, "ParcheggiOSM", snowy_paving if christmas_mode else Materials.asphalt(Color("777b7a")))
	surface_node(paving, "AreePavimentateOSM", snowy_paving if christmas_mode else Materials.paving(Color("b5aea0"), 0.55))
	surface_node(frontages, "PiazzaliFacciate", snowy_paving if christmas_mode else Materials.paving())

func add_urban_polygon(surfaces: RefCounted, builder: SurfaceTool, outline: PackedVector2Array, boundary: PackedVector2Array, priority: int) -> void:
	var pieces := Geometry2D.intersect_polygons(outline, boundary)
	for piece: PackedVector2Array in pieces:
		var overlaps_reserved := false
		for reserved: PackedVector2Array in town.reserved_frontages:
			if not Geometry2D.intersect_polygons(piece, reserved).is_empty():
				overlaps_reserved = true
				break
		if overlaps_reserved:
			continue
		if Geometry2D.triangulate_polygon(piece).is_empty():
			continue
		urban_ground.append(piece)
		surfaces.add(builder, piece, -0.092, priority)

func add_walls(builder: SurfaceTool, faces: PackedVector3Array, outline: PackedVector2Array, h: float, color: Color) -> void:
	var orientation := 1.0 if signed_area(outline) > 0.0 else -1.0
	builder.set_color(color)
	var along := 0.0
	for i in outline.size():
		var p := outline[i]
		var q := outline[(i + 1) % outline.size()]
		var edge := q - p
		var outward := Vector3(edge.y, 0, -edge.x).normalized() * orientation
		var a := Vector3(p.x, -0.15, p.y)
		var b := Vector3(q.x, -0.15, q.y)
		var c := Vector3(q.x, h, q.y)
		var d := Vector3(p.x, h, p.y)
		var length := edge.length()
		Meshes.triangle(builder, a, b, c, outward, [Vector2(along, 0), Vector2(along + length, 0), Vector2(along + length, h)])
		Meshes.triangle(builder, a, c, d, outward, [Vector2(along, 0), Vector2(along + length, h), Vector2(along, h)])
		along += length
		faces.append_array([a, b, c, a, c, d])

func add_roof(builder: SurfaceTool, outline: PackedVector2Array, h: float, building: Dictionary) -> void:
	var id := int(building.id)
	var tones := [Color("8e5e46"), Color("9d6b50"), Color("a4765b"), Color("826254"), Color("986c57"), Color("aa785c")]
	var roof_color: Color = tones[posmod(id, tones.size())]
	var orientation := 1.0 if signed_area(outline) > 0.0 else -1.0
	if building.get("roof_shape", "") == "flat" or building.get("kind", "") in ["industrial", "warehouse"] or id in [215468999, 215469008, 215469040]:
		var flat_col := Color("c9cdcc") if id == 215468999 else Color("9b9a90")
		builder.set_color(flat_col)
		var indices := Geometry2D.triangulate_polygon(outline)
		for i in range(0, indices.size(), 3):
			var a := outline[indices[i]]
			var b := outline[indices[i + 1]]
			var c := outline[indices[i + 2]]
			Meshes.triangle(builder, Vector3(a.x, h, a.y), Vector3(b.x, h, b.y), Vector3(c.x, h, c.y), Vector3.UP, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
		# Cordolo/parapetto perimetrale di coronamento sui tetti piani.
		if id != 215468999:
			builder.set_color(flat_col.lightened(0.14))
			for i in outline.size():
				var p := outline[i]
				var q := outline[(i + 1) % outline.size()]
				var edge := q - p
				if edge.length() < 0.2:
					continue
				var outward := Vector3(edge.y, 0, -edge.x).normalized() * orientation
				var a0 := Vector3(p.x, h, p.y)
				var b0 := Vector3(q.x, h, q.y)
				var a1 := a0 + Vector3.UP * 0.24
				var b1 := b0 + Vector3.UP * 0.24
				Meshes.triangle(builder, a0, b0, b1, outward, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
				Meshes.triangle(builder, a0, b1, a1, outward, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
		return
	var area := absf(signed_area(outline))
	var hull := Geometry2D.convex_hull(outline)
	var hull_area := absf(signed_area(hull))
	var center := Vector2.ZERO
	for p in outline:
		center += p
	center /= outline.size()
	# Asse principale dell'impronta: la linea di colmo segue il lato lungo.
	var sxx := 0.0
	var syy := 0.0
	var sxy := 0.0
	for p in outline:
		var d := p - center
		sxx += d.x * d.x
		syy += d.y * d.y
		sxy += d.x * d.y
	var angle := 0.5 * atan2(2.0 * sxy, sxx - syy)
	var u := Vector2(cos(angle), sin(angle))
	var v := Vector2(-u.y, u.x)
	var min_u := INF
	var max_u := -INF
	var min_v := INF
	var max_v := -INF
	for p in outline:
		min_u = minf(min_u, (p - center).dot(u))
		max_u = maxf(max_u, (p - center).dot(u))
		min_v = minf(min_v, (p - center).dot(v))
		max_v = maxf(max_v, (p - center).dot(v))
	var half_length := (max_u - min_u) / 2.0
	var half_width := (max_v - min_v) / 2.0
	var middle := center + u * (min_u + max_u) / 2.0 + v * (min_v + max_v) / 2.0
	if half_width > half_length:
		var swap := half_width
		half_width = half_length
		half_length = swap
		var axis := u
		u = v
		v = -axis
	var hipped := hull_area > 0.0 and area / hull_area > 0.86 and half_width > 1.2 and half_width < 13.0
	if not hipped and id != 417795500:
		for inset in [2.2, 1.5, 1.0]:
			if terrace_roof(builder, outline, h, roof_color, inset, Color("cdbfa8") if id == 215468999 else roof_color.darkened(0.1)):
				return
	if not hipped or id == 417795500:
		builder.set_color(Color("c2b29b"))
		var indices := Geometry2D.triangulate_polygon(outline)
		for i in range(0, indices.size(), 3):
			var points: Array[Vector3] = []
			for k in 3:
				var p := outline[indices[i + k]]
				points.append(Vector3(p.x, h + 0.02, p.y))
			Meshes.triangle(builder, points[0], points[1], points[2], Vector3.UP, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
		return
	var rise := clampf(half_width * 0.55, 0.9, 3.4)
	var ridge_scale := maxf(0.0, (half_length - half_width) / half_length)
	var count := outline.size()
	var outer: Array[Vector3] = []
	var inner: Array[Vector3] = []
	for i in count:
		var p := outline[i]
		var previous := outline[(i - 1 + count) % count]
		var following := outline[(i + 1) % count]
		var n1 := Vector2(p.y - previous.y, -(p.x - previous.x)).normalized() * orientation
		var n2 := Vector2(following.y - p.y, -(following.x - p.x)).normalized() * orientation
		var bisector := (n1 + n2).normalized()
		var push := 0.44 / maxf(bisector.dot(n1), 0.5)
		var eave := p + bisector * push
		outer.append(Vector3(eave.x, h - 0.08, eave.y))
		var ridge := middle + u * (p - middle).dot(u) * ridge_scale
		inner.append(Vector3(ridge.x, h + rise, ridge.y))
	for i in count:
		var j := (i + 1) % count
		var edge3 := outer[j] - outer[i]
		if edge3.length() < 0.05:
			continue
		var edge_dir := edge3.normalized()
		var outward2 := Vector2(edge3.z, -edge3.x).normalized() * orientation
		var hint := Vector3(outward2.x, 1.2, outward2.y)
		var quad := [outer[i], outer[j], inner[j], inner[i]]
		var uv: Array[Vector2] = []
		for corner: Vector3 in quad:
			var offset := corner - outer[i]
			var along := offset.dot(edge_dir)
			uv.append(Vector2(along, (offset - edge_dir * along).length()))
		builder.set_color(roof_color)
		Meshes.triangle(builder, quad[0], quad[1], quad[2], hint, [uv[0], uv[1], uv[2]])
		Meshes.triangle(builder, quad[0], quad[2], quad[3], hint, [uv[0], uv[2], uv[3]])
		# Fascia di gronda e sottogronda ligneo/intonacato visibile dal basso.
		var w0 := Vector3(outline[i].x, h - 0.08, outline[i].y)
		var w1 := Vector3(outline[j].x, h - 0.08, outline[j].y)
		var f0 := outer[i] + Vector3.UP * 0.085
		var f1 := outer[j] + Vector3.UP * 0.085
		builder.set_color(roof_color.darkened(0.24))
		Meshes.triangle(builder, outer[i], outer[j], f1, Vector3(outward2.x, 0.0, outward2.y), [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
		Meshes.triangle(builder, outer[i], f1, f0, Vector3(outward2.x, 0.0, outward2.y), [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
		builder.set_color(roof_color.darkened(0.36))
		Meshes.triangle(builder, w0, outer[i], outer[j], Vector3.DOWN, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
		Meshes.triangle(builder, w0, outer[j], w1, Vector3.DOWN, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	if posmod(id, 3) == 0 and half_length > 3.0 and id != 897476177:
		var spot := middle + u * half_length * 0.35 * (1.0 if posmod(id, 2) == 0 else -1.0) + v * half_width * 0.3
		town.chimney(Vector3(spot.x, h + rise * 0.7 - 0.3, spot.y), 1.3)
	# Antenne e parabole sul colmo, solo vicino a dove si guida (sono dettagli piccoli e numerosi).
	if half_length > 3.5 and posmod(id, 3) != 0 and id != 897476177 and posmod(id, 5) in [1, 2, 3] and town.near_route(Vector3(middle.x, 0.0, middle.y)):
		var roof_spot := middle - u * half_length * 0.3 * (1.0 if posmod(id, 2) == 0 else -1.0)
		var roof_base := Vector3(roof_spot.x, h + rise - 0.12, roof_spot.y)
		if posmod(id, 5) == 3:
			town.satellite_dish(roof_base)
		else:
			town.tv_antenna(roof_base, atan2(v.x, v.y) + (PI if posmod(id, 2) == 0 else 0.0))

## Impronte irregolari: falde in coppi lungo il perimetro e terrazzo piano al centro.
func terrace_roof(builder: SurfaceTool, outline: PackedVector2Array, h: float, roof_color: Color, inset: float, top_color: Color) -> bool:
	var area := signed_area(outline)
	var orientation := 1.0 if area > 0.0 else -1.0
	var count := outline.size()
	var rise := inset * 0.55
	var eaves: Array[Vector3] = []
	var inner := PackedVector2Array()
	for i in count:
		var p := outline[i]
		var previous := outline[(i - 1 + count) % count]
		var following := outline[(i + 1) % count]
		var n1 := Vector2(p.y - previous.y, -(p.x - previous.x)).normalized() * orientation
		var n2 := Vector2(following.y - p.y, -(following.x - p.x)).normalized() * orientation
		var bisector := n1 + n2
		if bisector.length() < 0.05:
			return false
		bisector = bisector.normalized()
		var cosine := bisector.dot(n1)
		if cosine < 0.25:
			return false
		var eave := p + bisector * 0.44 / maxf(cosine, 0.5)
		eaves.append(Vector3(eave.x, h - 0.08, eave.y))
		var core := p - bisector * inset / cosine
		if not Geometry2D.is_point_in_polygon(core, outline):
			return false
		inner.append(core)
	var inner_area := signed_area(inner)
	if inner_area * area <= 0.0 or absf(inner_area) < absf(area) * 0.12:
		return false
	for i in count:
		for j in range(i + 2, count):
			if i == 0 and j == count - 1:
				continue
			if Geometry2D.segment_intersects_segment(inner[i], inner[(i + 1) % count], inner[j], inner[(j + 1) % count]) != null:
				return false
	var indices := Geometry2D.triangulate_polygon(inner)
	if indices.is_empty():
		return false
	for i in count:
		var j := (i + 1) % count
		var a := eaves[i]
		var b := eaves[j]
		var c := Vector3(inner[j].x, h + rise, inner[j].y)
		var d := Vector3(inner[i].x, h + rise, inner[i].y)
		var edge_dir := (b - a).normalized()
		var outward2 := Vector2(b.z - a.z, -(b.x - a.x)).normalized() * orientation
		var hint := Vector3(outward2.x, 1.2, outward2.y)
		var uv: Array[Vector2] = []
		for corner: Vector3 in [a, b, c, d]:
			var offset := corner - a
			var along := offset.dot(edge_dir)
			uv.append(Vector2(along, (offset - edge_dir * along).length()))
		builder.set_color(roof_color)
		Meshes.triangle(builder, a, b, c, hint, [uv[0], uv[1], uv[2]])
		Meshes.triangle(builder, a, c, d, hint, [uv[0], uv[2], uv[3]])
		var w0 := Vector3(outline[i].x, h - 0.08, outline[i].y)
		var w1 := Vector3(outline[j].x, h - 0.08, outline[j].y)
		builder.set_color(roof_color.darkened(0.34))
		Meshes.triangle(builder, w0, a, b, Vector3.DOWN, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
		Meshes.triangle(builder, w0, b, w1, Vector3.DOWN, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	builder.set_color(top_color)
	for i in range(0, indices.size(), 3):
		var points: Array[Vector3] = []
		for k in 3:
			var p := inner[indices[i + k]]
			points.append(Vector3(p.x, h + rise, p.y))
		Meshes.triangle(builder, points[0], points[1], points[2], Vector3.UP, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	return true

func decorate(bounds: AABB) -> void:
	# I punti OSM mantengono la posizione reale; gli arredi nuovi sono illustrativi.
	for feature: Dictionary in data.get("features", []):
		if story_id == "school" and feature.kind == "traffic_signals":
			continue
		var pos := point(feature.point)
		if not bounds.has_point(pos):
			continue
		if feature.kind == "tree":
			if town.clear_position(pos, 0.45):
				town.tree(pos, int(feature.id))
		elif feature.kind == "crossing" or feature.kind == "traffic_signals":
			var nearest: Array = []
			var distance := INF
			var xy := Vector2(pos.x, pos.z)
			for road: Array in town.road_segments:
				var d := Geometry2D.get_closest_point_to_segment(xy, road[0], road[1]).distance_to(xy)
				if d < distance:
					distance = d
					nearest = road
			if nearest.is_empty() or distance > 8:
				continue
			var direction: Vector2 = (nearest[1] - nearest[0]).normalized()
			var yaw := atan2(direction.x, direction.y)
			var side := Vector3(direction.y, 0, -direction.x)
			if feature.kind == "crossing":
				var stripes := maxi(2, floori(float(nearest[2]) * 2 / 0.8))
				for i in stripes:
					town.box(pos + side * ((i - float(stripes - 1) / 2) * 0.8) + Vector3.UP * (PAINT_Y - 0.004), Vector3(0.45, 0.02, 3), Color("f6f1e2"), yaw, "roadpaint")
				town.stats.crossings += 1
			else:
				var pole := pos + side * (float(nearest[2]) + 0.8)
				if not town.clear_position(pole, 0.15):
					for attempt in 8:
						var angle := float(attempt) * TAU / 8
						var candidate := pos + Vector3(cos(angle), 0, sin(angle)) * 8
						if town.clear_position(candidate, 0.15):
							pole = candidate
							break
				if town.clear_position(pole, 0.15):
					town.cylinder(pole + Vector3.UP * 1.8, 0.12, 3.6, Color("38524f"), "metal")
					town.box(pole + Vector3.UP * 3.3, Vector3(0.55, 1.35, 0.4), Color("2f4342"), yaw)
					for i in 3:
						town.sphere(pole + Vector3.UP * (3.7-i*0.4), Vector3.ONE*0.27, Color("f2b84b") if i == 1 else Color("4a5752"), "glow" if i == 1 else "plain")
					town.stats.signals += 1
	# Arredi lungo la rotta, con distanza minima da tutte le strade e impronte.
	var occupied: Array[Vector3] = []
	var route: Array = data.route
	var serial := 0
	for i in range(route.size() - 1):
		var a := point(data.nodes[route[i]])
		var b := point(data.nodes[route[i + 1]])
		var tangent := (b - a).normalized()
		var side := Vector3(tangent.z, 0, -tangent.x)
		var steps := maxi(1, floori(a.distance_to(b) / 36))
		for step in steps:
			serial += 1
			for sign_side in [-1, 1]:
				var pos: Vector3 = a.lerp(b, (float(step) + 0.5) / steps) + side * sign_side * 6.5
				var crowded := false
				for placed in occupied:
					crowded = crowded or placed.distance_to(pos) < 8.0
				if crowded or not town.clear_position(pos, 1.1):
					continue
				occupied.append(pos)
				var yaw := atan2(-tangent.z, tangent.x)
				match serial % 5:
					0:
						town.tree(pos, serial)
					1:
						town.lamp(pos, yaw - sign_side * PI / 2.0)
					2:
						town.bench(pos, yaw)
						if town.clear_position(pos + tangent * 2.5, 1.0):
							town.planter(pos + tangent * 2.5)
					3:
						town.planter(pos)
						if town.clear_position(pos + tangent * 1.8, 0.4):
							town.cylinder(pos + tangent * 1.8 + Vector3.UP * 0.45, 0.55, 0.9, Color("4f7a6c"))
							town.cylinder(pos + tangent * 1.8 + Vector3.UP * 0.92, 0.6, 0.06, Color("3c5e53"))
					4:
						if town.clear_position(pos, 2.0):
							town.parked_car(pos, atan2(tangent.x, tangent.z))

## Arredi illustrativi anche sulle strade esterne al tragitto della missione.
## Una griglia evita doppioni agli incroci; restano fuori da carreggiate ed edifici.
func decorate_neighborhoods(bounds: AABB) -> void:
	var occupied: Dictionary = {}
	var count := 0
	for road: Dictionary in data.roads:
		if road.get("highway", "") not in ["residential", "unclassified", "tertiary", "secondary", "living_street"] or road.name in ["Via Trento", "Via Trieste", "Via Pasubio"]:
			continue
		for i in range(road.points.size() - 1):
			var a := point(road.points[i])
			var b := point(road.points[i + 1])
			var length := a.distance_to(b)
			if length < 9.0:
				continue
			var tangent := (b - a).normalized()
			var side := Vector3(tangent.z, 0, -tangent.x)
			var steps := maxi(1, floori(length / 55.0))
			for step in steps:
				var mid := a.lerp(b, (float(step) + 0.5) / steps)
				if not bounds.has_point(mid) or town.near_route(mid):
					continue
				var key := Vector2i(floori(mid.x / 34.0), floori(mid.z / 34.0))
				if occupied.has(key):
					continue
				var sign_side := 1.0 if posmod(int(road.id) + step, 2) == 0 else -1.0
				var pos := mid + side * sign_side * (float(road.width) * 0.5 + 2.0)
				if not bounds.has_point(pos) or not town.clear_position(pos, 0.65):
					continue
				occupied[key] = true
				var yaw := atan2(-tangent.z, tangent.x)
				match posmod(int(road.id) + step, 6):
					0, 1, 2:
						town.lamp(pos, yaw - sign_side * PI * 0.5)
					3:
						town.bench(pos, yaw)
					4:
						town.planter(pos)
					5:
						town.cylinder(pos + Vector3.UP * 0.45, 0.5, 0.9, Color("64776a"))
						town.cylinder(pos + Vector3.UP * 0.92, 0.55, 0.06, Color("475c50"))
				count += 1
	town.stats["neighborhood_furniture"] = count

func add_route_lamps(bounds: AABB) -> void:
	var to_next := 14.0
	for i in range(town.detail_route.size() - 1):
		var a: Vector2 = town.detail_route[i]
		var b: Vector2 = town.detail_route[i + 1]
		var length := a.distance_to(b)
		while to_next < length:
			place_route_lamp(a.lerp(b, to_next / length), bounds)
			to_next += 31.0
		to_next -= length

func place_route_lamp(point: Vector2, bounds: AABB) -> void:
	var nearest := 1.5
	var center := Vector2.ZERO
	var road: Array = []
	for segment: Array in town.nearby_roads(point, 0.0):
		var projected := Geometry2D.get_closest_point_to_segment(point, segment[0], segment[1])
		var distance := point.distance_to(projected)
		if distance < nearest:
			nearest = distance
			center = projected
			road = segment
	if road.is_empty() or town.street_lamps.any(func(source: Vector3) -> bool: return Vector2(source.x, source.z).distance_squared_to(center) < 22.0 * 22.0):
		return
	var tangent: Vector2 = (road[1] - road[0]).normalized()
	var side := Vector2(tangent.y, -tangent.x)
	var first_side := 1.0 if town.street_lamps.size() % 2 == 0 else -1.0
	for sign_side: float in [first_side, -first_side]:
		for offset: float in [0.85, 1.35, 2.0]:
			var xy := center + side * sign_side * (float(road[2]) + offset)
			var pole := Vector3(xy.x, 0.0, xy.y)
			if bounds.has_point(pole) and not underpass.near_walls(pole) and town.clear_position(pole, 0.32):
				var toward := -side * sign_side
				town.lamp(pole, atan2(-toward.y, toward.x))
				return

## Ciuffi d'erba, fiori e cespugli sul verde libero, con una griglia di occupazione da 2 m.
func scatter_greenery(bounds: AABB) -> void:
	var cell := 2.0
	var origin := Vector2(bounds.position.x, bounds.position.z)
	var columns := int(bounds.size.x / cell) + 1
	var rows := int(bounds.size.z / cell) + 1
	var blocked := PackedByteArray()
	blocked.resize(columns * rows)
	for segment: Array in town.road_segments:
		var a: Vector2 = segment[0]
		var b: Vector2 = segment[1]
		var reach: float = segment[2] + 2.2
		var low := (Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE * reach - origin) / cell
		var high := (Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2.ONE * reach - origin) / cell
		for x in range(maxi(0, floori(low.x)), mini(columns, ceili(high.x) + 1)):
			for y in range(maxi(0, floori(low.y)), mini(rows, ceili(high.y) + 1)):
				var center := origin + Vector2(x + 0.5, y + 0.5) * cell
				if Geometry2D.get_closest_point_to_segment(center, a, b).distance_to(center) < reach:
					blocked[y * columns + x] = 1
	# Il margine copre anche i ciuffi estratti ai bordi della cella.
	for outline: PackedVector2Array in town.footprints + town.reserved_frontages + urban_ground:
		for grown: PackedVector2Array in Geometry2D.offset_polygon(outline, 1.6):
			var low := Vector2(INF, INF)
			var high := Vector2(-INF, -INF)
			for p in grown:
				low = low.min(p)
				high = high.max(p)
			for x in range(maxi(0, floori((low.x - origin.x) / cell)), mini(columns, ceili((high.x - origin.x) / cell) + 1)):
				for y in range(maxi(0, floori((low.y - origin.y) / cell)), mini(rows, ceili((high.y - origin.y) / cell) + 1)):
					if Geometry2D.is_point_in_polygon(origin + Vector2(x + 0.5, y + 0.5) * cell, grown):
						blocked[y * columns + x] = 1
	var park_center := Vector2.INF
	var park_radius := 0.0
	if park_id != "":
		var center := geo(park_data.lat, park_data.lon)
		park_center = Vector2(center.x, center.z)
		park_radius = maxf(float(park_data.size[0]), float(park_data.size[1])) * 0.75 + 3.0
	var random := RandomNumberGenerator.new()
	random.seed = 1017
	var attempts := clampi(int(bounds.size.x * bounds.size.z / 55.0), 500, 9000)
	for attempt in attempts:
		var p := origin + Vector2(random.randf() * bounds.size.x, random.randf() * bounds.size.z)
		var x := clampi(int((p.x - origin.x) / cell), 0, columns - 1)
		var y := clampi(int((p.y - origin.y) / cell), 0, rows - 1)
		if blocked[y * columns + x] == 1 or p.distance_to(park_center) < park_radius:
			continue
		var pos := Vector3(p.x, -0.1, p.y)
		if attempt % 23 == 0:
			town.bush(pos, attempt, random.randf_range(0.8, 1.4))
		else:
			town.grass_tuft(pos, attempt)
	# Seconda passata, più fitta, solo dove si guida: lungo le strade di dettaglio e il tragitto della missione.
	var dense: Array = []
	for street: Array in town.detail_streets:
		dense.append([street[0], street[1]])
	for i in range(town.detail_route.size() - 1):
		dense.append([town.detail_route[i], town.detail_route[i + 1]])
	var extra := 0
	for segment: Array in dense:
		var a: Vector2 = segment[0]
		var b: Vector2 = segment[1]
		var direction := (b - a).normalized()
		var side := Vector2(-direction.y, direction.x)
		for k in clampi(int(a.distance_to(b) * DENSE_GREENERY_PER_METER), 3, 160):
			if extra >= DENSE_GREENERY_LIMIT:
				break
			var p := a.lerp(b, random.randf()) + side * random.randf_range(-42.0, 42.0)
			if not bounds.has_point(Vector3(p.x, 0.0, p.y)):
				continue
			var x := clampi(int((p.x - origin.x) / cell), 0, columns - 1)
			var y := clampi(int((p.y - origin.y) / cell), 0, rows - 1)
			if blocked[y * columns + x] == 1 or p.distance_to(park_center) < park_radius:
				continue
			extra += 1
			var serial := 100000 + extra
			var pos := Vector3(p.x, -0.1, p.y)
			if serial % 31 == 0:
				town.bush(pos, serial, random.randf_range(0.8, 1.3))
			else:
				town.grass_tuft(pos, serial)

## Frecce dorate a terra lungo il percorso, al posto dei vecchi dischi.
func route_markers(route: Array) -> void:
	for i in range(route.size() - 1):
		var a := point(data.nodes[route[i]], PAINT_Y + 0.02)
		var b := point(data.nodes[route[i + 1]], PAINT_Y + 0.02)
		var direction := (b - a).normalized()
		var yaw := atan2(-direction.x, -direction.z)
		var count := maxi(1, ceili(a.distance_to(b) / 8.0))
		for step in count:
			var tip := a.lerp(b, float(step) / count)
			# In discesa verso il sottopasso le frecce seguono l'asfalto (un po' più alte: restano piatte sulla rampa).
			var depth: float = underpass.depth_at(tip)
			if depth > 0.0:
				tip.y -= depth - 0.05
			for side in [-1.0, 1.0]:
				var arm_yaw: float = yaw + side * 0.65
				town.batch.add("box", tip + Basis(Vector3.UP, arm_yaw) * Vector3(0, 0, 0.36), Vector3(0.18, 0.03, 0.8), Color("ffc94d"), arm_yaw, "marker")
	var markers := Node3D.new()
	markers.name = "FrecceRotta"
	add_child(markers)
	town.batch.flush(markers)

func arrival_marker() -> void:
	var root := Node3D.new()
	root.name = "Arrivo"
	root.position = checkpoints[-1]
	add_child(root)
	var pad := G.cylinder(root, Vector3.UP * (PAINT_Y + 0.01), 4.0, 0.02, Color("69bdab"))
	pad.material_override = Materials.glass(Color(0.42, 0.85, 0.75, 0.35))
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 3.75
	torus.outer_radius = 4.05
	torus.rings = 48
	torus.ring_segments = 6
	ring.mesh = torus
	ring.scale = Vector3(1, 0.25, 1)
	ring.position.y = 0.0
	ring.material_override = Materials.glow(Color("6ff0d4"), 2.2)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)
	var beam := MeshInstance3D.new()
	var column := CylinderMesh.new()
	column.top_radius = 3.6
	column.bottom_radius = 3.9
	column.height = 1.0
	column.radial_segments = 32
	column.cap_top = false
	column.cap_bottom = false
	beam.mesh = column
	beam.scale = Vector3(1, 36, 1)
	beam.position.y = 18.0
	beam.material_override = Materials.beacon()
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(beam)
	var arrival := G.label(root, "TRAGUARDO" if race_id != "" else "ARRIVO ESPLORAZIONE", Vector3.UP * 5.0, 36)
	arrival.name = "Etichetta"
	arrival.billboard = BaseMaterial3D.BILLBOARD_ENABLED

## La tappa attiva e' sulla strada; le soste non indicano esercizi reali.
func build_wash_marker() -> void:
	wash_marker = Node3D.new()
	wash_marker.name = "ProssimaTappa"
	add_child(wash_marker)
	DestinationBeacon.add_to(wash_marker)
	var label := G.label(wash_marker, "FERMATI QUI", Vector3(0, 5.5, 0), 27)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	set_wash_stage(0)

func set_wash_stage(stage: int) -> void:
	if is_instance_valid(wash_marker):
		wash_marker.position = wash_points[clampi(stage, 0, wash_points.size() - 1)]
		# La tappa finale usa già il fascio dell'arrivo, nella stessa posizione.
		wash_marker.visible = stage < wash_points.size() - 1
	if has_node("Arrivo"):
		$Arrivo.visible = stage >= wash_points.size() - 1
