class_name WhiteSettings
extends RefCounted
## Theme, numbers and motion choice in user://settings.json (design 16.5); never in the progress file.

const PATH := "user://settings.json"


static func defaults(themes: PackedStringArray) -> Dictionary:
	return {"theme": themes[0] if not themes.is_empty() else "", "numbers": false, "motion": true}


## Known keys checked per key (wrong type or unknown theme: default); unknown keys kept.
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
	for key in ["numbers", "motion"]:
		var v: Variant = data.get(key)
		if v is bool:
			out[key] = v
	return out


## Defaults when the file is missing or damaged; a parse error stays silent.
static func read(themes: PackedStringArray, path: String = PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return sanitize(null, themes)
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return sanitize(null, themes)
	return sanitize(json.data, themes)


static func write(data: Dictionary, themes: PackedStringArray, path: String = PATH) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(sanitize(data, themes)))
	f.close()
	return true
