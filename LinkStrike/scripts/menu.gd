extends Control
## Main menu. Profile top-left, character / weapon / power ups on the left, daily challenges, missions
## and stats on the right, LAN and START bottom-right. START opens the match setup, then GO.

var _name_label: Label
var _level_label: Label
var _xp_fill: ColorRect
var _overlay: Control          # setup popup or rename popup, null when closed
var _st: Control

# setup popup widgets
var _preview: TextureRect
var _preview_name: Label
var _info: Label
var _previews := {}            # map index -> ImageTexture


func _ready() -> void:
	SaveData.ensure_loaded()
	Music.play_track("menu", self)
	Challenges.ensure_today()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UIKit.add_background(self, 0.0)
	_st = UIKit.stage(self)
	var st := _st
	MatchConfig.ghost_rival = {}
	_spread.call_deferred(st)

	# --- profile (top-left): tap to rename
	UIKit.picture(st, "panel", Vector2(20, 18), Vector2(390, 92))
	var avatar := UIKit.picture(st, "slot", Vector2(30, 26), Vector2(76, 76))
	var clip := Control.new()
	clip.position = Vector2(9, 9)
	clip.size = Vector2(58, 58)
	clip.clip_contents = true
	avatar.add_child(clip)
	var head := Node2D.new()
	head.scale = Vector2(1.8, 1.8)
	head.position = Vector2(29, 29 + 37.0 * 1.8 - 2.0)
	clip.add_child(head)
	UIKit.outfit_rig(head, "vosk")
	_name_label = UIKit.label(st, "", Vector2(124, 30), Vector2(270, 34), 26, UIKit.NAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_level_label = UIKit.label(st, "", Vector2(124, 68), Vector2(80, 30), 22, UIKit.ICE, HORIZONTAL_ALIGNMENT_LEFT)
	UIKit.bar(st, Rect2(206, 78, 180, 10), 1.0, Color("#c5d2ea"))
	_xp_fill = ColorRect.new()
	_xp_fill.color = UIKit.ICE
	_xp_fill.position = Vector2(206, 78)
	_xp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st.add_child(_xp_fill)
	_hit_area(st, Rect2(20, 18, 390, 92), _open_rename)

	# --- title
	if ResourceLoader.exists("res://art/menu/logo.png"):
		var logo := _art(st, "res://art/menu/logo.png", Rect2(760, 4, 340, 130))
		logo.modulate = Color.WHITE
	else:
		var title := UIKit.label(st, "LINK STRIKE", Vector2(720, 20), Vector2(400, 66), 52, UIKit.NAVY)
		title.add_theme_color_override("font_shadow_color", Color(UIKit.ICE, 0.45))
		title.add_theme_constant_override("shadow_offset_x", 4)
		title.add_theme_constant_override("shadow_offset_y", 4)

	# --- top-right and right column
	_square(st, "settings", Vector2(1120, 20), _go.bind("settings"))
	_square(st, "exit", Vector2(1196, 20), _confirm_exit)
	_square(st, "daily", Vector2(1196, 134), _go.bind("challenges"))
	_square(st, "missions", Vector2(1196, 214), _go.bind("missions"))
	_square(st, "stats", Vector2(1196, 294), _go.bind("stats"))

	# --- left menu
	_row(st, "character", "CHARACTER", 208.0, _go.bind("customize"))
	_row(st, "weapon", "WEAPON", 292.0, _go.bind("weapons"))
	_row(st, "powers", "POWER UPS", 376.0, _go.bind("powers"))
	_row(st, "invite", "FRIENDS", 460.0, _open_friends)
	_row(st, "missions", "TRAINING", 544.0, _open_training)
	_add_ghost_card(st)

	# --- play (bottom-right)
	var invite := UIButton.make("SHARE", "dark", 190.0, 22)
	invite.position = Vector2(1070, 390)
	invite.pressed.connect(_invite)
	st.add_child(invite)
	_art(st, "res://art/menu/icon_share.png", Rect2(1090, 407, 28, 28))
	UIKit.picture(st, "btn_dark", Vector2(924, 468), Vector2(336, 96))
	_art(st, "res://art/menu/icon_multiplayer.png", Rect2(946, 490, 52, 52))
	UIKit.label(st, "Multiplayer", Vector2(1012, 484), Vector2(190, 34), 26, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	UIKit.label(st, "Same Wi-Fi or hotspot", Vector2(1012, 520), Vector2(200, 24), 15, Color("#b9ccf0"), HORIZONTAL_ALIGNMENT_LEFT)
	UIKit.label(st, ">", Vector2(1210, 490), Vector2(30, 48), 36, Color.WHITE)
	_hit_area(st, Rect2(924, 468, 336, 96), _go.bind("lan"))
	var start := UIButton.make("START", "orange", 336.0, 52)
	start.position = Vector2(924, 582)
	start.pressed.connect(_open_setup)
	st.add_child(start)
	_refresh()
	if not SaveData.tutorial_done:
		_start_training.call_deferred()      # first run; SKIP leaves it


func _refresh() -> void:
	_name_label.text = SaveData.player_name
	_level_label.text = "Lv %d" % int(Challenges.level_info(SaveData.xp)["level"])


func _go(scene: String) -> void:
	get_tree().change_scene_to_file("res://%s.tscn" % scene)


## Invite opens a room straight away, so friends can join it.
func _invite() -> void:
	Lan.host_on_open = true
	_go("lan")


func _art(parent: Node, path: String, r: Rect2, tint := Color.WHITE) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = r.position
	t.size = r.size
	t.modulate = tint
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t


func _hit_area(parent: Control, r: Rect2, action: Callable) -> void:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.position = r.position
	b.size = r.size
	b.pressed.connect(action)
	parent.add_child(b)


func _square(st: Control, icon_name: String, at: Vector2, action: Callable) -> void:
	UIKit.picture(st, "slot", at, Vector2(64, 64))
	_art(st, "res://art/menu/icon_%s.png" % icon_name, Rect2(at + Vector2(13, 13), Vector2(38, 38)), UIKit.NAVY)
	_hit_area(st, Rect2(at, Vector2(64, 64)), action)


func _row(st: Control, icon_name: String, text: String, y: float, action: Callable) -> void:
	UIKit.picture(st, "btn_dark", Vector2(16, y), Vector2(280, 74))
	_art(st, "res://art/menu/icon_%s.png" % icon_name, Rect2(34, y + 14, 46, 46), Color("#6fb4ff"))
	UIKit.label(st, text, Vector2(96, y + 4), Vector2(190, 66), 24, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	_hit_area(st, Rect2(16, y, 280, 74), action)


func _start_training() -> void:
	Drill.start(get_tree(), "")


func _open_training() -> void:
	var st := _open_popup()
	UIKit.panel(st, Rect2(190, 40, 900, 640), "TRAINING")
	UIKit.back_button(st, _close_popup).position = Vector2(206, 52)
	var y := 140.0
	for id in ["", "jetpack", "aim", "powers"]:
		var info: Dictionary = Drill.MODES[id]
		UIKit.picture(st, "slot", Vector2(220, y), Vector2(840, 118))
		UIKit.label(st, str(info["title"]), Vector2(250, y + 16), Vector2(420, 40), 30, UIKit.NAVY, HORIZONTAL_ALIGNMENT_LEFT, 0)
		UIKit.label(st, str(info["about"]), Vector2(250, y + 62), Vector2(560, 34), 20, UIKit.GREY, HORIZONTAL_ALIGNMENT_LEFT, 0)
		if SaveData.drill_best.has(id):
			UIKit.label(st, "Best: %d" % int(SaveData.drill_best[id]), Vector2(600, y + 16), Vector2(220, 40), 22, UIKit.ICE, HORIZONTAL_ALIGNMENT_RIGHT, 0)
		var go := UIButton.make("START", "orange", 190.0, 26)
		go.position = Vector2(848, y + 24)
		go.pressed.connect(func(): Drill.start(get_tree(), id))
		st.add_child(go)
		y += 130.0


func _open_popup() -> Control:
	_close_popup()
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.1, 0.26, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(dim)       # also blocks taps on the menu behind it
	return UIKit.stage(_overlay)


func _close_popup() -> void:
	if _overlay != null:
		_overlay.queue_free()
		_overlay = null


## --- exit

func _confirm_exit() -> void:
	var st := _open_popup()
	UIKit.panel(st, Rect2(380, 220, 520, 280), "QUIT GAME?")
	var stay := UIButton.make("STAY", "orange", 220.0, 28)
	stay.position = Vector2(400, 370)
	stay.pressed.connect(_close_popup)
	st.add_child(stay)
	var leave := UIButton.make("QUIT", "dark", 220.0, 28)
	leave.position = Vector2(660, 370)
	leave.pressed.connect(func(): get_tree().quit())
	st.add_child(leave)


## --- rename

var _name_edit: LineEdit

func _open_rename() -> void:
	var st := _open_popup()
	UIKit.panel(st, Rect2(380, 220, 520, 280), "YOUR NAME")
	_name_edit = LineEdit.new()
	_name_edit.text = SaveData.player_name
	_name_edit.max_length = SaveData.NAME_MAX
	_name_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_edit.add_theme_font_size_override("font_size", 30)
	_name_edit.position = Vector2(440, 320)
	_name_edit.size = Vector2(400, 56)
	_name_edit.text_submitted.connect(func(_t): _save_name())
	st.add_child(_name_edit)
	var ok := UIButton.make("SAVE", "orange", 220.0, 28)
	ok.position = Vector2(500, 392)
	ok.pressed.connect(_save_name)
	st.add_child(ok)
	_name_edit.grab_focus()
	_name_edit.select_all()


func _save_name() -> void:
	SaveData.player_name = SaveData.clean_name(_name_edit.text)
	SaveData.save()
	_close_popup()
	_refresh()


## --- match setup

const TIMES := [1, 3, 5, 10, 15, 20]            # minutes
const KILLS := [5, 10, 15, 20, 0]               # 0 = no kill limit, the clock decides
var _rows := {}
var _swipe := 0.0


func _open_setup() -> void:
	var st := _open_popup()
	var panel := UIKit.panel(st, Rect2(150, 40, 980, 640), "MATCH SETUP")
	UIKit.back_button(st, _close_popup).position = Vector2(166, 52)

	# map (left): tap the arrows or swipe the picture
	UIKit.picture(panel, "slot", Vector2(36, 86), Vector2(540, 420))
	_preview = TextureRect.new()
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.position = Vector2(54, 102)
	_preview.size = Vector2(504, 388)
	_preview.gui_input.connect(_swipe_map)
	panel.add_child(_preview)
	_rows = {}
	_stepper(panel, "map", Vector2(36, 524), 540.0, _step_map)

	# rules (right)
	_info = UIKit.label(panel, "", Vector2(600, 96), Vector2(350, 60), 22, UIKit.NAVY, HORIZONTAL_ALIGNMENT_CENTER, 0)
	_stepper(panel, "time", Vector2(600, 170), 350.0, _step_time)
	_stepper(panel, "kills", Vector2(600, 254), 350.0, _step_kills)
	_stepper(panel, "bots", Vector2(600, 338), 350.0, _step_bots)
	_stepper(panel, "level", Vector2(600, 422), 350.0, _step_diff)
	var go := UIButton.make("GO", "orange", 290.0, 50)
	go.position = Vector2(630, 508)
	go.pressed.connect(_start)
	panel.add_child(go)
	_refresh_setup()


## One "< value >" row, drawn as the dark slanted button.
func _stepper(parent: Control, key: String, pos: Vector2, width: float, step: Callable) -> void:
	var row := Control.new()
	row.position = pos
	row.size = Vector2(width, 72)
	parent.add_child(row)
	var face := UIButton.make("", "dark", width, 23)
	face.custom_minimum_size = Vector2(width, 72)
	face.size = face.custom_minimum_size
	face.set_deferred("size", Vector2(width, 72))     # after the new minimum applies
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(face)
	for d in [-1, 1]:
		var b := Button.new()
		b.text = "<" if d < 0 else ">"
		b.flat = true
		b.position = Vector2(4 if d < 0 else width - 72, 0)
		b.size = Vector2(68, 72)
		b.add_theme_font_size_override("font_size", 36)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(c, Color.WHITE)
		b.pressed.connect(step.bind(d))
		row.add_child(b)
	_rows[key] = face


func _swipe_map(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.pressed:
			_swipe = event.position.x
		elif absf(event.position.x - _swipe) > 60.0:
			_step_map(1 if event.position.x < _swipe else -1)


## Push the side columns out to the real screen edges, clear of any notch.
func _spread(st: Control) -> void:
	var spare := (get_viewport_rect().size - UIKit.STAGE) * 0.5
	var dx := maxf(0.0, spare.x - UIKit.side_inset(self))
	var dy := maxf(0.0, spare.y)
	for n in st.get_children():
		var c := n as Control
		if c == null:
			continue
		var mid := c.position + c.size * 0.5
		if mid.x < 400.0:
			c.position.x -= dx
		elif mid.x > 900.0:
			c.position.x += dx
		if mid.y < 130.0:
			c.position.y -= dy
		elif mid.y > 450.0:
			c.position.y += dy


## Your Ghost Card, centre of the menu. Tap to flip once unlocked.
func _add_ghost_card(st: Control) -> void:
	var holder := Control.new()
	holder.position = Vector2(524, 218)
	holder.scale = Vector2(0.66, 0.66)
	st.add_child(holder)
	var data := Ghost.card()
	var card := GhostCard.new()
	card.setup(data)
	holder.add_child(card)
	if data.is_empty():
		return
	var text := "NEW - tap to flip" if Ghost.is_new() else "Tap to flip"
	Ghost.mark_seen()
	var tap := UIKit.label(st, text, Vector2(490, 176), Vector2(300, 36), 24, UIKit.NAVY)
	tap.pivot_offset = tap.size * 0.5
	var pulse := tap.create_tween().set_loops()
	pulse.tween_property(tap, "scale", Vector2(1.15, 1.15), 0.4)
	pulse.tween_property(tap, "scale", Vector2(0.92, 0.92), 0.4)
	card.pressed.connect(card.flip)


## Friends' cards; you can fight any friend's Ghost from here.
func _open_friends() -> void:
	var w := GhostWindow.new()
	w.fight.connect(func(card: Dictionary):
		MatchConfig.ghost_rival = card
		MatchConfig.mode_index = 0
		MatchConfig.tutorial = false
		MatchConfig.drill = ""
		get_tree().change_scene_to_file("res://main.tscn"))
	add_child(w)


func _setup_row(parent: Control, x: float, y: float, callback: Callable) -> UIButton:
	var b := UIButton.make("", "dark", 290.0, 20)
	b.position = Vector2(x, y)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b


func _refresh_setup() -> void:
	var minutes := int(MatchConfig.time_limit / 60.0)
	var kills := MatchConfig.kill_limit()
	_rows["map"].text = MatchConfig.MAP_NAMES[MatchConfig.map_index].to_upper()
	_rows["time"].text = "Time: %d min" % minutes
	_rows["kills"].text = "Kill limit: %s" % ("∞" if kills == 0 else str(kills))
	_rows["bots"].text = "Bots: %d" % MatchConfig.bot_count
	_rows["level"].text = MatchConfig.DIFFICULTY_NAMES[MatchConfig.difficulty]
	_info.text = "DEATHMATCH\nGoal: defeat everyone"
	_preview.texture = _map_preview(MatchConfig.map_index)


## A top-down picture of the map, built once from the map file.
func _map_preview(index: int) -> Texture2D:
	if not _previews.has(index):
		var m := MapLoader.new()
		var tex: Texture2D = null
		if m.load_map(MatchConfig.MAPS[index]):
			tex = m.minimap_texture(true)
		MapLoader.current = null
		m.free()
		_previews[index] = tex
	return _previews[index]


func _step_map(d: int) -> void:
	MatchConfig.map_index = posmod(MatchConfig.map_index + d, MatchConfig.MAPS.size())
	_refresh_setup()


func _step_time(d: int) -> void:
	var i := TIMES.find(int(MatchConfig.time_limit / 60.0))
	MatchConfig.time_limit = TIMES[posmod(i + d, TIMES.size())] * 60.0
	_refresh_setup()


func _step_kills(d: int) -> void:
	var i := KILLS.find(MatchConfig.kill_limit())
	var value: int = KILLS[posmod(i + d, KILLS.size())]
	if MatchConfig.mode_id() == "tdm":
		MatchConfig.kill_limit_tdm = value
	else:
		MatchConfig.kill_limit_dm = value
	_refresh_setup()


func _step_bots(d: int) -> void:
	MatchConfig.bot_count = posmod(MatchConfig.bot_count + d, MatchConfig.MAX_BOTS + 1)
	_refresh_setup()


func _step_diff(d: int) -> void:
	MatchConfig.difficulty = posmod(MatchConfig.difficulty + d, MatchConfig.DIFFICULTY_NAMES.size())
	_refresh_setup()


func _start() -> void:
	MatchConfig.tutorial = false
	SaveData.save()
	get_tree().change_scene_to_file("res://main.tscn")
