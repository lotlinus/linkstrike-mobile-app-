class_name SaveData
extends RefCounted
## Everything that is remembered between sessions: outfit, settings, last match setup, stats, level.
## Stored in user://linkstrike.cfg (on Android that is the app's private storage).

const PATH := "user://linkstrike.cfg"
const NAME_MAX := 12
const QUALITY_NAMES := ["LOW", "MEDIUM", "HIGH"]

# outfit (indices into OutfitDB lists)
static var skin := 1
static var hair_color := 2
static var hair_style := 0
static var facial_hair := 0
static var eyes := 0
static var shirt := 0
static var pants := 0
# profile
static var player_name := "PLAYER"
static var weapon := "thrael"   # weapon used in every match
static var powers: Array = ["laser", "shield", "teleport", "thunder"]
static var xp := 0
static var lan_token := ""          # lets the host recognise this phone when it reconnects
static var tutorial_done := false
static var daily := {}                 # today's challenges, see challenges.gd
# settings (all sliders are 0.0 to 1.0)
static var sfx_vol := 0.8
static var music_vol := 0.7
static var fire_sens := 0.55           # 0 = push the aim stick far to fire, 1 = fires on a light touch
static var vibe_strength := 0.7        # 0 = off
static var shake_strength := 1.0       # 0 = off
static var quality := 2                # 0 low, 1 medium, 2 high
static var aim_assist := true
static var left_handed := false
static var blood := true               # blood effects, on by default
static var battery_saver := false      # 30 FPS and fewer effects
static var show_fps := false
# on-screen controls
static var stick_scale := 0.8          # 0.7 to 1.3
static var btn_scale := 1.0            # 0.8 to 1.3
static var ctrl_alpha := 1.0           # 0.3 to 1.0
static var zoom := 0                   # 0 = 1x, 1 = 1.5x, 2 = 2x (sees farther)
# stats
static var matches := 0
static var wins := 0
static var total_kills := 0
static var total_deaths := 0
static var best_kills := 0
static var best_streak := 0
static var power_kills := 0
static var total_shots := 0
static var total_hits := 0
static var weapon_kills := {}          # weapon id -> kills
static var missions := {}              # mission field -> tiers already paid

static var owned: Array = []           # item ids kept from before unlocks existed
static var all_powers := false         # true for saves older than power unlocks
static var rivals := {}                # friend name -> head-to-head record
static var auto_hover := true
static var drill_best := {}            # training drill -> best score

static var _loaded := false


## The aim-stick push that starts auto-fire.
static func fire_threshold() -> float:
    return lerpf(0.6, 0.15, fire_sens)


