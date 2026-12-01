extends RefCounted
## Icon and boot colour checks shared by the games (design 16.7, 16.13). Games preload this script from their
## ios_tests and android_tests; check is the game's check callable, so the counts stay in the game's run.

const AppIcons := preload("res://addons/potion/tools/app_icons.gd")
const TOL := 1.5 / 255.0


static var icon_path := "res://icon.svg" ## tests of the kit point these at fixtures
static var presets_path := "res://export_presets.cfg"


static func near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) <= TOL and absf(a.g - b.g) <= TOL and absf(a.b - b.b) <= TOL


## icons_script: tools/ios_icons.gd with SIZES, DIR, BLANK, BLANK_SIZE and static render(n).
static func icons_ios(check: Callable, icons_script: GDScript) -> void:
	var svg := FileAccess.get_file_as_string(icon_path)
	var dir := str(icons_script.DIR)
	var all_ok := true
	for n: int in icons_script.SIZES:
		var img := Image.load_from_file("%s/icon_%d.png" % [dir, n])
		var ok := img != null and img.get_width() == n and img.get_height() == n \
				and img.get_format() == Image.FORMAT_RGB8 and img.detect_alpha() == Image.ALPHA_NONE
		if ok:
			ok = img.get_data() == icons_script.render(n).get_data()
		if not ok:
			print("iOS icon %d is not an opaque RGB8 n x n square equal to render(n)" % n)
		all_ok = all_ok and ok
	check.call(all_ok, "every iOS icon exists, is opaque RGB8 n x n and equals render(n) of icon.svg")
	check.call(AppIcons.opaque(svg, 128) and AppIcons.opaque(svg, 1024), "icon.svg is opaque at 128 and 1024")
	var blank := Image.load_from_file(str(icons_script.BLANK))
	var size := int(icons_script.BLANK_SIZE)
	var clear := blank != null and blank.get_width() <= size and blank.get_height() <= size
	if clear:
		blank.convert(Image.FORMAT_RGBA8)
		var data := blank.get_data()
		for i in range(3, data.size(), 4):
			clear = clear and data[i] == 0
	check.call(clear, "blank launch image is small and fully transparent")


## android_script: tools/android_icons.gd with MAIN, FOREGROUND, BACKGROUND (paths) and static main_icon(),
## foreground(), background().
static func icons_android(check: Callable, android_script: GDScript) -> void:
	var svg := FileAccess.get_file_as_string(icon_path)
	var main := Image.load_from_file(str(android_script.MAIN))
	check.call(main != null and main.get_size() == Vector2i(192, 192) and main.detect_alpha() == Image.ALPHA_NONE
			and main.get_data() == android_script.main_icon().get_data(), "main icon is an opaque 192 square, up to date")
	var fg := Image.load_from_file(str(android_script.FOREGROUND))
	var size := Vector2i(AppIcons.ADAPTIVE, AppIcons.ADAPTIVE)
	check.call(fg != null and fg.get_size() == size and fg.detect_alpha() != Image.ALPHA_NONE
			and fg.get_data() == android_script.foreground().get_data(),
			"adaptive foreground is 432 with alpha, up to date")
	var bg := Image.load_from_file(str(android_script.BACKGROUND))
	check.call(bg != null and bg.get_size() == size and bg.detect_alpha() == Image.ALPHA_NONE
			and bg.get_data() == android_script.background().get_data(), "adaptive background is an opaque 432 square, up to date")
	var l := AppIcons.layers(svg)
	check.call(svg.count(AppIcons.MARKER) == 1 and not l.is_empty(), "icon.svg has the foreground marker exactly once")
	check.call(not l.is_empty() and AppIcons.opaque(l.background, 128), "background layer renders opaque at 128")
	var has_clear := false
	if not l.is_empty():
		var img := Image.new()
		img.load_svg_from_string(l.foreground, 1.0)
		img.convert(Image.FORMAT_RGBA8)
		var data := img.get_data()
		for i in range(3, data.size(), 4):
			if data[i] == 0:
				has_clear = true
				break
	check.call(has_clear, "foreground layer rendered at 128 has a transparent pixel")
	if fg != null:
		check.call(AppIcons.reach(fg) <= AppIcons.SAFE / 2.0, "foreground stays inside the 264 px safe circle")
		var drawn := 0
		var data := fg.get_data()
		for i in range(3, data.size(), 4):
			if data[i] > 12:
				drawn += 1
		check.call(drawn > 200, "foreground draws the motif (%d visible pixels)" % drawn)
	else:
		check.call(false, "foreground stays inside the 264 px safe circle")
		check.call(false, "foreground draws the motif")


## boot: key `boot` of the default theme. Compares project, iOS, Android and Web settings (16.13).
static func boot(check: Callable, boot_color: Color) -> void:
	var splash: Variant = ProjectSettings.get_setting("application/boot_splash/bg_color")
	var clear: Variant = ProjectSettings.get_setting("rendering/environment/defaults/default_clear_color")
	check.call(splash is Color and near(splash, boot_color), "boot splash colour equals boot")
	check.call(clear is Color and near(clear, boot_color), "default clear colour equals boot")
	var cfg := ConfigFile.new()
	check.call(cfg.load(presets_path) == OK, "export_presets.cfg loads for the boot checks")
	var ios_ok := false
	var android_ok := true
	var web_ok := false
	for s in cfg.get_sections():
		if not s.begins_with("preset.") or s.ends_with(".options"):
			continue
		var o := s + ".options"
		match str(cfg.get_value(s, "platform", "")):
			"iOS":
				var col: Variant = cfg.get_value(o, "storyboard/custom_bg_color")
				ios_ok = cfg.get_value(o, "storyboard/use_custom_bg_color", false) == true \
						and col is Color and near(col, boot_color)
			"Android":
				if cfg.has_section_key(o, "screen/background_color"):
					var col: Variant = cfg.get_value(o, "screen/background_color")
					android_ok = android_ok and col is Color and near(col, boot_color)
			"Web":
				web_ok = _web_include_ok(str(cfg.get_value(o, "html/head_include", "")), boot_color)
	check.call(ios_ok, "iOS launch screen colour equals boot")
	check.call(android_ok, "Android background colour equals boot")
	check.call(web_ok, "web head include has theme-color and body background, both equal to boot")


static func _web_include_ok(text: String, boot_color: Color) -> bool:
	var found := RegEx.create_from_string("#[0-9A-Fa-f]{6}(?![0-9A-Fa-f])").search_all(text)
	if found.size() != 2 or not text.contains("theme-color"):
		return false
	for m in found:
		if not near(Color(m.get_string()), boot_color):
			return false
	return true
