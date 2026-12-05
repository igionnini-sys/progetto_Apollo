extends RefCounted
## Facciate procedurali sobrie su impronte reali; dettagli non rilevati dichiarati stimati.
const G = preload("res://scripts/utilities/geometry.gd")
const Materials = preload("res://scripts/utilities/materials.gd")
const Batch = preload("res://scripts/environment/town_batch.gd")
const CHURCH_NEIGHBOR := 897476179
var batch = Batch.new()
var reference: RefCounted
var square: RefCounted
var school_model: RefCounted = preload("res://scripts/environment/school_building.gd").new()
var road_segments: Array = []
var road_index: Dictionary = {}
var paved_frontages: Array[PackedVector2Array] = []
var street_lamps: Array[Vector3] = []
var detail_route: Array[Vector2] = []
var detail_streets: Array = []
var footprints: Array[PackedVector2Array] = []
var reserved_frontages: Array[PackedVector2Array] = []
var parked_colliders: Array = []
var entrances: Array[Transform3D] = []
var stats: Dictionary = {"buildings": 0, "windows": 0, "trees": 0, "lamps": 0, "benches": 0, "crossings": 0, "signals": 0, "landmarks": 0, "cars": 0, "street_signs": 0, "shopfronts": 0, "portals": 0, "detailed_facades": 0, "paved_frontages": 0, "basic_facades": 0}
## Toni meno saturi: intonaco crema, grigio, sabbia, ocra e mattone.
var palette: Array[Color] = [Color("d2c9b8"), Color("c4beb0"), Color("ded5bd"), Color("c5ad8b"), Color("c5b4a4"), Color("d0bd95"), Color("b9aaa0"), Color("ddbea4"), Color("b9c0a9"), Color("d6c39b"), Color("c8afa8"), Color("ccc7b7")]
var shutter_palette: Array[Color] = [Color("4d5c4e"), Color("655b4d"), Color("646c6b"), Color("62644f"), Color("46554e")]
var car_palette: Array[Color] = [Color("8b3933"), Color("b6b5af"), Color("42566b"), Color("626b63"), Color("deddd6"), Color("4c4b4c"), Color("333b40"), Color("a2a4a4")]
var leaf_palette: Array[Color] = [Color("7fb35a"), Color("6aa250"), Color("90c464"), Color("5f9a4f"), Color("9cc66a")]
var autumn_palette: Array[Color] = [Color("e8a53e"), Color("dd8238"), Color("ebc65a")]

func box(pos: Vector3, size: Vector3, color: Color, yaw: float = 0.0, look: String = "plain") -> void:
	batch.add("box", pos, size, color, yaw, look)

func cylinder(pos: Vector3, diameter: float, height: float, color: Color, look: String = "plain") -> void:
	batch.add("cylinder", pos, Vector3(diameter, height, diameter), color, 0.0, look)

func sphere(pos: Vector3, size: Vector3, color: Color, look: String = "plain") -> void:
	batch.add("sphere", pos, size, color, 0.0, look)

func local(pos: Vector3, yaw: float, offset: Vector3) -> Vector3:
	return pos + Basis(Vector3.UP, yaw) * offset

func height(building: Dictionary) -> float:
	if square != null and square.height(int(building.id)) > 0.0:
		return square.height(int(building.id))
	if reference != null:
		var profile: Dictionary = reference.building_profile(building)
		if profile.has("height"):
			return float(profile.height)
	if int(building.id) == 417795500:
		return 10.0
	if int(building.id) == 897476177:
		return 9.0
	if int(building.id) == 215468999:
		return 4.0
	if building.get("kind", "") in ["garage", "garages", "shed"]:
		return 2.7
	if building.get("kind", "") in ["industrial", "warehouse"]:
		return 5.5
	var levels := str(building.get("levels", "")).to_int()
	if levels > 0:
		return clampf(float(levels) * 3.0, 3, 24)
	# Quote indicative differenziate quando OSM non specifica il numero di piani.
	return [5.4, 6.2, 6.8, 8.4][posmod(int(building.id), 4)]

func wall_color(building: Dictionary) -> Color:
	if int(building.id) == 215468969:
		return Color("dfded3")
	if int(building.id) in [215469008, 215469040]:
		return Color("b1876b")
	if reference != null:
		var profile: Dictionary = reference.building_profile(building)
		if not profile.is_empty():
			return Color(profile.color)
	var id := int(building.id)
	if id == CHURCH_NEIGHBOR:
		return Color("c8ae92")
	if id == 215468999:
		return Color("b4543b")
	if building.get("kind", "") in ["garage", "garages", "shed"]:
		return Color("cdbfa6")
	if building.get("kind", "") in ["industrial", "warehouse"]:
		return Color("b1b0a7")
	var base: Color = palette[id % palette.size()]
	return base.lightened(float(posmod(id * 7, 5)) * 0.012)

func register_roads(roads: Array) -> void:
	for road: Dictionary in roads:
		for i in range(road.points.size() - 1):
			var a: Array = road.points[i]
			var b: Array = road.points[i + 1]
			road_segments.append([Vector2(a[0], a[1]), Vector2(b[0], b[1]), float(road.width) * 0.5])
			if road.name == "Via Trento":
				detail_streets.append([Vector2(a[0], a[1]), Vector2(b[0], b[1])])
	# Celle da 32 m: copertura di 18 m per le facciate e raggio fino a 4 m per gli arredi.
	for segment: Array in road_segments:
		var reach := maxf(18.0, float(segment[2]) + 4.0)
		var low: Vector2 = segment[0].min(segment[1]) - Vector2.ONE * reach
		var high: Vector2 = segment[0].max(segment[1]) + Vector2.ONE * reach
		for x in range(floori(low.x / 32.0), floori(high.x / 32.0) + 1):
			for y in range(floori(low.y / 32.0), floori(high.y / 32.0) + 1):
				var key := Vector2i(x, y)
				if not road_index.has(key):
					road_index[key] = []
				road_index[key].append(segment)

func nearby_roads(pos: Vector2, radius: float) -> Array:
	if road_index.is_empty() or radius > 4.0:
		return road_segments
	return road_index.get(Vector2i(floori(pos.x / 32.0), floori(pos.y / 32.0)), [])

