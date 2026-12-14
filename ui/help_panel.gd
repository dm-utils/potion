class_name WhiteHelpPanel
extends PanelContainer
## Help panel (design 16.19): the rules of a game in a panel that slides up over a dimmer, with a close button. Looks
## and behaves like WhiteOptionsPanel; the game owns the text and stores help-seen on closed.

signal closed()

const SLIDE_TIME := 0.25
const MAX_WIDTH := 560.0
const DIM_ALPHA := 0.4

var dimmer: ColorRect
var title_label: Label
var line_labels: Array[Label] = []
var close_btn: Button
## Running slide, null when motion is off or the slide is done
var tween: Tween
## Centred place the panel slides to
var end_position := Vector2.ZERO

var _motion := true
var _closing := false
var _col: VBoxContainer


## Adds the panel and its dimmer to parent; returns the panel already open in parent when there is one. Lines at
## index >= dim_from use colour "dim", the others "text". motion false: no slide.
static func open(parent: Control, title: String, lines: PackedStringArray, colors: Dictionary, dim_from := 3,
		motion := true) -> WhiteHelpPanel:
	for c in parent.get_children():
		if c is WhiteHelpPanel and not c._closing:
			return c
	var p := WhiteHelpPanel.new()
	p._motion = motion
	p._build(title, lines, colors, dim_from)
	p.dimmer = ColorRect.new()
	p.dimmer.color = Color(0, 0, 0, DIM_ALPHA)
	p.dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	p.dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(p.dimmer)
	parent.add_child(p)
	p._fit()
	var vp := parent.size if parent.size.x > 0.0 and parent.size.y > 0.0 else parent.get_viewport_rect().size
	p.end_position = ((vp - p.size) / 2.0).round()
	p.close_btn.grab_focus()
	if motion:
		p.position = Vector2(p.end_position.x, vp.y)
		p.dimmer.color.a = 0.0
		p.tween = p.create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		p.tween.tween_property(p, "position", p.end_position, SLIDE_TIME)
		p.tween.tween_property(p.dimmer, "color:a", DIM_ALPHA, SLIDE_TIME)
	else:
		p.position = p.end_position
	return p


func _build(title: String, lines: PackedStringArray, colors: Dictionary, dim_from: int) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = WhiteArt.color(colors, "panel")
	box.set_corner_radius_all(WhiteTheme.BUTTON_RADIUS)
	box.set_border_width_all(6)
	box.border_color = WhiteArt.color(colors, "frame")
	box.shadow_color = WhiteArt.color(colors, "shadow")
	box.shadow_size = 12
	box.set_content_margin_all(24)
	add_theme_stylebox_override("panel", box)
	_col = VBoxContainer.new()
	_col.add_theme_constant_override("separation", WhiteTheme.SPACING)
	_col.custom_minimum_size.x = MAX_WIDTH - 48.0
	add_child(_col)
	title_label = WhiteUi.label(title, WhiteTheme.FONT_BUTTON, WhiteArt.color(colors, "text"))
	_col.add_child(title_label)
	for i in lines.size():
		var l := WhiteUi.label(lines[i], WhiteTheme.FONT_BUTTON, WhiteArt.color(colors, "dim" if i >= dim_from else "text"))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line_labels.append(l)
		_col.add_child(l)
	close_btn = WhiteUi.button(WhiteText.t("close"), close)
	close_btn.focus_mode = Control.FOCUS_ALL
	WhiteArt.style_button(close_btn, colors)
	_col.add_child(close_btn)


# wrapping labels measure at width 0 until their containers sort (deferred); sort now so size and slide target are final
func _fit() -> void:
	reset_size()
	notification(NOTIFICATION_SORT_CHILDREN)
	_col.notification(NOTIFICATION_SORT_CHILDREN)
	for l in line_labels:
		l.update_minimum_size()
	reset_size()


## Slides out (at once without motion), then frees panel and dimmer; emits closed once, also when called again or
## during the slide in.
func close() -> void:
	if _closing:
		return
	_closing = true
	closed.emit()
	if tween != null:
		tween.kill()
		tween = null
	if not _motion or not is_inside_tree():
		_free()
		return
	var vp := get_parent_area_size()
	tween = create_tween().set_parallel().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(self, "position:y", vp.y, SLIDE_TIME)
	tween.tween_property(dimmer, "color:a", 0.0, SLIDE_TIME)
	tween.chain().tween_callback(_free)


func _free() -> void:
	queue_free()


# dimmer is a sibling: a game that frees the panel w/o close() must not keep a dark, input-blocking screen
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and dimmer != null and is_instance_valid(dimmer):
		dimmer.queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	if event.is_action_pressed("ui_cancel"):
		close()
	get_viewport().set_input_as_handled()
