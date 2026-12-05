extends RefCounted
## Piazza Madonna dalle viste stradali e dalla vista aerea fornite dall'utente.
## Sagome e viabilità OSM; disposizione del verde e misure verticali stimate dalle fotografie.
const G = preload("res://scripts/utilities/geometry.gd")
const Meshes = preload("res://scripts/utilities/meshes.gd")
const Materials = preload("res://scripts/utilities/materials.gd")
const Sanctuary = preload("res://scripts/environment/madonna_sanctuary.gd")
const CHURCH := 215468969
const APARTMENTS := [215469008, 215469040]
const CONTEXT := [CHURCH, 215469008, 215469040]
var plaza := PackedVector2Array()
var church_outline := PackedVector2Array()
var context_outlines: Array[PackedVector2Array] = []
var stats := {"apartments": 0, "balconies": 0, "trees": 0, "lamps": 0, "sanctuary": false}

func prepare(data: Dictionary, town: RefCounted) -> void:
	# Limiti sui quattro assi stradali: Via Riviera, lato nord, lato est e Via Brandizzo.
	var road_boundary := PackedVector2Array([Vector2(629.672, -301.116), Vector2(726.895, -375.995), Vector2(758.456, -366.232), Vector2(711.459, -234.977)])
	var inset := Geometry2D.offset_polygon(road_boundary, -5.4)
	if not inset.is_empty():
		plaza = inset[0]
		town.reserved_frontages.append(plaza)
	for building: Dictionary in data.buildings:
		if not int(building.id) in CONTEXT:
			continue
		var outline := PackedVector2Array()
		for xy: Array in building.outline:
			outline.append(Vector2(xy[0], xy[1]))
		outline.remove_at(outline.size() - 1)
		context_outlines.append(outline)
		if int(building.id) == CHURCH:
			church_outline = outline

func expand_bounds(bounds: AABB) -> AABB:
	for outline in context_outlines:
		for p in outline:
			bounds = bounds.expand(Vector3(p.x - 18, 0, p.y - 18))
			bounds = bounds.expand(Vector3(p.x + 18, 0, p.y + 18))
	return bounds

func height(id: int) -> float:
	if id == CHURCH:
		return 8.4
	if id in APARTMENTS:
		return 21.0
	return -1.0

