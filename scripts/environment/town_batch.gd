extends RefCounted
## Primitive ripetute raggruppate per forma e materiale; colore per istanza.
const Materials = preload("res://scripts/utilities/materials.gd")
const Meshes = preload("res://scripts/utilities/meshes.gd")
const FacadeMeshes = preload("res://scripts/environment/facade_meshes.gd")
const Quality = preload("res://scripts/utilities/quality.gd")
const TUFT_CHUNK := 80.0
const TUFT_VISIBLE := 150.0
const DETAIL_CHUNK := 180.0
const DETAIL_VISIBLE := 400.0
## Blocchi spaziali dei gruppi grandi: abbastanza piccoli da essere scartati fuori inquadratura,
## abbastanza grandi da non moltiplicare le chiamate di disegno. Misurato a Volpiano con il profilo mobile:
## con 160 m le primitive sono minime ma le chiamate molte; oltre 240 m le chiamate calano poco e le primitive crescono.
const CHUNK := 240.0
const CHUNK_MIN_INSTANCES := 300
const CHUNK_TAG := "_c"
## Sul mobile l'ombra del sole copre solo 60 m attorno alla camera, ma il passaggio d'ombra ridisegna per intero
## ogni blocco che la tocca, quasi sempre tutti i 240 m. Le stesse istanze vengono copiate in nodi «solo ombra»
## a blocchi più piccoli e i blocchi visibili smettono di proiettare: le ombre e l'immagine restano identiche.
const SHADOW_CHUNK := 80.0
const SHADOW_PREFIX := "Ombra_"
var spatial_details_enabled := false
var spatial_detail_active := false
var winter := false
var groups: Dictionary = {}
var shape_cache: Dictionary = {}
var instance_count: int = 0

func tube(a: Vector3, b: Vector3, diameter: float, color: Color, look: String = "metal") -> void:
	var delta := b - a
	if delta.length() < 0.001:
		return
	var up := delta.normalized()
	var right := up.cross(Vector3.FORWARD)
	if right.length_squared() < 0.01:
		right = up.cross(Vector3.RIGHT)
	right = right.normalized()
	var basis := Basis(right, up, right.cross(up)).scaled_local(Vector3(diameter, delta.length(), diameter))
	add_transform("trunk" if look == "bark" else "cylinder", Transform3D(basis, (a + b) * 0.5), color, look)

## `kind`: box, cylinder, sphere, blob, cone, car_body, car_glass, arch_frame, arch_fill.
## `look`: plain, foliage, glass, metal, paint, glow, marker, shutter, window, paving.
func add(kind: String, pos: Vector3, size: Vector3, color: Color, yaw: float = 0.0, look: String = "plain") -> void:
	var key := kind + "_" + look
	if kind == "tuft":
		# Ciuffi in blocchi da 80 m: ogni blocco sparisce con la distanza senza pesare sul resto della città.
		key += "_%d_%d" % [floori(pos.x / TUFT_CHUNK), floori(pos.z / TUFT_CHUNK)]
	elif spatial_details_enabled and spatial_detail_active:
		key += "_detail_%d_%d" % [floori(pos.x / DETAIL_CHUNK), floori(pos.z / DETAIL_CHUNK)]
	if not groups.has(key):
		groups[key] = {"kind": kind, "look": look, "transforms": [], "colors": []}
	var basis := Basis(Vector3.UP, yaw).scaled_local(size)
	groups[key].transforms.append(Transform3D(basis, pos))
	groups[key].colors.append(color)
	instance_count += 1

func add_transform(kind: String, transform: Transform3D, color: Color, look: String = "plain") -> void:
	var key := kind + "_" + look
	if not groups.has(key):
		groups[key] = {"kind": kind, "look": look, "transforms": [], "colors": []}
	groups[key].transforms.append(transform)
	groups[key].colors.append(color)
	instance_count += 1

func shape(kind: String, look: String = "plain") -> Mesh:
	match kind:
		"arch_frame":
			return FacadeMeshes.arch_frame()
		"arch_fill":
			return FacadeMeshes.arch_fill()
		"sphere":
			var sphere := SphereMesh.new()
			sphere.radius = 0.5
			sphere.height = 1.0
			# Sul mobile 120 triangoli invece di 224: quasi tutte le sfere misurano meno di 25 cm
			# (bulloni, pomelli, lampadine) e a 900p la sagoma non cambia.
			sphere.radial_segments = 10 if Quality.mobile() else 14
			sphere.rings = 5 if Quality.mobile() else 7
			return sphere
		"cylinder":
			var cylinder := CylinderMesh.new()
			cylinder.top_radius = 0.5
			cylinder.bottom_radius = 0.5
			cylinder.height = 1.0
			cylinder.radial_segments = 12
			# Senza deformazione dei vertici non servono anelli intermedi: 3 volte meno triangoli.
			# Le chiome (shader foliage) spostano i vertici e conservano la suddivisione.
			cylinder.rings = 4 if look == "foliage" else 1
			return cylinder
		"trunk":
			var trunk := CylinderMesh.new()
			trunk.top_radius = 0.32
			trunk.bottom_radius = 0.5
			trunk.height = 1.0
			trunk.radial_segments = 7
			return trunk
		"blob":
			return Meshes.canopy() if look == "foliage" else Meshes.blob()
		"cone":
			return Meshes.canopy(true) if look == "foliage" else Meshes.cone()
		"tuft":
			return Meshes.tuft()
		"planter":
			return Meshes.planter(16 if Quality.mobile() else 28)
		"planter_leaves":
			return Meshes.planter_leaves()
		"car_body":
			return Meshes.car_body()
		"car_glass":
			return Meshes.car_glass()
	return BoxMesh.new()

