extends RefCounted
## Plesso di Via Trieste dalle fotografie fornite il 21 novembre 2026.
## Impronta OSM invariata; altezze, falde e dettagli non misurabili sono stime.
const G = preload("res://scripts/utilities/geometry.gd")
const Materials = preload("res://scripts/utilities/materials.gd")
const Meshes = preload("res://scripts/utilities/meshes.gd")
const BRICK := Color("a46c50")
const GREEN := Color("b6d649")
const CONCRETE := Color("c8c9bd")
const METAL := Color("d1d5cc")
const FRAME := Color("c9cfc9")
const DARK := Color("414847")
const HEIGHT := 4.0
var stats := {"edges": 0, "columns": 0, "windows": 0, "barred_windows": 0, "fence_spans": 0, "roof_triangles": 0}
var door := Vector3.ZERO
var tangent := Vector3.RIGHT # destra guardando l'ingresso dalla strada
var normal := Vector3.FORWARD # verso il piazzale
var frontage_length := 0.0
var roof_mesh: ArrayMesh
var welcome_mesh: ArrayMesh

func area(outline: PackedVector2Array) -> float:
	var total := 0.0
	for i in outline.size():
		total += outline[i].cross(outline[(i + 1) % outline.size()])
	return total * 0.5

func at(x: float, y: float, out: float = 0.0) -> Vector3:
	return door + tangent * x + Vector3.UP * y + normal * out

func tube(town: RefCounted, a: Vector3, b: Vector3, diameter: float, color: Color) -> void:
	var delta := b - a
	if delta.length() < 0.001:
		return
	var up := delta.normalized()
	var right := up.cross(Vector3.FORWARD)
	if right.length_squared() < 0.01:
		right = up.cross(Vector3.RIGHT)
	right = right.normalized()
	var basis := Basis(right, up, right.cross(up)).scaled_local(Vector3(diameter, delta.length(), diameter))
	town.batch.add_transform("cylinder", Transform3D(basis, (a + b) * 0.5), color, "metal")

func glazing(town: RefCounted, pos: Vector3, along: Vector3, outward: Vector3, width: float, height: float, panes: int, barred: bool = false) -> void:
	var yaw := atan2(-along.z, along.x)
	# Battuta scura, telaio e specchiature separate conservano la profondità.
	town.box(pos, Vector3(width + 0.13, height + 0.14, 0.12), Color("555f5c"), yaw)
	town.box(pos + outward * 0.045, Vector3(width, height, 0.10), FRAME, yaw, "metal")
	for i in panes:
		var x := -width * 0.5 + (i + 0.5) * width / panes
		town.box(pos + along * x + outward * 0.11, Vector3(width / panes - 0.07, height - 0.10, 0.04), Color("87999d"), yaw, "window")
	town.box(pos + Vector3.DOWN * (height * 0.5 + 0.075) + outward * 0.13, Vector3(width + 0.23, 0.09, 0.25), Color("c2c3b8"), yaw)
	if barred:
		for i in ceili(width / 0.18):
			var x := -width * 0.5 + 0.08 + i * 0.18
			town.box(pos + along * x + outward * 0.25, Vector3(0.022, height + 0.07, 0.022), Color("9caaa4"), yaw, "metal")
		for y in [-height * 0.48, height * 0.48]:
			town.box(pos + Vector3.UP * y + outward * 0.25, Vector3(width + 0.07, 0.028, 0.025), Color("9caaa4"), yaw, "metal")
		stats.barred_windows += 1
	stats.windows += 1

func roof_height(p: Vector2, outline: PackedVector2Array) -> float:
	var distance := INF
	for i in outline.size():
		distance = minf(distance, p.distance_to(Geometry2D.get_closest_point_to_segment(p, outline[i], outline[(i + 1) % outline.size()])))
	return HEIGHT + 0.10 + minf(distance, 8.0) * 0.16

