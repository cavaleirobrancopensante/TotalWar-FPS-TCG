class_name ScaleBar
extends Control
## How far things really are, here, at this zoom.

var map: ChartMap

func _ready() -> void:
	custom_minimum_size = Vector2(230, 34)
	mouse_filter = MOUSE_FILTER_IGNORE
	map.view_changed.connect(queue_redraw)

func _draw() -> void:
	var k := map.km_per_px()
	var km := 1.0
	for v: float in [1, 2, 5, 10, 20, 50, 100, 200, 500, 1000, 2000, 5000]:
		if v / k <= 200.0: km = v
	var w := km / k
	var x := size.x - w - 4
	for i in 4:
		draw_rect(Rect2(x + w * i / 4, 24, w / 4, 6), Kit.INK if i % 2 == 0 else Kit.PAPER)
	draw_rect(Rect2(x, 24, w, 6), Kit.INK, false, 1.2)
	var s := "%d km" % int(km)
	var tw := Kit.bold.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	draw_string_outline(Kit.bold, Vector2(size.x - tw - 4, 17), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 5, Color(Kit.PAPER, 0.8))
	draw_string(Kit.bold, Vector2(size.x - tw - 4, 17), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Kit.INK)
