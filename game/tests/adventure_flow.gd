extends SceneTree
## Plays the Adventure slice through the real UI: godot --path game -s res://tests/adventure_flow.gd -- <out_prefix>
## Auto-advances dialogue, answers modals, drives battles (throws charms with timing presses), and runs the
## Prologue's event scripts in order. Prints a log and saves screenshots of key moments.

var adv: Node
var prefix := ""
var t := 0.0
var shots := {}
var stage := 0
var log_lines := []
var waiting := false


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	prefix = a[0] if a.size() > 0 else "user://adv"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH))
	change_scene_to_file("res://scenes/adventure.tscn")


func _shot(tag: String) -> void:
	if shots.has(tag):
		return
	shots[tag] = true
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, tag])


func _buttons(n: Node) -> Array:
	var out := []
	for c in n.get_children():
		if c is Button and c.is_visible_in_tree() and not c.disabled:
			out.append(c)
		out += _buttons(c)
	return out


const PREFER := ["Confirm", "OK", "Choose Rexlet", "Choose Cinderex", "Choose Cinderkit", "Start new", "Continue", "Got it"]


func _process(delta: float) -> bool:
	t += delta
	adv = current_scene
	if adv == null or t < 1.0:
		return false
	# dialogue
	if adv.dlg != null:
		if not shots.has("dialogue_void") and stage == 1:
			_shot("dialogue_void")
		adv._pressed = true
	# battles
	for b in adv.layer.get_children():
		if b.has_method("_throw") and b.get("sim") != null:
			b.view.speed = 2.0
			var sim: BattleSim = b.sim
			if sim.t > 3.0:
				_shot("battle_%s" % b.info.get("kind", "x"))
			if sim.wild and not sim.over:
				var w := sim.wild_unit()
				if w and float(w.hp) / w.max_hp < 0.45 and sim.charm.is_empty() and sim.tether.is_empty():
					b._throw()
				if not sim.tether.is_empty():
					_shot("tether")
					if sim.timing_ring() < 0.05:
						b._throw()
			if b.picker_mode == "faint":
				_shot("picker_faint")
				var heal: Array = sim.bench[0].filter(func(c): return c.cur_hp > 0)
				if heal.size() > 0:
					b._choose(heal[0], "faint", null)
			elif b.picker_mode == "switch":
				_shot("picker_switch")
				var heal2: Array = sim.bench[0].filter(func(c): return c.cur_hp > 0)
				var outs := sim.alive_units(0)
				if heal2.size() > 0 and outs.size() > 0:
					b._choose(heal2[0], "switch", outs[0])
					log_lines.append("voluntary switch at %.1fs -> %s" % [sim.t, heal2[0].name])
				b._close_picker()
			elif sim.trainer_battle and sim.t > 6.0 and not shots.has("picker_switch") and sim._bench_healthy(0) > 0 and sim.call_ready("switch"):
				b.open_picker("switch")
			return false
	# modals
	var bs := _buttons(adv.layer)
	if adv.dlg == null and bs.size() > 0 and not waiting:
		for want in PREFER:
			for b in bs:
				if b.text.begins_with(want):
					if b.text.begins_with("Choose"):
						_shot("starter")
					if b.text == "Confirm":
						_shot("creation")
					b.pressed.emit()
					return false
	match stage:
		0:
			adv.new_game()
			stage = 1
		1:
			if adv.world != null and adv.gs.map == "farmhouse_loft" and not adv.busy:
				_shot("loft")
				log_lines.append("intro done: player %s, rival %s" % [adv.gs.player_name, adv.gs.rival_name])
				stage = 2
		2:
			_run("wren_talk", 3)
		3:
			adv.enter_map("hearthmoor", Vector2i(14, 3), "up")
			stage = 4
		4:
			if adv.world and not adv.busy:
				Input.action_press("ui_up")
				waiting = true
				stage = 5
				t = 1.0
		5:
			if t > 1.6:
				Input.action_release("ui_up")
				waiting = false
				log_lines.append("walked to %s on %s" % [str(adv.gs.pos), adv.gs.map])
				_shot("town")
				stage = 6
		6:
			if not adv.busy and adv.gs.map == "lab":
				_shot("lab")
				_run("lab_table", 7)
			elif not adv.busy and adv.gs.map == "hearthmoor":
				_run("professor_stop", 6)
		7:
			_run("merchant_talk", 8)
		8:
			_run("professor_talk", 9)
		9:
			_run("wren_talk", 10)
		10:
			if not adv.busy:
				adv.enter_map("route1", Vector2i(10, 28), "up")
				stage = 11
		11:
			if not adv.busy and adv.world:
				_shot("route1")
				adv.busy = true
				_wilds_and_trainers()
				stage = 12
		12:
			pass
		13:
			_run("ezra_talk", 14)
		14:
			if not adv.busy:
				_shot("end")
				log_lines.append("flags: %s" % str(adv.gs.flags.keys()))
				log_lines.append("badges %s, team %s, box %d, dex %d, bag %s" % [str(adv.gs.badges), str(adv.gs.team.map(func(c): return "%s Lv%d" % [c.display_name(), c.level])), adv.gs.box.size(), adv.gs.dex.size(), str(adv.gs.bag)])
				log_lines.append("saved: %s" % str(GameState.has_save()))
				for l in log_lines:
					print(l)
				print("ADVENTURE FLOW OK")
				return true
	if t > 900:
		for l in log_lines:
			print(l)
		print("ADVENTURE FLOW TIMEOUT at stage %d" % stage)
		return true
	return false


func _run(sid: String, next: int) -> void:
	if adv.busy:
		return
	stage = -100
	log_lines.append("script %s" % sid)
	await adv._run_script_id(sid)
	log_lines.append("  -> flags now %d, team %d" % [adv.gs.flags.size(), adv.gs.team.size()])
	stage = next


func _wilds_and_trainers() -> void:
	for i in 4:
		var c := Rpg.make(["sparkit", "pebblit", "mossback", "gloomoth"][i], 4, false)
		var r: Dictionary = await adv.battle_wild(c)
		log_lines.append("wild %s: winner %d caught %s fled %s" % [c.name, r.winner, str(r.caught), str(r.fled)])
		adv.gs.heal_all()
	for tr in [{"name": "Youngster Tam", "sprite": "youngster", "team": [["sparkit", 4], ["pebblit", 5]], "money": 120}, {"name": "Lass Bea", "sprite": "lass", "team": [["wisplet", 5], ["mossback", 6]], "money": 150}]:
		var r: Dictionary = await adv.battle_trainer(tr, false)
		log_lines.append("trainer %s: winner %d" % [tr.name, r.winner])
		adv.gs.heal_all()
	adv.busy = false
	stage = 13
