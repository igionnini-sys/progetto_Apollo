extends RefCounted
## Sottopasso ferroviario di Via Novara e imbocco da Via Pasubio, dalle foto dell'utente (giugno 2026).
## La strada scende davvero sotto il piano di Volpiano: rampa nord, trincea profonda DEPTH sotto il ponte e lunga
## risalita verso Via Trieste, con raccordi dolci dove cambia la pendenza. Carreggiata, muri e collisioni sono mesh
## continue costruite sulle stesse sezioni (una ogni SAMPLE metri): niente fessure tra un concio e l'altro.
## I muri di contenimento arrivano al piano del prato; il prato sopra la trincea è ritagliato (`build_ground`).
## Posizione del ponte e del parcheggio stimate dalle viste aeree; nessuna foto usata come texture.
const G = preload("res://scripts/utilities/geometry.gd")
const Meshes = preload("res://scripts/utilities/meshes.gd")
const Materials = preload("res://scripts/utilities/materials.gd")
const UNDERPASS_ID := 125508945
const NOVARA_ID := 91031160
## Piano del prato e quota dell'asfalto visibile (come le vie modellate dalle foto in volpiano_world).
const GROUND := -0.1
const ROAD_Y := -0.068
const ROAD_WIDTH := 6.4
## Asse dei muri: faccia interna a filo della carreggiata, faccia esterna dove finisce il ritaglio del prato.
const WALL_OFFSET := 3.45
const WALL_THICKNESS := 0.5
const CUT := WALL_OFFSET + WALL_THICKNESS * 0.5
## Il coronamento dei muri sporge appena sopra il prato.
const COPING := 0.35
## Abbassamento massimo della strada: sotto il ponte restano 3,85 m liberi fino all'impalcato.
const DEPTH := 4.6
## Rampa nord (da s a s, metri dall'incrocio con Via Pasubio): pendenza media circa 10%, dentro prima del ponte.
const NORTH_RAMP := Vector2(8.0, 60.0)
## Risalita verso Via Trieste: dal metro 150 fino a SOUTH_END_PAD metri dalla fine (circa 4,5%).
const SOUTH_RAMP_START := 150.0
const SOUTH_END_PAD := 28.0
## Raccordo parabolico ai cambi di pendenza: niente spigoli che fanno sobbalzare Apollo.
const RAMP_BLEND := 10.0
const SAMPLE := 2.0
const BRIDGE_AT := Vector2(339.0, 256.0)
## Ferrovia: obliqua di 15° rispetto alla perpendicolare della strada (stima: nei dati OSM la ferrovia non c'è),
## binario al piano per al massimo RAIL_REACH metri per lato.
const RAIL_SKEW := 0.26
const RAIL_REACH := 120.0
const CONCRETE := [Color("b2afa5"), Color("a9a69c"), Color("bcb9ae")]
## Segnaletica orizzontale sopra l'asfalto.
const PAINT_LIFT := 0.008
var path: Array[Vector2] = []
var novara: Array[Vector2] = []
var length := 0.0
## Sezioni lungo l'asse: {"s", "pos", "tangent", "normal", "depth"}.
var samples: Array[Dictionary] = []
var trench_end := 0.0
## Prima e ultima sezione con i muri (inizio della rampa nord, fine della risalita sud).
var first_wall := 0
var last_wall := 0
var stats := {"wall_spans": 0, "bridge": 0, "markings": 0, "lot_cars": 0}

func prepare(roads: Array) -> void:
	for road: Dictionary in roads:
		if int(road.id) == UNDERPASS_ID:
			road.width = ROAD_WIDTH
			road.sidewalk = "no"
			for p: Array in road.points:
				path.push_front(Vector2(p[0], p[1]))
		elif int(road.id) == NOVARA_ID:
			for p: Array in road.points:
				novara.append(Vector2(p[0], p[1]))
	for i in range(path.size() - 1):
		length += path[i].distance_to(path[i + 1])
	trench_end = maxf(SOUTH_RAMP_START + 30.0, length - SOUTH_END_PAD)
	build_samples()

## Vero quando la strada è modellata qui (anche la carreggiata): volpiano_world non la disegna.
func active() -> bool:
	return samples.size() >= 2

func build_samples() -> void:
	samples.clear()
	if path.size() < 2:
		return
	var stations: Array[float] = []
	var s := 0.0
	while s < length - 0.5:
		stations.append(s)
		s += SAMPLE
	stations.append(length)
	for extra: float in [NORTH_RAMP.x, trench_end]:
		var present := false
		for value in stations:
			present = present or absf(value - extra) < 0.3
		if not present:
			stations.append(extra)
	stations.sort()
	for station in stations:
		var here: Vector2 = along(path, station)[0]
		var ahead: Vector2 = along(path, minf(station + SAMPLE, length))[0]
		var behind: Vector2 = along(path, maxf(station - SAMPLE, 0.0))[0]
		var tangent := (ahead - behind).normalized()
		samples.append({"s": station, "pos": here, "tangent": tangent, "normal": Vector2(tangent.y, -tangent.x), "depth": depth_at_s(station)})
	first_wall = nearest_sample(NORTH_RAMP.x)
	last_wall = nearest_sample(trench_end)

