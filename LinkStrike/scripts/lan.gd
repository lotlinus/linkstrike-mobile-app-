extends Node
## LAN multiplayer (autoload "Lan"). One phone hosts a room; the others join over the same Wi-Fi / hotspot.
## Host-authoritative: the host runs the match and the bots; clients send their sticks and power taps
## and mirror what the host sends back (see net_game.gd).
## Rooms are found by a UDP broadcast; typing the host's IP always works as a fallback.

signal lobby_changed
signal servers_changed
signal joined                              # client: host accepted us
signal lost(reason: String)                # client: couldn't connect / host left / rejected
signal match_starting(info: Dictionary)    # client: the host started a match
signal back_to_lobby                       # client: the host went back to the lobby
signal peer_left(peer: int)                # host: a client dropped and did not come back in time
signal peer_rejoined(old_peer: int, new_peer: int)   # host: a dropped client reconnected mid-match

const PORT := 47780
const DISC_PORT := 47779
const MAX_PLAYERS := 8
const GRACE_MS := 45000           # how long the host keeps a dropped player's soldier waiting for a rejoin
const PROTO := 8
const GAME_ID := "linkstrike2-lan"
const NONE := 0
const HOST := 1
const CLIENT := 2

var role: int = NONE
var room: String = ""
var settings: Dictionary = {}
var members: Dictionary = {}      # peer id -> profile {name, outfit, weapon, powers, ...}
var order: Array = []             # peer ids in join order (host = 1 first)
var servers: Dictionary = {}      # ip -> {room, map, n, max, busy, seen}
var inputs: Dictionary = {}       # host: peer id -> {move, aim, t}
var start_info: Dictionary = {}   # client: how the running match was set up
var events: Array = []            # client: match events not yet shown
var snapshot := PackedByteArray() # client: newest world snapshot not yet applied
var actions: Array = []           # host: [peer, power slot] taps not yet used
var host_on_open := false          # the menu's INVITE button
var notice := ""                  # shown once by the LAN screen
var in_match: bool = false
var my_profile: Dictionary = {}
var dropped: Dictionary = {}      # host: token -> {peer, t, profile} for players who lost connection mid-match
var last_ip: String = ""          # client: the host we joined
var rejoin_ip: String = ""        # client: set when we dropped out of a match; the menu offers REJOIN for GRACE_MS
var rejoin_t: int = 0
var scan_ok: bool = true          # false when room search could not start (the IP box still works)

var _wired: bool = false
var _welcomed: bool = false
var _connect_t: float = 0.0
var _bc_t: float = 0.0
var _tx: PacketPeerUDP = null
var _rx: PacketPeerUDP = null


# ------------------------------------------------------------------ helpers
const UNREACHABLE := "Couldn't reach the host. Put both phones on the same Wi-Fi, or turn on the host's hotspot and connect to it, then try again."


func rejoin_available() -> bool:
    return rejoin_ip != "" and Time.get_ticks_msec() - rejoin_t < GRACE_MS


func is_host() -> bool:
    return role == HOST


func my_id() -> int:
    return multiplayer.get_unique_id() if role != NONE else 1


func local_ips() -> Array:
    var out: Array = []
    for a in IP.get_local_addresses():
        var s: String = str(a)
        if s.count(".") == 3 and not s.begins_with("127.") and not s.begins_with("169.254."):
            out.append(s)
    out.sort_custom(func(x: String, y: String) -> bool:
        return _rank(x) < _rank(y))
    return out


func _rank(ip: String) -> int:
    if ip.begins_with("192.168."):
        return 0
    if ip.begins_with("10."):
        return 1
    if ip.begins_with("172."):
        return 2
    return 3


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS


func _wire() -> void:
    if _wired:
        return
    _wired = true
    multiplayer.peer_disconnected.connect(_on_peer_gone)
    multiplayer.connected_to_server.connect(_on_connected)
    multiplayer.connection_failed.connect(func() -> void: _drop(UNREACHABLE))
    multiplayer.server_disconnected.connect(func() -> void: _drop("Lost connection to the host. The host may have left, or the Wi-Fi dropped."))


func _drop(reason: String) -> void:
    if role != CLIENT:
        return
    if in_match and _welcomed and last_ip != "":
        rejoin_ip = last_ip
        rejoin_t = Time.get_ticks_msec()
    leave()
    lost.emit(reason)


