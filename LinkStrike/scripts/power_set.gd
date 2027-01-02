class_name PowerSet
extends Node
## One fighter's powers: the picks, their cooldowns, the effects, and every timed status
## (frozen, shield, poison ...). A child of Player, which calls tick() each physics frame.

const SCALE := 1.35            # LinkStrike's distances, stretched to this game's bigger levels
const START_COOLDOWN := 4.0
const ARMOUR_POINTS := 60.0

var me: Player
var picks: Array = []          # power ids, at most Powers.MAX_PICKS
var cooldowns: Array = []

# timed statuses, in seconds left
var frozen := 0.0
var stun := 0.0
var nap := 0.0
var heavy := 0.0
var slow := 0.0
var scramble := 0.0
var shield := 0.0
var mirror := 0.0
var armour_t := 0.0
var dmg_t := 0.0
var laststand := 0.0
var ghost := 0.0
var crit_t := 0.0
var venom := 0.0
var hot := 0.0
var fox_t := 0.0

var armour := 0.0
var dmg_mult := 1.0
var _venom_by: Player
var _venom_tick := 0.0
var _history: Array = []       # [position, hp] every 0.1 s, about 3 s, for Time Reverse
var _history_t := 0.0
var _queued := -1


func _init(owner_player: Player, chosen: Array) -> void:
    me = owner_player
    picks = Powers.clean(chosen)
    cooldowns.resize(picks.size())
    cooldowns.fill(START_COOLDOWN)


func can_act() -> bool:
    return frozen <= 0.0 and stun <= 0.0 and nap <= 0.0


func speed_mult() -> float:
    return 0.4 if slow > 0.0 else 1.0


## Ask for a power from a button; it goes off on the next physics frame.
func request(slot: int) -> void:
    _queued = slot


func use(slot: int) -> bool:
    if slot < 0 or slot >= picks.size() or cooldowns[slot] > 0.0:
        return false
    if not me.alive or not me.input_enabled or frozen > 0.0 or nap > 0.0:
        return false
    var id := str(picks[slot])
    var at := me.global_position
    if not _effect(id):
        return false
    var info := Powers.info(id)
    cooldowns[slot] = float(info["cd"])
    me.invuln = 0.0 if id != "rewind" and id != "glitchcore" else me.invuln
    AudioManager.play(str(info["sound"]), at)
    NetGame.emit_event(["used", NetGame.id_of(me), id])
    PowerFx.icon_pop(me, id)
    return true


func tick(delta: float) -> void:
    for i in cooldowns.size():
        cooldowns[i] = maxf(0.0, float(cooldowns[i]) - delta)
    if _queued >= 0:
        use(_queued)
        _queued = -1
    frozen = maxf(0.0, frozen - delta)
    stun = maxf(0.0, stun - delta)
    heavy = maxf(0.0, heavy - delta)
    slow = maxf(0.0, slow - delta)
    scramble = maxf(0.0, scramble - delta)
    shield = maxf(0.0, shield - delta)
    mirror = maxf(0.0, mirror - delta)
    laststand = maxf(0.0, laststand - delta)
    ghost = maxf(0.0, ghost - delta)
    crit_t = maxf(0.0, crit_t - delta)
    if armour_t > 0.0:
        armour_t -= delta
        if armour_t <= 0.0:
            armour = 0.0
    if dmg_t > 0.0:
        dmg_t -= delta
        if dmg_t <= 0.0:
            dmg_mult = 1.0
    if nap > 0.0:
        nap = maxf(0.0, nap - delta)
        me.heal(25.0 * delta)
    if hot > 0.0:
        hot = maxf(0.0, hot - delta)
        me.heal(15.0 * delta)
    if fox_t > 0.0:
        fox_t -= delta
        if fox_t <= 0.0:
            me.equip(me.loadout_id)
    _history_t -= delta
    if _history_t <= 0.0:
        _history_t = 0.1
        _history.append([me.global_position, me.hp])
        if _history.size() > 30:
            _history.pop_front()
    if venom > 0.0:
        venom = maxf(0.0, venom - delta)
        _venom_tick -= delta
        if _venom_tick <= 0.0:
            _venom_tick = 0.5
            hurt(me, 2.0, "venomblades", _venom_by if is_instance_valid(_venom_by) else null)


