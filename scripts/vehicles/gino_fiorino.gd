extends Node3D
## Gino: furgoncino rosso a tetto alto, ispirato alle sagome dei piccoli furgoni anni '90.
## Geometria originale (nessun marchio, livrea o targa reale). Fronte -Z, lunghezza circa 3,75 m, origine a terra.
## Resa fotorealistica senza texture: vernice con clearcoat e sporco nei colori dei vertici, ruote tornite,
## passaruota, ottiche a più strati, guarnizioni, specchietti e cassette di frutta con listelli.
const GraphicsLevels = preload("res://scripts/utilities/graphics_levels.gd")
const G = preload("res://scripts/utilities/geometry.gd")
const Materials = preload("res://scripts/utilities/materials.gd")
const VehicleMesh = preload("res://scripts/vehicles/vehicle_mesh.gd")
const Quality = preload("res://scripts/utilities/quality.gd")
const MeshMerge = preload("res://scripts/utilities/mesh_merge.gd")
const WHEEL_RADIUS := 0.31
const AXLES := [-1.17, 1.13]
const BODY_HALF := 0.76
const WHEEL_X := 0.68
var red := Color("b91f23")
var black := Color("1f2326")
var wheels: Array[Node3D] = []
# Copie proprie: i materiali luminosi in cache sono condivisi e qui l'intensità cambia durante la guida.
var headlight_material: StandardMaterial3D = Materials.glow(Color("f7f1da"), 0.0).duplicate()
var brake_material: StandardMaterial3D = Materials.glow(Color("b01616"), 0.15).duplicate()
## Luci di retromarcia: lenti bianche nei fanali posteriori e due fasci verso il basso, accesi solo andando indietro.
var reverse_material: StandardMaterial3D = Materials.glow(Color("e8e4d4"), 0.0).duplicate()
var reverse_lights: Array[SpotLight3D] = []
var roof_crates: Array[Node3D] = []
var driver: Node3D
var _last_speed: float = 0.0
var _brake_level: float = 0.0
var _jolt: float = 0.0          # sobbalzo sulla buca, da 1 a 0
const BRAKE_OFF := 0.15
const BRAKE_ON := 2.6
var window: StandardMaterial3D = make_glass()
## Vetri della cassa e del portellone: fumé quasi opachi, dietro non c'è un abitacolo da mostrare.
var window_cargo: StandardMaterial3D = make_glass(0.94)
var rim_material: StandardMaterial3D
## Vernice con colore dai vertici (carrozzeria) e vernice a colore fisso (piccole parti: sportello, nervature).
var paint_material: ShaderMaterial
var paint_flat: ShaderMaterial
var rubber: Material
var bumper_plastic: Material
var chrome: StandardMaterial3D
var dark_metal: StandardMaterial3D

func _ready() -> void:
	make_materials()
	body()
	greenhouse()
	cargo_box()
	trim()
	front_end()
	rear_end()
	underbody()
	cab_interior()
	for axle in AXLES:
		for side in [-1.0, 1.0]:
			wheel_arch(side, axle)
			wheel(Vector3(side * WHEEL_X, WHEEL_RADIUS, axle), side)
	fruit_crates()
	GraphicsLevels.configure_vehicle(self)
	if Quality.mobile():
		merge_for_mobile()

## Circa 440 parti: sul mobile ognuna è una chiamata di disegno. Le parti fisse si fondono per materiale;
## ruote e cassette ruotano, saltano o si nascondono come blocchi unici e si fondono al loro interno.
## L'autista gira solo la testa, che resta un blocco a parte.
func merge_for_mobile() -> void:
	var started := Time.get_ticks_msec()
	var moving: Array = [driver]
	moving.append_array(wheels)
	moving.append_array(roof_crates)
	var removed := MeshMerge.merge_static(self, moving)
	var blocks: Array = []
	blocks.append_array(wheels)
	blocks.append_array(roof_crates)
	for block: Node3D in blocks:
		removed += MeshMerge.merge_static(block)
	var head: Node3D = driver.get("head_pivot")
	removed += MeshMerge.merge_static(driver, [head] if head != null else [])
	if head != null:
		removed += MeshMerge.merge_static(head)
	print("Gino: %d parti fuse in %d ms" % [removed, Time.get_ticks_msec() - started])

func make_materials() -> void:
	# Stessa famiglia di materiali di Apollo: vernice con strato trasparente, plastiche granulose, gomma con battistrada.
	paint_material = Materials.shader("fiorino_paint.gdshader")
	paint_flat = Materials.shader("fiorino_paint.gdshader", {"use_vertex_color": false, "base_color": Color("a01c20")})
	rubber = Materials.shader("vehicle_plastic.gdshader", {"tint": Color("141618")})
	bumper_plastic = Materials.shader("vehicle_plastic.gdshader", {"tint": Color("2a2e31")})
	# Cerchio in lamiera verniciata chiara: poco metallico, così non diventa uno specchio azzurro.
	rim_material = StandardMaterial3D.new()
	rim_material.albedo_color = Color("a9adab")
	rim_material.metallic = 0.0
	rim_material.roughness = 0.5
	chrome = Materials.metal(Color("d9dddd"), 0.12)
	dark_metal = Materials.metal(Color("2e3336"), 0.45)

## Vetri come quelli di Apollo: scuri e molto lucidi, abbastanza trasparenti da far vedere sedili e conducente.
static func make_glass(opacity: float = 0.36) -> StandardMaterial3D:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.10, 0.16, 0.18, opacity)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	glass.metallic = 0.0
	glass.metallic_specular = 0.6
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	return glass

## Sporco e vernice sbiadita: fango alla base, polvere sulle superfici orizzontali, tetto leggermente schiarito.
func shade(p: Vector3, base: Color) -> Color:
	var result := base
	var mud := 1.0 - smoothstep(0.36, 0.78, p.y)
	result = result.lerp(Color("5a4636"), mud * 0.12)
	var sun := smoothstep(1.4, 1.78, p.y) * 0.12 + smoothstep(0.85, 0.98, p.y) * smoothstep(-1.0, -1.8, p.z) * 0.08
	result = result.lerp(Color("d96a52"), sun)
	var streak := (sin(p.z * 23.0 + p.x * 3.0) * 0.5 + 0.5) * smoothstep(0.9, 0.5, p.y) * 0.06
	return result.darkened(streak)

