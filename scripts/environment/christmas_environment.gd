extends Node3D
## Allestimento esclusivo della missione natalizia, solo visivo e senza collisioni.
const Batch = preload("res://scripts/environment/christmas_batch.gd")
const Track = preload("res://scripts/gameplay/race_track.gd")
const StreetLights = preload("res://scripts/environment/street_lights.gd")
const EVERGREEN := [Color("315743"), Color("3b6950"), Color("477359"), Color("325e4b")]
const ORNAMENTS := [Color("c64049"), Color("dfa65c"), Color("3b8991"), Color("af303a")]
const LIGHTS := [Color("ffd19a"), Color("f49464"), Color("a6dfd1"), Color("fff0c5")]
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
	var lighting := StreetLights.new()
	lighting.vehicle = vehicle
	for source: Vector3 in world.town.street_lamps:
		lighting.sources.append(world.to_global(source))
	add_child(lighting)

func _build_decoration() -> void:
	var track := Track.new()
	track.setup(route, false)
	var batch := Batch.new()
	batch.spatial_details_enabled = true
	batch.spatial_detail_active = true
	var random := RandomNumberGenerator.new()
	random.seed = 25122026
	# Accumuli irregolari sui margini liberi, lontani da strade e facciate.
	var distance := 16.0
	while distance < track.length - 10.0:
		var sample: Dictionary = track.sample(distance)
		var forward: Vector3 = (sample.direction * Vector3(1, 0, 1)).normalized()
		var side := forward.cross(Vector3.UP).normalized()
		for sign in [-1.0, 1.0]:
			var width := random.randf_range(1.7, 3.8)
			var depth := random.randf_range(0.65, 1.36)
			var height := random.randf_range(0.095, 0.28)
			var stagger := random.randf_range(-3.2, 3.2)
			var axis := forward.rotated(Vector3.UP, random.randf_range(-0.20, 0.20))
			for offset in [5.8, 7.3, 9.1, 11.5]:
				var p: Vector3 = sample.position + side * sign * offset + forward * stagger
				p.y = 0.0
				if _clear_snowbank(p, axis, width, depth):
					_snow_patch(batch, p, Vector3(width, height, depth), atan2(-axis.z, axis.x))
					break
		distance += random.randf_range(9.0, 17.0)
	# Abeti luminosi con addobbi e pacchetti: scegliamo spazi liberi lungo il percorso.
	distance = 40.0
	var index := 0
	while distance < track.length - 15.0:
		var sample: Dictionary = track.sample(distance)
		var forward: Vector3 = (sample.direction * Vector3(1, 0, 1)).normalized()
		var side := forward.cross(Vector3.UP).normalized()
		var placed := false
		var first_sign := 1.0 if index % 2 == 0 else -1.0
		for sign in [first_sign, -first_sign]:
			for offset in [7.5, 9.5, 11.5, 13.0]:
				var p: Vector3 = sample.position + side * sign * offset
				p.y = 0.0
				if (world.town.clear_position(p, 1.65) and not world.underpass.near_walls(p, 1.65)
						and not tree_positions.any(func(other: Vector3) -> bool: return other.distance_squared_to(p) < 121.0)):
					_add_tree(batch, p, index, random, atan2(side.x, side.z))
					placed = true
					break
			if placed:
				break
		index += 1
		distance += 42.0
	batch.flush(self)

func _clear_snowbank(p: Vector3, along: Vector3, width: float, depth: float) -> bool:
	if snow_positions.any(func(other: Vector3) -> bool: return other.distance_squared_to(p) < 4.0):
		return false
	var reach := along * (width - depth) * 0.43
	for point in [p - reach, p, p + reach]:
		var margin := depth * 0.5 + 1.15
		if not world.town.clear_position(point, margin) or world.underpass.near_walls(point, margin):
			return false
	return true

func _snow_patch(batch: RefCounted, p: Vector3, size: Vector3, yaw: float) -> void:
	p.y = -0.097
	batch.add("snowbank", p, size, Color.WHITE, yaw, "snowbank")
	snow_positions.append(p)

func _add_tree(batch: RefCounted, p: Vector3, index: int, random: RandomNumberGenerator, star_yaw: float) -> void:
	tree_positions.append(p)
	var scale := random.randf_range(0.88, 1.13)
	var initial_yaw := random.randf_range(0.0, TAU)
	batch.add("fir_trunk", p + Vector3.UP * 1.58 * scale, Vector3(0.21, 3.30, 0.21) * scale, Color("735845"), 0.0, "bark")
	for tier in 14:
		var fraction := float(tier) / 13.0
		var y := (0.50 + fraction * 2.84) * scale
		var radius := lerpf(1.39, 0.19, pow(fraction, 0.98)) * scale
		var count := 9 - tier / 3
		for branch in count:
			var yaw := initial_yaw + TAU * float(branch) / count + tier * 1.17 + random.randf_range(-0.17, 0.17)
			var span := radius * random.randf_range(0.85, 1.10)
			var branch_base := p + Vector3.UP * (y + random.randf_range(-0.068, 0.068))
			var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, lerpf(-0.19, -0.67, fraction) + random.randf_range(-0.13, 0.13))
			batch.add_transform("spruce", Transform3D(basis.scaled_local(Vector3(span * 1.32, maxf(span, 0.56), span)), branch_base),
				EVERGREEN[(tier + branch + index) % EVERGREEN.size()], "spruce")
			if (branch + tier) % 3 == 0:
				var pole := branch_base + basis * Vector3(0.04, -0.055, span * 0.88)
				var color: Color = LIGHTS[(branch + tier + index) % LIGHTS.size()]
				batch.add("sphere", pole, Vector3(0.061, 0.087, 0.061) * scale, color, 0.0, "christmas_bulb")
				if tier < 10:
					var ornament := pole + basis.x * 0.12 - Vector3.UP * 0.10 * scale
					var size := random.randf_range(0.11, 0.18) * scale
					batch.add("sphere", ornament, Vector3.ONE * size, ORNAMENTS[(branch + tier) % ORNAMENTS.size()], 0.0, "bauble")
					batch.add("cylinder", ornament + Vector3.UP * size * 0.52, Vector3(0.34, 0.27, 0.34) * size, Color("dcb477"), 0.0, "brass")
	batch.add("star", p + Vector3.UP * 3.67 * scale, Vector3.ONE * 0.44 * scale, Color("ffd58c"), star_yaw, "star_topper")
	for gift in 2:
		var yaw := initial_yaw + gift * 1.9
		var size := (0.43 - gift * 0.09) * scale
		var pos := p + Vector3(sin(yaw) * 0.68, size * 0.41 - 0.092, cos(yaw) * 0.68)
		batch.add("box", pos, Vector3(size, size * 0.82, size), ORNAMENTS[(gift + index) % ORNAMENTS.size()], yaw, "gift_paper")
		var top := pos + Vector3.UP * size * 0.42
		batch.add("box", top, Vector3(size * 1.02, 0.009, size * 0.19), Color("ecc487"), yaw, "satin")
		batch.add("box", top, Vector3(size * 0.19, 0.012, size * 1.02), Color("ecc487"), yaw, "satin")
	if not snow_positions.any(func(other: Vector3) -> bool: return other.distance_squared_to(p) < 1.7):
		_snow_patch(batch, p, Vector3(1.8 * scale, 0.075, 1.35 * scale), initial_yaw)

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
