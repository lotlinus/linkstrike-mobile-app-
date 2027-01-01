class_name UIKit
extends RefCounted
## Shared look for the menu, customize, weapons and settings screens.
## Art lives in res://art/ui/ (sliced from the UI sprite sheet). Every screen is laid out on a
## 1280x720 "stage" that is centred on the screen, so wider phones just show more background.

const ROOT := "res://art/ui/"
# Palette: LinkStrike's light steel blue, navy and bright blue
const MIDNIGHT := Color("#dfe7f3")   # background
const GUNMETAL := Color("#f4f7fd")   # light panels
const ICE := Color("#1a6cf0")        # bright blue: accents, highlights
const RED := Color("#F05252")        # danger
const NAVY := Color("#0a1b42")
const FROST := NAVY                  # old name: the main text colour
const ORANGE := ICE                  # old name: the accent
const GREY := Color("#5a6b8c")
const STAGE := Vector2(1280, 720)

static var _cache := {}


static func tex(art: String) -> Texture2D:
    if not _cache.has(art):
        _cache[art] = load(ROOT + art + ".png")
    return _cache[art]


## The light menu backdrop: your art/menu/background.png if present, otherwise a soft
## steel-blue gradient with streaks and a skyline.
static func add_background(root: Control, wash := 0.35) -> void:
    if ResourceLoader.exists("res://art/menu/background.png"):
        _cover(root, load("res://art/menu/background.png"), 1.0)
        if wash > 0.0:       # every screen but the main menu: fade the art so dark text reads
            var veil := ColorRect.new()
            veil.color = Color(0.93, 0.95, 1.0, 0.72)
            veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
            veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
            root.add_child(veil)
        return
    var gradient := Gradient.new()
    gradient.set_color(0, Color("#f7faff"))
    gradient.set_color(1, Color("#c3d0e8"))
    var fill := GradientTexture2D.new()
    fill.gradient = gradient
    fill.fill_to = Vector2(0, 1)
    _cover(root, fill, 1.0)
    _cover(root, load("res://art/menu/streaks.png"), 0.6)
    var sky := TextureRect.new()
    sky.texture = load("res://art/menu/skyline.png")
    sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    sky.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    sky.anchor_top = 0.55
    sky.anchor_right = 1.0
    sky.anchor_bottom = 1.0
    sky.modulate.a = 0.55
    sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root.add_child(sky)


static func _cover(root: Control, texture: Texture2D, alpha: float) -> void:
    var t := TextureRect.new()
    t.texture = texture
    t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    t.modulate.a = alpha
    t.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root.add_child(t)


## The 1280x720 layout area, centred on screen.
## Width of the notch / camera cut-out area, in game units (0 on a computer).
static func side_inset(node: Node) -> float:
    if not OS.has_feature("mobile"):
        return 0.0
    var screen := Vector2(DisplayServer.screen_get_size())
    var safe := DisplayServer.get_display_safe_area()
    var px := maxf(float(safe.position.x), screen.x - float(safe.end.x))
    return maxf(0.0, px) * node.get_viewport().get_visible_rect().size.x / maxf(screen.x, 1.0)


static func stage(root: Control) -> Control:
    var s := Control.new()
    s.anchor_left = 0.5
    s.anchor_right = 0.5
    s.anchor_top = 0.5
    s.anchor_bottom = 0.5
    s.offset_left = -STAGE.x * 0.5
    s.offset_right = STAGE.x * 0.5
    s.offset_top = -STAGE.y * 0.5
    s.offset_bottom = STAGE.y * 0.5
    root.add_child(s)
    return s


static func label(parent: Node, text: String, pos: Vector2, size: Vector2, font_size := 24, color := FROST, align := HORIZONTAL_ALIGNMENT_CENTER, outline := 5) -> Label:
    var l := Label.new()
    l.text = text
    l.position = pos
    l.size = size
    l.horizontal_alignment = align
    l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    l.add_theme_font_size_override("font_size", font_size)
    l.add_theme_color_override("font_color", color)
    if outline > 0 and color.get_luminance() > 0.6:      # dark text on light needs none
        l.add_theme_color_override("font_outline_color", Color.BLACK)
        l.add_theme_constant_override("outline_size", outline)
    l.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(l)
    return l


## Round back button (top-left) and the orange title bar used on the sub screens.
static func bar(parent: Node, r: Rect2, ratio: float, color: Color) -> void:
    var track := ColorRect.new()
    track.color = Color("#c5d2ea")
    track.position = r.position
    track.size = r.size
    track.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(track)
    var fill := ColorRect.new()
    fill.color = color
    fill.position = r.position
    fill.size = Vector2(r.size.x * clampf(ratio, 0.0, 1.0), r.size.y)
    fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(fill)


