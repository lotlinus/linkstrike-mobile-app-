extends Node2D
## One match. Reads the settings from MatchConfig (chosen on the menu), loads the map,
## then creates the human player, the bots, the pickups and the match rules.

var map: MapLoader
var mm: MatchManager
var player: Player
var controls: TouchControls
var hud: Hud
var cam: Camera2D

var audio: AudioManager
var shake: ScreenShake

var _pause_layer: CanvasLayer
var _killer: Player
var net: NetGame                  # set only in a LAN match
var _by_id: Array = []            # fighters in roster order
var start_info: Dictionary = {}   # who is playing: see _build_roster
var _lan := 0                     # Lan.NONE, Lan.HOST or Lan.CLIENT


func _ready() -> void:
    RenderingServer.set_default_clear_color(Color("#10131C"))
    SaveData.ensure_loaded()
    Music.play_track("match", self)
    _lan = Lan.role
    if _lan != Lan.NONE:
        MatchConfig.tutorial = false
    if _lan == Lan.CLIENT:
        start_info = Lan.start_info
        MatchConfig.mode_index = clampi(int(start_info.get("mode_index", 0)), 0, MatchConfig.MODE_IDS.size() - 1)
        MatchConfig.map_index = clampi(int(start_info.get("map_index", 0)), 0, MatchConfig.MAPS.size() - 1)
        _host_rules = start_info            # the host's time and kill limit
    audio = AudioManager.new()
    add_child(audio)

    map = MapLoader.new()
    add_child(map)
    if not map.load_map(MatchConfig.MAPS[MatchConfig.map_index]):
        return

    controls = TouchControls.new()
    add_child(controls)
    hud = Hud.new()
    add_child(hud)
    mm = MatchManager.new()
    add_child(mm)
    var limit := 99 if MatchConfig.tutorial else int(_host_rules.get("kill_limit", MatchConfig.kill_limit()))
    mm.setup(map, MatchConfig.mode_id(), limit, 900.0 if MatchConfig.tutorial else float(_host_rules.get("time_limit", MatchConfig.time_limit)))
    mm.mirror = _lan == Lan.CLIENT

    _spawn_pickups()
    _spawn_fighters()
    var backdrop := Backdrop.new()
    add_child(backdrop)
    backdrop.setup(MatchConfig.MAP_BACKDROPS[MatchConfig.map_index], MatchConfig.MAP_BG_COLORS[MatchConfig.map_index], cam, map.size_px)

    hud.setup(mm, player)
    hud.can_rematch = _lan != Lan.CLIENT and not MatchConfig.tutorial
    audio.listener = player
    hud.rematch_pressed.connect(_rematch)
    hud.menu_pressed.connect(_go_menu)
    controls.menu_pressed.connect(_toggle_pause)
    mm.match_ended.connect(_on_match_ended)
    _build_pause()
    if _lan != Lan.NONE:
        _start_net()
    if _lan != Lan.CLIENT:
        _countdown()
    if MatchConfig.tutorial and MatchConfig.drill != "":
        var drill := Drill.new()
        add_child(drill)
        drill.setup(self)
        drill.done.connect(_go_menu)
        hud.drill = drill
    elif MatchConfig.tutorial:
        var coach := Tutorial.new()
        add_child(coach)
        coach.setup(self)
        coach.done.connect(_go_menu)


func _start_net() -> void:
    net = NetGame.new()
    add_child(net)
    net.setup(self, _lan == Lan.HOST, _by_id, start_info.get("peers", {}).duplicate())
    if _lan == Lan.HOST:
        Lan.send_start(start_info)
    else:
        Lan.back_to_lobby.connect(_to_lan_screen)
        Lan.match_starting.connect(_on_resync)
        Lan.lost.connect(_on_lost)


## The host sent the setup again (we reconnected): load the match afresh.
func _on_resync(_info: Dictionary) -> void:
    get_tree().reload_current_scene()


func _on_lost(reason: String) -> void:
    Lan.notice = reason
    _to_lan_screen()


func _to_lan_screen() -> void:
    get_tree().paused = false
    get_tree().change_scene_to_file("res://lan.tscn")


func _rematch() -> void:
    if _lan == Lan.HOST:
        Lan.end_match()           # everyone goes back to the lobby
        _to_lan_screen()
    else:
        get_tree().reload_current_scene()