func clear_position(pos: Vector3, radius: float) -> bool:
	var xy := Vector2(pos.x, pos.z)
	for frontage: PackedVector2Array in reserved_frontages:
		if Geometry2D.is_point_in_polygon(xy, frontage):
			return false
	for segment: Array in nearby_roads(xy, radius):
		if Geometry2D.get_closest_point_to_segment(xy, segment[0], segment[1]).distance_to(xy) < segment[2] + radius:
			return false
	for outline: PackedVector2Array in footprints:
		if Geometry2D.is_point_in_polygon(xy, outline):
			return false
		for i in outline.size():
			if Geometry2D.get_closest_point_to_segment(xy, outline[i], outline[(i + 1) % outline.size()]).distance_to(xy) < radius:
				return false
	return true

## Arredi delle facciate rivolte verso una strada, senza cambiare le impronte OSM.
func faces_street(pos: Vector3, normal: Vector3) -> bool:
	var xy := Vector2(pos.x, pos.z)
	var nearest := INF
	var direction := Vector2.ZERO
	for segment: Array in nearby_roads(xy, 0.0):
		var offset := Geometry2D.get_closest_point_to_segment(xy, segment[0], segment[1]) - xy
		if offset.length_squared() < nearest:
			nearest = offset.length_squared()
			direction = offset
	return nearest < 18.0 * 18.0 and direction.dot(Vector2(normal.x, normal.z)) > 0.0

func near_route(pos: Vector3) -> bool:
	var xy := Vector2(pos.x, pos.z)
	for segment: Array in detail_streets:
		if Geometry2D.get_closest_point_to_segment(xy, segment[0], segment[1]).distance_squared_to(xy) < 55.0 * 55.0:
			return true
	for i in range(detail_route.size() - 1):
		if Geometry2D.get_closest_point_to_segment(xy, detail_route[i], detail_route[i + 1]).distance_squared_to(xy) < 55.0 * 55.0:
			return true
	return false

func paved_frontage(a: Vector2, b: Vector2, normal: Vector3) -> void:
	for depth: float in [2.0, 1.25, 0.75]:
		var clear := true
		for fraction in [0.05, 0.5, 0.95]:
			var p := a.lerp(b, fraction)
			clear = clear and clear_position(Vector3(p.x, 0, p.y) + normal * depth, 0.12)
		if clear:
			var edge := Vector2(normal.x, normal.z) * depth
			paved_frontages.append(PackedVector2Array([a, b, b + edge, a + edge]))
			stats.paved_frontages += 1
			return

func portal(pos: Vector3, tangent: Vector3, normal: Vector3, yaw: float, seed_value: int) -> void:
	entrances.append(Transform3D(Basis(Vector3.UP, yaw), pos + Vector3.UP * 1.3 + normal * 0.2))
	var wood: Color = [Color("62432f"), Color("6c4031"), Color("3c6556")][posmod(seed_value, 3)]
	var stone := Color("d6b79c")
	box(pos + Vector3.UP * 1.28 + normal * 0.075, Vector3(1.65, 2.56, 0.08), wood.darkened(0.24), yaw)
	for side in [-1.0, 1.0]:
		box(pos + tangent * side * 0.9 + Vector3.UP * 1.33 + normal * 0.12, Vector3(0.16, 2.66, 0.17), stone, yaw, "stone")
		box(pos + tangent * side * 0.9 + Vector3.UP * 0.24 + normal * 0.14, Vector3(0.22, 0.48, 0.20), stone.darkened(0.08), yaw, "stone")
	box(pos + Vector3.UP * 2.68 + normal * 0.14, Vector3(2.02, 0.16, 0.20), stone, yaw, "stone")
	box(pos + Vector3.UP * 2.81 + normal * 0.17, Vector3(2.14, 0.09, 0.26), stone.lightened(0.08), yaw)
	box(pos + Vector3.UP * 2.74 + normal * 0.18, Vector3(0.22, 0.24, 0.24), stone.lightened(0.1), yaw)
	# Sopraluce vetrato sopra i battenti e montante centrale.
	box(pos + Vector3.UP * 2.34 + normal * 0.11, Vector3(1.48, 0.34, 0.06), Color("4f7282"), yaw, "window")
	box(pos + Vector3.UP * 2.13 + normal * 0.13, Vector3(1.56, 0.07, 0.10), wood.darkened(0.28), yaw)
	box(pos + Vector3.UP * 1.05 + normal * 0.14, Vector3(0.04, 2.1, 0.06), wood.darkened(0.45), yaw)
	for side in [-1.0, 1.0]:
		for y in [0.46, 1.16, 1.78]:
			var p: Vector3 = pos + tangent * side * 0.31 + Vector3.UP * y + normal * 0.13
			box(p, Vector3(0.49, 0.50, 0.065), wood.lightened(0.08), yaw)
			box(p + normal * 0.04, Vector3(0.37, 0.38, 0.025), wood, yaw)
		sphere(pos + tangent * side * 0.1 + Vector3.UP * 1.05 + normal * 0.23, Vector3(0.065, 0.065, 0.065), Color("b89957"), "metal")
	# Lanterna a muro accanto al portone e soglia in pietra a due alzate.
	var lantern := pos + tangent * 1.18 + Vector3.UP * 2.22 + normal * 0.24
	box(lantern - normal * 0.08, Vector3(0.06, 0.18, 0.18), Color("363b3a"), yaw, "metal")
	sphere(lantern + Vector3.UP * 0.08, Vector3(0.18, 0.24, 0.18), Color("ffe6a3"), "glow")
	box(pos + Vector3.UP * 0.04 + normal * 0.28, Vector3(2.04, 0.12, 0.58), Color("b8b3a4"), yaw, "stone")
	box(pos + Vector3.UP * 0.11 + normal * 0.18, Vector3(1.86, 0.08, 0.36), Color("c8c3b4"), yaw)
	stats.portals += 1

