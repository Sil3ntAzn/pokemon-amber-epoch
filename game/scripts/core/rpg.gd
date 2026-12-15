class_name Rpg
extends RefCounted
## Creature-catching RPG rules: levels, XP, moves, evolutions, catch odds, shinies. Pure logic.
## Numbers come from critters.json ("rpg", per-critter learnset / evolutions / catch_rate) and capture.json.

static var CAP: Dictionary = {}
static var ITEMS: Dictionary = {}
static var PROG: Dictionary = {}


static func ensure() -> void:
	DB.ensure()
	if CAP.is_empty():
		CAP = DB._read("res://data/capture.json")
		ITEMS = DB._read("res://data/items.json")
		PROG = DB._read("res://data/progression.json")


static func R() -> Dictionary:
	return DB.RPG


## Full 6-stat Infinite Fusion 2 / mainline block at a level: {hp, atk, def, spa, spd, spe}.
static func stats6(cid: String, level: int) -> Dictionary:
	ensure()
	var d: Dictionary = DB.DEFS.get(cid, {})
	var bs: Dictionary = d.get("base_stats", {})
	var lv: Dictionary = PROG.leveling
	var L := float(maxi(1, level))
	var iv := float(lv.iv)
	var b_hp := float(bs.get("hp", float(d.get("hp", 5)) * float(lv.base_mult)))
	var b_atk := float(bs.get("atk", float(d.get("atk", 5)) * float(lv.base_mult)))
	var b_def := float(bs.get("def", float(d.get("hp", 5)) * float(lv.base_mult)))
	var b_spa := float(bs.get("spa", float(d.get("atk", 5)) * float(lv.base_mult)))
	var b_spd := float(bs.get("spd", float(d.get("hp", 5)) * float(lv.base_mult)))
	var b_spe := float(bs.get("spe", 65.0))
	var hp_v := maxi(10, int((floorf((2.0 * b_hp + iv) * L / 100.0) + L + 10.0) * float(lv.hp_scale)))
	var calc := func(b: float) -> int:
		return maxi(5, int(floorf((2.0 * b + iv) * L / 100.0) + 5.0))
	return {
		"hp": hp_v,
		"atk": calc.call(b_atk),
		"def": calc.call(b_def),
		"spa": calc.call(b_spa),
		"spd": calc.call(b_spd),
		"spe": calc.call(b_spe),
	}


## [atk, max_hp] of a species at a level: the classic stat formula with perfect IVs (progression.json "leveling").
static func stats(cid: String, level: int) -> Array:
	ensure()
	var d: Dictionary = DB.DEFS[cid]
	var lv: Dictionary = PROG.leveling
	var L := float(level)
	var iv := float(lv.iv)
	var ba := float(d.atk) * float(lv.base_mult)
	var bh := float(d.hp) * float(lv.base_mult)
	var atk := maxi(1, int(round((floorf((2.0 * ba + iv) * L / 100.0) + 5.0) / float(lv.atk_div))))
	var hp := maxi(10, int((floorf((2.0 * bh + iv) * L / 100.0) + L + 10.0) * float(lv.hp_scale)))
	return [atk, hp]


## The species' growth rate: fast / medium_fast / medium_slow / slow.
static func growth_rate(cid: String) -> String:
	ensure()
	var d: Dictionary = DB.DEFS.get(cid, {})
	if d.has("growth_rate"):
		return String(d.growth_rate)
	var g: Dictionary = PROG.leveling.growth_by
	if d.get("legendary", false):
		return String(g.legendary)
	if d.get("mythical", false):
		return String(g.mythical)
	if d.get("starter", false):
		return String(g.starter)
	if int(d.get("tier", 2)) <= int(g.tier_max_fast):
		return "fast"
	if int(d.get("tier", 2)) >= int(g.tier_min_slow):
		return "slow"
	return String(g.default)


## Total XP needed to reach a level on a growth rate.
static func total_xp(level: int, rate: String) -> int:
	ensure()
	var c: Array = PROG.leveling.growth_rates.get(rate, PROG.leveling.growth_rates.medium_fast)
	var n := float(level)
	return maxi(0, int(float(c[0]) * n * n * n + float(c[1]) * n * n + float(c[2]) * n + float(c[3])))


