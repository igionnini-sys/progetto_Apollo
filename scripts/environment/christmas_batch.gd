extends "res://scripts/environment/town_batch.gd"
## Geometrie condivise dagli addobbi natalizi.

const CABLE_SPAN := 8.0
const CABLE_SAG := 0.46
static var shapes: Dictionary = {}

func shape(kind: String, look: String = "plain") -> Mesh:
	if not kind in ["snowbank", "spruce", "fir_trunk", "star", "swag", "bow"]:
		return super.shape(kind, look)
	if not shapes.has(kind):
		match kind:
			"snowbank":
				shapes[kind] = _snowbank()
			"spruce":
				shapes[kind] = _spruce_bough()
			"fir_trunk":
				var trunk := CylinderMesh.new()
				trunk.top_radius = 0.045
				trunk.bottom_radius = 0.5
				trunk.height = 1.0
				trunk.radial_segments = 8
				shapes[kind] = trunk
			"star":
				shapes[kind] = Meshes.star()
			"swag":
				shapes[kind] = _swag()
			"bow":
				shapes[kind] = _bow()
	return shapes[kind]

static func cable_height(x: float) -> float:
	return -CABLE_SAG * (1.0 - pow(x / (CABLE_SPAN * 0.5), 2.0))

func _snowbank() -> ArrayMesh:
	var vertices := PackedVector3Array([Vector3(0, 0.87 + 0.33 * sin(0.7), 0)])
	var uvs := PackedVector2Array([Vector2.ZERO])
	var indices := PackedInt32Array()
	const SECTORS := 28
	const RINGS := 8
	for ring in range(1, RINGS + 1):
		var radius := float(ring) / RINGS
		for i in SECTORS:
			var angle := TAU * float(i) / SECTORS
			var wobble := 0.88 + 0.07 * sin(angle * 3.0 + 1.5) + 0.04 * cos(angle * 7.0)
			var x := cos(angle) * radius * wobble
			var z := sin(angle) * radius * wobble
			var ridge := 0.83 + 0.33 * sin(x * 5.2 + 0.7) + 0.17 * cos(z * 8.5 + x * 4.0)
			var h := pow(1.0 - radius * radius, 1.85) * ridge - 0.13
			vertices.append(Vector3(x * 0.5, h, z * 0.5 + 0.06 * x * x))
			uvs.append(Vector2(radius, 0.0))
	for i in SECTORS:
		var next := (i + 1) % SECTORS
		indices.append_array(PackedInt32Array([0, 1 + i, 1 + next]))
		for ring in range(RINGS - 1):
			var inner := 1 + ring * SECTORS
			var outer := inner + SECTORS
			indices.append_array(PackedInt32Array([inner + i, outer + i, outer + next, inner + i, outer + next, inner + next]))
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_smooth_group(0)
	for i in vertices.size():
		mesh.set_uv(uvs[i])
		mesh.add_vertex(vertices[i])
	for index in indices:
		mesh.add_index(index)
	mesh.generate_normals()
	return mesh.commit()

func _spruce_bough() -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7139
	# Il ramo va da Z=0 a Z=1, con rametti alternati e punte rialzate.
	for i in 5:
		var z := 0.22 + i * 0.15
		for side in [-1.0, 1.0]:
			var length := (1.0 - z) * rng.randf_range(0.39, 0.55)
			var start := Vector3(0, -0.10 * sin(z * PI), z)
			var finish := start + Vector3(side * length, 0.05 + length * 0.20, length * 0.87)
			_needled_twig(mesh, start, finish, rng, 6)
	_needled_twig(mesh, Vector3(0, -0.07, 0.25), Vector3(0, 0.055, 1.04), rng, 16)
	return mesh.commit()

