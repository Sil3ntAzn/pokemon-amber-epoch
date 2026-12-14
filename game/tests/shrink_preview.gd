extends SceneTree
## Renders a battle with the closing field part-way in: godot --path . -s res://tests/shrink_preview.gd -- <out.png>

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	root.size = Vector2i(1280, 720)
	load("res://scripts/core/db.gd").ensure()
	var RpgC = load("res://scripts/core/rpg.gd")
	RpgC.ensure()
	var arenas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/arenas.json"))
	var a: Dictionary = arenas["town_square"].duplicate()
	a.key = a.img if FileAccess.file_exists("res://art/arenas/%s.png" % a.img) else "crown"
	var me = load("res://scripts/core/shop.gd").PlayerState.new()
	me.board = [RpgC.make("ambrix", 40, false), RpgC.make("cindrix", 40, false)]
	var wp = load("res://scripts/core/shop.gd").PlayerState.new()
	wp.board = [RpgC.make("marinix", 40, false), RpgC.make("verdrix", 40, false)]
	var sim = load("res://scripts/core/battle_sim.gd").new(me, wp, a)
	sim.trainer_battle = true
	sim.resize_arena(float(DB.COMBAT.adventure_arena.width), float(DB.COMBAT.adventure_arena.height))
	sim.setup_party(2, 2)
	sim.enable_shrink()
	sim.shrink.start = 0.5
	sim.shrink.duration = 3.0
	var av = load("res://scripts/view/arena_view.gd").new()
	av.scale = Vector2(1280.0 / sim.W, 1280.0 / sim.W)
	av.adventure_hud = true
	root.add_child(av)
	av.setup(sim, "you", "Tower Boss")
	av.intro = 0.0
	while sim.t < 3.0 and not sim.over:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[0])
	print("t=%.1f rect=%s" % [sim.t, sim.field_rect()])
	quit()
