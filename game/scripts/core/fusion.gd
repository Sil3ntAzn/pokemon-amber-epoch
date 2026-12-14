class_name Fusion
extends RefCounted
## Pokemon Infinite Fusion rules (Head + Body). Pure logic: no nodes, no textures.
## Head dominates HP & Special/Energy (2/3 Head, 1/3 Body) and contributes Type 1.
## Body dominates Attack & Physical/Speed (2/3 Body, 1/3 Head) and contributes Type 2 (fallback Type 1).
## Fusions can choose between Head's ability or Body's ability, inherit both learnsets,
## be swapped with a DNA Reverser, and be unfused cleanly back into both parents.

static var CFG: Dictionary = {}


static func ensure() -> void:
	DB.ensure()
	Rpg.ensure()
	if CFG.is_empty():
		CFG = DB._read("res://data/fusion.json")


static func can_fuse(head: Critter, body: Critter) -> Dictionary:
	ensure()
	if head == null or body == null:
		return {"ok": false, "reason": "Pick two creatures to fuse."}
	if head == body or (head.uid != 0 and head.uid == body.uid):
		return {"ok": false, "reason": "A creature cannot fuse with itself."}
	if not CFG.get("allow_double_fusion", false):
		if head.is_fused() or body.is_fused():
			return {"ok": false, "reason": "Unfuse existing fusions before splicing again."}
	if not DB.DEFS.has(head.id) or not DB.DEFS.has(body.id):
		return {"ok": false, "reason": "Unknown species."}
	return {"ok": true, "reason": ""}


const CUSTOM_FUSION_NAMES := {
	"solaryx|rayquaza": "Solarquaza",
	"rayquaza|solaryx": "Rayquaryx",
}


## Syllable-aware portmanteau name (e.g., Tyrantrum + Cindrako -> Tyrantlet).
static func fuse_name(head_name: String, body_name: String) -> String:
	var h := head_name.strip_edges()
	var b := body_name.strip_edges()
	if h == "" or b == "":
		return h + b
	var custom_key := "%s|%s" % [h.to_lower(), b.to_lower()]
	if CUSTOM_FUSION_NAMES.has(custom_key):
		return String(CUSTOM_FUSION_NAMES[custom_key])
	if h.to_lower() == b.to_lower():
		return h + "²"
	var hcut := _prefix_cut(h)
	var bcut := _suffix_cut(b)
	var pre := h.substr(0, hcut)
	var suf := b.substr(bcut).to_lower()
	# Avoid awkward double letters at the seam
	if pre.length() > 0 and suf.length() > 0 and pre.right(1).to_lower() == suf.left(1):
		suf = suf.substr(1)
	var out := pre + suf
	if out.length() < 3:
		out = h.left(maxi(2, h.length() / 2)) + b.right(maxi(2, b.length() / 2)).to_lower()
	return out.substr(0, 1).to_upper() + out.substr(1)


static func _is_vowel(ch: String) -> bool:
	return ch.to_lower() in ["a", "e", "i", "o", "u", "y"]


static func _prefix_cut(s: String) -> int:
	var n := s.length()
	if n <= 3:
		return n
	var mid := int(floor(n * 0.5))
	for off in [0, -1, 1, -2, 2]:
		var idx := clampi(mid + off, 2, n - 1)
		if _is_vowel(s[idx - 1]) and not _is_vowel(s[idx]):
			return idx + 1 if idx + 1 < n and not _is_vowel(s[idx + 1]) else idx
	return clampi(mid, 2, n - 1)


static func _suffix_cut(s: String) -> int:
	var n := s.length()
	if n <= 3:
		return 0
	var mid := int(ceil(n * 0.5))
	for off in [0, 1, -1, 2, -2]:
		var idx := clampi(mid + off, 1, n - 2)
		if not _is_vowel(s[idx]) and _is_vowel(s[idx + 1]):
			return idx
	return clampi(mid, 1, n - 2)


