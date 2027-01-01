class_name Lamp
extends Node2D
## Ceiling lamp that flickers now and then, and dips together with every other lamp during the
## map's occasional brownout. Position = where it hangs from the ceiling.

const CONE_LEN := 230.0
const CONE_W := 76.0
const BROWNOUT_EVERY := 70.0
const BROWNOUT_AT := 62.0       # seconds into each period
const BROWNOUT_LEN := 3.0

var intensity := 1.0
var _glow: Glow
var _next := 0.0          # time until the next flicker event
var _burst := 0.0         # time left in a flicker burst
var _dead := 0.0          # time left fully off
var _tick := 0.0


class Glow extends Node2D:
    var k := 1.0
    func _draw() -> void:
        if k <= 0.02:
            return
        var a := 0.16 * k
        var c0 := Color(0.78, 0.9, 1.0, a)
        var c1 := Color(0.78, 0.9, 1.0, 0.0)
        draw_polygon(PackedVector2Array([Vector2(-10, 22), Vector2(10, 22), Vector2(Lamp.CONE_W, Lamp.CONE_LEN), Vector2(-Lamp.CONE_W, Lamp.CONE_LEN)]),
            PackedColorArray([c0, c0, c1, c1]))
        draw_circle(Vector2(0, 20), 26.0, Color(0.78, 0.9, 1.0, 0.10 * k))


func _ready() -> void:
    z_index = -7
    _glow = Glow.new()
    var mat := CanvasItemMaterial.new()
    mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
    _glow.material = mat
    add_child(_glow)
    var onscreen := VisibleOnScreenEnabler2D.new()     # sleeps while you can't see it
    onscreen.rect = Rect2(-90.0, 0.0, 180.0, 250.0)
    add_child(onscreen)
    _next = randf_range(2.0, 12.0)


func _brownout() -> bool:
    var t := fmod(float(Time.get_ticks_msec() - Shutter.epoch_ms) / 1000.0, BROWNOUT_EVERY)
    return t >= BROWNOUT_AT and t < BROWNOUT_AT + BROWNOUT_LEN


func _process(delta: float) -> void:
    if _dead > 0.0:
        _dead -= delta
        intensity = 0.0
    elif _brownout():
        _tick -= delta
        if _tick <= 0.0:
            _tick = randf_range(0.03, 0.12)
            intensity = 1.0 if randf() < 0.4 else randf_range(0.0, 0.25)
    elif _burst > 0.0:
        _burst -= delta
        _tick -= delta
        if _tick <= 0.0:
            _tick = randf_range(0.04, 0.11)
            intensity = 1.0 if randf() < 0.45 else 0.1
        if _burst <= 0.0:
            intensity = 1.0
            if randf() < 0.3:
                _dead = randf_range(0.8, 2.2)       # sometimes it stays dark a moment
    else:
        intensity = move_toward(intensity, 1.0, delta * 8.0)
        _next -= delta
        if _next <= 0.0:
            _next = randf_range(5.0, 16.0)
            _burst = randf_range(0.4, 1.2)
    if not is_equal_approx(_glow.k, intensity):
        _glow.k = intensity
        _glow.queue_redraw()
        queue_redraw()


func _draw() -> void:
    var metal := UIKit.GUNMETAL
    var dark := UIKit.MIDNIGHT
    draw_rect(Rect2(-14.0, 0.0, 28.0, 5.0), metal)
    draw_rect(Rect2(-2.0, 5.0, 4.0, 5.0), dark)
    var shade := PackedVector2Array([Vector2(-10, 10), Vector2(10, 10), Vector2(18, 22), Vector2(-18, 22)])
    draw_colored_polygon(shade, metal)
    draw_polyline(PackedVector2Array([Vector2(-10, 10), Vector2(10, 10), Vector2(18, 22), Vector2(-18, 22), Vector2(-10, 10)]), dark, 2.0)
    var bulb := UIKit.FROST.lerp(Color(0.25, 0.28, 0.33), 1.0 - intensity)
    draw_rect(Rect2(-9.0, 21.0, 18.0, 4.0), bulb)
