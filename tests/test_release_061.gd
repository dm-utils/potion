extends RefCounted
## Release 0.6.1: help panel sized after its wrapping lines are laid out (design 16.19; Press pilot, ticket white#00018)

const COLORS := {"panel": Color("EEEEEE"), "frame": Color("333333"), "shadow": Color(0, 0, 0, 0.3),
		"button": Color.WHITE, "button_pressed": Color.BLACK, "button_text": Color.BLACK, "text": Color("111111"),
		"dim": Color("888888")}
# three rule lines as long as Press's, each wraps over several rows at 560 wide
const LINES := [
	"Press the tiles in the right order: every press flips the tile and its neighbours, and the board is solved"
			+ " when every tile shows the same colour.",
	"A tile with a dot flips the whole row and column at once, so plan the presses that use it before the plain"
			+ " ones around it.",
	"The counter shows the presses left for par; finish under par for a star, and undo as often as you like"
			+ " without losing it.",
]

var _check: Callable
var _node: Node


func run(check: Callable, node: Node) -> void:
	_check = check
	_node = node
	WhiteText.lang = "nl"
	await _fits(false)
	await _fits(true)
	var v := Array(WhiteKit.VERSION.split(".")).map(func(p: String) -> int: return int(p))
	_check.call(v[0] > 0 or v[1] > 6 or (v[1] == 6 and v[2] >= 1), "kit version is 0.6.1 or later (%s)" % WhiteKit.VERSION)


func _fits(motion: bool) -> void:
	var tag := "help panel long lines, motion %s" % ("on" if motion else "off")
	var host := Control.new()
	host.size = Vector2(720, 1280)
	_node.add_child(host)
	var p := WhiteHelpPanel.open(host, "Uitleg", PackedStringArray(LINES), COLORS, 3, motion)
	var opened := p.size
	_check.call(p.size.y <= host.size.y and p.size.x <= WhiteHelpPanel.MAX_WIDTH,
			"%s: fits the host (%s)" % [tag, p.size])
	var place := Rect2(p.end_position, p.size)
	_check.call(Rect2(Vector2.ZERO, host.size).encloses(place), "%s: end place inside the host (%s)" % [tag, place])
	if motion:
		await _node.get_tree().create_timer(WhiteHelpPanel.SLIDE_TIME + 0.1).timeout
	else:
		await _node.get_tree().process_frame
	_check.call(p.size.is_equal_approx(opened) and p.position.is_equal_approx(p.end_position),
			"%s: same size and place after layout (%s, %s)" % [tag, p.size, p.position])
	var btn := p.close_btn.get_global_rect()
	_check.call(_node.get_viewport().get_visible_rect().encloses(btn) and btn.size.y > 0.0,
			"%s: close button inside the viewport (%s)" % [tag, btn])
	host.queue_free()