## Solido a sezioni: ogni stazione è (z, semilarghezza, y basso, y alto, raggio spigolo, rastremazione del tetto).
func loft(stations: Array, color: Color, part_name: String) -> MeshInstance3D:
	var rings: Array = []
	for s: Array in stations:
		var ring: Array[Vector3] = []
		var z: float = s[0]
		var hw: float = s[1]
		var y0: float = s[2]
		var y1: float = s[3]
		var r: float = s[4]
		var ht: float = hw * (1.0 - float(s[5]))
		ring.append(Vector3(-hw, y0, z))
		for i in 9:
			var a := PI - (PI / 2.0) * float(i) / 8.0
			ring.append(Vector3(-ht + r + cos(a) * r, y1 - r + sin(a) * r, z))
		for i in 9:
			var a := PI / 2.0 - (PI / 2.0) * float(i) / 8.0
			ring.append(Vector3(ht - r + cos(a) * r, y1 - r + sin(a) * r, z))
		ring.append(Vector3(hw, y0, z))
		rings.append(ring)
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count: int = rings[0].size()
	for j in rings.size() - 1:
		var centre := Vector3(0, (float(stations[j][2]) + float(stations[j][3])) * 0.5, (float(stations[j][0]) + float(stations[j + 1][0])) * 0.5)
		for i in count - 1:
			add_triangle(builder, rings[j][i], rings[j + 1][i], rings[j + 1][i + 1], centre, color)
			add_triangle(builder, rings[j][i], rings[j + 1][i + 1], rings[j][i + 1], centre, color)
	# Tappi di testa e di coda.
	for end in [0, rings.size() - 1]:
		var outline := PackedVector2Array()
		for p: Vector3 in rings[end]:
			outline.append(Vector2(p.x, p.y))
		var tri_indices := Geometry2D.triangulate_polygon(outline)
		var beyond := Vector3(0, 0, -5.0 if end == 0 else 5.0)
		for k in range(0, tri_indices.size(), 3):
			var a: Vector3 = rings[end][tri_indices[k]]
			var b: Vector3 = rings[end][tri_indices[k + 1]]
			var c: Vector3 = rings[end][tri_indices[k + 2]]
			add_triangle(builder, a, b, c, (a + b + c) / 3.0 - beyond, color)
	builder.index()
	builder.generate_normals()
	var item := G.mesh(self, builder.commit(), Vector3.ZERO, color)
	item.material_override = paint_material
	item.name = part_name
	return item

func add_triangle(builder: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, centre: Vector3, color: Color) -> void:
	var outward := (a + b + c) / 3.0 - centre
	if (b - a).cross(c - a).dot(outward) > 0.0:
		var swap := b
		b = c
		c = swap
	for p in [a, b, c]:
		builder.set_color(shade(p, color))
		builder.add_vertex(p)

## Scatola arrotondata con un materiale dato.
func rbox(pos: Vector3, size: Vector3, radius: float, material: Material, part_name: String = "Raccordo") -> MeshInstance3D:
	var item := VehicleMesh.rounded_box(self, pos, size, radius, Color.WHITE, part_name)
	item.material_override = material
	return item

## Listello tra due punti: width lungo la direzione "up", depth ortogonale.
func bar(a: Vector3, b: Vector3, width: float, depth: float, up: Vector3, material: Material, part_name: String = "Profilo") -> MeshInstance3D:
	var item := G.box(self, (a + b) * 0.5, Vector3(width, depth, a.distance_to(b)), Color.WHITE)
	item.basis = Basis.looking_at(b - a, up)
	item.material_override = material
	item.name = part_name
	return item

func disc(parent: Node3D, pos: Vector3, radius: float, height: float, material: Material, axis: String = "x", segments: int = 24) -> MeshInstance3D:
	var item := G.cylinder(parent, pos, radius, height, Color.WHITE)
	(item.mesh as CylinderMesh).radial_segments = segments
	if axis == "x":
		item.rotation.z = PI / 2.0
	elif axis == "z":
		item.rotation.x = PI / 2.0
	item.material_override = material
	return item

func body() -> void:
	# Cofano basso e fiancate fino alla linea di cintura; il muso scende e si arrotonda.
	loft([
		[-1.86, 0.66, 0.42, 0.70, 0.11, 0.0],
		[-1.82, 0.71, 0.40, 0.75, 0.12, 0.0],
		[-1.60, 0.75, 0.37, 0.80, 0.13, 0.0],
		[-1.20, 0.76, 0.36, 0.88, 0.12, 0.0],
		[-0.95, 0.76, 0.36, 0.94, 0.12, 0.0],
		[0.15, 0.76, 0.36, 0.96, 0.09, 0.0]], red, "Carrozzeria")

