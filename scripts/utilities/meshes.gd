extends RefCounted
## Mesh procedurali originali in stile low-poly, con normali piatte. Unità: metri.
static var cache: Dictionary = {}

static func polygon_bounds(outline: PackedVector2Array) -> Rect2:
	var bounds := Rect2(outline[0], Vector2.ZERO)
	for point in outline:
		bounds = bounds.expand(point)
	return bounds

## Un ritaglio interamente racchiuso si trasforma in due contorni semplici triangolabili.
static func subtract_polygon(outline: PackedVector2Array, cutter: PackedVector2Array) -> Array[PackedVector2Array]:
	var result := Geometry2D.clip_polygons(outline, cutter)
	if not result.any(Geometry2D.is_polygon_clockwise):
		return result
	var box := polygon_bounds(outline).grow(1.0)
	var split := polygon_bounds(cutter).get_center().x
	var halves := [Rect2(box.position, Vector2(split - box.position.x, box.size.y)),
		Rect2(Vector2(split, box.position.y), Vector2(box.end.x - split, box.size.y))]
	result.clear()
	for half: Rect2 in halves:
		var rectangle := PackedVector2Array([half.position, Vector2(half.end.x, half.position.y), half.end, Vector2(half.position.x, half.end.y)])
		for portion: PackedVector2Array in Geometry2D.intersect_polygons(outline, rectangle):
			for clipped: PackedVector2Array in Geometry2D.clip_polygons(portion, cutter):
				if not Geometry2D.is_polygon_clockwise(clipped):
					result.append(clipped)
	return result

## Aggiunge un triangolo frontale verso `outward` (Godot: avvolgimento orario frontale).
static func triangle(builder: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, outward: Vector3, uv: Array = []) -> void:
	var normal := (b - a).cross(c - a)
	if normal.length_squared() < 1e-10:
		return
	var order := [0, 1, 2]
	var points := [a, b, c]
	if normal.dot(outward) > 0.0:
		order = [0, 2, 1]
	else:
		normal = -normal
	builder.set_normal(normal.normalized())
	for index: int in order:
		if not uv.is_empty():
			builder.set_uv(uv[index])
		builder.add_vertex(points[index])

