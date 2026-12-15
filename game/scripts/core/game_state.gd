class_name GameState
extends RefCounted
## Everything saved in an Adventure file: the player, team, box, bag, Critterdex, flags and position.
## Pure data + JSON (user://adventure.json). Unity port: one serializable class.

const SAVE_PATH := "user://adventure.json"   # slot 1 (older single-save games live here)
const SLOTS := 3
static var slot := 1                          # the slot save() and load_save() use

var player_name := "Kai"
var look := "player_a"
var rival_name := "Rowan"
var rematches := {}   # trainer id -> rematch count
var outfit := "classic"
var quests := {}   # side quest id -> step (world/quests.json)
var outfits_owned := ["classic"]
var travel_points := {}   # map id -> [x, y]: heal spots visited (Skyreed Whistle fast travel)
var rival_starter := ""
var team: Array = []        # Critter (max 6)
var box: Array = []         # Critter (shared across regions)
var bag := {}               # item id -> count
var dex := {}               # critter id -> "seen" | "caught"
var fusion_dex := {}        # "head.body" -> true (Infinite Fusion records)
var shiny_dex := {}         # critter id -> true
var dex_log := {}           # critter id -> {battles, wins, kos, clashes, parries}: the species' battle record (Critterdex)
var trophies := {}          # trophy id -> unix time unlocked (data/trophies.json)
var life_zones := {}        # Extinction Mode: map id -> {species, outcome} for the first wild critter met there
var memorial: Array = []    # Extinction Mode: critters lost for good {name, species, level, types, cause, place, feats, at}
var flags := {}             # story flags
var badges: Array = []
var region := "kindle"
var map := "farmhouse_loft"
var pos := Vector2i(4, 4)
var facing := "down"
var money := 500
var minutes := 8 * 60       # in-game clock (minutes since midnight)
var play_seconds := 0.0
var options := {"auto_hold_back": true, "difficulty": "normal", "randomizer": false, "one_life": false}
var defeated_trainers := {}
var repel_steps := 0
var heal_point := ["farmhouse_ground", 4, 5]   # map, x, y of the last heal (Glow Rope and whiteout)
# --- Infinite Fusion 2 / Hoenn systems
var secret_base := {"theme": "amber_cave", "decor": ["fossil_skull", "amber_lamp"]}
var ribbons := {}           # critter uid/id -> Array of Contest Ribbon names
var radar_species := ""     # Poke Radar active chained species
var radar_chain := 0        # Poke Radar chain count (chain >= 5 guarantees Hidden Ability + boosted shiny odds)
var bike_on := false        # Acro Bike 2.2x overworld speed toggle
var wonder_trades := 0      # Lifetime Wonder Trades completed
var eggs: Array = []        # Incubating Pokémon Eggs: [{id, steps, max_steps, shiny, hidden, source}]
const MAX_EGGS := 6


## Walks backwards through evolutions to find the baby/base species for breeding!
static func base_species_of(cid: String) -> String:
	var cur := cid
	for _i in 4:
		var prev := ""
		for k in DB.DEFS.keys():
			var d: Dictionary = DB.DEFS[k]
			for ev in d.get("evolutions", []):
				if String(ev.get("to", "")) == cur:
					prev = String(k)
					break
			if prev != "":
				break
		if prev == "" or prev == cur:
			break
		cur = prev
	return cur


## True if any healthy party Pokémon has Flame Body / Magma Armor / Steam Engine (2x egg hatch speed!).
func has_hatch_boost() -> bool:
	for c in team:
		if c.cur_hp <= 0:
			continue
		if "Fire" in c.types:
			return true
		var d: Dictionary = DB.DEFS.get(c.id, {})
		var tid := String(d.get("hidden_trait", d.get("trait", ""))) if c.hidden else String(d.get("trait", ""))
		if tid.to_lower() in ["flame_body", "magma_armor", "steam_engine", "drought", "solar_power", "blaze", "ember_heart"]:
			return true
	return false


func add_egg(cid: String, step_count := 45, source := "Nursery", shiny_mult := 8) -> bool:
	if eggs.size() >= MAX_EGGS or not DB.DEFS.has(cid):
		return false
	var base_id := base_species_of(cid)
	var odds := maxi(6, int(DB.RPG.get("shiny_odds", 128)) / maxi(1, shiny_mult))
	var is_shiny := (DB.rng.randi() % odds == 0)
	var has_ha := (String(DB.DEFS[base_id].get("hidden_trait", "")) != "" and DB.rng.randf() < 0.25)
	eggs.append({
		"id": base_id,
		"steps": step_count,
		"max_steps": step_count,
		"shiny": is_shiny,
		"hidden": has_ha,
		"source": source,
	})
	return true


