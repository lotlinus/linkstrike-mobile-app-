class_name Player
extends CharacterBody2D
const FONT := preload("res://fonts/Lato-Bold.ttf")
## A fighter: the human player or a bot. Run, jetpack, one chosen weapon, medic kits.
## Input comes from `controls`, any object with move_vec and aim_vec
## (TouchControls for the human, BotBrain for bots).

signal loadout_changed(info: Dictionary)
signal health_changed(hp: float, hp_max: float)
signal died(victim: Player, attacker: Node)
signal shot_fired(weapon: WeaponData, dir: Vector2)
signal damaged(amount: float)
signal hit_dealt(killed: bool)       # you hit (or killed) somebody

# --- movement feel (tune these first)
const GRAVITY := 1350.0
const MAX_FALL := 1100.0
const RUN_SPEED := 430.0
const RUN_ACCEL := 3400.0
const AIR_ACCEL := 2600.0
const GROUND_FRICTION := 3200.0
const JET_INPUT_THRESHOLD := 0.15   # push the move stick up past this to thrust
const JET_FULL_PUSH := 0.45         # stick push that gives full thrust
const RUN_FULL_PUSH := 0.6          # players: stick push that gives top speed (about half the travel)
const TOP_GAIT := 1.15              # top speed, as a multiple of RUN_SPEED
const JET_ACCEL := 4200.0
const JET_MAX_RISE := 620.0
const STICK_SMOOTHING := 20.0       # players: evens out thumb wobble. Higher = snappier, lower = softer
const JET_START := 0.35             # players: thrust starts at this share and builds up...
const JET_RAMP := 0.15              # ...to full over about this many seconds
# --- auto-hover (players only; Settings can switch it off)
const HOVER_TIME := 4.0             # seconds of hover per flight; touching the ground refills it
const HOVER_ARM := 0.3              # fly at least this long before letting go will hover
const HOVER_DROP := 0.35            # pull the stick down past this to drop
const HOVER_BRAKE := 1800.0         # how quickly you come to rest
const HOVER_SINK := 120.0           # fall speed once the hover time is used up
# --- aiming and firing
const AIM_DEADZONE := 0.001
const FIRE_THRESHOLD := 0.35        # hold the aim stick past this to auto-fire

# --- aim assist and spawn protection
const ASSIST_CONE := 9.0            # degrees either side of the aim direction
const ASSIST_RANGE := 1100.0
const ASSIST_PULL := 0.35           # how much of the gap closes each frame
const SPAWN_PROTECTION := 2.0       # seconds of invulnerability after (re)spawning; firing ends it

# --- survival
const HP_MAX := 100.0

# --- gun feel (set one to 0 to switch that effect off)
const RECOIL_MAX := 14.0            # degrees
const RECOIL_RECOVER := 7.0
const BINK_MAX := 9.0               # degrees
const BINK_RECOVER := 9.0           # degrees per second
const FLINCH_PER_DAMAGE := 0.12
const INHERIT_VELOCITY := 0.25
const PUSH_TIME := 0.25             # movement limits relax this long after a heavy shot
const HEAL_AMOUNT := 50.0

@export var skin_color := Color("#d9a67a")
@export var shirt_color := Color("#e0763a")
@export var pants_color := Color("#34456b")
@export var hair_color := Color("#2a1a12")

var controls = null                 # duck-typed: needs move_vec and aim_vec
var _stick := Vector2.ZERO          # the move stick after smoothing
var _jet := 0.0                     # how far the jetpack has spooled up, 0 to 1
var auto_hover := false
var hovering := false
var _flown := 0.0                   # seconds of jetpack since take-off or the last drop
var _hover_left := HOVER_TIME
var damage_from := {}               # attacker instance id -> damage taken this life
var killer_ref: Variant = null      # who killed you last
var killer_damage := 0              # how much of you they took
var kills_on := {}                  # victim name -> times killed, this match
var display_name := "Player"
var team := -1                      # -1 = free-for-all, 0 / 1 = team
var is_bot := false
var hair_style := "short"
var facial_hair := "none"
var eye_style := "neutral"
var kills := 0
var deaths := 0
var alive := true
var input_enabled := true
var powers: PowerSet
var power_picks: Array = []         # set before the fighter enters the tree
var aiming := false
var puppet := false                 # LAN client: shows what the host says, simulates nothing
var _net_pos := Vector2.ZERO
var _net_floor := false
var pending_cause := ""             # power id while a power is doing damage
var death_cause := ""