## Death and respawn wipe every status. Cooldowns carry on.
func clear() -> void:
    frozen = 0.0
    stun = 0.0
    nap = 0.0
    heavy = 0.0
    slow = 0.0
    scramble = 0.0
    shield = 0.0
    mirror = 0.0
    armour = 0.0
    armour_t = 0.0
    dmg_t = 0.0
    dmg_mult = 1.0
    laststand = 0.0
    ghost = 0.0
    crit_t = 0.0
    venom = 0.0
    hot = 0.0
    fox_t = 0.0
    _queued = -1
    _history.clear()


## Damage done by a power, so the kill feed can name it.
static func hurt(victim: Player, amount: float, id: String, attacker: Player) -> void:
    victim.pending_cause = id
    victim.take_damage(amount, victim.global_position, Vector2.ZERO, attacker)
    victim.pending_cause = ""


func is_enemy(other: Player) -> bool:
    return other != me and other.alive and (me.team < 0 or other.team != me.team)


func _enemies(radius: float) -> Array:
    var out: Array = []
    for n in me.get_tree().get_nodes_in_group("fighters"):
        var f := n as Player
        if f != null and is_enemy(f) and f.global_position.distance_to(me.global_position) <= radius:
            out.append(f)
    return out


func _nearest(radius: float) -> Player:
    var best: Player = null
    var best_d := INF
    for f in _enemies(radius):
        var d: float = f.global_position.distance_to(me.global_position)
        if d < best_d:
            best_d = d
            best = f
    return best


func _ray_end(from: Vector2, to: Vector2) -> Vector2:
    var q := PhysicsRayQueryParameters2D.create(from, to, 1)
    var hit := me.get_world_2d().direct_space_state.intersect_ray(q)
    return to if hit.is_empty() else hit.position


## Moves along the aim, sliding over floors and stopping at walls. Returns the start point.
func _lunge(distance: float) -> Vector2:
    var start := me.global_position
    var step := me.power_dir() * 20.0
    for i in int(distance / 20.0):
        var hit := me.move_and_collide(step)
        if hit != null:
            me.move_and_collide(hit.get_remainder().slide(hit.get_normal()))
    return start


func _dash(id: String, distance: float, dmg: float, width: float, poison: bool, shove: float) -> bool:
    var start := _lunge(distance * SCALE)
    var end := me.global_position
    if start.distance_to(end) < 40.0:
        me.global_position = start
        return false
    var dir := me.power_dir()
    for f in _enemies(INF):
        var near := Geometry2D.get_closest_point_to_segment(f.global_position, start, end)
        if f.global_position.distance_to(near) > width * SCALE or f.powers.shield > 0.0 or f.invuln > 0.0:
            continue
        hurt(f, dmg, id, me)
        if not f.alive:
            continue
        if poison:
            f.powers.venom = 3.0
            f.powers._venom_by = me
            f.powers._venom_tick = 0.5
        if shove > 0.0:
            var side := signf(dir.x) if absf(dir.x) > 0.1 else signf(f.global_position.x - me.global_position.x)
            f.velocity += Vector2(side * shove, -260.0)
            f.powers.stun = maxf(f.powers.stun, 0.35)
    PowerFx.line(me.get_parent(), id, start, end)
    me.velocity = Vector2.ZERO
    return true


func _buff(mult: float, seconds: float) -> void:
    dmg_mult = mult
    dmg_t = seconds


func _ring(id: String, radius: float) -> void:
    PowerFx.ring(me.get_parent(), id, me.global_position, radius)


