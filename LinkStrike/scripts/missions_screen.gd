extends Control
## Missions: the next tier of each long-term goal.


func _ready() -> void:
    SaveData.ensure_loaded()
    Music.play_track("menu", self)
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    UIKit.add_background(self)
    var st := UIKit.stage(self)
    UIKit.back_button(st, func(): get_tree().change_scene_to_file("res://menu.tscn"))
    UIKit.header(st, "MISSIONS")
    var y := 112.0
    for m in Missions.LIST:
        var tier := int(SaveData.missions.get(m[0], 0))
        var done: bool = tier >= m[2].size()
        var shown := mini(tier, m[2].size() - 1)
        var target := int(m[2][shown])
        var have := mini(Missions.value(m[0]), target)
        UIKit.picture(st, "panel", Vector2(230, y), Vector2(820, 106))
        UIKit.label(st, str(m[1]) % target, Vector2(260, y + 14), Vector2(540, 40), 24, UIKit.FROST, HORIZONTAL_ALIGNMENT_LEFT)
        UIKit.label(st, "ALL DONE" if done else "+%d XP" % int(m[3][shown]), Vector2(800, y + 14), Vector2(220, 40), 24, UIKit.ICE, HORIZONTAL_ALIGNMENT_RIGHT)
        UIKit.bar(st, Rect2(260, y + 70, 540, 14), float(have) / float(target), UIKit.ICE)
        UIKit.label(st, "%d / %d" % [have, target], Vector2(820, y + 58), Vector2(200, 36), 20, UIKit.GREY, HORIZONTAL_ALIGNMENT_RIGHT)
        y += 118.0
