extends RefCounted
## Un solo documento locale, senza coordinate o dati personali.
const Quality = preload("res://scripts/utilities/quality.gd")
const GraphicsLevels = preload("res://scripts/utilities/graphics_levels.gd")
const DEFAULTS = {"music": 0.35, "effects": 0.65, "gentle": false, "reduced_motion": false, "shadows": true, "graphics": 2, "show_fps": false, "fullscreen": false, "resolution": 0, "upscaler": 1, "adaptive": false, "camera": 4.0, "race_assist": 0.5}
## Impostazioni intere: intervallo ammesso. `resolution` è il lato corto del 3D in pixel (0 = automatica, 100000 = nativa);
## `upscaler` 0 = bilineare, 1 = FSR 1.0, 2 = FSR 2.2 (vedi Quality); `graphics` 0 = Bassa … 3 = Ultra (vedi GraphicsLevels).
const INTEGER_RANGES := {"resolution": [0, 100000], "upscaler": [0, 2], "graphics": [0, 3]}
## Tutti i traguardi dell'album, nell'ordine in cui compaiono.
const ACHIEVEMENTS := ["wallet", "all_money", "gino_helper", "gino_express", "apollo_splendente", "natale"]
## Modalità delle consegne con un record di tempo proprio: livello di aiuto, eventualmente in guida tranquilla.
const DELIVERY_MODES := ["more_help", "normal", "challenge", "more_help_tranquilla", "normal_tranquilla", "challenge_tranquilla"]
var path: String = "user://apollo_save.json"
var memory_only: bool = false
var settings: Dictionary = DEFAULTS.duplicate()
var parks: Array = []
var stories: Array = []
var achievements: Array = []
## `best_time` è il record assoluto (salvataggi precedenti); `best_times` il record per modalità.
var gino_results: Dictionary = {"runs": 0, "best_stars": 0, "best_deliveries": 0, "best_time": 0.0, "best_times": {}}
var journey_stars: Dictionary = {"school": 0, "parking": 0}
var recovered: bool = false
var last_error: String = ""

static func session(tree: SceneTree) -> RefCounted:
	if tree.has_meta("apollo_save_store"):
		return tree.get_meta("apollo_save_store")
	var result = load("res://scripts/utilities/save_store.gd").new()
	var tree_script: Script = tree.get_script()
	result.memory_only = tree_script != null and tree_script.resource_path.begins_with("res://tests/")
	if not result.memory_only:
		result.restore()
	if not tree.has_meta("apollo_park_rewards"):
		tree.set_meta("apollo_park_rewards", result.parks.duplicate())
	if not tree.has_meta("apollo_story_rewards"):
		tree.set_meta("apollo_story_rewards", result.stories.duplicate())
	tree.set_meta("apollo_save_store", result)
	return result

func read_document(filename: String) -> Dictionary:
	if not FileAccess.file_exists(filename):
		return {}
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(filename)) != OK:
		return {}
	if not parser.data is Dictionary or parser.data.get("version") != 1:
		return {}
	return parser.data

func restore() -> void:
	settings = DEFAULTS.duplicate()
	settings.adaptive = Quality.default_adaptive()
	settings.graphics = GraphicsLevels.default_level()
	parks = []
	stories = []
	achievements = []
	gino_results = {"runs": 0, "best_stars": 0, "best_deliveries": 0, "best_time": 0.0, "best_times": {}}
	journey_stars = {"school": 0, "parking": 0}
	recovered = false
	var data := read_document(path)
	if data.is_empty():
		data = read_document(path + ".bak")
		recovered = not data.is_empty()
	apply_document(data)

## Un intero nell'intervallo ammesso; qualsiasi altra cosa (testo, decimali, fuori scala) torna al valore predefinito.
## Per `resolution` sono validi 0, 100000 e i lati corti ragionevoli (360–4320 px).
func valid_integer(key: String, value: Variant, fallback: Variant = null) -> int:
	var default: int = DEFAULTS[key] if fallback == null else int(fallback)
	if not (value is float or value is int) or not is_finite(float(value)) or float(value) != floorf(float(value)):
		return default
	var number := int(value)
	var bounds: Array = INTEGER_RANGES[key]
	if number < bounds[0] or number > bounds[1]:
		return default
	if key == "resolution" and number != 0 and number != bounds[1] and (number < 360 or number > 4320):
		return default
	return number

## Predefinito di un'impostazione assente o non valida. Dipendono dal dispositivo la risoluzione adattiva e il livello
## grafico; per il livello vale anche il vecchio interruttore «Grafica avanzata» (`hq_graphics`): attivo = Alta, spento = Media.
func default_for(key: String, source: Dictionary) -> Variant:
	if key == "adaptive":
		return Quality.default_adaptive()
	if key == "graphics":
		var legacy: Variant = source.get("hq_graphics")
		if legacy is bool:
			return GraphicsLevels.HIGH if legacy else GraphicsLevels.MEDIUM
		return GraphicsLevels.default_level()
	return DEFAULTS[key]

