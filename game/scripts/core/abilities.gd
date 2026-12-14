class_name Abilities
extends RefCounted
## Runs the data-driven card abilities from critters.json ("abilities": [{when, do, who, ...}]).
## Works in the shop (board = Array of Critter, sim = null) and in battle (board = BattleUnit side, sim set).
## Golden critters (g = 2) double every number, or the repeat count when "scale" is "count".

static func run(when: String, u, board: Array, sim: BattleSim = null, s := 0, ctx := {}) -> void:
	var d: Dictionary = DB.DEFS[u.id]
	for ab in d.get("abilities", []):
		if ab.when != when:
			continue
		if ab.has("if_type") and ctx.get("other") and not (ab.if_type in ctx.other.types):
			continue
		_do(ab, u, board, sim, s, ctx)


static func _others(board: Array, u) -> Array:
	return board.filter(func(x): return x != u and x.hp > 0)


static func _rand(arr: Array, sim: BattleSim):
	return DB.pick(arr, sim.rng if sim else null)


static func _do(ab: Dictionary, u, board: Array, sim: BattleSim, s: int, ctx: Dictionary) -> void:
	var g: int = u.g()
	match ab.do:
		"buff":
			var per := 1
			match ab.get("per", ""):
				"other_rock":
					per = _others(board, u).filter(func(x): return "Rock" in x.types).size()
				"team_types":
					var seen := {}
					for x in board:
						seen[x.type] = true
					per = seen.size()
			var a: int = int(ab.atk) * g * per
			var h: int = int(ab.hp) * g * per
			for t in _targets(ab, u, board, sim):
				if sim:
					sim.buff(t, a, h)
				else:
					t.atk += a
					t.hp += h
		"barrier":
			for k in int(ab.get("count", 1)) * g:
				var o := _others(board, u).filter(func(x): return not x.barrier)
				if o.size() > 0:
					var t = _rand(o, sim)
					if sim:
						sim.give_barrier(t)
					else:
						t.barrier = true
		"zap":
			if sim == null:
				return
			var count: int = int(ab.get("count", 1)) * (g if ab.get("scale", "count") == "count" else 1)
			var amount: int = int(ab.amount) * (g if ab.get("scale", "count") == "amount" else 1)
			for k in count:
				var tgt: BattleUnit = null
				if ab.who == "strongest_enemy":
					var o := sim.alive_units(1 - s)
					if o.is_empty():
						return
					tgt = o[0]
					for x in o:
						if x.atk > tgt.atk:
							tgt = x
				sim.zap(1 - s, amount, u, tgt)
		"nova":
			if sim:
				sim.nova(u, int(ab.amount) * g)
		"summon":
			if sim:
				for k in int(ab.get("count", 1)):
					sim.summon(s, ab.token, ctx.get("at", u.pos), g > 1)


static func _targets(ab: Dictionary, u, board: Array, sim: BattleSim) -> Array:
	var f: String = ab.get("filter", "")
	var ok := func(x): return f == "" or f in x.types
	match ab.who:
		"self":
			return [u]
		"random_other":
			var o := _others(board, u).filter(ok)
			return [_rand(o, sim)] if o.size() > 0 else []
		"all_others":
			return _others(board, u).filter(ok)
		"all":
			return board.filter(func(x): return x.hp > 0 and ok.call(x))
		"two_random_others":
			return DB.shuffled(_others(board, u), sim.rng if sim else null).slice(0, 2)
	return []
