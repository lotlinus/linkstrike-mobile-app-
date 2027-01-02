class_name TouchControls
extends CanvasLayer
const FONT := preload("res://fonts/Lato-Bold.ttf")
## Two floating sticks, the zoom button (top-left) and pause (top-right).
##   Left half of the screen  = move stick (left/right to run, push UP for jetpack)
##   Right half of the screen = aim stick (aims the gun, auto-fires when held far enough)
## Left-handed swaps the sticks.
## Laser: hold its button, drag to aim (a red line shows the shot), let go to fire.
## Drag back onto the button to cancel. A quick tap fires the old way.
## Desktop testing: mouse emulates touch; A/D/W move and jet, +/- zoom, Esc pause.

signal menu_pressed
signal zoom_pressed(dir: int)          # +1 closer, -1 farther
signal power_pressed(slot: int)

const POWER_ANGLES := [178.0, 214.0, 250.0, 286.0]    # arc around the aim stick
const SHORT_NAMES := {"laser": "Laser", "rewind": "Rewind", "thunder": "Thunder", "noise": "Noise",
    "vase": "Vase", "shield": "Shield", "mirror": "Mirror", "catalyst": "Boost"}

const LASER_RANGE := 900.0     # same reach as the laser in power_set.gd
const LASER_AIM := 0.05        # turns the fighter toward the shot without firing the gun
const COOLING_ALPHA := 0.55   # how solid a power button is while it recharges
const STICK_RADIUS := 55.0     # thumb travel for full push (times stick size)
const DEADZONE := 0.08
const RESPONSE := 0.65         # <1 boosts small pushes, so a light drag already counts
const RING_SIZE := 250.0       # drawn stick base
const KNOB_SIZE := 100.0
const ART := "res://art/hud/"
const BONE := Color("#f3ecdc")

var left_handed := false
var stick_scale := 1.0
var btn_scale := 1.0
var ctrl_alpha := 1.0
var fire_threshold := 0.35     # only used to light up the aim ring
var zoom_level := 1
var zoom_max := 2
const ZOOM_LABELS := ["1x", "1.5x", "2x"]   # how far you see
var me: Player                  # whose powers the paw button shows
var move_vec := Vector2.ZERO
var aim_vec := Vector2.ZERO

var _button_ids := {}   # button name -> touch index holding it
# "_left_*" is always the MOVE stick and "_right_*" the AIM stick, whichever side of the screen they are on.
var _left_id := -1
var _right_id := -1
var _left_origin := Vector2.ZERO
var _left_pos := Vector2.ZERO
var _right_origin := Vector2.ZERO
var _right_pos := Vector2.ZERO
var _deny_t := 0.0
var _deny_left := 0.0
var _laser_id := -1            # touch index aiming the laser
var _laser_slot := -1
var _laser_pos := Vector2.ZERO
var _laser_dragged := false    # the thumb has left the button at least once
var _shot_t := 0.0             # time left holding the fighter's aim on the shot
var _shot_slot := -1           # laser waiting to fire
var _shot_dir := Vector2.ZERO
var _overlay: Control
var _tex := {}


func _ready() -> void:
    layer = 10
    for n in ["stick_base", "stick_knob", "fire_normal", "fire_active", "btn_a", "btn_b", "ic_pause", "ic_paw", "ring_cool", "ring_ready"]:
        _tex[n] = load(ART + n + ".png")
    _overlay = Control.new()
    _overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
    _overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _overlay.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    _overlay.draw.connect(_on_overlay_draw)
    add_child(_overlay)


func _screen_size() -> Vector2:
    return get_viewport().get_visible_rect().size


# ------------------------------------------------------------------ layout (LinkStrike positions)

func _move_home() -> Vector2:
    var s := _screen_size()
    return Vector2(s.x - 200.0 if left_handed else 200.0, s.y - 175.0)


func _aim_home() -> Vector2:
    var s := _screen_size()
    return Vector2(200.0 if left_handed else s.x - 200.0, s.y - 175.0)


func _power_radius() -> float:
    return 40.0 * btn_scale


func _power_center(slot: int) -> Vector2:
    var dist := 125.0 * stick_scale + _power_radius() + 40.0
    var off := Vector2.from_angle(deg_to_rad(POWER_ANGLES[slot])) * dist
    if left_handed:
        off.x = -off.x
    return _aim_home() + off


func _has_powers() -> bool:
    return me != null and is_instance_valid(me) and me.powers != null and not me.powers.picks.is_empty()


