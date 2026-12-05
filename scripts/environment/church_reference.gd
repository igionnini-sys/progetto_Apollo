extends RefCounted
## Parrocchiale di Volpiano. I volumi principali seguono l'impronta della mappa.
const G = preload("res://scripts/utilities/geometry.gd")
const Materials = preload("res://scripts/utilities/materials.gd")
const Meshes = preload("res://scripts/utilities/meshes.gd")
const Batch = preload("res://scripts/environment/town_batch.gd")
const STONE := Color("d8cbb3")
const LIGHT_STONE := Color("e6dac0")
const SHADOW_STONE := Color("b8a897")
const DARK := Color("30383a")
const COPPER := Color("6d8275")
const FACE_X := -0.8
var details = Batch.new()

func build(root: Node3D, winter: bool = false) -> void:
	details.winter = winter
	var square := G.box(root, Vector3(-10, -0.078, 0), Vector3(17, 0.025, 25), Color("a69c8d"))
	square.material_override = Materials.snow_cover(Materials.SNOW_PAVING) if winter else Materials.paving(Color("a99c8c"), 0.28)
	var facade := Node3D.new()
	facade.name = "Facciata"
	facade.rotation.y = -0.054
	root.add_child(facade)
	var outline := PackedVector2Array([Vector2(-10.0, 0), Vector2(10.0, 0), Vector2(10.0, 9.95),
		Vector2(6.0, 12.2), Vector2(6.0, 13.0), Vector2(0, 16.1), Vector2(-6.0, 13.0),
		Vector2(-6.0, 12.2), Vector2(-10.0, 9.95)])
	var plaster := profile(facade, "IntonacoABande", outline, FACE_X + 0.58, 1.16, LIGHT_STONE)
	plaster.material_override = Materials.shader("church_plaster.gdshader")
	build_facade(facade)
	details.flush(facade)
	build_nave(root)
	build_tower(root)

func build_facade(parent: Node3D) -> void:
	box(Vector3(-0.72, 0.51, 0), Vector3(0.40, 1.02, 20.02), Color("8a8981"), "stone")
	box(Vector3(-0.81, 1.04, 0), Vector3(0.39, 0.15, 20.25), SHADOW_STONE)
	for z in [-9.65, -5.85, 5.85, 9.65]:
		var high := 12.96 if absf(z) < 6.0 else 10.02
		box(Vector3(-0.87, high * 0.5, z), Vector3(0.47, high, 0.65), STONE)
		box(Vector3(-1.10, high * 0.5 + 0.21, z), Vector3(0.13, high - 0.65, 0.24), LIGHT_STONE)
		for y in [0.55, 1.20, 6.96, 9.78]:
			box(Vector3(-0.96, y, z), Vector3(0.59, 0.16, 0.78), LIGHT_STONE)
		pinnacle(parent, Vector3(-0.43, high, z), 1.0)
	for y in [6.94, 10.0]:
		var reach := 19.75 if y < 8.0 else 11.75
		for i in 3:
			box(Vector3(-0.91 - i * 0.025, y + i * 0.08, 0), Vector3(0.39 + i * 0.08, 0.075, reach + i * 0.06), [SHADOW_STONE, STONE, LIGHT_STONE][i])
		build_arcade(parent, reach, y - 0.28)
	for side in [-1.0, 1.0]:
		var a := Vector3(-1.0, 16.10, 0)
		var b := Vector3(-1.0, 13.05, side * 6.0)
		details.tube(a, b, 0.18, LIGHT_STONE, "plain")
		details.tube(a - Vector3.UP * 0.19, b - Vector3.UP * 0.19, 0.11, SHADOW_STONE, "plain")
		details.tube(Vector3(-1.0, 12.17, side * 6.0), Vector3(-1.0, 10.01, side * 10.0), 0.18, LIGHT_STONE, "plain")
		for i in 14:
			var p := a.lerp(b, (i + 0.5) / 14.0) - Vector3.UP * 0.39
			box(p, Vector3(0.23, 0.19, 0.12), STONE)
		window(parent, "VetrataLaterale", Vector2(side * 7.77, 1.45), 1.03, 3.30, 0.84, false)
		window(parent, "MonoforaTamponata", Vector2(side * 3.20, 7.62), 0.92, 1.16, 0.61, true)
		roundel(parent, "OculoTamponato", Vector2(side * 7.77, 8.53), 0.59, false, -0.91)
	roundel(parent, "Rosone", Vector2(0, 8.80), 1.04, true, -0.91)
	window(parent, "Nicchia", Vector2(0, 11.30), 1.02, 1.68, 0.72, true)
	# Silhouette della statua in pietra, su mensola all'interno della nicchia.
	box(Vector3(-1.01, 11.39, 0), Vector3(0.23, 0.16, 0.70), STONE)
	details.add("sphere", Vector3(-0.99, 12.60, -0.06), Vector3(0.24, 0.24, 0.24), LIGHT_STONE)
	details.add("trunk", Vector3(-0.96, 12.00, -0.05), Vector3(0.33, 0.96, 0.48), LIGHT_STONE)
	details.add("sphere", Vector3(-1.08, 12.28, 0.19), Vector3(0.18, 0.33, 0.22), LIGHT_STONE)
	pinnacle(parent, Vector3(-0.49, 16.1, 0), 0.80)
	build_portal(parent)

