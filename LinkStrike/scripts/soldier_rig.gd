class_name SoldierRig
extends Node2D
## Layered soldier: a skin layer for every body part with a clothing layer on top, plus
## separate hair and face pieces. Every part draws a flat placeholder until you drop a PNG
## named like the part into res://art/soldier/ (see ART_GUIDE.md and sprite_kit.gd).
## Skin, clothing and hair art should be white/light grey: they are tinted with set_colors().
##
## The rig is drawn facing right. Facing left is done by flipping scale.x.
## Origin = body centre, feet are at y = +36.

## [centre, size] in game px for each hair piece. A style with no "back" entry has no back piece.
const HAIR_LAYOUT := {
    "mohawk": {"front": [Vector2(-2.0, -41.8), Vector2(39.8, 41.3)]},
    "hightop": {"front": [Vector2(-0.6, -41.3), Vector2(29.4, 32.3)]},
    "dreads": {"front": [Vector2(-4.8, -36.9), Vector2(33.8, 39.2)]},
    "cornrows": {"front": [Vector2(-2.6, -35.6), Vector2(27.7, 35.4)]},
    "bun": {"front": [Vector2(-2.0, -37.8), Vector2(35.7, 32.6)]},
    "spiky": {"front": [Vector2(0.4, -41.3), Vector2(41.0, 37.4)]},
    "braids": {"front": [Vector2(-3.9, -31.4), Vector2(30.6, 45.0)]},
    "flat": {"front": [Vector2(-0.4, -38.0), Vector2(29.0, 29.6)]},
    "swept": {"front": [Vector2(-1.4, -39.8), Vector2(37.8, 33.8)]},
}

## Facial hair: [centre, size] in game px. The art is the LEFT half of the style (the character faces
## right, so the centre line sits on the front edge of the face). Tinted with the hair colour.
const FACIAL_LAYOUT := {
    "beard": [Vector2(3.8, -25.2), Vector2(21.4, 34.4)],
    "boxed": [Vector2(4.8, -32.1), Vector2(19.5, 22.0)],
    "stubble": [Vector2(4.9, -30.2), Vector2(19.2, 20.9)],
    "handlebar": [Vector2(8.1, -30.6), Vector2(12.9, 6.9)],
    "chinstrap": [Vector2(4.2, -31.7), Vector2(20.7, 21.6)],
    "braided": [Vector2(3.8, -24.0), Vector2(21.4, 37.8)],
    "goatee": [Vector2(10.0, -27.1), Vector2(9.0, 15.3)],
    "chops": [Vector2(4.1, -30.1), Vector2(20.9, 22.4)],
    "forked": [Vector2(3.7, -24.6), Vector2(21.7, 35.4)],
}

var facing := 1

var _skin: Array = []
var _shirt: Array = []
var _pants: Array = []
var _hair: Array = []
var _hair_front: Part
var _hair_back: Part
var _hair_style := "short"
var _facial: Part
var _facial_style := "none"
var _eye: Part
var _eye_style := "neutral"
var _arm_front: Node2D
var _arm_back: Node2D
var _leg_front: Node2D
var _leg_back: Node2D
var _gun: Part
var _muzzle: Marker2D
var _gun2: Part
var _flash_sprite: Sprite2D
var _flash_t := 0.0
var _flame: JetFlame
var _gun_base_x := 26.0
var _kick := 0.0
var _run_phase := 0.0


func _ready() -> void:
    _build()
    _apply_hair()
    _apply_facial()
    _apply_eye()


func _make(parent: Node, pos: Vector2, size: Vector2, group: Array, pivot: Vector2 = Vector2.INF, tint: Color = Color.WHITE, art: String = "") -> Part:
    var p := Part.new()
    p.position = pos
    p.part_size = size
    p.pivot_offset = size * 0.5 if pivot == Vector2.INF else pivot
    p.color = tint
    if art != "":
        p.texture = SpriteKit.part(art)
        SpriteKit.fit(p, art)
        if p.texture != null and group.is_empty():
            p.color = Color.WHITE      # untinted art (eye, shoe, jetpack): draw it as painted
    parent.add_child(p)
    group.append(p)
    return p


func _make_leg(pos: Vector2, shade: float, suffix: String) -> Node2D:
    var leg := Node2D.new()
    leg.position = pos
    leg.modulate = Color(shade, shade, shade)
    add_child(leg)
    _make(leg, Vector2.ZERO, Vector2(11, 30), _skin, Vector2(5.5, 0), Color.WHITE, "leg_" + suffix)
    _make(leg, Vector2.ZERO, Vector2(11, 24), _pants, Vector2(5.5, 0), Color.WHITE, "pants_" + suffix)
    _make(leg, Vector2(3, 32), Vector2(17, 8), [], Vector2.INF, Color("#f1f1f1"), "shoe")
    return leg


