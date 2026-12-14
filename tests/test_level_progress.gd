extends RefCounted
## Release 0.7.0: level progress keyed by level id (design 16.22)

const PATH := "user://potion_test_level_progress.json"
const IDS := ["1", "2", "3"]

var _check: Callable


func run(check: Callable, _node: Node) -> void:
	_check = check
	_empty()
	_sanitize()
	_files()
	_record()
	_first_open()
	_repeated_write()
	_check.call(WhiteKit.VERSION == "0.7.0", "kit version is 0.7.0")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


func _write(text: String) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _empty() -> void:
	var e := WhiteLevelProgress.empty()
	_check.call(e == {"format": 1, "kind": "levels", "levels": {}}, "level progress: empty structure")
	_check.call(WhiteLevelProgress.DEFAULT_PATH == "user://level_progress.json"
			and WhiteLevelProgress.DEFAULT_PATH != WhiteProgress.DEFAULT_PATH, "level progress: own file, not the WhiteProgress file")
	for bad: Variant in [null, [1], "x", 5, {"levels": 5}, {"levels": [1]}]:
		_check.call(WhiteLevelProgress.sanitize(bad) == e, "level progress: %s gives empty" % JSON.stringify(bad))
	_check.call(WhiteLevelProgress.read("user://potion_test_level_missing.json") == e, "level progress: missing file gives empty")


func _sanitize() -> void:
	var s := WhiteLevelProgress.sanitize({"format": 1.0, "kind": "levels", "x": {"a": 1}, "levels": {
		"1": {"solved": true, "count": 12.0, "time_ms": 41250.0, "stars": 3.0},
		"old-9": {"solved": true, "count": 4.0, "time_ms": 900.0},
		"2": {"solved": false},
		"3": {"solved": "yes", "count": 5.0},
		"4": [1],
		"5": {"solved": true, "count": -2.0, "time_ms": -7.0},
		"6": {"solved": true, "count": 2.5, "time_ms": "x"},
		"": {"solved": true, "count": 1.0, "time_ms": 1.0}}})
	_check.call(s.levels["1"] == {"solved": true, "count": 12, "time_ms": 41250, "stars": 3.0},
			"level progress: good entry kept, unknown entry key kept")
	_check.call(s.levels.has("old-9"), "level progress: unknown level id kept")
	_check.call(s.levels["2"] == {"solved": false, "count": 0, "time_ms": 0}, "level progress: unsolved entry kept")
	_check.call(not s.levels.has("3") and not s.levels.has("4") and not s.levels.has(""),
			"level progress: entry w/o bool solved, non-dictionary entry and empty id dropped")
	_check.call(s.levels["5"] == {"solved": true, "count": 0, "time_ms": 0}, "level progress: negative numbers become 0")
	_check.call(s.levels["6"] == {"solved": true, "count": 0, "time_ms": 0}, "level progress: broken numbers become 0")
	_check.call(s.x == {"a": 1}, "level progress: unknown top key kept")
	_check.call(WhiteLevelProgress.sanitize({"format": 3.0}).format == 3, "level progress: newer format number kept")


func _files() -> void:
	var e := WhiteLevelProgress.empty()
	for text in ["not json", "[1]", "", "{\"levels\": {\"1\": 7}}", "{\"levels\""]:
		_write(text)
		_check.call(WhiteLevelProgress.read(PATH) == e, "level progress: damaged file %s gives empty" % JSON.stringify(text))
	_write("{\"levels\": {\"1\": {\"solved\": true, \"count\": 3, \"time_ms\": 10}, \"gone\": {\"solved\": true}}}")
	var back := WhiteLevelProgress.read(PATH)
	_check.call(back.levels["1"].count == 3 and back.levels.has("gone"), "level progress: file with unknown id read")
	_check.call(not WhiteLevelProgress.write("user://no_such_dir_potion/x.json", e), "level progress: write to a missing folder fails")


