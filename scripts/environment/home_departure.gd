extends Node3D
## Casa e cancello dalle foto esterne dell'utente. Posizione e civico solo in local/.
## Riferimento locale: cancello su z = 0, cortile verso +z, sinistra entrando (casa) = +x.
const G = preload("res://scripts/utilities/geometry.gd")
const Materials = preload("res://scripts/utilities/materials.gd")
const Meshes = preload("res://scripts/utilities/meshes.gd")
const Batch = preload("res://scripts/environment/town_batch.gd")
var settings: Dictionary = {}
var winter := false
var vehicle: CharacterBody3D
var leaves: Array[AnimatableBody3D] = []
var opening := 0.0
var automatic := true
var batch = Batch.new()
## Apollo parte nel cortile con il muso fuori dalla corsa delle ante (2,58 m).
const SPAWN_DEPTH := 7.0
## Casa sull'impronta OSM d'angolo: timpano su Via Trento, fronte lungo sul cortile (-x).
const HOUSE_X0 := 5.4
const HOUSE_W := 10.6
const HOUSE_Z0 := 0.6
const HOUSE_D := 12.0
## Scala esterna: sale verso la strada fino al pianerottolo del balcone.
const STAIR_TOP := 3.1
const STAIR_STEPS := 13
const RAIL := Color("b4b8b1")
const IRON := Color("5d5c5a")
var plaster := Color("cf8360")
# Casa, cortile e giardino con le palme lungo Via Trento.
var property_outline := PackedVector2Array([Vector2(-18.4, -1.6), Vector2(16.8, -1.6), Vector2(16.8, 14.2), Vector2(-18.4, 14.2)])
## Dall'altra parte di Via Trento: vicolo di ghiaia con palazzo, capannone e casa della bambina.
const LANE_X0 := -2.4
const LANE_X1 := 2.6
const LANE_Z0 := -11.0
const LANE_Z1 := -38.5
var lane_outline := PackedVector2Array([Vector2(-22.0, -10.0), Vector2(11.0, -10.0), Vector2(11.0, -47.0), Vector2(-22.0, -47.0)])

static func load_settings(tree: SceneTree) -> Dictionary:
	# I test pubblici restano riproducibili senza configurazioni personali della macchina.
	var runner: Script = tree.get_script()
	if runner != null and runner.resource_path.begins_with("res://tests/") and not "--with-home" in OS.get_cmdline_user_args():
		return {}
	if not FileAccess.file_exists("res://local/home_departure.json"):
		return {}
	var result: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://local/home_departure.json"))
	return result if result is Dictionary and result.get("enabled", false) else {}

static func resolve(data: Dictionary, config: Dictionary) -> Dictionary:
	if config.is_empty():
		return {}
	var trento_points: Array = []
	for road: Dictionary in data.roads:
		if road.name == "Via Trento":
			trento_points.append_array(road.points)
	for road: Dictionary in data.roads:
		if road.name != str(config.get("corner_street", "")):
			continue
		for p: Array in road.points:
			if p in trento_points:
				var result := config.duplicate(true)
				var offset: Array = config.get("gate_offset_from_corner", [0, 0])
				if offset.size() != 2 or not data.nodes.has(str(config.get("public_join_node", ""))):
					return {}
				result["origin"] = [float(p[0]) + float(offset[0]), float(p[1]) + float(offset[1])]
				return result
	return {}

static func path_to(data: Dictionary, start: String, goal: String) -> Array:
	var adjacency: Dictionary = {}
	for edge: Array in data.edges:
		if not adjacency.has(edge[0]):
			adjacency[edge[0]] = []
		adjacency[edge[0]].append(edge[1])
	var costs := {start: 0.0}
	var previous: Dictionary = {}
	var queue: Array = [start]
	while not queue.is_empty():
		queue.sort_custom(func(a: String, b: String) -> bool: return costs[a] < costs[b])
		var current: String = queue.pop_front()
		if current == goal:
			var path: Array = [goal]
			while path[0] != start:
				path.push_front(previous[path[0]])
			return path
		var a := Vector2(data.nodes[current][0], data.nodes[current][1])
		for other: String in adjacency.get(current, []):
			var b := Vector2(data.nodes[other][0], data.nodes[other][1])
			var cost: float = costs[current] + a.distance_to(b)
			if cost < float(costs.get(other, INF)):
				costs[other] = cost
				previous[other] = current
				if not queue.has(other):
					queue.append(other)
	return []

static func attach_route(data: Dictionary, config: Dictionary) -> bool:
	var path := path_to(data, str(config.public_join_node), str(data.route[0]))
	if path.is_empty():
		return false
	var gate := Vector2(config.origin[0], config.origin[1])
	var street := Vector2.INF
	for road: Dictionary in data.roads:
		if road.name != "Via Trento" or not road.drivable:
			continue
		for i in range(road.points.size() - 1):
			var a := Vector2(road.points[i][0], road.points[i][1])
			var b := Vector2(road.points[i + 1][0], road.points[i + 1][1])
			var p := Geometry2D.get_closest_point_to_segment(gate, a, b)
			if p.distance_squared_to(gate) < street.distance_squared_to(gate):
				street = p
	if not is_finite(street.x) or street.distance_to(gate) > 20.0:
		return false
	var inside := Basis(Vector3.UP, deg_to_rad(float(config.get("yaw_degrees", 0)))) * Vector3(0, 0, SPAWN_DEPTH)
	data.nodes["home_spawn"] = [gate.x + inside.x, gate.y + inside.z]
	data.nodes["home_street"] = [street.x, street.y]
	# Raccordo privato dichiarato, solo in memoria: nessun falso arco OSM distribuito.
	data.route = ["home_spawn", "home_street"] + path.slice(0, path.size() - 1) + data.route
	data.metadata["local_home_departure"] = true
	return true

func _ready() -> void:
	name = "CasaApollo"
	batch.winter = winter
	house()
	street_front()
	garden()
	lane()
	apartment_block()
	warehouse()
	girl_house()
	box(Vector3(1.0, -0.082, 7.0), Vector3(7.6, 0.03, 14.0), Color.WHITE, false, "trento_paving")
	box(Vector3(1.0, -0.079, -0.4), Vector3(7.6, 0.025, 0.8), Color.WHITE, false, "trento_paving")
	var details := Node3D.new()
	details.name = "DettagliCasa"
	add_child(details)
	batch.flush(details)
	make_leaf(-2.6, 1.0)
	make_leaf(2.6, -1.0)
	if str(settings.get("house_number", "")) != "":
		var label := G.label(self, str(settings.house_number), Vector3(2.6, 1.7, -0.29), 32)
		label.rotation.y = PI
		label.pixel_size = 0.006
		label.outline_size = 0
		label.modulate = Color("49483f")