func _build() -> void:
    # --- back layer
    _hair_back = _make(self, Vector2(-4, -38), Vector2(30, 26), _hair)
    _arm_back = Node2D.new()
    _arm_back.position = Vector2(-4, -13)
    _arm_back.modulate = Color(0.78, 0.78, 0.78)
    add_child(_arm_back)
    _make(_arm_back, Vector2.ZERO, Vector2(9, 26), _skin, Vector2(4.5, 3), Color.WHITE, "arm_back")
    _make(_arm_back, Vector2.ZERO, Vector2(9, 12), _shirt, Vector2(4.5, 3), Color.WHITE, "sleeve_back")
    _leg_back = _make_leg(Vector2(-3, 6), 0.78, "back")

    # --- jetpack and flame
    var pack := _make(self, Vector2(-17, -10), Vector2(12, 26), [], Vector2.INF, Color("#5a5f6b"), "jetpack")
    _flame = JetFlame.new()
    _flame.position = Vector2(-16.5, 1) if pack.texture != null else Vector2(-17, 4)
    add_child(_flame)

    # --- front leg is drawn before the torso and shirt, so the shirt hangs over the trousers
    _leg_front = _make_leg(Vector2(2, 6), 1.0, "front")

    # --- torso: skin layer, then shirt on top
    _make(self, Vector2(0, -8), Vector2(26, 30), _skin, Vector2.INF, Color.WHITE, "torso")
    _make(self, Vector2(0, -10), Vector2(26, 26), _shirt, Vector2.INF, Color.WHITE, "shirt")

    # --- head: skin, nose (placeholder only), eye, hair front
    _make(self, Vector2(0, -37), Vector2(28, 28), _skin, Vector2.INF, Color.WHITE, "head")
    if SpriteKit.part("head") == null:
        _make(self, Vector2(15, -35), Vector2(6, 6), _skin)
    _facial = _make(self, Vector2.ZERO, Vector2(10, 6), _hair)
    _facial.visible = false
    _eye = _make(self, Vector2(8, -39), Vector2(4, 6), [], Vector2.INF, Color("#1d1d1d"))
    _hair_front = _make(self, Vector2(-1, -48), Vector2(31, 12), _hair)

    # --- aiming arm with gun, drawn last so it sits on top
    _arm_front = Node2D.new()
    _arm_front.position = Vector2(-1.5, -12.2)    # centre of the armhole on the shirt art
    add_child(_arm_front)
    _make(_arm_front, Vector2.ZERO, Vector2(30, 9), _skin, Vector2(4, 4.5), Color.WHITE, "arm_front")
    _make(_arm_front, Vector2.ZERO, Vector2(14, 9), _shirt, Vector2(4, 4.5), Color.WHITE, "sleeve_front")
    _gun = _make(_arm_front, Vector2(_gun_base_x, -1), Vector2(22, 7), [], Vector2(0, 3.5), Color("#3a3d44"))
    _make(_arm_front, Vector2(28, 0), Vector2(9, 9), _skin, Vector2.INF, Color.WHITE, "hand")
    _muzzle = Marker2D.new()
    _muzzle.position = Vector2(50, -1)
    _arm_front.add_child(_muzzle)


func set_colors(skin: Color, shirt: Color, pants: Color, hair: Color) -> void:
    for p in _skin:
        p.color = skin
    for p in _shirt:
        p.color = shirt
    for p in _pants:
        p.color = pants
    for p in _hair:
        p.color = hair


func set_hair_style(style: String) -> void:
    _hair_style = style
    if _hair_front != null:
        _apply_hair()


func _apply_hair() -> void:
    var layout: Dictionary = HAIR_LAYOUT.get(_hair_style, {})
    var show_front := layout.has("front")
    var show_back := layout.has("back")
    # With real head art, a flat placeholder block would look wrong: show a piece only once its art exists.
    if SpriteKit.part("head") != null:
        if SpriteKit.part("hair_%s_front" % _hair_style) == null:
            show_front = false
        if SpriteKit.part("hair_%s_back" % _hair_style) == null:
            show_back = false
    _hair_front.visible = show_front
    _hair_back.visible = show_back
    if show_front:
        _place(_hair_front, layout["front"], "hair_%s_front" % _hair_style)
    if show_back:
        _place(_hair_back, layout["back"], "hair_%s_back" % _hair_style)


func set_facial_hair(style: String) -> void:
    _facial_style = style
    if _facial != null:
        _apply_facial()


func _apply_facial() -> void:
    var art := "facial_" + _facial_style
    var tex: Texture2D = SpriteKit.part(art) if FACIAL_LAYOUT.has(_facial_style) else null
    _facial.visible = tex != null
    if tex != null:
        _place(_facial, FACIAL_LAYOUT[_facial_style], art)


func _place(part: Part, spec: Array, art: String) -> void:
    part.position = spec[0]
    part.part_size = spec[1]
    part.pivot_offset = Vector2(spec[1]) * 0.5
    part.texture = SpriteKit.part(art)
    part.queue_redraw()


func set_eye_style(style: String) -> void:
    _eye_style = style
    if _eye != null:
        _apply_eye()


