extends Node
## Scene of the WhiteShot test: godot <scene> -- --out=<png>


func _ready() -> void:
	var args := WhiteArgs.parse(OS.get_cmdline_user_args())
	var rect := ColorRect.new()
	rect.color = Color(0.2, 0.5, 0.8)
	rect.size = Vector2(64, 64)
	add_child(rect)
	WhiteShot.capture(rect, str(args.get("out", "")), 0.1)
