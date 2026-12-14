class_name Shop
extends RefCounted
## Trainer state plus the shop / tier / triple rules and the bot brain. Pure logic (no nodes).
## Numbers come from critters.json "rules". Messages for the human player go to `on_message`.

static var on_message: Callable = Callable()


class PlayerState:
	extends RefCounted
	var name := ""
	var look := ""
	var human := false
	var hp := 30
	var tier := 1
	var up_cost := 5
	var gold := 0
	var max_gold := 0
	var board: Array = []
	var hand: Array = []
	var shop: Array = []
	var frozen := false
	var alive := true
	var place := 0
	var aggr := 0


static func new_player(pname: String, human: bool) -> PlayerState:
	var p := PlayerState.new()
	p.name = pname
	p.human = human
	p.hp = int(DB.RULES.start_hp)
	p.up_cost = int(DB.RULES.upgrade_cost[1])
	p.aggr = 0 if DB.rng.randf() < 0.5 else 1
	return p


static func _msg(p: PlayerState, text: String) -> void:
	if p.human and on_message.is_valid():
		on_message.call(text)


static func roll_shop(p: PlayerState) -> void:
	p.shop = []
	for i in int(DB.RULES.shop_size[p.tier]):
		p.shop.append(Critter.make(DB.rand_id(p.tier)))


static func start_turn(p: PlayerState, turn: int) -> void:
	p.max_gold = mini(int(DB.RULES.max_gold), 2 + turn)
	p.gold = p.max_gold
	if turn > 1 and p.tier < 6:
		p.up_cost = maxi(0, p.up_cost - 1)
	if p.frozen:
		p.frozen = false
	else:
		roll_shop(p)


static func upgrade(p: PlayerState) -> bool:
	if p.tier >= 6 or p.gold < p.up_cost:
		return false
	p.gold -= p.up_cost
	p.tier += 1
	p.up_cost = int(DB.RULES.upgrade_cost[p.tier])
	return true


static func refresh(p: PlayerState) -> bool:
	if p.gold < int(DB.RULES.reroll_cost):
		return false
	p.gold -= int(DB.RULES.reroll_cost)
	p.frozen = false
	roll_shop(p)
	return true


static func buy(p: PlayerState, i: int) -> bool:
	if p.gold < int(DB.RULES.buy_cost) or p.hand.size() >= int(DB.RULES.hand_max) or i >= p.shop.size():
		return false
	p.gold -= int(DB.RULES.buy_cost)
	p.hand.append(p.shop[i])
	p.shop.remove_at(i)
	check_triples(p)
	return true


static func sell(p: PlayerState, i: int) -> bool:
	if p.board[i].keep:
		_msg(p, "%s stays with you. You can't release your first critter." % p.board[i].name)
		return false
	p.board.remove_at(i)
	p.gold = mini(p.gold + int(DB.RULES.sell_gold), 99)
	return true


static func play(p: PlayerState, hi: int, pos := -1) -> bool:
	if p.board.size() >= int(DB.RULES.board_max):
		return false
	var u: Critter = p.hand[hi]
	if u.is_primal() and p.board.any(func(x): return x.is_primal()):
		_msg(p, "Only one Primal per team.")
		return false
	p.hand.remove_at(hi)
	if pos < 0 or pos > p.board.size():
		pos = p.board.size()
	p.board.insert(pos, u)
	Abilities.run("play", u, p.board)
	for f in p.board.duplicate():
		if f != u:
			Abilities.run("friend_played", f, p.board, null, 0, {"other": u})
	if u.reward:
		u.reward = false
		var t := mini(6, p.tier + 1)
		var r := Critter.make(DB.rand_id(t, true))
		p.hand.append(r)
		_msg(p, "Evolution bonus: %s (tier %d) added to your bench!" % [r.name, t])
	check_triples(p)
	return true


static func check_triples(p: PlayerState) -> void:
	while true:
		var all: Array = (p.board + p.hand).filter(func(u): return not u.gold and not u.keep and not u.is_primal())
		var cnt := {}
		for u in all:
			cnt[u.id] = cnt.get(u.id, 0) + 1
		var tid := ""
		for k in cnt:
			if cnt[k] >= 3:
				tid = k
				break
		if tid == "":
			return
		var three: Array = all.filter(func(u): return u.id == tid).slice(0, 3)
		var d: Dictionary = DB.DEFS[tid]
		var gc := Critter.make(tid, true)
		for u in three:
			gc.atk += maxi(0, u.atk - int(d.atk))
			gc.hp += maxi(0, u.hp - int(d.hp))
			if u.barrier:
				gc.barrier = true
			var i := p.board.find(u)
			if i >= 0:
				p.board.remove_at(i)
			else:
				p.hand.erase(u)
		gc.reward = true
		p.hand.append(gc)
		_msg(p, "Three %s evolved into a golden %s!" % [d.name, d.name])


static func end_turn_hooks(p: PlayerState) -> void:
	for u in p.board.duplicate():
		Abilities.run("end_turn", u, p.board)


# ------------------------------------------------------------------ bot brain

static func score(p: PlayerState, u: Critter) -> int:
	var s := u.atk + u.hp + u.tier * 3 + (2 if u.guard else 0) + (3 if u.barrier else 0) + (u.atk if u.frenzy else 0) + (6 if u.toxic else 0) + (12 if u.gold else 0)
	s += 2 * p.board.filter(func(x): return x != u and x.type == u.type).size()
	s += 3 * (p.board + p.hand).filter(func(x): return x != u and x.id == u.id and not x.gold).size()
	return s


static func bot_turn(p: PlayerState, turn: int) -> void:
	var plan := [1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 5, 6, 6]
	var target := mini(6, plan[mini(turn, 12)] + (p.aggr if turn > 4 else 0))
	if p.tier < target and p.gold >= p.up_cost and (p.board.size() >= 2 or turn > 3):
		upgrade(p)
	for guard in 25:
		while p.hand.size() > 0 and p.board.size() < int(DB.RULES.board_max):
			play(p, 0, p.board.size())
		if p.gold < int(DB.RULES.buy_cost):
			break
		if p.shop.is_empty():
			if p.gold >= 4:
				refresh(p)
				continue
			break
		var best_i := 0
		var best_s := -999
		for i in p.shop.size():
			var sc := score(p, p.shop[i])
			if sc > best_s:
				best_s = sc
				best_i = i
		if p.board.size() >= int(DB.RULES.board_max):
			var w := 0
			for i in p.board.size():
				if score(p, p.board[i]) < score(p, p.board[w]):
					w = i
			if best_s <= score(p, p.board[w]) + 2:
				if p.gold >= 4:
					refresh(p)
					continue
				break
			sell(p, w)
		buy(p, best_i)
	# faint-summoners to the front so their summons join early
	p.board.sort_custom(func(a, b): return _has_faint(a) and not _has_faint(b))


static func _has_faint(c: Critter) -> bool:
	for ab in DB.DEFS[c.id].get("abilities", []):
		if ab.when == "faint":
			return true
	return false
