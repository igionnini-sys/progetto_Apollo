extends RefCounted
## Schermo intero e risoluzione: elenco delle scelte del menu e applicazione alla finestra.
## La risoluzione scelta è il lato corto del 3D: in finestra è anche la dimensione della finestra, in schermo intero
## il 3D viene disegnato a quella risoluzione e ingrandito (vedi Quality.apply e gli upscaler).
const Quality = preload("res://scripts/utilities/quality.gd")
const HEIGHTS := [2160, 1440, 1080, 900, 720, 540]
## Spazio da lasciare a barra del titolo, bordi e barra delle applicazioni quando la finestra deve starci.
const WINDOW_MARGIN := 90

## Ultimo stato applicato alla finestra: si cambia solo ciò che l'utente ha modificato, così muovere un cursore non
## rimette in posizione una finestra che ha spostato o ridimensionato a mano. Parte dallo stato dell'avvio.
static var applied := {"fullscreen": false, "resolution": Quality.AUTO}

## Schermo intero e finestra si scelgono solo su computer.
static func can_change_window() -> bool:
	return OS.has_feature("pc")

## Risoluzioni proponibili per uno schermo di questa dimensione, dalla migliore alla più leggera.
## Sul desktop «automatica» è la piena risoluzione; sui dispositivi mobili è 900 px e la piena risoluzione è a parte.
static func choices(screen: Vector2i) -> Array[int]:
	var short := mini(screen.x, screen.y)
	var result: Array[int] = [Quality.AUTO]
	if Quality.mobile():
		result.append(Quality.NATIVE)
	for height: int in HEIGHTS:
		if height < short and not (Quality.mobile() and height == int(Quality.TARGET_SHORT_SIDE)):
			result.append(height)
	return result

static func label(resolution: int, screen: Vector2i) -> String:
	var short := mini(screen.x, screen.y)
	if resolution == Quality.AUTO:
		if Quality.mobile():
			return "Automatica · %dp" % mini(int(Quality.TARGET_SHORT_SIDE), short)
		return "Nativa · %d × %d" % [screen.x, screen.y]
	if resolution >= Quality.NATIVE:
		return "Nativa · %dp" % short
	return "%dp" % resolution

## Scelta successiva (o precedente) nell'elenco; un valore salvato che non c'è più riparte dalla prima.
static func step(current: int, screen: Vector2i, direction: int = 1) -> int:
	var options := choices(screen)
	var index := options.find(current)
	if index < 0:
		return options[0]
	return options[(index + direction + options.size()) % options.size()]

## Dimensione di una finestra con quel lato corto, ridotta se non starebbe sullo schermo.
static func window_size_for(resolution: int, usable: Vector2i) -> Vector2i:
	var size := Vector2i(roundi(resolution * 16.0 / 9.0), resolution)
	var limit := Vector2i(usable.x, maxi(usable.y - WINDOW_MARGIN, 240))
	if size.x > limit.x or size.y > limit.y:
		var fit := minf(float(limit.x) / size.x, float(limit.y) / size.y)
		size = Vector2i(roundi(size.x * fit), roundi(size.y * fit))
	return size

static func apply_window(window: Window, settings: Dictionary) -> void:
	if not can_change_window() or DisplayServer.get_name() == "headless":
		return
	var fullscreen: bool = settings.get("fullscreen", false)
	var resolution: int = int(settings.get("resolution", Quality.AUTO))
	var was_fullscreen: bool = applied.fullscreen
	var changed_resolution: bool = resolution != applied.resolution
	applied = {"fullscreen": fullscreen, "resolution": resolution}
	if fullscreen != was_fullscreen:
		window.mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
	# Solo con una risoluzione scelta esplicitamente la finestra cambia dimensione (e si ricentra).
	if fullscreen or resolution <= 0 or resolution >= Quality.NATIVE:
		return
	if not changed_resolution and fullscreen == was_fullscreen:
		return
	var usable := DisplayServer.screen_get_usable_rect(window.current_screen)
	window.size = window_size_for(resolution, usable.size)
	window.position = usable.position + (usable.size - window.get_size_with_decorations()) / 2
