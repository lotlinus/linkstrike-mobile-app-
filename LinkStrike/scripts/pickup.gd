class_name Pickup
extends Area2D
## A spot that holds one random item from its list. Walk over it to collect.
## It refills after a while. Items that would do nothing (full health) are left alone.

var items: Array = []
var respawn_time := 15.0
var current_item := ""
var _timer := 0.0


func _ready() -> void:
    add_to_group("pickups")
    collision_layer = 8
    collision_mask = 2
    var shape := CollisionShape2D.new()
    var circle := CircleShape2D.new()
    circle.radius = 30.0
    shape.shape = circle
    add_child(shape)
    _roll()


func _roll() -> void:
    current_item = "" if items.is_empty() else str(items.pick_random())
    queue_redraw()


## LAN client: the host decides what lies here.
func mirror_item(item: String) -> void:
    if item != current_item:
        current_item = item
        queue_redraw()


func _physics_process(delta: float) -> void:
    if NetGame.is_client():
        return
    if current_item == "":
        _timer -= delta
        if _timer <= 0.0:
            _roll()
        return
    for body in get_overlapping_bodies():
        if body.has_method("try_pickup") and body.try_pickup(current_item):
            current_item = ""
            _timer = respawn_time
            queue_redraw()
            return


func _draw() -> void:
    if current_item == "":
        draw_arc(Vector2.ZERO, 22.0, 0.0, TAU, 24, Color(1, 1, 1, 0.12), 2.0)
        return
    if current_item == "health":
        draw_circle(Vector2.ZERO, 26.0, Color(0, 0, 0, 0.4))
        draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 32, Color("#5cc15c"), 3.0)
        draw_rect(Rect2(-15, -15, 30, 30), Color.WHITE)
        draw_rect(Rect2(-15, -15, 30, 30), Color(0, 0, 0, 0.85), false, 2.0)
        draw_rect(Rect2(-4, -11, 8, 22), Color("#d9423e"))
        draw_rect(Rect2(-11, -4, 22, 8), Color("#d9423e"))
        return
    # Real art when we have it: weapons show the gun.
    var icon: Texture2D = null
    if WeaponDB.is_weapon(current_item):
        icon = SpriteKit.part("gun_" + current_item)
    if icon != null:
        draw_circle(Vector2.ZERO, 26.0, Color(0, 0, 0, 0.35))
        draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 32, WeaponDB.pickup_color(current_item), 3.0)
        var box := Vector2(44, 28)
        var scale_f := minf(box.x / float(icon.get_width()), box.y / float(icon.get_height()))
        var sz := Vector2(icon.get_size()) * scale_f
        draw_texture_rect(icon, Rect2(-sz * 0.5, sz), false)
        return
    var col := WeaponDB.pickup_color(current_item)
    var rect := Rect2(-22, -14, 44, 28)
    draw_rect(rect, col)
    draw_rect(rect, Color(0, 0, 0, 0.85), false, 2.0)
    var font := ThemeDB.fallback_font
    var text := WeaponDB.pickup_label(current_item)
    var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
    draw_string(font, Vector2(-ts.x * 0.5, 5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0, 0, 0, 0.9))
