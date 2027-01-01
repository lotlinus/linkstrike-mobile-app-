extends Control
## Customize screen: pick a category on the left, then tap an option in the grid on the right.
## The soldier in the middle updates live. Skin, hair and clothes are tinted greyscale parts,
## so every option here works with real art too. (In team matches your shirt takes the team colour.)

const CATEGORIES := [
	["skin", "SKIN"], ["eyes", "EYES"], ["hair_style", "HAIR STYLE"],
	["hair_color", "HAIR COLOUR"], ["facial_hair", "FACIAL HAIR"], ["shirt", "SHIRT"], ["pants", "PANTS"],
]

var _rig: SoldierRig
var _category := "skin"
const SHOW_PACK_BUTTON := false     # the "+" download button is built but hidden for now
const PAGE := 3                     # colour swatches per arrow tap

var _page := 0
var _body: Control                  # everything in the right-hand panel
var _note: Label
var _tabs := {}
var _slots: Array = []
var _panel_title: Label
var _name_label: Label


func _ready() -> void:
	SaveData.ensure_loaded()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UIKit.add_background(self, 0.35)
	var st := UIKit.stage(self)
	UIKit.back_button(st, func(): get_tree().change_scene_to_file("res://menu.tscn"))
	UIKit.header(st, "CUSTOMIZE")

	_rig = UIKit.showcase(st, 560.0, "vosk", 4.8)

	var y := 108.0
	for entry in CATEGORIES:
		var key: String = entry[0]
		var b := UIButton.make(entry[1], "dark", 236.0, 22)
		b.set_icon("icon_" + key)
		b.position = Vector2(30, y)
		b.pressed.connect(_select_category.bind(key))
		st.add_child(b)
		_tabs[key] = b
		y += 80.0

	var panel := UIKit.panel(st, Rect2(850, 90, 396, 620), "")
	_panel_title = panel.get_child(0) as Label
	_body = Control.new()
	panel.add_child(_body)
	_note = UIKit.label(panel, "", Vector2(20, 530), Vector2(356, 40), 20, UIKit.NAVY, HORIZONTAL_ALIGNMENT_CENTER, 0)
	_name_label = UIKit.label(st, "", Vector2(420, 652), Vector2(280, 40), 28)
	_select_category("skin")


func _list(key: String) -> Array:
	match key:
		"skin": return OutfitDB.SKINS
		"eyes": return OutfitDB.EYES
		"hair_style": return OutfitDB.HAIR_STYLES
		"hair_color": return OutfitDB.HAIR_COLORS
		"facial_hair": return OutfitDB.FACIAL_HAIR
		"shirt": return OutfitDB.SHIRTS
	return OutfitDB.PANTS


func _get_index(key: String) -> int:
	match key:
		"skin": return SaveData.skin
		"eyes": return SaveData.eyes
		"hair_style": return SaveData.hair_style
		"hair_color": return SaveData.hair_color
		"facial_hair": return SaveData.facial_hair
		"shirt": return SaveData.shirt
	return SaveData.pants


func _set_index(key: String, value: int) -> void:
	match key:
		"skin": SaveData.skin = value
		"eyes": SaveData.eyes = value
		"hair_style": SaveData.hair_style = value
		"hair_color": SaveData.hair_color = value
		"facial_hair": SaveData.facial_hair = value
		"shirt": SaveData.shirt = value
		_: SaveData.pants = value


func _select_category(key: String) -> void:
	_category = key
	_note.text = ""
	_page = int(_get_index(key) / PAGE)
	for k in _tabs:
		_tabs[k].set_selected(k == key)
	for entry in CATEGORIES:
		if entry[0] == key:
			_panel_title.text = entry[1]
	_build()


func _build() -> void:
	for c in _body.get_children():
		c.queue_free()
	_slots.clear()
	if _category in ["shirt", "pants"]:
		_build_clothes()
	else:
		_build_list()
	if SHOW_PACK_BUTTON and _category in Packs.CATEGORIES:
		_arrow("+", Vector2(300, 510), _add_pack)
	_refresh()


## Skin, eyes, hair and facial hair: every option in one scrolling list.
func _build_list() -> void:
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(24, 88)
	scroll.size = Vector2(354, 430)		  # leaves room for the unlock note
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_body.add_child(scroll)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 350
	box.add_theme_constant_override("separation", 10)
	scroll.add_child(box)
	var options := _list(_category)
	var grid: GridContainer
	var group := ""
	for i in options.size():
		var name_of_group := str(options[i][2]).get_slice(".", 1).capitalize()
		if name_of_group != group:
			group = name_of_group
			if _category == "skin":
				var title := UIKit.label(box, group, Vector2.ZERO, Vector2(350, 34), 24, UIKit.NAVY, HORIZONTAL_ALIGNMENT_LEFT, 0)
				title.custom_minimum_size = Vector2(350, 34)
			grid = GridContainer.new()
			grid.columns = 4
			grid.add_theme_constant_override("h_separation", 10)
			grid.add_theme_constant_override("v_separation", 10)
			box.add_child(grid)
		_option(grid, i, Vector2(80, 80))