func window_stonework(pos: Vector3, tangent: Vector3, normal: Vector3, yaw: float, frame: Color, variant: int) -> void:
	for side in [-1.0, 1.0]:
		box(pos + tangent * side * 0.56 + normal * 0.12, Vector3(0.13, 1.61, 0.22), frame, yaw)
	box(pos + Vector3.UP * 0.83 + normal * 0.14, Vector3(1.36, 0.14, 0.27), frame, yaw)
	if variant % 2 == 0:
		box(pos + Vector3.UP * 0.96 + normal * 0.12, Vector3(0.23, 0.22, 0.27), frame.lightened(0.08), yaw)
	else:
		for side in [-1.0, 1.0]:
			box(pos + tangent * side * 0.62 + Vector3.UP * 0.66 + normal * 0.14, Vector3(0.28, 0.22, 0.26), frame, yaw)

func shopfront(pos: Vector3, tangent: Vector3, normal: Vector3, yaw: float, seed_value: int) -> void:
	var paint: Color = [Color("376745"), Color("2c6251"), Color("3c7073"), Color("927345"), Color("804f41")][posmod(seed_value * 7 + 11, 5)]
	# Vetrina incorniciata, porta, pannelli in legno e piccola tenda a righe.
	box(pos + Vector3.UP * 1.3 + normal * 0.12, Vector3(2.6, 2.6, 0.18), paint.darkened(0.25), yaw)
	box(pos - tangent * 0.36 + Vector3.UP * 1.45 + normal * 0.23, Vector3(1.45, 1.65, 0.07), Color("628b99"), yaw, "window")
	box(pos + tangent * 0.89 + Vector3.UP * 1.22 + normal * 0.24, Vector3(0.68, 2.3, 0.08), paint, yaw)
	box(pos + tangent * 0.89 + Vector3.UP * 1.6 + normal * 0.3, Vector3(0.47, 1.27, 0.04), Color("638e98"), yaw, "window")
	for x in [-1.23, 0.46, 1.23]:
		box(pos + tangent * x + Vector3.UP * 1.35 + normal * 0.3, Vector3(0.1, 2.7, 0.16), paint, yaw)
	box(pos + Vector3.UP * 0.36 + normal * 0.29, Vector3(2.5, 0.64, 0.12), paint, yaw)
	for x in [-0.78, -0.1, 0.88]:
		box(pos + tangent * x + Vector3.UP * 0.36 + normal * 0.37, Vector3(0.5, 0.42, 0.06), paint.lightened(0.1), yaw)
	box(pos + Vector3.UP * 2.48 + normal * 0.3, Vector3(2.85, 0.3, 0.26), paint, yaw)
	box(pos + Vector3.UP * 2.7 + normal * 0.36, Vector3(3.0, 0.11, 0.4), paint.lightened(0.18), yaw)
	box(pos + Vector3.UP * 2.82 + normal * 0.28, Vector3(3.05, 0.075, 0.35), paint, yaw)
	for side in [-1.0, 1.0]:
		box(pos + tangent * side * 1.22 + Vector3.UP * 2.32 + normal * 0.36, Vector3(0.23, 0.16, 0.23), paint.lightened(0.12), yaw)
	for i in 7:
		var stripe: Color = Color("eee0bf") if i % 2 == 0 else paint.lightened(0.14)
		var p := pos + tangent * (i - 3) * 0.4 + Vector3.UP * 2.64 + normal * 0.66
		var basis := Basis(Vector3.UP, yaw)
		var slope := 0.18 if basis.z.dot(normal) > 0.0 else -0.18
		basis = basis * Basis(Vector3.RIGHT, slope)
		batch.add_transform("box", Transform3D(basis.scaled_local(Vector3(0.4, 0.06, 0.75)), p), stripe)
		box(p + normal * 0.36 - Vector3.UP * 0.13, Vector3(0.4, 0.16, 0.04), stripe, yaw)
	var sign_pos := pos + tangent * 1.46 + Vector3.UP * 2.2 + normal * 0.86
	box(sign_pos + Vector3.UP * 0.37 - normal * 0.3, Vector3(0.06, 0.07, 0.85), paint.darkened(0.25), yaw, "metal")
	batch.add("sphere", sign_pos, Vector3(0.12, 0.58, 0.58), Color("bfa36b"), yaw, "metal")
	for side in [-1.0, 1.0]:
		batch.add("sphere", sign_pos + tangent * side * 0.055, Vector3(0.035, 0.48, 0.48), paint, yaw)
	box(pos + tangent * 0.65 + Vector3.UP * 1.15 + normal * 0.37, Vector3(0.06, 0.2, 0.06), Color("c5ba94"), yaw, "metal")
	stats.shopfronts += 1

## Aperture leggere anche lontano dalla missione, raggruppate negli stessi MultiMesh.
## Sono dettagli illustrativi, non un rilievo delle facciate reali.
## Quote delle aperture, lasciando spazio a cornici e gronda e una distanza minima tra le file.
static func facade_rows(h: float, count: int, first: float, pitch: float, headroom: float) -> PackedFloat32Array:
	var rows := PackedFloat32Array()
	var top := h - headroom
	if top < 1.0:
		return rows
	var base := minf(first, top)
	var levels := mini(count, 1 + floori((top - base) / (pitch * 0.86)))
	var gap := minf(pitch, (top - base) / maxi(1, levels - 1))
	for floor_index in levels:
		rows.append(base + floor_index * gap)
	return rows

