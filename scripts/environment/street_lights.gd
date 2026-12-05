extends Node3D
## I lampioni vicini illuminano la carreggiata con un numero ridotto di luci dinamiche.
const Quality = preload("res://scripts/utilities/quality.gd")
const MAX_DISTANCE := 65.0
const UPDATE_INTERVAL := 0.12
var sources: Array[Vector3] = []
var vehicle: Node3D
var lights: Array[SpotLight3D] = []
var elapsed := 0.0

func _ready() -> void:
	name = "LuciLampioni"
	var light_limit := 6 if Quality.mobile() or RenderingServer.get_current_rendering_method() == "gl_compatibility" else 10
	for i in mini(light_limit, sources.size()):
		var light := SpotLight3D.new()
		light.rotation.x = -PI / 2.0
		light.light_color = Color("ffd9ac")
		light.light_indirect_energy = 0.0
		light.spot_range = 19.0
		light.spot_angle = 58.0
		light.spot_attenuation = 0.76
		light.spot_angle_attenuation = 1.10
		add_child(light)
		lights.append(light)
	update_lights(vehicle.global_position)

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed < UPDATE_INTERVAL:
		return
	elapsed = 0.0
	var camera := get_viewport().get_camera_3d()
	update_lights(camera.global_position if camera != null else vehicle.global_position)

func update_lights(eye: Vector3) -> void:
	var nearby: Array[Vector2] = []
	for i in sources.size():
		var distance := eye.distance_squared_to(sources[i])
		if distance < MAX_DISTANCE * MAX_DISTANCE:
			nearby.append(Vector2(distance, i))
	nearby.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	for slot in lights.size():
		var light := lights[slot]
		light.visible = slot < nearby.size()
		if light.visible:
			var source := nearby[slot]
			light.global_position = sources[int(source.y)] - Vector3.UP * 0.045
			light.light_energy = 2.5 * (1.0 - smoothstep(44.0, MAX_DISTANCE, sqrt(source.x)))
