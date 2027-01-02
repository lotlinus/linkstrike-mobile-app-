class_name DamageNumber
extends Node2D
## Floating damage figure. Hits that land in the same instant (shotgun pellets) add up.

var amount := 0.0
var age := 0.0
var _color := Color.WHITE


static func spawn(parent: Node, pos: Vector2, dmg: float) -> DamageNumber:
    var d := DamageNumber.new()
    parent.add_child(d)
    d.global_position = pos
    d.z_index = 50
    d.add(dmg)
    return d


func add(dmg: float) -> void:
    amount += dmg
    _color = Color("#ffe066") if amount < 30.0 else (Color("#ff9a3c") if amount < 60.0 else Color("#ff5a4f"))
    queue_redraw()


func _process(delta: float) -> void:
    age += delta
    position.y -= 46.0 * delta
    if age > 0.8:
        queue_free()
    queue_redraw()


func _draw() -> void:
    var font := ThemeDB.fallback_font
    var text := str(roundi(amount))
    var sz := 20 + int(minf(amount, 100.0) * 0.12)
    var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz)
    var a := clampf(1.0 - (age - 0.4) / 0.4, 0.0, 1.0)
    draw_string_outline(font, Vector2(-ts.x * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 4, Color(0, 0, 0, a))
    draw_string(font, Vector2(-ts.x * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(_color, a))
