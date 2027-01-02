extends Control
## LAN screen. First HOST or LINK UP (with a room code); then the lobby,
## where the host picks mode, map, bots and difficulty and starts the match.

const Match := preload("res://scripts/main.gd")

var _st: Control
var _page: Control
var _list: VBoxContainer       # room list, or player list in the lobby
var _status: Label
var _info: Label
var _ip: LineEdit
var _options: Array = []       # the host's four setting buttons


func _ready() -> void:
    SaveData.ensure_loaded()
    SaveData.save()                       # keeps the rejoin token
    Music.play_track("menu", self)
    MatchConfig.tutorial = false
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    UIKit.add_background(self, 0.45)
    _st = UIKit.stage(self)
    UIKit.back_button(_st, _back)
    UIKit.label(_st, "LAN PLAY", Vector2(340, 24), Vector2(600, 56), 40)
    Lan.lobby_changed.connect(_show_members)
    Lan.joined.connect(_show_lobby)
    Lan.lost.connect(_on_lost)
    Lan.match_starting.connect(_on_match_starting)
    if Lan.role == Lan.NONE:
        _show_browser(Lan.notice)
    else:
        _show_lobby()                     # back from a match
    Lan.notice = ""
    if Lan.host_on_open:
        Lan.host_on_open = false
        if Lan.role == Lan.NONE:
            _host()


func _exit_tree() -> void:
    Lan.stop_scan()


func _new_page() -> void:
    if _page != null:
        _page.queue_free()
    _page = Control.new()
    _st.add_child(_page)
    _list = null
    _info = null
    _ip = null
    _options = []


func _button(text: String, pos: Vector2, width: float, action: Callable, kind := "dark") -> UIButton:
    var b := UIButton.make(text, kind, width, 22)
    b.position = pos
    b.pressed.connect(action)
    _page.add_child(b)
    return b


func _column(pos: Vector2, size: Vector2) -> VBoxContainer:
    var back := ColorRect.new()
    back.color = UIKit.GUNMETAL
    back.position = pos
    back.size = size
    _page.add_child(back)
    var box := VBoxContainer.new()
    box.position = pos + Vector2(20, 16)
    box.size = size - Vector2(40, 32)
    box.add_theme_constant_override("separation", 10)
    _page.add_child(box)
    return box


func _row(text: String, size := 24, color := UIKit.FROST) -> Label:
    var l := Label.new()
    l.text = text
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", color)
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.custom_minimum_size = Vector2(600, 0)
    _list.add_child(l)
    return l


# ------------------------------------------------------------------ host or link up
# A room code is a word plus the last part of the host's address (CAT12), so a joiner
# connects straight to it without searching. The word is only there to make it easy to say.

const WORDS := ["CAT", "LION", "BOMB", "BALL", "STAR", "FISH", "KING", "TREE"]

var _word := "CAT"
var _number := ""
var _code: Label
var _tries: Array = []          # addresses still to try for the typed code
var _attempt := 0


func _show_browser(notice := "") -> void:
    _tries = []
    _attempt += 1
    Lan.leave()
    Lan.stop_scan()
    _new_page()
    _button("HOST", Vector2(240, 220), 360.0, _host, "orange")
    _button("LINK UP", Vector2(680, 220), 360.0, _show_join, "orange")
    if Lan.rejoin_available():
        _button("REJOIN MATCH", Vector2(480, 400), 320.0, func(): _join(Lan.rejoin_ip))
    _button("Use full address", Vector2(500, 500), 280.0, _show_address)
    _status = _note(notice if notice != "" else "All phones must be on the same Wi-Fi or hotspot.")


func _note(text: String) -> Label:
    var l := UIKit.label(_page, text, Vector2(60, 610), Vector2(1160, 80), 22, UIKit.NAVY)
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    return l


func _show_join() -> void:
    _new_page()
    _number = ""
    for i in WORDS.size():
        _button(WORDS[i], Vector2(100 + (i % 2) * 230, 210 + int(i / 2) * 86), 210.0, _pick_word.bind(WORDS[i]))
    var keys := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "DEL", "0"]
    for i in keys.size():
        _button(keys[i], Vector2(640 + (i % 3) * 170, 210 + int(i / 3) * 86), 150.0, _key.bind(keys[i]))
    _code = UIKit.label(_page, "", Vector2(340, 100), Vector2(600, 80), 60, UIKit.NAVY)
    _button("LINK UP", Vector2(480, 550), 320.0, _link_up, "orange")
    _status = _note("Tap the word, then the number your host reads out.")
    _refresh_code()


func _pick_word(word: String) -> void:
    _word = word
    _refresh_code()


func _key(key: String) -> void:
    if key == "DEL":
        _number = _number.left(-1)
    elif _number.length() < 3:
        _number += key
    _refresh_code()


func _refresh_code() -> void:
    _code.text = _word + (_number if _number != "" else "__")


func _link_up() -> void:
    var last := int(_number)
    if _number == "" or last < 1 or last > 254:
        _status.text = "Type the number in your host's code."
        return
    _tries = []
    for ip in Lan.local_ips():
        var address := "%s.%d" % [ip.get_slice(".", 0) + "." + ip.get_slice(".", 1) + "." + ip.get_slice(".", 2), last]
        if not address in _tries:
            _tries.append(address)
    _try_next()


