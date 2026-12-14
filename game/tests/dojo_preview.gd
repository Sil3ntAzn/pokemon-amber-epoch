extends SceneTree
## Screenshots of the Training Dojo: the dummy-type picker, then the battle with the Dojo panel in Repeat mode.
## godot --path . -s res://tests/dojo_preview.gd -- <out_prefix>     (does not save)

var prefix := ""
var adv: Node


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	prefix = a[0] if a.size() > 0 else "user://dojo"
	change_scene_to_file("res://scenes/adventure.tscn")
	_run.call_deferred()


func _wait(sec: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < sec * 1000.0:
		await process_frame


func _shot(n: String) -> void:
	await _wait(0.3)
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, n])
	print("shot ", n)


func _find_button(n: Node, text: String) -> Button:
	if n is Button and n.text == text:
		return n
	for c in n.get_children():
		var b := _find_button(c, text)
		if b:
			return b
	return null


func _run() -> void:
	await _wait(1.5)
	adv = current_scene
	adv.gs = GameState.new()
	adv.gs.player_name = "Kit"
	for t in [["rexlet", 24], ["cinderpup", 22]]:
		adv.gs.add_critter(Rpg.make(Rpg.evolved_for_level(t[0], t[1]), t[1], false))
	adv.training_dojo()
	await _wait(0.5)
	await _shot("1_pick")
	_find_button(adv.layer, "Fire").pressed.emit()
	await _wait(4.0)
	var b: Node = null
	for c in adv.layer.get_children():
		if c.get("dojo_panel") != null:
			b = c
	b.dojo_panel.set_mode("repeat")
	await _wait(7.0)
	await _shot("2_repeat")
	b.dojo_panel.set_mode("still")
	await _wait(5.0)
	await _shot("3_still")
	b.sim.fled = true
	await _wait(3.0)
	print("team hp after: ", adv.gs.team.map(func(c): return "%d/%d" % [c.cur_hp, c.hp]))
	quit()
