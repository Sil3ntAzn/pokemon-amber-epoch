extends SceneTree
## Records the catch sequence as frames: godot --path . -s res://tests/catch_preview.gd -- <out_dir> [free]

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var free := OS.get_cmdline_user_args().size() > 1
	root.size = Vector2i(1280, 720)
	var DBc = load("res://scripts/core/db.gd")
	DBc.ensure()
	var RpgC = load("res://scripts/core/rpg.gd")
	RpgC.ensure()
	var me = load("res://scripts/core/shop.gd").PlayerState.new()
	me.board = [RpgC.make("cinderkit", 12, false)]
	var wp = load("res://scripts/core/shop.gd").PlayerState.new()
	wp.board = [RpgC.make("sproutling", 8, false)]
	var sim = load("res://scripts/core/battle_sim.gd").new(me, wp, DBc.COMBAT.arenas[0])
	sim.wild = true
	sim.hold_back = true
	sim.setup_party(1, 1)
	var av = load("res://scripts/view/arena_view.gd").new()
	root.add_child(av)
	av.setup(sim, "you", "wild")
	av.intro = 0.0
	for i in 20:
		await process_frame
	sim.throw_charm("lure_charm" if not free else "gilded_charm")
	var w = sim.wild_unit()
	w.invuln = 0.0
	var n := 0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 6500:
		if not sim.tether.is_empty():
			sim.tether.chance = 0.0 if free else 1.0
			if free and sim.tether.i >= 1:
				pass
		await RenderingServer.frame_post_draw
		if n % 6 == 0:
			root.get_texture().get_image().save_png("%s/f%03d.png" % [out, n / 6])
		n += 1
	quit()