static func ensure_loaded() -> void:
    if _loaded:
        return
    powers = Powers.clean(powers)
    _loaded = true
    UIFont.apply()
    lan_token = "%08x%08x" % [randi(), randi()]     # replaced below if one is saved
    var cfg := ConfigFile.new()
    if cfg.load(PATH) != OK:
        apply_quality()
        return
    skin = clampi(int(cfg.get_value("outfit", "skin", skin)), 0, OutfitDB.SKINS.size() - 1)
    skin = OutfitDB.index_of(OutfitDB.SKINS, str(cfg.get_value("outfit_ids", "skin", "")), skin)
    hair_color = clampi(int(cfg.get_value("outfit", "hair_color", hair_color)), 0, OutfitDB.HAIR_COLORS.size() - 1)
    hair_color = OutfitDB.index_of(OutfitDB.HAIR_COLORS, str(cfg.get_value("outfit_ids", "hair_color", "")), hair_color)
    hair_style = clampi(int(cfg.get_value("outfit", "hair_style", hair_style)), 0, OutfitDB.HAIR_STYLES.size() - 1)
    hair_style = OutfitDB.index_of(OutfitDB.HAIR_STYLES, str(cfg.get_value("outfit_ids", "hair_style", "")), hair_style)
    eyes = clampi(int(cfg.get_value("outfit", "eyes", eyes)), 0, OutfitDB.EYES.size() - 1)
    eyes = OutfitDB.index_of(OutfitDB.EYES, str(cfg.get_value("outfit_ids", "eyes", "")), eyes)
    facial_hair = clampi(int(cfg.get_value("outfit", "facial_hair", facial_hair)), 0, OutfitDB.FACIAL_HAIR.size() - 1)
    facial_hair = OutfitDB.index_of(OutfitDB.FACIAL_HAIR, str(cfg.get_value("outfit_ids", "facial_hair", "")), facial_hair)
    shirt = clampi(int(cfg.get_value("outfit", "shirt", shirt)), 0, OutfitDB.SHIRTS.size() - 1)
    shirt = OutfitDB.index_of(OutfitDB.SHIRTS, str(cfg.get_value("outfit_ids", "shirt", "")), shirt)
    pants = clampi(int(cfg.get_value("outfit", "pants", pants)), 0, OutfitDB.PANTS.size() - 1)
    pants = OutfitDB.index_of(OutfitDB.PANTS, str(cfg.get_value("outfit_ids", "pants", "")), pants)
    player_name = clean_name(str(cfg.get_value("profile", "name", player_name)))
    var w := str(cfg.get_value("profile", "weapon", weapon))
    weapon = w if WeaponDB.is_weapon(w) else "vosk"
    var pw = cfg.get_value("profile", "powers", powers)
    powers = Powers.clean(pw) if pw is Array else powers
    lan_token = str(cfg.get_value("profile", "lan_token", lan_token))
    tutorial_done = bool(cfg.get_value("profile", "tutorial_done", false))
    best_streak = int(cfg.get_value("stats", "best_streak", 0))
    power_kills = int(cfg.get_value("stats", "power_kills", 0))
    total_shots = int(cfg.get_value("stats", "total_shots", 0))
    total_hits = int(cfg.get_value("stats", "total_hits", 0))
    var wk = cfg.get_value("stats", "weapon_kills", {})
    weapon_kills = wk if wk is Dictionary else {}
    var ms = cfg.get_value("stats", "missions", {})
    missions = ms if ms is Dictionary else {}
    xp = maxi(int(cfg.get_value("profile", "xp", xp)), 0)
    var d = cfg.get_value("profile", "daily", {})
    daily = d if d is Dictionary else {}
    sfx_vol = clampf(float(cfg.get_value("settings", "sfx_vol", sfx_vol)), 0.0, 1.0)
    music_vol = clampf(float(cfg.get_value("settings", "music_vol", music_vol)), 0.0, 1.0)
    fire_sens = clampf(float(cfg.get_value("settings", "fire_sens", fire_sens)), 0.0, 1.0)
    vibe_strength = clampf(float(cfg.get_value("settings", "vibe_strength", vibe_strength)), 0.0, 1.0)
    shake_strength = clampf(float(cfg.get_value("settings", "shake_strength", shake_strength)), 0.0, 1.0)
    quality = clampi(int(cfg.get_value("settings", "quality", quality)), 0, 2)
    aim_assist = bool(cfg.get_value("settings", "aim_assist", aim_assist))
    left_handed = bool(cfg.get_value("settings", "left_handed", left_handed))
    if cfg.has_section_key("settings", "blood_v2"):   # older saves: switch blood on once
        blood = bool(cfg.get_value("settings", "blood", blood))
    MatchConfig.time_limit = float(cfg.get_value("match", "time_limit", MatchConfig.time_limit))
    MatchConfig.kill_limit_dm = int(cfg.get_value("match", "kill_limit_dm", MatchConfig.kill_limit_dm))
    MatchConfig.kill_limit_tdm = int(cfg.get_value("match", "kill_limit_tdm", MatchConfig.kill_limit_tdm))
    if MatchConfig.time_limit <= 0.0:          # older saves could be endless
        MatchConfig.time_limit = 300.0
    MatchConfig.time_limit = minf(MatchConfig.time_limit, 1200.0)
    MatchConfig.kill_limit_dm = mini(MatchConfig.kill_limit_dm, 20)
    MatchConfig.kill_limit_tdm = mini(MatchConfig.kill_limit_tdm, 20)
    battery_saver = bool(cfg.get_value("settings", "battery_saver", battery_saver))
    show_fps = bool(cfg.get_value("settings", "show_fps", show_fps))
    stick_scale = clampf(float(cfg.get_value("controls", "stick_scale", stick_scale)), 0.7, 1.3)
    # Older saves still hold the old default (100%): move those to the new one, once.
    if not cfg.has_section_key("controls", "stick_v2") and is_equal_approx(stick_scale, 1.0):
        stick_scale = 0.8
    btn_scale = clampf(float(cfg.get_value("controls", "btn_scale", btn_scale)), 0.8, 1.3)
    ctrl_alpha = clampf(float(cfg.get_value("controls", "ctrl_alpha", ctrl_alpha)), 0.3, 1.0)
    zoom = clampi(int(cfg.get_value("controls", "zoom_v2", zoom)), 0, 2)
    var db = cfg.get_value("stats", "drill_best", {})
    drill_best = db if db is Dictionary else {}
    MatchConfig.mode_index = clampi(int(cfg.get_value("match", "mode_index", MatchConfig.mode_index)), 0, MatchConfig.MODE_IDS.size() - 1)
    MatchConfig.map_index = clampi(int(cfg.get_value("match", "map_index", MatchConfig.map_index)), 0, MatchConfig.MAPS.size() - 1)
    MatchConfig.bot_count = clampi(int(cfg.get_value("match", "bot_count", MatchConfig.bot_count)), 0, MatchConfig.MAX_BOTS)
    MatchConfig.difficulty = clampi(int(cfg.get_value("match", "difficulty", MatchConfig.difficulty)), 0, MatchConfig.DIFFICULTY_NAMES.size() - 1)
    matches = int(cfg.get_value("stats", "matches", matches))
    wins = int(cfg.get_value("stats", "wins", wins))
    total_kills = int(cfg.get_value("stats", "kills", total_kills))
    total_deaths = int(cfg.get_value("stats", "deaths", total_deaths))
    best_kills = int(cfg.get_value("stats", "best_kills", best_kills))
    auto_hover = bool(cfg.get_value("controls", "auto_hover", auto_hover))
    var rv = cfg.get_value("stats", "rivals", {})
    rivals = rv if rv is Dictionary else {}
    if cfg.has_section_key("progress", "v1"):
        var ow = cfg.get_value("progress", "owned", [])
        owned = ow if ow is Array else []
        all_powers = bool(cfg.get_value("progress", "all_powers", false))
    else:
        # A save from before unlocks: keep every power, and whatever is being worn.
        all_powers = true
        owned = [OutfitDB.id_at(OutfitDB.SKINS, skin), OutfitDB.id_at(OutfitDB.HAIR_COLORS, hair_color),
            OutfitDB.id_at(OutfitDB.HAIR_STYLES, hair_style), OutfitDB.id_at(OutfitDB.FACIAL_HAIR, facial_hair)]
    apply_quality()


