extends SceneTree
## Prints a map as text: '.' free, '#' blocked, 'N' NPC/trainer, 'S' sign/object. godot --headless --path . -s res://tests/map_ascii.gd -- <map>

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	load("res://scripts/core/db.gd").ensure()
	load("res://scripts/core/rpg.gd").ensure()
	var gs = load("res://scripts/core/game_state.gd").new()
	var w = load("res://scripts/view/world.gd").new()
	root.add_child(w)
	w.load_map(a[0], gs)
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/maps/%s.json" % a[0]))
	var mark := {}
	for n in m.get("npcs", []) + m.get("trainers", []):
		mark[Vector2i(n.at[0], n.at[1])] = "N"
	print("   " + "".join(range(int(m.w)).map(func(x): return str(x % 10))))
	for y in int(m.h):
		var row := ""
		for x in int(m.w):
			var p := Vector2i(x, y)
			row += mark.get(p, "#" if w.blocked(p) else ".")
		print("%2d %s" % [y, row])
	quit()