## 3, 2, 1, GO. Nobody can move or shoot until it ends.
func _countdown() -> void:
    for f in mm.fighters:
        f.input_enabled = false
    for t in ["3", "2", "1"]:
        hud.show_countdown(t)
        NetGame.emit_event(["count", t])
        AudioManager.play("beep")
        await get_tree().create_timer(0.9).timeout
    hud.show_countdown("GO!")
    NetGame.emit_event(["count", "GO!"])
    AudioManager.play("go")
    for f in mm.fighters:
        f.input_enabled = true
    mm.start()
    await get_tree().create_timer(0.7).timeout
    hud.show_countdown("")
    NetGame.emit_event(["count", ""])


## While you are dead the camera glides to the player who killed you.
func _process(_delta: float) -> void:
    if cam == null or player == null:
        return
    _update_zoom(_delta)
    if not player.alive and is_instance_valid(_killer):
        cam.position = _killer.global_position - player.global_position
    elif player.alive:
        cam.position = Vector2.ZERO


# ------------------------------------------------------------------ zoom
const ZOOMS := [1.0, 0.8, 0.65]     # 1x, 1.5x, 2x: each step sees farther


## Low performance stops at 1.5x: zooming out draws more of the map.
func _zoom_max() -> int:
    return 1 if SaveData.quality == 0 else ZOOMS.size() - 1


## dir +1 = closer, -1 = farther.
func _step_zoom(dir: int) -> void:
    var level := clampi(controls.zoom_level - dir, 0, controls.zoom_max)
    if level == controls.zoom_level:
        return
    controls.zoom_level = level
    SaveData.zoom = level
    SaveData.save()


func _update_zoom(delta: float) -> void:
    var want := Vector2.ONE * float(ZOOMS[controls.zoom_level])
    cam.zoom = cam.zoom.lerp(want, 1.0 - exp(-8.0 * delta))


func _on_player_died(_victim: Player, attacker: Node) -> void:
    _killer = attacker as Player
    if _killer == player:
        _killer = null


var _started_ms := Time.get_ticks_msec()
var _host_rules := {}


func _on_match_ended() -> void:
    controls.visible = false
    if _lan == Lan.HOST:
        for f in NetGame.instance.fighters:
            if is_instance_valid(f) and f != player:
                NetGame.emit_event(["stats", NetGame.id_of(f), Ghost.match_stats(f)])
    NetGame.emit_event(["end"])
    if MatchConfig.tutorial:
        return
    hud.new_best = player.kills > SaveData.best_kills and player.kills > 0
    SaveData.best_kills = maxi(SaveData.best_kills, player.kills)
    var won := mm.result_title == "VICTORY"
    var acc := 0
    if player.shots > 0:
        acc = int(100.0 * minf(1.0, float(player.hits) / float(player.shots)))
    hud.rewards = Challenges.apply_match({
        "kills": player.kills, "won": won, "best_streak": player.best_streak, "kills_by": player.kills_by,
        "multikills": player.multikills, "accuracy": acc, "shots": player.shots})
    var average := float(SaveData.total_kills) / SaveData.matches if SaveData.matches > 0 else -1.0
    SaveData.best_streak = maxi(SaveData.best_streak, player.best_streak)
    SaveData.power_kills += player.power_kills
    SaveData.total_shots += player.shots
    SaveData.total_hits += mini(player.hits, player.shots)
    var news: Array = []          # badges and records to show on the results screen
    for id in player.kills_by:
        var tier := Progress.badge_tier(id)
        SaveData.weapon_kills[id] = int(SaveData.weapon_kills.get(id, 0)) + int(player.kills_by[id])
        var now := Progress.badge_tier(id)
        if now > tier:
            news.append("%s badge: %s" % [str(Progress.BADGE_NAMES[now - 1]).capitalize(), WeaponDB.get_weapon(id).display_name])
    _record_rivals(won, news)
    SaveData.record_match(player.kills, player.deaths, won)
    var before := int(hud.rewards["level_before"])
    Ghost.record(player, (Time.get_ticks_msec() - _started_ms) / 1000.0)
    for line in Missions.claim():
        hud.rewards["completed"].append(line)
    hud.rewards["level_after"] = maxi(before, int(Challenges.level_info(SaveData.xp)["level"]))
    for item in Progress.unlocked_between(before, int(hud.rewards["level_after"])):
        news.append("Unlocked: %s" % item)
    hud.rewards["news"] = news
    hud.rewards["next_unlock"] = Progress.next_unlock()
    SaveData.save()
    # Offer practice after a loss, or a match below your own average.
    if _lan == Lan.NONE and (not won or player.kills < average):
        _suggestion = Drill.suggest(acc, player.shots, player.kills, player.deaths, player.power_kills)
        get_tree().create_timer(1.6).timeout.connect(_show_suggestion)