func nearest_sample(s: float) -> int:
	var best := 0
	for i in samples.size():
		if absf(float(samples[i].s) - s) < absf(float(samples[best].s) - s):
			best = i
	return best

## Punto e direzione alla distanza `s` lungo una polilinea.
func along(line: Array[Vector2], s: float) -> Array:
	var remaining := maxf(s, 0.0)
	for i in range(line.size() - 1):
		var d := line[i].distance_to(line[i + 1])
		if remaining <= d or i == line.size() - 2:
			var t := clampf(remaining / maxf(d, 0.001), 0.0, 1.0)
			return [line[i].lerp(line[i + 1], t), (line[i + 1] - line[i]).normalized()]
		remaining -= d
	return [line[-1], Vector2.RIGHT]

func v3(p: Vector2, y: float = 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)

## Da 0 a 1 tra `a` e `b` a pendenza costante, con raccordi parabolici lunghi RAMP_BLEND alle estremità.
static func ramp(s: float, a: float, b: float) -> float:
	var span := b - a
	var blend := minf(RAMP_BLEND, span / 3.0)
	var slope := 1.0 / (span - blend)
	var x := clampf(s - a, 0.0, span)
	if x < blend:
		return slope * x * x / (2.0 * blend)
	if x > span - blend:
		return 1.0 - slope * (span - x) * (span - x) / (2.0 * blend)
	return slope * (x - blend * 0.5)

## Abbassamento della strada (metri, positivo) alla distanza `s` dall'imbocco nord.
func depth_at_s(s: float) -> float:
	return DEPTH * minf(ramp(s, NORTH_RAMP.x, NORTH_RAMP.y), 1.0 - ramp(s, SOUTH_RAMP_START, trench_end))

## Abbassamento sotto il piano del prato in un punto del mondo: 0 fuori dalla trincea.
func depth_at(pos: Vector3) -> float:
	var hit := project(Vector2(pos.x, pos.z))
	if hit.x > CUT + 0.3:
		return 0.0
	return depth_at_s(hit.y)

## Distanza dall'asse e progressiva del punto più vicino: Vector2(distanza, s).
func project(xy: Vector2) -> Vector2:
	var best := Vector2(INF, 0.0)
	for i in range(samples.size() - 1):
		var a: Vector2 = samples[i].pos
		var b: Vector2 = samples[i + 1].pos
		var q := Geometry2D.get_closest_point_to_segment(xy, a, b)
		var d := q.distance_to(xy)
		if d < best.x:
			var segment := a.distance_to(b)
			var t := 0.0 if segment < 0.001 else a.distance_to(q) / segment
			best = Vector2(d, lerpf(samples[i].s, samples[i + 1].s, t))
	return best

## Vero se la posizione è in fondo alla trincea, dove la camera deve restare bassa sotto il ponte.
func contains(pos: Vector3) -> bool:
	if not active():
		return false
	var hit := project(Vector2(pos.x, pos.z))
	return hit.x < 6.0 and depth_at_s(hit.y) > 2.5

## Vero se la posizione cade vicino o dietro i muri di contenimento (comprese le rampe).
func near_walls(pos: Vector3, margin: float = 2.5) -> bool:
	if not active():
		return false
	var hit := project(Vector2(pos.x, pos.z))
	return hit.x < WALL_OFFSET + margin and hit.y > NORTH_RAMP.x - 2.0 and hit.y < trench_end + 2.0

## Punto della sezione `sample` spostato di `lateral` metri verso la sua normale, alla quota `y`.
func edge(sample: Dictionary, lateral: float, y: float) -> Vector3:
	var p: Vector2 = sample.pos + sample.normal * lateral
	return Vector3(p.x, y, p.y)

func quad(builder: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward: Vector3, uv: Array = []) -> void:
	Meshes.triangle(builder, a, b, c, outward, [] if uv.is_empty() else [uv[0], uv[1], uv[2]])
	Meshes.triangle(builder, a, c, d, outward, [] if uv.is_empty() else [uv[0], uv[2], uv[3]])

