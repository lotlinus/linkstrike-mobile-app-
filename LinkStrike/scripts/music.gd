class_name Music
extends Node
## Background music. One player that survives scene changes, so a track keeps playing from the
## menu into the settings screen without restarting.
##
## Put your tracks in res://music/ as  menu.ogg  and  match.ogg  (.mp3 or .wav also work; ogg is
## preferred when several exist). For variety add match_2.ogg, match_3.ogg ... and one is picked at
## random for each match. The silent placeholders (menu.wav, match.wav) are used when there is no
## better file, so delete or ignore them once your tracks are in.

const EXTENSIONS := ["ogg", "mp3", "wav"]
const MAX_VARIANTS := 6

static var _node: Music

var _player: AudioStreamPlayer
var _current := ""


## kind: "menu" or "match". `from` is any node in the scene (used to reach the scene tree).
static func play_track(kind: String, from: Node) -> void:
    if _node == null or not is_instance_valid(_node):
        _node = Music.new()
        _node.name = "Music"
        from.get_tree().root.add_child.call_deferred(_node)
        _node._setup.call_deferred(kind)
    else:
        _node._start(kind)


static func refresh_volume() -> void:
    if _node != null and is_instance_valid(_node):
        _node._apply_volume()


func _setup(kind: String) -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS     # keeps playing while a match is paused
    _player = AudioStreamPlayer.new()
    add_child(_player)
    _player.finished.connect(_on_finished)
    _start(kind)


func _start(kind: String) -> void:
    if kind == _current and _player.playing:
        return
    _current = kind
    var stream := _pick_stream(kind)
    _player.stream = stream
    _apply_volume()
    if stream != null:
        _player.play()
    else:
        _player.stop()


func _on_finished() -> void:
    if _current != "":
        var stream := _pick_stream(_current)
        if stream != null:
            _player.stream = stream
            _player.play()


func _apply_volume() -> void:
    if _player == null:
        return
    _player.volume_db = -80.0 if SaveData.music_vol <= 0.01 else linear_to_db(SaveData.music_vol)


## All files for this kind: menu -> menu.*, match -> match.*, match_2.*, ... ; one is chosen at random.
func _pick_stream(kind: String) -> AudioStream:
    var found: Array[String] = []
    for i in range(1, MAX_VARIANTS + 1):
        var base := "res://music/%s" % (kind if i == 1 else "%s_%d" % [kind, i])
        for ext in EXTENSIONS:
            if ResourceLoader.exists(base + "." + ext):
                found.append(base + "." + ext)
                break
    if found.is_empty():
        return null
    return load(found.pick_random()) as AudioStream
