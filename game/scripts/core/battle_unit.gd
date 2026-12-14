class_name BattleUnit
extends RefCounted
## One critter inside a battle. Plain data, owned by BattleSim. The view only reads it.

var uid := 0
var id := ""
var fusion_head := ""
var fusion_body := ""
var name := ""
var type := ""
var types: Array = []
var coverage := {}
var src: Critter = null       # the owned critter this unit came from (adventure: HP/XP write-back)
var tier := 1
var size := 1.0
var weight := 50.0
var atk := 0
var hp := 0
var max_hp := 0
var def_stat := 10
var spa := 10
var spd := 10
var spe := 10
var taunt := false     # the "guard" keyword: enemies must target it first
var barrier := false
var toxic := false
var frenzy := false
var resurge := false
var gold := false
var trait_id := ""
var basic := {}
var signature := {}

var s := 0                       # side 0 = left (player), 1 = right
var pos := Vector2.ZERO
var face := 1
var alive := true
var state := "move"              # move | windup | lunge | dash | recover | dodge | guard | stun
var state_t := 0.0
var cur_move := {}
var target: BattleUnit = null
var retarget := 0.0
var cd := 0.0
var energy := 0.0
var guard_meter := 100.0
var guard_cd := 0.0
var dodge_cd := 0.0
var invuln := 0.0
var spawn := 0.0
var hurt := 0.0
var strafe := 0.0
var moving := false
var dash_v := Vector2.ZERO
var lunge_to := Vector2.ZERO
var lunge_len := 0.0
var dash_hit := false
var stages := {"atk": 0, "def": 0, "spd": 0}
var statuses := {}              # id -> {t, stacks, tick}
var last_stand_used := false
var sturdy_used := false
var called := {}
var call_cd := {}           # move name -> seconds before the trainer can call it again
var can_ascend := false     # holds the item: the trainer presses Ascend (M)            # move the trainer called (keys 1-4); used as soon as it is in range
var ascend_t := -1.0         # ability "ascend": seconds until the critter takes its ascended form
var regen_t := 0.0
var relic := {}             # held relic modifiers (items.json "relic"; see rel())
var relic_t := 0.0
var beam_wins := 0          # this battle: beam clashes won, hits caught by a brace (career feats)
var parries := 0
var bob := 0.0
# Story mode
var boss := false
var ally := false          # fights on the player's side but is not the player's (Rowan in Chapter 4)
var protected := false     # must not faint (Chapter 2 rescue)
var forced := false        # Accord forced golden: jagged aura, may hit its own side
var hidden := false
var immobile := false
var no_sig := false
var chorus := false
var sig_every := 0.0
var sig_t := 0.0
var dmg_taken := 1.0
var iv_mult := 1.0          # boss attack interval multiplier
var stun_mult := 1.0
var guard_chance := -1.0
var phases: Array = []
var phase_i := -1
var fleeing := false
var style := "balanced"
var pref_style := "balanced"
var style_time := 0.0        # seconds fought in its preferred style (Bond bonus)
var style_points: Array = [] # AI: [[hp_share, style], ...] switches (Wardens)
var killed_by: Critter = null
var landing_guard := false
var braced := false         # player brace (spec guard): 0.5 s, blocks 65%, no knockback
var brace_caught := false   # the brace stopped a hit
var brace_t0 := 0.0         # battle time the brace went up (Dojo timing readout)
var brace_cd := 0.0
var boost_uses := 0         # self stat boosts this stay on the field (cap: combat.json caps.boost_uses)


