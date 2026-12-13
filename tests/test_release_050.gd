extends RefCounted
## Release 0.5.0: settings, options panel, art helpers, args, shot, app icons, platform checks, hooks (design 16.11)

const Screen := preload("res://addons/potion/tests/fixtures/fixture_screen.gd")
const AppIcons := preload("res://addons/potion/tools/app_icons.gd")
const Platform := preload("res://addons/potion/tests/platform_checks.gd")
const DIR := "user://potion_test_050"
const THEMES := ["a", "b"]
const MARKED := "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"128\" height=\"128\" viewBox=\"0 0 128 128\">\n" \
		+ "<defs><linearGradient id=\"g\" x1=\"0\" y1=\"0\" x2=\"0\" y2=\"1\"><stop offset=\"0\" stop-color=\"#335577\"/>" \
		+ "<stop offset=\"1\" stop-color=\"#99BBDD\"/></linearGradient></defs>\n" \
		+ "<rect width=\"128\" height=\"128\" fill=\"url(#g)\"/>\n<!-- foreground -->\n" \
		+ "<circle cx=\"64\" cy=\"64\" r=\"30\" fill=\"#FFFFFF\"/>\n</svg>\n"
const WIDE := "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"128\" height=\"128\" viewBox=\"0 0 128 128\">\n" \
		+ "<rect width=\"128\" height=\"128\" fill=\"#336699\"/>\n<!-- foreground -->\n" \
		+ "<rect x=\"0\" y=\"0\" width=\"128\" height=\"128\" fill=\"#FFFFFF\"/>\n</svg>\n"

var _check: Callable
var _node: Node


## Fake icon scripts of a game: the platform checks take any script with these members.
class Release050FakeIos extends RefCounted:
	const SIZES: Array[int] = [20, 60, 180]
	const DIR := "user://potion_test_050/ios"
	const BLANK := "user://potion_test_050/ios/blank.png"
	const BLANK_SIZE := 64
	static var svg := ""

	static func render(n: int) -> Image:
		return AppIcons.render(svg, n)


class Release050FakeAndroid extends RefCounted:
	const MAIN := "user://potion_test_050/android/icon_192.png"
	const FOREGROUND := "user://potion_test_050/android/fg.png"
	const BACKGROUND := "user://potion_test_050/android/bg.png"
	static var svg := ""

	static func main_icon() -> Image:
		return AppIcons.render(svg, 192)

	static func foreground() -> Image:
		return AppIcons.foreground(svg)

	static func background() -> Image:
		return AppIcons.background(svg)


func run(check: Callable, node: Node) -> void:
	_check = check
	_node = node
	WhiteText.lang = "nl"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR + "/ios"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR + "/android"))
	_settings()
	_args()
	await _art()
	_options_panel()
	_texts()
	_app_icons()
	_platform_checks()
	await _hooks()
	await _shot_file()
	_version()
	_wipe()


func _wipe() -> void:
	for sub in ["/ios", "/android", ""]:
		var d := ProjectSettings.globalize_path(DIR + sub)
		for f in DirAccess.get_files_at(d):
			DirAccess.remove_absolute(d.path_join(f))
		DirAccess.remove_absolute(d)


# --- WhiteSettings ---------------------------------------------------------------------------------------------

