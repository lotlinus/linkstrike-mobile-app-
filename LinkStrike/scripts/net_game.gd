class_name NetGame
extends Node
## One LAN match, on either side. Fighters are numbered in the same order on every phone.
## Host: feeds the other players' sticks in, then sends snapshots (30 a second) and events.
## Client: its fighters are "puppets" that only show what the host says.

const SEND_EVERY := 2          # physics frames between snapshots
const STATUS := ["frozen", "stun", "nap", "heavy", "slow", "scramble", "shield", "mirror",
    "dmg_t", "laststand", "ghost", "crit_t", "venom", "hot"]

static var instance: NetGame

var hosting := false
var main: Node                  # the match scene (main.gd)
var fighters: Array = []        # index = net id
var peers: Dictionary = {}      # host: peer id -> fighter index
var barrels: Array = []
var pickups: Array = []
var _queue: Array = []
var _frame := 0
var _dead_for: Dictionary = {}      # client: snapshots in a row calling a standing fighter dead


static func is_client() -> bool:
    return instance != null and is_instance_valid(instance) and not instance.hosting


## Host: tell the clients something happened. Does nothing anywhere else.
static func emit_event(event: Array) -> void:
    if instance != null and is_instance_valid(instance) and instance.hosting:
        instance._queue.append(event)


static func id_of(f: Object) -> int:
    if instance == null or f == null or not is_instance_valid(f):
        return -1
    return instance.fighters.find(f)


func setup(match_scene: Node, is_host: bool, list: Array, peer_map: Dictionary) -> void:
    main = match_scene
    hosting = is_host
    fighters = list
    peers = peer_map
    instance = self
    process_physics_priority = -10        # remote sticks are in place before the fighters move
    for n in match_scene.get_children():
        if n is Pickup:
            pickups.append(n)
    for n in match_scene.map.get_children():
        if n is Barrel:
            barrels.append(n)
    if hosting:
        Lan.peer_left.connect(_on_peer_left)
        Lan.peer_rejoined.connect(_on_peer_rejoined)


func _exit_tree() -> void:
    if instance == self:
        instance = null


func _physics_process(_delta: float) -> void:
    if hosting:
        _host_tick()
    else:
        _client_tick()


# ------------------------------------------------------------------ host

func _host_tick() -> void:
    var now := Time.get_ticks_msec()
    for peer in peers:
        var f: Player = fighters[peers[peer]]
        if f == null or not is_instance_valid(f):
            continue
        var sticks: NetControls = f.controls
        var got: Dictionary = Lan.inputs.get(peer, {})
        var fresh: bool = not got.is_empty() and now - int(got["t"]) < 400    # a silent phone stands still
        sticks.move_vec = got["move"] if fresh else Vector2.ZERO
        sticks.aim_vec = got["aim"] if fresh else Vector2.ZERO
    for a in Lan.actions:
        if peers.has(a[0]):
            var f: Player = fighters[peers[a[0]]]
            if f != null and is_instance_valid(f):
                f.powers.request(a[1])
    Lan.actions.clear()
    if not _queue.is_empty():
        Lan.broadcast_events(_queue.duplicate())
        _queue.clear()
    _frame += 1
    if _frame % SEND_EVERY == 0:
        Lan.broadcast_snapshot(_pack())


func _pack() -> PackedByteArray:
    var b := StreamPeerBuffer.new()
    var mm: MatchManager = main.mm
    b.put_float(mm.time_left)
    b.put_u8((1 if mm.running else 0))
    b.put_16(mm.team_scores[0])
    b.put_16(mm.team_scores[1])
    b.put_u32(Time.get_ticks_msec() - Shutter.epoch_ms)
    var bits := 0
    for i in pickups.size():
        if pickups[i].current_item != "":
            bits |= 1 << i
    b.put_u32(bits)
    bits = 0
    for i in mini(barrels.size(), 32):
        if barrels[i].is_gone():
            bits |= 1 << i
    b.put_u32(bits)
    b.put_u8(fighters.size())
    for i in fighters.size():
        var f: Player = fighters[i]
        if f == null or not is_instance_valid(f):
            b.put_u8(0)
            continue
        b.put_u8(1)
        b.put_float(f.global_position.x)
        b.put_float(f.global_position.y)
        b.put_16(int(f.velocity.x))
        b.put_16(int(f.velocity.y))
        b.put_float(f.rig.arm_direction().angle())
        b.put_u8(roundi(f.bink * 10.0))
        b.put_u8(ceili(f.hp))
        var flags := 0
        flags |= 1 if f.alive else 0
        flags |= 2 if f.thrusting else 0
        flags |= 4 if f.is_on_floor() else 0
        flags |= 8 if f.facing > 0 else 0
        flags |= 16 if f.input_enabled else 0
        flags |= 32 if f.invuln > 0.0 else 0
        b.put_u8(flags)
        b.put_u8(maxi(MatchConfig.BOT_WEAPONS.find(f.weapon.id), 0))
        var status := 0
        for s in STATUS.size():
            if float(f.powers.get(STATUS[s])) > 0.0:
                status |= 1 << s
        b.put_u16(status)
        b.put_u8(ceili(f.powers.armour))
        b.put_u8(f.powers.cooldowns.size())
        for cd in f.powers.cooldowns:
            b.put_u8(ceili(float(cd)))
        b.put_u16(f.kills)
        b.put_u16(f.deaths)
        b.put_u16(f.best_streak)
        b.put_u16(f.shots)
        b.put_u16(f.hits)
    return b.data_array


