extends RefCounted
## Independent checks for 0.6.0, written from design 16.19: Escape on its own through the viewport, close during the
## slide in and out, motion off creates no tween at all, nothing left after a close, parent freed mid-slide, panel
## freed w/o close, partial
## and damaged settings.cfg, help toggle without spurious signals

const DIR := "user://potion_test_060i"
const COLORS := {"panel": Color("EEEEEE"), "frame": Color("333333"), "shadow": Color(0, 0, 0, 0.3),
		"button": Color.WHITE, "button_pressed": Color.BLACK, "button_text": Color.BLACK, "text": Color("111111"),
		"dim": Color("888888")}
const LINES := ["one", "two", "three", "four"]

var _check: Callable
var _node: Node


func run(check: Callable, node: Node) -> void:
	_check = check
	_node = node
	WhiteText.lang = "nl"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	await _escape_alone()
	await _motion_off_no_tween()
	await _close_during_slides()
	await _parent_freed_mid_slide()
	await _freed_without_close()
	_cfg_edges()
	_toggle_signals()


func _host() -> Control:
	var host := Control.new()
	host.size = Vector2(720, 1280)
	_node.add_child(host)
	return host


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	return e


func _tweens() -> int:
	return _node.get_tree().get_processed_tweens().size()


func _escape_alone() -> void:
	var host := _host()
	var p := WhiteHelpPanel.open(host, "Uitleg", PackedStringArray(LINES), COLORS, 3, false)
	var closed := [0]
	p.closed.connect(func() -> void: closed[0] += 1)
	_node.get_viewport().push_input(_key(KEY_A))
	_check.call(closed[0] == 0, "help panel: another key through the viewport does not close")
	_node.get_viewport().push_input(_key(KEY_ESCAPE))
	_check.call(closed[0] == 1 and p.is_queued_for_deletion(), "help panel: Escape through the viewport closes")
	_node.get_viewport().push_input(_key(KEY_ESCAPE))
	p.close()
	_check.call(closed[0] == 1, "help panel: Escape and close after Escape, closed still once")
	await _node.get_tree().process_frame
	_check.call(host.get_child_count() == 0, "help panel: Escape frees panel and dimmer")
	host.queue_free()


func _motion_off_no_tween() -> void:
	var host := _host()
	var before := _tweens()
	var p := WhiteHelpPanel.open(host, "Uitleg", PackedStringArray(LINES), COLORS, 3, false)
	_check.call(_tweens() == before and is_equal_approx(p.dimmer.color.a, WhiteHelpPanel.DIM_ALPHA),
			"help panel motion off: no tween at all on open, dimmer at full alpha")
	p.close()
	_check.call(_tweens() == before, "help panel motion off: no tween on close")
	await _node.get_tree().process_frame
	_check.call(host.get_child_count() == 0, "help panel motion off: gone in the next frame")
	host.queue_free()


func _close_during_slides() -> void:
	var host := _host()
	var before := _tweens()
	var p := WhiteHelpPanel.open(host, "Uitleg", PackedStringArray(LINES), COLORS)
	var closed := [0]
	p.closed.connect(func() -> void: closed[0] += 1)
	_check.call(WhiteHelpPanel.open(host, "x", PackedStringArray(), COLORS) == p,
			"help panel: second open during the slide in gives the sliding one")
	await _node.get_tree().create_timer(WhiteHelpPanel.SLIDE_TIME / 2.0).timeout
	var mid := p.position.y
	_check.call(mid > p.end_position.y and mid < host.size.y, "help panel: halfway the slide in (y %d)" % mid)
	p._unhandled_input(_key(KEY_ESCAPE))
	var out := p.tween
	await _node.get_tree().process_frame
	_check.call(closed[0] == 1 and _tweens() == before + 1,
			"help panel: Escape mid slide, one tween left, the slide out (%d)" % (_tweens() - before))
	_check.call(p.position.y >= mid, "help panel: slide out starts where the slide in stopped")
	p.close()
	_check.call(closed[0] == 1 and p.tween == out, "help panel: close during the slide out changes nothing")
	await _node.get_tree().create_timer(WhiteHelpPanel.SLIDE_TIME + 0.2).timeout
	_check.call(not is_instance_valid(p) and host.get_child_count() == 0 and _tweens() == before,
			"help panel: after the slide out no panel, dimmer or tween left")
	host.queue_free()


