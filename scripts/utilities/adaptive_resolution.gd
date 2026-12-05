extends Node
## Risoluzione adattiva: se gli FPS calano stabilmente abbassa la risoluzione del 3D di un livello (Quality.adaptive_level),
## e la rialza con prudenza quando c'è margine. Su un telefono è l'equivalente pratico di un upscaler temporale:
## OpenGL non ha FSR, ma tenere i 60 FPS riducendo i pixel disegnati funziona con il solo filtro bilineare.
##
## Il segnale sono gli FPS misurati sul tempo reale, non il tempo GPU, perché con il limite a 60 FPS il tempo di frame
## resta 16,7 ms anche se la GPU ha molto margine: per questo la risalita è un tentativo, con attesa crescente
## se fallisce, e non una lettura del margine.
const Quality = preload("res://scripts/utilities/quality.gd")
signal level_changed

## Soglie in FPS: sotto LOW_FPS il frame è troppo lento; da HIGH_FPS in su è regolare (a 60 FPS la misura oscilla un po').
const LOW_FPS := 54.0
const HIGH_FPS := 58.5
const WINDOW_SECONDS := 1.0
## Finestre lente consecutive prima di abbassare: i cali di un solo secondo (caricamenti, compilazione shader) si ignorano.
const LOW_WINDOWS := 2
## Finestre ignorate dopo un cambio di livello: il cambio stesso ricrea i buffer e fa un piccolo scatto.
const SETTLE_WINDOWS := 1
## Secondi di FPS regolari prima di provare a risalire; raddoppiano a ogni tentativo fallito, fino al massimo.
const PROBE_FIRST := 8.0
const PROBE_MAX := 120.0
## Un tentativo di risalita fallisce se si ricade entro questi secondi; riesce se regge per PROBE_SUCCESS secondi.
const PROBE_FAIL_WITHIN := 6.0
const PROBE_SUCCESS := 20.0
## Se due abbassamenti di fila non fanno guadagnare almeno MIN_GAIN_FPS il collo di bottiglia non sono i pixel (per
## esempio le chiamate di disegno sulla CPU): si annullano e per BLOCK_FIRST secondi non si riprova (il doppio a ogni
## volta, fino a BLOCK_MAX), per non lasciare il gioco sfocato senza alcun vantaggio.
const MIN_GAIN_FPS := 2.0
const BLOCK_FIRST := 60.0
const BLOCK_MAX := 300.0
## Un fotogramma più lungo di questo (caricamento, ripresa dalla pausa) rende inutilizzabile l'intera finestra.
const HITCH_USEC := 300000

var active := false
var level := 0
var low_streak := 0
var settle := 0
var calm_seconds := 0.0
var probe_wait := PROBE_FIRST
var clock := 0.0
var raised_at := -1.0
var checking_gain := false
var fps_before_drop := 0.0
var no_gain_steps := 0
var blocked_until := 0.0
var block_seconds := BLOCK_FIRST
var frames := 0
var window_start_usec := 0
var last_frame_usec := 0
var worst_usec := 0
## Scala scelta dall'utente: da qui si calcola quanti livelli di riduzione esistono.
var base_scale := 1.0

func _ready() -> void:
	Quality.adaptive_level = 0
	set_process(false)

## Chiamata a ogni applicazione delle impostazioni: non fa nulla se lo stato non cambia.
func set_enabled(enabled: bool, base: float = 1.0) -> void:
	base_scale = base
	if enabled and level > Quality.max_adaptive_level(base):
		# La risoluzione scelta è scesa: i livelli di troppo non esistono più.
		level = Quality.max_adaptive_level(base)
		Quality.adaptive_level = level
		level_changed.emit()
	if enabled == active:
		return
	active = enabled
	set_process(enabled)
	reset_measurement()
	if not enabled:
		low_streak = 0
		calm_seconds = 0.0
		raised_at = -1.0
		probe_wait = PROBE_FIRST
		checking_gain = false
		no_gain_steps = 0
		blocked_until = 0.0
		block_seconds = BLOCK_FIRST
		if level != 0:
			level = 0
			Quality.adaptive_level = 0
			level_changed.emit()

func reset_measurement() -> void:
	frames = 0
	worst_usec = 0
	window_start_usec = Time.get_ticks_usec()
	last_frame_usec = window_start_usec
	settle = SETTLE_WINDOWS

func _process(_delta: float) -> void:
	# Tempo reale: non dipende da Engine.time_scale. In pausa il nodo non gira; alla ripresa il primo fotogramma
	# è lunghissimo e scarta la finestra.
	var now := Time.get_ticks_usec()
	worst_usec = maxi(worst_usec, now - last_frame_usec)
	last_frame_usec = now
	frames += 1
	var elapsed := (now - window_start_usec) / 1000000.0
	if elapsed < WINDOW_SECONDS:
		return
	evaluate(frames / elapsed, worst_usec >= HITCH_USEC)
	frames = 0
	worst_usec = 0
	window_start_usec = now

## Una finestra di misura: FPS medi e se c'è stato un fotogramma anomalo. Separata da _process per poterla provare.
func evaluate(fps: float, hitch: bool) -> void:
	clock += WINDOW_SECONDS
	if hitch:
		low_streak = 0
		calm_seconds = 0.0
		return
	if settle > 0:
		settle -= 1
		return
	if checking_gain:
		checking_gain = false
		no_gain_steps = no_gain_steps + 1 if fps < fps_before_drop + MIN_GAIN_FPS else 0
		if no_gain_steps >= 2 and fps < LOW_FPS:
			blocked_until = clock + block_seconds
			block_seconds = minf(block_seconds * 2.0, BLOCK_MAX)
			no_gain_steps = 0
			change_level(maxi(level - 2, 0))
			return
	if fps < LOW_FPS:
		calm_seconds = 0.0
		low_streak += 1
		if low_streak >= LOW_WINDOWS and level < Quality.max_adaptive_level(base_scale) and clock >= blocked_until:
			if raised_at >= 0.0 and clock - raised_at <= PROBE_FAIL_WITHIN:
				probe_wait = minf(probe_wait * 2.0, PROBE_MAX)
			raised_at = -1.0
			fps_before_drop = fps
			change_level(level + 1)
			checking_gain = true
	elif fps >= HIGH_FPS:
		low_streak = 0
		no_gain_steps = 0
		calm_seconds += WINDOW_SECONDS
		if raised_at >= 0.0 and clock - raised_at >= PROBE_SUCCESS:
			probe_wait = PROBE_FIRST
			raised_at = -1.0
		if level > 0 and calm_seconds >= probe_wait:
			raised_at = clock
			change_level(level - 1)
	else:
		# Zona intermedia: non basta per abbassare né per risalire.
		low_streak = 0
		calm_seconds = 0.0

func change_level(new_level: int) -> void:
	level = clampi(new_level, 0, Quality.ADAPTIVE_MAX_LEVEL)
	low_streak = 0
	calm_seconds = 0.0
	settle = SETTLE_WINDOWS
	Quality.adaptive_level = level
	level_changed.emit()
