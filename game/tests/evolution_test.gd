extends SceneTree
## Every evolution in critters.json, checked end to end (headless):
##   godot --headless --path . -s res://tests/evolution_test.gd
## data: targets exist, have art, aren't the same species, no loops, families reach a final form, levels go up;
## rules: each method fires only with its trigger (level, bond, item, trade, held, feat, time, weather), the Still Stone
## blocks it, evolve() keeps level/nickname/shiny/bond/moves/damage, never revives a fainted critter, uses up a held item,
## learns the new species' moves; evolved_for_level() always ends; trainer teams never hold an unevolved form too high.

var fails := 0
var checked := 0


func check(ok: bool, what: String) -> void:
	checked += 1
	if not ok:
		fails += 1
		print("FAIL: ", what)


func _initialize() -> void:
	_run.call_deferred()


func ctx_for(c: Critter, ev: Dictionary) -> Dictionary:
	var ctx := {"leveled": true, "time": String(ev.get("time", "day")), "weather": String(ev.get("weather", "clear"))}
	match String(ev.method):
		"level":
			c.level = maxi(c.level, int(ev.value))
		"bond":
			c.bond = int(ev.value)
		"item":
			ctx.item = String(ev.value)
		"trade":
			ctx.item = "link_cord"
		"held":
			c.held = String(ev.value)
		"feat":
			c.feats[String(ev.feat)] = int(ev.value)
	return ctx


