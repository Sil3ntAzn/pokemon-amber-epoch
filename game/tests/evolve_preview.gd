extends SceneTree
## Renders frames of the evolution sequence: godot --path . -s res://tests/evolve_preview.gd -- <out_dir>

func _init() -> void:
	_run.call_deferred()


func _tex(cid: String) -> Texture2D:
	var tex: Texture2D = root.get_node("Data").sheet(cid, "idle")
	var at := AtlasTexture.new()
	at.atlas = tex
	at.region = Rect2(0, 0, tex.get_height(), tex.get_height())
	return at


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1280, 720)
	var fx = load("res://scripts/view/evolve_fx.gd").new()
	fx.old_tex = _tex("rexlet")
	fx.new_tex = _tex("blazejaw")
	fx.accent = Color("#ffb060")
	root.add_child(fx)
	fx.set_process(false)
	for tt in [0.4, 1.2, 2.3, 4.0, 5.9, 6.25, 6.6, 7.4]:
		while fx.t < tt:
			fx._process(1.0 / 60.0)
		fx.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/evo_%.2f.png" % [out, tt])
	quit()
