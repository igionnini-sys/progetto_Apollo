extends RefCounted
## Attrezzi del lavaggio, modellati in metri a partire dal piano stradale.
const G = preload("res://scripts/utilities/geometry.gd")
const M = preload("res://scripts/vehicles/vehicle_mesh.gd")
const Materials = preload("res://scripts/utilities/materials.gd")
const Finish = preload("res://assets/shaders/wash_supplies.gdshader")

enum Surface { WATER, SPONGE, SCOURER, CLOTH }

static func build(parent: Node3D) -> void:
	var mat := M.rounded_box(parent, Vector3(2.6, 0.013, 0.23), Vector3(0.97, 0.026, 1.83), 0.012, Color("354349"), "Tappetino di gomma")
	for side in [-1.0, 1.0]:
		G.box(mat, Vector3(side * 0.437, 0.014, 0), Vector3(0.021, 0.009, 1.72), Color("4d6065"))
	for i in 12:
		G.box(mat, Vector3(0, 0.013, (i - 5.5) * 0.138), Vector3(0.82, 0.005, 0.018), Color("303d42"))
	bucket(group(parent, "Secchio", Vector3(2.61, 0.02, 0.72)))
	soap(group(parent, "Flacone del sapone", Vector3(2.43, 0.03, 0.11)))
	sponge(group(parent, "Spugna", Vector3(2.84, 0.028, -0.13)))
	towel(group(parent, "Panno in microfibra", Vector3(2.61, 0.027, -0.44)))

