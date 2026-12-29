class_name SaveManager
extends RefCounted

const DEFAULT_PATH := "user://save.json"


static func default_profile() -> Dictionary:
	return {
		"version": 1,
		"cash": 180,
		"day": 1,
		"pieces_restored": 0,
		"best_sale": 0,
		"loot_discovered": [],
		"kept_relics": [],
		"tools": {
			"prybar": 1,
			"sander": 1,
			"sprayer": 1,
		},
	}


static func save_profile(data: Dictionary, path: String = DEFAULT_PATH) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return true


static func load_profile(path: String = DEFAULT_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return default_profile()
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return default_profile()
	var text := file.get_as_text()
	file.close()

	var json := JSON.new()
	if json.parse(text) != OK:
		return default_profile()
	var parsed: Variant = json.data
	if typeof(parsed) != TYPE_DICTIONARY:
		return default_profile()
	return _sanitize_profile(parsed)


static func _sanitize_profile(raw: Dictionary) -> Dictionary:
	var base := default_profile()
	var cash_val: Variant = raw.get("cash", base["cash"])
	var day_val: Variant = raw.get("day", base["day"])
	if typeof(cash_val) != TYPE_INT and typeof(cash_val) != TYPE_FLOAT:
		return base
	if typeof(day_val) != TYPE_INT and typeof(day_val) != TYPE_FLOAT:
		return base

	base["cash"] = maxi(0, int(cash_val))
	base["day"] = maxi(1, int(day_val))
	base["pieces_restored"] = maxi(0, int(raw.get("pieces_restored", 0)))
	base["best_sale"] = maxi(0, int(raw.get("best_sale", 0)))
	if typeof(raw.get("loot_discovered")) == TYPE_ARRAY:
		base["loot_discovered"] = raw["loot_discovered"].duplicate()
	if typeof(raw.get("kept_relics")) == TYPE_ARRAY:
		base["kept_relics"] = raw["kept_relics"].duplicate(true)
	if typeof(raw.get("tools")) == TYPE_DICTIONARY:
		var tools: Dictionary = raw["tools"]
		for k in ["prybar", "sander", "sprayer"]:
			base["tools"][k] = clampi(int(tools.get(k, 1)), 1, 3)
	return base
