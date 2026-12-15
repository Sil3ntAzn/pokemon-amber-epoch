class_name BattleSim
extends RefCounted
## Real-time battle simulation. Pure logic: no nodes, no drawing, no sound.
## Call step() at a fixed rate (DB.COMBAT.tick). Everything that happens is appended to `events`
## (dictionaries with a "e" key) for the view to turn into animation, effects and sound.
## Unity port: one C# class with the same fields; events become a List<BattleEvent>.

var C: Dictionary          # combat.json
var rng := RandomNumberGenerator.new()
var side: Array = [[], []] # Array of BattleUnit per side
var players: Array = []    # the two PlayerState (tier is used for damage)
var t := 0.0
var tick := 1.0 / 60.0
var projectiles: Array = []  # dictionaries
var pend: Array = []         # {t, fn}
var events: Array = []
var hitstop := 0.0
var started := false
var over := false
var winner := -1
var arena: Dictionary = {}
var weather := "clear"
var chip_t := 0.0
var W := 800.0
var H := 440.0
var record_events := true
# --- Story mode (empty / unused in Circuit Exhibition)
var enc: Dictionary = {}
var rule := ""
var time_limit := 60.0
var marks: Array = []          # delayed strikes {pos, t, radius, side, src, move, fixed}
var hazards: Array = []        # burning trails {a, b, t, side, width, status, tick}
var walls: Array = [null, null]
var pending_boss: Array = []   # {t, unit}
var hazard_t := 0.0
var weather_t := 0.0
var weather_left := -1.0      # seconds left on ability weather (-1 = lasts); then base_weather returns
var base_weather := "clear"
var weather_i := 0
var vigil_used := [false, false]
var heal_t := 0.0
var phase3_t := -1.0
var fail_reason := ""
var dojo := ""               # Training Dojo: "" off, "still" (dummy stands), "repeat" (dummy fires dojo_move every dojo_interval s), "fight" (normal AI). Nothing faints for good.
var dojo_move := {}
var dojo_interval := 2.2
var dojo_zero_cd := false   # the player's lead: no cooldowns, full energy
var _dojo_timer := 1.0
var ace_phases := {}         # Critter -> [phase] for a trainer's ace (trainers.json ace_phase); fires once per battle
var _ace_done := {}
var rockfall := {}           # active Warden rockfall hazard {src: BattleUnit}; numbers in combat.json rockfall
var _rock_t := 0.0
var match_time := 0.0        # Battle Tower: >0 = timed match (combat.json match_timer): Sudden Death near the end, time up = more team HP wins
var _sd_said := false
var no_time_limit := false   # Adventure: battles run until one side is out; a stall breaker (combat.json "stall_breaker") ends standoffs
var _stall_said := false
var _last_clash_t := -10.0   # cooldown between melee clashes so fighters never deadlock clashing 20x in a row
var manual := false          # Manual mode: the player steers side 0's lead critter and fires moves only on 1-4
var steer := Vector2.ZERO    # input direction from the view (length 0..1)
var _crit := false
var clash := {}               # beam clash in progress: {a, b, ma, mb, t, x}
var heal_uses := {}           # critter uid -> heals used this battle (caps.heal_uses)
# --- Adventure (wild / trainer battles); unused in Circuit Exhibition
var wild := false
var trainer_battle := false
var bench: Array = [[], []]        # Critters waiting to come in
var active_max := 99
var auto_ascend := false     # true in simulated/AI-only battles: ascend on its own
var reinforce_t := [0.0, 0.0]
var hold_back := false
var calls_cd := {}
var focus_t := 0.0
var focus_unit: BattleUnit = null
var retreat_t := 0.0
var charm := {}
var tether := {}
var caught := false
var caught_ball := ""
var fled := false
var participants := {}             # Critter uid -> Critter that fought on the player's side
var made: Array = []               # every BattleUnit created (for HP write-back)
var lead: Critter = null
var night_or_cave := false
var already_caught := false
var side_style := ["balanced", "balanced"]
var style_cd := 0.0
var ko_credit := {}                # Critter uid -> number of knockouts (XP)
var ai_styles := [false, true]     # sides whose units pick their own preferred style
var enemy_style_points: Array = [] # Warden style switches by HP share
var manual_replace := [false, false]   # player picks replacements (the view opens the party picker)
var need_pick := [0, 0]                # replacements the side still has to choose
var enemy_next: Critter = null         # revealed next enemy critter (trainer battles)
var reveal_t := 0.0
var switch_iq := 0.3                   # AI: chance to switch out of a bad matchup (checked every few seconds)
var ai_switch_t := 0.0
var shrink := {}                  # closing field (combat.json shrink_field): start, duration, min_frac. Empty = off.
var shrink_on := false
var bounds := Rect2()              # playable area when the battle happens on a small map (empty = whole arena)
var zones: Array = []              # arena floor zones from arenas.json "hazards": slow pools and erupting vents
var entry_hazards: Array = [[], []]  # per-side active entry hazards: spikes, toxic_spikes, stealth_rock
var _ab_cd := {}                     # "uid:trait" -> last time popped (throttles passive B2W2 ability banners)
var _w_boost_done := {}              # uid -> weather name where stage_start weather boost already fired


func _init(pa, pb, arena_def: Dictionary = {}, seed := -1) -> void:
	DB.ensure()
	C = DB.COMBAT
	tick = C.tick
	time_limit = C.time_limit
	W = C.arena.width
	H = C.arena.height
	if seed >= 0:
		rng.seed = seed
	else:
		rng.randomize()
	players = [pa, pb]
	arena = arena_def if not arena_def.is_empty() else DB.pick(C.arenas, rng)
	weather = arena.get("weather", "clear")
	var a: Dictionary = C.arena
	for s in 2:
		var board: Array = players[s].board
		var n := board.size()
		for i in n:
			var col := i % 2
			var gap: float = minf(a.row_gap, (H - 110.0) / (n - 1)) if n > 1 else 0.0
			var x: float = a.spawn_x - col * a.col_offset if s == 0 else W - a.spawn_x + col * a.col_offset
			var y: float = H / 2.0 + (i - (n - 1) / 2.0) * gap
			side[s].append(BattleUnit.from_critter(board[i], s, Vector2(x, y), rng))


func emit(e: String, data := {}) -> void:
	if record_events:
		data.e = e
		events.append(data)


func alive_units(s: int) -> Array:
	return side[s].filter(func(u): return u.hp > 0)


func all_units() -> Array:
	return side[0] + side[1]


# ------------------------------------------------------------------ main loop

func step() -> void:
	if over:
		return
	if hitstop > 0:
		hitstop -= tick
		return
	if not started:
		_start()
	t += tick
	if not shrink.is_empty() and not shrink_on and t >= float(shrink.start):
		shrink_on = true
		emit("shrink", {})
	_weather_tick()
	_hazard_tick()
	_story_tick()
	_adventure_tick()
	if dojo != "" and dojo_zero_cd:
		for u in side[0]:
			u.dodge_cd = 0.0
			u.brace_cd = 0.0
			u.energy = float(C.energy.max)
	for s in 2:
		for u in side[s].duplicate():
			if u.hp > 0:
				_update_unit(u)
	if not clash.is_empty():
		_update_clash()
	_update_projectiles()
	_update_marks()
	for p in pend.duplicate():
		p.t -= tick
		if p.t <= 0 and not p.get("done", false):
			p.done = true
			p.fn.call()
	pend = pend.filter(func(p): return not p.get("done", false))
	# Authoritative PB Ranked arena integrity pass: watchdog stuck states & strictly clamp every unit inside play_rect()
	for s in 2:
		for u in side[s]:
			if u.hp <= 0:
				continue
			if not is_finite(u.pos.x) or not is_finite(u.pos.y):
				u.pos = play_rect().get_center()
			if u.state == "clash" and clash.is_empty():
				u.state = "move"
				u.state_t = 0.0
			elif u.state == "tethered" and tether.is_empty():
				u.state = "move"
				u.state_t = 0.0
			elif u.state in ["windup", "lunge", "dash", "dodge", "guard", "stun", "recover"] and u.state_t < -0.25:
				u.state = "move"
				u.state_t = 0.0
				u.braced = false
			_clamp(u)
	resolve_deaths()
	_check_end()


## Speed stat agility factor: fast Pokemon (Aerodactyl, Voltrix, Pikachu) move & attack faster; slow tanks feel heavier.
func _spe_mult(u: BattleUnit) -> float:
	if u == null or u.src == null or u.src.level <= 0 or u.spe <= 0:
		return 1.0
	var avg_spe := floorf((2.0 * 75.0 + 31.0) * float(u.src.level) / 100.0) + 5.0
	return clampf(sqrt(float(u.spe) / maxf(1.0, avg_spe)), 0.82, 1.24)


func _check_end() -> void:
	if over:
		return
	var a: int = side[0].size() + _bench_healthy(0)
	var b: int = side[1].size() + pending_boss.size() + _bench_healthy(1)
	var w := -2
	if caught:
		w = 0
	elif fled:
		w = -1
	elif a == 0 and charm.is_empty() and tether.is_empty():
		w = 1
	elif b == 0:
		w = 0
	match rule:
		"survive":
			if w == -2 and t >= float(enc.timer):
				w = 0
		"protect":
			if fail_reason != "":
				w = 1
			elif w == -2 and t >= float(enc.timer):
				w = 0
		"all_alive":
			if fail_reason != "":
				w = 1
		"aurelith":
			if w == -2 and phase3_t >= 0 and t - phase3_t >= float(enc.final_timer):
				w = 0
	if w == -2 and match_time > 0.0 and t >= match_time:   # time up: the side with more of its team's HP left wins
		w = 0 if team_hp_frac(0) >= team_hp_frac(1) else 1
		fail_reason = "Time up!"
		emit("time_up", {"mine": team_hp_frac(0), "theirs": team_hp_frac(1)})
	if w == -2 and t > time_limit and not no_time_limit:
		w = -1
	if w != -2:
		_write_back()
		over = true
		winner = w
		emit("over", {"winner": winner, "reason": fail_reason})


## No time limit, so long standoffs (walls, healers, two guarders) need an end: after "start" seconds every hit lands
## harder, a little more each second, up to "max" times. Shown once with a banner.
func stall_mult() -> float:
	if dojo != "":
		return 1.0
	if match_time > 0.0:   # Battle Tower Sudden Death: damage ramps up over the last part of the clock
		var MT: Dictionary = C.match_timer
		var start := match_time * (1.0 - float(MT.sudden_death_frac))
		if t <= start:
			return 1.0
		if not _sd_said:
			_sd_said = true
			emit("phase", {"unit": null, "text": String(MT.text), "index": 0})
		return lerpf(1.0, float(MT.max_mult), clampf((t - start) / maxf(1.0, match_time - start), 0.0, 1.0))
	if not no_time_limit:
		return 1.0
	var S: Dictionary = C.get("stall_breaker", {"start": 45.0, "per_sec": 0.05, "max": 4.5})
	var start_t := minf(float(S.get("start", 45.0)), 45.0)
	var over_t := t - start_t
	if over_t <= 0.0:
		return 1.0
	if not _stall_said:
		_stall_said = true
		emit("phase", {"unit": null, "text": String(S.get("text", "The crowd roars! Every hit lands harder.")), "index": 0})
	return minf(maxf(float(S.get("max", 4.5)), 4.0), 1.0 + over_t * maxf(float(S.get("per_sec", 0.05)), 0.05))


## Share of a side's whole team HP left (field + bench), 0..1. Used for the Battle Tower time-up decision.
func team_hp_frac(s: int) -> float:
	var cur := 0.0
	var mx := 0.0
	for u in side[s]:
		if u.ally or u.hidden and u.hp <= 0:
			continue
		cur += maxf(0.0, float(u.hp))
		mx += float(u.max_hp)
	for c in bench[s]:
		cur += maxf(0.0, float(c.cur_hp))
		mx += float(c.hp)
	return cur / maxf(1.0, mx)


## Runs a whole battle at once (bot-vs-bot fights).
func run_to_end(max_steps := 20000) -> void:
	record_events = false
	var n := 0
	while not over and n < max_steps:
		step()
		n += 1


func damage_to_loser() -> int:
	if winner < 0:
		return 0
	var d: int = players[winner].tier
	for u in side[winner]:
		d += u.tier
	return d


func _start() -> void:
	started = true
	base_weather = weather
	_build_hazards()
	emit("weather", {"weather": weather})
	var order := [0, 1]
	if rng.randf() < 0.5:
		order.reverse()
	for s in order:
		for u in side[s].duplicate():
			_start_trait(u)
	for s in order:
		for u in side[s].duplicate():
			if u.hp > 0:
				Abilities.run("start", u, side[s], self, s)
	resolve_deaths()


func _start_trait(u: BattleUnit) -> void:
	for tr in u.trait_parts():
		_start_part(u, tr)
	# Mega Evolution via held Mega Stone (items.json "mega": {for, form})
	if u.src != null and u.src.held != "" and not u.src.is_fused():
		var mg: Dictionary = Rpg.ITEMS.get(u.src.held, {}).get("mega", {})
		if not mg.is_empty() and String(mg.get("for", "")) == u.id and DB.DEFS.has(String(mg.get("form", ""))):
			if u.s == 0 and not auto_ascend:
				u.can_ascend = true
			else:
				u.ascend_t = float(mg.get("delay", 2.5))


func _start_part(u: BattleUnit, tr: Dictionary) -> void:
	match tr.kind:
		"energy_start":
			u.energy = minf(C.energy.max, float(tr.amount))
			emit("ability", {"unit": u, "text": tr.name})
		"ascend":
			var holds: bool = u.src != null and u.src.held == String(tr.get("item", ""))
			if u.s == 0 and holds and not auto_ascend:
				u.can_ascend = true          # the player presses Ascend (M) when they want
			elif u.boss or holds:
				u.ascend_t = float(tr.get("delay", 3.0))
		"barrier_start":
			u.barrier = true
			emit("ability", {"unit": u, "text": tr.name})
		"stage_start":
			var req_w := String(tr.get("weather", ""))
			if req_w == "" or _weather_matches(req_w):
				if req_w != "":
					_w_boost_done[u.uid] = weather
				change_stage(u, tr.stat, int(tr.amount), u)
				_emit_ability(u, String(tr.get("name", u.trait_id)))
		"weather":
			var new_w: String = _norm_weather(String(tr.weather))
			var cur_primal: bool = bool(C.weather.get(weather, {}).get("primal", false))
			var new_primal: bool = bool(C.weather.get(new_w, {}).get("primal", false))
			if cur_primal and not new_primal:
				emit("ability", {"unit": u, "text": "Blocked by %s!" % String(C.weather[weather].name), "ab_kind": "weather"})
			else:
				weather = new_w
				weather_left = -1.0 if new_primal else float(C.get("weather_time", 18.0))
				emit("weather", {"weather": weather, "unit": u})
				emit("ability", {"unit": u, "text": tr.name, "ab_kind": "weather", "weather": weather})
				_on_weather_changed()
		"primal":
			if tr.weather != "" and not enc.get("lock_weather", false):
				weather = _norm_weather(String(tr.weather))
				weather_left = -1.0
				emit("weather", {"weather": weather, "unit": u})
				_on_weather_changed()
			emit("ability", {"unit": u, "text": tr.name})
			match u.trait_id:
				"bulwark":
					u.barrier = true
					u.guard_meter = C.guard.meter
				"first_resonance":
					for a in alive_units(u.s):
						if a.gold:
							buff(a, 1, 1)
				"mirror":
					var foes := alive_units(1 - u.s).filter(func(f): return not f.signature.is_empty())
					if foes.size() > 0:
						foes.sort_custom(func(x, y): return x.atk > y.atk)
						u.signature = foes[0].signature.duplicate()
						emit("ability", {"unit": u, "text": "Mirror: " + u.signature.name})
		"intimidate":
			var foes := alive_units(1 - u.s)
			if foes.size() > 0:
				foes.sort_custom(func(a, b): return a.pos.distance_to(u.pos) < b.pos.distance_to(u.pos))
				change_stage(foes[0], String(tr.get("stat", "atk")), int(tr.get("amount", -1)), u)
				emit("ability", {"unit": u, "text": tr.name})


