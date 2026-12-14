extends SceneTree
## Opens the Critter Grid practice board, answers one cell wrong, then fills all 9 through the picker,
## and screenshots it. Leaves user://critter_grid.cfg as it was. godot --path . -s res://tests/grid_preview.gd -- <out_prefix>

var prefix := ""
var adv: Node


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	prefix = a[0] if a.size() > 0 else "user://grid"
	change_scene_to_file("res://scenes/adventure.tscn")
	_run.call_deferred()


func _wait(sec: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < sec * 1000.0:
		await process_frame


func _find(n: Node, cls: String, txt := "") -> Node:
	if n.is_class(cls) and n.is_visible_in_tree() and (txt == "" or String(n.get("text")) == txt):
		return n
	for c in n.get_children():
		var r := _find(c, cls, txt)
		if r:
			return r
	return null


func _top() -> Node:
	var kids: Array = adv.layer.get_children()
	return kids[kids.size() - 1]


func _labels(n: Node, out: Array) -> void:
	if n is Label and n.is_visible_in_tree():
		out.append(n.text)
	for c in n.get_children():
		_labels(c, out)


func _run() -> void:
	var keep := FileAccess.get_file_as_string("user://critter_grid.cfg")
	await _wait(1.5)
	adv = current_scene
	adv.critter_grid(true)
	await _wait(0.6)
	root.get_viewport().get_texture().get_image().save_png(prefix + "_1_empty.png")
	# find the board's grid object through a fresh copy with the same clues: read clues off the screen instead
	var CG = load("res://scripts/core/critter_grid.gd")
	var fails := 0
	for step in 10:
		var plus := _find(_top(), "Button", "+")
		if plus == null:
			break
		plus.pressed.emit()
		await _wait(0.3)
		var txt: Array = []
		_labels(_top(), txt)
		var head: String = txt[0]
		var parts := head.split("  ×  ")
		var g = CG.new(CG.all_ids())
		var rc: Dictionary = {}
		var cc: Dictionary = {}
		for cl in g.G.clues:
			if cl.label == parts[0]:
				rc = cl
			if cl.label == parts[1]:
				cc = cl
		var used: Array = []
		var pick := ""
		var wrong := ""
		for k in g.pool:
			if g.fits(k, rc) and g.fits(k, cc):
				var le: LineEdit = _find(_top(), "LineEdit")
				le.text = String(DB.DEFS[k].name)
				le.text_changed.emit(le.text)
				await process_frame
				var b: Button = _find(_top(), "Button", String(DB.DEFS[k].name))
				if b and not b.disabled:
					pick = k
					break
			elif wrong == "":
				wrong = k
		if step == 0:
			pick = wrong   # first try a wrong answer
		if pick == "":
			print("no free answer for ", head)
			fails += 1
			break
		var le2: LineEdit = _find(_top(), "LineEdit")
		le2.text = String(DB.DEFS[pick].name)
		le2.text_changed.emit(le2.text)
		await process_frame
		le2.text_submitted.emit(le2.text)
		await _wait(0.3)
		if step == 0:
			var t2: Array = []
			_labels(_top(), t2)
			if not t2.any(func(t): return String(t).contains("doesn't fit")):
				fails += 1
				print("FAIL: wrong answer not rejected")
			root.get_viewport().get_texture().get_image().save_png(prefix + "_2_wrong.png")
	await _wait(0.4)
	var t3: Array = []
	_labels(_top(), t3)
	if not t3.any(func(t): return String(t).contains("Grid complete")):
		fails += 1
		print("FAIL: grid not completed: ", t3.slice(0, 3))
	root.get_viewport().get_texture().get_image().save_png(prefix + "_3_done.png")
	if keep == "":
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://critter_grid.cfg"))
	else:
		var f := FileAccess.open("user://critter_grid.cfg", FileAccess.WRITE)
		f.store_string(keep)
	print("GRID PREVIEW %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	quit()
