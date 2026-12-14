extends SceneTree
## Partner follower: hidden after a warp, takes the tile the player left, faces the way it walks.
## godot --headless --path . -s res://tests/follower_test.gd

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	DB.ensure()
	Rpg.ensure()
	var fails := 0
	var w = load("res://scripts/view/world.gd").new()
	w.follow_id = "sparkit"
	w.player = Vector2i(5, 5)
	w.place_player(Vector2i(5, 5), "right")
	if w.f_out:
		fails += 1
		print("FAIL: follower out right after a warp")
	# fake a step to the right the way _process does it
	w.p_from = Vector2(w.player)
	w.f_from = w.f_to
	w.f_to = w.p_from
	if absf(w.f_to.x - w.f_from.x) > 0.1:
		w.f_face = signf(w.f_to.x - w.f_from.x)
	w.f_out = w.f_out or w.f_from != w.f_to
	w.player = Vector2i(6, 5)
	# first step: follower still on the warp tile (5,5) == f_to, player moved on
	w.p_from = Vector2(w.player)
	w.f_from = w.f_to
	w.f_to = w.p_from
	if absf(w.f_to.x - w.f_from.x) > 0.1:
		w.f_face = signf(w.f_to.x - w.f_from.x)
	w.f_out = w.f_out or w.f_from != w.f_to
	w.player = Vector2i(7, 5)
	w.p_t = 1.0
	if not (w.f_out and Vector2i(w.follower_pos().round()) == Vector2i(6, 5) and w.f_face > 0):
		fails += 1
		print("FAIL: follower should stand on (6,5) facing right, is at ", w.follower_pos(), " face ", w.f_face)
	w.free()
	print("FOLLOWER TEST %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	quit()