func box(pos: Vector3, size: Vector3, color: Color, solid: bool = false, look: String = "plain") -> void:
	batch.add("box", pos, size, color, 0.0, look)
	if solid:
		var body := StaticBody3D.new()
		body.position = pos
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		body.add_child(collision)
		add_child(body)

## Elemento di facciata: `offset` nel riferimento della parete, -z verso l'esterno.
func facade_box(origin: Vector3, yaw: float, offset: Vector3, size: Vector3, color: Color, look: String = "plain") -> void:
	batch.add("box", origin + Basis(Vector3.UP, yaw) * offset, size, color, yaw, look)

func beam(a: Vector3, b: Vector3, thickness: float, color: Color, target_batch: RefCounted = null) -> void:
	if target_batch == null:
		target_batch = batch
	var direction := b - a
	var basis := Basis(Quaternion(Vector3.UP, direction.normalized())).scaled_local(Vector3(thickness, direction.length(), thickness))
	target_batch.add_transform("cylinder", Transform3D(basis, (a + b) * 0.5), color, "metal")

func house() -> void:
	# Timpano giallo sulla strada; fronte pesca/arancio caldo con balcone bianco e scala sul cortile.
	var yellow_front := Color("ebd18f")
	box(Vector3(HOUSE_X0 + HOUSE_W * 0.5, 3.3, HOUSE_Z0 + HOUSE_D * 0.5), Vector3(HOUSE_W, 6.6, HOUSE_D), plaster, true)
	box(Vector3(HOUSE_X0 + HOUSE_W * 0.5, 3.3, HOUSE_Z0 - 0.03), Vector3(HOUSE_W + 0.02, 6.6, 0.06), yellow_front)
	# Lesena d'angolo gialla con risega e capitello sotto gronda, come a sinistra nella foto.
	box(Vector3(HOUSE_X0 + 0.22, 3.25, HOUSE_Z0 + 0.12), Vector3(0.52, 6.5, 0.42), yellow_front)
	box(Vector3(HOUSE_X0 + 0.22, 5.15, HOUSE_Z0 + 0.14), Vector3(0.60, 0.14, 0.50), yellow_front.lightened(0.12))
	for item in [[Vector3(HOUSE_X0 - 0.04, 0.4, HOUSE_Z0 + HOUSE_D * 0.5), Vector3(0.1, 0.8, HOUSE_D)], [Vector3(HOUSE_X0 + HOUSE_W * 0.5, 0.4, HOUSE_Z0 - 0.08), Vector3(HOUSE_W, 0.8, 0.1)]]:
		box(item[0], item[1], Color("dfd5be"), false, "stone")
	var street := Vector3(0, 0, HOUSE_Z0)
	for x in [8.4, 13.6]:
		window(street + Vector3(x, 4.7, 0), 0.0, 1.6)
		window(street + Vector3(x, 1.95, 0), 0.0, 1.35)
	window(street + Vector3(HOUSE_X0 + HOUSE_W * 0.5, 7.7, 0), 0.0, 0.7, 0.7)
	# Fronte sul cortile: porta-finestre con persiane scure al piano del balcone, finestre con inferriata sotto.
	var court := Vector3(HOUSE_X0, 0, 0)
	for z in [2.6, 6.9, 10.8]:
		window(court + Vector3(0, 4.55, z), PI * 0.5, 2.1)
	# Applique esterna bianca sopra la porta-finestra d'angolo del balcone, visibile nella foto.
	box(Vector3(HOUSE_X0 - 0.08, 5.45, 2.25), Vector3(0.16, 0.10, 0.12), Color("3c3835"), false, "metal")
	batch.add("sphere", Vector3(HOUSE_X0 - 0.20, 5.38, 2.25), Vector3(0.22, 0.16, 0.22), Color("fff2c6"), 0.0, "glow")
	for z in [2.1, 6.9, 10.8]:
		window(court + Vector3(0, 1.9, z), PI * 0.5, 1.3)
		# Inferriata/mensola in ferro battuto alle finestre del piano terra.
		for bar in 5:
			beam(Vector3(HOUSE_X0 - 0.16, 1.28, z - 0.44 + bar * 0.22), Vector3(HOUSE_X0 - 0.16, 2.52, z - 0.44 + bar * 0.22), 0.018, IRON)
	door(court + Vector3(0, 0, 4.3), PI * 0.5)
	for z in [3.5, 9.5]:
		window(Vector3(HOUSE_X0 + HOUSE_W, 4.6, z), -PI * 0.5, 1.6)
	# Pluviale con gomito sull'angolo giallo/arancio e braccioli metallici.
	for x in [HOUSE_X0 - 0.06, HOUSE_X0 + HOUSE_W + 0.06]:
		batch.add("cylinder", Vector3(x, 3.3, HOUSE_Z0 - 0.08), Vector3(0.095, 6.6, 0.095), Color("8a7660"), 0.0, "metal")
		for y in [1.2, 3.2, 5.2]:
			box(Vector3(x, y, HOUSE_Z0 - 0.08), Vector3(0.14, 0.05, 0.14), Color("5e5042"), false, "metal")
	beam(Vector3(HOUSE_X0 - 0.82, 6.05, HOUSE_Z0 + 0.05), Vector3(HOUSE_X0 - 0.06, 5.55, HOUSE_Z0 - 0.08), 0.085, Color("8a7660"))
	# Fronte opposto, visto dal vicolo: finestra al piano, porta e finestra al piano terra.
	var back := HOUSE_Z0 + HOUSE_D
	window(Vector3(HOUSE_X0 + 2.6, 4.7, back), PI, 1.5)
	window(Vector3(HOUSE_X0 + 2.6, 1.9, back), PI, 1.3)
	door(Vector3(HOUSE_X0 + 7.0, 0, back), PI)
	window(Vector3(HOUSE_X0 + HOUSE_W * 0.5, 7.7, back), PI, 0.7, 0.7)
	balcony()
	roof()

