extends SceneTree
## Relics, Warden ace phases (boost / weather / rockfall), career feats, species log and trophies.
## godot --headless --path . -s res://tests/career_test.gd

var fails := 0


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: " + msg)


func _run() -> void:
	DB.ensure()
	Rpg.ensure()
	# relics reach the battle unit
	var c := Rpg.make("pebblit", 20, false)
	c.held = "heavy_carapace"
	var u := BattleUnit.from_critter(c, 0, Vector2.ZERO, RandomNumberGenerator.new())
	_check(absf(u.rel("taken", 1.0) - 0.85) < 0.001 and absf(u.rel("speed", 1.0) - 0.9) < 0.001, "heavy carapace modifiers")
	_check(BattleUnit.from_critter(Rpg.make("pebblit", 20, false), 0, Vector2.ZERO, RandomNumberGenerator.new()).rel("taken", 1.0) == 1.0, "no relic = 1.0")
	for id in Rpg.ITEMS:
		if Rpg.ITEMS[id] is Dictionary and Rpg.ITEMS[id].has("relic"):
			_check(Rpg.ITEMS[id].kind == "hold", "%s is a hold item" % id)
	# damage taken with and without the carapace: a fresh battle per hit, same seed for both
	var dm := [0, 0]
	for k in 2:
		for i in 20:
			var me := Shop.PlayerState.new()
			var en := Shop.PlayerState.new()
			var a := Rpg.make("sproutling", 20, false)
			a.held = "heavy_carapace" if k == 1 else ""
			me.board.append(a)
			en.board.append(Rpg.make("rexlet", 40, false))
			var sim := BattleSim.new(me, en, {})
			sim.setup_party(1, 1)
			sim.rng.seed = 100 + i
			var t: BattleUnit = sim.side[0][0]
			sim.land(sim.side[1][0], t, sim.side[1][0].basic)
			dm[k] += t.max_hp - t.hp
	_check(dm[1] < dm[0], "carapace takes less damage (%s)" % str(dm))
	# Warden ace phase
	var me2 := Shop.PlayerState.new()
	var en2 := Shop.PlayerState.new()
	me2.board.append(Rpg.make("pebblit", 30, false))
	var ace := Rpg.make("rockram", 30, false)
	en2.board.append(ace)
	var s2 := BattleSim.new(me2, en2, {})
	s2.trainer_battle = true
	s2.no_time_limit = true
	s2.record_events = true
	s2.ace_phases[ace] = [{"at": 0.55, "text": "Test phase", "stage": {"stat": "def", "amount": 1}, "weather": "sandstorm", "rockfall": true}]
	s2.setup_party(1, 1)
	for i in 30:
		s2.step()
	var au: BattleUnit = s2.side[1][0]
	_check(au.stages.def == 0, "no phase before the threshold")
	au.hp = int(au.max_hp * 0.5)
	var phase := false
	var warns := 0
	while s2.t < 12.0 and not s2.over:
		au.hp = maxi(au.hp, int(au.max_hp * 0.3))   # keep the ace standing
		s2.step()
		for e in s2.events:
			if e.e == "phase" and e.text == "Test phase":
				phase = true
			if e.e == "mark_warn":
				warns += 1
		s2.events.clear()
	_check(phase, "phase banner")
	_check(au.stages.def >= 1, "phase boost (def %d)" % au.stages.def)
	_check(s2.weather == "sandstorm" or s2.weather_left <= 0.0, "phase weather")
	_check(warns >= 2, "rockfall marks (%d)" % warns)
	# trophies + save round trip
	var gs := GameState.new()
	var k := Rpg.make("pebblit", 10, false)
	k.feats.kos = 12
	k.feats.parries = 3
	gs.team.append(k)
	gs.dex["pebblit"] = "caught"
	gs.log_species("pebblit", "kos", 12)
	var got: Array = gs.check_trophies().map(func(t): return t.id)
	_check("ko_10" in got and "first_catch" in got and not ("ko_100" in got), "trophies unlocked %s" % str(got))
	_check(gs.check_trophies().is_empty(), "trophies unlock once")
	var d := GameState.c2d(k)
	_check(int(GameState.d2c(d).feats.get("kos", 0)) == 12, "feats survive a save")
	print("CAREER TEST %s (%d failed) carapace dmg %s" % ["OK" if fails == 0 else "FAILED", fails, str(dm)])
	quit()
