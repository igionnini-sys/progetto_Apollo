extends Node3D
## Cassetta di frutta delle consegne di Gino: cade dal tetto del Fiorino, resta sulla strada finché Apollo
## non ci passa sopra, viaggia sul tetto di Apollo e infine vola dal cliente.
## `build(fruit)` crea solo la forma, riusata anche per le icone sopra i clienti e per il carico di Apollo.
const G = preload("res://scripts/utilities/geometry.gd")
const Materials = preload("res://scripts/utilities/materials.gd")
const FRUITS := {
	"arance": {"name": "Arance", "the": "le arance", "color": Color("f08a1c")},
	"mele": {"name": "Mele", "the": "le mele", "color": Color("7cb342")},
	"pomodori": {"name": "Pomodori", "the": "i pomodori", "color": Color("d8402a")},
	"banane": {"name": "Banane", "the": "le banane", "color": Color("f2c230")},
	"uva": {"name": "Uva", "the": "l'uva", "color": Color("7b3fa0")},
	"pere": {"name": "Pere", "the": "le pere", "color": Color("c4cf48")},
	"limoni": {"name": "Limoni", "the": "i limoni", "color": Color("f6e24a")},
	"pesche": {"name": "Pesche", "the": "le pesche", "color": Color("f4a36c")},
	"kiwi": {"name": "Kiwi", "the": "i kiwi", "color": Color("8a6a3c")},
	"fragole": {"name": "Fragole", "the": "le fragole", "color": Color("e3323d")},
	"ciliegie": {"name": "Ciliegie", "the": "le ciliegie", "color": Color("9c1631")},
}
const FALL_SECONDS := 0.9

var fruit: String = "arance"
var distance: float = 0.0      # distanza lungo il percorso del punto in cui cade
var lane: float = 0.0          # spostamento laterale del punto in cui si ferma
var state: String = "on_van"   # on_van, falling, road, taken
var landing: Vector3
var _from: Vector3
var _t: float = 0.0
var shape: Node3D
var ring: MeshInstance3D

static func fruit_name(id: String) -> String:
	return str(FRUITS[id].name) if FRUITS.has(id) else id

## Nome con l'articolo, per le battute: "le arance", "i pomodori", "l'uva".
static func fruit_with_article(id: String) -> String:
	return str(FRUITS[id].the) if FRUITS.has(id) else id

static func fruit_color(id: String) -> Color:
	return FRUITS[id].color if FRUITS.has(id) else Color.WHITE

## Cassetta di legno a listelli con la frutta in vista. Lato lungo sull'asse X, base a y = 0.
static func build(id: String, scale_factor: float = 1.0) -> Node3D:
	var root := Node3D.new()
	root.name = "Cassetta" + fruit_name(id)
	var wood := Materials.plastic(Color("b58a55"), 0.85)
	var dark := Materials.plastic(Color("8c6a3e"), 0.85)
	var s := scale_factor
	G.box(root, Vector3(0, 0.02 * s, 0), Vector3(0.9 * s, 0.04 * s, 0.6 * s), Color.WHITE).material_override = wood
	for level in 2:
		var y := (0.1 + level * 0.13) * s
		for side_z in [-0.29, 0.29]:
			G.box(root, Vector3(0, y, side_z * s), Vector3(0.9 * s, 0.09 * s, 0.03 * s), Color.WHITE).material_override = wood
		for side_x in [-0.44, 0.44]:
			G.box(root, Vector3(side_x * s, y, 0), Vector3(0.03 * s, 0.09 * s, 0.56 * s), Color.WHITE).material_override = wood
	for cx in [-0.44, 0.44]:
		for cz in [-0.29, 0.29]:
			G.box(root, Vector3(cx * s, 0.16 * s, cz * s), Vector3(0.05 * s, 0.32 * s, 0.05 * s), Color.WHITE).material_override = dark
	var color := fruit_color(id)
	var material := Materials.plastic(color, 0.4)
	var leaf := Materials.plastic(Color("4f8a3a"), 0.6)
	for j in 12:
		var pos := Vector3((-0.33 + (j % 4) * 0.22) * s, 0.3 * s, (-0.17 + (j / 4) * 0.17) * s)
		var piece := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.1 * s
		sphere.height = 0.19 * s
		sphere.radial_segments = 12
		sphere.rings = 6
		piece.mesh = sphere
		piece.position = pos
		piece.material_override = material
		match id:
			"banane":
				piece.scale = Vector3(2.0, 0.55, 0.6)
				piece.position.x = (-0.2 + (j % 2) * 0.4) * s
				piece.rotation.y = 0.15 * (j % 3 - 1)
			"uva", "ciliegie":
				piece.scale = Vector3(0.55, 0.55, 0.55)
				piece.position.y += 0.04 * s * (j % 3)
			"pere":
				piece.scale = Vector3(0.9, 1.3, 0.9)
				piece.position.y += 0.03 * s
			"limoni", "kiwi":
				piece.scale = Vector3(1.25, 0.85, 0.85)
			"fragole":
				piece.scale = Vector3(0.62, 0.7, 0.62)
		root.add_child(piece)
		if id in ["arance", "mele", "pomodori", "pere", "pesche", "fragole"] and j % 3 == 0:
			G.box(root, pos + Vector3(0, 0.1 * s, 0), Vector3(0.05 * s, 0.03 * s, 0.03 * s), Color.WHITE).material_override = leaf
	return root

