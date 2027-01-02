class_name ScreenShake
extends Node
## Camera shake and phone vibration, different for every gun (in the spirit of Soldat):
## each shot kicks the view backwards along the firing direction, automatic guns add a rattle,
## heavy guns kick hard and slow. Explosions and hits shake it too. Turn off in Settings.

static var current: ScreenShake

# id: [kick pixels, rattle pixels, kick recovery speed, vibration ms, vibration strength 0..1]
const PROFILES := {
    "vosk": [5.0, 0.0, 16.0, 18, 0.35],
    "gnashar": [13.0, 0.5, 11.0, 45, 0.75],
    "zyrek": [3.0, 1.6, 20.0, 10, 0.3],
    "thrael": [4.5, 1.2, 18.0, 14, 0.45],
    "brakk": [24.0, 3.5, 8.0, 70, 0.9],
    "kharn": [30.0, 1.5, 5.5, 90, 1.0],
    "xurath": [3.0, 2.0, 18.0, 12, 0.45],
    "dromm": [26.0, 5.0, 6.0, 100, 1.0],
    "vrask": [2.5, 2.4, 22.0, 10, 0.4],
}
const MAX_KICK := 34.0
const MAX_RATTLE := 9.0

var cam: Camera2D
var _kick := Vector2.ZERO
var _kick_speed := 16.0
var _rattle := 0.0
var _last_buzz := 0


func setup(camera: Camera2D) -> void:
    cam = camera
    current = self


func _exit_tree() -> void:
    if current == self:
        current = null


func gun(weapon_id: String, dir: Vector2) -> void:
    var p: Array = PROFILES.get(WeaponDB.base_of(weapon_id), PROFILES["vosk"])
    _kick = (_kick - dir.normalized() * float(p[0])).limit_length(MAX_KICK)
    _kick_speed = float(p[2])
    _rattle = minf(_rattle + float(p[1]), MAX_RATTLE)
    _buzz(int(p[3]), float(p[4]))


func hurt(amount: float) -> void:
    _rattle = minf(_rattle + clampf(amount * 0.08, 1.0, 5.0), MAX_RATTLE)
    _buzz(30, clampf(amount / 60.0, 0.3, 0.9))


## World explosion: stronger the closer it is to the camera.
static func explosion(pos: Vector2, radius: float) -> void:
    var s := current
    if s == null or s.cam == null:
        return
    var d := pos.distance_to(s.cam.get_screen_center_position())
    var f := clampf(1.0 - d / 900.0, 0.0, 1.0)
    if f <= 0.0:
        return
    s._rattle = minf(s._rattle + 9.0 * f, MAX_RATTLE + 3.0)
    s._kick = (s._kick + Vector2.from_angle(randf() * TAU) * 10.0 * f).limit_length(MAX_KICK)
    s._kick_speed = 7.0
    s._buzz(int(60.0 + 100.0 * f), 0.5 + 0.5 * f)


func _buzz(ms: int, strength: float) -> void:
    var level := SaveData.vibe_strength
    if level < 0.05:
        return
    var now := Time.get_ticks_msec()
    if now - _last_buzz < 45:
        return
    _last_buzz = now
    Input.vibrate_handheld(int(float(ms) * (0.6 + 0.4 * level)), clampf(strength * level, 0.05, 1.0))


func _process(delta: float) -> void:
    if cam == null or not is_instance_valid(cam):
        return
    var level := SaveData.shake_strength
    if level < 0.02:
        cam.offset = Vector2.ZERO
        return
    _kick = _kick.lerp(Vector2.ZERO, 1.0 - exp(-_kick_speed * delta))
    _rattle = move_toward(_rattle, 0.0, (4.0 + _rattle * 5.0) * delta)
    cam.offset = (_kick + Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _rattle) * level
