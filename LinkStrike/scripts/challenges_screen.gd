extends Control
## Daily challenges: today's three goals with progress, plus your level and XP.


func _ready() -> void:
    SaveData.ensure_loaded()
    Music.play_track("menu", self)
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    UIKit.add_background(self, 0.35)
    var st := UIKit.stage(self)
    UIKit.back_button(st, func(): get_tree().change_scene_to_file("res://menu.tscn"))
    UIKit.header(st, "DAILY CHALLENGES")
    UIKit.panel(st, Rect2(250, 96, 780, 590), "")

    var info := Challenges.level_info(SaveData.xp)
    UIKit.label(st, "LEVEL %d" % int(info["level"]), Vector2(290, 170), Vector2(300, 44), 34, UIKit.ORANGE, HORIZONTAL_ALIGNMENT_LEFT)
    UIKit.label(st, "%d / %d XP" % [int(info["into"]), int(info["need"])], Vector2(690, 170), Vector2(300, 44), 22, UIKit.GREY, HORIZONTAL_ALIGNMENT_RIGHT, 3)
    _bar(st, Rect2(290, 218, 700, 16), float(info["into"]) / float(info["need"]), UIKit.ORANGE)

    UIKit.label(st, "TODAY'S CHALLENGES", Vector2(290, 252), Vector2(400, 36), 22, UIKit.FROST, HORIZONTAL_ALIGNMENT_LEFT)
    UIKit.label(st, "New ones every day", Vector2(690, 252), Vector2(300, 36), 16, UIKit.GREY, HORIZONTAL_ALIGNMENT_RIGHT, 3)
    var y := 300.0
    for it in Challenges.items():
        _row(st, y, it)
        y += 118.0


func _row(st: Control, y: float, it: Dictionary) -> void:
    var done: bool = it["done"]
    var back := ColorRect.new()
    back.color = Color("#a0b2d0")
    back.position = Vector2(286, y)
    back.size = Vector2(708, 104)
    st.add_child(back)
    var inner := ColorRect.new()
    inner.color = Color.WHITE if not done else Color("#e2f4e2")
    inner.position = Vector2(290, y + 4)
    inner.size = Vector2(700, 96)
    st.add_child(inner)
    UIKit.label(st, Challenges.describe(it), Vector2(310, y + 8), Vector2(520, 44), 24, UIKit.FROST, HORIZONTAL_ALIGNMENT_LEFT)
    UIKit.label(st, "+%d XP" % int(it["xp"]), Vector2(840, y + 8), Vector2(140, 44), 24, UIKit.ORANGE, HORIZONTAL_ALIGNMENT_RIGHT)
    if it["kind"] == "weapon" and not done:
        var id := str(it["weapon"])
        var equip := Button.new()
        equip.text = "EQUIPPED" if SaveData.weapon == id else "EQUIP"
        equip.disabled = SaveData.weapon == id
        equip.position = Vector2(700, y + 10)
        equip.size = Vector2(130, 44)
        equip.pressed.connect(func():
            SaveData.weapon = id
            SaveData.save()
            get_tree().reload_current_scene())
        st.add_child(equip)
    var target := int(it["target"])
    var progress := mini(int(it["progress"]), target)
    _bar(st, Rect2(310, y + 66, 520, 14), float(progress) / float(target), Color("#1f8f3a") if done else UIKit.ORANGE)
    var text := "DONE" if done else "%d / %d" % [progress, target]
    UIKit.label(st, text, Vector2(840, y + 54), Vector2(140, 36), 20, Color("#1f8f3a") if done else UIKit.GREY, HORIZONTAL_ALIGNMENT_RIGHT, 3)


func _bar(st: Control, r: Rect2, ratio: float, color: Color) -> void:
    var back := ColorRect.new()
    back.color = Color("#a0b2d0")
    back.position = r.position - Vector2(2, 2)
    back.size = r.size + Vector2(4, 4)
    st.add_child(back)
    var track := ColorRect.new()
    track.color = Color("#c5d2ea")
    track.position = r.position
    track.size = r.size
    st.add_child(track)
    var fill := ColorRect.new()
    fill.color = color
    fill.position = r.position
    fill.size = Vector2(r.size.x * clampf(ratio, 0.0, 1.0), r.size.y)
    st.add_child(fill)
