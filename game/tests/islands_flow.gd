extends SceneTree
## Plays the island chapters' story scripts in order through the real Adventure screen, with a ready-made team.
## godot --path . -s res://tests/islands_flow.gd -- <out_prefix> <chapter>
## Backs up the player's Adventure save first and puts it back at the end.
## Auto-advances dialogue, drives battles at triple speed, logs flags and saves a screenshot per step.

var adv: Node
var prefix := ""
var chapter := "1"
var log_lines := []
var backup := ""
var fails := 0
var last_sim = null

const STEPS := {
	"1": [
		["setup", ["rexlet", 19], ["cinderpup", 18], ["pebblit", 18], ["pteryl", 17]],
		["flags", "has_starter", "got_dex", "route_open", "badge1", "prologue_done"],
		["script", "ezra_talk_skip"],
		["script", "ferry_talk"], ["expect_map", "cinder_pier"], ["shot", "pier"],
		["map", "route2", 10, 37, "up"], ["shot", "route2"],
		["map", "cinderreach", 15, 23, "up"], ["script", "c1_arrive_go"], ["expect_flag", "c1_arrived"], ["shot", "town"],
		["script", "ember_ring_door"], ["expect_map", "cinderreach"],
		["map", "route3", 30, 7, "right"], ["script", "c1_talon_go"], ["expect_flag", "talon1_done"], ["shot", "route3"],
		["map", "spiral_cave", 8, 10, "up"], ["script", "spiral_fossil_pickup"], ["expect_flag", "got_spiral_fossil"],
		["map", "cinderreach", 15, 7, "up"], ["script", "ember_ring_door"], ["expect_map", "ember_ring"], ["shot", "ember_ring"],
		["heal"], ["script", "bram_talk"], ["expect_flag", "badge2"],
		["map", "cinderreach", 4, 6, "up"], ["script", "tunnel6_door"], ["expect_map", "tunnel6_1"], ["shot", "tunnel6"],
		["map", "tunnel6_2", 12, 9, "up"], ["heal"], ["script", "c1_tunnel_go"], ["expect_flag", "ch1_done"], ["shot", "depths"],
		["map", "cinder_pier", 10, 10, "down"], ["script", "pier_ferry_talk"], ["expect_map", "mire_landing"], ["shot", "mire_landing"],
	],
	"2": [
		["setup", ["rexlet", 25], ["cinderpup", 24], ["pebblit", 24], ["pteryl", 24], ["pyrrhosk", 24]],
		["flags", "has_starter", "got_dex", "route_open", "badge1", "prologue_done", "badge2", "ch1_done"],
		["map", "route4", 9, 46, "up"], ["shot", "route4"],
		["map", "lanternmire", 15, 25, "up"], ["script", "c2_arrive_go"], ["expect_flag", "c2_arrived"], ["shot", "lanternmire"],
		["script", "lantern_hall_door"], ["expect_map", "lantern_hall"], ["shot", "lantern_hall"],
		["heal"], ["script", "lys_talk"], ["expect_flag", "badge3"],
		["map", "lanternmire", 15, 18, "up"], ["heal"], ["script", "c2_talon_go"], ["expect_flag", "lanterns_saved"], ["expect_map", "lantern_ruins"],
		["script", "c2_vesper_go"], ["expect_flag", "c2_vesper_seen"], ["shot", "ruins"],
		["map", "accord_warehouse", 3, 7, "right"], ["heal"], ["script", "c2_morrowisp_go"], ["expect_flag", "ch2_done"], ["shot", "warehouse"],
		["map", "lanternmire", 20, 2, "up"], ["script", "canopy_gate"], ["expect_map", "route5"], ["shot", "route5"],
	],
	"7": [
		["setup", ["rexlet", 55], ["sproutling", 54], ["pebblit", 54], ["pteryl", 54], ["puddlefin", 55], ["thalassyr", 55]],
		["flags", "has_starter", "badge1", "badge2", "ch1_done", "badge3", "ch2_done", "badge4", "ch3_done", "badge5", "ch4_done", "badge6", "badge7", "ch6_done", "c6_roof_done"],
		["map", "voltspire", 6, 26, "up"], ["script", "volt_ferry_talk"], ["expect_map", "crown_landing"],
		["map", "route10", 10, 45, "up"], ["shot", "route10"],
		["map", "crown_village", 16, 28, "up"], ["shot", "crown_village"], ["script", "rook_gate_talk"],
		["map", "summit_path", 11, 27, "up"], ["heal"], ["script", "f_fm_go"], ["expect_flag", "f_fm_done"], ["shot", "summit_path"],
		["heal"], ["script", "f_vesper_go"], ["expect_flag", "f_vesper_done"],
		["script", "summit_top"], ["expect_map", "crown_summit"], ["shot", "summit"], ["heal"], ["script", "f_hale_go"], ["expect_flag", "ch7_done"],
	],
	"8": [
		["setup", ["rexlet", 62], ["sproutling", 61], ["pebblit", 61], ["pteryl", 61], ["puddlefin", 62], ["aurelith", 62]],
		["flags", "has_starter", "badge1", "badge2", "ch1_done", "badge3", "ch2_done", "badge4", "ch3_done", "badge5", "ch4_done", "badge6", "badge7", "ch6_done", "c6_roof_done", "ch7_done"],
		["map", "crown_village", 25, 6, "up"], ["script", "summit_hall_door"], ["expect_map", "summit_hall"], ["heal"], ["script", "rook_talk"], ["expect_flag", "badge8"],
		["map", "crown_village", 32, 15, "right"], ["script", "route11_gate"], ["expect_map", "route11"], ["shot", "route11"],
		["map", "basalt_caverns", 27, 7, "up"], ["heal"], ["script", "rowan_final_go"], ["expect_flag", "rowan_final_done"], ["shot", "caverns"],
		["script", "council_door"], ["expect_map", "council_hall"], ["shot", "council"],
		["heal"], ["script", "council_ash_talk"], ["expect_flag", "beat_ash"], ["heal"], ["script", "council_nerei_talk"], ["expect_flag", "beat_nerei"],
		["heal"], ["script", "council_sylvan_talk"], ["expect_flag", "beat_sylvan"], ["heal"], ["script", "council_vex_talk"], ["expect_flag", "beat_vex"],
		["script", "champion_door"], ["expect_map", "champion_room"], ["heal"], ["script", "aurora_talk"], ["expect_flag", "champion"], ["expect_flag", "postgame"],
	],
	"2b": [
		["setup", ["rexlet", 25], ["cinderpup", 24], ["pebblit", 24], ["pteryl", 24], ["pyrrhosk", 24]],
		["flags", "has_starter", "badge1", "badge2", "ch1_done", "badge3", "c2_arrived", "lanterns_saved", "c2_vesper_seen"],
		["map", "accord_warehouse", 3, 7, "right"], ["heal"], ["script", "c2_morrowisp_go"], ["expect_flag", "ch2_done"], ["shot", "warehouse"],
	],
	"3b": [
		["setup", ["rexlet", 31], ["cinderpup", 30], ["pebblit", 30], ["pteryl", 30], ["pyrrhosk", 31], ["morrowisp", 30]],
		["flags", "has_starter", "badge1", "badge2", "ch1_done", "badge3", "ch2_done", "c3_arrived", "badge4", "c3_tower_done", "c3_grove_done"],
		["map", "turbine_roof", 9, 14, "up"], ["heal"], ["script", "c3_roof_go"], ["expect_flag", "ch3_done"],
	],
	"3": [
		["setup", ["rexlet", 31], ["cinderpup", 30], ["pebblit", 30], ["pteryl", 30], ["pyrrhosk", 31], ["morrowisp", 30]],
		["flags", "has_starter", "got_dex", "route_open", "badge1", "prologue_done", "badge2", "ch1_done", "badge3", "ch2_done", "got_spiral_fossil"],
		["map", "route6", 14, 37, "up"], ["shot", "route6"],
		["map", "voltspire", 21, 35, "up"], ["script", "c3_arrive_go"], ["expect_flag", "c3_arrived"], ["shot", "voltspire"],
		["give", "spiral_fossil"], ["script", "museum_door"],
		["script", "turbine_hall_door"], ["expect_map", "turbine_hall_in"], ["heal"], ["script", "tobi_talk"], ["expect_flag", "badge4"],
		["map", "voltspire", 19, 7, "up"], ["script", "accord_tower_door"], ["expect_map", "accord_archive"], ["script", "c3_tower_go"], ["expect_flag", "c3_tower_done"],
		["map", "voltspire", 36, 1, "up"], ["script", "grove_gate"], ["expect_map", "lightning_grove"], ["heal"], ["script", "c3_grove_go"], ["expect_flag", "c3_grove_done"], ["shot", "grove"],
		["map", "voltspire", 8, 7, "up"], ["script", "turbine_hall_door"], ["expect_map", "turbine_roof"], ["heal"], ["script", "c3_roof_go"], ["expect_flag", "ch3_done"],
		["map", "voltspire", 6, 26, "up"], ["script", "volt_ferry_talk"], ["expect_map", "dune_landing"],
	],
	"4": [
		["setup", ["rexlet", 37], ["cinderpup", 36], ["pebblit", 36], ["pteryl", 36], ["pyrrhosk", 37], ["fulgaron", 37]],
		["flags", "has_starter", "got_dex", "route_open", "badge1", "prologue_done", "badge2", "ch1_done", "badge3", "ch2_done", "badge4", "ch3_done"],
		["map", "route7", 10, 41, "up"], ["shot", "route7"],
		["map", "sandhollow", 15, 29, "up"], ["script", "c4_arrive_go"], ["expect_flag", "c4_arrived"], ["shot", "sandhollow"],
		["script", "palace_door"], ["expect_map", "desert_palace"], ["shot", "palace"], ["heal"], ["script", "mika_talk"], ["expect_flag", "badge5"],
		["script", "talon_fossil_pickup"], ["expect_flag", "got_talon_fossil"],
		["script", "palace_stair"], ["expect_map", "talon_hideout"], ["shot", "hideout"],
		["heal"], ["script", "c4_hideout_go"], ["expect_flag", "c4_fm_done"],
		["heal"], ["script", "c4_vesper_go"], ["expect_flag", "c4_vesper_done"],
		["heal"], ["script", "c4_hale_go"], ["expect_flag", "ch4_done"],
		["map", "dune_landing", 10, 10, "down"], ["script", "dune_ferry_talk"], ["expect_map", "wyrm_landing"],
	],
	"5": [
		["setup", ["rexlet", 43], ["sproutling", 42], ["pebblit", 42], ["pteryl", 42], ["puddlefin", 43], ["sarcolith", 43]],
		["flags", "has_starter", "got_dex", "route_open", "badge1", "prologue_done", "badge2", "ch1_done", "badge3", "ch2_done", "badge4", "ch3_done", "badge5", "ch4_done"],
		["map", "wyrmrest", 15, 22, "up"], ["script", "w_arrive_go"], ["expect_flag", "w_arrived"], ["shot", "wyrmrest"],
		["map", "route8", 20, 3, "left"], ["shot", "route8"], ["heal"], ["script", "w_nest_go"], ["expect_flag", "w_nest_done"],
		["map", "wyrmrest", 16, 6, "up"], ["script", "relic_hall_door"], ["expect_map", "relic_hall"], ["heal"], ["script", "odessa_talk"], ["expect_flag", "badge6"],
		["map", "wyrmrest", 26, 19, "down"], ["script", "w_captain_talk"], ["expect_map", "rime_landing"],
	],
	"6": [
		["setup", ["rexlet", 50], ["sproutling", 49], ["pebblit", 49], ["pteryl", 49], ["puddlefin", 50], ["sarcolith", 50]],
		["flags", "has_starter", "got_dex", "route_open", "badge1", "prologue_done", "badge2", "ch1_done", "badge3", "ch2_done", "badge4", "ch3_done", "badge5", "ch4_done", "badge6"],
		["map", "route9", 10, 36, "up"], ["shot", "route9"],
		["map", "rimeholt", 15, 26, "up"], ["script", "c6_arrive_go"], ["expect_flag", "c6_arrived"], ["shot", "rimeholt"],
		["heal"], ["script", "c6_rowan_go"], ["expect_flag", "c6_rowan_done"],
		["script", "tide_hall_door"], ["expect_map", "tide_hall"], ["heal"], ["script", "juno_talk"], ["expect_flag", "badge7"], ["expect_map", "glacier"], ["shot", "glacier"],
		["heal"], ["script", "c6_vesper_go"], ["expect_flag", "ch6_vesper_done"], ["expect_map", "rime_bay"],
		["heal"], ["script", "c6_bay_go"], ["expect_flag", "ch6_done"], ["expect_map", "accord_roof"],
		["script", "c6_roof_go"], ["expect_flag", "c6_roof_done"], ["shot", "roof"],
	],
}


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	prefix = a[0] if a.size() > 0 else "user://isl"
	chapter = a[1] if a.size() > 1 else "1"
	var sp := ProjectSettings.globalize_path(GameState.SAVE_PATH)
	if FileAccess.file_exists(GameState.SAVE_PATH):
		backup = sp + ".islands_test_backup"
		DirAccess.copy_absolute(sp, backup)
	change_scene_to_file("res://scenes/adventure.tscn")
	_run.call_deferred()