func greenhouse() -> void:
	# Cabina vuota: solo un tetto sottile appoggiato sui montanti. I vetri sono trasparenti e lasciano vedere
	# sedili, plancia e Gino alla guida (prima era un blocco pieno dipinto di rosso sotto i vetri).
	loft([
		[-0.42, 0.69, 1.40, 1.465, 0.05, 0.06],
		[-0.20, 0.69, 1.41, 1.485, 0.06, 0.06],
		[0.07, 0.69, 1.43, 1.50, 0.07, 0.06]], red, "TettoCabina")
	# Pavimento e pareti dell'abitacolo scuri, rivestimento della parete dietro i sedili e fiancate interne delle porte.
	var lining := Materials.shader("vehicle_plastic.gdshader", {"tint": Color("23272a")})
	var floor_mat := rbox(Vector3(0, 0.972, -0.42), Vector3(1.34, 0.014, 1.0), 0.005, lining, "PavimentoCabina")
	floor_mat.name = "PavimentoCabina"
	rbox(Vector3(0, 1.22, 0.058), Vector3(1.36, 0.5, 0.02), 0.03, lining, "ParetePosteriore")
	for side in [-1.0, 1.0]:
		rbox(Vector3(side * 0.672, 1.0, -0.38), Vector3(0.03, 0.14, 0.82), 0.012, lining, "FiancataInternaPorta")
	var tilt := Vector3(0, 0.84, -0.54) * 0.03
	var screen := VehicleMesh.quad(self, Vector3(-0.62, 0.98, -0.88), Vector3(0.62, 0.98, -0.88), Vector3(0.58, 1.43, -0.38), Vector3(-0.58, 1.43, -0.38), Color("26373d"), "Parabrezza")
	screen.position = tilt
	screen.material_override = window
	# Guarnizione nera attorno al parabrezza, fascia in cima e tergicristalli.
	var corners := [Vector3(-0.62, 0.98, -0.88), Vector3(0.62, 0.98, -0.88), Vector3(0.58, 1.43, -0.38), Vector3(-0.58, 1.43, -0.38)]
	for i in 4:
		bar(corners[i] + tilt, corners[(i + 1) % 4] + tilt, 0.035, 0.022, Vector3(0, 0.6, -0.8), rubber, "GuarnizioneParabrezza")
	var cowl := G.box(self, Vector3(0, 0.985, -0.9), Vector3(1.26, 0.05, 0.1), black)
	cowl.name = "GriglieAeratore"
	cowl.rotation.x = 0.12
	cowl.material_override = rubber
	for x in [-0.6, 0.0]:
		var wiper := bar(Vector3(x, 1.012, -0.845), Vector3(x + 0.55, 1.03, -0.828), 0.016, 0.012, Vector3(0, 0.6, -0.8), rubber, "Tergicristallo")
		wiper.position += tilt * 1.6
	for side in [-1.0, 1.0]:
		var outline := PackedVector2Array([Vector2(-0.82, 1.02), Vector2(-0.46, 1.42), Vector2(0.06, 1.46), Vector2(0.06, 1.02)])
		var glass := VehicleMesh.side(self, outline, side * 0.699, Color("26373d"), "FinestrinoPorta")
		glass.material_override = window
		for i in outline.size():
			var p := outline[i]
			var q := outline[(i + 1) % outline.size()]
			bar(Vector3(side * 0.703, p.y, p.x), Vector3(side * 0.703, q.y, q.x), 0.026, 0.014, Vector3(side, 0, 0), rubber, "GuarnizioneFinestrino")
		rbox(Vector3(side * 0.70, 1.24, 0.065), Vector3(0.026, 0.5, 0.06), 0.008, rubber, "MontanteCentrale")
		# Specchietto: guscio, braccio e vetro.
		rbox(Vector3(side * 0.855, 1.13, -0.80), Vector3(0.07, 0.14, 0.17), 0.03, rubber, "Specchietto")
		rbox(Vector3(side * 0.82, 1.13, -0.805), Vector3(0.012, 0.115, 0.145), 0.005, Materials.metal(Color("7d8588"), 0.06), "VetroSpecchietto").rotation.y = side * 0.1
		bar(Vector3(side * 0.71, 1.04, -0.78), Vector3(side * 0.82, 1.1, -0.8), 0.03, 0.02, Vector3.UP, rubber, "BraccioSpecchietto")

func cargo_box() -> void:
	# Cassa con spigoli di testa e di coda raccordati e lieve rastremazione verso il retro.
	loft([
		[0.07, 0.74, 0.40, 1.66, 0.08, 0.0],
		[0.11, 0.76, 0.40, 1.73, 0.13, 0.0],
		[0.22, 0.77, 0.40, 1.76, 0.15, 0.0],
		[1.0, 0.77, 0.40, 1.765, 0.15, 0.0],
		[1.76, 0.765, 0.40, 1.76, 0.15, 0.0],
		[1.87, 0.75, 0.41, 1.735, 0.13, 0.0],
		[1.92, 0.73, 0.43, 1.68, 0.09, 0.0]], red, "Cassa")
	var cream := Materials.plastic(Color("ece3c8"), 0.55)
	var dark_red := paint_flat
	for side in [-1.0, 1.0]:
		# Linea di carattere e fascia decorativa crema sui fianchi.
		rbox(Vector3(side * 0.774, 0.74, 1.0), Vector3(0.012, 0.02, 1.7), 0.006, cream, "FasciaDecorativa")
		rbox(Vector3(side * 0.776, 0.69, 1.0), Vector3(0.01, 0.008, 1.7), 0.004, cream, "FilettoFascia")
		# Fascia protettiva in plastica nera lungo la cassa.
		rbox(Vector3(side * 0.778, 0.56, 1.0), Vector3(0.022, 0.1, 1.72), 0.011, rubber, "ProtezioneLaterale")
		# Finestrino laterale della cassa con cornice.
		var outline := PackedVector2Array([Vector2(0.45, 1.38), Vector2(1.05, 1.38), Vector2(1.05, 1.64), Vector2(0.45, 1.64)])
		var glass := VehicleMesh.side(self, outline, side * 0.774, Color("26373d"), "FinestrinoCassa")
		glass.material_override = window_cargo
		for i in outline.size():
			var p := outline[i]
			var q := outline[(i + 1) % outline.size()]
			bar(Vector3(side * 0.778, p.y, p.x), Vector3(side * 0.778, q.y, q.x), 0.03, 0.016, Vector3(side, 0, 0), rubber, "CornicineFinestrino")
		# Sportello del carburante a destra, nervatura sulla fiancata.
		if side > 0.0:
			rbox(Vector3(0.776, 1.0, 0.27), Vector3(0.012, 0.14, 0.14), 0.02, dark_red, "SportelloCarburante")
			disc(self, Vector3(0.784, 1.0, 0.27), 0.026, 0.006, chrome, "x", 18)
	for z in [0.5, 1.0, 1.5]:
		rbox(Vector3(0, 1.77, z), Vector3(1.0, 0.018, 0.12), 0.009, dark_red, "RilievoTetto")
	# Scritta laterale a due righe.
	for side in [-1.0, 1.0]:
		var title := G.label(self, "GINO", Vector3(side * 0.784, 1.12, 1.0), 64)
		title.rotation.y = side * PI / 2.0
		title.pixel_size = 0.0038
		title.modulate = Color("f3ead0")
		title.outline_size = 0
		var subtitle := G.label(self, "FRUTTA E VERDURA", Vector3(side * 0.784, 0.93, 1.0), 40)
		subtitle.rotation.y = side * PI / 2.0
		subtitle.pixel_size = 0.0034
		subtitle.modulate = Color("f3ead0")
		subtitle.outline_size = 0