## XP from one level to the next (Critter.xp counts up inside the current level).
static func xp_to_next(level: int, cid := "") -> int:
	var rate := growth_rate(cid) if cid != "" else "medium_fast"
	return maxi(1, total_xp(level + 1, rate) - total_xp(level, rate))


## A wild or trainer critter at a level, with the moves it would know. Shiny odds: 1 / shiny_odds.
static func make(cid: String, level: int, shiny_roll := true) -> Critter:
	ensure()
	var c := Critter.make(cid)
	c.level = level
	var st := stats(cid, level)
	c.atk = st[0]
	c.hp = st[1]
	var s6 := stats6(cid, level)
	c.def_stat = int(s6.def)
	c.spa = int(s6.spa)
	c.spd = int(s6.spd)
	c.spe = int(s6.spe)
	c.cur_hp = c.hp
	for l in DB.DEFS[cid].get("learnset", []):
		if int(l[0]) <= level and not (l[1] in c.moves):
			c.moves.append(l[1])
	if shiny_roll:
		c.shiny = DB.rng.randi() % int(R().get("shiny_odds", 128)) == 0
		# hidden ability: rare in the wild (legends always have theirs)
		c.hidden = DB.DEFS[cid].get("hidden_trait", "") != "" and DB.rng.randf() < float(R().get("hidden_odds", 0.05))
	return c


static func recompute(c: Critter) -> void:
	var st := Fusion.stats(c.fusion_head, c.fusion_body, c.level) if c.is_fused() else stats(c.id, c.level)
	var s6 := Fusion.stats6(c.fusion_head, c.fusion_body, c.level) if c.is_fused() else stats6(c.id, c.level)
	var lost := c.hp - c.cur_hp
	var ds_bonus := int(Fusion.CFG.get("double_shiny_atk_bonus", 1)) if (c.is_fused() and bool(c.fusion_data.get("double_shiny", false))) else 0
	c.atk = st[0] + (1 if c.gold else 0) + ds_bonus
	c.hp = st[1]
	c.def_stat = int(s6.def)
	c.spa = int(s6.spa)
	c.spd = int(s6.spd)
	c.spe = int(s6.spe)
	c.cur_hp = clampi(c.hp - lost, 0, c.hp)


## Adds XP; returns a list of messages {kind: level|move, ...} and fills `evo` with an evolution target if one is ready.
static func gain_xp(c: Critter, amount: int, cap: int, ctx: Dictionary = {}) -> Array:
	var out := []
	c.xp += maxi(0, amount)   # at the cap XP still banks (up to one short of the next level) so a raised cap pays out at once
	while c.level < cap and c.xp >= xp_to_next(c.level, c.id):
		c.xp -= xp_to_next(c.level, c.id)
		c.level += 1
		var before := c.hp
		recompute(c)
		c.cur_hp = mini(c.hp, c.cur_hp + (c.hp - before))
		out.append({"kind": "level", "level": c.level})
		var learn_ids := [c.fusion_head, c.fusion_body] if c.is_fused() else [c.id]
		for lid in learn_ids:
			for l in DB.DEFS[lid].get("learnset", []):
				if int(l[0]) == c.level and not (l[1] in c.moves):
					if c.moves.size() < 4:
						c.moves.append(l[1])
						out.append({"kind": "move", "move": DB.MOVES[l[1]].name, "move_id": l[1]})
					else:
						out.append({"kind": "move_offer", "move": DB.MOVES[l[1]].name, "move_id": l[1]})
	if c.level >= cap:
		c.xp = mini(c.xp, xp_to_next(c.level, c.id) - 1)
	return out


## Is this species a legend (legendary, primal or mythical)?
static func is_legend(cid: String) -> bool:
	var d: Dictionary = DB.DEFS.get(cid, {})
	return d.get("legendary", false) or d.get("primal", false) or d.get("mythical", false)


