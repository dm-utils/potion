class_name WhiteShot
extends RefCounted
## Minimal --shot capture (design 16.9): wait, one drawn frame, save the viewport as PNG, quit.


static func capture(node: Node, path: String, delay := 1.5) -> void:
	await node.get_tree().create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	var err := node.get_viewport().get_texture().get_image().save_png(path)
	print("shot %s %s" % [path, "ok" if err == OK else "error %d" % err])
	node.get_tree().quit(0 if err == OK else 1)
