extends SceneTree
## La selezione non deve ricominciare se la missione viene riaperta dal menu.
const WashMission = preload("res://scripts/gameplay/wash_mission.gd")
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	# Le tappe arrivano dal percorso, come nel gioco: un oggetto (e un indovinello) per tappa.
	var stops: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/map/wash_route.json")).stops
	var seen := {}
	var success := true
	for run_index in 6:
		var mission := Node.new()
		mission.set_script(WashMission)
		mission.configure_stops(stops)
		root.add_child(mission)
		mission.restart()
		for entry: Dictionary in mission.selected_questions:
			if seen.has(entry.id):
				success = false
			seen[entry.id] = true
		mission.queue_free()
		await process_frame
	if seen.size() != 24:
		success = false
	print("Riapertura missione: ", seen.size(), " indovinelli diversi su 24; ", "OK" if success else "ERRORE")
	quit(0 if success else 1)
