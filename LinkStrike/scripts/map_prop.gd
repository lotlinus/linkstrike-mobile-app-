class_name MapProp
extends Node2D
## Scenery placed by the map (tmx group "props"). Most are just pictures, some animate, and the
## steam pipe is a timed hazard. Art is res://art/props/<name>.png (see ART_GUIDE.md).
## `pos` is the bottom-centre of the object ("bottom"), the top-centre ("top") or its middle ("center").

const DIR := "res://art/props/"

const KINDS := {
    "door": {"frames": ["door"], "h": 192.0, "anchor": "bottom"},
    "doorway": {"frames": ["door_open"], "h": 192.0, "anchor": "bottom"},
    "console": {"frames": ["console_0", "console_1"], "h": 96.0, "anchor": "bottom", "fps": 1.3},
    "alarm": {"frames": ["alarm_0", "alarm_1", "alarm_2", "alarm_1"], "h": 58.0, "anchor": "center", "fps": 3.0},
    "fan": {"frames": ["fan_0", "fan_1"], "h": 78.0, "anchor": "center", "fps": 14.0},
    "ladder": {"frames": ["ladder"], "h": 192.0, "anchor": "bottom"},
    "bunk": {"frames": ["bunk"], "h": 120.0, "anchor": "bottom"},
    "locker": {"frames": ["locker"], "h": 112.0, "anchor": "bottom"},
    "crates": {"frames": ["crates"], "h": 58.0, "anchor": "bottom"},
    "sandbags": {"frames": ["sandbags"], "h": 38.0, "anchor": "bottom"},
    "barrel_dark": {"frames": ["barrel_dark"], "h": 72.0, "anchor": "bottom"},
    "steam": {"frames": ["pipe"], "h": 54.0, "anchor": "top"},
}

# steam pipe timings (seconds)
const IDLE := 3.0
const WARN := 0.8
const JET := 1.4
const FADE := 0.5
const JET_SIZE := Vector2(54.0, 130.0)

var kind := ""
var _frames: Array[Texture2D] = []
var _fps := 0.0
var _t := 0.0
var _sprite: Sprite2D
var _steam: Sprite2D
var _steam_tex: Array[Texture2D] = []
var _cycle := 0.0
var _hurt_cd := 0.0
var _glow := false


## Creates the right object for a kind. Returns null for an unknown kind.
static func make(prop_kind: String, pos: Vector2, flip: bool, extra: Dictionary = {}) -> Node2D:
    var n: Node2D
    if prop_kind in ["barrel_red", "barrel_toxic", "generator"]:
        var barrel := Barrel.new()
        barrel.style = {"barrel_red": "red", "barrel_toxic": "toxic", "generator": "generator"}[prop_kind]
        n = barrel
    elif prop_kind == "spray":
        var spray := Spray.new()
        spray.dir = float(extra.get("dir", 1.0))
        spray.length = float(extra.get("len", 500.0))
        n = spray
    elif prop_kind == "elevator":
        var el := Elevator.new()
        el.y_top = float(extra.get("top", pos.y - 600.0))
        el.phase = float(extra.get("phase", 0.0))
        n = el
    elif prop_kind == "lamp":
        n = Lamp.new()
    elif prop_kind == "shutter":
        var sh := Shutter.new()
        sh.open_h = float(extra.get("h", 320.0))
        sh.group = int(extra.get("group", 0))
        sh.auto = str(extra.get("auto", "0")) == "1"
        n = sh
    elif KINDS.has(prop_kind):
        var p := MapProp.new()
        p.kind = prop_kind
        n = p
    else:
        return null
    n.position = pos
    if n is Shutter:
        n.z_index = 1
    elif n is MapProp or n is Barrel:
        n.z_index = -8
    if flip and n is MapProp:
        n.scale.x = -1.0
    return n


static func load_tex(art: String) -> Texture2D:
    var path := DIR + art + ".png"
    return load(path) as Texture2D if ResourceLoader.exists(path) else null


