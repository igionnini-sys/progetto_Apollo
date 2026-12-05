extends Node3D
## Ghirlanda posteriore di Apollo durante lo speciale di Natale.
const G = preload("res://scripts/utilities/geometry.gd")
const Materials = preload("res://scripts/utilities/materials.gd")
const Batch = preload("res://scripts/environment/christmas_batch.gd")

const GREEN := Color("244c3c")
const RED := Color("a82432")
const GOLD := Color("d9ad58")

func _ready() -> void:
	name = "AddobbiNataliziApollo"
	_rear_wreath()


func _rear_wreath() -> void:
	# Base e piccoli rametti sovrapposti danno volume senza un anello liscio.
	var wreath := Node3D.new()
	wreath.name = "GhirlandaPosteriore"
	wreath.position = Vector3(0, 1.77, 2.735)
	add_child(wreath)
	var base := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.205
	torus.outer_radius = 0.285
	torus.rings = 32
	base.mesh = torus
	base.material_override = G.material(GREEN)
	base.rotation.x = PI / 2.0
	wreath.add_child(base)
	var batch := Batch.new()
	var foliage := MultiMesh.new()
	foliage.transform_format = MultiMesh.TRANSFORM_3D
	foliage.use_colors = true
	foliage.mesh = batch.shape("spruce")
	foliage.instance_count = 54
	for i in foliage.instance_count:
		var angle := TAU * float(i) / 27.0
		var radius := 0.237 if i < 27 else 0.259
		var radial := Vector3(sin(angle), cos(angle), 0.0)
		var p := radial * radius + Vector3.BACK * (0.044 + 0.009 * (i % 3))
		var tangent := radial.cross(Vector3.BACK) + radial * (0.11 if i < 27 else -0.25)
		var basis := Basis.looking_at(-tangent, Vector3.BACK).scaled_local(Vector3(0.12, 0.17, 0.14))
		foliage.set_instance_transform(i, Transform3D(basis, p))
		foliage.set_instance_color(i, [Color("396a4b"), Color("53805a"), Color("315740")][i % 3])
	var branches := MultiMeshInstance3D.new()
	branches.multimesh = foliage
	branches.material_override = Materials.instanced("wreath")
	wreath.add_child(branches)
	# Bacche e piccoli punti dorati, distribuiti sul verde.
	for i in 10:
		var angle := TAU * (float(i) + 0.3) / 10.0
		var berry := G.sphere(wreath, Vector3(sin(angle) * 0.242, cos(angle) * 0.242, 0.068), 0.026, RED if i % 2 == 0 else GOLD)
		berry.material_override = Materials.paint(RED if i % 2 == 0 else GOLD, 0.27)
	var knot := Vector3(0, -0.207, 0.088)
	batch.add("bow", knot, Vector3.ONE * 0.39, RED, 0.0, "satin")
	batch.add("sphere", knot, Vector3(0.063, 0.065, 0.072), RED, 0.0, "satin")
	batch.flush(wreath)
