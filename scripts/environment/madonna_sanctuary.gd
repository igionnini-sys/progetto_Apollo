extends RefCounted
## Santuario dalle viste stradali: portico, cimasa, campanile con quadranti e cupola in rame.
## Dimensioni verticali e decorazioni stimate; nessuna fotografia incorporata.
const G = preload("res://scripts/utilities/geometry.gd")
const Meshes = preload("res://scripts/utilities/meshes.gd")
const Materials = preload("res://scripts/utilities/materials.gd")
const WHITE := Color("dfded3")
const TRIM := Color("c9c5b7")
const DARK := Color("3c4846")
const COPPER := Color("628c79")
var origin := Vector3.ZERO
var tangent := Vector3.ZERO
var normal := Vector3.ZERO
var yaw := 0.0
var town: RefCounted
var root: Node3D

func p(x: float, y: float, out: float = 0.0) -> Vector3:
	return origin + tangent * x + normal * out + Vector3.UP * y

func box(x: float, y: float, out: float, size: Vector3, color: Color = WHITE, look: String = "plain") -> void:
	town.box(p(x, y, out), size, color, yaw, look)

func tube(a: Vector3, b: Vector3, diameter: float, color: Color = TRIM) -> void:
	town.batch.tube(a, b, diameter, color, "plain")

