extends SceneTree
## One-Life Run: fainted critters go to the Memorial (held items back to the bag), a Box critter steps in,
## and with nobody left the run ends. Screenshots of the Memorial and the run-over screen.
## godot --path . -s res://tests/one_life_preview.gd -- <out_prefix>   (writes only a throwaway slot 9, then deletes it)

var prefix := ""
var adv: Node
var fails := 0
var pressing := true


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	prefix = a[0] if a.size() > 0 else "user://onelife"
	change_scene_to_file("res://scenes/adventure.tscn")
	_run.call_deferred()


func _process(_d: float) -> bool:
	if adv and pressing:
		adv._pressed = true
	return false


func _wait(sec: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < sec * 1000.0:
		await process_frame


func _shot(n: String) -> void:
	await _wait(0.3)
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, n])
	print("shot ", n)


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: " + msg)


func _find_button(n: Node, prefix_text: String) -> Button:
	if n is Button and n.text.begins_with(prefix_text):
		return n
	for c in n.get_children():
		var b := _find_button(c, prefix_text)
		if b:
			return b
	return null


func _sim(gs: GameState) -> BattleSim:
	var me := Shop.PlayerState.new()
	me.board = gs.team
	var en := Shop.PlayerState.new()
	en.name = "Warden Bram"
	en.board = [Rpg.make("magmaroo", 16, false)]
	var sim := BattleSim.new(me, en, {})
	sim.trainer_battle = true
	sim.setup_party(mini(2, gs.team.size()), 1)
	for u in sim.side[0]:
		u.killed_by = en.board[0]
	return sim


func _run() -> void:
	var guard := {}   # never touch the player's real slots: snapshot them and check at the end
	for i in range(1, GameState.SLOTS + 1):
		guard[i] = FileAccess.get_file_as_string(GameState.path_for(i)) if FileAccess.file_exists(GameState.path_for(i)) else ""
	await _wait(1.5)
	GameState.slot = 9   # after the title screen, which picks the latest slot
	adv = current_scene
	adv.gs = GameState.new()
	var gs: GameState = adv.gs
	gs.player_name = "Kit"
	gs.options.one_life = true
	for t in [["rexlet", 15], ["cinderpup", 14]]:
		gs.add_critter(Rpg.make(Rpg.evolved_for_level(t[0], t[1]), t[1], false))
	gs.box.append(Rpg.make("pebblit", 12, false))
	gs.team[0].held = "amber_core"
	gs.team[0].feats.kos = 7
	gs.team[0].feats.battles = 9
	adv.enter_map("route2", Vector2i(11, 20), "right")
	await _wait(0.8)
	var sim := _sim(gs)
	for c in gs.team:
		c.cur_hp = 0
	var ok: bool = await adv._one_life_losses(sim)
	_check(ok, "a Box critter should step in")
	_check(gs.team.size() == 1 and gs.team[0].id == "pebblit", "team is now the Box critter (%s)" % str(gs.team.map(func(c): return c.id)))
	_check(gs.memorial.size() == 2, "two on the Memorial")
	_check(int(gs.bag.get("amber_core", 0)) == 1, "held relic back in the bag")
	_check(String(gs.memorial[0].cause).contains("Warden Bram's Magmaroo"), "cause names the foe: %s" % gs.memorial[0].cause)
	pressing = false
	adv.busy = true
	adv._memorial_menu(false)
	await _shot("1_memorial")
	_find_button(adv.layer, "Back").pressed.emit()
	await _wait(0.3)
	# wipeout: nobody left anywhere
	pressing = true
	gs.team[0].cur_hp = 0
	var s2 := _sim(gs)
	var ended := [null]
	var f := func(): ended[0] = await adv._one_life_losses(s2)
	f.call()
	await _wait(1.5)
	pressing = false
	await _shot("2_run_over")
	_check(gs.flags.get("run_over", false), "run_over flag")
	_check(GameState.slot_summary(9).get("run_over", false), "slot summary says run over")
	var back := _find_button(adv.layer, "Back to the title")
	_check(back != null, "run-over memorial has 'Back to the title'")
	if back:
		back.pressed.emit()
	await _wait(0.8)
	_check(ended[0] == false, "run ended returns false")
	GameState.delete_slot(9)
	for i in guard:
		var now := FileAccess.get_file_as_string(GameState.path_for(i)) if FileAccess.file_exists(GameState.path_for(i)) else ""
		_check(now == guard[i], "slot %d was not touched" % i)
	print("ONE LIFE TEST %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	quit()
