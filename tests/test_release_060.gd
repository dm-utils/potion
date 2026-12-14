extends RefCounted
## Release 0.6.0: settings language and help-seen, cfg migration, help panel, help toggle, language button (design 16.19);
## shared export preset and project checks (design 16.20)

const Platform := preload("res://addons/potion/tests/platform_checks.gd")
const DIR := "user://potion_test_060"
const PRESETS := "res://addons/potion/tests/fixtures/presets_good.cfg"
const APP := {"name": "WhiteFixture", "bundle_id": "nl.steefbeest.whitefixture", "label": "White Fixture",
		"aab": "build/android/white-fixture.aab", "orientation": 1, "android_icon_keys": {
			"launcher_icons/main_192x192": DIR + "/android/icon_192.png",
			"launcher_icons/adaptive_foreground_432x432": DIR + "/android/adaptive_foreground_432.png",
			"launcher_icons/adaptive_background_432x432": DIR + "/android/adaptive_background_432.png"}}
const ANDROID_FILTERS := "Android filters equal the Web and iOS ones"
# one broken rule each: [section, key, value, exact failing messages]
const BROKEN := [
	["preset.0", "platform", "Linux", ["web preset exists", ANDROID_FILTERS]],
	["preset.0", "name", "Site", ["web preset name and export path unchanged"]],
	["preset.0", "include_filter", "*.json",
			["web preset filters unchanged", "iOS include filter equals the web one", ANDROID_FILTERS]],
	["preset.0.options", "progressive_web_app/enabled", true, ["web preset options unchanged"]],
	["preset.1", "platform", "Linux", ["exactly one iOS preset", ANDROID_FILTERS]],
	["preset.1", "name", "Phone", ["iOS preset is named iOS"]],
	["preset.1", "export_path", "build/ios/x.ipa", ["iOS export path is build/ios/WhiteFixture.ipa"]],
	["preset.1", "include_filter", "*.json", ["iOS include filter equals the web one", ANDROID_FILTERS]],
	["preset.1", "exclude_filter", "", ["iOS exclude filter equals the web one", ANDROID_FILTERS]],
	["preset.1", "encrypt_pck", true, ["iOS pck is not encrypted"]],
	["preset.1.options", "application/bundle_identifier", "nl.steefbeest.other", ["bundle id"]],
	["preset.1.options", "application/targeted_device_family", 2, ["iPhone only"]],
	["preset.1.options", "application/export_project_only", false, ["export_project_only for the Linux export"]],
	["preset.1.options", "application/export_method_release", 1, ["release export method is App Store"]],
	["preset.1.options", "application/code_sign_identity_release", "Apple Development",
			["release signing identity is Apple Distribution"]],
	["preset.1.options", "application/min_ios_version", "15.0", ["minimum iOS version 16.0"]],
	["preset.1.options", "application/app_store_team_id", "TEAM", ["no team id in git"]],
	["preset.1.options", "application/short_version", "1.0", ["no hand-written short version in git"]],
	["preset.1.options", "application/version", "7", ["no hand-written build number in git"]],
	["preset.1.options", "application/additional_plist_content", "", ["plist lists the en and nl localizations"]],
	["preset.1.options", "application/additional_plist_content",
			"<key>CFBundleLocalizations</key><array><string>en</string><string>nl</string></array>"
			+ "<key>ITSAppUsesNonExemptEncryption</key><false/>",
			["plist does not repeat the Godot-written encryption key"]],
	["preset.1.options", "privacy/tracking_enabled", true, ["tracking off"]],
	["preset.1.options", "storyboard/use_custom_bg_color", false, ["launch screen uses a custom colour"]],
	["preset.1.options", "storyboard/custom_image@2x", DIR + "/ios/icon_120.png",
			["both launch image options point to an existing small transparent file"]],
	["preset.1.options", "icons/iphone_120x120", "res://icon_120.png",
			["every icon option points to an existing file below export/ios/icons"]],
	["preset.1.options", "icons/icon_1024x1024", DIR + "/ios/missing.png",
			["every icon option points to an existing file below export/ios/icons"]],
	["preset.2", "platform", "Linux", ["exactly one Android preset"]],
	["preset.2", "name", "Droid", ["Android preset is named Android"]],
	["preset.2", "runnable", false, ["Android preset is runnable"]],
	["preset.2", "export_path", "build/android/x.aab", ["Android export path is build/android/white-fixture.aab"]],
	["preset.2", "export_filter", "resources", [ANDROID_FILTERS]],
	["preset.2", "encrypt_pck", true, ["Android pck is not encrypted"]],
	["preset.2.options", "gradle_build/use_gradle_build", false, ["gradle build"]],
	["preset.2.options", "gradle_build/export_format", 0, ["export format is AAB"]],
	["preset.2.options", "gradle_build/target_sdk", "35", ["target SDK 36"]],
	["preset.2.options", "package/unique_name", "nl.steefbeest.other", ["package is nl.steefbeest.whitefixture"]],
	["preset.2.options", "package/name", "Other", ["launcher label is White Fixture"]],
	["preset.2.options", "gradle_build/min_sdk", "24", ["min SDK is Godot's default"]],
	["preset.2.options", "launcher_icons/adaptive_monochrome_432x432", DIR + "/android/icon_192.png",
			["no themed icon yet"]],
	["preset.2.options", "package/signed", true, ["Godot does not sign; release job signs"]],
	["preset.2.options", "architectures/armeabi-v7a", false, ["arm64 and armv7"]],
	["preset.2.options", "architectures/x86_64", true, ["no x86 builds"]],
	["preset.2.options", "version/name", "1.0", ["no hand-written version name in git"]],
	["preset.2.options", "version/code", 2, ["version code placeholder 1"]],
	["preset.2.options", "keystore/release", "release.keystore", ["no keystore or password in git"]],
	["preset.2.options", "permissions/internet", true, ["no Android permissions, also no internet"]],
	["preset.2.options", "permissions/custom_permissions", ["x"], ["no custom Android permissions"]],
	["preset.2.options", "user_data_backup/allow", true, ["no user data backup"]],
	["preset.2.options", "launcher_icons/main_192x192", DIR + "/android/other.png",
			["launcher icon options point to the files below export/android/icons"]],
]
# one broken text rule each: [old, new, exact failing messages]
const BROKEN_TEXT := [
	["version/code=1\n", "version/code=1\nversion/code=1\n",
			["every key rewritten by the release route or CI occurs exactly once"]],
	["package/unique_name=\"nl.steefbeest.whitefixture\"", "package/unique_name=\"nl.steefbeest.whitefixture.debug\"",
			["package is nl.steefbeest.whitefixture", "debug package is never committed"]],
	["custom_features=\"\"", "custom_features=\"com.st33f.x\"", ["no com.st33f package left in the presets"]],
]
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
	_presets()
	_project()
	var v := Array(WhiteKit.VERSION.split(".")).map(func(p: String) -> int: return int(p))
	_check.call(v[0] > 0 or v[1] >= 6, "kit version is 0.6.0 or later (%s)" % WhiteKit.VERSION)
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


