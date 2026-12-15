extends Node2D
## Overworld for one map (world/maps/<id>.json): tiles, objects, NPCs, trainers, wild critters, player.
## Grid movement on 16 px tiles, drawn at SCALE. Emits signals; the Adventure controller runs scripts and battles.

signal step_done(tile: Vector2i)
signal interact(kind: String, data)            # "npc", "object", "sign"
signal warp(w: Dictionary)
signal trigger(script_id: String)
signal wild_bump(wild: Dictionary)
signal grass_encounter(entry: Dictionary)       # a hidden encounter in tall grass (classic random battle)
signal fish(at: Vector2i)                        # action facing water: try to fish
signal shiny_seen(wild: Dictionary)              # a shiny roamer appeared near the player
signal trainer_spotted(tr: Dictionary)
signal menu_requested

const TS := 16
const SCALE := 3.0
const SCALE_INDOOR := 3.0

func _cur_scale() -> float:
	if not M.is_empty() and not M.get("outdoor", true) and int(M.get("w", 99)) <= 16:
		return SCALE_INDOOR
	return SCALE
var M: Dictionary
var legend: Dictionary
var tile_order: Dictionary = {}
var tiles_tex: Texture2D
var animated: Dictionary
var anim: Dictionary = {}       # tile name -> frames (tiles.json "anim")
var variants: Dictionary = {}   # tile name -> look-alike tiles picked per cell, so lawns and roads don't repeat
var edges_tex: Texture2D        # art/world/edges.png: shorelines, terrain fringes, cliff shading
var edge_order: Dictionary = {}
var overlay: Array = []         # per cell: Array of edge piece names ("shore#_n" picks the foam frame when drawn)
var cell_tile: Array = []       # per cell: the base tile name after variants
var solid: Array = []          # bool grid
var terrain: Array = []        # terrain string grid
var gs: GameState
var player := Vector2i.ZERO
var p_from := Vector2.ZERO
var p_to := Vector2.ZERO
var p_t := 1.0
var facing := "down"
var walking := false
var jumping := false            # classic Pokémon one-way ledge hop arc
var sliding := false            # classic Pokémon Gym ice-slide / sand-conveyor glide
var _just_warped := false       # prevents infinite bounce-back on Gym warp pads
var _warp_fx := {}              # {pos, t, col} electric warp flash
var _gym_flashes: Array = []    # [{pos, t, col}] live bridge/gate toggle flashes
var _base_solid: Array = []     # cached base tile solidity before flag_tiles
var _base_terrain: Array = []   # cached base terrain before flag_tiles
var _base_cell: Array = []      # cached base cell_tile before flag_tiles
# classic walk feel (see docs/REFERENCE_FANGAMES.md "Walking"): feet alternate each tile, a tap turns in place,
# walking into a wall marches on the spot with a soft bump
var step_parity := 0
var turn_t := 0.0
var bump_t := -1.0
var bump_sfx_t := 0.0
const TURN_DELAY := 0.065
var npcs: Array = []            # {id, sprite, pos: Vector2i, facing, script, wander, hidden, draw_pos}
var wilds: Array = []           # {id, level, pos, from, to, t, shiny, critter}
var locked := false
var t := 0.0
var spawn_t := 0.0
var grace_until := 0          # msec: wild critters can't start a battle before this (set after each battle)
var enc: Dictionary = {}
var tint := Color.WHITE
# partner critter walking one tile behind the player (Options: Partner follows you)
var follow_id := ""             # species shown ("" = none); set by adventure.gd every frame
var follow_shiny := false
var f_from := Vector2.ZERO       # follower tile it is leaving
var f_to := Vector2.ZERO         # follower tile it is walking to (the tile the player just left)
var f_face := 1.0                # 1 = facing right, -1 = left (sprites face right)
var f_out := false               # false until the player's first step after a warp
var f_emote := {}                # {sym, col, t}: mood bubble and hop after talking to it
var walk_anim_k := 1.0           # walk-cycle speed (1.45 while running)
var rustle := {}                # tall grass shaking under the player {pos, t}
var _wild_rustles: Array = []   # [{pos, t, dur, gold}] leaf bursts when wild Pokémon emerge/hop/burrow in tall grass
var shaking_grass := {}         # B2W2-style visibly shaking tall-grass spot {pos, t, tick}
var _shake_cd := 12.0           # seconds until next B2W2 shaking-grass phenomenon
var _grass_steps := 0           # consecutive tall grass steps without an encounter (classic Pokemon pacing)
var _grass_grace := 0           # short post-battle grace steps so you aren't ambushed on step 1
var bubble := {}                # "!" over a trainer
var battle_mode := false        # drawn as the battle ground: no player, NPCs or wild critters
var _has_tall_grass := false    # true when this map has tall grass patches (wilds spawn & roam inside them)
# Unova B2W2 4-layer 32x32 crisp pixel tilemap renderer
var b2w2_tex: Texture2D = null
var b2w2_tex_path := ""
var b2w2_tiles: Dictionary = {}
var b2w2_anim: Dictionary = {}
var b2w2_solid: Dictionary = {}
var b2w2_cols := 12
var b2w2_ts := 32
var b2w2_layers: Dictionary = {}
var _has_b2w2_layers := false


func _load_map_json(mid: String) -> Dictionary:
	for p in [
		"res://world/maps/cities/%s.json" % mid,
		"res://world/maps/routes/%s.json" % mid,
		"res://world/maps/%s.json" % mid,
	]:
		if FileAccess.file_exists(p):
			return DB._read(p)
	return DB._read("res://world/maps/%s.json" % mid)


func _ensure_b2w2_tileset(png_path := "res://art/world/b2w2_tileset_32.png") -> void:
	if b2w2_tex != null and b2w2_tex_path == png_path:
		return
	b2w2_tex = null
	b2w2_tex_path = ""
	if ResourceLoader.exists(png_path):
		b2w2_tex = load(png_path)
		b2w2_tex_path = png_path
	var meta_path := png_path.replace(".png", ".json")
	if FileAccess.file_exists(meta_path):
		var meta := DB._read(meta_path)
		b2w2_tiles = meta.get("tiles", {})
		b2w2_anim = meta.get("animated", {})
		b2w2_cols = int(meta.get("cols", 12))
		b2w2_ts = int(meta.get("tile_size", 32))
		b2w2_solid = {}
		for st in meta.get("solid_collision_tiles", []):
			b2w2_solid[String(st)] = true


func load_map(mid: String, game: GameState) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	gs = game
	M = _load_map_json(mid)
	_has_b2w2_layers = false
	b2w2_layers = {}
	if M.has("layers") and M.layers is Dictionary and M.layers.has("ground"):
		var ts_path := String(M.get("tileset", "res://art/world/b2w2_tileset_32.png"))
		_ensure_b2w2_tileset(ts_path)
		if b2w2_tex != null and not b2w2_tiles.is_empty():
			b2w2_layers = M.layers
			_has_b2w2_layers = true
	var td := DB._read("res://world/tiles.json")
	legend = td.legend
	animated = td.animated
	for i in td.order.size():
		tile_order[td.order[i]] = i
	tiles_tex = load("res://art/world/tiles.png")
	anim = td.get("anim", {})
	if anim.is_empty():
		for k in animated:
			anim[k] = [k, animated[k]]
	variants = td.get("variants", {})
	edge_order = {}
	for i in td.get("edge_order", []).size():
		edge_order[td.edge_order[i]] = i
	edges_tex = load("res://art/world/edges.png") if ResourceLoader.exists("res://art/world/edges.png") else null
	_build_overlay(td.get("edges", {}))
	solid = []
	terrain = []
	for y in int(M.h):
		var srow := []
		var trow := []
		for x in int(M.w):
			var ch: String = M.tiles[y][x]
			var lg: Array = legend.get(ch, ["grass", false])
			srow.append(lg[1])
			trow.append(lg[2] if lg.size() > 2 else "")
		solid.append(srow)
		terrain.append(trow)
	if _has_b2w2_layers and b2w2_layers.has("collision_objects"):
		var col_grid: Array = b2w2_layers.collision_objects
		for y in mini(int(M.h), col_grid.size()):
			var crow: Array = col_grid[y]
			for x in mini(int(M.w), crow.size()):
				var cv = crow[x]
				if cv is String and cv != "" and b2w2_solid.has(cv):
					solid[y][x] = true
				elif cv is Array:
					for cn in cv:
						if b2w2_solid.has(String(cn)):
							solid[y][x] = true
							break
	_base_solid = []
	_base_terrain = []
	_base_cell = []
	for y in int(M.h):
		_base_solid.append(solid[y].duplicate())
		_base_terrain.append(terrain[y].duplicate())
		_base_cell.append(cell_tile[y].duplicate() if y < cell_tile.size() else [])
	_gym_flashes = []
	_warp_fx = {}
	sliding = false
	_just_warped = false
	# Keep already-conquered Gyms open for returning players & story revisits
	const GYM_BADGE_FLAGS := {
		"badge1": ["ezra_chime_w", "ezra_chime_e", "ezra_gate_open"],
		"badge2": ["bram_v1", "bram_v2", "bram_v3"],
		"badge3": ["lys_b1", "lys_b2", "lys_b3"],
		"badge4": ["tobi_alpha", "tobi_beta"],
		"badge5": ["mika_q1", "mika_q2", "mika_q3"],
		"badge6": ["odessa_p1", "odessa_p2", "odessa_p3"],
		"badge7": ["juno_t1", "juno_t2"],
		"badge8": ["rook_s1", "rook_s2", "rook_s3"],
	}
	for bflg in GYM_BADGE_FLAGS:
		if bool(gs.flags.get(bflg, false)):
			for gfl in GYM_BADGE_FLAGS[bflg]:
				gs.flags[gfl] = true
	apply_flag_tiles(false)
	npcs = []
	for n in M.npcs:
		var e: Dictionary = n.duplicate()
		e.pos = Vector2i(int(n.at[0]), int(n.at[1]))
		e.home = e.pos
		var ok_if_all := true
		if n.has("if_all"):
			for fl in n.if_all:
				if not bool(gs.flags.get(String(fl), false)):
					ok_if_all = false
					break
		var blocked_unless_any := false
		if n.has("unless_any"):
			for fl in n.unless_any:
				if bool(gs.flags.get(String(fl), false)):
					blocked_unless_any = true
					break
		e.hidden = n.get("hidden", false) or blocked_unless_any or (n.has("unless") and gs.flags.get(n.unless, false)) or (n.has("if") and not gs.flags.get(n["if"], false)) or not ok_if_all
		e.draw_pos = Vector2(e.pos)
		e.wt = randf() * 3.0
		npcs.append(e)
	for tr in M.trainers:
		var e: Dictionary = tr.duplicate()
		e.pos = Vector2i(int(tr.at[0]), int(tr.at[1]))
		e.draw_pos = Vector2(e.pos)
		e.trainer = true
		e.hidden = (tr.has("if") and not gs.flags.get(tr["if"], false)) or (tr.has("unless") and gs.flags.get(tr.unless, false))
		e.defeated = gs.defeated_trainers.get(tr.id, false)
		npcs.append(e)
	enc = {}
	if M.has("encounters"):
		enc = DB._read("res://world/encounters.json").get(M.encounters, {})
	_has_tall_grass = _grass_tiles().size() > 0
	_wild_rustles = []
	shaking_grass = {}
	_shake_cd = randf_range(8.0, 14.0)
	wilds = []
	if not battle_mode:
		for i in int(enc.get("max_wild", 0)):
			_spawn_wild(false)
	var sc_now := _cur_scale()
	scale = Vector2(sc_now, sc_now)


func place_player(p: Vector2i, f: String) -> void:
	player = p
	p_from = Vector2(p)
	p_to = Vector2(p)
	p_t = 1.0
	f_from = Vector2(p)
	f_to = Vector2(p)
	f_out = false   # tucked away until the player takes a step
	facing = f
	_update_camera()


