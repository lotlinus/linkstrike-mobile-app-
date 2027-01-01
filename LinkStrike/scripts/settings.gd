extends Control
## Settings. Sliders for volume, music, fire sensitivity, vibration, screen shake and quality;
## switches for aim assist and the left-handed layout. Left column: feel and sound; right column: controls.

var _vals := {}      # slider -> value Label


func _ready() -> void:
    SaveData.ensure_loaded()
    add_child(AudioManager.new())      # so the sound slider can play a test sound
    Music.play_track("menu", self)
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    UIKit.add_background(self, 0.35)
    var st := UIKit.stage(self)
    UIKit.back_button(st, func(): get_tree().change_scene_to_file("res://menu.tscn"))
    UIKit.header(st, "SETTINGS")
    UIKit.panel(st, Rect2(20, 86, 610, 614), "")
    UIKit.panel(st, Rect2(650, 86, 610, 614), "")

    var y := 142.0
    var step := 60.0
    _slider_row(st, 40.0, y, "SOUND EFFECTS", SaveData.sfx_vol, 0, _set_sfx, _pct)
    _slider_row(st, 40.0, y + step, "MUSIC", SaveData.music_vol, 0, _set_music, _pct)
    _slider_row(st, 40.0, y + step * 2.0, "VIBRATION", SaveData.vibe_strength, 0, _set_vibe, _pct_off)
    _slider_row(st, 40.0, y + step * 3.0, "SCREEN SHAKE", SaveData.shake_strength, 0, _set_shake, _pct_off)
    _slider_row(st, 40.0, y + step * 4.0, "PERFORMANCE", float(SaveData.quality) / 2.0, 3, _set_quality, _quality_text)
    _toggle_row(st, 40.0, y + step * 5.0, "BLOOD EFFECTS", SaveData.blood, func(on: bool): SaveData.blood = on)

    _slider_row(st, 670.0, y, "FIRE SENSITIVITY", SaveData.fire_sens, 0, _set_sens, _pct)
    _slider_row(st, 670.0, y + step, "STICK SIZE", inverse_lerp(0.7, 1.3, SaveData.stick_scale), 0, _set_stick, _stick_text)
    _slider_row(st, 670.0, y + step * 2.0, "BUTTON SIZE", inverse_lerp(0.8, 1.3, SaveData.btn_scale), 0, _set_btn, _btn_text)
    _slider_row(st, 670.0, y + step * 3.0, "CONTROL OPACITY", inverse_lerp(0.3, 1.0, SaveData.ctrl_alpha), 0, _set_alpha, _alpha_text)
    _toggle_row(st, 670.0, y + step * 4.0, "AIM ASSIST", SaveData.aim_assist, func(on: bool): SaveData.aim_assist = on)
    _toggle_row(st, 670.0, y + step * 5.0, "LEFT-HANDED LAYOUT", SaveData.left_handed, func(on: bool): SaveData.left_handed = on)
    _toggle_row(st, 40.0, y + step * 6.0, "BATTERY SAVER", SaveData.battery_saver, func(on: bool):
        SaveData.battery_saver = on
        SaveData.apply_quality())
    _toggle_row(st, 670.0, y + step * 7.0, "AUTO-HOVER", SaveData.auto_hover, func(on: bool): SaveData.auto_hover = on)
    _toggle_row(st, 670.0, y + step * 6.0, "SHOW FPS", SaveData.show_fps, func(on: bool): SaveData.show_fps = on)


func _slider_row(st: Control, x: float, y: float, title: String, start: float, notches: int, setter: Callable, fmt: Callable) -> void:
    UIKit.label(st, title, Vector2(x, y), Vector2(220, 56), 22, UIKit.FROST, HORIZONTAL_ALIGNMENT_LEFT)
    var sl := UISlider.make(260.0, start, notches)
    sl.position = Vector2(x + 225.0, y)
    st.add_child(sl)
    var val := UIKit.label(st, "", Vector2(x + 490.0, y), Vector2(80, 56), 20, UIKit.GREY, HORIZONTAL_ALIGNMENT_CENTER, 3)
    _vals[sl] = val
    val.text = str(fmt.call(start))
    sl.value_changed.connect(_on_slider.bind(setter, fmt, val))
    sl.released.connect(_on_release)


func _on_slider(v: float, setter: Callable, fmt: Callable, val: Label) -> void:
    setter.call(v)
    val.text = str(fmt.call(v))


func _toggle_row(st: Control, x: float, y: float, title: String, start: bool, setter: Callable) -> void:
    UIKit.label(st, title, Vector2(x, y), Vector2(300, 56), 22, UIKit.FROST, HORIZONTAL_ALIGNMENT_LEFT)
    var pill := UIButton.make("", "pill", 92.0, 20)
    pill.position = Vector2(x + 478.0, y - 1.0)
    pill.set_selected(start)
    pill.pressed.connect(_on_toggle.bind(pill, setter))
    st.add_child(pill)


func _on_toggle(pill: UIButton, setter: Callable) -> void:
    var on := pill.texture_normal != pill._lit
    pill.set_selected(on)
    setter.call(on)
    SaveData.save()


func _on_release() -> void:
    SaveData.save()
    AudioManager.play("pickup")
    if SaveData.vibe_strength > 0.05:
        Input.vibrate_handheld(60, SaveData.vibe_strength)


func _pct(v: float) -> String:
    return "%d%%" % roundi(v * 100.0)


func _pct_off(v: float) -> String:
    return "OFF" if v < 0.03 else "%d%%" % roundi(v * 100.0)


func _quality_text(v: float) -> String:
    return SaveData.QUALITY_NAMES[roundi(v * 2.0)]


func _set_sfx(v: float) -> void:
    SaveData.sfx_vol = v


func _set_music(v: float) -> void:
    SaveData.music_vol = v
    Music.refresh_volume()


func _set_sens(v: float) -> void:
    SaveData.fire_sens = v


func _set_vibe(v: float) -> void:
    SaveData.vibe_strength = v


func _set_shake(v: float) -> void:
    SaveData.shake_strength = v


func _set_quality(v: float) -> void:
    SaveData.quality = roundi(v * 2.0)
    SaveData.apply_quality()


func _set_stick(v: float) -> void:
    SaveData.stick_scale = lerpf(0.7, 1.3, v)


func _set_btn(v: float) -> void:
    SaveData.btn_scale = lerpf(0.8, 1.3, v)


func _set_alpha(v: float) -> void:
    SaveData.ctrl_alpha = lerpf(0.3, 1.0, v)


func _stick_text(v: float) -> String:
    return _pct(lerpf(0.7, 1.3, v))


func _btn_text(v: float) -> String:
    return _pct(lerpf(0.8, 1.3, v))


func _alpha_text(v: float) -> String:
    return _pct(lerpf(0.3, 1.0, v))
