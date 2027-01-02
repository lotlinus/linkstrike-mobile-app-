class_name Bullet
extends Node2D
## Fast bullet. Moves by raycast each physics frame, so it never tunnels through walls.
## Fighters are also checked with a sweep against their body, so a bullet can't slip through
## one that is moving, overlapping the muzzle, or standing right in front of the gun.

const MASK := 1 | 2 | 4  # world + players + targets
const BODY_RADIUS := 16.0  # a little wider than the 14px collision capsule
const BODY_HALF_AXIS := 22.0

var velocity := Vector2.ZERO
var damage := 10.0
var base_speed := 0.0           # muzzle speed of the gun; damage follows current speed
const DRAG := 0.35              # fraction of speed lost per second (roughly)
var life := 0.6
var shooter: CollisionObject2D
var color := Color(1.0, 0.92, 0.55)
var pierce := 0                 # extra enemies this bolt can pass through
var pierce_falloff := 0.7
var knockback := 0.0
var chain_radius := 0.0         # >0: jumps to a second enemy this close to the first
var chain_mult := 0.6
var lifesteal := 0.0            # fraction of damage dealt that heals the shooter
var _ignore: Array[RID] = []    # enemies already pierced
var _hit_nodes: Array = []
var start_from := Vector2.INF   # first sweep starts here (the shooter's body) instead of at the muzzle


func setup(pos: Vector2, vel: Vector2, dmg: float, lifetime: float, from: CollisionObject2D) -> void:
    global_position = pos
    velocity = vel
    damage = dmg
    life = lifetime
    shooter = from
    rotation = vel.angle()


func _physics_process(delta: float) -> void:
    life -= delta
    if life <= 0.0:
        queue_free()
        return
    velocity *= exp(-DRAG * delta)
    var from := global_position
    if start_from != Vector2.INF:
        from = start_from
        start_from = Vector2.INF
    var to := global_position + velocity * delta

    var query := PhysicsRayQueryParameters2D.create(from, to, MASK)
    query.hit_from_inside = true
    var excluded: Array[RID] = _ignore.duplicate()
    if shooter:
        excluded.append(shooter.get_rid())
    query.exclude = excluded
    var hit := get_world_2d().direct_space_state.intersect_ray(query)

    # Sweep against every fighter's body and keep whichever thing is hit first.
    var best_target: Node = null
    var best_pos := Vector2.ZERO
    var best_dist := INF
    if not hit.is_empty():
        best_target = hit.collider
        best_pos = hit.position
        best_dist = from.distance_to(hit.position)
    for n in get_tree().get_nodes_in_group("fighters"):
        var f := n as Player
        if f == null or f == shooter or not f.alive or f in _hit_nodes:
            continue
        var c := f.global_position
        var pts := Geometry2D.get_closest_points_between_segments(
            from, to, c + Vector2(0.0, -BODY_HALF_AXIS), c + Vector2(0.0, BODY_HALF_AXIS))
        if pts[0].distance_to(pts[1]) <= BODY_RADIUS:
            var d := from.distance_to(pts[0])
            if d < best_dist:
                best_dist = d
                best_target = f
                best_pos = pts[0]

    if best_dist < INF:
        if best_target:
            _hit(best_target, best_pos)
        Spark.burst(get_parent(), best_pos, color.lightened(0.3), 9.0, 4)
        if pierce > 0 and best_target is Player:
            pierce -= 1
            damage *= pierce_falloff
            _hit_nodes.append(best_target)
            _ignore.append((best_target as Player).get_rid())
            global_position = to
            queue_redraw()
            return
        queue_free()
        return
    global_position = to
    queue_redraw()


## Damage plus the weapon's special effects: knockback, life steal and the chain jump.
func _hit(target: Node, pos: Vector2) -> void:
    if not target.has_method("take_damage"):
        return
    var dir := velocity.normalized()
    var momentum := clampf(velocity.length() / base_speed, 0.8, 1.25) if base_speed > 0.0 else 1.0
    var victim := target as Player
    var before := victim.hp if victim != null else 0.0
    target.take_damage(damage * momentum, pos, dir, shooter)
    AudioManager.play("hit", pos, -4.0)
    if victim == null:
        return
    var dealt := before - victim.hp
    if knockback > 0.0 and dealt > 0.0:
        victim.velocity += dir * knockback + Vector2(0.0, -40.0)
    var me := shooter as Player
    if lifesteal > 0.0 and dealt > 0.0 and me != null and me.alive:
        me.hp = minf(Player.HP_MAX, me.hp + dealt * lifesteal)
        me.health_changed.emit(me.hp, Player.HP_MAX)
    if chain_radius > 0.0 and dealt > 0.0:
        _chain(victim, pos)


func _chain(first: Player, from: Vector2) -> void:
    var best: Player = null
    var best_d := chain_radius
    for n in get_tree().get_nodes_in_group("fighters"):
        var f := n as Player
        if f == null or f == first or f == shooter or not f.alive or f.invuln > 0.0:
            continue
        if shooter is Player and (shooter as Player).team >= 0 and f.team == (shooter as Player).team:
            continue
        var d := from.distance_to(f.global_position)
        if d < best_d:
            best_d = d
            best = f
    if best == null:
        return
    var spot := best.global_position + Vector2(0.0, -8.0)
    ArcFlash.spawn(get_parent(), from, spot, color)
    best.take_damage(damage * chain_mult, spot, (spot - from).normalized(), shooter)
    if lifesteal <= 0.0:
        Spark.burst(get_parent(), spot, color.lightened(0.3), 10.0, 5)


func _draw() -> void:
    draw_line(Vector2(-22, 0), Vector2.ZERO, Color(color, 0.45), 6.0)
    draw_line(Vector2(-18, 0), Vector2.ZERO, color, 3.0)
    draw_line(Vector2(-10, 0), Vector2.ZERO, Color(1, 1, 1, 0.9), 1.5)