func _in(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < int(M.w) and p.y < int(M.h)


func _flag_rule_ok(d: Dictionary) -> bool:
	var ok := true
	if d.has("flag"):
		ok = bool(gs.flags.get(String(d.flag), false))
	elif d.has("all_flags"):
		ok = true
		for fl in d.all_flags:
			if not bool(gs.flags.get(String(fl), false)):
				ok = false
				break
	if bool(d.get("invert", false)):
		ok = not ok
	return ok


func _obj_visible(o: Dictionary) -> bool:
	if o.has("hide_flag") and bool(gs.flags.get(String(o.hide_flag), false)):
		return false
	if o.has("hide_all_flags"):
		var all_h := true
		for fl in o.hide_all_flags:
			if not bool(gs.flags.get(String(fl), false)):
				all_h = false
				break
		if all_h:
			return false
	if o.has("show_flag") and not bool(gs.flags.get(String(o.show_flag), false)):
		return false
	if o.has("show_not_flag") and bool(gs.flags.get(String(o.show_not_flag), false)):
		return false
	return true


## Re-applies dynamic Gym flag_tiles (cooled lava bridges, frozen water bridges, laser/spirit gates) & object collisions live!
func apply_flag_tiles(flash := false) -> void:
	if M.is_empty() or _base_solid.is_empty():
		return
	var prev_solid := []
	if flash:
		for y in int(M.h):
			prev_solid.append(solid[y].duplicate())
	for y in int(M.h):
		solid[y] = _base_solid[y].duplicate()
		terrain[y] = _base_terrain[y].duplicate()
		if y < cell_tile.size() and y < _base_cell.size():
			cell_tile[y] = _base_cell[y].duplicate()
	for ft in M.get("flag_tiles", []):
		if not _flag_rule_ok(ft):
			continue
		var col := Color(String(ft.get("color", "#ffe066")))
		for spec in ft.get("tiles", []):
			var tx := int(spec[0])
			var ty := int(spec[1])
			var ch := String(spec[2])
			if not _in(Vector2i(tx, ty)):
				continue
			var lg: Array = legend.get(ch, ["floor", false])
			solid[ty][tx] = lg[1]
			terrain[ty][tx] = lg[2] if lg.size() > 2 else ""
			if ty < cell_tile.size():
				cell_tile[ty][tx] = String(lg[0])
			if flash and bool(prev_solid[ty][tx]) != bool(solid[ty][tx]):
				_gym_flashes.append({"pos": Vector2i(tx, ty), "t": 0.65, "col": col})
	for o in M.objects:
		if not _obj_visible(o):
			continue
		for yy in range(int(o.at[1]), int(o.at[1]) + int(o.h)):
			for xx in range(int(o.at[0]), int(o.at[0]) + int(o.w)):
				if _in(Vector2i(xx, yy)):
					solid[yy][xx] = true
		if o.has("door"):
			solid[int(o.door[1])][int(o.door[0])] = false
	if flash:
		for y in int(M.h):
			for x in int(M.w):
				if bool(prev_solid[y][x]) != bool(solid[y][x]):
					_gym_flashes.append({"pos": Vector2i(x, y), "t": 0.55, "col": Color("#fff090")})
	queue_redraw()


func blocked(p: Vector2i, ignore_npc = null) -> bool:
	if not _in(p) or solid[p.y][p.x]:
		return true
	for n in npcs:
		if n != ignore_npc and not n.hidden and n.pos == p:
			return true
	return false


func npc(id: String) -> Dictionary:
	for n in npcs:
		if n.id == id:
			return n
	return {}


# ------------------------------------------------------------------ wild critters

func _grass_tiles() -> Array:
	var out := []
	for y in int(M.h):
		for x in int(M.w):
			if terrain[y][x] == "grass":
				out.append(Vector2i(x, y))
	return out


## Picks an entry {id, lv, w, time} from an encounter table by weight, time of day, and postgame unlock ({} if none fits).
func pick_entry(table: Array) -> Dictionary:
	var tod := gs.time_of_day()
	var is_postgame := bool(gs.flags.get("champion_beaten", false) or gs.flags.get("champion_done", false) or gs.flags.get("champion", false) or gs.flags.get("postgame", false))
	var pool := table.filter(func(e):
		if e.get("postgame", false) and not is_postgame:
			return false
		return e.get("time", "any") == "any" or e.time == tod)
	if pool.is_empty():
		return {}
	var tot := 0.0
	for e in pool:
		tot += float(e.w)
	var r := randf() * tot
	for e in pool:
		r -= float(e.w)
		if r <= 0:
			return e
	return pool[0]


## Where visible wild critters spawn & roam: inside tall grass patches on routes,
## falling back to cave / roam_tiles only on maps without tall grass (caves, ruins, beaches).
func roam_ok(p: Vector2i) -> bool:
	if not _in(p) or solid[p.y][p.x]:
		return false
	for w in M.warps:
		if Vector2i(int(w.at[0]), int(w.at[1])) == p:
			return false
	if _has_tall_grass:
		return terrain[p.y][p.x] == "grass"
	if terrain[p.y][p.x] == "cave":
		return true
	var lg: Array = legend.get(M.tiles[p.y][p.x], ["void"])
	return String(lg[0]) in enc.get("roam_tiles", ["grass", "grass2", "flowers"])


func _wild_temper(cid: String, pick: Dictionary) -> String:
	var explicit := String(pick.get("behavior", ""))
	if explicit != "":
		return explicit
	var d: Dictionary = DB.DEFS.get(cid, {})
	var types: Array = d.get("types", [String(d.get("type", ""))])
	var sz := float(d.get("size", 0.8))
	var tier := int(d.get("tier", 1))
	var atk_v := int(d.get("atk", 4))
	var hp_v := int(d.get("hp", 5))
	var r := randf()
	# Authentic Pokémon species-driven overworld personalities (SwSh / Let's Go / Visible Overworld Encounters)
	if ("Dragon" in types) or ("Dark" in types) or ("Fighting" in types) or ("Fire" in types and tier >= 2) or tier >= 3 or atk_v >= 6:
		if r < 0.55:
			return "aggressive"
		elif r < 0.80:
			return "calm"
		return "curious"
	if ("Rock" in types) or ("Steel" in types) or ("Ground" in types) or ("Ice" in types) or bool(d.get("guard", false)) or hp_v >= 7:
		if r < 0.55:
			return "calm"
		elif r < 0.80:
			return "passive"
		return "aggressive"
	if ("Electric" in types) or ("Psychic" in types) or ("Water" in types) or bool(d.get("starter", false)) or cid in ["ambrix", "pikachu"]:
		if r < 0.52:
			return "curious"
		elif r < 0.78:
			return "skittish"
		return "calm"
	if ("Bug" in types) or ("Fairy" in types) or ("Ghost" in types) or ("Flying" in types) or (sz <= 0.78 and tier <= 1):
		if r < 0.52:
			return "skittish"
		elif r < 0.82:
			return "curious"
		return "passive"
	# Fallback balanced blend
	if r < 0.25:
		return "aggressive"
	elif r < 0.52:
		return "skittish"
	elif r < 0.76:
		return "curious"
	return "calm"


func _is_repelled(w: Dictionary) -> bool:
	if gs == null or gs.repel_steps <= 0:
		return false
	var lead := gs.healthy()
	return lead.size() > 0 and int(w.get("level", 1)) < int(lead[0].level)


func _player_noisy() -> bool:
	if gs == null:
		return false
	var running: bool = Input.is_key_pressed(KEY_SHIFT) != bool(gs.options.get("auto_run", false))
	return (walking or p_t < 1.0) and (gs.bike_on or (running and gs.bag.has("running_boots")))


func _add_wild_rustle(p: Vector2i, dur := 0.42, gold := false) -> void:
	if _in(p) and terrain[p.y][p.x] == "grass":
		_wild_rustles.append({"pos": p, "t": dur, "dur": dur, "gold": gold})


func _spawn_wild(audible := true) -> void:
	var table: Array = enc.get("grass", enc.get("roam", [])) if _has_tall_grass else enc.get("roam", enc.get("grass", []))
	var pick := pick_entry(table)
	if pick.is_empty():
		return
	var near_tiles := []
	var far_tiles := []
	var min_d := 3.0 if _has_tall_grass else 4.0
	for y in int(M.h):
		for x in int(M.w):
			var q := Vector2i(x, y)
			if roam_ok(q) and q.distance_to(player) > min_d and not wilds.any(func(w): return w.pos == q) and not npcs.any(func(n): return not n.hidden and n.pos == q):
				if q.distance_to(player) <= 11.5:
					near_tiles.append(q)
				else:
					far_tiles.append(q)
	var pool_t: Array = near_tiles if not near_tiles.is_empty() else far_tiles
	if pool_t.is_empty():
		return
	var p: Vector2i = pool_t[randi() % pool_t.size()]
	var lv: int = int(pick.lv[0]) + randi() % (int(pick.lv[1]) - int(pick.lv[0]) + 1)
	var c := Rpg.make(pick.id, lv)
	var temper := _wild_temper(String(pick.id), pick)
	var w := {
		"id": pick.id, "level": lv, "pos": p, "from": Vector2(p), "to": Vector2(p), "t": 1.0,
		"critter": c, "wt": 0.6 + randf() * 1.8, "face": 1 if randi() % 2 == 0 else -1,
		"pop": 0.0, "home": p, "temper": temper, "alert": false, "emote": {},
		"life": 99999.0 if c.shiny else randf_range(28.0, 46.0),
		"sleep_t": 0.0, "flee_t": 0.0, "hop_t": 0.0, "despawning": false,
	}
	wilds.append(w)
	_add_wild_rustle(p, 0.48, c.shiny)
	if c.shiny:
		w["shiny_heard"] = false
		w["shiny_ping_t"] = 4.5
		w["shiny_burst_t"] = 0.90
		if Vector2(p).distance_to(Vector2(player)) <= 11.5:
			w["shiny_heard"] = true
			if not battle_mode:
				Sfx.play("shiny_sparkle", 2.0, 0.0)
			shiny_seen.emit(w)
	elif audible and not battle_mode and Vector2(p).distance_to(Vector2(player)) <= 9.0:
		Sfx.play("cry_" + String(pick.id), -14.0)


func _spawn_shaking_grass() -> void:
	if not _has_tall_grass or enc.is_empty() or enc.get("grass", []).is_empty():
		return
	var cands := []
	for y in int(M.h):
		for x in int(M.w):
			var q := Vector2i(x, y)
			if terrain[y][x] == "grass" and not solid[y][x] and q.distance_to(player) >= 3.5 and q.distance_to(player) <= 10.0:
				if not wilds.any(func(w): return w.pos == q) and not npcs.any(func(n): return not n.hidden and n.pos == q):
					cands.append(q)
	if cands.is_empty():
		return
	var pick_p: Vector2i = cands[randi() % cands.size()]
	shaking_grass = {"pos": pick_p, "t": randf_range(16.0, 24.0), "tick": 0.6}
	_add_wild_rustle(pick_p, 0.45, true)


func remove_wild(w: Dictionary) -> void:
	wilds.erase(w)


## After a battle: wild critters calm down for a moment, so the next one can't pounce at once.
func grace() -> void:
	grace_until = Time.get_ticks_msec() + int(float(DB.COMBAT.roam.grace_s) * 1000.0)
	_grass_grace = maxi(_grass_grace, 3)
	for w in wilds:
		w.alert = false
		w["flee_t"] = 0.0


## One step for an alerted critter: toward the player (aggressive/curious) or away (skittish/repelled), staying near home.
func _react_step(w: Dictionary, toward: bool, calm: bool) -> bool:
	var diff: Vector2i = player - w.pos
	var dirs: Array = []
	var sx := signi(diff.x)
	var sy := signi(diff.y)
	if absi(diff.x) >= absi(diff.y):
		dirs = [Vector2i(sx, 0), Vector2i(0, sy if sy != 0 else 1), Vector2i(0, -sy if sy != 0 else -1)]
	else:
		dirs = [Vector2i(0, sy), Vector2i(sx if sx != 0 else 1, 0), Vector2i(-sx if sx != 0 else -1, 0)]
	if not toward:
		dirs = dirs.map(func(d): return -d)
	var leash := float(DB.COMBAT.roam.leash_tiles) * (1.0 if toward else 1.6)
	for d in dirs:
		if d == Vector2i.ZERO:
			continue
		var np: Vector2i = w.pos + d
		if np == player:
			if toward and not calm and not _is_repelled(w):
				w.face = 1 if diff.x > 0 else (-1 if diff.x < 0 else w.face)
				wild_bump.emit(w)
			return true
		if roam_ok(np) and not wilds.any(func(o): return o.pos == np) and not npcs.any(func(o): return not o.hidden and o.pos == np) \
				and Vector2(np).distance_to(Vector2(w.home)) <= leash:
			w.from = Vector2(w.pos)
			w.pos = np
			w.to = Vector2(np)
			w.t = 0.0
			w.face = 1 if d.x > 0 else (-1 if d.x < 0 else w.face)
			_add_wild_rustle(np, 0.32, false)
			return true
	return false


# ------------------------------------------------------------------ update

func _process(delta: float) -> void:
	t += delta
	if M.is_empty():
		return
	if battle_mode:
		queue_redraw()
		return
	if not _warp_fx.is_empty():
		_warp_fx.t = float(_warp_fx.t) - delta
		if float(_warp_fx.t) <= 0.0:
			_warp_fx = {}
	for gf in _gym_flashes:
		gf.t = float(gf.t) - delta
	_gym_flashes = _gym_flashes.filter(func(g): return float(g.t) > 0.0)
	# player movement (zero-stutter continuous tile-chaining like Gen 4/5 Pokémon)
	var step_over := 0.0
	if p_t < 1.0:
		var running: bool = Input.is_key_pressed(KEY_SHIFT) != bool(gs.options.get("auto_run", false))
		var spd := 7.2 if sliding else (3.1 if jumping else (4.2 * (2.2 if gs.bike_on else (1.95 if running and gs.bag.has("running_boots") else 1.0))))
		walk_anim_k = 1.65 if gs.bike_on else (1.45 if spd > 4.2 else 1.0)
		p_t += delta * spd
		if p_t >= 1.0:
			step_over = 0.0 if (jumping or sliding) else minf(0.45, p_t - 1.0)
			jumping = false
			sliding = false
			p_t = 1.0
			_arrived()
	if p_t >= 1.0 and not locked:
		var d := _input_dir()
		bump_sfx_t -= delta
		if d != Vector2i.ZERO:
			var nd := _dir_name(d)
			if nd != facing and not walking:
				facing = nd            # a tap turns you on the spot; keep holding to start walking
				turn_t = TURN_DELAY
			turn_t -= delta
			if turn_t > 0.0:
				pass
			else:
				facing = nd
				var np := player + d
				var wild_here := _wild_at(np)
				if not wild_here.is_empty():
					wild_bump.emit(wild_here)
				elif d == Vector2i(0, 1) and _in(np) and terrain[np.y][np.x] == "ledge_s" and not blocked(player + Vector2i(0, 2)):
					# Classic Pokémon one-way ledge hop (2 tiles south with jump arc!)
					var land := player + Vector2i(0, 2)
					p_from = Vector2(player)
					f_from = f_to
					f_to = p_from
					f_out = f_out or f_from != f_to
					player = land
					p_to = Vector2(land)
					p_t = 0.0
					walking = true
					jumping = true
					bump_t = -1.0
					step_parity = 1 - step_parity
					Sfx.play("whoosh", -8.0)
				elif not blocked(np):
					_just_warped = false
					p_from = Vector2(player)
					f_from = f_to                    # the partner steps onto the tile the player leaves
					f_to = p_from
					if absf(f_to.x - f_from.x) > 0.1:
						f_face = signf(f_to.x - f_from.x)
					f_out = f_out or f_from != f_to
					player = np
					p_to = Vector2(np)
					p_t = step_over
					walking = true
					bump_t = -1.0
					step_parity = 1 - step_parity
				else:
					if bump_t < 0.0:
						bump_t = 0.0
					bump_t += delta
					if bump_sfx_t <= 0.0:
						Sfx.play("block", -14.0)
						bump_sfx_t = 0.42
		else:
			walking = false
			bump_t = -1.0
			turn_t = 0.0
	# NPC wandering (crisp constant-speed Pokémon grid-stepping, zero sliding!)
	for n in npcs:
		if n.hidden:
			continue
		if bool(n.get("shiny", false)):
			_tick_shiny_cue(n, n.pos, delta)
		if not n.get("script_walk", false):
			n.draw_pos = n.draw_pos.move_toward(Vector2(n.pos), delta * 3.8)
		if int(n.get("wander", 0)) > 0 and not locked and n.draw_pos.distance_to(Vector2(n.pos)) < 0.02:
			n.wt -= delta
			if n.wt <= 0:
				n.wt = 1.6 + randf() * 2.4
				var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
				var d: Vector2i = dirs[randi() % 4]
				var np: Vector2i = n.pos + d
				n.facing = _dir_name(d)
				if np.distance_to(n.home) <= int(n.wander) and not blocked(np, n) and np != player and Vector2(np) != p_to:
					n.pos = np
					n["step_parity"] = 1 - int(n.get("step_parity", 0))
	if not rustle.is_empty():
		rustle.t -= delta
		if rustle.t <= 0:
			rustle = {}
	for wr in _wild_rustles:
		wr.t = float(wr.t) - delta
	_wild_rustles = _wild_rustles.filter(func(r): return float(r.t) > 0.0)
	# B2W2-style Shaking Tall Grass phenomenon timer
	if _has_tall_grass and not enc.is_empty() and not locked:
		if not shaking_grass.is_empty():
			shaking_grass.t = float(shaking_grass.t) - delta
			shaking_grass.tick = float(shaking_grass.tick) - delta
			if float(shaking_grass.tick) <= 0.0:
				shaking_grass.tick = randf_range(1.6, 2.4)
				_add_wild_rustle(shaking_grass.pos, 0.36, true)
			if float(shaking_grass.t) <= 0.0 or Vector2(shaking_grass.pos).distance_to(Vector2(player)) > 15.0:
				shaking_grass = {}
				_shake_cd = randf_range(12.0, 20.0)
		else:
			_shake_cd -= delta
			if _shake_cd <= 0.0:
				_spawn_shaking_grass()
				_shake_cd = randf_range(14.0, 22.0)
	# Wild Pokémon roam & behave authentically inside tall grass (SwSh / Let's Go / Essentials style)
	var RM: Dictionary = DB.COMBAT.roam
	var calm := Time.get_ticks_msec() < grace_until
	var noisy := _player_noisy()
	var notice_r := 5.4 if noisy else maxf(3.5, float(RM.notice_tiles) - 0.5)
	var to_remove := []
	for w in wilds:
		var is_sh := bool(w.critter.shiny)
		if is_sh:
			_tick_shiny_cue(w, w.pos, delta)
		if bool(w.get("despawning", false)):
			w.pop = maxf(0.0, float(w.get("pop", 1.0)) - delta * 2.8)
			if float(w.pop) <= 0.02:
				to_remove.append(w)
			continue
		w.pop = minf(1.0, float(w.get("pop", 1.0)) + delta * 3.0)
		if float(w.get("hop_t", 0.0)) > 0.0:
			w["hop_t"] = maxf(0.0, float(w["hop_t"]) - delta)
		if not w.get("emote", {}).is_empty():
			w.emote.t -= delta
			if w.emote.t <= 0:
				w.emote = {}
		var dist: float = Vector2(w.pos).distance_to(Vector2(player))
		# Natural despawn back into tall grass if stale or far off-screen (NEVER despawn Shiny!)
		if not is_sh and w.has("life") and not locked:
			w["life"] = float(w["life"]) - delta
			if (float(w["life"]) <= 0.0 and dist > 4.5) or dist > 15.5:
				w["despawning"] = true
				_add_wild_rustle(w.pos, 0.45, false)
				continue
		var temper := String(w.get("temper", "passive"))
		var repelled := _is_repelled(w)
		var eff_temper := "skittish" if (repelled and temper != "passive") else temper
		# Calm species occasionally nap in the tall grass (zZ), waking up if you run nearby!
		if float(w.get("sleep_t", 0.0)) > 0.0:
			w["sleep_t"] = float(w["sleep_t"]) - delta
			if noisy and dist <= 4.5:
				w["sleep_t"] = 0.0
				w.emote = {"ch": "?", "t": 0.75}
				w["hop_t"] = 0.28
				w.face = 1 if player.x > w.pos.x else (-1 if player.x < w.pos.x else w.face)
			else:
				if w.get("emote", {}).is_empty():
					w.emote = {"ch": "zZ", "t": 1.3}
				continue
		if eff_temper != "passive" and eff_temper != "calm" and not locked and not calm:
			if not w.alert and dist <= notice_r:
				w.alert = true
				w.face = 1 if player.x > w.pos.x else (-1 if player.x < w.pos.x else w.face)
				if eff_temper == "aggressive":
					w.emote = {"ch": "!", "t": 0.75}
					w["hop_t"] = 0.28
					if dist <= 8.0 and not battle_mode:
						Sfx.play("cry_" + String(w.id), -12.0)
				elif eff_temper == "curious":
					w.emote = {"ch": "?", "t": 0.85}
					w["hop_t"] = 0.30
				else:
					w.emote = {"ch": "?", "t": 0.75}
					w["hop_t"] = 0.22
				w.wt = float(RM.alert_s)
			elif w.alert and dist > float(RM.forget_tiles):
				w.alert = false
				w["flee_t"] = 0.0
		if w.t < 1.0:
			var move_spd := 4.4 if (w.get("alert", false) and eff_temper in ["aggressive", "skittish"]) else 2.6
			w.t = minf(1.0, w.t + delta * move_spd)
		elif w.get("alert", false) and not locked:
			if eff_temper == "curious":
				# Curious Pokémon face you, hop playfully with ♪, and gently take a peek without ambush-charging!
				w.face = 1 if player.x > w.pos.x else (-1 if player.x < w.pos.x else w.face)
				w.wt -= delta
				if w.wt <= 0.0:
					w.wt = randf_range(1.1, 2.0)
					if dist > 2.2:
						_react_step(w, true, true)
					else:
						w.emote = {"ch": "♪", "t": 0.85}
						w["hop_t"] = 0.30
						_add_wild_rustle(w.pos, 0.32, false)
			else:
				if eff_temper == "skittish":
					w["flee_t"] = float(w.get("flee_t", 0.0)) + delta
				w.wt -= delta
				if w.wt <= 0:
					w.wt = float(RM.react_step_s)
					var moved := _react_step(w, eff_temper == "aggressive", calm)
					# Skittish Pokémon that get chased too long or cornered burrow safely back into the grass (never Shinies!)
					if eff_temper == "skittish" and not is_sh and not repelled and w.has("life"):
						if (not moved and float(w.get("flee_t", 0.0)) >= 2.0) or float(w.get("flee_t", 0.0)) >= 4.8:
							w.emote = {"ch": "~", "t": 0.45}
							w["despawning"] = true
							_add_wild_rustle(w.pos, 0.48, false)
		else:
			w.wt -= delta
			if w.wt <= 0 and not locked:
				w.wt = 0.9 + randf() * 2.1
				# Calm species occasionally settle down for a brief nap in the tall grass
				if temper == "calm" and w.has("life") and randf() < 0.24:
					w["sleep_t"] = randf_range(4.0, 6.8)
					w.emote = {"ch": "zZ", "t": 1.3}
					continue
				# Occasional playful idle hop in place inside tall grass
				if temper != "passive" and w.has("life") and randf() < 0.16:
					w["hop_t"] = 0.28
					_add_wild_rustle(w.pos, 0.32, false)
					if temper == "curious":
						w.emote = {"ch": "♪", "t": 0.75}
					continue
				var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
				var d: Vector2i = dirs[randi() % 4]
				var np: Vector2i = w.pos + d
				if roam_ok(np) and not wilds.any(func(o): return o.pos == np) and not npcs.any(func(o): return not o.hidden and o.pos == np) \
						and Vector2(np).distance_to(Vector2(w.get("home", np))) <= float(RM.leash_tiles):
					if np == player:
						if not calm and not repelled:
							wild_bump.emit(w)
					else:
						w.from = Vector2(w.pos)
						w.pos = np
						w.to = Vector2(np)
						w.t = 0.0
						w.face = 1 if d.x > 0 else (-1 if d.x < 0 else w.face)
						_add_wild_rustle(np, 0.28, false)
	for rw in to_remove:
		wilds.erase(rw)
	if not enc.is_empty() and wilds.size() < int(enc.get("max_wild", 0)):
		spawn_t += delta
		if spawn_t > 2.8:
			spawn_t = 0.0
			_spawn_wild(true)
	if not bubble.is_empty():
		bubble.t -= delta
		if bubble.t <= 0:
			bubble = {}
	_update_camera()
	queue_redraw()


func _unhandled_input(e: InputEvent) -> void:
	if locked or M.is_empty():
		return
	if (e.is_action_pressed("ui_accept") or (e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_E)) and p_t >= 1.0:
		_try_interact()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("ui_cancel") or (e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ESCAPE, KEY_X, KEY_M]):
		menu_requested.emit()
		get_viewport().set_input_as_handled()


