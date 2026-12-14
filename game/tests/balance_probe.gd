extends SceneTree
## Win rates of a typical evolved team against the Adventure Wardens, Council and Champion (headless, no UI):
##   godot --headless --path . -s res://tests/balance_probe.gd -- [runs]
## Each line: trainer, your team level, win %, average time, and the two sides' total HP x ATK. Built like
## adventure.gd battle_trainer() (singles, golden "*" boost, rival starter), minus the UI and Trainer Calls.

const TEAM := ["rexlet", "cinderpup", "pebblit", "pteryl", "sproutling", "puddlefin"]
const FIGHTS := [
	["ezra", 10], ["bram", 17], ["lys", 24], ["tobi", 30], ["mika", 36], ["odessa", 42], ["juno", 47],
	["vesper_c5_adv", 50], ["vesper_f", 55], ["hale_f", 55], ["rook", 56], ["council_ash", 60], ["council_nerei", 60], ["council_sylvan", 61], ["council_vex", 61], ["aurora", 64]]


func _initialize() -> void:
	_run.call_deferred()


func side_power(cs: Array) -> int:
	var p := 0
	for c in cs:
		p += c.hp * c.atk
	return p


func _run() -> void:
	DB.ensure()
	Rpg.ensure()
	var args := OS.get_cmdline_user_args()
	var runs := int(args[0]) if args.size() > 0 else 12
	var team: Array = Array(args[1].split(",")) if args.size() > 1 else TEAM   # e.g. rexlet,aurelith,pyrrhosk,...
	var tr: Dictionary = DB._read("res://world/trainers.json")
	var only := args[2] if args.size() > 2 else ""   # e.g. "aurora": probe one trainer
	for f in FIGHTS:
		var tid: String = f[0]
		if only != "" and tid != only:
			continue
		var lv: int = f[1]
		if not tr.has(tid):
			print("%-16s missing" % tid)
			continue
		var t: Dictionary = tr[tid]
		if args.size() > 3:   # custom foe team "id:lv,id:lv" to try lineups
			t = t.duplicate(true)
			t.team = Array(args[3].split(",")).map(func(x): return [x.split(":")[0], int(x.split(":")[1])])
		var probe_team: Array = []
		for cid in team:
			probe_team.append(Rpg.make(Rpg.evolved_for_level(cid, lv), lv, false))
		if args.size() <= 3:   # a custom foe lineup is used as given
			t = Rpg.league_answer(t, probe_team)
		var wins := 0
		var tsum := 0.0
		var pp := 0
		var ep := 0
		for r in runs:
			var me := Shop.PlayerState.new()
			for cid in team:
				me.board.append(Rpg.make(Rpg.evolved_for_level(cid, lv), lv, false))
			var en := Shop.PlayerState.new()
			for e in t.team:
				var cid := String(e[0])
				var gold := cid.ends_with("*")
				cid = cid.trim_suffix("*")
				if cid == "rival_starter":
					cid = Rpg.evolved_for_level("finnip", int(e[1]))
				var c := Rpg.make(cid, int(e[1]), false)
				if gold:
					c.gold = true
					c.atk += 2
					c.hp = int(c.hp * 1.4)
					c.cur_hp = c.hp
				en.board.append(c)
			pp = side_power(me.board)
			ep = side_power(en.board)
			var sim := BattleSim.new(me, en)
			sim.trainer_battle = true
			sim.no_time_limit = true   # as in Adventure
			sim.resize_arena(float(DB.COMBAT.adventure_arena.width), float(DB.COMBAT.adventure_arena.height))
			var n_act: int = int(Rpg.PROG.active.double if t.get("doubles", false) else Rpg.PROG.active.single)
			sim.setup_party(n_act, mini(n_act, en.board.size()))
			var steps := 0
			while not sim.over and steps < 200000:
				sim.step()
				steps += 1
			if sim.winner == 0:
				wins += 1
			tsum += sim.t if "t" in sim else 0.0
		print("%-16s Lv%-3d win %3d%%  avg t %5.1f  power you %6d  them %6d  (%s)" % [tid, lv, int(100.0 * wins / runs), tsum / runs, pp, ep,
			", ".join(t.team.map(func(e): return "%s %d" % [e[0], int(e[1])]))])
	quit(0)
