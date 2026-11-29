extends RefCounted
## Release 0.4.0: progress format 2 with solved_at, unknown keys kept (design 5.8, ADR 0009, Pulse AC-S1 to AC-S5).

const Screen := preload("res://addons/white_kit/tests/fixtures/fixture_screen.gd")
const Counter := preload("res://addons/white_kit/tests/fixtures/counter_rules.gd")
const DAY := "2026-11-17"
const AT := 1794929100
var LANGS := PackedStringArray(["nl", "en"])

var _check: Callable
var _node: Node


func run(check: Callable, node: Node) -> void:
	_check = check
	_node = node
	WhiteText.register({})
	WhiteText.lang = "nl"
	_clean()
	_api()
	_format_1_file()
	_solve_moment()
	_unsolved_and_practice()
	_unknown_keys()
	_replay_count()
	WhiteText.lang = "nl"
	_clean()


func _clean() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Screen.SAVE))


func _write_save(text: String) -> void:
	var f := FileAccess.open(Screen.SAVE, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _file() -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(Screen.SAVE))


func _open(setup: Callable = Callable()) -> Screen:
	var s := Screen.new()
	s._debug["date"] = DAY
	if setup.is_valid():
		setup.call(s)
	_node.add_child(s)
	return s


func _close(s: Screen) -> void:
	_node.remove_child(s)
	s.free()


func _solve(s: Screen) -> void:
	while not s.attempts[s.level].solved():
		s._on_move(1)


func _now() -> int:
	return int(Time.get_unix_time_from_system())


func _no_solved_at(data: Variant) -> bool:
	for day in data.days:
		for e in data.days[day]:
			if e is Dictionary and e.has("solved_at"):
				return false
	return true


# --- WhiteProgress api --------------------------------------------------------------------------------------------

func _api() -> void:
	_check.call(WhiteProgress.FORMAT == 2, "FORMAT is 2")
	_check.call(WhiteProgress.entry("U", 5, false) == {"record": "U", "time_ms": 5, "solved": false}, "entry without solved_at has no solved_at key")
	_check.call(WhiteProgress.entry("UUU", 5, true, AT) == {"record": "UUU", "time_ms": 5, "solved": true, "solved_at": AT}, "entry with solved_at above 0 holds it")
	_check.call(not WhiteProgress.entry("UUU", 5, true, -3).has("solved_at"), "entry with a negative solved_at leaves it out")

	var fresh := WhiteProgress.entry("UD", 9, false)
	_check.call(WhiteProgress.merged(null, fresh) == fresh, "merged with no old entry is the fresh entry")
	_check.call(WhiteProgress.merged("junk", fresh) == fresh, "merged with a non-dictionary old entry is the fresh entry")
	var old := {"record": "U", "time_ms": 1, "solved": true, "solved_at": AT, "rev": 2, "x": {"a": 1}}
	var m := WhiteProgress.merged(old, fresh)
	_check.call(m == {"record": "UD", "time_ms": 9, "solved": false, "rev": 2, "x": {"a": 1}}, "merged keeps unknown keys, takes fresh values, erases solved_at")
	m.x.a = 7
	_check.call(old.x.a == 1 and old.solved_at == AT, "merged is a deep copy; the old entry is untouched")
	var m2 := WhiteProgress.merged(old, WhiteProgress.entry("UUU", 9, true, AT + 5))
	_check.call(m2.solved_at == AT + 5 and m2.rev == 2, "merged takes solved_at from the fresh entry")

	var fmt_cases := [[null, 2, "absent"], [3.0, 3, "3"], [7.0, 7, "7"], [2.0, 2, "2"], [1.0, 2, "1"], ["2", 2, "a string"],
		[1.5, 2, "1.5"], [-1.0, 2, "-1"], [{"a": 1}, 2, "a dictionary"]]
	for c in fmt_cases:
		var data := {"days": {}}
		if c[0] != null:
			data.format = c[0]
		var got: Variant = WhiteProgress.sanitize(data, LANGS, "nl").format
		_check.call(got is int and got == c[1], "format %s gives %d (got %s)" % [c[2], c[1], got])
	_check.call(WhiteProgress.sanitize(null, LANGS, "nl").format == 2, "a damaged file gives format 2")

	var at_cases := [[float(AT), true, "a whole number"], ["x", false, "a string"], [0.0, false, "0"], [-5.0, false, "-5"],
		[1.5, false, "1.5"], [1.0, true, "1"], [null, false, "null"], [[AT], false, "a list"]]
	for c in at_cases:
		var e := {"record": "UUU", "time_ms": 1.0, "solved_at": c[0]}
		var s: Dictionary = WhiteProgress.sanitize({"days": {DAY: [e]}}, LANGS, "nl").days[DAY][0]
		var ok: bool = (s.has("solved_at") and s.solved_at is int and s.solved_at == int(c[0])) if c[1] else not s.has("solved_at")
		_check.call(ok, "solved_at of %s is %s" % [c[2], "kept as int" if c[1] else "left out"])

	var top := {"x": {"a": 1.0}, "list": [1.0, "b"], "days": {DAY: [{"record": "U", "time_ms": 3.0, "rev": 2.0, "x": {"a": 1.0}}]}}
	var t := WhiteProgress.sanitize(top, LANGS, "nl")
	_check.call(t.x == {"a": 1.0} and t.list == [1.0, "b"], "unknown top-level keys are kept")
	_check.call(t.days[DAY][0] == {"record": "U", "time_ms": 3, "solved": false, "rev": 2.0, "x": {"a": 1.0}}, "unknown entry keys are kept")
	t.x.a = 9.0
	t.days[DAY][0].x.a = 9.0
	_check.call(top.x.a == 1.0 and top.days[DAY][0].x.a == 1.0, "sanitize deep-copies unknown values")
	var through_file: Variant = JSON.parse_string(JSON.stringify(t))
	_check.call(WhiteProgress.sanitize(through_file, LANGS, "nl") == t, "sanitize of format 2 is idempotent through the file form")


