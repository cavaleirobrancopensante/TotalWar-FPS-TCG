class_name SettingsPanel
extends Frame

func _init(map: ChartMap) -> void:
	super()
	custom_minimum_size.x = 560
	var v := Kit.col(14)
	add_child(v)
	v.add_child(Kit.label("Settings", 34, Kit.caps))
	if not OS.has_feature("web"):
		_toggle(v, "Full screen", Settings.fullscreen, func(on): Settings.fullscreen = on, map)
	_toggle(v, "Engraved water lines along coasts", Settings.engraving, func(on): Settings.engraving = on, map)
	_toggle(v, "Stop the clock when a danger is sighted", Settings.stop_on_find, func(on): Settings.stop_on_find = on, map)
	_slider(v, "Music", Settings.music, func(x): Settings.music = x)
	_slider(v, "Sounds", Settings.effects, func(x): Settings.effects = x)
	var r := Kit.row(8)
	r.add_child(Kit.grow(Kit.label("Size of the interface")))
	var g := ButtonGroup.new()
	for s in [[0.85, "Small"], [1.0, "Normal"], [1.2, "Large"]]:
		var b := Kit.button(s[1], func(): pass)
		b.toggle_mode = true
		b.button_group = g
		b.button_pressed = is_equal_approx(Settings.scale, s[0])
		b.pressed.connect(func():
			Settings.scale = s[0]
			Settings.apply(get_tree(), map)
			Settings.write())
		r.add_child(b)
	v.add_child(r)

func _slider(v: Node, text: String, at: float, set_: Callable) -> void:
	var r := Kit.row(8)
	var s := HSlider.new()
	s.max_value = 1.0
	s.step = 0.05
	s.value = at
	s.custom_minimum_size = Vector2(240, 30)
	s.value_changed.connect(func(x): set_.call(x); Sound.apply(); Settings.write())
	Kit.put(r, [Kit.grow(Kit.label(text)), s])
	v.add_child(r)

func _toggle(v: Node, text: String, on: bool, set_: Callable, map: ChartMap) -> void:
	var r := Kit.row(8)
	var b := Kit.button("On" if on else "Off", func(): pass)
	b.toggle_mode = true
	b.button_pressed = on
	b.custom_minimum_size.x = 70
	b.toggled.connect(func(v2):
		b.text = "On" if v2 else "Off"
		set_.call(v2)
		Settings.apply(get_tree(), map)
		Settings.write())
	Kit.put(r, [Kit.grow(Kit.label(text)), b])
	v.add_child(r)
