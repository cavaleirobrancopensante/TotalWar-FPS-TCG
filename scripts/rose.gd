class_name Rose
extends Control
## The compass on the sea screen: a red arrow for the wind, a small ship for the heading.

func _ready() -> void:
	custom_minimum_size = Vector2(120, 120)
	Campaign.changed.connect(queue_redraw)
	tooltip_text = "The red arrow shows where the wind is blowing. Sail with it, or across it, and you go faster."

func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - 4
	draw_circle(c, r, Color(Kit.PAPER, 0.96), true, -1, true)
	draw_arc(c, r, 0, TAU, 64, Kit.INK, 1.6, true)
	draw_arc(c, r - 5, 0, TAU, 64, Color(Kit.INK, 0.5), 1.0, true)
	for i in 16:
		var d := Vector2.from_angle(i * TAU / 16)
		draw_line(c + d * (r - 5), c + d * (r - (14 if i % 4 == 0 else 10)), Color(Kit.INK, 0.6), 1.0, true)
	draw_string(Kit.caps, c + Vector2(-7, -r + 28), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Kit.INK)
	if not Campaign.running: return
	var w := Campaign.wind(Campaign.pos)
	var d := w.normalized()
	var n := d.orthogonal()
	var l := clampf(w.length() * 1.5, 12, r - 16)
	draw_line(c - d * l, c + d * (l - 6), Kit.WAX, 3.0, true)
	draw_colored_polygon(PackedVector2Array([c + d * (l + 4), c + d * (l - 9) + n * 6, c + d * (l - 9) - n * 6]), Kit.WAX)
	draw_set_transform(c, Campaign.heading)
	draw_colored_polygon(PackedVector2Array([Vector2(13, 0), Vector2(5, 5), Vector2(-9, 4), Vector2(-9, -4), Vector2(5, -5)]), Kit.SEA)
	draw_set_transform(Vector2.ZERO)