# --- AC-S1: a file of kit 0.3.0 -----------------------------------------------------------------------------------

func _format_1_file() -> void:
	# exactly what kit 0.3.0 writes: JSON.stringify of ints, no format, no solved_at
	var v1 := "{\"lang\":\"en\",\"days\":{\"2026-11-17\":[{\"record\":\"UDzUU\",\"time_ms\":41250,\"solved\":true}," \
		+ "{\"record\":\"UD\",\"time_ms\":9000,\"solved\":false},{\"record\":\"\",\"time_ms\":0,\"solved\":false}]," \
		+ "\"2026-11-18\":[{\"record\":\"UUU\",\"time_ms\":5000,\"solved\":true}]}}"
	_write_save(v1)
	var r := WhiteProgress.read(Screen.SAVE, LANGS, "nl")
	_check.call(r.lang == "en" and r.days[DAY][0].record == "UDzUU" and r.days[DAY][0].time_ms == 41250, "AC-S1: format 1 file reads with the same record and time")
	_check.call(r.days[DAY][1].record == "UD" and r.days[DAY][1].time_ms == 9000 and r.days["2026-11-18"][0].record == "UUU", "AC-S1: every level and day is read")
	_check.call(_no_solved_at(r), "AC-S1: no entry of a format 1 file gets solved_at on read")

	var s := _open()
	_check.call(s.attempts[0].solved() and s.attempts[0].record == "UDzUU" and s.times[0] == 41250, "AC-S1: solved level loads solved with its record and time")
	_check.call(not s.attempts[1].solved() and s.attempts[1].record == "UD" and s.attempts[1].state == 0 and s.times[1] == 9000, "AC-S1: unsolved level loads with its state and time")
	_check.call(s.level == 1 and s.solved_at == [0, 0, 0], "AC-S1: opens on the first unsolved level; no solve moment is guessed")
	_check.call(s.tabs[0].text.ends_with("· %d" % s.attempts[0].count()) and s.attempts[0].count() == 4, "AC-S1: solved tab shows the replayed count")
	_check.call(FileAccess.get_file_as_string(Screen.SAVE) == v1, "AC-S1: opening does not rewrite the format 1 file")
	s._on_move(1)
	var f: Variant = _file()
	_check.call(f.format == 2.0, "AC-S1: after the next move the file has format 2")
	_check.call(_no_solved_at(f), "AC-S1: the old solved level still has no solved_at after a move")
	_check.call(f.days[DAY][0].record == "UDzUU" and f.days[DAY][0].time_ms == 41250.0 and f.days[DAY][0].solved == true, "AC-S1: the old solve is written back unchanged")
	_check.call(f.days["2026-11-18"][0].record == "UUU" and f.days["2026-11-18"][0].time_ms == 5000.0, "AC-S1: other days are kept")
	_close(s)
	_clean()