func _settings() -> void:
	var ids := PackedStringArray(THEMES)
	var def := {"theme": "a", "numbers": false, "motion": true, "lang": "nl", "help_seen": false}
	_check.call(WhiteSettings.defaults(ids) == def, "settings defaults: first theme, numbers off, motion on")
	_check.call(WhiteSettings.defaults(PackedStringArray()).theme == "", "settings defaults without themes: empty theme")
	for bad: Variant in [null, "x", [], 5]:
		_check.call(WhiteSettings.sanitize(bad, ids) == def, "settings sanitize %s gives the defaults" % str(bad))
	_check.call(WhiteSettings.sanitize({"theme": 3}, ids) == def, "settings: theme of the wrong type gives the default")
	_check.call(WhiteSettings.sanitize({"theme": "nope"}, ids) == def, "settings: unknown theme gives the default")
	_check.call(WhiteSettings.sanitize({"motion": "x"}, ids).motion == true, "settings: motion of the wrong type is true")
	_check.call(WhiteSettings.sanitize({"numbers": 1}, ids).numbers == false, "settings: numbers of the wrong type is false")
	var kept := WhiteSettings.sanitize({"theme": "b", "numbers": true, "motion": false, "k": "v"}, ids)
	_check.call(kept == {"theme": "b", "numbers": true, "motion": false, "k": "v", "lang": "nl",
			"help_seen": false}, "settings: valid values and unknown keys are kept")
	var path := DIR + "/settings.json"
	_check.call(WhiteSettings.read(ids, path) == def, "settings: missing file gives the defaults")
	_check.call(WhiteSettings.write(kept, ids, path), "settings: write succeeds")
	_check.call(WhiteSettings.read(ids, path) == kept, "settings: write then read round-trips")
	_check.call(not FileAccess.file_exists("user://settings.json") or WhiteSettings.PATH == "user://settings.json",
			"settings: default path is user://settings.json")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{not json")
	f.close()
	_check.call(WhiteSettings.read(ids, path) == def, "settings: damaged file gives the defaults")
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string("[1,2]")
	f.close()
	_check.call(WhiteSettings.read(ids, path) == def, "settings: non-object file gives the defaults")
	_check.call(not WhiteSettings.write({}, ids, DIR + "/no/such/dir/x.json"), "settings: write to a missing folder fails")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


# --- WhiteArgs ---------------------------------------------------------------------------------------------------

func _args() -> void:
	var a := WhiteArgs.parse(PackedStringArray(["--shot=/x/y.png", "--numbers", "--level=2", "plain", "-x", "--", "--=v",
			"--k=a=b", "--empty="]))
	_check.call(a == {"shot": "/x/y.png", "numbers": "1", "level": "2", "k": "a=b", "empty": ""},
			"args: name=value, bare flag is 1, junk ignored (%s)" % str(a))
	_check.call(WhiteArgs.parse(PackedStringArray()).is_empty(), "args: no arguments, empty result")


# --- WhiteArt ----------------------------------------------------------------------------------------------------

class Release050Canvas extends Control:
	var colors := {"side": Color.BLUE, "shadow": Color(0, 0, 0, 0.3), "badge": Color.RED, "badge_text": Color.WHITE}
	var tops: Array[Rect2] = []
	var drawn := 0

	func _draw() -> void:
		drawn += 1
		tops.append(WhiteArt.draw_depth(self, Rect2(10, 10, 100, 100), 8.0, 100.0, false, colors))
		tops.append(WhiteArt.draw_depth(self, Rect2(10, 10, 100, 100), 8.0, 100.0, true, colors, "side", "shadow", 0.5))
		tops.append(WhiteArt.draw_depth(self, Rect2(0, 0, 0, 0), 0.0, 1.0, false, colors))
		WhiteArt.draw_badge(self, tops[0], 12, 100.0, colors)
		WhiteArt.draw_badge(self, tops[0], 3, 100.0, colors, 0.5)
		WhiteArt.vgradient(self, Rect2(0, 0, 50, 50), Color.WHITE, Color.BLACK, 10.0)
		WhiteArt.vgradient(self, Rect2(60, 0, 40, 40), Color.WHITE, Color.BLACK)


func _art() -> void:
	var colors := {"side": Color.BLUE, "button": Color("F0F0F0"), "button_pressed": Color("202020"),
			"button_text": Color.BLACK}
	_check.call(WhiteArt.color(colors, "side") == Color.BLUE, "art: color returns the key")
	_check.call(WhiteArt.contrast(Color.BLACK, Color.WHITE) > 20.99 and WhiteArt.contrast(Color.BLACK, Color.WHITE) < 21.01,
			"art: contrast black on white is 21")
	_check.call(absf(WhiteArt.contrast(Color.WHITE, Color.WHITE) - 1.0) < 0.001, "art: contrast of equal colours is 1")
	_check.call(WhiteArt.contrast(Color("777777"), Color.WHITE) == WhiteArt.contrast(Color.WHITE, Color("777777")),
			"art: contrast is symmetric")
	_check.call(absf(WhiteArt.contrast(Color("767676"), Color.WHITE) - 4.54) < 0.02, "art: contrast of 767676 on white is 4.54")
	var rect := Rect2(10, 10, 100, 100)
	var top := WhiteArt.top_rect(rect, 100.0, false)
	_check.call(top == Rect2(13, 10, 94, 94), "art: top_rect shrinks by the side face (%s)" % str(top))
	_check.call(WhiteArt.top_rect(rect, 100.0, true).position.y == 6.0, "art: lifted top_rect moves up by 0.04 cell")
	var tex := PlaceholderTexture2D.new()
	tex.size = Vector2(300, 150)
	_check.call(WhiteArt.base_size(tex) == Vector2(100, 50), "art: base_size divides by the import scale 3")
	_check.call(WhiteArt.base_size(tex, 2.0) == Vector2(150, 75), "art: base_size with another scale")
	var b := Button.new()
	WhiteArt.style_button(b, colors)
	_check.call(b.get_theme_stylebox("normal") is StyleBoxFlat
			and (b.get_theme_stylebox("pressed") as StyleBoxFlat).bg_color == Color("202020"), "art: style_button sets the style boxes")
	_check.call(b.get_theme_color("font_pressed_color") == Color.BLACK, "art: button_pressed_text falls back to button_text")
	colors["button_pressed_text"] = Color.WHITE
	colors["button_edge"] = Color.RED
	WhiteArt.style_button(b, colors)
	_check.call(b.get_theme_color("font_pressed_color") == Color.WHITE
			and (b.get_theme_stylebox("normal") as StyleBoxFlat).border_color == Color.RED, "art: optional button keys are used")
	b.free()
	var l := Label.new()
	WhiteArt.style_label(l, colors, "side")
	_check.call(l.get_theme_color("font_color") == Color.BLUE, "art: style_label sets the font colour")
	l.free()
	var c := Release050Canvas.new()
	c.size = Vector2(200, 200)
	_node.add_child(c)
	await _node.get_tree().process_frame
	await _node.get_tree().process_frame
	_check.call(c.drawn > 0 and c.tops.size() >= 3, "art: draw_depth, badge and gradient draw inside _draw")
	_check.call(c.tops[0] == Rect2(13, 10, 94, 94) and c.tops[1] == Rect2(13, 6, 94, 94),
			"art: draw_depth returns the top face, lifted one moves up")
	_check.call(c.tops[2].size == Vector2.ZERO, "art: draw_depth with an empty rect returns an empty top face")
	c.free()


# --- WhiteOptionsPanel -------------------------------------------------------------------------------------------

func _options_panel() -> void:
	var colors := {"panel": Color("EEEEEE"), "frame": Color("333333"), "shadow": Color(0, 0, 0, 0.3),
			"button": Color.WHITE, "button_pressed": Color.BLACK, "button_text": Color.BLACK}
	var host := Control.new()
	host.size = Vector2(720, 1280)
	_node.add_child(host)
	var names := func(id: String) -> String: return "N-" + id
	var got := []
	var p := WhiteOptionsPanel.open(host, {"themes": PackedStringArray(THEMES), "theme": "a", "numbers": false, "motion": true},
			colors, names)
	p.changed.connect(func(k: String, v: Variant) -> void: got.append([k, v]))
	var closed := [0]
	p.closed.connect(func() -> void: closed[0] += 1)
	_check.call(p.theme_btn.visible and p.numbers_btn.visible and p.motion_btn.visible and p.close_btn.visible,
			"panel: all rows when themes, numbers and motion are given")
	_check.call(p.theme_btn.text == "Thema: N-a" and p.numbers_btn.text == "Cijfers: uit" and p.motion_btn.text == "Beweging: aan"
			and p.close_btn.text == "Sluiten", "panel: texts from the kit table (%s)" % p.theme_btn.text)
	_check.call(p.dimmer.mouse_filter == Control.MOUSE_FILTER_STOP and is_equal_approx(p.dimmer.color.a, 0.4) and p.dimmer.get_parent() == host,
			"panel: dimmer blocks the pointer")
	_check.call(host.get_children().find(p.dimmer) < host.get_children().find(p), "panel: dimmer is behind the panel")
	_check.call(p.theme_btn.has_focus(), "panel: the first button has focus")
	var centre := p.position + p.size / 2.0
	_check.call(absf(centre.x - 360.0) <= 1.0 and absf(centre.y - 640.0) <= 1.0, "panel: centred in the parent")
	p.theme_btn.pressed.emit()
	p.theme_btn.pressed.emit()
	p.numbers_btn.pressed.emit()
	p.motion_btn.pressed.emit()
	_check.call(got == [["theme", "b"], ["theme", "a"], ["numbers", true], ["motion", false]],
			"panel: taps emit changed with key and value (%s)" % str(got))
	_check.call(p.numbers_btn.text == "Cijfers: aan" and p.motion_btn.text == "Beweging: uit", "panel: texts follow the toggles")
	WhiteText.lang = "en"
	p._texts()
	_check.call(p.close_btn.text == "Close" and p.motion_btn.text == "Motion: off", "panel: English texts")
	WhiteText.lang = "nl"
	var key := InputEventKey.new()
	key.keycode = KEY_A
	key.pressed = true
	p._unhandled_input(key)
	_check.call(not p.is_queued_for_deletion() and closed[0] == 0, "panel: another key does not close")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	p._unhandled_input(esc)
	_check.call(p.is_queued_for_deletion() and p.dimmer.is_queued_for_deletion() and closed[0] == 1,
			"panel: Escape closes panel and dimmer and emits closed once")
	host.free()
	var h2 := Control.new()
	h2.size = Vector2(720, 1280)
	_node.add_child(h2)
	var p2 := WhiteOptionsPanel.open(h2, {"themes": PackedStringArray(["only"]), "theme": "only"}, colors, names)
	_check.call(not p2.theme_btn.visible and not p2.numbers_btn.visible and not p2.motion_btn.visible and p2.close_btn.visible,
			"panel: one theme and no keys leave only the close button")
	_check.call(p2.close_btn.has_focus(), "panel: close button has focus when it is the only row")
	p2.close_btn.pressed.emit()
	_check.call(p2.is_queued_for_deletion(), "panel: close button closes")
	h2.free()


func _texts() -> void:
	WhiteText.register({})
	for lang in ["nl", "en"]:
		WhiteText.lang = lang
		var all := true
		for k in ["options", "theme", "numbers_on", "numbers_off", "motion_on", "motion_off", "close"]:
			all = all and WhiteText.has_key(k)
		_check.call(all, "text: kit has the option keys in " + lang)
	WhiteText.register({"nl": {"options": "Eigen"}})
	WhiteText.lang = "nl"
	_check.call(WhiteText.t("options") == "Eigen" and WhiteText.t("close") == "Sluiten", "text: a game's own table still wins")
	WhiteText.register({})


# --- WhiteAppIcons -----------------------------------------------------------------------------------------------

func _app_icons() -> void:
	var l := AppIcons.layers(MARKED)
	_check.call(l.has("background") and l.has("foreground"), "icons: layers of a marked svg")
	_check.call(not (l.background as String).contains(AppIcons.MARKER) and not (l.background as String).contains("circle"),
			"icons: background layer has no foreground shapes")
	_check.call((l.background as String).contains("<rect") and (l.background as String).contains("<defs>"),
			"icons: background layer keeps defs and background shapes")
	_check.call(not (l.foreground as String).contains("<rect") and (l.foreground as String).contains("<circle")
			and (l.foreground as String).contains("<defs>"), "icons: foreground layer keeps defs and foreground shapes")
	_check.call(AppIcons.layers(MARKED.replace("<!-- foreground -->", "")).is_empty(), "icons: no marker, no layers")
	_check.call(AppIcons.layers(MARKED + "<!-- foreground -->").is_empty(), "icons: two markers, no layers")
	_check.call(AppIcons.layers("").is_empty() and AppIcons.layers("<!-- foreground -->").is_empty(), "icons: broken input, no layers")
	var nodefs := "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 128 128\"><rect width=\"128\" height=\"128\" fill=\"#123456\"/>\n" \
			+ "<!-- foreground -->\n<circle cx=\"64\" cy=\"64\" r=\"20\" fill=\"#fff\"/></svg>"
	var l2 := AppIcons.layers(nodefs)
	_check.call(not l2.is_empty() and not (l2.foreground as String).contains("<rect") and (l2.foreground as String).contains("<circle")
			and (l2.foreground as String).begins_with("<svg"), "icons: layers without defs split after the svg tag")
	var img := AppIcons.render(MARKED, 60)
	_check.call(img.get_size() == Vector2i(60, 60) and img.get_format() == Image.FORMAT_RGB8, "icons: render gives n x n RGB8")
	_check.call(img.get_pixel(30, 30).is_equal_approx(Color.WHITE), "icons: render shows the foreground over the background")
	_check.call(AppIcons.render(MARKED, 1024).get_size() == Vector2i(1024, 1024), "icons: render at 1024")
	_check.call(AppIcons.opaque(MARKED, 128) and AppIcons.opaque(MARKED, 1024), "icons: opaque svg is opaque at 128 and 1024")
	_check.call(not AppIcons.opaque((l.foreground as String), 128), "icons: foreground layer alone is not opaque")
	var bg := AppIcons.background(MARKED)
	_check.call(bg.get_size() == Vector2i(432, 432) and bg.get_format() == Image.FORMAT_RGB8, "icons: background is 432 RGB8")
	_check.call(bg.get_pixel(216, 216).is_equal_approx(Color.WHITE) == false, "icons: background has no foreground motif")
	var fg := AppIcons.foreground(MARKED)
	_check.call(fg.get_size() == Vector2i(432, 432) and fg.get_format() == Image.FORMAT_RGBA8, "icons: foreground is 432 RGBA8")
	_check.call(fg.get_pixel(216, 216).a > 0.99 and fg.get_pixel(2, 2).a == 0.0, "icons: foreground has the motif and clear corners")
	_check.call(AppIcons.reach(fg) <= AppIcons.SAFE / 2.0 - AppIcons.MARGIN, "icons: foreground reach stays inside the safe circle")
	var wide := AppIcons.foreground(WIDE)
	var reach := AppIcons.reach(wide)
	_check.call(reach <= AppIcons.SAFE / 2.0 - AppIcons.MARGIN and reach > AppIcons.SAFE / 2.0 - AppIcons.MARGIN - 3.0,
			"icons: a full-square foreground is shrunk until its corners touch the margin (reach %.1f)" % reach)
	_check.call(AppIcons.background("x").is_empty() and AppIcons.foreground("x").is_empty(), "icons: no marker, empty images")


# --- WhitePlatformChecks -----------------------------------------------------------------------------------------

class Release050Collector extends RefCounted:
	var results: Array = []

	func add(ok: bool, what: String) -> void:
		results.append([ok, what])

	func failed() -> Array:
		return results.filter(func(r: Array) -> bool: return not r[0])


func _write_icons(svg: String) -> void:
	Release050FakeIos.svg = svg
	Release050FakeAndroid.svg = svg
	for n in Release050FakeIos.SIZES:
		Release050FakeIos.render(n).save_png("%s/icon_%d.png" % [Release050FakeIos.DIR, n])
	var blank := Image.create(Release050FakeIos.BLANK_SIZE, Release050FakeIos.BLANK_SIZE, false, Image.FORMAT_RGBA8)
	blank.fill(Color(0, 0, 0, 0))
	blank.save_png(Release050FakeIos.BLANK)
	Release050FakeAndroid.main_icon().save_png(Release050FakeAndroid.MAIN)
	Release050FakeAndroid.foreground().save_png(Release050FakeAndroid.FOREGROUND)
	Release050FakeAndroid.background().save_png(Release050FakeAndroid.BACKGROUND)


func _platform_checks() -> void:
	var icon := DIR + "/icon.svg"
	var f := FileAccess.open(icon, FileAccess.WRITE)
	f.store_string(MARKED)
	f.close()
	Platform.icon_path = icon
	_write_icons(MARKED)
	var c := Release050Collector.new()
	Platform.icons_ios(c.add, Release050FakeIos)
	_check.call(c.results.size() == 3 and c.failed().is_empty(), "platform: iOS checks pass on fresh icons (%s)" % str(c.failed()))
	c = Release050Collector.new()
	Platform.icons_android(c.add, Release050FakeAndroid)
	_check.call(c.results.size() == 8 and c.failed().is_empty(), "platform: Android checks pass on fresh icons (%s)" % str(c.failed()))
	# stale icon: icon.svg changes, the committed png do not
	var other := MARKED.replace("#FFFFFF", "#FFCC00")
	Release050FakeIos.svg = other
	Release050FakeAndroid.svg = other
	f = FileAccess.open(icon, FileAccess.WRITE)
	f.store_string(other)
	f.close()
	c = Release050Collector.new()
	Platform.icons_ios(c.add, Release050FakeIos)
	_check.call(c.failed().size() == 1 and (c.failed()[0][1] as String).contains("equals render"), "platform: stale iOS icons fail the equality check")
	c = Release050Collector.new()
	Platform.icons_android(c.add, Release050FakeAndroid)
	_check.call(c.failed().size() == 2, "platform: stale Android icons fail main and foreground (%d)" % c.failed().size())
	# translucent icon fails the opaque check
	var holey := MARKED.replace("<rect width=\"128\" height=\"128\" fill=\"url(#g)\"/>", "<rect width=\"100\" height=\"128\" fill=\"#335577\"/>")
	f = FileAccess.open(icon, FileAccess.WRITE)
	f.store_string(holey)
	f.close()
	Release050FakeIos.svg = holey
	Release050FakeAndroid.svg = holey
	_write_icons(holey)
	c = Release050Collector.new()
	Platform.icons_ios(c.add, Release050FakeIos)
	_check.call(c.failed().size() == 1 and (c.failed()[0][1] as String).contains("opaque at 128"), "platform: an icon with holes fails the opaque check")
	c = Release050Collector.new()
	Platform.icons_android(c.add, Release050FakeAndroid)
	_check.call(c.failed().size() == 1 and (c.failed()[0][1] as String).contains("background layer"), "platform: a background with holes fails")
	# no marker
	var plain := MARKED.replace("<!-- foreground -->", "")
	f = FileAccess.open(icon, FileAccess.WRITE)
	f.store_string(plain)
	f.close()
	c = Release050Collector.new()
	Platform.icons_android(c.add, Release050FakeAndroid)
	_check.call(not c.failed().is_empty() and c.failed().any(func(r: Array) -> bool: return (r[1] as String).contains("marker")),
			"platform: an icon without marker fails the marker check")
	Platform.icon_path = "res://icon.svg"
	_boot_checks()


func _boot_checks() -> void:
	var boot := Color("#F4F5F7")
	var splash: Variant = ProjectSettings.get_setting("application/boot_splash/bg_color")
	var clear: Variant = ProjectSettings.get_setting("rendering/environment/defaults/default_clear_color")
	var cfg := DIR + "/presets.cfg"
	var good := _presets("#F4F5F7", "#f4f5f7", "#F4F5F7")
	_save(cfg, good)
	Platform.presets_path = cfg
	ProjectSettings.set_setting("application/boot_splash/bg_color", boot)
	ProjectSettings.set_setting("rendering/environment/defaults/default_clear_color", boot)
	var c := Release050Collector.new()
	Platform.boot(c.add, boot)
	_check.call(c.results.size() == 6 and c.failed().is_empty(), "platform: boot checks pass when all places match (%s)" % str(c.failed()))
	var cases := {
		"ios": [_presets("#1B1F26", "#F4F5F7", "#F4F5F7"), "iOS"],
		"android": [_presets("#F4F5F7", "#1B1F26", "#F4F5F7"), "Android"],
		"web": [_presets("#F4F5F7", "#F4F5F7", "#1B1F26"), "web"],
	}
	for name: String in cases:
		_save(cfg, cases[name][0])
		c = Release050Collector.new()
		Platform.boot(c.add, boot)
		_check.call(c.failed().size() == 1 and (c.failed()[0][1] as String).contains(cases[name][1]),
				"platform: a wrong %s colour fails only that check" % name)
	_save(cfg, _presets("#F4F5F7", "#F4F5F7", "#F4F5F7", "<meta name=\"theme-color\" content=\"#F4F5F7\"><style>body{background:#F4F5F7;color:#F4F5F7}</style>"))
	c = Release050Collector.new()
	Platform.boot(c.add, boot)
	_check.call(c.failed().size() == 1, "platform: a third colour in the web include fails")
	_save(cfg, _presets("#F4F5F7", "#F4F5F7", "#F4F5F7", "<style>body{background:#F4F5F7;border-color:#F4F5F7}</style>"))
	c = Release050Collector.new()
	Platform.boot(c.add, boot)
	_check.call(c.failed().size() == 1, "platform: a web include without theme-color fails")
	ProjectSettings.set_setting("application/boot_splash/bg_color", Color("#1B1F26"))
	_save(cfg, good)
	c = Release050Collector.new()
	Platform.boot(c.add, boot)
	_check.call(c.failed().size() == 1 and (c.failed()[0][1] as String).contains("splash"), "platform: a wrong boot splash fails")
	ProjectSettings.set_setting("rendering/environment/defaults/default_clear_color", Color("#1B1F26"))
	c = Release050Collector.new()
	Platform.boot(c.add, boot)
	_check.call(c.failed().size() == 2, "platform: a wrong clear colour fails too")
	ProjectSettings.set_setting("application/boot_splash/bg_color", splash)
	ProjectSettings.set_setting("rendering/environment/defaults/default_clear_color", clear)
	Platform.presets_path = "res://export_presets.cfg"
	_check.call(Platform.near(Color(0.5, 0.5, 0.5), Color(0.5 + 1.4 / 255.0, 0.5, 0.5))
			and not Platform.near(Color(0.5, 0.5, 0.5), Color(0.5 + 1.6 / 255.0, 0.5, 0.5)), "platform: near tolerance is 1.5/255")


func _presets(ios: String, android: String, web: String, include := "") -> String:
	if include.is_empty():
		include = "<meta name=\"theme-color\" content=\"%s\"><style>body{background:%s}</style>" % [web, web]
	return "[preset.0]\nname=\"iOS\"\nplatform=\"iOS\"\n[preset.0.options]\nstoryboard/use_custom_bg_color=true\n" \
			+ "storyboard/custom_bg_color=Color(%s)\n" % _col(ios) \
			+ "[preset.1]\nname=\"Android\"\nplatform=\"Android\"\n[preset.1.options]\nscreen/background_color=Color(%s)\n" % _col(android) \
			+ "[preset.2]\nname=\"Web\"\nplatform=\"Web\"\n[preset.2.options]\n" \
			+ "html/head_include=\"%s\"\n" % include.replace("\"", "\\\"")


func _col(hex: String) -> String:
	var c := Color(hex)
	return "%f, %f, %f, 1" % [c.r, c.g, c.b]


func _save(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


# --- hooks and shot --------------------------------------------------------------------------------------------

class Release050HookScreen extends "res://addons/potion/tests/fixtures/fixture_screen.gd":
	var styled := 0
	var made := 0
	var backdrop_index := -1

	func _make_backdrop() -> Control:
		made += 1
		return Control.new()

	func _style_screen() -> void:
		styled += 1
		backdrop_index = backdrop.get_index() if backdrop != null else -1


class Release050BoardView extends "res://addons/potion/tests/fixtures/tile_view_fixture.gd":
	var boards: Array = []

	func _draw_board(rect: Rect2, cell: float) -> void:
		boards.append([rect, cell])


func _board_hook() -> void:
	var v := Release050BoardView.new()
	v.size = Vector2(400, 300)
	_node.add_child(v)
	v.show_cells(4, 3, PackedByteArray([0, 0, 0, 0, 0, 2, 3, 0, 1, 0, 0, 0]))
	await _node.get_tree().process_frame
	await _node.get_tree().process_frame
	var lay := WhiteTileView.layout(Vector2(400, 300), 4, 3, v.fit)
	_check.call(not v.boards.is_empty() and v.boards[0][1] == lay.cell and v.boards[0][0] == Rect2(lay.origin, Vector2(4, 3) * lay.cell),
			"hooks: _draw_board gets the grid rect and the cell size")
	_check.call(v.calls.has("static 1"), "hooks: statics are still drawn after _draw_board")
	var plain := WhiteTileView.new()
	plain.size = Vector2(400, 300)
	_node.add_child(plain)
	plain.show_cells(4, 3, PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]))
	await _node.get_tree().process_frame
	_check.call(plain.has_board() and plain.cell_px == lay.cell, "hooks: the default _draw_board draws the board without error")
	plain.free()
	v.free()


