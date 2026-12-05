extends RefCounted
## Suddivide il suolo in poligoni senza superfici sovrapposte, mantenendo le UV di ciascun tratto.
const Meshes = preload("res://scripts/utilities/meshes.gd")
const CELL := 24.0
var layers: Dictionary = {}
var occupied: Dictionary = {}
var next_id := 0

func ribbon(builder: SurfaceTool, a: Vector3, b: Vector3, half_width: float, y: float, priority: int,
		frame: Transform3D = Transform3D.IDENTITY, junctions: Vector2 = Vector2(50, 50)) -> void:
	var axis := b - a
	axis.y = 0.0
	if axis.length_squared() < 0.0001:
		return
	var side := Vector2(axis.z, -axis.x).normalized() * half_width
	var start := Vector2(a.x, a.z)
	var end := Vector2(b.x, b.z)
	add(builder, PackedVector2Array([start + side, end + side, end - side, start - side]), y, priority, frame, junctions)

func disc(builder: SurfaceTool, center: Vector3, radius: float, y: float, priority: int,
		frame: Transform3D = Transform3D.IDENTITY) -> void:
	var outline := PackedVector2Array()
	for i in 12:
		var angle := TAU * float(i) / 12.0
		outline.append(Vector2(center.x, center.z) + Vector2.from_angle(angle) * radius)
	add(builder, outline, y, priority, frame, Vector2.ZERO)

func add(builder: SurfaceTool, outline: PackedVector2Array, y: float, priority: int,
		frame: Transform3D = Transform3D.IDENTITY, junctions: Vector2 = Vector2(50, 50)) -> void:
	if not layers.has(priority):
		layers[priority] = []
	layers[priority].append({"builder": builder, "outline": outline, "y": y, "frame": frame, "junctions": junctions})

func flush() -> void:
	var priorities := layers.keys()
	priorities.sort()
	for priority: int in priorities:
		for patch: Dictionary in layers[priority]:
			emit_patch(patch)
	layers.clear()
	occupied.clear()
	next_id = 0

func emit_patch(patch: Dictionary) -> void:
	var outline: PackedVector2Array = patch.outline
	var bounds := Meshes.polygon_bounds(outline)
	var low := Vector2i(floori(bounds.position.x / CELL), floori(bounds.position.y / CELL))
	var high := Vector2i(floori(bounds.end.x / CELL), floori(bounds.end.y / CELL))
	var neighbors: Dictionary = {}
	for x in range(low.x, high.x + 1):
		for z in range(low.y, high.y + 1):
			for previous: Dictionary in occupied.get(Vector2i(x, z), []):
				neighbors[previous.id] = previous
	var pieces: Array[PackedVector2Array] = [outline]
	for previous: Dictionary in neighbors.values():
		if not bounds.intersects(previous.bounds):
			continue
		var rest: Array[PackedVector2Array] = []
		for piece in pieces:
			if Geometry2D.intersect_polygons(piece, previous.outline).is_empty():
				rest.append(piece)
			else:
				rest.append_array(Meshes.subtract_polygon(piece, previous.outline))
		pieces = rest
		if pieces.is_empty():
			return
	var emitted := false
	var frame: Transform3D = patch.frame
	var has_frame := frame != Transform3D.IDENTITY
	var junctions: Vector2 = patch.junctions
	var builder: SurfaceTool = patch.builder
	for piece in pieces:
		var indices := Geometry2D.triangulate_polygon(piece)
		if indices.is_empty():
			continue
		emitted = true
		# Triangulate restituisce avvolgimento positivo su XZ, frontale verso l'alto in Godot.
		for index in indices:
			var p := piece[index]
			var vertex := Vector3(p.x, patch.y, p.y)
			var local := frame * vertex
			builder.set_normal(Vector3.UP)
			builder.set_uv(Vector2(local.x, local.z) if has_frame else Vector2.ZERO)
			builder.set_uv2(junctions + Vector2(local.x, -local.x) if has_frame else Vector2.ZERO)
			builder.add_vertex(vertex)
	if emitted:
		var record := {"id": next_id, "outline": outline, "bounds": bounds}
		next_id += 1
		for x in range(low.x, high.x + 1):
			for z in range(low.y, high.y + 1):
				var cell := Vector2i(x, z)
				if not occupied.has(cell):
					occupied[cell] = []
				occupied[cell].append(record)