static func save() -> void:
    var cfg := ConfigFile.new()
    cfg.set_value("outfit", "skin", skin)
    cfg.set_value("outfit_ids", "skin", OutfitDB.id_at(OutfitDB.SKINS, skin))
    cfg.set_value("outfit", "hair_color", hair_color)
    cfg.set_value("outfit_ids", "hair_color", OutfitDB.id_at(OutfitDB.HAIR_COLORS, hair_color))
    cfg.set_value("outfit", "hair_style", hair_style)
    cfg.set_value("outfit_ids", "hair_style", OutfitDB.id_at(OutfitDB.HAIR_STYLES, hair_style))
    cfg.set_value("outfit", "eyes", eyes)
    cfg.set_value("outfit_ids", "eyes", OutfitDB.id_at(OutfitDB.EYES, eyes))
    cfg.set_value("outfit", "facial_hair", facial_hair)
    cfg.set_value("outfit_ids", "facial_hair", OutfitDB.id_at(OutfitDB.FACIAL_HAIR, facial_hair))
    cfg.set_value("outfit", "shirt", shirt)
    cfg.set_value("outfit_ids", "shirt", OutfitDB.id_at(OutfitDB.SHIRTS, shirt))
    cfg.set_value("outfit", "pants", pants)
    cfg.set_value("outfit_ids", "pants", OutfitDB.id_at(OutfitDB.PANTS, pants))
    cfg.set_value("profile", "name", player_name)
    cfg.set_value("profile", "weapon", weapon)
    cfg.set_value("profile", "powers", powers)
    cfg.set_value("stats", "best_streak", best_streak)
    cfg.set_value("stats", "drill_best", drill_best)
    cfg.set_value("stats", "power_kills", power_kills)
    cfg.set_value("stats", "total_shots", total_shots)
    cfg.set_value("stats", "total_hits", total_hits)
    cfg.set_value("stats", "weapon_kills", weapon_kills)
    cfg.set_value("stats", "missions", missions)
    cfg.set_value("profile", "lan_token", lan_token)
    cfg.set_value("profile", "tutorial_done", tutorial_done)
    cfg.set_value("profile", "xp", xp)
    cfg.set_value("profile", "daily", daily)
    cfg.set_value("settings", "sfx_vol", sfx_vol)
    cfg.set_value("settings", "music_vol", music_vol)
    cfg.set_value("settings", "fire_sens", fire_sens)
    cfg.set_value("settings", "vibe_strength", vibe_strength)
    cfg.set_value("settings", "shake_strength", shake_strength)
    cfg.set_value("settings", "quality", quality)
    cfg.set_value("settings", "aim_assist", aim_assist)
    cfg.set_value("settings", "left_handed", left_handed)
    cfg.set_value("settings", "blood", blood)
    cfg.set_value("settings", "blood_v2", true)
    cfg.set_value("match", "time_limit", MatchConfig.time_limit)
    cfg.set_value("match", "kill_limit_dm", MatchConfig.kill_limit_dm)
    cfg.set_value("match", "kill_limit_tdm", MatchConfig.kill_limit_tdm)
    cfg.set_value("settings", "battery_saver", battery_saver)
    cfg.set_value("settings", "show_fps", show_fps)
    cfg.set_value("controls", "stick_scale", stick_scale)
    cfg.set_value("controls", "stick_v2", true)
    cfg.set_value("controls", "btn_scale", btn_scale)
    cfg.set_value("controls", "ctrl_alpha", ctrl_alpha)
    cfg.set_value("controls", "zoom_v2", zoom)
    cfg.set_value("match", "mode_index", MatchConfig.mode_index)
    cfg.set_value("match", "map_index", MatchConfig.map_index)
    cfg.set_value("match", "bot_count", MatchConfig.bot_count)
    cfg.set_value("match", "difficulty", MatchConfig.difficulty)
    cfg.set_value("stats", "matches", matches)
    cfg.set_value("stats", "wins", wins)
    cfg.set_value("stats", "kills", total_kills)
    cfg.set_value("stats", "deaths", total_deaths)
    cfg.set_value("stats", "best_kills", best_kills)
    cfg.set_value("controls", "auto_hover", auto_hover)
    cfg.set_value("stats", "rivals", rivals)
    cfg.set_value("progress", "v1", true)
    cfg.set_value("progress", "owned", owned)
    cfg.set_value("progress", "all_powers", all_powers)
    cfg.save(PATH)


static func clean_name(raw: String) -> String:
    var n := raw.strip_edges().substr(0, NAME_MAX)
    return n if n != "" else "PLAYER"


## Quality: frame cap here; particles and parallax read `quality` where they are drawn.
## 1.0 on High, less on Low: scales how many sparks and smoke puffs are made.
static func fx() -> float:
    return 0.35 if battery_saver else [0.35, 0.7, 1.0][quality]


static func apply_quality() -> void:
    Engine.max_fps = 30 if battery_saver else [45, 60, 60][quality]


static func record_match(kills: int, deaths: int, won: bool) -> void:
    matches += 1
    if won:
        wins += 1
    total_kills += kills
    total_deaths += deaths
    save()
