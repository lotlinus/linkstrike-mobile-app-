class_name Hud
extends CanvasLayer
const FONT := preload("res://fonts/Lato-Bold.ttf")
## In-match HUD: health and minimap (top-left), clock and score (top-centre), death
## banner, and the end-of-match results screen with REMATCH / MENU.

signal rematch_pressed
signal menu_pressed

const MINIMAP_ALPHA := 0.6      # 1.0 is solid; dots stay solid either way

var mm: MatchManager
var can_rematch := true
var human: Player

var _hp := 100.0
var _hp_max := 100.0
var _overlay: Control
var _mini: Control			  # see-through minimap, under everything else
var _slow: Control			  # clock and score (with _mini): redrawn 10 times a second
var _slow_t := 0.0
var _plates := {}			  # panel art from the menus, ready to draw
var _c: Control				 # which layer _center() draws on
var _mini_tex: ImageTexture
var _buttons: HBoxContainer
var rewards := {}               # set by main after the match: XP and completed challenges
var new_best := false            # set by main when this match beat your best kill count
var _countdown := ""
var _countdown_t := 0.0
var _banner := ""
var _banner_t := 0.0
var _hit_t := 0.0
var _hit_kill := false
var _kill_t := 0.0			  # the small popup after a kill
var _hurt_t := 0.0
var _hurt_dir := Vector2.ZERO
var _hurt_sound_ms := 0
var _was_low := false
var drill: Drill                # set by main during a training drill
var _beat: AudioStreamPlayer
var _beat_t := 0.0
var _danger_tex: Texture2D


func _ready() -> void:
	layer = 5
	for art in ["btn_dark"]:
		var box := StyleBoxTexture.new()
		box.texture = UIKit.tex(art)
		box.set_texture_margin_all(18.0)
		_plates[art] = box
	_mini = Control.new()
	_mini.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mini.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mini.draw.connect(_draw_minimap)
	add_child(_mini)
	_slow = Control.new()
	_slow.set_anchors_preset(Control.PRESET_FULL_RECT)
	_slow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slow.draw.connect(_on_slow_draw)
	add_child(_slow)
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_on_draw)
	add_child(_overlay)

	_danger_tex = load("res://art/hud/danger.png")
	_beat = AudioStreamPlayer.new()
	_beat.stream = load("res://sfx/heartbeat.wav")
	add_child(_beat)

	_buttons = HBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 20)
	_buttons.visible = false
	add_child(_buttons)
	_add_button("REMATCH", func(): rematch_pressed.emit())
	_add_button("MENU", func(): menu_pressed.emit())


func setup(match_mgr: MatchManager, player: Player) -> void:
	mm = match_mgr
	human = player
	mm.match_ended.connect(_on_match_ended)
	mm.announce.connect(_on_announce)
	human.hit_dealt.connect(_on_hit_dealt)
	human.damaged.connect(_on_hurt)


func show_countdown(text: String) -> void:
	_countdown = text
	_countdown_t = 0.0


func _on_announce(f: Player, text: String) -> void:
	if f == human:
		_banner = text
		_banner_t = 2.0
		var voice := "say_" + text.to_lower().replace(" ", "_")
		AudioManager.play(voice if AudioManager.has(voice) else "streak", Vector2.INF, 2.0)


func _on_hit_dealt(killed: bool) -> void:
	_hit_t = 0.22
	_hit_kill = killed
	if killed:
		_kill_t = 0.8
		AudioManager.play("kill", Vector2.INF, 1.0)
	else:
		AudioManager.play("hit_marker", Vector2.INF, -3.0)


func _on_hurt(_amount: float) -> void:
	_hurt_t = 0.9
	_hurt_dir = -human._last_hit_dir.normalized()	# towards the attacker
	var now := Time.get_ticks_msec()
	if now - _hurt_sound_ms > 250:
		_hurt_sound_ms = now
		AudioManager.play("hurt")