## Advances all incubating eggs by 1 step (2 steps with Flame Body / Warmth) and pops ready eggs.
func step_eggs() -> Array:
	if eggs.is_empty():
		return []
	var delta := 2 if has_hatch_boost() else 1
	var ready := []
	var keep := []
	for e in eggs:
		e["steps"] = maxi(0, int(e.get("steps", 1)) - delta)
		if int(e["steps"]) <= 0:
			ready.append(e)
		else:
			keep.append(e)
	eggs = keep
	return ready


func level_cap() -> int:
	var caps: Array = DB.RPG.level_cap_per_badge
	return int(caps[mini(badges.size(), caps.size() - 1)])


func is_night() -> bool:
	var h := int(minutes / 60) % 24
	return h >= 20 or h < 6


func time_of_day() -> String:
	var h := int(minutes / 60) % 24
	if h >= 20 or h < 6:
		return "night"
	if h >= 17:
		return "evening"
	return "day"


func give(item: String, n := 1) -> void:
	bag[item] = int(bag.get(item, 0)) + n


func take(item: String, n := 1) -> bool:
	if int(bag.get(item, 0)) < n:
		return false
	bag[item] = int(bag[item]) - n
	if bag[item] <= 0:
		bag.erase(item)
	return true


func add_critter(c: Critter) -> String:
	dex[c.id] = "caught"
	if c.shiny:
		shiny_dex[c.id] = true
	if team.size() < int(Rpg.CAP.party.team_max):
		team.append(c)
		return "team"
	box.append(c)
	return "box"


func see(cid: String) -> void:
	if not dex.has(cid):
		dex[cid] = "seen"


func healthy() -> Array:
	return team.filter(func(c): return c.cur_hp > 0)


func heal_all() -> void:
	for c in team:
		c.cur_hp = c.hp


static func c2d(c: Critter) -> Dictionary:
	var out := {"id": c.id, "level": c.level, "xp": c.xp, "cur_hp": c.cur_hp, "bond": c.bond, "nick": c.nickname, "shiny": c.shiny, "hidden": c.hidden,
		"moves": c.moves, "feats": c.feats, "held": c.held, "gold": c.gold, "keep": c.keep}
	if c.is_fused():
		out.fusion_head = c.fusion_head
		out.fusion_body = c.fusion_body
		out.fusion_trait = c.fusion_trait
		out.fusion_data = c.fusion_data
		out.fusion_name = c.name
		out.fusion_types = c.types
		out.sprite_alt = c.sprite_alt
	return out


static func d2c(d: Dictionary) -> Critter:
	var c := Rpg.make(d.id, int(d.level), false)
	c.xp = int(d.xp)
	c.bond = int(d.bond)
	c.nickname = d.nick
	c.shiny = d.shiny
	c.hidden = d.get("hidden", false)
	c.moves = d.moves
	c.feats = d.feats
	c.held = d.get("held", "")
	c.gold = d.get("gold", false)
	c.keep = d.get("keep", false)
	if String(d.get("fusion_head", "")) != "" and String(d.get("fusion_body", "")) != "":
		c.fusion_head = String(d.fusion_head)
		c.fusion_body = String(d.fusion_body)
		c.fusion_trait = String(d.get("fusion_trait", ""))
		c.fusion_data = d.get("fusion_data", {})
		c.name = String(d.get("fusion_name", Fusion.fuse_name(DB.DEFS[c.fusion_head].name, DB.DEFS[c.fusion_body].name)))
		c.types = d.get("fusion_types", Fusion.fuse_types(c.fusion_head, c.fusion_body))
		c.type = String(c.types[0]) if c.types.size() > 0 else c.type
		c.sprite_alt = int(d.get("sprite_alt", 0))
	Rpg.recompute(c)
	c.cur_hp = clampi(int(d.cur_hp), 0, c.hp)
	return c


func save() -> void:
	var d := {"version": 1, "player_name": player_name, "look": look, "rival_name": rival_name, "rematches": rematches, "outfit": outfit, "quests": quests, "outfits_owned": outfits_owned, "travel_points": travel_points, "rival_starter": rival_starter,
		"team": team.map(c2d), "box": box.map(c2d), "bag": bag, "dex": dex, "fusion_dex": fusion_dex, "shiny_dex": shiny_dex, "dex_log": dex_log, "trophies": trophies, "life_zones": life_zones, "memorial": memorial, "flags": flags, "badges": badges,
		"region": region, "map": map, "pos": [pos.x, pos.y], "facing": facing, "money": money, "minutes": minutes,
		"play_seconds": play_seconds, "options": options, "defeated_trainers": defeated_trainers, "repel_steps": repel_steps, "heal_point": heal_point,
		"secret_base": secret_base, "ribbons": ribbons, "radar_species": radar_species, "radar_chain": radar_chain, "bike_on": bike_on, "wonder_trades": wonder_trades, "eggs": eggs}
	d.saved_at = int(Time.get_unix_time_from_system())
	var path := path_for(slot)
	if FileAccess.file_exists(path):   # keep the previous save as a backup in case this write is cut short
		DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".bak"))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d, " "))


