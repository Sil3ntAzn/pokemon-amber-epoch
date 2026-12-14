extends SceneTree
## Headless check: godot --headless --path game -s res://tests/sim_test.gd
## Runs many random battles and a few full bot games; prints stats and fails loudly on script errors.

func _init() -> void:
	DB.ensure()
	var counts := {}
	var wins := [0, 0, 0]
	for n in 200:
		var a := Shop.new_player("A", false)
		var b := Shop.new_player("B", false)
		for p in [a, b]:
			p.tier = 1 + n % 6
			for i in 3 + n % 5:
				p.board.append(Critter.make(DB.rand_id(p.tier)))
		var sim := BattleSim.new(a, b)
		var steps := 0
		while not sim.over and steps < 20000:
			sim.step()
			steps += 1
			for e in sim.events:
				counts[e.e] = counts.get(e.e, 0) + 1
			sim.events.clear()
		wins[sim.winner + 1] += 1
	print("battles: draws %d, left %d, right %d" % wins)
	var keys := counts.keys()
	keys.sort()
	for k in keys:
		print("  %-12s %d" % [k, counts[k]])
	# full bot-only games through the shop
	for g in 3:
		var ps := []
		for i in 8:
			ps.append(Shop.new_player("Bot%d" % i, false))
		var turn := 0
		while ps.filter(func(p): return p.alive).size() > 1 and turn < 40:
			turn += 1
			var alive := ps.filter(func(p): return p.alive)
			for p in alive:
				Shop.start_turn(p, turn)
				Shop.bot_turn(p, turn)
				Shop.end_turn_hooks(p)
			alive.shuffle()
			for i in range(0, alive.size() - 1, 2):
				var sim := BattleSim.new(alive[i], alive[i + 1])
				sim.run_to_end()
				var dmg := sim.damage_to_loser()
				if sim.winner == 0:
					alive[i + 1].hp -= dmg
				elif sim.winner == 1:
					alive[i].hp -= dmg
			for p in alive:
				if p.hp <= 0:
					p.alive = false
		var best = ps.filter(func(p): return p.alive)
		print("game %d: %d rounds, winner tier %d, board %s" % [g, turn, best[0].tier if best.size() else 0,
			str(best[0].board.map(func(c): return c.name + ("*" if c.gold else ""))) if best.size() else "-"])
	print("SIM TEST OK")
	quit()
