extends RefCounted
## Export preset, icon and boot colour checks shared by the games (design 16.7, 16.13, 16.20). Games preload this
## script from tests/platform_tests.gd and call run_all; check is the game's check callable, so the counts stay in the
## game's run.
##
## app: name (iOS export name, WhiteMarble), bundle_id (iOS bundle id and Android package), label (app name and
## launcher label), aab (Android export path), orientation (handheld orientation), android_icon_keys (launcher icon
## option -> path), include_filter (optional, default "": extra files of the Web, iOS and Android presets).

const AppIcons := preload("res://addons/potion/tools/app_icons.gd")
const TOL := 1.5 / 255.0
const SKIP := "tests/*,tools/*,addons/potion/tests/*,addons/potion/tools/*"
const LAUNCH_MAX := 64
# release route and CI debug build rewrite these lines with sed
const REWRITTEN := ["version/code", "version/name", "package/unique_name", "package/name", "package/signed",
		"gradle_build/use_gradle_build", "gradle_build/export_format"]


static var icon_path := "res://icon.svg" ## tests of the kit point these at fixtures
static var presets_path := "res://export_presets.cfg"
static var ios_icon_dir := "res://export/ios/icons/"
static var gitignore_path := "res://.gitignore"


static func near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) <= TOL and absf(a.g - b.g) <= TOL and absf(a.b - b.b) <= TOL


## Loads presets_path and runs the preset, project, icon and boot checks of a game.
static func run_all(check: Callable, app: Dictionary, icons_ios_script: GDScript, icons_android_script: GDScript,
		boot_color: Color) -> void:
	var cfg := ConfigFile.new()
	check.call(cfg.load(presets_path) == OK, "export_presets.cfg loads")
	presets_web(check, cfg, app)
	presets_ios(check, cfg, app)
	presets_android(check, cfg, app)
	presets_text(check, FileAccess.get_file_as_string(presets_path))
	project(check, app)
	icons_ios(check, icons_ios_script)
	icons_android(check, icons_android_script)
	boot(check, boot_color)


static func sections(cfg: ConfigFile, platform: String) -> Array[String]:
	var out: Array[String] = []
	for s in cfg.get_sections():
		if s.begins_with("preset.") and not s.ends_with(".options") and cfg.get_value(s, "platform", "") == platform:
			out.append(s)
	return out


static func presets_web(check: Callable, cfg: ConfigFile, app: Dictionary) -> void:
	var web := sections(cfg, "Web")
	check.call(web.size() == 1, "web preset exists")
	if web.size() != 1:
		return
	var w := web[0]
	var o := w + ".options"
	check.call(cfg.get_value(w, "name") == "Web" and cfg.get_value(w, "export_path") == "build/web/index.html",
			"web preset name and export path unchanged")
	check.call(cfg.get_value(w, "include_filter") == app.get("include_filter", "")
			and cfg.get_value(w, "exclude_filter") == SKIP, "web preset filters unchanged")
	check.call(cfg.get_value(o, "variant/thread_support") == false and cfg.get_value(o, "html/canvas_resize_policy") == 2
			and cfg.get_value(o, "progressive_web_app/enabled") == false, "web preset options unchanged")


static func presets_ios(check: Callable, cfg: ConfigFile, app: Dictionary) -> void:
	var ios := sections(cfg, "iOS")
	check.call(ios.size() == 1, "exactly one iOS preset")
	var web := sections(cfg, "Web")
	if ios.size() != 1 or web.size() != 1:
		return
	var p := ios[0]
	var o := p + ".options"
	var ipa := "build/ios/%s.ipa" % app.name
	check.call(cfg.get_value(p, "name") == "iOS", "iOS preset is named iOS")
	check.call(cfg.get_value(p, "export_path") == ipa, "iOS export path is " + ipa)
	check.call(cfg.get_value(p, "include_filter") == cfg.get_value(web[0], "include_filter"),
			"iOS include filter equals the web one")
	check.call(cfg.get_value(p, "exclude_filter") == cfg.get_value(web[0], "exclude_filter"),
			"iOS exclude filter equals the web one")
	check.call(cfg.get_value(p, "encrypt_pck") == false, "iOS pck is not encrypted")
	check.call(cfg.get_value(o, "application/bundle_identifier") == app.bundle_id, "bundle id")
	check.call(cfg.get_value(o, "application/targeted_device_family") == 0, "iPhone only")
	check.call(cfg.get_value(o, "application/export_project_only") == true, "export_project_only for the Linux export")
	check.call(cfg.get_value(o, "application/export_method_release") == 0, "release export method is App Store")
	check.call(cfg.get_value(o, "application/code_sign_identity_release") == "Apple Distribution",
			"release signing identity is Apple Distribution")
	check.call(cfg.get_value(o, "application/min_ios_version") == "16.0", "minimum iOS version 16.0")
	check.call(cfg.get_value(o, "application/app_store_team_id") == "", "no team id in git")
	check.call(cfg.get_value(o, "application/short_version") == "", "no hand-written short version in git")
	check.call(cfg.get_value(o, "application/version") == "", "no hand-written build number in git")
	var plist := str(cfg.get_value(o, "application/additional_plist_content", ""))
	check.call(plist.contains("CFBundleLocalizations") and plist.contains("<string>en</string>")
			and plist.contains("<string>nl</string>"), "plist lists the en and nl localizations")
	# Godot 4.7.2 writes this key itself; a second one would make the plist ambiguous
	check.call(not plist.contains("ITSAppUsesNonExemptEncryption"), "plist does not repeat the Godot-written encryption key")
	check.call(cfg.get_value(o, "privacy/tracking_enabled") == false, "tracking off")
	check.call(cfg.get_value(o, "storyboard/use_custom_bg_color") == true, "launch screen uses a custom colour")
	var blank_ok := true
	for key in ["storyboard/custom_image@2x", "storyboard/custom_image@3x"]:
		var img := Image.load_from_file(str(cfg.get_value(o, key, "")))
		blank_ok = blank_ok and img != null and img.get_width() <= LAUNCH_MAX and img.get_height() <= LAUNCH_MAX \
				and _fully_clear(img)
	check.call(blank_ok, "both launch image options point to an existing small transparent file")
	var icons_ok := true
	var count := 0
	var has_1024 := false
	for key in cfg.get_section_keys(o):
		var path := str(cfg.get_value(o, key))
		if not key.begins_with("icons/") or path.is_empty():
			continue
		count += 1
		icons_ok = icons_ok and path.begins_with(ios_icon_dir) and FileAccess.file_exists(path)
		has_1024 = has_1024 or key.ends_with("1024x1024")
	check.call(count > 0 and icons_ok, "every icon option points to an existing file below export/ios/icons")
	check.call(has_1024, "the 1024 icon option is set")