static func quad_faces(faces: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	faces.append_array(PackedVector3Array([a, b, c, a, c, d]))

func mesh_node(world: Node3D, builder: SurfaceTool, node_name: String, material: Material, shadows: bool) -> MeshInstance3D:
	var arrays := builder.commit_to_arrays()
	var vertices: Variant = arrays[Mesh.ARRAY_VERTEX] if arrays.size() > Mesh.ARRAY_VERTEX else null
	if not vertices is PackedVector3Array or (vertices as PackedVector3Array).is_empty():
		return null
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.material_override = material
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(node)
	return node

func collision_body(world: Node3D, body_name: String, faces: PackedVector3Array, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	body.collision_layer = layer
	body.collision_mask = 0
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	world.add_child(body)
	return body

## Contorno del ritaglio nel prato: le facce esterne dei due muri, dall'inizio della rampa nord alla fine di quella sud.
func trench_outline() -> PackedVector2Array:
	var outline := PackedVector2Array()
	if not active():
		return outline
	for i in range(first_wall, last_wall + 1):
		outline.append(samples[i].pos + samples[i].normal * CUT)
	for i in range(last_wall, first_wall - 1, -1):
		outline.append(samples[i].pos - samples[i].normal * CUT)
	return outline

## Prato del diorama con il buco della trincea, a quota GROUND: mesh e collisione dagli stessi triangoli.
## Lontano dalla trincea bastano quattro grandi rettangoli; attorno, tasselli da 5 m ritagliati sul contorno.
func build_ground(world: Node3D, bounds: AABB) -> MeshInstance3D:
	var area := Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z)
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var outline := trench_outline()
	var hole := Rect2()
	if outline.size() >= 3:
		hole = Rect2(outline[0], Vector2.ZERO)
		for p in outline:
			hole = hole.expand(p)
		hole = hole.grow(4.0).intersection(area)
	if not hole.has_area():
		ground_polygon(builder, faces, rect_polygon(area))
	else:
		for band in [Rect2(area.position.x, area.position.y, area.size.x, hole.position.y - area.position.y),
				Rect2(area.position.x, hole.end.y, area.size.x, area.end.y - hole.end.y),
				Rect2(area.position.x, hole.position.y, hole.position.x - area.position.x, hole.size.y),
				Rect2(hole.end.x, hole.position.y, area.end.x - hole.end.x, hole.size.y)]:
			if band.size.x > 0.01 and band.size.y > 0.01:
				ground_polygon(builder, faces, rect_polygon(band))
		var tile := 5.0
		var y := hole.position.y
		while y < hole.end.y - 0.001:
			var x := hole.position.x
			var h := minf(tile, hole.end.y - y)
			while x < hole.end.x - 0.001:
				var cell := rect_polygon(Rect2(x, y, minf(tile, hole.end.x - x), h))
				for piece in Geometry2D.clip_polygons(cell, outline):
					# Un tassello più stretto della trincea non può contenerla: nessun pezzo è un foro.
					if not Geometry2D.is_polygon_clockwise(piece):
						ground_polygon(builder, faces, piece)
				x += tile
			y += h
	var ground := mesh_node(world, builder, "Prato", null, true)
	var body := collision_body(world, "Prato", faces, 1)
	world.remove_child(body)
	ground.add_child(body)
	return ground

static func rect_polygon(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])

static func ground_polygon(builder: SurfaceTool, faces: PackedVector3Array, polygon: PackedVector2Array) -> void:
	var indices := Geometry2D.triangulate_polygon(polygon)
	for k in range(0, indices.size(), 3):
		var a := Vector3(polygon[indices[k]].x, GROUND, polygon[indices[k]].y)
		var b := Vector3(polygon[indices[k + 1]].x, GROUND, polygon[indices[k + 1]].y)
		var c := Vector3(polygon[indices[k + 2]].x, GROUND, polygon[indices[k + 2]].y)
		Meshes.triangle(builder, a, b, c, Vector3.UP)
		faces.append_array(PackedVector3Array([a, b, c]))

