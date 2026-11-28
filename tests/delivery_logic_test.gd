extends SceneTree
## Logica del livello 2 senza scena: percorso, effetti, Gino capofila che resta davanti e aspetta Apollo.
const RaceTrack = preload("res://scripts/gameplay/race_track.gd")
const GinoDriver = preload("res://scripts/gameplay/gino_driver.gd")
const Effects = preload("res://scripts/gameplay/vehicle_effects.gd")
const Crate = preload("res://scripts/gameplay/fruit_crate.gd")
var failures: int = 0

func check(condition: bool, message: String) -> void:
	if condition:
		print("OK: " + message)
	else:
		failures += 1
		push_error(message)

## Sprint di prova a "L" con una curva smussata: 600 m circa.
func sprint() -> RaceTrack:
	var track := RaceTrack.new()
	track.setup([Vector3(0, 0, 0), Vector3(300, 0, 0), Vector3(320, 0, 20), Vector3(320, 0, 300)], false)
	return track

func _initialize() -> void:
	var track := sprint()
	check(track.length > 580.0 and track.length < 620.0, "lunghezza sprint %.0f m" % track.length)
	check(track.project(Vector3(90, 0, 3)) > 80.0 and track.project(Vector3(90, 0, 3)) < 100.0, "proiezione sul primo rettilineo")
	var fx := Effects.new()
	fx.boost()
	check(fx.speed_multiplier() > 1.4, "turbo aumenta la velocità")
	fx.update(2.0)
	check(is_equal_approx(fx.speed_multiplier(), 1.0), "turbo termina dopo 1,5 s")
	var dt := 1.0 / 60.0
	for level in ["more_help", "normal", "challenge"]:
		# Apollo a 11 m/s costanti: Gino resta davanti, vicino alla distanza voluta, e arriva per primo.
		var gino := GinoDriver.new()
		gino.setup(track, level, 15.0)
		var player := 0.0
		var time := 0.0
		var gaps: Array[float] = []
		while not gino.arrived and time < 200.0:
			player = minf(player + 11.0 * dt, track.length)
			gino.step(dt, player)
			time += dt
			if time > 15.0 and player < 280.0:
				gaps.append(gino.distance - player)
		var average := 0.0
		for g in gaps:
			average += g
		average /= maxf(gaps.size(), 1.0)
		check(gino.arrived and absf(average - gino.lead) < 10.0, "Gino (%s) fa strada a %.0f m (voluti %.0f) e arriva" % [level, average, gino.lead])
	# Apollo fermo: Gino si ferma ad aspettarlo, poi riparte quando Apollo si muove.
	var waiting := GinoDriver.new()
	waiting.setup(track, "normal", 15.0)
	for i in 60 * 30:
		waiting.step(dt, 0.0)
	check(waiting.waiting and waiting.speed < 0.5, "Apollo fermo: Gino si ferma ad aspettare a %.0f m" % waiting.distance)
	check(waiting.distance < waiting.lead + waiting.WAIT_GAP + 15.0, "Gino non si allontana troppo da Apollo fermo")
	for i in 60 * 3:
		waiting.step(dt, waiting.distance - 20.0)
	check(not waiting.waiting and waiting.speed > 3.0, "Apollo lo raggiunge: Gino riparte")
	# Apollo lo supera: Gino usa un turbo per tornare davanti.
	var passed := GinoDriver.new()
	passed.setup(track, "normal", 15.0)
	passed.distance = 100.0
	passed.speed = 10.0
	passed.step(dt, 110.0)
	check(passed.effects.is_boosting(), "Superato da Apollo, Gino usa un turbo per tornare davanti")
	# All'arrivo Gino si ferma e si sposta a lato.
	var parked := GinoDriver.new()
	parked.setup(track, "normal", 15.0)
	parked.distance = track.length - 1.0
	parked.speed = 8.0
	for i in 60 * 3:
		parked.step(dt, track.length - 10.0)
	check(parked.arrived and parked.speed == 0.0 and parked.lane > 2.0, "All'arrivo Gino parcheggia a lato")
	for id in ["arance", "mele", "pomodori", "banane", "uva"]:
		check(Crate.FRUITS.has(id) and Crate.fruit_with_article(id) != id, "Frutta %s con nome e articolo" % id)
	print("Verifiche logica consegne: %s" % ("OK" if failures == 0 else "%d FALLITE" % failures))
	quit(failures)
