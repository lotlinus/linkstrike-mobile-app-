class_name Tutorial
extends CanvasLayer
## The training match coach: one prompt at a time, with a pulsing ring on the control to use.
## Every step moves on by itself after a while, so nobody gets stuck. Nothing is recorded.

signal done

const STEPS := [
    {"id": "move", "title": "MOVE", "goal": 1.5,
        "text": "Drag the left stick to run. Push up to fly, let go to hover, pull down to drop."},
    {"id": "aim", "title": "AIM", "goal": 1.0,
        "text": "Drag the right stick to aim. Your gun follows your thumb."},
    {"id": "fire", "title": "FIRE", "goal": 3.0,
        "text": "Push the aim stick further to shoot. Find the bot and hit it 3 times!"},
    {"id": "power", "title": "POWER UPS", "goal": 1.0,
        "text": "Tap a power button next to the aim stick. Each one has a cooldown."},
    {"id": "medkit", "title": "MEDKIT", "goal": 1.0,
        "text": "You're hurt! Follow the green marker and walk over the medkit."},
    {"id": "goal", "title": "HOW TO WIN", "goal": 1.0, "text": ""},
]

var main: Node
var step := -1
var progress := 0.0
var _pause := 1.0
var _head: Label
var _body: Label
var _ring: Control
var _skip: Button
var _next_btn: Button


func setup(match_scene: Node) -> void:
    main = match_scene
    layer = 12
    _ring = Control.new()
    _ring.set_anchors_preset(Control.PRESET_FULL_RECT)
    _ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _ring.draw.connect(_draw_ring)
    add_child(_ring)
    var box := PanelContainer.new()
    box.mouse_filter = Control.MOUSE_FILTER_IGNORE
    box.set_anchors_preset(Control.PRESET_CENTER_TOP)
    box.grow_horizontal = Control.GROW_DIRECTION_BOTH
    box.offset_top = 134.0
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.06, 0.1, 0.18, 0.88)
    style.set_corner_radius_all(14)
    style.set_content_margin_all(14)
    box.add_theme_stylebox_override("panel", style)
    add_child(box)
    var col := VBoxContainer.new()
    box.add_child(col)
    _head = Label.new()
    _head.add_theme_font_size_override("font_size", 26)
    _head.add_theme_color_override("font_color", UIKit.ICE)
    col.add_child(_head)
    _body = Label.new()
    _body.add_theme_font_size_override("font_size", 20)
    _body.custom_minimum_size = Vector2(620, 56)
    _body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    col.add_child(_body)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 16)
    col.add_child(row)
    _next_btn = _button(row, "SKIP STEP", _finish_step)
    _skip = _button(row, "SKIP TRAINING", func(): done.emit())
    _say("TRAINING", "Get ready. Nothing here counts towards your stats.")
    main.controls.power_pressed.connect(func(_slot: int): _note("power"))
    main.player.hit_dealt.connect(func(_killed: bool): _note("fire"))


func _button(row: Control, text: String, action: Callable) -> Button:
    var b := Button.new()
    b.text = text
    b.custom_minimum_size = Vector2(200, 50)
    b.pressed.connect(action)
    row.add_child(b)
    return b


func _finish_step() -> void:
    if _pause > 0.0 or step >= STEPS.size():
        return
    _say("NICE!" if progress >= float(STEPS[step]["goal"]) else "NO WORRIES", "Next one...")
    _pause = 1.0


func _say(head: String, body: String) -> void:
    _head.text = head
    var text := body
    if main.controls.left_handed:
        text = text.replace("left stick", "move stick").replace("right stick", "aim stick")
    _body.text = text


func _id() -> String:
    return "" if step < 0 or step >= STEPS.size() else str(STEPS[step]["id"])


func _note(kind: String) -> void:
    if _pause <= 0.0 and kind == _id():
        progress += 1.0


func _process(delta: float) -> void:
    var me: Player = main.player
    var id := _id()
    if me.alive and id != "medkit":
        me.heal(20.0 * delta)
    _ring.queue_redraw()
    if not main.mm.running or step >= STEPS.size():
        return
    if _pause > 0.0:
        _pause -= delta
        if _pause <= 0.0:
            _next()
        return
    match id:
        "move":
            if main.controls.move_vec.length() > 0.3:
                progress += delta
        "aim":
            if main.controls.aim_vec.length() > 0.05:
                progress += delta
        "medkit":
            if me.alive and me.hp >= 99.0:
                _injure()            # respawned: hurt again so there is something to heal
            elif me.alive and me.hp >= 60.0:
                progress = 1.0
    if progress >= float(STEPS[step]["goal"]):
        _finish_step()


func _injure() -> void:
    var me: Player = main.player
    me.hp = 25.0
    me.health_changed.emit(me.hp, Player.HP_MAX)
    me.queue_redraw()


func _next() -> void:
    step += 1
    progress = 0.0
    if step >= STEPS.size():
        _say("YOU'RE READY!", "Tap DONE to go back to the menu and start a match.")
        _next_btn.visible = false
        _skip.text = "DONE"
        return
    var s: Dictionary = STEPS[step]
    var text := str(s["text"])
    if _id() == "medkit":
        _injure()
    elif _id() == "goal":
        var kills := MatchConfig.kill_limit_dm
        text = "First to %d kills wins the Deathmatch." % kills if kills > 0 else "Most kills when time runs out wins."
        _next_btn.text = "GOT IT"
    _say("%d / %d   %s" % [step + 1, STEPS.size(), s["title"]], text)


## Ring the nearest medkit, or point to it from the screen edge.
func _mark_medkit() -> void:
    var best: Node2D
    for pk in get_tree().get_nodes_in_group("pickups"):
        if pk.current_item == "health" and (best == null or pk.position.distance_to(main.player.position) < best.position.distance_to(main.player.position)):
            best = pk
    if best == null:
        return
    var screen := _ring.size
    var at: Vector2 = best.get_global_transform_with_canvas().origin
    var green := Color(0.4, 1.0, 0.4)
    if Rect2(Vector2.ZERO, screen).grow(-40.0).has_point(at):
        _ring.draw_arc(at, 40.0 + 6.0 * sin(Time.get_ticks_msec() / 160.0), 0.0, TAU, 32, green, 5.0)
    else:
        var dir := (at - screen * 0.5).normalized()
        var tip := at.clamp(Vector2(60, 60), screen - Vector2(60, 60))
        var side := dir.orthogonal() * 18.0
        _ring.draw_colored_polygon(PackedVector2Array([tip + dir * 26.0, tip + side, tip - side]), green)


func _draw_ring() -> void:
    if _pause > 0.0:
        return
    var c: TouchControls = main.controls
    if _id() == "medkit":
        _mark_medkit()
    var at := Vector2.INF
    var radius := 0.0
    match _id():
        "move":
            at = c._move_home()
            radius = 135.0 * c.stick_scale
        "aim", "fire":
            at = c._aim_home()
            radius = 135.0 * c.stick_scale
        "power":
            at = c._power_center(0)
            radius = 52.0 * c.btn_scale
    if at != Vector2.INF:
        var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 160.0)
        _ring.draw_arc(at, radius + 8.0 * pulse, 0.0, TAU, 48, Color(1.0, 0.8, 0.2, 0.6 + 0.4 * pulse), 6.0)