func _input_dir() -> Vector2i:
	if Input.is_action_pressed("ui_up") or Input.is_key_pressed(KEY_W):
		return Vector2i(0, -1)
	if Input.is_action_pressed("ui_down") or Input.is_key_pressed(KEY_S):
		return Vector2i(0, 1)
	if Input.is_action_pressed("ui_left") or Input.is_key_pressed(KEY_A):
		return Vector2i(-1, 0)
	if Input.is_action_pressed("ui_right") or Input.is_key_pressed(KEY_D):
		return Vector2i(1, 0)
	return Vector2i.ZERO


func _dir_name(d: Vector2i) -> String:
	if d.y < 0:
		return "up"
	if d.y > 0:
		return "down"
	return "left" if d.x < 0 else "right"


func _dir_vec(f: String) -> Vector2i:
	return {"up": Vector2i(0, -1), "down": Vector2i(0, 1), "left": Vector2i(-1, 0), "right": Vector2i(1, 0)}[f]


func _wild_at(p: Vector2i) -> Dictionary:
	for w in wilds:
		if w.pos == p:
			return w
	return {}


func _arrived() -> void:
	gs.pos = player
	gs.facing = facing
	step_done.emit(player)
	for w in M.warps:
		if Vector2i(int(w.at[0]), int(w.at[1])) == player:
			walking = false
			locked = true
			var w_emit: Dictionary = w
			if w.has("connection_target") and not w.has("to"):
				w_emit = w.duplicate(true)
				var ct: Dictionary = w.connection_target
				w_emit["to"] = String(ct.get("map", ""))
				w_emit["pos"] = ct.get("pos", [0, 0])
				w_emit["facing"] = String(ct.get("facing", facing))
			warp.emit(w_emit)
			return
	for tr in M.triggers:
		var r := Rect2i(int(tr.rect[0]), int(tr.rect[1]), int(tr.rect[2]), int(tr.rect[3]))
		if r.has_point(player) and not (tr.has("unless") and gs.flags.get(tr.unless, false)) and (not tr.has("if") or gs.flags.get(tr["if"], false)):
			walking = false
			locked = true
			trigger.emit(tr.script)
			return
	# trainers' line of sight (classic Pokémon: full corridor span + elbow-bump detection)
	for n in npcs:
		if n.get("trainer", false) and not n.defeated and not n.hidden and int(n.get("sight", 0)) > 0:
			var dv := _dir_vec(n.facing)
			var reach := maxi(5, int(n.sight))
			for k in range(1, reach + 1):
				var p: Vector2i = n.pos + dv * k
				if blocked(p) and p != player:
					break
				if p == player:
					walking = false
					locked = true
					trainer_spotted.emit(n)
					return
			# Also spot if player sneaks right next to the trainer's side (1 tile away, not directly behind)
			var delta_p: Vector2i = player - n.pos
			if absi(delta_p.x) + absi(delta_p.y) == 1 and delta_p != -dv:
				n.facing = "down" if delta_p.y > 0 else ("up" if delta_p.y < 0 else ("right" if delta_p.x > 0 else "left"))
				walking = false
				locked = true
				trainer_spotted.emit(n)
				return
	# Gym electric warp pads (Gym 4 Tobi's Geyserwind Hall)
	if not _just_warped:
		for gw in M.get("gym_warps", []):
			if Vector2i(int(gw.at[0]), int(gw.at[1])) == player:
				var dst := Vector2i(int(gw.to[0]), int(gw.to[1]))
				var wc := Color(String(gw.get("color", "#38e8ff")))
				Sfx.play("zap", -4.0)
				_just_warped = true
				walking = false
				sliding = false
				place_player(dst, String(gw.get("facing", facing)))
				gs.pos = dst
				_warp_fx = {"pos": dst, "t": 0.45, "col": wc}
				queue_redraw()
				return
	# Gym directional sand-conveyor trenches (Gym 5 Mika's Sunbone Citadel)
	for pt in M.get("push_tiles", []):
		if Vector2i(int(pt.at[0]), int(pt.at[1])) == player:
			var pdir := String(pt.get("dir", "down"))
			var np_s := player + _dir_vec(pdir)
			if not blocked(np_s):
				facing = pdir
				p_from = Vector2(player)
				f_from = f_to
				f_to = p_from
				f_out = f_out or f_from != f_to
				player = np_s
				p_to = Vector2(np_s)
				p_t = 0.0
				walking = true
				sliding = true
				Sfx.play("whoosh", -12.0)
				return
	# Gym authentic Pokémon ice-sliding physics (Gym 7 Juno's Kelpstone Sanctum)
	if bool(M.get("gym_ice_slide", false)) and _in(player) and player.y < cell_tile.size() and String(cell_tile[player.y][player.x]) == "ice":
		var np_i := player + _dir_vec(facing)
		if not blocked(np_i):
			p_from = Vector2(player)
			f_from = f_to
			f_to = p_from
			f_out = f_out or f_from != f_to
			player = np_i
			p_to = Vector2(np_i)
			p_t = 0.0
			walking = true
			sliding = true
			return
	# tall grass: it rustles, and sometimes something jumps out (encounters.json grass_chance)
	# caves: any step on cave floor can meet something (terrain "cave"; no grass drawn over the player)
	if _in(player) and terrain[player.y][player.x] == "cave":
		if not enc.is_empty() and randf() < float(enc.get("cave_chance", 0.06)):
			var ce := pick_entry(enc.get("cave", enc.get("grass", [])))
			if not ce.is_empty():
				walking = false
				locked = true
				grass_encounter.emit(ce)
				return
	if _in(player) and terrain[player.y][player.x] == "grass":
		rustle = {"pos": player, "t": 0.35}
		# B2W2 Shaking Tall Grass phenomenon: stepping onto the rustling grass guarantees a rare/HA encounter!
		if not shaking_grass.is_empty() and Vector2i(shaking_grass.pos) == player and not enc.is_empty():
			var se: Dictionary = pick_entry(enc.get("grass", [])).duplicate(true)
			shaking_grass = {}
			_shake_cd = randf_range(16.0, 24.0)
			if not se.is_empty():
				se["shaking"] = true
				_grass_steps = 0
				_grass_grace = 3
				walking = false
				locked = true
				grass_encounter.emit(se)
				return
		if not enc.is_empty():
			var base_ch := float(enc.get("grass_chance", 0.125))
			if base_ch > 0.0:
				if _grass_grace > 0:
					_grass_grace -= 1
				else:
					_grass_steps += 1
					# Authentic Pokemon tall-grass pacing: slightly gentler random ambush when visible wilds roam the grass
					var visible_k := 0.78 if not wilds.is_empty() else 1.0
					var eff_ch := maxf(0.085, base_ch * visible_k) + maxf(0.0, float(_grass_steps - 6) * 0.032)
					if randf() < minf(0.42, eff_ch):
						var e := pick_entry(enc.get("grass", []))
						if not e.is_empty():
							_grass_steps = 0
							_grass_grace = 3
							walking = false
							locked = true
							grass_encounter.emit(e)


func _try_interact() -> void:
	var front := player + _dir_vec(facing)
	if follower_visible() and Vector2i(follower_pos().round()) == front:
		if absf(float(player.x - front.x)) > 0:
			f_face = signf(float(player.x - front.x))
		interact.emit("follower", {})
		return
	for n in npcs:
		if not n.hidden and n.pos == front:
			n.facing = {"up": "down", "down": "up", "left": "right", "right": "left"}[facing]
			interact.emit("npc", n)
			return
	# Classic Pokémon talk-across-counter (Nurse Joy / Poké Mart Clerk standing 1 tile behind a desk/counter)
	if _in(front) and solid[front.y][front.x]:
		var across := front + _dir_vec(facing)
		for n in npcs:
			if not n.hidden and n.pos == across:
				n.facing = {"up": "down", "down": "up", "left": "right", "right": "left"}[facing]
				interact.emit("npc", n)
				return
	for o in M.objects:
		if not _obj_visible(o):
			continue
		var r := Rect2i(int(o.at[0]), int(o.at[1]), int(o.w), int(o.h))
		if r.has_point(front):
			if o.has("interact"):
				interact.emit("object", o.interact)
				return
			var flavor := _object_flavor(o)
			if flavor != "":
				interact.emit("object", {"text": flavor})
				return
	var w := _wild_at(front)
	if not w.is_empty():
		wild_bump.emit(w)
		return
	if _in(front) and String(legend.get(M.tiles[front.y][front.x], [""])[0]).begins_with("water"):
		fish.emit(front)