# --- AC-S2: the solve moment --------------------------------------------------------------------------------------

func _solve_moment() -> void:
	var s := _open()
	s._on_move(1)
	s._on_move(1)
	_check.call(not _file().days[DAY][0].has("solved_at") and s.solved_at[0] == 0, "AC-S2: no solved_at before the solving move")
	var seen := []
	s.attempt_solved.connect(func(l: int, _c: int) -> void: seen.append(s.solved_at[l]))
	var before := _now()
	s._on_move(1)
	var after := _now()
	var at: int = s.solved_at[0]
	var f: Variant = _file()
	_check.call(f.days[DAY][0].has("solved_at") and int(f.days[DAY][0].solved_at) == at, "AC-S2: the solving move writes solved_at")
	_check.call(at >= before - 2 and at <= after + 2, "AC-S2: solved_at is within 2 s of the system time (%d, %d..%d)" % [at, before, after])
	_check.call(seen == [at], "AC-S2: solved_at is set before attempt_solved")
	s._pick_level(1)
	s._on_move(1)
	_check.call(int(_file().days[DAY][0].solved_at) == at, "AC-S2: switching level and playing another level leave it unchanged")
	_solve(s)
	var f2: Variant = _file()
	_check.call(int(f2.days[DAY][0].solved_at) == at and f2.days[DAY][1].has("solved_at"), "AC-S2: solving another level leaves it unchanged and gives that level its own")
	var at1 := int(f2.days[DAY][1].solved_at)
	s._pick_level(0)
	s._on_move(1)
	s._toggle_lang()
	_check.call(int(_file().days[DAY][0].solved_at) == at, "AC-S2: viewing the solved level again and changing the language leave it unchanged")
	_close(s)

	var r := _open()
	_check.call(r.solved_at[0] == at and r.solved_at[1] == at1 and r.solved_at[2] == 0, "AC-S2: restarting the app restores solved_at per level")
	r._on_move(1)
	var f3: Variant = _file()
	_check.call(int(f3.days[DAY][0].solved_at) == at and int(f3.days[DAY][1].solved_at) == at1, "AC-S2: a move after restarting leaves it unchanged")
	r._toggle_mode()
	r._toggle_mode()
	_check.call(r.solved_at[0] == at and r.solved_at[1] == at1, "AC-S2: going to practice and back keeps solved_at")
	_close(r)
	_clean()


# --- AC-S3: unsolved levels and practice --------------------------------------------------------------------------

