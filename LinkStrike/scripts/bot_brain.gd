class_name BotBrain
extends Node
## Bot AI, ported from LinkStrike's bot.gd onto this game's movement and maps.
## Child of a Player. It writes move_vec / aim_vec like the touch controls do, and uses powers.
## Fly along a route to the nearest enemy; when one is in the clear, hold a good distance and
## shoot with some aim error.

# index = difficulty: 0 Easy, 1 Normal, 2 Hard
const DIFF := [
    {"err": 0.20, "react": 0.55, "strafe": 0.0, "speed": 0.8, "power": 0.3},
    {"err": 0.10, "react": 0.30, "strafe": 0.5, "speed": 1.0, "power": 0.6},
    {"err": 0.045, "react": 0.14, "strafe": 1.0, "speed": 1.0, "power": 0.9},
]
const VIEW_RANGE := 1400.0

var move_vec := Vector2.ZERO
var aim_vec := Vector2.ZERO
var difficulty := 1
var ghost := {}                  # a Ghost Card to imitate
var rookie := false              # gentler still, for a new player's first matches
## "balanced", "aggressive" (closes in), "sniper" (keeps far) or "camper" (waits).
var style := "balanced"

var me: Player
var d: Dictionary

var _target: Player
var _path := PackedVector2Array()
var _path_goal := Vector2.INF
var _path_t := 0.0
var _target_t := 0.0
var _noise := 0.0
var _noise_t := 0.0
var _seen_t := 0.0
var _los_t := 0.0
var _aim := 0.0
var _stuck := 0.0
var _check_t := 0.0
var _last_pos := Vector2.ZERO
var _wander := Vector2.INF
var _wander_t := 0.0
var _strafe_dir := 1.0
var _strafe_t := 0.0
var _power_t := 2.0


func _ready() -> void:
    me = get_parent() as Player
    d = DIFF[clampi(difficulty, 0, DIFF.size() - 1)]
    if not ghost.is_empty():
        d = Ghost.brain_settings(ghost)
    elif rookie:
        d = {"err": 0.3, "react": 0.8, "strafe": 0.0, "speed": 0.65, "power": 0.1}
    _target_t = randf() * 0.35   # so bots don't all think on the same frame


func _physics_process(delta: float) -> void:
    move_vec = Vector2.ZERO
    if me == null or not me.alive or not me.input_enabled:
        aim_vec = Vector2.ZERO
        _path = PackedVector2Array()
        return
    _target_t -= delta
    _path_t -= delta
    _noise_t -= delta
    _strafe_t -= delta
    _check_t -= delta
    _wander_t -= delta
    _use_powers(delta)

    # --- target: nearest enemy, enemies in the clear count double
    if _target_t <= 0.0:
        _target_t = 0.35
        _target = _find_target()
    if _target != null and not _target.alive:
        _target = null

    var pos := me.global_position
    var sees := false
    var body := false
    var dist := INF
    var w := me.current_weapon()
    var reach := 900.0 if w.kind == WeaponData.Kind.PROJECTILE else minf(w.bullet_speed * w.bullet_life * 0.8, VIEW_RANGE)
    if _target != null:
        var tpos := _target.global_position
        dist = pos.distance_to(tpos)
        sees = dist <= VIEW_RANGE and _clear(pos, tpos)
        body = sees and _clear(pos + Vector2(0, -28), tpos + Vector2(0, -28)) and _clear(pos + Vector2(0, 28), tpos + Vector2(0, 28))
    _los_t = 0.5 if body else _los_t - delta
    var engaged := _target != null and _los_t > 0.0 and dist < reach

    # --- aim: limited turn rate, plus noise that depends on the difficulty
    var err: float = d["err"]
    if _noise_t <= 0.0:
        _noise_t = 0.22
        _noise = randfn(0.0, err)
    var want := _aim
    if _target != null:
        var lead := 0.0
        if err < 0.15:
            var speed := w.projectile_speed if w.kind == WeaponData.Kind.PROJECTILE else w.bullet_speed
            lead = minf(0.5, dist / maxf(400.0, speed)) * 0.8
        var at := _target.global_position + Vector2(_target.velocity.x, _target.velocity.y * 0.5) * lead + Vector2(0, -8)
        want = (at - pos).angle() + _noise
    var turn := angle_difference(_aim, want)
    _aim += clampf(turn, -9.0 * delta, 9.0 * delta)
    if sees and dist < reach:
        _seen_t += delta
    elif not engaged:
        _seen_t = 0.0
    var fire := sees and dist < reach and _seen_t > float(d["react"]) and absf(turn) < 0.25
    # A stick pushed past 35% fires, so 0.2 means "aim but hold fire".
    aim_vec = Vector2.ZERO if _target == null else Vector2.from_angle(_aim) * (1.0 if fire else 0.2)

    # --- where to go
    var goal := Vector2.INF
    if me.hp < 45.0:
        goal = _nearest_medkit()
    var direct := goal == Vector2.INF and engaged
    if direct:
        var dx := _target.global_position.x - pos.x
        var pref := minf(reach * 0.55, 600.0)
        if style == "aggressive":
            pref *= 0.6
        elif style == "sniper":
            pref = minf(pref * 1.5, reach * 0.85)
        if _strafe_t <= 0.0:
            _strafe_t = randf_range(0.6, 1.6)
            _strafe_dir = -1.0 if randf() < 0.5 else 1.0
        if absf(dx) > pref:
            move_vec.x = signf(dx)
        elif absf(dx) < pref * 0.4:
            move_vec.x = -signf(dx) * 0.7
        else:
            move_vec.x = _strafe_dir * 0.6 * float(d["strafe"])
        _fly_to(_target.global_position.y)
    else:
        if goal == Vector2.INF and _target != null and not (style == "camper" and dist > 900.0):
            goal = _target.global_position
        if _wander_t > 0.0 and _wander != Vector2.INF:
            goal = _wander
        if goal != Vector2.INF:
            _follow_path(goal)
    # full run is 75% stick; harder bots don't hold back
    move_vec.x *= 0.75 * float(d["speed"])
    if absf(move_vec.x) > 0.1 and me.is_on_wall():
        move_vec.y = -1.0

    # --- stuck: pushing but not moving, so head for a random spawn point for a few seconds
    if _check_t <= 0.0:
        _check_t = 0.5
        var moved := pos.distance_to(_last_pos)
        _last_pos = pos
        if move_vec.length() > 0.2 and moved < 20.0:
            _stuck += 0.5
        else:
            _stuck = 0.0
        if _stuck >= 1.5:
            _stuck = 0.0
            var spawns: Array = MapLoader.current.spawns["free"]
            if not spawns.is_empty():
                _wander = spawns.pick_random() - Vector2(0.0, 38.0)
                _wander_t = 5.0
                _path = PackedVector2Array()


