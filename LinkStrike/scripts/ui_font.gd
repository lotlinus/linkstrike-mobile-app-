class_name UIFont
extends RefCounted
## Loads the game font if you have put one in res://fonts/ (name it ui.ttf or ui.otf).
## Without a file the engine's default font is used, so the game still runs.

const CANDIDATES := ["res://fonts/ui.ttf", "res://fonts/ui.otf"]
static var _done := false


static func apply() -> void:
    if _done:
        return
    _done = true
    for path in CANDIDATES:
        if ResourceLoader.exists(path):
            var f := load(path) as Font
            if f != null:
                ThemeDB.fallback_font = f
                ThemeDB.get_default_theme().default_font = f
                return
