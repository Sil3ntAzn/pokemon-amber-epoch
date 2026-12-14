extends SceneTree
## Infinite Fusion core engine test: weighted Head/Body stats, dual typing, abilities,
## combined learnsets, DNA Reverser, Unfuse, save round-trip, and live BattleSim.
## Run: godot --headless --path . -s res://tests/fusion_test.gd

var fails := 0

func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", msg)
	else:
		print("OK: ", msg)

func _initialize() -> void:
	Fusion.ensure()
	var a := Rpg.make("rexlet", 24, false)
	var b := Rpg.make("finnip", 18, false)
	b.shiny = true

	var p := Fusion.preview(a, b, false)
	check(p.ok, "preview succeeds")
	check(p.types.size() == 2 and p.types[0] == "Fire" and p.types[1] == "Water", "Fire + Water dual typing: %s" % str(p.types))
	check(p.level == 22, "normal splicer weighted level floor((48+18)/3)=22 (got %d)" % p.level)
	check(p.shiny and not p.double_shiny, "single shiny inheritance")

	var ps := Fusion.preview(a, b, true)
	check(ps.level == 24, "super splicer keeps max level 24 (got %d)" % ps.level)

	# Fuse and verify weighted Head/Body asymmetry on two species with differing ATK/HP
	var heavy := Rpg.make("titanshell", 30, false)
	var glass := Rpg.make("sparkit", 30, false)
	var f_hb := Fusion.fuse(heavy, glass, 0, true)
	var f_bh := Fusion.fuse(glass, heavy, 0, true)
	check(f_hb.is_fused() and f_bh.is_fused(), "both fusions marked fused")
	check(f_hb.hp != f_bh.hp or f_hb.atk != f_bh.atk, "Head/Body order affects weighted stats (%d/%d vs %d/%d)" % [f_hb.hp, f_hb.atk, f_bh.hp, f_bh.atk])
	check(f_hb.hp > f_bh.hp, "high-HP head yields more HP (%d > %d)" % [f_hb.hp, f_bh.hp])

	# Double fusion blocked
	check(not Fusion.can_fuse(f_hb, a).ok, "blocks fusing an already-fused critter")

	# DNA Reverser flips head <-> body
	var fused := Fusion.fuse(a, b, 0, true)
	var orig_name := fused.name
	var orig_types := fused.types.duplicate()
	check(Fusion.reverse(fused), "DNA Reverser succeeds")
	check(fused.fusion_head == "finnip" and fused.fusion_body == "rexlet", "reverser swaps head/body")
	check(fused.types[0] == "Water" and fused.types[1] == "Fire", "reverser flips typing: %s" % str(fused.types))
	check(fused.name != orig_name, "reverser updates fusion name (%s -> %s)" % [orig_name, fused.name])

	# Save/load round-trip via GameState.c2d / d2c
	var d := GameState.c2d(fused)
	var loaded := GameState.d2c(d)
	check(loaded.is_fused() and loaded.fusion_head == fused.fusion_head and loaded.fusion_body == fused.fusion_body, "save/load preserves fusion identity")
	check(loaded.name == fused.name and loaded.types == fused.types and loaded.hp == fused.hp and loaded.atk == fused.atk, "save/load preserves fusion name/types/stats")

	# Level up while fused + Unfuse transfers gained levels
	var lv_before := loaded.level
	Rpg.gain_xp(loaded, Rpg.xp_to_next(loaded.level, loaded.id) * 2, 100)
	check(loaded.level > lv_before, "fused critter levels up (%d -> %d)" % [lv_before, loaded.level])
	var parts := Fusion.unfuse(loaded)
	check(parts.size() == 2, "unfuse returns 2 parents")
	check(parts[0].id == "finnip" and parts[1].id == "rexlet", "unfuse restores original species")
	check(parts[0].level > 18 and parts[1].level > 24, "unfuse transfers gained levels (%d, %d)" % [parts[0].level, parts[1].level])

	# BattleSim runs cleanly with a fused BattleUnit
	var f_battle := Fusion.fuse(a, b, 0, true)
	var foe := Rpg.make("trikelet", 20, false)
	var sim := BattleSim.new({"board": [f_battle], "tier": 1}, {"board": [foe], "tier": 1}, {}, 42)
	var u0: BattleUnit = sim.side[0][0]
	check(u0.fusion_head == "rexlet" and u0.fusion_body == "finnip", "BattleUnit carries fusion_head/body")
	check(u0.types == f_battle.types, "BattleUnit inherits fused dual types")
	sim.run_to_end()
	check(sim.over, "BattleSim finishes cleanly with a fused unit")

	# Cross-fusion: Real Mesozoic Pokemon (Tyrantrum) + Original Critter (Tyrannoblaze)
	var pk := Rpg.make("tyrantrum", 40, false)
	var og := Rpg.make("tyrannoblaze", 40, false)
	var cross := Fusion.fuse(pk, og, 0, true)
	check(cross != null and cross.is_fused(), "Pokemon x Original Critter fusion succeeds (%s: %s)" % [cross.name, str(cross.types)])
	check(cross.types.size() == 2 and cross.types[0] == "Rock" and cross.types[1] == "Dragon", "Tyrantrum + Tyrannoblaze typing: %s" % str(cross.types))

	# Mid-battle Mega Evolution via held Mega Stone (Charizard + Charizardite X -> Mega Charizard X)
	var zard := Rpg.make("charizard", 45, false)
	zard.held = "charizardite_x"
	var foe2 := Rpg.make("aurorus", 45, false)
	var msim := BattleSim.new({"board": [zard], "tier": 1}, {"board": [foe2], "tier": 1}, {}, 99)
	msim.step()
	var uz: BattleUnit = msim.side[0][0]
	check(uz.can_ascend, "Charizard holding Charizardite X enables Mega Evolve [M]")
	check(msim.request_ascend(0), "request_ascend triggers Mega Evolution")
	check(uz.id == "mega_charizard_x" and "Dragon" in uz.types, "Charizard transformed into Mega Charizard X (%s)" % str(uz.types))
	msim.run_to_end()
	check(msim.over, "Mega Evolution battle completes cleanly")

	# Triple Fusion: Three Legendary Fossils (Aeonyx + Cryodon + Voltaptera -> Primal Triolith)
	var f1 := Rpg.make("aeonyx", 60, false)
	var f2 := Rpg.make("cryodon", 60, false)
	var f3 := Rpg.make("voltaptera", 60, false)
	var trecs := Fusion.triple_recipes([f1, f2, f3])
	var tri_rec := {}
	for r in trecs:
		if r.id == "primal_triolith":
			tri_rec = r
	check(not tri_rec.is_empty() and bool(tri_rec.ready), "Three Legendary Fossils Triple Fusion recipe ready")
	var tri := Fusion.triple_fuse("primal_triolith", tri_rec.matches)
	check(tri != null and tri.id == "primal_triolith" and tri.level == 60, "Triple Fusion created Primal Triolith Lv60")

	print("FUSION TEST %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	quit()
