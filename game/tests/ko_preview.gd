extends SceneTree
## Adventure-style battle: saves a normal frame, then the knockout impact frame and the punch-in.
## godot --path . -s res://tests/ko_preview.gd -- <out_prefix> <arena_key> <my_id> <foe_id>

func _init() -> void:
	_run.call_deferred()


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	root.size = Vector2i(1280, 720)
	load("res://scripts/core/db.gd").ensure()
	var RpgC = load("res://scripts/core/rpg.gd")
	RpgC.ensure()
	var arenas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/arenas.json"))
	var a: Dictionary = arenas[args[1]].duplicate()
	a.key = a.img if FileAccess.file_exists("res://art/arenas/%s.png" % a.img) else "crown"
	var me = load("res://scripts/core/shop.gd").PlayerState.new()
	me.board = [RpgC.make(args[2], 60, false)]
	var wp = load("res://scripts/core/shop.gd").PlayerState.new()
	wp.board = [RpgC.make(args[3], 8, false)]
	var sim = load("res://scripts/core/battle_sim.gd").new(me, wp, a)
	sim.wild = true
	sim.resize_arena(float(DB.COMBAT.adventure_arena.width), float(DB.COMBAT.adventure_arena.height))
	sim.setup_party(1, 1)
	var av = load("res://scripts/view/arena_view.gd").new()
	av.scale = Vector2(1280.0 / sim.W, 1280.0 / sim.W)
	av.adventure_hud = true
	av.cam_enabled = true
	root.add_child(av)
	av.setup(sim, "you", "wild")
	av.intro = 0.0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 1500:
		await process_frame
	await _shot(args[0] + "_fight.png")
	while av.impact.is_empty() and Time.get_ticks_msec() - t0 < 30000:
		await process_frame
	await process_frame
	await _shot(args[0] + "_impact.png")
	while float(av.impact.get("t", 0.0)) < float(av.impact.get("dur", 0.0)) + 0.25:
		await process_frame
	await _shot(args[0] + "_punch.png")
	quit()