func add(world: Node3D, bounds: AABB) -> void:
	if not active():
		return
	var town: RefCounted = world.town
	var road := SurfaceTool.new()
	var paint := SurfaceTool.new()
	var walls := SurfaceTool.new()
	for builder in [road, paint, walls]:
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	road.set_uv2(Vector2(50, 50))
	paint.set_color(Color.WHITE)
	var floor_faces := PackedVector3Array()
	var wall_faces := PackedVector3Array()
	var half := ROAD_WIDTH * 0.5
	var inner := WALL_OFFSET - WALL_THICKNESS * 0.5
	var top := GROUND + COPING
	var bridge_s := bridge_distance()
	var bridge_center := v3(along(path, bridge_s)[0])
	var bridge_tangent: Vector2 = samples[nearest_sample(bridge_s)].tangent
	var rail_dir := bridge_tangent.rotated(PI * 0.5 - RAIL_SKEW).normalized()
	var bridge_across := Vector3(rail_dir.y, 0, -rail_dir.x)
	for i in range(samples.size() - 1):
		var a: Dictionary = samples[i]
		var b: Dictionary = samples[i + 1]
		var mid2: Vector2 = (a.pos + b.pos) * 0.5
		var mid := v3(mid2)
		if not bounds.has_point(mid):
			continue
		var ya: float = ROAD_Y - a.depth
		var yb: float = ROAD_Y - b.depth
		quad(road, edge(a, -half, ya), edge(b, -half, yb), edge(b, half, yb), edge(a, half, ya), Vector3.UP,
			[Vector2(a.s, -1), Vector2(b.s, -1), Vector2(b.s, 1), Vector2(a.s, 1)])
		# Mezzeria continua e linee di bordo, come nelle foto.
		for lateral in [0.0, -2.95, 2.95]:
			quad(paint, edge(a, lateral - 0.06, ya + PAINT_LIFT), edge(b, lateral - 0.06, yb + PAINT_LIFT),
				edge(b, lateral + 0.06, yb + PAINT_LIFT), edge(a, lateral + 0.06, ya + PAINT_LIFT), Vector3.UP)
		# Fondo fisico della trincea: alla quota del prato (come il resto della città) meno l'abbassamento.
		if float(a.s) >= NORTH_RAMP.x - 4.0 and float(b.s) <= trench_end + 4.0:
			quad_faces(floor_faces, edge(a, -CUT - 0.05, GROUND - a.depth), edge(b, -CUT - 0.05, GROUND - b.depth),
				edge(b, CUT + 0.05, GROUND - b.depth), edge(a, CUT + 0.05, GROUND - a.depth))
		if i < first_wall or i >= last_wall:
			continue
		var t3 := v3(b.pos - a.pos).normalized()
		var yaw := atan2(-t3.z, t3.x)
		var segment: float = (a.pos as Vector2).distance_to(b.pos)
		var under_bridge := absf((mid - bridge_center).dot(bridge_across)) < 4.5
		for side in [-1.0, 1.0]:
			var toward_road := Vector3(-a.normal.x * side, 0, -a.normal.y * side)
			var base_a: float = GROUND - a.depth - 0.25
			var base_b: float = GROUND - b.depth - 0.25
			walls.set_color(CONCRETE[posmod(int(floor((a.s + b.s) * 0.125)) + int(side), 3)])
			var p0 := edge(a, side * inner, base_a)
			var p1 := edge(b, side * inner, base_b)
			var p2 := edge(b, side * inner, top)
			var p3 := edge(a, side * inner, top)
			# UV.y: metri sopra l'asfalto, per umidità e schizzi dello shader dei muri.
			var rise_a: float = top - (ROAD_Y - a.depth)
			var rise_b: float = top - (ROAD_Y - b.depth)
			quad(walls, p0, p1, p2, p3, toward_road, [Vector2(a.s, -0.25), Vector2(b.s, -0.25), Vector2(b.s, rise_b), Vector2(a.s, rise_a)])
			quad_faces(wall_faces, p0, p1, p2, p3)
			var o2 := edge(b, side * CUT, top)
			var o3 := edge(a, side * CUT, top)
			quad(walls, p3, p2, o2, o3, Vector3.UP, [Vector2(a.s, rise_a), Vector2(b.s, rise_b), Vector2(b.s, rise_b), Vector2(a.s, rise_a)])
			quad_faces(wall_faces, p3, p2, o2, o3)
			quad(walls, edge(a, side * CUT, GROUND - 0.15), edge(b, side * CUT, GROUND - 0.15), o2, o3, -toward_road,
				[Vector2(a.s, 0.0), Vector2(b.s, 0.0), Vector2(b.s, COPING + 0.05), Vector2(a.s, COPING + 0.05)])
			# Giunti tra i pannelli prefabbricati ogni 4 m: una riga scura appena davanti alla faccia.
			if posmod(roundi(float(a.s)), 4) == 0 and absf(float(a.s) - roundf(a.s)) < 0.01 and a.depth > 0.3:
				walls.set_color(Color("77746b"))
				var joint := Vector3(a.tangent.x, 0, a.tangent.y) * 0.03
				var face := edge(a, side * (inner - 0.012), 0.0)
				quad(walls, Vector3(face.x, GROUND - a.depth, face.z) - joint, Vector3(face.x, GROUND - a.depth, face.z) + joint,
					Vector3(face.x, top - 0.02, face.z) + joint, Vector3(face.x, top - 0.02, face.z) - joint, toward_road,
					[Vector2(a.s, 0.0), Vector2(a.s, 0.0), Vector2(a.s, rise_a), Vector2(a.s, rise_a)])
			var quad2 := PackedVector2Array()
			for corner in [[a, -0.3, -0.6], [b, 0.3, -0.6], [b, 0.3, 0.6], [a, -0.3, 0.6]]:
				var sample: Dictionary = corner[0]
				quad2.append(sample.pos + sample.tangent * corner[1] + sample.normal * (side * WALL_OFFSET + corner[2]))
			town.footprints.append(quad2)
			stats.wall_spans += 1
			if under_bridge:
				continue
			var pos: Vector3 = mid + Vector3(a.normal.x + b.normal.x, 0, a.normal.y + b.normal.y).normalized() * side * WALL_OFFSET
			# Lato ringhiera: balaustra metallica e lampioni sul ciglio, a livello della strada di sopra.
			if side > 0.0:
				rail_span(town, pos + Vector3.UP * top, t3, yaw, segment)
				if i % 18 == 8:
					var n3 := Vector3(a.normal.x, 0, a.normal.y)
					town.cylinder(pos + n3 * 0.5 + Vector3.UP * (top + 3.0), 0.12, 6.0, Color("8c918c"), "metal")
					town.box(pos + Vector3.UP * (top + 6.0), Vector3(0.06, 0.06, 1.0), Color("8c918c"), yaw, "metal")
					var head := pos - n3 * 0.41 + Vector3.UP * (top + 5.98)
					town.sphere(head, Vector3(0.29, 0.12, 0.32), Color("6b716b"), "metal")
					town.lamp_lens(head - Vector3.UP * 0.05, Vector3(0.22, 0.055, 0.24))
			else:
				# Lato opposto: scarpata secca sul prato e steccato della ferrovia sul coronamento.
				var n3 := Vector3(a.normal.x, 0, a.normal.y)
				for k in 2:
					var p: Vector3 = pos - n3 * 0.9 + t3 * (-segment * 0.5 + (k + 0.5) * segment / 2.0) + Vector3.UP * (GROUND + 0.25)
					town.batch.add("blob", p, Vector3(1.9, 0.9, 1.6), Color("8c8a52") if (i + k) % 2 == 0 else Color("5f7a3e"), yaw + k, "foliage")
				town.box(pos - n3 * 0.15 + Vector3.UP * (top + 0.65), Vector3(segment + 0.02, 0.06, 0.05), Color("7b7767"), yaw, "metal")
				for k in 4:
					town.box(pos - n3 * 0.15 + t3 * (-segment * 0.5 + (k + 0.5) * segment / 4.0) + Vector3.UP * (top + 0.65), Vector3(0.07, 1.2, 0.03), Color("7b7767"), yaw)
	# Testate dei muri all'inizio e alla fine delle rampe.
	walls.set_color(CONCRETE[0])
	for index in [first_wall, last_wall]:
		var sample: Dictionary = samples[index]
		var forward := Vector3(sample.tangent.x, 0, sample.tangent.y) * (-1.0 if index == first_wall else 1.0)
		for side in [-1.0, 1.0]:
			var rise: float = top - (ROAD_Y - sample.depth)
			quad(walls, edge(sample, side * inner, GROUND - sample.depth - 0.25), edge(sample, side * CUT, GROUND - sample.depth - 0.25),
				edge(sample, side * CUT, top), edge(sample, side * inner, top), forward,
				[Vector2(0.0, -0.25), Vector2(0.5, -0.25), Vector2(0.5, rise), Vector2(0.0, rise)])
	# Raccordo con gli incroci alle due estremità: dischi d'asfalto come quelli delle altre vie.
	for index in [0, samples.size() - 1]:
		var center := edge(samples[index], 0.0, ROAD_Y)
		if bounds.has_point(center):
			for k in 12:
				var u := center + Vector3(cos(TAU * k / 12.0), 0, sin(TAU * k / 12.0)) * half
				var v := center + Vector3(cos(TAU * (k + 1) / 12.0), 0, sin(TAU * (k + 1) / 12.0)) * half
				Meshes.triangle(road, center, u, v, Vector3.UP)
	cross_markings(paint)
	mesh_node(world, road, "AsfaltoSottopasso", Materials.snow_cover(Materials.SNOW_ROAD) if world.christmas_mode else Materials.shader("asphalt.gdshader", {"base_color": Color("5f6569"), "wear": 0.85}), false)
	mesh_node(world, paint, "SegnaleticaSottopasso", Materials.road_paint(Color("f1eee2"), world.christmas_mode), false)
	mesh_node(world, walls, "MuriSottopassoMesh", Materials.shader("building.gdshader", {"height_from_uv": true, "brick_chips": 0.0}), true)
	if not floor_faces.is_empty():
		collision_body(world, "FondoSottopasso", floor_faces, 1)
	if not wall_faces.is_empty():
		collision_body(world, "MuriSottopasso", wall_faces, 2)
	add_bridge(world, bridge_s)
	add_junction(world, bounds)

