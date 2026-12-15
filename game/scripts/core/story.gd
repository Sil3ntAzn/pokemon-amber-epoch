class_name Story
extends RefCounted
## Story mode ("The Resonance Circuit") as a step machine. Pure logic: no nodes.
## Chapters and steps come from story/chapters.json, battles from story/encounters.json,
## lines from story/dialogue/*.json. The UI asks for current_step(), does it, then calls advance().
## Unity port: one C# class; the save is plain JSON.

const SAVE_PATH := "user://story_save.json"

static var CH: Dictionary = {}
static var ENC: Dictionary = {}
static var CAST: Dictionary = {}
static var SCENES: Dictionary = {}

var chapter := 0
var step := 0
var round_i := 0
var turn := 0
var player: Shop.PlayerState
var badges: Array = []
var primals: Array = []
var pip_name := ""
var rival_name := "Rowan"   # the player can rename the rival
var player_name := "You"   # and name themself
var wins := 0
var losses := 0


static func load_data() -> void:
	if not CH.is_empty():
		return
	DB.ensure()
	CH = DB._read("res://story/chapters.json")
	ENC = DB._read("res://story/encounters.json")
	CAST = DB._read("res://story/characters.json")
	var dir := DirAccess.open("res://story/dialogue")
	for f in dir.get_files():
		var fname := f.trim_suffix(".remap")
		if fname.ends_with(".json"):
			var d := DB._read("res://story/dialogue/" + fname)
			for k in d:
				if not k.begins_with("_"):
					SCENES[k] = d[k]


static func start_new() -> Story:
	load_data()
	var s := Story.new()
	DB.reset_uid()
	s.player = Shop.new_player("You", true)
	s.player.tier = int(CH.chapters[0].tier)
	return s


func chapters() -> Array:
	return CH.chapters


func current_chapter() -> Dictionary:
	return CH.chapters[mini(chapter, CH.chapters.size() - 1)]


func is_finished() -> bool:
	return chapter >= CH.chapters.size()


func current_step() -> Dictionary:
	if is_finished():
		return {"do": "finished"}
	return current_chapter().steps[step]


func advance() -> void:
	step += 1
	round_i = 0
	if step >= current_chapter().steps.size():
		chapter += 1
		step = 0
		if not is_finished():
			player.tier = maxi(player.tier, int(current_chapter().tier))
	save()


## Lines for a dialogue scene with {pip} filled in. Each line: {speaker, name, portrait, color, text}.
func scene_lines(id: String) -> Array:
	var out := []
	for l in SCENES.get(id, []):
		var who: Dictionary = CAST.get(l.s, CAST.narrator)
		out.append({"speaker": l.s, "name": (player_name if l.s == "you" else String(who.get("name", "")).replace("{rival}", rival_name)), "portrait": who.get("portrait", ""), "color": who.get("color", "#ffffff"),
			"text": String(l.t).replace("{pip}", pip_name if pip_name != "" else "your Pokémon").replace("{rival}", rival_name).replace("{player}", player_name)})
	return out


func choose_starter(cid: String) -> void:
	var c := Critter.make(cid)
	c.keep = true
	player.board.append(c)
	pip_name = c.name
	advance()


## Opens the shop for one round: income grows each visit like the Circuit game.
func shop_visit() -> void:
	turn += 1
	Shop.start_turn(player, turn)


func arena_def(key: String) -> Dictionary:
	for a in DB.COMBAT.arenas:
		if a.key == key:
			return a
	for a in CH.get("arenas", []):
		if a.key == key:
			return a
	return DB.COMBAT.arenas[0]


static func _team(spec: Array) -> Array:
	var out := []
	for s in spec:
		var gold: bool = String(s).ends_with("*")
		out.append(Critter.make(String(s).trim_suffix("*"), gold))
	return out


## A random Circuit trainer for a "rounds" step.
func circuit_opponent(st: Dictionary) -> Shop.PlayerState:
	var p := Shop.PlayerState.new()
	p.name = DB.pick(CH.circuit_names)
	p.tier = int(st.tier)
	var lo: int = st.size[0]
	var hi: int = st.size[1]
	var n := lo + DB.rng.randi() % (hi - lo + 1)
	for i in n:
		p.board.append(Critter.make(DB.rand_id(p.tier), DB.rng.randf() < 0.04 * p.tier))
	return p


