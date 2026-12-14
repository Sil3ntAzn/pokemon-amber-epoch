extends SceneTree
## Critter Grid: every daily board for a year builds, is solvable with 9 different critters, and rarity is 1..99.
## godot --headless --path . -s res://tests/grid_test.gd

func _init() -> void:
	_run.call_deferred()


const CG := preload("res://scripts/core/critter_grid.gd")


func _run() -> void:
	DB.ensure()
	var fails := 0
	var kinds := {}
	var t0 := Time.get_ticks_msec()
	for day in 365:
		var g = CG.new(CG.all_ids())
		if not g.build(hash("CRITTER_GRID_%d" % day)):
			fails += 1
			print("FAIL: day %d didn't build" % day)
			continue
		var used := {}
		for i in 9:
			var k: String = g.solution[i]
			if used.has(k) or not (g.fits(k, g.rows[i / 3]) and g.fits(k, g.cols[i % 3])):
				fails += 1
				print("FAIL: bad solution day %d cell %d" % [day, i])
			used[k] = true
			var r: int = g.rarity(k, i / 3, i % 3)
			if r < 1 or r > 99:
				fails += 1
		for c in g.rows + g.cols:
			kinds[c.label] = int(kinds.get(c.label, 0)) + 1
	print("clues used: ", kinds.size(), " of ", CG.new([]).G.clues.size(), "  ", Time.get_ticks_msec() - t0, " ms")
	print("GRID TEST %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	quit()
