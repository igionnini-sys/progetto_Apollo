extends RefCounted
## IA di Gino nel livello delle consegne: fa da capofila. Segue la polilinea, frena in anticipo in curva,
## resta qualche decina di metri davanti ad Apollo (così le cassette che perde cadono davanti al giocatore)
## e, se Apollo resta indietro, rallenta fino ad aspettarlo. All'arrivo si ferma a lato.
## Logica pura: il veicolo di Gino legge `distance`, `lane` e si posiziona con track.sample(distance).
const Effects = preload("res://scripts/gameplay/vehicle_effects.gd")
## Per livello di aiuto: distanza tenuta davanti ad Apollo (m) e ritmo rispetto alla velocità massima di Apollo.
const ASSIST := {
	"more_help": {"lead": 22.0, "pace": 0.85},
	"normal": {"lead": 28.0, "pace": 0.92},
	"challenge": {"lead": 34.0, "pace": 1.0},
}
const WAIT_GAP := 18.0          # oltre lead + WAIT_GAP Gino si ferma ad aspettare
const RESUME_GAP := 12.0        # riparte quando Apollo torna entro lead + RESUME_GAP
const CATCH_UP_BOOST_EVERY := 6.0
const ACCEL := 5.5
const BOOST_ACCEL := 14.0
const BRAKE := 10.0
const LATERAL_ACCEL := 6.5      # m/s² tollerati in curva
const START_LANE := 1.3
const PARK_LANE := 2.2          # a lato della strada, all'arrivo
const LANE_LIMIT := 2.0
const LOOKAHEAD := [0.0, 8.0, 16.0, 24.0, 32.0, 42.0]

var track
var effects := Effects.new()
var player_max_speed: float = 15.0
var lead: float = 28.0
var pace: float = 0.92
var distance: float = 0.0      # avanzamento lungo il percorso (m)
var speed: float = 0.0
var lane: float = START_LANE   # spostamento laterale, positivo a destra
var waiting: bool = false      # fermo ad aspettare Apollo
var arrived: bool = false
var yielding: bool = false
var time: float = 0.0
var catch_up_cooldown: float = 0.0

func setup(route_track, assist: String = "normal", max_speed: float = 15.0) -> void:
	track = route_track
	player_max_speed = max_speed
	var values: Dictionary = ASSIST.get(assist, ASSIST["normal"])
	lead = values.lead
	pace = values.pace

func reset() -> void:
	distance = 0.0
	speed = 0.0
	lane = START_LANE
	time = 0.0
	catch_up_cooldown = 0.0
	waiting = false
	arrived = false
	yielding = false
	effects = Effects.new()

## Velocità massima ammessa dalle curve nei prossimi metri, includendo lo spazio di frenata.
func corner_limit() -> float:
	var limit := INF
	for look: float in LOOKAHEAD:
		var curve: float = track.curvature(distance + look, 9.0)
		if curve > 0.004:
			var safe: float = sqrt(LATERAL_ACCEL / curve)
			limit = minf(limit, sqrt(safe * safe + 2.0 * BRAKE * look))
	return limit

## Ritmo voluto in base al distacco: più veloce se Apollo gli sta addosso, più lento se resta indietro.
## Fermo oltre lead + WAIT_GAP; riparte solo sotto lead + RESUME_GAP, così non avanza a scatti.
func pace_factor(gap: float) -> float:
	if gap > lead + (RESUME_GAP if waiting else WAIT_GAP):
		return 0.0
	return clampf(1.0 + (lead - gap) / 25.0, 0.25, 1.3)

## player_distance / player_lateral: posizione di Apollo sullo stesso asse di `distance` e `lane`.
func step(delta: float, player_distance: float, player_lateral: float = 0.0) -> void:
	time += delta
	effects.update(delta)
	if arrived:
		speed = move_toward(speed, 0.0, BRAKE * delta)
		lane = move_toward(lane, PARK_LANE, 1.5 * delta)
		return
	var gap := distance - player_distance      # >0: Gino è davanti
	var diff := lane - player_lateral
	# Apollo lo ha superato: un turbo ogni tanto per tornare davanti a fare strada.
	catch_up_cooldown = maxf(catch_up_cooldown - delta, 0.0)
	if gap < -4.0 and catch_up_cooldown == 0.0 and not effects.is_boosting():
		effects.boost(1.2)
		catch_up_cooldown = CATCH_UP_BOOST_EVERY
	# Corsia: libera quella di Apollo quando gli è accanto o davanti da vicino.
	var target_lane := START_LANE
	yielding = gap > -6.0 and gap < 7.0 and absf(diff) < 2.6
	if yielding:
		var preferred := 1.0 if diff >= 0.0 else -1.0
		target_lane = clampf(player_lateral + preferred * 2.7, -LANE_LIMIT, LANE_LIMIT)
		var other := clampf(player_lateral - preferred * 2.7, -LANE_LIMIT, LANE_LIMIT)
		if absf(other - player_lateral) > absf(target_lane - player_lateral) + 0.3:
			target_lane = other
	lane = move_toward(lane, target_lane, 2.2 * delta)
	var factor := pace_factor(gap)
	waiting = factor == 0.0
	var target := player_max_speed * pace * factor * (1.0 + 0.02 * sin(time * 0.9))
	target *= effects.speed_multiplier()
	target = minf(target, corner_limit())
	var rate := BOOST_ACCEL if effects.is_boosting() else ACCEL
	if speed < target:
		speed = minf(speed + rate * delta, target)
	else:
		speed = maxf(speed - BRAKE * delta, target)
	distance += speed * delta
	if track and not track.closed and distance >= track.length:
		distance = track.length
		arrived = true
