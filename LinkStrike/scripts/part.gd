class_name Part
extends Node2D
## One body-part layer. Draws a flat placeholder until a texture is assigned.
## Later: assign a greyscale texture and the colour below tints it in-game.

@export var part_size := Vector2(20, 20)
## The point inside the part (from its top-left) that sits on this node's position.
@export var pivot_offset := Vector2.ZERO
@export var texture: Texture2D

var color := Color.WHITE:
    set(value):
        color = value
        queue_redraw()


func _draw() -> void:
    var rect := Rect2(-pivot_offset, part_size)
    if texture:
        draw_texture_rect(texture, rect, false, color)
    else:
        draw_rect(rect, color)
        draw_rect(rect, Color(0, 0, 0, 0.85), false, 2.0)