var _suggestion := {}


func _show_suggestion() -> void:
    var coach := ResultsCoach.new()
    add_child(coach)
    coach.setup(_suggestion)


## Head-to-head with the friends in a LAN match, and the reward for beating a friend's Ghost.
func _record_rivals(won: bool, news: Array) -> void:
    if _lan != Lan.NONE:
        for f in mm.fighters:
            if f == player or f.is_bot:
                continue
            var r := Progress.rival(f.display_name).duplicate()
            r["you"] = int(r.get("you", 0)) + int(player.kills_on.get(f.display_name, 0))
            r["them"] = int(r.get("them", 0)) + int(f.kills_on.get(player.display_name, 0))
            r["matches"] = int(r.get("matches", 0)) + 1
            SaveData.rivals[f.display_name] = r
            news.append("Overall: %s" % Progress.rival_line(f.display_name))
    elif won and not MatchConfig.ghost_rival.is_empty():
        var friend := str(MatchConfig.ghost_rival["name"])
        var r := Progress.rival(friend).duplicate()
        if not bool(r.get("ghost_beaten", false)):
            r["ghost_beaten"] = true
            SaveData.rivals[friend] = r
            SaveData.xp += Progress.GHOST_XP
            news.append("Beat %s's Ghost  +%d XP" % [friend, Progress.GHOST_XP])


func _build_pause() -> void:
    _pause_layer = CanvasLayer.new()
    _pause_layer.layer = 30
    _pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
    _pause_layer.visible = false
    add_child(_pause_layer)
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _pause_layer.add_child(root)
    var dim := ColorRect.new()
    dim.color = Color(0, 0, 0, 0.65)
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.add_child(dim)
    var st := UIKit.stage(root)
    UIKit.panel(st, Rect2(440, 150, 400, 420), "PAUSED")
    var resume := UIButton.make("RESUME", "orange", 300.0, 36)
    resume.position = Vector2(490, 240)
    resume.pressed.connect(_toggle_pause)
    st.add_child(resume)
    var quit := UIButton.make("QUIT MATCH", "dark", 300.0, 28)
    quit.position = Vector2(490, 345)
    st.add_child(quit)
    var yes := UIButton.make("YES, QUIT", "dark", 300.0, 28)
    yes.position = Vector2(490, 440)
    yes.pressed.connect(_go_menu)
    st.add_child(yes)
    quit.pressed.connect(func():
        quit.visible = false
        yes.visible = true
        resume.text = "STAY")
    _pause_layer.visibility_changed.connect(func():
        quit.visible = true
        yes.visible = false
        resume.text = "RESUME")
    yes.visible = false


func _toggle_pause() -> void:
    if mm.ended:
        return
    _pause_layer.visible = not _pause_layer.visible
    if _lan == Lan.NONE:
        get_tree().paused = _pause_layer.visible     # a LAN match can't stop for one player
    controls.reset()


func _go_menu() -> void:
    get_tree().paused = false
    MatchConfig.tutorial = false
    MatchConfig.drill = ""
    if _lan != Lan.NONE:
        Lan.leave()
    get_tree().change_scene_to_file("res://menu.tscn")


const BOT_STYLES := ["balanced", "balanced", "aggressive", "sniper", "camper"]
## Each style favours certain guns.
const STYLE_WEAPONS := {
    "aggressive": ["brakk", "zyrek", "vrask", "thrael"],
    "sniper": ["kharn", "thrael", "gnashar"],
    "camper": ["thrael", "dromm", "gnashar", "xurath"],
}
const MEDKIT_SPOTS := 8
const MEDKIT_RESPAWN := 25.0


## The only pickup is the medic kit. The map's pickup spots are thinned out to a spread-out few.
func _spawn_pickups() -> void:
    var chosen: Array[Vector2] = []
    var spots: Array = map.weapon_spawns.duplicate()
    while chosen.size() < MEDKIT_SPOTS and not spots.is_empty():
        var best_i := 0
        var best_d := -1.0
        for i in spots.size():
            var p: Vector2 = spots[i]["pos"]
            var d := 1.0e9
            for c in chosen:
                d = minf(d, p.distance_to(c))
            if chosen.is_empty():
                d = p.distance_to(map.size_px * 0.5)
            if d > best_d:
                best_d = d
                best_i = i
        chosen.append(spots[best_i]["pos"])
        spots.remove_at(best_i)
    for pos in chosen:
        var pk := Pickup.new()
        pk.items = ["health"]
        pk.respawn_time = MEDKIT_RESPAWN
        pk.position = pos
        add_child(pk)


