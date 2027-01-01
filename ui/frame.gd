class_name Frame
extends PanelContainer
## A paper panel with the double rule and corner turns of an engraved chart title.

var fancy := true

func _init(pad := Vector2(34, 26)) -> void:
	add_theme_stylebox_override("panel", Kit.box(Color(Kit.PAPER, 0.975), Kit.INK, 2, pad, 0))

func _draw() -> void:
	if not fancy: return
	var r := Rect2(Vector2(8, 8), size - Vector2(16, 16))
	var c := Color(Kit.INK, 0.7)
	var k := 16.0
	var p := PackedVector2Array()
	for corner in 4:
		var o := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)][corner] as Vector2
		var dx := [1.0, -1.0, -1.0, 1.0][corner] as float
		var dy := [1.0, 1.0, -1.0, -1.0][corner] as float
		var a := o + Vector2(0, k * dy)
		var b := o + Vector2(k * dx, k * dy)
		var d := o + Vector2(k * dx, 0)
		if corner % 2 == 0: p.append_array([a, b, d])
		else: p.append_array([d, b, a])
		draw_circle(o + Vector2(5 * dx, 5 * dy), 2.5, Kit.WAX, true, -1.0, true)
	p.append(p[0])
	draw_polyline(p, c, 1.0, true)