## True if the tile is water (for fishing).
## Clears an object's solid tiles (after its hide_flag is set, e.g. an item picked up).
func unblock(o: Dictionary) -> void:
	for yy in range(int(o.at[1]), int(o.at[1]) + int(o.h)):
		for xx in range(int(o.at[0]), int(o.at[0]) + int(o.w)):
			if _in(Vector2i(xx, yy)):
				solid[yy][xx] = false


func is_water(p: Vector2i) -> bool:
	return _in(p) and String(legend.get(M.tiles[p.y][p.x], [""])[0]).begins_with("water")


## Walks an NPC to a tile next to the player (trainer approach). Awaitable.
func walk_npc_to_player(n: Dictionary) -> void:
	var dv := _dir_vec(n.facing)
	var steps := 0
	while n.pos + dv != player and steps < 12:
		var np: Vector2i = n.pos + dv
		if blocked(np, n):
			break
		n.pos = np
		steps += 1
		await get_tree().create_timer(0.18).timeout


func _update_camera() -> void:
	if not is_inside_tree():
		return
	var sc_now := _cur_scale()
	scale = Vector2(sc_now, sc_now)
	var vp := get_viewport_rect().size
	var pp := _player_px() * sc_now
	var mw := float(M.get("w", 1)) * TS * sc_now
	var mh := float(M.get("h", 1)) * TS * sc_now
	var x := vp.x / 2.0 - pp.x
	var y := vp.y / 2.0 - pp.y
	x = clampf(x, vp.x - mw, 0.0) if mw > vp.x else (vp.x - mw) / 2.0
	y = clampf(y, vp.y - mh, 0.0) if mh > vp.y else (vp.y - mh) / 2.0
	position = Vector2(round(x), round(y))


func _player_px() -> Vector2:
	var k := clampf(p_t, 0.0, 1.0)
	return (p_from.lerp(p_to, k) + Vector2(0.5, 0.5)) * TS


# ------------------------------------------------------------------ drawing

func _tile(name: String) -> Rect2:
	if anim.has(name):
		var fr: Array = anim[name]
		name = String(fr[int(t * 2.0 * fr.size() / 2.0) % fr.size()])   # 2-frame tiles at 2 fps, water's 4 frames at 4 fps
	return Rect2(int(tile_order.get(name, 0)) * TS, 0, TS, TS)


static func _cell_hash(x: int, y: int) -> int:
	return absi((x * 73856093) ^ (y * 19349663) ^ 0x5bd1e995) % 9973


## Works out, once per map, which overlay pieces each cell needs: foam where water meets land, grass / snow / ash / sand
## spilling softly over lower ground, and cliffs with a lit lip, a dark face and a shadow below. Rules: tiles.json "edges".
func _build_overlay(rules: Dictionary) -> void:
	overlay = []
	cell_tile = []
	var W := int(M.w)
	var H := int(M.h)
	var water: String = rules.get("water", "~")
	var noshore: String = rules.get("noshore", "~")
	var fringe: Dictionary = rules.get("fringe", {})
	var cliff: String = rules.get("cliff", "")
	var ch := func(x: int, y: int) -> String:
		if x < 0 or y < 0 or x >= W or y >= H:
			return ""
		return String(M.tiles[y])[x]
	var dirs := {"n": Vector2i(0, -1), "e": Vector2i(1, 0), "s": Vector2i(0, 1), "w": Vector2i(-1, 0)}
	var corners := {"nw": [Vector2i(-1, -1), "n", "w"], "ne": [Vector2i(1, -1), "n", "e"], "sw": [Vector2i(-1, 1), "s", "w"], "se": [Vector2i(1, 1), "s", "e"]}
	for y in H:
		var orow := []
		var trow := []
		for x in W:
			var c: String = ch.call(x, y)
			var base: String = String(legend.get(c, ["grass"])[0])
			if variants.has(base):
				var vs: Array = variants[base]
				base = String(vs[_cell_hash(x, y) % vs.size()])
			trow.append(base)
			var pieces := []
			if edges_tex != null:
				if c in water and c != "":
					var land := {}
					for d in dirs:
						var nb: String = ch.call(x + dirs[d].x, y + dirs[d].y)
						land[d] = nb != "" and not (nb in noshore)
						if land[d]:
							pieces.append("shore#_" + d)
					for k in corners:
						var nb2: String = ch.call(x + corners[k][0].x, y + corners[k][0].y)
						if nb2 != "" and not (nb2 in noshore) and not land[corners[k][1]] and not land[corners[k][2]]:
							pieces.append("shore#_" + k)
				elif fringe.has(c):
					var my_rank := int(fringe[c][1])
					var higher := {}
					for d in dirs:
						var nb: String = ch.call(x + dirs[d].x, y + dirs[d].y)
						higher[d] = ""
						if fringe.has(nb) and int(fringe[nb][1]) > my_rank and String(fringe[nb][0]) != "":
							higher[d] = String(fringe[nb][0])
							pieces.append(higher[d] + "_" + d)
					for k in corners:
						var nb2: String = ch.call(x + corners[k][0].x, y + corners[k][0].y)
						if fringe.has(nb2) and int(fringe[nb2][1]) > my_rank and String(fringe[nb2][0]) != "" \
								and higher[corners[k][1]] == "" and higher[corners[k][2]] == "":
							pieces.append(String(fringe[nb2][0]) + "_" + k)
				if c in cliff and c != "":
					if not (String(ch.call(x, y - 1)) in cliff) or ch.call(x, y - 1) == "":
						pieces.append("lip")
					var below: String = ch.call(x, y + 1)
					if below != "" and not (below in cliff):
						pieces.append("face")
				elif c != "" and String(ch.call(x, y - 1)) != "" and String(ch.call(x, y - 1)) in cliff and not (c in water):
					pieces.append("drop")
				var above: String = ch.call(x, y - 1)
				if above != "" and above in String(rules.get("shadow_from", "")) and not (c in String(rules.get("shadow_from", ""))):
					pieces.append("drop")   # boardwalks and bridges cast a shadow on the water below
			orow.append(pieces)
		overlay.append(orow)
		cell_tile.append(trow)


func _draw_overlay(x: int, y: int) -> void:
	if edges_tex == null or y >= overlay.size():
		return
	var foam := int(t * 1.5) % 2
	for p in overlay[y][x]:
		var n: String = String(p).replace("#", str(foam))
		if edge_order.has(n):
			draw_texture_rect_region(edges_tex, Rect2(x * TS, y * TS, TS, TS), Rect2(int(edge_order[n]) * TS, 0, TS, TS), tint)


func _draw_b2w2_tile(tname: String, x: int, y: int) -> void:
	if tname == "" or b2w2_tex == null:
		return
	var eff := tname
	if b2w2_anim.has(tname):
		var frames: Array = b2w2_anim[tname]
		if not frames.is_empty():
			eff = String(frames[int(t * 2.1) % frames.size()])
	if not b2w2_tiles.has(eff):
		return
	var idx := int(b2w2_tiles[eff])
	var col := idx % b2w2_cols
	var row := idx / b2w2_cols
	draw_texture_rect_region(
		b2w2_tex,
		Rect2(x * TS, y * TS, TS, TS),
		Rect2(col * b2w2_ts, row * b2w2_ts, b2w2_ts, b2w2_ts),
		tint
	)


func _draw_b2w2_cell(grid: Array, x: int, y: int) -> bool:
	if y < 0 or y >= grid.size():
		return false
	var row: Array = grid[y]
	if x < 0 or x >= row.size():
		return false
	var v = row[x]
	if v is String:
		if v == "":
			return false
		_draw_b2w2_tile(v, x, y)
		return true
	if v is Array and not v.is_empty():
		for item in v:
			_draw_b2w2_tile(String(item), x, y)
		return true
	return false


func _draw() -> void:
	if M.is_empty():
		return
	var vp := get_viewport_rect().size
	var sc_now := _cur_scale()
	var x0 := maxi(0, int(-position.x / (TS * sc_now)) - 1)
	var y0 := maxi(0, int(-position.y / (TS * sc_now)) - 1)
	var x1 := mini(int(M.w), x0 + int(vp.x / (TS * sc_now)) + 3)
	var y1 := mini(int(M.h), y0 + int(vp.y / (TS * sc_now)) + 3)
	if _has_b2w2_layers:
		var g_grid: Array = b2w2_layers.get("ground", [])
		var d_grid: Array = b2w2_layers.get("terrain_detail", [])
		# Seamless outdoor border fill so narrow routes/cities never show dark void bars
		if bool(M.get("outdoor", true)) and not g_grid.is_empty():
			var vx0 := int(floor(-position.x / (TS * sc_now))) - 1
			var vy0 := int(floor(-position.y / (TS * sc_now))) - 1
			var vx1 := vx0 + int(ceil(vp.x / (TS * sc_now))) + 3
			var vy1 := vy0 + int(ceil(vp.y / (TS * sc_now))) + 3
			var c_grid_b: Array = b2w2_layers.get("collision_objects", [])
			var o_grid_b: Array = b2w2_layers.get("overhead_fringe", [])
			var mw := int(M.w)
			var mh := int(M.h)
			for by in range(vy0, vy1):
				for bx in range(vx0, vx1):
					if bx >= 0 and bx < mw and by >= 0 and by < mh:
						continue
					var cx := clampi(bx, 0, mw - 1)
					var cy := clampi(by, 0, mh - 1)
					var eg = g_grid[cy][cx]
					var eg_name := String(eg[0]) if (eg is Array and not eg.is_empty()) else String(eg)
					if eg_name != "":
						_draw_b2w2_tile(eg_name, bx, by)
					var has_edge_tree := false
					if cy < c_grid_b.size() and cx < c_grid_b[cy].size():
						var ec := String(c_grid_b[cy][cx])
						if ec == "tree_trunk" or ec == "cycad_base":
							has_edge_tree = true
					if not has_edge_tree and cy < o_grid_b.size() and cx < o_grid_b[cy].size():
						var eo := String(o_grid_b[cy][cx])
						if eo.begins_with("canopy_"):
							has_edge_tree = true
					if has_edge_tree:
						_draw_b2w2_tile("tree_trunk", bx, by)
						var can := "canopy_cycad" if ((absi(bx * 7 + by * 13)) % 5 == 0) else "canopy_mid"
						_draw_b2w2_tile(can, bx, by)
		# Layer 1: ground (32x32 crisp Unova terrain, water, paths, plazas, cliffs)
		for y in range(y0, y1):
			var row: String = M.tiles[y]
			for x in range(x0, x1):
				if not _draw_b2w2_cell(g_grid, x, y):
					var tn: String = cell_tile[y][x] if y < cell_tile.size() else String(legend.get(row[x], ["grass"])[0])
					draw_texture_rect_region(tiles_tex, Rect2(x * TS, y * TS, TS, TS), _tile(tn), tint)
		# Layer 2: terrain_detail (tall grass, flowers, ledges, stairs, 45-deg drop shadows, curbs, amber runes)
		for y in range(y0, y1):
			for x in range(x0, x1):
				var drew_det := _draw_b2w2_cell(d_grid, x, y)
				if not drew_det and y < terrain.size() and terrain[y][x] == "ledge_s":
					_draw_ledge(x, y)
	else:
		for y in range(y0, y1):
			var row: String = M.tiles[y]
			for x in range(x0, x1):
				var tn: String = cell_tile[y][x] if y < cell_tile.size() else String(legend.get(row[x], ["grass"])[0])
				draw_texture_rect_region(tiles_tex, Rect2(x * TS, y * TS, TS, TS), _tile(tn), tint)
				_draw_overlay(x, y)
				if y < terrain.size() and terrain[y][x] == "ledge_s":
					_draw_ledge(x, y)
	# Floor Gym mechanisms: directional sand conveyors (Gym 5) & electric warp pads (Gym 4)
	for pt in M.get("push_tiles", []):
		_draw_push_tile(int(pt.at[0]), int(pt.at[1]), String(pt.get("dir", "down")))
	for gw in M.get("gym_warps", []):
		_draw_gym_warp(int(gw.at[0]), int(gw.at[1]), Color(String(gw.get("color", "#38e8ff"))), String(gw.get("label", "")))
	for gf in _gym_flashes:
		var gpos: Vector2i = gf.pos
		var ga := clampf(float(gf.t) / 0.65, 0.0, 1.0)
		var gc: Color = gf.col
		draw_rect(Rect2(gpos.x * TS, gpos.y * TS, TS, TS), Color(gc.r, gc.g, gc.b, ga * 0.72))
		draw_rect(Rect2(gpos.x * TS + 2, gpos.y * TS + 2, TS - 4, TS - 4), Color(1, 1, 1, ga * 0.85))
	# Layer 3: collision_objects + y-sorted buildings, NPCs, wilds, follower, player
	var items := []
	if _has_b2w2_layers and b2w2_layers.has("collision_objects"):
		var c_grid: Array = b2w2_layers.collision_objects
		for y in range(y0, mini(y1, c_grid.size())):
			var crow: Array = c_grid[y]
			for x in range(x0, mini(x1, crow.size())):
				var cv = crow[x]
				if (cv is String and cv != "") or (cv is Array and not cv.is_empty()):
					items.append({"y": (float(y) + 0.96) * TS, "kind": "col_tile", "x": x, "ty": y, "v": cv})
	for o in M.objects:
		if not _obj_visible(o):
			continue
		items.append({"y": (float(o.at[1]) + float(o.h)) * TS, "kind": "obj", "o": o})
	for n in npcs:
		if not n.hidden and not battle_mode:
			items.append({"y": (n.draw_pos.y + 1.0) * TS, "kind": "npc", "n": n})
	for w in wilds:
		var wp: Vector2 = w.from.lerp(w.to, w.t)
		items.append({"y": (wp.y + 1.0) * TS, "kind": "wild", "w": w, "p": wp})
	if not battle_mode:
		items.append({"y": _player_px().y + TS * 0.5, "kind": "player"})
		if follower_visible():
			items.append({"y": (follower_pos().y + 1.0) * TS - 0.1, "kind": "follower"})
	items.sort_custom(func(a, b): return a.y < b.y)
	for it in items:
		match it.kind:
			"col_tile":
				var cv = it.v
				if cv is String:
					_draw_b2w2_tile(cv, int(it.x), int(it.ty))
				elif cv is Array:
					for cn in cv:
						_draw_b2w2_tile(String(cn), int(it.x), int(it.ty))
			"obj":
				_draw_obj(it.o)
			"npc":
				_draw_char(it.n.sprite, it.n.facing, (it.n.draw_pos + Vector2(0.5, 1.0)) * TS, it.n.get("script_walk", false) or it.n.draw_pos.distance_to(Vector2(it.n.pos)) > 0.05, -1, it.n)
			"wild":
				_draw_wild(it.w, it.p)
			"follower":
				_draw_follower()
			"player":
				var j_arc := -sin(p_t * PI) * 10.5 if jumping and p_t < 1.0 else 0.0
				var bob := j_arc if jumping else (-absf(sin(p_t * PI)) * 1.5 if p_t < 1.0 and Data.world_tex(gs.look + "_walk") == null else 0.0)
				if jumping:
					draw_circle(_player_px() + Vector2(0, TS * 0.42), 5.0, Color(0, 0, 0, 0.34))
				var pcol := 0
				if p_t < 1.0 and not sliding:
					pcol = (1 if step_parity == 0 else 3) if p_t < 0.55 else 0   # foot forward, then stand
				elif bump_t >= 0.0:
					pcol = [0, 1, 0, 3][int(bump_t * 4.5) % 4]               # marching on the spot
				_draw_char(gs.look, facing, _player_px() + Vector2(0, TS * 0.5 + bob), (p_t < 1.0 and not sliding) or bump_t >= 0.0, pcol)
				if not jumping:
					_grass_over(Vector2i(round(p_to.x), round(p_to.y)))
					_draw_rustle()
	# Layer 4: overhead_fringe (tree canopies, building eaves, bridge arches, lamp tops rendered ABOVE player Y-index!)
	if _has_b2w2_layers and b2w2_layers.has("overhead_fringe"):
		var f_grid: Array = b2w2_layers.overhead_fringe
		for y in range(y0, mini(y1, f_grid.size())):
			for x in range(x0, x1):
				_draw_b2w2_cell(f_grid, x, y)
	if not battle_mode:
		_draw_shaking_grass()
		_draw_wild_rustles()
	if not _warp_fx.is_empty():
		var wp_c := (Vector2(_warp_fx.pos) + Vector2(0.5, 0.5)) * TS
		var wa := clampf(float(_warp_fx.t) / 0.45, 0.0, 1.0)
		var wc: Color = _warp_fx.col
		draw_circle(wp_c, (1.0 - wa) * 18.0 + 4.0, Color(wc.r, wc.g, wc.b, wa * 0.45))
		draw_arc(wp_c, (1.0 - wa) * 20.0 + 3.0, 0, TAU, 20, Color(1, 1, 1, wa * 0.9), 1.8)
	if bool(M.get("gym_darkness", false)) and not battle_mode:
		_draw_gym_darkness(x0, y0, x1, y1)
	if not bubble.is_empty():
		var bp: Vector2 = (Vector2(bubble.pos) + Vector2(0.5, -0.85)) * TS
		_draw_emote_bubble(bp, String(bubble.get("ch", "!")), clampf(float(bubble.t) / 0.18, 0.0, 1.0))
	# Subtle Gen 5 / Pokémon Studio outdoor atmosphere motes (sunlit pollen, embers, snow)
	if bool(M.get("outdoor", false)) and not battle_mode:
		var mid_s := String(M.get("id", ""))
		var mcol := Color(1.0, 0.94, 0.62, 0.36)
		var drift_x := 6.0
		var drift_y := 3.5
		if "rime" in mid_s or "glacier" in mid_s:
			mcol = Color(0.92, 0.98, 1.0, 0.55)
			drift_x = -8.0
			drift_y = 14.0
		elif "cinder" in mid_s or "ember" in mid_s or "basalt" in mid_s:
			mcol = Color(1.0, 0.58, 0.22, 0.45)
			drift_x = 4.0
			drift_y = -11.0
		elif "lantern" in mid_s or "mire" in mid_s:
			mcol = Color(0.55, 0.98, 0.76, 0.44)
			drift_x = 3.0
			drift_y = -5.0
		var vw := float(x1 - x0) * TS
		var vh := float(y1 - y0) * TS
		if vw > 16.0 and vh > 16.0:
			for i in 14:
				var sx := fposmod(float(i * 73) + t * drift_x + sin(t * 1.1 + i) * 6.0, vw) + float(x0) * TS
				var sy := fposmod(float(i * 47) + t * drift_y + cos(t * 0.9 + i * 1.3) * 4.0, vh) + float(y0) * TS
				draw_circle(Vector2(sx, sy), 1.0 + float(i % 2) * 0.45, mcol)