func roof_vertex(p: Vector2, outline: PackedVector2Array) -> Vector3:
	return Vector3(p.x, roof_height(p, outline), p.y)

func roofs(outline: PackedVector2Array) -> void:
	# Sottodivisione dell'impronta concava: falde basse, senza ventagli fuori dal perimetro.
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var indices := Geometry2D.triangulate_polygon(outline)
	for triangle in range(0, indices.size(), 3):
		var a := outline[indices[triangle]]
		var b := outline[indices[triangle + 1]]
		var c := outline[indices[triangle + 2]]
		var steps := maxi(1, ceili(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / 2.4))
		for i in steps:
			for j in steps - i:
				var p := a + (b - a) * float(i) / steps + (c - a) * float(j) / steps
				var q := p + (b - a) / steps
				var r := p + (c - a) / steps
				Meshes.triangle(builder, roof_vertex(p, outline), roof_vertex(q, outline), roof_vertex(r, outline), Vector3.UP)
				stats.roof_triangles += 1
				if i + j < steps - 1:
					var s := q + (c - a) / steps
					Meshes.triangle(builder, roof_vertex(q, outline), roof_vertex(s, outline), roof_vertex(r, outline), Vector3.UP)
					stats.roof_triangles += 1
	roof_mesh = builder.commit()

func facade(town: RefCounted, outline: PackedVector2Array, h: float) -> void:
	var orientation := 1.0 if area(outline) > 0.0 else -1.0
	var entrance_edge := -1
	# Il fronte lungo in mattoni guarda Via Trieste (ovest); l'ala destra sporge in avanti.
	for i in outline.size():
		var delta := outline[(i + 1) % outline.size()] - outline[i]
		var n := Vector2(delta.y, -delta.x).normalized() * orientation
		if n.x < -0.8 and delta.length() > frontage_length:
			frontage_length = delta.length()
			entrance_edge = i
	if entrance_edge < 0:
		return
	var start := outline[entrance_edge]
	var finish := outline[(entrance_edge + 1) % outline.size()]
	var along := Vector3(finish.x - start.x, 0, finish.y - start.y).normalized()
	tangent = -along
	normal = Vector3(along.z, 0, -along.x) * orientation
	door = Vector3(start.x, 0, start.y) + along * 3.7
	var yaw := atan2(-tangent.z, tangent.x)
	var forecourt := PackedVector2Array()
	for p in [at(-frontage_length + 3.0, 0, -0.2), at(18, 0, -0.2), at(18, 0, 29), at(-frontage_length + 3.0, 0, 29)]:
		forecourt.append(Vector2(p.x, p.z))
	town.reserved_frontages.append(forecourt)
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var length := a.distance_to(b)
		if length < 0.2:
			continue
		var t := Vector3(b.x - a.x, 0, b.y - a.y).normalized()
		var n := Vector3(t.z, 0, -t.x) * orientation
		var rotation := atan2(-t.z, t.x)
		var middle := Vector3((a.x + b.x) * 0.5, 0, (a.y + b.y) * 0.5)
		town.box(middle + Vector3.UP * h * 0.5 + n * 0.07, Vector3(length, h, 0.12), BRICK, rotation, "school_brick")
		town.box(middle + Vector3.UP * 0.18 + n * 0.12, Vector3(length, 0.36, 0.20), Color("a8aaa3"), rotation)
		town.box(middle + Vector3.UP * (h + 0.07) + n * 0.30, Vector3(length + 0.10, 0.20, 0.72), METAL, rotation, "metal")
		var front: bool = i == entrance_edge
		var right_wing: bool = n.dot(normal) > 0.8 and not front
		var count := maxi(0, floori((length - 0.6) / 3.3))
		for k in count:
			var pos: Vector3 = middle + t * ((k + 0.5) * length / count - length * 0.5) + Vector3.UP * 1.90 + n * 0.16
			if front and absf((pos - door).dot(tangent)) < 3.4:
				continue
			glazing(town, pos, t, n, minf(2.7, length / count - 0.45), 1.75, 3, front)
			if right_wing:
				town.box(pos + t * (length / count * 0.5) - Vector3.UP * 0.1 + n * 0.02, Vector3(0.23, 3.8, 0.20), CONCRETE, rotation)
		if length > 5.0:
			var pipe := Vector3(a.x, 2.0, a.y) + t * 0.2 + n * 0.23
			tube(town, pipe + Vector3.DOWN * 1.9, pipe + Vector3.UP * 2.0, 0.08, Color("8d9993"))
		stats.edges += 1
	roofs(outline)
	# Intradosso, travi e pilastri del portico solo sul fronte dell'ingresso.
	var portico_length := frontage_length + 0.6
	var portico_center := -frontage_length * 0.5 + 3.7
	town.box(at(portico_center, 3.75, 1.7), Vector3(portico_length, 0.16, 3.7), Color("c1c4b8"), yaw)
	var slope := 0.13 if Basis(Vector3.UP, yaw).z.dot(normal) > 0 else -0.13
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, slope)
	town.batch.add_transform("box", Transform3D(basis.scaled_local(Vector3(portico_length + 0.3, 0.16, 4.3)), at(portico_center, 4.02, 1.65)), METAL, "metal")
	town.box(at(portico_center, 3.78, 3.35), Vector3(portico_length, 0.24, 0.20), CONCRETE, yaw)
	for x in [-frontage_length + 4.0, -frontage_length + 9.1, -frontage_length + 14.2, -frontage_length + 19.3, 3.35]:
		if absf(x) < 2.1:
			continue
		town.box(at(x, 1.82, 3.05), Vector3(0.32, 3.78, 0.38), CONCRETE, yaw)
		stats.columns += 1
	for k in ceili(portico_length / 0.48):
		var x := portico_center - portico_length * 0.5 + k * 0.48
		tube(town, at(x, 4.30, -0.42), at(x, 3.75, 3.7), 0.022, Color("aeb7b2"))
	for x in [-18.0, -11.0, -4.0]:
		town.box(at(x, 4.02, 1.9), Vector3(2.1, 0.04, 0.08), Color("929f98"), yaw, "metal")
	clerestory(town, yaw)
	entrance(town, yaw)
	forecourt_details(town, yaw)