func trim() -> void:
	for side in [-1.0, 1.0]:
		# Protezione laterale delle porte e soglia.
		rbox(Vector3(side * 0.768, 0.62, -0.4), Vector3(0.026, 0.09, 0.92), 0.012, rubber, "ProtezionePorta")
		var sill := rbox(Vector3(side * 0.765, 0.43, -0.4), Vector3(0.04, 0.09, 0.95), 0.02, rubber, "Sottoporta")
		sill.material_override = bumper_plastic
		# Tagli delle porte e maniglia.
		for z in [-0.86, 0.04]:
			rbox(Vector3(side * 0.762, 0.7, z), Vector3(0.008, 0.52, 0.01), 0.003, rubber, "LineaPorta")
		rbox(Vector3(side * 0.77, 0.9, -0.12), Vector3(0.026, 0.035, 0.13), 0.012, rubber, "ManigliaPorta")
		rbox(Vector3(side * 0.775, 0.935, -0.12), Vector3(0.01, 0.012, 0.11), 0.005, chrome, "TastoManiglia")
		# Montante A e cornice del tetto in tinta nera.
		# Montante A verniciato: un'unica fascia inclinata fra il bordo del parabrezza e quello del finestrino della porta.
		var tilt := Vector3(0, 0.84, -0.54) * 0.03
		var inner_low := Vector3(side * 0.62, 0.98, -0.88) + tilt
		var inner_high := Vector3(side * 0.58, 1.43, -0.38) + tilt
		var outer_high := Vector3(side * 0.699, 1.42, -0.46)
		var outer_low := Vector3(side * 0.699, 1.02, -0.82)
		for pass_index in 2:
			var pillar := VehicleMesh.quad(self, inner_low, inner_high, outer_high, outer_low, red, "MontanteA") if pass_index == 0 else VehicleMesh.quad(self, outer_low, outer_high, inner_high, inner_low, red, "MontanteA")
			pillar.material_override = paint_flat
		# Ripetitore laterale.
		rbox(Vector3(side * 0.77, 0.74, -1.6), Vector3(0.018, 0.035, 0.09), 0.008, Materials.glow(Color("e8921b"), 0.35), "RipetitoreLaterale")
	# Linea del cofano e gocciolatoio.
	for side in [-1.0, 1.0]:
		bar(Vector3(side * 0.7, 0.955, -1.1), Vector3(side * 0.67, 0.96, -0.95), 0.012, 0.006, Vector3.UP, rubber, "TaglioCofano")

func front_end() -> void:
	# Paraurti anteriore in plastica nera con presa d'aria e fendinebbia.
	rbox(Vector3(0, 0.4, -1.855), Vector3(1.6, 0.2, 0.16), 0.07, bumper_plastic, "ParaurtiAnteriore")
	rbox(Vector3(0, 0.355, -1.93), Vector3(0.9, 0.06, 0.03), 0.02, rubber, "PresaAria")
	for side in [-1.0, 1.0]:
		disc(self, Vector3(side * 0.62, 0.4, -1.935), 0.052, 0.012, rubber, "z", 20)
		disc(self, Vector3(side * 0.62, 0.4, -1.944), 0.038, 0.012, Materials.glow(Color("f1efe0"), 0.1), "z", 20)
		# Indicatore d'angolo ambra.
		rbox(Vector3(side * 0.755, 0.42, -1.86), Vector3(0.05, 0.08, 0.15), 0.025, Materials.glow(Color("e8921b"), 0.3), "FrecciaAngolo")
	# Griglia con cornice, lamelle cromate e stemma.
	rbox(Vector3(0, 0.59, -1.845), Vector3(0.7, 0.14, 0.05), 0.03, rubber, "Calandra")
	for i in 3:
		rbox(Vector3(0, 0.545 + i * 0.04, -1.875), Vector3(0.62, 0.012, 0.015), 0.005, chrome, "LamellaGriglia")
	disc(self, Vector3(0, 0.6, -1.88), 0.04, 0.012, chrome, "z", 24)
	disc(self, Vector3(0, 0.6, -1.887), 0.028, 0.006, Materials.plastic(Color("a31212"), 0.3), "z", 24)
	# Fari: guscio nero, cornice cromata, riflettore, lampada e lente trasparente.
	for side in [-1.0, 1.0]:
		var x: float = side * 0.5
		rbox(Vector3(x, 0.6, -1.838), Vector3(0.4, 0.17, 0.06), 0.04, rubber, "CorniceFaro")
		rbox(Vector3(x, 0.6, -1.862), Vector3(0.37, 0.145, 0.03), 0.035, chrome, "BordoFaro")
		var reflector := rbox(Vector3(x, 0.6, -1.872), Vector3(0.335, 0.115, 0.025), 0.03, Materials.metal(Color("aeb5b7"), 0.08), "RiflettoreFaro")
		reflector.name = "RiflettoreFaro"
		var bulb := G.sphere(self, Vector3(x - side * 0.02, 0.6, -1.884), 0.034, Color.WHITE)
		bulb.material_override = headlight_material
		bulb.name = "Faro"
		var inner := rbox(Vector3(x + side * 0.1, 0.6, -1.88), Vector3(0.09, 0.075, 0.02), 0.025, headlight_material, "AbbagliantePosizione")
		inner.name = "Faro"
		rbox(Vector3(x, 0.6, -1.89), Vector3(0.36, 0.135, 0.02), 0.03, Materials.glass(Color(0.92, 0.96, 1.0, 0.2)), "LenteFaro")
	# Targa anteriore con fascia blu.
	plate(Vector3(0, 0.4, -1.945), 1.0, -1.0)
	# Bocchette lavavetri.
	for x in [-0.25, 0.25]:
		disc(self, Vector3(x, 0.97, -1.0), 0.008, 0.01, rubber, "y", 8)