func _grass_over(p: Vector2i, sway_x := 0.0, frac := 0.5) -> void:
	if _in(p) and terrain[p.y][p.x] == "grass":
		if _has_b2w2_layers and b2w2_tex != null and b2w2_layers.has("terrain_detail"):
			var d_grid: Array = b2w2_layers.terrain_detail
			if p.y < d_grid.size() and p.x < d_grid[p.y].size():
				var dv = d_grid[p.y][p.x]
				var gname := ""
				if dv is String:
					gname = dv
				elif dv is Array:
					for cn in dv:
						if "grass" in String(cn):
							gname = String(cn)
							break
				if gname != "" and b2w2_tiles.has(gname):
					var idx := int(b2w2_tiles[gname])
					var col := idx % b2w2_cols
					var row := idx / b2w2_cols
					draw_texture_rect_region(
						b2w2_tex,
						Rect2(p.x * TS + sway_x, p.y * TS + TS * (1.0 - frac), TS, TS * frac),
						Rect2(col * b2w2_ts, row * b2w2_ts + b2w2_ts * (1.0 - frac), b2w2_ts, b2w2_ts * frac),
						tint
					)
					return
		var r := _tile(String(legend.get(M.tiles[p.y][p.x], ["tallgrass0"])[0]))   # reeds, ash grass and snow grass too
		draw_texture_rect_region(tiles_tex, Rect2(p.x * TS + sway_x, p.y * TS + TS * (1.0 - frac), TS, TS * frac), Rect2(r.position + Vector2(0, TS * (1.0 - frac)), Vector2(TS, TS * frac)), tint)


## Exact painted door center (in native sprite px from left edge) so the player walks dead-center into every door.
const DOOR_ANCHOR_X := {
	"farmhouse": 20.5,
	"city_house": 30.0,
	"house": 20.5,
	"barn_lab": 37.0,
	"heal_lodge": 44.5,
	"outfitter": 40.5,
	"stilt_house": 25.0,
	"fossil_museum": 52.5,
}

## Classic Pokemon Infinite Fusion style flavor text for inspectable books, furniture, lab gear, and props.
const OBJECT_FLAVOR := {
	"if2_bookshelf": [
		"Crammed full of Pokémon books! One title reads: 'Fusions & DNA Splicers: A Field Guide.'",
		"Rows of worn Trainer journals and type-matchup charts. Someone highlighted 'Water beats Fire' twice.",
		"A thick encyclopedia on Primova. A bookmark sticks out of the chapter on Ancient Amber.",
		"Stack of illustrated Pokémon storybooks! There's a doodle of a tiny Cindrako in the margin.",
	],
	"if2_lab_shelf": [
		"Neatly labeled binders of field research: 'Amber Resonance', 'Starter Growth Curves', and 'Fossil Revival'.",
		"Glass jars of polished amber shards and fossil impressions sit beside dog-eared notebooks.",
		"Professor Elmwood's reference shelves. A sticky note reads: 'Remember to feed the lab Pokémon!'",
	],
	"if2_chalkboard": [
		"Chalk diagrams of type matchups and fusion genetics cover the board. 'Press Tab in battle for Manual Mode!'",
		"Notes on the chalkboard: 'Tip — Weakening a wild Pokémon or inflicting Sleep/Paralysis boosts Poké Ball catch rates!'",
		"Equations about Amber Epoch energy waves. Half of it is smudged by a hastily drawn Poké Ball.",
	],
	"if2_lab_servers": [
		"The lab's mainframes hum quietly, blinking with amber and cyan lights. Hundreds of Pokédex entries scroll past.",
		"A research terminal displays real-time weather and Pokémon migration telemetry across Primova.",
	],
	"if2_lab_desk": [
		"Scattered field notes, a magnifying lens, and a lukewarm mug of herbal tea.",
		"Research papers on starter Pokémon bonding. Someone left a spare Poké Ball blueprint under a paperweight.",
	],
	"if2_kitchen_sink": [
		"Spotless dishes and a kettle warming on the counter. Smells faintly of Oran Berry jam!",
		"Freshly washed berry bowls are stacked neatly beside the faucet.",
	],
	"if2_wood_table": [
		"A sturdy handcrafted timber table. A woven runner and a small bowl of Pecha Berries sit in the center.",
		"Scratches on the tabletop tell the story of years of family meals and Pokémon strategy maps.",
	],
	"if2_dresser": [
		"Neatly folded travel clothes and spare Trainer scarves. Everything is packed and ready for an adventure.",
		"A polished wooden dresser with a small keepsake box on top.",
	],
	"if2_painting": [
		"A vibrant landscape painting of Ambercrest's rolling hills and windmills at golden hour.",
		"An oil painting depicting a legendary silhouette soaring over the Amber Peaks.",
	],
	"if2_potted_plant": [
		"A lush, well-watered potted plant. Its leaves perk up slightly as you pass!",
		"Fresh green foliage in a terracotta pot. It makes the room feel cozy and bright.",
	],
	"if2_palm_plant": [
		"A tall tropical palm frond swaying gently in the indoor draft. Smells like sea breeze!",
	],
	"if2_window": [
		"Sunlight streams through the clean glass. You can see the quiet paths of town outside.",
		"A bright window overlooking the neighborhood. Great weather for a Pokémon journey!",
	],
	"lab_terrarium": [
		"A warm glass terrarium lined with mossy stones and miniature ferns—perfect for studying tiny Pokémon habitats.",
	],
	"windmill": [
		"The great timber sails creak rhythmically in the breeze, milling grain for all of Ambercrest City.",
	],
	"market_stall": [
		"Crates of fresh berries, trail rations, and brightly painted Poké Ball cases line the stall.",
	],
	"crate": [
		"Sturdy wooden supply crates stamped with the Primova trading seal.",
	],
	"barrel": [
		"Oak barrels smelling faintly of sweet pressed berries and sea salt.",
	],
	"statue": [
		"An ancient carved Pokémon statue, weathered smooth by generations of Trainers touching it for luck.",
	],
}


func _object_flavor(o: Dictionary) -> String:
	var sp := String(o.get("sprite", ""))
	if not OBJECT_FLAVOR.has(sp):
		return ""
	var pool: Array = OBJECT_FLAVOR[sp]
	if pool.is_empty():
		return ""
	var seed_v := int(o.at[0]) * 31 + int(o.at[1]) * 17 + String(M.get("id", "")).hash()
	return String(pool[posmod(seed_v, pool.size())])


func _draw_obj(o: Dictionary) -> void:
	if o.sprite == "campfire" and Data.world_tex("campfire") == null:
		_draw_campfire(Vector2((float(o.at[0]) + 0.5) * TS, (float(o.at[1]) + 0.75) * TS))
		return
	if o.sprite == "item_ball":
		_draw_item_ball(Vector2((float(o.at[0]) + 0.5) * TS, (float(o.at[1]) + 0.62) * TS), bool(o.get("mimic", false)))
		return
	if o.sprite == "hidden_grotto":
		_draw_hidden_grotto(o)
		return
	if o.sprite == "amber_crystal":
		_draw_amber_crystal(Vector2((float(o.at[0]) + float(o.w) * 0.5) * TS, (float(o.at[1]) + float(o.h)) * TS))
		return
	if String(o.sprite).begins_with("gym_"):
		_draw_gym_prop(o)
		return
	var tex := Data.world_tex(o.sprite)
	var foot_w := float(o.w) * TS
	var bottom := (float(o.at[1]) + float(o.h)) * TS
	var cx := (float(o.at[0]) + float(o.w) / 2.0) * TS
	if tex:
		var sz := tex.get_size()
		if String(o.sprite) == "market_stall" and int(o.get("w", 4)) <= 2:
			sz = Vector2(32.0, 38.0)
		var draw_x := cx - sz.x / 2.0
		if o.has("door") and DOOR_ANCHOR_X.has(String(o.sprite)):
			var door_cx := (float(o.door[0]) + 0.5) * TS
			draw_x = door_cx - float(DOOR_ANCHOR_X[String(o.sprite)])
		# Crisp B2W2 directional drop shadow hugged tightly to the rendered building footprint
		if _has_b2w2_layers and (o.has("door") or int(o.get("w", 1)) >= 3):
			var sh_col := Color(15.0 / 255.0, 20.0 / 255.0, 40.0 / 255.0, 0.24)
			var bx := draw_x + 3.0
			var bw := maxf(8.0, sz.x - 6.0)
			var by := bottom - minf(sz.y * 0.55, float(o.h) * TS)
			var bh := bottom - by
			draw_colored_polygon(PackedVector2Array([
				Vector2(bx + bw, by + 4.0),
				Vector2(bx + bw + 5.0, by + 9.0),
				Vector2(bx + bw + 5.0, bottom + 3.0),
				Vector2(bx + 5.0, bottom + 3.0),
				Vector2(bx + 1.0, bottom),
				Vector2(bx + bw, bottom),
			]), sh_col)
		draw_texture_rect(tex, Rect2(draw_x, bottom - sz.y, sz.x, sz.y), false, tint)
	else:
		draw_rect(Rect2(cx - foot_w / 2.0, bottom - float(o.h) * TS, foot_w, float(o.h) * TS), Color(0.4, 0.3, 0.2) * tint)


## A campfire on a route: stone ring, flickering flame, a warm glow and rising embers (rest here to heal and save).
var camp_pulse := 0.0   # green ring when the team rests (set by adventure.gd)


func _draw_campfire(c: Vector2) -> void:
	var fl := 1.0 + sin(t * 13.0) * 0.06 + cos(t * 21.0) * 0.04
	draw_set_transform(c, 0, Vector2(1.0, 0.6))
	draw_circle(Vector2.ZERO, 26.0 * fl, Color(1.0, 0.54, 0.17, 0.16))
	draw_circle(Vector2.ZERO, 14.0 * fl, Color(1.0, 0.72, 0.25, 0.22))
	draw_set_transform(Vector2.ZERO)
	for i in 7:   # stone ring
		var a := TAU * i / 7.0
		draw_circle(c + Vector2(cos(a) * 6.5, sin(a) * 3.2 + 1.0), 2.2, Color(0.36, 0.33, 0.31) * tint)
	draw_line(c + Vector2(-5, 1), c + Vector2(5, -1), Color(0.35, 0.2, 0.1) * tint, 2.0)   # logs
	draw_line(c + Vector2(-5, -1), c + Vector2(5, 1), Color(0.42, 0.25, 0.12) * tint, 2.0)
	var h := 7.0 * fl
	draw_colored_polygon(PackedVector2Array([c + Vector2(-4, 0), c + Vector2(0, -h - 3), c + Vector2(4, 0)]), Color(1.0, 0.42, 0.08, 0.95))
	draw_colored_polygon(PackedVector2Array([c + Vector2(-2, 0), c + Vector2(0, -h * 0.6 - 1), c + Vector2(2, 0)]), Color(1.0, 0.92, 0.55))
	for i in 5:   # embers drift up and fade
		var ph := fmod(t * 0.7 + i * 0.21, 1.0)
		var ep := c + Vector2(sin(t * 4.5 + i * 1.7) * 3.0 + (i - 2) * 1.5, -4.0 - ph * 22.0)
		draw_circle(ep, 1.1, Color(1.0, 0.75, 0.3, 1.0 - ph))
	if camp_pulse > 0.01:
		draw_arc(c, lerpf(10.0, 44.0, 1.0 - camp_pulse), 0, TAU, 32, Color(0.45, 0.95, 0.68, camp_pulse), 2.0, true)


