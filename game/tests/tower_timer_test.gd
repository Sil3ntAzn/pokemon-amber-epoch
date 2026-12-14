extends SceneTree
## Battle Tower clock: Sudden Death ramps damage at the end, time up gives the win to the side with more team HP.
## godot --headless --path . -s res://tests/tower_timer_test.gd

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	DB.ensure()
	Rpg.ensure()
	var fails := 0
	var me := Shop.PlayerState.new()
	var en := Shop.PlayerState.new()
	for id in ["pebblit", "mossback", "sparkit"]:
		me.board.append(Rpg.make(Rpg.evolved_for_level(id, 40), 40, false))
		en.board.append(Rpg.make(Rpg.evolved_for_level(id, 40), 40, false))
	var sim := BattleSim.new(me, en, {})
	sim.trainer_battle = true
	sim.no_time_limit = true
	sim.match_time = 8.0
	sim.setup_party(1, 1)
	if absf(sim.stall_mult() - 1.0) > 0.001:
		fails += 1
		print("FAIL: Sudden Death active at the start")
	var mult_seen := 1.0
	var steps := 0
	while not sim.over and steps < 20000:
		sim.step()
		steps += 1
		if sim.t > 7.5:
			mult_seen = maxf(mult_seen, sim.stall_mult())
	if not sim.over:
		fails += 1
		print("FAIL: battle never ended")
	if sim.t < 7.9:
		print("note: battle ended by knockout at %.1fs" % sim.t)
	else:
		if sim.fail_reason != "Time up!":
			fails += 1
			print("FAIL: expected a time-up finish, got '%s'" % sim.fail_reason)
		var want := 0 if sim.team_hp_frac(0) >= sim.team_hp_frac(1) else 1
		if sim.winner != want:
			fails += 1
			print("FAIL: time-up winner %d, expected %d (%.2f vs %.2f)" % [sim.winner, want, sim.team_hp_frac(0), sim.team_hp_frac(1)])
		if mult_seen < 3.0:
			fails += 1
			print("FAIL: Sudden Death only reached x%.2f" % mult_seen)
	print("TOWER TIMER TEST %s (%d failed) end %.1fs reason '%s' sd x%.2f" % ["OK" if fails == 0 else "FAILED", fails, sim.t, sim.fail_reason, mult_seen])
	quit()