var hp := HP_MAX
var weapon: WeaponData              # the gun chosen in the menu; ammo is unlimited

var rig: SoldierRig
var facing := 1
var aim_dir := Vector2.RIGHT
var thrusting := false

var fire_threshold := FIRE_THRESHOLD   # the menu setting changes this for the human
var aim_assist := false                # on for the human only (Settings)
var invuln := 0.0
var kills_by := {}                     # weapon id -> kills, for daily challenges
var multikills := 0
var power_kills := 0
var shots := 0
var hits := 0
var clutch_kills := 0
var range_sum := 0.0            # distance of my hits, for the Ghost Card
var range_n := 0.0
var gun_shots := {}
var streak := 0
var best_streak := 0
var multi := 0
var last_kill_ms := 0
var killed_by := ""
var foe := false                       # an enemy of the player on this phone
var loadout_id := "vosk"            # the weapon chosen in the menu; you spawn with it every time
var _fire_cd := 0.0
var recoil_kick := 0.0              # degrees the aim has climbed
var bink := 0.0                     # degrees of extra spread
var show_spread := false            # the local human sees the aim guide
var lock_target: Player             # the enemy the aim line is on (drawn as an X by the HUD)
var lock_age := 0.0                 # seconds locked on this target
var _guide_len := 0.0
var _push_t := 0.0
var _hit_power := 1.0
var _puff_t := 0.0
var _spin := 0.0
var _heat := 0.0          # 0..1, builds while firing a gun with bloom
var _burst_left := 0
var _flash := 0.0
var _num: DamageNumber
var _corpse: Corpse
var _last_hit_dir := Vector2.ZERO


func _ready() -> void:
    add_to_group("fighters")
    collision_layer = 2
    collision_mask = 1
    floor_snap_length = 8.0
    floor_max_angle = deg_to_rad(50.0)

    var shape := CollisionShape2D.new()
    var capsule := CapsuleShape2D.new()
    capsule.radius = 14.0
    capsule.height = 72.0
    shape.shape = capsule
    add_child(shape)

    rig = SoldierRig.new()
    add_child(rig)
    rig.set_colors(skin_color, shirt_color, pants_color, hair_color)
    rig.set_hair_style(hair_style)
    rig.set_facial_hair(facial_hair)
    rig.set_eye_style(eye_style)

    powers = PowerSet.new(self, power_picks)
    add_child(powers)
    add_child(PowerAura.new(self))

    _equip()
    queue_redraw()


## Which way a power goes: along the aim, or straight ahead when not aiming.
func power_dir() -> Vector2:
    return aim_dir if aiming else Vector2(float(facing), 0.0)


func heal(amount: float) -> void:
    if not alive or hp >= HP_MAX:
        return
    hp = minf(HP_MAX, hp + amount)
    health_changed.emit(hp, HP_MAX)
    queue_redraw()


func emit_all() -> void:
    _emit_loadout()
    health_changed.emit(hp, HP_MAX)


func current_weapon() -> WeaponData:
    return weapon


func _physics_process(delta: float) -> void:
    if not alive:
        return
    if puppet:
        _mirror_tick(delta)
        return
    var move := Vector2.ZERO
    var aim := Vector2.ZERO
    if controls != null and input_enabled:
        move = controls.move_vec
        aim = controls.aim_vec

    powers.tick(delta)
    if not alive:
        return                       # poison can finish you off
    if not powers.can_act():
        move = Vector2.ZERO
        aim = Vector2.ZERO
        _burst_left = 0
    elif powers.scramble > 0.0:
        move = -move
        aim = -aim

    if not is_bot:
        # Letting go stops at once; everything else eases towards where the thumb is.
        _stick = Vector2.ZERO if move == Vector2.ZERO else _stick.lerp(move, 1.0 - exp(-STICK_SMOOTHING * delta))
        move = _stick

    _update_status(delta)
    _update_movement(delta, move)
    _update_smoke(delta)
    _update_aim(move, aim)
    _update_weapon(delta, aim)
    if show_spread:
        _update_lock(delta)

    rig.set_aim(shot_dir(), facing)
    rig.update_pose(delta, velocity, is_on_floor(), thrusting)
    if show_spread:
        queue_redraw()