func rear_end() -> void:
	# Doppia porta posteriore: filo di separazione, cerniere, maniglia e guarnizione del lunotto.
	rbox(Vector3(0, 1.08, 1.917), Vector3(0.012, 1.1, 0.015), 0.004, rubber, "FessuraPorte")
	for x in [-0.36, 0.36]:
		var pane := PackedVector3Array([Vector3(x - 0.27, 1.12, 1.923), Vector3(x + 0.27, 1.12, 1.923), Vector3(x + 0.27, 1.64, 1.923), Vector3(x - 0.27, 1.64, 1.923)])
		var rear_glass := VehicleMesh.quad(self, pane[0], pane[1], pane[2], pane[3], Color("26373d"), "LunottoPosteriore")
		rear_glass.material_override = window_cargo
		for i in 4:
			bar(pane[i] + Vector3(0, 0, 0.002), pane[(i + 1) % 4] + Vector3(0, 0, 0.002), 0.03, 0.014, Vector3(0, 0, 1), rubber, "GuarnizioneLunotto")
	rbox(Vector3(0.1, 0.9, 1.93), Vector3(0.12, 0.035, 0.03), 0.014, rubber, "Maniglia")
	rbox(Vector3(-0.1, 0.9, 1.93), Vector3(0.05, 0.05, 0.02), 0.01, rubber, "Serratura")
	for x in [-0.72, 0.72]:
		for y in [0.62, 1.55]:
			rbox(Vector3(x, y, 1.91), Vector3(0.05, 0.12, 0.03), 0.012, rubber, "Cerniera")
	# Fari posteriori in gruppo ottico: stop, freccia e retromarcia.
	for side in [-1.0, 1.0]:
		var x: float = side * 0.7
		rbox(Vector3(x, 0.88, 1.915), Vector3(0.12, 0.42, 0.05), 0.03, rubber, "GuscioFanale")
		var stop := rbox(Vector3(x, 1.0, 1.935), Vector3(0.095, 0.17, 0.02), 0.025, brake_material, "FanaleRosso")
		stop.name = "FanaleRosso"
		rbox(Vector3(x, 0.84, 1.935), Vector3(0.095, 0.07, 0.02), 0.02, Materials.glow(Color("e8921b"), 0.2), "FrecciaPosteriore")
		rbox(Vector3(x, 0.74, 1.935), Vector3(0.095, 0.08, 0.02), 0.02, reverse_material, "Retromarcia")
		var reverse_beam := SpotLight3D.new()
		reverse_beam.name = "FascioRetromarcia"
		reverse_beam.position = Vector3(x, 0.78, 2.0)
		reverse_beam.rotation = Vector3(deg_to_rad(-40.0), PI, 0.0)
		reverse_beam.light_color = Color("fff3da")
		reverse_beam.light_energy = 1.4
		reverse_beam.spot_range = 5.5
		reverse_beam.spot_angle = 58.0
		reverse_beam.visible = false
		GraphicsLevels.configure_vehicle_light(reverse_beam)
		add_child(reverse_beam)
		reverse_lights.append(reverse_beam)
	# Paraspruzzi dietro le ruote posteriori e luce targa.
	for side in [-1.0, 1.0]:
		rbox(Vector3(side * 0.62, 0.3, 1.52), Vector3(0.26, 0.28, 0.014), 0.006, rubber, "Paraspruzzi")
		rbox(Vector3(side * 0.62, 0.17, 1.52), Vector3(0.26, 0.05, 0.02), 0.01, bumper_plastic, "BordoParaspruzzi")
	rbox(Vector3(0, 0.74, 1.95), Vector3(0.2, 0.03, 0.03), 0.01, bumper_plastic, "LuceTarga")
	# Paraurti posteriore a gradino, con superficie antiscivolo.
	rbox(Vector3(0, 0.4, 1.9), Vector3(1.62, 0.2, 0.18), 0.07, bumper_plastic, "ParaurtiPosteriore")
	rbox(Vector3(0, 0.505, 1.9), Vector3(1.4, 0.016, 0.16), 0.006, rubber, "GradinoAntiscivolo")
	plate(Vector3(0, 0.66, 1.945), 1.0, 1.0)
	for x in [-0.55, 0.55]:
		rbox(Vector3(x, 0.3, 1.99), Vector3(0.22, 0.1, 0.01), 0.004, Materials.plastic(Color("ba3a2a"), 0.4), "Catarifrangente")

## Targa con bordo e fascia blu; testo originale (nessuna targa reale).
func plate(pos: Vector3, scale_x: float, facing: float) -> void:
	var half_depth := 0.0075 * facing
	rbox(pos, Vector3(0.5 * scale_x, 0.115, 0.016), 0.006, Materials.plastic(Color("202428"), 0.5), "BordoTarga")
	rbox(pos + Vector3(0, 0, half_depth * 1.1), Vector3(0.485, 0.1, 0.01), 0.004, Materials.plastic(Color("f1efdb"), 0.4), "Targa")
	rbox(pos + Vector3(-0.2, 0, half_depth * 1.8), Vector3(0.05, 0.1, 0.008), 0.004, Materials.plastic(Color("2a4fa0"), 0.4), "FasciaBlu")
	var text := G.label(self, "GINO 91", pos + Vector3(0.02, 0, half_depth * 2.8), 26)
	text.pixel_size = 0.0027
	text.modulate = black
	text.outline_size = 0
	if facing < 0.0:
		text.rotation.y = PI

func underbody() -> void:
	G.box(self, Vector3(0, 0.33, 0.0), Vector3(1.3, 0.12, 3.5), Color("15181a")).name = "Sottoscocca"
	# Marmitta, terminale cromato, assale posteriore con balestre e traversa anteriore.
	var muffler := disc(self, Vector3(-0.45, 0.27, 1.45), 0.07, 0.42, dark_metal, "z", 16)
	muffler.name = "Marmitta"
	var exhaust := disc(self, Vector3(-0.45, 0.28, 1.86), 0.025, 0.2, chrome, "z", 14)
	exhaust.name = "Scarico"
	var axle_tube := disc(self, Vector3(0, 0.27, 1.13), 0.03, 1.2, dark_metal, "x", 12)
	axle_tube.name = "AssalePosteriore"
	for side in [-1.0, 1.0]:
		rbox(Vector3(side * 0.45, 0.31, 1.13), Vector3(0.06, 0.04, 0.9), 0.015, dark_metal, "Balestra")
	disc(self, Vector3(0, 0.25, -1.17), 0.03, 1.2, dark_metal, "x", 12)

