extends Control
## Career numbers: level, matches, kills and favourite gun.


func _ready() -> void:
    SaveData.ensure_loaded()
    Music.play_track("menu", self)
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    UIKit.add_background(self)
    var st := UIKit.stage(self)
    UIKit.back_button(st, func(): get_tree().change_scene_to_file("res://menu.tscn"))
    UIKit.header(st, "STATS")

    var info := Challenges.level_info(SaveData.xp)
    UIKit.picture(st, "panel", Vector2(140, 110), Vector2(1000, 130))
    UIKit.label(st, "%s   -   LEVEL %d" % [SaveData.player_name, int(info["level"])], Vector2(140, 126), Vector2(1000, 46), 32)
    UIKit.bar(st, Rect2(290, 184, 700, 18), float(info["into"]) / float(info["need"]), UIKit.ICE)
    UIKit.label(st, "%d / %d XP" % [int(info["into"]), int(info["need"])], Vector2(140, 206), Vector2(1000, 26), 16, UIKit.GREY)

    var losses := SaveData.matches - SaveData.wins
    var cells := [
        ["MATCHES", str(SaveData.matches)], ["WINS", str(SaveData.wins)], ["LOSSES", str(losses)],
        ["WIN RATE", "%d%%" % (100 * SaveData.wins / maxi(SaveData.matches, 1))],
        ["KILLS", str(SaveData.total_kills)], ["DEATHS", str(SaveData.total_deaths)],
        ["K / D", "%.2f" % (float(SaveData.total_kills) / float(maxi(SaveData.total_deaths, 1)))],
        ["POWER KILLS", str(SaveData.power_kills)],
        ["BEST MATCH", "%d kills" % SaveData.best_kills], ["BEST STREAK", str(SaveData.best_streak)],
        ["FAVOURITE GUN", _favourite()], ["ACCURACY", "%d%%" % (100 * SaveData.total_hits / maxi(SaveData.total_shots, 1))],
    ]
    for i in cells.size():
        var at := Vector2(140 + (i % 4) * 253.0, 264 + (i / 4) * 140.0)
        UIKit.picture(st, "panel", at, Vector2(241, 126))
        UIKit.label(st, str(cells[i][0]), at + Vector2(0, 16), Vector2(241, 30), 18, UIKit.GREY)
        UIKit.label(st, str(cells[i][1]), at + Vector2(0, 52), Vector2(241, 56), 36 if str(cells[i][1]).length() < 10 else 26)


func _favourite() -> String:
    var best := ""
    var most := 0
    for id in SaveData.weapon_kills:
        if int(SaveData.weapon_kills[id]) > most and WeaponDB.is_weapon(str(id)):
            most = int(SaveData.weapon_kills[id])
            best = str(id)
    return "-" if best == "" else WeaponDB.get_weapon(best).display_name
