extends SceneTree
## Training Dojo sim rules: Still dummy never attacks, Repeat fires on its interval, nobody faints for good, brace timing is reported.
## godot --headless --path . -s res://tests/dojo_test.gd

var fails := 0
var ev := {}


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: " + msg)


func _sim(mode: String) -> BattleSim:
	var me := Shop.PlayerState.new()
	var en := Shop.PlayerState.new()
	me.board.append(Rpg.make(Rpg.evolved_for_level("finnip", 30), 30, false))
	var d := Rpg.make(Rpg.evolved_for_level("pebblit", 30), 30, false)
	en.board.append(d)
	var sim := BattleSim.new(me, en, {})
	sim.trainer_battle = true
	sim.no_time_limit = true
	sim.dojo = mode
	sim.setup_party(1, 1)
	sim.record_events = true
	ev = {}
	return sim


## One step; counts events and returns them.
func _step(sim: BattleSim) -> Array:
	sim.step()
	var out := sim.events.duplicate()
	sim.events.clear()
	for e in out:
		ev[e.e] = int(ev.get(e.e, 0)) + 1
		if e.e == "hit" and e.get("cause", "") == "move" and e.get("src") != null:   # only real move hits (not thorns, weather, statuses)
			ev["hit_s%d" % e.unit.s] = int(ev.get("hit_s%d" % e.unit.s, 0)) + 1
	return out


func _run() -> void:
	DB.ensure()
	Rpg.ensure()
	var sim := _sim("still")
	while sim.t < 40.0 and not sim.over:
		_step(sim)
	_check(not sim.over, "still: battle ended")
	_check(int(ev.get("hit_s0", 0)) == 0, "still: dummy hit the player %d times" % int(ev.get("hit_s0", 0)))
	_check(int(ev.get("hit_s1", 0)) > 5, "still: player barely hit the dummy")
	_check(int(ev.get("dojo_reset", 0)) >= 1, "still: dummy never reset after a knockout (40 s)")
	sim = _sim("repeat")
	var dm: BattleUnit = sim.side[1][0]
	sim.dojo_move = dm.basic
	sim.dojo_interval = 1.4
	var atk := 0
	while sim.t < 30.0 and not sim.over:
		for e in _step(sim):
			if e.e == "windup" and e.get("unit") == dm:
				atk += 1
	_check(not sim.over, "repeat: battle ended")
	print("repeat: dummy attacks %d, events %s" % [atk, str(ev.keys())])
	_check(atk >= 6, "repeat: dummy only attacked %d times in 30 s" % atk)
	# brace timing: brace, then let a hit land
	sim = _sim("repeat")
	dm = sim.side[1][0]
	sim.dojo_move = dm.basic
	sim.dojo_interval = 1.4
	sim.manual = true
	var timing := []
	while sim.t < 40.0 and timing.is_empty():
		var me: BattleUnit = sim.side[0][0]
		if dm.state == "windup" and me.brace_cd <= 0.0:
			sim.player_brace()
		for e in _step(sim):
			if e.e == "brace_timing":
				timing.append(e.ms)
	_check(not timing.is_empty(), "no brace_timing event")
	print("DOJO TEST %s (%d failed) brace caught at %s ms" % ["OK" if fails == 0 else "FAILED", fails, str(timing)])
	quit()