## Infinite Fusion typing: Head's Type 1 + Body's Type 2 (fallback Type 1).
## Normal/Flying species contribute Flying so fusions aren't clogged with Normal.
static func fuse_types(head_id: String, body_id: String) -> Array:
	ensure()
	var ht: Array = DB.types_of(head_id).duplicate()
	var bt: Array = DB.types_of(body_id).duplicate()
	if CFG.get("normal_flying_override", true):
		if ht.size() == 2 and ht[0] == "Normal" and ht[1] == "Flying":
			ht = ["Flying"]
		if bt.size() == 2 and bt[0] == "Normal" and bt[1] == "Flying":
			bt = ["Flying"]
	var t1: String = String(ht[0]) if ht.size() > 0 else "Normal"
	var t2 := ""
	if bt.size() >= 2:
		t2 = String(bt[1])
		if t2 == t1:
			t2 = String(bt[0])
	elif bt.size() == 1:
		t2 = String(bt[0])
	if t2 == "" or t2 == t1:
		return [t1]
	return [t1, t2]


## Weighted base stats before level scaling.
static func fuse_base_stats(head_id: String, body_id: String) -> Dictionary:
	ensure()
	var hd: Dictionary = DB.DEFS[head_id]
	var bd: Dictionary = DB.DEFS[body_id]
	var h_hp_w: float = float(CFG.get("head_hp_weight", 2.0 / 3.0))
	var b_hp_w: float = float(CFG.get("body_hp_weight", 1.0 / 3.0))
	var h_atk_w: float = float(CFG.get("head_atk_weight", 1.0 / 3.0))
	var b_atk_w: float = float(CFG.get("body_atk_weight", 2.0 / 3.0))
	var base_hp: float = float(hd.hp) * h_hp_w + float(bd.hp) * b_hp_w
	var base_atk: float = float(hd.atk) * h_atk_w + float(bd.atk) * b_atk_w
	var tier := maxi(int(hd.get("tier", 1)), int(bd.get("tier", 1)))
	var size := clampf(float(hd.get("size", 1.0)) * 0.35 + float(bd.get("size", 1.0)) * 0.65, 0.55, 1.55)
	return {"atk": base_atk, "hp": base_hp, "tier": tier, "size": size}


## Infinite Fusion 2 exact 6-stat formula:
## HP / SpA / SpD = floor((2*Head + Body)/3); Atk / Def / Spe = floor((Head + 2*Body)/3).
static func fuse_base_stats6(head_id: String, body_id: String) -> Dictionary:
	ensure()
	var hbs: Dictionary = DB.DEFS.get(head_id, {}).get("base_stats", {})
	var bbs: Dictionary = DB.DEFS.get(body_id, {}).get("base_stats", {})
	var f_head := func(k: String) -> int:
		return int(floor((2.0 * float(hbs.get(k, 70)) + float(bbs.get(k, 70))) / 3.0))
	var f_body := func(k: String) -> int:
		return int(floor((float(hbs.get(k, 70)) + 2.0 * float(bbs.get(k, 70))) / 3.0))
	return {
		"hp": f_head.call("hp"),
		"atk": f_body.call("atk"),
		"def": f_body.call("def"),
		"spa": f_head.call("spa"),
		"spd": f_head.call("spd"),
		"spe": f_body.call("spe"),
	}


## Level-scaled 6-stat block for a fused pair using IF2's exact 2/3 + 1/3 weighting.
static func stats6(head_id: String, body_id: String, level: int) -> Dictionary:
	ensure()
	var bs := fuse_base_stats6(head_id, body_id)
	var lv: Dictionary = Rpg.PROG.leveling
	var L := float(maxi(1, level))
	var iv := float(lv.iv)
	var hp_v := maxi(10, int((floorf((2.0 * float(bs.hp) + iv) * L / 100.0) + L + 10.0) * float(lv.hp_scale)))
	var calc := func(b: float) -> int:
		return maxi(5, int(floorf((2.0 * b + iv) * L / 100.0) + 5.0))
	return {
		"hp": hp_v,
		"atk": calc.call(float(bs.atk)),
		"def": calc.call(float(bs.def)),
		"spa": calc.call(float(bs.spa)),
		"spd": calc.call(float(bs.spd)),
		"spe": calc.call(float(bs.spe)),
	}