## Croci bianche ogni 64 m, adagiate sulla pendenza della carreggiata.
func cross_markings(paint: SurfaceTool) -> void:
	var s := 30.0
	while s < length - 10.0:
		var info: Array = along(path, s)
		var tangent: Vector2 = info[1]
		var normal := Vector2(tangent.y, -tangent.x)
		var center: Vector2 = info[0] + normal * 1.5
		for turn in [-0.6, 0.6]:
			var direction := tangent.rotated(turn)
			var across := Vector2(direction.y, -direction.x)
			var corners: Array[Vector3] = []
			for corner in [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]:
				var p: Vector2 = center + direction * corner[0] * 1.0 + across * corner[1] * 0.11
				var progress: float = s + (p - (info[0] as Vector2)).dot(tangent)
				corners.append(Vector3(p.x, ROAD_Y - depth_at_s(progress) + PAINT_LIFT + 0.001, p.y))
			quad(paint, corners[0], corners[1], corners[2], corners[3], Vector3.UP)
		stats.markings += 1
		s += 64.0

func bridge_distance() -> float:
	var best := 0.0
	var nearest := INF
	var s := 0.0
	while s < length:
		var d: float = (along(path, s)[0] as Vector2).distance_to(BRIDGE_AT)
		if d < nearest:
			nearest = d
			best = s
		s += 1.0
	return best