## Balcone bianco con mensole sagomate a gradoni, parapetto in muratura d'angolo e scala esterna.
func balcony() -> void:
	var edge := HOUSE_X0 - 1.35
	var z1 := HOUSE_Z0 + HOUSE_D
	var white_wall := Color("f4f3ef")
	var white_shade := Color("e6e4dc")
	# Soletta bianca del balcone lungo con gocciolatoio.
	box(Vector3(HOUSE_X0 - 0.675, 3.3, (HOUSE_Z0 + z1) * 0.5), Vector3(1.35, 0.22, z1 - HOUSE_Z0), white_wall)
	box(Vector3(HOUSE_X0 - 0.69, 3.17, (HOUSE_Z0 + z1) * 0.5), Vector3(1.39, 0.05, z1 - HOUSE_Z0 + 0.04), white_shade)
	# Mensole bianche sagomate a gradoni sotto il balcone, come nella foto.
	for z in [HOUSE_Z0 + 0.35, 2.35, 4.9, 8.9, z1 - 0.4]:
		box(Vector3(HOUSE_X0 - 0.55, 3.04, z), Vector3(1.10, 0.24, 0.22), white_wall)
		box(Vector3(HOUSE_X0 - 0.38, 2.84, z), Vector3(0.76, 0.22, 0.22), white_shade)
		box(Vector3(HOUSE_X0 - 0.22, 2.66, z), Vector3(0.44, 0.18, 0.22), white_shade)
	# Parapetto pieno in muratura bianca all'angolo verso Via Trento (fino a z = 2.15), come nella foto.
	var corner_len := 1.65
	box(Vector3(edge + 0.07, 3.96, HOUSE_Z0 + corner_len * 0.5), Vector3(0.14, 1.12, corner_len), white_wall)
	box(Vector3(HOUSE_X0 - 0.675, 3.96, HOUSE_Z0 + 0.07), Vector3(1.35, 1.12, 0.14), white_wall)
	box(Vector3(edge + 0.07, 4.54, HOUSE_Z0 + corner_len * 0.5), Vector3(0.20, 0.06, corner_len + 0.06), white_shade)
	box(Vector3(HOUSE_X0 - 0.675, 4.54, HOUSE_Z0 + 0.07), Vector3(1.40, 0.06, 0.20), white_shade)
	# Ringhiera con pannello decorativo scuro sul tratto tra il parapetto bianco e la scala.
	balcony_railing(Vector3(edge + 0.06, 3.41, HOUSE_Z0 + corner_len), Vector3(edge + 0.06, 3.41, STAIR_TOP + 0.3), true)
	box(Vector3(edge + 0.06, 3.95, 8.0), Vector3(0.12, 1.1, 1.6), white_wall)
	balcony_railing(Vector3(edge + 0.06, 3.41, STAIR_TOP + 0.3), Vector3(edge + 0.06, 3.41, 7.2), false)
	balcony_railing(Vector3(edge + 0.06, 3.41, 8.8), Vector3(edge + 0.06, 3.41, z1 - 0.06), false)
	# Pianerottolo e rampa fuori dal balcone, liberi dalla corsa delle ante.
	var stair_x := edge - 0.58
	box(Vector3(stair_x, 3.3, (HOUSE_Z0 + corner_len + STAIR_TOP + 0.3) * 0.5), Vector3(1.16, 0.22, STAIR_TOP + 0.3 - HOUSE_Z0 - corner_len), white_wall)
	box(Vector3(stair_x, 1.6, HOUSE_Z0 + corner_len + 0.15), Vector3(0.28, 3.2, 0.28), white_shade, true)
	balcony_railing(Vector3(edge - 1.12, 3.41, HOUSE_Z0 + corner_len), Vector3(edge - 1.12, 3.41, STAIR_TOP + 0.3), true)
	balcony_railing(Vector3(edge - 1.12, 3.41, HOUSE_Z0 + corner_len), Vector3(edge, 3.41, HOUSE_Z0 + corner_len), false)
	# Gradini bianchi con profilo a mensola sagomata sotto la rampa, come nella foto.
	for step in STAIR_STEPS:
		var h := (STAIR_STEPS - step) * 0.255
		var z: float = STAIR_TOP + 0.3 + (step + 0.5) * 0.39
		box(Vector3(stair_x, h - 0.12, z), Vector3(1.16, 0.25, 0.40), white_wall)
		box(Vector3(stair_x, h - 0.30, z - 0.08), Vector3(1.12, 0.18, 0.26), white_shade)
		beam(Vector3(edge - 1.12, h, z), Vector3(edge - 1.12, h + 0.96, z), 0.028, Color("d8dad6"))
		if step % 2 == 0:
			beam(Vector3(edge - 1.12, h + 0.12, z - 0.16), Vector3(edge - 1.12, h + 0.82, z + 0.16), 0.02, Color("666866"))
	var bottom := STAIR_TOP + 0.3 + STAIR_STEPS * 0.39
	var run := Vector3(0, -STAIR_STEPS * 0.255, bottom - (STAIR_TOP + 0.3))
	var slab := Basis(Vector3.RIGHT, -atan2(run.y, run.z)).scaled_local(Vector3(1.14, 0.18, run.length()))
	batch.add_transform("box", Transform3D(slab, Vector3(stair_x, STAIR_STEPS * 0.127 - 0.28, (STAIR_TOP + 0.3 + bottom) * 0.5)), white_shade)
	# Ingombro fisico unico della rampa, senza muro visibile.
	var blocker := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.16, 1.8, bottom - (STAIR_TOP + 0.3))
	collision.shape = shape
	blocker.position = Vector3(stair_x, 0.9, (STAIR_TOP + 0.3 + bottom) * 0.5)
	blocker.add_child(collision)
	add_child(blocker)
	beam(Vector3(edge - 1.12, 1.2, bottom), Vector3(edge - 1.12, 4.37, STAIR_TOP + 0.3), 0.048, Color("dfe1dd"))
	beam(Vector3(edge - 1.12, 0.35, bottom), Vector3(edge - 1.12, 3.52, STAIR_TOP + 0.3), 0.032, Color("dfe1dd"))
	for z in [4.5, 6.2, 10.0, 12.0]:
		box(Vector3(edge + 0.2, 3.62, z), Vector3(0.22, 0.2, 0.5), Color("a96545"))
		batch.add("blob", Vector3(edge + 0.1, 3.7, z), Vector3(0.55, 0.55, 0.6), Color("c94a86"), z, "petals")

