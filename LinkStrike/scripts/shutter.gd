class_name Shutter
extends Node2D
## Blast shutter for a doorway between rooms. Position = centre of the doorway's top edge;
## `open_h` = height of the doorway in px; `group` 0 or 1.
## Lockdown cycle (seconds into a CYCLE, only in cycles whose number matches `group`):
## siren and flashing light, then the slab drops, stays down, and rises again. Every room has one
## door of each group, so nobody is ever sealed in. A fighter under the slab stops it closing.

const K := 0.446                       # art scale
const CYCLE := 48.0
const T_WARN := 25.0
const T_CLOSE := 28.0
const T_CLOSED := 30.0
const T_OPEN := 38.0
const T_DONE := 40.5
const SLAB_W := 62.0
const SLIDE := 120.0                   # px per second the slab moves

static var epoch_ms := 0               # set when the map loads

var open_h := 320.0
var group := 0
var auto := false                      # stays shut until a fighter comes close
var closed_px := 0.0                   # how far the slab has dropped below the housing
var _body: StaticBody2D
var _slab_shape: CollisionShape2D
var _slab_rect: RectangleShape2D
var _top_off: Texture2D
var _top_on: Texture2D
var _slab: Array[Texture2D] = []
var _rail: Texture2D
var _house_h := 46.0
var _hid := 6.0
var _siren_cycle := -1
var _nav_blocked := false
var _warning := false
var _lit := false


func _ready() -> void:
    _top_off = MapProp.load_tex("shutter_top_off")
    _top_on = MapProp.load_tex("shutter_top_on")
    for n in ["shutter_slab_top", "shutter_slab_mid", "shutter_slab_bot"]:
        var t := MapProp.load_tex(n)
        if t != null:
            _slab.append(t)
    _rail = MapProp.load_tex("shutter_rail")
    if _top_off != null:
        _house_h = float(_top_off.get_height()) * K
    _hid = 14.0 * K
    _body = StaticBody2D.new()
    _body.collision_layer = 1
    _body.collision_mask = 0
    add_child(_body)
    var house := CollisionShape2D.new()
    var hr := RectangleShape2D.new()
    hr.size = Vector2(64.0, _house_h)
    house.shape = hr
    house.position = Vector2(0.0, _house_h * 0.5)
    _body.add_child(house)
    _slab_shape = CollisionShape2D.new()
    _slab_rect = RectangleShape2D.new()
    _slab_rect.size = Vector2(SLAB_W, 1.0)
    _slab_shape.shape = _slab_rect
    _slab_shape.disabled = true
    _body.add_child(_slab_shape)
    set_physics_process(true)


func _max_drop() -> float:
    return open_h - _house_h + 6.0       # a little into the floor so no gap is left


## 0 = fully open, 1 = fully closed, for the current moment.
func _target() -> float:
    if auto:
        var middle := global_position + Vector2(0.0, open_h * 0.5)
        for f in get_tree().get_nodes_in_group("fighters"):
            if f.alive and f.global_position.distance_to(middle) < 260.0:
                return 0.0
        return 1.0
    var elapsed := float(Time.get_ticks_msec() - epoch_ms) / 1000.0
    var cyc := int(elapsed / CYCLE)
    if cyc % 2 != group:
        return 0.0
    var t := fmod(elapsed, CYCLE)
    if t < T_CLOSE:
        return 0.0
    if t < T_CLOSED:
        return (t - T_CLOSE) / (T_CLOSED - T_CLOSE)
    if t < T_OPEN:
        return 1.0
    if t < T_DONE:
        return 1.0 - (t - T_OPEN) / (T_DONE - T_OPEN)
    return 0.0


func _phase_warning() -> bool:
    if auto:
        return false
    var elapsed := float(Time.get_ticks_msec() - epoch_ms) / 1000.0
    var t := fmod(elapsed, CYCLE)
    return int(elapsed / CYCLE) % 2 == group and t >= T_WARN and t < T_OPEN