func basic_facade(outline: PackedVector2Array, building: Dictionary, h: float) -> void:
	batch.spatial_detail_active = true
	var id := int(building.id)
	var kind := str(building.get("kind", ""))
	var shed := kind in ["garage", "garages", "shed"]
	var rows := facade_rows(h, clampi(floori(h / 3.0), 1, 6), 1.55, 2.8, 1.04)
	var orientation := -1.0 if Geometry2D.is_polygon_clockwise(outline) else 1.0
	var frame: Color = [Color("e3dac9"), Color("c4b8a5"), Color("d4cbb9")][posmod(id, 3)]
	var shutter: Color = shutter_palette[posmod(id * 3, shutter_palette.size())]
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var length := a.distance_to(b)
		if length < 2.4:
			continue
		var tangent := Vector3(b.x - a.x, 0, b.y - a.y).normalized()
		var normal := Vector3(tangent.z, 0, -tangent.x) * orientation
		var middle := Vector3((a.x + b.x) * 0.5, 0, (a.y + b.y) * 0.5)
		var yaw := atan2(-tangent.z, tangent.x)
		var street_side := faces_street(middle, normal)
		if shed:
			if street_side and length > 3.2 and h >= 2.5:
				box(middle + Vector3.UP * 1.15 + normal * 0.08, Vector3(2.2, 2.1, 0.12), Color("99958a"), yaw, "roller")
			continue
		# Davanti e dietro hanno finestre; sui lati stretti una singola apertura.
		var columns := clampi(floori(length / (3.0 + float(posmod(id, 3)) * 0.35)), 1, 10)
		box(middle + Vector3.UP * 0.22 + normal * 0.05, Vector3(length, 0.44, 0.11), frame.darkened(0.18), yaw)
		box(middle + Vector3.UP * (h - 0.13) + normal * 0.09, Vector3(length, 0.18, 0.19), frame, yaw)
		for floor_index in rows.size():
			for col in columns:
				var pos := Vector3(a.x, rows[floor_index], a.y) + tangent * (length * (col + 0.5) / columns) + normal * 0.07
				if floor_index == 0 and col == 0 and street_side and h >= 2.5:
					box(pos - Vector3.UP * 0.35, Vector3(1.05, 2.2, 0.12), Color("735440"), yaw, "shutter")
					continue
				var window_width := 0.85 + float(posmod(id, 3)) * 0.1
				box(pos, Vector3(window_width + 0.18, 1.45, 0.12), frame, yaw)
				box(pos + normal * 0.07, Vector3(window_width, 1.22, 0.08), Color("608092"), yaw, "window")
				if posmod(id + col, 3) != 0:
					for side in [-1.0, 1.0]:
						box(pos + tangent * side * (window_width * 0.5 + 0.18) + normal * 0.04, Vector3(0.3, 1.4, 0.09), shutter, yaw, "shutter")
				if street_side and floor_index > 0 and col == columns / 2 and posmod(id, 4) == 0:
					var balcony := pos - Vector3.UP * 0.82 + normal * 0.36
					box(balcony, Vector3(1.6, 0.12, 0.76), frame, yaw)
					box(balcony + Vector3.UP * 0.85 + normal * 0.32, Vector3(1.6, 0.06, 0.06), Color("505b55"), yaw, "metal")
					for bar in 5:
						box(balcony + tangent * (bar - 2) * 0.35 + Vector3.UP * 0.44 + normal * 0.32, Vector3(0.04, 0.8, 0.04), Color("505b55"), yaw, "metal")
				stats.windows += 1
	stats.basic_facades += 1
	batch.spatial_detail_active = false