## The League answers a legend: a trainer with "vs_legend" fields a stronger team when the player's team holds a
## legend. vs_legend: {levels: +n to every critter, team: [[id, lv], ...] swaps in for the same slots, gold: [slot, ...]}.
## Returns the trainer dict to use (a copy when changed).
static func league_answer(tr: Dictionary, team: Array) -> Dictionary:
	if not tr.has("vs_legend"):
		return tr
	var legend_name := ""
	for c in team:
		if c.cur_hp > 0 and is_legend(c.id) and legend_name == "":
			legend_name = String(DB.DEFS[c.id].name)
	if legend_name == "":
		return tr
	var v: Dictionary = tr.vs_legend
	var out: Dictionary = tr.duplicate(true)
	var nt: Array = out.team
	for i in v.get("team", []).size():
		var sw: Array = v.team[i]
		if int(sw[0]) < nt.size():
			nt[int(sw[0])] = [sw[1], int(sw[2])]
	var lv_bonus := mini(int(v.get("levels", 0)), 2)
	for i in nt.size():
		nt[i] = [nt[i][0], int(nt[i][1]) + lv_bonus]
	for i in v.get("gold", []):
		if int(i) < nt.size() and not String(nt[int(i)][0]).ends_with("*"):
			nt[int(i)][0] = String(nt[int(i)][0]) + "*"
	out.team = nt
	if v.has("intro"):
		out.intro = String(v.intro).replace("{legend}", legend_name)   # names the legend the player actually brought
	return out


## For trainer teams (rematches): follows level evolutions up to lv; other methods count as
## done from level 30 (like Infinite Fusion's rematch trainers evolving "even if not at level").
static func evolved_for_level(cid: String, lv: int) -> String:
	for _i in 4:
		var nxt := ""
		for ev in DB.DEFS.get(cid, {}).get("evolutions", []):
			if ev.method == "level" and lv >= int(ev.value) or ev.method != "level" and lv >= 30:
				nxt = String(ev.to)
				break
		if nxt == "" or not DB.DEFS.has(nxt):
			return cid
		cid = nxt
	return cid


## The evolution this critter is ready for, or {}.  ctx: {time: "day"/"night", weather, item, leveled: bool}
static func evolution_ready(c: Critter, ctx: Dictionary) -> Dictionary:
	if c.held == "still_stone":
		return {}
	for ev in DB.DEFS[c.id].get("evolutions", []):
		var ok := false
		match ev.method:
			"level":
				ok = ctx.get("leveled", false) and c.level >= int(ev.value)
			"bond":
				ok = ctx.get("leveled", false) and c.bond >= int(ev.value)
			"item":
				ok = ctx.get("item", "") == ev.value
			"trade":     # a link with another trainer, or a Link Cord from the Trading Post
				ok = ctx.get("item", "") == "link_cord" or ctx.get("traded", false)
			"held":      # level up while holding a certain item
				ok = ctx.get("leveled", false) and c.held == String(ev.value)
			"feat":
				ok = int(c.feats.get(ev.feat, 0)) >= int(ev.value)
		if ok and ev.has("time") and ctx.get("time", "day") != ev.time:
			ok = false
		if ok and ev.has("weather") and ctx.get("weather", "clear") != ev.weather:
			ok = false
		if ok:
			return ev
	return {}


## Turns c into its evolved species, keeping level, nickname, shiny, bond, moves and damage taken.
static func evolve(c: Critter, to: String) -> void:
	if not DB.DEFS.has(to):
		return
	var lost := c.hp - c.cur_hp
	var was_down := c.cur_hp <= 0
	for ev in DB.DEFS[c.id].get("evolutions", []):   # a held evolution item is used up, like a stone
		if String(ev.to) == to and ev.method == "held" and c.held == String(ev.value):
			c.held = ""
	var old_species_name := String(DB.DEFS.get(c.id, {}).get("name", c.name))
	if c.nickname != "" and c.nickname.to_lower() == old_species_name.to_lower():
		c.nickname = ""
	var d: Dictionary = DB.DEFS[to]
	c.id = to
	c.name = d.name
	c.type = d.type
	c.types = DB.types_of(to)
	c.guard = d.get("guard", false)
	c.toxic = d.get("toxic", false)
	c.frenzy = d.get("frenzy", false)
	c.resurge = d.get("resurge", false)
	for l in d.get("learnset", []):
		if int(l[0]) <= c.level and not (l[1] in c.moves):
			c.moves.append(l[1])
	recompute(c)
	c.cur_hp = 0 if was_down else clampi(c.hp - lost, 1, c.hp)   # evolving never revives a fainted critter


static func bond_level(c: Critter) -> int:
	return int(c.bond / 20)