## Adds to a species' battle record (Critterdex).
func log_species(cid: String, key: String, n := 1) -> void:
	if n <= 0:
		return
	var e: Dictionary = dex_log.get(cid, {})
	e[key] = int(e.get(key, 0)) + n
	dex_log[cid] = e


## A trophy stat: caught species, badges, career totals over every owned critter, or best tower floor.
func trophy_stat(stat: String, tower_best := 0) -> int:
	match stat:
		"caught":
			return dex.values().count("caught")
		"badges":
			return badges.size()
		"tower":
			return tower_best
		"shinies":
			return shiny_dex.size()
		"fusions":
			return fusion_dex.size()
		"wonder_trades":
			return wonder_trades
		"eggs_hatched":
			return int(flags.get("eggs_hatched", 0))
		"fossils":
			return int(flags.get("fossils_revived", 0))
		"champion":
			return 1 if bool(flags.get("champion_beaten", false) or flags.get("champion_done", false) or flags.get("champion", false)) else 0
		"legends":
			var ln := 0
			for cid in dex:
				if String(dex[cid]) == "caught" and Rpg.is_legend(String(cid)):
					ln += 1
			return ln
	if stat.begins_with("flag_"):
		return 1 if bool(flags.get(stat.substr(5), false)) else 0
	if stat.begins_with("catch_"):
		var target_id := stat.substr(6)
		return 1 if String(dex.get(target_id, "")) == "caught" else 0
	var key: String = {"kos": "kos", "wins": "wins", "battles": "battles", "clashes": "beam_wins", "parries": "parries"}.get(stat, stat)
	var n := 0
	for c in team + box:
		n += int(c.feats.get(key, 0))
	return n


## Unlocks every trophy whose goal is met; returns the newly unlocked trophy dicts.
func check_trophies(tower_best := 0) -> Array:
	var out: Array = []
	for t in DB._read("res://data/trophies.json").list:
		if not trophies.has(t.id) and trophy_stat(t.stat, tower_best) >= int(t.need):
			trophies[t.id] = int(Time.get_unix_time_from_system())
			out.append(t)
	return out


static func path_for(s: int) -> String:
	return SAVE_PATH if s <= 1 else "user://adventure_%d.json" % s


## True if any slot holds a save.
static func has_save() -> bool:
	for s in range(1, SLOTS + 1):
		if has_slot(s):
			return true
	return false


static func has_slot(s: int) -> bool:
	return FileAccess.file_exists(path_for(s)) or FileAccess.file_exists(path_for(s) + ".bak")


## The slot saved most recently (1 if none).
static func latest_slot() -> int:
	var best := 1
	var best_t := -1
	for s in range(1, SLOTS + 1):
		var d := _read(s)
		if not d.is_empty() and int(d.get("saved_at", 0)) > best_t:
			best_t = int(d.get("saved_at", 0))
			best = s
	return best


## A slot's file as a dictionary (falls back to its .bak), or {}.
static func _read(s: int) -> Dictionary:
	for p in [path_for(s), path_for(s) + ".bak"]:
		if FileAccess.file_exists(p):
			var d = JSON.parse_string(FileAccess.get_file_as_string(p))
			if typeof(d) == TYPE_DICTIONARY and d.has("team"):
				return d
	return {}


## What the title screen shows for a slot: {exists, name, badges, lead, lead_lv, team, play_seconds, saved_at, place}.
static func slot_summary(s: int) -> Dictionary:
	var d := _read(s)
	if d.is_empty():
		return {"exists": false}
	var lead := {}
	for c in d.team:
		if int(c.get("cur_hp", 0)) > 0:
			lead = c
			break
	if lead.is_empty() and d.team.size() > 0:
		lead = d.team[0]
	var lname := ""
	var lid := ""
	if not lead.is_empty():
		var fh := String(lead.get("fusion_head", ""))
		var fb := String(lead.get("fusion_body", ""))
		var falt := int(lead.get("sprite_alt", 0))
		if fh != "" and fb != "":
			lid = "%s.%s#%d" % [fh, fb, falt] if falt > 0 else "%s.%s" % [fh, fb]
		else:
			lid = String(lead.get("id", ""))
		lname = String(lead.get("nickname", ""))
		if lname == "":
			lname = String(lead.get("name", ""))
		if lname == "":
			lname = String(DB.DEFS.get(String(lead.get("id", "")), {}).get("name", lead.get("id", "")))
	return {"exists": true, "name": d.get("player_name", "?"), "badges": d.get("badges", []).size(), "lead": lname,
		"lead_lv": int(lead.get("level", 0)), "team": d.team.size(), "box": d.get("box", []).size(),
		"total_caught": d.team.size() + d.get("box", []).size(), "play_seconds": float(d.get("play_seconds", 0)),
		"saved_at": int(d.get("saved_at", 0)), "map": String(d.get("map", "")),
		"lead_id": lid, "lead_shiny": bool(lead.get("shiny", false)),
		"one_life": bool(d.get("options", {}).get("one_life", false)), "calm": bool(d.get("options", {}).get("calm_camera", false)),
		"run_over": bool(d.get("flags", {}).get("run_over", false)), "lost": d.get("memorial", []).size(),
		"ng_plus": int(d.get("flags", {}).get("ng_plus_count", 0))}


