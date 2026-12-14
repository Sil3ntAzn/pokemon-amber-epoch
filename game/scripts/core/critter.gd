class_name Critter
extends RefCounted
## A critter owned by a trainer (shop, bench or team). Plain data. Battles copy it into a BattleUnit.

var uid := 0
var id := ""
var name := ""
var type := ""
var types: Array = []
var tier := 1
var atk := 0
var hp := 0
var def_stat := 0
var spa := 0
var spd := 0
var spe := 0
var guard := false
var barrier := false
var toxic := false
var frenzy := false
var resurge := false
var gold := false
var reward := false
var keep := false      # Story: Pip, your first critter, can't be released or fused
# --- Adventure (level 0 = Circuit Exhibition critter without levels)
var level := 0
var xp := 0
var cur_hp := 0         # HP carried between battles; hp is the max
var bond := 0
var nickname := ""
var shiny := false
var hidden := false   # has its rare hidden ability (critters.json hidden_trait)
var moves: Array = []   # learned move ids beyond the basic attack
var feats := {"dodges": 0, "guards": 0, "clashes": 0, "se_hits": 0}
var held := ""
var bstatus := {}       # statuses carried while switched out during a battle
# --- Infinite Fusion (Head + Body); empty when unfused
var fusion_head := ""
var fusion_body := ""
var fusion_trait := ""
var fusion_data := {}
var sprite_alt := 0


func is_fused() -> bool:
	return fusion_head != "" and fusion_body != ""


func fusion_key() -> String:
	if not is_fused():
		return id
	return "%s.%s#%d" % [fusion_head, fusion_body, sprite_alt] if sprite_alt > 0 else "%s.%s" % [fusion_head, fusion_body]


static func make(cid: String, golden := false) -> Critter:
	var d: Dictionary = DB.DEFS[cid]
	var m := 2 if golden else 1
	var c := Critter.new()
	c.uid = DB.next_uid()
	c.id = cid
	c.name = d.name
	c.type = d.type
	c.types = DB.types_of(cid)
	c.tier = int(d.tier)
	c.atk = int(d.atk) * m
	c.hp = int(d.hp) * m
	c.guard = d.get("guard", false)
	c.barrier = d.get("barrier", false)
	c.toxic = d.get("toxic", false)
	c.frenzy = d.get("frenzy", false)
	c.resurge = d.get("resurge", false)
	c.gold = golden
	return c


func display_name() -> String:
	return nickname if nickname != "" else name


func is_primal() -> bool:
	return DB.DEFS[id].get("primal", false)


func g() -> int:
	return 2 if gold else 1


func def() -> Dictionary:
	return DB.DEFS[id]


func keywords() -> Array:
	var out := []
	for k in ["guard", "barrier", "toxic", "frenzy", "resurge"]:
		if get(k):
			out.append(k)
	return out
