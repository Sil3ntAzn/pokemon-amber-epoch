extends SceneTree
## Catch & Evolve Cup rules: the draft pool is unevolved and evolvable, power-ups evolve -> golden -> surge,
## and AI-vs-AI matches finish. godot --headless --path . -s res://tests/catch_evolve_test.gd

func _initialize() -> void:
	Rpg.ensure()
	var fails := 0
	var adv = load("res://scripts/view/adventure.gd").new()
	var pool: Array = adv._ce_pool()
	print("pool ", pool.size())
	if pool.size() < 16:
		fails += 1
		print("FAIL: pool too small")
	for cid in pool:
		if adv._ce_next(cid) == "" or Rpg.is_legend(cid):
			fails += 1
			print("FAIL: bad pool entry ", cid)
	var cid: String = pool[0]
	var roster := [[cid, 25, false]]
	var steps: Array = []
	for i in 5:
		steps.append(adv._ce_power_up(roster, 0, 3))
	print(steps)
	if not roster[0][2] or int(roster[0][1]) <= 25:
		fails += 1
		print("FAIL: power-up chain ", roster)
	var wins := [0, 0]
	var t0 := Time.get_ticks_msec()
	for i in 6:
		pool.shuffle()
		wins[adv._ce_sim([[pool[0], 25, false], [pool[1], 25, false]], [[pool[2], 25, false], [pool[3], 25, true]], 150.0)] += 1
	print("ai sims ", wins, " in ", Time.get_ticks_msec() - t0, " ms")
	adv.free()
	print("CATCH EVOLVE TEST %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	quit()
