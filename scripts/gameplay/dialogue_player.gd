extends Node
signal line_changed
signal sequence_finished
const Family = preload("res://scripts/characters/family_profile.gd")
const Controls = preload("res://scripts/utilities/controls.gd")
var lines: Dictionary
var profile: Dictionary
var sequence: Array = []
var index: int = 0
var current_text: String = ""
var seen: Dictionary = {}
var last_bark_ms: int = -100000
var drive_queue: Array[String] = []
var drive_text: String = ""
var drive_time: float = 0.0
var said_queue: Array[String] = []
var said_time: float = 0.0
const DRIVE_LINE_SECONDS := 4.5
const BARK_COOLDOWN_MS := 4500
## Tempo minimo di lettura di una battuta di `say` prima che la successiva la sostituisca.
const SAY_MIN_SECONDS := 3.0

func _ready() -> void:
	profile = Family.load_profile()
	lines = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/school.json"))
	lines.merge(JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/gino.json")))
	lines.merge(JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/wash.json")))
	lines.merge(JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/christmas.json")))

## Sostituisce i nomi della famiglia e i comandi; usato anche per i titoli delle cutscene.
## `values`: segnaposto in più, per esempio {"fruit": "arance", "customer": "Nonna Rina"}.
func fill(text: String, values: Dictionary = {}) -> String:
	var result := text.replace("{cats}", str(profile.cats.name)).replace("{grandmother}", str(profile.grandmother.name)).replace("{granddaughter}", str(profile.granddaughter.name)).replace("{accelerate}", Controls.accelerate_hint())
	for key in values:
		result = result.replace("{%s}" % key, str(values[key]))
	return result

func format_line(line: Dictionary, values: Dictionary = {}) -> String:
	var speaker := "Babbo Natale" if line.speaker == "santa" else str(profile[line.speaker].name)
	# I nomi predefiniti possono essere minuscoli («le gatte»): come intestazione vanno in maiuscolo.
	speaker = speaker.left(1).to_upper() + speaker.substr(1)
	return speaker + ": «" + fill(str(line.text), values) + "»"

func begin(key: String, extra: String = "", tail: String = "") -> void:
	clear_drive_lines()
	clear_said_lines()
	sequence = lines[key].duplicate()
	if extra != "":
		sequence.append_array(lines[extra])
	if tail != "":
		sequence.append_array(lines[tail])
	index = 0
	current_text = format_line(sequence[index])
	line_changed.emit()

func advance() -> void:
	if sequence.is_empty():
		return
	index += 1
	if index >= sequence.size():
		sequence = []
		sequence_finished.emit()
	else:
		current_text = format_line(sequence[index])
		line_changed.emit()

func say(key: String, once: bool = true, urgent: bool = false) -> void:
	if once and seen.has(key):
		return
	seen[key] = true
	var text := format_line(lines[key])
	if urgent:
		said_queue.clear()
		_show_said(text)
		return
	if said_time > 0.0:
		# Due eventi ravvicinati: la battuta precedente resta leggibile e questa aspetta il suo turno.
		said_queue.append(text)
		return
	_show_said(text)

func _show_said(text: String) -> void:
	current_text = text
	said_time = SAY_MIN_SECONDS
	line_changed.emit()

func clear_said_lines() -> void:
	said_queue.clear()
	said_time = 0.0

## Battuta ripetibile durante la guida: una variante a caso, non più di una ogni pochi secondi.
## `important` scavalca l'attesa fra due battute (consegne fatte o mancate).
func bark(key: String, values: Dictionary = {}, important: bool = false) -> void:
	var now := Time.get_ticks_msec()
	if (now - last_bark_ms < BARK_COOLDOWN_MS and not important) or not lines.has(key):
		return
	last_bark_ms = now
	var entry: Variant = lines[key]
	if entry is Array:
		entry = entry.pick_random()
	current_text = format_line(entry, values)
	line_changed.emit()

## Battuta finale di Gino scelta a caso per la schermata dei risultati delle consegne.
func lines_for_delivery(stars: int, all_delivered: bool) -> String:
	var key := "gino_end_fast" if stars >= 3 else ("gino_end_all" if all_delivered else "gino_end_some")
	var entry: Array = lines[key]
	var picked: Dictionary = entry.pick_random()
	current_text = format_line(picked)
	return current_text

func bark_active() -> bool:
	return Time.get_ticks_msec() - last_bark_ms < 5500

## Durante la guida le battute importanti si susseguono senza sovrascriversi.
func queue_drive_lines(keys: Array) -> void:
	for key in keys:
		if lines.has(key):
			drive_queue.append(format_line(lines[key]))
	if drive_time <= 0.0:
		_next_drive_line()

func _next_drive_line() -> void:
	if drive_queue.is_empty():
		drive_text = ""
		drive_time = 0.0
	else:
		drive_text = drive_queue.pop_front()
		drive_time = DRIVE_LINE_SECONDS

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if said_time > 0.0:
		said_time -= delta
		if said_time <= 0.0 and not said_queue.is_empty():
			_show_said(said_queue.pop_front())
	if drive_time <= 0.0:
		return
	drive_time -= delta
	if drive_time <= 0.0:
		_next_drive_line()

func clear_drive_lines() -> void:
	drive_queue.clear()
	drive_text = ""
	drive_time = 0.0

func reset() -> void:
	clear_drive_lines()
	clear_said_lines()
	last_bark_ms = -100000
	seen.clear()
	sequence = []
	current_text = ""
