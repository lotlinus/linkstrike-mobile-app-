class_name Spark
extends Node2D
## Tiny one-shot effect: a few short rays that fade out (muzzle flash, bullet impact).

var life := 0.14
var color := Color(1, 0.85, 0.4)
var length := 12.0
var rays := 4
var _t := 0.0
var _rot := 0.0


static func burst(parent: Node, pos: Vector2, col: Color, length_px: float, ray_count: int) -> void:
    if SaveData.fx() < 1.0 and randf() > SaveData.fx():
        return
    var s := Spark.new()
    s.color = col
    s.length = length_px
    s.rays = ray_count
    parent.add_child(s)
    s.global_position = pos


func _ready() -> void:
    _rot = randf() * TAU


func _process(delta: float) -> void:
    _t += delta
    if _t >= life:
        queue_free()
    else:
        queue_redraw()


func _draw() -> void:
    var k := 1.0 - _t / life
    for i in rays:
        var a := _rot + TAU * float(i) / float(rays)
        var tip := Vector2.from_angle(a) * length * (0.4 + 0.6 * k)
        draw_line(Vector2.ZERO, tip, Color(color, k), 2.0)