## Imports every Pokémon caught in `src_slot` (team + box) into `target_gs.box` for New Game+
## (Pokémon Infinite Fusion rules): reset to Level 5 & reverted to first-stage evolution while
## preserving shinies, hidden abilities, nicknames, held items, outfits, trophies, and Dex progress.
static func ng_plus_import(src_slot: int, target_gs: GameState) -> int:
	Rpg.ensure()
	var d := _read(src_slot)
	if d.is_empty():
		return 0
	var carried := 0
	for raw in d.get("team", []) + d.get("box", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var orig := d2c(raw)
		if orig == null:
			continue
		var c: Critter = null
		if orig.is_fused():
			var bh := base_species_of(orig.fusion_head)
			var bb := base_species_of(orig.fusion_body)
			if DB.DEFS.has(bh) and DB.DEFS.has(bb):
				var h5 := Rpg.make(bh, 5, false)
				var b5 := Rpg.make(bb, 5, false)
				h5.shiny = orig.shiny
				h5.hidden = orig.hidden
				b5.hidden = orig.hidden
				c = Fusion.fuse(h5, b5, 0, true)
				if c != null:
					c.sprite_alt = orig.sprite_alt if (bh == orig.fusion_head and bb == orig.fusion_body) else 0
		if c == null:
			var bid := base_species_of(orig.id)
			if not DB.DEFS.has(bid):
				bid = orig.id
			c = Rpg.make(bid, 5, false)
		c.shiny = orig.shiny
		c.hidden = orig.hidden
		c.nickname = orig.nickname
		c.held = orig.held
		c.cur_hp = c.hp
		target_gs.box.append(c)
		carried += 1
		target_gs.dex[c.id] = "caught"
		if c.is_fused():
			target_gs.dex[c.fusion_head] = "caught"
			target_gs.dex[c.fusion_body] = "caught"
			target_gs.fusion_dex[c.fusion_key()] = true
		if c.shiny:
			target_gs.shiny_dex[c.id] = true
	for k in d.get("dex", {}).keys():
		if String(d.dex[k]) == "caught" or not target_gs.dex.has(k):
			target_gs.dex[k] = d.dex[k]
	for k in d.get("fusion_dex", {}).keys():
		target_gs.fusion_dex[k] = true
	for k in d.get("shiny_dex", {}).keys():
		target_gs.shiny_dex[k] = true
	for k in d.get("dex_log", {}).keys():
		target_gs.dex_log[k] = d.dex_log[k].duplicate(true) if typeof(d.dex_log[k]) == TYPE_DICTIONARY else d.dex_log[k]
	for k in d.get("trophies", {}).keys():
		target_gs.trophies[k] = d.trophies[k]
	for out_id in d.get("outfits_owned", []):
		if not (out_id in target_gs.outfits_owned):
			target_gs.outfits_owned.append(out_id)
	target_gs.flags["ng_plus"] = true
	target_gs.flags["ng_plus_count"] = int(d.get("flags", {}).get("ng_plus_count", 0)) + 1
	return carried


static func delete_slot(s: int) -> void:
	for p in [path_for(s), path_for(s) + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


static func load_save(s := -1) -> GameState:
	Rpg.ensure()
	if s > 0:
		slot = s
	var d := _read(slot)
	if d.is_empty():
		return null
	var g := GameState.new()
	for k in ["player_name", "look", "rival_name", "rival_starter", "bag", "dex", "fusion_dex", "shiny_dex", "dex_log", "trophies", "life_zones", "memorial", "flags", "badges", "region", "map", "facing", "money", "minutes", "play_seconds", "options", "defeated_trainers", "rematches", "outfit", "outfits_owned", "quests", "travel_points", "repel_steps", "heal_point", "secret_base", "ribbons", "radar_species", "radar_chain", "bike_on", "wonder_trades", "eggs"]:
		if d.has(k):
			g.set(k, d[k])
	g.team = d.team.map(d2c)
	g.box = d.box.map(d2c)
	g.pos = Vector2i(int(d.pos[0]), int(d.pos[1]))
	return g
