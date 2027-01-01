class_name Drill
extends CanvasLayer
## A 60 second training drill (jetpack, aim or power ups) with a personal best.
## Nothing here counts towards stats.

signal done

const LENGTH := 60.0
const COMBO_WINDOW := 4.0
const POWER_COOLDOWN := 5.0
const MODES := {
    "": {"title": "BASICS", "about": "Learn the controls, step by step.", "bots": 1},
    "jetpack": {"title": "JETPACK", "about": "Dodge bullets and bombs. Stay alive longer in fights.", "bots": 0,
        "goal": "Keep moving! +1 for each shot that misses, -2 for each hit."},
    "aim": {"title": "AIM", "about": "Hit moving targets. Land more of your shots.", "bots": 3,
        "goal": "Hit the moving targets. +1 for every hit."},
    "powers": {"title": "POWER UPS", "about": "Time and combine powers to finish kills.", "bots": 3,
        "goal": "Kill = 1. Use a power just before = 3. Two different powers = 5."},
}

var main: Node
var id := ""
var score := 0
var time_left := LENGTH
var _over := false
var _message: Label
var _message_t := 0.0
# jetpack
var _resolved := 0
var _taken := 0
var _next_shot := 1.0
var _bombs := 0
# aim and powers
var _dummies: Array = []
var _was_alive := {}
var _strafe := {}
var _used: Array = []          # [power id, seconds into the drill]
var _cooldowns: Array = []
var _placed := false


static func start(tree: SceneTree, drill_id: String) -> void:
    SaveData.tutorial_done = true
    SaveData.save()
    MatchConfig.tutorial = true
    MatchConfig.drill = drill_id
    MatchConfig.mode_index = 0
    MatchConfig.ghost_rival = {}
    tree.paused = false
    tree.change_scene_to_file("res://main.tscn")


## The drill that would help most after a match, and why.
static func suggest(accuracy: int, shots: int, kills: int, deaths: int, power_kills: int) -> Dictionary:
    if shots >= 15 and accuracy < 25:
        return {"id": "aim", "head": "SHARPEN YOUR AIM", "why": "Only %d%% of your shots landed." % accuracy}
    if deaths > kills:
        return {"id": "jetpack", "head": "STAY IN THE AIR", "why": "You went down %d times. Harder to hit means longer to fight." % deaths}
    if power_kills == 0:
        return {"id": "powers", "head": "USE YOUR POWERS", "why": "No power up kills that match. Good timing wins close fights."}
    return {"id": "aim", "head": "SHARPEN YOUR AIM", "why": "A few more shots on target can turn the next match."}


func setup(match_scene: Node) -> void:
    main = match_scene
    id = MatchConfig.drill
    layer = 25
    var me: Player = main.player
    for f in main.mm.fighters:
        if f == me:
            continue
        _dummies.append(f)
        _was_alive[f] = true
        _strafe[f] = 0.0
        f.died.connect(_on_dummy_died)
    me.damaged.connect(_on_damaged)
    me.hit_dealt.connect(_on_hit)
    _message = Label.new()
    _message.set_anchors_preset(Control.PRESET_TOP_WIDE)
    _message.offset_top = 130.0
    _message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _message.add_theme_font_size_override("font_size", 28)
    _message.add_theme_color_override("font_outline_color", Color.BLACK)
    _message.add_theme_constant_override("outline_size", 8)
    _message.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(_message)
    _say(str(MODES[id]["goal"]), 6.0)


func title() -> String:
    return "%s drill" % str(MODES[id]["title"]).to_lower()


func best() -> int:
    return int(SaveData.drill_best.get(id, 0))


func _say(text: String, seconds: float) -> void:
    _message.text = text
    _message_t = seconds


func _on_damaged(_amount: float) -> void:
    if not _over and id == "jetpack":
        _taken += 1


func _on_hit(_killed: bool) -> void:
    if not _over and id == "aim":
        score += 1


func _on_dummy_died(_victim: Player, attacker: Node) -> void:
    if _over or id != "powers" or attacker != main.player:
        return
    var recent := {}
    for u in _used:
        if LENGTH - time_left - float(u[1]) <= COMBO_WINDOW:
            recent[u[0]] = true
    var points := 1
    if recent.size() >= 2:
        points = 5
        _say("COMBO  +5", 1.5)
    elif recent.size() == 1:
        points = 3
        _say("GOOD TIMING  +3", 1.5)
    score += points


func _physics_process(delta: float) -> void:
    if _over or not main.mm.running:
        return
    var me: Player = main.player
    time_left = maxf(0.0, time_left - delta)
    _message_t -= delta
    if _message_t <= 0.0:
        _message.text = ""
    me.heal(30.0 * delta)
    if me.hp < 35.0:
        me.heal(35.0 - me.hp)          # a drill never knocks you out
    match id:
        "jetpack":
            _run_jetpack(delta, me)
        "aim", "powers":
            _run_targets(delta, me)
    if time_left <= 0.0:
        _finish()


# ------------------------------------------------------------------ jetpack: dodge