## Tries each network this phone is on, five seconds each.
func _try_next() -> void:
    _attempt += 1
    var mine := _attempt
    if _tries.is_empty():
        Lan.leave()
        _status.text = "Room not found. Check the code, and that you're on the same hotspot."
        return
    _join(_tries.pop_front())
    _status.text = "Linking up..."
    get_tree().create_timer(5.0).timeout.connect(func():
        if mine == _attempt and is_inside_tree():
            _try_next())


func _show_address() -> void:
    _new_page()
    _ip = LineEdit.new()
    _ip.placeholder_text = "192.168.x.x"
    _ip.alignment = HORIZONTAL_ALIGNMENT_CENTER
    _ip.add_theme_font_size_override("font_size", 28)
    _ip.position = Vector2(480, 200)
    _ip.size = Vector2(320, 56)
    _page.add_child(_ip)
    _button("JOIN", Vector2(500, 290), 280.0, func(): _join(_ip.text), "orange")
    _status = _note("Ask your host for the address shown in their lobby.")


func _codes() -> Array:
    return Lan.local_ips().map(func(ip): return _word + str(ip).get_slice(".", 3))


func _host() -> void:
    var err: String = Lan.host_start(Match.my_profile(), _settings())
    if err != "":
        _status.text = err
        return
    _word = WORDS.pick_random()
    Lan.room = _codes()[0]
    _show_lobby()


func _join(ip: String) -> void:
    if ip.strip_edges() == "":
        _status.text = "Type the host's address first."
        return
    var err: String = Lan.join(ip, Match.my_profile())
    _status.text = err if err != "" else "Connecting..."


func _on_lost(reason: String) -> void:
    if _tries.is_empty():
        _show_browser(reason)
    else:
        _try_next()


# ------------------------------------------------------------------ lobby

func _settings() -> Dictionary:
    return {"map": MatchConfig.MAP_NAMES[MatchConfig.map_index], "mode": MatchConfig.MODE_NAMES[MatchConfig.mode_index],
        "bots": MatchConfig.bot_count, "difficulty": MatchConfig.DIFFICULTY_NAMES[MatchConfig.difficulty]}


func _show_lobby() -> void:
    _new_page()
    _list = _column(Vector2(60, 130), Vector2(680, 480))
    _attempt += 1               # linked up: stop trying other addresses
    _tries = []
    _info = UIKit.label(_page, "", Vector2(60, 630), Vector2(1160, 60), 20, UIKit.NAVY)
    if Lan.is_host():
        for i in 3:
            _options.append(_button("", Vector2(830, 130.0 + i * 96.0), 320.0, _cycle.bind(i)))
        _button("START MATCH", Vector2(830, 530), 320.0, _begin, "orange")
    _show_members()


func _show_members() -> void:
    if _list == null or Lan.role == Lan.NONE:
        return
    for c in _list.get_children():
        c.queue_free()
    _row("ROOM CODE", 20, UIKit.GREY)
    _row(Lan.room, 64, UIKit.ICE)
    for id in Lan.order:
        var text := str(Lan.members[id]["name"])
        text += "  (host)" if id == 1 else ""
        text += "  (you)" if id == Lan.my_id() else ""
        _row(text)
    var s: Dictionary = Lan.settings
    if Lan.is_host():
        var st := _settings()
        _options[0].text = "MAP:  %s" % st["map"]
        _options[1].text = "BOTS:  %d" % st["bots"]
        _options[2].text = "DIFFICULTY:  %s" % st["difficulty"]
        var others := Lan.local_ips().slice(1).map(func(ip): return Lan.room.rstrip("0123456789") + str(ip).get_slice(".", 3))
        _info.text = "Tell friends: %s%s    Address: %s" % [Lan.room,
            "" if others.is_empty() else " (or " + ", ".join(others) + ")", ", ".join(Lan.local_ips())]
    else:
        _info.text = "%s - %s - bots: %d (%s). Waiting for the host to start." % [
            s.get("mode", ""), s.get("map", ""), s.get("bots", 0), s.get("difficulty", "")]


func _cycle(which: int) -> void:
    match which:
        0: MatchConfig.map_index = (MatchConfig.map_index + 1) % MatchConfig.MAPS.size()
        1: MatchConfig.bot_count = (MatchConfig.bot_count + 1) % (MatchConfig.MAX_BOTS + 1)
        2: MatchConfig.difficulty = (MatchConfig.difficulty + 1) % MatchConfig.DIFFICULTY_NAMES.size()
    Lan.set_settings(_settings())


func _begin() -> void:
    if Lan.is_host():
        get_tree().change_scene_to_file("res://main.tscn")     # main.gd sends everyone the setup


func _on_match_starting(_info_in: Dictionary) -> void:
    get_tree().change_scene_to_file("res://main.tscn")


func _back() -> void:
    if Lan.role == Lan.NONE:
        get_tree().change_scene_to_file("res://menu.tscn")
    else:
        _show_browser()
