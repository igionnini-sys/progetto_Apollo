extends Control
## Segnalino leggero, centrato sulla zona da lavare.
var stage := 0

func _draw() -> void:
	var colors := [Color("a4e9ef"), Color("ffd077"), Color("80cce9"), Color("ffe2a3")]
	var color: Color = colors[stage]
	var center := size * 0.5
	draw_circle(center, 30.0, Color(0.03, 0.15, 0.20, 0.28))
	draw_arc(center, 29.0, 0.0, TAU, 48, Color(color, 0.85), 3.0, true)
	draw_circle(center, 4.0, color)
	for angle in [0.0, PI * 0.5, PI, PI * 1.5]:
		var direction := Vector2(cos(angle), sin(angle))
		draw_line(center + direction * 35.0, center + direction * 41.0, Color(color, 0.8), 2.5, true)
