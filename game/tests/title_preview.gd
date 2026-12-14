extends SceneTree
## Title hub screenshots: no save, then with a throwaway save in an empty slot (removed afterwards), plus a
## focused mode card. Never touches a slot that already holds a save.
## godot --path . -s res://tests/title_preview.gd -- <out_prefix>

var prefix := ""


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	prefix = a[0] if a.size() > 0 else "user://title"
	change_scene_to_file("res://scenes/adventure.tscn")
	_run.call_deferred()


func _wait(sec: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < sec * 1000.0:
		await process_frame


func _shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, n])
	print("shot ", n)


func _run() -> void:
	await _wait(2.0)
	var adv = current_scene
	_shot("1_now")
	var free_slot := -1
	for s in range(GameState.SLOTS, 0, -1):
		if not FileAccess.file_exists(GameState.path_for(s)):
			free_slot = s
			break
	if free_slot > 0:
		var g := GameState.new()
		g.player_name = "Kit"
		g.options.one_life = true
		g.memorial = [{}, {}]
		g.badges = ["ember", "lantern", "turbine"]
		g.map = "route2"
		g.play_seconds = 4 * 3600 + 25 * 60
		g.add_critter(Rpg.make("blazejaw", 24, false))
		g.add_critter(Rpg.make("sparkit", 20, false))
		GameState.slot = free_slot
		g.save()
		adv.title_screen()
		await _wait(1.2)
		_shot("2_save")
		var cards: Array = []
		var find := func(n: Node, f: Callable) -> void:
			if n is Button and n.size.y > 100 and n.size.y < 150:
				cards.append(n)
			for c in n.get_children():
				f.call(c, f)
		find.call(adv.layer, find)
		if cards.size() > 3:
			cards[3].grab_focus()
		await _wait(0.4)
		_shot("3_focus")
		GameState.delete_slot(free_slot)
	quit()