func _unsolved_and_practice() -> void:
	var s := _open()
	s._on_move(1)
	s._on_move(1)
	s._on_undo()
	s._on_restart()
	s._on_move(1)
	var f: Variant = _file()
	_check.call(_no_solved_at(f), "AC-S3: an unsolved level has no solved_at after moves, undo and restart")
	_check.call(f.days[DAY].size() == 3 and f.days[DAY][0].solved == false, "AC-S3: the unsolved level is saved as unsolved")
	s._toggle_mode()
	_check.call(s.practice, "practice is open")
	var text := FileAccess.get_file_as_string(Screen.SAVE)
	_solve(s)
	_check.call(s.attempts[0].solved() and FileAccess.get_file_as_string(Screen.SAVE) == text, "AC-S3: solving a practice level writes nothing")
	_close(s)
	_clean()

	var p := _open(func(x: Screen) -> void: x.practice_only = true)
	_solve(p)
	_check.call(not FileAccess.file_exists(Screen.SAVE), "AC-S3: a practice-only screen writes no file when a level is solved")
	_close(p)

	# a solved_at next to a record that does not replay to solved
	_write_save("{\"format\":2,\"days\":{\"%s\":[{\"record\":\"UU\",\"time_ms\":10,\"solved\":true,\"solved_at\":%d}," % [DAY, AT]
		+ "{\"record\":\"UUU\",\"time_ms\":20,\"solved\":true,\"solved_at\":%d}]}}" % (AT + 60))
	var q := _open()
	_check.call(q.solved_at[0] == 0 and q.solved_at[1] == AT + 60, "AC-S3: solved_at is read only for levels that replay to solved")
	q._on_move(-1)
	var g: Variant = _file()
	_check.call(not g.days[DAY][0].has("solved_at") and g.days[DAY][0].solved == false, "AC-S3: a solved_at on an unsolved record is gone after the next store")
	_check.call(int(g.days[DAY][1].solved_at) == AT + 60, "AC-S3: a valid solved_at from the file is kept")
	q._pick_level(0)
	_solve(q)
	_check.call(int(_file().days[DAY][0].solved_at) >= _now() - 2, "AC-S3: solving it now gives a fresh solved_at, not the stale one")
	_close(q)
	_clean()


# --- AC-S4: unknown keys survive ----------------------------------------------------------------------------------

func _unknown_keys() -> void:
	_write_save("{\"format\":3,\"x\":{\"a\":1},\"lang\":\"en\",\"days\":{\"%s\":[" % DAY
		+ "{\"record\":\"U\",\"time_ms\":10,\"solved\":false,\"rev\":2,\"x\":{\"a\":1}}," \
		+ "{\"record\":\"\",\"time_ms\":0,\"solved\":false},{\"record\":\"\",\"time_ms\":0,\"solved\":false}," \
		+ "{\"record\":\"UU\",\"later\":true}]," \
		+ "\"2026-11-18\":[{\"record\":\"UUU\",\"time_ms\":5,\"solved\":true,\"rev\":2}]}}")
	var s := _open()
	_check.call(s.attempts[0].record == "U" and s.times[0] == 10, "AC-S4: a file with unknown keys loads")
	s._on_move(1)
	s._toggle_lang()
	var f: Variant = _file()
	_check.call(f.format == 3.0, "AC-S4: a later format number stays")
	_check.call(f.x == {"a": 1.0}, "AC-S4: an unknown top-level key survives read, move and language toggle")
	_check.call(f.days[DAY][0].rev == 2.0 and f.days[DAY][0].x == {"a": 1.0}, "AC-S4: unknown entry keys survive a move on that level")
	_check.call(f.days[DAY][0].record == "UU", "AC-S4: the known keys are updated")
	_check.call(f.days[DAY].size() == 4 and f.days[DAY][3].record == "UU" and f.days[DAY][3].later == true, "AC-S4: levels beyond the level count are kept")
	_check.call(f.days["2026-11-18"][0].rev == 2.0, "AC-S4: unknown keys of another day survive")
	s._pick_level(1)
	s._on_move(1)
	_check.call(_file().days[DAY][0].rev == 2.0 and _file().x == {"a": 1.0}, "AC-S4: unknown keys survive a store of another level")
	_close(s)
	_clean()


# --- AC-S5: replay gives the count on screen ----------------------------------------------------------------------

func _replay_count() -> void:
	var s := _open()
	s._on_move(1)
	s._on_move(-1)
	s._on_move(1)
	s._on_undo()
	_solve(s)
	var shown: int = s.attempts[0].count()
	_close(s)
	var stored: String = _file().days[DAY][0].record
	var a := WhiteAttempt.new(Counter.new(), WhiteAttempt.CountMode.EVERY_MOVE)
	a.apply_record(stored)
	_check.call(a.solved() and a.count() == shown, "AC-S5: replaying the stored record gives the count the screen showed (%d)" % shown)
	var r := _open()
	_check.call(r.tabs[0].text.ends_with("· %d" % a.count()), "AC-S5: the reloaded tab shows the replayed count")
	_close(r)
	_clean()
