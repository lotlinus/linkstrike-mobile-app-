class_name TileLayer
extends Node2D
## Draws one Tiled tile layer from a tileset image. Falls back to flat colours without one.
## The layer is split into 16x16-tile chunks (one canvas item each), so on big maps the engine
## only draws the chunks that are on screen.

const CHUNK := 16

var _tex: Texture2D
var _first_gid := 1
var _columns := 1
var _tile := 64
var _map_w := 1
var _gids := PackedInt32Array()

const FALLBACK := {1: Color("#5d6573"), 2: Color("#7a8497"), 3: Color("#7a6a55"),
    4: Color("#323846"), 5: Color("#5d6573"), 6: Color("#5d6573"), 7: Color("#5d6573"), 8: Color("#323846")}


class Chunk extends Node2D:
    var layer: TileLayer
    var cx := 0
    var cy := 0

    func _draw() -> void:
        layer.draw_chunk(self, cx, cy)


func setup(tex: Texture2D, first_gid: int, columns: int, tile: int, map_w: int, gids: PackedInt32Array) -> void:
    _tex = tex
    _first_gid = first_gid
    _columns = columns
    _tile = tile
    _map_w = map_w
    _gids = gids
    var map_h := ceili(float(gids.size()) / float(map_w))
    for cy in ceili(float(map_h) / float(CHUNK)):
        for cx in ceili(float(map_w) / float(CHUNK)):
            if _chunk_has_tiles(cx, cy, map_h):
                var ch := Chunk.new()
                ch.layer = self
                ch.use_parent_material = true
                ch.cx = cx
                ch.cy = cy
                add_child(ch)


## Clips the art to a smooth, rounded outline (white = terrain in the mask image) and darkens
## a thin rim along it, so the terrain has no square edges.
func set_rounded_mask(mask: Texture2D, map_px: Vector2) -> void:
    var sh := Shader.new()
    sh.code = """shader_type canvas_item;
uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec2 map_px = vec2(1.0);
uniform vec4 rim_color : source_color = vec4(0.063, 0.075, 0.11, 1.0);
varying vec2 wpos;
void vertex() {
    wpos = VERTEX;
}
void fragment() {
    float m = texture(mask, wpos / map_px).r;
    float inner = smoothstep(0.55, 0.92, m);
    COLOR.rgb = mix(rim_color.rgb, COLOR.rgb, inner);
    COLOR.a *= smoothstep(0.38, 0.62, m);
}
"""
    var mat := ShaderMaterial.new()
    mat.shader = sh
    mat.set_shader_parameter("mask", mask)
    mat.set_shader_parameter("map_px", map_px)
    material = mat


func _chunk_has_tiles(cx: int, cy: int, map_h: int) -> bool:
    for ty in range(cy * CHUNK, mini((cy + 1) * CHUNK, map_h)):
        for tx in range(cx * CHUNK, mini((cx + 1) * CHUNK, _map_w)):
            if _gids[ty * _map_w + tx] > 0:
                return true
    return false


func draw_chunk(item: CanvasItem, cx: int, cy: int) -> void:
    var map_h := ceili(float(_gids.size()) / float(_map_w))
    for ty in range(cy * CHUNK, mini((cy + 1) * CHUNK, map_h)):
        for tx in range(cx * CHUNK, mini((cx + 1) * CHUNK, _map_w)):
            var gid := _gids[ty * _map_w + tx]
            if gid <= 0:
                continue
            var dst := Rect2(float(tx * _tile), float(ty * _tile), float(_tile), float(_tile))
            if _tex:
                var idx := gid - _first_gid
                # The tileset image may be higher resolution than the 64px map tiles (e.g. 256px tiles).
                var st := float(_tex.get_width()) / float(_columns)
                var src := Rect2(float(idx % _columns) * st, float(floori(float(idx) / float(_columns))) * st, st, st)
                item.draw_texture_rect_region(_tex, dst, src)
            else:
                item.draw_rect(dst, FALLBACK.get(gid, Color.MAGENTA))