func _needled_twig(mesh: SurfaceTool, start: Vector3, finish: Vector3, rng: RandomNumberGenerator, rows: int) -> void:
	var along := (finish - start).normalized()
	var across := along.cross(Vector3.UP).normalized()
	# Il centro del rametto è fitto, le singole sagome sporgono dai lati e dalle punte.
	var width := minf(0.074, finish.distance_to(start) * 0.19)
	var core := start.lerp(finish, 0.42)
	var crest := core + Vector3.UP * width * 0.68
	for side: float in [-1.0, 1.0]:
		var edge := core + across * width * side - Vector3.UP * width * 0.29
		Meshes.triangle(mesh, start, edge, crest, Vector3.UP,
			[Vector2(0.16, 0.0), Vector2(0.62, 0.58), Vector2(0.27, 0.83)])
		Meshes.triangle(mesh, crest, edge, finish, Vector3.UP,
			[Vector2(0.27, 0.83), Vector2(0.62, 0.58), Vector2(0.81, 1.0)])
		Meshes.triangle(mesh, start, edge, finish, Vector3.DOWN,
			[Vector2(0.12, 0.0), Vector2(0.30, 0.34), Vector2(0.72, 0.64)])
	for i in rows:
		var t := (float(i) + 0.2) / rows
		var root := start.lerp(finish, t)
		for j in 2:
			var angle := PI * float(j) + i * 1.18
			var side := across * cos(angle) + Vector3.UP * sin(angle)
			var direction := (side + along * rng.randf_range(0.45, 0.93)).normalized()
			var tip := root + direction * rng.randf_range(0.055, 0.115) * (1.0 - t * 0.42)
			var edge := direction.cross(along).normalized() * 0.009
			var middle := root.lerp(tip, 0.38)
			var shade := Vector2(rng.randf(), 0.2)
			Meshes.triangle(mesh, root, middle - edge, middle + edge, Vector3.UP, [shade, shade, shade])
			Meshes.triangle(mesh, middle - edge, tip, middle + edge, Vector3.UP, [shade, Vector2(shade.x, 1), shade])

func _swag() -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 24:
		var x := CABLE_SPAN * (float(i) / 24.0 - 0.5)
		var next := x + CABLE_SPAN / 24.0
		var a := Vector3(x, cable_height(x), 0.0)
		var b := Vector3(next, cable_height(next), 0.0)
		var lower := Vector3.DOWN * 0.07
		var front := Vector3.BACK * 0.042
		Meshes.triangle(mesh, a, b, b + lower, Vector3.BACK)
		Meshes.triangle(mesh, a, b + lower, a + lower, Vector3.BACK)
		Meshes.triangle(mesh, a - front, b - front, b + front, Vector3.UP)
		Meshes.triangle(mesh, a - front, b + front, a + front, Vector3.UP)
	return mesh.commit()

func _bow() -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Due asole vuote, con il nastro ripiegato sul nodo e due code a V.
	for side in [-1.0, 1.0]:
		for i in 20:
			var a := _bow_loop(side, TAU * float(i) / 20.0)
			var b := _bow_loop(side, TAU * float(i + 1) / 20.0)
			Meshes.triangle(mesh, a[0], b[0], b[1], Vector3.BACK)
			Meshes.triangle(mesh, a[0], b[1], a[1], Vector3.BACK)
		var a := Vector3(side * 0.03, -0.03, 0.03)
		var b := Vector3(side * 0.11, -0.05, 0.04)
		var c := Vector3(side * 0.25, -0.44, 0.01)
		var d := Vector3(side * 0.13, -0.49, -0.01)
		var notch := c.lerp(d, 0.5) + Vector3.UP * 0.07
		Meshes.triangle(mesh, a, b, notch, Vector3.BACK)
		Meshes.triangle(mesh, b, c, notch, Vector3.BACK)
		Meshes.triangle(mesh, a, notch, d, Vector3.BACK)
	return mesh.commit()

func _bow_loop(side: float, angle: float) -> PackedVector3Array:
	var reach := 0.5 - cos(angle) * 0.5
	var center := Vector3(side * (0.03 + reach * 0.47), reach * 0.13 + sin(angle) * 0.08, sin(angle) * 0.13)
	var edge := Vector3(-side * 0.02, 0.03 + 0.045 * reach, 0.02 * cos(angle))
	return PackedVector3Array([center - edge, center + edge])