func _on_peer_left(peer: int) -> void:
    if not peers.has(peer):
        return
    var i: int = peers[peer]
    peers.erase(peer)
    remove_fighter(i)
    emit_event(["gone", i])


func _on_peer_rejoined(old_peer: int, new_peer: int) -> void:
    if not peers.has(old_peer):
        return
    peers[new_peer] = peers[old_peer]
    peers.erase(old_peer)
    var info: Dictionary = main.start_info.duplicate(true)
    info["peers"] = peers.duplicate()
    Lan._rpc_start.rpc_id(new_peer, info)


func remove_fighter(i: int) -> void:
    var f: Player = fighters[i]
    if f == null or not is_instance_valid(f):
        return
    fighters[i] = null
    main.mm.remove(f)
    f.queue_free()


# ------------------------------------------------------------------ client

func _client_tick() -> void:
    var c: TouchControls = main.controls
    Lan.send_input(c.move_vec, c.aim_vec)
    var list: Array = Lan.events.duplicate()
    Lan.events.clear()
    for e in list:
        _apply_event(e)
    if not Lan.snapshot.is_empty():
        _apply(Lan.snapshot)
        Lan.snapshot = PackedByteArray()


func _apply(bytes: PackedByteArray) -> void:
    var b := StreamPeerBuffer.new()
    b.data_array = bytes
    var mm: MatchManager = main.mm
    mm.time_left = b.get_float()
    var running := b.get_u8() == 1
    if not mm.ended:
        mm.running = running
    mm.team_scores[0] = b.get_16()
    mm.team_scores[1] = b.get_16()
    Shutter.epoch_ms = Time.get_ticks_msec() - b.get_u32()
    var bits := b.get_u32()
    for i in pickups.size():
        pickups[i].mirror_item("health" if bits & (1 << i) else "")
    bits = b.get_u32()
    for i in mini(barrels.size(), 32):
        barrels[i].mirror_gone(bits & (1 << i) != 0)
    var count := b.get_u8()
    for i in mini(count, fighters.size()):
        if b.get_u8() == 0:
            remove_fighter(i)
            continue
        var pos := Vector2(b.get_float(), b.get_float())
        var vel := Vector2(b.get_16(), b.get_16())
        var angle := b.get_float()
        var bink := b.get_u8() / 10.0
        var hp := float(b.get_u8())
        var flags := b.get_u8()
        var weapon := b.get_u8()
        var status := b.get_u16()
        var armour := float(b.get_u8())
        var cds: Array = []
        for k in b.get_u8():
            cds.append(float(b.get_u8()))
        var kills := b.get_u16()
        var deaths := b.get_u16()
        var best := b.get_u16()
        var shots := b.get_u16()
        var hits := b.get_u16()
        var f: Player = fighters[i]
        if f == null or not is_instance_valid(f):
            continue
        f.kills = kills
        f.bink = bink
        f.deaths = deaths
        f.best_streak = best
        f.shots = shots
        f.hits = hits
        for s in STATUS.size():
            f.powers.set(STATUS[s], 1.0 if status & (1 << s) else 0.0)
        f.powers.armour = armour
        if cds.size() == f.powers.cooldowns.size():
            f.powers.cooldowns = cds
        var alive := flags & 1 != 0
        if alive and not f.alive:
            f.respawn_at(pos + Vector2(0.0, 38.0))
        f.mirror_state(pos, vel, angle, hp, flags, str(MatchConfig.BOT_WEAPONS[weapon]))
        # The "die" event normally does this. This covers a phone that rejoined after the death.
        _dead_for[i] = int(_dead_for.get(i, 0)) + 1 if not alive and f.alive else 0
        if _dead_for[i] > 15:
            f.hide_as_dead()


func _fighter(i: int) -> Player:
    if i < 0 or i >= fighters.size():
        return null
    var f: Player = fighters[i]
    return f if f != null and is_instance_valid(f) else null


func _apply_event(e: Array) -> void:
    var world: Node = main
    match str(e[0]):
        "shot":
            var f := _fighter(e[1])
            if f != null:
                f.mirror_shot(str(e[2]), e[3], e[4], e[5])
        "hit":
            var f := _fighter(e[1])
            if f != null:
                f.show_hit(e[3], e[4], e[5], _fighter(e[2]), e[6])
        "die":
            var f := _fighter(e[1])
            if f != null and f.alive:
                f.death_cause = str(e[3])
                f.die(_fighter(e[2]))
        "count":
            main.hud.show_countdown(str(e[1]))
            if str(e[1]) != "":
                AudioManager.play("go" if str(e[1]) == "GO!" else "beep")
        "stats":
            if _fighter(e[1]) == main.player and main.player != null:
                Ghost.apply_stats(main.player, e[2])
        "toxic":
            ToxicCloud.spawn(main, e[1])
        "end":
            main.mm.finish()
        "gone":
            remove_fighter(e[1])
        "ring":
            PowerFx.ring(world, str(e[1]), e[2], e[3])
        "line":
            PowerFx.line(world, str(e[1]), e[2], e[3])
        "bolt":
            PowerFx.bolt(world, e[1])
        "vase":
            var f := _fighter(e[3])
            if f != null:
                VaseZone.spawn(world, e[1], e[2], f)
        "used":
            var f := _fighter(e[1])
            if f != null:
                PowerFx.icon_pop(f, str(e[2]))
                AudioManager.play(str(Powers.info(str(e[2]))["sound"]), f.global_position)
        "boom":
            Blast.spawn(world, e[1], e[2])
            AudioManager.play("explosion", e[1])
