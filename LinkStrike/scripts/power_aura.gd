class_name PowerAura
extends Node2D
## Draws the statuses on a fighter: shield bubble, armour ring, ice block and so on.

var me: Player


func _init(owner_player: Player) -> void:
    me = owner_player
    z_index = 5


var _was_on := false


func _process(_delta: float) -> void:
    var p := me.powers
    var on := false
    for v in [p.dmg_t, p.hot, p.armour, p.mirror, p.shield, p.laststand, p.crit_t, p.venom, p.scramble, p.heavy, p.slow, p.frozen, p.nap]:
        if v > 0.0:
            on = true
            break
    if on or _was_on:
        queue_redraw()
    _was_on = on


func _draw() -> void:
    var p := me.powers
    var t := Time.get_ticks_msec() / 1000.0
    var font := ThemeDB.fallback_font
    if p.dmg_t > 0.0:
        draw_circle(Vector2.ZERO, 46.0, Color(1.0, 0.55, 0.15, 0.18))
    if p.hot > 0.0:
        draw_string(font, Vector2(-6, -20.0 - fposmod(t * 40.0, 26.0)), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("#7dff7a"))
    if p.armour > 0.0:
        draw_arc(Vector2.ZERO, 46.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(p.armour / PowerSet.ARMOUR_POINTS, 0.05, 1.0), 36, Color("#7ec4ff"), 4.0)
    if p.mirror > 0.0:
        draw_circle(Vector2.ZERO, 48.0, Color(0.9, 0.95, 1.0, 0.2 + 0.1 * sin(t * 14.0)))
        draw_arc(Vector2.ZERO, 48.0, 0.0, TAU, 36, Color(0.95, 0.98, 1.0, 0.9), 3.0)
    if p.shield > 0.0:
        var flick := 1.0 if (p.shield > 0.7 or int(t * 12.0) % 2 == 0) else 0.35
        draw_circle(Vector2.ZERO, 52.0, Color(0.2, 0.8, 1.0, 0.2 * flick))
        draw_arc(Vector2.ZERO, 52.0, 0.0, TAU, 40, Color(0.5, 0.95, 1.0, 0.95 * flick), 3.0)
    if p.laststand > 0.0:
        draw_circle(Vector2.ZERO, 50.0, Color(1.0, 0.2, 0.2, 0.18 + 0.08 * sin(t * 12.0)))
    if p.crit_t > 0.0:
        draw_arc(Vector2.ZERO, 36.0, 0.0, TAU, 28, Color(0.75, 0.5, 1.0, 0.8), 2.0)
    if p.venom > 0.0:
        draw_arc(Vector2.ZERO, 42.0, 0.0, TAU, 32, Color(0.4, 1.0, 0.2, 0.7), 2.0)
    if p.scramble > 0.0:
        draw_rect(Rect2(-24, -44, 48, 88), Color(0.2, 1.0, 0.5, 0.35 + 0.25 * sin(t * 30.0)), false, 2.0)
        draw_string(font, Vector2(-30, -78), "HACKED", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.3, 1.0, 0.55))
    if p.heavy > 0.0:
        for i in 3:
            var x := -18.0 + float(i) * 18.0
            var y := -96.0 + fposmod(t * 90.0 + float(i) * 11.0, 26.0)
            draw_colored_polygon(PackedVector2Array([Vector2(x - 6, y), Vector2(x + 6, y), Vector2(x, y + 10)]), Color(0.7, 0.45, 1.0, 0.85))
    if p.slow > 0.0:
        draw_arc(Vector2.ZERO, 42.0, 0.0, TAU, 32, Color(1.0, 0.4, 0.7, 0.7), 2.0)
    if p.frozen > 0.0:
        draw_rect(Rect2(-26, -46, 52, 90), Color(0.55, 0.85, 1.0, 0.5))
        draw_rect(Rect2(-26, -46, 52, 90), Color(0.9, 0.98, 1.0, 0.95), false, 2.0)
    if p.nap > 0.0:
        for i in 3:
            var u := fposmod(t * 0.9 + float(i) * 0.33, 1.0)
            draw_string(font, Vector2(14.0 + u * 18.0, -40.0 - u * 34.0), "Z", HORIZONTAL_ALIGNMENT_LEFT, -1, 16 + i * 4, Color(0.7, 0.8, 1.0, 1.0 - u))
