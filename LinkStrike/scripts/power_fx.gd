class_name PowerFx
extends Node2D
## Short-lived power visuals: rings, beams, lightning and the icon that pops over the user.

var kind := "ring"
var color := Color.WHITE
var end := Vector2.ZERO        # beam end, relative to this node
var radius := 90.0
var icon: Texture2D
var life := 0.6
var _age := 0.0


static func _add(world: Node, kind_name: String, at: Vector2, col: Color, seconds: float) -> PowerFx:
    var fx := PowerFx.new()
    fx.kind = kind_name
    fx.color = col
    fx.life = seconds
    fx.z_index = 20
    fx.position = at
    world.add_child(fx)
    return fx


static func ring(world: Node, id: String, at: Vector2, r: float) -> void:
    NetGame.emit_event(["ring", id, at, r])
    _add(world, "ring", at, Powers.color(id), 0.7).radius = r


static func line(world: Node, id: String, from: Vector2, to: Vector2) -> void:
    NetGame.emit_event(["line", id, from, to])
    _add(world, "line", from, Powers.color(id), 0.45).end = to - from


static func bolt(world: Node, at: Vector2) -> void:
    NetGame.emit_event(["bolt", at])
    _add(world, "bolt", at, Powers.color("thunder"), 0.4)


static func icon_pop(user: Player, id: String) -> void:
    var fx := _add(user, "icon", Vector2(0.0, -110.0), Powers.color(id), 1.1)
    fx.icon = Powers.icon(id)


func _process(delta: float) -> void:
    _age += delta
    if _age >= life:
        queue_free()
        return
    queue_redraw()


func _draw() -> void:
    var u := _age / life
    var a := 1.0 - u
    match kind:
        "ring":
            var r := radius * (0.25 + 0.75 * u)
            draw_circle(Vector2.ZERO, r, Color(color, 0.12 * a))
            draw_arc(Vector2.ZERO, r, 0.0, TAU, 56, Color(color, 0.9 * a), 5.0)
        "line":
            draw_line(Vector2.ZERO, end, Color(color, 0.45 * a), 22.0 * a + 4.0)
            draw_line(Vector2.ZERO, end, Color(color, 0.9 * a), 8.0 * a + 2.0)
            draw_line(Vector2.ZERO, end, Color(1, 1, 1, a), 3.0)
            draw_arc(end, 18.0 + u * 40.0, 0.0, TAU, 32, Color(color, a), 4.0)
        "bolt":
            var pts := PackedVector2Array()
            for i in 9:
                var f := float(i) / 8.0
                var jitter := 0.0 if i == 8 else sin(float(i) * 12.9) * 28.0
                pts.append(Vector2(30.0 + jitter, -520.0).lerp(Vector2(jitter, 0.0), f))
            pts[8] = Vector2.ZERO
            draw_polyline(pts, Color(0.6, 0.8, 1.0, 0.5 * a), 14.0, true)
            draw_polyline(pts, Color(color, a), 6.0, true)
            draw_polyline(pts, Color(1, 1, 1, a), 2.5, true)
        "icon":
            if icon != null:
                var s := 44.0
                draw_texture_rect(icon, Rect2(Vector2(-s, -s - u * 26.0) * 0.5, Vector2(s, s)), false, Color(1, 1, 1, minf(1.0, a * 2.0)))
