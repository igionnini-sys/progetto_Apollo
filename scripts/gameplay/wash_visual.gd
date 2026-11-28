extends Node3D
## Effetti visibili sul lato di Apollo durante il lavaggio, senza alterare i materiali del veicolo.
const G = preload("res://scripts/utilities/geometry.gd")
var dirt: Node3D
var other_dirt: Node3D
var foam: Node3D
var droplets: Node3D
var shine: Node3D
var supplies: Node3D
var effect_tween: Tween

func _ready() -> void:
	name = "EffettiAutolavaggio"
	dirt = Node3D.new()
	dirt.name = "Macchie"
	add_child(dirt)
	other_dirt = Node3D.new()
	other_dirt.name = "AltreMacchie"
	add_child(other_dirt)
	foam = Node3D.new()
	foam.name = "Schiuma"
	add_child(foam)
	droplets = Node3D.new()
	droplets.name = "Gocce"
	add_child(droplets)
	shine = Node3D.new()
	shine.name = "Brillantezza"
	add_child(shine)
	supplies = Node3D.new()
	supplies.name = "OccorrenteLavaggio"
	add_child(supplies)
	# Un piccolo punto di lavaggio inventato, mostrato solo all'arrivo.
	G.cylinder(supplies, Vector3(1.85, 0.32, 1.45), 0.32, 0.64, Color("398bb8"))
	G.cylinder(supplies, Vector3(1.85, 0.65, 1.45), 0.27, 0.035, Color("98dce9"))
	G.box(supplies, Vector3(2.15, 0.08, 1.2), Vector3(0.35, 0.14, 0.23), Color("f1ca56"))
	G.box(supplies, Vector3(2.25, 0.035, 1.75), Vector3(0.5, 0.06, 0.32), Color("e7f1ec"))
	G.cylinder(supplies, Vector3(1.5, 0.2, 1.3), 0.11, 0.38, Color("7ccf9b"))
	supplies.hide()
	for point in [Vector3(1.04, 1.1, -1.4), Vector3(1.04, 1.5, -0.3), Vector3(1.04, 0.9, 0.8), Vector3(1.04, 1.6, 1.6), Vector3(1.04, 0.75, 2.15)]:
		var spot := G.sphere(dirt, point, 0.28, Color("a3422b"))
		spot.scale = Vector3(0.13, 0.65, 1.2)
	# Macchie visibili anche in marcia dall'altro lato e sul frontale.
	for point in [Vector3(-1.04, 1.1, -1.3), Vector3(-1.04, 1.45, 0.15), Vector3(-1.04, 0.9, 1.5)]:
		var spot := G.sphere(other_dirt, point, 0.25, Color("a3422b"))
		spot.scale = Vector3(0.13, 0.65, 1.2)
	for point in [Vector3(-0.55, 1.0, -2.67), Vector3(0.5, 1.3, -2.67),
			Vector3(-0.55, 1.3, 2.73), Vector3(0.45, 1.8, 2.73), Vector3(0.25, 0.85, 2.73)]:
		var spot := G.sphere(other_dirt, point, 0.22, Color("a3422b"))
		spot.scale = Vector3(1.0, 0.6, 0.15)
	for i in 20:
		var pos := Vector3(1.07, 0.72 + (i % 4) * 0.36, -1.65 + (i / 4) * 0.82)
		var bubble := G.sphere(foam, pos, 0.15 + (i % 3) * 0.035, Color("e6f8ff"))
		bubble.scale.x = 0.42
	for i in 9:
		var drop := G.sphere(droplets, Vector3(1.07, 0.8 + (i % 3) * 0.48, -1.4 + (i / 3) * 1.4), 0.085, Color("82d6e9"))
		drop.scale = Vector3(0.35, 1.25, 0.75)
	for point in [Vector3(1.08, 1.75, -1.2), Vector3(1.08, 1.25, 0.5), Vector3(1.08, 1.8, 1.7)]:
		var glint := Node3D.new()
		glint.position = point
		shine.add_child(glint)
		G.box(glint, Vector3.ZERO, Vector3(0.035, 0.5, 0.055), Color("ffe389"))
		G.box(glint, Vector3.ZERO, Vector3(0.035, 0.055, 0.5), Color("ffe389"))
	set_stage(0)

## 0 sporco, 1 insaponato, 2 strofinato, 3 sciacquato, 4 asciutto.
func set_stage(stage: int) -> void:
	if not is_instance_valid(dirt):
		return
	dirt.visible = stage < 2
	other_dirt.visible = stage < 2
	foam.visible = stage == 1 or stage == 2
	droplets.visible = stage == 3
	shine.visible = stage >= 4
	if is_instance_valid(effect_tween):
		effect_tween.kill()
	droplets.position = Vector3.ZERO
	shine.scale = Vector3.ONE
	if not is_inside_tree() or get_tree().get_meta("apollo_reduced_motion", false):
		return
	if stage == 3:
		droplets.position.y = 0.35
		effect_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		effect_tween.tween_property(droplets, "position:y", 0.0, 0.5).set_trans(Tween.TRANS_SINE)
	elif stage >= 4:
		shine.scale = Vector3.ONE * 0.8
		effect_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		effect_tween.tween_property(shine, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Elimina solo la macchia scelta, lasciando intatte le altre.
func scrub(index: int) -> bool:
	if index < 0 or index >= dirt.get_child_count():
		return false
	var spot: Node3D = dirt.get_child(index)
	if not spot.visible:
		return false
	spot.hide()
	return true

func spots_remaining() -> int:
	var count := 0
	for spot in dirt.get_children():
		if spot.visible:
			count += 1
	return count
