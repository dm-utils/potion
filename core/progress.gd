class_name WhiteProgress
extends RefCounted
## The progress file, read so that a damaged file never stops the game and whatever is usable is kept.
## Format 2 (ADR 0009): {"format": 2, "lang": "nl", "days": {"2026-11-17": [{"record": "DRzUR", "time_ms": 41250,
## "solved": true, "solved_at": 1794929100}, ...]}}. Format 1 (no "format", no "solved_at") is read the same way.
## Unknown keys at the top level and per entry are kept.

const DEFAULT_PATH := "user://progress.json"
const FORMAT := 2

const _TOP_KEYS := ["format", "lang", "days"]
const _ENTRY_KEYS := ["record", "time_ms", "solved", "solved_at"]


static func empty(default_lang: String) -> Dictionary:
	return {"format": FORMAT, "lang": default_lang, "days": {}}


## Keeps what is usable per day and per level, repairs known keys, copies unknown keys. "solved" is always false:
## replay derives it.
static func sanitize(data: Variant, languages: PackedStringArray, default_lang: String) -> Dictionary:
	var out := empty(default_lang)
	if not data is Dictionary:
		return out
	var d: Dictionary = data
	var fmt := _whole(d.get("format"))
	if fmt > FORMAT:
		out.format = fmt
	var lang: Variant = d.get("lang")
	if lang is String and languages.has(lang):
		out.lang = lang
	for key in d:
		if not _TOP_KEYS.has(key):
			out[key] = _copy(d[key])
	var days: Variant = d.get("days")
	if not days is Dictionary:
		return out
	for key in days:
		if key is String and days[key] is Array:
			var list := []
			for e in days[key]:
				list.append(_sanitize_entry(e))
			out.days[key] = list
	return out


## Empty structure when the file is missing or not JSON.
static func read(path: String, languages: PackedStringArray, default_lang: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return empty(default_lang)
	var json := JSON.new()
	# parse() returns an error code, unlike parse_string() it logs nothing
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return empty(default_lang)
	return sanitize(json.data, languages, default_lang)


## False when the file cannot be opened.
static func write(path: String, data: Dictionary) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data))
	return true


## solved_at (unix seconds) only when above 0
static func entry(record: String, time_ms: int, solved: bool, solved_at: int = 0) -> Dictionary:
	var e := {"record": record, "time_ms": time_ms, "solved": solved}
	if solved_at > 0:
		e.solved_at = solved_at
	return e


## Deep copy of old (when a Dictionary) with every key of fresh written over it; solved_at erased when fresh has none
static func merged(old: Variant, fresh: Dictionary) -> Dictionary:
	var out: Dictionary = (old as Dictionary).duplicate(true) if old is Dictionary else {}
	for key in fresh:
		out[key] = _copy(fresh[key])
	if not fresh.has("solved_at"):
		out.erase("solved_at")
	return out


static func _sanitize_entry(e: Variant) -> Dictionary:
	if not e is Dictionary:
		return entry("", 0, false)
	var src: Dictionary = e
	var rec: String = src["record"] if src.get("record") is String else ""
	var ms: int = maxi(0, int(src["time_ms"])) if src.get("time_ms") is float else 0
	var out := entry(rec, ms, false, _whole(src.get("solved_at")))
	for key in src:
		if not _ENTRY_KEYS.has(key):
			out[key] = _copy(src[key])
	return out


# whole JSON number >= 1 as int, else 0; floats only (file form), like time_ms
static func _whole(v: Variant) -> int:
	if v is float and v == floorf(v) and v >= 1.0:
		return maxi(0, int(v))
	return 0


static func _copy(v: Variant) -> Variant:
	if v is Dictionary:
		return (v as Dictionary).duplicate(true)
	if v is Array:
		return (v as Array).duplicate(true)
	return v
