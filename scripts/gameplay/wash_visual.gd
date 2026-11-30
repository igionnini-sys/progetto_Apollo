extends Node3D
## Macchie proiettate sulla vernice di questo veicolo e animazioni del lavaggio.
const G = preload("res://scripts/utilities/geometry.gd")
const Paint = preload("res://assets/shaders/vehicle_paint.gdshader")
const WashSupplies = preload("res://scripts/gameplay/wash_supplies.gd")
var dirt: Node3D
var other_dirt: Node3D
var foam_active := false
var foam_spots := PackedFloat32Array([0, 0, 0, 0, 0])
var droplets: Node3D
var shine: Node3D
var supplies: Node3D
var effect_tween: Tween
var painted_meshes: Dictionary = {}
var paint_variants: Dictionary = {}

func _ready() -> void:
	name = "EffettiAutolavaggio"
	dirt = Node3D.new()
	dirt.name = "Macchie"
	add_child(dirt)
	other_dirt = Node3D.new()
	other_dirt.name = "AltreMacchie"
	add_child(other_dirt)
	droplets = Node3D.new()
	droplets.name = "Gocce"
	add_child(droplets)
	shine = Node3D.new()
	shine.name = "Brillantezza"
	add_child(shine)
	supplies = Node3D.new()
	supplies.name = "OccorrenteLavaggio"
	add_child(supplies)
	supplies.hide()
	add_spots(dirt, [Vector3(1.04, 1.17, -1.31), Vector3(1.04, 1.58, -0.29),
		Vector3(1.04, 0.99, 0.65), Vector3(1.04, 1.69, 1.56), Vector3(1.04, 0.92, 2.14)])
	add_spots(other_dirt, [Vector3(-1.04, 1.16, -1.3), Vector3(-1.04, 1.51, 0.15), Vector3(-1.04, 1.04, 1.54),
		Vector3(-0.46, 1.48, -2.48), Vector3(0.51, 1.36, -2.61),
		Vector3(-0.51, 1.42, 2.65), Vector3(0.46, 1.81, 2.65), Vector3(0.30, 0.95, 2.65)])
	prepare_paint()
	for spot: Node3D in dirt.get_children():
		var group := Node3D.new()
		group.position = spot.position + Vector3(0.04, 0, 0)
		droplets.add_child(group)
		for offset in [Vector3(-0.01, 0.1, -0.13), Vector3(0.0, -0.08, 0.08), Vector3(0, 0.13, 0.15)]:
			var drop := G.sphere(group, offset, 0.042, Color("82d6e9"))
			drop.scale = Vector3(0.35, 1.4, 0.75)
	for point in [Vector3(1.08, 1.75, -1.2), Vector3(1.08, 1.25, 0.5), Vector3(1.08, 1.8, 1.7)]:
		var glint := Node3D.new()
		glint.position = point
		shine.add_child(glint)
		G.box(glint, Vector3.ZERO, Vector3(0.035, 0.5, 0.055), Color("ffe389"))
		G.box(glint, Vector3.ZERO, Vector3(0.035, 0.055, 0.5), Color("ffe389"))
	set_stage(0)

func show_supplies(ground_height: float) -> void:
	if supplies.get_child_count() == 0:
		WashSupplies.build(supplies)
	var placement := supplies.global_position
	placement.y = ground_height
	supplies.global_position = placement
	supplies.show()

func add_spots(group: Node3D, points: Array[Vector3]) -> void:
	for point in points:
		var spot := Marker3D.new()
		spot.position = point
		group.add_child(spot)

func prepare_paint() -> void:
	var vehicle := get_parent() as Node3D
	var to_apollo := vehicle.global_transform.affine_inverse()
	for child in vehicle.get_node("Visual").find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		var original := mesh.material_override as ShaderMaterial
		if original == null or original.shader != Paint:
			continue
		var frame := to_apollo * mesh.global_transform
		if not paint_variants.has(frame):
			var stained := original.duplicate() as ShaderMaterial
			stained.set_shader_parameter("mesh_to_apollo", frame)
			paint_variants[frame] = stained
		painted_meshes[mesh] = original
		mesh.material_override = paint_variants[frame]

func _exit_tree() -> void:
	for mesh: MeshInstance3D in painted_meshes:
		if is_instance_valid(mesh) and mesh.material_override in paint_variants.values():
			mesh.material_override = painted_meshes[mesh]

func update_stains() -> void:
	var packed := PackedVector4Array()
	for group: Node3D in [dirt, other_dirt]:
		for spot: Node3D in group.get_children():
			var p := spot.position
			packed.append(Vector4(p.x, p.y, p.z, 1.0 if group.visible and spot.visible else 0.0))
	for paint: ShaderMaterial in paint_variants.values():
		paint.set_shader_parameter("tomato_spots", packed)
		paint.set_shader_parameter("wash_enabled", dirt.visible or other_dirt.visible or foam_active)
		paint.set_shader_parameter("soap_foam", foam_active)
		paint.set_shader_parameter("foam_spots", foam_spots)

## 0 sporco, 1 insaponato, 2 strofinato, 3 sciacquato, 4 asciutto.
func set_stage(stage: int) -> void:
	if not is_instance_valid(dirt):
		return
	dirt.visible = stage < 2
	other_dirt.visible = stage < 2
	foam_active = stage == 1 or stage == 2
	if stage == 0:
		foam_spots.fill(0.0)
		for spot: Node3D in dirt.get_children():
			spot.show()
	elif stage == 1:
		foam_spots.fill(1.0)
	elif stage == 3:
		for group: Node3D in droplets.get_children():
			group.show()
	update_stains()
	droplets.visible = stage == 3
	shine.visible = stage >= 4
	if is_instance_valid(effect_tween):
		effect_tween.kill()
	droplets.position = Vector3.ZERO
	shine.scale = Vector3.ONE
	if not is_inside_tree() or get_tree().get_meta("apollo_reduced_motion", false):
		return
	if stage == 3:
		droplets.position.y = 0.35
		effect_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		effect_tween.tween_property(droplets, "position:y", 0.0, 0.5).set_trans(Tween.TRANS_SINE)
	elif stage >= 4:
		shine.scale = Vector3.ONE * 0.8
		effect_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		effect_tween.tween_property(shine, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func wash_spot(stage: int, index: int) -> void:
	if stage == 0:
		foam_active = true
		foam_spots[index] = 1.0
		update_stains()
	elif stage == 1:
		scrub(index)
	elif stage == 2:
		foam_spots[index] = 0.0
		update_stains()
	elif stage == 3:
		droplets.get_child(index).hide()

## Elimina solo la macchia scelta, lasciando intatte le altre.
func scrub(index: int) -> bool:
	if index < 0 or index >= dirt.get_child_count():
		return false
	var spot: Node3D = dirt.get_child(index)
	if not spot.visible:
		return false
	spot.hide()
	update_stains()
	return true

func spots_remaining() -> int:
	var count := 0
	for spot in dirt.get_children():
		if spot.visible:
			count += 1
	return count
