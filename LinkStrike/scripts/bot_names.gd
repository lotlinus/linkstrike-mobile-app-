class_name BotNames
extends RefCounted
## Bot names come from a plain text file, one name per line (lines starting with # are ignored):
##   res://bot_names.txt     inside the project (edit it, then re-export)
##   user://bot_names.txt    optional: if this exists on the device it is used instead
## Each match picks different names at random. If the file is missing or too short, "Bot 7" style names fill in.

const PATHS := ["user://bot_names.txt", "res://bot_names.txt"]
const MAX_LEN := 14


static func _load() -> Array[String]:
    for path in PATHS:
        if not FileAccess.file_exists(path):
            continue
        var f := FileAccess.open(path, FileAccess.READ)
        if f == null:
            continue
        var names: Array[String] = []
        for line in f.get_as_text().split("\n"):
            var n := line.strip_edges()
            if n != "" and not n.begins_with("#"):
                names.append(n.substr(0, MAX_LEN))
        if not names.is_empty():
            return names
    return []


## `count` different names. Never the same as the player's name.
static func pick(count: int, avoid := "") -> Array[String]:
    var pool := _load()
    pool = pool.filter(func(n: String): return n.to_lower() != avoid.to_lower())
    pool.shuffle()
    var out: Array[String] = []
    for i in count:
        out.append(pool[i] if i < pool.size() else "Bot %d" % (i + 1))
    return out
