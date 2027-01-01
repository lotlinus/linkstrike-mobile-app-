class_name UIButton
extends TextureButton
## A button made from the UI sprites. kind: "dark" (menu rows and tabs), "orange" (main action),
## "pill" (toggle with a circle on the left). set_selected() swaps to the lit-up look.

var label: Label
var text: String:
    set(value):
        text = value
        if label != null:
            label.text = value

var _normal: Texture2D
var _lit: Texture2D


static func make(text_value: String, kind := "dark", width := 300.0, font_size := 24) -> UIButton:
    var b := UIButton.new()
    match kind:
        "orange":
            b._normal = UIKit.tex("action_orange")
            b._lit = b._normal
        "pill":
            b._normal = UIKit.tex("pill_off")
            b._lit = UIKit.tex("pill_on")
        _:
            b._normal = UIKit.tex("btn_dark")
            b._lit = UIKit.tex("btn_orange")
    var aspect: float = float(b._normal.get_height()) / float(b._normal.get_width())
    b.texture_normal = b._normal
    b.ignore_texture_size = true
    b.stretch_mode = TextureButton.STRETCH_SCALE
    b.custom_minimum_size = Vector2(width, width * aspect)
    b.size = b.custom_minimum_size
    b.label = Label.new()
    b.label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    if kind == "pill":
        b.label.offset_left = width * 0.27
        b.label.offset_right = -width * 0.05
    else:
        b.label.offset_left = width * 0.08
        b.label.offset_right = -width * 0.08
    b.label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    b.label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    b.label.autowrap_mode = TextServer.AUTOWRAP_OFF
    b.label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    b.label.add_theme_font_size_override("font_size", font_size)
    b.label.add_theme_color_override("font_color", Color.WHITE)
    b.label.add_theme_color_override("font_outline_color", Color.BLACK)
    b.label.add_theme_constant_override("outline_size", 5)
    b.add_child(b.label)
    b.text = text_value
    b.button_down.connect(func(): b.modulate = Color(0.78, 0.78, 0.78))
    b.button_up.connect(func(): b.modulate = Color.WHITE)
    return b


## Puts a small picture (a tab icon) on the left and moves the text to its right.
func set_icon(art: String) -> void:
    var box := size.y * 0.58
    var t := TextureRect.new()
    t.texture = UIKit.tex(art)
    t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    t.position = Vector2(size.x * 0.12, (size.y - box) * 0.5)
    t.size = Vector2(box, box)
    t.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(t)
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    label.offset_left = size.x * 0.12 + box + 10.0


func set_selected(on: bool) -> void:
    texture_normal = _lit if on else _normal
