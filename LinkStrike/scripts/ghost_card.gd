class_name GhostCard
extends Button
## Design D (full card, tap to flip) and E (small friends card). Drawn in code.

const NAVY := Color("#14213d")
const GOLD := Color("#f2b92e")
const BOLD := preload("res://fonts/Lato-Bold.ttf")
const BLACK := preload("res://fonts/Lato-Black.ttf")
const NOTES := ["how many shots hit.", "kills per minute.", "kills compared with deaths.",
	"kills in a row before dying.", "kills made while on low health.", "how well you turn power-ups into kills."]

var card := {}
var mini_card := false
var back := false
var _rig: SoldierRig
var _lift := 0.0
var _drawn_lift := -1.0
var _flip: Tween


func setup(data: Dictionary, small := false) -> void:
	card = data
	mini_card = small
	custom_minimum_size = Vector2(200, 290) if small else Vector2(350, 550)
	size = custom_minimum_size
	pivot_offset = size * 0.5
	for n in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(n, StyleBoxEmpty.new())


func _ready() -> void:
	if card.is_empty():
		return
	var holder := Node2D.new()
	var k := 1.5 if mini_card else 2.5
	holder.scale = Vector2(k, k)
	holder.position = Vector2(88, 140) if mini_card else Vector2(146, 290)
	add_child(holder)
	_rig = SoldierRig.new()
	holder.add_child(_rig)
	var o: Array = card["outfit"]
	_rig.set_colors(OutfitDB.SKINS[o[0]][1], OutfitDB.SHIRTS[o[5]][1], OutfitDB.PANTS[o[6]][1], OutfitDB.HAIR_COLORS[o[1]][1])
	_rig.set_hair_style(str(OutfitDB.HAIR_STYLES[o[2]][1]))
	_rig.set_eye_style(str(OutfitDB.EYES[o[3]][1]))
	_rig.set_facial_hair(str(OutfitDB.FACIAL_HAIR[o[4]][1]))
	var w := WeaponDB.get_weapon(card["weapon"])
	_rig.set_gun(w.gun_length, w.gun_thickness, w.gun_color, w.id)
	_rig.set_aim(Vector2(1.0, 0.15).normalized(), 1)
	_rig.update_pose(0.016, Vector2.ZERO, true, false)


