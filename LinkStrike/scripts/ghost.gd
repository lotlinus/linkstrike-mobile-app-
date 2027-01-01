class_name Ghost
extends RefCounted
## Ghost Cards: the last 15 matches become six ratings. Friends' cards arrive over LAN.

const PATH := "user://ghost.cfg"
const UNLOCK := 5
const KEEP := 15
const STATS := ["Aim", "Attack", "Survival", "Streak", "Clutch", "Power"]
const WEIGHTS := [0.25, 0.25, 0.2, 0.1, 0.1, 0.1]

static var _cfg: ConfigFile


static func _file() -> ConfigFile:
	if _cfg == null:
		_cfg = ConfigFile.new()
		_cfg.load(PATH)
	return _cfg


## A permanent hidden ID, so two friends with the same name stay separate.
static func my_id() -> String:
	var id := str(_file().get_value("ghost", "id", ""))
	if id == "":
		id = Crypto.new().generate_random_bytes(12).hex_encode()
		_file().set_value("ghost", "id", id)
		_file().save(PATH)
	return id


static func history() -> Array:
	return _file().get_value("ghost", "history", [])


static func friends() -> Dictionary:
	return _file().get_value("ghost", "friends", {})


static func is_new() -> bool:
	return history().size() >= UNLOCK and not bool(_file().get_value("ghost", "seen", false))


static func mark_seen() -> void:
	if is_new():
		_file().set_value("ghost", "seen", true)
		_file().save(PATH)


## Called when a match ends. Returns a line for the results screen ("" if it didn't count).
static func record(p: Player, secs: float) -> String:
	if secs < 60.0 or p.shots < 10:
		return ""
	var h := history()
	var gun := p.loadout_id
	for id in p.gun_shots:
		if int(p.gun_shots[id]) > int(p.gun_shots.get(gun, 0)):
			gun = id
	h.append({"shots": p.shots, "hits": mini(p.hits, p.shots), "kills": p.kills, "deaths": p.deaths,
		"streak": p.best_streak, "clutch": p.clutch_kills, "pkills": p.power_kills, "secs": secs,
		"range": p.range_sum / maxf(1.0, p.range_n), "gun": gun})
	while h.size() > KEEP:
		h.pop_front()
	_file().set_value("ghost", "history", h)
	_file().save(PATH)
	return "Ghost Card updated" if h.size() >= UNLOCK else "Training your Ghost: %d/%d" % [h.size(), UNLOCK]


static func _rate(v: float) -> int:
	return clampi(roundi(v), 30, 99)


## My card, or {} while it is still locked.
static func card() -> Dictionary:
	var h := history()
	if h.size() < UNLOCK:
		return {}
	var t := {}
	var guns := {}
	for m in h:
		for k in ["shots", "hits", "kills", "deaths", "streak", "clutch", "pkills", "secs", "range"]:
			t[k] = float(t.get(k, 0.0)) + float(m[k])
		guns[m["gun"]] = int(guns.get(m["gun"], 0)) + 1
	var gun: String = guns.keys()[0]
	for id in guns:
		if guns[id] > guns[gun]:
			gun = id
	var kills := maxf(1.0, t["kills"])
	var s := [
		_rate(40.0 + 150.0 * t["hits"] / maxf(1.0, t["shots"])),
		_rate(40.0 + 16.0 * t["kills"] / maxf(1.0, t["secs"] / 60.0)),
		_rate(40.0 + 25.0 * t["kills"] / maxf(1.0, t["deaths"])),
		_rate(40.0 + 8.0 * t["streak"] / h.size()),
		_rate(40.0 + 200.0 * t["clutch"] / kills),
		_rate(40.0 + 150.0 * t["pkills"] / kills)]
	var main_script: GDScript = load("res://scripts/main.gd")
	main_script.set("_making_card", true)
	var me: Dictionary = main_script.my_profile()
	main_script.set("_making_card", false)
	return clean({"ids": OutfitDB.ids(me["outfit"]), "id": my_id(), "name": me["name"], "outfit": me["outfit"], "weapon": gun, "stats": s,
		"range": t["range"] / h.size(), "level": int(Challenges.level_info(SaveData.xp)["level"])})


## Sanitises a card (also used on cards received from other phones).
static func clean(c: Variant) -> Dictionary:
	if not (c is Dictionary and c.get("stats") is Array and c.get("outfit") is Array):
		return {}
	if c["stats"].size() != STATS.size() or c["outfit"].size() != 7:
		return {}
	var s: Array = c["stats"].map(func(v): return clampi(int(v), 30, 99))
	var total := 0.0
	for i in s.size():
		total += s[i] * WEIGHTS[i]
	var limits := [OutfitDB.SKINS, OutfitDB.HAIR_COLORS, OutfitDB.HAIR_STYLES, OutfitDB.EYES, OutfitDB.FACIAL_HAIR, OutfitDB.SHIRTS, OutfitDB.PANTS]
	var outfit := []
	for i in 7:
		outfit.append(clampi(int(c["outfit"][i]), 0, limits[i].size() - 1))
	var item_ids: Variant = c.get("ids")
	if item_ids is Array and item_ids.size() == 7:
		outfit = OutfitDB.resolve(item_ids, outfit)
	else:
		item_ids = OutfitDB.ids(outfit)
	var gun := str(c.get("weapon", "vosk"))
	return {"id": str(c.get("id", "")).left(32), "name": str(c.get("name", "Player")).left(SaveData.NAME_MAX), "outfit": outfit, "ids": item_ids,
		"weapon": gun if WeaponDB.is_weapon(gun) else "vosk", "stats": s, "overall": roundi(total),
		"range": float(c.get("range", 500.0)), "level": clampi(int(c.get("level", 1)), 1, 999)}


static func collect(roster: Array) -> void:
	var all := friends()
	for e in roster:
		var c := clean(e.get("ghost", {}))
		if not bool(e.get("bot", false)) and not c.is_empty() and c["id"] != "" and c["id"] != my_id():
			all.erase(c["name"])			   # card saved before IDs existed
			all[c["id"]] = c
	_file().set_value("ghost", "friends", all)
	_file().save(PATH)


## Host: what a joined player needs to train their own card.
static func match_stats(p: Player) -> Dictionary:
	return {"shots": p.shots, "hits": p.hits, "kills": p.kills, "deaths": p.deaths,
		"best_streak": p.best_streak, "clutch_kills": p.clutch_kills, "power_kills": p.power_kills,
		"range_sum": p.range_sum, "range_n": p.range_n, "gun_shots": p.gun_shots}


## Joined phone: take the host's numbers before the match is recorded.
static func apply_stats(p: Player, stats: Dictionary) -> void:
	for key in stats:
		p.set(key, stats[key])


## Bot settings that imitate a card.
static func brain_settings(c: Dictionary) -> Dictionary:
	var s: Array = c["stats"]
	var aim: float = (s[0] - 30) / 69.0
	var fight: float = (s[1] - 30) / 69.0
	return {"err": lerpf(0.2, 0.04, aim), "react": lerpf(0.55, 0.14, (aim + fight) * 0.5),
		"strafe": clampf((s[2] - 40) / 50.0, 0.0, 1.0), "speed": 1.0, "power": lerpf(0.3, 0.9, (s[5] - 30) / 69.0)}


static func style_of(c: Dictionary) -> String:
	return "aggressive" if c["range"] < 350.0 else ("sniper" if c["range"] > 650.0 else "balanced")