static func presets_android(check: Callable, cfg: ConfigFile, app: Dictionary) -> void:
	var android := sections(cfg, "Android")
	check.call(android.size() == 1, "exactly one Android preset")
	if android.size() != 1:
		return
	var p := android[0]
	var o := p + ".options"
	check.call(cfg.get_value(p, "name") == "Android", "Android preset is named Android")
	check.call(cfg.get_value(p, "runnable") == true, "Android preset is runnable")
	check.call(cfg.get_value(p, "export_path") == app.aab, "Android export path is " + app.aab)
	var others := sections(cfg, "Web") + sections(cfg, "iOS")
	var filters_ok := others.size() == 2 and str(cfg.get_value(p, "exclude_filter")).contains(SKIP)
	for other in others:
		for key in ["export_filter", "include_filter", "exclude_filter"]:
			filters_ok = filters_ok and cfg.get_value(p, key) == cfg.get_value(other, key)
	check.call(filters_ok, "Android filters equal the Web and iOS ones")
	check.call(cfg.get_value(p, "encrypt_pck") == false, "Android pck is not encrypted")
	check.call(cfg.get_value(o, "gradle_build/use_gradle_build") == true, "gradle build")
	check.call(cfg.get_value(o, "gradle_build/export_format") == 1, "export format is AAB")
	check.call(cfg.get_value(o, "gradle_build/target_sdk") == "36", "target SDK 36")
	check.call(cfg.get_value(o, "package/unique_name") == app.bundle_id, "package is " + app.bundle_id)
	check.call(cfg.get_value(o, "package/name") == app.label, "launcher label is " + app.label)
	check.call(cfg.get_value(o, "gradle_build/min_sdk") == "", "min SDK is Godot's default")
	check.call(cfg.get_value(o, "launcher_icons/adaptive_monochrome_432x432") == "", "no themed icon yet")
	check.call(cfg.get_value(o, "package/signed") == false, "Godot does not sign; release job signs")
	check.call(cfg.get_value(o, "architectures/arm64-v8a") == true
			and cfg.get_value(o, "architectures/armeabi-v7a") == true, "arm64 and armv7")
	check.call(cfg.get_value(o, "architectures/x86", false) == false
			and cfg.get_value(o, "architectures/x86_64", false) == false, "no x86 builds")
	check.call(cfg.get_value(o, "version/name") == "", "no hand-written version name in git")
	check.call(cfg.get_value(o, "version/code") == 1, "version code placeholder 1")
	var keystore := false
	for key in cfg.get_section_keys(o):
		keystore = keystore or (key.begins_with("keystore/") and str(cfg.get_value(o, key)) != "")
	check.call(not keystore, "no keystore or password in git")
	# games have no network code; any permission must be a deliberate change
	var granted: Array[String] = []
	for key in cfg.get_section_keys(o):
		if key.begins_with("permissions/") and key != "permissions/custom_permissions" and cfg.get_value(o, key) != false:
			granted.append(key)
	check.call(granted.is_empty(), "no Android permissions, also no internet")
	check.call(PackedStringArray(cfg.get_value(o, "permissions/custom_permissions", [])).is_empty(),
			"no custom Android permissions")
	check.call(cfg.get_value(o, "user_data_backup/allow", false) == false, "no user data backup")
	var icons_ok := true
	var keys: Dictionary = app.android_icon_keys
	for key in keys:
		icons_ok = icons_ok and cfg.get_value(o, key, "") == keys[key] and FileAccess.file_exists(keys[key])
	check.call(icons_ok, "launcher icon options point to the files below export/android/icons")


## text: export_presets.cfg as text; checks a ConfigFile cannot see (duplicate keys, leftovers)
static func presets_text(check: Callable, text: String) -> void:
	var once := true
	for key in REWRITTEN:
		once = once and text.count("\n%s=" % key) == 1
	check.call(once, "every key rewritten by the release route or CI occurs exactly once")
	check.call(not text.contains(".debug\""), "debug package is never committed")
	check.call(not text.contains("com.st33f"), "no com.st33f package left in the presets")


static func project(check: Callable, app: Dictionary) -> void:
	check.call(ProjectSettings.get_setting("application/config/name") == app.label, "app name is " + app.label)
	check.call(ProjectSettings.get_setting("application/config/icon") == icon_path, "project icon is icon.svg")
	check.call(ProjectSettings.get_setting("display/window/handheld/orientation") == app.orientation,
			"handheld orientation (Android and iOS) is %d" % app.orientation)
	var ignore := FileAccess.get_file_as_string(gitignore_path).split("\n")
	check.call(ignore.has("/android/"), ".gitignore keeps the gradle build template out")


static func _fully_clear(img: Image) -> bool:
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.0:
				return false
	return true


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