func facade(town: RefCounted, outline: PackedVector2Array, building: Dictionary, h: float) -> bool:
	var id := int(building.id)
	if id == CHURCH:
		# I volumi della navata e il collider conservano l'impronta: i dettagli sono aggiunti dal santuario.
		return true
	if not id in APARTMENTS:
		return false
	var orientation := 0.0
	for i in outline.size():
		orientation += outline[i].cross(outline[(i + 1) % outline.size()])
	orientation = 1.0 if orientation > 0.0 else -1.0
	var rail := Color("8ea6a8") if id == 215469008 else Color("aeb6ae")
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var length := a.distance_to(b)
		if length < 2.0:
			continue
		var tangent := Vector3(b.x - a.x, 0, b.y - a.y).normalized()
		var normal := Vector3(tangent.z, 0, -tangent.x) * orientation
		var yaw := atan2(-tangent.z, tangent.x)
		var middle := Vector3((a.x + b.x) * 0.5, 0, (a.y + b.y) * 0.5)
		town.box(middle + Vector3.UP * h * 0.5 + normal * 0.04, Vector3(length, h, 0.08), Color("b1876b"), yaw, "piazza_brick")
		town.box(middle + Vector3.UP * 1.5 + normal * 0.12, Vector3(length, 3.0, 0.18), Color("969c91"), yaw)
		var columns := maxi(1, floori(length / 3.5))
		var balconies: bool = length > 8.0 and (normal.x < -0.6 or normal.z > 0.7)
		for k in columns:
			var along := (k + 0.5) * length / columns - length * 0.5
			var p := middle + tangent * along
			# Negozi arretrati e pilastri grigi al piano strada, senza insegne commerciali inventate.
			town.box(p + Vector3.UP * 1.40 + normal * 0.23, Vector3(length / columns - 0.35, 2.45, 0.08), Color("65716b"), yaw, "roller")
			town.box(p + tangent * (length / columns * 0.5 - 0.12) + Vector3.UP * 1.55 + normal * 0.35, Vector3(0.24, 3.1, 0.45), Color("b2b6aa"), yaw)
			for level in 6:
				var y := 4.05 + level * 2.73
				town.box(p + Vector3.UP * y + normal * 0.14, Vector3(1.45, 1.82, 0.12), Color("dadace"), yaw)
				town.box(p + Vector3.UP * y + normal * 0.22, Vector3(1.30, 1.68, 0.06), Color("81969d"), yaw, "window")
				town.box(p + Vector3.UP * (y + 0.43) + normal * 0.26, Vector3(1.32, 0.78, 0.04), Color("d6d4c8"), yaw, "roller")
				if balconies and (k + level * 3) % 5 == 0:
					town.box(p + Vector3.UP * (y - 0.05) + normal * 1.03, Vector3(2.15, 2.15, 0.035), Color.WHITE, yaw, "piazza_awning")
		if balconies:
			for level in 6:
				var y := 2.93 + level * 2.73
				town.box(middle + Vector3.UP * y + normal * 0.65, Vector3(length + 0.10, 0.15, 1.45), Color("c9cbbf"), yaw)
				for rail_y in [0.18, 0.98]:
					town.box(middle + Vector3.UP * (y + rail_y) + normal * 1.36, Vector3(length, 0.055, 0.055), rail, yaw, "metal")
				for k in ceili(length / 0.22):
					town.box(middle + tangent * (-length * 0.5 + k * 0.22) + Vector3.UP * (y + 0.55) + normal * 1.36, Vector3(0.025, 0.82, 0.025), rail, yaw, "metal")
				stats.balconies += 1
		town.box(middle + Vector3.UP * (h - 0.05) + normal * 0.20, Vector3(length + 0.15, 0.25, 0.50), Color("bac0b4"), yaw)
	stats.apartments += 1
	return true

func ground(parent: Node3D, name: String, outline: PackedVector2Array, y: float, material: Material) -> void:
	var indices := Geometry2D.triangulate_polygon(outline)
	if indices.is_empty():
		return
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, indices.size(), 3):
		var vertices: Array[Vector3] = []
		for j in 3:
			var p := outline[indices[i + j]]
			vertices.append(Vector3(p.x, y, p.y))
		Meshes.triangle(surface, vertices[0], vertices[1], vertices[2], Vector3.UP)
	var node := G.mesh(parent, surface.commit(), Vector3.ZERO, Color.WHITE)
	node.name = name
	node.material_override = material

func tree(town: RefCounted, pos: Vector3, burgundy: bool, seed_value: int) -> void:
	var leaves := Color("513e41") if burgundy else Color("748d59")
	town.batch.add("trunk", pos + Vector3.UP * 1.9, Vector3(0.40, 3.8, 0.40), Color("7f7963"), 0.0, "bark")
	for side in [-1.0, 1.0]:
		town.batch.tube(pos + Vector3.UP * 2.5, pos + Vector3(side * 1.35, 4.5, 0.45), 0.16, Color("7f7963"), "bark")
	town.batch.add("blob", pos + Vector3.UP * 5.45, Vector3(5.2, 4.5, 5.2), leaves, seed_value, "foliage")
	for i in 8:
		var angle := TAU * i / 8 + seed_value * 0.71
		var offset := Vector3(cos(angle) * 1.9, 5.75 + sin(i * 2.1) * 0.7, sin(angle) * 1.9)
		town.batch.add("blob", pos + offset, Vector3(3.3, 3.0, 3.2), leaves.lightened((i % 3) * 0.025), i + seed_value, "foliage")
	town.cylinder(pos + Vector3.DOWN * 0.035, 2.2, 0.08, Color("94937d"))
	stats.trees += 1

