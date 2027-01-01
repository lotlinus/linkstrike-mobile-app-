class_name MapLoader
extends Node2D
## Loads a Tiled .tmx map. Expected layers (same idea as the reference game's maps):
##   tilebg, tile            tile layers (art only)
##   collision               object layer: rectangles and polygons = solid terrain (older maps)
##   navgrid                 same shapes but only for bot route finding and the minimap (no physics)
##   terrain                 closed outlines (polygons) of the open space: the rounded collision,
##                           built as line segments. Needs <map>_mask.png next to the .tmx for the art.
##   objects                 object layer, read by NAME PREFIX:
##       sp_p_*  free-for-all spawn      sp_a_* / sp_b_*  team A / team B spawn
##       wp_*    pickup spot (property "weapons" = comma list of item ids)
## Spawn points are FEET positions. Pickup points are cell centres.

static var current: MapLoader      # the map of the running match (bots use it for navigation)

var map_size_tiles := Vector2i.ZERO
var tile_size := 64
var size_px := Vector2.ZERO
var spawns := {"free": [], "team_a": [], "team_b": []}
var weapon_spawns: Array = []    # each: {"pos": Vector2, "items": Array}
var props: Array = []             # each: {"kind": String, "pos": Vector2, "flip": bool}
var nav: AStarGrid2D                # route finding for bots (cells = tiles)
var solid_grid := PackedByteArray() # 1 = tile blocked by terrain
var _col_rects: Array[Rect2] = []
var _col_polys: Array[PackedVector2Array] = []
var _segments := PackedVector2Array()    # terrain outlines as segment pairs
var _mask: Texture2D                     # rounded-terrain mask for the tile art

var _tex: Texture2D
var _first_gid := 1
var _columns := 1


func load_map(path: String) -> bool:
    var parser := XMLParser.new()
    var err := parser.open(path)
    if err != OK:
        push_error("MapLoader: cannot open %s (error %d). In an exported build add *.tmx to Export > Resources > non-resource filters." % [path, err])
        return false

    var base_dir := path.get_base_dir()
    var mask_path := path.get_basename() + "_mask.png"
    if ResourceLoader.exists(mask_path):
        _mask = load(mask_path)
    var group := ""
    var layer_name := ""
    var in_data := false
    var data_text := ""
    var obj := {}
    var in_object := false

    while parser.read() == OK:
        var ntype := parser.get_node_type()
        if ntype == XMLParser.NODE_ELEMENT:
            var tag := parser.get_node_name()
            if tag == "map":
                map_size_tiles = Vector2i(_ai(parser, "width"), _ai(parser, "height"))
                tile_size = maxi(_ai(parser, "tilewidth"), 1)
            elif tag == "tileset":
                _first_gid = maxi(_ai(parser, "firstgid"), 1)
                _columns = maxi(_ai(parser, "columns"), 1)
            elif tag == "image":
                var tex_path := base_dir.path_join(parser.get_named_attribute_value_safe("source"))
                if ResourceLoader.exists(tex_path):
                    _tex = load(tex_path)
            elif tag == "layer":
                layer_name = parser.get_named_attribute_value_safe("name")
            elif tag == "data":
                in_data = true
                data_text = ""
            elif tag == "objectgroup":
                group = parser.get_named_attribute_value_safe("name")
            elif tag == "object":
                obj = {
                    "name": parser.get_named_attribute_value_safe("name"),
                    "x": _af(parser, "x"), "y": _af(parser, "y"),
                    "w": _af(parser, "width"), "h": _af(parser, "height"),
                    "points": PackedVector2Array(), "props": {},
                }
                in_object = true
                if parser.is_empty():
                    _finish_object(group, obj)
                    in_object = false
            elif tag == "polygon" and in_object:
                obj["points"] = _parse_points(parser.get_named_attribute_value_safe("points"))
            elif tag == "property" and in_object:
                obj["props"][parser.get_named_attribute_value_safe("name")] = parser.get_named_attribute_value_safe("value")
        elif ntype == XMLParser.NODE_TEXT:
            if in_data:
                data_text += parser.get_node_data()
        elif ntype == XMLParser.NODE_ELEMENT_END:
            var end_tag := parser.get_node_name()
            if end_tag == "data":
                in_data = false
                _add_tile_layer(layer_name, data_text)
            elif end_tag == "object":
                _finish_object(group, obj)
                in_object = false
            elif end_tag == "objectgroup":
                group = ""

    size_px = Vector2(map_size_tiles) * float(tile_size)
    _build_terrain_body()
    _spawn_props()
    current = self
    _build_nav()
    return true