func cab_interior() -> void:
	var fabric := Materials.plastic(Color("3a4046"), 0.9)
	var plastic := Materials.plastic(Color("23272b"), 0.7)
	rbox(Vector3(0, 1.03, -0.62), Vector3(1.3, 0.12, 0.36), 0.04, plastic, "Cruscotto")
	rbox(Vector3(-0.35, 1.1, -0.66), Vector3(0.3, 0.1, 0.12), 0.03, plastic, "Strumentazione")
	var steering := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.145
	ring.outer_radius = 0.18
	ring.ring_segments = 8
	ring.rings = 28
	steering.mesh = ring
	steering.material_override = rubber
	steering.position = Vector3(-0.35, 1.1, -0.47)
	steering.rotation.x = 1.0
	steering.name = "Volante"
	add_child(steering)
	disc(self, Vector3(-0.35, 1.09, -0.5), 0.03, 0.03, plastic, "y", 12).rotation.x = 1.0
	for x in [-0.35, 0.35]:
		rbox(Vector3(x, 0.9, -0.05), Vector3(0.44, 0.14, 0.42), 0.05, fabric, "Sedile")
		rbox(Vector3(x, 1.12, 0.04), Vector3(0.42, 0.44, 0.1), 0.05, fabric, "Schienale")
		rbox(Vector3(x, 1.4, 0.04), Vector3(0.24, 0.12, 0.07), 0.035, fabric, "Poggiatesta")
	rbox(Vector3(0, 0.95, -0.2), Vector3(0.1, 0.16, 0.32), 0.04, plastic, "ConsolleCentrale")
	# Gino alla guida: figura dedicata (capelli ricci, baffi, camicia rossa, grembiule), mani sul volante.
	driver = Node3D.new()
	driver.set_script(preload("res://scripts/characters/gino_figure.gd"))
	driver.position = Vector3(-0.35, 0.97, 0.0)
	add_child(driver)
	# Interno della cassa scuro, così i finestrini non lasciano vedere attraverso.
	G.box(self, Vector3(0, 1.2, 1.0), Vector3(1.4, 0.9, 1.5), Color("111416")).name = "InternoCassa"

## Passaruota: macchia scura con fascia interna più chiara (fodera di plastica) e bordo svasato a sezione arrotondata,
## che segue l'arco senza spigoli. Il bordo sporge dalla lamiera, così fa ombra e legge come un vero parafango.
func wheel_arch(side: float, axle: float) -> void:
	# La cassa è un filo più larga della cabina: il passaruota posteriore va appoggiato sulla sua fiancata.
	var x := side * (0.783 if axle > 0.0 else 0.762)
	var centre := Vector3(x, WHEEL_RADIUS, axle)
	var steps := 32
	var radius := 0.375
	var liner_radius := 0.335
	var arch_start := 0.12
	var arch_span := PI - 0.24
	var well := SurfaceTool.new()
	well.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in steps:
		var a0 := arch_start + arch_span * float(i) / steps
		var a1 := arch_start + arch_span * float(i + 1) / steps
		var outer0 := Vector3(x, WHEEL_RADIUS + sin(a0) * radius, axle - cos(a0) * radius)
		var outer1 := Vector3(x, WHEEL_RADIUS + sin(a1) * radius, axle - cos(a1) * radius)
		var inner0 := Vector3(x + side * 0.001, WHEEL_RADIUS + sin(a0) * liner_radius, axle - cos(a0) * liner_radius)
		var inner1 := Vector3(x + side * 0.001, WHEEL_RADIUS + sin(a1) * liner_radius, axle - cos(a1) * liner_radius)
		# Zona più scura verso l'alto, fodera più chiara in basso e ai lati.
		var dark := Color("050607")
		var liner := Color("1d2124")
		for tri in [[centre, inner0, inner1, dark, dark, dark], [inner0, outer0, outer1, liner, liner, liner], [inner0, outer1, inner1, liner, liner, liner]]:
			var pts: Array = [tri[0], tri[1], tri[2]]
			if (pts[1] - pts[0]).cross(pts[2] - pts[0]).x * side > 0.0:
				pts.reverse()
			for p: Vector3 in pts:
				well.set_normal(Vector3(side, 0, 0))
				well.set_color(dark if p.distance_to(centre) < liner_radius + 0.002 else liner)
				well.add_vertex(p)
	var well_node := MeshInstance3D.new()
	well_node.mesh = well.commit()
	var well_material := StandardMaterial3D.new()
	well_material.vertex_color_use_as_albedo = true
	well_material.roughness = 0.95
	well_node.material_override = well_material
	add_child(well_node)
	well_node.name = "Pozzetto"
	# Bordo svasato: sezione a mezzo tondo spazzata lungo l'arco, appoggiata sulla lamiera.
	var section := [Vector2(-0.024, 0.0), Vector2(-0.024, 0.012), Vector2(-0.016, 0.026), Vector2(-0.006, 0.033), Vector2(0.006, 0.033), Vector2(0.016, 0.026), Vector2(0.024, 0.012), Vector2(0.024, 0.0)]
	var lip := SurfaceTool.new()
	lip.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim_radius := radius + 0.03
	var rings: Array = []
	for i in steps + 1:
		var a := arch_start + arch_span * float(i) / steps
		var radial := Vector3(0, sin(a), -cos(a))
		var ring: Array[Vector3] = []
		for s: Vector2 in section:
			ring.append(Vector3(x + side * (s.y - 0.004), WHEEL_RADIUS, axle) + radial * (rim_radius + s.x))
		rings.append(ring)
	for i in steps:
		for j in section.size() - 1:
			var a: Vector3 = rings[i][j]
			var b: Vector3 = rings[i + 1][j]
			var c: Vector3 = rings[i + 1][j + 1]
			var d: Vector3 = rings[i][j + 1]
			for tri in [[a, b, c], [a, c, d]]:
				var outward: Vector3 = (tri[0] + tri[1] + tri[2]) / 3.0 - Vector3(x - side * 0.02, WHEEL_RADIUS, axle)
				if (tri[1] - tri[0]).cross(tri[2] - tri[0]).dot(outward) < 0.0:
					tri.reverse()
				for p: Vector3 in tri:
					lip.add_vertex(p)
	lip.generate_normals()
	var lip_node := MeshInstance3D.new()
	lip_node.mesh = lip.commit()
	lip_node.material_override = rubber
	add_child(lip_node)
	lip_node.name = "BordoPassaruota"

