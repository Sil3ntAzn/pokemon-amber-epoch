extends SceneTree
## Wild critter temperaments: aggressive ones walk toward the player and start the battle, skittish ones back off,
## passive ones ignore you, nothing pounces during the post-battle grace. godot --headless --path . -s res://tests/roam_test.gd

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	DB.ensure()
	Rpg.ensure()
	var fails := 0
	var w = load("res://scripts/view/world.gd").new()
	root.add_child(w)
	var gs := GameState.new()
	w.load_map("route1", gs)
	# verify all initially spawned wilds are inside tall grass
	for wi in w.wilds:
		if w.terrain[wi.pos.y][wi.pos.x] != "grass":
			fails += 1
			print("FAIL: wild spawned outside tall grass at ", wi.pos)
	# find a tall-grass roaming patch 5 tiles wide
	var spot := Vector2i(-1, -1)
	for y in int(w.M.h):
		for x in int(w.M.w) - 4:
			var ok := true
			for k in 5:
				ok = ok and w.roam_ok(Vector2i(x + k, y))
			if ok:
				spot = Vector2i(x, y)
				break
		if spot.x >= 0:
			break
	if spot.x < 0:
		print("FAIL: no tall-grass row on route1")
		quit(1)
		return
	w.wilds.clear()
	w.npcs.clear()
	w.enc = {}
	w.player = spot
	w.p_t = 1.0
	var bumped := []
	w.wild_bump.connect(func(x): bumped.append(x.temper))
	var mk := func(temper: String, at: Vector2i) -> Dictionary:
		var d := {"id": "sparkit", "level": 3, "pos": at, "from": Vector2(at), "to": Vector2(at), "t": 1.0, "critter": Rpg.make("sparkit", 3, false), "wt": 9.0, "face": 1, "pop": 1.0, "home": at, "temper": temper, "alert": false, "emote": {}}
		w.wilds.append(d)
		return d
	var ag: Dictionary = mk.call("aggressive", spot + Vector2i(3, 0))
	for i in 120:
		w._process(1.0 / 30.0)
	if not ag.alert or ag.emote.get("ch", "!") != "!":
		fails += 1
		print("FAIL: aggressive critter should notice with '!'")
	if bumped.is_empty() or bumped.any(func(b): return b != "aggressive"):
		fails += 1
		print("FAIL: aggressive critter should reach the player and start a battle: ", bumped, " at ", ag.pos)
	# skittish: moves away
	w.wilds.clear()
	bumped.clear()
	var sk: Dictionary = mk.call("skittish", spot + Vector2i(3, 0))
	for i in 60:
		w._process(1.0 / 30.0)
	if not (sk.pos.x > spot.x + 3 or sk.pos.y != spot.y) or not bumped.is_empty():
		fails += 1
		print("FAIL: skittish critter should back off: ", sk.pos)
	# passive: stays put (wt is long), no alert
	w.wilds.clear()
	var pa: Dictionary = mk.call("passive", spot + Vector2i(2, 0))
	for i in 60:
		w._process(1.0 / 30.0)
	if pa.alert or pa.pos != spot + Vector2i(2, 0):
		fails += 1
		print("FAIL: passive critter should ignore the player")
	# grace: an aggressive one right next to you does nothing for a moment
	w.wilds.clear()
	bumped.clear()
	w.grace()
	var g: Dictionary = mk.call("aggressive", spot + Vector2i(1, 0))
	for i in 20:
		w._process(1.0 / 30.0)
	if not bumped.is_empty():
		fails += 1
		print("FAIL: grace should stop a pounce")
	w.queue_free()
	print("ROAM TEST %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	quit()
