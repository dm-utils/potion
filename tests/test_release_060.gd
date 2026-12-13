extends RefCounted
## Release 0.6.0: settings language and help-seen, cfg migration, help panel, help toggle, language button (design 16.19)

const DIR := "user://potion_test_060"
const THEMES := ["a", "b"]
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
	_settings()
	_migrate()
	await _help_panel()
	_help_toggle()
	_lang_button()
	_check.call(WhiteKit.VERSION == "0.6.0", "kit version is 0.6.0")
	WhiteText.lang = "nl"


func _settings() -> void:
	var ids := PackedStringArray(THEMES)
	var def := WhiteSettings.defaults(ids)
	_check.call(def.lang == "nl" and def.help_seen == false, "settings defaults: lang nl, help not seen")
	_check.call(WhiteSettings.sanitize({"lang": "en"}, ids).lang == "en", "settings: known language kept")
	_check.call(WhiteSettings.sanitize({"lang": "xx"}, ids).lang == "nl", "settings: unknown language gives nl")
	_check.call(WhiteSettings.sanitize({"lang": 3}, ids).lang == "nl", "settings: language of the wrong type gives nl")
	_check.call(WhiteSettings.sanitize({"help_seen": true}, ids).help_seen == true, "settings: help_seen kept")
	_check.call(WhiteSettings.sanitize({"help_seen": "yes"}, ids).help_seen == false,
			"settings: help_seen of the wrong type gives false")
	_check.call(WhiteText.t("help") == "Uitleg", "text: help in Dutch")
	WhiteText.lang = "en"
	_check.call(WhiteText.t("help") == "Help", "text: help in English")
	WhiteText.lang = "nl"


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _migrate() -> void:
	var ids := PackedStringArray(THEMES)
	var json := DIR + "/settings.json"
	var cfg := DIR + "/settings.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(json))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(cfg))
	var s := WhiteSettings.read(ids, json)
	_check.call(WhiteSettings.read_raw_keys(json) == [], "raw keys: missing file gives none")
	_check.call(WhiteSettings.migrate_cfg(s, [], cfg) == s, "migrate: no cfg, no change")
	_write(cfg, "[ui]\nlang=\"en\"\nshow_all=true\n\n[help]\nseen=true\n")
	var m := WhiteSettings.migrate_cfg(s, WhiteSettings.read_raw_keys(json), cfg)
	_check.call(m.lang == "en" and m.help_seen == true, "migrate: cfg with both keys fills lang and help_seen")
	_check.call(not m.has("show_all"), "migrate: game options of the cfg stay out")
	_check.call(s.lang == "nl", "migrate: input not changed")
	WhiteSettings.write(m, ids, json)
	var again := WhiteSettings.migrate_cfg(WhiteSettings.read(ids, json), WhiteSettings.read_raw_keys(json), cfg)
	_check.call(again == WhiteSettings.read(ids, json), "migrate: second run changes nothing")
	_check.call(FileAccess.file_exists(cfg), "migrate: cfg is kept")
	_write(json, "{\"lang\": \"nl\", \"help_seen\": false}")
	var raw := WhiteSettings.read_raw_keys(json)
	_check.call(raw.has("lang") and raw.has("help_seen"), "raw keys: keys as stored")
	m = WhiteSettings.migrate_cfg(WhiteSettings.read(ids, json), raw, cfg)
	_check.call(m.lang == "nl" and m.help_seen == false, "migrate: keys in the JSON win, cfg ignored")
	_write(json, "{not json")
	_check.call(WhiteSettings.read_raw_keys(json) == [], "raw keys: damaged file gives none")
	_write(cfg, "[ui]\nlang=\"xx\"\n[help]\nseen=\"no\"\n")
	m = WhiteSettings.migrate_cfg(s, [], cfg)
	_check.call(m == s, "migrate: unknown language and wrong type in cfg ignored")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(json))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(cfg))


func _host() -> Control:
	var host := Control.new()
	host.size = Vector2(720, 1280)
	_node.add_child(host)
	return host


func _esc() -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	return e