func _weather_tick() -> void:
	if bool(C.weather.get(weather, {}).get("primal", false)):
		var has_holder := false
		for s2 in 2:
			for uu in side[s2]:
				if uu.hp > 0 and not uu.hidden:
					for tp in uu.trait_parts():
						if tp.get("kind", "") in ["weather", "primal"] and String(tp.get("weather", "")) == weather:
							has_holder = true
							break
		if not has_holder:
			weather = base_weather
			weather_left = -1.0
			emit("weather", {"weather": weather})
	if weather_left > 0:
		weather_left -= tick
		if weather_left <= 0:
			weather_left = -1.0
			weather = base_weather
			emit("weather", {"weather": weather})
	var wd: Dictionary = C.weather[weather]
	if not wd.has("chip"):
		return
	chip_t += tick
	if chip_t >= wd.chip.every:
		chip_t = 0.0
		for u in all_units():
			if u.hp > 0 and not u.types.any(func(ty): return ty in wd.chip.immune):
				var dmg := int(wd.chip.damage)
				if weather_left > 0 and wd.chip.has("frac_timed"):   # ability weather (18 s) bites harder
					dmg = maxi(dmg, int(round(u.max_hp * float(wd.chip.frac_timed))))
				apply_damage(u, dmg, null, {}, false, "weather")


# ------------------------------------------------------------------ arena hazards

## Floor zones from the arena's "hazards" (fractions of the field): "slow" pools drag movement, "vent"s warn, then erupt
## and hurt every critter on them (both sides). Sanctums and a few special places only; wild routes stay clean.
func _build_hazards() -> void:
	zones.clear()
	for h in arena.get("hazards", []):
		var r := Rect2(0, 0, W, H) if bounds.size.x <= 0 else bounds
		zones.append({"kind": String(h.kind), "pos": r.position + Vector2(float(h.get("x", 0.5)) * r.size.x, float(h.get("y", 0.5)) * r.size.y),
			"r": float(h.get("r", 60)), "mult": float(h.get("mult", 1.0)), "period": float(h.get("period", 8.0)),
			"warn": float(h.get("warn", 1.2)), "frac": float(h.get("frac", 0.06)), "t": float(h.get("offset", 0.0)),
			"warned": false, "color": String(h.get("color", "#ff6a2a")), "type": String(h.get("type", "")),
			"count": int(h.get("count", 2)), "spots": []})


func _in_hazard(h: Dictionary, p: Vector2) -> bool:
	var d: Vector2 = p - h.pos
	return d.x * d.x + d.y * d.y * 4.0 <= h.r * h.r   # flat ellipse on the floor (half as tall as wide)


## Movement multiplier at a point (slow pools).
func terrain_mult(p: Vector2) -> float:
	var m := 1.0
	for h in zones:
		if h.kind == "slow" and _in_hazard(h, p):
			m = minf(m, h.mult)
	return m


func _hazard_tick() -> void:
	for h in zones:
		if h.kind != "vent":
			continue
		h.t += tick
		if not h.warned and h.t >= h.period - h.warn:
			h.warned = true
			h.spots = _vent_spots(h)
			for sp in h.spots:
				emit("hazard_warn", {"pos": sp, "r": h.r, "time": h.warn, "color": h.color})
		if h.warned:   # critters the AI drives step out of a glowing vent
			for u in all_units():
				if u.hp <= 0 or is_piloted(u) or u.immobile or u.has_status("root"):
					continue
				for sp in h.spots:
					if _in_hazard_at(sp, h.r * 1.15, u.pos):
						var away: Vector2 = (u.pos - sp)
						away = away.normalized() if away.length() > 1.0 else Vector2(1 if u.s == 0 else -1, 0)
						u.pos += away * DB.TYPES[u.type].speed * 1.2 * tick
						_clamp(u)
		if h.t >= h.period:
			h.t = 0.0
			h.warned = false
			for sp in h.spots:
				emit("hazard_burst", {"pos": sp, "r": h.r, "color": h.color, "type": h.type})
				for u in all_units():
					if u.hp <= 0 or u.spawn > 0 or not _in_hazard_at(sp, h.r, u.pos):
						continue
					if u.state == "guard":   # a raised guard turns the eruption aside; a brace counts as a perfect parry
						emit("guard_hit", {"unit": u})
						if u.braced and not u.brace_caught:
							emit("brace_timing", {"unit": u, "ms": (t - u.brace_t0) * 1000.0})
							u.parries += 1
							if u.rel("parry_heal", 0.0) > 0.0:   # Parry Fossil
								_heal(u, maxi(1, int(u.max_hp * u.rel("parry_heal", 0.0))))
							u.brace_caught = true
						continue
					var m: float = DB.effect(h.type, u.types) if h.type != "" else 1.0
					if m <= 0.0:
						continue
					apply_damage(u, maxi(1, int(round(u.max_hp * h.frac * m))), null, {}, m > 1.0, "hazard")


## Where a vent wave erupts: under one critter (the AI notices and can step off), then the rest spaced across the floor.
func _vent_spots(h: Dictionary) -> Array:
	var r := field_rect().grow(-h.r * 0.8)
	var out: Array = []
	var alive := all_units().filter(func(u): return u.hp > 0)
	if not alive.is_empty():
		var u: BattleUnit = alive[rng.randi() % alive.size()]
		out.append(Vector2(clampf(u.pos.x + rng.randf_range(-20, 20), r.position.x, r.end.x), clampf(u.pos.y + rng.randf_range(-14, 14), r.position.y, r.end.y)))
	for i in int(h.count) - out.size():
		for _try in 10:
			var c := Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y))
			if out.all(func(o): return o.distance_to(c) > h.r * 2.4):
				out.append(c)
				break
	return out


func _in_hazard_at(c: Vector2, rad: float, p: Vector2) -> bool:
	var d: Vector2 = p - c
	return d.x * d.x + d.y * d.y * 4.0 <= rad * rad


# ------------------------------------------------------------------ units

func _update_unit(u: BattleUnit) -> void:
	var dt := tick
	u.hurt = maxf(0.0, u.hurt - dt)
	u.invuln = maxf(0.0, u.invuln - dt)
	u.dodge_cd = maxf(0.0, u.dodge_cd - dt)
	u.guard_cd = maxf(0.0, u.guard_cd - dt)
	u.brace_cd = maxf(0.0, u.brace_cd - dt)
	u.spawn = maxf(0.0, u.spawn - dt)
	u.energy = minf(C.energy.max, u.energy + C.energy.per_second * dt)
	if u.state != "guard":
		var gr: float = C.guard.regen * (float(DB.TRAITS.bulwark.guard_regen) if u.trait_id == "bulwark" else 1.0) * float(u.st().get("guard_regen", 1.0))
		u.guard_meter = minf(C.guard.meter, u.guard_meter + gr * dt)
	if u.landing_guard and u.spawn <= 0:
		u.landing_guard = false
		u.state = "guard"
		u.state_t = float(Rpg.CAP.party.get("landing_guard", 0.6))
		emit("guard_up", {"unit": u})
	if u.src != null and ace_phases.has(u.src) and not _ace_done.has(u.src) and u.phases.is_empty():
		u.phases = [{}] + ace_phases[u.src]   # index 0 = "as it came in"
		u.phase_i = 0
	if u.boss or not u.phases.is_empty():
		_boss_phase(u)
	if u.no_sig:
		u.energy = 0.0
	if u.chorus:
		u.energy = C.energy.max
	if u.sig_every > 0:
		u.sig_t += dt
		if u.sig_t >= u.sig_every:
			u.sig_t = 0.0
			u.energy = C.energy.max
	_tick_statuses(u, dt)
	if u.hp <= 0:
		return
	for k in u.call_cd.keys():
		u.call_cd[k] = maxf(0.0, float(u.call_cd[k]) - dt)
	if u.ascend_t > 0:
		u.ascend_t -= dt
		if u.ascend_t <= 0:
			_ascend(u)
	var rg := u.trait_part("regen")
	if not rg.is_empty() and u.hp < u.max_hp:
		var rg_w: String = String(rg.get("weather", ""))
		var w_ok: bool = rg_w == "" or weather == rg_w or (rg_w == "rain" and weather == "primordial_sea") or (rg_w == "sun" and weather == "desolate_land")
		if w_ok:
			u.regen_t += dt
			if u.regen_t >= float(rg.every):
				u.regen_t = 0.0
				var ramt := maxi(int(rg.amount), int(round(u.max_hp * 0.06)))
				u.hp = mini(u.max_hp, u.hp + ramt)
				emit("heal", {"unit": u, "amount": ramt, "text": String(rg.get("name", ""))})
				emit("ability", {"unit": u, "text": String(rg.get("name", "Regenerator"))})
	var ps := u.trait_part("periodic_stage")
	if not ps.is_empty():
		u.regen_t += dt
		if u.regen_t >= float(ps.get("every", 4.5)):
			u.regen_t = 0.0
			change_stage(u, String(ps.get("stat", "spd")), int(ps.get("stages", 1)), u)
			emit("ability", {"unit": u, "text": ps.name})
	if u.rel("regen", 0.0) > 0.0 and u.hp < u.max_hp:   # Amber Core
		u.relic_t += dt
		if u.relic_t >= float(C.get("relic_regen_every", 4.0)):
			u.relic_t = 0.0
			_heal(u, maxi(1, int(u.max_hp * u.rel("regen", 0.0))))
	var tr := u.trait_part("last_stand")
	if not tr.is_empty() and not u.last_stand_used and u.hp <= u.max_hp * float(tr.below):
		u.last_stand_used = true
		change_stage(u, tr.stat, int(tr.amount), u)
		emit("ability", {"unit": u, "text": tr.name})
	u.moving = false
	match u.state:
		"tethered", "clash":
			return
		"dodge":
			u.pos += u.dash_v * dt
			u.state_t -= dt
			if u.state_t <= 0:
				u.state = "move"
			_separate(u)
			_clamp(u)
			return
		"guard", "stun", "recover":
			u.state_t -= dt
			if u.state_t <= 0:
				u.state = "move"
				if u.braced:
					_end_brace(u)
			if u.state != "move":
				_separate(u)
				_clamp(u)
				return
		"windup":
			u.state_t -= dt
			if u.target and u.target.hp > 0:
				u.face = 1 if u.target.pos.x >= u.pos.x else -1
			_separate(u)
			_clamp(u)
			if u.state_t <= 0:
				_release(u)
			return
		"lunge":
			u.state_t -= dt
			_separate(u)
			_clamp(u)
			if u.state_t <= 0:
				_finish_attack(u)
			return
		"dash":
			_update_dash(u, dt)
			return
	# --- move state
	if u.spawn > 0 or u.has_status("sleep") or u.has_status("freeze"):
		_separate(u)
		_clamp(u)
		return
	if is_piloted(u):
		_pilot(u, dt)
		return
	if u.s == 0 and retreat_t > 0 and not u.has_status("root"):
		u.pos.x -= DB.TYPES[u.type].speed * 1.2 * dt
		u.moving = true
		u.face = -1
		_separate(u)
		_clamp(u)
		return
	if wild and u.s == 1 and _try_flee(u, dt):
		return
	# step out of incoming lightning marks / ground strikes (needs a free moment, like a dodge)
	if not u.immobile and not u.has_status("root"):
		for m in marks:
			if (m.side < 0 or m.side == u.s) and u.pos.distance_to(m.pos) < float(m.radius) + 8.0 and m.t < 0.9:
				var away: Vector2 = (u.pos - m.pos).normalized()
				if away == Vector2.ZERO:
					away = Vector2(0, 1)
				u.pos += away * DB.TYPES[u.type].speed * 1.6 * dt
				u.moving = true
				_clamp(u)
				return
	u.retarget -= dt
	if u.target == null or u.target.hp <= 0 or u.retarget <= 0:
		u.target = pick_target(u)
		u.retarget = C.unit.retarget
	var tg := u.target
	if tg == null:
		return
	var to := tg.pos - u.pos
	var d := maxf(0.001, to.length())
	var dir := to / d
	var spd: float = DB.TYPES[u.type].speed * u.stage_mult("spd") * _spe_mult(u) * _side_has_trait(1 - u.s, "undertow", float(DB.TRAITS.undertow.enemy_speed)) * u.rel("speed", 1.0)
	if not zones.is_empty():
		spd *= terrain_mult(u.pos)
	if u.boss:
		spd *= 0.6
	spd *= float(u.st().approach)
	if u.style == u.pref_style:
		u.style_time += dt
	for sp in u.style_points:
		if float(u.hp) <= float(u.max_hp) * float(sp[0]) and u.style != sp[1]:
			set_style(u, sp[1])
	if u.has_status("fear"):
		if not u.has_status("root"):
			u.pos -= dir * spd * C.statuses.fear.flee_speed * dt
			u.moving = true
		u.face = -1 if to.x >= 0 else 1
		_separate(u)
		_clamp(u)
		return
	u.face = 1 if to.x >= 0 else -1
	if dojo in ["still", "repeat"] and u.s == 1:   # Training Dojo dummy
		if dojo == "repeat" and not dojo_move.is_empty():
			var dojo_body := 82.0 * clampf((u.size + tg.size) * 0.5, 0.80, 1.35) + 12.0
			var rr: float = maxf(dojo_body, float(dojo_move.range) * (1.0 if dojo_move.kind in ["melee", "dash"] else float(u.st().range)))
			_dojo_timer = maxf(0.0, _dojo_timer - dt)
			if d > rr:
				u.pos += dir * spd * dt
				u.moving = true
			elif _dojo_timer <= 0.0:
				_dojo_timer = dojo_interval
				u.energy = float(C.energy.max)
				_begin_attack(u, dojo_move)
		_separate(u)
		_clamp(u)
		return
	var mv := _choose_move(u, d)
	var min_body := 82.0 * clampf((u.size + u.target.size) * 0.5, 0.80, 1.35)
	var rng_needed: float = mv.range
	if mv.kind == "melee":
		rng_needed = maxf(rng_needed, min_body + 24.0)
	elif mv.kind != "dash":
		rng_needed *= float(u.st().range)
	if u.st().get("retreat", false) and not (mv.kind in ["melee", "dash"]) and d < rng_needed * 0.6 and not u.has_status("root") and not u.immobile:
		u.pos -= dir * spd * 0.8 * dt
		u.moving = true
	if u.immobile:
		rng_needed = 9999.0
	# Crisp PB Ranked footsies: brief disengage while on cooldown, then dart straight back in to strike
	var want_orbit: bool = (mv.kind == "melee" and u.cd > 0.35 and not u.has_status("root") and not u.immobile)
	if want_orbit:
		var orbit_d := min_body + 28.0
		if d < orbit_d:
			u.pos -= dir * spd * 0.80 * dt
		elif d > orbit_d + 36.0:
			u.pos += dir * spd * 0.75 * dt
		u.strafe += dt
		var orbit_dir := 1.0 if (u.uid % 2 == 0) else -1.0
		u.pos += Vector2(-dir.y, dir.x) * (spd * 0.70 * orbit_dir) * dt
		u.moving = true
		u.cd -= dt
	elif d > rng_needed:
		if not u.has_status("root") and not u.immobile:
			u.pos += dir * spd * dt
			u.moving = true
		u.cd = maxf(0.0, u.cd - dt)
	else:
		# Active circling & spacing when in range
		if not u.has_status("root") and not u.immobile:
			if d < min_body + 8.0:
				u.pos -= dir * spd * 1.0 * dt
				u.moving = true
			u.strafe += dt
			var strafe_k := 0.85 if mv.kind == "melee" else 1.0
			var w: float = sin(u.strafe * C.unit.strafe_freq) * C.unit.strafe_speed * strafe_k
			u.pos += Vector2(-dir.y, dir.x) * w * dt
			if absf(w) > 12.0:
				u.moving = true
		u.cd -= dt
		if u.cd <= 0 and u.atk > 0:
			if u.has_status("shock") and rng.randf() < C.statuses.shock.stall_chance:
				u.cd = C.statuses.shock.stall_time
				emit("stall", {"unit": u})
			else:
				_begin_attack(u, mv)
	_separate(u)
	_clamp(u)