## Level-scaled [atk, max_hp] for a fused species pair at level L.
static func stats(head_id: String, body_id: String, level: int) -> Array:
	ensure()
	var bs := fuse_base_stats(head_id, body_id)
	var lv: Dictionary = Rpg.PROG.leveling
	var L := float(maxi(1, level))
	var iv := float(lv.iv)
	var ba := float(bs.atk) * float(lv.base_mult)
	var bh := float(bs.hp) * float(lv.base_mult)
	var atk := maxi(1, int(round((floorf((2.0 * ba + iv) * L / 100.0) + 5.0) / float(lv.atk_div))))
	var hp := maxi(10, int((floorf((2.0 * bh + iv) * L / 100.0) + L + 10.0) * float(lv.hp_scale)))
	return [atk, hp]


## Ability choices: Head's ability or Body's ability (deduplicated with hidden fallback).
static func ability_options(head_id: String, body_id: String) -> Array:
	ensure()
	var hd: Dictionary = DB.DEFS.get(head_id, {})
	var bd: Dictionary = DB.DEFS.get(body_id, {})
	var out: Array = []
	var h_tr := String(hd.get("trait", ""))
	var b_tr := String(bd.get("trait", ""))
	if b_tr == "" or b_tr == h_tr:
		var bh := String(bd.get("hidden_trait", ""))
		if bh != "" and bh != h_tr:
			b_tr = bh
	if h_tr != "":
		var td: Dictionary = DB.COMBAT.traits.get(h_tr, {"name": h_tr, "text": ""})
		out.append({"id": h_tr, "name": String(td.get("name", h_tr)), "text": String(td.get("text", "")), "from": "head"})
	if b_tr != "" and b_tr != h_tr:
		var td2: Dictionary = DB.COMBAT.traits.get(b_tr, {"name": b_tr, "text": ""})
		out.append({"id": b_tr, "name": String(td2.get("name", b_tr)), "text": String(td2.get("text", "")), "from": "body"})
	if out.is_empty():
		out.append({"id": "", "name": "None", "text": "No passive trait.", "from": "head"})
	return out


static func combined_moves(head: Critter, body: Critter, level: int) -> Array:
	ensure()
	var max_m := int(CFG.get("max_moves", 6))
	var out: Array = []
	var add_mv := func(mid: String) -> void:
		if mid != "" and DB.MOVES.has(mid) and not (mid in out) and out.size() < max_m:
			out.append(mid)
	# Keep both signatures near the front if learned, then combine both parents' moves
	var hd: Dictionary = DB.DEFS[head.id]
	var bd: Dictionary = DB.DEFS[body.id]
	if hd.has("signature") and (String(hd.signature) in head.moves or level >= 12):
		add_mv.call(String(hd.signature))
	if bd.has("signature") and (String(bd.signature) in body.moves or level >= 12):
		add_mv.call(String(bd.signature))
	for m in head.moves:
		add_mv.call(String(m))
	for m in body.moves:
		add_mv.call(String(m))
	for cid in [head.id, body.id]:
		for l in DB.DEFS[cid].get("learnset", []):
			if int(l[0]) <= level:
				add_mv.call(String(l[1]))
	return out


static func fused_level(head_lv: int, body_lv: int, super_splicer := false) -> int:
	ensure()
	var hi := maxi(1, maxi(head_lv, body_lv))
	var lo := maxi(1, mini(head_lv, body_lv))
	if super_splicer and CFG.get("super_splicer_max_level", true):
		return hi
	if String(CFG.get("normal_splicer_level_mode", "weighted_high")) == "weighted_high":
		return maxi(1, int(floor((2.0 * hi + lo) / 3.0)))
	return maxi(1, int(floor((hi + lo) / 2.0)))


