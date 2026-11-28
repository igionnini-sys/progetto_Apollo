extends Node3D
## Cliente di Gino lungo il percorso: cerchio sulla strada (dove consegnare andando piano) con fondo colorato,
## bancarella con tendone a strisce a bordo strada e la frutta richiesta che fluttua sopra il cerchio.
## Il nodo sta sul cerchio, alla quota dell'asfalto, con -Z nel senso di marcia; la bancarella è a destra (+X).
## Quando Apollo ha a bordo la frutta giusta il cerchio pulsa: «consegna qui».
const G = preload("res://scripts/utilities/geometry.gd")
const Materials = preload("res://scripts/utilities/materials.gd")
const Crate = preload("res://scripts/gameplay/fruit_crate.gd")
const SIGN_OFFSET := 2.5        # dal centro del cerchio alla bancarella, verso destra (sul bordo della strada)
const LABEL_RANGE := 140.0      # le scritte si vedono attraverso le case solo per i clienti vicini
const WAITING_COLOR := Color("ffd23d")
const DONE_COLOR := Color("7fe08a")
const MISSED_COLOR := Color("9aa3a8")
const CREAM := Color("f6efe0")
const WOOD := Color("9c7447")

var customer: String = ""
var fruit: String = "arance"
var distance: float = 0.0
var radius: float = 4.2
var state: String = "waiting"   # waiting, done, missed
var warned_fast: bool = false
var warned_fruit: bool = false
var ready_to_deliver: bool = false
var ring: MeshInstance3D
var fill: MeshInstance3D
var ring_material := StandardMaterial3D.new()
var fill_material := StandardMaterial3D.new()
var icon: Node3D
var title: Label3D
var request: Label3D
var delivered_crate: Node3D

func _ready() -> void:
	name = "Cliente" + customer.replace(" ", "").replace("'", "")
	ring_material.emission_enabled = true
	ring_material.roughness = 0.4
	fill_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fill_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fill_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.28
	torus.outer_radius = radius
	torus.rings = 64
	torus.ring_segments = 6
	ring.mesh = torus
	ring.scale = Vector3(1.0, 0.08, 1.0)
	ring.position = Vector3(0, 0.012, 0)
	ring.material_override = ring_material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	fill = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = radius - 0.2
	disc.bottom_radius = radius - 0.2
	disc.height = 0.002
	disc.radial_segments = 48
	fill.mesh = disc
	fill.position = Vector3(0, 0.008, 0)
	fill.material_override = fill_material
	fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fill)
	build_stall()
	title = G.label(self, customer, Vector3(SIGN_OFFSET + 0.2, 3.55, 0), 44)
	title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	request = G.label(self, "", Vector3(0, 3.75, 0), 38)
	request.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	for text in [title, request]:
		text.no_depth_test = true
		text.render_priority = 2
	icon = Crate.build(fruit, 1.2)
	icon.position = Vector3(0, 2.7, 0)
	add_child(icon)
	reset_stop()

## Bancarella: banco di legno con cassette, quattro montanti e tendone a strisce nel colore della frutta.
func build_stall() -> void:
	var stall := Node3D.new()
	stall.name = "Bancarella"
	stall.position = Vector3(SIGN_OFFSET + 0.35, 0, 0)
	add_child(stall)
	var wood := Materials.plastic(WOOD, 0.85)
	var dark_wood := Materials.plastic(WOOD.darkened(0.3), 0.85)
	G.box(stall, Vector3(0, 0.45, 0), Vector3(0.75, 0.9, 1.9), Color.WHITE).material_override = wood
	G.box(stall, Vector3(-0.38, 0.45, 0), Vector3(0.02, 0.8, 1.8), Color.WHITE).material_override = dark_wood
	G.box(stall, Vector3(0, 0.92, 0), Vector3(0.85, 0.05, 2.0), Color.WHITE).material_override = dark_wood
	for z in [-0.55, 0.55]:
		var box := Crate.build(fruit, 0.62)
		box.position = Vector3(-0.05, 0.945, z)
		box.rotation.y = PI * 0.5
		stall.add_child(box)
	for x in [-0.4, 0.4]:
		for z in [-0.95, 0.95]:
			var height := 2.5 if x > 0.0 else 2.2
			G.box(stall, Vector3(x, height * 0.5, z), Vector3(0.06, height, 0.06), Color.WHITE).material_override = dark_wood
	# Tendone inclinato verso la strada, a strisce alterne.
	var awning := Node3D.new()
	awning.position = Vector3(0.0, 2.35, 0)
	awning.rotation.z = 0.32
	stall.add_child(awning)
	var stripe_color := Crate.fruit_color(fruit)
	for i in 8:
		var stripe := G.box(awning, Vector3(0, 0, -0.98 + i * 0.28), Vector3(1.25, 0.03, 0.28), Color.WHITE)
		stripe.material_override = Materials.paint(stripe_color if i % 2 == 0 else CREAM, 0.5)
	# Mantovana sul lato strada.
	for i in 8:
		var flap := G.box(stall, Vector3(-0.62, 2.07, -0.98 + i * 0.28), Vector3(0.02, 0.22, 0.27), Color.WHITE)
		flap.material_override = Materials.paint(stripe_color if i % 2 == 0 else CREAM, 0.5)
	G.box(stall, Vector3(0.38, 2.85, 0), Vector3(0.06, 0.42, 1.7), Color.WHITE).material_override = Materials.paint(CREAM, 0.4)