func _ready() -> void:
	name = "CassettaCaduta" + fruit_name(fruit)
	shape = build(fruit)
	add_child(shape)
	ring = G.cylinder(self, Vector3(0, 0.012, 0), 1.25, 0.01, fruit_color(fruit))
	ring.material_override = Materials.glow(fruit_color(fruit), 1.1)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.top_level = true
	reset_crate()

func reset_crate() -> void:
	state = "on_van"
	_t = 0.0
	if is_instance_valid(shape):
		shape.position = Vector3.ZERO
		shape.rotation = Vector3.ZERO
	if is_instance_valid(ring):
		ring.hide()
	set_process(false)
	hide()

## Gino perde la cassetta: parte da `from` (il tetto del Fiorino) e atterra sul punto previsto con un arco.
func drop(from: Vector3) -> void:
	state = "falling"
	_from = from
	_t = 0.0
	global_position = from
	if is_instance_valid(shape):
		shape.position = Vector3.ZERO
		shape.rotation = Vector3.ZERO
	ring.global_position = landing + Vector3.UP * 0.012
	ring.hide()
	set_process(true)
	show()

## Solo a terra o quasi: una cassetta in volo che passa sopra Apollo non si prende al volo.
func can_be_taken() -> bool:
	return state == "road" or (state == "falling" and _t > 0.85)

func take() -> void:
	state = "taken"
	if is_instance_valid(ring):
		ring.hide()
	set_process(false)
	hide()

## Nuvoletta di polvere quando la cassetta tocca terra (niente con "Movimenti ridotti").
func puff() -> void:
	if get_tree().get_meta("apollo_reduced_motion", false):
		return
	var dust := CPUParticles3D.new()
	dust.one_shot = true
	dust.amount = 14
	dust.lifetime = 0.7
	dust.explosiveness = 0.95
	dust.direction = Vector3.UP
	dust.spread = 80.0
	dust.initial_velocity_min = 1.0
	dust.initial_velocity_max = 2.2
	dust.gravity = Vector3(0, -2.0, 0)
	dust.damping_min = 2.0
	dust.damping_max = 3.0
	dust.scale_amount_min = 0.5
	dust.scale_amount_max = 1.0
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.6))
	curve.add_point(Vector2(1, 1.6))
	dust.scale_amount_curve = curve
	var mesh := SphereMesh.new()
	mesh.radius = 0.16
	mesh.height = 0.3
	mesh.radial_segments = 8
	mesh.rings = 4
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.78, 0.74, 0.66, 0.55)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	mesh.material = material
	dust.mesh = mesh
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.9))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	dust.color_ramp = fade
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(dust)
	dust.global_position = landing + Vector3.UP * 0.1
	dust.emitting = true
	dust.finished.connect(dust.queue_free)

## Buca sull'asfalto nella corsia di Gino: due macchie irregolari sovrapposte (bordo grigio, fondo scuro)
## e qualche crepa sottile che parte dal bordo. Tutto a pochi millimetri dall'asfalto, senza ombre.
static func pothole() -> Node3D:
	var root := Node3D.new()
	root.name = "Buca"
	var edge := Materials.plastic(Color("474c4f"), 0.95)
	var dark := Materials.plastic(Color("26292b"), 0.98)
	for layer in [[0.62, 0.48, edge, 0.004], [0.46, 0.34, dark, 0.007]]:
		for blob in [[Vector3.ZERO, 1.0], [Vector3(0.22, 0, 0.12), 0.7], [Vector3(-0.2, 0, -0.1), 0.62]]:
			var piece := MeshInstance3D.new()
			var disc := CylinderMesh.new()
			disc.top_radius = layer[0] * blob[1]
			disc.bottom_radius = layer[0] * blob[1]
			disc.height = 0.004
			disc.radial_segments = 11
			piece.mesh = disc
			piece.scale = Vector3(1.0, 1.0, layer[1] / layer[0])
			piece.position = blob[0] + Vector3(0, layer[3], 0)
			piece.material_override = layer[2]
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(piece)
	for crack in [[0.78, 0.18, 0.35, 0.42], [-0.72, -0.25, -0.4, 0.36], [0.1, -0.52, 1.3, 0.3]]:
		var line := G.box(root, Vector3(crack[0], 0.005, crack[1]), Vector3(crack[3], 0.004, 0.018), Color.WHITE)
		line.rotation.y = crack[2]
		line.material_override = dark
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root

func _process(delta: float) -> void:
	if state == "falling":
		_t = minf(_t + delta / FALL_SECONDS, 1.0)
		global_position = _from.lerp(landing, _t) + Vector3.UP * sin(PI * _t) * 1.6
		shape.rotation.x = -TAU * _t * 0.75
		if _t >= 1.0:
			state = "road"
			global_position = landing
			shape.rotation = Vector3.ZERO
			ring.show()
			puff()
	elif state == "road" and not get_tree().get_meta("apollo_reduced_motion", false):
		# Piccolo sobbalzo per farsi notare.
		shape.position.y = absf(sin(Time.get_ticks_msec() / 260.0)) * 0.12