func rail_span(town: RefCounted, base: Vector3, t3: Vector3, yaw: float, step: float) -> void:
	var metal := Color("6d767a")
	for y in [0.45, 0.8, 1.15]:
		town.box(base + Vector3.UP * y, Vector3(step + 0.05, 0.07, 0.07), metal, yaw, "metal")
	for k in 2:
		town.box(base + t3 * (-step * 0.5 + (k + 0.5) * step / 2.0) + Vector3.UP * 0.6, Vector3(0.11, 1.25, 0.11), Color("4f5b60"), yaw, "metal")

## Ponte ferroviario: impalcato obliquo (RAIL_SKEW) che poggia sul prato oltre i due muri e binario che prosegue al
## piano da entrambi i lati; sulle strade diventa un passaggio a livello, davanti agli edifici si ferma.
## La direzione della ferrovia è stimata: nei dati OSM del progetto non c'è.
func add_bridge(world: Node3D, s: float) -> void:
	var town: RefCounted = world.town
	var info: Array = along(path, s)
	var c: Vector2 = info[0]
	var tangent: Vector2 = samples[nearest_sample(s)].tangent
	var rail_dir := tangent.rotated(PI * 0.5 - RAIL_SKEW).normalized()
	var across := Vector2(rail_dir.y, -rail_dir.x)
	var yaw := atan2(-rail_dir.y, rail_dir.x)
	var rail3 := Vector3(rail_dir.x, 0, rail_dir.y)
	var across3 := Vector3(across.x, 0, across.y)
	# Estensione dell'impalcato: tutti i punti in cui la sezione larga 7 m sta sopra la trincea, più un appoggio.
	var first := INF
	var last := -INF
	var lowest_road := INF
	var t := -40.0
	while t <= 40.0:
		for lateral in [-3.5, -1.75, 0.0, 1.75, 3.5]:
			var p: Vector2 = c + rail_dir * t + across * lateral
			var hit := project(p)
			if hit.x < CUT + 0.2 and depth_at_s(hit.y) > 0.05:
				first = minf(first, t)
				last = maxf(last, t)
				if hit.x < ROAD_WIDTH * 0.5:
					lowest_road = minf(lowest_road, depth_at_s(hit.y))
		t += 0.5
	if first > last:
		return
	first -= 2.5
	last += 2.5
	var span := last - first
	var center := v3(c + rail_dir * (first + last) * 0.5)
	# Intradosso: 3,85 m sopra l'asfalto più alto tra quelli coperti (cartello 3,60 m).
	var deck_bottom := GROUND - lowest_road + 3.85
	var deck_top := deck_bottom + 1.0
	var ballast_top := deck_top + 0.16
	town.box(center + Vector3.UP * (deck_bottom + 0.5), Vector3(span, 1.0, 7.0), Color("a5a298"), yaw)
	# Travi longitudinali sotto l'impalcato: da sotto si legge come un ponte, non come una lastra.
	for lateral in [-2.6, -0.9, 0.9, 2.6]:
		town.box(center + across3 * lateral + Vector3.UP * (deck_bottom - 0.2), Vector3(span, 0.4, 0.45), Color("9a978d"), yaw)
	town.box(center + Vector3.UP * (deck_top + 0.08), Vector3(span, 0.16, 4.6), Color("8a857c"), yaw)
	for offset in [-0.72, 0.72]:
		town.box(center + across3 * offset + Vector3.UP * (ballast_top + 0.06), Vector3(span, 0.12, 0.08), Color("5b5b5a"), yaw, "metal")
	for side in [-1.0, 1.0]:
		var edge_line: Vector3 = center + across3 * side * 3.35
		for y in [0.4, 0.75, 1.1]:
			town.box(edge_line + Vector3.UP * (deck_top + y), Vector3(span, 0.06, 0.06), Color("69736f"), yaw, "metal")
		var posts := maxi(2, ceili(span / 2.8))
		for k in posts + 1:
			town.box(edge_line + rail3 * (-span * 0.5 + k * span / posts) + Vector3.UP * (deck_top + 0.55), Vector3(0.1, 1.1, 0.1), Color("4f5b60"), yaw, "metal")
	stats.bridge = 1
	stats["bridge_span"] = span
	# Binario al piano oltre le due testate, alla quota del ballast del ponte.
	var reach := {}
	for direction in [-1.0, 1.0]:
		var start: float = last if direction > 0.0 else first
		reach[direction] = track(world, c, rail_dir, start, direction, ballast_top, bounds_of(world))
	# Linea aerea: pali ogni 45 m e filo di contatto su tutto il tratto.
	var from: float = first - float(reach[-1.0])
	var to: float = last + float(reach[1.0])
	var k := from
	while k <= to + 0.1:
		var pole := v3(c + rail_dir * k + across * 3.0)
		if project(Vector2(pole.x, pole.z)).x > CUT + 0.3:
			town.cylinder(pole + Vector3.UP * (ballast_top + 3.0), 0.2, 6.0, Color("7f8581"), "metal")
			town.box(pole - across3 * 1.5 + Vector3.UP * (ballast_top + 5.9), Vector3(0.08, 0.08, 3.0), Color("7f8581"), yaw, "metal")
		k += 45.0
	var wire_center := v3(c + rail_dir * (from + to) * 0.5)
	town.box(wire_center + Vector3.UP * (ballast_top + 5.75), Vector3(to - from, 0.03, 0.03), Color("2e2e30"), yaw, "metal")
	stats["rail_length"] = to - from
	# Limite di altezza 3,60 m sul fianco dell'impalcato, dal lato da cui si arriva, e semaforo.
	var face := across3
	var approach := Vector3(tangent.x, 0, tangent.y)
	if face.dot(approach) > 0.0:
		face = -face
	var road_center := v3(c)
	var distance := 3.5 / maxf(absf(face.dot(approach)), 0.2)
	var sign_pos := road_center - approach * distance + face * 0.1 + Vector3.UP * (deck_bottom - 0.5)
	var sign_yaw := atan2(face.x, face.z)
	town.sphere(sign_pos, Vector3(0.7, 0.7, 0.06), Color("c8372d"))
	town.sphere(sign_pos + face * 0.03, Vector3(0.5, 0.5, 0.03), Color("eeeae0"))
	var label := G.label(world, "3,60", sign_pos + face * 0.07, 40)
	label.rotation.y = sign_yaw
	label.pixel_size = 0.0045
	label.modulate = Color("202020")
	label.outline_size = 0
	if world.story_id != "school":
		var lamp := sign_pos + across3 * 1.2 * signf(face.dot(across3)) + face * 0.1
		town.box(lamp, Vector3(0.34, 0.95, 0.3), Color("262a2a"), yaw)
		for n in 3:
			var tone: Color = [Color("6b2a26"), Color("6f5a24"), Color("3fc46c")][n]
			town.sphere(lamp + face * 0.18 + Vector3.UP * (0.3 - n * 0.3), Vector3.ONE * 0.2, tone, "glow" if n == 2 else "plain")
	stats["bridge_face_distance"] = distance

