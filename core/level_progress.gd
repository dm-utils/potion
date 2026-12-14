class_name WhiteLevelProgress
extends RefCounted
## Progress of a level game, keyed by level id (design 16.22): {"format": 1, "kind": "levels", "levels": {"<id>":
## {"solved": true, "count": 12, "time_ms": 41250}}}. Read so that a damaged file never stops the game; entry rules as
## in WhiteProgress (whole JSON numbers, negatives become 0, unknown keys kept at the top and per entry).

const DEFAULT_PATH := "user://level_progress.json"
const FORMAT := 1
const KIND := "levels"

const _TOP_KEYS := ["format", "kind", "levels"]
const _ENTRY_KEYS := ["solved", "count", "time_ms"]


static func empty() -> Dictionary:
	return {"format": FORMAT, "kind": KIND, "levels": {}}


## Keeps every level id, also ids the game no longer has; drops entries that are no dictionary or lack a bool "solved"
static func sanitize(data: Variant) -> Dictionary:
	var out := empty()
	if not data is Dictionary:
		return out
	var d: Dictionary = data
	var fmt := WhiteProgress._whole(d.get("format"))
	if fmt > FORMAT:
		out.format = fmt
	for key in d:
		if not _TOP_KEYS.has(key):
			out[key] = WhiteProgress._copy(d[key])
	var levels: Variant = d.get("levels")
	if not levels is Dictionary:
		return out
	for id in levels:
		var e: Variant = levels[id]
		if id is String and id != "" and e is Dictionary and (e as Dictionary).get("solved") is bool:
			out.levels[id] = _sanitize_entry(e)
	return out


## Empty structure when the file is missing or not JSON, without an engine error
static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return empty()
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return empty()
	return sanitize(json.data)


## False when the file cannot be opened
static func write(path: String, data: Dictionary) -> bool:
	return WhiteProgress.write(path, data)


## Copy of data with level id solved; an earlier result is kept when better or equal (lower count, then lower time;
## a count or time below 1 is unknown and loses to a known one)
static func record(data: Dictionary, id: String, count: int, time_ms: int) -> Dictionary:
	var out := data.duplicate(true)
	if not out.get("levels") is Dictionary:
		out.levels = {}
	var fresh := {"solved": true, "count": maxi(0, count), "time_ms": maxi(0, time_ms)}
	var old: Variant = out.levels.get(id)
	if old is Dictionary and _better_or_equal(old, fresh):
		return out
	var entry: Dictionary = (old as Dictionary).duplicate(true) if old is Dictionary else {}
	entry.merge(fresh, true)
	out.levels[id] = entry
	return out


## First id of level_ids that is not solved, else the last id; "" for no ids
static func first_open(data: Dictionary, level_ids: PackedStringArray) -> String:
	if level_ids.is_empty():
		return ""
	var levels: Variant = data.get("levels")
	for id in level_ids:
		if not (levels is Dictionary and _solved((levels as Dictionary).get(id))):
			return id
	return level_ids[level_ids.size() - 1]


static func _sanitize_entry(src: Dictionary) -> Dictionary:
	var out := {
		"solved": src.solved,
		"count": WhiteProgress._whole(src.get("count")),
		"time_ms": maxi(0, int(src.time_ms)) if src.get("time_ms") is float else 0,
	}
	for key in src:
		if not _ENTRY_KEYS.has(key):
			out[key] = WhiteProgress._copy(src[key])
	return out


static func _solved(e: Variant) -> bool:
	return e is Dictionary and (e as Dictionary).get("solved") == true


static func _better_or_equal(old: Dictionary, fresh: Dictionary) -> bool:
	if not _solved(old):
		return false
	var by_count := _compare(_int(old.get("count")), fresh.count)
	if by_count != 0:
		return by_count < 0
	return _compare(_int(old.get("time_ms")), fresh.time_ms) <= 0


# below 1 is unknown (time-only game or damaged entry): known beats unknown, two unknowns are equal
static func _compare(a: int, b: int) -> int:
	if a < 1 or b < 1:
		return int(a < 1) - int(b < 1)
	return signi(a - b)


static func _int(v: Variant) -> int:
	return int(v) if v is int or v is float else 0