func apply_document(data: Dictionary) -> void:
	var source: Variant = data.get("settings", {})
	if source is Dictionary:
		for key in DEFAULTS:
			var fallback: Variant = default_for(key, source)
			var value: Variant = source.get(key, fallback)
			if DEFAULTS[key] is bool:
				settings[key] = value if value is bool else fallback
			elif INTEGER_RANGES.has(key):
				settings[key] = valid_integer(key, value, fallback)
			elif (value is float or value is int) and is_finite(float(value)):
				settings[key] = clampf(float(value), 1.0 if key == "camera" else 0.0, 6.0 if key == "camera" else 1.0)
	parks = validated_ids(data.get("parks", []), ["madonna", "san_grato"])
	stories = validated_ids(data.get("stories", []), ["school", "parking"])
	if "parking" in stories and not "school" in stories:
		stories.erase("parking")
	achievements = validated_ids(data.get("achievements", []), ACHIEVEMENTS)
	var gino_data: Variant = data.get("gino_results", {})
	if gino_data is Dictionary:
		for key in ["runs", "best_stars", "best_deliveries"]:
			var value: Variant = gino_data.get(key, 0)
			if (value is int or value is float) and is_finite(float(value)):
				gino_results[key] = clampi(int(value), 0, 3 if key == "best_stars" else 100000)
		var best: Variant = gino_data.get("best_time", 0.0)
		if (best is int or best is float) and is_finite(float(best)):
			gino_results.best_time = clampf(float(best), 0.0, 3600.0)
		var times: Variant = gino_data.get("best_times", {})
		gino_results.best_times = {}
		if times is Dictionary:
			for mode in times:
				var value: Variant = times[mode]
				if mode in DELIVERY_MODES and (value is int or value is float) and is_finite(float(value)) and float(value) > 0.0:
					gino_results.best_times[mode] = clampf(float(value), 0.0, 3600.0)
	var star_data: Variant = data.get("journey_stars", {})
	if star_data is Dictionary:
		for id in journey_stars:
			var value: Variant = star_data.get(id, 0)
			if (value is int or value is float) and is_finite(float(value)):
				journey_stars[id] = clampi(int(value), 0, 3)

## Registra un giro di consegne con Gino: restituisce i traguardi nuovi ottenuti.
## Il tempo record vale solo quando tutte le consegne sono state fatte; con `mode` vale anche
## per quella modalità, così un giro in guida tranquilla non si confronta con uno a piena velocità.
func record_delivery(delivered: int, total: int, stars: int, seconds: float, mode: String = "") -> Array:
	gino_results.runs += 1
	gino_results.best_stars = maxi(gino_results.best_stars, clampi(stars, 0, 3))
	gino_results.best_deliveries = maxi(gino_results.best_deliveries, delivered)
	var gained: Array = []
	if total > 0 and delivered >= total:
		if gino_results.best_time <= 0.0 or seconds < gino_results.best_time:
			gino_results.best_time = snappedf(seconds, 0.1)
		if mode in DELIVERY_MODES:
			var previous: float = best_time_for(mode)
			if previous <= 0.0 or seconds < previous:
				gino_results.best_times[mode] = snappedf(seconds, 0.1)
		if not "gino_helper" in achievements:
			achievements.append("gino_helper")
			gained.append("gino_helper")
	if stars >= 3 and not "gino_express" in achievements:
		achievements.append("gino_express")
		gained.append("gino_express")
	return gained

## Record di tempo della modalità indicata (0 se non c'è ancora).
func best_time_for(mode: String) -> float:
	var times: Variant = gino_results.get("best_times", {})
	return float(times.get(mode, 0.0)) if times is Dictionary else 0.0

func validated_ids(values: Variant, allowed: Array) -> Array:
	var result: Array = []
	if values is Array:
		for value in values:
			if value in allowed and not value in result:
				result.append(value)
	return result

func save(tree: SceneTree = null) -> bool:
	last_error = ""
	if tree != null:
		parks = validated_ids(tree.get_meta("apollo_park_rewards", []), ["madonna", "san_grato"])
		stories = validated_ids(tree.get_meta("apollo_story_rewards", []), ["school", "parking"])
	if memory_only:
		return true
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		last_error = "Impossibile scrivere il salvataggio. I premi restano disponibili nella partita."
		return false
	file.store_string(JSON.stringify({"version": 1, "settings": settings, "parks": parks, "stories": stories, "achievements": achievements, "gino_results": gino_results, "journey_stars": journey_stars}, "\t"))
	file.flush()
	var status := file.get_error()
	file.close()
	if status != OK:
		last_error = "Scrittura del salvataggio non riuscita."
		return false
	var absolute := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		# Non sostituire una copia valida con un documento danneggiato.
		var suffix := ".bak" if not read_document(path).is_empty() else ".corrupt"
		if FileAccess.file_exists(path + suffix):
			if DirAccess.remove_absolute(absolute + suffix) != OK:
				last_error = "Impossibile aggiornare la copia di sicurezza."
				return false
		if DirAccess.rename_absolute(absolute, absolute + suffix) != OK:
			last_error = "Impossibile conservare il salvataggio precedente."
			return false
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary), absolute) != OK:
		last_error = "Impossibile completare il salvataggio; la copia precedente resta recuperabile."
		return false
	return true