## Trainer calls a move for the side's lead critter (keys 1-4, like the reference arena). Energy moves still need a full meter.
func call_move(s: int, mv: Dictionary) -> bool:
	var us := alive_units(s)
	if us.is_empty() or mv.is_empty():
		return false
	var u: BattleUnit = us[0]
	if mv.has("energy") and u.energy < float(mv.energy):
		return false
	if float(u.call_cd.get(mv.name, 0.0)) > 0 or move_locked(u, mv):
		return false
	u.called = mv
	u.call_cd[mv.name] = call_cooldown(mv)
	emit("callout", {"side": s, "text": String(mv.name) + "!", "signature": mv == u.signature})
	return true


## How long before a called move can be called again (shown as the refill on its move card).
func call_cooldown(mv: Dictionary) -> float:
	return clampf(2.0 + float(mv.get("power", 1.0)) * 2.5 + (2.0 if mv.has("energy") else 0.0), 2.5, 9.0)


## Trainer presses Ascend (M) for a critter holding its ascension item. Once per battle.
func request_ascend(s: int) -> bool:
	for u in alive_units(s):
		if u.can_ascend:
			u.can_ascend = false
			_ascend(u)
			return true
	return false


func _choose_move(u: BattleUnit, dist: float) -> Dictionary:
	if not u.called.is_empty():
		var cm: Dictionary = u.called
		if cm.get("kind", "") in ["self", "wall", "wave", "bloom", "marks", "lanterns", "chorus"] or dist <= float(cm.get("range", 60)) * 1.15 or cm.get("kind", "") in ["projectile", "proj", "beam", "bolt", "spray"]:
			return cm
		return cm   # keep closing in until it reaches

	if not u.signature.is_empty() and u.energy >= float(u.signature.get("energy", 100)):
		if u.signature.kind in ["self", "wall", "wave", "bloom"] or dist <= float(u.signature.range) * 1.15:
			return u.signature
	var pick: Dictionary = u.basic
	if not u.coverage.is_empty() and u.target:
		var cov_pow := float(u.coverage.get("power", 1.0))
		if cov_pow > 0.0:
			if DB.effect(u.coverage.type, u.target.types) > DB.effect(u.basic.type, u.target.types):
				pick = u.coverage
			elif u.st().get("prefer_ranged", false) and u.basic.kind in ["melee", "dash"] and not (u.coverage.kind in ["melee", "dash"]):
				pick = u.coverage
	# Immunity stalemate breaker: never spam a move the target is 0x immune to (e.g. Electric vs Ground)
	if u.target and float(pick.get("power", 1.0)) > 0.0 and DB.effect(String(pick.get("type", "Normal")), u.target.types) <= 0.0:
		if not u.coverage.is_empty() and float(u.coverage.get("power", 1.0)) > 0.0 and DB.effect(String(u.coverage.get("type", "Normal")), u.target.types) > 0.0:
			return u.coverage
		return {"name": "Struggle", "type": "Normal", "kind": "melee", "power": 0.85, "range": 72, "windup": 0.24, "recover": 0.30, "lunge": 0.22, "impact": 0.1, "fx": "normal", "vfx": "dust", "sfx": "slam", "pose": "strike"}
	return pick


## Authoritative playable arena rectangle — no fighter may ever cross outside these lines.
func play_rect() -> Rect2:
	if shrink_on:
		var r := field_rect()
		return Rect2(r.position.x + 32.0, r.position.y + 44.0, maxf(180.0, r.size.x - 64.0), maxf(140.0, r.size.y - 68.0))
	if bounds.size.x > 0:
		return Rect2(bounds.position.x + 32.0, bounds.position.y + 44.0, maxf(180.0, bounds.size.x - 64.0), maxf(140.0, bounds.size.y - 68.0))
	if W >= 1100.0:
		# Wide 1360x748 PB Ranked adventure arena: strictly inside visible stadium floor, clear of HUD & move dock!
		return Rect2(115.0, 175.0, W - 230.0, H - 305.0)
	var a: Dictionary = C.arena
	return Rect2(float(a.margin_x) + 16.0, float(a.margin_top) + 16.0, W - (float(a.margin_x) + 16.0) * 2.0, H - float(a.margin_top) - float(a.margin_bottom) - 32.0)


func _separate(u: BattleUnit) -> void:
	# Wall-aware body separation: prevents sprite overlap AND prevents corner-pinning against arena boundaries.
	var pr := play_rect()
	var center := pr.get_center()
	for s_idx in 2:
		var is_foe: bool = (s_idx != u.s)
		for o in side[s_idx]:
			if o == u or o.hp <= 0 or o.hidden:
				continue
			var base_sep: float = 82.0 if is_foe else float(C.unit.separation)
			var sep: float = base_sep * clampf((u.size + o.size) * 0.5, 0.85 if is_foe else 0.72, 1.45)
			var e: Vector2 = u.pos - o.pos
			var ed: float = e.length()
			if ed < 0.01:
				var fallback := (center - u.pos)
				if fallback.length() < 1.0:
					fallback = Vector2(-1.0 if u.s == 0 else 1.0, 0.25 if (u.uid % 2 == 0) else -0.25)
				fallback = fallback.normalized()
				u.pos += fallback * (sep * 0.52)
				o.pos -= fallback * (sep * 0.48)
				_clamp(u)
				_clamp(o)
			elif ed < sep:
				var push_dir := e / ed
				# If pushing u straight into a boundary wall, deflect tangentially / inward so fighters slide instead of pinning!
				var near_x := (u.pos.x <= pr.position.x + 12.0 and push_dir.x < 0.0) or (u.pos.x >= pr.end.x - 12.0 and push_dir.x > 0.0)
				var near_y := (u.pos.y <= pr.position.y + 12.0 and push_dir.y < 0.0) or (u.pos.y >= pr.end.y - 12.0 and push_dir.y > 0.0)
				if near_x or near_y:
					var inward := (center - u.pos).normalized()
					push_dir = (push_dir + inward * 0.85).normalized()
				var push_k: float = 0.88 if is_foe else float(C.unit.separation_push)
				var delta_v := push_dir * (sep - ed) * push_k
				var u_share := 0.35 if (is_foe and is_piloted(u)) else (0.55 if is_foe else 1.0)
				u.pos += delta_v * u_share
				_clamp(u)
				if is_foe and not o.immobile and not o.has_status("root"):
					o.pos -= delta_v * (1.0 - u_share)
					_clamp(o)


func _clamp(u: BattleUnit) -> void:
	var pr := play_rect()
	u.pos.x = clampf(u.pos.x, pr.position.x, pr.end.x)
	u.pos.y = clampf(u.pos.y, pr.position.y, pr.end.y)


func pick_target(u: BattleUnit) -> BattleUnit:
	var foes := alive_units(1 - u.s).filter(func(e): return not e.hidden and e.state != "tethered")
	if foes.is_empty():
		return null
	if u.s == 0 and focus_t > 0 and focus_unit and focus_unit.hp > 0 and focus_unit in foes:
		return focus_unit
	if u.forced and rng.randf() < float(C.primal.forced_misfire):
		var mates := alive_units(u.s).filter(func(m): return m != u)
		if mates.size() > 0:
			emit("misfire", {"unit": u})
			return DB.pick(mates, rng)
	if u.has_status("daze") and rng.randf() < C.statuses.daze.random_target:
		return DB.pick(foes, rng)
	var tn := foes.filter(func(e): return e.taunt)
	var pool: Array = tn if tn.size() > 0 else foes
	var best: BattleUnit = null
	var bd := 1e9
	for e in pool:
		var d: float = e.pos.distance_to(u.pos) + (-30.0 if e == u.target else 0.0)
		if d < bd:
			bd = d
			best = e
	return best


func _interval(u: BattleUnit) -> float:
	var iv: float = DB.RULES.attack_interval * (0.5 if u.frenzy else 1.0)
	if u.has_status("shock"):
		iv *= C.statuses.shock.interval_mult
	iv /= u.stage_mult("spd") * _spe_mult(u)
	iv *= u.iv_mult
	iv *= float(u.st().interval)
	if u.type == "Electric":
		iv *= _side_has_trait(u.s, "overcast", float(DB.TRAITS.overcast.electric_speed))
	return iv * (1.0 - C.unit.cooldown_jitter + rng.randf() * 2.0 * C.unit.cooldown_jitter)


# ------------------------------------------------------------------ attacks

func _begin_attack(u: BattleUnit, mv: Dictionary) -> void:
	if not u.called.is_empty() and mv == u.called:
		u.called = {}
	u.cur_move = mv
	u.state = "windup"
	u.state_t = float(mv.windup)
	var sig: bool = mv.has("energy")
	if sig:
		u.energy -= float(mv.energy)
	emit("windup", {"unit": u, "move": mv, "signature": sig})
	if sig or rng.randf() < C.unit.get("callout_chance", 0.35):
		emit("callout", {"unit": u, "side": u.s, "text": mv.name + "!", "signature": sig})


func _release(u: BattleUnit) -> void:
	var mv := u.cur_move
	var tg := u.target
	u.cd = _interval(u) * u.rel("cooldown", 1.0)
	if not (mv.kind in ["self", "wall", "wave", "bloom"]) and (tg == null or tg.hp <= 0):
		u.state = "recover"
		u.state_t = float(mv.recover)
		return
	if clash.is_empty() and is_beam(mv) and tg and tg.s != u.s and tg.state == "windup" and tg.target == u and is_beam(tg.cur_move):
		_start_clash(u, tg, mv, tg.cur_move)
		return
	emit("release", {"unit": u, "move": mv, "target": tg})
	match mv.kind:
		"projectile", "proj":
			_spawn_projectile(u, tg, mv, 0.0)
			_recover(u)
		"beam":
			var dodged_b := react(tg, u, "bolt")
			var bfrom := u.pos + Vector2(u.face * 16, -20)
			var bto := tg.pos + Vector2(0, -18)
			emit("beam", {"unit": u, "target": tg, "from": bfrom, "to": bto, "miss": dodged_b, "move": mv})
			if dodged_b:
				emit("miss", {"pos": tg.pos})
			else:
				land(u, tg, mv)
			_recover(u)
		"spray":
			var n := int(mv.get("count", mv.get("shots", 3)))
			var spread: float = mv.get("spread", 0.3)
			for i in n:
				var off := (i - (n - 1) / 2.0) * (spread / maxf(1, n - 1) * 2.0)
				_spawn_projectile(u, tg, mv, off)
			_recover(u)
		"bolt":
			var dodged := react(tg, u, "bolt")
			emit("bolt", {"unit": u, "target": tg, "from": u.pos + Vector2(u.face * 10, -22), "to": tg.pos + Vector2(0, -16), "miss": dodged, "move": mv})
			if dodged:
				emit("miss", {"pos": tg.pos})
			else:
				land(u, tg, mv)
				if int(mv.get("chain", 0)) > 0:
					var others := alive_units(tg.s).filter(func(o): return o != tg)
					if others.size() > 0:
						others.sort_custom(func(a, b): return a.pos.distance_to(tg.pos) < b.pos.distance_to(tg.pos))
						var o2: BattleUnit = others[0]
						emit("bolt", {"unit": u, "target": o2, "from": tg.pos + Vector2(0, -16), "to": o2.pos + Vector2(0, -16), "miss": false, "move": mv})
						land(u, o2, mv, 0.5)
			_recover(u)
		"pulse":
			var at := tg.pos
			react(tg, u, "pulse")
			var r: float = mv.get("radius", 26)
			emit("pulse_warn", {"pos": at, "radius": r, "move": mv, "unit": u})
			pend.append({"t": float(mv.get("delay", 0.35)), "fn": func():
				emit("pulse", {"pos": at, "radius": r, "move": mv, "unit": u})
				var any := false
				for e in alive_units(1 - u.s):
					if e.pos.distance_to(at) < r and e.invuln <= 0:
						land(u, e, mv)
						any = true
				if not any:
					emit("miss", {"pos": at})})
			_recover(u)
		"melee":
			_start_lunge(u, tg, mv)
		"dash":
			if _try_clash(u, tg):
				return
			react(tg, u, "dash")
			u.state = "dash"
			u.state_t = 0.6
			u.dash_hit = false
			u.dash_v = (tg.pos - u.pos).normalized() * float(mv.get("dash_speed", 500))
		"nova":
			var r2: float = mv.get("radius", 80)
			emit("nova", {"unit": u, "radius": r2, "move": mv})
			pend.append({"t": 0.15, "fn": func():
				if u.hp <= 0:
					return
				for e in alive_units(1 - u.s):
					if e.pos.distance_to(u.pos) < r2 + 10 and e.invuln <= 0:
						land(u, e, mv)})
			_recover(u)
		"line", "lanterns", "marks", "wall", "wave", "chorus", "bloom":
			_release_special(u, tg, mv)
			_recover(u)
		"self":
			if mv.has("stage"):
				_apply_stage(u, u, mv.stage)
			if mv.has("buff"):
				change_stage(u, String(mv.buff.stat), int(mv.buff.get("stages", 1)), u)
			if float(mv.get("heal", 0.0)) > 0.0:
				var h := maxi(1, int(round(u.max_hp * float(mv.heal))))
				u.hp = mini(u.max_hp, u.hp + h)
				emit("heal", {"unit": u, "amount": h, "text": String(mv.get("name", "Heal"))})
			if mv.has("weather"):
				var new_w := _norm_weather(String(mv.weather))
				if not bool(C.weather.get(weather, {}).get("primal", false)) and C.weather.has(new_w):
					weather = new_w
					weather_left = float(C.get("weather_time", 18.0))
					emit("weather", {"weather": weather, "unit": u})
					emit("ability", {"unit": u, "text": String(mv.get("name", new_w)), "ab_kind": "weather", "weather": weather})
					_on_weather_changed()
			if mv.has("hazard"):
				var hk := String(mv.hazard)
				var es := 1 - u.s
				if not (hk in entry_hazards[es]):
					entry_hazards[es].append(hk)
					emit("hazard_set", {"side": es, "kind": hk, "unit": u})
			if mv.get("barrier", false):
				give_barrier(u)
			if mv.get("refill_guard", false):
				u.guard_meter = C.guard.meter
			emit("self_buff", {"unit": u, "move": mv})
			_recover(u)