static func group(parent: Node3D, label: String, position: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = label
	node.position = position
	parent.add_child(node)
	return node

static func finish(surface: Surface, color: Color, accent: Color = Color.WHITE) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = Finish
	material.set_shader_parameter("surface_kind", surface)
	material.set_shader_parameter("base_color", color)
	material.set_shader_parameter("detail_color", accent)
	return material

static func vessel(parent: Node3D, profile: PackedVector2Array, color: Color, label: String) -> MeshInstance3D:
	var mesh := M.lathe(parent, profile, color, label, 40)
	mesh.rotation.z = PI * 0.5
	mesh.material_override = Materials.plastic(color, 0.35)
	return mesh

static func bucket(parent: Node3D) -> void:
	vessel(parent, PackedVector2Array([
		Vector2(0.007, 0.0), Vector2(0.007, 0.225), Vector2(0.018, 0.245), Vector2(0.06, 0.247),
		Vector2(0.43, 0.317), Vector2(0.48, 0.326), Vector2(0.49, 0.307), Vector2(0.455, 0.299),
		Vector2(0.075, 0.233), Vector2(0.053, 0.219), Vector2(0.053, 0.0),
	]), Color("3388a4"), "Corpo cavo")
	vessel(parent, PackedVector2Array([
		Vector2(0.444, 0.319), Vector2(0.449, 0.339), Vector2(0.476, 0.341),
		Vector2(0.490, 0.332), Vector2(0.493, 0.311), Vector2(0.486, 0.305),
	]), Color("74b8c5"), "Bordo arrotondato")
	vessel(parent, PackedVector2Array([
		Vector2(0.002, 0.229), Vector2(0.006, 0.243), Vector2(0.022, 0.252),
		Vector2(0.048, 0.252), Vector2(0.057, 0.248),
	]), Color("25586d"), "Piede del secchio")
	var water := CylinderMesh.new()
	water.top_radius = 0.288
	water.bottom_radius = 0.288
	water.height = 0.006
	water.radial_segments = 40
	var water_mesh := G.mesh(parent, water, Vector3(0, 0.375, 0), Color.WHITE)
	water_mesh.name = "Superficie dell'acqua"
	water_mesh.material_override = finish(Surface.WATER, Color("439abb"), Color("7ac2ce"))
	water_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side in [-1.0, 1.0]:
		var lug := M.rounded_box(parent, Vector3(0, 0.386, side * 0.315), Vector3(0.103, 0.096, 0.059), 0.018, Color("2b6276"), "Attacco del manico")
		var pin := G.cylinder(lug, Vector3(0, 0, side * 0.029), 0.023, 0.012, Color("a6b5ba"))
		pin.rotation.x = PI * 0.5
	var arc := PackedVector3Array()
	for i in 25:
		var t := PI * float(i) / 24.0
		arc.append(Vector3(0.13 * sin(t), 0.391 + 0.293 * sin(t), 0.344 * cos(t)))
	pipe(parent, arc, 0.012, Materials.metal(Color("aeaead"), 0.47), "Archetto in acciaio")
	pipe(parent, arc.slice(10, 15), 0.027, Materials.plastic(Color("283e4b")), "Impugnatura")

static func pipe(parent: Node3D, path: PackedVector3Array, radius: float, material: Material, label: String) -> void:
	const SIDES := 8
	var rings: Array[PackedVector3Array] = []
	for i in path.size():
		var tangent := (path[mini(i + 1, path.size() - 1)] - path[maxi(0, i - 1)]).normalized()
		var side := tangent.cross(Vector3.RIGHT).normalized()
		var up := tangent.cross(side)
		var ring := PackedVector3Array()
		for j in SIDES:
			var angle := TAU * float(j) / SIDES
			ring.append(side * cos(angle) + up * sin(angle))
		rings.append(ring)
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in path.size() - 1:
		for j in SIDES:
			var next := (j + 1) % SIDES
			var a := Vector2i(i, j)
			var b := Vector2i(i + 1, j)
			var c := Vector2i(i + 1, next)
			var d := Vector2i(i, next)
			for corner: Vector2i in [a, b, c, a, c, d]:
				var normal := rings[corner.x][corner.y]
				builder.set_normal(normal)
				builder.add_vertex(path[corner.x] + normal * radius)
	var mesh := G.mesh(parent, builder.commit(), Vector3.ZERO, Color.WHITE)
	mesh.name = label
	mesh.material_override = material

static func soap(parent: Node3D) -> void:
	parent.rotation.y = 1.03
	vessel(parent, PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.003, 0.119), Vector2(0.019, 0.133), Vector2(0.27, 0.133),
		Vector2(0.292, 0.128), Vector2(0.318, 0.108), Vector2(0.342, 0.065), Vector2(0.363, 0.06),
	]), Color("448f67"), "Bottiglia sagomata")
	vessel(parent, PackedVector2Array([
		Vector2(0.337, 0.058), Vector2(0.341, 0.072), Vector2(0.379, 0.072), Vector2(0.387, 0.066),
		Vector2(0.389, 0.019), Vector2(0.425, 0.019),
	]), Color("ece6cb"), "Collare dell'erogatore")
	M.rounded_box(parent, Vector3(0, 0.426, 0.036), Vector3(0.085, 0.045, 0.164), 0.014, Color("f0e9d3"), "Pompetta")
	G.cylinder(parent, Vector3(0, 0.396, 0.108), 0.016, 0.025, Color("ddd6c4"))
	var rows: Array[PackedVector3Array] = []
	for y in [0.067, 0.242]:
		var row := PackedVector3Array()
		for i in 13:
			var angle := lerpf(-0.87, 0.87, float(i) / 12.0)
			row.append(Vector3(sin(angle) * 0.135, y, cos(angle) * 0.135))
		rows.append(row)
	M.panel(parent, rows, Color("e9e3c3"), "Etichetta color avorio", Vector3.BACK)
	var label := G.label(parent, "SAPONE", Vector3(0, 0.171, 0.137), 30)
	label.pixel_size = 0.0015
	label.outline_size = 0
	label.modulate = Color("1c4a41")
	var stripe := G.box(parent, Vector3(0, 0.116, 0.128), Vector3(0.151, 0.013, 0.021), Color("bf6c39"))
	stripe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func sponge(parent: Node3D) -> void:
	parent.rotation.y = -0.18
	var pad := M.rounded_box(parent, Vector3(0, 0.023, 0), Vector3(0.33, 0.045, 0.225), 0.02, Color.WHITE, "Strato abrasivo")
	pad.material_override = finish(Surface.SCOURER, Color("367964"), Color("275540"))
	var foam := M.rounded_box(parent, Vector3(0, 0.075, 0), Vector3(0.338, 0.078, 0.232), 0.033, Color.WHITE, "Schiuma porosa")
	foam.material_override = finish(Surface.SPONGE, Color("f2b849"), Color("8e5724"))

static func towel(parent: Node3D) -> void:
	parent.rotation.y = -0.12
	var cloth := finish(Surface.CLOTH, Color("ca8265"), Color("f0c39e"))
	for layer in 3:
		var fold := M.rounded_box(parent, Vector3(layer * 0.009 - 0.01, 0.015 + layer * 0.018, layer * 0.01),
			Vector3(0.49 - layer * 0.018, 0.033, 0.29 - layer * 0.022), 0.015, Color("ad654e"), "Piega del panno")
		fold.material_override = cloth
	var rows: Array[PackedVector3Array] = []
	for j in 13:
		var v := float(j) / 12.0
		var row := PackedVector3Array()
		for i in 17:
			var u := float(i) / 16.0
			var hem := sin(v * PI) * 0.015
			var ripple := (0.012 + 0.011 * sin(u * TAU * 1.7 + v * 2.6)) * sin(v * PI)
			row.append(Vector3((u - 0.5) * (0.469 + hem), 0.067 + ripple, (v - 0.44) * 0.273))
		rows.append(row)
	M.panel(parent, rows, Color.WHITE, "Orlo cucito e superficie ondulata", Vector3.UP).material_override = cloth