func mesh_node(name: String, builder: SurfaceTool, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = name
	node.mesh = builder.commit()
	node.material_override = material
	root.add_child(node)
	node.global_transform = Transform3D.IDENTITY
	return node

func build(world: Node3D, outline: PackedVector2Array) -> void:
	town = world.town
	# Il segmento corto occidentale è la facciata; l'abside poligonale rimane sull'impronta OSM.
	origin = Vector3((outline[0].x + outline[1].x) * 0.5, 0, (outline[0].y + outline[1].y) * 0.5)
	tangent = Vector3(outline[1].x - outline[0].x, 0, outline[1].y - outline[0].y).normalized()
	normal = Vector3(-tangent.z, 0, tangent.x)
	yaw = atan2(-tangent.z, tangent.x)
	root = Node3D.new()
	root.name = "SantuarioMadonnaDelleGrazie"
	root.position = origin
	root.set_meta("osm_way", 215468969)
	world.add_child(root)
	# Portico a tre archi, aperto in profondità davanti alla parete della navata.
	for x in [-2.85, 0.0, 2.85]:
		town.batch.add("arch_frame", p(x, 1.75, 2.25), Vector3(2.85, 3.5, 0.48), WHITE, yaw)
		town.batch.add("arch_fill", p(x, 1.65, 0.18), Vector3(2.20, 3.15, 0.06), Color("585b51"), yaw)
		for bar in 11:
			box(x - 0.90 + bar * 0.18, 1.35, 2.34, Vector3(0.018, 2.5, 0.025), Color("626d61"), "metal")
		for y in [0.45, 1.05, 2.3]:
			box(x, y, 2.34, Vector3(1.95, 0.035, 0.035), Color("626d61"), "metal")
	for x in [-4.2, -1.42, 1.42, 4.2]:
		box(x, 1.60, 2.18, Vector3(0.34, 3.2, 0.52))
		box(x, 0.22, 2.25, Vector3(0.48, 0.44, 0.64), TRIM)
		box(x, 3.30, 2.25, Vector3(0.53, 0.18, 0.68), TRIM)
	for y in [3.45, 3.68, 3.90]:
		box(0, y, 1.15, Vector3(9.05, 0.14, 3.15), TRIM.lightened(0.12))
	box(0, 4.08, 1.15, Vector3(9.05, 0.32, 3.05))
	for x in [-4.1, -2.05, 0.0, 2.05, 4.1]:
		urn(p(x, 4.4, 2.3), 0.55)
	# Lesene, marcapiano e nicchie affrescate dell'ordine superiore.
	for x in [-4.12, -1.2, 1.2, 4.12]:
		box(x, 6.45, 0.14, Vector3(0.23, 4.65, 0.22))
		box(x, 4.35, 0.22, Vector3(0.35, 0.18, 0.32), TRIM)
		box(x, 8.52, 0.25, Vector3(0.38, 0.22, 0.38), TRIM)
	for y in [8.65, 8.82, 9.02]:
		box(0, y, 0.18, Vector3(8.9, 0.12, 0.42), TRIM.lightened(0.12))
	ellipse(p(0, 6.80, 0.22), Vector3(1.95, 2.75, 0.07), TRIM)
	ellipse(p(0, 6.80, 0.30), Vector3(1.62, 2.40, 0.04), Color("53645e"))
	for x in [-0.45, 0.0, 0.45]:
		box(x, 6.80, 0.35, Vector3(0.045, 2.15, 0.05), Color("d7d5c8"))
	for y in [6.25, 6.90, 7.45]:
		box(0, y, 0.35, Vector3(1.45, 0.045, 0.05), Color("d7d5c8"))
	for x in [-2.55, 2.55]:
		town.batch.add("arch_frame", p(x, 6.70, 0.20), Vector3(1.55, 2.65, 0.15), TRIM, yaw)
		town.batch.add("arch_fill", p(x, 6.70, 0.17), Vector3(1.28, 2.35, 0.06), Color("8f9a86"), yaw)
		fresco(x, 6.65, 0.25, 0.72)
	crest()
	roofs(outline)
	# Corpo laterale basso con finestra tonda e coppi.
	box(4.6, 2.05, -10.0, Vector3(2.3, 4.10, 13.5))
	for out in [-4.0, -10.0]:
		town.batch.add("box", p(4.34, 6.20, out), Vector3(0.08, 1.85, 1.00), Color("646f62"), yaw)
		for y in [5.45, 6.18, 6.90]:
			box(4.39, y, out, Vector3(0.06, 0.035, 1.02), TRIM)
	var side_yaw := yaw + PI * 0.5
	town.batch.add("sphere", p(5.79, 3.05, -4.0), Vector3(0.95, 0.95, 0.05), Color("7e8770"), side_yaw)
	for out in [-4.0, -16.0]:
		box(5.78, 2.12, out, Vector3(0.16, 4.25, 0.20), TRIM)
	bell_tower()
	town.stats.landmarks += 1

func ellipse(pos: Vector3, size: Vector3, color: Color) -> void:
	town.batch.add("sphere", pos, size, color, yaw)

func urn(pos: Vector3, size: float) -> void:
	town.cylinder(pos, size * 0.55, size * 0.65, Color("a57a54"))
	town.sphere(pos + Vector3.UP * size * 0.40, Vector3(0.7, 0.65, 0.7) * size, Color("ad8059"))
	town.cylinder(pos + Vector3.UP * size * 0.78, size * 0.50, size * 0.15, TRIM)

func fresco(x: float, y: float, out: float, size: float) -> void:
	ellipse(p(x, y + size * 0.45, out), Vector3(0.65, 0.70, 0.015) * size, Color("d7ba7b"))
	ellipse(p(x, y + size * 0.45, out + 0.015), Vector3(0.38, 0.46, 0.015) * size, Color("c4a48a"))
	ellipse(p(x, y - size * 0.30, out + 0.01), Vector3(0.9, 1.3, 0.018) * size, Color("8b7772"))
	ellipse(p(x - size * 0.23, y - size * 0.10, out + 0.025), Vector3(0.38, 0.65, 0.012) * size, Color("c6b19a"))

func crest() -> void:
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 80:
		var a := -4.4 + i * 8.8 / 80
		var b := -4.4 + (i + 1) * 8.8 / 80
		var ya := crest_height(a)
		var yb := crest_height(b)
		Meshes.triangle(builder, p(a, 8.90, 0.16), p(b, 8.90, 0.16), p(b, yb, 0.16), normal)
		Meshes.triangle(builder, p(a, 8.90, 0.16), p(b, yb, 0.16), p(a, ya, 0.16), normal)
		tube(p(a, ya, 0.23), p(b, yb, 0.23), 0.16)
		tube(p(a, ya - 0.22, 0.25), p(b, yb - 0.22, 0.25), 0.075, WHITE)
	var material := Materials.plastic(WHITE, 0.90).duplicate() as StandardMaterial3D
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh_node("CimasaCurva", builder, material)
	fresco(0, 10.15, 0.25, 0.90)
	for x in [-4.15, 0.0, 4.15]:
		var y := crest_height(x)
		box(x, y + 0.15, 0.1, Vector3(0.42, 0.35, 0.46), TRIM)
		town.sphere(p(x, y + 0.43, 0.1), Vector3.ONE * 0.28, Color("6f8170"))
		tube(p(x, y + 0.50, 0.1), p(x, y + 1.05, 0.1), 0.035, DARK)
		tube(p(x - 0.16, y + 0.84, 0.1), p(x + 0.16, y + 0.84, 0.1), 0.028, DARK)

func crest_height(x: float) -> float:
	return 9.10 + 2.15 * exp(-x * x / 1.6) + 0.57 * exp(-pow(absf(x) - 2.45, 2) / 0.40)

func roofs(outline: PackedVector2Array) -> void:
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.set_color(Color("9d6b51"))
	for side in [-1.0, 1.0]:
		var a := p(side * 4.60, 8.48, 0.10)
		var b := p(side * 4.60, 8.48, -16.3)
		var c := p(0, 10.0, -16.3)
		var d := p(0, 10.0, 0.10)
		Meshes.triangle(builder, a, b, c, Vector3.UP, [Vector2(0, 0), Vector2(16.4, 0), Vector2(16.4, 4.8)])
		Meshes.triangle(builder, a, c, d, Vector3.UP, [Vector2(0, 0), Vector2(16.4, 4.8), Vector2(0, 4.8)])
	for i in range(2, 10):
		var a := Vector3(outline[i].x, 8.47, outline[i].y)
		var b := Vector3(outline[i + 1].x, 8.47, outline[i + 1].y)
		Meshes.triangle(builder, a, b, p(0, 9.50, -16.3), Vector3.UP, [Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(0, 4)])
	var a := p(4.15, 5.7, -3.0)
	var b := p(4.15, 5.7, -17.0)
	var c := p(6.05, 4.4, -17.0)
	var d := p(6.05, 4.4, -3.0)
	Meshes.triangle(builder, a, b, c, Vector3.UP, [Vector2.ZERO, Vector2(14, 0), Vector2(14, 2.3)])
	Meshes.triangle(builder, a, c, d, Vector3.UP, [Vector2.ZERO, Vector2(14, 2.3), Vector2(0, 2.3)])
	mesh_node("CoppiSantuario", builder, Materials.roofs(town.batch.winter))
	var gables := SurfaceTool.new()
	gables.begin(Mesh.PRIMITIVE_TRIANGLES)
	for out in [0.05, -16.3]:
		Meshes.triangle(gables, p(-4.3, 8.35, out), p(4.3, 8.35, out), p(0, 10.0, out), normal if out > 0 else -normal)
	mesh_node("TimpaniNavata", gables, Materials.plastic(WHITE, 0.90))

func bell_tower() -> void:
	var center := p(4.05, 0, -15.4)
	root.set_meta("tower_center", center)
	# Fusto intonacato con riquadri ciechi e cornicioni fortemente aggettanti.
	town.box(center + Vector3.UP * 7.35, Vector3(3.15, 14.7, 3.15), WHITE, yaw)
	for y in [0.2, 5.6, 12.8, 14.75, 18.1, 21.6]:
		town.box(center + Vector3.UP * y, Vector3(3.65, 0.26, 3.65), TRIM, yaw)
		town.box(center + Vector3.UP * (y + 0.21), Vector3(3.88, 0.12, 3.88), WHITE, yaw)
	town.box(center + Vector3.UP * 16.0, Vector3(3.2, 3.2, 3.2), WHITE, yaw)
	for turn in 4:
		var face_yaw := yaw + turn * PI * 0.5
		var out := Basis(Vector3.UP, face_yaw) * Vector3.BACK
		var across := Basis(Vector3.UP, face_yaw) * Vector3.RIGHT
		for y in [3.2, 9.2]:
			town.box(center + out * 1.60 + Vector3.UP * y, Vector3(2.45, 4.2, 0.04), Color("d2d0c4"), face_yaw)
		# Quadrante sotto la cella campanaria, su tutti e quattro i lati.
		var clock := center + out * 1.65 + Vector3.UP * 16.15
		town.batch.add("sphere", clock, Vector3(2.0, 2.0, 0.07), DARK, face_yaw)
		town.batch.add("sphere", clock + out * 0.04, Vector3(1.85, 1.85, 0.05), Color("e9e6d9"), face_yaw)
		for i in 12:
			var angle := TAU * i / 12
			var direction := across * sin(angle) + Vector3.UP * cos(angle)
			tube(clock + out * 0.08 + direction * 0.70, clock + out * 0.08 + direction * 0.84, 0.045, DARK)
		tube(clock + out * 0.10, clock + out * 0.10 + across * -0.52 + Vector3.UP * 0.30, 0.055, DARK)
		tube(clock + out * 0.10, clock + out * 0.10 + across * 0.21 + Vector3.UP * 0.72, 0.035, DARK)
		# Archi aperti con campana visibile; il fondo scuro rimane arretrato.
		town.batch.add("arch_frame", center + out * 1.52 + Vector3.UP * 19.85, Vector3(3.25, 3.3, 0.35), WHITE, face_yaw)
		for sign_x in [-1.0, 1.0]:
			town.box(center + out * 1.40 + across * sign_x * 1.27 + Vector3.UP * 19.6, Vector3(0.30, 2.8, 0.32), TRIM, face_yaw)
		var bell := center + out * 0.50 + Vector3.UP * 19.6
		town.cylinder(bell, 0.55, 0.60, Color("646354"), "metal")
		town.sphere(bell + Vector3.DOWN * 0.25, Vector3(0.80, 0.24, 0.80), Color("666553"), "metal")
	# Lanternino ottagonale e cupola verde a cipolla, con finiale e croce.
	town.cylinder(center + Vector3.UP * 22.25, 2.55, 1.25, WHITE)
	for side in [-1.0, 1.0]:
		town.batch.add("sphere", center + normal * side * 1.29 + Vector3.UP * 22.3, Vector3(0.55, 0.65, 0.05), DARK, yaw)
	var profile := [Vector2(1.55, 22.85), Vector2(1.58, 23.1), Vector2(1.35, 23.4), Vector2(1.16, 23.95), Vector2(0.72, 24.35), Vector2(0.28, 24.50), Vector2(0.13, 24.70)]
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in profile.size() - 1:
		for i in 32:
			var a := TAU * i / 32
			var b := TAU * (i + 1) / 32
			var pa: Vector2 = profile[ring]
			var pb: Vector2 = profile[ring + 1]
			var v0 := center + Vector3(cos(a) * pa.x, pa.y, sin(a) * pa.x)
			var v1 := center + Vector3(cos(b) * pa.x, pa.y, sin(b) * pa.x)
			var v2 := center + Vector3(cos(b) * pb.x, pb.y, sin(b) * pb.x)
			var v3 := center + Vector3(cos(a) * pb.x, pb.y, sin(a) * pb.x)
			var outward := Vector3(cos(a), 0.5, sin(a))
			Meshes.triangle(builder, v0, v1, v2, outward)
			Meshes.triangle(builder, v0, v2, v3, outward)
	mesh_node("CupolaRame", builder, Materials.snow_cover(Materials.SNOW_METAL_ROOF) if town.batch.winter else Materials.metal(COPPER, 0.55))
	for x in [-1.52, 1.52]:
		urn(center + tangent * x + Vector3.UP * 22.1, 0.65)
	town.sphere(center + Vector3.UP * 24.85, Vector3.ONE * 0.35, Color("a69f72"), "metal")
	tube(center + Vector3.UP * 24.9, center + Vector3.UP * 26.3, 0.035, DARK)
	tube(center + Vector3.UP * 25.85 - tangent * 0.32, center + Vector3.UP * 25.85 + tangent * 0.32, 0.035, DARK)