func _record() -> void:
	var d := WhiteLevelProgress.empty()
	var a := WhiteLevelProgress.record(d, "1", 10, 5000)
	_check.call(d.levels.is_empty(), "record: input unchanged")
	_check.call(a.levels["1"] == {"solved": true, "count": 10, "time_ms": 5000}, "record: first result stored")
	_check.call(WhiteLevelProgress.record(a, "1", 12, 100).levels["1"].count == 10, "record: higher count does not replace")
	_check.call(WhiteLevelProgress.record(a, "1", 8, 9000).levels["1"] == {"solved": true, "count": 8, "time_ms": 9000},
			"record: lower count replaces, also with a longer time")
	_check.call(WhiteLevelProgress.record(a, "1", 10, 4000).levels["1"].time_ms == 4000, "record: same count, lower time replaces")
	_check.call(WhiteLevelProgress.record(a, "1", 10, 6000).levels["1"].time_ms == 5000, "record: same count, higher time does not replace")
	var unsolved := {"format": 1, "kind": "levels", "levels": {"2": {"solved": false, "count": 1, "time_ms": 1, "note": "n"}}}
	var u := WhiteLevelProgress.record(unsolved, "2", 30, 30000)
	_check.call(u.levels["2"] == {"solved": true, "count": 30, "time_ms": 30000, "note": "n"},
			"record: unsolved entry replaced, unknown entry key kept")
	var damaged := WhiteLevelProgress.sanitize({"levels": {"3": {"solved": true, "count": "x"}}})
	_check.call(WhiteLevelProgress.record(damaged, "3", 50, 1).levels["3"].count == 50, "record: unknown count (0) is replaced")
	_check.call(WhiteLevelProgress.record({}, "1", -1, -5).levels["1"] == {"solved": true, "count": 0, "time_ms": 0},
			"record: no levels key and negative input give a defined entry")
	_check.call(WhiteLevelProgress.record(a, "1", 0, 100).levels["1"] == {"solved": true, "count": 10, "time_ms": 5000},
			"record: known count not replaced by an unknown count (0)")
	var timed := WhiteLevelProgress.record(d, "3", 0, 4000)
	_check.call(WhiteLevelProgress.record(timed, "3", 0, 9000).levels["3"].time_ms == 4000,
			"record: time only (both counts 0), higher time does not replace")
	_check.call(WhiteLevelProgress.record(timed, "3", 0, 3000).levels["3"].time_ms == 3000,
			"record: time only (both counts 0), lower time replaces")
	var no_time := {"levels": {"4": {"solved": true, "count": 0, "time_ms": 0}}}
	_check.call(WhiteLevelProgress.record(no_time, "4", 0, 7000).levels["4"].time_ms == 7000,
			"record: time only, unknown time (0) is replaced")


func _first_open() -> void:
	var ids := PackedStringArray(IDS)
	var d := WhiteLevelProgress.empty()
	_check.call(WhiteLevelProgress.first_open(d, ids) == "1", "first_open: none solved gives the first")
	d = WhiteLevelProgress.record(d, "1", 5, 100)
	d = WhiteLevelProgress.record(d, "3", 5, 100)
	_check.call(WhiteLevelProgress.first_open(d, ids) == "2", "first_open: some solved gives the first unsolved")
	d = WhiteLevelProgress.record(d, "2", 5, 100)
	_check.call(WhiteLevelProgress.first_open(d, ids) == "3", "first_open: all solved gives the last")
	_check.call(WhiteLevelProgress.first_open(d, PackedStringArray()) == "", "first_open: no ids gives empty")
	_check.call(WhiteLevelProgress.first_open({}, ids) == "1", "first_open: data w/o levels gives the first")


func _repeated_write() -> void:
	var d := WhiteLevelProgress.record(WhiteLevelProgress.empty(), "1", 7, 700)
	d.x = {"keep": "a"}
	_check.call(WhiteLevelProgress.write(PATH, d), "level progress: first write")
	var first := FileAccess.get_file_as_string(PATH)
	var back := WhiteLevelProgress.read(PATH)
	_check.call(back.levels == d.levels and back.has("x"), "level progress: write then read round-trips")
	_check.call(WhiteLevelProgress.write(PATH, back), "level progress: second write")
	_check.call(FileAccess.get_file_as_string(PATH) == first, "level progress: repeated write gives the same file")
	var solved2 := WhiteLevelProgress.record(back, "2", 3, 300)
	WhiteLevelProgress.write(PATH, solved2)
	_check.call(WhiteLevelProgress.first_open(WhiteLevelProgress.read(PATH), PackedStringArray(IDS)) == "3",
			"level progress: restart after solving level 2 opens level 3")