## Classic Gen 4/5 Pokémon one-way jumpable south ledge (shaded earth cliff + grassy lip + drop shadow).
func _draw_ledge(x: int, y: int) -> void:
	var px := float(x * TS)
	var py := float(y * TS)
	# Drop shadow on the ground beneath the ledge
	draw_rect(Rect2(px, py + 11.0, TS, 5.0), Color(0.05, 0.12, 0.06, 0.34))
	# Dark cliff face
	draw_rect(Rect2(px, py + 5.0, TS, 7.0), Color(0.38, 0.25, 0.14) * tint)
	# Mid earth band + pixel texture ribs
	draw_rect(Rect2(px, py + 5.0, TS, 4.0), Color(0.54, 0.38, 0.22) * tint)
	draw_rect(Rect2(px + 2.0, py + 8.0, 3.0, 2.0), Color(0.30, 0.19, 0.10) * tint)
	draw_rect(Rect2(px + 10.0, py + 7.0, 4.0, 2.0), Color(0.30, 0.19, 0.10) * tint)
	# Crisp dark rim + bright grassy top lip
	draw_rect(Rect2(px, py + 11.0, TS, 1.5), Color(0.20, 0.12, 0.06) * tint)
	draw_rect(Rect2(px, py + 3.0, TS, 2.5), Color(0.36, 0.68, 0.28) * tint)
	draw_rect(Rect2(px, py + 2.0, TS, 1.5), Color(0.56, 0.84, 0.38) * tint)


## Classic Pokémon B2W2 overworld item Poké Ball (crisp pixel-art sprite + soft ground shadow).
## Disguised Mimic balls (B2W2 Foongus/Amoonguss homage) twitch subtly every few seconds if you watch closely!
func _draw_item_ball(c: Vector2, is_mimic := false) -> void:
	draw_set_transform(c + Vector2(0, 4.5), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 5.4, Color(0, 0, 0, 0.34))
	draw_set_transform(Vector2.ZERO)
	var bob := sin(t * 2.6 + c.x * 0.1) * 0.35
	var twitch_x := 0.0
	if is_mimic:
		var cyc := fmod(t + c.x * 0.07, 4.2)
		if cyc < 0.28:
			twitch_x = sin(cyc * 45.0) * 1.1
			bob -= absf(sin(cyc * 22.0)) * 0.9
	var p := c + Vector2(twitch_x, bob)
	var tex := Data.world_tex("item_ball")
	if tex != null:
		var sz := 13.0
		draw_texture_rect(tex, Rect2(p - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), false, tint)
		return
	draw_circle(p, 5.2, Color(0.08, 0.08, 0.10) * tint)
	draw_circle(p, 4.3, Color(0.95, 0.96, 0.98) * tint)
	var top_pts := PackedVector2Array()
	for i in 11:
		var a := PI + PI * float(i) / 10.0
		top_pts.append(p + Vector2(cos(a) * 4.3, sin(a) * 4.3))
	draw_colored_polygon(top_pts, Color(0.88, 0.18, 0.18) * tint)
	draw_line(p + Vector2(-4.4, 0), p + Vector2(4.4, 0), Color(0.10, 0.10, 0.12) * tint, 1.4)
	draw_circle(p, 1.8, Color(0.10, 0.10, 0.12) * tint)
	draw_circle(p, 1.1, Color.WHITE)
	draw_circle(p + Vector2(-1.6, -2.0), 0.9, Color(1, 1, 1, 0.78))


## B2W2-style Hidden Grotto: lush shaded ancient tree hollow between boughs with shimmering forest motes.
func _draw_hidden_grotto(o: Dictionary) -> void:
	var px := float(o.at[0]) * TS
	var py := float(o.at[1]) * TS
	var pw := float(o.get("w", 1)) * TS
	var ph := float(o.get("h", 1)) * TS
	var cx := px + pw * 0.5
	var bot := py + ph
	var cleared := o.has("state_flag") and bool(gs.flags.get(String(o.state_flag), false))
	var pulse := 0.65 + 0.35 * sin(t * 3.4 + px * 0.09)
	var gtex := Data.world_tex("hidden_grotto")
	if gtex != null:
		draw_set_transform(Vector2(cx, bot - 1.5), 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, maxf(pw * 0.75, 16.0), Color(0.05, 0.12, 0.06, 0.38))
		draw_set_transform(Vector2.ZERO)
		var dw := maxf(pw * 1.65, 34.0)
		var dh := dw * (float(gtex.get_height()) / maxf(1.0, float(gtex.get_width())))
		draw_texture_rect(gtex, Rect2(cx - dw * 0.5, bot - dh + 2.0, dw, dh), false, tint)
		if not cleared:
			for i in 3:
				var ph_m := fmod(t * 0.75 + i * 0.33, 1.0)
				var mp := Vector2(cx + sin(t * 2.8 + i * 2.1) * 6.0, bot - 4.0 - ph_m * 14.0)
				var mc := Color(0.48, 1.0, 0.80, sin(ph_m * PI)) if i % 2 == 0 else Color(1.0, 0.90, 0.46, sin(ph_m * PI))
				draw_circle(mp, 1.1, mc)
		return
	# Fallback procedural draw if texture missing
	draw_set_transform(Vector2(cx, bot - 2.0), 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, pw * 0.68, Color(0.06, 0.14, 0.07, 0.42))
	if not cleared:
		draw_circle(Vector2.ZERO, pw * 0.78 * pulse, Color(0.36, 0.96, 0.64, 0.22))
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(px, py - 5.0, 5.0, ph + 4.0), Color(0.34, 0.22, 0.12) * tint)
	draw_rect(Rect2(px + pw - 5.0, py - 5.0, 5.0, ph + 4.0), Color(0.34, 0.22, 0.12) * tint)
	var arch_r := Rect2(px + 4.0, py - 1.0, maxf(8.0, pw - 8.0), ph)
	draw_rect(arch_r, Color(0.06, 0.11, 0.09) * tint)
	draw_circle(Vector2(cx, py - 7.0), 7.0, Color(0.22, 0.56, 0.24) * tint)


## Primal Amber Epoch landmark: crisp B2W2 pixel-art Amber Monolith Shrine with warm golden aura.
func _draw_amber_crystal(base: Vector2) -> void:
	var pulse := 0.85 + sin(t * 2.4 + base.x * 0.05) * 0.15
	draw_set_transform(base + Vector2(0, -1.5), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 13.5 * pulse, Color(1.0, 0.68, 0.16, 0.18))
	draw_circle(Vector2.ZERO, 8.5, Color(0.10, 0.07, 0.03, 0.36))
	draw_set_transform(Vector2.ZERO)
	var atex := Data.world_tex("amber_crystal")
	if atex != null:
		var dw := 20.0
		var dh := dw * (float(atex.get_height()) / maxf(1.0, float(atex.get_width())))
		draw_texture_rect(atex, Rect2(base.x - dw * 0.5, base.y - dh + 1.0, dw, dh), false, tint)
	else:
		draw_colored_polygon(PackedVector2Array([
			base + Vector2(-5.5, -4), base + Vector2(-6.5, -14), base + Vector2(-1.0, -24),
			base + Vector2(4.5, -15), base + Vector2(5.5, -4)
		]), Color(0.92, 0.54, 0.08, 0.94) * tint)
	# Rising golden amber sparkles
	for i in 3:
		var ph := fmod(t * 0.55 + i * 0.33, 1.0)
		var sp := base + Vector2(sin(t * 2.5 + i * 2.1) * 4.5, -8.0 - ph * 16.0)
		draw_circle(sp, 1.0, Color(1.0, 0.92, 0.48, (1.0 - ph) * 0.85))


## Walk sheets: art/world/<sprite>_walk.png, 4 rows (down, left, right, up) x 4 frames, 32x32 each - the classic layout.
## Without one, the single down/up/side pictures are used with a small step bob.
const WALK_ROWS := {"down": 0, "left": 1, "right": 2, "up": 3}