func clerestory(town: RefCounted, yaw: float) -> void:
	var width := frontage_length + 1.2
	var x := -frontage_length * 0.5 + 3.7
	town.box(at(x, 5.15, -7.4), Vector3(width, 2.3, 4.2), BRICK, yaw, "school_brick")
	for side in [-1.0, 1.0]:
		for i in 8:
			var pos := at(x - width * 0.5 + (i + 0.5) * width / 8, 5.67, -7.4 + side * 2.17)
			glazing(town, pos, tangent, normal * side, width / 8 - 0.4, 1.05, 3)
	town.box(at(x, 6.37, -7.4), Vector3(width + 0.6, 0.18, 4.7), METAL, yaw, "metal")
	for i in ceili(width / 0.48):
		tube(town, at(x - width * 0.5 + i * 0.48, 6.48, -9.75), at(x - width * 0.5 + i * 0.48, 6.48, -5.05), 0.02, Color("aeb7b2"))

func entrance(town: RefCounted, yaw: float) -> void:
	glazing(town, at(0, 1.55, 0.23), tangent, normal, 4.55, 3.0, 4)
	town.box(at(0, 2.65, 0.40), Vector3(4.6, 0.065, 0.08), FRAME, yaw, "metal")
	for x in [-0.64, 0.64]:
		town.box(at(x, 1.28, 0.48), Vector3(0.035, 0.48, 0.10), Color("bec7c2"), yaw, "metal")
	# Sagoma bassa e ondulata della scritta BENVENUTI nelle foto.
	for x in [-2.1, 2.1]:
		tube(town, at(x, 0.02, 4.0), at(x, 3.70, 4.0), 0.12, DARK)
		town.sphere(at(x, 3.72, 4.0), Vector3.ONE * 0.13, Color("6d7770"), "metal")
	var sign_builder := SurfaceTool.new()
	sign_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 48:
		var x := -1.98 + (i + 0.5) * 3.96 / 48
		var x0 := x - 3.96 / 96
		var x1 := x + 3.96 / 96
		var y0 := 3.14 + 0.23 * cos(x0 / 1.98 * PI * 0.5)
		var y1 := 3.14 + 0.23 * cos(x1 / 1.98 * PI * 0.5)
		var a := at(x0, y0 - 0.28, 4.0)
		var b := at(x1, y1 - 0.28, 4.0)
		var c := at(x1, y1 + 0.28, 4.0)
		var d := at(x0, y0 + 0.28, 4.0)
		Meshes.triangle(sign_builder, a, b, c, normal)
		Meshes.triangle(sign_builder, a, c, d, normal)
		tube(town, at(x0, y0 + 0.34, 4.0), at(x1, y1 + 0.34, 4.0), 0.045, Color("a6b5ab"))
	welcome_mesh = sign_builder.commit()
	# Murale interpretato con volti allegri: nessuna foto incorporata come texture.
	for i in 3:
		var face := at(2.65 + (i - 1) * 0.38, 2.05 + (i % 2) * 0.4, 0.23)
		town.batch.add("sphere", face, Vector3(0.44, 0.56, 0.025), Color("453a39"), yaw)
		town.batch.add("sphere", face - Vector3.UP * 0.025 + normal * 0.025, Vector3(0.36, 0.44, 0.018), [Color("eeaf8d"), Color("edc761"), Color("c57e9b")][i], yaw)
		for eye in [-1.0, 1.0]:
			town.batch.add("sphere", face + tangent * eye * 0.08 + Vector3.UP * 0.02 + normal * 0.045, Vector3(0.025, 0.045, 0.012), DARK, yaw)
		for j in 7:
			var p := face + tangent * (-0.10 + j * 0.03) + Vector3.UP * (-0.13 + pow((j - 3.0) / 3.0, 2) * 0.06) + normal * 0.05
			town.sphere(p, Vector3.ONE * 0.025, Color("faf5dc"))

