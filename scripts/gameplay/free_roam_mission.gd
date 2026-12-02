extends "res://scripts/gameplay/practice_mission.gd"
## Esplorazione senza tappe o completamento. Il recupero conserva l'ultima sosta sulla strada.
var free_roam_mode := true
var world: Node3D
var recovery_timer := 0.0

func _init() -> void:
	route_mode = true

func _physics_process(delta: float) -> void:
	if not active or not is_instance_valid(world) or not vehicle.is_on_floor():
		return
	recovery_timer += delta
	if recovery_timer < 1.0 or absf(vehicle.speed) > 0.6:
		return
	recovery_timer = 0.0
	var xy := Vector2(vehicle.global_position.x, vehicle.global_position.z)
	for segment: Array in world.town.nearby_roads(xy, 0.0):
		if Geometry2D.get_closest_point_to_segment(xy, segment[0], segment[1]).distance_to(xy) < float(segment[2]):
			vehicle.spawn_transform = vehicle.global_transform
			break

func restart() -> void:
	stage = 0
	finished = false
	parking_time = 0.0
	recovery_timer = 0.0
	changed.emit()

func instructions() -> String:
	return "Esplora Volpiano liberamente. Nessun traguardo o limite di tempo."
