extends SceneTree
## Renders a grand-arena battle frame: godot --path . -s res://tests/epic_preview.gd -- <out.png> <arena_key> <foe_id>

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
	var a: Dictionary = arenas[args[1]].duplicate()
	a.key = a.img if FileAccess.file_exists("res://art/arenas/%s.png" % a.img) else "crown"
	var me = load("res://scripts/core/shop.gd").PlayerState.new()
	me.board = [RpgC.make(args[3] if args.size() > 3 else "cinderkit", 40, false)]
	var wp = load("res://scripts/core/shop.gd").PlayerState.new()
	wp.board = [RpgC.make(args[2], 50, false)]
	var sim = load("res://scripts/core/battle_sim.gd").new(me, wp, a)
	sim.wild = true
	sim.setup_party(1, 1)
	var av = load("res://scripts/view/arena_view.gd").new()
	av.scale = Vector2(1280.0 / sim.W, 1280.0 / sim.W)
	root.add_child(av)
	av.setup(sim, "you", "wild")
	av.epic = a.get("epic", {})
	av.intro = 0.0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2500:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[0])
	quit()
