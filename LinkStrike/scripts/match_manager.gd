class_name MatchManager
extends Node
## Rules of one match: scoring, respawns, timer, win conditions, kill feed.

signal match_ended
signal announce(fighter: Player, text: String)

const RESPAWN_DELAY := 3.0

var mode := "dm"                 # "dm" or "tdm"
var kill_limit := 15
var time_limit := 300.0
var time_left := 300.0
var running := false
var mirror := false              # LAN client: score what the host reports, decide nothing
var ended := false
var result_title := ""
var team_scores := [0, 0]
var fighters: Array = []
var human: Player
var map: MapLoader
var feed: Array = []             # {"text": String, "age": float}

var _respawn := {}               # Player -> seconds left


func setup(map_loader: MapLoader, mode_id: String, kills_to_win: int, seconds: float) -> void:
    map = map_loader
    mode = mode_id
    kill_limit = kills_to_win
    time_limit = seconds
    time_left = seconds


func register(f: Player, is_human := false) -> void:
    fighters.append(f)
    if is_human:
        human = f
    f.died.connect(_on_died)


func start() -> void:
    running = true
    for f in fighters:
        f.invuln = Player.SPAWN_PROTECTION


func respawn_left(f: Player) -> float:
    return maxf(0.0, float(_respawn.get(f, 0.0)))


func _process(delta: float) -> void:
    for e in feed:
        e["age"] += delta
    feed = feed.filter(func(e): return e["age"] < 5.0)
    if not running:
        return
    if mirror:
        for f in _respawn.keys():
            _respawn[f] = maxf(0.0, _respawn[f] - delta)
        return
    time_left -= delta
    for f in _respawn.keys():
        _respawn[f] -= delta
        if _respawn[f] <= 0.0:
            _respawn.erase(f)
            f.respawn_at(pick_spawn(f))
    if time_limit > 0.0 and time_left <= 0.0:
        time_left = 0.0
        _end()


func _on_died(victim: Player, attacker: Node) -> void:
    if not running:
        return
    victim.deaths += 1
    var killer := attacker as Player
    var text := ""
    if killer != null and killer != victim:
        killer.kills += 1
        killer.kills_on[victim.display_name] = int(killer.kills_on.get(victim.display_name, 0)) + 1
        if killer.alive and killer.hp <= 30.0:
            killer.clutch_kills += 1
        if victim.death_cause == "":
            killer.kills_by[killer.loadout_id] = int(killer.kills_by.get(killer.loadout_id, 0)) + 1
        else:
            killer.power_kills += 1
        _track_streak(killer)
        if mode == "tdm" and killer.team >= 0:
            team_scores[killer.team] += 1
        text = "%s  >  %s" % [killer.display_name, victim.display_name]
        if victim.death_cause != "":
            text = "%s  [%s]  %s" % [killer.display_name, Powers.info(victim.death_cause)["name"], victim.display_name]
    else:
        text = "%s died" % victim.display_name
    feed.append({"text": text, "age": 0.0})
    _respawn[victim] = RESPAWN_DELAY
    _check_win()


const MULTI_WINDOW_MS := 4000
const MULTI_TEXT := {2: "DOUBLE KILL", 3: "TRIPLE KILL", 4: "MEGA KILL"}
const STREAK_TEXT := {3: "KILLING SPREE", 5: "RAMPAGE", 7: "UNSTOPPABLE", 10: "LEGENDARY"}


func _track_streak(killer: Player) -> void:
    var now := Time.get_ticks_msec()
    killer.multi = killer.multi + 1 if now - killer.last_kill_ms <= MULTI_WINDOW_MS else 1
    killer.last_kill_ms = now
    killer.streak += 1
    killer.best_streak = maxi(killer.best_streak, killer.streak)
    var text := ""
    if killer.multi == 2:
        killer.multikills += 1
    if killer.multi >= 2:
        text = str(MULTI_TEXT[mini(killer.multi, 4)])
    elif STREAK_TEXT.has(killer.streak):
        text = str(STREAK_TEXT[killer.streak])
    if text != "":
        feed.append({"text": "%s: %s" % [killer.display_name, text], "age": 0.0})
        announce.emit(killer, text)


func _check_win() -> void:
    if mirror:
        return
    if mode == "tdm":
        if kill_limit > 0 and (team_scores[0] >= kill_limit or team_scores[1] >= kill_limit):
            _end()
    else:
        for f in fighters:
            if kill_limit > 0 and f.kills >= kill_limit:
                _end()
                return


func _end() -> void:
    if ended:
        return
    running = false
    ended = true
    for f in fighters:
        f.input_enabled = false
    var ranked := ranking()
    if mode == "tdm":
        if team_scores[0] == team_scores[1]:
            result_title = "DRAW"
        else:
            var win_team := 0 if team_scores[0] > team_scores[1] else 1
            if human != null and human.team == win_team:
                result_title = "VICTORY"
            else:
                result_title = "%s TEAM WINS" % MatchConfig.TEAM_NAMES[win_team]
    else:
        var top: Player = ranked[0]
        if ranked.size() > 1 and ranked[1].kills == top.kills and ranked[1].deaths == top.deaths:
            result_title = "DRAW"
        elif top == human:
            result_title = "VICTORY"
        else:
            result_title = "%s WINS" % top.display_name.to_upper()
    match_ended.emit()


## The host says the match is over.
func finish() -> void:
    _end()


func remove(f: Player) -> void:
    fighters.erase(f)
    _respawn.erase(f)


func ranking() -> Array:
    var arr := fighters.duplicate()
    arr.sort_custom(func(a, b): return a.kills > b.kills or (a.kills == b.kills and a.deaths < b.deaths))
    return arr


## Returns a FEET position. Prefers the spawn furthest from living enemies.
func pick_spawn(f: Player) -> Vector2:
    var pool: Array = map.spawns["free"]
    if mode == "tdm":
        var key := "team_a" if f.team == 0 else "team_b"
        if not map.spawns[key].is_empty():
            pool = map.spawns[key]
    if pool.is_empty():
        return Vector2(200, 200)
    var scored: Array = []
    for s in pool:
        var nearest := 1.0e9
        for o in fighters:
            if o == f or not o.alive:
                continue
            if f.team >= 0 and o.team == f.team:
                continue
            nearest = minf(nearest, Vector2(s).distance_to(o.global_position))
        scored.append({"pos": s, "score": nearest})
    scored.sort_custom(func(a, b): return a["score"] > b["score"])
    var pick: Dictionary = scored[randi() % mini(2, scored.size())]
    return Vector2(pick["pos"]) + Vector2(randf_range(-40.0, 40.0), 0.0)