## Chioma irregolare: icosaedro suddiviso, raggio 0,5 con piccole deformazioni.
static func blob() -> ArrayMesh:
	if cache.has("blob"):
		return cache.blob
	var t := (1.0 + sqrt(5.0)) / 2.0
	var vertices: Array[Vector3] = [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var faces := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	var lumpy := func(v: Vector3) -> Vector3:
		var n := v.normalized()
		var wobble := sin(n.x * 7.1 + n.y * 3.3) * cos(n.z * 5.7 - n.y * 2.1)
		return n * (0.5 + wobble * 0.045)
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face: Array in faces:
		var a: Vector3 = vertices[face[0]]
		var b: Vector3 = vertices[face[1]]
		var c: Vector3 = vertices[face[2]]
		var ab := (a + b) / 2.0
		var bc := (b + c) / 2.0
		var ca := (c + a) / 2.0
		for tri in [[a, ab, ca], [b, bc, ab], [c, ca, bc], [ab, bc, ca]]:
			var p0: Vector3 = lumpy.call(tri[0])
			var p1: Vector3 = lumpy.call(tri[1])
			var p2: Vector3 = lumpy.call(tri[2])
			triangle(builder, p0, p1, p2, (p0 + p1 + p2) / 3.0)
	cache.blob = builder.commit()
	return cache.blob

## Chioma continua con normali lisce e piccoli rami ritagliati ai bordi delle latifoglie.
static func canopy(cypress: bool = false) -> ArrayMesh:
	var key := "cypress_canopy" if cypress else "broadleaf_canopy"
	if cache.has(key):
		return cache[key]
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	if cypress:
		canopy_conifer(builder)
	else:
		canopy_branches(builder)
	cache[key] = builder.commit()
	return cache[key]

static func canopy_conifer(builder: SurfaceTool) -> void:
	builder.set_uv2(Vector2.ZERO)
	const SIDES := 12
	const RINGS := 7
	for row in RINGS:
		for side in SIDES:
			var a := Vector2(float(side) / SIDES, float(row) / RINGS)
			var b := Vector2(float(side + 1) / SIDES, float(row + 1) / RINGS)
			var uv := [a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]
			var corners: Array[Vector3] = []
			for point: Vector2 in uv:
				corners.append(canopy_point(point, true))
			var triangles: Array[int] = []
			if row > 0:
				triangles.append_array([0, 2, 1])
			if row < RINGS - 1:
				triangles.append_array([0, 3, 2])
			for i in triangles:
				builder.set_uv(uv[i])
				builder.set_normal(corners[i].normalized())
				builder.add_vertex(corners[i])

static func canopy_point(uv: Vector2, cypress: bool) -> Vector3:
	var angle := TAU * fposmod(uv.x, 1.0)
	var latitude := PI * uv.y
	var taper := lerpf(0.42, 1.12, uv.y) if cypress else 1.0
	var lobe := sin(angle * 3.0 + latitude * 2.4) * cos(latitude * 4.5)
	var scallop := sin(angle * 5.0 - latitude * 6.0)
	var radius := sin(latitude) * taper * (0.445 + lobe * 0.051 + scallop * 0.024 if cypress else 0.359 + lobe * 0.085 + scallop * 0.042)
	var lean := 0.07 if cypress else 0.055
	var height := cos(latitude) * (0.5 if cypress else 0.40)
	height += sin(latitude) * sin(angle * 2.0 + latitude * 3.5) * 0.036
	return Vector3(cos(angle) * radius + sin(latitude * 0.75) * lean, height, sin(angle) * radius)

static func canopy_branches(builder: SurfaceTool) -> void:
	const COUNT := 37
	for i in COUNT:
		var yaw := float(i) * 2.399963
		var v := lerpf(0.16, 0.87, (float(i) + 0.5) / COUNT)
		var seed := Vector2(fposmod(yaw / TAU, 1.0), v)
		var edge := canopy_point(seed, false)
		var radial := edge.normalized()
		var tangent := radial.cross(Vector3.UP).normalized()
		var tilt := tangent.rotated(radial, sin(float(i) * 4.1) * 1.25)
		var along := (radial * 0.56 + tilt * 0.83).normalized()
		var width := along.cross(radial).normalized().rotated(along, cos(float(i) * 2.51) * 0.82)
		var size := 0.31 + 0.13 * (0.5 + 0.5 * sin(float(i) * 3.41))
		var start := edge * 0.50 - along * size * 0.13
		var end := start + along * size
		var side := width * size * 0.48
		var corners := [start - side, start + side, end + side, end - side]
		var flip := float(i % 2)
		var uv := [Vector2(flip, 1), Vector2(1.0 - flip, 1), Vector2(1.0 - flip, 0), Vector2(flip, 0)]
		for index in [0, 1, 2, 0, 2, 3]:
			builder.set_uv2(Vector2(1, 0))
			builder.set_uv(uv[index])
			builder.set_normal(radial)
			builder.add_vertex(corners[index])

## Ciuffo d'erba: fili sottili, rastremati e incurvati verso l'esterno. Alto 1, raggio 0,5,
## base a y = -0,5 come le altre forme centrate. Le normali puntano verso l'alto: i fili si illuminano come un prato.
static func tuft() -> ArrayMesh:
	if cache.has("tuft"):
		return cache.tuft
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var random := RandomNumberGenerator.new()
	random.seed = 4417
	var blades := 9
	for i in blades:
		var angle := TAU * float(i) / blades + random.randf() * 0.85
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var across := Vector3(-out.z, 0.0, out.x)
		var radius := 0.01 + random.randf() * 0.20
		var height := 0.40 + random.randf() * 0.58
		var lean := 0.14 + random.randf() * 0.46
		var half_width := 0.010 + random.randf() * 0.014
		var base := out * radius + Vector3.DOWN * 0.5
		var twist := across * (random.randf() - 0.5) * 0.19
		var normal := (Vector3.UP * 1.4 + out * 0.5).normalized()
		var previous_left := base - across * half_width
		var previous_right := base + across * half_width
		var previous_v := 0.0
		var tints := random.randf()
		var sections := 3 if i < 6 else 2
		for section in range(1, sections + 1):
			var t := float(section) / sections
			var center := base + (out * lean + twist) * height * t * t + Vector3.UP * height * sin(t * 1.40)
			var width := half_width * (1.0 - t) * (1.0 + 0.3 * sin(t * PI))
			var across_twist := across.rotated(out, t * 0.35)
			var left := center - across_twist * width
			var right := center + across_twist * width
			var points := [previous_left, previous_right, right, previous_left, right, left]
			var uv := [Vector2(tints, previous_v), Vector2(tints, previous_v), Vector2(tints, t),
				Vector2(tints, previous_v), Vector2(tints, t), Vector2(tints, t)]
			for j in (3 if section == sections else 6):
				builder.set_normal(normal)
				builder.set_uv(uv[j])
				builder.add_vertex(points[j])
			previous_left = left
			previous_right = right
			previous_v = t
	cache.tuft = builder.commit()
	return cache.tuft

## Cono sfaccettato con base a y = -0,5 e punta a y = 0,5: cipressi e abeti.
static func cone(sides: int = 7) -> ArrayMesh:
	var key := "cone%d" % sides
	if cache.has(key):
		return cache[key]
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip := Vector3(0, 0.5, 0)
	for i in sides:
		var a := Vector3(cos(TAU * i / sides) * 0.5, -0.5, sin(TAU * i / sides) * 0.5)
		var b := Vector3(cos(TAU * (i + 1) / sides) * 0.5, -0.5, sin(TAU * (i + 1) / sides) * 0.5)
		triangle(builder, a, b, tip, (a + b) / 2.0)
		triangle(builder, a, b, Vector3(0, -0.5, 0), Vector3.DOWN)
	cache[key] = builder.commit()
	return cache[key]

## `sides`: lati del giro. Il profilo mobile ne usa meno: vasi da 30–50 cm disegnati a 900p.
static func planter(sides: int = 28) -> ArrayMesh:
	var key := "planter_%d" % sides
	if cache.has(key):
		return cache[key]
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Profilo del vaso in metri, dal piede fino alla parete interna sotto il bordo.
	var profile := PackedVector2Array([Vector2(0.31, 0), Vector2(0.34, 0.045), Vector2(0.345, 0.09),
		Vector2(0.444, 0.47), Vector2(0.457, 0.479), Vector2(0.467, 0.51),
		Vector2(0.468, 0.54), Vector2(0.449, 0.565), Vector2(0.417, 0.565), Vector2(0.397, 0.53), Vector2(0.38, 0.43)])
	for ring in range(profile.size() - 1):
		var a := profile[ring]
		var b := profile[ring + 1]
		var slope := Vector2(b.y - a.y, a.x - b.x).normalized()
		for i in sides:
			var angle := TAU * float(i) / sides
			var next_angle := TAU * float(i + 1) / sides
			var left := Vector3(cos(angle), 0, sin(angle))
			var right := Vector3(cos(next_angle), 0, sin(next_angle))
			var corners := [left * a.x + Vector3.UP * a.y, left * b.x + Vector3.UP * b.y,
				right * b.x + Vector3.UP * b.y, right * a.x + Vector3.UP * a.y]
			var normals := [left * slope.x + Vector3.UP * slope.y, right * slope.x + Vector3.UP * slope.y]
			for j in [0, 3, 2, 0, 2, 1]:
				builder.set_normal(normals[0 if j < 2 else 1])
				builder.add_vertex(corners[j])
	cache[key] = builder.commit()
	return cache[key]

static func planter_leaves() -> ArrayMesh:
	if cache.has("planter_leaves"):
		return cache.planter_leaves
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9502
	for leaf in 23:
		var angle := float(leaf) * 2.4
		var radial := Vector3(cos(angle), 0, sin(angle))
		var lateral := Vector3(-radial.z, 0, radial.x)
		var reach := rng.randf_range(0.21, 0.52)
		var height := rng.randf_range(0.28, 0.69)
		var root := radial * rng.randf_range(0.015, 0.20)
		var tint := rng.randf()
		var previous := PackedVector3Array([root, root + Vector3.UP * 0.01, root])
		for section in range(1, 6):
			var t := float(section) / 5.0
			var center := root + radial * reach * t * t + Vector3.UP * height * sin(t * 2.15)
			var width := sin(t * PI) * 0.055
			var strip := PackedVector3Array([center - lateral * width, center + Vector3.UP * width * 0.35, center + lateral * width])
			var uv0 := Vector2(tint, t - 0.2)
			var uv1 := Vector2(tint, t)
			for half in 2:
				triangle(builder, previous[half], strip[half], strip[half + 1], Vector3.UP, [uv0, uv1, uv1])
				triangle(builder, previous[half], strip[half + 1], previous[half + 1], Vector3.UP, [uv0, uv1, uv0])
			previous = strip
	cache.planter_leaves = builder.commit()
	return cache.planter_leaves

## Estrusione laterale di un profilo (z, y) fra -half e +half su X.
static func extrude(builder: SurfaceTool, profile: PackedVector2Array, half: float) -> void:
	var indices := Geometry2D.triangulate_polygon(profile)
	for side in [-1.0, 1.0]:
		for i in range(0, indices.size(), 3):
			var points: Array[Vector3] = []
			for k in 3:
				var p := profile[indices[i + k]]
				points.append(Vector3(side * half, p.y, p.x))
			triangle(builder, points[0], points[1], points[2], Vector3(side, 0, 0))
	var center := Vector2.ZERO
	for p in profile:
		center += p
	center /= profile.size()
	for i in profile.size():
		var p := profile[i]
		var q := profile[(i + 1) % profile.size()]
		var edge := q - p
		var outward2 := Vector2(edge.y, -edge.x)
		if outward2.dot((p + q) / 2.0 - center) < 0.0:
			outward2 = -outward2
		var outward := Vector3(0, outward2.y, outward2.x)
		var a := Vector3(-half, p.y, p.x)
		var b := Vector3(half, p.y, p.x)
		var c := Vector3(half, q.y, q.x)
		var d := Vector3(-half, q.y, q.x)
		triangle(builder, a, b, c, outward)
		triangle(builder, a, c, d, outward)

## Utilitaria cartoon lunga 3,6 m, fronte verso +Z, ruote escluse.
static func car_body() -> ArrayMesh:
	if cache.has("car_body"):
		return cache.car_body
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	extrude(builder, PackedVector2Array([Vector2(-1.78, 0.3), Vector2(1.78, 0.3), Vector2(1.84, 0.62), Vector2(1.66, 0.86),
		Vector2(0.78, 0.96), Vector2(0.3, 1.44), Vector2(-0.95, 1.48), Vector2(-1.62, 1.02), Vector2(-1.8, 0.72)]), 0.82)
	cache.car_body = builder.commit()
	return cache.car_body

## Vetratura leggermente sporgente rispetto alla carrozzeria.
static func car_glass() -> ArrayMesh:
	if cache.has("car_glass"):
		return cache.car_glass
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	extrude(builder, PackedVector2Array([Vector2(0.74, 1.0), Vector2(0.36, 1.42), Vector2(-0.9, 1.45),
		Vector2(-1.56, 1.04), Vector2(-1.2, 0.98), Vector2(0.4, 0.98)]), 0.835)
	cache.car_glass = builder.commit()
	return cache.car_glass

## Stella a cinque punte con bisello, raggio esterno 0,5 e spessore 0,16.
static func star() -> ArrayMesh:
	if cache.has("star"):
		return cache.star
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim: Array[Vector3] = []
	for i in 10:
		var angle := PI / 2.0 + float(i) * PI / 5.0
		var radius := 0.5 if i % 2 == 0 else 0.22
		rim.append(Vector3(cos(angle) * radius, sin(angle) * radius, 0))
	for side in [-1.0, 1.0]:
		var apex := Vector3(0, 0, side * 0.12)
		for i in 10:
			triangle(builder, rim[i], rim[(i + 1) % 10], apex, (rim[i] + rim[(i + 1) % 10]) / 2.0 + Vector3(0, 0, side * 0.5))
	cache.star = builder.commit()
	return cache.star