## Ruota: pneumatico con spalla bombata e battistrada (shader come Apollo), cerchio in lamiera stampata con canale,
## fori di aerazione, calotta centrale e dadi esagonali; dietro si vedono disco e pinza del freno e la valvola.
func wheel(pos: Vector3, side: float) -> void:
	var pivot := Node3D.new()
	pivot.position = pos
	add_child(pivot)
	var face := Node3D.new()
	face.rotation.y = 0.0 if side > 0.0 else PI
	pivot.add_child(face)
	var tyre_profile := PackedVector2Array([
		Vector2(-0.092, 0.19), Vector2(-0.097, 0.215), Vector2(-0.098, 0.25), Vector2(-0.092, 0.285), Vector2(-0.076, 0.304),
		Vector2(-0.06, 0.31), Vector2(-0.04, 0.31), Vector2(-0.035, 0.303), Vector2(-0.025, 0.303), Vector2(-0.02, 0.31),
		Vector2(0.02, 0.31), Vector2(0.025, 0.303), Vector2(0.035, 0.303), Vector2(0.04, 0.31), Vector2(0.06, 0.31),
		Vector2(0.076, 0.304), Vector2(0.092, 0.285), Vector2(0.098, 0.25), Vector2(0.097, 0.215), Vector2(0.092, 0.19),
		Vector2(0.088, 0.178), Vector2(0.080, 0.17)])
	var tyre := VehicleMesh.lathe(face, tyre_profile, Color("1b1d1f"), "Pneumatico", 56)
	tyre.material_override = Materials.shader("vehicle_rubber.gdshader")
	# Cerchio: bordino, canale, piatto ondulato verso il centro e calotta sporgente.
	var rim_profile := PackedVector2Array([
		Vector2(0.084, 0.198), Vector2(0.097, 0.194), Vector2(0.1, 0.184), Vector2(0.096, 0.172), Vector2(0.082, 0.166),
		Vector2(0.07, 0.164), Vector2(0.062, 0.15), Vector2(0.056, 0.125), Vector2(0.056, 0.095), Vector2(0.064, 0.074),
		Vector2(0.078, 0.066), Vector2(0.086, 0.058), Vector2(0.09, 0.0)])
	var rim := VehicleMesh.lathe(face, rim_profile, Color("c3c9c9"), "Cerchio", 48)
	rim.material_override = rim_material
	var cap := VehicleMesh.lathe(face, PackedVector2Array([Vector2(0.086, 0.058), Vector2(0.098, 0.05), Vector2(0.106, 0.034), Vector2(0.109, 0.0)]), Color("c3c9c9"), "CalottaCerchio", 28)
	cap.material_override = rim_material
	var hole_material := Materials.plastic(Color("0c0e0f"), 0.9)
	var nut_material := Materials.metal(Color("8d9597"), 0.3)
	for i in 5:
		var angle := TAU * i / 5.0 + 0.3
		# Dado a sei facce attorno alla calotta.
		var lug := disc(face, Vector3(0.1, cos(angle) * 0.04, sin(angle) * 0.04), 0.0105, 0.012, nut_material, "x", 6)
		lug.name = "Dado"
		# Foro di aerazione stampato nel piatto, con bordo rialzato.
		var hole_angle := angle + 0.63
		var hole := disc(face, Vector3(0.062, cos(hole_angle) * 0.118, sin(hole_angle) * 0.118), 0.02, 0.006, hole_material, "x", 14)
		hole.name = "ForoCerchio"
		var ring := disc(face, Vector3(0.0605, cos(hole_angle) * 0.118, sin(hole_angle) * 0.118), 0.026, 0.004, rim_material, "x", 14)
		ring.name = "BordoForo"
	# Valvola di gonfiaggio.
	disc(face, Vector3(0.09, 0.172, 0.0), 0.006, 0.02, rubber, "y", 6).name = "Valvola"
	# Disco e pinza del freno, visibili attraverso i fori.
	var brake_disc := disc(face, Vector3(0.025, 0.0, 0.0), 0.15, 0.014, Materials.metal(Color("7a8083"), 0.5), "x", 36)
	brake_disc.name = "DiscoFreno"
	wheels.append(pivot)
	rbox(Vector3(pos.x - side * 0.02, pos.y + 0.1, pos.z + 0.07), Vector3(0.05, 0.1, 0.1), 0.02, Materials.plastic(Color("8a2a1e"), 0.5), "PinzaFreno")

