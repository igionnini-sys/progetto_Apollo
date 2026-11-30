extends Node3D
## Ghirlanda posteriore di Apollo durante lo speciale di Natale.
const G = preload("res://scripts/utilities/geometry.gd")
const Materials = preload("res://scripts/utilities/materials.gd")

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
	var sprig := SphereMesh.new()
	sprig.radius = 0.055
	sprig.height = 0.11
	sprig.radial_segments = 8
	sprig.rings = 4
	var foliage := MultiMesh.new()
	foliage.transform_format = MultiMesh.TRANSFORM_3D
	foliage.use_colors = true
	foliage.mesh = sprig
	foliage.instance_count = 64
	for i in 64:
		var angle := TAU * float(i) / 32.0
		var row := i / 32
		var radius := 0.235 + (0.025 if row == 0 else -0.025)
		var p := Vector3(sin(angle) * radius, cos(angle) * radius, 0.025 + 0.008 * (i % 3))
		var basis := Basis(Vector3.FORWARD, -angle + (0.38 if row == 0 else -0.38)).scaled(Vector3(0.55, 1.55, 0.65))
		foliage.set_instance_transform(i, Transform3D(basis, p))
		foliage.set_instance_color(i, [Color("315e43"), Color("3e7050"), Color("284f3b")][i % 3])
	var branches := MultiMeshInstance3D.new()
	branches.multimesh = foliage
	branches.material_override = Materials.instanced("foliage_simple")
	wreath.add_child(branches)
	# Bacche e piccoli punti dorati, distribuiti sul verde.
	for i in 10:
		var angle := TAU * (float(i) + 0.3) / 10.0
		var berry := G.sphere(wreath, Vector3(sin(angle) * 0.242, cos(angle) * 0.242, 0.068), 0.026, RED if i % 2 == 0 else GOLD)
		berry.material_override = Materials.paint(RED if i % 2 == 0 else GOLD, 0.27)
	# Fiocco di stoffa sul bordo inferiore, con due code.
	for side in [-1.0, 1.0]:
		var tail := G.box(wreath, Vector3(side * 0.055, -0.300, 0.075), Vector3(0.065, 0.16, 0.018), RED)
		tail.rotation.z = side * 0.23
		var loop := G.sphere(wreath, Vector3(side * 0.075, -0.225, 0.09), 0.085, RED)
		loop.scale = Vector3(1.0, 0.55, 0.32)
		loop.rotation.z = side * 0.30
	G.sphere(wreath, Vector3(0, -0.225, 0.115), 0.038, Color("c63d42"))
