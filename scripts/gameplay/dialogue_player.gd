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
const DRIVE_LINE_SECONDS := 4.5
const BARK_COOLDOWN_MS := 4500

func _ready() -> void:
	profile = Family.load_profile()
	lines = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/school.json"))
	lines.merge(JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/gino.json")))
	lines.merge(JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/wash.json")))
	lines.merge(JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/christmas.json")))

## `values`: segnaposto in più per le battute, per esempio {"fruit": "arance", "customer": "Nonna Rina"}.
func format_line(line: Dictionary, values: Dictionary = {}) -> String:
	var text := str(line.text).replace("{cats}", str(profile.cats.name)).replace("{grandmother}", str(profile.grandmother.name)).replace("{granddaughter}", str(profile.granddaughter.name)).replace("{accelerate}", Controls.accelerate_hint())
	for key in values:
		text = text.replace("{%s}" % key, str(values[key]))
	return ("Babbo Natale" if line.speaker == "santa" else str(profile[line.speaker].name)) + ": «" + text + "»"

func begin(key: String, extra: String = "", tail: String = "") -> void:
	clear_drive_lines()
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

func say(key: String, once: bool = true) -> void:
	if once and seen.has(key):
		return
	seen[key] = true
	current_text = format_line(lines[key])
	line_changed.emit()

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
	if get_tree().paused or drive_time <= 0.0:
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
	last_bark_ms = -100000
	seen.clear()
	sequence = []
	current_text = ""
