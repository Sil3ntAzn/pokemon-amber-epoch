extends SceneTree
## Draws every capture charm at icon and battle size: godot --path . -s res://tests/charm_preview.gd -- <out.png>

class Sheet extends Control:
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 1280, 400), Color("#2a2e44"))
		var ids: Array = Rpg.CAP.charms.keys()
		for i in ids.size():
			var x := 80.0 + i * 140.0
			CharmArt.draw(self, ids[i], Vector2(x, 130), 44.0, 0.0, 1.3)
			CharmArt.draw(self, ids[i], Vector2(x, 290), 11.0, 0.0, 1.3)
			draw_string(ThemeDB.fallback_font, Vector2(x - 55, 345), Rpg.CAP.charms[ids[i]].name, HORIZONTAL_ALIGNMENT_CENTER, 110, 14)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	Rpg.ensure()
	root.size = Vector2i(1280, 400)
	var s := Sheet.new()
	s.size = Vector2(1280, 400)
	root.add_child(s)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
