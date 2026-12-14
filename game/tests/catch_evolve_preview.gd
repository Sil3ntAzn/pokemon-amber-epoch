extends SceneTree
## Plays a whole 4-trainer Catch & Evolve Cup from the title (auto-clicks the first sensible button, battles on auto),
## screenshots each screen. godot --path . -s res://tests/catch_evolve_preview.gd -- <out_prefix>

var prefix := ""
var adv: Node
var shots := {}


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	prefix = a[0] if a.size() > 0 else "user://ce"
	change_scene_to_file("res://scenes/adventure.tscn")
	_run.call_deferred()


func _wait(sec: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < sec * 1000.0:
		await process_frame


func _buttons(n: Node, out: Array) -> void:
	if n is Button and n.is_visible_in_tree() and not n.disabled:
		out.append(n)
	for c in n.get_children():
		_buttons(c, out)


func _labels(n: Node, out: Array) -> void:
	if n is Label and n.is_visible_in_tree():
		out.append(n.text)
	for c in n.get_children():
		_labels(c, out)


func _in_battle(n: Node) -> bool:
	if n.get("dojo_panel") != null or n.get_script() and String(n.get_script().resource_path).ends_with("adv_battle.gd"):
		return true
	for c in n.get_children():
		if _in_battle(c):
			return true
	return false


func _run() -> void:
	await _wait(1.5)
	adv = current_scene
	var save_cfg := FileAccess.get_file_as_string("user://catch_evolve.cfg")
	adv.catch_evolve()
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 600000:
		await _wait(0.6)
		Engine.time_scale = 3.0
		var txt: Array = []
		_labels(adv.layer, txt)
		var head: String = txt[0] if txt.size() > 0 else ""
		for key in ["how many", "Draft", "Round 1", "Semifinal", "Final", "Step 1", "Step 2", "Step 3", "Champion", "Runner-up", "Top 4", "Out in"]:
			var hit := txt.any(func(t): return String(t).contains(key))
			if hit and not shots.has(key):
				shots[key] = true
				Engine.time_scale = 1.0
				await _wait(0.4)
				root.get_viewport().get_texture().get_image().save_png("%s_%02d_%s.png" % [prefix, shots.size(), key.replace(" ", "_")])
				print("shot ", key)
		if txt.any(func(t): return String(t).contains("Cups won")):
			print("RESULT: ", txt.slice(0, 2))
			break
		var bs: Array = []   # only the topmost modal's buttons (the title menu sits underneath)
		var kids: Array = adv.layer.get_children()
		for i in range(kids.size() - 1, -1, -1):
			_buttons(kids[i], bs)
			if not bs.is_empty():
				break
		bs = bs.filter(func(b): return not (b.text.begins_with("Reroll") or b.text == "Forfeit" or b.text == "Skip"))
		if not bs.is_empty() and not _in_battle(root):
			bs[0].pressed.emit()
	Engine.time_scale = 1.0
	if save_cfg == "":
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://catch_evolve.cfg"))
	else:
		var f := FileAccess.open("user://catch_evolve.cfg", FileAccess.WRITE)
		f.store_string(save_cfg)
	quit()
