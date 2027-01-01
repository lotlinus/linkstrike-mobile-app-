class_name WeaponDB
extends RefCounted
## Every weapon is read from res://packs/weapons_*/pack.json (stats, label and art placement),
## plus labels/colours for the non-weapon pickups. Never change an id once released.

const LABELS := {"health": "+"}
const COLORS := {"health": Color("#e05050")}
const WEAPON_PICKUP_COLOR := Color("#f0b040")
const BUILT_IN := ["weapons_energy", "weapons_classic"]     # this order is used by menus and LAN

static var _cache := {}
static var _extra := {}             # id -> {label, art}


static func get_weapon(id: String) -> WeaponData:
    if _cache.is_empty():
        _build()
    return _cache.get(id)


static func is_weapon(id: String) -> bool:
    return get_weapon(id) != null


static func pickup_color(id: String) -> Color:
    return COLORS.get(id, WEAPON_PICKUP_COLOR)


static func pickup_label(id: String) -> String:
    if LABELS.has(id):
        return LABELS[id]
    return str(_extra[id]["label"]) if get_weapon(id) != null else "?"


## Where the hand holds the gun art and where bullets leave it ({} if unknown).
static func art_spec(id: String) -> Dictionary:
    if get_weapon(id) == null:
        return {}
    var a: Dictionary = _extra[id]["art"]
    return {"length": float(a["length"]), "grip": Vector2(a["grip"][0], a["grip"][1]),
        "muzzle": Vector2(a["muzzle"][0], a["muzzle"][1])}


static func _build() -> void:
    var folders := BUILT_IN.duplicate()
    for folder in DirAccess.get_directories_at("res://packs"):
        if folder.begins_with("weapons_") and not folder in folders:
            folders.append(folder)
    for folder in folders:
        var pack: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://packs/%s/pack.json" % folder))
        if not pack is Dictionary:
            push_error("Missing weapon pack %s (is *.json in the export filter?)" % folder)
            continue
        for item in pack["items"]:
            var w := WeaponData.new()
            for key in item:
                var now: Variant = w.get(key)
                match typeof(now):
                    TYPE_NIL: pass                      # label and art
                    TYPE_COLOR: w.set(key, Color(str(item[key])))
                    _: w.set(key, type_convert(item[key], typeof(now)))
            _cache[w.id] = w
            _extra[w.id] = {"label": item["label"], "art": item["art"]}


## Bots: half of the time swap a gun for another one built on it (energy -> classic).
static func maybe_classic(id: String) -> String:
    if _cache.is_empty():
        _build()
    for other in _cache:
        if _cache[other].base == id and randf() < 0.5:
            return other
    return id


static func base_of(id: String) -> String:
    var w := get_weapon(id)
    return id if w == null or w.base == "" else w.base


static func ids_in(group: String) -> Array:
    if _cache.is_empty():
        _build()
    return _cache.keys().filter(func(i): return _cache[i].group == group)