## Real art: eye_neutral.png / eye_angry.png / eye_happy.png. Falls back to a dark placeholder block.
func _apply_eye() -> void:
    var art := "eye_" + _eye_style
    _eye.texture = SpriteKit.part(art)
    if _eye.texture != null:
        SpriteKit.fit(_eye, art)
        _eye.color = Color.WHITE
    else:
        _eye.position = Vector2(8, -39)
        _eye.part_size = Vector2(4, 6)
        _eye.pivot_offset = Vector2(2, 3)
        _eye.color = Color("#1d1d1d")
    _eye.queue_redraw()


## dir is the aim direction in world space. face is +1 (right) or -1 (left).
func set_aim(dir: Vector2, face: int) -> void:
    facing = face
    scale.x = float(face)
    _arm_front.rotation = atan2(dir.y, absf(dir.x))


## Changes the look of the held weapon and moves the muzzle to the end of it.
## Art for a gun is res://art/soldier/gun_<weapon id>.png (untinted).
func set_gun(length: float, thickness: float, color: Color, weapon_id: String = "") -> void:
    var tex: Texture2D = SpriteKit.part("gun_" + weapon_id) if weapon_id != "" else null
    var spec: Dictionary = WeaponDB.art_spec(weapon_id)
    _gun.texture = tex
    if tex != null and not spec.is_empty():
        # Real art: the hand sits on the gun's grip point, bullets leave from its muzzle point.
        var len_px := float(spec["length"])
        var size := Vector2(len_px, len_px * float(tex.get_height()) / float(tex.get_width()))
        _gun.part_size = size
        _gun.pivot_offset = size * Vector2(spec["grip"])
        _gun.position = Vector2(_gun_base_x, 0.0)
        _gun.color = Color.WHITE
        _muzzle.position = Vector2(_gun_base_x, 0.0) + (Vector2(spec["muzzle"]) - Vector2(spec["grip"])) * size
    else:
        _gun.part_size = Vector2(length, thickness)
        _gun.pivot_offset = Vector2(0.0, thickness * 0.5)
        _gun.position = Vector2(_gun_base_x, -1.0)
        _gun.color = Color.WHITE if tex != null else color
        _muzzle.position = Vector2(_gun_base_x + length + 2.0, -1.0)
    _gun.queue_redraw()


func muzzle_global() -> Vector2:
    return _muzzle.global_position


func arm_direction() -> Vector2:
    return _arm_front.global_transform.x.normalized()


## The off-hand gun, drawn a little behind and above the main one.
func set_dual(on: bool) -> void:
    if _gun2 == null:
        if not on:
            return
        _gun2 = Part.new()
        _arm_front.add_child(_gun2)
        _arm_front.move_child(_gun2, 0)
    _gun2.visible = on
    _gun2.texture = _gun.texture
    _gun2.part_size = _gun.part_size
    _gun2.pivot_offset = _gun.pivot_offset
    _gun2.position = _gun.position + Vector2(5, -7)
    _gun2.color = _gun.color.darkened(0.25)
    _gun2.queue_redraw()


## Muzzle flash art, stuck to the end of the barrel for an instant.
func flash(length: float) -> void:
    var tex := SpriteKit.fx("muzzle_%d" % (randi() % 4))
    if tex == null:
        return
    if _flash_sprite == null:
        _flash_sprite = Sprite2D.new()
        _flash_sprite.centered = false
        _muzzle.add_child(_flash_sprite)
    _flash_sprite.texture = tex
    _flash_sprite.offset = Vector2(0.0, -tex.get_height() * 0.5)
    _flash_sprite.scale = Vector2.ONE * (length / tex.get_width())
    _flash_sprite.visible = true
    _flash_t = 0.05


func kick(amount: float) -> void:
    _kick = amount


func update_pose(delta: float, vel: Vector2, on_floor: bool, thrusting: bool) -> void:
    _flame.active = thrusting
    if _flash_t > 0.0:
        _flash_t -= delta
        if _flash_t <= 0.0:
            _flash_sprite.visible = false
    _kick = maxf(0.0, _kick - delta * 9.0)
    _gun.position.x = _gun_base_x - _kick * 5.0

    var front := 0.0
    var back := 0.0
    var swing := 0.0
    var speed := absf(vel.x)
    if on_floor and speed > 25.0:
        var dir := 1.0 if vel.x * float(facing) >= 0.0 else -1.0
        _run_phase += delta * speed * 0.032 * dir
        var s := sin(_run_phase)
        front = s * 0.75
        back = -s * 0.75
        swing = -s * 0.55
        position.y = -absf(cos(_run_phase)) * 2.5
    else:
        position.y = 0.0
        if not on_floor:
            front = 0.45 if thrusting else 0.25
            back = -0.25 if thrusting else -0.35
            swing = 0.2

    var k := 1.0 - exp(-delta * 16.0)
    _leg_front.rotation = lerpf(_leg_front.rotation, front, k)
    _leg_back.rotation = lerpf(_leg_back.rotation, back, k)
    _arm_back.rotation = lerpf(_arm_back.rotation, swing, k)