func leave() -> void:
    if multiplayer.multiplayer_peer != null:
        multiplayer.multiplayer_peer.close()
        multiplayer.multiplayer_peer = null
    role = NONE
    members.clear()
    order.clear()
    inputs.clear()
    dropped.clear()
    in_match = false
    _welcomed = false
    start_info = {}
    events.clear()
    actions.clear()
    snapshot = PackedByteArray()
    if _tx != null:
        _tx.close()
        _tx = null


# ------------------------------------------------------------------ host
func host_start(profile: Dictionary, p_settings: Dictionary) -> String:
    leave()
    if local_ips().is_empty():
        return "No Wi-Fi or hotspot found. Turn on Wi-Fi (or your phone's hotspot) first, then host again."
    var peer := ENetMultiplayerPeer.new()
    if peer.create_server(PORT, MAX_PLAYERS - 1) != OK:
        return "Couldn't open the room (port %d busy). Close other rooms and try again." % PORT
    multiplayer.multiplayer_peer = peer
    _wire()
    role = HOST
    room = "%s's room" % str(profile["name"])
    settings = p_settings.duplicate(true)
    members = {1: profile}
    order = [1]
    _tx = PacketPeerUDP.new()
    _tx.set_broadcast_enabled(true)
    _bc_t = 0.0
    stop_scan()
    return ""


func set_settings(p_settings: Dictionary) -> void:
    settings = p_settings.duplicate(true)
    _push_lobby()


func _push_lobby() -> void:
    if role != HOST:
        return
    var list: Array = []
    for id in order:
        list.append({"id": id, "name": str(members[id]["name"])})
    for id in order:
        if id != 1:
            _rpc_lobby.rpc_id(id, list, settings, room)
    lobby_changed.emit()


func _clean(profile: Dictionary) -> Dictionary:
    var nm: String = str(profile.get("name", "Player")).strip_edges().left(SaveData.NAME_MAX)
    if nm == "":
        nm = "Player"
    var base: String = nm
    var n: int = 2
    var taken: Array = []
    for id in order:
        taken.append(str(members[id]["name"]).to_lower())
    while nm.to_lower() in taken:
        nm = "%s %d" % [base, n]
        n += 1
    var wid := str(profile.get("weapon", "vosk"))
    if not WeaponDB.is_weapon(wid):
        wid = "vosk"
    var raw: Variant = profile.get("outfit", [])
    var sizes := [OutfitDB.SKINS.size(), OutfitDB.HAIR_COLORS.size(), OutfitDB.HAIR_STYLES.size(), OutfitDB.EYES.size(),
        OutfitDB.FACIAL_HAIR.size(), OutfitDB.SHIRTS.size(), OutfitDB.PANTS.size()]
    var outfit: Array = []
    for i in sizes.size():
        var v := 0
        if raw is Array and i < raw.size():
            v = clampi(int(raw[i]), 0, sizes[i] - 1)
        outfit.append(v)
    var pw: Variant = profile.get("powers", [])
    return {"name": nm, "outfit": outfit, "weapon": wid, "powers": Powers.clean(pw) if pw is Array else [],
        "fire": clampf(float(profile.get("fire", 0.35)), 0.1, 0.7), "assist": bool(profile.get("assist", true)), "hover": bool(profile.get("hover", false)),
        "token": str(profile.get("token", "")).left(40),
        "outfit_ids": Array(profile.get("outfit_ids", []) if profile.get("outfit_ids") is Array else []).slice(0, 7).map(func(v): return str(v).left(60)),
        "ghost": Ghost.clean(profile.get("ghost", {}))}


## Host: ship each client the match setup.
func send_start(info: Dictionary) -> void:
    in_match = true
    actions.clear()
    for peer in order:
        if peer != 1:
            _rpc_start.rpc_id(peer, info)


func end_match() -> void:
    if role != HOST:
        return
    in_match = false
    dropped.clear()
    for id in order:
        if id != 1:
            _rpc_to_lobby.rpc_id(id)
    _push_lobby()


func broadcast_snapshot(bytes: PackedByteArray) -> void:
    for id in order:
        if id != 1:
            _rpc_snap.rpc_id(id, bytes)