func balcony_railing(a: Vector3, b: Vector3, ornate_dark_panel: bool = false) -> void:
	var rail_col := Color("dcded9")
	var length := a.distance_to(b)
	for y in [0.10, 0.92, 1.02]:
		beam(a + Vector3.UP * y, b + Vector3.UP * y, 0.036, rail_col)
	var bars := maxi(2, ceili(length / 0.15))
	for i in bars:
		var p := a.lerp(b, float(i) / maxi(1, bars - 1))
		beam(p, p + Vector3.UP * 1.02, 0.022, rail_col)
	if ornate_dark_panel and length > 0.8:
		var mid := (a + b) * 0.5 + Vector3.UP * 0.50
		box(mid, Vector3(0.04, 0.64, length * 0.68), Color("3d3f42"), false, "metal")
		for d in [-0.22, 0.22]:
			var ring := Basis(Vector3.RIGHT, PI * 0.25).scaled_local(Vector3(0.05, 0.26, 0.26))
			batch.add_transform("box", Transform3D(ring, mid + (b - a).normalized() * (d * length)), Color("55585c"), "metal")

## Finestra con cornice, persiane brune a lamelle e davanzale; `yaw` orienta la parete.
func window(wall: Vector3, yaw: float, h: float, w: float = 1.25) -> void:
	var pos := wall + Basis(Vector3.UP, yaw) * Vector3(0, 0, -0.1)
	facade_box(pos, yaw, Vector3.ZERO, Vector3(w + 0.25, h + 0.2, 0.12), Color("68473b"))
	facade_box(pos, yaw, Vector3(0, 0, -0.08), Vector3(w, h, 0.08), Color("384b52"), "window")
	facade_box(pos, yaw, Vector3(0, -h * 0.5 - 0.12, -0.1), Vector3(w + 0.4, 0.07, 0.26), Color("e8e4d8"))
	if w < 1.0:
		return
	for side in [-1.0, 1.0]:
		facade_box(pos, yaw, Vector3(side * (w * 0.5 + 0.34), 0, -0.08), Vector3(0.48, h + 0.18, 0.12), Color("4f362b"), "shutter")
	facade_box(pos, yaw, Vector3(0, 0, -0.14), Vector3(0.065, h, 0.04), Color("5c4235"))
	facade_box(pos, yaw, Vector3(0, 0.15, -0.14), Vector3(w, 0.05, 0.04), Color("5c4235"))

func door(base: Vector3, yaw: float, w: float = 1.1, h: float = 2.2) -> void:
	facade_box(base, yaw, Vector3(0, h * 0.5 + 0.06, -0.02), Vector3(w + 0.24, h + 0.12, 0.12), Color("e3dfd2"))
	facade_box(base, yaw, Vector3(0, h * 0.5, -0.09), Vector3(w, h, 0.08), Color("593d2f"), "shutter")
	facade_box(base, yaw, Vector3(w * 0.3, h * 0.47, -0.15), Vector3(0.12, 0.04, 0.05), Color("c8b27a"), "metal")

func roof() -> void:
	var tiles := SurfaceTool.new()
	var gables := SurfaceTool.new()
	tiles.begin(Mesh.PRIMITIVE_TRIANGLES)
	gables.begin(Mesh.PRIMITIVE_TRIANGLES)
	tiles.set_color(Color("94644c"))
	gables.set_color(plaster)
	var middle := HOUSE_X0 + HOUSE_W * 0.5
	var slope := 2.8 / (HOUSE_W * 0.5)
	var wood_dark := Color("432b1f")
	var gutter_col := Color("594338")
	# Falde ampie come nella foto: colmo parallelo al fianco, timpano sulla strada.
	gable_roof(tiles, gables, Vector2(middle, HOUSE_Z0 + HOUSE_D * 0.5), HOUSE_W, HOUSE_D, 6.6, 9.4, true, 0.95)
	for side in [-1.0, 1.0]:
		var x: float = middle + side * (HOUSE_W * 0.5 + 0.95)
		var eave_y := 6.6 - 0.95 * slope - 0.08
		box(Vector3(x, eave_y, HOUSE_Z0 + HOUSE_D * 0.5), Vector3(0.08, 0.24, HOUSE_D + 1.9), wood_dark)
		# Grondaia metallica lungo il bordo della falda.
		batch.add("cylinder", Vector3(x + side * 0.08, eave_y - 0.04, HOUSE_Z0 + HOUSE_D * 0.5), Vector3(0.11, HOUSE_D + 1.95, 0.11), gutter_col, 0.0, "metal")
		# Travetti in legno scuro a vista sotto lo sporto di gronda, ben visibili nella foto.
		var rafter_len := Vector2(0.95, 0.95 * slope).length()
		var rafter_tilt: float = atan2(0.95 * slope, 0.95) * float(side)
		var rafter_basis := Basis(Vector3.FORWARD, rafter_tilt).scaled_local(Vector3(rafter_len, 0.13, 0.11))
		for r in 17:
			var rz := HOUSE_Z0 - 0.6 + r * ((HOUSE_D + 1.2) / 16.0)
			var rx: float = middle + float(side) * (HOUSE_W * 0.5 + 0.46)
			var ry := 6.6 - 0.46 * slope - 0.12
			batch.add_transform("box", Transform3D(rafter_basis, Vector3(rx, ry, rz)), wood_dark)
	# Timpano giallo verso la strada, sopra il colore del corpo.
	gables.set_color(Color("ebd18f"))
	Meshes.triangle(gables, Vector3(HOUSE_X0, 6.6, HOUSE_Z0 - 0.04), Vector3(HOUSE_X0 + HOUSE_W, 6.6, HOUSE_Z0 - 0.04), Vector3(middle, 9.4, HOUSE_Z0 - 0.04), Vector3.FORWARD)
	gables.set_color(plaster)
	# Abbaino sulla falda del cortile, con il suo piccolo timpano.
	var front := HOUSE_X0 + 1.6
	var roof_at := 6.6 + 1.6 * slope
	box(Vector3(front + 1.4, roof_at + 0.55, 6.9), Vector3(2.8, 1.8, 2.6), plaster)
	window(Vector3(front, roof_at + 0.45, 6.9), PI * 0.5, 0.95, 1.0)
	for side in [-1.0, 1.0]:
		var eave := Vector3(front - 0.35, roof_at + 1.35, 6.9 + side * 1.75)
		var ridge := Vector3(front - 0.35, roof_at + 1.95, 6.9)
		var back := Vector3(4.25, 0, 0)
		Meshes.triangle(tiles, eave, ridge, ridge + back, Vector3(0, 1, side), [Vector2(0, 0), Vector2(0, 1.85), Vector2(4.25, 1.85)])
		Meshes.triangle(tiles, eave, ridge + back, eave + back, Vector3(0, 1, side), [Vector2(0, 0), Vector2(4.25, 1.85), Vector2(4.25, 0)])
	Meshes.triangle(gables, Vector3(front, roof_at + 1.45, 5.6), Vector3(front, roof_at + 1.9, 6.9), Vector3(front, roof_at + 1.45, 8.2), Vector3.LEFT)
	for item in [[Vector3(middle - 2.2, 9.1, HOUSE_Z0 + 1.6), 1.8], [Vector3(middle + 2.0, 9.0, HOUSE_Z0 + 8.4), 1.6]]:
		box(item[0], Vector3(0.55, item[1], 0.55), Color("dcc9a7"), false, "stone")
		box(item[0] + Vector3.UP * (item[1] * 0.5 + 0.08), Vector3(0.8, 0.12, 0.8), Color("8f6d55"))
	for item in [[tiles, Materials.roofs(winter), "CoppiCasa"], [gables, Materials.walls(), "TimpaniCasa"]]:
		var mesh := MeshInstance3D.new()
		mesh.name = item[2]
		mesh.mesh = item[0].commit()
		mesh.material_override = item[1]
		add_child(mesh)

