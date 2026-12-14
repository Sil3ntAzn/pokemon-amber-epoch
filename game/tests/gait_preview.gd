extends SceneTree
## Records a short doubles fight as numbered frames, to check each species' gait.
## godot --path . -s res://tests/gait_preview.gd -- <out_prefix> <arena_key> <my1> <my2> <foe1> <foe2> [frames]

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	root.size = Vector2i(960, 540)
	load("res://scripts/core/db.gd").ensure()
	var RpgC = load("res://scripts/core/rpg.gd")
	RpgC.ensure()
	var arenas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/arenas.json"))
	var a: Dictionary = arenas[args[1]].duplicate()
	a.key = a.img if FileAccess.file_exists("res://art/arenas/%s.png" % a.img) else "crown"
	var me = load("res://scripts/core/shop.gd").PlayerState.new()
	me.board = [RpgC.make(args[2], 40, false), RpgC.make(args[3], 40, false)]
	var wp = load("res://scripts/core/shop.gd").PlayerState.new()
	wp.board = [RpgC.make(args[4], 40, false), RpgC.make(args[5], 40, false)]
	var sim = load("res://scripts/core/battle_sim.gd").new(me, wp, a)
	sim.resize_arena(float(DB.COMBAT.adventure_arena.width), float(DB.COMBAT.adventure_arena.height))
	sim.setup_party(2, 2)
	var av = load("res://scripts/view/arena_view.gd").new()
	av.scale = Vector2(960.0 / sim.W, 960.0 / sim.W)
	av.adventure_hud = true
	av.cam_enabled = true
	root.add_child(av)
	av.setup(sim, "you", "foe")
	av.intro = 0.0
	var n := int(args[6]) if args.size() > 6 else 40
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 1200:
		await process_frame
	for i in n:
		var t1 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t1 < 80:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s_%03d.png" % [args[0], i])
	quit()
