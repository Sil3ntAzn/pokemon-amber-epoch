extends SceneTree
## Real battle screen in Manual mode, steered by script: godot --path . -s res://tests/manual_preview.gd -- <out_prefix>
## Saves <prefix>_1.png .. _4.png (steering, a called move, a dash, a brace).

func _init() -> void:
	_run.call_deferred()


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)


func _wait(sec: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < sec * 1000.0:
		await process_frame


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1280, 720)
	DB.ensure()
	Rpg.ensure()
	var gs := GameState.new()
	gs.player_name = "Ari"
	for e in [["blazejaw", 30], ["sapling", 30], ["puddlefin", 30]]:
		gs.team.append(Rpg.make(Rpg.evolved_for_level(e[0], e[1]), e[1], false))
	gs.bag["berry_tonic"] = 3
	gs.options["manual"] = true
	var me := Shop.PlayerState.new()
	me.board = gs.team.duplicate()
	var en := Shop.PlayerState.new()
	en.board = [Rpg.make("thornbeast", 30, false), Rpg.make("stormhawk", 30, false)]
	var sim := BattleSim.new(me, en)
	sim.trainer_battle = true
	sim.resize_arena(float(DB.COMBAT.adventure_arena.width), float(DB.COMBAT.adventure_arena.height))
	sim.setup_party(1, 1)
	var AdvBattle := load("res://scripts/view/adv_battle.gd")
	var b = AdvBattle.new()
	root.add_child(b)
	b.start(sim, gs, {"kind": "trainer", "enemy_name": "Ranger Tobi", "music": "music_battle"})
	b.view.intro = 0.0
	await _wait(1.5)
	# 1. steer toward the foe
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 1200:
		var us := sim.alive_units(0)
		var fs := sim.alive_units(1)
		if us.size() > 0 and fs.size() > 0:
			var d: Vector2 = fs[0].pos - us[0].pos
			sim.steer = d.normalized() if d.length() > 90 else Vector2.ZERO
		await process_frame
	await _shot(out + "_1.png")
	# 2. call move 1
	var mine := sim.alive_units(0)
	if mine.size() > 0:
		sim.call_move(0, b.dock.call("_moves", mine[0])[0])
	await _wait(0.35)
	await _shot(out + "_2.png")
	# 3. dash down
	sim.player_dash(Vector2(0, 1))
	await _wait(0.08)
	await _shot(out + "_3.png")
	# 4. brace
	await _wait(0.5)
	sim.player_brace()
	await _wait(0.1)
	await _shot(out + "_4.png")
	# 5. a forced beam clash between the two leads (glow layer)
	var ua: BattleUnit = sim.alive_units(0)[0]
	var ub: BattleUnit = sim.alive_units(1)[0]
	ua.pos = Vector2(sim.W * 0.3, sim.H * 0.5)
	ub.pos = Vector2(sim.W * 0.7, sim.H * 0.5)
	var beam := {"kind": "bolt", "vfx": "beam", "energy": 50, "power": 60.0, "type": "Fire", "recover": 0.4, "windup": 0.5, "name": "Test Beam"}
	var beam2 := beam.duplicate()
	beam2.type = "Grass"
	for uu in [ua, ub]:
		uu.hp = uu.max_hp
		uu.spawn = 0.0
	sim.projectiles.clear()
	sim.pend.clear()
	b.view.impact = {}
	sim._start_clash(ua, ub, beam, beam2)
	await _wait(0.6)
	await _shot(out + "_5.png")
	print("MANUAL PREVIEW saved")
	quit()