func broadcast_events(list: Array) -> void:
    for id in order:
        if id != 1:
            _rpc_events.rpc_id(id, list)


func _on_peer_gone(id: int) -> void:
    if role != HOST or not members.has(id):
        return
    var prof: Dictionary = members[id]
    var tok: String = str(prof.get("token", ""))
    members.erase(id)
    order.erase(id)
    inputs.erase(id)
    if in_match and tok != "":
        # mid-match drop: keep the soldier (idle) for GRACE_MS so the player can rejoin
        dropped[tok] = {"peer": id, "t": Time.get_ticks_msec(), "profile": prof}
    else:
        peer_left.emit(id)
    _push_lobby()


# ------------------------------------------------------------------ client
func join(ip: String, profile: Dictionary) -> String:
    leave()
    var peer := ENetMultiplayerPeer.new()
    if peer.create_client(ip.strip_edges(), PORT) != OK:
        return "Couldn't connect to %s. Check the address and that the host has opened a room." % ip
    last_ip = ip.strip_edges()
    multiplayer.multiplayer_peer = peer
    _wire()
    role = CLIENT
    my_profile = profile
    _welcomed = false
    _connect_t = 7.0
    stop_scan()
    return ""


func _on_connected() -> void:
    if role == CLIENT:
        _rpc_hello.rpc_id(1, PROTO, my_profile)


func send_input(move: Vector2, aim: Vector2) -> void:
    if role == CLIENT and _welcomed:
        _rpc_input.rpc_id(1, move, aim)


func send_power(slot: int) -> void:
    if role == CLIENT and _welcomed:
        _rpc_power.rpc_id(1, slot)


# ------------------------------------------------------------------ RPCs: client -> host
@rpc("any_peer", "call_remote", "reliable")
func _rpc_hello(proto: int, profile: Dictionary) -> void:
    if role != HOST:
        return
    var id: int = multiplayer.get_remote_sender_id()
    var why: String = ""
    var tok: String = str(profile.get("token", ""))
    if proto == PROTO and in_match and tok != "":
        # same phone reconnecting: if the host has not noticed the old connection is dead yet, retire it now
        for mid in order.duplicate():
            if int(mid) != 1 and int(mid) != id and str(members[mid].get("token", "")) == tok:
                var old: int = int(mid)
                _on_peer_gone(old)
                if multiplayer.multiplayer_peer != null:
                    multiplayer.multiplayer_peer.disconnect_peer(old)
        if dropped.has(tok):
            var d: Dictionary = dropped[tok]
            dropped.erase(tok)
            members[id] = d["profile"]
            order.append(id)
            _rpc_welcome.rpc_id(id)
            peer_rejoined.emit(int(d["peer"]), id)
            _push_lobby()
            return
    if proto != PROTO:
        why = "Different game versions: update both phones."
    elif in_match:
        why = "A match is already in progress. Wait for it to finish, then join again."
    elif members.size() >= MAX_PLAYERS:
        why = "The room is full (%d players max)." % MAX_PLAYERS
    if why != "":
        _rpc_reject.rpc_id(id, why)
        get_tree().create_timer(0.4).timeout.connect(func() -> void:
            if role == HOST and multiplayer.multiplayer_peer != null:
                multiplayer.multiplayer_peer.disconnect_peer(id))
        return
    members[id] = _clean(profile)
    order.append(id)
    _rpc_welcome.rpc_id(id)
    _push_lobby()


@rpc("any_peer", "call_remote", "unreliable_ordered", 2)
func _rpc_input(move: Vector2, aim: Vector2) -> void:
    if role != HOST:
        return
    var id: int = multiplayer.get_remote_sender_id()
    if not members.has(id) or not move.is_finite() or not aim.is_finite():
        return
    inputs[id] = {"move": move.limit_length(1.0), "aim": aim.limit_length(1.0), "t": Time.get_ticks_msec()}


@rpc("any_peer", "call_remote", "reliable")
func _rpc_power(slot: int) -> void:
    if role != HOST:
        return
    var id: int = multiplayer.get_remote_sender_id()
    if members.has(id) and in_match:
        actions.append([id, clampi(slot, 0, Powers.MAX_PICKS - 1)])


# ------------------------------------------------------------------ RPCs: host -> client
@rpc("authority", "call_remote", "reliable")
func _rpc_welcome() -> void:
    _welcomed = true
    rejoin_ip = ""
    joined.emit()