func add(world: Node3D, bounds: AABB) -> void:
	if church_outline.is_empty() or not bounds.has_point(Vector3(675.7, 0, -292.4)):
		return
	var root := Node3D.new()
	root.name = "PiazzaMadonnaDelleGrazie"
	world.add_child(root)
	ground(root, "Autobloccanti", plaza, -0.055, Materials.snow_cover(Materials.SNOW_PAVING) if world.christmas_mode else Materials.shader("madonna_paving.gdshader"))
	var island := Geometry2D.offset_polygon(church_outline, 1.35)
	if not island.is_empty():
		ground(root, "AiuolaSantuario", island[0], -0.040, Materials.snow_cover() if world.christmas_mode else Materials.shader("ground.gdshader", {"grass_light": Color("75845d"), "grass_dark": Color("57684c"), "flowers": 0.0}))
	Sanctuary.new().build(world, church_outline)
	stats.sanctuary = true
	var town: RefCounted = world.town
	# Filari visibili nella vista aerea; centro della piazza lasciato aperto.
	var positions := [Vector2(659, -313), Vector2(673, -325), Vector2(689, -340), Vector2(705, -354), Vector2(723, -359), Vector2(742, -345), Vector2(735, -326), Vector2(727, -308), Vector2(715, -291), Vector2(709, -274), Vector2(706, -253), Vector2(685, -285), Vector2(688, -302)]
	for i in positions.size():
		var p: Vector2 = positions[i]
		if not Geometry2D.is_point_in_polygon(p, plaza):
			continue
		tree(town, Vector3(p.x, 0, p.y), i in [8, 9, 10], i)
	# Siepi basse intorno alla chiesa e sul lato lungo dell'area giochi.
	for i in 14:
		var p := Vector3(681, 0.35, -291) + Vector3(-0.48, 0, 0.88) * (i * 0.55 - 3.5)
		town.batch.add("blob", p, Vector3(0.95, 0.8, 0.85), Color("697b4c"), i, "foliage")
	for p: Vector2 in [Vector2(647, -304), Vector2(675, -319), Vector2(697, -345), Vector2(731, -339), Vector2(723, -315), Vector2(705, -285), Vector2(706, -250)]:
		var base := Vector3(p.x, 0, p.y)
		town.cylinder(base + Vector3.UP * 3.1, 0.10, 6.2, Color("a8b0a6"), "metal")
		town.batch.add("cone", base + Vector3.UP * 6.2, Vector3(0.65, 0.25, 0.65), Color("46554c"))
		town.lamp_lens(base + Vector3.UP * 5.95, Vector3(0.27, 0.38, 0.27))
		stats.lamps += 1
	# Dissuasori chiari all'imbocco pedonale, mantenuti fuori dalle strade.
	for x in [654.5, 658.5, 662.5]:
		town.cylinder(Vector3(x, 0.29, -313), 0.36, 0.62, Color("d0cbb5"))
		town.cylinder(Vector3(x, 0.62, -313), 0.42, 0.06, Color("c3af73"), "metal")
	# Segni degli stalli sul lato della piazza; i veicoli fermi restano gestiti dall'impostazione esistente.
	var t := Vector3(0.336, 0, -0.942)
	var n := Vector3(-t.z, 0, t.x)
	var start := Vector3(722.5, -0.042, -291.0)
	for i in 15:
		var p := start + t * (i * 3.2)
		if Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), plaza):
			town.batch.tube(p - n * 0.8, p + n * 3.5 + t * 1.4, 0.045, Color("d7d3bf"), "plain")
	# L'area giochi è visibile anche attraversando la città, oltre che nella gita dedicata.
	if world.park_id != "madonna":
		var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map/parks.json"))
		var park := Node3D.new()
		park.set_script(load("res://scripts/environment/playground.gd"))
		park.park_data = catalog.parks[0]
		park.position = world.geo(park.park_data.lat, park.park_data.lon)
		world.add_child(park)