func build_portal(parent: Node3D) -> void:
	for i in 4:
		var offset := i * 0.075
		var arch := arch_points(Vector2.ZERO, 3.61 - i * 0.27, 3.56, 2.33 - i * 0.18)
		outline_strip(parent, "Strombatura", -1.31 + offset, arch, 0.095, [LIGHT_STONE, SHADOW_STONE, LIGHT_STONE, STONE][i])
	var recess := arch_points(Vector2.ZERO, 2.58, 3.56, 1.69)
	profile(parent, "OmbraIngresso", recess, -0.83, 0.05, Color("504638"))
	var lunette := arch_points(Vector2(0, 3.61), 2.55, 0.0, 1.63)
	var painted := profile(parent, "Lunetta", lunette, -0.91, 0.04, Color("626f70"))
	painted.material_override = Materials.shader("church_lunette.gdshader")
	box(Vector3(-0.91, 1.80, 0), Vector3(0.10, 3.60, 2.54), Color("533b2c"))
	for side in [-1.0, 1.0]:
		for j in 5:
			box(Vector3(-0.995, 1.76, side * (0.12 + j * 0.24)), Vector3(0.027, 3.40, 0.216), [Color("664630"), Color("59402f"), Color("624734")][j % 3])
		for y in [0.49, 1.62, 2.77]:
			box(Vector3(-1.044, y, side * 0.64), Vector3(0.05, 0.075, 1.21), Color("49392d"))
		details.add("sphere", Vector3(-1.07, 1.49, side * 0.20), Vector3(0.10, 0.14, 0.10), Color("aa8555"), 0.0, "metal")
	box(Vector3(-1.06, 3.57, 0), Vector3(0.27, 0.15, 2.70), LIGHT_STONE)
	box(Vector3(-1.15, 0.069, 0), Vector3(1.02, 0.14, 3.58), SHADOW_STONE)

func window(parent: Node3D, node_name: String, at: Vector2, width: float, spring: float, crown: float, blind: bool) -> void:
	var opening := arch_points(at, width, spring, crown)
	var backing := profile(parent, node_name, opening, -0.86, 0.06, Color("b8a685") if blind else DARK)
	if not blind:
		backing.material_override = Materials.shader("church_glass.gdshader")
	outline_strip(parent, "Modanatura", -1.02, opening, 0.10, LIGHT_STONE)
	box(Vector3(-1.00, at.y + 0.04, at.x), Vector3(0.42, 0.13, width + 0.24), STONE)

func roundel(parent: Node3D, node_name: String, at: Vector2, radius: float, glazed: bool, x: float) -> void:
	var ring := PackedVector2Array()
	for i in 40:
		ring.append(at + Vector2.from_angle(TAU * i / 40.0) * radius)
	var disk := profile(parent, node_name, ring, x, 0.08, Color("c3ad8e") if not glazed else DARK)
	if glazed:
		disk.material_override = Materials.shader("church_glass.gdshader")
	outline_strip(parent, "CorniceCircolare", x - 0.15, ring, radius * 0.12, LIGHT_STONE)
	var inset := PackedVector2Array()
	for p in ring:
		inset.append(at.lerp(p, 0.84))
	outline_strip(parent, "AnelloInterno", x - 0.11, inset, radius * 0.044, SHADOW_STONE)
	if glazed:
		for i in 8:
			var ray := Vector2.from_angle(TAU * i / 8.0)
			var p := at + ray * radius * 0.79
			details.tube(Vector3(x - 0.12, at.y, at.x), Vector3(x - 0.12, p.y, p.x), 0.042, LIGHT_STONE, "plain")
			var petal := PackedVector2Array()
			for j in 16:
				petal.append(at + ray * radius * 0.55 + Vector2.from_angle(TAU * j / 16.0) * radius * 0.19)
			outline_strip(parent, "PetaloRosone", x - 0.12, petal, 0.032, STONE)
		details.add("sphere", Vector3(x - 0.13, at.y, at.x), Vector3(0.11, 0.19, 0.19), LIGHT_STONE)

