extends RefCounted
## Stesso fascio della destinazione usato nelle prime missioni.
const Materials = preload("res://scripts/utilities/materials.gd")

static func add_to(parent: Node3D) -> MeshInstance3D:
	var beam := MeshInstance3D.new()
	beam.name = "FascioDiLuce"
	var column := CylinderMesh.new()
	column.top_radius = 3.6
	column.bottom_radius = 3.9
	column.height = 1.0
	column.radial_segments = 32
	column.cap_top = false
	column.cap_bottom = false
	beam.mesh = column
	beam.scale = Vector3(1, 36, 1)
	beam.position.y = 18.0
	beam.material_override = Materials.beacon()
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(beam)
	return beam
