extends Control
## Weapons screen: every weapon in the game with its stats. Tap one to see it.
## Weapons themselves are found as pickups on the map; this is the reference sheet.


var _slots := {}
var _group := ""
var _stage: Control
var _title: Label
var _gun_pic: TextureRect
var _gun_fallback: ColorRect
var _stats: Label
var _bars: Control
var _shown: WeaponData
var _note: Label
var _equipped: Label
var _big_badge: TextureRect
var _badge_text: Label


func _ready() -> void:
    SaveData.ensure_loaded()
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    UIKit.add_background(self, 0.35)
    var st := UIKit.stage(self)
    _stage = st
    UIKit.back_button(st, _back)
    UIKit.header(st, "WEAPONS")
    _show_collections()


func _back() -> void:
    if _group == "":
        get_tree().change_scene_to_file("res://menu.tscn")
    else:
        get_tree().reload_current_scene()


func _show_collections() -> void:
    var box := Control.new()
    box.name = "Collections"
    _stage.add_child(box)
    var note := UIKit.label(box, "", Vector2(240, 500), Vector2(800, 40), 24, UIKit.NAVY, HORIZONTAL_ALIGNMENT_CENTER, 3)
    var names := ["ENERGY", "CLASSIC", "+"]
    for i in 3:
        var slot := UIKit.make_slot(Vector2(280, 220))
        slot.position = Vector2(170 + i * 330, 230)
        box.add_child(slot)
        UIKit.label(slot, names[i], Vector2.ZERO, Vector2(280, 220), 80 if i == 2 else 40)
        if i == 2:
            # Placeholder: downloading weapon packs gets wired up here later.
            slot.pressed.connect(func(): note.text = "More weapon packs coming soon")
        else:
            slot.pressed.connect(func():
                box.queue_free()
                _show_set(names[i].to_lower()))


func _show_set(group: String) -> void:
    _group = group
    var st := _stage

    var grid := GridContainer.new()
    grid.columns = 3
    grid.add_theme_constant_override("h_separation", 12)
    grid.add_theme_constant_override("v_separation", 12)
    grid.position = Vector2(66, 150)
    st.add_child(grid)
    var ids := WeaponDB.ids_in(group)
    for id in ids:
        var slot := UIKit.make_slot(Vector2(120, 116))
        slot.pressed.connect(_select.bind(id))
        grid.add_child(slot)
        _fill_gun(slot, id, Rect2(18, 20, 88, 80))
        if Progress.badge_tier(id) > 0:
            var mark := _badge(slot, Rect2(78, 6, 36, 36))
            mark.texture = Progress.badge_texture(Progress.badge_tier(id))
        _slots[id] = slot

    var panel := UIKit.panel(st, Rect2(520, 110, 720, 560), "")
    _title = panel.get_child(0) as Label
    _gun_pic = TextureRect.new()
    _gun_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    _gun_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    _gun_pic.position = Vector2(180, 100)
    _gun_pic.size = Vector2(360, 150)
    panel.add_child(_gun_pic)
    _gun_fallback = ColorRect.new()
    _gun_fallback.position = Vector2(180, 160)
    _gun_fallback.size = Vector2(360, 30)
    panel.add_child(_gun_fallback)
    _equipped = UIKit.label(panel, "EQUIPPED FOR MATCHES", Vector2(0, 505), Vector2(720, 36), 22, Color("#1f8f3a"))
    _bars = Control.new()
    _bars.position = Vector2(100, 262)
    _bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _bars.draw.connect(_draw_bars)
    panel.add_child(_bars)
    _stats = UIKit.label(panel, "", Vector2(100, 412), Vector2(520, 90), 21, UIKit.FROST, HORIZONTAL_ALIGNMENT_LEFT, 4)
    _stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _stats.vertical_alignment = VERTICAL_ALIGNMENT_TOP
    _big_badge = _badge(panel, Rect2(560, 90, 130, 130))
    _badge_text = UIKit.label(panel, "", Vector2(540, 222), Vector2(170, 36), 16, UIKit.NAVY, HORIZONTAL_ALIGNMENT_CENTER, 0)
    _note = UIKit.label(st, "The weapon you choose here is the one you will use in every match.\nAmmo is unlimited.", Vector2(40, 560), Vector2(450, 70), 18, UIKit.NAVY, HORIZONTAL_ALIGNMENT_CENTER, 3)
    _note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _select(SaveData.weapon if SaveData.weapon in ids else ids[0], SaveData.weapon in ids)


