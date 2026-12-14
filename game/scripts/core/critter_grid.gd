extends RefCounted
## Critter Grid rules (pure data, no nodes): clues, a solvable 3x3 board from a seed, answer checks and rarity.
## Clues and numbers live in data/grid.json.

var G: Dictionary
var pool: Array = []      # species ids that may be answers
var rows: Array = []
var cols: Array = []
var solution: Array = []  # 9 distinct ids proving the board can be solved
var _targets := {}        # species that something evolves into


func _init(pool_ids: Array) -> void:
	G = JSON.parse_string(FileAccess.get_file_as_string("res://data/grid.json"))
	for k in DB.DEFS:
		for ev in DB.DEFS[k].get("evolutions", []):
			_targets[String(ev.to)] = true
	pool = pool_ids.filter(func(k): return DB.DEFS.has(k) and not DB.DEFS[k].get("token", false) and not DB.DEFS[k].has("form_of"))


## Every critter that could be an answer in the full dex.
static func all_ids() -> Array:
	return DB.DEFS.keys().filter(func(k): return not DB.DEFS[k].get("token", false) and not DB.DEFS[k].has("form_of"))


func fits(cid: String, clue: Dictionary) -> bool:
	var d: Dictionary = DB.DEFS.get(cid, {})
	if d.is_empty():
		return false
	var evo: Array = d.get("evolutions", []).filter(func(ev): return DB.DEFS.has(String(ev.to)))
	match String(clue.kind):
		"type":
			return String(clue.value) in d.types
		"stage":
			match String(clue.value):
				"base":
					return not _targets.has(cid) and not evo.is_empty()
				"final":
					return _targets.has(cid) and evo.is_empty()
				"single":
					return not _targets.has(cid) and evo.is_empty()
		"style":
			return String(d.get("style", "")) == String(clue.value)
		"method":
			return evo.any(func(ev): return String(ev.method) == String(clue.value))
		"legend":
			return d.get("legendary", false) or d.get("mythical", false) or d.get("primal", false)
		"dual":
			return (d.types.size() > 1) == (String(clue.value) == "true")
		"size":
			var s := float(d.get("size", 0.85))
			return s < 0.6 if String(clue.value) == "small" else s >= 1.15
	return false


func answers(r: int, c: int) -> Array:
	return pool.filter(func(k): return fits(k, rows[r]) and fits(k, cols[c]))


func _clash(a: Dictionary, b: Dictionary) -> bool:
	if a.kind == b.kind and a.kind == "type":
		return false   # two types are fine (dual types)
	for pair in G.exclusive:
		if (a.kind == pair[0] and b.kind == pair[1]) or (a.kind == pair[1] and b.kind == pair[0]):
			return true
	return false


## Builds a board from a seed; tries until every cell has an answer and 9 different critters fill it.
func build(seed_value: int) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for _attempt in 400:
		var cl: Array = G.clues.duplicate()
		for i in range(cl.size() - 1, 0, -1):   # seeded shuffle
			var j := rng.randi_range(0, i)
			var tmp = cl[i]
			cl[i] = cl[j]
			cl[j] = tmp
		var r: Array = cl.slice(0, 3)
		var c: Array = cl.slice(3, 6)
		var ok := true
		for a in r:
			for b in c:
				ok = ok and not _clash(a, b)
		if not ok:
			continue
		rows = r
		cols = c
		var lists: Array = []
		for i in 9:
			var ans := answers(i / 3, i % 3)
			if ans.is_empty():
				ok = false
				break
			lists.append(ans)
		if not ok:
			continue
		var sol := _assign(lists)
		if sol.size() == 9:
			solution = sol
			return true
	return false


func _assign(lists: Array) -> Array:
	var order: Array = range(9)
	order.sort_custom(func(a, b): return lists[a].size() < lists[b].size())
	var out: Array = []
	out.resize(9)
	return out if _bt(0, order, lists, out, {}) else []


func _bt(depth: int, order: Array, lists: Array, out: Array, used: Dictionary) -> bool:
	if depth == 9:
		return true
	var cell: int = order[depth]
	for k in lists[cell]:
		if used.has(k):
			continue
		used[k] = true
		out[cell] = k
		if _bt(depth + 1, order, lists, out, used):
			return true
		used.erase(k)
	return false


func popularity(cid: String) -> float:
	var d: Dictionary = DB.DEFS[cid]
	var p := float(d.get("catch_rate", 0.3)) * 100.0
	if d.get("starter", false) or d.get("legendary", false) or d.get("mythical", false) or d.get("primal", false):
		p += float(G.popular_bonus)
	return maxf(1.0, p)


## How rare this answer is for that cell, 1..99 (share of "players" who would pick it).
func rarity(cid: String, r: int, c: int) -> int:
	var tot := 0.0
	for k in answers(r, c):
		tot += popularity(k)
	return clampi(int(round(popularity(cid) / maxf(1.0, tot) * 100.0)), 1, 99)