@rpc("authority", "call_remote", "reliable")
func _rpc_reject(reason: String) -> void:
    _drop(reason)


@rpc("authority", "call_remote", "reliable")
func _rpc_lobby(list: Array, p_settings: Dictionary, p_room: String) -> void:
    if role != CLIENT:
        return
    members.clear()
    order.clear()
    for e: Dictionary in list:
        members[int(e["id"])] = {"name": str(e["name"])}
        order.append(int(e["id"]))
    settings = p_settings
    room = p_room
    lobby_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _rpc_start(info: Dictionary) -> void:
    if role != CLIENT:
        return
    in_match = true
    start_info = info
    events.clear()
    snapshot = PackedByteArray()
    match_starting.emit(info)


@rpc("authority", "call_remote", "reliable")
func _rpc_to_lobby() -> void:
    if role != CLIENT:
        return
    in_match = false
    back_to_lobby.emit()


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _rpc_snap(bytes: PackedByteArray) -> void:
    if role == CLIENT:
        snapshot = bytes


@rpc("authority", "call_remote", "reliable")
func _rpc_events(list: Array) -> void:
    if role == CLIENT and in_match:
        events.append_array(list)


# ------------------------------------------------------------------ room discovery (UDP broadcast)
func start_scan() -> void:
    if _rx != null:
        return
    _rx = PacketPeerUDP.new()
    if _rx.bind(DISC_PORT) != OK:
        _rx = null          # port busy: the IP box still works
    scan_ok = _rx != null
    servers.clear()


func stop_scan() -> void:
    if _rx != null:
        _rx.close()
        _rx = null


func _broadcast() -> void:
    if _tx == null:
        return
    var msg: Dictionary = {"g": GAME_ID, "p": PROTO, "room": room, "map": str(settings.get("map", "")),
        "n": members.size(), "max": MAX_PLAYERS, "busy": in_match}
    var data: PackedByteArray = JSON.stringify(msg).to_utf8_buffer()
    var targets: Array = ["255.255.255.255"]
    for ip in local_ips():
        var parts: PackedStringArray = str(ip).split(".")
        targets.append("%s.%s.%s.255" % [parts[0], parts[1], parts[2]])   # many hotspots drop 255.255.255.255
    for t in targets:
        _tx.set_dest_address(str(t), DISC_PORT)
        _tx.put_packet(data)


func _process(delta: float) -> void:
    if role == HOST and not dropped.is_empty():
        var now_ms: int = Time.get_ticks_msec()
        for tok in dropped.keys():
            if now_ms - int(dropped[tok]["t"]) > GRACE_MS:
                var gone: int = int(dropped[tok]["peer"])
                dropped.erase(tok)
                peer_left.emit(gone)             # grace is over: the soldier leaves the match
    if role == HOST and _tx != null:
        _bc_t -= delta
        if _bc_t <= 0.0:
            _bc_t = 1.0
            _broadcast()
    if role == CLIENT and not _welcomed:
        _connect_t -= delta
        if _connect_t <= 0.0:
            _drop(UNREACHABLE)
    if _rx != null:
        var changed: bool = false
        while _rx.get_available_packet_count() > 0:
            var raw: String = _rx.get_packet().get_string_from_utf8()
            var ip: String = _rx.get_packet_ip()
            var v: Variant = JSON.parse_string(raw)
            if v is Dictionary and str(v.get("g", "")) == GAME_ID and int(v.get("p", 0)) == PROTO:
                if not servers.has(ip):
                    changed = true
                elif str(servers[ip]["room"]) != str(v["room"]) or int(servers[ip]["n"]) != int(v["n"]) or bool(servers[ip]["busy"]) != bool(v["busy"]) or str(servers[ip]["map"]) != str(v["map"]):
                    changed = true
                servers[ip] = {"room": str(v["room"]), "map": str(v["map"]), "n": int(v["n"]), "max": int(v["max"]), "busy": bool(v["busy"]), "seen": Time.get_ticks_msec()}
        for ip in servers.keys():
            if Time.get_ticks_msec() - int(servers[ip]["seen"]) > 4000:
                servers.erase(ip)
                changed = true
        if changed:
            servers_changed.emit()