## Shirt and pants: the style on top, three colour swatches below, arrows for more.
func _build_clothes() -> void:
	var style := UIKit.make_slot(Vector2(220, 220))
	style.position = Vector2(88, 100)
	_body.add_child(style)
	UIKit.set_slot_selected(style, true)
	_preview(style, -1)
	var options := _list(_category)
	var row := HBoxContainer.new()
	row.position = Vector2(72, 370)
	row.add_theme_constant_override("separation", 14)
	_body.add_child(row)
	for i in range(_page * PAGE, mini((_page + 1) * PAGE, options.size())):
		_option(row, i, Vector2(74, 74))
	_arrow("<", Vector2(12, 370), _turn.bind(-1))
	_arrow(">", Vector2(332, 370), _turn.bind(1))


func _turn(d: int) -> void:
	_page = posmod(_page + d, ceili(_list(_category).size() / float(PAGE)))
	_build()


func _arrow(text: String, at: Vector2, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.position = at
	b.size = Vector2(54, 74)
	b.add_theme_font_size_override("font_size", 46)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, UIKit.NAVY)
	b.pressed.connect(action)
	_body.add_child(b)


## One option button: a colour square, or a picture of the eyes / hair / beard.
func _option(parent: Container, index: int, size_px: Vector2) -> void:
	var slot := UIKit.make_slot(size_px)
	slot.mouse_filter = Control.MOUSE_FILTER_PASS      # lets a finger drag scroll the list
	slot.pressed.connect(_pick.bind(index))
	parent.add_child(slot)
	var value = _list(_category)[index][1]
	if value is Color:
		var sw := ColorRect.new()
		sw.color = value
		sw.position = size_px * 0.18
		sw.size = size_px * 0.64
		sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(sw)
	else:
		_preview(slot, index)
	_slots.append([slot, index])
	var id := str(_list(_category)[index][2])
	if not Progress.is_unlocked(id):
		for child in slot.get_children():
			if child.name != "Sel":
				child.modulate = Color(1, 1, 1, 0.3)
		UIKit.label(slot, "Lv %d" % Progress.unlock_level(id), Vector2.ZERO, size_px, 20, Color.WHITE)


## A cropped soldier showing one option (index -1: what you are wearing).
func _preview(slot: Control, index: int) -> void:
	var clip := Control.new()
	clip.clip_contents = true
	clip.position = slot.size * 0.08
	clip.size = slot.size * 0.84
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(clip)
	var holder := Node2D.new()
	clip.add_child(holder)
	var rig := UIKit.outfit_rig(holder, "vosk")
	var k := clip.size.x / 36.0
	var centre := Vector2(0, -36)                    # the head
	match _category:
		"eyes":
			k = clip.size.x / 18.0
			centre = Vector2(7, -37)
		"facial_hair":
			k = clip.size.x / 24.0
			centre = Vector2(5, -31)
		"shirt":
			k = clip.size.x / 40.0
			centre = Vector2(0, -8)
		"pants":
			k = clip.size.x / 40.0
			centre = Vector2(0, 14)
	if index >= 0:
		var value := str(_list(_category)[index][1])
		match _category:
			"eyes": rig.set_eye_style(value)
			"hair_style": rig.set_hair_style(value)
			"facial_hair": rig.set_facial_hair(value)
	holder.scale = Vector2(k, k)
	holder.position = clip.size * 0.5 - centre * k


func _add_pack() -> void:
	var shop := PackShop.new()
	shop.category = _category
	shop.installed.connect(func(message: String):
		_note.text = message
		SaveData.save()
		_build())
	add_child(shop)


func _pick(index: int) -> void:
	var id := str(_list(_category)[index][2])
	if not Progress.is_unlocked(id):
		_note.text = "Unlocks at level %d" % Progress.unlock_level(id)
		return
	_note.text = ""
	_set_index(_category, index)
	SaveData.save()
	if _category in ["shirt", "pants"]:
		_build()
	else:
		_refresh()


func _refresh() -> void:
	var chosen := _get_index(_category)
	for entry in _slots:
		UIKit.set_slot_selected(entry[0], entry[1] == chosen)
	_name_label.text = str(_list(_category)[chosen][0])
	UIKit.refresh_rig(_rig, "vosk")