func _ready() -> void:
    var spec: Dictionary = KINDS[kind]
    for f in spec["frames"]:
        var t := load_tex(f)
        if t != null:
            _frames.append(t)
    if _frames.is_empty():
        return
    _fps = float(spec.get("fps", 0.0))
    _glow = kind == "alarm"
    _t = randf() * 4.0           # so neighbours are not in sync
    _sprite = Sprite2D.new()
    _sprite.centered = false
    add_child(_sprite)
    _place(_sprite, _frames[0], float(spec["h"]), String(spec["anchor"]), 0.0)
    if kind == "steam":
        for n in ["steam_0", "steam_1"]:
            var st := load_tex(n)
            if st != null:
                _steam_tex.append(st)
        _steam = Sprite2D.new()
        _steam.centered = false
        _steam.visible = false
        add_child(_steam)
        _cycle = fposmod(position.x * 0.013 + position.y * 0.007, IDLE + WARN + JET + FADE)
    set_process(_fps > 0.0 or kind == "steam")
    set_physics_process(kind == "steam")
    if _fps > 0.0 and kind != "steam":     # steam keeps its timing and damage everywhere
        var onscreen := VisibleOnScreenEnabler2D.new()
        onscreen.rect = Rect2(-200.0, -250.0, 400.0, 500.0)
        add_child(onscreen)


## Scales the picture to a height in game pixels and hangs it from the anchor.
func _place(spr: Sprite2D, tex: Texture2D, height: float, anchor: String, extra_y: float) -> void:
    var k := height / float(tex.get_height())
    spr.texture = tex
    spr.scale = Vector2(k, k)
    var w := float(tex.get_width()) * k
    var h := float(tex.get_height()) * k
    match anchor:
        "bottom":
            spr.position = Vector2(-w * 0.5, -h)
        "top":
            spr.position = Vector2(-w * 0.5, extra_y)
        _:
            spr.position = Vector2(-w * 0.5, -h * 0.5)


func _process(delta: float) -> void:
    if _frames.is_empty():
        return
    if _fps > 0.0:
        _t += delta * _fps
        _sprite.texture = _frames[int(_t) % _frames.size()]
        if _glow:
            queue_redraw()
    if kind == "steam":
        _update_steam(delta)


func _draw() -> void:
    if _glow:
        var pulse := 0.5 + 0.5 * sin(_t * TAU / float(_frames.size()))
        draw_circle(Vector2.ZERO, 46.0, Color(0.941, 0.322, 0.322, 0.05 + 0.09 * pulse))
        draw_circle(Vector2.ZERO, 26.0, Color(0.941, 0.322, 0.322, 0.06 + 0.10 * pulse))


func _steam_state() -> int:
    # 0 idle, 1 warning puffs, 2 jet, 3 fading
    if _cycle < IDLE:
        return 0
    if _cycle < IDLE + WARN:
        return 1
    if _cycle < IDLE + WARN + JET:
        return 2
    return 3


func _update_steam(delta: float) -> void:
    _cycle = fmod(_cycle + delta, IDLE + WARN + JET + FADE)
    if _steam == null or _steam_tex.size() < 2:
        return
    var s := _steam_state()
    _steam.visible = s != 0
    if s == 0:
        return
    var tex: Texture2D = _steam_tex[0] if s == 1 else _steam_tex[1]
    var k := 1.3 if s != 1 else 1.1
    _steam.texture = tex
    _steam.scale = Vector2(k, k)
    _steam.position = Vector2(-float(tex.get_width()) * k * 0.5, 50.0)
    _steam.modulate.a = 0.5 if s == 3 else 1.0


func _physics_process(delta: float) -> void:
    if _steam_state() != 2:
        _hurt_cd = 0.0
        return
    _hurt_cd -= delta
    if _hurt_cd > 0.0:
        return
    _hurt_cd = 0.2
    var q := PhysicsShapeQueryParameters2D.new()
    var rect := RectangleShape2D.new()
    rect.size = JET_SIZE
    q.shape = rect
    q.transform = Transform2D(0.0, global_position + Vector2(0.0, 50.0 + JET_SIZE.y * 0.5))
    q.collision_mask = 2
    for h in get_world_2d().direct_space_state.intersect_shape(q, 8):
        var c = h.collider
        if c != null and c.has_method("take_damage"):
            c.take_damage(6.0, global_position, Vector2.DOWN, null)