func set_radius(new_radius: float) -> void:
	radius = new_radius
	if is_instance_valid(ring) and ring.mesh is TorusMesh:
		var torus := ring.mesh as TorusMesh
		torus.inner_radius = radius - 0.28
		torus.outer_radius = radius
	if is_instance_valid(fill) and fill.mesh is CylinderMesh:
		var disc := fill.mesh as CylinderMesh
		disc.top_radius = radius - 0.2
		disc.bottom_radius = radius - 0.2

func reset_stop() -> void:
	state = "waiting"
	warned_fast = false
	warned_fruit = false
	ready_to_deliver = false
	if is_instance_valid(delivered_crate):
		delivered_crate.queue_free()
	delivered_crate = null
	icon.show()
	set_process(true)
	refresh()

func refresh() -> void:
	var color := WAITING_COLOR
	match state:
		"done":
			color = DONE_COLOR
			request.text = "Grazie!"
		"missed":
			color = MISSED_COLOR
			request.text = "Ci pensa Gino"
		_:
			request.text = "Consegna qui, piano!" if ready_to_deliver else "Vuole: " + Crate.fruit_name(fruit)
	ring_material.albedo_color = color
	ring_material.emission = color
	ring_material.emission_energy_multiplier = 1.3
	fill_material.albedo_color = Color(color, 0.08)
	request.modulate = color.lightened(0.35)
	icon.visible = state == "waiting"

## Apollo ha a bordo la frutta che il cliente aspetta: il cerchio pulsa e la scritta invita a consegnare.
func set_ready(value: bool) -> void:
	if value == ready_to_deliver or state != "waiting":
		return
	ready_to_deliver = value
	refresh()

## Punto a terra, davanti al banco della bancarella, dove si posa la cassetta consegnata.
func doorstep() -> Vector3:
	return to_global(Vector3(SIGN_OFFSET - 0.55, 0.0, 0.6))

func mark_done() -> void:
	state = "done"
	ready_to_deliver = false
	set_process(false)
	refresh()

func show_delivered_crate(at: Vector3 = Vector3.INF) -> void:
	delivered_crate = Crate.build(fruit)
	add_child(delivered_crate)
	delivered_crate.global_position = doorstep() if at == Vector3.INF else at
	delivered_crate.rotation.y = PI * 0.5

## Scritte visibili solo quando Apollo è vicino lungo il percorso, così non si affollano all'orizzonte.
func show_labels(player_distance: float) -> void:
	var near := absf(distance - player_distance) < LABEL_RANGE
	title.visible = near
	request.visible = near

func mark_missed() -> void:
	state = "missed"
	ready_to_deliver = false
	set_process(false)
	refresh()

func _process(delta: float) -> void:
	if state != "waiting":
		return
	var reduced: bool = get_tree().get_meta("apollo_reduced_motion", false)
	if ready_to_deliver:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 180.0)
		ring_material.emission_energy_multiplier = 1.3 + (0.6 if reduced else pulse * 2.2)
		fill_material.albedo_color.a = 0.16 if reduced else 0.08 + pulse * 0.14
	if reduced:
		return
	icon.rotation.y += delta * 1.4
	icon.position.y = 2.7 + sin(Time.get_ticks_msec() / 380.0) * 0.12