func _png(path: String, size: int, color: Color) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	img.fill(color)
	img.save_png(path)


## failed messages of the web, iOS, Android and text checks on one presets text
func _failed(text: String, mutate := Callable(), app: Dictionary = APP) -> Array:
	var cfg := ConfigFile.new()
	cfg.parse(text)
	if mutate.is_valid():
		mutate.call(cfg)
	var failed := []
	var add := func(ok: bool, what: String) -> void:
		if not ok:
			failed.append(what)
	Platform.presets_web(add, cfg, app)
	Platform.presets_ios(add, cfg, app)
	Platform.presets_android(add, cfg, app)
	Platform.presets_text(add, text)
	return failed


func _presets() -> void:
	for n in [120, 180, 1024]:
		_png(DIR + "/ios/icon_%d.png" % n, n, Color.WHITE)
	_png(DIR + "/blank.png", 8, Color(0, 0, 0, 0))
	for path: String in APP.android_icon_keys.values():
		_png(path, 8, Color.WHITE)
	Platform.ios_icon_dir = DIR + "/ios/"
	var good := FileAccess.get_file_as_string(PRESETS)
	var total := [0]
	var count := func(_ok: bool, _what: String) -> void: total[0] += 1
	var cfg := ConfigFile.new()
	cfg.parse(good)
	Platform.presets_web(count, cfg, APP)
	Platform.presets_ios(count, cfg, APP)
	Platform.presets_android(count, cfg, APP)
	Platform.presets_text(count, good)
	_check.call(total[0] == 52 and _failed(good).is_empty(), "presets: good fixture passes all 52 checks (%s)" % str(_failed(good)))
	for b: Array in BROKEN:
		var got := _failed(good, func(c: ConfigFile) -> void: c.set_value(b[0], b[1], b[2]))
		_check.call(got == b[3], "presets: %s %s breaks only its rule (%s)" % [b[0], b[1], str(got)])
	var no_1024 := func(c: ConfigFile) -> void:
		c.set_value("preset.1.options", "icons/icon_1024x1024", "")
		c.set_value("preset.1.options", "icons/app_store_1024x1024", "")
	_check.call(_failed(good, no_1024) == ["the 1024 icon option is set"], "presets: missing 1024 icon fails")
	var drift := APP.duplicate()
	drift.include_filter = "*.json"
	var json := good.replace("include_filter=\"\"", "include_filter=\"*.json\"")
	_check.call(_failed(json, Callable(), drift).is_empty() and _failed(json) == ["web preset filters unchanged"],
			"presets: include_filter of the app applies to all three presets")
	for b: Array in BROKEN_TEXT:
		var text := good.replace(b[0], b[1])
		_check.call(text != good and _failed(text) == b[2], "presets: text %s breaks only its rule (%s)" % [b[1], str(_failed(text))])
	Platform.ios_icon_dir = "res://export/ios/icons/"


func _project() -> void:
	var keys := ["application/config/name", "application/config/icon", "display/window/handheld/orientation"]
	var saved := keys.map(func(k: String) -> Variant: return ProjectSettings.get_setting(k))
	ProjectSettings.set_setting(keys[0], APP.label)
	ProjectSettings.set_setting(keys[1], Platform.icon_path)
	ProjectSettings.set_setting(keys[2], APP.orientation)
	Platform.gitignore_path = DIR + "/gitignore"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	_write(Platform.gitignore_path, ".godot/\n/android/\nbuild/\n")
	var failed := []
	var add := func(ok: bool, what: String) -> void:
		if not ok:
			failed.append(what)
	Platform.project(add, APP)
	_check.call(failed.is_empty(), "project: name, icon, orientation and gitignore pass (%s)" % str(failed))
	var other := APP.duplicate()
	other.label = "White Other"
	other.orientation = 4
	ProjectSettings.set_setting(keys[1], "res://art/icon.png")
	_write(Platform.gitignore_path, ".godot/\nandroid/\n")
	failed.clear()
	Platform.project(add, other)
	_check.call(failed == ["app name is White Other", "project icon is icon.svg", "handheld orientation (Android and iOS) is 4",
			".gitignore keeps the gradle build template out"], "project: each rule fails with its message (%s)" % str(failed))
	for i in keys.size():
		ProjectSettings.set_setting(keys[i], saved[i])
	Platform.gitignore_path = "res://.gitignore"
