extends SceneTree
## Normal vs shiny contact sheet: godot --path . -s res://tests/shiny_preview.gd -- <out.png> id id ...

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var data = root.get_node("/root/Data")
	var ids := a.slice(1)
	var cell := 96
	var sheet := Image.create(cell * 2 * 6, cell * int(ceil(ids.size() / 6.0)), false, Image.FORMAT_RGBA8)
	sheet.fill(Color("#2a3050"))
	for i in ids.size():
		for v in 2:
			var t: Texture2D = data.sheet(ids[i], "idle", "shiny" if v == 1 else "")
			var im: Image = t.get_image().duplicate()
			im.decompress()
			im.convert(Image.FORMAT_RGBA8)
			var h := im.get_height()
			var fr := im.get_region(Rect2i(0, 0, h, h))
			fr.resize(cell, cell, Image.INTERPOLATE_NEAREST)
			sheet.blend_rect(fr, Rect2i(0, 0, cell, cell), Vector2i((i % 6) * cell * 2 + v * cell, (i / 6) * cell))
		print(ids[i], " -> ", data.shiny_scheme(ids[i]))
	sheet.save_png(a[0])
	quit()