static func from_critter(c: Critter, side: int, p: Vector2, r: RandomNumberGenerator) -> BattleUnit:
	var u := BattleUnit.new()
	u.uid = DB.next_uid()
	u.id = c.id
	u.fusion_head = c.fusion_head
	u.fusion_body = c.fusion_body
	u.name = c.name
	u.type = c.type
	u.types = c.types.duplicate()
	u.src = c
	if c.held != "":
		u.relic = Rpg.ITEMS.get(c.held, {}).get("relic", {})
	u.tier = c.tier
	u.atk = c.atk
	u.hp = c.hp
	u.max_hp = c.hp
	if c.spe <= 0 and c.id != "":
		var s6 := Fusion.stats6(c.fusion_head, c.fusion_body, maxi(1, c.level)) if c.is_fused() else Rpg.stats6(c.id, maxi(1, c.level))
		u.def_stat = int(s6.def)
		u.spa = int(s6.spa)
		u.spd = int(s6.spd)
		u.spe = int(s6.spe)
	else:
		u.def_stat = maxi(5, c.def_stat)
		u.spa = maxi(5, c.spa)
		u.spd = maxi(5, c.spd)
		u.spe = maxi(5, c.spe)
	u.taunt = c.guard
	u.barrier = c.barrier
	u.toxic = c.toxic
	u.frenzy = c.frenzy
	u.resurge = c.resurge
	u.gold = c.gold
	var d: Dictionary = DB.DEFS[c.id]
	if c.is_fused() and DB.DEFS.has(c.fusion_head) and DB.DEFS.has(c.fusion_body):
		u.size = float(DB.DEFS[c.fusion_head].get("size", 1.0)) * 0.35 + float(DB.DEFS[c.fusion_body].get("size", 1.0)) * 0.65
		u.weight = float(DB.DEFS[c.fusion_head].get("weight", 50.0)) * 0.35 + float(DB.DEFS[c.fusion_body].get("weight", 50.0)) * 0.65
	else:
		u.size = float(d.get("size", 1.0))
		u.weight = float(d.get("weight", 50.0))
	if c.is_fused() and c.fusion_trait != "":
		u.trait_id = c.fusion_trait
	else:
		u.trait_id = d.get("trait", "")
		if c.hidden and d.get("hidden_trait", "") != "":
			u.trait_id = d.hidden_trait
	u.pref_style = DB.DEFS[c.fusion_body].get("style", "balanced") if c.is_fused() else d.get("style", "balanced")
	if c.level > 0:
		u.hp = c.cur_hp
		u.max_hp = c.hp
		u.statuses = c.bstatus.duplicate(true)
	u.basic = DB.move(DB.TYPES[c.type].basic, c.type)
	if c.types.size() > 1:
		u.coverage = DB.move(DB.TYPES[c.types[1]].basic, c.types[1])
	if d.has("signature") and (c.level == 0 or d.signature in c.moves):
		u.signature = DB.move(d.signature, c.type)
	if c.level > 0:
		u.coverage = {}
		var has_elem: bool = d.has("signature") and d.signature in c.moves
		for mid in c.moves:
			if DB.MOVES.has(mid) and not DB.MOVES[mid].has("energy"):
				var mv_d: Dictionary = DB.MOVES[mid]
				var is_dmg := float(mv_d.get("power", 0.0)) > 0.0
				if not has_elem and String(mv_d.get("type", "")) == "Normal" and is_dmg:
					u.basic = DB.move(mid, "Normal")
				elif u.coverage.is_empty():
					u.coverage = DB.move(mid, String(mv_d.get("type", c.type)))
	u.s = side
	u.pos = p
	u.face = 1 if side == 0 else -1
	var uc: Dictionary = DB.COMBAT.unit
	u.cd = uc.first_attack_min + r.randf() * uc.first_attack_rand
	u.energy = DB.COMBAT.energy.start
	u.guard_meter = DB.COMBAT.guard.meter
	u.strafe = r.randf() * 6.0
	u.bob = r.randf() * 6.0
	return u


func has_status(sid: String) -> bool:
	return statuses.has(sid)


func stage_mult(stat: String) -> float:
	var st: float = DB.COMBAT.stages.step
	var v: int = stages[stat]
	return 1.0 + st * v if v >= 0 else 1.0 / (1.0 + st * -v)


func can_act() -> bool:
	return alive and hp > 0 and spawn <= 0 and state in ["move", "recover"] and not has_status("sleep")


func trait_data() -> Dictionary:
	return DB.TRAITS.get(trait_id, {}) if trait_id != "" else {}


## Every effect of this critter's ability. A unique ability can combine several effects
## ("parts" in combat.json traits); each part keeps the ability's name for the pop-up.
func trait_parts() -> Array:
	var tr := trait_data()
	if tr.is_empty():
		return []
	if not tr.has("parts"):
		return [tr]
	var out: Array = []
	for pt in tr.parts:
		var x: Dictionary = pt.duplicate()
		x["name"] = tr.name
		out.append(x)
	return out


func trait_part(kind: String) -> Dictionary:
	for pt in trait_parts():
		if pt.get("kind", "") == kind:
			return pt
	return {}


func st() -> Dictionary:
	return DB.COMBAT.styles.get(style, DB.COMBAT.styles.balanced)


func g() -> int:
	return 2 if gold else 1


func gold_i() -> int:
	return 1 if gold else 0


## A held relic modifier (1.0 / 0.0 style default when the critter holds no relic or the relic lacks it).
func rel(key: String, default: float) -> float:
	return float(relic.get(key, default))
