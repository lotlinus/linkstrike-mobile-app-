class_name Powers
extends RefCounted
## The 24 powers. Pick any 4. The effects are in power_set.gd.

const MAX_PICKS := 4
const DEFAULT := ["laser", "shield", "teleport", "thunder"]

const LIST := [
    {"id": "gravity", "name": "Gravity", "role": "Control", "cd": 22.0, "icon": "art_gravity.png", "sound": "art_gravity", "color": "#9b6bff",
        "desc": "Slams nearby enemies to the ground. They can't use their jetpack for 3 seconds."},
    {"id": "laser", "name": "Laser Eyes", "role": "Attack", "cd": 14.0, "icon": "art_laser.png", "sound": "art_laser", "color": "#ff4a3a",
        "desc": "Fires a piercing laser along your aim that hits everyone in line for 38 damage."},
    {"id": "rewind", "name": "Time Reverse", "role": "Defense", "cd": 28.0, "icon": "art_rewind.png", "sound": "art_rewind", "color": "#58e0ff",
        "desc": "Rewinds you to where you were 3 seconds ago, with the health you had."},
    {"id": "thunder", "name": "Thunder Bolt", "role": "Attack", "cd": 16.0, "icon": "art_thunder.png", "sound": "art_thunder", "color": "#ffe066",
        "desc": "Calls lightning on the nearest enemy for 45 damage and a short stun."},
    {"id": "armour", "name": "Armour", "role": "Defense", "cd": 26.0, "icon": "art_armour.png", "sound": "art_shield", "color": "#7ec4ff",
        "desc": "Wraps you in 60 points of armour that soaks damage for 10 seconds."},
    {"id": "noise", "name": "Noise Maker", "role": "Control", "cd": 15.0, "icon": "art_noise.png", "sound": "art_noise", "color": "#ffd27a",
        "desc": "A sonic blast throws nearby enemies back and stuns them for a moment."},
    {"id": "catalyst", "name": "Catalyst", "role": "Attack", "cd": 24.0, "icon": "art_catalyst.png", "sound": "art_power", "color": "#7dff7a",
        "desc": "Boosts your damage by 50% for 6 seconds."},
    {"id": "vase", "name": "Vase of Evil", "role": "Attack", "cd": 20.0, "icon": "art_vase.png", "sound": "art_curse", "color": "#c266ff",
        "desc": "Drops a cursed vase that fills the area with smoke, hurting enemies inside for 5 seconds."},
    {"id": "shield", "name": "Shield Aura", "role": "Defense", "cd": 28.0, "icon": "art_shield.png", "sound": "art_shield", "color": "#62f0ff",
        "desc": "A bubble blocks all damage for 2.5 seconds."},
    {"id": "freeze", "name": "Freeze", "role": "Control", "cd": 26.0, "icon": "art_freeze.png", "sound": "art_freeze", "color": "#bfeaff",
        "desc": "Freezes nearby enemies solid for 2 seconds. They can't move or shoot."},
    {"id": "teleport", "name": "Dash", "role": "Control", "cd": 12.0, "icon": "art_sweep.png", "sound": "art_teleport", "color": "#e24dff",
        "desc": "A quick dash that rushes you along your aim, stopping at walls."},
    {"id": "mirror", "name": "Mirror of Vanity", "role": "Defense", "cd": 30.0, "icon": "treasure_0.png", "sound": "art_shield", "color": "#eef6ff",
        "desc": "For 3 seconds every hit on you is reflected back at the shooter."},
]


static func info(id: String) -> Dictionary:
    for p in LIST:
        if p["id"] == id:
            return p
    return {}


static var _icons := {}


static func icon(id: String) -> Texture2D:
    if not _icons.has(id):
        _icons[id] = load("res://art/powers/" + str(info(id)["icon"]))
    return _icons[id]


static func color(id: String) -> Color:
    return Color(str(info(id)["color"]))


## Valid ids only, no repeats, at most MAX_PICKS.
static func clean(raw: Array) -> Array:
    var out: Array = []
    for v in raw:
        var id := str(v)
        if not info(id).is_empty() and not (id in out) and out.size() < MAX_PICKS:
            out.append(id)
    return out


static func random_picks() -> Array:
    var ids: Array = []
    for p in LIST:
        ids.append(p["id"])
    ids.shuffle()
    return ids.slice(0, MAX_PICKS)