extends SceneTree
## Renders frames of the pre-battle intros to PNG for checking: godot --path . -s res://tests/cine_preview.gd -- <out_dir>
var Cinematic

func _init() -> void:
	_run.call_deferred()


func _shot(out: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)


func _run() -> void:
	Cinematic = load("res://scripts/view/cinematic.gd")
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://cine"
	root.size = Vector2i(1280, 720)
	var ui := Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(ui)
	var bg := TextureRect.new()
	var img := Image.load_from_file(out + "/bg.png")
	if img:
		bg.texture = ImageTexture.create_from_image(img)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	ui.add_child(bg)
	await process_frame
	for spec in [["showdown", [0.3, 0.55, 0.9, 1.8, 2.8]], ["villain", [0.3, 0.9, 1.45, 1.7, 2.3]]]:
		var sig: Signal
		if spec[0] == "showdown":
			sig = Cinematic.showdown(ui, "Warden Ezra", "Warden · Sprout Badge", root.get_node("Data").showdown_tex("ezra", "Warden Ezra"), root.get_node("Data").showdown_tex("player_a", "you"), Color("#3f9e4e"), "Kai")
		else:
			sig = Cinematic.villain(ui)
		var c: Control = ui.get_child(ui.get_child_count() - 1)
		c.set_process(false)
		for tt in spec[1]:
			c.t = tt
			c.queue_redraw()
			await process_frame
			await _shot("%s/%s_%.2f.png" % [out, spec[0], tt])
		c.queue_free()
		await process_frame
	quit()