## Gruppi grandi in blocchi spaziali: Godot scarta per nodo, quindi un MultiMesh unico per tutta la città
## verrebbe elaborato per intero a ogni frame (e a ogni cascata d'ombra) anche se fuori inquadratura.
func flush(parent: Node3D) -> void:
	var split_shadows := Quality.mobile()
	for key: String in groups:
		var group: Dictionary = groups[key]
		var local: bool = group.kind == "tuft" or "_detail_" in key
		var nodes: Array[MultiMeshInstance3D] = []
		if local or group.transforms.size() < CHUNK_MIN_INSTANCES:
			nodes.append(add_node(parent, "Town_" + key, key, group, group.transforms, group.colors))
		else:
			var cells := split(group, CHUNK)
			for cell: Vector2i in cells:
				nodes.append(add_node(parent, "Town_%s%s%d_%d" % [key, CHUNK_TAG, cell.x, cell.y], key, group, cells[cell].transforms, cells[cell].colors))
		if not split_shadows or local or nodes[0].cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			continue
		var shadow_cells := split(group, SHADOW_CHUNK)
		# Gruppo raccolto in un solo blocco (un pacco, un addobbo): la copia non farebbe risparmiare nulla.
		if shadow_cells.size() < 2:
			continue
		for node in nodes:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for cell: Vector2i in shadow_cells:
			var shadow := add_node(parent, "%s%s_%d_%d" % [SHADOW_PREFIX, key, cell.x, cell.y], key, group, shadow_cells[cell].transforms, [])
			shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	groups.clear()

## Istanze del gruppo divise in celle quadrate di lato `size` (metri).
func split(group: Dictionary, size: float) -> Dictionary:
	var cells: Dictionary = {}
	for i in group.transforms.size():
		var origin: Vector3 = group.transforms[i].origin
		var cell := Vector2i(floori(origin.x / size), floori(origin.z / size))
		if not cells.has(cell):
			cells[cell] = {"transforms": [], "colors": []}
		cells[cell].transforms.append(group.transforms[i])
		cells[cell].colors.append(group.colors[i])
	return cells

## `colors` vuoto: istanze senza colore (le copie solo ombra, dove il colore non conta).
func add_node(parent: Node3D, node_name: String, key: String, group: Dictionary, transforms: Array, colors: Array) -> MultiMeshInstance3D:
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_colors = not colors.is_empty()
	# Una sola mesh per forma, condivisa da tutti i blocchi (e dalle loro copie d'ombra).
	var shape_key: String = group.kind + "|" + group.look
	if not shape_cache.has(shape_key):
		shape_cache[shape_key] = shape(group.kind, group.look)
	instances.mesh = shape_cache[shape_key]
	instances.instance_count = transforms.size()
	for i in instances.instance_count:
		instances.set_instance_transform(i, transforms[i])
		if instances.use_colors:
			instances.set_instance_color(i, colors[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = instances
	if group.look in ["foliage", "petals"]:
		var leaves := ""
		if group.look == "foliage" and group.kind in ["blob", "cone"]:
			leaves = "cypress" if group.kind == "cone" else "broadleaf"
		node.material_override = Materials.foliage(group.kind in ["tuft", "planter_leaves"], winter, leaves)
	else:
		node.material_override = Materials.instanced(group.look, winter)
	node.name = node_name
	if group.look in ["marker", "glow", "paving", "street_lamp"] or group.kind == "car_glass" or group.kind == "tuft":
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if "_detail_" in key:
		node.visibility_range_end = DETAIL_VISIBLE
		node.visibility_range_end_margin = 35.0
		node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	if group.kind == "tuft":
		node.visibility_range_end = TUFT_VISIBLE
		node.visibility_range_end_margin = 25.0
		node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	parent.add_child(node)
	return node

## Nome della forma raggruppata, senza l'indice del blocco spaziale (`Town_box_plain_c3_-2` → `Town_box_plain`).
static func group_name(node_name: String) -> String:
	var tag := node_name.rfind(CHUNK_TAG)
	if tag < 0:
		return node_name
	var suffix := node_name.substr(tag + CHUNK_TAG.length()).split("_")
	return node_name.substr(0, tag) if suffix.size() == 2 and suffix[0].is_valid_int() and suffix[1].is_valid_int() else node_name
