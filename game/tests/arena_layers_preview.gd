extends SceneTree
## Arena depth stack screenshots: a short real battle on each arena (layers, footsteps, zones, vents, markings).
## godot --path . -s res://tests/arena_layers_preview.gd -- <out_prefix> <arena_key> [<arena_key> ...]
## Extra flags per key: "key:omen" (climax sky), "key:final" (Cup Final spotlights), "key:dojo" (range rings).

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	root.size = Vector2i(1280, 720)
	var DBc = load("res://scripts/core/db.gd")
	DBc.ensure()
	var RpgC = load("res://scripts/core/rpg.gd")
	RpgC.ensure()
	var arenas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/arenas.json"))
	var combat: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/combat.json"))
	for spec in args.slice(1):
		var bits: PackedStringArray = String(spec).split(":")
		var key := bits[0]
		var a: Dictionary = {}
		if arenas.has(key):
			a = arenas[key].duplicate()
			a.key = a.img
		else:
			for ca in combat.arenas:
				if ca.key == key:
					a = ca.duplicate()
		if "omen" in bits:
			a.omen = arenas.omen
		if "final" in bits:
			a.final = true
		var me = load("res://scripts/core/shop.gd").PlayerState.new()
		me.board = [RpgC.make("blazejaw", 30, false)]
		var wp = load("res://scripts/core/shop.gd").PlayerState.new()
		wp.board = [RpgC.make("finnip", 30, false)]
		var sim = load("res://scripts/core/battle_sim.gd").new(me, wp, a)
		sim.trainer_battle = true
		sim.resize_arena(1100.0, 605.0)
		var b: Array = a.get("bounds", [])
		if b.size() == 4:
			sim.fit_bounds(Rect2(b[0] * sim.W, b[1] * sim.H, b[2] * sim.W, b[3] * sim.H))
		if "dojo" in bits:
			sim.dojo = "still"
		sim.setup_party(1, 1)
		var av = load("res://scripts/view/arena_view.gd").new()
		av.scale = Vector2(1280.0 / sim.W, 1280.0 / sim.W)
		root.add_child(av)
		av.setup(sim, "you", "foe")
		av.cam_enabled = true
		av.intro = 0.0
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 6500:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s_%s.png" % [args[0], String(spec).replace(":", "_")])
		print("shot ", spec, " zones ", sim.zones.size(), " hp ", sim.side[0].map(func(u): return u.hp), sim.side[1].map(func(u): return u.hp))
		av.queue_free()
		await process_frame
	quit()
