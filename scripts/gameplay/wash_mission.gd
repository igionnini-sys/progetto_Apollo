extends "res://scripts/gameplay/practice_mission.gd"
## Via Trento, Circonvallazione, Via Umberto Primo e zona chiesa: quattro indovinelli e lavaggio.
signal question_ready
signal wash_ready

const RIDDLES_PATH := "res://data/levels/level3_riddles.json"
## Usati solo se il file degli indovinelli manca o è danneggiato: la missione resta giocabile.
const FALLBACK_RIDDLES := [
	{"id": 101, "question": "Fa tante bolle e profuma di pulito. Che cos'è?", "correct": "Il sapone", "choices": ["Il sapone", "Il sasso", "La sabbia"]},
	{"id": 102, "question": "È morbida, piena di buchi e beve l'acqua. Che cos'è?", "correct": "La spugna", "choices": ["La spugna", "Il mattone", "La forchetta"]},
	{"id": 103, "question": "Si riempie al rubinetto e si porta per il manico. Che cos'è?", "correct": "Il secchio", "choices": ["Il secchio", "Il cuscino", "Il libro"]},
	{"id": 104, "question": "Quando esci dal bagno ti abbraccia e ti asciuga. Che cos'è?", "correct": "L'asciugamano", "choices": ["L'asciugamano", "L'ombrello", "La sciarpa"]},
]
const Track = preload("res://scripts/gameplay/race_track.gd")
var track := Track.new()
# Vie e oggetti arrivano da data/map/wash_route.json: un oggetto per tappa, l'ultima tappa è il lavaggio.
# Gli indovinelli condividono un unico mazzo.
var stop_streets: Array[String] = []
var items: Array[String] = []
var selected_questions: Array[Dictionary] = []
var riddle_bank: Array = []
var riddle_deck: Array = []
var random := RandomNumberGenerator.new()
var wash_mode := true
var waiting := false
var collected: Array[String] = []

func configure_route(route: Array, nodes: Dictionary) -> void:
	var line: Array = []
	for id in route:
		line.append(nodes[str(id)])
	track.setup(line, false)
	route_mode = true

func configure_stops(stops: Array) -> void:
	stop_streets.clear()
	items.clear()
	for i in stops.size():
		stop_streets.append(str(stops[i].street))
		if i < stops.size() - 1:
			items.append(str(stops[i].item))

## Indovinelli validi del file. Con un file mancante, danneggiato o troppo corto si usano quelli di riserva.
static func load_riddles(path: String, needed: int) -> Array:
	var valid: Array = []
	var json := JSON.new()
	if FileAccess.file_exists(path) and json.parse(FileAccess.get_file_as_string(path)) == OK and json.data is Array:
		for entry: Variant in json.data:
			if entry is Dictionary and entry.has("id") and entry.get("question") is String and entry.get("choices") is Array \
					and entry.choices.size() >= 2 and entry.choices.count(entry.get("correct")) == 1:
				valid.append(entry)
	if valid.size() < needed:
		push_warning("Indovinelli non leggibili in %s: uso quelli di riserva." % path)
		return FALLBACK_RIDDLES.duplicate(true)
	return valid

func restart() -> void:
	super.restart()
	waiting = false
	collected.clear()
	random.randomize()
	selected_questions.clear()
	if riddle_bank.is_empty():
		riddle_bank = load_riddles(RIDDLES_PATH, items.size())
	# Il menu ricrea la scena: conserviamo il mazzo nella sessione, non nel nodo della missione.
	if get_tree().has_meta("apollo_wash_riddle_deck"):
		riddle_deck = get_tree().get_meta("apollo_wash_riddle_deck")
	else:
		get_tree().set_meta("apollo_wash_riddle_deck", riddle_deck)
	for i in items.size():
		if riddle_deck.is_empty():
			# A cavallo di due mazzi, escludiamo gli indovinelli gia' scelti per questa partita.
			for candidate: Dictionary in riddle_bank:
				var already_chosen := false
				for selected: Dictionary in selected_questions:
					if selected.id == candidate.id:
						already_chosen = true
				if not already_chosen:
					riddle_deck.append(candidate)
		var entry: Dictionary = riddle_deck.pop_at(random.randi_range(0, riddle_deck.size() - 1)).duplicate(true)
		var options: Array = entry.choices.duplicate()
		for n in range(options.size() - 1, 0, -1):
			var other := random.randi_range(0, n)
			var temp: Variant = options[n]
			options[n] = options[other]
			options[other] = temp
		entry.choices = options
		entry.answer = options.find(entry.correct)
		entry.item = items[i]
		selected_questions.append(entry)

func current_question() -> Dictionary:
	return selected_questions[stage]

func _physics_process(_delta: float) -> void:
	if not active or finished or waiting:
		return
	var offset := vehicle.global_position - destination()
	offset.y = 0.0
	if offset.length() < 6.0 and absf(vehicle.speed) < 0.8:
		waiting = true
		if stage < items.size():
			question_ready.emit()
		else:
			wash_ready.emit()

func answer(index: int) -> bool:
	if not waiting or stage >= items.size() or index != current_question().answer:
		return false
	collected.append(items[stage])
	stage += 1
	waiting = false
	changed.emit()
	return true

func finish_wash() -> void:
	if not waiting or stage != items.size() or collected.size() != items.size():
		return
	finished = true
	waiting = false
	completed.emit()

func instructions() -> String:
	if finished:
		return "Apollo splende! Lavaggio completato."
	if waiting and stage >= items.size():
		return "Laviamo Apollo insieme!"
	var offset := destination() - vehicle.global_position
	offset.y = 0.0
	var sample: Vector3 = track.sample(minf(track.project(vehicle.global_position) + 15.0, track.project(destination()))).position if track.length > 0.0 else destination()
	var direction := sample - vehicle.global_position
	var angle := angle_difference(vehicle.rotation.y, atan2(-direction.x, -direction.z))
	var arrow := "\u2191"
	if angle > 0.35:
		arrow = "\u2190"
	elif angle < -0.35:
		arrow = "\u2192"
	if stage < items.size():
		var street: String = stop_streets[stage] if stage < stop_streets.size() else "Tappa %d" % (stage + 1)
		return "%s %s: %s - %d m" % [arrow, street, items[stage], roundi(offset.length())]
	return "%s Zona chiesa: fermati al punto di lavaggio - %d m" % [arrow, roundi(offset.length())]
