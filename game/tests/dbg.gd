extends SceneTree
func _initialize() -> void:
	Story.load_data()
	var enc_id: String = OS.get_cmdline_user_args()[0]
	var ch_i := int(OS.get_cmdline_user_args()[1])
	for run in 3:
		var st := Story.start_new()
		var ch: Dictionary = Story.CH.chapters[ch_i]
		st.player.tier = int(ch.tier)
		st.player.board = []
		for i in 7:
			st.player.board.append(Critter.make(DB.rand_id(int(ch.tier))))
		var e := st.encounter(enc_id)
		var sim := st.make_sim(e.enemy, e.arena, e.enc, e.allies, e.protect)
		var dmg := {}
		var faints := []
		while not sim.over and sim.t < 200:
			sim.step()
			for ev in sim.events:
				if ev.e == "hit":
					var k := "%s->side%d (%s)" % [ev.src.name if ev.src else ev.cause, ev.unit.s, ev.fx]
					dmg[k] = dmg.get(k, 0) + ev.amount
				if ev.e == "faint":
					faints.append("%.1f %s s%d" % [sim.t, ev.unit.name, ev.unit.s])
				if ev.e == "phase":
					faints.append("%.1f PHASE %s" % [sim.t, ev.text])
			sim.events.clear()
		print("winner %d t=%.1f reason=%s" % [sim.winner, sim.t, sim.fail_reason])
		var ks := dmg.keys()
		ks.sort_custom(func(a, b): return dmg[a] > dmg[b])
		for k in ks.slice(0, 8):
			print("   %4d %s" % [dmg[k], k])
		print("   faints: ", faints.slice(0, 12))
	quit()