func fence_panel(town: RefCounted, x: float, width: float, yaw: float) -> void:
	for end in [-1.0, 1.0]:
		tube(town, at(x + end * width * 0.5, 0.06, 4.05), at(x + end * width * 0.5, 1.23, 4.05), 0.085, DARK)
	if width < 1.3:
		town.box(at(x, 0.64, 4.05), Vector3(width - 0.14, 1.08, 0.035), GREEN, yaw, "school_panel")
	else:
		for sign_y in [-1.0, 1.0]:
			for i in 20:
				var a := float(i) / 20
				var b := float(i + 1) / 20
				tube(town, at(x + (a - 0.5) * width, 0.67 + sign_y * cos(a * PI) * 0.43, 4.05), at(x + (b - 0.5) * width, 0.67 + sign_y * cos(b * PI) * 0.43, 4.05), 0.045, Color("b5c2bb"))
	stats.fence_spans += 1

func forecourt_details(town: RefCounted, yaw: float) -> void:
	var left := -frontage_length + 3.0
	town.box(at((left + 17.2) * 0.5, -0.064, 11.6), Vector3(17.2 - left, 0.036, 23.4), Color("8e9290"), yaw)
	town.box(at((left + 3.1) * 0.5, -0.04, 2.0), Vector3(3.1 - left, 0.025, 4.0), Color.WHITE, yaw, "paving")
	town.box(at((left + 17.2) * 0.5, -0.043, 22.8), Vector3(17.2 - left, 0.022, 1.3), Color.WHITE, yaw, "trento_paving")
	town.box(at((left + 17.2) * 0.5, -0.023, 22.1), Vector3(17.2 - left, 0.018, 0.10), Color("545c59"), yaw, "metal")
	var cursor := left
	var section := 0
	while cursor < -2.2:
		var width := minf(2.35 if section % 3 != 2 else 0.85, -2.2 - cursor)
		fence_panel(town, cursor + width * 0.5, width, yaw)
		cursor += width
		section += 1
	fence_panel(town, 2.70, 0.85, yaw)
	# Rampa dell'ala destra, corrimano e base chiara.
	var ramp_slope := 0.022 if Basis(Vector3.UP, yaw).z.dot(normal) > 0 else -0.022
	var ramp_basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, ramp_slope)
	town.batch.add_transform("box", Transform3D(ramp_basis.scaled_local(Vector3(1.25, 0.10, 10.1)), at(2.68, 0.065, 9.05)), Color("c4c4b7"))
	for y in [0.60, 1.10]:
		tube(town, at(3.40, y, 4.1), at(3.40, y - 0.22, 14.0), 0.045, Color("9daea6"))
	for i in 6:
		var out := 4.1 + i * 1.98
		tube(town, at(3.40, 0.0, out), at(3.40, 1.10 - i * 0.044, out), 0.045, Color("9daea6"))
	# Stallo accessibile, segnaletica geometrica senza texture fotografica.
	for x in [-16.0, -12.6]:
		town.box(at(x, -0.036, 15.0), Vector3(0.075, 0.015, 5.6), Color("dbb54f"), yaw)
	for out in [12.2, 17.8]:
		town.box(at(-14.3, -0.036, out), Vector3(3.4, 0.015, 0.075), Color("dbb54f"), yaw)
	town.box(at(-14.3, -0.025, 15), Vector3(1.1, 0.012, 1.1), Color("538aa7"), yaw)
	for i in 20:
		var a := TAU * i / 20
		var b := TAU * (i + 1) / 20
		tube(town, at(-14.35 + cos(a) * 0.23, -0.012, 15.06 + sin(a) * 0.23), at(-14.35 + cos(b) * 0.23, -0.012, 15.06 + sin(b) * 0.23), 0.035, Color("e6ece8"))
	town.box(at(-14.24, -0.008, 14.84), Vector3(0.045, 0.015, 0.40), Color("e6ece8"), yaw)
	town.box(at(-14.10, -0.008, 15.0), Vector3(0.30, 0.015, 0.045), Color("e6ece8"), yaw)