func bounds_of(world: Node3D) -> AABB:
	return world.map_bounds if "map_bounds" in world else AABB(Vector3(-1e5, -100, -1e5), Vector3(2e5, 200, 2e5))

## Binario al piano da `start` verso `direction` (metri lungo la ferrovia), a tratti di 4 m: massicciata,
## traversine e rotaie. Si ferma prima di strade, edifici, trincea, limite della mappa o dopo RAIL_REACH metri
## (i passaggi a livello stimati finirebbero tra le case). Restituisce la lunghezza posata.
func track(world: Node3D, origin: Vector2, rail_dir: Vector2, start: float, direction: float, top: float, bounds: AABB) -> float:
	var town: RefCounted = world.town
	var across := Vector2(rail_dir.y, -rail_dir.x)
	var yaw := atan2(-rail_dir.y, rail_dir.x)
	var laid := 0.0
	var step := 4.0
	# Le impronte del binario entrano tra le aree occupate solo alla fine: non deve bloccarsi da solo.
	var reserved: Array[PackedVector2Array] = []
	while laid + step <= RAIL_REACH:
		var mid: Vector2 = origin + rail_dir * (start + direction * (laid + step * 0.5))
		# Controllo anche 6 m più avanti: il binario finisce lontano da muri e strade, non a ridosso.
		var ahead: Vector2 = mid + rail_dir * direction * 6.0
		var mid3 := v3(mid)
		if not bounds.grow(-6.0).has_point(mid3) or project(mid).x < CUT + 3.0 or track_blocked(town, mid) or track_blocked(town, ahead) or near_road(town, mid) or near_road(town, ahead):
			break
		town.box(mid3 + Vector3.UP * (GROUND + (top - GROUND) * 0.5), Vector3(step + 0.02, top - GROUND, 3.2), Color("8a857c"), yaw)
		for n in 6:
			town.box(mid3 + Vector3(rail_dir.x, 0, rail_dir.y) * (-step * 0.5 + (n + 0.5) * step / 6.0) + Vector3.UP * (top + 0.03), Vector3(0.22, 0.06, 2.4), Color("6a625a"), yaw)
		for offset in [-0.72, 0.72]:
			town.box(mid3 + Vector3(across.x, 0, across.y) * offset + Vector3.UP * (top + 0.06), Vector3(step + 0.02, 0.12, 0.08), Color("5b5b5a"), yaw, "metal")
		var quad := PackedVector2Array()
		for corner in [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]:
			quad.append(mid + rail_dir * corner[0] * step * 0.5 + across * corner[1] * 1.8)
		reserved.append(quad)
		laid += step
	town.footprints.append_array(reserved)
	return laid