## Marks every tile that terrain blocks (thin platforms count) and builds the bots' route grid.
func _build_nav() -> void:
    var w := map_size_tiles.x
    var h := map_size_tiles.y
    solid_grid.resize(w * h)
    solid_grid.fill(0)
    var ts := float(tile_size)
    for r in _col_rects:
        for cy in range(maxi(floori(r.position.y / ts), 0), mini(ceili(r.end.y / ts), h)):
            for cx in range(maxi(floori(r.position.x / ts), 0), mini(ceili(r.end.x / ts), w)):
                if Rect2(float(cx) * ts, float(cy) * ts, ts, ts).intersection(r).get_area() >= 0.3 * ts * ts:
                    solid_grid[cy * w + cx] = 1
    for poly in _col_polys:
        var box := Rect2(poly[0], Vector2.ZERO)
        for p in poly:
            box = box.expand(p)
        for cy in range(maxi(floori(box.position.y / ts), 0), mini(ceili(box.end.y / ts), h)):
            for cx in range(maxi(floori(box.position.x / ts), 0), mini(ceili(box.end.x / ts), w)):
                solid_grid[cy * w + cx] = 1
    nav = AStarGrid2D.new()
    nav.region = Rect2i(0, 0, w, h)
    nav.cell_size = Vector2(ts, ts)
    nav.offset = Vector2(ts * 0.5, ts * 0.5)
    nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
    nav.update()
    for cy in h:
        for cx in w:
            if solid_grid[cy * w + cx] == 1:
                nav.set_point_solid(Vector2i(cx, cy), true)
    # Prefer the middle of corridors: cells next to terrain cost more.
    for cy in h:
        for cx in w:
            if solid_grid[cy * w + cx] == 1:
                continue
            var near := false
            for dy in range(-1, 2):
                for dx in range(-1, 2):
                    var nx := cx + dx
                    var ny := cy + dy
                    if nx >= 0 and ny >= 0 and nx < w and ny < h and solid_grid[ny * w + nx] == 1:
                        near = true
            if near:
                nav.set_point_weight_scale(Vector2i(cx, cy), 3.0)


## Route between two world points: a list of tile-centre positions (empty if there is none).
func nav_path(from: Vector2, to: Vector2) -> PackedVector2Array:
    if nav == null:
        return PackedVector2Array()
    var a := _free_cell(from)
    var b := _free_cell(to)
    if a.x < 0 or b.x < 0:
        return PackedVector2Array()
    return nav.get_point_path(a, b, true)


func _free_cell(p: Vector2) -> Vector2i:
    var w := map_size_tiles.x
    var h := map_size_tiles.y
    var cell := Vector2i(clampi(floori(p.x / float(tile_size)), 0, w - 1), clampi(floori(p.y / float(tile_size)), 0, h - 1))
    for radius in 4:
        for dy in range(-radius, radius + 1):
            for dx in range(-radius, radius + 1):
                var n := cell + Vector2i(dx, dy)
                if n.x >= 0 and n.y >= 0 and n.x < w and n.y < h and solid_grid[n.y * w + n.x] == 0:
                    return n
    return Vector2i(-1, -1)


## One pixel per tile (solid = light, open = dark), for the minimap.
func minimap_texture(mark_items := false) -> ImageTexture:
    var img := Image.create(map_size_tiles.x, map_size_tiles.y, false, Image.FORMAT_RGBA8)
    for y in map_size_tiles.y:
        for x in map_size_tiles.x:
            img.set_pixel(x, y, Color(0.62, 0.66, 0.74, 1.0) if solid_grid[y * map_size_tiles.x + x] == 1 else Color(0.05, 0.06, 0.09, 0.55))
    if mark_items:
        for spot in weapon_spawns:
            var c := Vector2i(spot["pos"] / float(tile_size))
            if c.x >= 0 and c.y >= 0 and c.x < map_size_tiles.x and c.y < map_size_tiles.y:
                img.set_pixel(c.x, c.y, Color(0.35, 0.9, 0.35))
        for key in ["free", "team_a", "team_b"]:
            for p in spawns[key]:
                var c2 := Vector2i((p as Vector2) / float(tile_size))
                if c2.x >= 0 and c2.y >= 0 and c2.x < map_size_tiles.x and c2.y < map_size_tiles.y:
                    img.set_pixel(c2.x, c2.y, Color(1.0, 0.7, 0.2))
    return ImageTexture.create_from_image(img)