func _press_power(slot: int) -> void:
    if not _has_powers() or slot >= me.powers.picks.size():
        return
    var left := float(me.powers.cooldowns[slot])
    if left > 0.0:        # say why nothing happened
        _deny_t = 1.2
        _deny_left = left
        AudioManager.play("beep", Vector2.INF, -8.0)
        if SaveData.vibe_strength > 0.05:
            Input.vibrate_handheld(40, SaveData.vibe_strength)
        return
    power_pressed.emit(slot)


func _button_radius() -> float:
    return 40.0 * btn_scale


## Where the zoom button sits.
func _zoom_center() -> Vector2:
    return Vector2(56.0 + UIKit.side_inset(self), 54.0)


## Where the pause button sits.
func _button_center() -> Vector2:
    return Vector2(_screen_size().x - 56.0 - UIKit.side_inset(self), 54.0)


# ------------------------------------------------------------------ input

func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed:
            _on_press(event.index, event.position)
        else:
            _on_release(event.index)
    elif event is InputEventScreenDrag:
        _on_drag(event.index, event.position)
    elif event is InputEventKey and event.pressed and not event.echo:
        match event.keycode:
            KEY_ESCAPE: menu_pressed.emit()
            KEY_1: _press_power(0)
            KEY_2: _press_power(1)
            KEY_3: _press_power(2)
            KEY_4: _press_power(3)
            KEY_EQUAL, KEY_PLUS, KEY_KP_ADD: zoom_pressed.emit(1)
            KEY_MINUS, KEY_KP_SUBTRACT: zoom_pressed.emit(-1)


func _on_press(index: int, pos: Vector2) -> void:
    if pos.distance_to(_button_center()) <= _button_radius() + 14.0:
        _button_ids["menu"] = index
        menu_pressed.emit()
        return
    if pos.distance_to(_zoom_center()) <= _button_radius() + 14.0:
        _button_ids["zoom"] = index
        # 1x -> 1.5x -> 2x -> 1x
        zoom_pressed.emit(-1 if zoom_level < zoom_max else zoom_max)
        return
    if _has_powers():
        for slot in me.powers.picks.size():
            if pos.distance_to(_power_center(slot)) <= _power_radius() + 8.0:
                _button_ids["power%d" % slot] = index
                if str(me.powers.picks[slot]) == "laser" and float(me.powers.cooldowns[slot]) <= 0.0 and me.alive:
                    if _laser_id == -1:
                        _laser_id = index
                        _laser_slot = slot
                        _laser_pos = pos
                        _laser_dragged = false
                else:
                    _press_power(slot)
                return
    var is_move := (pos.x < _screen_size().x * 0.5) != left_handed
    if is_move:
        if _left_id == -1:
            _left_id = index
            _left_origin = pos
            _left_pos = pos
            move_vec = Vector2.ZERO
    else:
        if _right_id == -1:
            _right_id = index
            _right_origin = pos
            _right_pos = pos
            _apply_stick_aim()


func _on_drag(index: int, pos: Vector2) -> void:
    if index == _laser_id:
        _laser_pos = pos
        if _laser_out():
            _laser_dragged = true
    elif index == _left_id:
        _left_origin = _follow(_left_origin, pos)
        _left_pos = pos
        move_vec = _vector(_left_origin, pos)
    elif index == _right_id:
        _right_origin = _follow(_right_origin, pos)
        _right_pos = pos
        _apply_stick_aim()


## Forget any held touches (used when the game is paused and resumed).
func reset() -> void:
    _left_id = -1
    _right_id = -1
    _button_ids.clear()
    _laser_id = -1
    _shot_t = 0.0
    _shot_slot = -1
    move_vec = Vector2.ZERO
    aim_vec = Vector2.ZERO


func _on_release(index: int) -> void:
    if index == _laser_id:
        _release_laser()
        _laser_id = -1
    if index == _left_id:
        _left_id = -1
        move_vec = Vector2.ZERO
    elif index == _right_id:
        _right_id = -1
        _apply_stick_aim()
    else:
        for button in _button_ids.keys():
            if _button_ids[button] == index:
                _button_ids.erase(button)


## The aim stick drives aim_vec, except for the moment a laser shot is going off.
func _apply_stick_aim() -> void:
    if _shot_t > 0.0:
        return
    aim_vec = _vector(_right_origin, _right_pos) if _right_id != -1 else Vector2.ZERO


