extends SceneTree
## Manual mode (battle overhaul stage 1): steering, move-only-on-call, dash i-frames, brace, crit rate.
## godot --headless --path game -s res://tests/manual_test.gd

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("  FAIL ", what)


func _initialize() -> void:
	_run.call_deferred()


func make_sim(a: String, b: String, lv := 30) -> BattleSim:
	var me := Shop.PlayerState.new()
	me.board.append(Rpg.make(a, lv, false))
	var en := Shop.PlayerState.new()
	en.board.append(Rpg.make(b, lv, false))
	var sim := BattleSim.new(me, en)
	sim.trainer_battle = true
	sim.no_time_limit = true
	sim.resize_arena(float(DB.COMBAT.adventure_arena.width), float(DB.COMBAT.adventure_arena.height))
	sim.setup_party(1, 1)
	sim.manual = true
	return sim


func steps(sim: BattleSim, n: int) -> void:
	for i in n:
		if sim.over:
			return
		sim.step()


func _run() -> void:
	DB.ensure()
	Rpg.ensure()
	# 1. no input: the piloted critter neither walks nor attacks on its own
	var sim := make_sim("pebblit", "pebblit")
	steps(sim, 90)   # let spawn finish
	var me: BattleUnit = sim.alive_units(0)[0]
	var p0 := me.pos
	var windups := 0
	sim.events.clear()
	steps(sim, 120)
	for e in sim.events:
		if e.e == "windup" and e.unit == me:
			windups += 1
	check(me.pos.distance_to(p0) < 25.0, "idle piloted critter stayed put (moved %.0f)" % me.pos.distance_to(p0))
	check(windups == 0, "no attacks without a call (%d)" % windups)
	# 2. steering moves it
	sim.steer = Vector2(1, 0)
	var x0 := me.pos.x
	steps(sim, 30)
	check(me.pos.x > x0 + 10.0, "steering right moves right")
	sim.steer = Vector2.ZERO
	# 3. a called move fires once in range
	var foe: BattleUnit = sim.alive_units(1)[0]
	me.pos = foe.pos - Vector2(30, 0)
	sim.events.clear()
	check(sim.call_move(0, me.basic), "call_move accepted")
	steps(sim, 60)
	var fired := false
	for e in sim.events:
		if e.e == "windup" and e.unit == me:
			fired = true
	check(fired, "called move fired in range")
	# 4. dash: invulnerable and on cooldown
	steps(sim, 60)
	me.state = "move"
	check(sim.player_dash(Vector2(0, 1)), "dash accepted")
	check(me.invuln > 0.0 and me.dodge_cd > 1.0, "dash gives i-frames and 1.5 s cooldown")
	check(not sim.player_dash(Vector2(0, 1)), "second dash blocked by cooldown")
	# 5. brace: blocks 65% and refunds the cooldown when it catches a hit
	steps(sim, 30)
	me.state = "move"
	me.hurt = 0.0
	me.brace_cd = 0.0
	me.hp = me.max_hp
	check(sim.player_brace(), "brace accepted")
	var hp0 := me.hp
	var got := sim.apply_damage(me, 20, foe, foe.basic, false)
	check(not got and hp0 - me.hp == 7, "brace blocked 65%% (took %d of 20)" % (hp0 - me.hp))
	steps(sim, 40)
	check(not me.braced and me.brace_cd == 0.0, "caught brace refunds the cooldown (cd %.1f)" % me.brace_cd)
	me.state = "move"
	me.hurt = 0.0
	check(sim.player_brace(), "brace again")
	steps(sim, 40)
	check(absf(me.brace_cd - float(DB.COMBAT.manual.brace_miss_cooldown)) < 0.2, "missed brace costs 3 s (cd %.1f)" % me.brace_cd)
	# 6. crit rate about 5%
	var crits := 0
	var hits := 0
	for r in 20:
		var s2 := make_sim("rexlet", "pebblit")
		s2.manual = false
		var k := 0
		while not s2.over and k < 20000:
			s2.step()
			k += 1
		for e in s2.events:
			if e.e == "hit" and e.get("cause", "") == "move":
				hits += 1
				if e.get("crit", false):
					crits += 1
	var rate := float(crits) / maxf(1, hits)
	check(rate > 0.01 and rate < 0.11, "crit rate near 5%% (%.1f%% of %d hits)" % [rate * 100, hits])
	# 7. a whole manual battle with a scripted pilot finishes
	var s3 := make_sim("cinderpup", "sproutling")
	var n := 0
	while not s3.over and n < 60000:
		var us := s3.alive_units(0)
		var fs := s3.alive_units(1)
		if us.size() > 0 and fs.size() > 0:
			var d: Vector2 = fs[0].pos - us[0].pos
			s3.steer = d.normalized() if d.length() > 40 else Vector2.ZERO
			if n % 30 == 0:
				s3.call_move(0, us[0].basic)
		s3.step()
		n += 1
	check(s3.over, "scripted manual battle ends (winner %d)" % s3.winner)
	# 8. stage 2: heal cap, boost cap, stage multipliers, beam clash
	var s4 := make_sim("sproutling", "pebblit")
	steps(s4, 60)
	var h: BattleUnit = s4.alive_units(0)[0]
	h.hp = 1
	check(s4.capped_heal(h, 9999), "first heal ok")
	check(h.hp <= 1 + int(ceil(h.max_hp * 0.3)), "heal capped at 30%% (%d/%d)" % [h.hp, h.max_hp])
	check(s4.capped_heal(h, 5), "second heal ok")
	check(not s4.capped_heal(h, 5), "third heal refused")
	h.stages.atk = 1
	check(absf(h.stage_mult("atk") - 1.5) < 0.01, "+1 = 1.5x")
	h.stages.atk = 0
	for i in 3:
		s4._apply_stage(h, h, {"who": "self", "stat": "atk", "amount": 1})
	check(h.stages.atk == 2 and h.boost_uses == 2, "only 2 self-boosts per stay (stage %d)" % h.stages.atk)
	var bid := ""
	for cid in DB.DEFS:
		var tu := BattleUnit.from_critter(Rpg.make(cid, 40, false), 0, Vector2.ZERO, RandomNumberGenerator.new())
		if s4.is_beam(tu.signature):
			bid = cid
			break
	check(bid != "", "some critter has a beam signature")
	if bid != "":
		var s5 := make_sim(bid, bid, 40)
		s5.manual = false
		steps(s5, 60)
		var ua: BattleUnit = s5.alive_units(0)[0]
		var ub: BattleUnit = s5.alive_units(1)[0]
		ua.pos = Vector2(300, 300)
		ub.pos = Vector2(600, 300)
		ua.target = ub
		ub.target = ua
		ub.atk *= 3
		for uu in [ua, ub]:
			uu.state = "windup"
			uu.cur_move = uu.signature
			uu.state_t = 5.0
		var ha := ua.hp
		var hb := ub.hp
		s5._release(ua)
		check(not s5.clash.is_empty(), "beam clash started")
		steps(s5, 30)
		check(ua.hp == ha and ub.hp == hb, "no damage during the clash")
		steps(s5, 120)
		check(s5.clash.is_empty(), "clash resolved")
		check(ua.hp < ha and ub.hp == hb, "stronger beam won (a %d->%d, b %d->%d)" % [ha, ua.hp, hb, ub.hp])
	# 9. ability weather wears off after weather_time; a staggered critter is easier to catch
	var s6 := make_sim("sproutling", "pebblit")
	steps(s6, 30)
	s6.weather = "rain"
	s6.weather_left = 1.0
	steps(s6, 70)
	check(s6.weather == s6.base_weather and s6.weather_left < 0, "ability weather ended (%s)" % s6.weather)
	var wu: BattleUnit = s6.alive_units(1)[0]
	wu.state = "move"
	wu.guard_meter = 50.0
	var c0 := Rpg.catch_chance(wu, "tether_charm", null)
	wu.state = "stun"
	var c1 := Rpg.catch_chance(wu, "tether_charm", null)
	check(c1 > c0 * 1.4 or c1 >= float(Rpg.CAP.max_chance) - 0.001, "stagger raises catch chance (%.3f -> %.3f)" % [c0, c1])
	# 10. a pure self-boost locks once its boosts are used; heal moves count down
	var boost := {"name": "Test Puff", "kind": "self", "stage": {"stat": "def", "amount": 1, "who": "self"}, "power": 0}
	var bu: BattleUnit = s6.alive_units(0)[0]
	bu.boost_uses = 2
	check(s6.uses_left(bu, boost) == 0 and s6.move_locked(bu, boost) and not s6.call_move(0, boost), "used-up boost move is locked")
	check(s6.uses_left(bu, {"name": "Test Bloom", "kind": "bloom", "heal": 3}) == 2, "heal move shows 2 uses")
	print("MANUAL TEST %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(0 if fails == 0 else 1)