func _ai(parser: XMLParser, attr: String) -> int:
    return parser.get_named_attribute_value_safe(attr).to_int()


func _af(parser: XMLParser, attr: String) -> float:
    return parser.get_named_attribute_value_safe(attr).to_float()


func _parse_points(text: String) -> PackedVector2Array:
    var pts := PackedVector2Array()
    for pair in text.split(" ", false):
        var xy := pair.split(",")
        if xy.size() == 2:
            pts.append(Vector2(xy[0].to_float(), xy[1].to_float()))
    return pts


func _add_tile_layer(layer: String, csv: String) -> void:
    var ids := PackedInt32Array()
    for token in csv.replace("\n", "").replace(" ", "").split(",", false):
        ids.append(token.to_int())
    var tl := TileLayer.new()
    tl.setup(_tex, _first_gid, _columns, tile_size, map_size_tiles.x, ids)
    tl.z_index = -20 if layer == "tilebg" else -10
    if layer == "tile" and _mask != null:
        tl.set_rounded_mask(_mask, Vector2(map_size_tiles) * float(tile_size))
    if layer == "tilebg":
        tl.modulate = Color(0.78, 0.78, 0.8)     # keep the background wall a bit darker than the terrain
    add_child(tl)


func _finish_object(group: String, o: Dictionary) -> void:
    if group == "collision":
        _add_collision(o, true)
        return
    if group == "navgrid":
        _add_collision(o, false)
        return
    if group == "terrain":
        _add_terrain_loop(o["points"])
        return
    var pos := Vector2(o["x"], o["y"])
    var obj_name: String = o["name"]
    if obj_name.begins_with("sp_p"):
        spawns["free"].append(pos)
    elif obj_name.begins_with("sp_a"):
        spawns["team_a"].append(pos)
    elif obj_name.begins_with("sp_b"):
        spawns["team_b"].append(pos)
    elif obj_name.begins_with("wp_"):
        var list := str(o["props"].get("weapons", "")).split(",", false)
        weapon_spawns.append({"pos": pos, "items": Array(list)})
    elif obj_name.begins_with("prop_"):
        props.append({"kind": obj_name.substr(5).get_slice("#", 0), "pos": pos, "flip": str(o["props"].get("flip", "0")) == "1", "extra": o["props"]})


func _add_collision(o: Dictionary, physics: bool) -> void:
    var body := StaticBody2D.new()
    body.collision_layer = 1
    body.collision_mask = 0
    var points: PackedVector2Array = o["points"]
    if points.size() >= 3:
        body.position = Vector2(o["x"], o["y"])
        var shifted := PackedVector2Array()
        for p in points:
            shifted.append(p + body.position)
        _col_polys.append(shifted)
        var poly := CollisionPolygon2D.new()
        poly.polygon = points
        body.add_child(poly)
    else:
        var w: float = o["w"]
        var h: float = o["h"]
        _col_rects.append(Rect2(float(o["x"]), float(o["y"]), w, h))
        body.position = Vector2(float(o["x"]) + w * 0.5, float(o["y"]) + h * 0.5)
        var shape := CollisionShape2D.new()
        var rect := RectangleShape2D.new()
        rect.size = Vector2(w, h)
        shape.shape = rect
        body.add_child(shape)
    if physics:
        add_child(body)
    else:
        body.free()


## One closed outline of the open space -> segment pairs (collected into a single body).
func _add_terrain_loop(points: PackedVector2Array) -> void:
    var n := points.size()
    for i in n:
        _segments.append(points[i])
        _segments.append(points[(i + 1) % n])


func _build_terrain_body() -> void:
    if _segments.is_empty():
        return
    var body := StaticBody2D.new()
    body.collision_layer = 1
    body.collision_mask = 0
    var shape := CollisionShape2D.new()
    var concave := ConcavePolygonShape2D.new()
    concave.segments = _segments
    shape.shape = concave
    body.add_child(shape)
    add_child(body)


func _spawn_props() -> void:
    Shutter.epoch_ms = Time.get_ticks_msec()
    for p in props:
        var n := MapProp.make(p["kind"], p["pos"], p["flip"], p["extra"])
        if n != null:
            add_child(n)