## Vero se il binario (largo circa 5 m) passerebbe a meno di 3 m dal bordo di una strada.
func near_road(town: RefCounted, xy: Vector2) -> bool:
	for segment: Array in town.nearby_roads(xy, 6.0):
		if Geometry2D.get_closest_point_to_segment(xy, segment[0], segment[1]).distance_to(xy) < float(segment[2]) + 5.4:
			return true
	return false

## Vero se il binario largo circa 5 m entrerebbe in un edificio o in un'area riservata.
func track_blocked(town: RefCounted, xy: Vector2) -> bool:
	for frontage: PackedVector2Array in town.reserved_frontages:
		if Geometry2D.is_point_in_polygon(xy, frontage):
			return true
	for outline: PackedVector2Array in town.footprints:
		if Geometry2D.is_point_in_polygon(xy, outline):
			return true
		for i in outline.size():
			if Geometry2D.get_closest_point_to_segment(xy, outline[i], outline[(i + 1) % outline.size()]).distance_to(xy) < 2.6:
				return true
	return false

## Imbocco da Via Pasubio: parcheggio in autobloccanti con strisce d'erba, auto, steccato e segnali.
func add_junction(world: Node3D, bounds: AABB) -> void:
	if novara.size() < 3:
		return
	var town: RefCounted = world.town
	var start := 14.0
	for i in 20:
		var s := start + i * 4.0
		var info: Array = along(novara, s)
		var c: Vector2 = info[0]
		var tangent: Vector2 = info[1]
		var t3 := Vector3(tangent.x, 0, tangent.y)
		var n3 := Vector3(tangent.y, 0, -tangent.x)
		if n3.x < 0.0:
			n3 = -n3  # verso est, dove sta il parcheggio
		var yaw := atan2(-t3.z, t3.x)
		var center := v3(c)
		if not bounds.has_point(center):
			continue
		var edge: Vector3 = center + n3 * 3.5
		var clear := true
		for fraction in [0.0, 0.5, 1.0]:
			clear = clear and town.clear_position(edge + n3 * (2.0 + fraction * 11.0), 0.2)
		if not clear:
			continue
		town.box(edge + n3 * 8.0 + Vector3.DOWN * 0.075, Vector3(4.05, 0.03, 12.0), Color.WHITE, yaw, "trento_paving")
		town.box(edge + n3 * 1.0 + Vector3.DOWN * 0.045, Vector3(4.05, 0.05, 2.0), Color("86a04f"), yaw)
		if i % 5 == 2:
			# Isole d'erba nel selciato, come nelle foto.
			town.box(edge + n3 * 7.0 + Vector3.DOWN * 0.045, Vector3(0.9, 0.06, 3.0), Color("7f9a52"), yaw)
		if i % 4 == 1:
			var car := center + n3 * 5.1
			if town.clear_position(car, 1.2):
				town.parked_car(car, yaw)
				stats.lot_cars += 1
		# Steccato di legno della ferrovia sul lato lontano.
		var fence: Vector3 = edge + n3 * 14.5
		town.box(fence + Vector3.UP * 0.62, Vector3(4.05, 0.07, 0.05), Color("8a8372"), yaw)
		for k in 8:
			town.box(fence + t3 * (-2.0 + (k + 0.5) * 0.5) + Vector3.UP * 0.6, Vector3(0.08, 1.15, 0.03), Color("8a8372"), yaw)
	var sign_info: Array = along(novara, 18.0)
	var sign_dir: Vector2 = sign_info[1]
	var side := Vector3(sign_dir.y, 0, -sign_dir.x)
	if side.x < 0.0:
		side = -side
	var pole: Vector3 = v3(sign_info[0]) + side * 4.1
	if town.clear_position(pole, 0.1):
		town.cylinder(pole + Vector3.UP * 1.3, 0.07, 2.6, Color("858a82"), "metal")
		town.box(pole + Vector3(0, 2.7, 0), Vector3(0.62, 0.62, 0.05), Color("1f5fb0"), 0.0)
		var p_label := G.label(world, "P", pole + Vector3(0, 2.7, 0.04), 56)
		p_label.pixel_size = 0.006
		p_label.modulate = Color("f4f4f0")
		p_label.outline_size = 0
		town.sphere(pole + Vector3(0, 2.05, 0), Vector3(0.6, 0.6, 0.05), Color("c8372d"))
		town.box(pole + Vector3(0, 2.05, 0.03), Vector3(0.46, 0.1, 0.03), Color("f1eee2"))