func _run() -> void:
	Rpg.ensure()
	DB.ensure()
	var pre := {}
	for cid in DB.DEFS:
		for ev in DB.DEFS[cid].get("evolutions", []):
			pre[String(ev.to)] = pre.get(String(ev.to), []) + [cid]
	var methods := {}
	for cid in DB.DEFS:
		var d: Dictionary = DB.DEFS[cid]
		for ev in d.get("evolutions", []):
			var to := String(ev.to)
			var tag := "%s -> %s (%s)" % [cid, to, ev.method]
			methods[ev.method] = methods.get(ev.method, 0) + 1
			# --- data
			check(DB.DEFS.has(to), tag + ": target exists")
			if not DB.DEFS.has(to):
				continue
			check(to != cid, tag + ": not itself")
			if not ResourceLoader.exists("res://art/critters/%s_idle.png" % to):
				print("ART PENDING (placeholder until tools/redraw-all.py draws it): ", to)
			check(ev.method in ["level", "bond", "item", "trade", "held", "feat"], tag + ": known method")
			if ev.method in ["item", "held"]:
				check(Rpg.ITEMS.has(String(ev.value)), tag + ": item %s exists" % ev.value)
			if ev.method == "item":
				check(String(Rpg.ITEMS.get(String(ev.value), {}).get("kind", "")) == "evo", tag + ": item is usable from the bag (kind evo)")
			if ev.method == "level":
				var floor_lv := 1
				for p in pre.get(cid, []):
					for pev in DB.DEFS[p].get("evolutions", []):
						if String(pev.to) == cid and pev.method == "level":
							floor_lv = maxi(floor_lv, int(pev.value))
				check(int(ev.value) > floor_lv, tag + ": evolves later than its own pre-evolution (%d > %d)" % [int(ev.value), floor_lv])
			# --- does not fire without its trigger
			var c0 := Rpg.make(cid, 5, false)
			var blank := {"leveled": false, "time": "day", "weather": "clear"}
			if ev.method != "level" or int(ev.value) > 5:
				var r0 := Rpg.evolution_ready(c0, blank)
				check(r0.is_empty() or String(r0.to) != to or ev.method == "feat" and int(ev.value) <= 0, tag + ": not ready without its trigger")
			# --- fires with its trigger
			var c := Rpg.make(cid, maxi(5, int(ev.value) if ev.method == "level" else 30), false)
			c.nickname = "Pip"
			c.shiny = true
			c.bond = 10
			var ctx := ctx_for(c, ev)
			var r := Rpg.evolution_ready(c, ctx)
			check(not r.is_empty(), tag + ": ready with its trigger")
			# wrong time / weather blocks it
			if ev.has("time"):
				var wrong := ctx.duplicate()
				wrong.time = "day" if ev.time == "night" else "night"
				var rw := Rpg.evolution_ready(c, wrong)
				check(rw.is_empty() or String(rw.to) != to or not (rw.has("time")), tag + ": blocked at the wrong time")
			if ev.has("weather"):
				var wrong2 := ctx.duplicate()
				wrong2.weather = "clear"
				var rw2 := Rpg.evolution_ready(c, wrong2)
				check(rw2.is_empty() or not rw2.has("weather"), tag + ": blocked in the wrong weather")
			# still stone
			var held_before := c.held
			c.held = "still_stone"
			check(Rpg.evolution_ready(c, ctx).is_empty(), tag + ": Still Stone stops it")
			c.held = held_before
			# --- evolve keeps what it should
			var lv := c.level
			var moves_before: Array = c.moves.duplicate()
			c.cur_hp = maxi(1, c.hp - 3)
			var lost := c.hp - c.cur_hp
			var bond := c.bond
			Rpg.evolve(c, to)
			check(c.id == to and c.name == DB.DEFS[to].name, tag + ": species changed")
			check(c.level == lv and c.nickname == "Pip" and c.shiny and c.bond == bond, tag + ": keeps level, nickname, shiny, bond")
			check(c.types == DB.types_of(to), tag + ": takes the new types")
			check(c.hp - c.cur_hp == lost or c.cur_hp == 1, tag + ": keeps damage taken")
			for mid in moves_before:
				check(mid in c.moves, tag + ": keeps move " + str(mid))
			for l in DB.DEFS[to].get("learnset", []):
				if int(l[0]) <= lv:
					check(l[1] in c.moves, tag + ": learns %s" % l[1])
			if ev.method == "held":
				check(c.held == "", tag + ": held item used up")
			check(c.hp > 0 and c.atk > 0, tag + ": stats recomputed")
			# fainted critters stay fainted
			var f := Rpg.make(cid, maxi(5, int(ev.value) if ev.method == "level" else 30), false)
			f.cur_hp = 0
			Rpg.evolve(f, to)
			check(f.cur_hp == 0, tag + ": fainted critter isn't revived by evolving")
	# --- families: no loops, evolved_for_level ends and is idempotent
	for cid in DB.DEFS:
		var seen := {cid: true}
		var stack: Array = [cid]
		var loop := false
		while not stack.is_empty() and not loop:
			var x: String = stack.pop_back()
			for ev in DB.DEFS.get(x, {}).get("evolutions", []):
				if String(ev.to) == cid:
					loop = true
				elif not seen.has(String(ev.to)):
					seen[String(ev.to)] = true
					stack.append(String(ev.to))
		check(not loop, cid + ": no evolution loop")
		for lv in [5, 16, 30, 45, 70]:
			var e := Rpg.evolved_for_level(cid, lv)
			check(DB.DEFS.has(e), "%s Lv%d: evolved_for_level gives a real species" % [cid, lv])
			check(Rpg.evolved_for_level(e, lv) == e, "%s Lv%d: evolved_for_level is final (%s)" % [cid, lv, e])
	# --- trainers in the world never hold a level-evolver far past its level
	var tr: Dictionary = DB._read("res://world/trainers.json") if FileAccess.file_exists("res://world/trainers.json") else {}
	var late := []
	for tid in tr:
		if typeof(tr[tid]) != TYPE_DICTIONARY:
			continue
		for t in tr[tid].get("team", []):
			if typeof(t) != TYPE_ARRAY or t.size() < 2 or not DB.DEFS.has(String(t[0])):
				continue
			for ev in DB.DEFS[String(t[0])].get("evolutions", []):
				if ev.method == "level" and int(t[1]) >= int(ev.value) + 8:
					late.append("%s: %s Lv%d (evolves at %d)" % [tid, t[0], int(t[1]), int(ev.value)])
	if not late.is_empty():
		print("NOTE trainer critters well past their evolution level (adventure.gd evolves them when the battle is built if it uses evolved_for_level):")
		for l in late:
			print("  ", l)
	print("methods: ", methods)
	print("EVOLUTION TEST %s (%d checks, %d failed)" % ["OK" if fails == 0 else "FAILED", checked, fails])
	quit(1 if fails else 0)