func _parent_freed_mid_slide() -> void:
	var host := _host()
	var before := _tweens()
	var p := WhiteHelpPanel.open(host, "Uitleg", PackedStringArray(LINES), COLORS)
	p.close()
	host.free()
	await _node.get_tree().create_timer(WhiteHelpPanel.SLIDE_TIME + 0.1).timeout
	_check.call(not is_instance_valid(p) and _tweens() == before, "help panel: parent freed mid slide, nothing left")


# F2 (test report 2026-12-13-kit-0-6-0): game frees the panel w/o close(), e.g. rebuild after a language switch
func _freed_without_close() -> void:
	var host := _host()
	var before := _tweens()
	var p := WhiteHelpPanel.open(host, "Uitleg", PackedStringArray(LINES), COLORS)
	p.queue_free()
	await _node.get_tree().process_frame
	# tween bound to the freed panel leaves the tree a frame later
	await _node.get_tree().process_frame
	_check.call(host.get_child_count() == 0 and _tweens() == before,
			"help panel: freed w/o close mid slide, dimmer and tween gone (%d children)" % host.get_child_count())
	host.queue_free()


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _cfg_edges() -> void:
	var ids := PackedStringArray(["a"])
	var cfg := DIR + "/settings.cfg"
	var json := DIR + "/settings.json"
	var s := WhiteSettings.defaults(ids)
	# Marble's cfg as it is today: [ui] lang and show_all, no [help]
	_write(cfg, "[ui]\nlang=\"en\"\nshow_all=true\n")
	var log := _ErrorCount.new()
	OS.add_logger(log)
	var marble := WhiteSettings.migrate_cfg(s, [], cfg)
	var marble_later := WhiteSettings.migrate_cfg(s, ["lang", "help_seen"], cfg)
	_check.call(marble.lang == "en" and marble.help_seen == false and marble_later == s,
			"migrate: Marble cfg without [help] gives lang, later starts ignore it")
	_write(cfg, "[ui]\nlang=\"en\"\n\n[help]\nseen=true\n")
	var m := WhiteSettings.migrate_cfg(s, ["lang"], cfg)
	_check.call(m.lang == "nl" and m.help_seen == true, "migrate: only the key absent in the JSON is taken")
	m = WhiteSettings.migrate_cfg(s, ["help_seen"], cfg)
	_check.call(m.lang == "en" and m.help_seen == false, "migrate: help_seen in the JSON wins, lang from cfg")
	# Span-like cfg: [ui] w/o lang, no [help]
	_write(cfg, "[ui]\nshow_all=true\n")
	_check.call(WhiteSettings.migrate_cfg(s, [], cfg) == s, "migrate: cfg without the two keys, no change")
	OS.remove_logger(log)
	# F1 (test report 2026-12-13-kit-0-6-0): absent keys must not log, cfg is kept so this runs at every start
	_check.call(log.errors == 0, "migrate: no errors logged for cfgs without [help] or [ui] lang (%d)" % log.errors)
	_write(cfg, "[ui\nlang=\"en\n=garbage]]")
	_check.call(WhiteSettings.migrate_cfg(s, [], cfg) == s, "migrate: syntax-damaged cfg, no change")
	var before := FileAccess.get_file_as_string(cfg)
	WhiteSettings.migrate_cfg(s, [], cfg)
	_check.call(FileAccess.get_file_as_string(cfg) == before, "migrate: damaged cfg not written")
	_write(json, "[\"lang\", \"help_seen\"]")
	_check.call(WhiteSettings.read_raw_keys(json) == [], "raw keys: JSON that is not an object gives none")
	_write(json, "")
	_check.call(WhiteSettings.read_raw_keys(json) == [], "raw keys: empty file gives none")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(json))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(cfg))


func _toggle_signals() -> void:
	var h := WhiteHelpToggle.make(PackedStringArray(LINES), COLORS)
	var got := []
	h.toggled_open.connect(func(o: bool) -> void: got.append(o))
	h.set_open(false)
	h.set_open(true)
	h.set_open(true)
	_check.call(got == [true], "help toggle: set_open to the current state emits nothing")
	h.set_lines(PackedStringArray(["x", "y"]))
	_check.call(h.is_open() and h.line_labels.size() == 2 and h.line_labels[0].get_parent().visible,
			"help toggle: set_lines while open keeps it open")
	h.free()


# counts engine and script errors while added with OS.add_logger
class _ErrorCount extends Logger:
	var errors := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String,
			_editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		errors += 1