## Returns false when there was nothing to do, so the cooldown is not spent.
func _effect(id: String) -> bool:
    var world := me.get_parent()
    var here := me.global_position
    match id:
        "gravity":
            for f in _enemies(320.0 * SCALE):
                f.powers.heavy = 3.0
                f.velocity.y = maxf(f.velocity.y, 900.0)
            _ring(id, 320.0 * SCALE)
        "laser":
            var from := here + Vector2(0.0, -10.0)
            var end := _ray_end(from, from + me.power_dir() * 900.0 * SCALE)
            for f in _enemies(INF):
                var near := Geometry2D.get_closest_point_to_segment(f.global_position, from, end)
                if f.global_position.distance_to(near) <= 26.0 * SCALE:
                    hurt(f, 38.0, id, me)
            PowerFx.line(world, id, from, end)
        "rewind":
            if _history.size() < 10:
                return false
            var past: Array = _history[0]
            PowerFx.line(world, id, here, past[0])
            me.global_position = past[0]
            me.velocity = Vector2.ZERO
            me.hp = maxf(me.hp, float(past[1]))
            me.health_changed.emit(me.hp, Player.HP_MAX)
            me.invuln = maxf(me.invuln, 0.6)
            _history.clear()
        "thunder":
            var t := _nearest(800.0 * SCALE)
            if t == null:
                return false
            PowerFx.bolt(world, t.global_position)
            hurt(t, 45.0, id, me)
            if t.alive:
                t.powers.stun = maxf(t.powers.stun, 0.6)
        "armour":
            armour = ARMOUR_POINTS
            armour_t = 10.0
            _ring(id, 90.0)
        "noise":
            for f in _enemies(340.0 * SCALE):
                var side := 1.0 if f.global_position.x >= here.x else -1.0
                f.velocity += Vector2(side * 900.0, -350.0)
                f.powers.stun = maxf(f.powers.stun, 0.35)
            _ring(id, 340.0 * SCALE)
        "catalyst":
            _buff(1.5, 6.0)
            _ring(id, 90.0)
        "vase":
            VaseZone.spawn(world, here, 150.0 * SCALE, me)
        "shield":
            shield = 2.5
            _ring(id, 90.0)
        "freeze":
            for f in _enemies(380.0 * SCALE):
                f.powers.frozen = maxf(f.powers.frozen, 2.0)
            _ring(id, 380.0 * SCALE)
        "teleport":
            var start := _lunge(380.0 * SCALE)
            if start.distance_to(me.global_position) < 40.0:
                me.global_position = start
                return false
            PowerFx.line(world, id, start, me.global_position)
            me.velocity = Vector2.ZERO
        "mirror":
            mirror = 3.0
            _ring(id, 90.0)
        "sack":
            me.heal(35.0)
            _ring(id, 90.0)
        "fury":
            _buff(1.8, 5.0)
            _ring(id, 90.0)
        "fox":
            var other := _nearest(INF)
            if other == null or other.weapon.id == me.weapon.id:
                return false
            me.equip(other.weapon.id)
            fox_t = 12.0
            _ring(id, 90.0)
        "heart":
            for f in _enemies(440.0 * SCALE):
                f.powers.slow = 4.0
            _ring(id, 440.0 * SCALE)
        "pot":
            hot = 4.0
            _ring(id, 90.0)
        "nap":
            nap = 3.0
            me.velocity.x = 0.0
            _ring(id, 90.0)
        "dogtags":
            laststand = 5.0
            _ring(id, 90.0)
        "venomblades":
            return _dash(id, 300.0, 30.0, 52.0, true, 0.0)
        "riotfist":
            return _dash(id, 260.0, 25.0, 60.0, false, 900.0)
        "hijack":
            var h := _nearest(700.0 * SCALE)
            if h == null:
                return false
            if h.powers.shield <= 0.0:
                h.powers.scramble = 3.0
            PowerFx.line(world, id, here, h.global_position)
        "ghostcloak":
            var g := _nearest(900.0 * SCALE)
            if g == null:
                return false
            var spot := g.global_position
            # behind them first, then in front; if both are walls, right where they stand
            for side in [-float(g.facing), float(g.facing)]:
                var p: Vector2 = g.global_position + Vector2(side * 46.0, 0.0)
                if _ray_end(g.global_position, p) == p:
                    spot = p
                    break
            PowerFx.line(world, id, here, spot)
            me.global_position = spot
            me.velocity = Vector2.ZERO
            me.facing = 1 if g.global_position.x >= spot.x else -1
            ghost = 1.0
            crit_t = 4.0
        "glitchcore":
            var s := _nearest(900.0 * SCALE)
            if s == null:
                return false
            if s.powers.shield <= 0.0:
                PowerFx.line(world, id, here, s.global_position)
                me.global_position = s.global_position
                s.global_position = here
                me.velocity = Vector2.ZERO
                s.velocity = Vector2.ZERO
                s.powers.stun = maxf(s.powers.stun, 0.4)
                me.invuln = maxf(me.invuln, 0.3)
        _:
            return false
    return true