## Tetto a capanna su pianta rettangolare; colmo lungo z oppure lungo x, con sottogronda scuro.
func gable_roof(tiles: SurfaceTool, gables: SurfaceTool, center: Vector2, across: float, along: float, wall: float, ridge: float, along_z: bool, overhang: float = 0.4) -> void:
	var half := across * 0.5
	var drop := (ridge - wall) / half * overhang
	var at := func(u: float, y: float, v: float) -> Vector3:
		return Vector3(center.x + u, y, center.y + v) if along_z else Vector3(center.x + v, y, center.y + u)
	var length := along + overhang * 2.0
	var slope := Vector2(half + overhang, ridge - wall + drop).length()
	for side in [-1.0, 1.0]:
		var v0: float = -along * 0.5 - overhang
		var v1: float = along * 0.5 + overhang
		var e0: Vector3 = at.call(side * (half + overhang), wall - drop, v0)
		var e1: Vector3 = at.call(side * (half + overhang), wall - drop, v1)
		var r0: Vector3 = at.call(0.0, ridge, v0)
		var r1: Vector3 = at.call(0.0, ridge, v1)
		var outward: Vector3 = at.call(side, 1.0, 0.0) - at.call(0.0, 0.0, 0.0)
		tiles.set_color(Color("94644c"))
		Meshes.triangle(tiles, e0, e1, r1, outward, [Vector2(0, 0), Vector2(length, 0), Vector2(length, slope)])
		Meshes.triangle(tiles, e0, r1, r0, outward, [Vector2(0, 0), Vector2(length, slope), Vector2(0, slope)])
		# Sottogronda in legno scuro visibile dal basso.
		var w0: Vector3 = at.call(side * half, wall, v0)
		var w1: Vector3 = at.call(side * half, wall, v1)
		tiles.set_color(Color("452d20"))
		Meshes.triangle(tiles, w0, e0, e1, Vector3.DOWN, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
		Meshes.triangle(tiles, w0, e1, w1, Vector3.DOWN, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	tiles.set_color(Color("94644c"))
	for end in [-1.0, 1.0]:
		var v: float = end * along * 0.5
		var outward: Vector3 = at.call(0.0, 0.0, end) - at.call(0.0, 0.0, 0.0)
		Meshes.triangle(gables, at.call(-half, wall, v), at.call(half, wall, v), at.call(0.0, ridge, v), outward)

## Fronte su Via Trento: muretto giallo a sinistra, portale in mattoni del cancelletto pedonale con
## architrave bianco, campata con verde, palo del segnale stradale, cancello carraio e recinzione.
func street_front() -> void:
	var brick_col := Color("b85c3c")
	var cap_col := Color("ece5d5")
	var wall_yellow := Color("edd79a")
	var plinth_white := Color("f2efe6")
	# Muro pieno giallo/crema all'estrema sinistra (tra la casa e il cancelletto pedonale), come nella foto.
	box(Vector3(5.05, 1.08, 0), Vector3(0.95, 2.16, 0.34), wall_yellow, true)
	box(Vector3(5.05, 0.36, -0.02), Vector3(0.96, 0.72, 0.36), plinth_white)
	box(Vector3(5.05, 2.19, 0), Vector3(1.02, 0.07, 0.42), Color("b56445"))
	# Targhetta bianca del numero civico sul muro giallo a sinistra del cancelletto.
	box(Vector3(4.82, 1.62, -0.18), Vector3(0.24, 0.17, 0.03), Color("f7f7f5"))
	# Pilastri in mattoni rossi a vista con copertina in pietra chiara.
	for x in [4.46, 3.64, 2.6, -2.6, -7.6, -12.6, -17.6]:
		box(Vector3(x, 1.12, 0), Vector3(0.46, 2.24, 0.48), brick_col, true, "stone")
		box(Vector3(x, 2.28, 0), Vector3(0.58, 0.09, 0.60), cap_col)
	# Architrave/pensilina bianca sopra i due pilastri del cancelletto pedonale, come nella foto.
	box(Vector3(4.05, 2.33, 0), Vector3(1.48, 0.11, 0.66), cap_col)
	# Spalla interna bianca accanto al cancelletto pedonale.
	box(Vector3(3.84, 1.10, 0.12), Vector3(0.14, 2.20, 0.32), plinth_white)
	# Cancelletto pedonale in ferro tra i pilastri x = 4.46 e x = 3.64.
	var ped_a := 3.87
	var ped_b := 4.23
	for y in [0.14, 0.52, 1.12, 1.98]:
		beam(Vector3(ped_a, y, 0), Vector3(ped_b, y, 0), 0.035, IRON)
	for i in 5:
		var x := lerpf(ped_a, ped_b, (i + 0.5) / 5.0)
		beam(Vector3(x, 0.06, 0), Vector3(x, 2.08, 0), 0.022, IRON)
		batch.add("cone", Vector3(x, 2.14, 0), Vector3(0.048, 0.12, 0.048), IRON, 0.0, "metal")
	# Campata di recinzione tra il cancelletto pedonale (3.64) e il pilastro del carraio (2.6), con siepe.
	fence_panel(Vector3(3.41, 0, 0), Vector3(2.83, 0, 0), 0.62, 1.42, IRON)
	batch.add("blob", Vector3(3.15, 1.25, 0.45), Vector3(1.15, 1.35, 0.95), Color("4f7835"), 0.4, "foliage")
	batch.add("blob", Vector3(3.12, 0.85, 0.22), Vector3(0.95, 0.90, 0.65), Color("648f42"), 1.1, "foliage")
	# Palo metallico del segnale stradale davanti al pilastro sinistro del cancello + chiusino sul marciapiede.
	var pole_x := 2.95
	var pole_z := -0.58
	batch.add("cylinder", Vector3(pole_x, 1.72, pole_z), Vector3(0.065, 3.44, 0.065), Color("b8bdbc"), 0.0, "metal")
	batch.add("cylinder", Vector3(pole_x, 3.12, pole_z), Vector3(0.04, 0.62, 0.62), Color("7a7e7d"), PI * 0.5, "metal")
	box(Vector3(pole_x - 0.34, -0.068, pole_z - 0.12), Vector3(0.38, 0.015, 0.38), Color("6e5243"), false, "metal")
	# Campate di recinzione del giardino a destra del cancello carraio.
	var posts := [-2.6, -7.6, -12.6, -17.6]
	for i in range(posts.size() - 1):
		fence_panel(Vector3(posts[i] - 0.23, 0, 0), Vector3(posts[i + 1] + 0.23, 0, 0), 0.58, 1.42, IRON)
	# Marciapiede in autobloccanti rosati lungo tutto il fronte casa con cordolo in pietra.
	box(Vector3(-0.8, -0.080, -0.85), Vector3(35.2, 0.026, 1.5), Color.WHITE, false, "trento_paving")
	box(Vector3(-0.8, -0.055, -1.62), Vector3(35.2, 0.06, 0.18), Color("c7c3b5"), false, "stone")

func garden() -> void:
	# Palme e alberi del giardino a destra del cancello, come nella foto.
	palm(Vector3(-5.2, 0, 3.1), 5.2)
	palm(Vector3(-12.5, 0, 2.6), 8.5)
	utility_pole(Vector3(-8.4, 0, 0.45), Vector3(HOUSE_X0 - 0.2, 6.1, HOUSE_Z0 + 0.2))
	for p in [Vector3(-16.5, 0, 6.5), Vector3(-8.2, 0, 8.2), Vector3(-12.8, 0, 6.0)]:
		batch.add("trunk", p + Vector3.UP * 1.6, Vector3(0.34, 3.2, 0.34), Color("6e5a45"), 0.0, "bark")
		batch.add("blob", p + Vector3.UP * 4.5, Vector3(4.8, 3.8, 4.6), Color("486936"), p.x, "foliage")
	for p in [Vector3(-3.8, 0.85, 1.2), Vector3(-6.2, 0.9, 1.3), Vector3(-9.4, 0.85, 1.4), Vector3(-14.6, 0.8, 1.5), Vector3(-16.8, 0.9, 2.5), Vector3(-3.6, 0.8, 11.0)]:
		batch.add("blob", p, Vector3(2.1, 1.55, 1.7), Color("4a6d38"), p.x, "foliage")

## Vicolo di ghiaia davanti al cancello di Apollo, con cancello scuro aperto e palo dei cavi.
func lane() -> void:
	var length := LANE_Z0 - LANE_Z1
	box(Vector3((LANE_X0 + LANE_X1) * 0.5, -0.08, (LANE_Z0 + LANE_Z1) * 0.5), Vector3(LANE_X1 - LANE_X0, 0.03, length), Color("a69f8f"),
		false, "paving" if winter else "plain")
	box(Vector3(-2.9, 1.0, LANE_Z0 - 0.5), Vector3(0.9, 2.0, 0.4), Color("b5b2a8"), true)
	for x in [LANE_X0 + 0.1, LANE_X1 - 0.1]:
		box(Vector3(x, 1.2, LANE_Z0 - 0.5), Vector3(0.14, 2.4, 0.14), IRON, true, "metal")
		fence_panel(Vector3(x, 0, LANE_Z0 - 0.5), Vector3(x, 0, LANE_Z0 - 2.9), 0.0, 1.9, IRON)
	utility_pole(Vector3(3.3, 0, LANE_Z0 + 0.4), Vector3(0.1, 5.6, LANE_Z1))

## Palazzo a sinistra del vicolo: mattoni rossi, fasce crema, balconi con ringhiera scura.
func apartment_block() -> void:
	var cx := -11.9
	var front := -12.0
	var width := 19.0
	var cream := Color("e9e2c8")
	box(Vector3(cx, 2.1, -23.0), Vector3(width + 0.04, 4.2, 22.04), Color("dcd8cc"), true, "stone")
	box(Vector3(cx, 11.7, -23.0), Vector3(width, 15.0, 22.0), Color("9a4a3a"), true, "stone")
	for i in 4:
		var bay := cx - width * 0.5 + 2.4 + i * 4.75
		box(Vector3(bay, 11.7, front + 0.04), Vector3(3.0, 15.0, 0.08), cream)
		for floor_index in 5:
			var y := 4.2 + floor_index * 3.0
			box(Vector3(bay - 0.6, y + 0.1, front + 0.65), Vector3(2.6, 0.2, 1.3), cream)
			box(Vector3(bay - 0.6, y + 0.65, front + 1.28), Vector3(2.6, 0.9, 0.05), Color("34384a"), false, "metal")
			beam(Vector3(bay - 1.9, y + 1.12, front + 1.28), Vector3(bay + 0.7, y + 1.12, front + 1.28), 0.05, Color("2a2e3c"))
			window(Vector3(bay + 0.95, y + 1.4, front), PI, 1.5, 0.9)
		window(Vector3(bay + 0.2, 2.0, front), PI, 1.2, 1.3)
	door(Vector3(cx - 6.0, 0, front), PI, 1.3, 2.4)
	for floor_index in 5:
		window(Vector3(LANE_X0, 5.6 + floor_index * 3.0, -14.5), -PI * 0.5, 1.2, 0.6)
	box(Vector3(cx, 19.4, -23.0), Vector3(width + 0.6, 0.4, 22.6), cream, false, "snow_roof" if winter else "plain")
	box(Vector3(cx, 20.0, front - 0.2), Vector3(width + 0.6, 0.8, 0.06), Color("34384a"))
	box(Vector3(cx + 4.0, 20.6, -26.0), Vector3(5.0, 1.6, 5.0), cream)
	# Cancello scorrevole bianco davanti allo zoccolo, verso il vicolo.
	fence_panel(Vector3(-8.2, 0, front + 0.7), Vector3(-3.4, 0, front + 0.7), 0.0, 1.9, Color("e6e6e2"))

## Capannone rosso a destra del vicolo, con portone di assi e tetto piatto.
func warehouse() -> void:
	box(Vector3(7.0, 3.1, -23.0), Vector3(6.8, 6.2, 22.0), Color("a8362e"), true, "stone")
	box(Vector3(7.0, 6.3, -23.0), Vector3(7.2, 0.25, 22.6), Color("cfc8b8"), false, "snow_roof" if winter else "plain")
	box(Vector3(8.4, 2.2, -11.94), Vector3(3.4, 4.4, 0.1), Color("7c6a55"), false, "shutter")
	box(Vector3(5.2, 1.7, -11.9), Vector3(3.0, 3.4, 0.15), Color("d7d1bf"))
	for z in [-16.0, -21.0]:
		window(Vector3(3.6, 3.6, z), PI * 0.5, 1.0, 0.9)
	# Nastro bianco e rosso lungo il bordo del vicolo.
	for z in [-14.0, -19.0, -24.0, -28.0]:
		box(Vector3(3.3, 0.8, z), Vector3(0.08, 1.6, 0.08), Color("7a6a58"))
	for i in 3:
		beam(Vector3(3.3, 0.5 + i * 0.4, -14.0), Vector3(3.3, 0.5 + i * 0.4, -28.0), 0.03, Color("d8392c") if i % 2 == 0 else Color("f2f2f2"))

## Casa della bambina in fondo al vicolo: due piani arancioni, timpano verso la strada, annesso basso.
func girl_house() -> void:
	var cz := LANE_Z1 - 4.0
	var tone := Color("e3996a")
	box(Vector3(0.1, 2.8, cz), Vector3(6.4, 5.6, 8.0), tone, true)
	box(Vector3(0.1, 0.5, cz), Vector3(6.5, 1.0, 8.1), Color("e9d6a2"), false, "stone")
	box(Vector3(0.1, 2.85, cz), Vector3(6.5, 0.15, 8.1), Color("f0e6d0"))
	window(Vector3(-1.2, 4.2, LANE_Z1), PI, 1.1, 1.0)
	window(Vector3(-1.2, 1.9, LANE_Z1), PI, 1.2, 1.0)
	door(Vector3(1.4, 0, LANE_Z1), PI, 1.0, 2.1)
	box(Vector3(5.0, 1.6, cz + 1.3), Vector3(3.6, 3.2, 5.4), Color("d98c64"), true)
	box(Vector3(5.0, 3.3, cz + 1.3), Vector3(3.8, 0.15, 5.6), Color("8a5a46"), false, "snow_roof" if winter else "plain")
	var tiles := SurfaceTool.new()
	var gables := SurfaceTool.new()
	tiles.begin(Mesh.PRIMITIVE_TRIANGLES)
	gables.begin(Mesh.PRIMITIVE_TRIANGLES)
	tiles.set_color(Color("94644c"))
	gables.set_color(tone)
	gable_roof(tiles, gables, Vector2(0.1, cz), 6.4, 8.0, 5.6, 7.7, true, 0.6)
	for item in [[tiles, Materials.roofs(winter), "CoppiCasaBambina"], [gables, Materials.walls(), "TimpaniCasaBambina"]]:
		var mesh := MeshInstance3D.new()
		mesh.name = item[2]
		mesh.mesh = item[0].commit()
		mesh.material_override = item[1]
		add_child(mesh)

func fence_panel(a: Vector3, b: Vector3, base: float = 0.5, height: float = 1.6, color: Color = RAIL) -> void:
	var middle := (a + b) * 0.5
	var length := a.distance_to(b)
	var horizontal_x := absf(b.x - a.x) > absf(b.z - a.z)
	if base > 0:
		var body_size := Vector3(length, base, 0.30) if horizontal_x else Vector3(0.30, base, length)
		box(middle + Vector3.UP * base * 0.5, body_size, Color("ebe1c5"), true)
		var sill_size := Vector3(length + 0.04, 0.07, 0.36) if horizontal_x else Vector3(0.36, 0.07, length + 0.04)
		box(middle + Vector3.UP * (base + 0.03), sill_size, Color("b86142"), false, "stone")
	for y in [base + 0.12, base + height - 0.12]:
		beam(a + Vector3.UP * y, b + Vector3.UP * y, 0.045, color)
	for i in ceili(length / 0.16):
		var p := a.lerp(b, float(i) / maxi(1, ceili(length / 0.16) - 1))
		beam(p + Vector3.UP * base, p + Vector3.UP * (base + height), 0.026, color)
		batch.add("cone", p + Vector3.UP * (base + height + 0.05), Vector3(0.055, 0.14, 0.055), color, 0.0, "metal")

## Anta in ferro battuto grigio antracite con fascia inferiore piena, greca decorativa, riccioli e cimasa ad arco.
func make_leaf(hinge_x: float, sign_side: float) -> void:
	var body := AnimatableBody3D.new()
	body.name = "AntaSinistra" if sign_side > 0 else "AntaDestra"
	body.position.x = hinge_x
	body.sync_to_physics = false
	add_child(body)
	var gate_batch = Batch.new()
	var w := 2.58
	var gate_iron := Color("555759")
	var top := func(p: float) -> float: return 1.76 + 0.36 * sin(PI * 0.5 * p / w)
	# Montanti verticali laterali dell'anta e fascia bassa in lamiera con greca decorativa, come nella foto.
	gate_batch.add("box", Vector3(sign_side * 0.04, 0.92, 0), Vector3(0.05, 1.72, 0.05), gate_iron, 0.0, "metal")
	gate_batch.add("box", Vector3(sign_side * (w - 0.03), 1.08, 0), Vector3(0.05, 2.02, 0.05), gate_iron, 0.0, "metal")
	gate_batch.add("box", Vector3(sign_side * w * 0.5, 0.22, 0), Vector3(w - 0.04, 0.22, 0.035), gate_iron.darkened(0.08), 0.0, "metal")
	for y in [0.11, 0.34, 0.54, 1.18]:
		gate_batch.add("box", Vector3(sign_side * w * 0.5, y, 0), Vector3(w, 0.048, 0.048), gate_iron, 0.0, "metal")
	# Greca a rombi nella fascia bassa (tra y = 0.34 e y = 0.54) e anelli nella fascia centrale.
	for k in 10:
		var rx := sign_side * (0.16 + k * 0.25)
		var diamond := Basis(Vector3.FORWARD, PI * 0.25).scaled_local(Vector3(0.13, 0.13, 0.03))
		gate_batch.add_transform("box", Transform3D(diamond, Vector3(rx, 0.44, 0)), gate_iron, "metal")
	for i in 8:
		var p0 := w * i / 8.0
		var p1 := w * (i + 1) / 8.0
		beam(Vector3(sign_side * p0, top.call(p0) - 0.14, 0), Vector3(sign_side * p1, top.call(p1) - 0.14, 0), 0.048, gate_iron, gate_batch)
		beam(Vector3(sign_side * p0, top.call(p0) - 0.32, 0), Vector3(sign_side * p1, top.call(p1) - 0.32, 0), 0.034, gate_iron, gate_batch)
	for i in 19:
		var p := 0.08 + i * 0.134
		var h: float = top.call(p)
		gate_batch.add("box", Vector3(sign_side * p, h * 0.5 + 0.05, 0), Vector3(0.024, h - 0.1, 0.024), gate_iron, 0.0, "metal")
		gate_batch.add("cone", Vector3(sign_side * p, h + 0.04, 0), Vector3(0.06, 0.16, 0.06), gate_iron.lightened(0.08), 0.0, "metal")
		if i % 3 == 1:
			# Riccioli decorativi sotto la cimasa e al centro delle aste.
			var ring := Basis(Vector3.FORWARD, PI * 0.25).scaled_local(Vector3(0.16, 0.16, 0.03))
			gate_batch.add_transform("box", Transform3D(ring, Vector3(sign_side * p, h - 0.23, 0)), gate_iron, "metal")
			gate_batch.add_transform("box", Transform3D(ring, Vector3(sign_side * p, 1.18, 0)), gate_iron, "metal")
	gate_batch.flush(body)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(w, 2.0, 0.14)
	collision.shape = shape
	collision.position = Vector3(sign_side * w * 0.5, 1.05, 0)
	body.add_child(collision)
	leaves.append(body)

func palm(pos: Vector3, height: float) -> void:
	# Palma a ventaglio (Trachycarpus): tronco fibroso ad anelli, chioma folta e tondeggiante.
	batch.add("trunk", pos + Vector3.UP * height * 0.5, Vector3(0.52, height, 0.52), Color("6b543e"))
	for ring in floori(height / 0.28):
		batch.add("cylinder", pos + Vector3.UP * (0.25 + ring * 0.28), Vector3(0.58, 0.11, 0.58), Color("564331"))
	var fronds := SurfaceTool.new()
	fronds.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 36:
		var angle := float(i) * 2.399
		var direction := Vector3(cos(angle), 0, sin(angle))
		var side := Vector3(-direction.z, 0, direction.x)
		var layer := i % 3
		var stem := pos + Vector3.UP * (height - 0.15 + (i % 5) * 0.11)
		var base := stem + direction * 0.42 + Vector3.UP * (0.62 if layer == 0 else (0.22 if layer == 1 else -0.05))
		beam(stem, base, 0.04, Color("747c48"))
		var tip := base + direction * (0.85 if layer == 0 else 1.22) + Vector3.UP * (0.48 if layer == 0 else (0.05 if layer == 1 else -0.58))
		fronds.set_color(Color("64873e") if i % 2 == 0 else Color("486e32"))
		for rib in 15:
			var spread := (rib - 7) * 0.16
			var edge := tip + side * spread - direction * absf(spread) * 0.42
			Meshes.triangle(fronds, base, edge, edge + side * 0.21, Vector3.UP)
	var mesh := MeshInstance3D.new()
	mesh.name = "PalmaGiardino"
	mesh.mesh = fronds.commit()
	var leaves_material := StandardMaterial3D.new()
	leaves_material.vertex_color_use_as_albedo = true
	leaves_material.vertex_color_is_srgb = true
	leaves_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaves_material.roughness = 0.82
	mesh.material_override = leaves_material
	add_child(mesh)

## Palo dei cavi leggermente inclinato con isolatori e doppia linea verso la casa, come nella foto.
func utility_pole(pos: Vector3, top: Vector3) -> void:
	var tilt := Basis(Vector3.FORWARD, 0.08).scaled_local(Vector3(0.26, 8.0, 0.26))
	batch.add_transform("trunk", Transform3D(tilt, pos + Vector3(-0.32, 3.95, 0)), Color("8c8478"))
	var pole_top := pos + Vector3(-0.62, 7.65, 0)
	box(pole_top + Vector3(0, -0.1, 0), Vector3(0.08, 0.45, 0.35), Color("4a4d4c"), false, "metal")
	beam(pole_top, top, 0.018, Color("262729"))
	beam(pole_top - Vector3.UP * 0.32, top - Vector3.UP * 0.45, 0.016, Color("262729"))
	beam(pole_top - Vector3.UP * 0.15, Vector3(pos.x - 6.5, 8.8, pos.z - 5.5), 0.015, Color("262729"))

func _physics_process(delta: float) -> void:
	if not automatic:
		return
	var requested := 0.0
	if is_instance_valid(vehicle):
		var local_pos := to_local(vehicle.global_position)
		if Vector2(local_pos.x, local_pos.z).length() < 15.0:
			requested = 1.0
	opening = move_toward(opening, requested, delta / 1.2)
	for i in leaves.size():
		leaves[i].rotation.y = deg_to_rad(-92.0 if i == 0 else 92.0) * smoothstep(0.0, 1.0, opening)

func world_outline() -> PackedVector2Array:
	var result := PackedVector2Array()
	for p in property_outline:
		var global := to_global(Vector3(p.x, 0, p.y))
		result.append(Vector2(global.x, global.z))
	return result

func lane_world_outline() -> PackedVector2Array:
	var result := PackedVector2Array()
	for p in lane_outline:
		var global := to_global(Vector3(p.x, 0, p.y))
		result.append(Vector2(global.x, global.z))
	return result

func replaces(id: int) -> bool:
	for value in settings.get("replace_buildings", []):
		if int(value) == id:
			return true
	return false
