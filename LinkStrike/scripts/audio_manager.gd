class_name AudioManager
extends Node
## Plays sound effects from res://sfx/<key>.wav through a small pool of players.
## Quieter with distance from `listener`. Volume comes from the Settings screen.
## Use:  AudioManager.play("explosion", world_position)

const POOL := 12
const HEARING_RANGE := 1600.0

static var instance: AudioManager

var listener: Node2D

var _players: Array[AudioStreamPlayer] = []
var _cache := {}


static func shot_key(weapon_id: String) -> String:
    if not ResourceLoader.exists("res://sfx/shot_%s.wav" % weapon_id):
        weapon_id = WeaponDB.base_of(weapon_id)
    return "shot_" + weapon_id         # sfx/shot_vosk.wav, shot_zyrek.wav ...


static func play(key: String, pos: Vector2 = Vector2.INF, extra_db: float = 0.0) -> void:
    if instance != null and is_instance_valid(instance):
        instance._play(key, pos, extra_db)


static func has(key: String) -> bool:
    return instance != null and is_instance_valid(instance) and instance._stream(key) != null


func _ready() -> void:
    instance = self
    SaveData.ensure_loaded()
    for i in POOL:
        var p := AudioStreamPlayer.new()
        add_child(p)
        _players.append(p)


func _exit_tree() -> void:
    if instance == self:
        instance = null


func _stream(key: String) -> AudioStream:
    if _cache.has(key):
        return _cache[key]
    var s: AudioStream = null
    for ext in ["wav", "mp3", "ogg"]:
        var path := "res://sfx/%s.%s" % [key, ext]
        if ResourceLoader.exists(path):
            s = load(path)
            break
    _cache[key] = s
    return s


func _play(key: String, pos: Vector2, extra_db: float) -> void:
    var stream := _stream(key)
    if stream == null:
        return
    if SaveData.sfx_vol <= 0.01:
        return
    var db: float = linear_to_db(SaveData.sfx_vol) + extra_db
    if pos != Vector2.INF and listener != null and is_instance_valid(listener):
        var gain := clampf(1.0 - pos.distance_to(listener.global_position) / HEARING_RANGE, 0.0, 1.0)
        if gain <= 0.03:
            return
        db += linear_to_db(gain)
    var player: AudioStreamPlayer = _players[0]
    for p in _players:
        if not p.playing:
            player = p
            break
    player.stream = stream
    player.volume_db = db
    player.pitch_scale = randf_range(0.94, 1.06)
    player.play()