## Everyone in the match, in the same order on every phone:
## {name, team, bot, peer, style, weapon, powers, outfit, fire, assist}
func _build_roster() -> Dictionary:
    var tdm := MatchConfig.mode_id() == "tdm"
    var humans: Array = [my_profile()] if _lan == Lan.NONE else []
    var ids: Array = [1] if _lan == Lan.NONE else Lan.order.duplicate()
    if _lan == Lan.HOST:
        for id in ids:
            humans.append(Lan.members[id])
    var roster: Array = []
    var peer_map := {}
    for i in humans.size():
        var p: Dictionary = humans[i].duplicate()
        p["bot"] = false
        p["peer"] = ids[i]
        p["style"] = "balanced"
        p["team"] = i % 2 if tdm else -1
        if ids[i] != 1:
            peer_map[ids[i]] = i
        roster.append(p)
    var bots := MatchConfig.bot_count
    if _is_rookie():
        bots = mini(bots, 2 + SaveData.matches)      # 2, 3, then 4
    var rival := MatchConfig.ghost_rival if _lan != Lan.HOST else {}
    if not rival.is_empty():
        bots = 1
    if _lan == Lan.HOST:
        bots = mini(bots, Lan.MAX_PLAYERS - humans.size())
    if MatchConfig.tutorial:
        bots = 1 if MatchConfig.drill == "" else int(Drill.MODES[MatchConfig.drill]["bots"])
    var names := BotNames.pick(bots, str(humans[0]["name"]))
    for i in bots:
        var style := str(BOT_STYLES.pick_random())
        var pool: Array = STYLE_WEAPONS.get(style, MatchConfig.BOT_WEAPONS)
        var team := -1
        if tdm:
            var blue := roster.filter(func(e): return e["team"] == 0).size()
            team = 0 if blue * 2 < roster.size() else 1       # keep the sides even
        roster.append({"name": "Target" if MatchConfig.drill != "" and MatchConfig.tutorial else names[i], "team": team, "bot": true, "peer": 0, "style": style,
            "weapon": WeaponDB.maybe_classic(str(pool.pick_random())), "powers": Powers.random_picks(), "outfit": _random_outfit()})
    if not rival.is_empty() and bots == 1:
        var g: Dictionary = roster[-1]
        g.merge({"name": "%s's Ghost" % rival["name"], "weapon": rival["weapon"], "outfit": rival["outfit"],
            "style": Ghost.style_of(rival), "ghost_card": rival, "outfit_ids": rival["ids"]}, true)
    for e in roster:
        if not e.has("outfit_ids"):
            e["outfit_ids"] = OutfitDB.ids(e["outfit"])
    return {"time_limit": MatchConfig.time_limit, "kill_limit": MatchConfig.kill_limit(), "mode_index": MatchConfig.mode_index, "map_index": MatchConfig.map_index, "roster": roster, "peers": peer_map}


## The first three solo matches are gentle, unless a harder level was chosen.
func _is_rookie() -> bool:
    return _lan == Lan.NONE and not MatchConfig.tutorial and MatchConfig.ghost_rival.is_empty() \
        and SaveData.matches < 3 and MatchConfig.difficulty == 0


static var _making_card := false


static func my_profile() -> Dictionary:
    return {"name": SaveData.player_name, "weapon": SaveData.weapon, "powers": SaveData.powers.duplicate(),
        "outfit": [SaveData.skin, SaveData.hair_color, SaveData.hair_style, SaveData.eyes, SaveData.facial_hair, SaveData.shirt, SaveData.pants],
        "fire": SaveData.fire_threshold(), "assist": SaveData.aim_assist, "hover": SaveData.auto_hover, "token": SaveData.lan_token,
        "outfit_ids": OutfitDB.ids([SaveData.skin, SaveData.hair_color, SaveData.hair_style, SaveData.eyes, SaveData.facial_hair, SaveData.shirt, SaveData.pants]),
        "ghost": Ghost.card() if _making_card == false else {}}


func _random_outfit() -> Array:
    return [randi() % OutfitDB.SKINS.size(), randi() % OutfitDB.HAIR_COLORS.size(), randi() % OutfitDB.HAIR_STYLES.size(),
        randi() % mini(2, OutfitDB.EYES.size()), randi() % OutfitDB.FACIAL_HAIR.size(), 0, randi() % OutfitDB.PANTS.size()]


