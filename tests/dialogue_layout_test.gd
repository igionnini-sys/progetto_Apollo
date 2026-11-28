extends SceneTree
## Verifica tutte le battute delle cutscene con il layout desktop o touch.
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func settled() -> void:
	for i in 3:
		await process_frame

func inspect_sequence(main: Node3D, name: String) -> void:
	while main.story_state in ["intro", "ending", "delivery_ending", "wash_intro", "wash_ending"]:
		await settled()
		var hud: CanvasLayer = main.hud
		var panel: Rect2 = hud.card.get_global_rect()
		var text: Rect2 = hud.content.get_child(2).get_global_rect()
		var actions: Rect2 = hud.content.get_child(3).get_global_rect()
		var toggle: Rect2 = hud.dialogue_view_toggle.get_global_rect()
		var context := "%s battuta %d (%s)" % [name, main.dialogue.index + 1, hud.card_layout]
		check(Rect2(0, 0, 1920, 1080).encloses(panel), context + ": pannello fuori schermo " + str(panel))
		check(panel.encloses(text) and panel.encloses(actions), context + ": testo o pulsanti fuori dal pannello")
		check(not text.intersects(actions), context + ": testo e pulsanti sovrapposti")
		check(not panel.intersects(toggle), context + ": comando per nascondere coperto")
		check(hud.dialogue_view_toggle.visible, context + ": comando per nascondere assente")
		if hud.card_layout == "slide":
			check(panel.size.x <= 1400 and panel.size.y <= 350, context + ": pannello troppo grande " + str(panel.size))
		main.dialogue.advance()

func run() -> void:
	for selection in [{"story": "school"}, {"story": "parking"}, {"race": "level2_race"}, {"wash": true}]:
		var main: Node3D = load("res://scenes/main/main.tscn").instantiate()
		main.use_volpiano = true
		main.selected_story = selection.get("story", "")
		main.selected_race = selection.get("race", "")
		main.selected_wash = selection.get("wash", false)
		root.add_child(main)
		await settled()
		var line_before: int = main.dialogue.index
		main.hud.dialogue_view_toggle.pressed.emit()
		check(not main.hud.card.visible and main.hud.dialogue_view_toggle.text == "Mostra testo" and main.dialogue.index == line_before, "Nascondere il testo non fa avanzare il dialogo")
		main.hud.dialogue_view_toggle.pressed.emit()
		check(main.hud.card.visible and main.dialogue.index == line_before, "Mostrare il testo ripristina la stessa battuta")
		await inspect_sequence(main, "Introduzione " + str(selection))
		main.finish()
		await inspect_sequence(main, "Epilogo " + str(selection))
		check(not main.hud.dialogue_view_toggle.visible, "Il comando non rimane nel menu dei risultati")
		paused = false
		main.queue_free()
		await settled()
	print("ESITO LAYOUT DIALOGHI: %d errori" % failures)
	quit(0 if failures == 0 else 1)