func attach_details(parent: Node3D, winter: bool = false) -> void:
	if roof_mesh == null:
		return
	var roof := MeshInstance3D.new()
	roof.name = "CopertureLamiera"
	roof.mesh = roof_mesh
	roof.material_override = Materials.snow_cover(Materials.SNOW_METAL_ROOF) if winter else Materials.shader("school_roof.gdshader", {"along": Vector2(tangent.x, tangent.z)})
	parent.add_child(roof)
	# I vertici seguono già OSM; il nodo monumento conserva l'origine geografica.
	roof.global_transform = Transform3D.IDENTITY
	var welcome := MeshInstance3D.new()
	welcome.name = "InsegnaVerde"
	welcome.mesh = welcome_mesh
	var sign_material := Materials.plastic(GREEN).duplicate() as StandardMaterial3D
	sign_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	welcome.material_override = sign_material
	parent.add_child(welcome)
	welcome.global_transform = Transform3D.IDENTITY
	var label := G.label(parent, "BENVENUTI", parent.to_local(at(0, 3.35, 4.04)), 48)
	label.name = "Benvenuti"
	label.rotation.y = atan2(normal.x, normal.z)
	label.pixel_size = 0.010
	label.modulate = Color("465242")
	label.outline_size = 0
	label.no_depth_test = false