func _recover(u: BattleUnit) -> void:
	u.state = "recover"
	u.state_t = float(u.cur_move.recover)


func _start_lunge(u: BattleUnit, tg: BattleUnit, mv: Dictionary) -> void:
	if _try_clash(u, tg):
		return
	u.state = "lunge"
	u.lunge_len = clampf(float(mv.get("lunge", 0.24)), 0.10, 0.65)
	u.state_t = u.lunge_len + 0.05
	u.lunge_to = tg.pos
	var dodged := react(tg, u, "melee")
	var hits := int(mv.get("hits", 1))
	for i in hits:
		pend.append({"t": float(mv.get("impact", 0.1)) + i * 0.13, "fn": func():
			if u.hp <= 0 or tg.hp <= 0:
				return
			if dodged or tg.invuln > 0 or tg.pos.distance_to(u.pos) > maxf(float(mv.range), 145.0) + 45.0:
				emit("miss", {"pos": tg.pos})
				return
			emit("impact", {"unit": u, "target": tg, "move": mv})
			land(u, tg, mv)
			# Crisp PB Ranked melee rebound so fighters spring back into dynamic footsies spacing
			var away := u.pos - tg.pos
			if away.length() > 0.1 and not u.immobile and not u.has_status("root"):
				u.pos += away.normalized() * 34.0
				_clamp(u)})


func _finish_attack(u: BattleUnit) -> void:
	u.state = "recover"
	u.state_t = float(u.cur_move.get("recover", 0.2))


func _update_dash(u: BattleUnit, dt: float) -> void:
	var mv := u.cur_move
	var tg := u.target
	u.state_t -= dt
	u.moving = true
	u.pos += u.dash_v * dt
	_clamp(u)
	if tg and tg.hp > 0 and not u.dash_hit:
		if tg.state == "dash" and tg.target == u and tg.pos.distance_to(u.pos) < 105:
			_clash_melee(u, tg)
			return
		if tg.pos.distance_to(u.pos) < 102:
			u.dash_hit = true
			if tg.invuln > 0:
				emit("miss", {"pos": tg.pos})
			else:
				emit("impact", {"unit": u, "target": tg, "move": mv})
				land(u, tg, mv)
			var away := u.pos - tg.pos
			if away.length() > 0.1:
				u.pos += away.normalized() * 34.0
			_separate(u)
			_clamp(u)
			u.state_t = minf(u.state_t, 0.04)
	if u.state_t <= 0:
		u.dash_v = Vector2.ZERO
		_separate(u)
		_clamp(u)
		_finish_attack(u)


## Two melee attacks released at the same moment collide: no damage, both knocked back, freeze-frame.
func _try_clash(u: BattleUnit, tg: BattleUnit) -> bool:
	if t - _last_clash_t < 3.5:
		return false
	if tg.target != u or tg.cur_move.is_empty():
		return false
	if not (tg.cur_move.kind in ["melee", "dash"]):
		return false
	var w: float = C.clash.melee_window
	var in_window := (tg.state == "windup" and tg.state_t <= w) or (tg.state == "lunge" and tg.lunge_len - tg.state_t + 0.05 <= w) or tg.state == "dash"
	if not in_window:
		return false
	_last_clash_t = t
	_clash_melee(u, tg)
	return true


func _clash_melee(a: BattleUnit, b: BattleUnit) -> void:
	var mid := (a.pos + b.pos) / 2.0
	var dir := (b.pos - a.pos).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2(1, 0)
	a.pos -= dir * C.clash.knockback
	b.pos += dir * C.clash.knockback
	for x in [a, b]:
		x.state = "recover"
		x.state_t = 0.35
		x.dash_v = Vector2.ZERO
		x.cd = maxf(x.cd, 0.4)
		_clamp(x)
	hitstop = maxf(hitstop, C.clash.hitstop)
	for x in [a, b]:
		if x.src and x.s == 0:
			x.src.feats.clashes = int(x.src.feats.get("clashes", 0)) + 1
	emit("clash", {"pos": mid + Vector2(0, -16), "a": a, "b": b, "melee": true})


func _spawn_projectile(u: BattleUnit, tg: BattleUnit, mv: Dictionary, angle_off: float) -> void:
	var start := u.pos + Vector2(u.face * 16, -16)
	var aim := (tg.pos + Vector2(0, -14) - start).rotated(angle_off)
	var p := {
		"side": u.s, "src": u, "target": tg, "move": mv, "fx": mv.fx, "type": mv.type,
		"pos": start, "dest": start + aim, "speed": float(mv.get("speed", 330)),
		"homing": mv.get("homing", false), "spray": mv.kind == "spray", "big": false,
		"reacted": false, "done": false, "spin": 0.0, "fixed": -1,
	}
	if p.spray:
		p.dest = start + aim.normalized() * float(mv.range) * 1.4
	projectiles.append(p)
	emit("projectile", {"proj": p})


## Ability shots (Cinderkit, Wisplet, Magmaroo...): always home in and always land.
func zap(target_side: int, amount: int, src: BattleUnit, target: BattleUnit = null) -> void:
	var foes := alive_units(target_side)
	if foes.is_empty():
		return
	var tg: BattleUnit = target if target and target.hp > 0 else DB.pick(foes, rng)
	var fxk: String = DB.MOVES[DB.TYPES[src.type].basic].fx
	if fxk in ["bolt", "slam", "claw"]:
		fxk = "spark" if fxk == "bolt" else ("pulse" if src.type == "Rock" else "shade")
	var p := {
		"side": src.s, "src": src, "target": tg, "move": {}, "fx": fxk, "type": src.type,
		"pos": src.pos + Vector2(0, -14), "dest": tg.pos + Vector2(0, -14), "speed": 380.0,
		"homing": true, "spray": false, "big": true, "reacted": true, "done": false, "spin": 0.0, "fixed": amount,
	}
	projectiles.append(p)
	emit("ability", {"unit": src, "text": src.name + "!"})
	emit("projectile", {"proj": p})


func nova(src: BattleUnit, amount: int) -> void:
	emit("nova", {"unit": src, "radius": W, "move": {"fx": "fireball", "type": src.type}, "ability": true})
	emit("ability", {"unit": src, "text": src.name + "!"})
	pend.append({"t": 0.25, "fn": func():
		for e in side[1 - src.s].duplicate():
			apply_damage(e, amount, null, {}, false, "ability")})


func _update_projectiles() -> void:
	var dt := tick
	for p in projectiles:
		if p.done:
			continue
		var tg: BattleUnit = p.target
		var eclipse_blocks: bool = (not bool(p.big)) and _side_has_trait(1 - int(p.side), "eclipse", 0.0) == 0.0
		if p.homing and not eclipse_blocks and tg.hp > 0 and (p.big or tg.pos.distance_to(p.pos) > 70):
			p.dest = tg.pos + Vector2(0, -14)
		var to: Vector2 = p.dest - p.pos
		var d := to.length()
		var mvd: float = p.speed * dt
		p.spin += dt * 14.0
		# dodge/guard reaction when the shot is about to arrive
		if not p.reacted and tg.hp > 0 and tg.pos.distance_to(p.pos) / p.speed < C.dodge.react_time:
			p.reacted = true
			react(tg, p.src, "projectile")
		# hit test: spray shots hit any enemy, others only their target
		var hit_unit: BattleUnit = null
		if p.spray:
			for e in alive_units(1 - p.side):
				if e.pos.distance_to(p.pos - Vector2(0, -14)) < 18:
					hit_unit = e
					break
		elif tg.hp > 0 and (tg.pos + Vector2(0, -14)).distance_to(p.pos) < 18:
			hit_unit = tg
		if hit_unit:
			p.done = true
			if hit_unit.invuln > 0 and not p.big:
				emit("miss", {"pos": hit_unit.pos})
			elif p.fixed >= 0:
				apply_damage(hit_unit, p.fixed, null, {}, false, "ability", p.fx)
			else:
				land(p.src, hit_unit, p.move)
				var aoe_r := float(p.move.get("aoe", 0.0)) if p.move is Dictionary else 0.0
				if aoe_r > 0.0:
					emit("pulse", {"pos": hit_unit.pos, "radius": aoe_r, "move": p.move, "unit": p.src})
					for e2 in alive_units(1 - p.side):
						if e2 != hit_unit and e2.hp > 0 and e2.invuln <= 0 and e2.pos.distance_to(hit_unit.pos) <= aoe_r:
							land(p.src, e2, p.move, 0.75)
			continue
		if d <= mvd:
			p.done = true
			if p.big and tg.hp > 0:
				apply_damage(tg, p.fixed, null, {}, false, "ability", p.fx)
			else:
				emit("miss", {"pos": p.dest})
			continue
		p.pos += to / d * mvd
		var wl = walls[1 - p.side]
		if wl != null and absf(p.pos.x - float(wl.x)) < 10.0 and not p.big:
			p.done = true
			emit("wall_block", {"pos": p.pos})
	# projectile clashes: shots from opposite sides that meet cancel out
	var live := projectiles.filter(func(p): return not p.done and not p.big)
	var r: float = C.clash.projectile_radius
	for i in live.size():
		var a: Dictionary = live[i]
		if a.done:
			continue
		for j in range(i + 1, live.size()):
			var b: Dictionary = live[j]
			if b.done or a.side == b.side:
				continue
			if a.pos.distance_to(b.pos) < r:
				a.done = true
				b.done = true
				hitstop = maxf(hitstop, C.clash.projectile_hitstop)
				emit("clash", {"pos": (a.pos + b.pos) / 2.0, "melee": false, "fx_a": a.fx, "fx_b": b.fx})
				break
	projectiles = projectiles.filter(func(p): return not p.done)


# ------------------------------------------------------------------ defence

## A critter sees an attack coming: maybe dodge (sidestep with i-frames) or raise its guard.
## Returns true if it dodged.
func react(t: BattleUnit, src: BattleUnit, kind: String) -> bool:
	if t == null or t.hp <= 0 or not t.can_act():
		return false
	if is_piloted(t):   # the player dodges and braces by hand
		return false
	var dodge_ch: float = DB.TYPES[t.type].dodge + t.stages.spd * C.dodge.speed_stage_bonus
	var wd: Dictionary = C.weather[weather]
	if wd.has("dodge"):
		dodge_ch += wd.dodge.get(t.type, 0.0)
	for dtr in t.trait_parts():
		if dtr.has("dodge_bonus"):
			var dw := String(dtr.get("weather", ""))
			if dw == "" or _weather_matches(dw):
				dodge_ch += float(dtr.dodge_bonus)
	if t.trait_id != "eclipse" and _side_has_trait(t.s, "eclipse", 0.0) == 0.0:
		dodge_ch += float(DB.TRAITS.eclipse.get("dodge_bonus", 0.2))
	if t.has_status("root"):
		dodge_ch = 0.0
	if weather in ["rain", "primordial_sea"] and src != null:
		var m_nm: String = String(src.called.get("name", "")) if not src.called.is_empty() else String(src.signature.get("name", ""))
		if m_nm in ["Thunder", "Hurricane"]:
			dodge_ch = 0.0
	dodge_ch = minf(0.85, dodge_ch * float(t.st().dodge))
	if t.dodge_cd <= 0 and rng.randf() < dodge_ch and t.energy >= float(t.st().get("dodge_cost", 0)):
		t.energy -= float(t.st().get("dodge_cost", 0))
		var away := (t.pos - src.pos).normalized()
		if away == Vector2.ZERO:
			away = Vector2(1, 0)
		var sg := 1.0 if rng.randf() < 0.5 else -1.0
		t.state = "dodge"
		t.state_t = C.dodge.time
		t.invuln = C.dodge.invulnerable
		t.dodge_cd = C.dodge.cooldown
		t.dash_v = (Vector2(-away.y, away.x) * sg + away * 0.35).normalized() * C.dodge.speed
		if t.src and t.s == 0:
			t.src.feats.dodges = int(t.src.feats.get("dodges", 0)) + 1
		emit("dodge", {"unit": t, "kind": kind})
		return true
	var gch: float = C.guard.chance[t.type] + (C.guard.keyword_bonus if t.taunt else 0.0)
	if t.guard_chance >= 0:
		gch = t.guard_chance
	gch = minf(0.9, gch * float(t.st().guard))
	if t.guard_cd <= 0 and t.guard_meter > C.guard.cost_base and rng.randf() < gch:
		t.state = "guard"
		t.state_t = C.guard.time
		t.guard_cd = C.guard.cooldown
		t.face = 1 if src.pos.x >= t.pos.x else -1
		emit("guard_up", {"unit": t})
	return false


# ------------------------------------------------------------------ manual mode

## The lead critter of side 0 is steered by the player in Manual mode.
func is_piloted(u: BattleUnit) -> bool:
	if not manual or u == null or u.s != 0 or u.ally or u.hidden:
		return false
	var us := alive_units(0).filter(func(x): return not x.ally)
	return not us.is_empty() and us[0] == u


## True when the move can be used on the target from here (cards glow when ready AND in range).
func in_range(u: BattleUnit, mv: Dictionary, tg: BattleUnit = null) -> bool:
	if mv.is_empty():
		return false
	if String(mv.get("kind", "")) in ["self", "wall", "wave", "bloom", "marks", "lanterns", "chorus"]:
		return true
	if tg == null:
		tg = u.target if u.target and u.target.hp > 0 else pick_target(u)
	if tg == null:
		return false
	var r: float = float(mv.get("range", 60))
	if String(mv.get("kind", "")) == "melee":
		r = maxf(r, 160.0)
	elif String(mv.get("kind", "")) != "dash":
		r *= float(u.st().range)
	return u.pos.distance_to(tg.pos) <= r * float(C.manual.range_slack)


func _pilot(u: BattleUnit, dt: float) -> void:
	u.retarget -= dt
	if u.target == null or u.target.hp <= 0 or u.retarget <= 0:
		u.target = pick_target(u)
		u.retarget = C.unit.retarget
	var spd: float = DB.TYPES[u.type].speed * u.stage_mult("spd") * _spe_mult(u) * float(C.manual.steer_speed)
	if not zones.is_empty():
		spd *= terrain_mult(u.pos)
	if u.has_status("shock"):
		spd *= 0.5
	if steer.length() > 0.05 and not u.has_status("root") and not u.immobile:
		u.pos += steer.limit_length(1.0) * spd * dt
		u.moving = true
		if absf(steer.x) > 0.05:
			u.face = 1 if steer.x > 0 else -1
	elif not u.called.is_empty() and u.target and not in_range(u, u.called) and not u.has_status("root") and not u.immobile:
		# If player tapped a move slightly out of range without steering, auto-close into strike range cleanly!
		var to_tg := u.target.pos - u.pos
		if to_tg.length() > 1.0:
			u.pos += to_tg.normalized() * spd * dt
			u.moving = true
			u.face = 1 if to_tg.x >= 0 else -1
	elif u.target:
		u.face = 1 if u.target.pos.x >= u.pos.x else -1
	if not u.called.is_empty() and u.target and u.atk > 0 and in_range(u, u.called):
		if u.has_status("shock") and rng.randf() < C.statuses.shock.stall_chance:
			u.called = {}
			emit("stall", {"unit": u})
		else:
			u.face = 1 if u.target.pos.x >= u.pos.x else -1
			_begin_attack(u, u.called)
	_separate(u)
	_clamp(u)


