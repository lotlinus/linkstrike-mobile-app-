class_name Missions
extends RefCounted
## Long-term goals in tiers. Unlike daily challenges they never reset. Finishing a tier pays XP.

# [save field, text, targets, xp per tier]
const LIST := [
    ["matches", "Play %d matches", [5, 25, 100, 250], [100, 250, 600, 1200]],
    ["wins", "Win %d matches", [1, 10, 50, 150], [100, 300, 800, 1500]],
    ["total_kills", "Get %d kills", [50, 250, 1000, 5000], [150, 350, 900, 2000]],
    ["best_streak", "Reach a %d kill streak", [3, 5, 10, 15], [100, 200, 500, 1000]],
    ["power_kills", "Get %d kills with powers", [5, 25, 100, 400], [120, 300, 700, 1500]],
]


static func value(field: String) -> int:
    match field:
        "matches": return SaveData.matches
        "wins": return SaveData.wins
        "total_kills": return SaveData.total_kills
        "best_streak": return SaveData.best_streak
        "power_kills": return SaveData.power_kills
    return 0


## Pays out every newly reached tier. Returns lines for the results screen.
static func claim() -> Array[String]:
    var lines: Array[String] = []
    for m in LIST:
        var tier := int(SaveData.missions.get(m[0], 0))
        while tier < m[2].size() and value(m[0]) >= int(m[2][tier]):
            SaveData.xp += int(m[3][tier])
            lines.append("%s  +%d XP" % [str(m[1]) % int(m[2][tier]), int(m[3][tier])])
            tier += 1
        SaveData.missions[m[0]] = tier
    return lines


## The unfinished mission closest to its next tier, as "text (have / need)".
static func next_goal() -> String:
    var best := ""
    var best_ratio := -1.0
    for m in LIST:
        var tier := int(SaveData.missions.get(m[0], 0))
        if tier >= m[2].size():
            continue
        var need := int(m[2][tier])
        var have := value(m[0])
        var ratio := float(have) / need
        if ratio > best_ratio:
            best_ratio = ratio
            best = "%s (%d / %d)" % [str(m[1]) % need, have, need]
    return best
