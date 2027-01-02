class_name Elevator
extends AnimatableBody2D
## A lift that rides up and down a shaft on a loop and carries whoever stands on it.
## The platform is one-way: jetpacks pass up through it from below, nobody gets crushed.
## `position` = top surface at the lowest stop; `y_top` = top surface at the highest stop.

const SIZE := Vector2(144.0, 18.0)
const MOVE := 6.5          # seconds for one trip
const PAUSE := 2.0         # seconds waiting at each end

var y_top := 0.0
var phase := 0.0           # seconds, so lifts don't all move together
var _y_low := 0.0
var _ceiling := 0.0        # where the cables are anchored (world y)
var _moving := false
var _style: StyleBoxFlat


func _ready() -> void:
    _y_low = position.y
    _ceiling = y_top - 320.0
    collision_layer = 1
    collision_mask = 0
    z_index = -2
    sync_to_physics = true
    var shape := CollisionShape2D.new()
    var rect := RectangleShape2D.new()
    rect.size = SIZE
    shape.shape = rect
    shape.position = Vector2(0.0, SIZE.y * 0.5)
    shape.one_way_collision = true
    shape.one_way_collision_margin = 10.0
    add_child(shape)


func _height_at(t: float) -> float:
    ## 0 = bottom, 1 = top, with a pause at both ends and eased starts and stops.
    var cycle := 2.0 * (MOVE + PAUSE)
    var u := fposmod(t, cycle)
    if u < PAUSE:
        _moving = false
        return 0.0
    u -= PAUSE
    if u < MOVE:
        _moving = true
        return smoothstep(0.0, 1.0, u / MOVE)
    u -= MOVE
    if u < PAUSE:
        _moving = false
        return 1.0
    u -= PAUSE
    _moving = true
    return 1.0 - smoothstep(0.0, 1.0, u / MOVE)


func _physics_process(_delta: float) -> void:
    var t := float(Time.get_ticks_msec() - Shutter.epoch_ms) / 1000.0 + phase
    position.y = lerpf(_y_low, y_top, _height_at(t))
    queue_redraw()


func _draw() -> void:
    # cables up to the shaft ceiling
    var cable := Color("#3a4a63")
    var up := _ceiling - global_position.y
    draw_line(Vector2(-52.0, 0.0), Vector2(-52.0, up), cable, 3.0)
    draw_line(Vector2(52.0, 0.0), Vector2(52.0, up), cable, 3.0)
    # body
    if _style == null:
        _style = StyleBoxFlat.new()
        _style.bg_color = UIKit.GUNMETAL
        _style.border_color = UIKit.MIDNIGHT
        _style.set_border_width_all(3)
        _style.set_corner_radius_all(9)
    draw_style_box(_style, Rect2(-SIZE.x * 0.5, 0.0, SIZE.x, SIZE.y))
    # top light strip, brighter while moving
    var strip := UIKit.ICE
    strip.a = 0.95 if _moving else 0.45
    draw_rect(Rect2(-50.0, 4.0, 100.0, 3.0), strip)
    # end lights
    var warn := UIKit.RED
    warn.a = (0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.012)) if _moving else 0.35
    draw_circle(Vector2(-62.0, 9.0), 3.5, warn)
    draw_circle(Vector2(62.0, 9.0), 3.5, warn)
    # hazard ticks under the edge
    for i in 6:
        var x := -48.0 + float(i) * 19.0
        draw_rect(Rect2(x, 11.0, 9.0, 3.0), Color("#FF9A1F", 0.8))