## Catch chance for a wild BattleUnit. ctx: {t: battle seconds, night_or_cave: bool}
static func catch_chance(u: BattleUnit, charm_id: String, lead: Critter, ctx: Dictionary = {}) -> float:
	ensure()
	var cap := CAP
	var d: Dictionary = DB.DEFS[u.id]
	var hp_frac := clampf(float(u.hp) / float(maxi(1, u.max_hp)), 0.0, 1.0)
	var ch: float = float(cap.base_mult) * float(d.get("catch_rate", 0.3)) * (1.0 - float(cap.hp_weight) * hp_frac)
	var sb := 1.0
	for sid in u.statuses:
		sb = maxf(sb, float(cap.status_bonus.get(sid, 1.0)))
	ch *= sb
	if cap.has("stagger_bonus") and (u.state == "stun" or u.guard_meter <= 0.0):   # guard broken or staggered
		ch *= float(cap.stagger_bonus.mult)
	var charm: Dictionary = cap.charms.get(charm_id, cap.charms.tether_charm)
	if charm.get("always", false):
		return 1.0
	var cb: float = float(charm.bonus)
	if charm.has("bonus_if"):
		var bi: Dictionary = charm.bonus_if
		if bi.get("timer_scale", false):
			# Canonical Timer Ball: scales smoothly up to 4.0x over battle duration (1.0x -> 4.0x by 30s)
			cb *= clampf(1.0 + float(ctx.get("t", 0.0)) / 10.0, 1.0, 4.0)
		elif bi.get("weight_tiers", false):
			# Canonical Heavy Ball: tiered bonus for heavier Pokemon (100/200/300+ kg)
			var w_kg := float(d.get("weight", 50.0))
			if w_kg >= 300.0:
				cb *= 4.0
			elif w_kg >= 200.0:
				cb *= 3.0
			elif w_kg >= 100.0:
				cb *= 2.0
		elif bi.get("low_level", false):
			# Canonical Nest Ball: scales up to 4.0x on lower-level wild Pokemon (< Lv30), or 2.0x on Grass/Rooted
			var lv := float(u.src.level) if u.src else 15.0
			var nest_m := clampf((41.0 - lv) / 10.0, 1.0, 4.0)
			if (bi.has("type") and bi.type in u.types) or (bi.has("status") and u.has_status(bi.status)):
				nest_m = maxf(nest_m, float(bi.mult))
			cb *= nest_m
		else:
			var hit_type: bool = (bi.has("type") and bi.type in u.types)
			if not hit_type and bi.has("types"):
				for bt in bi.types:
					if String(bt) in u.types:
						hit_type = true
						break
			var hit_weight: bool = bi.has("min_weight") and float(d.get("weight", 50.0)) >= float(bi.min_weight)
			var hit_after: bool = bi.has("after") and float(ctx.get("t", 0.0)) >= float(bi.after)
			if (bi.has("status") and u.has_status(bi.status)) or hit_type or hit_weight or hit_after \
					or (bi.has("before") and float(ctx.get("t", 99.0)) < float(bi.before)) \
					or (bi.get("night_or_cave", false) and ctx.get("night_or_cave", false)) \
					or (bi.get("already_caught", false) and ctx.get("already_caught", false)):
				cb *= float(bi.mult)
	ch *= cb
	if lead:
		ch *= 1.0 + float(cap.bond_per_level) * bond_level(lead)
	if d.get("primal", false):
		ch *= float(cap.primal.chance_mult)
	return clampf(ch, 0.0, float(cap.max_chance))


static func odds_label(ch: float) -> Array:
	ensure()
	for o in CAP.odds_labels:
		if ch < float(o[0]):
			return [o[1], o[2]]
	return ["great", "#53d98b"]


## XP for beating `enemy`, for a receiver at `receiver_level` (the scaled formula: beating stronger foes pays more).
static func xp_reward(enemy: Critter, trainer: bool, receiver_level := -1) -> int:
	ensure()
	var lv: Dictionary = PROG.leveling
	var L := float(enemy.level)
	var lp := L if receiver_level < 0 else float(receiver_level)
	var base := float(DB.DEFS[enemy.id].get("xp_yield", 30)) * L / 5.0
	var xp := base * pow((2.0 * L + 10.0) / (L + lp + 10.0), float(lv.scaled_power)) + 1.0
	if trainer:
		xp *= float(lv.trainer_mult)
	return maxi(1, int(xp))
