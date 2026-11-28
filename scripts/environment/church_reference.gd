extends RefCounted
## Dettagli illustrativi della facciata, ispirati alle immagini fornite per la missione 3.
const G = preload("res://scripts/utilities/geometry.gd")
const Materials = preload("res://scripts/utilities/materials.gd")

static func decorate(root: Node3D) -> void:
	var trim := Color("f0e4ca")
	var stripe := Color("d6bca0")
	# Posa schematica davanti alla facciata; l'area pedonale non diventa carreggiata.
	var square := G.box(root, Vector3(-10, -0.078, 0), Vector3(17, 0.025, 25), Color("a69c8d"))
	square.material_override = Materials.paving(Color("a99c8c"), 0.28)
	for i in 13:
		var y := 0.75 + i * 0.95
		var span := 19.6 if y < 9.0 else 11.6
		G.box(root, Vector3(-0.88, y, 0), Vector3(0.06, 0.35, span), stripe)
	# Lesene e fascia orizzontale caratterizzano la facciata a salienti.
	for z in [-9.4, -5.8, 5.8, 9.4]:
		G.box(root, Vector3(-1.0, 4.7, z), Vector3(0.14, 9.4, 0.28), trim)
	G.box(root, Vector3(-1.02, 8.9, 0), Vector3(0.16, 0.27, 19.5), trim)
	G.box(root, Vector3(-1.02, 12.9, 0), Vector3(0.16, 0.24, 11.5), trim)
	# Portale centrale ad arco acuto, con un pannello azzurro decorativo.
	G.box(root, Vector3(-1.07, 2.2, 0), Vector3(0.16, 4.4, 2.65), Color("533a30"))
	for z in [-1.45, 1.45]:
		G.box(root, Vector3(-1.18, 2.25, z), Vector3(0.18, 4.5, 0.18), trim)
		var arch := G.box(root, Vector3(-1.18, 5.05, z * 0.5), Vector3(0.18, 1.78, 0.18), trim)
		arch.rotation.x = 0.91 if z < 0 else -0.91
	G.box(root, Vector3(-1.15, 4.65, 0), Vector3(0.12, 0.55, 2.1), Color("6b96a3"))
	# Due monofore laterali e tre rosoni circolari.
	for z in [-7.2, 7.2]:
		G.box(root, Vector3(-1.07, 3.2, z), Vector3(0.15, 3.4, 0.95), Color("647d7c"))
		for side in [-1.0, 1.0]:
			G.box(root, Vector3(-1.18, 3.2, z + side * 0.58), Vector3(0.14, 3.7, 0.1), trim)
	rose(root, 0.0, 7.1, 1.12, trim)
	rose(root, -7.1, 7.1, 0.65, trim)
	rose(root, 7.1, 7.1, 0.65, trim)

static func rose(root: Node3D, z: float, y: float, radius: float, trim: Color) -> void:
	var frame := G.cylinder(root, Vector3(-1.1, y, z), radius + 0.15, 0.10, trim)
	frame.rotation.z = PI / 2.0
	var glass := G.cylinder(root, Vector3(-1.18, y, z), radius, 0.12, Color("7a979a"))
	glass.rotation.z = PI / 2.0
	for angle in [0.0, PI / 3.0, -PI / 3.0]:
		var bar := G.box(root, Vector3(-1.26, y, z), Vector3(0.06, radius * 1.75, 0.055), trim)
		bar.rotation.x = angle