func _draw_char(sprite: String, f: String, feet: Vector2, moving: bool, frame := -1, extra := {}) -> void:
	# Static Overworld Pokémon NPC (B2W2-style rare Shiny / Hidden Ability overworld encounters!)
	if DB.DEFS.has(sprite):
		var is_shiny := bool(extra.get("shiny", false))
		var is_ha := bool(extra.get("rare_ha", false)) and not is_shiny
		var tex_p := Data.sheet(sprite, "idle", "shiny" if is_shiny else "")
		if tex_p != null:
			var cell := float(tex_p.get_height())
			var nf := Data.frames(tex_p)
			var fi := int((t + feet.x * 0.013) * maxf(7.0, Data.anim_fps(sprite, "idle"))) % maxi(1, nf)
			var sz_p := float(DB.DEFS.get(sprite, {}).get("size", 0.9))
			var want := clampf(12.0 + 8.0 * sz_p, 15.0, 26.0)
			var k := want / maxf(1.0, cell)
			var face_x := -1.0 if f == "left" else 1.0
			var bob := -absf(sin(t * 3.8 + feet.x * 0.05)) * 1.15
			draw_set_transform(feet + Vector2(0, -1.0), 0.0, Vector2(1.0, 0.38))
			if is_ha:
				var hpulse := 0.55 + 0.45 * sin(t * 4.4)
				draw_circle(Vector2.ZERO, clampf(want * 0.40, 7.0, 15.0), Color(0.28, 0.92, 0.96, 0.24 * hpulse))
				draw_arc(Vector2.ZERO, clampf(want * 0.40, 7.0, 15.0), 0, TAU, 24, Color(0.42, 0.96, 0.92, 0.78 * hpulse), 1.6)
			draw_circle(Vector2.ZERO, clampf(want * 0.22, 5.0, 12.0), Color(0.0, 0.0, 0.0, 0.34))
			draw_set_transform(feet + Vector2(0, bob), 0.0, Vector2(k * face_x, k))
			draw_texture_rect_region(tex_p, Rect2(-cell / 2.0, -cell, cell, cell), Rect2(fi * cell, 0, cell, cell), tint)
			draw_set_transform(Vector2.ZERO)
			if is_shiny:
				_draw_shiny_fx(feet, want, feet.x * 0.03, float(extra.get("shiny_burst_t", 0.0)))
			elif is_ha:
				for i in 4:
					var ph := fmod(t * 1.15 + i * 0.25, 1.0)
					var sp := feet + Vector2(cos(i * 1.8 + t * 2.3) * 9.5, -3.0 - ph * 17.0)
					var mc := Color(0.45, 0.98, 0.92, sin(ph * PI)) if i % 2 == 0 else Color(0.95, 0.88, 0.48, sin(ph * PI))
					draw_circle(sp, 1.8 * sin(ph * PI) + 0.5, mc)
			return
	# Crisp Gen 4/5 ground shadow under every character
	draw_set_transform(feet + Vector2(0, -1.5), 0.0, Vector2(1.0, 0.48))
	draw_circle(Vector2.ZERO, 5.6, Color(0.0, 0.0, 0.0, 0.28))
	draw_set_transform(Vector2.ZERO)
	var sheet := Data.world_tex("%s_walk" % sprite)
	if sheet:
		var fw := sheet.get_width() / 4.0
		var fh := sheet.get_height() / 4.0
		var col: int = frame if frame >= 0 else ([0, 1, 0, 3][int(t * 7.0 * walk_anim_k) % 4] if moving else 0)
		# Normalize IF2 32x32 / 32x48 chibi walk sheets to exact Gen 4-5 proportion on 16px tiles (~22px tall)
		var sc_c := 19.0 / maxf(16.0, fh)
		var dw := fw * sc_c
		var dh := fh * sc_c
		draw_set_transform(feet + Vector2(0, -1), 0, Vector2(1, 0.35))
		draw_circle(Vector2.ZERO, 5.5, Color(0, 0, 0, 0.32))
		draw_set_transform(Vector2.ZERO)
		draw_texture_rect_region(sheet, Rect2(feet.x - dw / 2.0, feet.y - dh + 2.0, dw, dh), Rect2(col * fw, int(WALK_ROWS.get(f, 0)) * fh, fw, fh), tint)
		return
	var view := "side" if f in ["left", "right"] else f
	var tex := Data.world_tex("%s_%s" % [sprite, view])
	if tex == null:
		tex = Data.world_tex("%s_down" % sprite)
	draw_set_transform(feet + Vector2(0, -1), 0, Vector2(1, 0.35))
	draw_circle(Vector2.ZERO, 6, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
	if tex == null:
		draw_rect(Rect2(feet - Vector2(5, 20), Vector2(10, 20)), Color("#ff66aa"))
		return
	var sz := tex.get_size()
	var sx := -1.0 if f == "left" else 1.0
	var lean := sin(t * 12.0) * 0.6 if moving else 0.0
	var step := -absf(sin(t * 12.0)) * 1.0 if moving else 0.0
	draw_set_transform(feet + Vector2(lean, step), 0, Vector2(sx, 1))
	draw_texture_rect(tex, Rect2(-sz.x / 2.0, -sz.y, sz.x, sz.y), false, tint)
	draw_set_transform(Vector2.ZERO)


func follower_visible() -> bool:
	var base_id := follow_id.get_slice(".", 0) if "." in follow_id else follow_id
	return follow_id != "" and f_out and not battle_mode and DB.DEFS.has(base_id) and Vector2i(f_to.round()) != player


## Tile position the partner is drawn at (it walks in step with the player).
func follower_pos() -> Vector2:
	return f_from.lerp(f_to, clampf(p_t, 0.0, 1.0))


## Mood bubble over the partner (♥ ♪ ✦ ... !) with a little hop.
func follower_emote(sym: String, col: Color) -> void:
	f_emote = {"sym": sym, "col": col, "t": 0.0}


func _draw_follower() -> void:
	var clean_fid := follow_id.get_slice("#", 0)
	var base_id := clean_fid.get_slice(".", 0) if "." in clean_fid else clean_fid
	var body_id := clean_fid.get_slice(".", 1) if "." in clean_fid else clean_fid
	var moving_f := p_t < 1.0
	var st_f := "walk" if moving_f and ("." in clean_fid or ResourceLoader.exists("res://art/critters/%s_walk.png" % base_id)) else "idle"
	var tex := Data.sheet(follow_id, st_f, "shiny" if follow_shiny else "")
	var cell := float(tex.get_height())
	var n := Data.frames(tex)
	var sz := float(DB.DEFS.get(base_id, {}).get("size", 0.8)) * 0.35 + float(DB.DEFS.get(body_id, {}).get("size", 0.8)) * 0.65 if "." in follow_id else float(DB.DEFS.get(base_id, {}).get("size", 0.8))
	# Match classic HGSS/Gen 4-5 overworld follower scale against the 19px player sprite
	var want := clampf(11.0 + 6.5 * sz, 13.0, 22.0)
	var k := want / cell
	var p := follower_pos()
	var feet := (p + Vector2(0.5, 1.0)) * TS
	var hop := -absf(sin(p_t * PI)) * 2.0 if moving_f else 0.0
	if not f_emote.is_empty():
		f_emote.t = float(f_emote.t) + get_process_delta_time()
		hop += -sin(clampf(float(f_emote.t) / 0.23, 0.0, 1.0) * PI) * 8.0
	var fi := int(t * maxf(9.0 if moving_f else 7.0, Data.anim_fps(base_id, st_f))) % maxi(1, n)
	draw_set_transform(feet, 0, Vector2(1, 0.35))
	if follow_shiny:
		var pulse := 0.55 + 0.45 * sin(t * 5.0)
		draw_circle(Vector2.ZERO, clampf(want * 0.36, 5.5, 10.0), Color(1.0, 0.88, 0.32, 0.32 * pulse))
	draw_circle(Vector2.ZERO, clampf(want * 0.22, 4.0, 7.5), Color(0, 0, 0, 0.32))
	draw_set_transform(feet + Vector2(0, hop), 0, Vector2(k * f_face, k))
	draw_texture_rect_region(tex, Rect2(-cell / 2, -cell, cell, cell), Rect2(fi * cell, 0, cell, cell), tint)
	draw_set_transform(Vector2.ZERO)
	_grass_over(Vector2i(p.round()))
	if follow_shiny:
		_draw_shiny_fx(feet, want, 1.7, 0.0)
	if not f_emote.is_empty():
		var et: float = f_emote.t
		var a := clampf(1.0 - (et - 0.9) / 0.35, 0.0, 1.0)
		var bp := feet + Vector2(6, -want * 0.8 - 4.0 - minf(et, 0.65) / 0.65 * 5.0)
		draw_circle(bp, 6.5, Color(1, 1, 1, 0.92 * a))
		var fs := 10
		var sw := ThemeDB.fallback_font.get_string_size(String(f_emote.sym), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(ThemeDB.fallback_font, bp + Vector2(-sw / 2.0, 3.5), String(f_emote.sym), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(f_emote.col, a))
		if et > 1.3:
			f_emote = {}


func _draw_wild(w: Dictionary, p: Vector2) -> void:
	var moving_w := float(w.t) < 0.99
	var sleeping := float(w.get("sleep_t", 0.0)) > 0.0
	var anim_st := "walk" if moving_w and ResourceLoader.exists("res://art/critters/%s_walk.png" % w.id) else "idle"
	var tex := Data.sheet(w.id, anim_st, "shiny" if w.critter.shiny else "")
	var cell := float(tex.get_height())
	var nf := Data.frames(tex)
	var fi := 0 if sleeping else (int((t + float(w.wt)) * maxf(9.5 if moving_w else 6.5, Data.anim_fps(w.id, anim_st))) % maxi(1, nf))
	# Classic HGSS / B2W2 / Essentials overworld proportion matching the 19px trainer & 13-22px follower
	var want := clampf(11.5 + 7.0 * float(DB.DEFS.get(w.id, {}).get("size", 0.8)), 13.5, 23.0)
	var pop_v := clampf(float(w.get("pop", 1.0)), 0.0, 1.0)
	var k := (want / maxf(1.0, cell)) * (0.45 + 0.55 * pop_v)
	var gp := Vector2i(round(p.x), round(p.y))
	var in_grass: bool = _in(gp) and String(terrain[gp.y][gp.x]) == "grass"
	# Tuck Pokémon naturally into tall grass blades (and sink down gently as they emerge/burrow)
	var sink_y := (1.0 - pop_v) * 4.5 + (1.5 if in_grass else 0.0)
	var feet := (p + Vector2(0.5, 1.0)) * TS + Vector2(0.0, sink_y)
	var hop := -absf(sin(float(w.t) * PI)) * 2.8 if moving_w else (0.0 if sleeping else -absf(sin(t * 3.6 + float(w.wt))) * 0.65)
	if float(w.get("hop_t", 0.0)) > 0.0:
		hop -= sin(clampf(float(w["hop_t"]) / 0.30, 0.0, 1.0) * PI) * 5.2
	var sleep_squish := 0.92 + 0.05 * sin(t * 2.4 + float(w.wt)) if sleeping else 1.0
	var col_mod := Color(tint.r, tint.g, tint.b, tint.a * clampf(pop_v * 1.35, 0.0, 1.0))
	draw_set_transform(feet - Vector2(0.0, 1.0), 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, clampf(want * 0.24, 4.2, 8.0), Color(0, 0, 0, 0.30 * pop_v))
	draw_set_transform(feet + Vector2(0.0, hop), 0.0, Vector2(k * float(w.face), k * sleep_squish))
	draw_texture_rect_region(tex, Rect2(-cell / 2.0, -cell, cell, cell), Rect2(fi * cell, 0, cell, cell), col_mod)
	draw_set_transform(Vector2.ZERO)
	# Foreground tall-grass overlap tucked across the lower body so Pokémon truly sit INSIDE the grass
	if in_grass:
		var sway_x := sin(t * 14.0 + float(gp.x)) * 0.9 if (moving_w or float(w.get("hop_t", 0.0)) > 0.0 or pop_v < 0.98) else 0.0
		_grass_over(gp, sway_x, 0.56)
	if not w.get("emote", {}).is_empty():
		var ech := String(w.emote.ch)
		var et := float(w.emote.t)
		var float_y := -sin(clampf(et, 0.0, 0.7) * 2.2) * 2.5 if ech == "zZ" else -minf(0.25, maxf(0.0, 0.75 - et)) * 10.0
		var ep := feet + Vector2(0.0, -want - 7.5 + float_y)
		_draw_emote_bubble(ep, ech, clampf(et / 0.18, 0.0, 1.0))
	if w.critter.shiny:   # Let's Go Pikachu/Eevee style overworld Shiny sparkle, orbiting stars & shine bursts!
		_draw_shiny_fx(feet, want, float(w.wt), float(w.get("shiny_burst_t", 0.0)))


## Let's Go Pikachu/Eevee style overworld Shiny sound cue:
## Full-volume crystal chime + burst on first spotting, plus gentle periodic twinkle chimes while in view!
func _tick_shiny_cue(ent: Dictionary, pos: Vector2i, delta: float) -> void:
	if float(ent.get("shiny_burst_t", 0.0)) > 0.0:
		ent["shiny_burst_t"] = maxf(0.0, float(ent["shiny_burst_t"]) - delta)
	if locked or battle_mode:
		return
	var dist: float = Vector2(pos).distance_to(Vector2(player))
	if dist <= 11.5:
		if not bool(ent.get("shiny_heard", false)):
			ent["shiny_heard"] = true
			ent["shiny_burst_t"] = 0.90
			ent["shiny_ping_t"] = 4.6
			Sfx.play("shiny_sparkle", 2.0, 0.0)
			shiny_seen.emit(ent)
		elif dist <= 9.5:
			var pt := float(ent.get("shiny_ping_t", 4.6)) - delta
			if pt <= 0.0:
				ent["shiny_ping_t"] = 4.6
				ent["shiny_burst_t"] = 0.85
				Sfx.play("shiny_sparkle", -5.5, 0.02)
			else:
				ent["shiny_ping_t"] = pt
	elif dist > 18.0:
		ent["shiny_heard"] = false


## Crisp 4-point pixel-art diamond sparkle star (golden ray tips + radiant white core).
func _draw_four_star(c: Vector2, r: float, col: Color, core_a := 1.0) -> void:
	if r <= 0.35 or col.a <= 0.02:
		return
	var w_in := r * 0.28
	var pts := PackedVector2Array([
		c + Vector2(0.0, -r), c + Vector2(w_in, -w_in),
		c + Vector2(r, 0.0), c + Vector2(w_in, w_in),
		c + Vector2(0.0, r), c + Vector2(-w_in, w_in),
		c + Vector2(-r, 0.0), c + Vector2(-w_in, -w_in),
	])
	draw_colored_polygon(pts, col)
	var cr := r * 0.52
	var cw := cr * 0.32
	var core_pts := PackedVector2Array([
		c + Vector2(0.0, -cr), c + Vector2(cw, -cw),
		c + Vector2(cr, 0.0), c + Vector2(cw, cw),
		c + Vector2(0.0, cr), c + Vector2(-cw, cw),
		c + Vector2(-cr, 0.0), c + Vector2(-cw, -cw),
	])
	draw_colored_polygon(core_pts, Color(1.0, 1.0, 1.0, clampf(col.a * core_a, 0.0, 1.0)))


## Pokémon Let's Go Pikachu/Eevee overworld Shiny sparkle & shine effect:
## glowing golden aura + 6 orbiting 4-point diamond stars + periodic radiant starburst shine wave!
func _draw_shiny_fx(feet: Vector2, want: float, seed_v: float, burst_t: float) -> void:
	var pulse := 0.58 + 0.42 * sin(t * 5.2 + seed_v)
	var center := feet + Vector2(0.0, -want * 0.48)
	# 1. Warm pulsing golden ground aura (visible even through tall grass!)
	draw_set_transform(feet + Vector2(0.0, -1.0), 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, clampf(want * 0.46, 7.5, 14.5), Color(1.0, 0.90, 0.36, 0.22 * pulse))
	draw_arc(Vector2.ZERO, clampf(want * 0.46, 7.5, 14.5), 0, TAU, 24, Color(1.0, 0.94, 0.46, 0.78 * pulse), 1.5)
	draw_set_transform(Vector2.ZERO)
	# 2. Continuous orbiting Let's Go 4-point diamond stars circling the Pokémon's body
	var rx := clampf(want * 0.56, 8.5, 14.5)
	var ry := clampf(want * 0.44, 6.5, 12.0)
	for i in 6:
		var ang := t * 2.1 + seed_v + float(i) * (TAU / 6.0)
		var ph := fmod(t * 1.15 + float(i) * 0.17 + seed_v, 1.0)
		var sx := cos(ang) * rx
		var sy := sin(ang) * (ry * 0.45) - (ph - 0.5) * ry * 1.15
		var twinkle := sin(ph * PI)
		var sz_s := (2.4 + 2.6 * twinkle) * (0.78 + 0.22 * sin(ang))
		var col := Color(1.0, 0.94, 0.42, twinkle * 0.96) if i % 2 == 0 else Color(1.0, 0.98, 0.74, twinkle * 0.92)
		_draw_four_star(center + Vector2(sx, sy), sz_s, col, 1.0)
	# 3. Periodic Let's Go radiant shine burst (every 2.4s OR full-power burst on sound cue!)
	var auto_cyc := fmod(t + seed_v * 0.7, 2.4)
	var bk := -1.0
	var strong := false
	if burst_t > 0.0:
		bk = clampf(1.0 - burst_t / 0.90, 0.0, 1.0)
		strong = true
	elif auto_cyc < 0.72:
		bk = auto_cyc / 0.72
	if bk >= 0.0:
		var env := sin(bk * PI)
		var rad := lerpf(3.0, clampf(want * (1.05 if strong else 0.78), 13.0, 24.0), bk)
		draw_arc(center, rad, 0, TAU, 24, Color(1.0, 0.96, 0.62, env * (0.85 if strong else 0.52)), 2.0 if strong else 1.4)
		# Specular golden-white shine cross gleaming right over the Pokémon!
		if bk < 0.55:
			var gleam_a := sin((bk / 0.55) * PI) * (0.95 if strong else 0.65)
			_draw_four_star(center + Vector2(-want * 0.16, -want * 0.18), (6.5 if strong else 4.8) * gleam_a, Color(1.0, 0.98, 0.76, gleam_a), 1.0)
		# 6 radial starburst diamond stars popping outward like Let's Go!
		for j in 6:
			var a2 := float(j) * (TAU / 6.0) + (0.35 if strong else 0.0) + bk * 0.45
			var dist_s := lerpf(3.0, rad * 1.12, bk)
			var bp := center + Vector2(cos(a2) * dist_s, sin(a2) * dist_s * 0.82)
			var sr := (5.2 if strong else 3.6) * env
			_draw_four_star(bp, sr, Color(1.0, 0.92, 0.36, env * 0.98), 1.0)


## Classic Gen 4/5 / Essentials white pixel-art speech-bubble emote (!, ?, ♪, zZ, ~).
func _draw_emote_bubble(c: Vector2, ch: String, alpha := 1.0) -> void:
	if alpha <= 0.02:
		return
	var a := clampf(alpha, 0.0, 1.0)
	var bw := 15.0 if ch == "zZ" else 12.0
	var bh := 11.0
	var r := Rect2(c.x - bw * 0.5, c.y - bh * 0.5, bw, bh)
	# Crisp dark ink outline + white fill + speech tail
	draw_rect(r.grow(1.0), Color(0.08, 0.10, 0.14, 0.95 * a))
	draw_rect(r, Color(0.99, 0.99, 0.98, 0.96 * a))
	draw_colored_polygon(PackedVector2Array([
		Vector2(c.x - 2.2, r.end.y),
		Vector2(c.x + 2.2, r.end.y),
		Vector2(c.x, r.end.y + 3.2)
	]), Color(0.99, 0.99, 0.98, 0.96 * a))
	draw_line(Vector2(c.x - 2.2, r.end.y + 0.5), Vector2(c.x, r.end.y + 3.6), Color(0.08, 0.10, 0.14, 0.95 * a), 1.0)
	draw_line(Vector2(c.x + 2.2, r.end.y + 0.5), Vector2(c.x, r.end.y + 3.6), Color(0.08, 0.10, 0.14, 0.95 * a), 1.0)
	match ch:
		"!":
			draw_rect(Rect2(c.x - 1.1, c.y - 4.0, 2.2, 5.2), Color(0.86, 0.14, 0.16, a))
			draw_rect(Rect2(c.x - 1.1, c.y + 2.0, 2.2, 2.0), Color(0.86, 0.14, 0.16, a))
		"?":
			var qc := Color(0.90, 0.56, 0.08, a)
			draw_string(ThemeDB.fallback_font, c + Vector2(-2.8, 3.6), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, qc)
		"♪":
			draw_string(ThemeDB.fallback_font, c + Vector2(-3.2, 3.6), "♪", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.90, 0.28, 0.62, a))
		"zZ":
			draw_string(ThemeDB.fallback_font, c + Vector2(-5.4, 3.4), "zZ", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.24, 0.56, 0.92, a))
		"~":
			# Startled blue sweat-drop
			draw_circle(c + Vector2(0.0, 1.2), 2.3, Color(0.24, 0.68, 0.98, a))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-2.0, 0.8), c + Vector2(0.0, -3.5), c + Vector2(2.0, 0.8)]), Color(0.24, 0.68, 0.98, a))
		_:
			draw_string(ThemeDB.fallback_font, c + Vector2(-3.0, 3.6), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.14, 0.18, 0.24, a))