const GUIDE_LENGTH := 460.0
const LOCK_RANGE := 900.0
const LOCK_WIDTH := 30.0


## Where the dashed aim line ends, and which enemy it is on.
func _update_lock(delta: float) -> void:
    var found: Player = null
    if alive and aiming:
        var from := global_position
        var dir := shot_dir()
        var wall := _ray(from, from + dir * LOCK_RANGE, 1)
        var reach: float = LOCK_RANGE if wall.is_empty() else from.distance_to(wall.position)
        var best := reach
        for n in get_tree().get_nodes_in_group("fighters"):
            var f := n as Player
            if f == null or f == self or not f.alive or f.powers.ghost > 0.0:
                continue
            if team >= 0 and f.team == team:
                continue
            var near := Geometry2D.get_closest_point_to_segment(f.global_position, from, from + dir * reach)
            var along := from.distance_to(near)
            if f.global_position.distance_to(near) <= LOCK_WIDTH and along < best:
                best = along
                found = f
        _guide_len = minf(best, GUIDE_LENGTH)
    lock_age = lock_age + delta if found != null and found == lock_target else 0.0
    lock_target = found


## Aim including recoil climb (always upwards, whichever way you face).
func shot_dir() -> Vector2:
    return aim_dir.rotated(-deg_to_rad(recoil_kick) * float(facing))


func _update_status(delta: float) -> void:
    _flash = maxf(0.0, _flash - delta * 5.0)
    var tint := Color.WHITE.lerp(Color(1.0, 0.3, 0.3), _flash)
    if invuln > 0.0:
        invuln -= delta
        tint.a = 0.35 if int(invuln * 12.0) % 2 == 0 else 0.85    # flicker while protected
    if powers.ghost > 0.0:
        tint.a = 0.2
    rig.modulate = tint


# ------------------------------------------------------------------ movement

func _update_movement(delta: float, move: Vector2) -> void:
    var on_floor := is_on_floor()
    _push_t = maxf(0.0, _push_t - delta)
    if _push_t > 0.0:
        pass                            # let the recoil carry you
    elif absf(move.x) > 0.05:
        var accel := RUN_ACCEL if on_floor else AIR_ACCEL
        var speed_mult: float = current_weapon().move_mult * powers.speed_mult()
        if _spin > 0.05:
            speed_mult *= 0.8      # a spinning minigun slows you further
        # Players reach top speed at about half travel, so the thumb never has to stretch.
        # Bots keep the old curve, which their strafing and chasing were tuned around.
        var push_x := absf(move.x)
        var gait := minf(push_x / RUN_FULL_PUSH, 1.0) * TOP_GAIT
        if is_bot:
            gait = TOP_GAIT if push_x > 0.92 else minf(push_x / 0.75, 1.0)
        velocity.x = move_toward(velocity.x, signf(move.x) * RUN_SPEED * gait * speed_mult, accel * delta)
    else:
        var drag := GROUND_FRICTION if on_floor else AIR_ACCEL * 0.35
        velocity.x = move_toward(velocity.x, 0.0, drag * delta)

    velocity.y += GRAVITY * delta

    thrusting = false
    if move.y < -JET_INPUT_THRESHOLD and powers.heavy <= 0.0:
        thrusting = true
        # Thrust grows smoothly with how far the stick is pushed up.
        var push := clampf((-move.y - JET_INPUT_THRESHOLD) / (JET_FULL_PUSH - JET_INPUT_THRESHOLD), 0.0, 1.0)
        push = 0.45 + 0.55 * push
        var cap := -JET_MAX_RISE * (0.5 + 0.5 * push)
        if _push_t > 0.0:
            cap = minf(cap, velocity.y)       # don't cancel an upward recoil boost
        _jet = 1.0 if is_bot else move_toward(maxf(_jet, JET_START), 1.0, delta / JET_RAMP)
        velocity.y = maxf(velocity.y - JET_ACCEL * push * _jet * delta, cap)
    if not thrusting:
        _jet = 0.0
    _update_hover(delta, move, on_floor)
    velocity.y = minf(velocity.y, MAX_FALL)
    move_and_slide()