func build_nave(root: Node3D) -> void:
	var roof := SurfaceTool.new()
	roof.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		var ridge := Vector3(0, 14.85, 0)
		var eave := Vector3(0, 12.42, side * 5.95)
		var span := Vector3(36, 0, 1.5)
		roof_slope(roof, ridge, eave, span)
		var low_ridge := Vector3(0, 11.05, side * 5.35)
		var low_eave := Vector3(0, 10.05, side * 9.95)
		roof_slope(roof, low_ridge, low_eave, span)
		var clerestory := G.box(root, Vector3(18, 11.23, side * 5.53 + 0.70), Vector3(36, 2.48, 0.74), Color("ab775b"))
		clerestory.rotation.y = -0.04
		for i in 7:
			var bay := Node3D.new()
			bay.position = Vector3(3.5 + i * 4.75, 0, side * 5.98 + i * 0.20)
			bay.rotation.y = side * PI / 2.0
			root.add_child(bay)
			var opening := arch_points(Vector2(0, 10.82), 0.57, 0.95, 0.33)
			profile(bay, "FinestraClaristorio", opening, 0, 0.11, Color("475151"))
			outline_strip(bay, "Bordatura", -0.06, opening, 0.068, Color("c39372"))
	var tiled := G.mesh(root, roof.commit(), Vector3.ZERO, Color.WHITE)
	tiled.name = "CoperturaInCoppi"
	tiled.material_override = Materials.roofs(details.winter)

func roof_slope(roof: SurfaceTool, ridge: Vector3, eave: Vector3, span: Vector3) -> void:
	var slope := ridge.distance_to(eave)
	roof.set_color(Color("94634d"))
	Meshes.triangle(roof, ridge, eave, eave + span, Vector3.UP, [Vector2.ZERO, Vector2(0, slope), Vector2(span.length(), slope)])
	Meshes.triangle(roof, ridge, eave + span, ridge + span, Vector3.UP, [Vector2.ZERO, Vector2(span.length(), slope), Vector2(span.length(), 0)])

func build_tower(root: Node3D) -> void:
	var tower := Node3D.new()
	tower.name = "Campanile"
	tower.position = Vector3(33.5, 0, 7.2)
	tower.rotation.y = -0.054
	root.add_child(tower)
	var stone := Color("d7d3c7")
	G.box(tower, Vector3(0, 10.51, 0), Vector3(4.2, 21.02, 4.2), stone)
	for y in [9.0, 13.2, 16.5, 19.41, 21.05, 24.25]:
		G.box(tower, Vector3(0, y, 0), Vector3(4.65, 0.22, 4.65), LIGHT_STONE)
		G.box(tower, Vector3(0, y - 0.16, 0), Vector3(4.43, 0.11, 4.43), SHADOW_STONE)
	for x in [-1.83, 1.83]:
		for z in [-1.83, 1.83]:
			G.box(tower, Vector3(x, 22.62, z), Vector3(0.64, 3.05, 0.64), stone)
			pinnacle(tower, Vector3(x, 24.44, z), 0.66)
	for i in 4:
		var face := Node3D.new()
		face.rotation.y = i * PI / 2.0
		tower.add_child(face)
		for side in [-1.0, 1.0]:
			var pane := arch_points(Vector2(side * 0.51, 17.11), 0.74, 1.38, 0.42)
			profile(face, "Bifora", pane, -2.11, 0.03, Color("9d9281"))
			outline_strip(face, "BiforaCornice", -2.21, pane, 0.084, LIGHT_STONE)
		var arch := arch_points(Vector2(0, 21.02), 2.66, 1.61, 1.25)
		var belfry := PackedVector2Array([Vector2(-2.12, 21.02), arch[0]])
		for j in range(arch.size() - 1, 0, -1):
			belfry.append(arch[j])
		belfry.append_array(PackedVector2Array([Vector2(2.12, 21.02), Vector2(2.12, 24.25), Vector2(-2.12, 24.25)]))
		profile(face, "CellaCampanaria", belfry, -2.02, 0.24, stone)
		outline_strip(face, "ArcoCampane", -2.16, arch, 0.17, LIGHT_STONE)
		var bell := CylinderMesh.new()
		bell.top_radius = 0.41
		bell.bottom_radius = 0.75
		bell.height = 1.09
		G.mesh(face, bell, Vector3(-1.01, 21.88, 0), Color("665943"))
		G.cylinder(face, Vector3(-1.01, 21.32, 0), 0.77, 0.11, Color("514a38"))
		clock_face(face)
	var spire := CylinderMesh.new()
	spire.radial_segments = 6
	spire.top_radius = 0.11
	spire.bottom_radius = 1.87
	spire.height = 5.15
	G.mesh(tower, spire, Vector3(0, 26.9, 0), COPPER)
	G.box(tower, Vector3(0, 30.0, 0), Vector3(0.06, 1.2, 0.06), DARK)
	G.box(tower, Vector3(0, 30.2, 0), Vector3(0.06, 0.06, 0.70), DARK)

