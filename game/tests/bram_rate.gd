extends SceneTree
## Win rate of the chapter-1 flow team against Warden Bram (headless, many runs).
## godot --headless --path . -s res://tests/bram_rate.gd -- [runs]

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	DB.ensure()
	Rpg.ensure()
	var runs := 30
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		runs = int(a[0])
	var tr: Dictionary = DB._read("res://world/trainers.json").bram
	var wins := 0
	var left_hp := 0.0
	var times := 0.0
	for r in runs:
		var me := Shop.PlayerState.new()
		for t in [["rexlet", 19], ["cinderpup", 18], ["pebblit", 18], ["pteryl", 17]]:
			me.board.append(Rpg.make(Rpg.evolved_for_level(t[0], t[1]), t[1], false))
		var en := Shop.PlayerState.new()
		for t in tr.team:
			en.board.append(Rpg.make(String(t[0]), int(t[1]), false))
		var sim := BattleSim.new(me, en, {})
		sim.trainer_battle = true
		sim.resize_arena(float(DB.COMBAT.adventure_arena.width), float(DB.COMBAT.adventure_arena.height))
		sim.enemy_style_points = tr.get("styles", [])
		sim.switch_iq = 0.6
		sim.setup_party(1, 1)
		sim.run_to_end()
		if sim.winner == 0:
			wins += 1
		times += sim.t
		var hp := 0.0
		for c in me.board:
			hp += float(c.cur_hp) / c.hp
		left_hp += hp / me.board.size()
	print("BRAM RATE: won %d/%d  avg team hp left %.0f%%  avg time %.0fs" % [wins, runs, left_hp / runs * 100.0, times / runs])
	quit()
