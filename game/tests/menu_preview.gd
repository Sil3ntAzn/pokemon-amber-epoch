extends SceneTree
## Screenshots of the Team screen, the Box, a route campfire with the partner following, and the save slots.
## godot --path . -s res://tests/menu_preview.gd -- <out_prefix>
## Does not save: GameState.slot is pointed at an unused slot 3 path and restored.

var prefix := ""
var adv: Node


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	prefix = a[0] if a.size() > 0 else "user://menu"
	change_scene_to_file("res://scenes/adventure.tscn")
	_run.call_deferred()


func _wait(sec: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < sec * 1000.0:
		await process_frame


func _shot(n: String) -> void:
	await _wait(0.4)
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, n])
	print("shot ", n)


func _run() -> void:
	await _wait(1.5)
	adv = current_scene
	await _shot("1_title")
	adv.gs = GameState.new()
	var gs = adv.gs
	gs.player_name = "Kit"
	for t in [["rexlet", 19], ["cinderpup", 18], ["pebblit", 18], ["pteryl", 17], ["sparkit", 12], ["mosslet", 9]]:
		var c = Rpg.make(Rpg.evolved_for_level(t[0], t[1]), t[1], false)
		gs.add_critter(c)
	for t in [["gloomoth", 6], ["wisplet", 7], ["zaplet", 11], ["coralit", 14], ["fawnbloom", 10]]:
		gs.add_critter(Rpg.make(t[0], t[1], false))
	gs.team[1].cur_hp = 9
	gs.team[3].cur_hp = 0
	gs.give("berry_tonic", 3)
	adv.enter_map("route2", Vector2i(11, 20), "right")
	await _wait(0.8)
	adv.world.f_from = Vector2(11, 21)   # the partner one tile behind
	adv.world.f_to = Vector2(11, 21)
	adv.world.f_out = true
	adv.world.follower_emote("♪", Color("ff7043"))
	await _wait(0.25)
	await _shot("2_campfire")
	adv.busy = true
	adv.team_sel = 1
	adv._team_menu()
	await _shot("3_team")
	for ch in adv.layer.get_children():
		if ch.has_meta("team"):
			ch.queue_free()
	adv.box_sel = {"src": "box", "i": 2}
	adv._box_menu()
	await _shot("4_box")
	for ch in adv.layer.get_children():
		if ch.has_meta("box"):
			ch.queue_free()
	adv._slots_menu()
	await _shot("5_slots")
	quit()