func facade(outline: PackedVector2Array, building: Dictionary, h: float) -> void:
	stats.buildings += 1
	if square != null and square.facade(self, outline, building, h):
		return
	var id := int(building.id)
	var church_neighbor := id == CHURCH_NEIGHBOR
	var center := Vector2.ZERO
	for p in outline:
		center += p
	center /= outline.size()
	var landmark := id in [417795500, 897476177]
	var school := id == 215468999
	# Fuori dal corridoio di guida restano volumi e coperture reali; evitare migliaia
	# di dettagli lontani allargando la mappa fino al fondo di Via Trento.
	var detailed_area := near_route(Vector3(center.x, 0, center.y))
	if not detailed_area and not landmark and not school and not church_neighbor:
		basic_facade(outline, building, h)
		return
	if school:
		school_model.facade(self, outline, h)
		return
	if reference != null and not landmark and not school and not church_neighbor:
		var profile: Dictionary = reference.profile(building, center)
		if not profile.is_empty():
			reference.facade(self, outline, h, profile)
			return
	var shed: bool = building.get("kind", "") in ["garage", "garages", "shed"]
	var shutter: Color = Color("5f8a72") if landmark else shutter_palette[posmod(id * 3, shutter_palette.size())]
	var frame := Color("ded9cd")
	var trim_color := wall_color(building).lerp(Color("f2e2cc"), 0.58)
	if church_neighbor:
		shutter = Color("516851")
		frame = Color("e2cfb2")
	var winding := -1.0 if Geometry2D.is_polygon_clockwise(outline) else 1.0
	var rows := facade_rows(h, maxi(1, floori(h / 3.0)), 1.65, 2.8, 1.43)
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var length := a.distance_to(b)
		if length < 2.4:
			continue
		var tangent := Vector3(b.x - a.x, 0, b.y - a.y).normalized()
		var normal := Vector3(tangent.z, 0, -tangent.x) * winding
		var middle := Vector3((a.x + b.x) / 2, 0, (a.y + b.y) / 2)
		var yaw := atan2(-tangent.z, tangent.x)
		var street_side := faces_street(middle, normal)
		var detailed := church_neighbor or (not landmark and not school and not shed and street_side and near_route(middle))
		var shutters := church_neighbor or landmark or id % 3 != 1
		if detailed:
			stats.detailed_facades += 1
			if street_side:
				paved_frontage(a, b, normal)
		# Zoccolo bugnato in pietra con toro superiore e cornicione modanato sotto la gronda.
		box(middle + Vector3.UP * 0.36 + normal * 0.055, Vector3(length, 0.72, 0.14), Color("b0a189"), yaw, "stone")
		box(middle + Vector3.UP * 0.75 + normal * 0.08, Vector3(length + 0.06, 0.08, 0.19), trim_color.darkened(0.06), yaw)
		box(middle + Vector3.UP * (h - 0.19) + normal * 0.14, Vector3(length + 0.22, 0.24, 0.34), trim_color, yaw)
		box(middle + Vector3.UP * (h - 0.38) + normal * 0.09, Vector3(length + 0.12, 0.11, 0.22), trim_color.darkened(0.05), yaw)
		if detailed:
			# Mensoline sottogronda e bugnato d'angolo (cantonali) sui fronti stradali.
			var corbels := maxi(2, floori(length / 0.95))
			for k in corbels:
				var cp := Vector3(a.x, h - 0.30, a.y) + tangent * (length * (k + 0.5) / corbels) + normal * 0.16
				box(cp, Vector3(0.11, 0.16, 0.22), trim_color.lightened(0.05), yaw)
			var quoins := floori((h - 1.1) / 0.52)
			for q in quoins:
				var qy := 0.98 + q * 0.52
				var qw := 0.42 if q % 2 == 0 else 0.26
				for end_sign in [-1.0, 1.0]:
					var corner_p: Vector3 = middle + tangent * (float(end_sign) * (length * 0.5 - qw * 0.5)) + Vector3.UP * qy + normal * 0.055
					box(corner_p, Vector3(qw, 0.40, 0.13), trim_color, yaw, "stone")
		# Fasce marcapiano, grondaia e pluviale nei gruppi MultiMesh condivisi.
		for level in range(1, rows.size()):
			box(middle + Vector3.UP * (rows[level] - 1.60) + normal * 0.075, Vector3(length + 0.06, 0.16, 0.20), trim_color, yaw)
		box(middle + Vector3.UP * (h - 0.03) + normal * 0.26, Vector3(length + 0.3, 0.12, 0.15), Color("6c7f7a"), yaw, "metal")
		if length > 5.0 and not shed:
			var pipe := Vector3(b.x, 0, b.y) - tangent * 0.3 + normal * 0.23
			cylinder(pipe + Vector3.UP * (h - 0.15) * 0.5, 0.105, h - 0.15, Color("788c85"), "metal")
			for y in [0.5, h * 0.5, h - 0.6]:
				box(pipe + Vector3.UP * y, Vector3(0.18, 0.07, 0.18), Color("586f69"), yaw, "metal")
		if shed:
			if length > 3.2 and street_side and h >= 2.5:
				box(middle + Vector3.UP * 1.15 + normal * 0.07, Vector3(2.3, 2.15, 0.11), frame, yaw)
				box(middle + Vector3.UP * 1.12 + normal * 0.11, Vector3(2.1, 2.05, 0.08), Color("9a978e"), yaw, "roller")
			continue
		if id == 417795500:
			continue
		var columns := mini(12, maxi(1, floori(length / 3.3)))
		var slot_width := length / columns
		var has_shop: bool = building.get("commercial", false) and length > 7.0 and street_side and h >= 3.2
		for floor_index in rows.size():
			for col in columns:
				var pos := Vector3(a.x, rows[floor_index], a.y) + tangent * (slot_width * (col + 0.5)) + normal * 0.09
				var serial := posmod(id + floor_index * 17 + col * 31, 13)
				if floor_index == 0 and has_shop and col == columns / 2:
					shopfront(Vector3(pos.x, 0, pos.z), tangent, normal, yaw, id)
					continue
				# Porta al piano terra al posto di qualche finestra.
				if floor_index == 0 and detailed and col == 0 and slot_width >= 2.95 and h >= 3.10 and (not church_neighbor or length > 10.0):
					portal(Vector3(pos.x, 0, pos.z), tangent, normal, yaw, id)
					continue
				if floor_index == 0 and not school and serial == 0 and h >= 2.85:
					box(pos - Vector3.UP * 0.45 + normal * 0.02, Vector3(1.45, 2.5, 0.12), frame, yaw)
					box(pos - Vector3.UP * 0.5 + normal * 0.08, Vector3(1.15, 2.3, 0.1), Color("6e4b33"), yaw, "shutter")
					box(pos - Vector3.UP * 1.6 + normal * 0.3, Vector3(1.6, 0.14, 0.5), Color("b9ad98"), yaw, "stone")
					continue
				var has_balcony := not school and floor_index >= 1 and col % 3 == id % 3
				if church_neighbor:
					has_balcony = floor_index == 1 and columns >= 3 and col == columns / 2
				var win_h := 1.95 if has_balcony else 1.55
				var win_pos := pos - Vector3.UP * (0.20 if has_balcony else 0.0)
				box(win_pos, Vector3(1.18, win_h, 0.13), frame, yaw)
				box(win_pos + Vector3.UP * (win_h * 0.5 + 0.06) + normal * 0.04, Vector3(1.34, 0.11, 0.21), frame.lightened(0.04), yaw)
				box(win_pos + normal * 0.08, Vector3(0.92, win_h - 0.22, 0.12), Color("5b859c").darkened(float(serial % 4) * 0.035), yaw, "window")
				box(win_pos + normal * 0.16, Vector3(0.065, win_h - 0.22, 0.05), frame, yaw)
				box(win_pos + Vector3.UP * (0.12 if has_balcony else 0.0) + normal * 0.16, Vector3(0.92, 0.055, 0.05), frame, yaw)
				if landmark or (church_neighbor and not has_balcony):
					window_stonework(win_pos, tangent, normal, yaw, frame, id)
				if not school and shutters:
					var closed := serial in [3, 8]
					if church_neighbor:
						closed = not has_balcony and (col + floor_index + i) % 5 == 3
					if closed:
						# Persiane chiuse: un tocco di vita sulle facciate.
						box(win_pos + normal * 0.2, Vector3(0.96, win_h - 0.16, 0.06), shutter, yaw, "shutter")
					else:
						for side in [-1, 1]:
							box(win_pos + tangent * side * 0.78 + normal * 0.09, Vector3(0.39, win_h - 0.06, 0.14), shutter, yaw, "shutter")
				if not has_balcony:
					box(pos - Vector3.UP * 0.81 + normal * 0.16, Vector3(1.42, 0.12, 0.42), frame, yaw)
					if detailed:
						for side in [-1.0, 1.0]:
							box(pos + tangent * side * 0.46 - Vector3.UP * 0.91 + normal * 0.13, Vector3(0.12, 0.14, 0.26), frame.darkened(0.06), yaw)
				stats.windows += 1
				if has_balcony:
					var slab_pos := pos - Vector3.UP * 1.18 + normal * 0.48
					box(slab_pos, Vector3(1.92, 0.16, 1.06), Color("dfd2b8"), yaw)
					for side in [-1.0, 1.0]:
						box(slab_pos + tangent * side * 0.68 - Vector3.UP * 0.20 - normal * 0.14, Vector3(0.15, 0.28, 0.62), Color("d1c2a5"), yaw, "stone")
					box(slab_pos + Vector3.UP * 0.92 + normal * 0.48, Vector3(1.92, 0.055, 0.055), Color("364443"), yaw, "metal")
					box(slab_pos + Vector3.UP * 0.16 + normal * 0.48, Vector3(1.92, 0.04, 0.04), Color("364443"), yaw, "metal")
					for side in [-1.0, 1.0]:
						box(slab_pos + tangent * side * 0.93 + Vector3.UP * 0.92, Vector3(0.05, 0.05, 0.98), Color("364443"), yaw, "metal")
						box(slab_pos + tangent * side * 0.93 + Vector3.UP * 0.50 + normal * 0.48, Vector3(0.06, 0.86, 0.06), Color("2f3b3a"), yaw, "metal")
						if church_neighbor:
							for depth in [-0.34, -0.14, 0.08, 0.29]:
								box(slab_pos + tangent * side * 0.93 + Vector3.UP * 0.50 + normal * depth, Vector3(0.033, 0.83, 0.033), Color("3c4b4a"), yaw, "metal")
					for rail in 9:
						box(slab_pos + tangent * (rail - 4) * 0.21 + Vector3.UP * 0.52 + normal * 0.48, Vector3(0.032, 0.76, 0.032), Color("3c4b4a"), yaw, "metal")
					# Vasi in terracotta sui balconi.
					if church_neighbor or serial % 2 == 0:
						var pot := slab_pos + Vector3.UP * 0.08 + normal * 0.28 + tangent * 0.48
						plant_container(pot, yaw, Vector3(0.46, 0.49, 0.39))

