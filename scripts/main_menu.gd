class_name MainMenu
extends Control

var main: Control
var _side: Control               # settings, campaigns or credits, beside the title

func _ready() -> void:
	var holder := MarginContainer.new()
	holder.set_anchors_preset(PRESET_FULL_RECT)
	holder.mouse_filter = MOUSE_FILTER_IGNORE
	for m in ["left", "right", "top", "bottom"]: holder.add_theme_constant_override("margin_" + m, 64)
	add_child(holder)
	var row := Kit.row(28)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	holder.add_child(row)
	var f := Frame.new(Vector2(40, 38))
	f.custom_minimum_size.x = 440
	f.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(f)
	var v := Kit.col(2)
	f.add_child(v)
	var t := Kit.label(Campaign.TITLE, 64, Kit.caps)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var s := Kit.label("A century after the empire fell, the world is waiting to be found again", 23, Kit.ital, Kit.FADED, true)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var gap := Control.new()
	gap.custom_minimum_size.y = 16
	Kit.put(v, [t, s, gap])
	var saves := Campaign.saves()
	if not saves.is_empty():
		var c: Dictionary = saves[0]
		_item(v, "Continue", func(): main.resume(c), "%s, %s" % [c.captain, c.date])
	_item(v, "New campaign", main.show_new_game)
	if saves.size() > 0: _item(v, "Load", _campaigns)
	_item(v, "Sea battle", func():
		var q := QuickBattle.new()
		q.main = main
		_open(q))
	_item(v, "Settings", func(): _open(SettingsPanel.new(main.map)))
	_item(v, "Credits", _credits)
	if not OS.has_feature("web"): _item(v, "Quit", func(): get_tree().quit())
	var made := Kit.label("Made by Salgarellius Catholic Games with the help of AI", 16, null, Kit.FADED, true)
	made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var gap2 := Control.new()
	gap2.custom_minimum_size.y = 10
	var ver := Kit.label("Version %s" % ProjectSettings.get_setting("application/config/version"), 16, null, Kit.FADED)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Kit.put(v, [gap2, made, ver])

func _item(v: Node, text: String, go: Callable, tip := "") -> void:
	var b := Kit.button(text, go, false, tip)
	b.theme_type_variation = "MenuItem"
	v.add_child(b)
	if v.get_child_count() == 4: b.grab_focus.call_deferred()

func _open(c: Control) -> void:
	if _side: _side.queue_free()
	_side = c
	c.size_flags_vertical = SIZE_SHRINK_CENTER
	get_child(0).get_child(0).add_child(c)

func _campaigns() -> void:
	var f := Frame.new()
	f.custom_minimum_size.x = 620
	var v := Kit.col(10)
	f.add_child(v)
	v.add_child(Kit.label("Your campaigns", 34, Kit.caps))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size.y = 430
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var list := Kit.col(10)
	Kit.grow(list)
	sc.add_child(list)
	for d in Campaign.saves():
		var r := Kit.row(10)
		var c := Kit.col(0)
		Kit.grow(c)
		Kit.put(c, [Kit.label(d.captain + (", Ironman" if d.ironman else ""), 22, Kit.bold),
			Kit.label("%s of %s, %s" % [d.ship, Homelands.LIST[int(d.homeland)].name, d.date], 18, null, Kit.FADED)])
		var del := Kit.button("Delete", func(): pass)
		del.pressed.connect(func():
			if del.text == "Delete": del.text = "Really delete?"
			else:
				Campaign.delete_save(d.id)
				r.queue_free())
		Kit.put(r, [c, del, Kit.button("Sail", func(): main.resume(d), true)])
		list.add_child(r)
	_open(f)

func _credits() -> void:
	var f := Frame.new()
	f.custom_minimum_size.x = 620
	var v := Kit.col(10)
	f.add_child(v)
	Kit.put(v, [Kit.label("Credits", 34, Kit.caps),
		Kit.label("Design: Salgarellius. Code and drawing: Salgarellius Catholic Games with the help of AI.", 19, null, Kit.INK, true),
		Kit.label("Coastlines and lakes: GSHHG by Paul Wessel and Walter H. F. Smith, used under the GNU Lesser General Public License, version 3. Simplified and cut into tiles for this game.", 19, null, Kit.INK, true),
		Kit.label("Relief, rivers, places and names: made with Natural Earth, public domain.", 19, null, Kit.INK, true),
		Kit.label("Music and sounds: from Triumviwar and the sound library of Salgarellius. Music made with ElevenLabs and by the game's own composer; effects from Pixabay.", 19, null, Kit.INK, true),
		Kit.label("Type: IM Fell by Igino Marini and Alegreya Sans by Huerta Tipográfica, SIL Open Font License.", 19, null, Kit.INK, true),
		Kit.label("Made with Godot Engine.", 19, null, Kit.INK, true)])
	_open(f)
