extends SceneTree
## Headless check of the Adventure rules: wild battles with Hold Back + charms, trainer battles with benches,
## XP / level-ups / evolution, and the starter triangle flip at the final stage.
## godot --headless --path game -s res://tests/adventure_test.gd

func _team(ids: Array, lvl: int) -> Array:
	return ids.map(func(i): return Rpg.make(i, lvl, false))


func _initialize() -> void:
	Rpg.ensure()
	# 1. wild catching
	var caught := 0
	var fled := 0
	var koed := 0
	var lost := 0
	var throws := 0
	for n in 60:
		var me := Shop.PlayerState.new()
		me.board = _team(["cinderkit", "sparkit", "pebblit"], 7)
		var wild_p := Shop.PlayerState.new()
		wild_p.board = [Rpg.make(["sproutling", "wisplet", "sparkit", "mossback"][n % 4], 5)]
		var sim := BattleSim.new(me, wild_p, DB.COMBAT.arenas[0])
		sim.wild = true
		sim.hold_back = true
		sim.setup_party(1, 1)
		while not sim.over and sim.t < 90:
			sim.step()
			var w := sim.wild_unit()
			if w and float(w.hp) / w.max_hp < 0.4 and sim.charm.is_empty() and sim.tether.is_empty():
				if sim.throw_charm("tether_charm"):
					throws += 1
			if not sim.tether.is_empty() and sim.timing_ring() < 0.05:
				sim.timing_press()
		if sim.caught:
			caught += 1
		elif sim.fled:
			fled += 1
		elif sim.winner == 0:
			koed += 1
		else:
			lost += 1
	print("wild x60: caught %d, fled %d, KO %d, lost/timeout %d, throws %d" % [caught, fled, koed, lost, throws])
	# 2. trainer battle with bench + XP
	var mine := _team(["cinderkit", "sparkit", "pebblit", "wisplet", "mossback"], 8)
	var me2 := Shop.PlayerState.new()
	me2.board = mine
	var tr := Shop.PlayerState.new()
	tr.board = _team(["sproutling", "sparkit", "pebblit", "seedling"], 7)
	var sim2 := BattleSim.new(me2, tr, DB.COMBAT.arenas[0])
	sim2.trainer_battle = true
	sim2.setup_party(1, 1)
	var calls := 0
	while not sim2.over and sim2.t < 120:
		sim2.step()
		if sim2.trainer_call("focus"):
			calls += 1
		if sim2.t > 3 and sim2.trainer_call("guard"):
			calls += 1
	print("trainer battle: winner %d at %.1fs, calls %d, participants %d, HP after: %s" % [sim2.winner, sim2.t, calls, sim2.participants.size(), str(mine.map(func(c): return "%s %d/%d" % [c.name, c.cur_hp, c.hp]))])
	var xp := 0
	for c in tr.board:
		xp += Rpg.xp_reward(c, true)
	var c0: Critter = mine[0]
	var msgs := Rpg.gain_xp(c0, 5000, 20)
	print("xp reward %d; Cinderkit after 5000 xp: Lv %d, moves %s, msgs %d" % [xp, c0.level, str(c0.moves), msgs.size()])
	var ev := Rpg.evolution_ready(c0, {"leveled": true})
	print("evolution ready: ", ev)
	if not ev.is_empty():
		Rpg.evolve(c0, ev.to)
		print("evolved into %s %s atk %d hp %d" % [c0.name, str(c0.types), c0.atk, c0.hp])
	# 3. starter triangle: stage 1 vs flipped stage 3 (same level)
	var pairs := [["cinderkit", "sproutling"], ["sproutling", "puddlefin"], ["puddlefin", "cinderkit"],
		["vulpheron", "maristelle"], ["maristelle", "verdalune"], ["verdalune", "vulpheron"]]
	for pr in pairs:
		var w := 0
		for i in 40:
			var a := Shop.PlayerState.new()
			a.board = [Rpg.make(pr[0], 36, false)]
			var b := Shop.PlayerState.new()
			b.board = [Rpg.make(pr[1], 36, false)]
			var s3 := BattleSim.new(a, b, DB.COMBAT.arenas[0])
			s3.setup_party(1, 1)
			s3.run_to_end()
			if s3.winner == 0:
				w += 1
		var sig_t: String = DB.MOVES[DB.DEFS[pr[0]].signature].type
		print("%-11s vs %-11s (Lv36 1v1): wins %d%%  (signature %s vs them: %.1fx)" % [pr[0], pr[1], w * 100 / 40, sig_t, DB.effect(sig_t, DB.types_of(pr[1]))])
	# 4. battle styles: each style vs Balanced, mirror matches of random Lv20 critters
	for st in DB.COMBAT.styles.order:
		var w := 0
		var n := 80
		for i in n:
			var cid := DB.rand_id(4)
			var a := Shop.PlayerState.new()
			a.board = [Rpg.make(cid, 20, false)]
			var b := Shop.PlayerState.new()
			b.board = [Rpg.make(cid, 20, false)]
			var s4 := BattleSim.new(a, b, DB.COMBAT.arenas[0])
			s4.ai_styles = [false, false]
			s4.side_style = [st, "balanced"]
			s4.setup_party(1, 1)
			s4.run_to_end()
			if s4.winner == 0:
				w += 1
		print("style %-9s vs balanced (mirror Lv20): wins %d%%" % [st, w * 100 / n])
	print("ADVENTURE TEST OK")
	quit()
