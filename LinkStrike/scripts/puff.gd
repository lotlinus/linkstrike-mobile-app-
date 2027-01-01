class_name Puff
extends Node2D
## Little smoke puff, used for the jetpack trail.

var life := 0.45
var _t := 0.0
var _drift := Vector2.ZERO


static func spawn(parent: Node, pos: Vector2) -> void:
    if SaveData.fx() < 1.0 and randf() > SaveData.fx():
        return
    var p := Puff.new()
    parent.add_child(p)
    p.global_position = pos


func _ready() -> void:
    _drift = Vector2(randf_range(-30.0, 30.0), randf_range(30.0, 70.0))


func _process(delta: float) -> void:
    _t += delta
    if _t >= life:
        queue_free()
        return
    position += _drift * delta
    queue_redraw()


func _draw() -> void:
    var k := _t / life
    var tex := SpriteKit.fx("puff_%d" % mini(int(k * 3.0), 2))
    if tex != null:
        var side := 10.0 + 16.0 * k
        draw_texture_rect(tex, Rect2(-side * 0.5, -side * 0.5, side, side), false, Color(1, 1, 1, 0.75 * (1.0 - k)))
        return
    draw_circle(Vector2.ZERO, 5.0 + 9.0 * k, Color(0.85, 0.85, 0.85, 0.4 * (1.0 - k)))
