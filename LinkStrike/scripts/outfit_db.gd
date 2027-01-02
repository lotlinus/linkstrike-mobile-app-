class_name OutfitDB
extends RefCounted
## Customize options, read from res://packs/<folder>/pack.json. Each entry is [name, value, id].
## To add items, add them to a pack (or add a pack folder). Never change an id once released.

static var SKINS: Array = _load("skin")
static var HAIR_COLORS: Array = _load("hair_color")
static var HAIR_STYLES: Array = _load("hair_style")
static var FACIAL_HAIR: Array = _load("facial_hair")
static var EYES: Array = _load("eyes")
static var SHIRTS: Array = _load("shirt")
static var PANTS: Array = _load("pants")


static func _load(category: String) -> Array:
	var folders := Array(DirAccess.get_directories_at("res://packs"))
	folders.sort()
	var first := category + "_classic"      # classic always comes first, so positions stay put
	folders.erase(first)
	folders.push_front(first)
	var out := []
	for folder in folders:
		var path := "res://packs/%s/pack.json" % folder
		if not FileAccess.file_exists(path):
			continue
		var pack: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if pack is Dictionary and pack.get("category") == category:
			for item in pack["items"]:
				var value: Variant = Color(str(item["color"])) if item.has("color") else str(item["style"])
				out.append([str(item["name"]), value, str(item["id"])])
	for pack in Packs.installed():		  # downloaded packs come after the built-in items
		if pack["category"] == category:
			for item in pack["items"]:
				if not out.any(func(o): return o[2] == item["id"]):     # not already built in
					out.append([item["name"], Color(item["color"]), item["id"]])
	return out


static func reload() -> void:
	SKINS = _load("skin")
	HAIR_COLORS = _load("hair_color")
	SHIRTS = _load("shirt")
	PANTS = _load("pants")


## Outfit arrays are [skin, hair colour, hair style, eyes, facial hair, shirt, pants].
static func _lists() -> Array:
	return [SKINS, HAIR_COLORS, HAIR_STYLES, EYES, FACIAL_HAIR, SHIRTS, PANTS]


static func ids(outfit: Array) -> Array:
	var lists := _lists()
	return range(7).map(func(i): return id_at(lists[i], int(outfit[i])))


## Positions on THIS phone for a list of ids; missing items fall back to the first (Classic) one.
static func resolve(item_ids: Variant, fallback: Array) -> Array:
	if not (item_ids is Array and item_ids.size() == 7):
		return fallback
	var lists := _lists()
	return range(7).map(func(i): return index_of(lists[i], str(item_ids[i]), 0))


static func id_at(list: Array, index: int) -> String:
	return str(list[clampi(index, 0, list.size() - 1)][2])


## Position of a saved id, or the fallback if that item isn't installed.
static func index_of(list: Array, id: String, fallback: int) -> int:
	for i in list.size():
		if list[i][2] == id:
			return i
	return clampi(fallback, 0, list.size() - 1)
