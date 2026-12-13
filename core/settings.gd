class_name WhiteSettings
extends RefCounted
## Theme, numbers, motion, language and help-seen in user://settings.json (design 16.5, 16.19); never in the progress
## file.

const PATH := "user://settings.json"
const CFG_PATH := "user://settings.cfg"


static func defaults(themes: PackedStringArray) -> Dictionary:
	return {"theme": themes[0] if not themes.is_empty() else "", "numbers": false, "motion": true, "lang": "nl",
			"help_seen": false}


## Known keys checked per key (wrong type, unknown theme or language: default); unknown keys kept.
static func sanitize(data: Variant, themes: PackedStringArray) -> Dictionary:
	var out := defaults(themes)
	if typeof(data) != TYPE_DICTIONARY:
		return out
	for k in data:
		if not out.has(k):
			out[k] = data[k]
	var t: Variant = data.get("theme")
	if t is String and themes.has(t):
		out.theme = t
	for key in ["numbers", "motion", "help_seen"]:
		var v: Variant = data.get(key)
		if v is bool:
			out[key] = v
	var l: Variant = data.get("lang")
	if l is String and WhiteText.has_lang(l):
		out.lang = l
	return out


## Defaults when the file is missing or damaged; a parse error stays silent.
static func read(themes: PackedStringArray, path: String = PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return sanitize(null, themes)
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return sanitize(null, themes)
	return sanitize(json.data, themes)


## Keys of the file as stored, before sanitize; [] when missing or damaged.
static func read_raw_keys(path: String = PATH) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return []
	return json.data.keys()


## Language ([ui] lang) and help-seen ([help] seen) from an old settings.cfg, only for keys absent in raw_keys (the
## JSON file on disk). The cfg file is never written or deleted. A copy of data; the game writes when it differs.
static func migrate_cfg(data: Dictionary, raw_keys: Array, cfg_path := CFG_PATH) -> Dictionary:
	var out := data.duplicate(true)
	if not FileAccess.file_exists(cfg_path):
		return out
	var cfg := ConfigFile.new()
	if cfg.load(cfg_path) != OK:
		return out
	# has_section_key first: get_value w/o default logs an engine error per absent key
	if not raw_keys.has("lang") and cfg.has_section_key("ui", "lang"):
		var l: Variant = cfg.get_value("ui", "lang")
		if l is String and WhiteText.has_lang(l):
			out.lang = l
	if not raw_keys.has("help_seen") and cfg.has_section_key("help", "seen"):
		var seen: Variant = cfg.get_value("help", "seen")
		if seen is bool:
			out.help_seen = seen
	return out


static func write(data: Dictionary, themes: PackedStringArray, path: String = PATH) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(sanitize(data, themes)))
	f.close()
	return true
