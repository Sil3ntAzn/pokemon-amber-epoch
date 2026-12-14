extends SceneTree
## Renders a map with roaming wild critters (the first one shiny): godot --path . -s res://tests/world_preview.gd -- <out.png> <map> <x> <y>

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	root.size = Vector2i(1280, 720)
	load("res://scripts/core/db.gd").ensure()
	load("res://scripts/core/rpg.gd").ensure()
	var gs = load("res://scripts/core/game_state.gd").new()
	gs.look = "player_b"
	var w = load("res://scripts/view/world.gd").new()
	root.add_child(w)
	w.load_map(a[1], gs)
	w.player = Vector2i(int(a[2]), int(a[3]))
	w.p_from = Vector2(w.player)
	w.p_to = Vector2(w.player)
	w.wilds.clear()
	for i in 6:
		w._spawn_wild()
	if not w.wilds.is_empty():
		w.wilds[0].critter.shiny = true
	for i in 40:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[0])
	print("wilds: ", w.wilds.map(func(x): return "%s@%s" % [x.id, x.pos]))
	quit()
