extends Control
## Decorazioni leggere e scalabili per il caricamento dello Speciale Natale.

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 0.0 or h <= 0.0:
		return
	# Neve sul bordo inferiore e piccoli fiocchi sul cielo notturno.
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, h * 0.91), Vector2(w * 0.2, h * 0.86),
		Vector2(w * 0.48, h * 0.94), Vector2(w * 0.76, h * 0.87),
		Vector2(w, h * 0.92), Vector2(w, h), Vector2(0, h)
	]), Color("dbeaf2"))
	for i in 48:
		var x := fposmod(float(i * 173 + 61), 997.0) / 997.0 * w
		var y := (fposmod(float(i * 251 + 89), 887.0) / 887.0 * 0.79 + 0.03) * h
		var radius := 1.5 + float(i % 3)
		draw_circle(Vector2(x, y), radius, Color(0.83, 0.92, 1.0, 0.72))
	for point in [Vector2(0.08, 0.27), Vector2(0.19, 0.62), Vector2(0.84, 0.24), Vector2(0.91, 0.64)]:
		var center := Vector2(point.x * w, point.y * h)
		for i in 3:
			var direction := Vector2.RIGHT.rotated(PI * float(i) / 3.0) * 13.0
			draw_line(center - direction, center + direction, Color(0.83, 0.93, 1.0, 0.78), 2.0, true)
	# Filo di luci colorate sul bordo superiore.
	var wire := PackedVector2Array()
	for i in 25:
		var x := w * float(i) / 24.0
		wire.append(Vector2(x, 12.0 + 18.0 * absf(sin(float(i) * PI / 8.0))))
	draw_polyline(wire, Color("476650"), 2.0, true)
	var colors := [Color("f6cf72"), Color("ed766b"), Color("a9dfbf")]
	for i in range(1, 24):
		var point := wire[i] + Vector2(0, 5)
		draw_circle(point, 7.0, Color(colors[i % 3], 0.16))
		draw_circle(point, 3.5, colors[i % 3])