func _wait(sec: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < sec * 1000.0:
		await process_frame


func _process(_delta: float) -> bool:
	adv = current_scene
	if adv == null:
		return false
	if adv.get("dlg") != null:
		adv._pressed = true
	for b in adv.layer.get_children():
		if b.has_method("_throw") and b.get("sim") != null:
			b.view.speed = 3.0
			var sim: BattleSim = b.sim
			last_sim = sim
			if b.picker_mode == "faint":
				var heal: Array = sim.bench[0].filter(func(c): return c.cur_hp > 0)
				if heal.size() > 0:
					b._choose(heal[0], "faint", null)
			elif b.picker_mode != "":
				b._close_picker()
	return false


func _run() -> void:
	await _wait(1.5)
	adv = current_scene
	adv.gs = GameState.new()
	var gs = adv.gs
	gs.player_name = "Kit"
	gs.rival_name = "Rowan"
	gs.rival_starter = "finnip"
	for st in STEPS[chapter]:
		var k: String = st[0]
		match k:
			"setup":
				for i in range(1, st.size()):
					var c = Rpg.make(Rpg.evolved_for_level(String(st[i][0]), int(st[i][1])), int(st[i][1]), false)   # a real team would have evolved
					if i == 1:
						c.keep = true
					gs.add_critter(c)
			"flags":
				for i in range(1, st.size()):
					gs.flags[st[i]] = true
				gs.badges = []
				for bi in range(1, 9):
					if gs.flags.get("badge%d" % bi, false):
						gs.badges.append("Badge %d" % bi)
			"heal":
				gs.heal_all()
			"give":
				gs.give(String(st[1]))
			"map":
				adv.enter_map(String(st[1]), Vector2i(int(st[2]), int(st[3])), String(st[4]))
				await _wait(0.8)
			"script":
				if not adv.SCRIPTS.has(st[1]):
					if st[1] != "ezra_talk_skip":
						_fail("missing script %s" % st[1])
					continue
				log_lines.append("run %s" % st[1])
				adv.busy = false
				gs.flags.erase("last_battle_won")
				last_sim = null
				await adv.run_cmds(adv.SCRIPTS[st[1]])
				if last_sim != null:
					var ls: BattleSim = last_sim
					var foes := []
					for u in ls.side[1]:
						foes.append("%s %d/%d" % [u.id, u.hp, u.max_hp])
					var mine := []
					for u in ls.side[0]:
						mine.append("%s %d/%d%s" % [u.id, u.hp, u.max_hp, " (protect)" if u.protected else (" (ally)" if u.ally else "")])
					log_lines.append("  sim: winner %d reason '%s' t %.0f/%.0f rule '%s' | mine %s | foes %s" % [ls.winner, ls.fail_reason, ls.t, ls.time_limit, ls.rule, mine, foes])
				if gs.flags.has("last_battle_won"):
					log_lines.append("  battle won: %s  team hp: %s" % [gs.flags["last_battle_won"], gs.team.map(func(c): return c.cur_hp)])
				adv.busy = false
				await _wait(0.6)
			"expect_flag":
				if not gs.flags.get(st[1], false):
					_fail("flag %s not set" % st[1])
				else:
					log_lines.append("  ok flag %s" % st[1])
			"expect_map":
				if String(gs.map) != String(st[1]):
					_fail("expected map %s, on %s" % [st[1], gs.map])
				else:
					log_lines.append("  ok map %s" % st[1])
			"shot":
				await _wait(0.3)
				root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, st[1]])
	log_lines.append("team: %s" % [gs.team.map(func(c): return "%s Lv%d" % [c.name, c.level])])
	log_lines.append("badges: %s  money: %d" % [gs.badges, gs.money])
	for l in log_lines:
		print(l)
	print("ISLANDS FLOW ", "OK" if fails == 0 else "FAILED (%d)" % fails)
	if backup != "":
		DirAccess.copy_absolute(backup, ProjectSettings.globalize_path(GameState.SAVE_PATH))
		DirAccess.remove_absolute(backup)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH))
	quit()


func _fail(msg: String) -> void:
	fails += 1
	log_lines.append("  FAIL " + msg)
