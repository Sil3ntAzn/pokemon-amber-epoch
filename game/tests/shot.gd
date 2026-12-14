extends SceneTree
## Screenshot helper: godot --path game -s res://tests/shot.gd -- <scene> <out_prefix> <seconds,...>
## Opens a scene in a real window and saves PNGs at the given times.

var times: Array = []
var prefix := ""
var t := 0.0
var i := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var scene: String = args[0] if args.size() > 0 else "res://scenes/demo.tscn"
	prefix = args[1] if args.size() > 1 else "user://shot"
	times = Array((args[2] if args.size() > 2 else "3").split(",")).map(func(x): return float(x))
	change_scene_to_file(scene)


func _process(delta: float) -> bool:
	t += delta
	if i < times.size() and t >= times[i]:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("%s_%d.png" % [prefix, i])
		i += 1
	return i >= times.size()