func flip() -> void:
	if _flip and _flip.is_running():
		return
	_flip = create_tween()
	_flip.tween_property(self, "scale", Vector2(0.02, 1.07), 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_flip.tween_callback(func():
		back = not back
		queue_redraw()
		if _rig:
			_rig.get_parent().visible = not back)
	_flip.tween_property(self, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_lift = move_toward(_lift, 1.0 if button_pressed or is_hovered() else 0.0, delta * 6.0)
	if _lift != _drawn_lift:		 # only redraw when something changes
		_drawn_lift = _lift
		queue_redraw()


func _shape(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, r.position + Vector2(r.size.x * 0.8, 0),
		r.position + Vector2(r.size.x, r.size.y * 0.11), r.end, r.position + Vector2(0, r.size.y)])


func _box(r: Rect2, col: Color, radius: float) -> void:
	var b := StyleBoxFlat.new()
	b.bg_color = col
	b.set_corner_radius_all(int(radius))
	draw_style_box(b, r)


func _text(t: String, x: float, y: float, px: int, col := NAVY, font: Font = BOLD, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font, Vector2(x, y), t, align, width, px, col)


func _draw() -> void:
	var up := Vector2(0, -8.0 * _lift)
	var r := Rect2(up, size)
	for i in 4:      # soft drop shadow, deeper while lifted
		var g := 3.0 + i * (3.0 + 2.0 * _lift)
		draw_colored_polygon(_shape(Rect2(Vector2(-g * 0.5, g), size + Vector2(g, 0))), Color(0.03, 0.08, 0.2, 0.07))
	draw_colored_polygon(_shape(r), NAVY if back else Color.WHITE)
	var edge := _shape(r)
	edge.append(edge[0])
	draw_polyline(edge, GOLD if back else Color("#aab1c0"), 3.0 if back else 1.5, true)
	draw_set_transform(up)
	if _rig:
		_rig.get_parent().position.y = (140.0 if mini_card else 290.0) + up.y
	if back:
		_draw_back()
	else:
		_draw_front()


func _draw_front() -> void:
	var w := size.x
	var h := size.y
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.8, 0), Vector2(w, h * 0.11), Vector2(w * 0.8, h * 0.11)]), GOLD)
	var nm := str(card.get("name", SaveData.player_name)).to_upper()
	var panel := Rect2(8, 40, 150, 242) if mini_card else Rect2(14, 82, 278, 454)
	_box(panel, NAVY, 16 if mini_card else 26)
	if not mini_card and not card.is_empty():
		_text("Level %d, %s" % [card.get("level", 1), WeaponDB.get_weapon(card.get("weapon", "vosk")).display_name], 20, 48, 17)
	draw_set_transform(Vector2(w - (36 if mini_card else 50), h * 0.15 - 8.0 * _lift), PI * 0.5)
	_text(nm, 0, 0, 26 if mini_card else 42, NAVY, BLACK)
	draw_set_transform(Vector2(0, -8.0 * _lift))
	if card.is_empty():
		var done := Ghost.history().size()
		_text("LOCKED", panel.position.x, 250, 46, GOLD, BLACK, panel.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		_text("%d/%d matches" % [done, Ghost.UNLOCK], panel.position.x, 300, 30, Color.WHITE, BOLD, panel.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		_box(Rect2(50, 330, 206, 14), Color(1, 1, 1, 0.15), 7)
		if done > 0:
			_box(Rect2(50, 330, 206.0 * done / Ghost.UNLOCK, 14), GOLD, 7)
		_text("Play to train your Ghost", panel.position.x, 385, 20, Color.WHITE, BOLD, panel.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var x := panel.position.x + (8 if mini_card else 18)
	_text(str(card["overall"]), x, panel.position.y + (42 if mini_card else 66), 40 if mini_card else 64, GOLD, BLACK)
	var px := 13 if mini_card else 20
	var row := 19.0 if mini_card else 32.0
	var col_w := (panel.size.x - (16 if mini_card else 36)) * 0.5
	var top := panel.end.y - row * 3 - 4
	_box(Rect2(panel.position.x, top - row, panel.size.x, panel.end.y - top + row), Color(0, 0, 0, 0.55), 16)
	for i in 6:
		var at := Vector2(x + (i % 2) * (col_w + 4), top + int(i / 2) * row)
		_text(Ghost.STATS[i], at.x, at.y, px, Color.WHITE)
		_text(str(card["stats"][i]), at.x, at.y, px, GOLD, BLACK, col_w - 6, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_back() -> void:
	_text(str(card.get("name", "YOU")).to_upper(), 18, 44, 24 if mini_card else 32, Color.WHITE, BLACK)
	if card.is_empty():
		return
	var y := 62.0 if mini_card else 68.0
	var step := 37.0 if mini_card else 78.0
	for i in 6:
		var v: int = card["stats"][i]
		if mini_card:
			_text(Ghost.STATS[i], 18, y + 20, 15, Color.WHITE)
			_text(str(v), 18, y + 20, 17, GOLD, BLACK, 160, HORIZONTAL_ALIGNMENT_RIGHT)
		else:
			_box(Rect2(14, y, 322, 70), Color(1, 1, 1, 0.07), 14)
			_text("%s:" % Ghost.STATS[i], 26, y + 24, 18, GOLD, BLACK)
			draw_multiline_string(BOLD, Vector2(26, y + 43), NOTES[i], HORIZONTAL_ALIGNMENT_LEFT, 244, 13, 2, Color.WHITE)
			_text(str(v), 270, y + 34, 26, GOLD, BLACK, 54, HORIZONTAL_ALIGNMENT_RIGHT)
			_box(Rect2(26, y + 62, 298.0 * v / 100.0, 4), GOLD, 2)
		y += step