static func back_button(stage_node: Control, callback: Callable) -> TextureButton:
    var b := TextureButton.new()
    b.texture_normal = tex("back")
    b.ignore_texture_size = true
    b.stretch_mode = TextureButton.STRETCH_SCALE
    b.custom_minimum_size = Vector2(76, 76)
    b.size = Vector2(76, 76)
    b.position = Vector2(24, 20)
    b.pressed.connect(callback)
    b.button_down.connect(func(): b.modulate = Color(0.75, 0.75, 0.75))
    b.button_up.connect(func(): b.modulate = Color.WHITE)
    stage_node.add_child(b)
    return b


static func header(stage_node: Control, text: String) -> void:
    var w := 300.0
    var plate := picture(stage_node, "bar", Vector2(490, 10), Vector2(w, w * aspect("bar")))
    label(plate, text, Vector2(0, 4), Vector2(w, plate.size.y - 8.0), 30, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 4)


## Height divided by width of a UI sprite.
static func aspect(art: String) -> float:
    var t := tex(art)
    return float(t.get_height()) / float(t.get_width())


## A slot button. Its lit-up version (glow and tick) is a bigger picture on top, shown by set_slot_selected().
static func make_slot(size: Vector2) -> TextureButton:
    var b := TextureButton.new()
    b.texture_normal = tex("slot")
    b.ignore_texture_size = true
    b.stretch_mode = TextureButton.STRETCH_SCALE
    b.custom_minimum_size = size
    b.size = size
    var sel := TextureRect.new()
    sel.name = "Sel"
    sel.texture = tex("slot_selected")
    sel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    sel.stretch_mode = TextureRect.STRETCH_SCALE
    sel.position = -size * 0.048
    sel.size = size * 1.096
    sel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    sel.visible = false
    b.add_child(sel)
    return b


static func set_slot_selected(b: TextureButton, on: bool) -> void:
    (b.get_node("Sel") as TextureRect).visible = on


## A framed panel with a header strip. Returns the panel; the title sits in the strip.
static func panel(stage_node: Control, rect: Rect2, title: String) -> NinePatchRect:
    var p := NinePatchRect.new()
    p.texture = tex("panel")
    p.patch_margin_left = 30
    p.patch_margin_right = 30
    p.patch_margin_bottom = 30
    p.patch_margin_top = 70
    p.position = rect.position
    p.size = rect.size
    stage_node.add_child(p)
    label(p, title, Vector2(0, 6), Vector2(rect.size.x, 58), 28, ORANGE)
    return p


## A plain picture of a UI sprite (no clicking), scaled to a size.
static func picture(parent: Node, art: String, pos: Vector2, size: Vector2) -> TextureRect:
    var t := TextureRect.new()
    t.texture = tex(art)
    t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    t.stretch_mode = TextureRect.STRETCH_SCALE
    t.position = pos
    t.size = size
    t.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(t)
    return t


## Builds a soldier wearing the saved outfit and holding a weapon, ready to show off.
static func outfit_rig(parent: Node, weapon_id := "vosk") -> SoldierRig:
    var rig := SoldierRig.new()
    parent.add_child(rig)
    refresh_rig(rig, weapon_id)
    return rig


static func refresh_rig(rig: SoldierRig, weapon_id := "vosk") -> void:
    rig.set_colors(
        OutfitDB.SKINS[SaveData.skin][1], OutfitDB.SHIRTS[SaveData.shirt][1],
        OutfitDB.PANTS[SaveData.pants][1], OutfitDB.HAIR_COLORS[SaveData.hair_color][1])
    rig.set_hair_style(str(OutfitDB.HAIR_STYLES[SaveData.hair_style][1]))
    rig.set_eye_style(str(OutfitDB.EYES[SaveData.eyes][1]))
    rig.set_facial_hair(str(OutfitDB.FACIAL_HAIR[SaveData.facial_hair][1]))
    var w := WeaponDB.get_weapon(weapon_id)
    rig.set_gun(w.gun_length, w.gun_thickness, w.gun_color, w.id)
    rig.set_aim(Vector2(1.0, 0.3).normalized(), 1)
    rig.update_pose(0.016, Vector2.ZERO, true, false)


static func showcase(stage_node: Control, centre_x: float, weapon_id: String, scale_f: float) -> SoldierRig:
    var feet_y := 612.0
    var holder := Node2D.new()
    holder.scale = Vector2(scale_f, scale_f)
    holder.position = Vector2(centre_x, feet_y - 37.0 * scale_f)
    stage_node.add_child(holder)
    return outfit_rig(holder, weapon_id)
