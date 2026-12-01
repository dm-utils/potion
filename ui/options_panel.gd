class_name WhiteOptionsPanel
extends PanelContainer
## Options panel (design 16.5): theme (two or more themes), numbers and motion (when in state), close. A dimmer behind
## it blocks the board; keys stay in the panel while it is open. The game applies and stores the changes.

signal changed(key: String, value: Variant)
signal closed()

var dimmer: ColorRect
var theme_btn: Button
var numbers_btn: Button
var motion_btn: Button
var close_btn: Button

var _themes := PackedStringArray()
var _theme := ""
var _numbers := false
var _motion := true
var _theme_name := Callable()


## state: themes, theme, optional numbers and motion. The panel and its dimmer are added to parent.
static func open(parent: Control, state: Dictionary, colors: Dictionary, theme_name: Callable) -> WhiteOptionsPanel:
	var p := WhiteOptionsPanel.new()
	p._setup(state, colors, theme_name)
	p.dimmer = ColorRect.new()
	p.dimmer.color = Color(0, 0, 0, 0.4)
	p.dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	p.dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(p.dimmer)
	parent.add_child(p)
	p._texts()
	p.reset_size()
	var vp := parent.size if parent.size.x > 0.0 and parent.size.y > 0.0 else parent.get_viewport_rect().size
	p.position = ((vp - p.size) / 2.0).round()
	(p.theme_btn if p.theme_btn.visible else p.close_btn if not p.numbers_btn.visible else p.numbers_btn).grab_focus()
	return p


func _setup(state: Dictionary, colors: Dictionary, theme_name: Callable) -> void:
	_themes = state.get("themes", PackedStringArray())
	_theme = str(state.get("theme", ""))
	_theme_name = theme_name
	var box := StyleBoxFlat.new()
	box.bg_color = WhiteArt.color(colors, "panel")
	box.set_corner_radius_all(WhiteTheme.BUTTON_RADIUS)
	box.set_border_width_all(6)
	box.border_color = WhiteArt.color(colors, "frame")
	box.shadow_color = WhiteArt.color(colors, "shadow")
	box.shadow_size = 12
	box.set_content_margin_all(24)
	add_theme_stylebox_override("panel", box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", WhiteTheme.SPACING)
	add_child(col)
	theme_btn = WhiteUi.button("", _next_theme)
	numbers_btn = WhiteUi.button("", _toggle_numbers)
	motion_btn = WhiteUi.button("", _toggle_motion)
	close_btn = WhiteUi.button("", close)
	for b in [theme_btn, numbers_btn, motion_btn, close_btn]:
		b.focus_mode = Control.FOCUS_ALL
		b.custom_minimum_size.x = 360
		WhiteArt.style_button(b, colors)
		col.add_child(b)
	theme_btn.visible = _themes.size() > 1
	numbers_btn.visible = state.has("numbers")
	motion_btn.visible = state.has("motion")
	_numbers = bool(state.get("numbers", false))
	_motion = bool(state.get("motion", true))


func close() -> void:
	closed.emit()
	if dimmer != null and is_instance_valid(dimmer):
		dimmer.queue_free()
	queue_free()


func _texts() -> void:
	if theme_btn.visible:
		theme_btn.text = str(WhiteText.t("theme")) % str(_theme_name.call(_theme))
	numbers_btn.text = WhiteText.t("numbers_on" if _numbers else "numbers_off")
	motion_btn.text = WhiteText.t("motion_on" if _motion else "motion_off")
	close_btn.text = WhiteText.t("close")


func _next_theme() -> void:
	_theme = _themes[(_themes.find(_theme) + 1) % _themes.size()]
	_texts()
	changed.emit("theme", _theme)


func _toggle_numbers() -> void:
	_numbers = not _numbers
	_texts()
	changed.emit("numbers", _numbers)


func _toggle_motion() -> void:
	_motion = not _motion
	_texts()
	changed.emit("motion", _motion)


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	if event.is_action_pressed("ui_cancel"):
		close()
	get_viewport().set_input_as_handled()
