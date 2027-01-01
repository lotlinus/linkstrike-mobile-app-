class_name Backdrop
extends CanvasLayer
## Painted background behind the map. It slides slowly as the camera moves (parallax): the whole
## picture is spread across the whole map, so one wide image covers a huge level.
## If the picture does not exist yet, a flat colour is used instead. Drop the art in
## res://art/maps/ with the file name listed in MatchConfig.MAP_BACKDROPS.

const DIM := 0.3

var _cam: Camera2D
var _map_size := Vector2.ONE
var _pic: TextureRect
var _laid_out := false


func setup(path: String, fallback_color: Color, cam: Camera2D, map_size: Vector2) -> void:
    layer = -50
    _cam = cam
    _map_size = map_size
    var fill := ColorRect.new()
    fill.color = fallback_color
    fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(fill)
    if ResourceLoader.exists(path):
        _pic = TextureRect.new()
        _pic.texture = load(path)
        _pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        _pic.stretch_mode = TextureRect.STRETCH_SCALE
        _pic.modulate = Color(DIM, DIM, DIM * 1.05)    # keep it darker than the terrain so players and tiles stand out
        add_child(_pic)


func _process(_delta: float) -> void:
    if _pic == null or _cam == null:
        return
    if SaveData.quality == 0 and _laid_out:
        return          # Low quality: the picture is placed once and stays still
    var view := get_viewport().get_visible_rect().size
    var seen := view / _cam.zoom          # world area on screen (changes with zoom)
    var tex_size := _pic.texture.get_size()
    var s := maxf(view.y * 1.15 / tex_size.y, view.x * 1.1 / tex_size.x)
    var size := tex_size * s
    var centre := _cam.get_screen_center_position()
    var span := Vector2(maxf(_map_size.x - seen.x, 1.0), maxf(_map_size.y - seen.y, 1.0))
    var t := ((centre - seen * 0.5) / span).clamp(Vector2.ZERO, Vector2.ONE)
    _pic.size = size
    _pic.position = -(size - view) * t
    _laid_out = true
