class_name Progress
extends RefCounted
## What unlocks at which level, weapon badges, and records against friends.
## Change the numbers here to tune how fast things arrive.

# id: [level, name shown to the player]. Anything not listed is free from the start.
const UNLOCKS := {
    "armour": [2, "Armour"], "freeze": [3, "Freeze"], "noise": [4, "Noise Maker"], "gravity": [5, "Gravity"],
    "catalyst": [6, "Catalyst"], "vase": [7, "Vase of Evil"], "rewind": [8, "Time Reverse"], "mirror": [9, "Mirror of Vanity"],
    "hair_style.classic.mohawk": [2, "Mohawk"], "hair_style.classic.dreads": [5, "Dreads"],
    "hair_style.classic.braids": [8, "Braids"], "hair_style.classic.hightop": [11, "High top"],
    "facial_hair.classic.handlebar": [3, "Handlebar moustache"], "facial_hair.classic.braided": [9, "Braided beard"],
    "facial_hair.classic.forked": [13, "Forked beard"],
    "hair_color.classic.blue": [4, "Blue hair"], "hair_color.classic.green": [6, "Green hair"],
    "hair_color.classic.purple": [7, "Purple hair"], "hair_color.classic.pink": [10, "Pink hair"],
    "hair_color.classic.teal": [12, "Teal hair"],
    "skin.metallic.bronze": [6, "Bronze skin"], "skin.metallic.copper": [9, "Copper skin"],
    "skin.metallic.steel": [12, "Steel skin"], "skin.metallic.rose": [14, "Rose skin"],
    "skin.metallic.chrome": [16, "Chrome skin"], "skin.metallic.gold": [20, "Gold skin"],
}
const POWER_IDS := ["armour", "freeze", "noise", "gravity", "catalyst", "vase", "rewind", "mirror"]

const BADGE_KILLS := [25, 100, 250]
const BADGE_NAMES := ["bronze", "silver", "gold"]

const GHOST_XP := 150           # first time you beat a friend's Ghost


static func level() -> int:
    return int(Challenges.level_info(SaveData.xp)["level"])


static func unlock_level(id: String) -> int:
    return int(UNLOCKS[id][0]) if UNLOCKS.has(id) else 1


static func is_unlocked(id: String) -> bool:
    if not UNLOCKS.has(id) or id in SaveData.owned:
        return true
    if SaveData.all_powers and id in POWER_IDS:
        return true
    return level() >= unlock_level(id)


## Names of everything that opened up when you went from one level to another.
static func unlocked_between(before: int, after: int) -> Array:
    var out: Array = []
    for id in UNLOCKS:
        var at := unlock_level(id)
        if at > before and at <= after and not (id in SaveData.owned) and not (SaveData.all_powers and id in POWER_IDS):
            out.append(str(UNLOCKS[id][1]))
    return out


## "Armour at level 2", or "" when there is nothing left.
static func next_unlock() -> String:
    var best := ""
    var best_level := 1000
    for id in UNLOCKS:
        var at := unlock_level(id)
        if at < best_level and not is_unlocked(id):
            best_level = at
            best = "%s at level %d" % [str(UNLOCKS[id][1]), at]
    return best


## 0 = no badge yet, 1 bronze, 2 silver, 3 gold.
static func badge_tier(weapon_id: String) -> int:
    var kills := int(SaveData.weapon_kills.get(weapon_id, 0))
    var tier := 0
    for need in BADGE_KILLS:
        if kills >= need:
            tier += 1
    return tier


static func badge_texture(tier: int) -> Texture2D:
    return UIKit.tex("badge_" + str(BADGE_NAMES[clampi(tier - 1, 0, 2)]))


## The daily challenge that is closest to done, as a reason to play once more.
static func daily_nudge() -> String:
    var best := ""
    var best_left := 2.0
    for it in Challenges.items():
        if it["done"]:
            continue
        var kind := str(it["kind"])
        var left := int(it["target"]) - int(it["progress"])
        var share := float(left) / maxf(1.0, float(it["target"]))
        var text := "Daily: " + Challenges.describe(it)
        match kind:
            "kills": text = "%d more kill%s to finish a daily" % [left, "" if left == 1 else "s"]
            "weapon": text = "%d more %s kill%s to finish a daily" % [left, WeaponDB.get_weapon(str(it["weapon"])).display_name, "" if left == 1 else "s"]
            "win": text = "%d more win%s to finish a daily" % [left, "" if left == 1 else "s"]
            "play": text = "%d more match%s to finish a daily" % [left, "" if left == 1 else "es"]
            "multi": text = "%d more double kill%s to finish a daily" % [left, "" if left == 1 else "s"]
            _: share = 1.0        # streaks and accuracy are all-or-nothing
        if share < best_left:
            best_left = share
            best = text
    return best


## Saved head-to-head record against one friend.
static func rival(friend: String) -> Dictionary:
    var r: Variant = SaveData.rivals.get(friend, {})
    return r if r is Dictionary else {}


static func rival_line(friend: String) -> String:
    var r := rival(friend)
    if int(r.get("matches", 0)) == 0:
        return ""
    return "You %d - %d %s  (%d match%s)" % [int(r.get("you", 0)), int(r.get("them", 0)), friend,
        int(r["matches"]), "" if int(r["matches"]) == 1 else "es"]
