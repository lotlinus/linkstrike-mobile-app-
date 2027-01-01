class_name VaseZone
extends Node2D
## Vase of Evil: cursed smoke that hurts enemies standing in it.

var radius := 200.0
var owner_player: Player
var _life := 5.0
var _tick := 0.2


static func spawn(world: Node, at: Vector2, r: float, user: Player) -> void:
    NetGame.emit_event(["vase", at, r, NetGame.id_of(user)])
    var z := VaseZone.new()
    z.position = at
    z.radius = r
    z.owner_player = user
    z.z_index = 6
    world.add_child(z)


func _physics_process(delta: float) -> void:
    _life -= delta
    if _life <= 0.0 or not is_instance_valid(owner_player):
        queue_free()
        return
    _tick -= delta
    if _tick <= 0.0:
        _tick = 0.5
        for n in get_tree().get_nodes_in_group("fighters"):
            var f := n as Player
            if f != null and f != owner_player and f.alive and f.global_position.distance_to(global_position) <= radius:
                PowerSet.hurt(f, 8.0, "vase", owner_player)
    queue_redraw()


func _draw() -> void:
    var fade := clampf(_life, 0.0, 1.0)
    var t := Time.get_ticks_msec() / 700.0
    draw_circle(Vector2.ZERO, radius, Color(0.62, 0.2, 0.95, 0.16 * fade))
    draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(0.78, 0.4, 1.0, 0.6 * fade), 3.0)
    for i in 8:
        var ph := t + float(i) * 1.7
        var at := Vector2(sin(ph * 1.3 + i) * radius * 0.6, -fposmod(ph, 1.0) * 90.0)
        draw_circle(at, 12.0 + 4.0 * sin(ph), Color(0.7, 0.3, 1.0, 0.35 * fade * (1.0 - fposmod(ph, 1.0))))
