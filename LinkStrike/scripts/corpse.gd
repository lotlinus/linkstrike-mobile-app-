class_name Corpse
extends RigidBody2D
## A fallen soldier: a loose physics body wearing the victim's outfit. It tumbles, slides and
## settles on the floor, and stays there until that fighter respawns (Player frees it).

var _victim_look := {}
var _fall_speed := 0.0         # downward speed just before touching something
var _landed := false


func _physics_process(_delta: float) -> void:
    if _landed:
        return
    if _fall_speed > 140.0 and linear_velocity.y < _fall_speed * 0.5:
        _landed = true                     # the fall was stopped: the floor
        AudioManager.play("body_thud", global_position, 3.0)
    _fall_speed = maxf(0.0, linear_velocity.y)


static func spawn(victim: Player, push: Vector2) -> Corpse:
    var c := Corpse.new()
    c.collision_layer = 0
    c.collision_mask = 1                  # only the world: bodies never block living players
    c.z_index = -1                        # behind the living, in front of the terrain
    c.gravity_scale = 1.0
    c.linear_damp = 0.4
    c.angular_damp = 2.5
    c.mass = 1.4
    var mat := PhysicsMaterial.new()
    mat.bounce = 0.2
    mat.friction = 0.8
    c.physics_material_override = mat

    var shape := CollisionShape2D.new()
    var cap := CapsuleShape2D.new()
    cap.radius = 12.0
    cap.height = 78.0
    shape.shape = cap
    shape.position = Vector2(0.0, -7.0)
    c.add_child(shape)

    c._victim_look = {
        "colors": [victim.skin_color, victim.shirt_color, victim.pants_color, victim.hair_color],
        "hair": victim.hair_style, "facial": victim.facial_hair, "eye": victim.eye_style,
        "weapon": victim.current_weapon(), "aim": victim.aim_dir, "facing": victim.facing,
    }
    c.position = victim.position
    c.linear_velocity = victim.velocity * 0.6 + push * 260.0 + Vector2(0.0, -140.0)
    c.angular_velocity = clampf(push.x, -1.0, 1.0) * 5.0 + randf_range(-3.0, 3.0)
    # Deferred: a kill happens inside a physics callback, where new bodies can't be added safely.
    victim.get_parent().add_child.call_deferred(c)
    return c


func _pool() -> void:
    Blood.pool(get_parent(), global_position)


func _ready() -> void:
    get_tree().create_timer(1.1).timeout.connect(_pool)
    can_sleep = true
    continuous_cd = RigidBody2D.CCD_MODE_CAST_RAY     # fast falls must not tunnel through the floor
    var look: Dictionary = _victim_look
    var rig := SoldierRig.new()
    add_child(rig)
    var col: Array = look["colors"]
    rig.set_colors(col[0], col[1], col[2], col[3])
    rig.set_hair_style(look["hair"])
    rig.set_facial_hair(look["facial"])
    rig.set_eye_style(look["eye"])
    var w: WeaponData = look["weapon"]
    rig.set_gun(w.gun_length, w.gun_thickness, w.gun_color, w.id)
    rig.set_aim(look["aim"], look["facing"])
    rig.update_pose(0.0, Vector2(0.0, 200.0), false, false)    # limbs trail like a fall