func _laser_out() -> bool:
    return _laser_pos.distance_to(_power_center(_laser_slot)) > _power_radius() + 15.0


func _release_laser() -> void:
    if not _has_powers() or not me.alive:
        return
    if not _laser_out():
        if not _laser_dragged:      # a plain tap
            _press_power(_laser_slot)
        return                      # dragged back: cancelled
    # Point the fighter first, then press the power a moment later.
    # This also gets the direction to the host in a LAN match.
    _shot_dir = (_laser_pos - _power_center(_laser_slot)).normalized()
    _shot_slot = _laser_slot
    _shot_t = 0.16
    aim_vec = _shot_dir * LASER_AIM


func _travel() -> float:
    return STICK_RADIUS * stick_scale


## The stick base drifts with the thumb once it goes past the radius.
func _follow(origin: Vector2, pos: Vector2) -> Vector2:
    var off := pos - origin
    if off.length() > _travel():
        origin += off.normalized() * (off.length() - _travel())
    return origin


func _vector(origin: Vector2, pos: Vector2) -> Vector2:
    var v := ((pos - origin) / _travel()).limit_length(1.0)
    var m := v.length()
    if m < DEADZONE:
        return Vector2.ZERO
    var scaled := (m - DEADZONE) / (1.0 - DEADZONE)
    return v / m * pow(scaled, RESPONSE)


func _process(delta: float) -> void:
    _deny_t = maxf(0.0, _deny_t - delta)
    if _shot_t > 0.0:
        _shot_t -= delta
        aim_vec = _shot_dir * LASER_AIM
        if _shot_t <= 0.08 and _shot_slot >= 0:
            _press_power(_shot_slot)
            _shot_slot = -1
        if _shot_t <= 0.0:
            _apply_stick_aim()
    if _left_id == -1:
        var k := Vector2(
            float(int(Input.is_key_pressed(KEY_D)) - int(Input.is_key_pressed(KEY_A))),
            float(int(Input.is_key_pressed(KEY_S)) - int(Input.is_key_pressed(KEY_W))))
        move_vec = k.limit_length(1.0)
    _overlay.queue_redraw()


# ------------------------------------------------------------------ drawing

## Draw a texture centred on c, scaled so its longest side is `box` px.
func _fit(art: String, c: Vector2, box: float, mod: Color) -> void:
    var tex: Texture2D = _tex[art]
    var sz := Vector2(tex.get_size()) * (box / maxf(float(tex.get_width()), float(tex.get_height())))
    _overlay.draw_texture_rect(tex, Rect2(c - sz * 0.5, sz), false, mod)


func _on_overlay_draw() -> void:
    _draw_laser_guide()
    _draw_move_stick()
    _draw_aim_stick()
    _draw_pause()
    _draw_zoom()
    _draw_powers()


func _draw_move_stick() -> void:
    var on := _left_id != -1
    var col := Color(1, 1, 1, (1.0 if on else 0.5) * ctrl_alpha)
    var origin := _left_origin if on else _move_home()
    _fit("stick_base", origin, RING_SIZE * stick_scale, col)
    var knob := _left_pos if on else origin     # the knob sits right under your thumb
    _fit("stick_knob", knob, KNOB_SIZE * stick_scale, col)


func _draw_aim_stick() -> void:
    var on := _right_id != -1
    var col := Color(1, 1, 1, (1.0 if on else 0.5) * ctrl_alpha)
    var origin := _right_origin if on else _aim_home()
    var firing := on and aim_vec.length() >= fire_threshold
    _fit("fire_active" if firing else "fire_normal", origin, RING_SIZE * stick_scale, col)
    if on:
        var knob := _right_pos
        _overlay.draw_circle(knob, 42.0 * stick_scale, Color(1.0, 0.48, 0.1, 0.30 * ctrl_alpha))
        _overlay.draw_arc(knob, 42.0 * stick_scale, 0.0, TAU, 32, Color(1.0, 0.72, 0.3, 0.95 * ctrl_alpha), 4.0)


## Red line from the eyes to where the laser will stop.
func _draw_laser_guide() -> void:
    if _laser_id == -1 or not _has_powers() or not me.alive or not _laser_out():
        return
    var dir := (_laser_pos - _power_center(_laser_slot)).normalized()
    var from := me.global_position + Vector2(0.0, -10.0)
    var end := me.powers._ray_end(from, from + dir * LASER_RANGE * PowerSet.SCALE)
    var to_screen := me.get_viewport().get_canvas_transform()
    var a := to_screen * from
    var b := to_screen * end
    _overlay.draw_line(a, b, Color(1.0, 0.2, 0.15, 0.35), 14.0)
    _overlay.draw_line(a, b, Color(1.0, 0.35, 0.3, 0.95), 3.0)
    _overlay.draw_arc(b, 14.0, 0.0, TAU, 24, Color(1.0, 0.35, 0.3, 0.95), 3.0)