func chimney(pos: Vector3, height_above: float) -> void:
	box(pos + Vector3.UP * height_above * 0.5, Vector3(0.56, height_above, 0.56), Color("b56a50"), 0.0, "stone")
	box(pos + Vector3.UP * height_above, Vector3(0.76, 0.12, 0.76), Color("d6c8b0"))
	for sx in [-0.22, 0.22]:
		for sz in [-0.22, 0.22]:
			box(pos + Vector3(sx, height_above + 0.18, sz), Vector3(0.09, 0.24, 0.09), Color("9e5b44"))
	box(pos + Vector3.UP * (height_above + 0.34), Vector3(0.78, 0.09, 0.78), Color("8e5440"))

## Antenna televisiva a elementi (Yagi) su palo: sagoma tipica dei tetti italiani. `yaw` è la direzione di puntamento.
func tv_antenna(pos: Vector3, yaw: float) -> void:
	var metal := Color("b4b9bb")
	batch.tube(pos, pos + Vector3.UP * 2.4, 0.045, Color("8c9294"), "metal")
	var forward := Vector3(sin(yaw), 0.0, cos(yaw))
	var across := Vector3(cos(yaw), 0.0, -sin(yaw))
	var top := pos + Vector3.UP * 2.35
	batch.tube(top - forward * 0.55, top + forward * 0.75, 0.03, metal, "metal")
	for k in 6:
		var along := -0.45 + 0.28 * float(k)
		var half := 0.55 - 0.06 * float(k)
		batch.tube(top + forward * along - across * half, top + forward * along + across * half, 0.018, metal, "metal")
	stats.antennas = int(stats.get("antennas", 0)) + 1

## Parabola satellitare bianca con braccio e convertitore (LNB), puntata verso sud-est come in Italia.
func satellite_dish(pos: Vector3) -> void:
	var face := Vector3(0.5, 0.6, 0.62).normalized()
	var x_axis := face.cross(Vector3.UP).normalized()
	var z_axis := x_axis.cross(face).normalized()
	var center := pos + Vector3.UP * 1.1
	batch.tube(pos, center - face * 0.1, 0.05, Color("9aa0a2"), "metal")
	batch.add_transform("sphere", Transform3D(Basis(x_axis * 0.72, face * 0.2, z_axis * 0.72), center), Color("e3e5e2"), "paint")
	var lnb := center + face * 0.42
	batch.tube(center, lnb, 0.018, Color("6f7476"), "metal")
	batch.add("sphere", lnb, Vector3(0.06, 0.1, 0.06), Color("4f5558"), 0.0, "plain")
	stats.antennas = int(stats.get("antennas", 0)) + 1

