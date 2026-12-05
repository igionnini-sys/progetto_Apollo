extends SceneTree
## Livelli grafici del computer (Bassa, Media, Alta, Ultra): tabella, ambiente e sole, impostazioni globali,
## salvataggio con conversione della vecchia «Grafica avanzata» e selettore nella pagina Schermo e grafica.
const Quality = preload("res://scripts/utilities/quality.gd")
const GraphicsLevels = preload("res://scripts/utilities/graphics_levels.gd")
const Atmosphere = preload("res://scripts/environment/atmosphere.gd")
const Store = preload("res://scripts/utilities/save_store.gd")
var failures := 0

func check(condition: bool, message: String) -> void:
	if condition:
		print("OK: ", message)
	else:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func reopen(path: String, text: String) -> Store:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	var store := Store.new()
	store.path = path
	store.restore()
	return store

func run() -> void:
	Quality.forced = false
	var forward_plus := RenderingServer.get_current_rendering_method() == "forward_plus"

	# Tabella: ogni livello almeno quanto il precedente.
	check(GraphicsLevels.LEVELS.size() == 4 and GraphicsLevels.NAMES == ["Bassa", "Media", "Alta", "Ultra"], "Quattro livelli con i nomi del menu")
	var growing := true
	for i in range(1, 4):
		var a: Dictionary = GraphicsLevels.LEVELS[i - 1]
		var b: Dictionary = GraphicsLevels.LEVELS[i]
		growing = growing and b.shadow_distance > a.shadow_distance and b.shadow_atlas >= a.shadow_atlas and b.shadow_filter > a.shadow_filter and b.msaa >= a.msaa and b.detail > a.detail
	check(growing, "Ombre, filtro, antialiasing e dettaglio crescono da Bassa a Ultra")
	check(GraphicsLevels.clamp_level(-3) == 0 and GraphicsLevels.clamp_level(9) == 3 and GraphicsLevels.label(7) == "Ultra", "Livelli fuori scala riportati all'intervallo")
	check(GraphicsLevels.describe(3).begins_with("Ultra") and GraphicsLevels.describe(0).begins_with("Bassa"), "Descrizioni per il menu")
	var default_level := GraphicsLevels.default_level()
	check(default_level != GraphicsLevels.ULTRA and (default_level == GraphicsLevels.LOW) == (RenderingServer.get_current_rendering_method() == "gl_compatibility"), "Livello del primo avvio: mai Ultra, Bassa solo con OpenGL (%s)" % GraphicsLevels.label(default_level))

	# Ambiente e sole: Alta coincide con la vecchia grafica avanzata, Media con la versione senza.
	var holder := Node3D.new()
	root.add_child(holder)
	var created := Atmosphere.create(holder, true)
	var env: Environment = created.environment
	var sun: DirectionalLight3D = created.sun
	Atmosphere.apply_quality(env, sun, GraphicsLevels.LOW, true)
	check(sun.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL and sun.directional_shadow_max_distance == 60.0 and not sun.directional_shadow_blend_splits, "Bassa: una cascata d'ombra entro 60 m")
	check(not env.glow_enabled and not env.ssao_enabled and not env.ssil_enabled and env.sky.radiance_size == Sky.RADIANCE_SIZE_64, "Bassa: niente glow, SSAO, SSIL; riflessi del cielo a 64")
	Atmosphere.apply_quality(env, sun, GraphicsLevels.MEDIUM, true)
	check(sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS and env.glow_enabled and env.ssao_enabled == forward_plus and not env.ssil_enabled, "Media: due cascate, glow, solo SSAO")
	Atmosphere.apply_quality(env, sun, GraphicsLevels.HIGH, true)
	check(sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS and sun.directional_shadow_max_distance == Atmosphere.SHADOW_DISTANCE and is_equal_approx(sun.light_angular_distance, 1.1), "Alta: quattro cascate a 150 m e sole morbido, come prima")
	check(env.ssao_enabled == forward_plus and env.ssil_enabled == forward_plus and env.sky.radiance_size == Sky.RADIANCE_SIZE_128, "Alta: SSAO e SSIL con Forward+, cielo a 128")
	Atmosphere.apply_quality(env, sun, GraphicsLevels.ULTRA, false)
	check(sun.directional_shadow_max_distance == 250.0 and env.sky.radiance_size == Sky.RADIANCE_SIZE_256 and not sun.shadow_enabled, "Ultra: ombre fino a 250 m, cielo a 256; l'interruttore ombre resta indipendente")
	check(env.sdfgi_enabled == forward_plus and env.volumetric_fog_enabled == forward_plus and env.ssr_enabled == forward_plus and is_equal_approx(env.glow_bloom, GraphicsLevels.ULTRA_GLOW_BLOOM if forward_plus else GraphicsLevels.GLOW_BLOOM), "Ultra: illuminazione globale, nebbia volumetrica, riflessi e bloom più ampio solo con Forward+")
	Atmosphere.apply_quality(env, sun, GraphicsLevels.HIGH, true)
	check(not env.sdfgi_enabled and not env.volumetric_fog_enabled and not env.ssr_enabled and is_equal_approx(env.glow_bloom, GraphicsLevels.GLOW_BLOOM), "Tornando ad Alta gli effetti di luce Ultra si spengono")
	Quality.forced = true
	Atmosphere.apply_quality(env, sun, GraphicsLevels.ULTRA, true)
	check(sun.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL and not env.glow_enabled and not env.ssao_enabled and not env.sdfgi_enabled and not env.volumetric_fog_enabled, "Mobile: profilo leggero anche con Ultra salvato")
	Quality.forced = false
	holder.queue_free()

	# Impostazioni globali e viewport.
	var viewport := SubViewport.new()
	root.add_child(viewport)
	GraphicsLevels.apply(viewport, GraphicsLevels.ULTRA)
	check(viewport.msaa_3d == Viewport.MSAA_4X and viewport.screen_space_aa == Viewport.SCREEN_SPACE_AA_SMAA, "Ultra: MSAA 4× con SMAA")
	# Il valore del parametro globale `apollo_detail` non si può rileggere fuori dall'editor: si controlla la tabella.
	check(GraphicsLevels.settings_for(GraphicsLevels.ULTRA).detail == 3 and ProjectSettings.has_setting("shader_globals/apollo_detail"), "Ultra: dettaglio degli shader al massimo, parametro globale dichiarato")
	GraphicsLevels.apply(viewport, GraphicsLevels.LOW)
	check(viewport.msaa_3d == Viewport.MSAA_DISABLED and viewport.screen_space_aa == Viewport.SCREEN_SPACE_AA_DISABLED, "Bassa: nessun antialiasing")
	Quality.forced = true
	viewport.msaa_3d = Viewport.MSAA_2X
	GraphicsLevels.apply(viewport, GraphicsLevels.ULTRA)
	check(viewport.msaa_3d == Viewport.MSAA_2X, "Mobile: il livello non tocca il viewport")
	Quality.forced = false
	GraphicsLevels.apply(viewport, GraphicsLevels.HIGH)
	viewport.queue_free()

	# Salvataggio: chiave nuova, conversione della vecchia, valori non validi.
	DirAccess.make_dir_recursive_absolute("res://build/verifica")
	var filename := "res://build/verifica/graphics-test-save.json"
	var fresh := reopen(filename, "")
	check(fresh.settings.graphics == default_level and not fresh.settings.has("hq_graphics"), "Primo avvio: livello del dispositivo, vecchia chiave assente")
	fresh.settings.graphics = GraphicsLevels.ULTRA
	check(fresh.save(), "Salvataggio del livello")
	var reopened := Store.new()
	reopened.path = filename
	reopened.restore()
	check(reopened.settings.graphics == GraphicsLevels.ULTRA and reopened.settings.graphics is int, "Riapertura conserva Ultra")
	check(reopen(filename, '{"version": 1, "settings": {"hq_graphics": true}}').settings.graphics == GraphicsLevels.HIGH, "Vecchia grafica avanzata attiva: Alta")
	check(reopen(filename, '{"version": 1, "settings": {"hq_graphics": false}}').settings.graphics == GraphicsLevels.MEDIUM, "Vecchia grafica avanzata spenta: Media")
	check(reopen(filename, '{"version": 1, "settings": {"hq_graphics": false, "graphics": 0}}').settings.graphics == GraphicsLevels.LOW, "Con entrambe le chiavi vale quella nuova")
	check(reopen(filename, '{"version": 1, "settings": {"graphics": 7}}').settings.graphics == default_level and reopen(filename, '{"version": 1, "settings": {"graphics": "Ultra"}}').settings.graphics == default_level and reopen(filename, '{"version": 1, "settings": {"graphics": 1.5, "hq_graphics": false}}').settings.graphics == GraphicsLevels.MEDIUM, "Valori non validi: livello predefinito (o quello della vecchia chiave)")
	for suffix in ["", ".bak", ".tmp", ".corrupt"]:
		if FileAccess.file_exists(filename + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(filename + suffix))

	# Menu: l'interruttore è sparito, il selettore cicla i livelli e li applica subito.
	var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	main.save_store.settings.graphics = GraphicsLevels.HIGH
	main.hud.show_settings()
	var old_toggle := false
	var display_button: Button = null
	for child in main.hud.content.get_children():
		if child is CheckButton and (child as CheckButton).text.contains("Grafica avanzata"):
			old_toggle = true
		elif child is Button and (child as Button).text.begins_with("Qualità grafica"):
			display_button = child
	check(not old_toggle and display_button != null, "Impostazioni: niente più «Grafica avanzata», pulsante verso Qualità grafica")
	display_button.pressed.emit()
	var graphics_button: Button = null
	for child in main.hud.content.get_children():
		if child is Button and (child as Button).text.contains("Qualità grafica: "):
			graphics_button = child
	check(graphics_button != null and graphics_button.text.contains("Alta") and not graphics_button.focus_neighbor_bottom.is_empty(), "Selettore del livello presente, su Alta e raggiungibile con il controller")
	var lamps: Array[Node] = get_nodes_in_group(GraphicsLevels.VEHICLE_LIGHTS)
	var shadows_off := not lamps.is_empty()
	for lamp: Node in lamps:
		shadows_off = shadows_off and not (lamp as Light3D).shadow_enabled
	check(lamps.size() >= 4 and shadows_off, "Alta: fari e retromarcia di Apollo senza ombre (%d luci)" % lamps.size())
	var dynamic := true
	for item in main.vehicle.find_children("*", "GeometryInstance3D", true, false):
		dynamic = dynamic and (item as GeometryInstance3D).gi_mode == GeometryInstance3D.GI_MODE_DYNAMIC
	check(dynamic, "Apollo dinamico per l'illuminazione globale: nessuna sagoma lasciata dove passa")
	graphics_button.pressed.emit()
	check(main.save_store.settings.graphics == GraphicsLevels.ULTRA and graphics_button.text.contains("Ultra") and main.sun.directional_shadow_max_distance == 250.0 and main.get_viewport().screen_space_aa == Viewport.SCREEN_SPACE_AA_SMAA, "Ultra scelto e applicato subito")
	var shadows_on := true
	for lamp: Node in lamps:
		shadows_on = shadows_on and (lamp as Light3D).shadow_enabled == forward_plus
	check(shadows_on and main.environment.sdfgi_enabled == forward_plus, "Ultra: i fari proiettano ombre e la luce rimbalza (Forward+)")
	graphics_button.pressed.emit()
	check(main.save_store.settings.graphics == GraphicsLevels.LOW and main.sun.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL, "Dopo Ultra si torna a Bassa")
	main.save_store.settings.graphics = GraphicsLevels.HIGH
	main.apply_settings()
	main.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(100)
	print("Livelli grafici: ", "tutto superato" if failures == 0 else "%d errori" % failures)
	quit(1 if failures > 0 else 0)
