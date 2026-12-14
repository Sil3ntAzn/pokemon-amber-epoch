class_name DB
extends RefCounted
## Pure data access (no nodes). Loads data/critters.json and data/combat.json once.
## Unity port: one static C# class reading the same JSON files.

static var TYPES: Dictionary = {}     # from data/types.json
static var TYPE_ORDER: Array = []
static var STAB := 1.5
static var KW: Dictionary = {}
static var RULES: Dictionary = {}
static var DEFS: Dictionary = {}
static var POOL: Array = []
static var BOTS: Array = []
static var PLAYER: Dictionary = {}
static var COMBAT: Dictionary = {}
static var RPG: Dictionary = {}
static var MOVES: Dictionary = {}
static var TRAITS: Dictionary = {}
static var _loaded := false
static var _uid := 1
static var rng := RandomNumberGenerator.new()


static func ensure() -> void:
	if _loaded:
		return
	_loaded = true
	var d: Dictionary = _read("res://data/critters.json")
	var td: Dictionary = _read("res://data/types.json")
	TYPES = td.types
	TYPE_ORDER = td.order
	STAB = float(td.stab)
	KW = d.keywords
	RULES = d.rules
	BOTS = d.bots
	PLAYER = d.player
	RPG = d.get("rpg", {})
	for c in d.critters:
		DEFS[c.id] = c
		if not c.get("token", false) and not c.get("primal", false) and not c.get("evolved", false) and not c.get("adventure_only", false):
			POOL.append(c)
	COMBAT = _read("res://data/combat.json")
	MOVES = COMBAT.moves
	TRAITS = COMBAT.traits
	rng.randomize()


static func _read(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	return JSON.parse_string(f.get_as_text())


static func next_uid() -> int:
	_uid += 1
	return _uid


static func reset_uid() -> void:
	_uid = 1


## Type multiplier of a move type against a defender's types (dual types multiply: 4x, 0.25x, 0).
static func effect(move_type: String, def_types: Array) -> float:
	var m := 1.0
	var chart: Dictionary = TYPES[move_type].chart
	for t in def_types:
		m *= float(chart.get(t, 1.0))
	return m


static func beats(attacker: String, defender: String) -> bool:
	return effect(attacker, [defender]) > 1.0


static func strong_against(t: String) -> Array:
	var c: Dictionary = TYPES[t].chart
	return c.keys().filter(func(k): return float(c[k]) > 1.0)


static func types_of(cid: String) -> Array:
	return DEFS[cid].get("types", [DEFS[cid].type])


static func pick(arr: Array, r: RandomNumberGenerator = null):
	if arr.is_empty():
		return null
	var g := r if r else rng
	return arr[g.randi() % arr.size()]


static func shuffled(arr: Array, r: RandomNumberGenerator = null) -> Array:
	var g := r if r else rng
	var a := arr.duplicate()
	for i in range(a.size() - 1, 0, -1):
		var j := g.randi() % (i + 1)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
	return a


static func rand_id(max_tier: int, exact := false) -> String:
	var w: Array = RULES.tier_weight
	var cands := POOL.filter(func(c): return int(c.tier) == max_tier if exact else int(c.tier) <= max_tier)
	var tot := 0.0
	for c in cands:
		tot += w[int(c.tier)]
	var r := rng.randf() * tot
	for c in cands:
		r -= w[int(c.tier)]
		if r <= 0:
			return c.id
	return cands[0].id


## A critter's move: its basic attack (from its type) or its signature. Fills in type defaults.
static func move(id: String, user_type: String) -> Dictionary:
	var m: Dictionary = MOVES[id].duplicate()
	if not m.has("type"):
		m.type = user_type
	if not TYPES.has(m.type):
		m.type = "Normal"
	if not m.has("range"):
		m.range = TYPES[m.type].range
	m.id = id
	return m
