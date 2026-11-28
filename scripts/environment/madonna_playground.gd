extends RefCounted
## Area giochi dalle fotografie: recinto in legno sul perimetro OSM e castello rosso/arancio.
const G = preload("res://scripts/utilities/geometry.gd")
const Batch = preload("res://scripts/environment/town_batch.gd")
const Meshes = preload("res://scripts/utilities/meshes.gd")
const Materials = preload("res://scripts/utilities/materials.gd")
const RED := Color("be4936")
const ORANGE := Color("dd7736")
const WOOD := Color("73604c")
var batch = Batch.new()

func box(p: Vector3, size: Vector3, color: Color, look: String = "plain") -> void:
	batch.add("box", p, size, color, 0.0, look)

func build(park: Node3D) -> void:
	var world: Node3D = park.get_parent()
	var outline := PackedVector2Array()
	for ll: Array in park.park_data.outline_lat_lon:
		var p: Vector3 = world.geo(ll[0], ll[1]) - park.position
		outline.append(Vector2(p.x, p.z))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var indices := Geometry2D.triangulate_polygon(outline)
	for i in range(0, indices.size(), 3):
		var points: Array[Vector3] = []
		for k in 3:
			var p := outline[indices[i + k]]
			points.append(Vector3(p.x, -0.035, p.y))
		Meshes.triangle(surface, points[0], points[1], points[2], Vector3.UP)
	var floor_mesh := G.mesh(park, surface.commit(), Vector3.ZERO, Color("a7a28b"))
	floor_mesh.name = "AreaGiochiFoto"
	floor_mesh.material_override = Materials.paving(Color("a9a28d"), 0.22)
	for i in outline.size():
		var a := Vector3(outline[i].x, 0, outline[i].y)
		var next := outline[(i + 1) % outline.size()]
		var b := Vector3(next.x, 0, next.y)
		var length := a.distance_to(b)
		var yaw := atan2(-(b.z - a.z), b.x - a.x)
		batch.add("box", (a + b) * 0.5 + Vector3.UP * 0.10, Vector3(length, 0.26, 0.24), Color("a59b87"), yaw)
		for y in [0.42, 0.90]:
			batch.add("box", (a + b) * 0.5 + Vector3.UP * y, Vector3(length, 0.075, 0.065), WOOD, yaw)
		var count := ceili(length / 0.18)
		for k in count:
			var p := a.lerp(b, (k + 0.5) / count)
			batch.add("box", p + Vector3.UP * 0.68, Vector3(0.08, 1.02, 0.065), WOOD.lightened((k % 3) * 0.035), yaw)
		# Collider continuo separato dalle stecche, per evitare centinaia di corpi fisici.
		var fence := G.box(park, (a + b) * 0.5 + Vector3.UP * 0.6, Vector3(length, 1.2, 0.16), WOOD, true)
		fence.rotation.y = yaw
		fence.hide()
	# Due torrette e ponte con parapetti rossi, come nelle viste della piazza.
	for z in [-4.5, 0.0]:
		for x in [-1.7, 0.1]:
			for dz in [-0.9, 0.9]:
				box(Vector3(x, 1.6, z + dz), Vector3(0.12, 3.2, 0.12), WOOD)
		box(Vector3(-0.8, 1.6, z), Vector3(2.05, 0.18, 2.05), Color("b7794c"))
		for side in [-1.0, 1.0]:
			box(Vector3(-0.8 + side * 0.94, 2.16, z), Vector3(0.10, 1.0, 1.5), RED, "paint")
			for dz in [-0.5, 0.0, 0.5]:
				box(Vector3(-0.8 + side * 1.0, 2.16, z + dz), Vector3(0.025, 0.58, 0.13), Color("e6bd81"))
		for k in 7:
			box(Vector3(-1.73 + k * 0.31, 3.1 + (k % 2) * 0.11, z - 0.95), Vector3(0.26, 0.42, 0.10), RED, "paint")
	box(Vector3(-0.8, 1.63, -2.25), Vector3(1.25, 0.12, 2.8), Color("ba8654"))
	for x in [-1.48, -0.12]:
		box(Vector3(x, 2.13, -2.25), Vector3(0.08, 0.90, 2.8), RED, "paint")
	# Scivolo aperto arancione, pedana e sponde inclinate.
	var slide_basis := Basis(Vector3.RIGHT, 0.44)
	batch.add_transform("box", Transform3D(slide_basis.scaled_local(Vector3(1.1, 0.10, 3.5)), Vector3(-0.8, 0.94, 2.4)), ORANGE, "paint")
	for x in [-1.38, -0.22]:
		batch.add_transform("box", Transform3D(slide_basis.scaled_local(Vector3(0.09, 0.24, 3.5)), Vector3(x, 1.05, 2.4)), RED, "paint")
	for i in 6:
		box(Vector3(-0.8, 0.18 + i * 0.25, -6.6 + i * 0.21), Vector3(1.25, 0.09, 0.3), RED)
	# Tubo da attraversare sotto al castello; anelli e parete tondeggiante arancione.
	var tube_basis := Basis(Vector3.RIGHT, PI * 0.5)
	for i in 16:
		var angle := TAU * i / 16
		var pos := Vector3(-0.8 + cos(angle) * 0.65, 0.78 + sin(angle) * 0.65, -2.3)
		batch.add_transform("box", Transform3D((tube_basis * Basis(Vector3.UP, angle + PI * 0.5)).scaled_local(Vector3(0.26, 2.1, 0.08)), pos), ORANGE, "paint")
	# Altalena in metallo zincato con traversa rossa, collocata nella parte larga del recinto.
	for x in [3.0, 7.0]:
		for sign_z in [-1.0, 1.0]:
			batch.tube(Vector3(x, 0.0, 7 + sign_z * 1.2), Vector3(x, 2.65, 7), 0.11, Color("a4ada6"))
	batch.tube(Vector3(2.8, 2.65, 7), Vector3(7.2, 2.65, 7), 0.13, RED)
	park.swing = Node3D.new()
	park.swing.position = Vector3(5, 2.57, 7)
	park.add_child(park.swing)
	for x in [-0.45, 0.45]:
		G.cylinder(park.swing, Vector3(x, -0.95, 0), 0.014, 1.9, Color("bac0b9"))
	G.box(park.swing, Vector3(0, -1.9, 0), Vector3(1.05, 0.12, 0.48), Color("424948"))
	park.seesaw = Node3D.new()
	park.add_child(park.seesaw)
	# Panchina in legno presso il recinto, senza attrezzature inventate sul piazzale.
	for z in [-10.0, -9.7, -9.4]:
		box(Vector3(0, 0.48, z), Vector3(2.6, 0.075, 0.22), WOOD)
	for x in [-1.0, 1.0]:
		box(Vector3(x, 0.23, -9.7), Vector3(0.10, 0.46, 0.60), Color("515b51"))
	batch.flush(park)