func clock_face(parent: Node3D) -> void:
	var center := Vector3(-2.195, 20.22, 0)
	var clock := G.cylinder(parent, Vector3(-2.13, center.y, 0), 0.69, 0.09, Color("f5efe0"))
	(clock.mesh as CylinderMesh).radial_segments = 32
	clock.rotation.z = PI / 2.0
	var ring := PackedVector2Array()
	for i in 32:
		ring.append(Vector2(0, center.y) + Vector2.from_angle(TAU * i / 32.0) * 0.71)
	outline_strip(parent, "CorniceOrologio", -2.19, ring, 0.085, LIGHT_STONE)
	var dial = Batch.new()
	for i in 12:
		var a := TAU * i / 12.0
		var ray := Vector3(0, cos(a), sin(a))
		dial.tube(center + ray * 0.53, center + ray * 0.60, 0.043, DARK, "plain")
	for hand: Vector2 in [Vector2(-0.32, 0.33), Vector2(0.40, 0.36)]:
		dial.tube(center, center + Vector3(0, hand.y, hand.x), 0.052, DARK, "plain")
	dial.flush(parent)

func pinnacle(parent: Node3D, pos: Vector3, size: float) -> void:
	G.box(parent, pos + Vector3.UP * 0.17 * size, Vector3(0.82, 0.34, 0.88) * size, LIGHT_STONE)
	G.box(parent, pos + Vector3.UP * 0.51 * size, Vector3(0.55, 0.57, 0.59) * size, STONE)
	var spire := CylinderMesh.new()
	spire.bottom_radius = 0.41 * size
	spire.top_radius = 0.03 * size
	spire.height = 1.31 * size
	spire.radial_segments = 4
	var finial := G.mesh(parent, spire, pos + Vector3.UP * 1.42 * size, COPPER)
	finial.rotation.y = PI / 4.0
	G.sphere(parent, pos + Vector3.UP * 2.11 * size, 0.083 * size, LIGHT_STONE)

func box(pos: Vector3, size: Vector3, color: Color, look: String = "plain") -> void:
	details.add("box", pos, size, color, 0.0, look)

## Nel piano della facciata il primo asse è Z; il secondo è l'altezza.
func profile(parent: Node3D, node_name: String, polygon: PackedVector2Array, x: float, depth: float, color: Color) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	Meshes.extrude(surface, polygon, depth * 0.5)
	var node := G.mesh(parent, surface.commit(), Vector3(x, 0, 0), color)
	node.name = node_name
	return node

func arch_points(at: Vector2, width: float, spring: float, crown: float) -> PackedVector2Array:
	var half := width * 0.5
	var shape := PackedVector2Array([at + Vector2(-half, 0), at + Vector2(half, 0)])
	for step in 21:
		var t := float(step) / 10.0
		var angle := minf(t, 2.0 - t) * 1.05
		var z := half * (cos(angle) - cos(1.05)) / (1.0 - cos(1.05))
		var y := spring + crown * sin(angle) / sin(1.05)
		if spring > 0.0 or (step > 0 and step < 20):
			shape.append(at + Vector2(z if step <= 10 else -z, y))
	return shape

func build_arcade(parent: Node3D, span: float, y: float) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := floori(span / 0.43)
	for i in count:
		var center := (i - (count - 1) * 0.5) * 0.43
		var previous := Vector2(center + 0.205, y - 0.09)
		for segment in range(1, 9):
			var angle := PI * segment / 8.0
			var next := Vector2(center + cos(angle) * 0.205, y - 0.09 + sin(angle) * 0.142)
			strip_segment(surface, -1.11, previous, next, 0.073)
			previous = next
		box(Vector3(-1.05, y - 0.125, center + 0.213), Vector3(0.20, 0.17, 0.10), STONE)
	var detail := G.mesh(parent, surface.commit(), Vector3.ZERO, LIGHT_STONE)
	detail.name = "ArchettiPensili"

func outline_strip(parent: Node3D, node_name: String, x: float, points: PackedVector2Array, width: float, color: Color) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in points.size():
		strip_segment(surface, x, points[i], points[(i + 1) % points.size()], width)
	var strip := G.mesh(parent, surface.commit(), Vector3.ZERO, color)
	strip.name = node_name

func strip_segment(surface: SurfaceTool, x: float, a: Vector2, b: Vector2, width: float) -> void:
	var offset := (b - a).orthogonal().normalized() * width * 0.5
	var p := Vector3(x, a.y + offset.y, a.x + offset.x)
	var q := Vector3(x, b.y + offset.y, b.x + offset.x)
	var r := Vector3(x, b.y - offset.y, b.x - offset.x)
	var s := Vector3(x, a.y - offset.y, a.x - offset.x)
	Meshes.triangle(surface, p, q, r, Vector3.LEFT)
	Meshes.triangle(surface, p, r, s, Vector3.LEFT)
