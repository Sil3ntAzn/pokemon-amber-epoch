extends SceneTree
## Contact sheet of every outfit on both looks: godot --path . -s res://tests/outfit_preview.gd -- <out.png>

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var data = root.get_node("/root/Data")
	data.set_outfit("player_a", "classic")
	var ids: Array = data.OUTFITS.outfits.keys()
	var sheet := Image.create(ids.size() * 70, 2 * 3 * 60 + 10, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("#2a3050"))
	for li in 2:
		var look: String = ["player_a", "player_b"][li]
		for i in ids.size():
			data.set_outfit(look, ids[i])
			for vi in 3:
				var t: Texture2D = data.world_tex("%s_%s" % [look, ["down", "side", "up"][vi]])
				if t:
					var im := t.get_image()
					im.decompress()
					im.convert(Image.FORMAT_RGBA8)
					sheet.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(i * 70 + 4 + vi * 20 - 10, (li * 3 + vi) * 60 + 4))
	sheet.save_png(out)
	print("outfits: ", ids)
	quit()