func _draw_pause() -> void:
    var held := _button_ids.has("menu")
    var k := 0.93 if held else 1.0
    var col := Color.WHITE.darkened(0.2) if held else Color.WHITE
    col.a = ctrl_alpha
    var c := _button_center()
    var r := _button_radius()
    _fit("btn_b", c, r * 2.1 * k, col)
    _fit("ic_pause", c, r * 1.02 * k, col)


func _draw_zoom() -> void:
    var held := _button_ids.has("zoom")
    var k := 0.93 if held else 1.0
    var c := _zoom_center()
    var r := _button_radius() * k
    _fit("btn_b", c, r * 2.1, Color(1, 1, 1, ctrl_alpha))
    var ring := Color(BONE.r, BONE.g, BONE.b, 0.8 * ctrl_alpha)
    _overlay.draw_arc(c, r * 0.68, 0.0, TAU, 32, ring, 2.0)
    for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
        _overlay.draw_line(c + d * r * 0.55, c + d * r * 0.86, ring, 2.0)
    var text := str(ZOOM_LABELS[zoom_level])
    _overlay.draw_string_outline(FONT, c + Vector2(-30, 8), text, HORIZONTAL_ALIGNMENT_CENTER, 60, 22, 5, Color(0, 0, 0, 0.9 * ctrl_alpha))
    _overlay.draw_string(FONT, c + Vector2(-30, 8), text, HORIZONTAL_ALIGNMENT_CENTER, 60, 22, Color(1, 1, 1, ctrl_alpha))


## The power button: a pip per power (lit = ready); open, it shows each with its cooldown.
func _draw_powers() -> void:
    if not _has_powers():
        return
    var p := me.powers
    var font := FONT
    var r := _power_radius()
    for i in p.picks.size():
        var c := _power_center(i)
        var id := str(p.picks[i])
        var info := Powers.info(id)
        var left := float(p.cooldowns[i])
        var a := ctrl_alpha * (COOLING_ALPHA if left > 0.0 else 1.0)
        _overlay.draw_circle(c, r, Color(0.03, 0.07, 0.16, 0.85 * a))
        _fit("ring_cool" if left > 0.0 or not me.alive else "ring_ready", c, r * 2.5, Color(1, 1, 1, a))
        _overlay.draw_texture_rect(Powers.icon(id), Rect2(c - Vector2(r, r) * 0.7, Vector2(r, r) * 1.4), false, Color(1, 1, 1, a))
        if left > 0.0:
            var pts := PackedVector2Array([c])
            var frac := clampf(left / float(info["cd"]), 0.02, 1.0)
            for k in 29:
                pts.append(c + Vector2.from_angle(-PI / 2.0 + TAU * frac * float(k) / 28.0) * r * 0.9)
            _overlay.draw_colored_polygon(pts, Color(0.02, 0.05, 0.12, 0.72 * a))
            _overlay.draw_string(font, c + Vector2(-20, 9), str(int(ceil(left))), HORIZONTAL_ALIGNMENT_CENTER, 40, 24, BONE)
        var label := str(SHORT_NAMES.get(id, info["name"]))
        _overlay.draw_string_outline(font, c + Vector2(-50, r + 12), label, HORIZONTAL_ALIGNMENT_CENTER, 100, 20, 5, Color(0, 0, 0, 0.9 * a))
        _overlay.draw_string(font, c + Vector2(-50, r + 12), label, HORIZONTAL_ALIGNMENT_CENTER, 100, 20, Color(BONE.r, BONE.g, BONE.b, a))
    if _deny_t > 0.0:
        var top := _power_center(3) + Vector2(-100, -r - 16)
        var text := "Ready in %ds" % int(ceil(_deny_left))
        _overlay.draw_string_outline(font, top, text, HORIZONTAL_ALIGNMENT_CENTER, 200, 24, 6, Color.BLACK)
        _overlay.draw_string(font, top, text, HORIZONTAL_ALIGNMENT_CENTER, 200, 24, Color(1.0, 0.8, 0.2))