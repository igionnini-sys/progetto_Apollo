extends Node3D
## Allestimento esclusivo della missione natalizia, solo visivo e senza collisioni.
const Batch = preload("res://scripts/environment/town_batch.gd")
const Track = preload("res://scripts/gameplay/race_track.gd")
var world: Node3D
var vehicle: CharacterBody3D
var route: Array = []
var tree_positions: Array[Vector3] = []
var snow_positions: Array[Vector3] = []
var snowfall: CPUParticles3D

func _ready() -> void:
	name = "NataleInCitta"
	_build_decoration()
	_build_snowfall()

func _build_decoration() -> void:
	var track := Track.new()
	track.setup(route, false)
	var batch := Batch.new()
	var random := RandomNumberGenerator.new()
	random.seed = 25122026
	# Accumuli irregolari sui margini liberi, lontani da strade e facciate.
	var distance := 16.0
	while distance < track.length - 10.0:
		var sample: Dictionary = track.sample(distance)
		var forward: Vector3 = sample.direction
		var side := forward.cross(Vector3.UP).normalized()
		for sign in [-1.0, 1.0]:
			for offset in [6.8, 9.0, 11.5]:
				var p: Vector3 = sample.position + side * sign * offset + forward * random.randf_range(-3.0, 3.0)
				p.y = 0.0
				if world.town.clear_position(p, 0.7):
					_snow_patch(batch, p, random.randf_range(1.1, 2.4), random.randf_range(0.8, 1.8), random.randf_range(0, TAU))
					break
		distance += 12.0
	# Abeti luminosi con addobbi e pacchetti: scegliamo spazi liberi lungo il percorso.
	distance = 40.0
	var index := 0
	while distance < track.length - 15.0:
		var sample: Dictionary = track.sample(distance)
		var forward: Vector3 = sample.direction
		var side := forward.cross(Vector3.UP).normalized()
		var placed := false
		var first_sign := 1.0 if index % 2 == 0 else -1.0
		for sign in [first_sign, -first_sign]:
			for offset in [7.5, 9.5, 11.5, 13.0]:
				var p: Vector3 = sample.position + side * sign * offset
				p.y = 0.0
				if world.town.clear_position(p, 1.4):
					_add_tree(batch, p, index)
					placed = true
					break
			if placed:
				break
		index += 1
		distance += 42.0
	batch.flush(self)

func _snow_patch(batch: RefCounted, p: Vector3, width: float, depth: float, yaw: float) -> void:
	p.y = -0.071
	batch.add("blob", p, Vector3(width, 0.045, depth), Color("f1f5f8"), yaw)
	snow_positions.append(p)

func _add_tree(batch: RefCounted, p: Vector3, index: int) -> void:
	tree_positions.append(p)
	batch.add("cylinder", p + Vector3(0, 0.34, 0), Vector3(0.34, 0.7, 0.34), Color("77533e"))
	for tier in 3:
		var y := 1.05 + tier * 0.8
		var diameter := 2.5 - tier * 0.45
		batch.add("cone", p + Vector3(0, y, 0), Vector3(diameter, 1.85, diameter), Color("235b4a"))
		# Cappuccio bianco: una spolverata, non un albero interamente innevato.
		batch.add("cone", p + Vector3(0, y + 0.60, 0), Vector3(diameter * 0.36, 0.65, diameter * 0.36), Color("e9f3f2"))
		for bulb in 7:
			var angle := TAU * float(bulb) / 7.0 + tier * 0.55
			var r := diameter * 0.33
			var color: Color = [Color("ffcf65"), Color("e9484d"), Color("87e2d5")][(bulb + tier + index) % 3]
			batch.add("sphere", p + Vector3(cos(angle) * r, y - 0.23, sin(angle) * r), Vector3.ONE * 0.16, color, 0.0, "glow")
	batch.add("sphere", p + Vector3(0, 3.7, 0), Vector3.ONE * 0.27, Color("ffe28b"), 0.0, "glow")
	batch.add("box", p + Vector3(0.65, 0.22, 0.5), Vector3(0.45, 0.44, 0.45), Color("c83c43"))
	batch.add("box", p + Vector3(0.65, 0.45, 0.5), Vector3(0.48, 0.045, 0.09), Color("ffd870"))
	_snow_patch(batch, p, 1.8, 1.0, 0.3)

func _build_snowfall() -> void:
	snowfall = CPUParticles3D.new()
	snowfall.name = "NeveLeggera"
	snowfall.amount = 360
	snowfall.lifetime = 8.0
	snowfall.preprocess = 6.0
	snowfall.local_coords = false
	snowfall.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snowfall.emission_box_extents = Vector3(18, 1.5, 18)
	snowfall.direction = Vector3(0.12, -1, 0.06)
	snowfall.spread = 12.0
	snowfall.initial_velocity_min = 1.0
	snowfall.initial_velocity_max = 2.0
	snowfall.gravity = Vector3(0, -0.08, 0)
	var flake := SphereMesh.new()
	flake.radius = 0.055
	flake.height = 0.11
	flake.radial_segments = 6
	flake.rings = 3
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("f1f7ff")
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flake.material = material
	snowfall.mesh = flake
	snowfall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(snowfall)
	_update_snow()

func _process(_delta: float) -> void:
	_update_snow()

func _update_snow() -> void:
	if not is_instance_valid(snowfall) or not is_instance_valid(vehicle):
		return
	snowfall.global_position = vehicle.global_position + Vector3.UP * 10.0
	var moving := not bool(get_tree().get_meta("apollo_reduced_motion", false))
	snowfall.emitting = moving
	snowfall.visible = moving