func _find_target() -> Player:
    var best: Player = null
    var best_d := INF
    for n in get_tree().get_nodes_in_group("fighters"):
        var f := n as Player
        if f == null or not me.powers.is_enemy(f):
            continue
        var dist := me.global_position.distance_to(f.global_position)
        if _clear(me.global_position, f.global_position):
            dist *= 0.5
        if dist < best_d:
            best_d = dist
            best = f
    return best


func _clear(from: Vector2, to: Vector2) -> bool:
    var q := PhysicsRayQueryParameters2D.create(from, to, 1)
    return me.get_world_2d().direct_space_state.intersect_ray(q).is_empty()


func _nearest_medkit() -> Vector2:
    var best := Vector2.INF
    var best_d := INF
    for n in get_tree().get_nodes_in_group("pickups"):
        var pk := n as Pickup
        if pk == null or pk.current_item != "health":
            continue
        var dist := me.global_position.distance_to(pk.global_position)
        if dist < best_d:
            best_d = dist
            best = pk.global_position
    return best


## Jetpack while we are (or are about to be) below the height we want.
func _fly_to(y: float) -> void:
    if me.global_position.y + me.velocity.y * 0.16 > y + 4.0:
        move_vec.y = -1.0


func _follow_path(goal: Vector2) -> void:
    var pos := me.global_position
    if _path.is_empty() or _path_t <= 0.0 or goal.distance_to(_path_goal) > 120.0:
        _path_t = 0.5 + randf() * 0.2
        _path_goal = goal
        _path = MapLoader.current.nav_path(pos, goal)
        if _path.size() > 1:
            _path.remove_at(0)
    while _path.size() > 1 and absf(_path[0].x - pos.x) < 40.0 and absf(_path[0].y - pos.y) < 56.0:
        _path.remove_at(0)
    var next := goal if _path.is_empty() else _path[0]
    var dx := next.x - pos.x
    move_vec.x = clampf(dx / 40.0, -1.0, 1.0) if absf(dx) > 10.0 else 0.0
    _fly_to(next.y)


## Bots use a power when the situation fits; how often depends on the difficulty.
func _use_powers(delta: float) -> void:
    _power_t -= delta
    var p := me.powers
    if _power_t > 0.0 or p.picks.is_empty() or p.frozen > 0.0 or p.nap > 0.0:
        return
    _power_t = 0.5 + randf() * 0.6
    var foe := _find_target()
    var dist := INF
    var seen := false
    if foe != null:
        dist = me.global_position.distance_to(foe.global_position)
        seen = _clear(me.global_position, foe.global_position)
    var has := foe != null
    for slot in p.picks.size():
        if float(p.cooldowns[slot]) > 0.0:
            continue
        var use := false
        var id := str(p.picks[slot])
        match id:
            "laser": use = seen and dist < 1000.0
            "thunder", "fox", "catalyst", "fury": use = has and dist < 900.0 and seen
            "gravity", "freeze", "noise", "heart": use = has and dist < 400.0
            "vase": use = has and dist < 260.0
            "shield", "armour", "mirror": use = has and dist < 800.0 and me.hp < 60.0
            "rewind", "teleport": use = has and dist < 700.0 and me.hp < 40.0
            "sack", "pot": use = me.hp < 55.0
            "nap": use = me.hp < 40.0 and (not has or dist > 800.0)
            "dogtags": use = has and dist < 700.0 and me.hp < 60.0
            "venomblades", "riotfist": use = seen and dist < 350.0
            "hijack", "glitchcore": use = has and dist < 800.0
            "ghostcloak": use = seen and dist > 330.0 and dist < 1100.0
        if use and randf() < float(d["power"]):
            if id == "laser" or id == "venomblades" or id == "riotfist":
                me.aim_dir = (foe.global_position - me.global_position).normalized()
                me.aiming = true
            elif id == "teleport" or id == "rewind":
                me.aim_dir = (me.global_position - foe.global_position).normalized()   # escape
                me.aiming = true
            if p.use(slot):
                return