## Let go after flying and you stay up for a few seconds.
func _update_hover(delta: float, move: Vector2, on_floor: bool) -> void:
    if on_floor and not thrusting:
        _hover_left = HOVER_TIME
    if not auto_hover or not powers.can_act() or powers.heavy > 0.0:
        hovering = false
        _flown = 0.0
        return
    if thrusting:
        _flown += delta
        hovering = false
        return
    if on_floor or move.y > HOVER_DROP:
        hovering = false
        _flown = 0.0
        return
    hovering = _flown >= HOVER_ARM
    if not hovering or _push_t > 0.0:
        return
    if _hover_left > 0.0:
        _hover_left -= delta
        # Take back this frame's gravity, then brake to a stop.
        velocity.y = move_toward(velocity.y - GRAVITY * delta, 0.0, HOVER_BRAKE * delta)
        thrusting = true                # keeps the jet flame lit
    else:
        velocity.y = minf(velocity.y, HOVER_SINK)


func _update_aim(move: Vector2, aim: Vector2) -> void:
    aiming = aim.length() > AIM_DEADZONE
    if aiming:
        aim_dir = aim.normalized()
        if absf(aim_dir.x) > 0.12:
            facing = 1 if aim_dir.x > 0.0 else -1
    else:
        if absf(move.x) > 0.2:
            facing = 1 if move.x > 0.0 else -1
        aim_dir = Vector2(float(facing), 0.3).normalized()  # relaxed carry pose
        return
    if aim_assist and aim.length() >= 0.25:
        _assist_aim()


## Gently pulls the aim toward an enemy who is almost in line (the human's thumb is not precise).
func _assist_aim() -> void:
    var base := aim_dir.angle()
    var best_gap := 999.0
    var best_delta := 0.0
    for n in get_tree().get_nodes_in_group("fighters"):
        var f := n as Player
        if f == null or f == self or not f.alive or f.invuln > 0.0:
            continue
        if team >= 0 and f.team == team:
            continue
        var to := f.global_position + Vector2(0.0, -6.0) - global_position
        var dist := to.length()
        if dist < 50.0 or dist > ASSIST_RANGE:
            continue
        var gap := angle_difference(base, to.angle())
        if absf(gap) < deg_to_rad(ASSIST_CONE) and absf(gap) < best_gap:
            if _ray(global_position, f.global_position, 1).is_empty():
                best_gap = absf(gap)
                best_delta = gap
    if best_gap < 999.0:
        aim_dir = aim_dir.rotated(best_delta * ASSIST_PULL)


func _update_smoke(delta: float) -> void:
    if not thrusting:
        return
    _puff_t -= delta
    if _puff_t <= 0.0:
        _puff_t = 0.07
        Puff.spawn(get_parent(), global_position + Vector2(-17.0 * float(facing), 16.0))


func apply_impulse(impulse: Vector2) -> void:
    if alive:
        velocity += impulse


# ------------------------------------------------------------------ weapons

func _update_weapon(delta: float, aim: Vector2) -> void:
    _fire_cd -= delta
    var firing := aim.length() >= fire_threshold
    recoil_kick *= exp(-RECOIL_RECOVER * delta)
    bink = maxf(0.0, bink - BINK_RECOVER * delta)
    if weapon.spinup > 0.0:
        _spin = minf(_spin + delta, weapon.spinup) if firing else maxf(0.0, _spin - delta * 2.0)
    else:
        _spin = 0.0
    _heat = maxf(0.0, _heat - delta * 1.4)
    # A burst already started always finishes, even if you let go of the trigger.
    if (firing or _burst_left > 0) and _fire_cd <= 0.0 and _spin >= weapon.spinup:
        _fire(weapon)