func _run_jetpack(delta: float, me: Player) -> void:
    score = maxi(0, _resolved - 2 * _taken)
    _next_shot -= delta
    if _next_shot > 0.0:
        return
    var heat := 1.0 - time_left / LENGTH            # faster as the minute goes on
    _next_shot = lerpf(1.1, 0.45, heat)
    var space := me.get_world_2d().direct_space_state
    for attempt in 8:
        var from: Vector2 = me.global_position + Vector2.from_angle(randf_range(-PI - 0.3, 0.3)) * randf_range(420.0, 560.0)
        var ray := PhysicsRayQueryParameters2D.create(me.global_position, from, 1)
        if not space.intersect_ray(ray).is_empty():
            continue                                # a wall is in the way
        var aim: Vector2 = (me.global_position + me.velocity * 0.25 - from).normalized()
        _bombs += 1
        if _bombs % 6 == 0:
            var bomb := Projectile.new()
            main.add_child(bomb)
            bomb.global_position = from
            bomb.velocity = aim * 420.0
            bomb.radius = 110.0
            bomb.damage = 20.0
            bomb.life = 3.0
            bomb.tree_exited.connect(_on_shot_gone)
        else:
            var bullet := Bullet.new()
            main.add_child(bullet)
            bullet.setup(from, aim * lerpf(560.0, 760.0, heat), 8.0, 1.5, null)
            bullet.color = Color(1.0, 0.45, 0.25)
            bullet.tree_exited.connect(_on_shot_gone)
        AudioManager.play("beep", from, -10.0)
        return


func _on_shot_gone() -> void:
    if not _over:
        _resolved += 1


# ------------------------------------------------------------------ aim and powers: targets

func _run_targets(delta: float, me: Player) -> void:
    for f in _dummies:
        var is_alive: bool = f.alive
        if is_alive and (not _was_alive[f] or not _placed or f.global_position.distance_to(me.global_position) > 900.0):
            _place(f, me)
        _was_alive[f] = is_alive
        if not is_alive or id != "aim":
            continue
        _strafe[f] -= delta
        if _strafe[f] <= 0.0:
            _strafe[f] = randf_range(0.7, 1.8)
            f.controls.move_vec = Vector2(-0.45 if randf() < 0.5 else 0.45, -1.0 if randf() < 0.25 else 0.0)
    _placed = true
    if id != "powers" or me.powers == null:
        return
    var cd: Array = me.powers.cooldowns
    for i in cd.size():
        if i < _cooldowns.size() and float(cd[i]) > float(_cooldowns[i]) + 0.5:
            _used.append([me.powers.picks[i], LENGTH - time_left])     # it just went off
        cd[i] = minf(float(cd[i]), POWER_COOLDOWN)
    _cooldowns = cd.duplicate()


## Puts a target near you, somewhere you can see.
func _place(f: Player, me: Player) -> void:
    var space := me.get_world_2d().direct_space_state
    for attempt in 16:
        var side := -1.0 if randf() < 0.5 else 1.0
        var at: Vector2 = me.global_position + Vector2(side * randf_range(200.0, 520.0), randf_range(-140.0, 10.0))
        var ray := PhysicsRayQueryParameters2D.create(me.global_position, at, 1)
        if space.intersect_ray(ray).is_empty():
            f.global_position = at
            f.velocity = Vector2.ZERO
            break
    f.invuln = 0.3
    if id == "powers":
        f.hp = 45.0               # weakened, so one well timed power can finish it
        f.queue_redraw()


# ------------------------------------------------------------------ end

func _finish() -> void:
    _over = true
    _message.text = ""
    var me: Player = main.player
    me.input_enabled = false
    for f in _dummies:
        f.input_enabled = false
    main.controls.reset()
    main.controls.visible = false
    main.controls.set_process_input(false)
    var record := score > best()
    if record:
        SaveData.drill_best[id] = score
        SaveData.save()
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(root)
    var dim := ColorRect.new()
    dim.color = Color(0.02, 0.05, 0.13, 0.7)
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.add_child(dim)
    var st := UIKit.stage(root)
    UIKit.panel(st, Rect2(400, 180, 480, 370), "%s DRILL" % str(MODES[id]["title"]))
    UIKit.label(st, str(score), Vector2(400, 260), Vector2(480, 90), 76, UIKit.NAVY, HORIZONTAL_ALIGNMENT_CENTER, 0)
    var line := "NEW PERSONAL BEST!" if record else "Personal best: %d" % best()
    if id == "aim" and me.shots > 0:
        line += "   |   Accuracy %d%%" % int(100.0 * minf(1.0, float(me.hits) / float(me.shots)))
    UIKit.label(st, line, Vector2(400, 350), Vector2(480, 40), 22, UIKit.ICE, HORIZONTAL_ALIGNMENT_CENTER, 0)
    var again := UIButton.make("AGAIN", "orange", 200.0, 28)
    again.position = Vector2(430, 430)
    again.pressed.connect(func(): get_tree().reload_current_scene())
    st.add_child(again)
    var leave := UIButton.make("DONE", "dark", 200.0, 28)
    leave.position = Vector2(650, 430)
    leave.pressed.connect(func(): done.emit())
    st.add_child(leave)
