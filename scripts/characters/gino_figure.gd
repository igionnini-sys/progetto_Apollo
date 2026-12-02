extends Node3D
## Gino alla guida del suo furgoncino: fruttivendolo dai capelli ricci e dai baffi, camicia rossa con le maniche
## rimboccate e grembiule beige. Figura cartoon dalle proporzioni raccolte (testa grande, busto corto) pensata per
## la cabina bassa del Fiorino. Origine al centro del sedile, sulla seduta; fronte -Z; unità in metri.
const Materials = preload("res://scripts/utilities/materials.gd")
const VehicleMesh = preload("res://scripts/vehicles/vehicle_mesh.gd")
const SKIN := Color("d8a678")
const SKIN_SHADE := Color("c58f62")
const HAIR := Color("2a1c16")
const SHIRT := Color("b5271d")
const APRON := Color("d8c39b")
const TROUSERS := Color("38404a")
const SHOES := Color("1c1c1e")
## Volante del Fiorino rispetto all'origine del sedile (sedile in (-0.35, 0.97), volante in (-0.35, 1.1, -0.47)).
const WHEEL_CENTER := Vector3(0.0, 0.13, -0.47)
const WHEEL_RADIUS := 0.1625
var head_pivot: Node3D

func _ready() -> void:
	name = "Gino_alla_guida"
	torso()
	head()
	arms()
	legs()

func cloth(color: Color, roughness: float = 0.85) -> Material:
	return Materials.plastic(color, roughness)

func skin_material(color: Color = SKIN) -> Material:
	return Materials.plastic(color, 0.52)

func put(parent: Node3D, mesh: Mesh, pos: Vector3, material: Material, part_name: String) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = material
	item.position = pos
	parent.add_child(item)
	item.name = part_name
	return item

func ball(parent: Node3D, pos: Vector3, radius: float, material: Material, part_name: String, squash: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radius = radius
	shape.height = radius * 2.0
	shape.radial_segments = 20
	shape.rings = 10
	var item := put(parent, shape, pos, material, part_name)
	item.scale = squash
	return item

func box(parent: Node3D, pos: Vector3, size: Vector3, radius: float, material: Material, part_name: String) -> MeshInstance3D:
	var item := VehicleMesh.rounded_box(parent, pos, size, radius, Color.WHITE, part_name)
	item.material_override = material
	return item

## Arto a capsula tra due punti: le estremità tonde si fondono con spalle, gomiti e ginocchia.
func limb(a: Vector3, b: Vector3, radius: float, material: Material, part_name: String, parent: Node3D = null) -> MeshInstance3D:
	var shape := CapsuleMesh.new()
	shape.radius = radius
	shape.height = a.distance_to(b) + radius * 2.0
	shape.radial_segments = 14
	shape.rings = 4
	var item := put(parent if parent != null else self, shape, (a + b) * 0.5, material, part_name)
	item.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))
	return item

func torso() -> void:
	var shirt := cloth(SHIRT)
	box(self, Vector3(0, 0.15, -0.085), Vector3(0.215, 0.23, 0.155), 0.05, shirt, "Busto")
	for side in [-1.0, 1.0]:
		ball(self, Vector3(side * 0.108, 0.245, -0.085), 0.04, shirt, "Spalla")
	# Colletto aperto e grembiule da fruttivendolo con bretelle e taschino.
	for side in [-1.0, 1.0]:
		var collar := box(self, Vector3(side * 0.034, 0.262, -0.148), Vector3(0.046, 0.03, 0.012), 0.005, cloth(Color("a3221a")), "Colletto")
		collar.rotation = Vector3(-0.35, 0.0, side * -0.55)
	var apron := cloth(APRON)
	box(self, Vector3(0, 0.1, -0.1645), Vector3(0.17, 0.17, 0.012), 0.012, apron, "Grembiule")
	box(self, Vector3(0.035, 0.075, -0.1735), Vector3(0.06, 0.045, 0.01), 0.008, cloth(APRON.darkened(0.1)), "TaschinoGrembiule")
	for side in [-1.0, 1.0]:
		limb(Vector3(side * 0.055, 0.18, -0.1665), Vector3(side * 0.06, 0.255, -0.1635), 0.0075, apron, "BrettellaGrembiule")
	box(self, Vector3(0, 0.025, -0.085), Vector3(0.2, 0.06, 0.155), 0.03, cloth(TROUSERS), "Bacino")

