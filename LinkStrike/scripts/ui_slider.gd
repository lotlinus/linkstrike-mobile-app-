class_name UISlider
extends Control
## Touch slider in the game's look: dark track, orange fill, round cyan-centred knob.
## value is 0..1. With `notches` > 0 it snaps to that many steps (value 0, 1/(n-1), ... 1).

signal value_changed(v: float)
signal released

const ORANGE := Color("#55B9E8")
const CYAN := Color("#59e0ff")

var value := 0.5:
    set(v):
        value = clampf(v, 0.0, 1.0)
        queue_redraw()
var notches := 0
var _drag := false


static func make(width: float, start: float, steps := 0) -> UISlider:
    var s := UISlider.new()
    s.custom_minimum_size = Vector2(width, 56.0)
    s.size = Vector2(width, 56.0)
    s.notches = steps
    s.value = start
    return s


func _gui_input(event: InputEvent) -> void:
    if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        _drag = event.pressed
        if event.pressed:
            _set_from(event.position.x)
        else:
            released.emit()
    elif event is InputEventMouseMotion and _drag:
        _set_from(event.position.x)


func _set_from(x: float) -> void:
    var t := clampf((x - 22.0) / maxf(size.x - 44.0, 1.0), 0.0, 1.0)
    if notches > 1:
        t = roundf(t * float(notches - 1)) / float(notches - 1)
    if not is_equal_approx(t, value):
        value = t
        value_changed.emit(value)


func _draw() -> void:
    var cy := size.y * 0.5
    var x0 := 22.0
    var x1 := size.x - 22.0
    var track := Rect2(x0 - 8.0, cy - 8.0, x1 - x0 + 16.0, 16.0)
    draw_rect(track.grow(2.0), Color("#0a1b42"))
    draw_rect(track, Color("#c5d2ea"))
    draw_rect(Rect2(track.position, Vector2(track.size.x, 4.0)), Color(1, 1, 1, 0.06))
    var kx := lerpf(x0, x1, value)
    if kx > x0:
        draw_rect(Rect2(x0 - 8.0, cy - 8.0, kx - x0 + 8.0, 16.0), ORANGE)
        draw_rect(Rect2(x0 - 8.0, cy - 8.0, kx - x0 + 8.0, 5.0), Color(1, 1, 1, 0.25))
    if notches > 1:
        for i in notches:
            var nx := lerpf(x0, x1, float(i) / float(notches - 1))
            draw_line(Vector2(nx, cy + 11.0), Vector2(nx, cy + 17.0), Color(0.04, 0.1, 0.26, 0.45), 2.0)
    draw_circle(Vector2(kx, cy), 19.0, Color("#0a1b42"))
    draw_circle(Vector2(kx, cy), 16.0, ORANGE)
    draw_arc(Vector2(kx, cy), 16.0, 0.0, TAU, 24, Color("#3894ff"), 2.0)
    draw_circle(Vector2(kx, cy), 7.0, CYAN)
