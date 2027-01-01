class_name PackShop
extends Control
## The "+" window: free packs from the GitHub list, or a .pack file already on the phone.

signal installed(message: String)

static var base_url := "https://raw.githubusercontent.com/lotlinus/linkstrike-packs/main/"

var category := "skin"
var _box: VBoxContainer
var _status: Label
var _busy := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.1, 0.8)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	_box = VBoxContainer.new()
	_box.custom_minimum_size = Vector2(520, 0)
	_box.add_theme_constant_override("separation", 12)
	panel.add_child(_box)
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.text = "Looking for packs..."
	_box.add_child(_status)
	_button("From phone", _from_phone)
	_button("Close", queue_free)
	_fetch(base_url + "packs.json", _show_list)


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 64
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(action)
	_box.add_child(b)
	return b


func _fetch(url: String, done: Callable) -> void:
	var http := HTTPRequest.new()
	http.timeout = 15.0
	http.body_size_limit = Packs.MAX_BYTES
	add_child(http)
	http.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, body: PackedByteArray):
		http.queue_free()
		_busy = false
		if result == HTTPRequest.RESULT_SUCCESS and code == 200:
			done.call(body)
		else:
			_status.text = "Couldn't download. Check your internet.")
	_busy = true
	if http.request(url) != OK:
		_busy = false
		_status.text = "Couldn't download. Check your internet."


func _show_list(body: PackedByteArray) -> void:
	var list: Variant = JSON.parse_string(body.get_string_from_utf8())
	var found := 0
	var safe := RegEx.create_from_string("^[a-z0-9_]+\\.pack$")
	if list is Dictionary and list.get("packs") is Array:
		for p in list["packs"]:
			if p is Dictionary and p.get("category") == category and safe.search(str(p.get("file"))) != null:
				found += 1
				var file := str(p["file"])
				var b := _button("%s  (%d KB)" % [str(p.get("name", file)).left(20), ceili(float(p.get("size", 0)) / 1024.0)], _download.bind(file))
				_box.move_child(b, found)
	_status.text = "Free packs" if found > 0 else "No packs for this yet"


func _download(file: String) -> void:
	if _busy:
		return
	_status.text = "Downloading..."
	_fetch(base_url + file, func(body: PackedByteArray): _finish(Packs.install_bytes(body)))


func _finish(message: String) -> void:
	installed.emit(message)
	queue_free()


func _from_phone() -> void:
	var d := FileDialog.new()
	d.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	d.access = FileDialog.ACCESS_FILESYSTEM
	d.use_native_dialog = true
	d.title = "Choose a .pack file"
	d.file_selected.connect(func(path: String): _finish(Packs.install(path)))
	add_child(d)
	d.popup_centered(Vector2i(900, 600))