func tree(pos: Vector3, seed_value: int) -> void:
	var size := 0.85 + float(posmod(seed_value * 13, 5)) * 0.09
	var kind := posmod(seed_value, 7)
	stats.trees += 1
	if kind == 0:
		# Cipresso slanciato.
		batch.add("trunk", pos + Vector3.UP * 0.6 * size, Vector3(0.4, 1.2, 0.4) * size, Color("7a5a40"), 0.0, "bark")
		batch.add("cone", pos + Vector3.UP * 4.25 * size, Vector3(2.35, 7.3, 2.35) * size, Color("3f6546"), float(seed_value), "foliage")
		return
	var leaves: Color = leaf_palette[posmod(seed_value * 31, leaf_palette.size())]
	if posmod(seed_value * 17, 9) == 0:
		leaves = autumn_palette[posmod(seed_value, autumn_palette.size())]
	var yaw := float(posmod(seed_value * 7, 628)) / 100.0
	if kind == 1:
		# Pioppo: tronco alto e chioma stretta a più piani, tipico delle rive e dei filari padani.
		batch.add("trunk", pos + Vector3.UP * 2.2 * size, Vector3(0.42, 4.4, 0.42) * size, Color("7b6a58"), 0.0, "bark")
		for level in 4:
			var height := (4.18 + level * 1.52) * size
			var radius := (2.20 - level * 0.29) * size
			var drift := 0.25 * sin(yaw + level * 2.1)
			batch.add("blob", local(pos, yaw + level, Vector3(drift, height, 0.1)), Vector3(radius, 3.05 * size, radius * 0.89), leaves.lightened(level * 0.024), yaw + level, "foliage")
		return
	var trunk_height := 3.4 * size
	batch.add("trunk", pos + Vector3.UP * trunk_height * 0.5, Vector3(0.5 * size, trunk_height, 0.5 * size), Color("86664a"), 0.0, "bark")
	# Il tronco si apre in forcelle con gruppi di rami più bassi e una cima asimmetrica.
	var crowns: Array[Dictionary] = [
		{"offset": Vector3(0.05, 4.25, -0.14), "size": Vector3(3.45, 2.27, 3.10), "tone": leaves.darkened(0.08)},
		{"offset": Vector3(1.02, 4.70, 0.52), "size": Vector3(2.57, 2.29, 2.39), "tone": leaves.lightened(0.04)},
		{"offset": Vector3(-1.26, 4.46, 0.42), "size": Vector3(2.30, 2.15, 2.53), "tone": leaves},
		{"offset": Vector3(-0.59, 5.21, -0.70), "size": Vector3(2.59, 1.98, 2.31), "tone": leaves.lightened(0.07)},
		{"offset": Vector3(0.62, 5.58, -0.31), "size": Vector3(2.28, 2.16, 2.27), "tone": leaves.lightened(0.03)},
		{"offset": Vector3(-1.54, 3.97, 0.92), "size": Vector3(1.78, 1.47, 1.88), "tone": leaves.darkened(0.11)},
		{"offset": Vector3(1.59, 3.86, -0.93), "size": Vector3(1.89, 1.71, 2.10), "tone": leaves.darkened(0.05)},
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in crowns.size():
		var crown: Dictionary = crowns[i]
		var shift := Vector3(rng.randf_range(-0.22, 0.22), rng.randf_range(-0.25, 0.25), rng.randf_range(-0.26, 0.26))
		var offset: Vector3 = crown.offset
		var center := local(pos, yaw, (offset + shift) * size)
		var dimensions: Vector3 = crown.size * size * rng.randf_range(0.90, 1.12)
		batch.add("blob", center, dimensions, crown.tone, yaw + i * 1.7, "foliage")
		var stem := pos + Vector3.UP * (trunk_height * rng.randf_range(0.73, 0.97))
		var twig := center - Vector3.UP * dimensions.y * 0.22
		var fork := stem.lerp(twig, 0.58) - Vector3.UP * size * 0.08
		batch.tube(stem, fork, 0.205 * size, Color("7c6044"), "bark")
		batch.tube(fork, twig, 0.118 * size, Color("826649"), "bark")

func bush(pos: Vector3, seed_value: int, scale_factor: float = 1.0) -> void:
	var leaves: Color = leaf_palette[posmod(seed_value, leaf_palette.size())].darkened(0.1)
	batch.add("blob", pos + Vector3.UP * 0.45 * scale_factor, Vector3(1.6, 1.1, 1.5) * scale_factor, leaves, float(seed_value), "foliage")
	if seed_value % 3 == 0:
		# Fioritura: tanti fiorellini piccoli sparsi sulla superficie della chioma, non palline sopra di essa.
		var flower_color: Color = [Color("f2f0e6"), Color("e98ab4"), Color("f5c94e")][(seed_value / 3) % 3]
		for i in 9:
			var angle := float(i) * 2.4 + float(seed_value)
			var lift := 0.28 + 0.24 * float(i % 3)
			var spread := sqrt(maxf(0.0, 1.0 - lift * lift))
			batch.add("blob", pos + Vector3(cos(angle) * 0.62 * spread, 0.45 + lift * 0.62, sin(angle) * 0.56 * spread) * scale_factor, Vector3(0.1, 0.07, 0.1) * scale_factor, flower_color, angle, "petals")

func grass_tuft(pos: Vector3, seed_value: int) -> void:
	if batch.winter:
		return
	# Erba bassa: tono meno brillante delle chiome, con qualche ciuffo più secco.
	var tone: Color = leaf_palette[posmod(seed_value, leaf_palette.size())].darkened(0.08).lerp(Color("97a263"), 0.3 + 0.25 * float(posmod(seed_value, 3)) / 2.0)
	var s := 0.7 + float(posmod(seed_value * 5, 6)) * 0.1
	batch.add("tuft", pos + Vector3.UP * 0.14 * s, Vector3(0.69, 0.28, 0.69) * s, tone, float(seed_value) * 1.7, "foliage")
	if posmod(seed_value, 3) == 0:
		batch.add("tuft", pos + Vector3(0.22, 0.105, -0.12) * s, Vector3(0.46, 0.21, 0.46) * s, tone.lightened(0.1), float(seed_value) + 2.0, "foliage")
	if posmod(seed_value, 4) == 0:
		# Margherita o fiorellino: stelo sottile e piccola corolla appiattita.
		var petal: Color = [Color("ffffff"), Color("ffd84a"), Color("f28cb1"), Color("b99af2")][posmod(seed_value / 4, 4)]
		var base := pos + Vector3(-0.08, 0.0, 0.05) * s
		var head := base + Vector3(0.0, 0.25 * s, 0.0)
		batch.tube(base, head, 0.014, Color("5c8a3c"), "foliage")
		batch.add("blob", head, Vector3(0.075, 0.035, 0.075) * s, petal, float(seed_value), "petals")

func lamp(pos: Vector3, yaw: float) -> void:
	var pole := Color("6d726d")
	cylinder(pos + Vector3.UP * 0.28, 0.32, 0.56, pole.darkened(0.12), "metal")
	cylinder(pos + Vector3.UP * 0.58, 0.22, 0.10, pole, "metal")
	cylinder(pos + Vector3.UP * 2.85, 0.13, 5.6, pole, "metal")
	box(local(pos, yaw, Vector3(0.45, 5.55, 0)), Vector3(0.9, 0.1, 0.1), pole, yaw, "metal")
	box(local(pos, yaw, Vector3(0.85, 5.36, 0)), Vector3(0.44, 0.18, 0.44), pole, yaw, "metal")
	lamp_lens(local(pos, yaw, Vector3(0.85, 5.25, 0)), Vector3(0.36, 0.045, 0.36), yaw, "box")
	stats.lamps += 1

func lamp_lens(pos: Vector3, size: Vector3, yaw: float = 0.0, shape: String = "sphere") -> void:
	batch.add(shape, pos, size, Color("fff0d6") if batch.winter else Color("c2c3ba"), yaw, "street_lamp")
	street_lamps.append(pos)

func bollard(pos: Vector3) -> void:
	var metal := Color("476d59")
	cylinder(pos + Vector3.UP * 0.055, 0.23, 0.11, metal.darkened(0.14), "metal")
	cylinder(pos + Vector3.UP * 0.43, 0.13, 0.8, metal, "metal")
	cylinder(pos + Vector3.UP * 0.78, 0.17, 0.08, metal.lightened(0.12), "metal")
	sphere(pos + Vector3.UP * 0.88, Vector3.ONE * 0.18, metal, "metal")

func bench(pos: Vector3, yaw: float) -> void:
	var wood := Color("c08a55")
	for k in 3:
		box(local(pos, yaw, Vector3(0, 0.55, -0.22 + k * 0.22)), Vector3(2.1, 0.07, 0.18), wood.darkened(k * 0.04), yaw)
	for k in 2:
		box(local(pos, yaw, Vector3(0, 0.8 + k * 0.24, 0.32)), Vector3(2.1, 0.16, 0.06), wood, yaw)
	for side in [-1, 1]:
		box(local(pos, yaw, Vector3(side * 0.85, 0.3, 0.02)), Vector3(0.08, 0.6, 0.62), Color("3c4b4a"), yaw, "metal")
		box(local(pos, yaw, Vector3(side * 0.85, 0.85, 0.33)), Vector3(0.08, 0.6, 0.06), Color("3c4b4a"), yaw, "metal")
	stats.benches += 1

func planter(pos: Vector3) -> void:
	plant_container(pos + Vector3.DOWN * 0.09, pos.x * 0.12 + pos.z * 0.071, Vector3.ONE)

func plant_container(base: Vector3, yaw: float, size: Vector3) -> void:
	batch.add("planter", base, size, Color("ac7354"), yaw, "terracotta")
	batch.add("cylinder", base + Vector3.UP * (0.465 * size.y), Vector3(0.79, 0.06, 0.79) * size, Color("4a3c30"), yaw, "terracotta")
	batch.add("planter_leaves", base + Vector3.UP * (0.49 * size.y), size, Color("678255"), yaw, "foliage")

## Le auto parcheggiate sono disattivate: i modelli non erano all'altezza e Apollo/Gino sono gli unici veicoli.
const PARKED_CARS := false

func parked_car(pos: Vector3, yaw: float) -> void:
	if not PARKED_CARS:
		return
	var color: Color = car_palette[posmod(int(pos.x * 7.0 + pos.z * 3.0), car_palette.size())]
	var shape := Vector3(0.98, 0.98, 0.95)
	batch.add("car_body", pos, shape, color, yaw, "paint")
	batch.add("car_glass", pos, shape, Color("2e4a57"), yaw, "glass")
	var wheel_basis := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, PI / 2.0) * Basis.from_scale(Vector3(0.64, 0.24, 0.64))
	for x in [-0.78, 0.78]:
		for z in [-1.12, 1.12]:
			batch.add_transform("cylinder", Transform3D(wheel_basis, local(pos, yaw, Vector3(x, 0.32, z))), Color("2d3437"))
	for x in [-0.55, 0.55]:
		box(local(pos, yaw, Vector3(x, 0.74, 1.79)), Vector3(0.32, 0.14, 0.06), Color("fff3cf"), yaw, "glow")
		box(local(pos, yaw, Vector3(x, 0.8, -1.73)), Vector3(0.3, 0.14, 0.06), Color("d8473f"), yaw)
	stats.cars += 1
	parked_colliders.append([pos, yaw])