## Leaf bursts when wild Pokémon emerge from tall grass, hop playfully, or burrow back in.
func _draw_wild_rustles() -> void:
	for wr in _wild_rustles:
		var dur := maxf(0.1, float(wr.get("dur", 0.42)))
		var k := clampf(1.0 - float(wr.t) / dur, 0.0, 1.0)
		var base := (Vector2(wr.pos) + Vector2(0.5, 0.78)) * TS
		var is_gold := bool(wr.get("gold", false))
		for raw_sx in [-1.2, -0.5, 0.5, 1.2]:
			var sx: float = float(raw_sx)
			var lp := base + Vector2(sx * (2.5 + k * 6.5), -sin(k * PI) * 8.0 + k * 2.5)
			var lc := Color(0.96, 0.88, 0.36, (1.0 - k) * 0.95) if (is_gold and absf(sx) > 0.8) else (Color(0.54, 0.92, 0.40, 1.0 - k) if absf(sx) > 0.8 else Color(0.24, 0.64, 0.24, 1.0 - k))
			draw_rect(Rect2(lp, Vector2(2.6, 2.0)), lc)


## B2W2 Shaking Tall Grass phenomenon: rustling blades + flying leaves + subtle emerald-gold glints!
func _draw_shaking_grass() -> void:
	if shaking_grass.is_empty():
		return
	var gp: Vector2i = shaking_grass.pos
	if not _in(gp) or terrain[gp.y][gp.x] != "grass":
		return
	var shake_x := sin(t * 24.0) * 1.55
	var r_g := _tile(String(legend.get(M.tiles[gp.y][gp.x], ["tallgrass0"])[0]))
	draw_texture_rect_region(tiles_tex, Rect2(gp.x * TS + shake_x, gp.y * TS, TS, TS), r_g, tint)
	var base := (Vector2(gp) + Vector2(0.5, 0.65)) * TS
	for i in 3:
		var ph := fmod(t * 1.8 + i * 0.33, 1.0)
		var sp := base + Vector2(sin(t * 7.0 + i * 2.1) * 5.5, -2.0 - ph * 10.0)
		var col := Color(0.56, 0.98, 0.48, sin(ph * PI)) if i % 2 == 0 else Color(1.0, 0.92, 0.44, sin(ph * PI))
		draw_rect(Rect2(sp, Vector2(2.2, 2.2)), col)


## Tall grass shaking where the player stepped (IF2-style sunlit leaf burst).
func _draw_rustle() -> void:
	if rustle.is_empty():
		return
	var k: float = 1.0 - float(rustle.t) / 0.35
	var base := (Vector2(rustle.pos) + Vector2(0.5, 0.82)) * TS
	for sx in [-1.2, -0.5, 0.5, 1.2]:
		var p := base + Vector2(sx * (3.0 + k * 6.5), -k * 8.5 + k * k * 7.0)
		var lc := Color(0.54, 0.90, 0.40, 1.0 - k) if absf(sx) > 0.8 else Color(0.26, 0.66, 0.24, 1.0 - k)
		draw_rect(Rect2(p, Vector2(2.5, 2.0)), lc)


# ================================================================== B2W2 GYM MECHANISM RENDERERS

func _draw_push_tile(x: int, y: int, dir: String) -> void:
	var r := Rect2(x * TS, y * TS, TS, TS)
	draw_rect(r.grow(-1.0), Color(0.62, 0.44, 0.18, 0.55))
	draw_rect(r.grow(-1.0), Color(0.32, 0.20, 0.08, 0.7), false, 1.0)
	var shift := fmod(t * 14.0, 6.0) - 3.0
	var c := r.get_center()
	var d := Vector2(_dir_vec(dir))
	var perp := Vector2(-d.y, d.x)
	for i_raw in [-3.5, 2.5]:
		var i_v: float = float(i_raw)
		var tip: Vector2 = c + d * (i_v + shift * 0.55)
		var p1: Vector2 = tip - d * 3.0 + perp * 3.5
		var p2: Vector2 = tip - d * 3.0 - perp * 3.5
		draw_polyline(PackedVector2Array([p1, tip, p2]), Color(1.0, 0.90, 0.52, 0.9), 1.6)


func _draw_gym_warp(x: int, y: int, col: Color, lbl: String) -> void:
	var c := Vector2(x * TS + TS * 0.5, y * TS + TS * 0.5)
	var pulse := 0.55 + 0.45 * sin(t * 6.0 + float(x + y))
	draw_rect(Rect2(x * TS + 1, y * TS + 1, TS - 2, TS - 2), Color(0.08, 0.10, 0.22, 0.92))
	draw_rect(Rect2(x * TS + 1, y * TS + 1, TS - 2, TS - 2), col, false, 1.4)
	draw_circle(c, 5.2, Color(col.r, col.g, col.b, 0.28 + 0.35 * pulse))
	draw_arc(c, 4.5 * (0.7 + 0.3 * pulse), 0, TAU, 14, Color(1, 1, 1, 0.85), 1.2)
	if lbl != "":
		draw_string(ThemeDB.fallback_font, c + Vector2(-2.5, 3.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)


func _draw_gym_darkness(x0: int, y0: int, x1: int, y1: int) -> void:
	var lit_count := 0
	for lf in M.get("light_flags", []):
		if bool(gs.flags.get(String(lf), false)):
			lit_count += 1
	var total_l: int = maxi(1, M.get("light_flags", []).size())
	if lit_count >= total_l:
		return   # All True Spirit Braziers lit: the entire Amberwisp Hall shines warmly!
	var p_rad := 3.4 + float(lit_count) * 1.45
	var lights: Array = [[_player_px() / TS, p_rad]]
	for o in M.objects:
		if String(o.get("sprite", "")) == "gym_brazier" and bool(gs.flags.get(String(o.get("state_flag", "-")), false)):
			lights.append([Vector2(float(o.at[0]) + 0.5, float(o.at[1]) + 0.5), 3.6])
	for y in range(y0, y1):
		for x in range(x0, x1):
			var tc := Vector2(float(x) + 0.5, float(y) + 0.5)
			var dark := 0.86
			for lt in lights:
				var d: float = tc.distance_to(lt[0] as Vector2)
				var r: float = float(lt[1])
				if d < r:
					var k := clampf((d - r * 0.42) / (r * 0.58), 0.0, 1.0)
					dark = minf(dark, k * 0.86)
			if dark > 0.03:
				draw_rect(Rect2(x * TS, y * TS, TS, TS), Color(0.03, 0.02, 0.09, dark))


func _draw_gym_prop(o: Dictionary) -> void:
	var sp := String(o.sprite)
	var on := bool(gs.flags.get(String(o.get("state_flag", "-")), false))
	var px := float(o.at[0]) * TS
	var py := float(o.at[1]) * TS
	var pw := float(o.get("w", 1)) * TS
	var ph := float(o.get("h", 1)) * TS
	var c := Vector2(px + pw * 0.5, py + ph * 0.5)
	var pulse := 0.55 + 0.45 * sin(t * 5.5 + px * 0.1)
	match sp:
		"gym_chime":
			draw_rect(Rect2(px + 2, py + 11, 12, 4), Color("#3b2818"))
			draw_rect(Rect2(px + 6, py + 2, 4, 10), Color("#6e4c2a"))
			var ch_col := Color("#5ef08e") if on else Color("#ffd44a")
			draw_circle(Vector2(c.x, py + 5), 5.0 if on else 4.2, Color(ch_col, 0.25 + 0.35 * pulse))
			draw_rect(Rect2(px + 4, py + 2, 8, 6), ch_col)
			draw_rect(Rect2(px + 4, py + 2, 8, 6), Color("#261a0e"), false, 1.0)
			if on:
				draw_arc(Vector2(c.x, py + 5), 6.0 + 2.0 * pulse, 0, TAU, 12, Color(1, 1, 0.8, 0.8), 1.0)
		"gym_valve":
			draw_rect(Rect2(px + 2, py + 9, 12, 6), Color("#42363a"))
			draw_rect(Rect2(px + 2, py + 9, 12, 6), Color("#181216"), false, 1.0)
			var vc := Color("#4ce8ff") if on else Color("#ff5a36")
			draw_circle(Vector2(c.x, py + 7), 5.2, Color("#1a1012"))
			draw_arc(Vector2(c.x, py + 7), 4.6, 0, TAU, 12, vc, 2.0)
			draw_line(Vector2(c.x - 4, py + 7), Vector2(c.x + 4, py + 7), vc, 1.4)
			draw_line(Vector2(c.x, py + 3), Vector2(c.x, py + 11), vc, 1.4)
			draw_circle(Vector2(c.x, py + 7), 1.8, Color.WHITE if on else Color("#ffe066"))
		"gym_brazier":
			draw_rect(Rect2(px + 3, py + 8, 10, 7), Color("#342848"))
			draw_rect(Rect2(px + 2, py + 6, 12, 3), Color("#584672"))
			draw_rect(Rect2(px + 3, py + 8, 10, 7), Color("#140e20"), false, 1.0)
			if on:
				draw_circle(Vector2(c.x, py + 4), 7.5 + 1.5 * pulse, Color(1.0, 0.72, 0.25, 0.34))
				draw_colored_polygon(PackedVector2Array([Vector2(c.x, py - 2 - pulse * 2.0), Vector2(c.x + 4, py + 6), Vector2(c.x - 4, py + 6)]), Color("#ffae32"))
				draw_colored_polygon(PackedVector2Array([Vector2(c.x, py + 1), Vector2(c.x + 2, py + 6), Vector2(c.x - 2, py + 6)]), Color("#fff8c8"))
			else:
				draw_circle(Vector2(c.x, py + 5), 2.8, Color("#564878"))
		"gym_breaker":
			draw_rect(Rect2(px + 2, py + 2, 12, 13), Color("#1e2842"))
			draw_rect(Rect2(px + 2, py + 2, 12, 13), Color("#0b1020"), false, 1.2)
			var bc := Color("#38e8ff") if on else Color("#ffae28")
			draw_rect(Rect2(px + 4, py + 4, 8, 4), bc)
			draw_rect(Rect2(px + 6, py + (9 if on else 5), 4, 4), Color.WHITE)
			draw_circle(c, 6.5, Color(bc, 0.22 * pulse))
		"gym_tablet":
			draw_rect(Rect2(px + 2, py + 1, 12, 14), Color("#c29b62"))
			draw_rect(Rect2(px + 3, py + 2, 10, 12), Color("#8c6838"))
			draw_rect(Rect2(px + 2, py + 1, 12, 14), Color("#3a2410"), false, 1.2)
			var rc := Color("#5ef08e") if on else Color("#ffe066")
			for ry in [4, 7, 10]:
				draw_line(Vector2(px + 5, py + ry), Vector2(px + 11, py + ry), rc, 1.4)
		"gym_dragon_pedestal":
			draw_rect(Rect2(px + 2, py + 7, 12, 8), Color("#584c68"))
			draw_rect(Rect2(px + 2, py + 7, 12, 8), Color("#1e1828"), false, 1.2)
			var dc := Color("#ffaa22") if on else Color("#c8c2d8")
			draw_colored_polygon(PackedVector2Array([Vector2(c.x - 5, py + 7), Vector2(c.x, py + 1), Vector2(c.x + 5, py + 7)]), dc)
			if on:
				draw_circle(Vector2(c.x, py + 3), 7.0 * pulse, Color(1.0, 0.78, 0.2, 0.42))
				draw_circle(Vector2(c.x, py + 4), 2.5, Color("#fff8d0"))
		"gym_tidelock":
			draw_rect(Rect2(px + 3, py + 8, 10, 7), Color("#265278"))
			var tc := Color("#9cf0ff") if on else Color("#3682e0")
			draw_colored_polygon(PackedVector2Array([Vector2(c.x, py + 1), Vector2(c.x + 5, py + 7), Vector2(c.x, py + 12), Vector2(c.x - 5, py + 7)]), tc)
			draw_polyline(PackedVector2Array([Vector2(c.x, py + 1), Vector2(c.x + 5, py + 7), Vector2(c.x, py + 12), Vector2(c.x - 5, py + 7), Vector2(c.x, py + 1)]), Color("#0e2442"), 1.0)
			if on:
				draw_circle(Vector2(c.x, py + 6), 3.0, Color.WHITE)
		"gym_seal":
			draw_rect(Rect2(px + 1, py + 1, 14, 14), Color("#2e3446"))
			draw_rect(Rect2(px + 1, py + 1, 14, 14), Color("#101420"), false, 1.2)
			var sc := Color("#ff5e48") if on else Color("#7886a4")
			draw_arc(c, 5.0, 0, TAU, 12, sc, 1.8)
			if on:
				draw_circle(c, 3.2, Color("#ffe066"))
				draw_circle(c, 7.0, Color(1.0, 0.45, 0.25, 0.28 * pulse))
		"gym_barrier_laser":
			var lc := Color(String(o.get("color", "#38e8ff")))
			draw_rect(Rect2(px, py + 3, pw, 10), Color(lc.r, lc.g, lc.b, 0.28 + 0.22 * pulse))
			draw_line(Vector2(px, c.y - 2), Vector2(px + pw, c.y - 2), lc, 2.2)
			draw_line(Vector2(px, c.y + 2), Vector2(px + pw, c.y + 2), Color.WHITE, 1.4)
		"gym_barrier_spirit":
			draw_rect(Rect2(px, py + 2, pw, 12), Color(0.45, 0.20, 0.85, 0.45 + 0.2 * pulse))
			for xi in int(o.get("w", 1)):
				var wx := px + xi * TS + 8.0
				draw_circle(Vector2(wx, c.y + sin(t * 5.0 + xi) * 2.0), 4.0, Color("#b880ff"))
				draw_circle(Vector2(wx, c.y + sin(t * 5.0 + xi) * 2.0), 2.0, Color("#e8fff8"))
		"gym_barrier_gate":
			draw_rect(Rect2(px, py + 1, pw, 14), Color("#3c3e4c"))
			draw_rect(Rect2(px, py + 1, pw, 14), Color("#141620"), false, 1.4)
			for gx in range(int(px) + 3, int(px + pw), 5):
				draw_line(Vector2(gx, py + 2), Vector2(gx, py + 14), Color("#9098b4"), 1.6)
			draw_circle(c, 3.2, Color("#ff5a3c"))
		"gym_barrier_hedge":
			draw_rect(Rect2(px, py + 1, pw, 14), Color("#266428"))
			draw_rect(Rect2(px + 1, py + 2, pw - 2, 10), Color("#46a240"))
			draw_rect(Rect2(px, py + 1, pw, 14), Color("#123014"), false, 1.2)
			draw_circle(c, 2.6, Color("#ffe066"))