func _fire(w: WeaponData) -> void:
    invuln = 0.0
    shots += 1
    gun_shots[loadout_id] = int(gun_shots.get(loadout_id, 0)) + 1
    shot_fired.emit(w, rig.arm_direction())
    if w.burst > 1:
        if _burst_left > 0:
            _burst_left -= 1
        else:
            _burst_left = w.burst - 1
        _fire_cd = w.burst_gap if _burst_left > 0 else w.fire_interval
    else:
        _fire_cd = w.fire_interval
    var spread := w.spread_deg + w.bloom * _heat + bink
    if w.bloom > 0.0:
        _heat = minf(1.0, _heat + 0.12)
    var dmg := w.damage
    if powers.crit_t > 0.0:
        dmg *= 2.0                      # Ghost Cloak: one double-damage shot
        powers.crit_t = 0.0
    var muzzle := rig.muzzle_global()
    var base_dir := rig.arm_direction()
    var angles: Array = []
    for i in w.pellets:
        angles.append(base_dir.angle() + deg_to_rad(randf_range(-spread, spread)))
    var inherit := velocity * INHERIT_VELOCITY
    NetGame.emit_event(["shot", NetGame.id_of(self), w.id, muzzle, angles, inherit])
    _launch(w, muzzle, base_dir, angles, dmg, inherit)
    recoil_kick = minf(RECOIL_MAX, recoil_kick + w.recoil_deg)
    bink = minf(BINK_MAX, bink + w.bink_self)
    if w.self_push > 0.0:
        velocity -= base_dir * w.self_push
        _push_t = PUSH_TIME


## The visible (and, on the host, damaging) part of a shot.
func _launch(w: WeaponData, muzzle: Vector2, base_dir: Vector2, angles: Array, dmg: float, inherit := Vector2.ZERO) -> void:
    rig.kick(w.recoil)
    var world := get_parent()
    if w.kind == WeaponData.Kind.BULLET and w.casings:
        Casings.eject(world, muzzle - base_dir * w.gun_length, facing, velocity, w.pellets > 1)
    if w.group == "classic":
        rig.flash(20.0 + w.recoil * 6.0)
    else:
        Spark.burst(world, muzzle, w.accent.lightened(0.25), 10.0 + w.recoil * 3.0, 4)
    AudioManager.play(AudioManager.shot_key(w.id), muzzle)

    # If the muzzle is poking into a wall, the shot hits the wall instead.
    var blocked := _ray(global_position, muzzle, 1)
    if not blocked.is_empty():
        if w.kind == WeaponData.Kind.PROJECTILE:
            Projectile.explode_at(self, blocked.position, w.blast_radius, dmg, self)
        else:
            Spark.burst(world, blocked.position, Color(0.95, 0.95, 0.95), 9.0, 4)
    elif w.kind == WeaponData.Kind.PROJECTILE:
        var rocket := Projectile.new()
        world.add_child(rocket)
        rocket.global_position = muzzle
        if w.id == "rpg7":
            rocket.art = "rpg_rocket"
        rocket.velocity = Vector2.from_angle(angles[0]) * w.projectile_speed + inherit
        rocket.radius = w.blast_radius
        rocket.damage = dmg
        rocket.shooter = self
        rocket.life = 3.0
    else:
        for angle in angles:
            var dir := Vector2.from_angle(angle)
            var bullet := Bullet.new()
            world.add_child(bullet)
            bullet.setup(muzzle, dir * w.bullet_speed + inherit, dmg, w.bullet_life, self)
            bullet.base_speed = w.bullet_speed
            bullet.color = w.accent.lightened(0.2)
            bullet.pierce = w.pierce
            bullet.pierce_falloff = w.pierce_falloff
            bullet.knockback = w.knockback
            bullet.chain_radius = w.chain_radius
            bullet.chain_mult = w.chain_mult
            bullet.lifesteal = w.lifesteal
            bullet.start_from = global_position   # first sweep begins at the body, so point-blank targets are never skipped


func _ray(from: Vector2, to: Vector2, mask: int) -> Dictionary:
    var query := PhysicsRayQueryParameters2D.create(from, to, mask)
    query.exclude = [get_rid()]
    return get_world_2d().direct_space_state.intersect_ray(query)


# ------------------------------------------------------------------ LAN client

func mirror_state(pos: Vector2, vel: Vector2, angle: float, health: float, flags: int, weapon_id: String) -> void:
    if weapon.id != weapon_id:
        equip(weapon_id)
    _net_pos = pos
    velocity = vel
    aim_dir = Vector2.from_angle(angle)
    thrusting = flags & 2 != 0
    _net_floor = flags & 4 != 0
    facing = 1 if flags & 8 else -1
    input_enabled = flags & 16 != 0
    invuln = 0.1 if flags & 32 else 0.0
    if not is_equal_approx(hp, health):
        hp = health
        health_changed.emit(hp, HP_MAX)
        queue_redraw()


