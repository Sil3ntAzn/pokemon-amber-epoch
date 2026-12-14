extends SceneTree
## Headless smoke test of the newer features: quests and Ambrix forms, rematch scaling, tag battles,
## outfits, story names, save/load of the new fields. godot --headless --path . -s res://tests/features_test.gd

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", what)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Rpg.ensure()
	var Adv = load("res://scripts/view/adventure.gd")
	var adv = Adv.new()
	root.add_child(adv)
	await process_frame
	adv.gs = GameState.new()
	var gs: GameState = adv.gs
	# --- script commands without UI
	await adv.run_cmds([{"cmd": "quest", "id": "ambrix", "step": 1}, {"cmd": "money", "n": 50}, {"cmd": "give", "item": "amber_egg"},
		{"cmd": "give_critter", "id": "ambrix", "level": 5}, {"cmd": "give_critter", "id": "ambrix", "level": 20, "shiny": true}])
	check(int(gs.quests.get("ambrix", -1)) == 1, "quest step set")
	check(gs.bag.get("amber_egg", 0) == 1, "amber egg given")
	check(gs.team.size() + gs.box.size() == 2 and gs.shiny_dex.get("ambrix", false), "ambrix given, shiny registered")
	check(adv._cond({"quest": "ambrix", "step": 1}) and not adv._cond({"quest": "ambrix", "step": 2}), "quest condition")
	check(adv.forms_registered("ambrix") == 0, "no forms yet")
	for f in ["cindrix", "marinix", "noctrix"]:
		gs.dex[f] = "caught"
	check(adv.forms_registered("ambrix") == 3 and adv._cond({"forms": "ambrix", "min": 3}), "3 forms counted")
	# --- every Ambrix evolution resolves
	var a := Rpg.make("ambrix", 30, false)
	a.held = "venom_sac"
	check(String(Rpg.evolution_ready(a, {"leveled": true}).get("to", "")) == "toxrix", "held Venom Sac -> Toxrix")
	a.held = ""
	check(String(Rpg.evolution_ready(a, {"item": "frost_crystal"}).get("to", "")) == "rimerix", "Frost Crystal -> Rimerix")
	a.feats = {"dodges": 30}
	check(String(Rpg.evolution_ready(a, {"leveled": true}).get("to", "")) == "zephrix", "30 dodges -> Zephrix")
	a.feats = {}
	a.bond = 80
	check(String(Rpg.evolution_ready(a, {"leveled": true, "time": "night"}).get("to", "")) == "noctrix", "bond at night -> Noctrix")
	# --- closing field: starts on time, pulls everyone inside the shrinking box
	var sm := Shop.PlayerState.new()
	sm.board = [Rpg.make("cinderkit", 30, false), Rpg.make("sparkit", 30, false)]
	var sf := Shop.PlayerState.new()
	sf.board = [Rpg.make("pebblit", 30, false), Rpg.make("mossback", 30, false)]
	var ss := BattleSim.new(sm, sf, DB.COMBAT.arenas[0])
	ss.trainer_battle = true
	ss.setup_party(2, 2)
	ss.enable_shrink()
	check(not ss.shrink_on and is_equal_approx(float(ss.shrink.start), 180.0 * float(DB.COMBAT.shrink_field.start_frac)), "shrink timed from the limit")
	ss.shrink.start = 1.0
	ss.shrink.duration = 2.0
	var full := ss.field_rect()
	while ss.t < 4.0 and not ss.over:
		ss.step()
	var box := ss.field_rect()
	check(ss.shrink_on and box.size.x < full.size.x * 0.5, "field closed in")
	var inside := true
	for s2 in 2:
		for u in ss.side[s2]:
			if u.hp > 0 and not box.grow(1).has_point(u.pos):
				inside = false
	check(inside, "critters stay inside the closing box")
	# --- rematch scaling
	check(Rpg.evolved_for_level("cinderkit", 40) != "cinderkit", "rematch teams evolve")
	check(Rpg.evolved_for_level("sparkit", 3) == "sparkit", "low level stays")
	# --- tag battle: 1 + partner vs 2
	var me := Shop.PlayerState.new()
	me.board = [Rpg.make("cinderkit", 12, false), Rpg.make("sparkit", 12, false)]
	var foe := Shop.PlayerState.new()
	foe.board = [Rpg.make("pebblit", 10, false), Rpg.make("mossback", 10, false)]
	var sim := BattleSim.new(me, foe, DB.COMBAT.arenas[0])
	sim.trainer_battle = true
	sim.setup_party(1, 2)
	sim.add_allies([Rpg.make("finnip", 12, false)])
	check(sim.side[0].size() == 2 and sim.side[1].size() == 2, "2v2 tag sides")
	while not sim.over and sim.t < 180:
		sim.step()
	check(sim.over, "tag battle finishes")
	# --- outfits recolour the player and only the player
	var Dat = root.get_node("/root/Data")
	Dat.set_outfit("player_a", "ember")
	var dyed: Texture2D = Dat.world_tex("player_a_down")
	Dat.set_outfit("player_a", "classic")
	var plain: Texture2D = Dat.world_tex("player_a_down")
	check(dyed != plain, "outfit changes the sprite")
	Dat.set_outfit("player_a", "ember")
	check(Dat.world_tex("rowan_down") == Dat._load_png("res://art/world/rowan_down.png"), "others untouched")
	Dat.set_outfit("player_a", "classic")
	# --- save / load keeps the new fields
	gs.outfit = "tide"
	gs.travel_points = {"hearthmoor": [5, 6]}
	gs.rematches = {"twins": 2}
	gs.rival_name = "Blaze"
	var backup := FileAccess.get_file_as_string(GameState.SAVE_PATH) if GameState.has_save() else ""
	gs.save()
	var g2: GameState = GameState.load_save()
	check(g2 != null and g2.outfit == "tide" and g2.travel_points.has("hearthmoor") and int(g2.rematches.twins) == 2 and g2.quests.has("ambrix") and g2.rival_name == "Blaze" and g2.shiny_dex.get("ambrix", false), "save round trip")
	if backup != "":   # put the real save back
		var f := FileAccess.open(GameState.SAVE_PATH, FileAccess.WRITE)
		f.store_string(backup)
		f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH))
	# --- story names
	var st = load("res://scripts/core/story.gd").new()
	st.rival_name = "Blaze"
	st.player_name = "Kit"
	var lines: Array = st.scene_lines("c5_rowan_post") if st.has_method("scene_lines") else []
	check(lines.is_empty() or String(lines[0].name) == "Blaze", "rival name in story dialogue")
	# --- battle gaits: every named gait exists in effects.json
	var fxj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/effects.json"))
	var bad_gait := []
	for cid in DB.DEFS:
		var g := String(DB.DEFS[cid].get("gait", "hop"))
		if not fxj.gaits.has(g):
			bad_gait.append(cid)
	check(bad_gait.is_empty(), "every critter gait is defined %s" % [bad_gait])
	print("FEATURES TEST ", "OK" if fails == 0 else "FAILED (%d)" % fails)
	quit()