## Manual dash: a quick burst in the steering direction with a moment of invulnerability.
func player_dash(dir: Vector2) -> bool:
	var us := alive_units(0)
	if not manual or us.is_empty():
		return false
	var u: BattleUnit = us[0]
	if u.dodge_cd > 0 or not (u.state in ["move", "recover"]) or u.has_status("root") or u.immobile or u.has_status("sleep"):
		return false
	if dir.length() < 0.05:
		dir = Vector2(float(u.face), 0)
	u.state = "dodge"
	u.state_t = float(C.manual.dash_time)
	u.invuln = float(C.manual.dash_invulnerable)
	u.dodge_cd = maxf(0.6, float(C.manual.dash_cooldown) + u.rel("dash_cd", 0.0))
	u.dash_v = dir.normalized() * float(C.manual.dash_speed)
	emit("dodge", {"unit": u, "kind": "dash"})
	return true


## Brace: 0.5 s guard that blocks 65% and stops knockback. Manual: a caught hit refunds the cooldown.
func player_brace() -> bool:
	var us := alive_units(0)
	if us.is_empty():
		return false
	var u: BattleUnit = us[0]
	if u.brace_cd > 0 or not (u.state in ["move", "recover", "windup"]) or u.hurt > 0.0 or u.has_status("sleep"):
		return false
	u.state = "guard"
	u.state_t = float(C.manual.brace_time)
	u.braced = true
	u.brace_caught = false
	u.brace_t0 = t
	if u.target:
		u.face = 1 if u.target.pos.x >= u.pos.x else -1
	emit("guard_up", {"unit": u, "brace": true})
	return true


func _end_brace(u: BattleUnit) -> void:
	u.braced = false
	emit("brace_end", {"unit": u, "caught": u.brace_caught})
	if manual and u.brace_caught:
		u.brace_cd = 0.0
		emit("brace_catch", {"unit": u})
	else:
		u.brace_cd = float(C.manual.brace_miss_cooldown if manual else C.manual.brace_auto_cooldown)
	u.brace_caught = false


## Uses left under the anti-stall caps (-1 = no cap): self-boosts per stay, heals per battle.
func uses_left(u: BattleUnit, mv: Dictionary) -> int:
	var st: Dictionary = mv.get("stage", {})
	if String(mv.get("kind", "")) == "self" and String(st.get("who", "")) == "self" and int(st.get("amount", 0)) > 0:
		return maxi(0, int(C.caps.boost_uses) - u.boost_uses)
	if mv.has("heal"):
		var key: int = u.src.uid if u.src else u.uid
		return maxi(0, int(C.caps.heal_uses) - int(heal_uses.get(key, 0)))
	return -1


## A pure self-boost move with no boosts left can't be called (heal moves still root foes, so they stay usable).
func move_locked(u: BattleUnit, mv: Dictionary) -> bool:
	return String(mv.get("kind", "")) == "self" and uses_left(u, mv) == 0


## Heal with the anti-stall caps (30% of max HP, twice per critter per battle). Returns false when used up.
func capped_heal(u: BattleUnit, n: int) -> bool:
	var key: int = u.src.uid if u.src else u.uid
	if int(heal_uses.get(key, 0)) >= int(C.caps.heal_uses):
		emit("capped", {"unit": u, "text": "No more heals!"})
		return false
	heal_uses[key] = int(heal_uses.get(key, 0)) + 1
	_heal(u, mini(n, int(ceil(u.max_hp * float(C.caps.heal_frac)))))
	return true


## A beam: a signature fired as a straight energy stream (these can lock in a beam clash).
func is_beam(mv: Dictionary) -> bool:
	if mv.is_empty():
		return false
	if String(mv.get("kind", "")) == "beam":
		return true
	if not mv.has("energy"):
		return false
	var B: Dictionary = C.beam_clash
	return String(mv.get("vfx", "beam")) in B.vfx and String(mv.get("kind", "")) in B.kinds


func _start_clash(a: BattleUnit, b: BattleUnit, ma: Dictionary, mb: Dictionary) -> void:
	clash = {"a": a, "b": b, "ma": ma, "mb": mb, "t": 0.0, "x": 0.5}
	for u in [a, b]:
		u.state = "clash"
		u.face = 1 if (b if u == a else a).pos.x >= u.pos.x else -1
	emit("beam_clash", {"a": a, "b": b, "ma": ma, "mb": mb})


## Each tick the clash point slides toward the weaker beam; when time is up the stronger beam lands.
func _update_clash() -> void:
	var a: BattleUnit = clash.a
	var b: BattleUnit = clash.b
	if a.hp <= 0 or b.hp <= 0 or not a.alive or not b.alive:
		for u in [a, b]:
			if u.state == "clash":
				u.state = "move"
		clash = {}
		return
	var B: Dictionary = C.beam_clash
	var pa: float = a.atk * float(clash.ma.power) * DB.effect(clash.ma.type, b.types) * a.stage_mult("atk") * (1.0 + 0.15 * a.gold_i()) * a.rel("clash", 1.0)
	var pb: float = b.atk * float(clash.mb.power) * DB.effect(clash.mb.type, a.types) * b.stage_mult("atk") * (1.0 + 0.15 * b.gold_i()) * b.rel("clash", 1.0)
	clash.x = clampf(float(clash.x) + (pa - pb) / maxf(1.0, pa + pb) * float(B.push) * tick, 0.0, 1.0)
	clash.t += tick
	if clash.t < float(B.time) and clash.x > 0.0 and clash.x < 1.0:
		return
	var win: BattleUnit = a if clash.x >= 0.5 else b
	var lose: BattleUnit = b if win == a else a
	var wm: Dictionary = clash.ma if win == a else clash.mb
	clash = {}
	emit("beam_clash_end", {"winner": win, "loser": lose, "move": wm})
	win.beam_wins += 1
	win.state = "move"
	lose.state = "move"
	land(win, lose, wm, float(B.win_mult))
	win.cur_move = wm
	_recover(win)
	lose.state = "stun"
	lose.state_t = 0.4


# ------------------------------------------------------------------ damage

## Damage from a critter's move: Attack x power x type x weather x stages.
func land(u: BattleUnit, t: BattleUnit, mv: Dictionary, mult := 1.0) -> void:
	if t == null or t.hp <= 0:
		return
	var eff := DB.effect(mv.type, t.types)
	if eff == 0.0:
		emit("immune", {"unit": t, "text": "No effect"})
		return
	var se := eff > 1.0
	var x: float = u.atk * float(mv.power) * mult * eff * float(C.damage.get("scale", 1.0))
	var is_phys := String(mv.get("kind", "")) in ["melee", "dash"]
	if u.src != null and t.src != null and u.src.level > 0 and t.src.level > 0:
		var u_s6 := Fusion.stats6(u.fusion_head, u.fusion_body, u.src.level) if u.src.is_fused() else Rpg.stats6(u.id, u.src.level)
		var off_v := float(u_s6.atk) if is_phys else float(u_s6.spa)
		var def_v := float(t.def_stat) if is_phys else float(t.spd)
		if off_v > 0.0 and def_v > 0.0:
			x *= clampf(sqrt(off_v / def_v), 0.72, 1.38)
	if mv.type in u.types:
		x *= DB.STAB
	if String(mv.get("name", "")) == "Heavy Slam":
		var wr := maxf(0.1, u.weight) / maxf(0.1, t.weight)
		x *= 1.50 if wr >= 5.0 else (1.30 if wr >= 4.0 else (1.10 if wr >= 3.0 else (0.85 if wr >= 2.0 else 0.60)))
	elif String(mv.get("name", "")) in ["Low Kick", "Grass Knot"]:
		x *= 1.45 if t.weight >= 200.0 else (1.20 if t.weight >= 100.0 else (0.95 if t.weight >= 50.0 else (0.75 if t.weight >= 25.0 else 0.55)))
	x *= C.weather[weather].power.get(mv.type, 1.0)
	x *= u.stage_mult("atk") / t.stage_mult("def")
	if u.has_status("burn"):
		x *= C.statuses.burn.atk_mult
	var gt := u.trait_part("status_atk")
	if not gt.is_empty() and not u.statuses.is_empty():
		x *= float(gt.get("mult", 1.45))
		_emit_ability(u, String(gt.get("name", "Guts")), 5.0)
	x *= _boost(u, t, mv)
	x *= u.rel("phys" if String(mv.get("kind", "")) in ["melee", "dash"] else "spec", 1.0) * t.rel("taken", 1.0)   # held relics
	var is_status_only := float(mv.get("power", 0.0)) <= 0.0
	var landed := false
	if is_status_only:
		landed = t != null and t.hp > 0 and not t.hidden and t.state != "tethered"
	else:
		_crit = rng.randf() < float(C.crit.chance) + u.rel("crit", 0.0) + float(mv.get("crit_bonus", 0.0))
		if _crit and t.trait_id in ["battle_armor", "shell_armor"]:
			_crit = false
			_emit_ability(t, String(t.trait_data().get("name", t.trait_id)), 4.0)
		if _crit:
			x *= float(C.crit.mult)
		var dmg := maxi(int(C.damage.minimum), int(round(x)))
		landed = apply_damage(t, dmg, u, mv, se, "move", mv.get("fx", ""))
		_crit = false
		if landed and se and u.src and u.s == 0:
			u.src.feats.se_hits = int(u.src.feats.get("se_hits", 0)) + 1
	u.energy = minf(C.energy.max, u.energy + C.energy.on_hit_dealt)
	if landed:
		if mv.has("status") and rng.randf() < float(mv.status.chance):
			add_status(t, mv.status.id)
		if mv.has("stage"):
			_apply_stage(u, t, mv.stage)
		if mv.has("debuff") and t.hp > 0 and rng.randf() < float(mv.debuff.get("chance", 1.0)):
			change_stage(t, String(mv.debuff.stat), int(mv.debuff.stages), u)
		if mv.has("heal_allies") and u.hp > 0:
			for ally in alive_units(u.s):
				_heal(ally, int(mv.heal_allies))
		if mv.has("knockback") and t.hp > 0:
			var kd := (t.pos - u.pos).normalized()
			t.pos += kd * float(mv.knockback) * t.rel("knockback", 1.0)
			_clamp(t)
		var tr := t.trait_part("thorns")
		if not tr.is_empty() and mv.kind in ["melee", "dash"] and u.hp > 0:
			emit("ability", {"unit": t, "text": tr.name})
			if int(tr.get("damage", 0)) > 0:
				var th_dmg := maxi(int(tr.damage), int(round(u.max_hp * 0.05)))
				apply_damage(u, th_dmg, null, {}, false, "thorns")
			if tr.has("status") and rng.randf() < float(tr.get("chance", 0.3)):
				add_status(u, tr.status)
		for hs in u.trait_parts():
			if hs.kind == "hit_status" and t.hp > 0 and _part_matches(hs, mv) and rng.randf() < float(hs.chance):
				add_status(t, hs.status)
	if u.hp > 0:
		Abilities.run("after_attack", u, side[u.s], self, u.s)


## Returns true when damage actually went through (not blocked, absorbed or dodged).
func apply_damage(t: BattleUnit, amt: int, src: BattleUnit, mv: Dictionary, se: bool, cause := "move", fx := "") -> bool:
	if amt <= 0 or t == null or t.hp <= 0 or t.hidden or t.state == "tethered":
		return false
	amt = maxi(1, int(round(amt * stall_mult())))
	var mtype: String = mv.get("type", "")
	var wd_null: String = String(C.weather.get(weather, {}).get("nullify", ""))
	if cause == "move" and mtype != "" and wd_null != "" and mtype == wd_null:
		var ntxt := "FIZZLED OUT!" if weather == "primordial_sea" else "EVAPORATED!"
		emit("immune", {"unit": t, "text": ntxt})
		return false
	for tr in t.trait_parts():
		if mtype != "" and tr.kind == "immune" and tr.type == mtype:
			_emit_ability(t, String(tr.name), 2.5)
			emit("immune", {"unit": t, "text": tr.name})
			return false
		if mtype != "" and tr.kind == "absorb" and tr.type == mtype:
			t.hp = mini(t.max_hp, t.hp + amt)
			_emit_ability(t, String(tr.name), 2.0)
			emit("heal", {"unit": t, "amount": amt, "text": tr.name})
			return false
		if cause == "move" and tr.kind == "wonder_guard" and not se:
			_emit_ability(t, String(tr.name), 2.5)
			emit("immune", {"unit": t, "text": tr.name})
			return false
		if cause == "move" and tr.kind == "full_hp_halve" and t.hp >= int(t.max_hp * 0.95):
			amt = maxi(1, int(round(amt * 0.5)))
			_emit_ability(t, String(tr.name), 3.0)
		if cause == "move" and tr.kind == "dmg_taken_mult":
			var ttypes: Array = tr.get("types", [])
			if ttypes.is_empty() or (mtype != "" and mtype in ttypes):
				amt = maxi(1, int(round(amt * float(tr.get("mult", 0.5)))))
				_emit_ability(t, String(tr.name), 5.5)
	var stw := t.trait_part("sturdy")
	if not stw.is_empty() and not t.sturdy_used and amt >= t.hp and t.hp >= t.max_hp * float(stw.get("above", 0.5)):
		t.sturdy_used = true
		amt = t.hp - 1
		emit("ability", {"unit": t, "text": stw.name})
		if amt <= 0:
			return false
	if src:
		emit("decal", {"pos": t.pos, "type": src.type})
	if t.barrier:
		t.barrier = false
		emit("block", {"unit": t})
		if not mv.get("breaks_guard", false):
			return false
	var guarded := false
	if t.state == "guard" and cause == "move":
		if mv.get("breaks_guard", false):
			t.guard_meter = 0
			t.state = "stun"
			t.state_t = C.guard.break_stun
			emit("guard_break", {"unit": t})
		else:
			guarded = true
			var full := amt
			var blk: float = float(C.manual.brace_block) if t.braced else float(t.st().get("block", C.guard.block))
			amt = int(ceil(amt * (1.0 - blk)))
			if t.braced:
				if not t.brace_caught:
					emit("brace_timing", {"unit": t, "ms": (self.t - t.brace_t0) * 1000.0})
					t.parries += 1
					if t.rel("parry_heal", 0.0) > 0.0:   # Parry Fossil
						_heal(t, maxi(1, int(t.max_hp * t.rel("parry_heal", 0.0))))
				t.brace_caught = true   # a brace has no meter: only its cooldown limits it
			else:
				t.guard_meter -= C.guard.cost_base + full * C.guard.cost_per_damage
			if t.guard_meter <= 0 and not t.braced:
				t.guard_meter = 0
				t.state = "stun"
				t.state_t = C.guard.break_stun
				emit("guard_break", {"unit": t})
			else:
				emit("guard_hit", {"unit": t, "blocked": full - amt})
				if t.src and t.s == 0:
					t.src.feats.guards = int(t.src.feats.get("guards", 0)) + 1
	if t.boss:
		amt = maxi(1, int(ceil(amt * (t.stun_mult if t.state == "stun" else t.dmg_taken))))
	if t.has_status("sleep") and C.statuses.sleep.wake_on_hit:
		t.statuses.erase("sleep")
		emit("status_end", {"unit": t, "id": "sleep"})
	if t.has_status("freeze") and mtype == "Fire":
		t.statuses.erase("freeze")
		emit("status_end", {"unit": t, "id": "freeze"})
	t.hp -= amt
	if t.hp <= 0 and src and src.src and src.s == 0:
		t.killed_by = src.src
		ko_credit[src.src.uid] = int(ko_credit.get(src.src.uid, 0)) + 1
	if t.hp <= 0 and src != null and src.hp > 0:
		var mox := src.trait_part("on_ko_stage")
		if not mox.is_empty():
			change_stage(src, String(mox.get("stat", "atk")), int(mox.get("stages", 1)), src)
			emit("ability", {"unit": src, "text": mox.name})
	if src and src.toxic and not guarded and not (hold_back and wild and t.s == 1):
		t.hp = mini(t.hp, 0)
	if hold_back and wild and t.s == 1 and t.hp < 1:
		amt += t.hp - 1
		t.hp = 1
		emit("held", {"unit": t})
	t.hurt = C.unit.hurt_time
	t.energy = minf(C.energy.max, t.energy + C.energy.on_hit_taken)
	if src and t.trait_id != "deep_roots" and not t.boss and not (guarded and t.braced):
		var kd := (t.pos - src.pos).normalized()
		# PB Ranked weight-based knockback resistance: heavy titans barely budge, nimble lightweights fly farther
		var wk := clampf(pow(maxf(1.0, src.weight) / maxf(1.0, t.weight), 0.25), 0.45, 1.45)
		t.pos += kd * C.unit.knockback_hit * t.rel("knockback", 1.0) * wk
		_clamp(t)
	if src and String(mv.get("name", "")) == "Heavy Slam":
		emit("weight_clash", {"unit": t, "text": "%.0f KG VS %.0f KG" % [src.weight, t.weight]})
	if se or amt >= C.hitstop.heavy_damage:
		hitstop = maxf(hitstop, C.hitstop.super_effective if se else C.hitstop.heavy)
	emit("hit", {"unit": t, "amount": amt, "se": se, "weak": mv.has("type") and src != null and DB.effect(mv.type, t.types) < 1.0, "src": src, "guarded": guarded, "crit": _crit, "cause": cause, "fx": fx, "vfx": mv.get("vfx", ""), "kind": mv.get("kind", ""), "type": src.type if src else mtype})
	var drain_frac := float(mv.get("drain", 0.0))
	if drain_frac <= 0.0 and float(mv.get("power", 0.0)) > 0.0 and float(mv.get("heal", 0.0)) > 0.0:
		drain_frac = float(mv.get("heal", 0.0))
	if src != null and src.hp > 0 and drain_frac > 0.0 and amt > 0:
		var dh := maxi(1, int(round(amt * drain_frac)))
		src.hp = mini(src.max_hp, src.hp + dh)
		emit("drain", {"from": t, "to": src, "amount": dh})
	return not guarded