func add_collisions(parent: Node3D) -> void:
	for entry: Array in parked_colliders:
		var body := StaticBody3D.new()
		body.position = entry[0] + Vector3.UP * 0.8
		body.rotation.y = entry[1]
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.7, 1.6, 3.4)
		collision.shape = shape
		body.add_child(collision)
		parent.add_child(body)

func landmarks(parent: Node3D, ids: Dictionary) -> void:
	# Facciata occidentale della chiesa, sull'impronta OSM 417795500.
	if ids.has(417795500):
		var origin: Vector3 = ids[417795500].origin
		# Coordinate ottenute dalla stessa proiezione della mappa, incluse configurazioni private.
		var scale_factor: float = ids[417795500].scale
		var root := Node3D.new()
		root.name = "ChiesaSantiPietroPaolo"
		root.position = origin
		root.scale = Vector3.ONE * scale_factor
		parent.add_child(root)
		preload("res://scripts/environment/church_reference.gd").new().build(root, batch.winter)
		stats.landmarks += 1
	if ids.has(215468999):
		var root := Node3D.new()
		root.name = "PlessoViaTrieste"
		root.position = ids[215468999].origin
		root.scale = Vector3.ONE * float(ids[215468999].scale)
		parent.add_child(root)
		school_model.attach_details(root, batch.winter)
		stats.landmarks += 1
	if ids.has(897476177):
		var pos: Vector3 = ids[897476177].origin
		var root := Node3D.new()
		root.name = "MunicipioVolpiano"
		root.position = pos
		root.scale = Vector3.ONE * float(ids[897476177].scale)
		parent.add_child(root)
		G.box(root, Vector3(0, 1.8, 0.14), Vector3(2, 3.6, 0.2), Color("6e4b33"))
		G.box(root, Vector3(0, 3.8, 0.8), Vector3(4.5, 0.2, 1.6), Color("eedcbc"))
		G.box(root, Vector3(0, 4.4, 1.5), Vector3(4.5, 0.08, 0.08), Color("3c4b4a"))
		for i in 9:
			G.box(root, Vector3((i-4)*0.5, 4.1, 1.5), Vector3(0.05, 0.6, 0.05), Color("3c4b4a"))
		G.label(root, "MUNICIPIO", Vector3(0, 6.9, 0.2), 32)
		G.cylinder(root, Vector3(3.6, 4.6, 0.25), 0.04, 2.4, Color("c9c9c0"))
		for i in 3:
			G.box(root, Vector3(3.8+i*0.36, 5.3, 0.25), Vector3(0.36, 1.0, 0.08), [Color("3f9a5c"), Color("f6f1e1"), Color("d34a45")][i])
		stats.landmarks += 1
