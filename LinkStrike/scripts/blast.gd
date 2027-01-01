class_name Blast
extends Node2D
## Expanding explosion ring (visual only; damage is done by Projectile.explode_at).

var radius := 100.0
var life := 0.32
var _t := 0.0


static func spawn(parent: Node, pos: Vector2, r: float) -> void:
    var b := Blast.new()
    b.radius = r
    if r >= 70.0 and SpriteKit.fx("boom_0") != null:
        b.life = 0.6                       # real explosions play the 8 frames
    parent.add_child(b)
    b.global_position = pos


func _process(delta: float) -> void:
    _t += delta
    if _t >= life:
        queue_free()
    else:
        queue_redraw()


func _draw() -> void:
    var k := _t / life
    if radius >= 70.0 and SpriteKit.fx("boom_0") != null:
        var tex := SpriteKit.fx("boom_%d" % mini(int(k * 8.0), 7))
        var side := radius * 2.5
        draw_texture_rect(tex, Rect2(-side * 0.5, -side * 0.5, side, side), false)
        return
    var r := radius * (0.3 + 0.7 * k)
    draw_circle(Vector2.ZERO, r, Color(1.0, 0.55, 0.15, 0.55 * (1.0 - k)))
    draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(1.0, 0.9, 0.5, 0.9 * (1.0 - k)), 4.0)
