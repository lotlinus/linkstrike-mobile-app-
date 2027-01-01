class_name JetFlame
extends Node2D
## Placeholder jetpack flame. Flickers while active.

var active := false:
    set(value):
        active = value
        visible = value


func _ready() -> void:
    visible = active


func _process(_delta: float) -> void:
    if active:
        queue_redraw()


func _draw() -> void:
    var flame_len := randf_range(18.0, 34.0)
    draw_colored_polygon(PackedVector2Array([Vector2(-6, 0), Vector2(6, 0), Vector2(0, flame_len)]), Color("#ff7a1a"))
    draw_colored_polygon(PackedVector2Array([Vector2(-3, 0), Vector2(3, 0), Vector2(0, flame_len * 0.6)]), Color("#ffe08a"))
