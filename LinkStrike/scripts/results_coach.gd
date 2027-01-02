class_name ResultsCoach
extends CanvasLayer
## After a loss or a weak match: blurs the results table and suggests one drill.
## SKIP removes it and shows the table again.

const BLUR := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
void fragment() {
    vec2 p = SCREEN_PIXEL_SIZE * 7.0 * amount;
    float lod = 2.5 * amount;
    vec3 c = textureLod(screen_tex, SCREEN_UV, lod).rgb;
    c += textureLod(screen_tex, SCREEN_UV + vec2(p.x, p.y), lod).rgb;
    c += textureLod(screen_tex, SCREEN_UV + vec2(-p.x, p.y), lod).rgb;
    c += textureLod(screen_tex, SCREEN_UV + vec2(p.x, -p.y), lod).rgb;
    c += textureLod(screen_tex, SCREEN_UV + vec2(-p.x, -p.y), lod).rgb;
    COLOR = vec4(mix(c / 5.0, vec3(0.02, 0.05, 0.13), 0.65 * amount), 1.0);
}
"""


func setup(tip: Dictionary) -> void:
    layer = 20
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(root)
    var shader := Shader.new()
    shader.code = BLUR
    var mat := ShaderMaterial.new()
    mat.shader = shader
    mat.set_shader_parameter("amount", 0.0)
    var veil := ColorRect.new()
    veil.material = mat
    veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.add_child(veil)               # also blocks the buttons underneath
    var st := UIKit.stage(root)
    var drill := str(tip["id"])
    var items: Array = [
        _text(st, "NEXT MATCH, WIN IT", 190.0, 22, Color(0.55, 0.75, 1.0)),
        _text(st, str(tip["head"]), 228.0, 66, Color.WHITE),
        _text(st, str(tip["why"]), 322.0, 24, Color(1, 1, 1, 0.82)),
    ]
    var train := UIButton.make("TRAIN %s" % str(Drill.MODES[drill]["title"]), "orange", 340.0, 30)
    train.position = Vector2(470, 410)
    train.pressed.connect(func(): Drill.start(get_tree(), drill))
    st.add_child(train)
    var skip := UIButton.make("SKIP", "dark", 220.0, 24)
    skip.position = Vector2(530, 510)
    skip.pressed.connect(queue_free)
    st.add_child(skip)
    items.append(train)
    items.append(skip)
    var blur := create_tween()
    blur.tween_property(mat, "shader_parameter/amount", 1.0, 0.45).set_trans(Tween.TRANS_SINE)
    var delay := 0.15
    for node in items:
        var item := node as Control
        var home: Vector2 = item.position
        item.position = home + Vector2(0, 28)
        item.modulate.a = 0.0
        var tw := create_tween().set_parallel()
        tw.tween_property(item, "position", home, 0.4).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
        tw.tween_property(item, "modulate:a", 1.0, 0.35).set_delay(delay)
        delay += 0.12


func _text(parent: Control, text: String, y: float, size: int, color: Color) -> Label:
    return UIKit.label(parent, text, Vector2(90, y), Vector2(1100, size + 20), size, color, HORIZONTAL_ALIGNMENT_CENTER, 6)
