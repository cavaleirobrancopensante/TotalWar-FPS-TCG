class_name Kit
## The look of the interface: ink on paper, sea-green for what you can press, sealing-wax red for what matters.

const PAPER := Color("f0e7d0")
const PAPER2 := Color("e3d6b8")
const INK := Color("2b2118")
const FADED := Color("6d5a44")
const SEA := Color("2c4a50")
const SEA2 := Color("3b626a")
const WAX := Color("8f2f24")
const LINE := Color(0.17, 0.13, 0.09, 0.45)
static var sans: Font = preload("res://fonts/alegreya_sans_400.woff2")
static var bold: Font = preload("res://fonts/alegreya_sans_700.woff2")
static var ital: Font = preload("res://fonts/fell_italic.woff2")
static var caps: Font = preload("res://fonts/fell_sc.woff2")

static func box(bg: Color, border := LINE, w := 1, pad := Vector2(14, 10), r := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(w)
	s.set_corner_radius_all(r)
	s.content_margin_left = pad.x; s.content_margin_right = pad.x
	s.content_margin_top = pad.y; s.content_margin_bottom = pad.y
	return s

static func theme() -> Theme:
	# letters such as ń and ō are in separate files of the same family; the old types borrow them too
	(sans as FontFile).fallbacks = [preload("res://fonts/alegreya_sans_ext_400.woff2"), preload("res://fonts/alegreya_sans_viet_400.woff2")]
	(bold as FontFile).fallbacks = [preload("res://fonts/alegreya_sans_ext_700.woff2"), preload("res://fonts/alegreya_sans_viet_700.woff2")]
	for f: FontFile in [ital, caps]: f.fallbacks = [sans, preload("res://fonts/alegreya_sans_ext_400.woff2"), preload("res://fonts/alegreya_sans_viet_400.woff2")]
	var t := Theme.new()
	t.default_font = sans
	t.default_font_size = 20
	t.set_color("font_color", "Label", INK)
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_font("bold_font", "RichTextLabel", bold)
	var focus := box(Color(0, 0, 0, 0), WAX, 2, Vector2(14, 8), 3)
	focus.expand_margin_left = 3; focus.expand_margin_right = 3; focus.expand_margin_top = 3; focus.expand_margin_bottom = 3
	for c in ["Button", "OptionButton", "CheckBox"]:
		t.set_color("font_color", c, INK)
		t.set_color("font_hover_color", c, INK)
		t.set_color("font_pressed_color", c, PAPER)
		t.set_color("font_hover_pressed_color", c, PAPER)
		t.set_color("font_focus_color", c, INK)
		t.set_color("font_disabled_color", c, Color(FADED, 0.6))
		t.set_stylebox("normal", c, box(Color(PAPER2, 0.96), LINE, 1, Vector2(14, 7), 3))
		t.set_stylebox("hover", c, box(Color("d3c39c"), INK, 1, Vector2(14, 7), 3))
		t.set_stylebox("pressed", c, box(SEA, INK, 1, Vector2(14, 7), 3))
		t.set_stylebox("hover_pressed", c, box(SEA2, INK, 1, Vector2(14, 7), 3))
		t.set_stylebox("disabled", c, box(Color(PAPER2, 0.6), Color(LINE, 0.2), 1, Vector2(14, 7), 3))
		t.set_stylebox("focus", c, focus)
	t.set_type_variation("Primary", "Button")
	t.set_color("font_color", "Primary", PAPER); t.set_color("font_hover_color", "Primary", PAPER); t.set_color("font_focus_color", "Primary", PAPER)
	t.set_color("font_disabled_color", "Primary", Color(PAPER, 0.5))
	t.set_stylebox("normal", "Primary", box(SEA, INK, 1, Vector2(18, 8), 3))
	t.set_stylebox("hover", "Primary", box(SEA2, INK, 1, Vector2(18, 8), 3))
	t.set_stylebox("pressed", "Primary", box(INK, INK, 1, Vector2(18, 8), 3))
	t.set_stylebox("disabled", "Primary", box(Color(SEA, 0.4), LINE, 1, Vector2(18, 8), 3))
	t.set_type_variation("MenuItem", "Button")
	t.set_font("font", "MenuItem", caps)
	t.set_font_size("font_size", "MenuItem", 34)
	t.set_stylebox("normal", "MenuItem", box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, Vector2(18, 4)))
	t.set_stylebox("hover", "MenuItem", box(Color(SEA, 0.95), INK, 0, Vector2(18, 4)))
	t.set_stylebox("pressed", "MenuItem", box(INK, INK, 0, Vector2(18, 4)))
	t.set_stylebox("disabled", "MenuItem", box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, Vector2(18, 4)))
	t.set_color("font_hover_color", "MenuItem", PAPER)
	t.set_stylebox("panel", "PanelContainer", box(Color(PAPER, 0.96), LINE, 1, Vector2(18, 14), 3))
	t.set_stylebox("normal", "LineEdit", box(Color("f8f2e2"), LINE, 1, Vector2(12, 7), 3))
	t.set_stylebox("focus", "LineEdit", focus)
	t.set_color("font_color", "LineEdit", INK); t.set_color("caret_color", "LineEdit", WAX)
	t.set_color("selection_color", "LineEdit", Color(SEA, 0.35))
	t.set_stylebox("separator", "HSeparator", _rule())
	t.set_stylebox("panel", "TooltipPanel", box(INK, INK, 1, Vector2(12, 7), 3))
	t.set_color("font_color", "TooltipLabel", PAPER)
	t.set_font_size("font_size", "TooltipLabel", 18)
	var grab := box(Color(FADED, 0.55), Color(0, 0, 0, 0), 0, Vector2(4, 4), 4)
	for st in ["grabber", "grabber_highlight", "grabber_pressed"]: t.set_stylebox(st, "VScrollBar", grab)
	t.set_stylebox("scroll", "VScrollBar", box(Color(PAPER2, 0.5), Color(0, 0, 0, 0), 0, Vector2(4, 4), 4))
	for st in [["slider", Color(INK, 0.22)], ["grabber_area", SEA], ["grabber_area_highlight", SEA2]]:
		var sl := box(st[1], Color(0, 0, 0, 0), 0, Vector2(0, 3), 3)
		t.set_stylebox(st[0], "HSlider", sl)
	var knob := GradientTexture2D.new()
	knob.width = 20; knob.height = 20
	knob.fill = GradientTexture2D.FILL_RADIAL
	knob.fill_from = Vector2(0.5, 0.5); knob.fill_to = Vector2(1.0, 0.5)
	knob.gradient = Gradient.new()
	knob.gradient.offsets = PackedFloat32Array([0.0, 0.78, 0.92, 1.0])
	knob.gradient.colors = PackedColorArray([WAX, WAX, INK, Color(INK, 0.0)])
	for st in ["grabber", "grabber_highlight", "grabber_disabled"]: t.set_icon(st, "HSlider", knob)
	t.set_stylebox("panel", "PopupMenu", box(PAPER, INK, 1, Vector2(8, 8), 3))
	t.set_color("font_color", "PopupMenu", INK)
	return t

static func _rule() -> StyleBoxLine:
	var l := StyleBoxLine.new()
	l.color = LINE
	return l

static func label(text: String, size := 20, font: Font = null, colour := INK, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	if font: l.add_theme_font_override("font", font)
	l.add_theme_color_override("font_color", colour)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func button(text: String, go: Callable, primary := false, tip := "") -> Button:
	var b := Button.new()
	b.text = text
	if primary: b.theme_type_variation = "Primary"
	b.tooltip_text = tip
	b.pressed.connect(go)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b

static func col(gap := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	return v

static func row(gap := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	return h

static func put(parent: Node, kids: Array) -> Node:
	for k in kids: parent.add_child(k)
	return parent

static func grow(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c

static func clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()

static func fact(name_: String, value: String, colour := INK) -> Control:
	var r := row(12)
	put(r, [grow(label(name_, 19, null, FADED)), label(value, 20, bold, colour)])
	return r

static func thousands(v: float) -> String:
	var s := str(int(v))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(-3)
	return s + out
