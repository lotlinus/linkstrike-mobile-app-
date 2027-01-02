class_name SpriteKit
extends RefCounted
## Looks for real art for a body part in res://art/soldier/<name>.png.
## If the file isn't there, the soldier keeps drawing the flat placeholder for that part,
## so you can drop art in one piece at a time. See ART_GUIDE.md for the names and sizes.

const ROOT := "res://art/soldier/"

## How each piece of real art is sized and attached. "scale" = game pixels per art pixel (a number, or a Vector2 to stretch x and y separately),
## "pivot" = the joint as a fraction of the art (0..1), "pos" = position override (game px).
## Parts without an entry here are stretched into the placeholder box (hair, guns).
const SPECS := {
    "head": {"scale": 0.080, "pivot": Vector2(0.5, 0.5), "pos": Vector2(0, -37)},
    "torso": {"scale": 0.078, "pivot": Vector2(0.5, 0.5), "pos": Vector2(0, -8)},
    "shirt": {"scale": Vector2(0.108, 0.0737), "pivot": Vector2(0.5, 0.5), "pos": Vector2(0, -8)},
    "arm_front": {"scale": 0.069, "pivot": Vector2(0.06, 0.5)},
    "sleeve_front": {"scale": 0.078, "pivot": Vector2(0.38, 0.5)},
    "hand": {"scale": 0.068, "pivot": Vector2(0.5, 0.5), "pos": Vector2(26, 0)},
    "arm_back": {"scale": 0.069, "pivot": Vector2(0.5, 0.06)},
    "sleeve_back": {"scale": 0.069, "pivot": Vector2(0.5, 0.06)},
    "leg_front": {"scale": 0.067, "pivot": Vector2(0.5, 0.04)},
    "leg_back": {"scale": 0.067, "pivot": Vector2(0.5, 0.04)},
    "pants_front": {"scale": 0.067, "pivot": Vector2(0.5, 0.04)},
    "pants_back": {"scale": 0.067, "pivot": Vector2(0.5, 0.04)},
    "shoe": {"scale": 0.040, "pivot": Vector2(0.5, 0.5), "pos": Vector2(4, 25)},
    "jetpack": {"scale": 0.042, "pivot": Vector2(0.5, 0.5), "pos": Vector2(-15, -10)},
    "eye_neutral": {"scale": 0.048, "pivot": Vector2(0.5, 0.5), "pos": Vector2(8, -39)},
    "eye_angry": {"scale": 0.048, "pivot": Vector2(0.5, 0.5), "pos": Vector2(8, -39)},
    "eye_happy": {"scale": 0.048, "pivot": Vector2(0.5, 0.5), "pos": Vector2(8, -39)},
}

## Held weapon art placement now lives in each weapon pack (WeaponDB.art_spec).

static var _cache := {}


static func part(part_name: String) -> Texture2D:
    if _cache.has(part_name):
        return _cache[part_name]
    var tex: Texture2D = null
    var path := ROOT + part_name + ".png"
    if not ResourceLoader.exists(path):
        for folder in DirAccess.get_directories_at("res://packs"):
            var in_pack := "res://packs/%s/art/%s.png" % [folder, part_name]
            if ResourceLoader.exists(in_pack):
                path = in_pack
                break
    if ResourceLoader.exists(path):
        tex = load(path)
    _cache[part_name] = tex
    return tex


## Effect art: res://art/fx/<name>.png (null if missing, and the code-drawn effect is used).
static func fx(fx_name: String) -> Texture2D:
    var key := "fx_" + fx_name
    if not _cache.has(key):
        var path := "res://art/fx/%s.png" % fx_name
        _cache[key] = load(path) if ResourceLoader.exists(path) else null
    return _cache[key]


## Shell art: res://art/projectiles/rocket.png.
static func projectile(proj_name: String) -> Texture2D:
    var key := "proj_" + proj_name
    if _cache.has(key):
        return _cache[key]
    var tex: Texture2D = null
    var path := "res://art/projectiles/%s.png" % proj_name
    if ResourceLoader.exists(path):
        tex = load(path)
    _cache[key] = tex
    return tex


## Resizes and re-pivots a Part to match its real art (does nothing without art or a spec).
static func fit(p: Part, art: String) -> void:
    if p.texture == null or not SPECS.has(art):
        return
    var spec: Dictionary = SPECS[art]
    var sc = spec["scale"]    # a number (uniform) or a Vector2 (x, y stretched separately)
    var scale_xy: Vector2 = sc if sc is Vector2 else Vector2(float(sc), float(sc))
    var size: Vector2 = p.texture.get_size() * scale_xy
    p.part_size = size
    p.pivot_offset = size * Vector2(spec["pivot"])
    if spec.has("pos"):
        p.position = spec["pos"]
