class_name MatchConfig
extends RefCounted
## Settings chosen on the menu screen. Static, so they survive scene changes.

const MAPS := ["res://maps/bunker.tmx", "res://maps/factory.tmx", "res://maps/spaceship.tmx"]
const MAP_NAMES := ["Bunker", "Factory", "Spaceship"]
## Painted backdrops (optional; drop the PNG in and it appears) and the colour used until then.
const MAP_BACKDROPS := ["res://art/maps/bunker_bg.png", "res://art/maps/factory_bg.png", "res://art/maps/spaceship_bg.png"]
const MAP_BG_COLORS := [Color("#1c2020"), Color("#2a1f1c"), Color("#0e1428")]
const MODE_IDS := ["dm"]                      # add new modes here later
const MODE_NAMES := ["Deathmatch"]
const DIFFICULTY_NAMES := ["Easy", "Normal", "Hard"]
const MAX_BOTS := 8
const BOT_WEAPONS := ["vosk", "zyrek", "gnashar", "thrael", "kharn", "brakk", "xurath", "dromm", "vrask",
    "deagle", "ak47", "magnum", "m16", "awp", "spas12", "m249", "rpg7", "uzi"]

const TEAM_NAMES := ["BLUE", "RED"]
const TEAM_COLORS := [Color("#3b82f6"), Color("#ef4444")]
const BOT_SHIRTS := ["#8e44ad", "#16a085", "#c0392b", "#2980b9", "#f39c12", "#27ae60", "#d35400", "#7f8c8d"]
const SKIN_TONES := ["#f1c9a5", "#d9a67a", "#b9835a", "#8d5a3b", "#5e3a24"]
const HAIR_COLORS := ["#2a1a12", "#5a3825", "#c9a35a", "#1c1c1c", "#8a8a8a"]

static var mode_index := 0
static var tutorial := false         # the training match; never recorded
static var drill := ""               # training drill: "jetpack", "aim" or "powers" ("" = basics)
static var map_index := 0
static var ghost_rival := {}         # set by "Fight my Ghost"
static var bot_count := 4
static var difficulty := 0            # 0 easy, 1 normal, 2 hard
static var kill_limit_dm := 15
static var kill_limit_tdm := 25
static var time_limit := 300.0        # seconds


static func mode_id() -> String:
    return MODE_IDS[mode_index]


static func kill_limit() -> int:
    return kill_limit_tdm if mode_id() == "tdm" else kill_limit_dm
