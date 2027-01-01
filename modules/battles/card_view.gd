class_name CardView
extends Control
## One card in the hand: paper, a picture of where it comes from, its name, its price and what it does.

signal chosen
const SIZE := Vector2(168, 226)
var card: Array
var ship: BattleShip
var hover := false
var why := ""
var key := 0

func _init(c: Array, s: BattleShip, k: int) -> void:
	card = c; ship = s; key = k
	custom_minimum_size = SIZE
	size = SIZE
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	mouse_entered.connect(func(): hover = true; queue_redraw())
	mouse_exited.connect(func(): hover = false; queue_redraw())

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		chosen.emit()

func _process(_dt: float) -> void:
	var w := ship.can_play(card)
	if w != why:
		why = w
		queue_redraw()

func _draw() -> void:
	var d: Dictionary = Cards.ALL[card[0]]
	var ok := why == ""
	var up := Vector2(0, -16 if hover else 0)
	draw_set_transform(up)
	draw_rect(Rect2(Vector2(4, 6), SIZE), Color(0.05, 0.04, 0.03, 0.35))
	draw_rect(Rect2(Vector2.ZERO, SIZE), Kit.PAPER if ok else Color("d8ccb0"))
	draw_rect(Rect2(Vector2.ZERO, SIZE), Kit.WAX if hover and ok else Kit.INK, false, 3.0 if hover and ok else 1.5)
	draw_rect(Rect2(6, 6, SIZE.x - 12, SIZE.y - 12), Color(Kit.INK, 0.35), false, 1.0)
	# the picture
	var box := Rect2(14, 44, SIZE.x - 28, 72)
	draw_rect(box, Color("c9dad2") if card[2] < 0 else Color("cdbb92"))
	var mid := box.get_center()
	if card[2] >= 0:
		var t: String = ship.plan.items[card[2]].t
		var p: Dictionary = ShipPlan.PARTS[t]
		var k := minf(62.0 / p.h, 62.0 / p.w)
		k = minf(k, 34.0)
		ShipArt.at(mid - Vector2(p.w, p.h) * k * 0.5, k)
		ShipArt.part(self, t, Rect2(0, 0, p.w, p.h), true)
	else:        # an officer: hat and shoulders
		draw_colored_polygon(PackedVector2Array([Vector2(mid.x - 34, box.end.y), Vector2(mid.x - 29, mid.y + 21), Vector2(mid.x - 10, mid.y + 12), Vector2(mid.x + 10, mid.y + 12), Vector2(mid.x + 29, mid.y + 21), Vector2(mid.x + 34, box.end.y)]), Kit.SEA)
		draw_circle(mid + Vector2(0, -1), 15, Color("d9b08c"), true, -1, true)
		draw_colored_polygon(PackedVector2Array([mid + Vector2(-31, -9), mid + Vector2(0, -33), mid + Vector2(31, -9), mid + Vector2(0, -16)]), Kit.INK)
		draw_line(mid + Vector2(0, 14), mid + Vector2(0, 36), Color("d8b26a"), 2)
	draw_rect(box, Kit.INK, false, 1.2)
	# the words
	var ink := Kit.INK if ok else Kit.FADED
	var n: String = d.name
	var sz := 21
	while Kit.caps.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > SIZE.x - 54: sz -= 1
	draw_string(Kit.caps, Vector2(12, 31), n, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, ink)
	draw_circle(Vector2(SIZE.x - 22, 24), 14, Kit.SEA if ok else Kit.FADED, true, -1, true)
	var c := str(d.cost)
	draw_string(Kit.bold, Vector2(SIZE.x - 22 - Kit.bold.get_string_size(c, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x / 2, 31), c, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Kit.PAPER)
	draw_multiline_string(Kit.sans, Vector2(12, 136), d.text, HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 22, 16, 4, ink)
	draw_string(Kit.ital, Vector2(12, SIZE.y - 11), card[1], HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 50, 15, Kit.FADED)
	draw_string(Kit.bold, Vector2(SIZE.x - 22, SIZE.y - 11), str(key), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Kit.FADED)
	if hover and not ok:
		var w := Kit.bold.get_string_size(why, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		draw_rect(Rect2(SIZE.x / 2 - w / 2 - 8, -34, w + 16, 27), Kit.INK)
		draw_string(Kit.bold, Vector2(SIZE.x / 2 - w / 2, -14), why, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Kit.PAPER)