func _badge(parent: Control, rect: Rect2) -> TextureRect:
    var t := TextureRect.new()
    t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    t.position = rect.position
    t.size = rect.size
    t.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(t)
    return t


## The big badge beside the gun, and how far it is to the next one.
func _show_badge(id: String) -> void:
    var tier := Progress.badge_tier(id)
    var kills := int(SaveData.weapon_kills.get(id, 0))
    _big_badge.texture = Progress.badge_texture(maxi(tier, 1))
    _big_badge.modulate = Color.WHITE if tier > 0 else Color(0.5, 0.5, 0.5, 0.35)
    for child in _big_badge.get_children():
        child.queue_free()
    var tex := SpriteKit.part("gun_" + id)
    if tex != null:                     # your gun art inside the frame
        var gun := _badge(_big_badge, Rect2(25, 36, 80, 50))
        gun.texture = tex
    if tier >= 3:
        _badge_text.text = "GOLD  -  %d kills" % kills
    else:
        _badge_text.text = "%d / %d to %s" % [kills, Progress.BADGE_KILLS[tier], str(Progress.BADGE_NAMES[tier]).to_upper()]


func _fill_gun(parent: Control, id: String, rect: Rect2) -> void:
    var tex := SpriteKit.part("gun_" + id)
    if tex != null:
        var t := TextureRect.new()
        t.texture = tex
        t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        t.position = rect.position
        t.size = rect.size
        t.mouse_filter = Control.MOUSE_FILTER_IGNORE
        parent.add_child(t)
    else:
        UIKit.label(parent, WeaponDB.pickup_label(id), Vector2(0, 0), Vector2(rect.position.x * 2 + rect.size.x, rect.position.y * 2 + rect.size.y), 22)


func _select(id: String, equip := true) -> void:
    if equip:
        SaveData.weapon = id          # choosing a weapon equips it for matches
        SaveData.save()
    _equipped.visible = SaveData.weapon == id
    for k in _slots:
        UIKit.set_slot_selected(_slots[k], k == id)
    var w := WeaponDB.get_weapon(id)
    _title.text = w.display_name.to_upper()
    var tex := SpriteKit.part("gun_" + id)
    _gun_pic.texture = tex
    _gun_fallback.visible = tex == null
    _gun_fallback.color = w.gun_color
    var lines: Array[String] = [w.mode_text]
    if w.spinup > 0.0:
        lines.append("SPIN-UP:  %.1f s" % w.spinup)
    if w.kind == WeaponData.Kind.PROJECTILE:
        lines.append("BLAST RADIUS:  %d" % int(w.blast_radius))
    _stats.text = "\n".join(lines)
    _shown = w
    _show_badge(id)
    _bars.queue_redraw()


## Damage per shot, shots per second, damage per second and run speed.
func _values(w: WeaponData) -> Array:
    var cycle := w.fire_interval + w.burst_gap * (w.burst - 1)
    var rate := w.burst / maxf(cycle, 0.01)
    var hit := w.damage * w.pellets
    return [hit, rate, hit * rate, w.move_mult]


func _draw_bars() -> void:
    var top := [0.01, 0.01, 0.01, 0.01]
    for group in ["energy", "classic"]:
        for id in WeaponDB.ids_in(group):
            var v := _values(WeaponDB.get_weapon(id))
            for i in 4:
                top[i] = maxf(top[i], v[i])
    var mine := _values(_shown)
    var names := ["DAMAGE", "FIRE RATE", "DAMAGE / SEC", "MOBILITY"]
    for i in 4:
        var y := i * 34.0
        _bars.draw_string(ThemeDB.fallback_font, Vector2(0, y + 20), names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UIKit.FROST)
        _bars.draw_rect(Rect2(180, y + 4, 340, 18), Color(0, 0, 0, 0.2))
        _bars.draw_rect(Rect2(180, y + 4, 340.0 * mine[i] / top[i], 18), UIKit.ORANGE)