func _mirror_tick(delta: float) -> void:
    _net_pos += velocity * delta
    if global_position.distance_to(_net_pos) > 200.0:
        global_position = _net_pos                       # a teleport or a respawn
    else:
        global_position = global_position.lerp(_net_pos, minf(1.0, delta * 20.0))
    _flash = maxf(0.0, _flash - delta * 5.0)
    var tint := Color.WHITE.lerp(Color(1.0, 0.3, 0.3), _flash)
    if invuln > 0.0:
        tint.a = 0.35 if int(Time.get_ticks_msec() / 80) % 2 == 0 else 0.85
    if powers.ghost > 0.0:
        tint.a = 0.2
    rig.modulate = tint
    _update_smoke(delta)
    rig.set_aim(aim_dir, facing)
    rig.update_pose(delta, velocity, _net_floor, thrusting)
    _heat = 0.0
    if show_spread:
        aiming = controls != null and input_enabled and controls.aim_vec.length() > AIM_DEADZONE
        _update_lock(delta)
        queue_redraw()


func hide_as_dead() -> void:
    alive = false
    visible = false
    collision_layer = 0


func mirror_shot(weapon_id: String, muzzle: Vector2, angles: Array, inherit: Vector2) -> void:
    var w := WeaponDB.get_weapon(weapon_id)
    if angles.is_empty():
        return
    shot_fired.emit(w, rig.arm_direction())
    _launch(w, muzzle, rig.arm_direction(), angles, 0.0, inherit)


# ------------------------------------------------------------------ pickups

## Would try_pickup use this item up right now? (no side effects; bots use it)
func can_use_pickup(item: String) -> bool:
    return not puppet and item == "health" and hp < HP_MAX


## Called by Pickup spots. Returns true if the item was used up.
func try_pickup(item: String) -> bool:
    if not alive or not can_use_pickup(item):
        return false
    hp = minf(HP_MAX, hp + HEAL_AMOUNT)
    health_changed.emit(hp, HP_MAX)
    queue_redraw()
    AudioManager.play("pickup", global_position)
    return true


# ------------------------------------------------------------------ health, death, respawn

func take_damage(amount: float, point: Vector2, dir: Vector2, attacker: Node = null) -> void:
    if not alive or puppet:
        return
    var other := attacker as Player
    if other != null and other != self and team >= 0 and other.team == team:
        return   # no friendly fire
    if invuln > 0.0 or powers.shield > 0.0:
        return
    if other != null and other != self:
        var boost: float = other.powers.dmg_mult
        if other.powers.laststand > 0.0:
            boost *= 1.0 + 0.8 * (1.0 - other.hp / HP_MAX)
        amount *= boost
        if powers.mirror > 0.0 and other.powers.mirror <= 0.0 and other.alive:
            PowerFx.line(get_parent(), "mirror", global_position, other.global_position)
            other.take_damage(amount, other.global_position, -dir, self)
            return
    if powers.nap > 0.0:
        amount *= 0.5
    if powers.laststand > 0.0:
        amount *= 0.75
    if powers.armour > 0.0:
        var soaked := minf(powers.armour, amount)
        powers.armour -= soaked
        amount -= soaked
        if amount <= 0.0:
            return
    death_cause = pending_cause
    hp = maxf(0.0, hp - amount)
    _hit_power = clampf(amount / 25.0, 1.0, 2.2)
    if other != null and other != self and dir != Vector2.ZERO:
        bink = minf(BINK_MAX, bink + clampf(amount * FLINCH_PER_DAMAGE, 0.5, 4.0))
    NetGame.emit_event(["hit", NetGame.id_of(self), NetGame.id_of(other), amount, point, dir, hp <= 0.0])
    show_hit(amount, point, dir, other, hp <= 0.0)
    queue_redraw()
    if hp <= 0.0:
        die(attacker)


## Everything a hit looks and sounds like.
func show_hit(amount: float, point: Vector2, dir: Vector2, other: Player, killed: bool) -> void:
    _last_hit_dir = dir
    Blood.hit(get_parent(), point if point != Vector2.ZERO else global_position, dir, amount)
    health_changed.emit(hp, HP_MAX)
    _flash = 1.0
    if is_instance_valid(_num) and _num.age < 0.15:
        _num.add(amount)
    else:
        _num = DamageNumber.spawn(get_parent(), global_position + Vector2(randf_range(-8.0, 8.0), -62.0), amount)
    damaged.emit(amount)
    if other != null and other != self:
        var key := other.get_instance_id()
        damage_from[key] = float(damage_from.get(key, 0.0)) + amount
        if not puppet:
            other.hits += 1
            other.range_sum += global_position.distance_to(other.global_position)
            other.range_n += 1.0
        other.hit_dealt.emit(killed)
    queue_redraw()