func add_status(t: BattleUnit, sid: String) -> void:
	if t.hp <= 0:
		return
	if t.trait_id == "deep_roots" and sid in ["root", "fear"]:
		return
	if (sid == "burn" and "Fire" in t.types) or (sid == "poison" and ("Poison" in t.types or "Steel" in t.types)) or (sid == "shock" and "Electric" in t.types) or (sid == "freeze" and "Ice" in t.types):
		emit("immune", {"unit": t, "text": "Immune"})
		return
	if t.boss and sid in ["sleep", "fear"]:
		return
	for pt in t.trait_parts():
		if pt.kind == "status_immune" and sid in pt.statuses:
			_emit_ability(t, String(pt.name), 3.0)
			emit("immune", {"unit": t, "text": pt.name})
			return
	if sid == "burn" and not t.statuses.has("burn"):
		for o in alive_units(1 - t.s):
			if o.trait_id == "kiln_heart":
				buff(o, 1, 0)
	var sd: Dictionary = C.statuses[sid]
	if t.statuses.has(sid):
		var st: Dictionary = t.statuses[sid]
		st.t = _status_time(sd)
		if sid == "poison":
			st.stacks = mini(int(sd.max_stacks), st.stacks + 1)
	else:
		t.statuses[sid] = {"t": _status_time(sd), "stacks": 1, "tick": float(sd.get("tick", 0.0))}
	if sid in ["sleep", "freeze"] and t.state in ["windup", "lunge"]:
		t.state = "move"
	emit("status", {"unit": t, "id": sid})


## A status lasts "duration" seconds, or a random time up to "duration_max" when the status has one (sleep: 2.5-5 s).
func _status_time(sd: Dictionary) -> float:
	if sd.has("duration_max"):
		return rng.randf_range(float(sd.duration), float(sd.duration_max))
	return float(sd.duration)


func _tick_statuses(u: BattleUnit, dt: float) -> void:
	for sid in u.statuses.keys():
		if not u.statuses.has(sid):
			continue
		var st: Dictionary = u.statuses[sid]
		var sd: Dictionary = C.statuses[sid]
		st.t -= dt
		if sd.has("tick"):
			st.tick -= dt
			if st.tick <= 0:
				st.tick = sd.tick
				var frac := 0.035 if sid == "burn" else (0.04 if sid == "poison" else 0.03)
				var tdmg := maxi(int(sd.damage), int(round(u.max_hp * frac))) * int(st.stacks)
				apply_damage(u, tdmg, null, {}, false, sid)
		if st.t <= 0:
			u.statuses.erase(sid)
			emit("status_end", {"unit": u, "id": sid})


func change_stage(t: BattleUnit, stat: String, amount: int, src: BattleUnit = null) -> void:
	if amount < 0 and src != null and src.s != t.s and t.trait_id == "clear_body":
		_emit_ability(t, String(t.trait_data().get("name", "Clear Body")), 3.0)
		emit("immune", {"unit": t, "text": "Clear Body"})
		return
	var before: int = t.stages[stat]
	t.stages[stat] = clampi(before + amount, int(C.stages.min), int(C.stages.max))
	if t.stages[stat] != before:
		emit("stage", {"unit": t, "stat": stat, "amount": t.stages[stat] - before})


func _apply_stage(u: BattleUnit, tg: BattleUnit, st: Dictionary) -> void:
	match String(st.get("who", "self")):
		"self":
			if int(st.amount) > 0:
				if u.boost_uses >= int(C.caps.boost_uses):
					emit("capped", {"unit": u, "text": "Boost limit!"})
					return
				u.boost_uses += 1
			change_stage(u, st.stat, int(st.amount), u)
		"target", "foe":
			if tg != null:
				change_stage(tg, st.stat, int(st.amount), u)
		"allies":
			for a in alive_units(u.s):
				change_stage(a, st.stat, int(st.amount), u)


# ------------------------------------------------------------------ abilities support

func buff(u, a: int, h: int) -> void:
	u.atk += a
	u.hp += h
	emit("buff", {"unit": u, "atk": a, "hp": h})


func give_barrier(u) -> void:
	u.barrier = true
	emit("barrier", {"unit": u})


func summon(s: int, cid: String, at: Vector2, golden: bool, extra := {}) -> void:
	if side[s].size() >= int(DB.RULES.board_max):
		return
	var c := Critter.make(cid, golden)
	var ref_hp := c.hp
	for k in extra:
		c.set(k, extra[k])
	var p := at + Vector2(rng.randf() * 30.0 - 15.0, rng.randf() * 30.0 - 15.0)
	var u := BattleUnit.from_critter(c, s, p, rng)
	u.max_hp = maxi(u.hp, ref_hp)
	u.spawn = C.unit.spawn_time
	_clamp(u)
	side[s].append(u)
	emit("summon", {"unit": u})


func resolve_deaths() -> void:
	for loop in 20:
		if dojo != "":   # Training Dojo: a knocked-out critter (dummy or yours) springs back at full HP
			for s in 2:
				for u in side[s]:
					if u.hp <= 0 and u.alive:
						u.hp = u.max_hp
						u.statuses = {}
						u.stages = {"atk": 0, "def": 0, "spd": 0}
						u.state = "move"
						emit("dojo_reset", {"unit": u})
		var dead := []
		for s in 2:
			for u in side[s]:
				if u.hp <= 0 and u.alive:
					u.alive = false
					dead.append(u)
		if dead.is_empty():
			return
		for s in 2:
			side[s] = side[s].filter(func(u): return u.alive)
		for d in dead:
			if d.src and d.src.level > 0:
				d.src.cur_hp = 0
			emit("faint", {"unit": d})
			if d.protected and fail_reason == "":
				fail_reason = "A lost ghost faded away."
			if rule == "all_alive" and d.s == 0 and not d.ally and fail_reason == "":
				fail_reason = "%s fainted. The Resonance broke." % d.name
			if not vigil_used[d.s] and not d.boss and not d.protected and _side_has_trait(d.s, "vigil", 0.0) == 0.0:
				vigil_used[d.s] = true
				summon(d.s, d.id, d.pos, d.gold, {"hp": maxi(1, int(ceil(d.max_hp * float(DB.TRAITS.vigil.revive_share)))), "resurge": false, "atk": d.atk})
				emit("ability", {"unit": d, "text": "Vigil!"})
			Abilities.run("faint", d, side[d.s], self, d.s, {"at": d.pos})
			for f in side[d.s].duplicate():
				if f.hp > 0:
					Abilities.run("friend_faint", f, side[d.s], self, d.s, {"other": d})
			if d.resurge:
				summon(d.s, d.id, d.pos, d.gold, {"hp": 1, "resurge": false, "atk": d.atk})
				emit("ability", {"unit": d, "text": "Resurge!"})


# ------------------------------------------------------------------ Story mode

## Applies a Story encounter (story/encounters.json, already resolved into critters by core/story.gd):
## rule, timer, weather, allies on the player's side, protected critters, boss stats and phases.
func apply_encounter(e: Dictionary, allies: Array = [], protect: Array = []) -> void:
	enc = e
	rule = e.get("rule", "")
	time_limit = float(e.get("time_limit", C.time_limit))
	if e.get("shrink", false):
		enable_shrink()
	if e.has("weather"):
		weather = e.weather
	if e.has("weather_cycle"):
		weather = e.weather_cycle[0]
	for c in allies:
		var u := BattleUnit.from_critter(c, 0, Vector2(C.arena.spawn_x - 70, H / 2.0 + rng.randf_range(-120, 120)), rng)
		u.ally = true
		side[0].append(u)
	for i in protect.size():
		var u := BattleUnit.from_critter(protect[i], 0, Vector2(70, H / 2.0 + (i - 1) * 70), rng)
		u.protected = true
		side[0].append(u)
	if e.get("forced", false):
		for u in side[1]:
			u.forced = u.gold
	if e.has("boss"):
		var b: Dictionary = e.boss
		for u in side[1]:
			if u.id == b.id:
				u.boss = true
				u.hp = int(b.hp)
				u.max_hp = int(b.hp)
				u.atk = int(b.get("atk", u.atk))
				u.dmg_taken = float(b.get("damage_taken", 1.0))
				u.iv_mult = float(b.get("interval", 1.0))
				u.stun_mult = float(b.get("stun_damage", u.dmg_taken))
				u.guard_chance = float(b.get("guard_chance", -1.0))
				u.phases = b.get("phases", [])
				u.taunt = b.get("taunt", false)
				u.pos = Vector2(W - 150, H / 2.0)
				_boss_phase(u)
				if float(b.get("delay", 0)) > 0:
					side[1].erase(u)
					pending_boss.append({"t": float(b.delay), "unit": u})
				break


func _boss_phase(u: BattleUnit) -> void:
	var ph: Array = u.phases
	for i in range(u.phase_i + 1, ph.size()):
		var p: Dictionary = ph[i]
		var hit := (p.has("at") and float(u.hp) <= float(u.max_hp) * float(p.at)) or (p.has("after") and t >= float(p.after))
		if not hit:
			break
		u.phase_i = i
		for k in ["immobile", "no_sig", "hidden", "chorus"]:
			if p.has(k):
				u.set(k, p[k])
		if p.has("sig_every"):
			u.sig_every = float(p.sig_every)
		if p.get("copy_types", false):
			var cnt := {}
			for a in alive_units(0):
				cnt[a.type] = cnt.get(a.type, 0) + 1
			var best := u.type
			var bn := 0
			for k in cnt:
				if cnt[k] > bn:
					bn = cnt[k]
					best = k
			u.type = best
			for ty in DB.TYPES:
				if DB.beats(ty, best):
					u.basic = DB.move(DB.TYPES[ty].basic, ty)
					break
		if p.get("chorus", false):
			phase3_t = t
		if u.src != null and ace_phases.has(u.src):
			_ace_done[u.src] = true
		if p.has("stage"):
			change_stage(u, String(p.stage.stat), int(p.stage.amount), u)
		if p.has("weather") and not enc.get("lock_weather", false):
			weather = String(p.weather)
			weather_left = float(C.get("weather_time", 18.0))
			emit("weather", {"weather": weather, "unit": u})
		if p.get("rockfall", false):
			rockfall = {"src": u}
			_rock_t = float(C.rockfall.every) - 1.5
		if i > 0 or p.has("text"):
			emit("phase", {"unit": u, "text": p.get("text", ""), "index": i})


func _side_has_trait(s: int, trait_id: String, mult: float) -> float:
	for u in side[s]:
		if u.hp > 0 and u.trait_id == trait_id:
			return mult
	return 1.0


