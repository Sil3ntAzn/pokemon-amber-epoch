extends SceneTree
## Headless Story balance check: godot --headless --path game -s res://tests/story_test.gd
## For every chapter, builds a plausible player team for that point in the story and runs each
## encounter 30 times. Prints win rates (aim: Wardens and Primals roughly 40-80%).

const SIZE := {"prologue": 3, "ch1": 5, "ch2": 6, "ch3": 7, "ch4": 7, "ch5": 7, "finale": 7}
const GOLDS := {"prologue": 0, "ch1": 0, "ch2": 1, "ch3": 1, "ch4": 2, "ch5": 2, "finale": 3}


func _team(st: Story, ch: Dictionary, prim: String) -> void:
	var p := st.player
	p.board = [Critter.make("cinderkit")]
	p.board[0].keep = true
	var tier := int(ch.tier)
	if prim != "":
		p.board.append(Critter.make(prim))
	var g := int(GOLDS[ch.id])
	while p.board.size() < int(SIZE[ch.id]):
		p.board.append(Critter.make(DB.rand_id(tier), g > 0))
		g -= 1
	# a few shop-round buffs, like a real run
	for c in p.board:
		c.atk += int(tier / 2)
		c.hp += int(tier / 2)


func _initialize() -> void:
	Story.load_data()
	var prim := ""
	for ch in Story.CH.chapters:
		for stp in ch.steps:
			if stp.do == "reward" and stp.has("primal"):
				prim = stp.primal
			if stp.do != "battle":
				continue
			var wins := 0
			var n := 12
			var secs := 0.0
			for i in n:
				var st := Story.start_new()
				st.chapter = Story.CH.chapters.find(ch)
				st.player.tier = int(ch.tier)
				_team(st, ch, prim if ch.id != "prologue" else "")
				var e := st.encounter(stp.encounter)
				var sim := st.make_sim(e.enemy, e.arena, e.enc, e.allies, e.protect)
				sim.run_to_end(40000)
				secs += sim.t
				if sim.winner == 0:
					wins += 1
			print("%-9s %-15s win %3d%%   avg %.0fs" % [ch.id, stp.encounter, wins * 100 / n, secs / n])
	# Primal team stats vs Circuit Exhibition: a tier-6 team with one Primal vs a tier-6 team without
	print("--- Primal on a tier-6 Circuit team (vs same team without it) ---")
	for pid in ["pyrrhosk", "morrowisp", "fulgaron", "sarcolith", "thalassyr", "aurelith"]:
		var wins := 0
		for i in 30:
			var a := Shop.new_player("A", false)
			var b := Shop.new_player("B", false)
			a.tier = 6
			b.tier = 6
			for k in 6:
				var cid := DB.rand_id(6)
				a.board.append(Critter.make(cid))
				b.board.append(Critter.make(cid))
			a.board.append(Critter.make(pid))
			b.board.append(Critter.make(DB.rand_id(6, true), true))
			var sim := BattleSim.new(a, b)
			sim.run_to_end()
			if sim.winner == 0:
				wins += 1
		print("%-10s vs a golden tier-6 in its slot: wins %d%%" % [pid, wins * 100 / 30])
	print("STORY TEST OK")
	quit()