func _add_button(text: String, callback: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(260, 70)
	b.add_theme_font_size_override("font_size", 26)
	b.pressed.connect(callback)
	_buttons.add_child(b)


func _on_match_ended() -> void:
	var s := get_viewport().get_visible_rect().size
	_buttons.size = Vector2(540, 70)
	_buttons.position = Vector2((s.x - 540.0) * 0.5, s.y - 110.0)
	_buttons.visible = true
	(_buttons.get_child(0) as Button).visible = can_rematch


func set_health(hp: float, hp_max: float) -> void:
	_hp = hp
	_hp_max = hp_max


func _process(delta: float) -> void:
	_hit_t = maxf(0.0, _hit_t - delta)
	_kill_t = maxf(0.0, _kill_t - delta)
	_hurt_t = maxf(0.0, _hurt_t - delta)
	# A heartbeat for as long as health is low, faster the closer to death.
	var low := _is_low() and mm != null and not mm.ended
	_beat_t = _beat_t - delta if low else 0.0
	if low and _beat_t <= 0.0 and SaveData.sfx_vol > 0.01:
		_beat_t = lerpf(0.55, 1.0, clampf(_hp / (_hp_max * 0.3), 0.0, 1.0))
		_beat.volume_db = linear_to_db(SaveData.sfx_vol) + 4.0
		_beat.play()
	elif not low and _was_low:
		_beat.stop()
	_was_low = low
	_banner_t = maxf(0.0, _banner_t - delta)
	_countdown_t += delta
	_overlay.queue_redraw()
	_slow_t -= delta
	if _slow_t <= 0.0:
		_slow_t = 0.1
		_slow.queue_redraw()
		_mini.queue_redraw()


func _on_slow_draw() -> void:
	_c = _slow
	var s := get_viewport().get_visible_rect().size
	if SaveData.show_fps:
		_center("FPS %d   objects %d" % [Engine.get_frames_per_second(), int(Performance.get_monitor(Performance.OBJECT_COUNT))], s.x * 0.5, s.y - 14.0, 18, Color.WHITE)
	if mm == null:
		return
	_draw_match_info(s)


func _on_draw() -> void:
	_c = _overlay
	var s := get_viewport().get_visible_rect().size
	_draw_danger(s)		# under the panels
	_draw_health()

	if mm == null:
		return
	_draw_arrows(s)
	_draw_lock()
	_draw_hit_marker()
	_draw_kill_popup()
	if mm.running and human != null and not human.alive:
		_center("ELIMINATED", s.x * 0.5, s.y * 0.30, 48, Color("#F05252"))
		if human.killed_by != "":
			_center("killed by %s" % human.killed_by, s.x * 0.5, s.y * 0.30 + 36.0, 30, Color.WHITE)
		if is_instance_valid(human.killer_ref):
			var them: Player = human.killer_ref
			var left := "%d HP left" % ceili(them.hp) if them.alive else "now down"
			_center("%d damage from them   |   %s" % [human.killer_damage, left], s.x * 0.5, s.y * 0.30 + 106.0, 22, Color(1.0, 0.8, 0.2))
		_center("respawn in %d" % ceili(mm.respawn_left(human)), s.x * 0.5, s.y * 0.30 + 72.0, 26, Color(1, 1, 1, 0.9))
	if _banner_t > 0.0:
		_center(_banner, s.x * 0.5, s.y * 0.26, 54, Color(1.0, 0.8, 0.2, clampf(_banner_t, 0.0, 1.0)))
	if _countdown != "":
		var pop := clampf(1.0 - _countdown_t, 0.0, 1.0)
		_center(_countdown, s.x * 0.5, s.y * 0.45, 110 + int(40.0 * pop), Color(1, 1, 1, 0.3 + 0.7 * pop))
	if mm.ended:
		_draw_results(s)


func _is_low() -> bool:
	return human != null and human.alive and _hp <= _hp_max * 0.3


## Where the last hit came from, plus a warning at low health. Kept off the play area.
func _draw_danger(s: Vector2) -> void:
	if human == null or not human.alive or mm.ended:
		return
	if _hurt_t > 0.0 and _hurt_dir != Vector2.ZERO:
		var c: Vector2 = human.get_global_transform_with_canvas().origin
		var a := _hurt_dir.angle()
		_overlay.draw_arc(c, 95.0, a - 0.45, a + 0.45, 20, Color(1.0, 0.25, 0.1, minf(1.0, _hurt_t * 2.0)), 9.0)
	if _is_low():
		var t := fmod(Time.get_ticks_msec() / 1000.0, 1.0)
		var pulse := maxf(exp(-12.0 * t), 0.7 * exp(-12.0 * absf(t - 0.28)))	# two thumps
		_overlay.draw_texture_rect(_danger_tex, Rect2(Vector2.ZERO, s), false, Color(1, 1, 1, 0.6 + 0.4 * pulse))
		var at := Vector2(s.x * 0.5 - 70.0, 112.0)
		_overlay.draw_string_outline(FONT, at, "LOW HEALTH", HORIZONTAL_ALIGNMENT_CENTER, 140, 20, 6, Color(0, 0, 0, 0.8))
		_overlay.draw_string(FONT, at, "LOW HEALTH", HORIZONTAL_ALIGNMENT_CENTER, 140, 20, Color(1.0, 0.45, 0.4))


## An X that closes in on the enemy your aim is on, and flashes when a shot lands.
func _draw_lock() -> void:
	if human == null or not human.alive or mm.ended or not is_instance_valid(human.lock_target):
		return
	var f: Player = human.lock_target
	if not f.alive:
		return
	var c: Vector2 = f.get_global_transform_with_canvas().origin
	var close := clampf(human.lock_age / 0.18, 0.0, 1.0)
	var r := lerpf(46.0, 20.0, close)
	var col := Color(1.0, 0.95, 0.4) if _hit_t > 0.0 else Color(1.0, 0.22, 0.18, 0.95)
	for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		_overlay.draw_line(c + d * r * 0.35, c + d * r, Color(0, 0, 0, 0.7), 7.0)
		_overlay.draw_line(c + d * r * 0.35, c + d * r, col, 4.0)


## Arrows on the screen edge pointing to enemies who are off screen.
func _draw_arrows(s: Vector2) -> void:
	if human == null or not human.alive:
		return
	var centre := s * 0.5
	var half := s * 0.5 - Vector2(46.0, 46.0)
	for f in mm.fighters:
		if f == human or not f.alive:
			continue
		if mm.mode == "tdm" and f.team == human.team:
			continue
		var world_d: float = f.global_position.distance_to(human.global_position)
		if world_d > 2400.0:
			continue
		var p: Vector2 = f.get_global_transform_with_canvas().origin
		if Rect2(Vector2.ZERO, s).grow(-20.0).has_point(p):
			continue
		var dir := p - centre
		var k := minf(absf(half.x / maxf(absf(dir.x), 0.001)), absf(half.y / maxf(absf(dir.y), 0.001)))
		var at := centre + dir * k
		var d := dir.normalized()
		var side := d.orthogonal()
		var alpha := clampf(1.3 - world_d / 2400.0, 0.35, 1.0)
		var tri := PackedVector2Array([at + d * 16.0, at - d * 10.0 + side * 11.0, at - d * 10.0 - side * 11.0])
		_overlay.draw_colored_polygon(tri, Color(0.941, 0.322, 0.322, alpha))
		_overlay.draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(0, 0, 0, alpha), 2.0)