func head() -> void:
	head_pivot = Node3D.new()
	head_pivot.position = Vector3(0, 0.29, -0.09)
	add_child(head_pivot)
	head_pivot.name = "Testa"
	var skin := skin_material()
	var hair := Materials.plastic(HAIR, 0.78)
	limb(Vector3(0, 0.255, -0.09), Vector3(0, 0.295, -0.09), 0.03, skin, "Collo")
	# Viso: cranio leggermente più alto che largo, mento appena pronunciato.
	ball(head_pivot, Vector3(0, 0.055, 0), 0.084, skin, "Cranio", Vector3(1.0, 1.04, 1.0))
	ball(head_pivot, Vector3(0, 0.0, -0.034), 0.05, skin, "Mento", Vector3(1.0, 0.78, 0.86))
	for side in [-1.0, 1.0]:
		ball(head_pivot, Vector3(side * 0.083, 0.05, 0.008), 0.02, skin, "Orecchio", Vector3(0.55, 1.0, 0.8))
		# Guance appena in rilievo e sopracciglio folto.
		ball(head_pivot, Vector3(side * 0.047, 0.022, -0.06), 0.02, skin_material(SKIN.lightened(0.02)), "Guancia", Vector3(1.0, 0.9, 0.7))
		var eye_x: float = side * 0.032
		ball(head_pivot, Vector3(eye_x, 0.06, -0.0775), 0.0125, Materials.plastic(Color("f6f1e8"), 0.3), "Occhio", Vector3(1.05, 0.9, 0.55))
		ball(head_pivot, Vector3(eye_x, 0.06, -0.0815), 0.0072, Materials.plastic(Color("2c1d14"), 0.25), "Pupilla", Vector3(1.0, 1.0, 0.5))
		var brow := box(head_pivot, Vector3(eye_x, 0.082, -0.0795), Vector3(0.036, 0.011, 0.012), 0.005, hair, "Sopracciglio")
		brow.rotation.z = side * -0.16
	ball(head_pivot, Vector3(0, 0.042, -0.0875), 0.0145, skin_material(SKIN_SHADE), "Naso", Vector3(0.9, 1.1, 1.0))
	# Baffi neri e sorriso aperto, più chiaro all'interno.
	for side in [-1.0, 1.0]:
		var moustache := limb(Vector3(side * 0.004, 0.0185, -0.0895), Vector3(side * 0.034, 0.0135, -0.0835), 0.0105, hair, "Baffo", head_pivot)
		moustache.scale = Vector3(1.0, 1.0, 0.75)
		limb(Vector3(side * 0.034, 0.0135, -0.0835), Vector3(side * 0.043, 0.0, -0.077), 0.0085, hair, "PuntaBaffo", head_pivot)
	box(head_pivot, Vector3(0, -0.005, -0.0815), Vector3(0.05, 0.012, 0.01), 0.005, Materials.plastic(Color("8c3f3a"), 0.4), "Bocca")
	box(head_pivot, Vector3(0, -0.0015, -0.0865), Vector3(0.034, 0.005, 0.005), 0.0025, Materials.plastic(Color("f1ebe0"), 0.35), "Denti")
	# Angoli della bocca all'insù: un sorriso, non uno stupore.
	for side in [-1.0, 1.0]:
		ball(head_pivot, Vector3(side * 0.028, 0.0035, -0.0795), 0.0065, Materials.plastic(Color("7f3733"), 0.45), "AngoloBocca")
	# Capelli ricci: calotta scura e tanti ricci piccoli attorno e sopra, basette e nuca.
	ball(head_pivot, Vector3(0, 0.082, 0.014), 0.088, hair, "Calotta", Vector3(1.0, 0.72, 1.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	for i in 16:
		var angle := TAU * float(i) / 16.0 + rng.randf() * 0.3
		var ring := 0.07 + rng.randf() * 0.012
		var height := 0.092 + rng.randf() * 0.022
		ball(head_pivot, Vector3(cos(angle) * ring, height, 0.012 + sin(angle) * ring * 0.95), 0.021 + rng.randf() * 0.007, hair, "Riccio")
	for i in 5:
		ball(head_pivot, Vector3(-0.03 + 0.015 * float(i), 0.132 + rng.randf() * 0.008, -0.045 + rng.randf() * 0.02), 0.021, hair, "RiccioFronte")
	for side in [-1.0, 1.0]:
		ball(head_pivot, Vector3(side * 0.077, 0.074, -0.028), 0.017, hair, "Basetta", Vector3(0.55, 1.5, 0.9))
	ball(head_pivot, Vector3(0, 0.03, 0.062), 0.05, hair, "Nuca", Vector3(1.0, 0.75, 0.85))

func arms() -> void:
	var sleeve := cloth(SHIRT)
	var skin := skin_material()
	var cuff := cloth(SHIRT.darkened(0.12))
	for side in [-1.0, 1.0]:
		var shoulder := Vector3(side * 0.118, 0.235, -0.09)
		var hand := WHEEL_CENTER + Vector3(side * WHEEL_RADIUS, -0.006, 0.0)
		var elbow := shoulder.lerp(hand, 0.5) + Vector3(side * 0.035, -0.045, 0.0)
		limb(shoulder, elbow, 0.031, sleeve, "BraccioCamicia")
		ball(self, elbow, 0.033, sleeve, "Gomito")
		# Manica rimboccata: fascia più scura, poi avambraccio nudo e mano che stringe il volante.
		var forearm_start := elbow.lerp(hand, 0.2)
		limb(elbow, forearm_start, 0.034, cuff, "ManicaRimboccata")
		limb(forearm_start, hand - (hand - elbow).normalized() * 0.02, 0.026, skin, "Avambraccio")
		ball(self, hand, 0.03, skin, "Mano", Vector3(1.0, 0.9, 1.2))
		for finger in 3:
			ball(self, hand + Vector3(side * 0.012 * float(finger - 1), 0.016, 0.014 - 0.006 * float(finger)), 0.011, skin, "Dito")

func legs() -> void:
	var trousers := cloth(TROUSERS)
	var shoes := Materials.plastic(SHOES, 0.55)
	for side in [-1.0, 1.0]:
		var hip := Vector3(side * 0.055, 0.045, -0.12)
		var knee := Vector3(side * 0.06, 0.07, -0.29)
		var foot := Vector3(side * 0.06, 0.012, -0.345)
		limb(hip, knee, 0.048, trousers, "Coscia")
		ball(self, knee, 0.049, trousers, "Ginocchio")
		limb(knee, foot + Vector3(0, 0.04, 0.0), 0.04, trousers, "Gamba")
		box(self, foot + Vector3(0, 0.0, -0.025), Vector3(0.075, 0.042, 0.125), 0.02, shoes, "Scarpa")

## La testa segue lo sterzo (radianti, positivo a sinistra come nell'animazione di Gino).
func look(steer: float) -> void:
	if is_instance_valid(head_pivot):
		head_pivot.rotation.y = clampf(steer * 0.7, -0.35, 0.35)
		head_pivot.rotation.z = clampf(-steer * 0.08, -0.06, 0.06)
