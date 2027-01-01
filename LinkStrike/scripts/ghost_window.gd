class_name GhostWindow
extends Control
## Desktop-style window over the menu: friends' Ghost Cards, and fighting them.

signal fight(card: Dictionary)

var _win: Panel
var _body: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.1, 0.75)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var st := UIKit.stage(self)
	_win = Panel.new()
	_win.position = Vector2(260, 16)
	_win.size = Vector2(760, 688)
	_win.pivot_offset = _win.size * 0.5
	_win.add_theme_stylebox_override("panel", _style(Color("#e9ebf0"), 16))
	st.add_child(_win)
	var close := _button("", Rect2(14, 12, 24, 24), Color("#ff5f57"), close_window)
	close.tooltip_text = "Close"
	for i in 2:
		var dot := Panel.new()
		dot.position = Vector2(46 + i * 32, 12)
		dot.size = Vector2(24, 24)
		dot.add_theme_stylebox_override("panel", _style([Color("#febc2e"), Color("#28c840")][i], 12))
		_win.add_child(dot)
	_body = Control.new()
	_win.add_child(_body)
	show_friends()
	_win.scale = Vector2(0.6, 0.6)
	create_tween().tween_property(_win, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A tap outside the window goes back to the menu.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and modulate.a == 1.0 and not _win.get_global_rect().has_point(event.position):
		get_viewport().set_input_as_handled()
		close_window()


func close_window() -> void:
	var t := create_tween()
	t.tween_property(_win, "scale", Vector2(0.6, 0.6), 0.15)
	t.parallel().tween_property(self, "modulate:a", 0.0, 0.15)
	t.tween_callback(queue_free)


func _style(col: Color, radius: int) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = col
	b.set_corner_radius_all(radius)
	return b


func _button(text: String, rect: Rect2, col: Color, cb: Callable, parent: Node = null) -> Button:
	var b := Button.new()
	b.text = text
	b.position = rect.position
	b.size = rect.size
	for n in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(n, _style(col.darkened(0.15) if n == "pressed" else col, int(minf(rect.size.y * 0.5, 12.0))))
	b.add_theme_font_override("font", GhostCard.BLACK)
	b.add_theme_font_size_override("font_size", 19)
	b.pressed.connect(cb)
	(parent if parent else _win).add_child(b)
	return b


func _label(text: String, rect: Rect2, px := 20) -> Label:
	var l := Label.new()
	l.text = text
	l.position = rect.position
	l.size = rect.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", GhostCard.BOLD)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", GhostCard.NAVY)
	_body.add_child(l)
	return l


func _clear(title: String) -> void:
	for n in _body.get_children():
		n.queue_free()
	_label(title, Rect2(150, 10, 460, 30))


func _show_card(data: Dictionary) -> void:
	_clear("Ghost Card")
	var card := GhostCard.new()
	card.position = Vector2(205, 100)
	card.setup(data)
	_body.add_child(card)
	_button("Back", Rect2(24, 100, 150, 52), Color("#1d5fe0"), show_friends, _body)
	var tap := _label("Tap to flip", Rect2(205, 52, 350, 36), 24)
	tap.pivot_offset = tap.size * 0.5
	var pulse := tap.create_tween().set_loops()
	pulse.tween_property(tap, "scale", Vector2(1.18, 1.18), 0.4)
	pulse.tween_property(tap, "scale", Vector2(0.92, 0.92), 0.4)
	card.pressed.connect(card.flip)
	var friend := str(data["name"])
	var record := Progress.rival_line(friend)
	if record != "":
		_label(record, Rect2(24, 180, 165, 110), 16)
	var beaten := bool(Progress.rival(friend).get("ghost_beaten", false))
	_label("Ghost beaten!" if beaten else "Challenge: beat this Ghost  +%d XP" % Progress.GHOST_XP, Rect2(24, 310, 165, 110), 16)
	_button("Fight Ghost", Rect2(576, 560, 164, 84), Color("#d81f26"), func(): fight.emit(data), _body)


func show_friends() -> void:
	var all := Ghost.friends()
	_clear("Friends, %d collected" % all.size())
	_button("Back", Rect2(24, 52, 130, 44), Color("#1d5fe0"), close_window, _body)
	if all.is_empty():
		_label("Play on a hotspot to collect Ghosts.\nFriends need an unlocked card.", Rect2(130, 300, 500, 100), 24)
		return
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(40, 110)
	scroll.size = Vector2(690, 560)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 30)
	grid.add_theme_constant_override("v_separation", 30)
	scroll.add_child(grid)
	for name in all:
		var data := Ghost.clean(all[name])
		if data.is_empty():
			continue
		var card := GhostCard.new()
		card.setup(data, true)
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		card.pressed.connect(func(): _show_card(data))
		grid.add_child(card)