func die(attacker: Node = null) -> void:
    NetGame.emit_event(["die", NetGame.id_of(self), NetGame.id_of(attacker), death_cause])
    killed_by = ""
    killer_ref = null
    hovering = false
    _flown = 0.0
    if attacker is Player and attacker != self:
        var other := attacker as Player
        killer_ref = other
        killer_damage = roundi(minf(float(damage_from.get(other.get_instance_id(), 0.0)), HP_MAX))
        var how := ""
        if death_cause != "":
            how = str(Powers.info(death_cause).get("name", "a power"))
        elif other.weapon != null:
            how = other.weapon.display_name
        killed_by = "%s (%s)" % [other.display_name, how]
    alive = false
    powers.clear()
    invuln = 0.0
    streak = 0
    multi = 0
    _burst_left = 0
    _heat = 0.0
    visible = false
    collision_layer = 0
    velocity = Vector2.ZERO
    thrusting = false
    Blast.spawn(get_parent(), global_position, 45.0)
    Blood.burst(get_parent(), global_position + Vector2(0.0, -10.0), _last_hit_dir)
    if is_instance_valid(_corpse):
        _corpse.queue_free()
    _corpse = Corpse.spawn(self, _last_hit_dir * _hit_power)
    AudioManager.play("death", global_position)
    died.emit(self, attacker)


## feet = the spawn point (feet position). Resets everything.
func respawn_at(feet: Vector2) -> void:
    if is_instance_valid(_corpse):
        _corpse.queue_free()
        _corpse = null
    global_position = feet - Vector2(0.0, 38.0)
    velocity = Vector2.ZERO
    hp = HP_MAX
    powers.clear()
    death_cause = ""
    damage_from.clear()
    _hover_left = HOVER_TIME
    _fire_cd = 0.3
    recoil_kick = 0.0
    bink = 0.0
    _push_t = 0.0
    invuln = SPAWN_PROTECTION
    _spin = 0.0
    alive = true
    visible = true
    collision_layer = 2
    _equip()
    emit_all()
    queue_redraw()


func _equip() -> void:
    equip(loadout_id)


## Holds another gun (Fox Mask borrows one for a while).
func equip(id: String) -> void:
    weapon = WeaponDB.get_weapon(id)
    _burst_left = 0
    _heat = 0.0
    rig.set_gun(weapon.gun_length, weapon.gun_thickness, weapon.gun_color, weapon.id)
    rig.set_dual(weapon.dual)
    _emit_loadout()


func _emit_loadout() -> void:
    loadout_changed.emit({"name": weapon.display_name})


# ------------------------------------------------------------------ name tag

func _draw() -> void:
    if not alive:
        return
    if show_spread and hovering and _hover_left > 0.0:     # ring at the feet, draining
        draw_arc(Vector2(0.0, 36.0), 22.0, -PI / 2.0, -PI / 2.0 + TAU * _hover_left / HOVER_TIME, 32, Color(0.35, 0.85, 1.0, 0.95), 4.0)
    if show_spread and aiming and _guide_len > 80.0:
        var d := shot_dir()
        var line := Color(1.0, 0.35, 0.3, 0.85) if lock_target != null else Color(1, 1, 1, 0.55)
        draw_dashed_line(d * 70.0, d * _guide_len, line, 2.5, 12.0)
    var font := FONT
    var col := Color.WHITE
    if team >= 0:
        col = MatchConfig.TEAM_COLORS[team]
    var ts := font.get_string_size(display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20)
    draw_string(font, Vector2(-ts.x * 0.5, -70.0), display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, col)
    draw_rect(Rect2(-22, -64, 44, 5), Color(0, 0, 0, 0.5))
    draw_rect(Rect2(-22, -64, 44.0 * clampf(hp / HP_MAX, 0.0, 1.0), 5), Color("#ff8c1a") if foe else Color("#5cc15c"))