func _story_tick() -> void:
	for pb in pending_boss.duplicate():
		pb.t -= tick
		if pb.t <= 0 or alive_units(1).is_empty():
			pending_boss.erase(pb)
			var u: BattleUnit = pb.unit
			u.spawn = 0.8
			side[1].append(u)
			emit("summon", {"unit": u})
			emit("phase", {"unit": u, "text": u.name + " descends!", "index": 0})
	if enc.has("weather_cycle"):
		weather_t += tick
		if weather_t >= float(enc.cycle_every):
			weather_t = 0.0
			weather_i = (weather_i + 1) % enc.weather_cycle.size()
			weather = enc.weather_cycle[weather_i]
			weather_left = -1.0
			emit("weather", {"weather": weather})
	if not rockfall.is_empty():   # Warden ace hazard: telegraphed rocks on the player's side while the ace stands
		var rs: BattleUnit = rockfall.src
		if rs.hp <= 0 or not rs.alive:
			rockfall = {}
		else:
			_rock_t += tick
			var RF: Dictionary = C.rockfall
			var mine := alive_units(0)
			if _rock_t >= float(RF.every) and not mine.is_empty():
				_rock_t = 0.0
				var avg := 0.0
				for m in mine:
					avg += float(m.max_hp)
				avg /= mine.size()
				var focus: BattleUnit = DB.pick(mine, rng)
				for i in int(RF.count):
					var at: Vector2 = focus.pos if i == 0 else focus.pos + Vector2(rng.randf_range(-1, 1), rng.randf_range(-0.7, 0.7)) * float(RF.spread)
					at = Vector2(clampf(at.x, 40, W - 40), clampf(at.y, 60, H - 30))
					marks.append({"pos": at, "t": float(RF.delay), "radius": float(RF.radius), "side": 0, "src": null, "move": {}, "fixed": maxi(1, int(avg * float(RF.hp_frac)))})
					emit("mark_warn", {"pos": at, "radius": float(RF.radius), "delay": float(RF.delay)})
	if enc.get("hazard", false):
		hazard_t += tick
		var hz: Dictionary = C.primal.hazard
		if hazard_t >= float(hz.every):
			hazard_t = 0.0
			var everyone := all_units().filter(func(x): return x.hp > 0 and not x.hidden)
			for i in int(hz.count):
				var at := Vector2(rng.randf_range(60, W - 60), rng.randf_range(80, H - 40))
				if everyone.size() > 0 and rng.randf() < 0.6:
					at = DB.pick(everyone, rng).pos
				marks.append({"pos": at, "t": float(hz.delay), "radius": float(hz.radius), "side": -1, "src": null, "move": {}, "fixed": int(hz.damage)})
				emit("mark_warn", {"pos": at, "radius": float(hz.radius), "delay": float(hz.delay)})
	heal_t += tick
	if heal_t >= 1.0:
		heal_t = 0.0
		var sec := int(round(t))
		for u in all_units():
			if u.hp <= 0:
				continue
			if u.type == "Water" and _side_has_trait(u.s, "undertow", 0.0) == 0.0 and sec % int(DB.TRAITS.undertow.heal_every) == 0:
				_heal(u, 1)
			if sec % int(DB.TRAITS.deep_roots.heal_every) == 0:
				for r in side[u.s]:
					if r.hp > 0 and r.trait_id == "deep_roots" and r.pos.distance_to(u.pos) < float(DB.TRAITS.deep_roots.heal_radius):
						_heal(u, 1)
						break
	for hz2 in hazards:
		hz2.t -= tick
		hz2.tick -= tick
		if hz2.tick <= 0:
			hz2.tick = 0.5
			for e in alive_units(1 - hz2.side):
				if _seg_dist(e.pos, hz2.a, hz2.b) < float(hz2.width):
					add_status(e, hz2.status)
	hazards = hazards.filter(func(h): return h.t > 0)
	for s in 2:
		if walls[s] != null:
			walls[s].t -= tick
			if walls[s].t <= 0:
				walls[s] = null


func _heal(u: BattleUnit, n: int) -> void:
	if u.hp < u.max_hp:
		u.hp = mini(u.max_hp, u.hp + n)
		emit("heal", {"unit": u, "amount": n, "text": ""})


func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var k := clampf((p - a).dot(ab) / maxf(1.0, ab.length_squared()), 0.0, 1.0)
	return p.distance_to(a + ab * k)


func _update_marks() -> void:
	for m in marks:
		m.t -= tick
		if m.t <= 0:
			m.done = true
			emit("mark_strike", {"pos": m.pos, "radius": m.radius})
			var victims: Array = all_units() if m.side < 0 else alive_units(m.side)
			for e in victims:
				if e.hp > 0 and e.invuln <= 0 and e.pos.distance_to(m.pos) < m.radius:
					if m.fixed >= 0:
						apply_damage(e, m.fixed, null, {"type": "Electric"}, false, "hazard", "bolt")
					else:
						land(m.src, e, m.move)
	marks = marks.filter(func(m): return not m.get("done", false))


func _release_special(u: BattleUnit, tg: BattleUnit, mv: Dictionary) -> void:
	var foes := alive_units(1 - u.s).filter(func(e): return not e.hidden)
	match mv.kind:
		"line":
			var dir := ((tg.pos if tg else u.pos + Vector2(u.face, 0)) - u.pos).normalized()
			var a := u.pos
			var b := u.pos + dir * W * 1.2
			emit("line", {"unit": u, "a": a, "b": b, "move": mv, "width": float(mv.width)})
			for e in foes:
				if _seg_dist(e.pos, a, b) < float(mv.width) and e.invuln <= 0:
					land(u, e, mv)
			hazards.append({"a": a, "b": b, "t": float(mv.trail_time), "side": u.s, "width": float(mv.width) * 0.8, "status": mv.trail_status, "tick": 0.5})
		"lanterns":
			for i in int(mv.count):
				if foes.is_empty():
					break
				var e: BattleUnit = DB.pick(foes, rng)
				_spawn_projectile(u, e, mv, rng.randf_range(-0.9, 0.9))
				projectiles[-1].homing = true
		"marks":
			for i in int(mv.count):
				if foes.is_empty():
					break
				var e: BattleUnit = foes[i % foes.size()] if i < foes.size() else DB.pick(foes, rng)
				marks.append({"pos": e.pos, "t": float(mv.delay), "radius": float(mv.radius), "side": 1 - u.s, "src": u, "move": mv, "fixed": -1})
				emit("mark_warn", {"pos": e.pos, "radius": float(mv.radius), "delay": float(mv.delay)})
		"wall":
			var front := u.pos.x
			for a2 in alive_units(u.s):
				front = maxf(front, a2.pos.x) if u.s == 0 else minf(front, a2.pos.x)
			var wx := front + (40.0 if u.s == 0 else -40.0)
			walls[u.s] = {"t": float(mv.wall_time), "x": wx}
			emit("wall", {"unit": u, "x": wx, "time": float(mv.wall_time), "side": u.s})
		"wave":
			emit("wave", {"unit": u, "side": u.s, "type": String(mv.get("type", "Water"))})
			for e in foes:
				var dirx := 1.0 if u.s == 0 else -1.0
				if e.trait_id != "deep_roots":
					e.pos.x += dirx * float(mv.get("push", 45.0))
				e.guard_meter = 0.0
				if e.state == "guard":
					e.state = "move"
				_clamp(e)
				land(u, e, mv)
		"chorus":
			for ty in mv.types:
				if foes.is_empty():
					break
				var e: BattleUnit = DB.pick(foes, rng)
				var m2: Dictionary = mv.duplicate()
				m2.type = ty
				if no_time_limit and mv.has("adventure_power"):   # Adventure singles: six sure hits on one foe need a lighter touch
					m2.power = float(mv.adventure_power)
				emit("bolt", {"unit": u, "target": e, "from": u.pos + Vector2(0, -40), "to": e.pos + Vector2(0, -16), "miss": false, "move": m2, "color_type": ty})
				land(u, e, m2)
		"bloom":
			emit("nova", {"unit": u, "radius": float(mv.radius), "move": mv})
			for a3 in alive_units(u.s):
				if a3.pos.distance_to(u.pos) < float(mv.radius):
					capped_heal(a3, int(mv.heal))
			var bst: Dictionary = mv.get("status", {"id": "root", "chance": 1.0})
			var bst_id := String(bst.get("id", "root"))
			var bst_ch := float(bst.get("chance", 1.0))
			for e in foes:
				if e.pos.distance_to(u.pos) < float(mv.radius) and rng.randf() < bst_ch:
					add_status(e, bst_id)


## One line for the arena HUD: what the player has to do in this Story battle.
func objective() -> String:
	match rule:
		"survive":
			return "Hold out: %d s" % maxi(0, int(ceil(float(enc.timer) - t)))
		"protect":
			var n: int = side[0].filter(func(u): return u.protected).size()
			return "Protect the lost ghosts (%d alive) · %d s" % [n, maxi(0, int(ceil(float(enc.timer) - t)))]
		"all_alive":
			return "Keep every critter standing"
		"aurelith":
			if phase3_t >= 0:
				return "Resonate! Hold on: %d s" % maxi(0, int(ceil(float(enc.final_timer) - (t - phase3_t))))
			return "Calm Aurelith"
		"hazard":
			return "Dodge the lightning marks"
		"duo":
			return "Fight beside Rowan · break its Guard"
	return ""


# ------------------------------------------------------------------ Adventure: party, calls, catching

## Splits each side into `n` active critters and a bench (fainted critters stay out). Call right after _init.
func setup_party(n_player: int, n_enemy: int) -> void:
	active_max = n_player
	time_limit = 180.0
	for s in 2:
		var n := n_player if s == 0 else n_enemy
		var keep := []
		for u in side[s]:
			if u.hp <= 0:
				continue
			if keep.size() < n:
				keep.append(u)
			else:
				if u.src.level == 0:
					u.src.cur_hp = u.hp     # exhibition critters have no carried HP
				bench[s].append(u.src)
		side[s] = keep
		for i in keep.size():
			var u: BattleUnit = keep[i]
			var gap := 70.0
			u.pos = Vector2(C.arena.spawn_x if s == 0 else W - C.arena.spawn_x, H / 2.0 + (i - (keep.size() - 1) / 2.0) * gap)
			made.append(u)
			u.spawn = float(Rpg.PROG.get("send_in_time", 0.7))
			_init_style(u)
			emit("switch_in", {"unit": u, "first": true})
			if s == 0 and u.src:
				participants[u.src.uid] = u.src
	if not side[0].is_empty() and side[0][0].src:
		lead = side[0][0].src


## A partner trainer's critters fight beside the player (tag battles). Call after setup_party.
func add_allies(critters: Array) -> void:
	for i in critters.size():
		var u := BattleUnit.from_critter(critters[i], 0, Vector2(C.arena.spawn_x - 40, H / 2.0 + 90.0 + i * 60.0), rng)
		u.ally = true
		u.spawn = float(Rpg.PROG.get("send_in_time", 0.7))
		side[0].append(u)
		made.append(u)
		_init_style(u)
		emit("switch_in", {"unit": u, "first": true})


func _bench_healthy(s: int) -> int:
	return bench[s].filter(func(c): return c.cur_hp > 0).size()


func _write_back() -> void:
	for u in made:
		if u.src and u.src.level > 0:
			u.src.cur_hp = clampi(u.hp, 0, u.src.hp)
	for s in 2:
		for c in bench[s]:
			c.bstatus = {}
	for u in made:
		if u.src:
			u.src.bstatus = {}


func _spawn_from_bench(s: int, c: Critter, at := Vector2(-1, -1)) -> BattleUnit:
	bench[s].erase(c)
	var p := at if at.x >= 0 else Vector2(edge_x(s) + (60 if s == 0 else -60), H / 2.0 + rng.randf_range(-60, 60))
	var u := BattleUnit.from_critter(c, s, p, rng)
	u.spawn = float(Rpg.PROG.get("send_in_time", 0.7))
	_init_style(u)
	side[s].append(u)
	made.append(u)
	if s == 0:
		participants[c.uid] = c
	emit("switch_in", {"unit": u})
	if started:
		_start_trait(u)
	if trainer_battle and _bench_healthy(s) == 0:
		emit("last_pokemon", {"side": s, "unit": u})
	for hk in entry_hazards[s]:
		if hk == "toxic_spikes":
			if not ("Poison" in u.types or "Steel" in u.types):
				add_status(u, "poison")
				emit("hazard_hit", {"unit": u, "kind": hk, "text": "POISONED BY THE SPIKES!"})
		elif hk == "stealth_rock":
			var eff := DB.effect("Rock", u.types)
			var hd := maxi(1, int(round(u.max_hp * 0.12 * eff)))
			u.hp = maxi(1, u.hp - hd)
			emit("hazard_hit", {"unit": u, "kind": hk, "amount": hd, "text": "STEALTH ROCK!"})
		elif hk == "spikes":
			if not ("Flying" in u.types):
				var hd2 := maxi(1, int(round(u.max_hp * 0.12)))
				u.hp = maxi(1, u.hp - hd2)
				emit("hazard_hit", {"unit": u, "kind": hk, "amount": hd2, "text": "SPIKES!"})
	return u


func _adventure_tick() -> void:
	style_cd = maxf(0.0, style_cd - tick)
	_ai_switch()
	for k in calls_cd.keys():
		calls_cd[k] = maxf(0.0, float(calls_cd[k]) - tick)
	focus_t = maxf(0.0, focus_t - tick)
	retreat_t = maxf(0.0, retreat_t - tick)
	for s in 2:
		if side[s].size() < active_max and _bench_healthy(s) > 0 and (s == 0 or not wild):
			if manual_replace[s]:
				var want: int = active_max - side[s].size()
				if need_pick[s] != want:
					need_pick[s] = want
					emit("need_pick", {"side": s, "count": want})
				continue
			if s == 1 and trainer_battle:
				if enemy_next == null:
					enemy_next = ai_pick(1)
					reveal_t = float(Rpg.CAP.party.get("reveal_time", 2.5))
					emit("enemy_next", {"critter": enemy_next})
				reveal_t -= tick
				if reveal_t <= 0:
					var nx := enemy_next
					enemy_next = null
					_spawn_from_bench(1, nx)
				continue
			reinforce_t[s] += tick
			if reinforce_t[s] >= float(Rpg.CAP.party.reinforce_delay):
				reinforce_t[s] = 0.0
				var nxt: Critter = bench[s].filter(func(c): return c.cur_hp > 0)[0]
				_spawn_from_bench(s, nxt)
		else:
			reinforce_t[s] = 0.0
	if not charm.is_empty():
		_update_charm()
	if not tether.is_empty():
		_update_tether()


func call_ready(k: String) -> bool:
	return float(calls_cd.get(k, 0.0)) <= 0.0


func call_left(k: String) -> float:
	return float(calls_cd.get(k, 0.0))


## Trainer Calls: focus (arg = enemy unit or null), guard, fall_back, item (arg = heal amount), switch (arg = [unit, bench critter]).
func trainer_call(k: String, arg = null) -> bool:
	if not call_ready(k) or over:
		return false
	var cd: Dictionary = Rpg.CAP.calls[k]
	match k:
		"focus":
			var foes := alive_units(1).filter(func(e): return not e.hidden)
			if foes.is_empty():
				return false
			focus_unit = arg if arg != null else foes[0]
			focus_t = float(cd.time)
			for u in alive_units(0):
				u.target = focus_unit
		"guard":
			for u in alive_units(0):
				if u.state in ["move", "recover"] and u.guard_meter > C.guard.cost_base:
					u.state = "guard"
					u.state_t = float(cd.time)
					emit("guard_up", {"unit": u})
		"fall_back":
			retreat_t = float(cd.time)
		"item":
			var us := alive_units(0)
			if us.is_empty():
				return false
			us.sort_custom(func(a, b): return float(a.hp) / a.max_hp < float(b.hp) / b.max_hp)
			if not capped_heal(us[0], int(arg)):
				return false
		"switch":
			var u: BattleUnit = arg[0]
			var c: Critter = arg[1]
			if u == null or u.hp <= 0 or c.cur_hp <= 0 or switch_block(u) != "":
				return false
			if u.src:
				u.src.cur_hp = u.hp
				u.src.bstatus = u.statuses.duplicate(true)
				bench[0].append(u.src)
			side[0].erase(u)
			u.alive = false
			emit("switch_out", {"unit": u})
			var nu := _spawn_from_bench(0, c, u.pos)
			nu.landing_guard = true
	calls_cd[k] = float(cd.cooldown)
	emit("call", {"call": k, "name": cd.name})
	return true


