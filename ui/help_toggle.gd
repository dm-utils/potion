class_name WhiteHelpToggle
extends VBoxContainer
## Inline help (design 16.19): a help button with the rules in wrapped labels below it, hidden until tapped.

signal toggled_open(open: bool)

var button: Button
var line_labels: Array[Label] = []

var _colors := {}
var _dim_from := 3
var _open := false
var _box: VBoxContainer


## Lines at index >= dim_from use colour "dim", the others "text".
static func make(lines: PackedStringArray, colors: Dictionary, dim_from := 3, open := false) -> WhiteHelpToggle:
	var h := WhiteHelpToggle.new()
	h._colors = colors
	h._dim_from = dim_from
	h.add_theme_constant_override("separation", WhiteTheme.SPACING)
	h.button = WhiteUi.button(WhiteText.t("help"), func() -> void: h.set_open(not h._open))
	WhiteArt.style_button(h.button, colors)
	h.add_child(h.button)
	h._box = VBoxContainer.new()
	h.add_child(h._box)
	h.set_lines(lines)
	h._open = open
	h._box.visible = open
	return h


func is_open() -> bool:
	return _open


func set_open(open: bool) -> void:
	if open == _open:
		return
	_open = open
	_box.visible = open
	toggled_open.emit(open)


## Replaces the text, e.g. after a language change; also refreshes the button text.
func set_lines(lines: PackedStringArray) -> void:
	button.text = WhiteText.t("help")
	for l in line_labels:
		_box.remove_child(l)
		l.queue_free()
	line_labels.clear()
	for i in lines.size():
		var l := WhiteUi.label(lines[i], WhiteTheme.FONT_BUTTON,
				WhiteArt.color(_colors, "dim" if i >= _dim_from else "text"))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line_labels.append(l)
		_box.add_child(l)