## Preview dictionary for the Fusion Lab UI before committing.
static func preview(head: Critter, body: Critter, super_splicer := false) -> Dictionary:
	ensure()
	var chk := can_fuse(head, body)
	if not chk.ok:
		return {"ok": false, "reason": chk.reason}
	var lv := fused_level(head.level, body.level, super_splicer)
	var st := stats(head.id, body.id, lv)
	var double_shiny := head.shiny and body.shiny
	if double_shiny:
		st[0] += int(CFG.get("double_shiny_atk_bonus", 1))
	return {
		"ok": true,
		"head_id": head.id,
		"body_id": body.id,
		"name": fuse_name(DB.DEFS[head.id].name, DB.DEFS[body.id].name),
		"types": fuse_types(head.id, body.id),
		"level": lv,
		"atk": st[0],
		"hp": st[1],
		"abilities": ability_options(head.id, body.id),
		"moves": combined_moves(head, body, lv),
		"shiny": head.shiny or body.shiny,
		"double_shiny": double_shiny,
	}


## Creates a fused Critter from Head + Body and stores snapshots for Unfuse / DNA Reverser.
static func fuse(head: Critter, body: Critter, ability_index := 0, super_splicer := false) -> Critter:
	ensure()
	var p := preview(head, body, super_splicer)
	if not p.ok:
		return null
	var c := Critter.new()
	c.uid = DB.next_uid()
	c.id = head.id
	c.fusion_head = head.id
	c.fusion_body = body.id
	c.name = String(p.name)
	c.types = p.types.duplicate()
	c.type = String(c.types[0])
	var bs := fuse_base_stats(head.id, body.id)
	c.tier = int(bs.tier)
	c.level = int(p.level)
	c.xp = 0
	c.atk = int(p.atk)
	c.hp = int(p.hp)
	# Preserve proportional HP share of both parents
	var hp_ratio := clampf((float(head.cur_hp) / maxf(1, head.hp) + float(body.cur_hp) / maxf(1, body.hp)) * 0.5, 0.0, 1.0)
	c.cur_hp = maxi(1, int(round(c.hp * hp_ratio))) if (head.cur_hp > 0 or body.cur_hp > 0) else 0
	c.bond = maxi(head.bond, body.bond)
	c.shiny = bool(p.shiny)
	c.gold = head.gold or body.gold
	c.keep = head.keep or body.keep
	c.guard = head.guard or body.guard
	c.barrier = head.barrier or body.barrier
	c.toxic = head.toxic or body.toxic
	c.frenzy = head.frenzy or body.frenzy
	c.resurge = head.resurge or body.resurge
	c.held = head.held if head.held != "" else body.held
	var abils: Array = p.abilities
	var ai := clampi(ability_index, 0, maxi(0, abils.size() - 1))
	c.fusion_trait = String(abils[ai].id) if abils.size() > 0 else ""
	c.moves = p.moves.duplicate()
	c.feats = {"dodges": int(head.feats.get("dodges", 0)), "guards": int(head.feats.get("guards", 0)),
		"clashes": int(head.feats.get("clashes", 0)), "se_hits": int(head.feats.get("se_hits", 0))}
	c.fusion_data = {
		"head": GameState.c2d(head),
		"body": GameState.c2d(body),
		"base_level": c.level,
		"double_shiny": bool(p.double_shiny),
	}
	Rpg.recompute(c)
	c.cur_hp = clampi(c.cur_hp, 0, c.hp)
	return c


