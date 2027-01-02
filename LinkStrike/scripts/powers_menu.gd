extends Control
## Pick up to 4 of the 12 powers. The card on the left describes the last one tapped.

const COLS := 6

var _cells := {}          # id -> {"back": ColorRect, "mark": Label}
var _picks: Array = []
var _shown := "laser"
var _count: Label
var _name: Label
var _role: Label
var _desc: Label
var _big: TextureRect


func _ready() -> void:
    SaveData.ensure_loaded()
    Music.play_track("menu", self)
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    UIKit.add_background(self, 0.45)
    var st := UIKit.stage(self)
    UIKit.back_button(st, func(): get_tree().change_scene_to_file("res://menu.tscn"))
    UIKit.label(st, "POWER UPS", Vector2(340, 24), Vector2(600, 56), 40)
    _picks = SaveData.powers.duplicate()
    if not _picks.is_empty():
        _shown = str(_picks[0])

    var card := ColorRect.new()
    card.color = UIKit.GUNMETAL
    card.position = Vector2(30, 120)
    card.size = Vector2(340, 560)
    st.add_child(card)
    _big = _icon_rect(card, Vector2(95, 24), 150.0)
    _name = UIKit.label(card, "", Vector2(10, 190), Vector2(320, 40), 30)
    _role = UIKit.label(card, "", Vector2(10, 232), Vector2(320, 28), 18, UIKit.ICE)
    _desc = UIKit.label(card, "", Vector2(24, 276), Vector2(292, 170), 20)
    _desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _count = UIKit.label(card, "", Vector2(10, 480), Vector2(320, 40), 24)

    for i in Powers.LIST.size():
        var id := str(Powers.LIST[i]["id"])
        var back := ColorRect.new()
        back.position = Vector2(400.0 + float(i % COLS) * 142.0, 260.0 + float(i / COLS) * 141.0)
        back.size = Vector2(132, 132)
        st.add_child(back)
        var icon := _icon_rect(back, Vector2(20, 8), 92.0)
        icon.texture = Powers.icon(id)
        if not Progress.is_unlocked(id):
            icon.modulate = Color(1, 1, 1, 0.25)
            UIKit.label(back, "LEVEL %d" % Progress.unlock_level(id), Vector2(0, 40), Vector2(132, 30), 22, Color.WHITE)
        UIKit.label(back, str(Powers.LIST[i]["name"]), Vector2(0, 102), Vector2(132, 26), 14, UIKit.FROST, HORIZONTAL_ALIGNMENT_CENTER, 3)
        var mark := UIKit.label(back, "", Vector2(96, 2), Vector2(32, 30), 22, UIKit.ICE)
        var tap := Button.new()
        tap.flat = true
        tap.size = back.size
        tap.pressed.connect(_tap.bind(id))
        back.add_child(tap)
        _cells[id] = {"back": back, "mark": mark}
    _refresh()


func _icon_rect(parent: Control, pos: Vector2, box: float) -> TextureRect:
    var t := TextureRect.new()
    t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    t.position = pos
    t.size = Vector2(box, box)
    t.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(t)
    return t


func _tap(id: String) -> void:
    _shown = id
    if id in _picks:
        _picks.erase(id)
    elif _picks.size() < Powers.MAX_PICKS and Progress.is_unlocked(id):
        _picks.append(id)
    SaveData.powers = _picks.duplicate()
    SaveData.save()
    _refresh()


func _refresh() -> void:
    var info := Powers.info(_shown)
    _big.texture = Powers.icon(_shown)
    _name.text = str(info["name"])
    _role.text = "%s   -   %d s cooldown" % [str(info["role"]).to_upper(), int(info["cd"])]
    _desc.text = str(info["desc"])
    _count.text = "Picked %d of %d" % [_picks.size(), Powers.MAX_PICKS]
    if _picks.size() >= Powers.MAX_PICKS and not (_shown in _picks):
        _count.text = "Full: drop one first"
    if not Progress.is_unlocked(_shown):
        _count.text = "Unlocks at level %d" % Progress.unlock_level(_shown)
    for id in _cells:
        var at := _picks.find(id)
        _cells[id]["back"].color = Color("#a9c8ff") if at >= 0 else Color(UIKit.GUNMETAL, 0.85)
        _cells[id]["mark"].text = str(at + 1) if at >= 0 else ""
