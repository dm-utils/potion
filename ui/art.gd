class_name WhiteArt
extends RefCounted
## Art helpers shared by the games (design 16.11): depth, badge, buttons, contrast, gradients. Static only;
## colors is the active theme's colour table.

const DEPTH := 0.06 ## side face, in cells (16.4)
const SHADOW_DY := 0.05 ## in cells
const LIFT := 0.04 ## in cells

static var _bold: FontVariation


static func color(colors: Dictionary, key: String) -> Color:
	if not colors.has(key):
		push_error("art: no colour %s" % key)
		return Color.MAGENTA
	return colors[key]


## Shadow and side face for a rounded piece in rect (16.4); returns the top-face rect to draw on.
static func draw_depth(ci: CanvasItem, rect: Rect2, radius: float, cell: float, lifted: bool, colors: Dictionary,
		side_key := "side", shadow_key := "shadow", alpha := 1.0) -> Rect2:
	var t := rect.size.x * DEPTH
	var lift := cell * LIFT if lifted else 0.0
	var top := top_rect(rect, cell, lifted)
	var body := Rect2(top.position, top.size + Vector2(0, t))
	var dy := cell * SHADOW_DY * (2.0 if lifted else 1.0) + lift
	var sh := color(colors, shadow_key)
	sh.a *= alpha
	var soft := sh
	soft.a *= 0.5
	var cast := Rect2(body.position + Vector2(0, dy), body.size)
	_rrect(ci, cast.grow(body.size.x * 0.015), radius * 1.3, soft)
	_rrect(ci, cast, radius, sh)
	if colors.has("outline"):
		# dark outline: piece against the floor at least 3:1 (16.6)
		var line: Color = colors.outline
		line.a *= alpha
		_rrect(ci, body.grow(maxf(1.5, cell * 0.015)), radius + 1.5, line)
	var side := color(colors, side_key)
	side.a *= alpha
	_rrect(ci, Rect2(top.position + Vector2(0, t), top.size), radius, side)
	return top


## Square top face of a piece in rect: narrower by the side face, up by the lift.
static func top_rect(rect: Rect2, cell: float, lifted: bool) -> Rect2:
	var t := rect.size.x * DEPTH
	var lift := cell * LIFT if lifted else 0.0
	return Rect2(rect.position + Vector2(t / 2.0, -lift), Vector2(rect.size.x - t, rect.size.x - t))


static func _rrect(ci: CanvasItem, r: Rect2, radius: float, col: Color) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = col
	box.set_corner_radius_all(int(radius))
	box.anti_aliasing = true
	ci.draw_style_box(box, r)


## Numbers option (16.6): value as a numeral in a badge at the bottom-right of the top face.
static func draw_badge(ci: CanvasItem, rect: Rect2, value: int, cell: float, colors: Dictionary,
		alpha := 1.0) -> void:
	var r := cell * 0.18
	var c := rect.end - Vector2(r, r) - Vector2(cell, cell) * 0.02
	var bg := color(colors, "badge")
	bg.a *= alpha
	ci.draw_circle(c, r, bg)
	var fg := color(colors, "badge_text")
	fg.a *= alpha
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = ThemeDB.fallback_font
		_bold.variation_embolden = 0.9
	var fs := int(cell * 0.26)
	var txt := str(value)
	var w := _bold.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var asc := _bold.get_ascent(fs) - _bold.get_descent(fs)
	ci.draw_string(_bold, c + Vector2(-w / 2.0, asc / 2.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, fg)


## Style boxes and font colours from the theme; button_hover, button_edge and button_pressed_text are optional.
static func style_button(b: Button, colors: Dictionary) -> void:
	var base := color(colors, "button")
	var pressed := color(colors, "button_pressed")
	var text := color(colors, "button_text")
	var pressed_text: Color = colors.get("button_pressed_text", text)
	var edge: Variant = colors.get("button_edge")
	var side: Color = colors.get("side", base.darkened(0.3))
	var states := {"normal": base, "hover": colors.get("button_hover", Color.WHITE), "pressed": pressed,
		"hover_pressed": pressed, "disabled": base.darkened(0.18)}
	for state in states:
		var box := StyleBoxFlat.new()
		box.bg_color = states[state]
		box.set_corner_radius_all(WhiteTheme.BUTTON_RADIUS / 2)
		if edge != null:
			box.set_border_width_all(2)
			box.border_color = edge if state != "disabled" else side
		box.shadow_color = side if state != "disabled" else Color(0, 0, 0, 0.2)
		box.shadow_size = 1
		box.shadow_offset = Vector2(0, 5)
		box.content_margin_left = WhiteTheme.BUTTON_PADDING
		box.content_margin_right = WhiteTheme.BUTTON_PADDING
		b.add_theme_stylebox_override(state, box)
	b.add_theme_color_override("font_color", text)
	b.add_theme_color_override("font_hover_color", text)
	b.add_theme_color_override("font_pressed_color", pressed_text)
	b.add_theme_color_override("font_hover_pressed_color", pressed_text)
	b.add_theme_color_override("font_focus_color", text)
	b.add_theme_color_override("font_disabled_color", text.lerp(side, 0.55))


static func style_label(l: Label, colors: Dictionary, key: String) -> void:
	l.add_theme_color_override("font_color", color(colors, key))


## WCAG 2.2 contrast ratio, alpha ignored.
static func contrast(a: Color, b: Color) -> float:
	var la := _luminance(a)
	var lb := _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _luminance(c: Color) -> float:
	return 0.2126 * _lin(c.r) + 0.7152 * _lin(c.g) + 0.0722 * _lin(c.b)


static func _lin(v: float) -> float:
	return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)


## Size in base units of an SVG texture imported at import_scale.
static func base_size(t: Texture2D, import_scale := 3.0) -> Vector2:
	return Vector2(t.get_size()) / import_scale


## Vertical gradient in rect, optionally with rounded corners.
static func vgradient(ci: CanvasItem, rect: Rect2, top: Color, bottom: Color, radius := 0.0) -> void:
	var pts := PackedVector2Array()
	var r := minf(radius, minf(rect.size.x, rect.size.y) / 2.0)
	if r <= 0.0:
		pts = PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end,
				Vector2(rect.position.x, rect.end.y)])
	else:
		var seg := 8
		var corners := [
			[Vector2(rect.end.x - r, rect.position.y + r), -PI / 2.0],
			[Vector2(rect.end.x - r, rect.end.y - r), 0.0],
			[Vector2(rect.position.x + r, rect.end.y - r), PI / 2.0],
			[Vector2(rect.position.x + r, rect.position.y + r), PI],
		]
		for corner in corners:
			for i in seg + 1:
				var a: float = corner[1] + (PI / 2.0) * i / seg
				pts.append((corner[0] as Vector2) + Vector2(cos(a), sin(a)) * r)
	var cols := PackedColorArray()
	for p in pts:
		cols.append(top.lerp(bottom, clampf((p.y - rect.position.y) / maxf(rect.size.y, 0.001), 0.0, 1.0)))
	ci.draw_polygon(pts, cols)
