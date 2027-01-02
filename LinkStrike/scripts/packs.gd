class_name Packs
extends RefCounted
## Downloaded colour packs. A .pack is a zip holding pack.json. Only checked data is kept
## (as user://packs/<id>.json); nothing else in the file is ever stored or run.

const DIR := "user://packs"
const CATEGORIES := ["skin", "hair_color", "shirt", "pants"]
const MAX_BYTES := 200000


static func installed() -> Array:
	var out := []
	var files := Array(DirAccess.get_files_at(DIR))
	files.sort()
	for f in files:
		var pack := check(JSON.parse_string(FileAccess.get_file_as_string(DIR + "/" + f)))
		if not pack.is_empty():
			out.append(pack)
	return out


## The pack with only valid fields, or {} if anything is wrong.
static func check(p: Variant) -> Dictionary:
	if not (p is Dictionary and p.get("items") is Array and str(p.get("category")) in CATEGORIES):
		return {}
	var rx := RegEx.create_from_string("^%s\\.[a-z0-9_]+$" % p["category"])
	var id := str(p.get("id"))
	if rx.search(id) == null or id.ends_with(".classic") or int(p.get("format", 0)) != 1:
		return {}
	var items := []
	for it in p["items"].slice(0, 9):
		if not (it is Dictionary and str(it.get("id")).begins_with(id + ".") and Color.html_is_valid(str(it.get("color")))):
			return {}
		items.append({"id": str(it["id"]), "name": str(it.get("name", "?")).left(20), "color": str(it["color"])})
	if items.is_empty():
		return {}
	return {"id": id, "name": str(p.get("name", "Pack")).left(12), "category": p["category"], "format": 1, "items": items}


## Installs a .pack file. Returns a message for the player.
static func install(path: String) -> String:
	return install_bytes(FileAccess.get_file_as_bytes(path))


static func install_bytes(bytes: PackedByteArray) -> String:
	if bytes.is_empty() or bytes.size() > MAX_BYTES:
		return "Couldn't read that pack"
	DirAccess.make_dir_recursive_absolute(DIR)
	var temp := "user://import.zip"
	var out := FileAccess.open(temp, FileAccess.WRITE)
	out.store_buffer(bytes)
	out.close()
	var zip := ZIPReader.new()
	var pack := {}
	if zip.open(temp) == OK:
		if zip.file_exists("pack.json"):
			pack = check(JSON.parse_string(zip.read_file("pack.json").get_string_from_utf8()))
		zip.close()
	DirAccess.remove_absolute(temp)
	if pack.is_empty():
		return "That isn't a valid colour pack"
	var file := FileAccess.open("%s/%s.json" % [DIR, pack["id"]], FileAccess.WRITE)
	file.store_string(JSON.stringify(pack))
	file.close()
	OutfitDB.reload()
	return "%s added" % pack["name"]