func _draw_hit_marker() -> void:
	if _hit_t <= 0.0 or human == null:
		return
	var c: Vector2 = human.get_global_transform_with_canvas().origin + Vector2(0, -20)
	var col := Color("#F05252") if _hit_kill else Color.WHITE
	col.a = clampf(_hit_t / 0.12, 0.0, 1.0)
	var r0 := 12.0 + (0.22 - _hit_t) * 40.0
	var r1 := r0 + 9.0
	for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		_overlay.draw_line(c + d * r0, c + d * r1, col, 3.0)


## A panel in the menus' style.
func _plate(canvas: Control, rect: Rect2, art := "btn_dark", alpha := 1.0) -> void:
	var box: StyleBoxTexture = _plates[art]
	box.modulate_color = Color(1, 1, 1, alpha)
	canvas.draw_style_box(box, rect)


func _heart(c: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 32:
		var t := TAU * float(i) / 32.0
		var x := 16.0 * pow(sin(t), 3.0)
		var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		pts.append(c + Vector2(x, y) * (r / 16.0))
	_overlay.draw_colored_polygon(pts, color)


## Heart, thick bar and number, left of the clock.
func _draw_health() -> void:
	var at := Vector2(get_viewport().get_visible_rect().size.x * 0.5 - 290.0, 10.0)
	var red := Color("#F05252")
	_plate(_overlay, Rect2(at, Vector2(240, 52)), "btn_dark", 0.6)
	_heart(at + Vector2(24, 26), 13.0, red)
	_bar(at + Vector2(44, 18), Vector2(130, 16), _hp / _hp_max, red)
	var text := str(ceili(maxf(_hp, 0.0)))
	_overlay.draw_string(FONT, at + Vector2(176, 35), text, HORIZONTAL_ALIGNMENT_CENTER, 60, 26, Color.WHITE)


## Clock, big score and the goal, top-centre.
## A quick "+1" over your head. No names, so it stays out of the way.
func _draw_kill_popup() -> void:
	if _kill_t <= 0.0 or human == null or not human.alive:
		return
	var c: Vector2 = human.get_global_transform_with_canvas().origin
	var rise := (0.8 - _kill_t) * 40.0
	_center("+1", c.x, c.y - 105.0 - rise, 34, Color(1.0, 0.82, 0.25, clampf(_kill_t / 0.3, 0.0, 1.0)))


func _draw_match_info(s: Vector2) -> void:
	var t := maxf(mm.time_left, 0.0)
	var cx := s.x * 0.5
	var parts: Array = []		# [text, colour]
	if mm.mode == "tdm":
		parts = [["BLUE %d" % mm.team_scores[0], Color("#55B9E8")], ["  |  ", Color(1, 1, 1, 0.45)],
			["RED %d" % mm.team_scores[1], Color("#ff7b7b")]]
	else:
		var best := 0			# the best opponent
		for f in mm.fighters:
			if f != human:
				best = maxi(best, f.kills)
		var mine := human.kills if human != null else 0
		parts = [["YOU %d" % mine, Color("#ffd23f")], ["  |  ", Color(1, 1, 1, 0.45)], ["BEST %d" % best, Color.WHITE]]
	var sub := _goal()
	if drill != null:
		t = drill.time_left
		parts = [["SCORE %d" % drill.score, Color("#ffd23f")], ["  |  ", Color(1, 1, 1, 0.45)], ["BEST %d" % drill.best(), Color.WHITE]]
		sub = drill.title()
	var width := 0.0
	for p in parts:
		width += FONT.get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	_plate(_slow, Rect2(cx - 40.0, 10.0, 90.0, 52.0), "btn_dark", 0.6)
	_center(("∞" if mm.time_limit <= 0.0 else "%02d:%02d" % [floori(t / 60.0), int(t) % 60]), cx + 5.0, 45.0, 24, Color.WHITE)
	_plate(_slow, Rect2(cx + 58.0, 10.0, 250.0, 52.0), "btn_dark", 0.6)
	var mid := cx + 183.0
	var x := mid - width * 0.5
	for p in parts:
		_slow.draw_string(FONT, Vector2(x, 36.0), p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, p[1])
		x += FONT.get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	_center(sub, mid, 55.0, 14, Color(1, 1, 1, 0.75))


func _draw_minimap() -> void:
	if mm == null:
		return
	var m := mm.map
	if m == null or m.map_size_tiles.x <= 0:
		return
	if _mini_tex == null:
		_mini_tex = m.minimap_texture()
	# right of the zoom button, never running into the health panel
	var origin := Vector2(114.0 + UIKit.side_inset(self), 18.0)
	var room := clampf(get_viewport().get_visible_rect().size.x * 0.5 - 374.0 - origin.x, 90.0, 180.0)
	var scale_f := minf(room / float(m.map_size_tiles.x), 104.0 / float(m.map_size_tiles.y))
	var size := Vector2(m.map_size_tiles) * scale_f
	_plate(_mini, Rect2(origin - Vector2(8, 8), size + Vector2(16, 16)), "btn_dark", 0.5)
	_mini.draw_texture_rect(_mini_tex, Rect2(origin, size), false, Color(1, 1, 1, MINIMAP_ALPHA))
	var to_mini := scale_f / float(m.tile_size)
	if _is_low():		# show where to heal
		for pk in get_tree().get_nodes_in_group("pickups"):
			if pk.current_item == "health":
				var at: Vector2 = origin + pk.position * to_mini
				_mini.draw_rect(Rect2(at - Vector2(2, 6), Vector2(4, 12)), Color("#5cff5c"))
				_mini.draw_rect(Rect2(at - Vector2(6, 2), Vector2(12, 4)), Color("#5cff5c"))
	for f in mm.fighters:
		if not f.alive:
			continue
		var p: Vector2 = origin + f.global_position * to_mini
		if f == human:
			_mini.draw_circle(p, 4.5, Color("#ffd23f"))
			_mini.draw_arc(p, 6.5, 0.0, TAU, 16, Color(1, 1, 1, 0.9), 1.5)
		else:
			var col := Color("#F05252")
			if mm.mode == "tdm" and human != null and f.team == human.team:
				col = Color("#55B9E8")
			_mini.draw_circle(p, 3.0, col)


func _draw_results(s: Vector2) -> void:
	_overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.72))
	if mm.result_title in ["VICTORY", "DRAW"]:
		_center(mm.result_title, s.x * 0.5, 100.0, 56, Color.WHITE)
	else:
		_center("GOOD FIGHT", s.x * 0.5, 90.0, 52, Color.WHITE)
		_center(mm.result_title, s.x * 0.5, 122.0, 22, Color(1, 1, 1, 0.7))
	var y := 146.0
	if mm.mode == "tdm":
		_center("BLUE %d  -  %d RED" % [mm.team_scores[0], mm.team_scores[1]], s.x * 0.5, y, 22, Color(1, 1, 1, 0.9))
		y += 8.0
	if human != null:
		var acc := 0
		if human.shots > 0:
			acc = int(100.0 * minf(1.0, float(human.hits) / float(human.shots)))
		var kd := float(human.kills) / float(maxi(human.deaths, 1))
		var wname := WeaponDB.get_weapon(human.loadout_id).display_name
		y += 28.0
		_center("Kills %d   Deaths %d   K/D %.1f   Accuracy %d%%   Best streak %d   Weapon: %s" % [human.kills, human.deaths, kd, acc, human.best_streak, wname], s.x * 0.5, y, 20, Color(1, 1, 1, 0.92))
		if new_best:
			y += 30.0
			_center("NEW PERSONAL BEST: %d KILLS" % human.kills, s.x * 0.5, y, 24, Color(1.0, 0.8, 0.2))
	y += 40.0
	var font := FONT
	var x0 := s.x * 0.5 - 240.0
	_overlay.draw_string(font, Vector2(x0, y), "PLAYER", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.55))
	_overlay.draw_string(font, Vector2(x0 + 320.0, y), "KILLS", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.55))
	_overlay.draw_string(font, Vector2(x0 + 410.0, y), "DEATHS", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.55))
	y += 34.0
	_draw_rewards(s, y - 34.0)
	_draw_news(s, y - 34.0)
	for f in mm.ranking():
		var col := Color.WHITE
		if f.team >= 0:
			col = MatchConfig.TEAM_COLORS[f.team]
		if f == human:
			_overlay.draw_rect(Rect2(x0 - 12.0, y - 22.0, 504.0, 30.0), Color(1, 1, 1, 0.12))
		_overlay.draw_string(font, Vector2(x0, y), str(f.display_name), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, col)
		_overlay.draw_string(font, Vector2(x0 + 320.0, y), str(f.kills), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
		_overlay.draw_string(font, Vector2(x0 + 410.0, y), str(f.deaths), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
		y += 30.0

func _draw_rewards(s: Vector2, top: float) -> void:
	if rewards.is_empty():
		return
	var font := FONT
	var x := s.x * 0.5 + 290.0
	var y := top
	_overlay.draw_string(font, Vector2(x, y), "REWARDS", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.55))
	y += 34.0
	_overlay.draw_string(font, Vector2(x, y), "+%d XP" % int(rewards["match_xp"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1.0, 0.8, 0.2))
	for line in rewards["completed"]:
		y += 30.0
		_overlay.draw_string(font, Vector2(x, y), "Challenge done:", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#5cc15c"))
		y += 22.0
		_overlay.draw_string(font, Vector2(x, y), str(line), HORIZONTAL_ALIGNMENT_LEFT, 280, 16, Color.WHITE)
	if int(rewards["level_after"]) > int(rewards["level_before"]):
		y += 40.0
		_overlay.draw_string(font, Vector2(x, y), "LEVEL UP!  Level %d" % int(rewards["level_after"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("#55B9E8"))


func _center(text: String, cx: float, y: float, size: int, color: Color) -> void:
	var font := FONT
	var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	_c.draw_string(font, Vector2(cx - ts.x * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _bar(pos: Vector2, size: Vector2, ratio: float, color: Color) -> void:
	_overlay.draw_rect(Rect2(pos, size), Color(0, 0, 0, 0.45))
	_overlay.draw_rect(Rect2(pos, Vector2(size.x * clampf(ratio, 0.0, 1.0), size.y)), color)


func _goal() -> String:
	return "first to %d" % mm.kill_limit if mm.kill_limit > 0 else "no kill limit"


## Badges, unlocks and records, listed down the left of the results table.
func _draw_news(s: Vector2, top: float) -> void:
	var x := s.x * 0.5 - 540.0
	var y := top
	var news: Array = rewards.get("news", [])
	if not news.is_empty():
		_overlay.draw_string(FONT, Vector2(x, y), "NEW", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.55))
		for line in news.slice(0, 7):
			y += 30.0
			_overlay.draw_string(FONT, Vector2(x, y), str(line), HORIZONTAL_ALIGNMENT_LEFT, 270, 16, Color.WHITE)
		y += 44.0
	if str(rewards.get("next_unlock", "")) != "":
		_overlay.draw_string(FONT, Vector2(x, y), "NEXT UNLOCK", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.55))
		_overlay.draw_string(FONT, Vector2(x, y + 28.0), str(rewards["next_unlock"]), HORIZONTAL_ALIGNMENT_LEFT, 270, 18, Color("#55B9E8"))
