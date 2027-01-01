class_name Barrel
extends StaticBody2D
## Red explosive barrel. Shots, rockets and other blasts set it off (chain reactions work);
## it comes back after a while.

const HP := 30.0
const RADIUS := 150.0
const DAMAGE := 85.0
const RESPAWN := 25.0

var style := "red"           # "red", "toxic" or "generator"
var _hp := HP
var _sprite: Sprite2D
var _gone := 0.0
var _flash := 0.0
var _art: Array[Texture2D] = []      # generator: whole, damaged


func _ready() -> void:
    collision_layer = 4           # a "target": bullets and blasts see it, soldiers walk through it
    collision_mask = 0
    var shape := CollisionShape2D.new()
    var rect := RectangleShape2D.new()
    rect.size = Vector2(40.0, 70.0)
    shape.shape = rect
    shape.position = Vector2(0.0, -35.0)
    add_child(shape)
    if style == "generator":
        _hp = HP * 3.0
        rect.size = Vector2(170.0, 120.0)
        shape.position = Vector2(0.0, -60.0)
        for n in ["generator", "generator_broken"]:
            _art.append(MapProp.load_tex(n))
        queue_redraw()
        return
    var tex := MapProp.load_tex("barrel_toxic" if style == "toxic" else "barrel_red")
    if tex != null:
        _sprite = Sprite2D.new()
        _sprite.centered = false
        var k := 72.0 / float(tex.get_height())
        _sprite.texture = tex
        _sprite.scale = Vector2(k, k)
        _sprite.position = Vector2(-float(tex.get_width()) * k * 0.5, -72.0)
        add_child(_sprite)
    else:
        queue_redraw()


func _draw() -> void:
    if style == "generator":
        var tex: Texture2D = _art[1 if _hp < HP * 3.0 else 0]
        if tex != null:
            var h := 190.0 * tex.get_height() / tex.get_width()
            draw_texture_rect(tex, Rect2(-95.0, -h, 190.0, h), false, Color(1.6, 1.6, 1.6) if _flash > 0.0 else Color.WHITE)
        draw_rect(Rect2(-74, -218, 148, 62), Color("#f2b92e"))
        draw_string(ThemeDB.fallback_font, Vector2(-74, -192), "DO NOT", HORIZONTAL_ALIGNMENT_CENTER, 148, 22, Color("#14213d"))
        draw_string(ThemeDB.fallback_font, Vector2(-74, -166), "SHOOT", HORIZONTAL_ALIGNMENT_CENTER, 148, 22, Color("#14213d"))
        return
    if _sprite == null:
        draw_rect(Rect2(-20, -70, 40, 70), Color("#F05252"))


func take_damage(amount: float, _point: Vector2, _dir: Vector2, attacker: Node = null) -> void:
    if _gone > 0.0 or NetGame.is_client():
        return
    _hp -= amount
    _flash = 0.12
    queue_redraw()
    if _sprite != null:
        _sprite.modulate = Color(1.6, 1.6, 1.6)
    if _hp <= 0.0:
        _explode(attacker)


func _explode(attacker: Node) -> void:
    _gone = RESPAWN
    collision_layer = 0
    visible = false
    var at := global_position + Vector2(0.0, -35.0)
    if style == "toxic":
        NetGame.emit_event(["toxic", at])
        ToxicCloud.spawn(get_parent(), at)
        return
    var radius := 260.0 if style == "generator" else RADIUS
    if style == "generator":
        _gone = 60.0
    NetGame.emit_event(["boom", at, radius])
    Projectile.explode_at(self, at, radius, 110.0 if style == "generator" else DAMAGE, attacker)


func is_gone() -> bool:
    return _gone > 0.0


## LAN client: the host decides when a barrel is there.
func mirror_gone(gone: bool) -> void:
    _gone = 1000.0 if gone else 0.0
    visible = not gone
    collision_layer = 0 if gone else 4


func _process(delta: float) -> void:
    if _flash > 0.0:
        _flash -= delta
        if _flash <= 0.0:
            queue_redraw()
        if _flash <= 0.0 and _sprite != null:
            _sprite.modulate = Color.WHITE
    if _gone > 0.0:
        _gone -= delta
        if _gone <= 0.0:
            _hp = HP * 3.0 if style == "generator" else HP
            queue_redraw()
            collision_layer = 4
            visible = true