## Everything a Story battle needs: {enemy, allies, protect, enc, arena}.
func encounter(id: String) -> Dictionary:
	var e: Dictionary = ENC[id].duplicate(true)
	e.name = String(e.name).replace("{rival}", rival_name)
	var enemy := Shop.PlayerState.new()
	enemy.name = e.name
	enemy.tier = int(current_chapter().tier)
	enemy.board = _team(e.team)
	for c in enemy.board:
		c.atk += int(e.get("bonus", [0, 0])[0])
		c.hp += int(e.get("bonus", [0, 0])[1])
	var arena := arena_def(e.get("arena", current_chapter().arena)).duplicate()
	if e.has("weather"):
		arena.weather = e.weather
	var protect := _team(e.get("protect", []))
	for c in protect:
		c.atk += int(e.get("protect_bonus", [0, 0])[0])
		c.hp += int(e.get("protect_bonus", [0, 0])[1])
	return {"enemy": enemy, "allies": _team(e.get("allies", [])), "protect": protect, "enc": e, "arena": arena}


## Builds the BattleSim for an encounter (or a plain Circuit match when enc is empty).
func make_sim(enemy: Shop.PlayerState, arena: Dictionary, enc: Dictionary = {}, allies: Array = [], protect: Array = []) -> BattleSim:
	var sim := BattleSim.new(player, enemy, arena)
	if not enc.is_empty():
		sim.apply_encounter(enc, allies, protect)
	return sim


func apply_reward(st: Dictionary) -> String:
	var msg := []
	if st.has("badge"):
		badges.append(st.badge)
		msg.append("%s earned!" % st.badge)
	if st.has("tier"):
		player.tier = maxi(player.tier, int(st.tier))
		msg.append("The tall grass now holds tier %d critters." % player.tier)
	if st.has("primal"):
		var c := Critter.make(st.primal)
		primals.append(st.primal)
		if player.hand.size() < int(DB.RULES.hand_max):
			player.hand.append(c)
		msg.append("%s, %s, joined you! (One Primal per team.)" % [c.name, DB.DEFS[st.primal].get("title", "")])
	return " ".join(msg)


# ------------------------------------------------------------------ save / load

static func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


static func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


static func _c2d(c: Critter) -> Dictionary:
	return {"id": c.id, "atk": c.atk, "hp": c.hp, "gold": c.gold, "barrier": c.barrier, "reward": c.reward, "keep": c.keep}


static func _d2c(d: Dictionary) -> Critter:
	var c := Critter.make(d.id, d.gold)
	c.atk = int(d.atk)
	c.hp = int(d.hp)
	c.barrier = d.barrier
	c.reward = d.reward
	c.keep = d.get("keep", false)
	return c


func save() -> void:
	var d := {
		"version": 1, "chapter": chapter, "step": step, "round_i": round_i, "turn": turn,
		"badges": badges, "primals": primals, "pip_name": pip_name, "rival_name": rival_name, "player_name": player_name, "wins": wins, "losses": losses,
		"tier": player.tier, "gold": player.gold, "frozen": player.frozen,
		"board": player.board.map(_c2d), "hand": player.hand.map(_c2d), "shop": player.shop.map(_c2d),
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d, " "))


static func load_save() -> Story:
	load_data()
	if not has_save():
		return null
	var d = JSON.parse_string(FileAccess.open(SAVE_PATH, FileAccess.READ).get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return null
	var s := Story.new()
	DB.reset_uid()
	s.player = Shop.new_player("You", true)
	s.chapter = int(d.chapter)
	s.step = int(d.step)
	s.round_i = int(d.round_i)
	s.turn = int(d.turn)
	s.badges = d.badges
	s.primals = d.primals
	s.pip_name = d.pip_name
	s.rival_name = String(d.get("rival_name", "Rowan"))
	s.player_name = String(d.get("player_name", "You"))
	s.wins = int(d.get("wins", 0))
	s.losses = int(d.get("losses", 0))
	s.player.tier = int(d.tier)
	s.player.gold = int(d.gold)
	s.player.frozen = d.frozen
	s.player.board = d.board.map(_d2c)
	s.player.hand = d.hand.map(_d2c)
	s.player.shop = d.shop.map(_d2c)
	return s