func _help_panel() -> void:
	var host := _host()
	var p := WhiteHelpPanel.open(host, "Uitleg", PackedStringArray(LINES), COLORS, 2, false)
	var closed := [0]
	p.closed.connect(func() -> void: closed[0] += 1)
	_check.call(p.tween == null and p.position == p.end_position, "help panel without motion: no tween, at its place")
	var centre := p.position + p.size / 2.0
	_check.call(absf(centre.x - 360.0) <= 1.0 and absf(centre.y - 640.0) <= 1.0, "help panel: centred")
	_check.call(p.size.x <= WhiteHelpPanel.MAX_WIDTH, "help panel: at most 560 wide (%d)" % p.size.x)
	_check.call(p.dimmer.mouse_filter == Control.MOUSE_FILTER_STOP and is_equal_approx(p.dimmer.color.a, 0.4)
			and host.get_children().find(p.dimmer) < host.get_children().find(p), "help panel: dimmer blocks, behind")
	_check.call(p.title_label.text == "Uitleg" and p.line_labels.size() == 4 and p.close_btn.text == "Sluiten",
			"help panel: title, lines and close text")
	var dims := p.line_labels.map(func(l: Label) -> Color: return l.get_theme_color("font_color"))
	_check.call(dims == [COLORS.text, COLORS.text, COLORS.dim, COLORS.dim], "help panel: dim colour from dim_from")
	_check.call(p.line_labels[0].autowrap_mode != TextServer.AUTOWRAP_OFF, "help panel: lines wrap")
	_check.call(WhiteHelpPanel.open(host, "x", PackedStringArray(), COLORS) == p, "help panel: second open gives the open one")
	var key := InputEventKey.new()
	key.keycode = KEY_A
	key.pressed = true
	p._unhandled_input(key)
	_check.call(closed[0] == 0 and not p.is_queued_for_deletion(), "help panel: another key does not close")
	p._unhandled_input(_esc())
	p.close()
	_check.call(closed[0] == 1 and p.is_queued_for_deletion(), "help panel: Escape closes, closed once")
	await _node.get_tree().process_frame
	_check.call(host.get_child_count() == 0, "help panel: panel and dimmer freed")

	var q := WhiteHelpPanel.open(host, "Uitleg", PackedStringArray(LINES), COLORS)
	var q_closed := [0]
	q.closed.connect(func() -> void: q_closed[0] += 1)
	_check.call(q.tween != null and q.tween.is_valid() and q.position.y > q.end_position.y,
			"help panel with motion: slides in from below")
	q.close()
	q.close()
	_check.call(q_closed[0] == 1 and not q.is_queued_for_deletion(), "help panel: close during the slide, closed once")
	_check.call(WhiteHelpPanel.open(host, "x", PackedStringArray(), COLORS) != q, "help panel: a closing one is not reused")
	await _node.get_tree().create_timer(WhiteHelpPanel.SLIDE_TIME + 0.2).timeout
	_check.call(not is_instance_valid(q), "help panel: freed after the slide out")
	host.queue_free()


func _help_toggle() -> void:
	var h := WhiteHelpToggle.make(PackedStringArray(LINES), COLORS, 1)
	var got := []
	h.toggled_open.connect(func(o: bool) -> void: got.append(o))
	_check.call(not h.is_open() and not h.line_labels[0].get_parent().visible and h.button.text == "Uitleg",
			"help toggle: starts closed with the help text")
	_check.call(h.line_labels[0].get_theme_color("font_color") == COLORS.text
			and h.line_labels[1].get_theme_color("font_color") == COLORS.dim, "help toggle: dim colour from dim_from")
	h.button.pressed.emit()
	_check.call(h.is_open() and got == [true], "help toggle: a tap opens and emits toggled_open(true)")
	h.button.pressed.emit()
	_check.call(not h.is_open() and got == [true, false], "help toggle: a second tap closes")
	WhiteText.lang = "en"
	h.set_lines(PackedStringArray(["new"]))
	_check.call(h.line_labels.size() == 1 and h.line_labels[0].text == "new" and h.button.text == "Help",
			"help toggle: set_lines replaces the text")
	WhiteText.lang = "nl"
	_check.call(WhiteHelpToggle.make(PackedStringArray(LINES), COLORS, 3, true).is_open(), "help toggle: open at make")
	h.free()


func _lang_button() -> void:
	var got := []
	var b := WhiteUi.lang_button(func(code: String) -> void: got.append(code))
	_check.call(b.text == "EN", "lang button: shows the language a tap switches to")
	b.pressed.emit()
	_check.call(WhiteText.lang == "en" and got == ["en"] and b.text == "NL", "lang button: a tap switches and calls back")
	b.pressed.emit()
	_check.call(WhiteText.lang == "nl" and got == ["en", "nl"], "lang button: cycles back to nl")
	b.free()