## DNA Reverser: swaps Head <-> Body in place on an existing fusion.
static func reverse(c: Critter, ability_index := -1) -> bool:
	ensure()
	if c == null or not c.is_fused():
		return false
	var old_head := c.fusion_head
	var old_body := c.fusion_body
	var lost := c.hp - c.cur_hp
	var was_down := c.cur_hp <= 0
	c.fusion_head = old_body
	c.fusion_body = old_head
	c.id = c.fusion_head
	c.sprite_alt = 0
	c.name = fuse_name(DB.DEFS[c.fusion_head].name, DB.DEFS[c.fusion_body].name)
	c.types = fuse_types(c.fusion_head, c.fusion_body)
	c.type = String(c.types[0])
	var abils := ability_options(c.fusion_head, c.fusion_body)
	if ability_index >= 0 and ability_index < abils.size():
		c.fusion_trait = String(abils[ability_index].id)
	elif abils.size() > 0:
		# Flip to the other ability when reversing if it was the first
		var picked := String(abils[0].id)
		for a in abils:
			if String(a.id) != c.fusion_trait:
				picked = String(a.id)
				break
		c.fusion_trait = picked
	if c.fusion_data.has("head") and c.fusion_data.has("body"):
		var tmp = c.fusion_data.head
		c.fusion_data.head = c.fusion_data.body
		c.fusion_data.body = tmp
	Rpg.recompute(c)
	c.cur_hp = 0 if was_down else clampi(c.hp - lost, 1, c.hp)
	return true


## Unfuses a fused Critter back into [head, body], awarding any levels gained while fused.
static func unfuse(c: Critter) -> Array:
	ensure()
	if c == null or not c.is_fused():
		return []
	var gained := maxi(0, c.level - int(c.fusion_data.get("base_level", c.level)))
	var h: Critter
	var b: Critter
	if c.fusion_data.has("head") and c.fusion_data.has("body"):
		h = GameState.d2c(c.fusion_data.head)
		b = GameState.d2c(c.fusion_data.body)
	else:
		h = Rpg.make(c.fusion_head, c.level, false)
		b = Rpg.make(c.fusion_body, c.level, false)
	if gained > 0:
		h.level = mini(100, h.level + gained)
		b.level = mini(100, b.level + gained)
		Rpg.recompute(h)
		Rpg.recompute(b)
	var hp_ratio := clampf(float(c.cur_hp) / maxf(1, c.hp), 0.0, 1.0)
	h.cur_hp = 0 if c.cur_hp <= 0 else maxi(1, int(round(h.hp * hp_ratio)))
	b.cur_hp = 0 if c.cur_hp <= 0 else maxi(1, int(round(b.hp * hp_ratio)))
	return [h, b]


## Triple Fusion recipes (fusion.json "triple_recipes"): returns list of {id, name, need, ready, matches}.
static func triple_recipes(pool: Array) -> Array:
	ensure()
	var out: Array = []
	for rec in CFG.get("triple_recipes", []):
		var need: Array = rec.get("need", [])
		var matches: Array = []
		for sid in need:
			var found: Critter = null
			for c in pool:
				if not c.is_fused() and c.id == String(sid) and not (c in matches):
					found = c
					break
			if found != null:
				matches.append(found)
		out.append({
			"id": String(rec.id), "name": String(rec.name), "need": need,
			"ready": matches.size() == need.size() and need.size() == 3, "matches": matches,
		})
	return out


## Executes a Triple Fusion from 3 matching parents, returning the Triple Fusion Critter.
static func triple_fuse(recipe_id: String, parents: Array) -> Critter:
	ensure()
	if parents.size() != 3 or not DB.DEFS.has(recipe_id):
		return null
	var max_lv := 1
	var any_shiny := false
	for p in parents:
		max_lv = maxi(max_lv, int(p.level))
		any_shiny = any_shiny or bool(p.shiny)
	var c := Rpg.make(recipe_id, max_lv, false)
	c.shiny = any_shiny
	c.bond = maxi(int(parents[0].bond), maxi(int(parents[1].bond), int(parents[2].bond)))
	c.fusion_data = {"triple": true, "parents": [GameState.c2d(parents[0]), GameState.c2d(parents[1]), GameState.c2d(parents[2])], "base_level": max_lv}
	return c