func wild_unit() -> BattleUnit:
	var w := alive_units(1)
	return w[0] if w.size() > 0 else null


func _try_flee(u: BattleUnit, dt: float) -> bool:
	var fl: Dictionary = Rpg.CAP.flee
	if u.state == "tethered" or u.boss or Rpg.is_legend(u.id):
		return false
	for sid in fl.blocked_by:
		if u.has_status(sid):
			u.fleeing = false
			return false
	if not u.fleeing:
		if float(u.hp) < float(u.max_hp) * float(fl.below) and rng.randf() < float(fl.chance_per_second) * dt:
			u.fleeing = true
			emit("flee_start", {"unit": u})
		return false
	u.pos.x += DB.TYPES[u.type].speed * float(fl.speed_mult) * dt
	u.face = 1
	u.moving = true
	_clamp(u)
	if u.pos.x >= W - C.arena.margin_x - 1:
		fled = true
		emit("fled", {"unit": u})
	return true


## Throws a charm at the wild critter. Returns false if it can't be thrown now.
func throw_charm(charm_id: String) -> bool:
	var t := wild_unit()
	if not wild or caught or t == null or not charm.is_empty() or not tether.is_empty():
		return false
	var start := Vector2(edge_x(0), H / 2.0 - 20)
	var cp: Dictionary = Rpg.CAP.throw
	charm = {"pos": start, "start": start, "target": t, "t": 0.0, "dur": maxf(0.3, start.distance_to(t.pos) / float(cp.speed)), "id": charm_id}
	emit("charm_throw", {"pos": start, "id": charm_id})
	return true


func _update_charm() -> void:
	var cp: Dictionary = Rpg.CAP.throw
	charm.t += tick
	var t: BattleUnit = charm.target
	var k: float = clampf(charm.t / charm.dur, 0.0, 1.0)
	var dest: Vector2 = t.pos + Vector2(0, -18)
	charm.pos = charm.start.lerp(dest, k) + Vector2(0, -sin(k * PI) * float(cp.arc_height))
	if k < 1.0:
		return
	var p: Vector2 = charm.pos
	var cid: String = charm.id
	charm = {}
	if t.hp <= 0:
		return
	var weak: bool = float(t.hp) < float(t.max_hp) * float(cp.weak_below)
	weak = weak or t.state == "stun" or t.guard_meter <= 0.0   # a guard-broken critter can't dodge the charm
	for sid in cp.weak_statuses:
		weak = weak or t.has_status(sid)
	var dch: float = float(DB.TYPES[t.type].dodge) * (float(cp.dodge_mult_weak) if weak else float(cp.dodge_mult_normal))
	var sure := bool(Rpg.CAP.charms.get(cid, {}).get("always", false))
	if not sure and (t.invuln > 0 or (t.can_act() and rng.randf() < dch)):
		var away := Vector2(0, 1 if rng.randf() < 0.5 else -1)
		t.state = "dodge"
		t.state_t = C.dodge.time
		t.invuln = C.dodge.invulnerable
		t.dash_v = away * C.dodge.speed
		emit("dodge", {"unit": t, "kind": "charm"})
		emit("charm_miss", {"pos": p})
		return
	var ch := Rpg.catch_chance(t, cid, lead, {"t": self.t, "night_or_cave": night_or_cave, "already_caught": already_caught})
	t.state = "tethered"
	t.fleeing = false
	t.dash_v = Vector2.ZERO
	tether = {"unit": t, "i": 0, "t": 0.0, "chance": ch, "bonus": 1.0, "graded": false, "charm": cid}
	emit("tether_start", {"unit": t, "chance": ch, "shiny": t.src != null and t.src.shiny})


func _update_tether() -> void:
	var st: Dictionary = Rpg.CAP.struggle
	var u: BattleUnit = tether.unit
	tether.t += tick
	if tether.t < float(st.shake_time):
		return
	var n := int(st.shakes)
	var p := pow(clampf(float(tether.chance) * 1.12, 0.0, 1.0), 1.0 / n)
	tether.t = 0.0
	tether.graded = false
	if rng.randf() < p:
		tether.i += 1
		emit("tether_shake", {"unit": u, "i": tether.i})
		if tether.i >= n:
			caught = true
			caught_ball = String(tether.get("charm", "tether_charm"))
			emit("caught", {"unit": u, "shiny": u.src != null and u.src.shiny})
			tether = {}
	else:
		emit("break_free", {"unit": u})
		tether = {}
		u.state = "move"
		u.invuln = float(st.break_invuln)
		change_stage(u, "spd", int(st.break_speed_stage), u)


## The player pressed the timing button during a struggle. Returns the grade name ("" = missed).
func timing_press() -> String:
	if tether.is_empty() or tether.graded:
		return ""
	tether.graded = true
	var diff: float = absf(float(Rpg.CAP.struggle.shake_time) - float(tether.t))
	for g in Rpg.CAP.timing.grades:
		if diff <= float(g.within):
			tether.bonus = maxf(float(tether.bonus), float(g.bonus))
			emit("timing", {"grade": g.name})
			return g.name
	emit("timing", {"grade": "Miss"})
	return ""


## Ring size for the timing UI: 1.0 at the start of a shake, 0.0 when it lines up.
func timing_ring() -> float:
	if tether.is_empty():
		return -1.0
	return clampf(1.0 - float(tether.t) / float(Rpg.CAP.struggle.shake_time), 0.0, 1.0)


# ------------------------------------------------------------------ battle styles

func _init_style(u: BattleUnit) -> void:
	if ai_styles[u.s]:
		u.style = u.pref_style
		if u.s == 1:
			u.style_points = enemy_style_points
	else:
		u.style = side_style[u.s]


## Player-chosen style for every active critter on a side (2 s cooldown). Returns false while cooling down.
func set_side_style(s: int, style: String) -> bool:
	if style_cd > 0 or not C.styles.has(style):
		return false
	style_cd = float(C.styles.cooldown)
	side_style[s] = style
	for u in alive_units(s):
		set_style(u, style)
	return true


func set_style(u: BattleUnit, style: String) -> void:
	u.style = style
	emit("style", {"unit": u, "style": style, "name": C.styles[style].name})


## x of a trainer's standing spot (arena edge, or the edge of the map when the battle is on a small map).
## Bigger field for adventure battles (combat.json adventure_arena). Call before setup_party.
func resize_arena(w: float, h: float) -> void:
	W = w
	H = h


func edge_x(s: int) -> float:
	if bounds.size.x > 0:
		return bounds.position.x + 30 if s == 0 else bounds.end.x - 30
	return 44.0 if s == 0 else W - 44.0


## Turns on the closing field, timed from the battle's time limit (call after setup_party / apply_encounter).
func enable_shrink() -> void:
	var S: Dictionary = C.shrink_field
	var clock := 180.0 if no_time_limit or time_limit > 1000.0 else time_limit
	shrink = {"start": clock * float(S.start_frac), "duration": clock * float(S.duration_frac), "min_frac": float(S.min_frac)}


## Playable area right now: the whole field, or the closing box once the shrinking field has started.
func field_rect() -> Rect2:
	var a: Dictionary = C.arena
	var full := bounds if bounds.size.x > 0 else Rect2(a.margin_x - 24, a.margin_top - 40, W - 2 * a.margin_x + 48, H - a.margin_top - a.margin_bottom + 56)
	if not shrink_on:
		return full
	var k := clampf((t - float(shrink.start)) / float(shrink.duration), 0.0, 1.0)
	var f := lerpf(1.0, float(shrink.min_frac), k * k * (3.0 - 2.0 * k))
	return Rect2(full.get_center() - full.size * f / 2.0, full.size * f)


## Shrinks the battle to a small map's floor and moves the critters onto it.
func fit_bounds(r: Rect2) -> void:
	bounds = r.intersection(Rect2(0, 0, W, H))
	for s in 2:
		var us: Array = side[s]
		for i in us.size():
			var u: BattleUnit = us[i]
			u.pos = Vector2(edge_x(s) + (110 if s == 0 else -110), bounds.get_center().y + (i - (us.size() - 1) / 2.0) * 70)
			_clamp(u)


# ------------------------------------------------------------------ party picks and switching

## Why this unit can't be switched out right now ("" = it can).
func switch_block(u: BattleUnit) -> String:
	if u == null:
		return "No critter is out."
	if u.has_status("root"):
		return "%s is Rooted and can't be switched out!" % (u.src.display_name() if u.src else u.name)
	if u.state == "tethered":
		return "It's tethered!"
	return ""


## The player chose who comes out after a faint (or a timeout chose for them).
func pick_replacement(s: int, c: Critter) -> bool:
	if need_pick[s] <= 0 or c == null or c.cur_hp <= 0 or not (c in bench[s]):
		return false
	need_pick[s] -= 1
	_spawn_from_bench(s, c)
	return true


## How well critter c does against the other side's active critter: >0 good, <0 bad.
func matchup(c: Critter, s: int) -> float:
	var foes := alive_units(1 - s)
	if foes.is_empty():
		return 0.0
	var f: BattleUnit = foes[0]
	var off := DB.effect(c.type, f.types)
	for mid in c.moves:
		if DB.MOVES.has(mid):
			off = maxf(off, DB.effect(DB.MOVES[mid].type, f.types))
	var def := DB.effect(f.basic.type, c.types)
	if not f.coverage.is_empty():
		def = maxf(def, DB.effect(f.coverage.type, c.types))
	return log(maxf(off, 0.125)) / log(2.0) - log(maxf(def, 0.125)) / log(2.0)


## Type-aware AI choice: counter the opponent's current critter, prefer healthier ones.
func ai_pick(s: int) -> Critter:
	var best: Critter = null
	var bs := -1e9
	for c in bench[s]:
		if c.cur_hp <= 0:
			continue
		var sc := matchup(c, s) * 2.0 + float(c.cur_hp) / float(maxi(1, c.hp))
		if sc > bs:
			bs = sc
			best = c
	return best


func _ai_switch() -> void:
	if wild or not trainer_battle or switch_iq <= 0:
		return
	ai_switch_t += tick
	if ai_switch_t < 4.0:
		return
	ai_switch_t = 0.0
	for u in alive_units(1):
		if u.src == null or switch_block(u) != "" or u.spawn > 0:
			continue
		if matchup(u.src, 1) <= -1.0 and rng.randf() < switch_iq:
			var c := ai_pick(1)
			if c and matchup(c, 1) > matchup(u.src, 1) + 0.5:
				u.src.cur_hp = u.hp
				u.src.bstatus = u.statuses.duplicate(true)
				bench[1].append(u.src)
				side[1].erase(u)
				u.alive = false
				emit("switch_out", {"unit": u})
				var nu := _spawn_from_bench(1, c, u.pos)
				nu.landing_guard = true
				return


# ------------------------------------------------------------------ abilities (combat.json traits)

func _norm_weather(w: String) -> String:
	match w:
		"sand":
			return "sandstorm"
		"hail":
			return "snow"
	return w


func _weather_matches(req: String) -> bool:
	var r := _norm_weather(req)
	if r == "":
		return true
	if weather == r:
		return true
	if r == "rain" and weather == "primordial_sea":
		return true
	if r == "sun" and weather == "desolate_land":
		return true
	return false


func _on_weather_changed() -> void:
	for s2 in 2:
		for uu in side[s2]:
			if uu.hp <= 0:
				continue
			for pt in uu.trait_parts():
				if pt.kind == "stage_start" and String(pt.get("weather", "")) != "" and _weather_matches(String(pt.weather)):
					if String(_w_boost_done.get(uu.uid, "")) != weather:
						_w_boost_done[uu.uid] = weather
						change_stage(uu, String(pt.stat), int(pt.amount), uu)
						_emit_ability(uu, String(pt.get("name", uu.trait_id)))


func _emit_ability(u: BattleUnit, text: String, cd := 0.0, extra := {}) -> void:
	if u == null or text == "":
		return
	if cd > 0.0:
		var k := "%d:%s" % [u.uid, text]
		if t - float(_ab_cd.get(k, -99.0)) < cd:
			return
		_ab_cd[k] = t
	var d := {"unit": u, "text": text}
	for ek in extra:
		d[ek] = extra[ek]
	emit("ability", d)


## Does an ability part apply to this move? Optional filters: type, types, kinds, poses.
func _part_matches(pt: Dictionary, mv: Dictionary) -> bool:
	if pt.has("type") and String(pt.type) != "" and mv.get("type", "") != pt.type:
		return false
	if pt.has("types") and not (mv.get("type", "") in pt.types):
		return false
	if pt.has("kinds"):
		var mk := String(mv.get("kind", ""))
		if mk == "proj":
			mk = "projectile"
		if not (mk in pt.kinds):
			return false
	if pt.has("poses") and not (mv.get("pose", "") in pt.poses):
		return false
	return true


## Damage multiplier from the attacker's "boost" ability parts (conditions: below, foe_below, weather).
func _boost(u: BattleUnit, t: BattleUnit, mv: Dictionary) -> float:
	var m := 1.0
	for pt in u.trait_parts():
		if pt.kind != "boost" or not _part_matches(pt, mv):
			continue
		if u.trait_id == "adaptability" and not (mv.get("type", "") in u.types):
			continue
		if pt.has("below") and u.hp > u.max_hp * float(pt.below):
			continue
		if pt.has("foe_below") and t.hp > t.max_hp * float(pt.foe_below):
			continue
		if pt.has("weather") and not _weather_matches(String(pt.weather)):
			continue
		var bm := float(pt.get("mult", 1.0))
		if bm > 1.01:
			m *= bm
			_emit_ability(u, String(pt.get("name", u.trait_id)), 6.0)
	return m


## Mega Evolution / Ascend: transforms mid-battle into a Mega or Ascended form (new sprite, stats, types, signature).
func _ascend(u: BattleUnit) -> void:
	var form := ""
	var is_mega := false
	if u.src != null and u.src.held != "":
		var mg: Dictionary = Rpg.ITEMS.get(u.src.held, {}).get("mega", {})
		if not mg.is_empty() and String(mg.get("for", "")) == u.id:
			form = String(mg.get("form", ""))
			is_mega = true
	if form == "":
		var pt := u.trait_part("ascend")
		form = String(pt.get("form", ""))
	if form == "" or not DB.DEFS.has(form):
		return
	var d: Dictionary = DB.DEFS[form]
	var old: Dictionary = DB.DEFS[u.id]
	u.id = form
	u.name = d.name
	u.size = float(d.get("size", u.size))
	u.weight = float(d.get("weight", u.weight))
	u.types = DB.types_of(form)
	u.type = u.types[0]
	var add_hp: int = maxi(0, int(d.hp) - int(old.hp)) * maxi(1, u.max_hp / maxi(1, int(old.hp)))
	buff(u, maxi(0, int(d.atk) - int(old.atk)), add_hp)
	u.energy = C.energy.max
	if d.has("trait") and String(d.trait) != "":
		u.trait_id = String(d.trait)
	if d.has("signature"):
		u.signature = DB.move(d.signature, u.type)
	var verb := " MEGA EVOLVED!" if is_mega else " ASCENDS!"
	emit("ascend", {"unit": u, "text": String(d.name).to_upper() + verb, "mega": is_mega})