func _physics_process(delta: float) -> void:
    var elapsed := float(Time.get_ticks_msec() - epoch_ms) / 1000.0
    var cyc := int(elapsed / CYCLE)
    _warning = _phase_warning()
    if _warning and _siren_cycle != cyc:
        _siren_cycle = cyc
        AudioManager.play("siren", global_position)
    var want := _target() * _max_drop()
    var next := closed_px
    var speed := SLIDE * (4.0 if auto else 1.0)
    if want > closed_px:
        next = minf(closed_px + speed * delta, want)
        if _blocked_below(next):
            next = closed_px                 # somebody is in the way: wait for them to move
    else:
        next = maxf(closed_px - speed * delta, want)
    if absf(next - closed_px) > 0.01:
        closed_px = next
        _update_body()
    _lit = _warning and (int(elapsed * 3.0) % 2 == 0 or closed_px > 1.0)
    _update_nav()
    queue_redraw()


func _update_body() -> void:
    var h := closed_px
    _slab_shape.disabled = h < 2.0
    if h >= 2.0:
        _slab_rect.size = Vector2(SLAB_W, h)
        _slab_shape.position = Vector2(0.0, _house_h + h * 0.5)


func _blocked_below(drop: float) -> bool:
    var q := PhysicsShapeQueryParameters2D.new()
    var rect := RectangleShape2D.new()
    rect.size = Vector2(SLAB_W + 6.0, 36.0)
    q.shape = rect
    q.transform = Transform2D(0.0, global_position + Vector2(0.0, _house_h + drop + 14.0))
    q.collision_mask = 2
    return not get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()


## Bots plan routes with the nav grid, so a closed door is marked as a wall there.
func _update_nav() -> void:
    var map := MapLoader.current
    if map == null or map.nav == null or auto:      # bots walk up and it opens
        return
    var block := closed_px > _max_drop() * 0.5
    if block == _nav_blocked:
        return
    _nav_blocked = block
    var ts := float(map.tile_size)
    var cx := floori(global_position.x / ts)
    for cy in range(floori(global_position.y / ts), ceili((global_position.y + open_h) / ts)):
        var cell := Vector2i(cx, cy)
        if map.nav.is_in_boundsv(cell):
            map.nav.set_point_solid(cell, block)


func _draw() -> void:
    if _top_off == null or _slab.size() < 3:
        draw_rect(Rect2(-31.0, 0.0, 62.0, _house_h + closed_px), Color("#263449"))
        return
    # rails
    if _rail != null:
        var rw := float(_rail.get_width()) * K
        for sx in [-38.0, 34.0]:
            draw_texture_rect(_rail, Rect2(sx, _house_h - 4.0, rw, open_h - _house_h + 4.0), false)
    # slab: drawn as top / tiled middle / bottom bands, only the part below the housing top
    var bottom_y := _house_h + closed_px
    var top_t := _slab[0]
    var mid_t := _slab[1]
    var bot_t := _slab[2]
    var length := _max_drop() + _hid
    var top_h := float(top_t.get_height()) * K
    var mid_h := float(mid_t.get_height()) * K
    var bot_h := float(bot_t.get_height()) * K
    var w := float(top_t.get_width()) * K
    var x0 := -w * 0.5
    var y0 := bottom_y - length
    _band(top_t, x0, y0, w, top_h)
    var y := y0 + top_h
    var rem := length - top_h - bot_h
    while rem > 0.5:
        var h := minf(mid_h, rem)
        _band(mid_t, x0, y, w, h, h / mid_h)
        y += h
        rem -= h
    _band(bot_t, x0, y, w, bot_h)
    var house := _top_on if _lit and _top_on != null else _top_off
    draw_texture_rect(house, Rect2(-float(house.get_width()) * K * 0.5, 0.0, float(house.get_width()) * K, _house_h), false)


## Draws one band, keeping only the part that is below the top of the housing (y >= 0).
func _band(tex: Texture2D, x: float, y: float, w: float, h: float, src_frac: float = 1.0) -> void:
    var vis0 := maxf(y, 0.0)
    var vis1 := y + h
    if vis1 <= vis0:
        return
    var th := float(tex.get_height()) * src_frac
    var sy0 := (vis0 - y) / h * th
    var sy1 := (vis1 - y) / h * th
    draw_texture_rect_region(tex, Rect2(x, vis0, w, vis1 - vis0), Rect2(0.0, sy0, float(tex.get_width()), sy1 - sy0))
