class_name Projectile
extends Node2D
## Explosive shells. Moves by raycast and explodes on contact.

const MASK := 1 | 2 | 4

var velocity := Vector2.ZERO
var radius := 150.0
var damage := 80.0
var life := 6.0
var art := "rocket"
var _smoke_t := 0.0
var color := Color("#ff8a2a")
var shooter: CollisionObject2D


static func explode_at(node: Node2D, pos: Vector2, blast_radius: float, dmg: float, attacker: Node = null) -> void:
    Blast.spawn(node.get_parent(), pos, blast_radius)
    AudioManager.play("explosion", pos)
    ScreenShake.explosion(pos, blast_radius)
    var query := PhysicsShapeQueryParameters2D.new()
    var circle := CircleShape2D.new()
    circle.radius = blast_radius
    query.shape = circle
    query.transform = Transform2D(0.0, pos)
    query.collision_mask = 2 | 4
    var hits := node.get_world_2d().direct_space_state.intersect_shape(query, 32)
    for h in hits:
        var c = h.collider
        if c == null:
            continue
        var dist: float = c.global_position.distance_to(pos)
        var falloff := clampf(1.0 - dist / blast_radius, 0.2, 1.0)
        var away: Vector2 = (c.global_position - pos).normalized()
        if c.has_method("take_damage"):
            c.take_damage(dmg * falloff, pos, away, attacker)
        if c.has_method("apply_impulse"):
            c.apply_impulse((away + Vector2(0, -0.4)) * 800.0 * falloff)


func _physics_process(delta: float) -> void:
    life -= delta
    if life <= 0.0:
        queue_free()
        return
    var from := global_position
    var to := from + velocity * delta
    var query := PhysicsRayQueryParameters2D.create(from, to, MASK)
    query.hit_from_inside = true
    if shooter:
        query.exclude = [shooter.get_rid()]
    var hit := get_world_2d().direct_space_state.intersect_ray(query)
    if hit.is_empty():
        global_position = to
    else:
        global_position = hit.position
        _explode()
        return
    rotation = velocity.angle()
    if art == "rpg_rocket":
        _smoke_t -= delta
        if _smoke_t <= 0.0:
            _smoke_t = 0.04
            Puff.spawn(get_parent(), global_position - velocity.normalized() * 30.0)
    queue_redraw()


func _explode() -> void:
    Projectile.explode_at(self, global_position, radius, damage, shooter)
    queue_free()


func _draw() -> void:
    var tex := SpriteKit.projectile(art)
    if tex != null:
        var width := 52.0 if art == "rpg_rocket" else 28.0
        var sz := Vector2(width, width * float(tex.get_height()) / float(tex.get_width()))
        draw_texture_rect(tex, Rect2(-sz * 0.5, sz), false)
    else:
        draw_rect(Rect2(-14, -3, 20, 6), color)
        draw_rect(Rect2(-14, -3, 20, 6), Color(0, 0, 0, 0.85), false, 2.0)
