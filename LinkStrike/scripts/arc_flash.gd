class_name ArcFlash
extends Node2D
## A short jagged lightning line between two points (the jump of a chain bolt).

var a := Vector2.ZERO
var b := Vector2.ZERO
var color := Color("#55B9E8")
var _t := 0.0
var _pts := PackedVector2Array()


static func spawn(parent: Node, from: Vector2, to: Vector2, col: Color) -> void:
    var f := ArcFlash.new()
    f.a = from
    f.b = to
    f.color = col
    parent.add_child(f)
    f.global_position = Vector2.ZERO
    f._build()


func _build() -> void:
    var dir := b - a
    var n := maxi(3, int(dir.length() / 24.0))
    _pts = PackedVector2Array()
    for i in n + 1:
        var p := a + dir * (float(i) / float(n))
        if i > 0 and i < n:
            p += dir.orthogonal().normalized() * randf_range(-10.0, 10.0)
        _pts.append(p)
    queue_redraw()


func _process(delta: float) -> void:
    _t += delta
    if _t > 0.14:
        queue_free()


func _draw() -> void:
    if _pts.size() < 2:
        return
    var k := 1.0 - _t / 0.14
    draw_polyline(_pts, Color(color, 0.4 * k), 8.0)
    draw_polyline(_pts, Color(color.lightened(0.4), k), 3.0)
    draw_polyline(_pts, Color(1, 1, 1, k), 1.2)
