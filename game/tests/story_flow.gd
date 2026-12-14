extends SceneTree
## Plays Story mode through the real UI: godot --path game -s res://tests/story_flow.gd -- <out_prefix> [last_chapter]
## Advances dialogue, picks the first starter, shops, fights (watching boss fights for a few seconds), accepts
## rewards and retries, until the given chapter index is finished. Saves screenshots of the key screens.

var main: Node
var prefix := ""
var stop_chapter := 1
var t := 0.0
var wait := 0.0
var shots := {}
var battle_t := 0.0
var log_lines := []
var started := false


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	prefix = a[0] if a.size() > 0 else "user://story"
	stop_chapter = int(a[1]) if a.size() > 1 else 1
	Story.delete_save()
	change_scene_to_file("res://scenes/main.tscn")


func _shot(tag: String) -> void:
	if shots.has(tag):
		return
	shots[tag] = true
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, tag])


func _buttons(n: Node) -> Array:
	var out := []
	for c in n.get_children():
		if c is Button and c.visible and not c.disabled:
			out.append(c)
		out += _buttons(c)
	return out


func _process(delta: float) -> bool:
	t += delta
	wait -= delta
	if wait > 0:
		return false
	main = current_scene
	if not started:
		if t > 1.0:
			main._story_menu()
			started = true
			wait = 0.5
		return false
	if main.story and main.story.chapter > stop_chapter:
		_shot("done")
		print("STORY FLOW OK: reached chapter %d, record %d-%d, badges %s, primals %s" % [main.story.chapter, main.story.wins, main.story.losses, main.story.badges, main.story.primals])
		return true
	if t > 2400:
		print("STORY FLOW TIMEOUT at chapter %d step %d" % [main.story.chapter, main.story.step])
		return true
	if main.modal:
		var bs := _buttons(main.modal)
		var title := ""
		for c in main.modal.find_children("*", "Label", true, false):
			title = c.text
			break
		if bs.size() > 0:
			if title.begins_with("Choose"):
				_shot("starter")
			elif title == "Reward":
				_shot("reward_%d" % main.story.chapter)
			elif title == "Not this time":
				_shot("retry")
			print("modal '%s' -> %s" % [title, bs[0].text])
			bs[0].pressed.emit()
			wait = 0.4
		return false
	if main.phase == "dialogue":
		if main.story.chapter == 0 and main.story.step == 0:
			wait = 0.6
			_shot("dialogue")
		for c in main.get_children():
			if c.has_meta("next"):
				c.get_meta("next").call()
				c.get_meta("next").call() if is_instance_valid(c) and c.has_meta("next") else null
				break
		wait = 0.05
		return false
	if main.phase == "shop" and main.overlay == null:
		var me = main.me
		while me.gold >= 3 and me.shop.size() > 0 and me.hand.size() < 10:
			main._buy(0)
		while me.hand.size() > 0 and me.board.size() < 7:
			main.sel = {"zone": "hand", "idx": 0}
			var before: int = me.hand.size()
			main._play_sel(me.board.size())
			if me.hand.size() == before:
				break
		main.render()
		_shot("shop_%d" % main.story.chapter)
		main.end_turn()
		battle_t = 0.0
		wait = 0.3
		return false
	if main.overlay:
		var ov = main.overlay
		battle_t += delta
		var st: Dictionary = main.story.current_step()
		var boss: bool = st.do == "battle" and Story.ENC[st.encounter].has("boss")
		if ov.cont_btn.visible:
			print("battle %s -> winner %d" % [st.get("encounter", "circuit"), ov.result[0]])
			ov.cont_btn.pressed.emit()
			wait = 0.3
		elif boss and battle_t < 9.0:
			if battle_t > 7.5:
				_shot("boss_%s" % st.encounter)
			ov.view.speed = 1.0
		else:
			ov.view.skip()
			wait = 1.8
	return false
