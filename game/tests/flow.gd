extends SceneTree
## Plays the real game UI automatically: godot --path game -s res://tests/flow.gd -- <out_prefix> [rounds]
## Each round: buy what it can afford, play it, start the battle, screenshot, skip, continue.

var main: Node
var prefix := ""
var rounds := 6
var t := 0.0
var step := 0
var wait := 0.0
var shots := 0
var round_n := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	prefix = a[0] if a.size() > 0 else "user://flow"
	rounds = int(a[1]) if a.size() > 1 else 6
	change_scene_to_file("res://scenes/main.tscn")


func _shot(tag: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, tag])


func _process(delta: float) -> bool:
	t += delta
	wait -= delta
	if wait > 0:
		return false
	main = current_scene
	match step:
		0:
			if t > 1.0:
				main.new_game()
				step = 1
				wait = 0.6
		1:
			var me = main.me
			while me.gold >= 3 and me.shop.size() > 0 and me.hand.size() < 10:
				main._buy(0)
			while me.hand.size() > 0 and me.board.size() < 7:
				main.sel = {"zone": "hand", "idx": 0}
				main._play_sel(me.board.size())
			if me.gold >= me.up_cost and me.tier < 6:
				main._upgrade()
			main.sel = {"zone": "board", "idx": 0} if me.board.size() > 0 else {}
			main.render()
			step = 2
			wait = 0.5
		2:
			if round_n < 2:
				_shot("shop%d" % round_n)
			main.end_turn()
			step = 3
			wait = 4.5 if round_n < 2 else 0.3
		3:
			if round_n < 2:
				_shot("battle%d" % round_n)
			main.overlay.view.skip()
			step = 4
			wait = 2.0
		4:
			var ov = main.overlay
			if ov and ov.cont_btn.visible:
				if round_n == 0:
					_shot("result")
				ov.cont_btn.pressed.emit()
				round_n += 1
				print("round %d done: hp %d tier %d board %d phase %s" % [round_n, main.me.hp, main.me.tier, main.me.board.size(), main.phase])
				if main.phase == "over":
					_shot("end")
					return true
				step = 1 if round_n < rounds else 9
				wait = 0.4
		9:
			_shot("final")
			print("FLOW OK")
			return true
	return false