## Cassette di frutta sul tetto: Gino è un fruttivendolo. Portapacchi, listelli di legno e frutta lucida.
func fruit_crates() -> void:
	var rack := Materials.metal(Color("2a2e31"), 0.4)
	for side in [-1.0, 1.0]:
		bar(Vector3(side * 0.62, 1.79, 0.18), Vector3(side * 0.62, 1.79, 1.82), 0.026, 0.026, Vector3.UP, rack, "BarraPortapacchi")
		for z in [0.18, 1.0, 1.82]:
			rbox(Vector3(side * 0.62, 1.775, z), Vector3(0.04, 0.03, 0.04), 0.01, rack, "PiedePortapacchi")
	for z in [0.3, 0.75, 1.25, 1.7]:
		bar(Vector3(-0.62, 1.79, z), Vector3(0.62, 1.79, z), 0.022, 0.022, Vector3.UP, rack, "TraversaPortapacchi")
	var wood_colors := [Color("b9915a"), Color("a8804d"), Color("c29c66"), Color("9d7747")]
	var fruit_kinds := [
		[Color("f08a1c"), Color("f59a2c")],
		[Color("c9281c"), Color("a81f17"), Color("7cb342")],
		[Color("f2c230"), Color("e8b920")]]
	for i in 3:
		var crate := Node3D.new()
		crate.position = Vector3(0, 1.81, 0.45 + i * 0.52)
		crate.rotation.y = (float(i) - 1.0) * 0.015
		add_child(crate)
		roof_crates.append(crate)
		var slat_material := func(n: int) -> Material:
			return Materials.plastic(wood_colors[n % 4], 0.85)
		# Fondo e listelli sui quattro lati con spazio tra l'uno e l'altro.
		for k in 5:
			G.box(crate, Vector3(-0.38 + k * 0.19, 0.012, 0), Vector3(0.18, 0.024, 0.44), Color.WHITE).material_override = slat_material.call(k + i)
		for level in 2:
			var y := 0.065 + level * 0.075
			for side_z in [-0.21, 0.21]:
				G.box(crate, Vector3(0, y, side_z), Vector3(0.96, 0.06, 0.016), Color.WHITE).material_override = slat_material.call(level + int(side_z * 10.0) + i)
			for side_x in [-0.472, 0.472]:
				G.box(crate, Vector3(side_x, y, 0), Vector3(0.016, 0.06, 0.4), Color.WHITE).material_override = slat_material.call(level + int(side_x * 10.0) + i)
		for cx in [-0.472, 0.472]:
			for cz in [-0.21, 0.21]:
				G.box(crate, Vector3(cx, 0.08, cz), Vector3(0.03, 0.16, 0.03), Color.WHITE).material_override = Materials.plastic(Color("8c6a3e"), 0.85)
		# Frutta: due file più uno strato superiore.
		var kind: Array = fruit_kinds[i]
		for j in 10:
			var seed_value := float((i * 10 + j) * 37 % 11) / 11.0
			var radius := 0.082 + seed_value * 0.012
			var pos := Vector3(-0.36 + (j % 5) * 0.18 + seed_value * 0.012, 0.15 + seed_value * 0.012, -0.1 + (j / 5) * 0.2)
			fruit(crate, pos, radius, kind[j % kind.size()])
		for j in 4:
			var seed_value := float((i * 4 + j) * 53 % 13) / 13.0
			fruit(crate, Vector3(-0.27 + j * 0.18, 0.25 + seed_value * 0.01, 0.0), 0.085, kind[(j + 1) % kind.size()])
	# Cinghie di fissaggio.
	for z in [0.3, 1.5]:
		var strap := G.box(self, Vector3(0, 1.915, z), Vector3(1.04, 0.012, 0.03), Color.WHITE)
		strap.material_override = rubber
		strap.name = "Cinghia"

func fruit(parent: Node3D, pos: Vector3, radius: float, color: Color) -> void:
	var shape := SphereMesh.new()
	shape.radius = radius
	shape.height = radius * 1.9
	shape.radial_segments = 18
	shape.rings = 9
	var item := MeshInstance3D.new()
	item.mesh = shape
	item.position = pos
	item.material_override = Materials.plastic(color, 0.38)
	parent.add_child(item)

## Ruote che girano e anteriori che sterzano (`steer` in radianti, positivo a sinistra), luci di stop in frenata
## e sobbalzo sulla buca. Il nodo che contiene Gino ne imposta prima la posizione a ogni frame.
func animate(speed: float, delta: float, steer: float = 0.0) -> void:
	# Gino guarda dove sterza.
	if is_instance_valid(driver) and driver.has_method("look"):
		driver.look(steer)
	for i in wheels.size():
		var pivot := wheels[i]
		pivot.rotation.x -= speed / WHEEL_RADIUS * delta
		# Le prime due ruote sono quelle dell'asse anteriore (AXLES[0]).
		pivot.rotation.y = steer if i < 2 else 0.0
	if delta > 0.0:
		# Frenata = perdita di velocità nel verso di marcia, anche all'indietro: partire in retro non accende gli stop.
		var decel := (absf(_last_speed) - absf(speed)) / delta
		var braking := decel > 1.5 or (absf(speed) < 0.3 and absf(_last_speed) < 0.3)
		_brake_level = lerpf(_brake_level, 1.0 if braking else 0.0, 1.0 - exp(-12.0 * delta))
		brake_material.emission_energy_multiplier = lerpf(BRAKE_OFF, BRAKE_ON, _brake_level)
	# Retromarcia: il furgoncino arretra davvero (velocità negativa, stesso segno delle ruote).
	var reversing := speed < -0.2
	reverse_material.emission_energy_multiplier = 3.2 if reversing else 0.0
	for beam in reverse_lights:
		beam.visible = reversing
	_last_speed = speed
	if _jolt > 0.0:
		_jolt = maxf(_jolt - delta * 2.2, 0.0)
		var wave := sin((1.0 - _jolt) * TAU * 1.5) * _jolt
		var reduced: bool = is_inside_tree() and get_tree().get_meta("apollo_reduced_motion", false)
		var scale := 0.35 if reduced else 1.0
		global_position += global_basis.y * wave * 0.07 * scale
		rotate_object_local(Vector3.RIGHT, wave * 0.035 * scale)
		for k in roof_crates.size():
			roof_crates[k].position.y = 1.81 + maxf(wave, 0.0) * (0.12 + 0.05 * k) * scale
	elif not roof_crates.is_empty() and roof_crates[0].position.y != 1.81:
		for crate in roof_crates:
			crate.position.y = 1.81

## Buca presa in pieno: il furgoncino sobbalza e le cassette sul tetto saltano.
func jolt() -> void:
	_jolt = 1.0

func set_visible_crates(count: int) -> void:
	var shown := clampi(count, 0, roof_crates.size())
	for i in roof_crates.size():
		roof_crates[i].visible = i < shown

func reset_visual() -> void:
	_jolt = 0.0
	_last_speed = 0.0
	_brake_level = 0.0
	brake_material.emission_energy_multiplier = BRAKE_OFF
	reverse_material.emission_energy_multiplier = 0.0
	for beam in reverse_lights:
		beam.visible = false
	for pivot in wheels:
		pivot.rotation = Vector3.ZERO
	for crate in roof_crates:
		crate.position.y = 1.81
		crate.show()