func _spawn_fighters() -> void:
    if _lan != Lan.CLIENT:
        start_info = _build_roster()
    var roster: Array = start_info["roster"]
    for e in roster:
        e["outfit"] = OutfitDB.resolve(e.get("outfit_ids"), e["outfit"])
    var mine := 0
    if _lan == Lan.CLIENT:
        mine = int(start_info["peers"].get(Lan.my_id(), 0))
    var bot_index := 0
    for i in roster.size():
        var e: Dictionary = roster[i]
        var bot: bool = e["bot"]
        var f := _make_fighter(e, bot_index)
        if bot:
            bot_index += 1
        _by_id.append(f)
        mm.register(f, i == mine)
        if i == mine:
            player = f
        if _lan == Lan.CLIENT:
            f.puppet = true
        elif bot and not MatchConfig.tutorial:
            var brain := BotBrain.new()
            brain.style = str(e["style"])
            brain.difficulty = MatchConfig.difficulty
            brain.rookie = _is_rookie()
            brain.ghost = e.get("ghost_card", {})
            f.add_child(brain)
            f.controls = brain
        elif i != mine:
            f.controls = NetControls.new()     # a remote player, or the training dummy
    player.controls = controls      # a LAN guest needs it too, for the aim guide
    Ghost.collect(roster)
    player.show_spread = true
    for f in mm.fighters:
        f.foe = f != player and (f.team < 0 or f.team != player.team)
        f.queue_redraw()

    cam = Camera2D.new()
    cam.position_smoothing_enabled = true
    cam.position_smoothing_speed = 12.0
    cam.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS     # move in step with the fighters
    cam.limit_left = 0
    cam.limit_top = 0
    cam.limit_right = int(map.size_px.x)
    cam.limit_bottom = int(map.size_px.y)
    player.add_child(cam)
    shake = ScreenShake.new()
    add_child(shake)
    shake.setup(cam)
    player.shot_fired.connect(func(w: WeaponData, dir: Vector2): shake.gun(w.id, dir))
    player.damaged.connect(shake.hurt)
    player.died.connect(_on_player_died)
    controls.left_handed = SaveData.left_handed
    controls.stick_scale = SaveData.stick_scale
    controls.btn_scale = SaveData.btn_scale
    controls.ctrl_alpha = SaveData.ctrl_alpha
    controls.fire_threshold = SaveData.fire_threshold()
    controls.zoom_max = _zoom_max()
    controls.zoom_level = mini(SaveData.zoom, _zoom_max())
    cam.zoom = Vector2.ONE * float(ZOOMS[controls.zoom_level])

    controls.zoom_pressed.connect(_step_zoom)
    controls.me = player
    if _lan == Lan.CLIENT:
        controls.power_pressed.connect(Lan.send_power)
    else:
        controls.power_pressed.connect(player.powers.request)
    player.health_changed.connect(hud.set_health)
    player.emit_all()


func _make_fighter(e: Dictionary, bot_index: int) -> Player:
    var f := Player.new()
    var bot: bool = e["bot"]
    var o: Array = e["outfit"]
    f.display_name = str(e["name"])
    f.team = int(e["team"])
    f.is_bot = bot
    f.loadout_id = str(e["weapon"])
    f.power_picks = e["powers"]
    f.fire_threshold = float(e.get("fire", Player.FIRE_THRESHOLD))
    f.aim_assist = bool(e.get("assist", false))
    f.auto_hover = not bot and bool(e.get("hover", false))
    f.skin_color = OutfitDB.SKINS[o[0]][1]
    f.hair_color = OutfitDB.HAIR_COLORS[o[1]][1]
    f.hair_style = str(OutfitDB.HAIR_STYLES[o[2]][1])
    f.eye_style = str(OutfitDB.EYES[o[3]][1])
    f.facial_hair = str(OutfitDB.FACIAL_HAIR[o[4]][1])
    f.pants_color = OutfitDB.PANTS[o[6]][1]
    if f.team >= 0:
        f.shirt_color = MatchConfig.TEAM_COLORS[f.team]
    elif bot:
        f.shirt_color = Color(MatchConfig.BOT_SHIRTS[bot_index % MatchConfig.BOT_SHIRTS.size()])
    else:
        f.shirt_color = OutfitDB.SHIRTS[o[5]][1]
    f.position = mm.pick_spawn(f) - Vector2(0.0, 38.0)
    add_child(f)
    return f