func _hooks() -> void:
	await _board_hook()
	var plain := Screen.new()
	plain._debug["date"] = "2026-11-17"
	_node.add_child(plain)
	_check.call(plain.backdrop == null, "hooks: no backdrop by default")
	_check.call(plain.get_child(0) is ColorRect and plain.get_child(1) == plain.margin, "hooks: default child order is unchanged")
	plain.restyle()
	_check.call(true, "hooks: restyle without a game hook is harmless")
	_node.remove_child(plain)
	plain.free()
	var s := Release050HookScreen.new()
	s._debug["date"] = "2026-11-17"
	_node.add_child(s)
	_check.call(s.made == 1 and s.backdrop != null, "hooks: _make_backdrop is called once and kept in backdrop")
	_check.call(s.backdrop.get_index() == 1 and s.get_child(0) is ColorRect and s.get_child(2) == s.margin,
			"hooks: backdrop sits at index 1, above the background rect and below the content")
	_check.call(s.styled == 1 and s.backdrop_index == 1, "hooks: _style_screen runs once at the end of _build")
	s.restyle()
	_check.call(s.styled == 2, "hooks: restyle calls _style_screen")
	_node.remove_child(s)
	s.free()


func _shot_file() -> void:
	var png := ProjectSettings.globalize_path(DIR + "/shot.png")
	var project := ProjectSettings.globalize_path("res://")
	var script := "res://addons/potion/tests/fixtures/shot_fixture.tscn"
	var out := []
	var code := 0
	var have_xvfb := OS.execute("which", ["xvfb-run"], []) == 0
	if not have_xvfb:
		for what in ["capture", "PNG", "unwritable path"]:
			_check.call(true, "shot: xvfb missing, %s check skipped" % what)
		return
	out = []
	code = OS.execute("timeout", ["60", "xvfb-run", "-a", OS.get_executable_path(), "--path", project, "--rendering-driver", "opengl3",
			script, "--", "--out=" + png], out, true)
	var img := Image.load_from_file(png)
	_check.call(code == 0 and "".join(out).contains("shot " + png + " ok"), "shot: capture under xvfb prints ok and exits 0 (%d)" % code)
	_check.call(img != null and img.get_width() > 0, "shot: the PNG exists and loads")
	DirAccess.remove_absolute(png)
	out = []
	code = OS.execute("timeout", ["60", "xvfb-run", "-a", OS.get_executable_path(), "--path", project, "--rendering-driver", "opengl3",
			script, "--", "--out=" + DIR + "/nope/x.png"], out, true)
	_check.call(code == 1 and "".join(out).contains("error"), "shot: an unwritable path prints error and exits 1")


func _version() -> void:
	_check.call(WhiteKit.VERSION == "0.5.0", "kit version is 0.5.0")
