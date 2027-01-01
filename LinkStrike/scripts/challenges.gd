class_name Challenges
extends RefCounted
## Daily challenges and player level. Three challenges per day (the same set all day, chosen from the
## date), progress is saved on the phone. Finishing one gives XP; XP raises your level.
## Add a challenge type: add an entry to KINDS and a line in _progress_for().

# kind: [text, targets by difficulty, xp by difficulty]
const KINDS := {
    "kills": ["Get %d kills", [8, 12, 20], [80, 120, 200]],
    "weapon": ["Get %d kills with the %s", [4, 6, 10], [100, 150, 230]],
    "win": ["Win %d match", [1, 1, 2], [120, 120, 220]],
    "play": ["Play %d matches", [2, 3, 5], [70, 100, 160]],
    "streak": ["Reach a %d kill streak", [3, 4, 5], [90, 130, 190]],
    "multi": ["Get %d double kills", [1, 2, 3], [90, 140, 200]],
    "accuracy": ["Finish a match with %d%% accuracy", [35, 45, 55], [90, 130, 190]],
}
const GUNS := ["vosk", "zyrek", "gnashar", "thrael", "kharn", "brakk", "xurath", "vrask"]


static func today() -> String:
    return Time.get_date_string_from_system()


## Makes today's set if the saved one is from another day.
static func ensure_today() -> void:
    SaveData.ensure_loaded()
    if str(SaveData.daily.get("date", "")) == today():
        return
    var rng := RandomNumberGenerator.new()
    rng.seed = today().hash()
    var kinds: Array = KINDS.keys()
    var items: Array = []
    while items.size() < 3:
        var k: String = kinds[rng.randi() % kinds.size()]
        var dup := false
        for it in items:
            if it["kind"] == k:
                dup = true
        if dup:
            continue
        var tier := rng.randi() % 3
        var item := {"kind": k, "target": KINDS[k][1][tier], "xp": KINDS[k][2][tier], "progress": 0, "done": false, "weapon": ""}
        if k == "weapon":
            item["weapon"] = GUNS[rng.randi() % GUNS.size()]
        items.append(item)
    SaveData.daily = {"date": today(), "items": items}
    SaveData.save()


static func items() -> Array:
    ensure_today()
    return SaveData.daily["items"]


static func describe(item: Dictionary) -> String:
    var fmt: String = KINDS[item["kind"]][0]
    if item["kind"] == "weapon":
        return fmt % [int(item["target"]), WeaponDB.get_weapon(str(item["weapon"])).display_name]
    return fmt % int(item["target"])


static func done_count() -> int:
    var n := 0
    for it in items():
        if it["done"]:
            n += 1
    return n


## Level from total XP: level 1 -> 2 needs 300, then 400, 500 ...
static func level_info(xp: int) -> Dictionary:
    var level := 1
    var left := xp
    while level < 99 and left >= 200 + 100 * level:
        left -= 200 + 100 * level
        level += 1
    return {"level": level, "into": left, "need": 200 + 100 * level}


## stats: kills, won, best_streak, kills_by, multikills, accuracy, shots. Returns what to show on the results screen.
static func apply_match(stats: Dictionary) -> Dictionary:
    ensure_today()
    var before := int(level_info(SaveData.xp)["level"])
    var match_xp := 40 + int(stats["kills"]) * 10 + (100 if stats["won"] else 0)
    var completed: Array[String] = []
    var bonus := 0
    for it in SaveData.daily["items"]:
        if it["done"]:
            continue
        it["progress"] = _progress_for(it, stats)
        if int(it["progress"]) >= int(it["target"]):
            it["done"] = true
            bonus += int(it["xp"])
            completed.append("%s  +%d XP" % [describe(it), int(it["xp"])])
    SaveData.xp += match_xp + bonus
    SaveData.save()
    return {"match_xp": match_xp, "completed": completed, "level_before": before,
            "level_after": int(level_info(SaveData.xp)["level"])}


static func _progress_for(it: Dictionary, s: Dictionary) -> int:
    var p := int(it["progress"])
    match str(it["kind"]):
        "kills": return p + int(s["kills"])
        "weapon": return p + int((s["kills_by"] as Dictionary).get(str(it["weapon"]), 0))
        "win": return p + (1 if s["won"] else 0)
        "play": return p + 1
        "streak": return maxi(p, int(s["best_streak"]))
        "multi": return p + int(s["multikills"])
        "accuracy": return maxi(p, int(s["accuracy"])) if int(s["shots"]) >= 20 else p
    return p
