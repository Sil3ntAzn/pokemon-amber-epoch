extends Node2D
## Draws a BattleSim and turns its events into animation, particles, text, shake and sound.
## Logic never lives here: the sim is stepped at its fixed tick and only read.
## Coordinates are arena units (800 x 440); the parent scales this node to the screen.

signal finished(winner: int, damage: int)
signal sim_event(e: Dictionary)

const PX := 4.0 / 3.0           # one sprite pixel in arena units (= 2 screen px at 1.5x scale)
var sim: BattleSim
var speed := 1.0
var acc := 0.0
var intro := 0.85
var paused := false
var outro := 0.0
var done_emitted := false
var FX: Dictionary
var vis := {}                   # uid -> per-unit visual state
var parts: Array = []           # {pos, vel, life, max, col, size, grav}
var texts: Array = []
var rings: Array = []
var bolts: Array = []
var slashes: Array = []
var decals: Array = []
var corpses: Array = []
var ambient: Array = []
var callout := [null, null]
var move_banner := [null, null]  # last move per side, shown under that side's HUD panel
var ability_banner := [null, null] # B2W2 slide-in side Ability Callout plaques per side: {owner, name, col, life, max, age}
var shake := 0.0
var shield_flash: Array = []
var bg: Texture2D
var names := ["", ""]
var trainer_tex := [null, null]
var weather_name := ""
var flash_screen := 0.0
var calm := false              # Options "Calm camera": smaller shakes and flashes
var glow: Node2D               # additive-blend layer: beam halos, clash orb, shield glow
var glow_xf := Transform2D.IDENTITY
var charm_trail := PackedVector2Array()   # glowing arc behind a thrown charm (drawn on the glow layer)
var vfx              # decals, beams, hex shields, slashes, Primal ribbons, weather (arena_vfx.gd)
var env              # depth layers, footsteps, hazards, weather fade (arena_env.gd)
const WEATHER_VFX := {"sun": "sun", "desolate_land": "sun", "rain": "rain", "primordial_sea": "rain", "storm": "rain", "delta_stream": "wind", "sandstorm": "sand", "sand": "sand", "snow": "hail", "hail": "hail", "fog": "fog"}
var impact := {}               # knockout impact frame: white flash, black speed lines, silhouettes (like the reference stream)
var waves: Array = []
var banner := {}
var strikes: Array = []
var odds_charm := ""           # charm in hand -> show catch odds over the wild critter
var edge_tex := [null, null]   # trainer sprites at the arena edges (adventure)
var tint := Color.WHITE        # time-of-day tint for the backdrop
var ring := false              # trainer battle: worn ring and markers
var epic := {}                 # grand arena (legends, bosses): {color}. Light shafts, motes, a seal under the foe
var epic_motes: Array = []
var grades: Array = []
var intro_text := ""
var time_scale := 1.0           # slow motion while the party picker is open
var ground := false            # the overworld map is drawn underneath (adventure battles)
var adventure_hud := false
# ---- battle camera: frames the fighters, zooming in when they're close (effects.json "camera")
var cam_enabled := false
var cam_on := true
var cam_xf := Transform2D.IDENTITY
var cam_zoom := 1.0
var cam_focus := Vector2.ZERO     # the HUD is drawn by adv_battle.gd
var catch_fx := {}             # classic catch sequence: absorb, drop, shakes, caught / broke free (view only)
var sendins: Array = []        # charm arcs from a trainer to a critter popping out
var beams: Array = []
var recalls: Array = []
var cracks: Array = []          # ground cracks from stomps and quakes
var jaws: Array = []            # biting jaws closing on a target
var stars: Array = []           # punch / horn impact stars and big burst glyphs
var vfx_anims: Array = []       # PB Ranked multi-frame animated move VFX bursts (game/art/vfx/*.png)
var ko_stamps: Array = []       # PB Ranked comic "K.O.!" stamps over fainted fighters
var drain_tethers: Array = []   # PB Ranked curving emerald drain-heal streams (Drain Punch / Giga Drain)
var last_banner := {}           # PB Ranked "[TRAINER]'S LAST POKEMON!" dramatic banner
var mega_spot := {}             # PB Ranked Mega Evolution spotlight dim + rainbow Keystone orb
var scars: Array = []           # scorch stars and beam streaks that stay on the floor for a while
var draw_off := Vector2.ZERO     # this frame's shake offset (the env layers draw with it)
var clouds: Array = []          # storm clouds gathering over a lightning target
var cam_punch := 0.0            # PB Ranked dynamic zoom kick on big/crit/SE hits
var sig_dim := 0.0              # brief dramatic arena dim during signature/ultimate windups
var hit_flashes: Array = []     # additive anime impact bursts & 4-point cross-flares
var slash_arcs: Array = []      # curved anime melee crescent arcs with white-hot cores
var combo := [{"n": 0, "t": 0.0, "pop": 0.0}, {"n": 0, "t": 0.0, "pop": 0.0}]
const HIT_WORDS := ["BONK!", "WHAM!", "POW!", "THWACK!", "BAM!"]


func setup(s: BattleSim, left_name: String, right_name: String) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sim = s
	if glow == null:
		glow = Node2D.new()
		var gm := CanvasItemMaterial.new()
		gm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		glow.material = gm
		add_child(glow)
		glow.draw.connect(_draw_glow)
	if vfx == null:
		vfx = preload("res://scripts/view/arena_vfx.gd").new()
		vfx.arena_size = Vector2i(int(sim.W), int(sim.H))
		vfx.host = self
		add_child(vfx)
	vfx.set_weather(WEATHER_VFX.get(sim.weather, ""), 1e9)
	FX = Data.FX
	names = [left_name, right_name]
	trainer_tex = [Data.trainer_tex(left_name), Data.trainer_tex(right_name)]
	bg = Data.arena_tex(sim.arena.key)
	env = preload("res://scripts/view/arena_env.gd").new()
	env.setup(self, sim)
	weather_name = String(DB.COMBAT.weather.get(sim.weather, {"name": String(sim.weather).capitalize()}).name)
	var amb: Dictionary = FX.ambient.get(sim.arena.get("ambient", ""), {})
	for i in int(amb.get("count", 0)):
		ambient.append({"pos": Vector2(randf() * sim.W, randf() * sim.H), "alt": randf() < 0.3, "ph": randf() * TAU})
	for u in sim.all_units():
		_vis(u)
	Sfx.play("battle_start")


func skip() -> void:
	if sim.over:
		return
	sim.run_to_end()
	sim.events.clear()
	intro = 0.0
	parts.clear()
	texts.clear()


func _vis(u: BattleUnit) -> Dictionary:
	if not vis.has(u.uid):
		vis[u.uid] = {"flash": 0.0, "shield": 0.0, "after": [], "atk_t": 9.0, "last_state": "", "release_t": 9.0, "style_pose": 0.0}
	return vis[u.uid]


# ------------------------------------------------------------------ update

func _process(delta: float) -> void:
	if sim == null:
		return
	var dt := minf(delta, 0.05)
	var real_dt := dt / maxf(1.0, Engine.time_scale)
	if not impact.is_empty():   # the impact clock keeps running through the freeze and the camera's punch-in
		impact.t = float(impact.t) + dt
		if float(impact.t) > float(impact.dur) + 3.0:
			impact = {}
	_update_cam(dt)
	if env:
		env.step(dt)
	if paused:
		queue_redraw()
		if glow:
			glow.queue_redraw()
		return
	if intro > 0:
		intro = maxf(0.0, intro - real_dt)
		if intro <= 0:
			Sfx.play("fight")
	elif not impact.is_empty() and float(impact.t) < float(impact.dur):
		pass    # the battle freezes for the impact frame
	elif not sim.over:
		acc += dt * speed * time_scale
		var n := 0
		while acc >= sim.tick and not sim.over and n < 40:
			sim.step()
			acc -= sim.tick
			n += 1
		for e in sim.events:
			_on_event(e)
			sim_event.emit(e)
		sim.events.clear()
	else:
		outro += dt
		if outro > (3.2 if sim.caught and not catch_fx.is_empty() else 1.6) and not done_emitted:
			done_emitted = true
			finished.emit(sim.winner, sim.damage_to_loser())
	var fdt := dt * minf(speed, 2.0)
	if sim.hitstop > 0:
		fdt *= 0.15
	_update_fx(fdt, real_dt)
	queue_redraw()
	if glow:
		glow.queue_redraw()


func _update_fx(dt: float, real_dt: float) -> void:
	if not catch_fx.is_empty():
		catch_fx.t += real_dt
		if catch_fx.result == "free" and catch_fx.t - catch_fx.rt > 0.8:
			catch_fx = {}
	if not sim.charm.is_empty() and randf() < 0.7:   # sparkle trail behind a thrown charm
		_burst(sim.charm.pos, Color(CharmArt.look(String(sim.charm.get("id", "tether_charm"))).gem if CharmArt.look(String(sim.charm.get("id", ""))).gem != "rainbow" else "#ffffff"), {"count": 1, "speed": 30, "life": 0.4, "size": 3, "gravity": 0})
	for p in parts:
		p.life -= dt
		p.vel.y += p.grav * dt
		p.pos += p.vel * dt
		if p.has("spin"):
			p.rot += p.spin * dt
	for lst in [cracks, jaws, stars, scars, clouds]:
		for k in lst:
			k.life -= dt
	cracks = cracks.filter(func(k): return k.life > 0)
	jaws = jaws.filter(func(k): return k.life > 0)
	stars = stars.filter(func(k): return k.life > 0)
	scars = scars.filter(func(k): return k.life > 0)
	clouds = clouds.filter(func(k): return k.life > 0)
	parts = parts.filter(func(p): return p.life > 0)
	for t in texts:
		t.life -= dt
		t.pos.y -= 28 * dt
	texts = texts.filter(func(t): return t.life > 0)
	for r in rings:
		r.life -= dt
	rings = rings.filter(func(r): return r.life > 0)
	for b in bolts:
		b.life -= dt
	bolts = bolts.filter(func(b): return b.life > 0)
	for k in slashes:
		k.life -= dt
	slashes = slashes.filter(func(k): return k.life > 0)
	for k in corpses:
		k.life -= dt
	corpses = corpses.filter(func(k): return k.life > 0)
	for d in decals:
		if not ground:
			d.life -= dt * FX.events.decal.fade
	decals = decals.filter(func(d): return d.life > 0)
	for i in 2:
		if move_banner[i]:
			move_banner[i].life -= real_dt
			if move_banner[i].life <= 0:
				move_banner[i] = null
		if ability_banner[i]:
			ability_banner[i].life -= real_dt
			ability_banner[i].age = float(ability_banner[i].get("age", 0.0)) + real_dt
			if ability_banner[i].life <= 0:
				ability_banner[i] = null
		if callout[i]:
			callout[i].life -= dt
	for v in vis.values():
		v.flash = maxf(0.0, v.flash - dt)
		v.shield_pulse = maxf(0.0, float(v.get("shield_pulse", 0.0)) - dt)
		v.shield = maxf(0.0, v.shield - dt)
		v.atk_t += dt
		v.release_t += dt
		for a in v.after:
			a.life -= dt
		v.after = v.after.filter(func(a): return a.life > 0)
	for si in sendins:
		si.t += dt
	sendins = sendins.filter(func(x): return x.t < x.dur)
	for bm in beams:
		bm.life -= dt
	beams = beams.filter(func(x): return x.life > 0)
	for rc in recalls:
		rc.life -= dt
	recalls = recalls.filter(func(x): return x.life > 0)
	for v2 in vis.values():
		v2.style_pose = maxf(0.0, v2.get("style_pose", 0.0) - dt)
	for w in waves:
		w.life -= dt
	waves = waves.filter(func(w): return w.life > 0)
	for k in strikes:
		k.life -= dt
	strikes = strikes.filter(func(k): return k.life > 0)
	for va in vfx_anims:
		va.t = float(va.t) + dt
	vfx_anims = vfx_anims.filter(func(va): return float(va.t) < float(va.dur))
	for ks in ko_stamps:
		ks.life = float(ks.life) - real_dt
	ko_stamps = ko_stamps.filter(func(ks): return float(ks.life) > 0.0)
	for dr in drain_tethers:
		dr.life = float(dr.life) - dt
	drain_tethers = drain_tethers.filter(func(dr): return float(dr.life) > 0.0)
	if not last_banner.is_empty():
		last_banner.life = float(last_banner.life) - real_dt
		if float(last_banner.life) <= 0.0:
			last_banner = {}
	if not mega_spot.is_empty():
		mega_spot.life = float(mega_spot.life) - real_dt
		if float(mega_spot.life) <= 0.0:
			mega_spot = {}
	if not banner.is_empty():
		banner.life -= real_dt
		if banner.life <= 0:
			banner = {}
	shake = maxf(0.0, shake - real_dt * 30.0)
	flash_screen = maxf(0.0, flash_screen - real_dt * 3.0)
	cam_punch = maxf(0.0, cam_punch - real_dt * 0.45)
	sig_dim = maxf(0.0, sig_dim - real_dt * 1.4)
	for hf in hit_flashes:
		hf.life = float(hf.life) - dt
	hit_flashes = hit_flashes.filter(func(hf): return float(hf.life) > 0.0)
	for sa in slash_arcs:
		sa.life = float(sa.life) - dt
	slash_arcs = slash_arcs.filter(func(sa): return float(sa.life) > 0.0)
	for ci in 2:
		combo[ci].pop = maxf(0.0, float(combo[ci].pop) - real_dt * 4.5)
		if int(combo[ci].n) > 0:
			combo[ci].t = float(combo[ci].t) - real_dt
			if float(combo[ci].t) <= 0.0:
				combo[ci].n = 0
	for mb_i in 2:
		if move_banner[mb_i]:
			move_banner[mb_i].age = float(move_banner[mb_i].get("age", 0.0)) + real_dt
	var amb: Dictionary = FX.ambient.get(sim.arena.get("ambient", ""), {})
	for a in ambient:
		a.ph += real_dt
		a.pos.y += float(amb.fall) * real_dt
		a.pos.x += (float(amb.drift) + sin(a.ph * 1.3) * 6.0) * real_dt
		a.pos.x = fposmod(a.pos.x, sim.W)
		a.pos.y = fposmod(a.pos.y, sim.H)
	# energy gathering in during a windup, in the move's own shape
	for u in sim.all_units():
		var vv := _vis(u)
		if u.state == "windup" and vv.has("mv") and randf() < 0.6:
			var vf := _vfx_of(vv.mv)
			if not vf.is_empty():
				var a := randf() * TAU
				var from: Vector2 = u.pos + Vector2(0, -18) + Vector2(cos(a), sin(a)) * 34.0
				parts.append({"pos": from, "vel": (u.pos + Vector2(0, -18) - from) * 3.2, "life": 0.3, "max": 0.3, "col": Color(String(vf.get("c1", "#ffe082"))),
					"size": 3.5, "grav": 0, "shape": String(vf.get("shape", "star")), "rot": a, "spin": 0.0})
	# dodge after-images
	for u in sim.all_units():
		if u.state == "dodge" or u.state == "dash":
			var v := _vis(u)
			if v.after.is_empty() or v.after[-1].pos.distance_to(u.pos) > 8:
				v.after.append({"pos": u.pos, "life": FX.events.dodge.afterimage_life, "anim": "dodge" if u.state == "dodge" else "attack", "face": u.face})


# ------------------------------------------------------------------ events -> effects

func _burst(pos: Vector2, col: Color, p: Dictionary, mult := 1.0) -> void:
	for i in int(p.get("count", 8) * mult):
		var a := randf() * TAU
		var v: float = p.get("speed", 100) * (0.3 + randf())
		parts.append({"pos": pos, "vel": Vector2(cos(a), sin(a)) * v + Vector2(0, -40), "life": p.get("life", 0.5) * (0.6 + randf() * 0.5),
			"max": p.get("life", 0.5), "col": col, "size": p.get("size", 3) * (0.7 + randf() * 0.6), "grav": p.get("grav", p.get("gravity", 200))})


func _text(pos: Vector2, s: String, col: Color, big := false, life := 1.0) -> void:
	var p := pos + Vector2(randf_range(-6, 6), 0)
	for _pass in 6:
		var clash := false
		for t in texts:
			if absf(t.pos.x - p.x) < 74.0 and absf(t.pos.y - p.y) < 22.0:
				p.y -= 24.0
				clash = true
				break
		if not clash:
			break
	texts.append({"pos": p, "text": s, "col": col, "life": life, "big": big, "max": life})


func _shake(v: float) -> void:
	shake = maxf(shake, v * (0.25 if calm else 1.0))


func _on_event(e: Dictionary) -> void:
	if env and String(e.e).begins_with("hazard_"):
		env.on_event(e)
		return
	var E: Dictionary = FX.events
	var u: BattleUnit = e.get("unit")
	match e.e:
		"windup":
			var v := _vis(u)
			v.atk_t = 0.0
			v.mv = e.move
			if String(e.move.get("vfx", "")) == "lightning" and e.move.get("kind", "") == "bolt" and u.target:
				clouds.append({"pos": u.target.pos + Vector2(0, -96), "life": float(e.move.windup) + 0.5, "dur": float(e.move.windup) + 0.5, "unit": u.target})
			var col := Data.type_color(e.move.type)
			move_banner[u.s] = {"text": String(e.move.name).to_upper() + "!", "life": 1.8, "age": 0.0, "col": col, "sig": bool(e.signature or float(e.move.get("power", 0)) >= 75.0)}
			_burst(u.pos + Vector2(0, -20), col, E.windup, 1.8 if e.signature else 1.2)
			if e.signature or float(e.move.get("power", 0)) >= 75.0:
				sig_dim = maxf(sig_dim, 0.32 if e.signature else 0.18)
				rings.append({"pos": u.pos + Vector2(0, -18), "r0": 46.0, "r1": 6.0, "life": e.move.windup, "dur": e.move.windup, "col": col, "thick": 3.0})
				rings.append({"pos": u.pos + Vector2(0, -18), "r0": 28.0, "r1": 4.0, "life": e.move.windup * 0.85, "dur": e.move.windup * 0.85, "col": Color.WHITE, "thick": 2.0})
				hit_flashes.append({"pos": u.pos + Vector2(0, -20), "col": col, "life": 0.24, "max": 0.24, "r": 36.0, "cross": true})
				if e.signature:
					Sfx.play("charge")
				if env:
					env.pulse_arena(col, 0.65 if e.signature else 0.35)
		"release":
			_vis(u).release_t = 0.0
			_pose_release(u, e.move)
			if e.move.has("energy") and e.get("target") and String(e.move.get("vfx", "beam")) in ["beam", "lightning", "psy"] and e.move.kind in ["bolt", "projectile", "pulse"]:
				var dirv: Vector2 = (e.target.pos - u.pos).normalized()
				var tc := Data.type_color(e.move.type)
				vfx.spawn_beam(str(u.uid), u.pos + Vector2(0, -20), u.pos + Vector2(0, -20) + dirv * sim.W * 1.2, float(e.move.get("power", 60)),
					tc.darkened(0.15), tc.lightened(0.35), 22.0, 0.5)
				_shake(7)
			match e.move.kind:
				"projectile", "spray":
					Sfx.play("shoot_" + e.move.fx)
				"melee", "dash":
					Sfx.play("whoosh")
				"self":
					Sfx.play("buff")
		"callout":
			callout[e.side] = {"text": e.text, "life": FX.events.callout.life, "sig": e.signature}
		"bolt":
			var bfrom: Vector2 = e.from
			if String(e.move.get("vfx", "")) == "lightning" and e.get("target"):
				bfrom = e.target.pos + Vector2(randf_range(-10, 10), -96)
			var bcol := Data.type_color(e.color_type) if e.has("color_type") else (Color(_vfx_of(e.move).c1) if not _vfx_of(e.move).is_empty() else Data.fx_color(e.move.fx))
			var bto: Vector2 = e.to + (Vector2(randf_range(-34, 34), 0) if e.miss else Vector2.ZERO)
			bolts.append({"a": bfrom, "b": bto, "life": E.bolt.life, "seed": randi(), "col": bcol})
			hit_flashes.append({"pos": bto, "col": bcol, "life": 0.22, "max": 0.22, "r": 38.0, "cross": true})
			if vfx and not e.miss:
				vfx.spawn_sparks(bto, bcol, 10, 240.0)
			Sfx.play("zap")
		"beam":
			var bm_mv: Dictionary = e.move
			var bm_vf := _vfx_of(bm_mv)
			var bm_col := Data.type_color(String(bm_mv.get("type", u.type if u else "Normal")))
			var bm_from: Vector2 = e.from
			var bm_to: Vector2 = e.to + (Vector2(randf_range(-38, 38), randf_range(-18, 18)) if e.get("miss", false) else Vector2.ZERO)
			var bm_big := bm_mv.has("energy") or float(bm_mv.get("power", 1.0)) >= 1.25
			var bm_w := 28.0 if bm_big else 18.0
			var bm_dur := 0.56 if bm_big else 0.42
			beams.append({"a": bm_from, "b": bm_to, "col": bm_col, "life": bm_dur})
			if vfx:
				vfx.spawn_beam(str(u.uid if u else 0), bm_from, bm_to, float(bm_mv.get("power", 1.0)) * 80.0,
					bm_col.darkened(0.15), bm_col.lightened(0.35), bm_w, bm_dur, bm_big)
				if not e.get("miss", false):
					vfx.spawn_sparks(bm_to, bm_col.lightened(0.3), 16 if bm_big else 10, 260.0)
			hit_flashes.append({"pos": bm_from, "col": bm_col, "life": 0.24, "max": 0.24, "r": 36.0 if bm_big else 24.0, "cross": true})
			hit_flashes.append({"pos": bm_to, "col": bm_col, "life": 0.30, "max": 0.30, "r": 56.0 if bm_big else 38.0, "cross": true})
			if not e.get("miss", false) and not bm_vf.is_empty():
				_vimpact(bm_vf, bm_to + Vector2(0, 14), u.face if u else 1, bm_big)
			_shake(7.5 if bm_big else 4.5)
			Sfx.play("nova" if bm_big else "pulse")
		"self_buff":
			if u:
				var sb_mv: Dictionary = e.move
				var sb_vf := _vfx_of(sb_mv)
				var sb_col := Data.type_color(String(sb_mv.get("type", u.type)))
				var sb_pos := u.pos + Vector2(0, -18)
				var sb_sheet := String(sb_vf.get("sheet", "buff"))
				if sb_mv.has("weather"):
					sb_sheet = String({"sun": "sun", "rain": "rain", "sandstorm": "sand", "sand": "sand", "snow": "ice", "hail": "ice"}.get(String(sb_mv.weather), sb_sheet))
				elif sb_mv.get("barrier", false) or String(sb_mv.get("vfx", "")) == "shield":
					sb_sheet = "shield"
					if vfx:
						vfx.spawn_hex_shield(sb_pos, 0.0 if u.face > 0 else PI, 44.0, Color("#5ce8ff"), 0.75)
				vfx_anims.append({"pos": sb_pos, "sheet": sb_sheet, "t": 0.0, "dur": 0.52, "size": 152.0, "face": u.face})
				rings.append({"pos": u.pos + Vector2(0, 2), "r0": 10.0, "r1": 62.0, "life": 0.45, "dur": 0.45, "col": sb_col, "thick": 3.5, "flat": true})
				rings.append({"pos": sb_pos, "r0": 8.0, "r1": 52.0, "life": 0.38, "dur": 0.38, "col": Color.WHITE, "thick": 2.2})
				if not sb_vf.is_empty():
					_vparts(sb_pos, sb_vf, int(sb_vf.get("n", 10)), 125.0, 0.55, true)
				else:
					_burst(sb_pos, sb_col, {"count": 12, "speed": 100, "life": 0.5, "size": 3, "gravity": -80})
		"pulse_warn":
			rings.append({"pos": e.pos + Vector2(0, -14), "r0": e.radius + 6.0, "r1": 4.0, "life": E.pulse.warn_time, "dur": E.pulse.warn_time, "col": Data.fx_color(e.move.fx), "thick": 2.0})
			Sfx.play("pulse_charge")
		"pulse":
			var pvf := _vfx_of(e.move)
			rings.append({"pos": e.pos + Vector2(0, -14), "r0": 6.0, "r1": e.radius + 14.0, "life": E.pulse.ring_time, "dur": E.pulse.ring_time, "col": Color(pvf.c1) if not pvf.is_empty() else Data.fx_color(e.move.fx), "thick": E.pulse.thick})
			if not pvf.is_empty():
				_vimpact(pvf, e.pos, 1, true)
			vfx.stamp_crater(e.pos + Vector2(0, 4), minf(48.0, float(e.radius) * 0.45), 6)
			Sfx.play("pulse")
		"nova":
			var col := Data.type_color(e.move.type)
			rings.append({"pos": u.pos + Vector2(0, -14), "r0": 10.0, "r1": e.radius, "life": E.nova.ring_time, "dur": E.nova.ring_time, "col": col, "thick": E.nova.thick})
			var nvf := _vfx_of(e.move)
			if nvf.is_empty():
				_burst(u.pos + Vector2(0, -14), col, {"count": 18, "speed": 200, "life": 0.5, "size": 3, "gravity": 0})
			else:
				_vparts(u.pos + Vector2(0, -14), nvf, int(nvf.n) * 2, e.radius * 2.2, 0.5)
				if nvf.impact == "crack":
					cracks.append({"pos": u.pos + Vector2(0, 4), "life": 0.9, "seed": randi(), "col": Color(nvf.c1).darkened(0.4), "r": e.radius})
			_shake(E.nova.shake)
			Sfx.play("nova")
		"impact":
			var mv: Dictionary = e.move
			var ivf := _vfx_of(mv)
			var icol := Data.type_color(mv.get("type", u.type))
			hit_flashes.append({"pos": e.target.pos + Vector2(0, -18), "col": icol, "life": 0.22, "max": 0.22, "r": 42.0, "cross": float(mv.get("power", 0)) >= 65.0})
			if not ivf.is_empty():
				_vcontact(ivf, e.target.pos, u.face)
				_vimpact(ivf, e.target.pos, u.face)
				Sfx.play("claw" if ivf.contact in ["jaws", "slash"] else "slam")
				if ivf.contact in ["jaws", "slash"]:
					vfx.stamp_claw_gouge(e.target.pos + Vector2(0, 4), 0.4 * u.face, 34.0, 3)
					slash_arcs.append({"pos": e.target.pos + Vector2(-u.face * 10, -18), "ang": -0.35 if u.face > 0 else PI + 0.35, "r": 48.0, "col": icol, "life": 0.22, "max": 0.22, "face": u.face})
				else:
					vfx.stamp_crater(e.target.pos + Vector2(0, 4), 18.0, 4)
			elif mv.fx == "slam" or mv.kind == "dash":
				rings.append({"pos": e.target.pos, "r0": 6.0, "r1": E.slam.ring, "life": 0.3, "dur": 0.3, "col": Color(E.slam.color), "thick": 3.0, "flat": true})
				_burst(e.target.pos, Color("#a08a50"), E.slam.particles)
				vfx.stamp_crater(e.target.pos + Vector2(0, 4), 22.0, 5)
				Sfx.play("slam")
			else:
				vfx.spawn_slash(e.target.pos + Vector2(-u.face * 30, -18), 0.0 if u.face > 0 else PI, 48.0, icol)
				slash_arcs.append({"pos": e.target.pos + Vector2(-u.face * 12, -18), "ang": -0.25 if u.face > 0 else PI + 0.25, "r": 46.0, "col": icol, "life": 0.20, "max": 0.20, "face": u.face})
				Sfx.play("claw")
		"hit":
			if e.get("guarded", false) and u and u.braced:
				vfx.pulse_shield_hit(int(_vis(u).get("shield_id", -1)))
				Sfx.play("parry", -2.0, 0.02)   # crystal ping: a braced hex shield caught the hit
			var t: BattleUnit = u
			var v := _vis(t)
			v.flash = E.hit.flash
			v.flash_col = Color.WHITE
			var col := Data.type_color(e.type) if e.type != "" else Color("#ffb35c")
			var is_crit := bool(e.get("crit", false))
			var is_big := bool(e.se) or is_crit or int(e.amount) >= 26
			if e.get("src") != null and not e.get("guarded", false):
				var atk_s: int = int(e.src.s)
				if atk_s == 0 or atk_s == 1:
					combo[atk_s].n = int(combo[atk_s].n) + 1
					combo[atk_s].t = 2.6
					combo[atk_s].pop = 1.0
			_burst(t.pos + Vector2(0, -16), col, E.super.particles if is_big else E.hit.particles, 1.35 if is_big else 1.1)
			hit_flashes.append({"pos": t.pos + Vector2(0, -18), "col": col, "life": 0.26 if is_big else 0.18, "max": 0.26 if is_big else 0.18, "r": 54.0 if is_big else 30.0, "cross": is_big})
			if vfx:
				vfx.spawn_sparks(t.pos + Vector2(0, -18), col.lightened(0.25), 16 if is_big else 8, 320.0 if is_big else 210.0)
				if is_big:
					vfx._spawn_shockwave(t.pos + Vector2(0, -18), 76.0 if (e.se or is_crit) else 52.0, col, 0.28)
			if e.get("vfx", "") != "" and not e.get("kind", "") in ["melee", "dash", "pulse", "nova", "beam"] and FX.vfx.has(e.vfx):
				_vimpact(FX.vfx[e.vfx], t.pos, e.src.face if e.src else 1, e.se or is_crit)
			var dmg_col := Color("#8fd4ff") if e.guarded else (Color("#ff9e2c") if is_crit else (Color("#ffe44d") if e.se else (Color("#b6c4e0") if e.get("weak", false) else Color.WHITE)))
			_text(t.pos + Vector2(0, -44), "%d" % e.amount, dmg_col, true)
			texts[-1].dmg = true
			if is_big:
				texts[-1].big_dmg = true
			rings.append({"pos": t.pos + Vector2(0, -16), "r0": 4.0, "r1": 38.0 if is_big else 24.0, "life": 0.28, "dur": 0.28, "col": Color.WHITE, "thick": 2.5})
			rings.append({"pos": t.pos + Vector2(0, -16), "r0": 2.0, "r1": 52.0 if is_big else 32.0, "life": 0.4, "dur": 0.4, "col": col, "thick": 3.5})
			if is_crit:
				_text(t.pos + Vector2(0, -86), "CRITICAL!", Color("#ff7a3d"), true, 1.1)
				_shake(E.super.shake * 1.2)
				cam_punch = maxf(cam_punch, 0.09)
				flash_screen = maxf(flash_screen, 0.24)
				sim.hitstop = maxf(sim.hitstop, 0.055)
			if e.se:
				_text(t.pos + Vector2(0, -68), "SUPER EFFECTIVE!", Color(E.super.text_color), true, 1.2)
				_shake(E.super.shake * 1.15)
				cam_punch = maxf(cam_punch, 0.08)
				flash_screen = maxf(flash_screen, 0.20)
				sim.hitstop = maxf(sim.hitstop, 0.05)
				Sfx.play("hit_super")
			else:
				Sfx.play("hit_guarded" if e.guarded else "hit")
				if is_big:
					sim.hitstop = maxf(sim.hitstop, 0.025)
				if e.get("weak", false):
					_text(t.pos + Vector2(0, -64), "NOT VERY EFFECTIVE", Color("#ffd23f"), true, 1.0)
			if randf() < (0.45 if is_big else 0.25):
				_text(t.pos + Vector2(randf_range(-30, 30), -30), HIT_WORDS[randi() % HIT_WORDS.size()], Color("#fff4c2") if is_big else Color("#ffffff"), false, 0.6)
			if is_big and env:
				env.pulse_arena(col, 0.85 if (e.se or is_crit) else 0.45)
			if e.amount >= E.hit.shake_min_damage:
				_shake(minf(E.hit.shake_max, e.amount * E.hit.shake_per_damage))
		"decal":
			decals.append({"pos": e.pos, "col": Data.type_color(e.type).darkened(E.decal.darken), "r": 8 + randf() * 10, "seed": randi(), "life": E.decal.life})
			if decals.size() > int(E.decal.max) * (3 if ground else 1):
				decals.pop_front()
		"miss":
			_text(e.pos + Vector2(0, -20), "MISS", Color("#cfd3ff"), true, 0.7)
			_burst(e.pos, Color("#cfd3ff"), {"count": 5, "speed": 60, "life": 0.4, "size": 2, "gravity": 0})
		"dodge":
			_text(u.pos + Vector2(0, -44), E.dodge.text, Color(E.dodge.text_color))
			Sfx.play("dodge")
		"guard_up":
			if e.get("brace", false):
				_vis(u).shield_id = vfx.spawn_hex_shield(u.pos + Vector2(0, -24), 0.0 if u.face > 0 else PI, 44.0, Color("38e8ff"), float(DB.COMBAT.manual.brace_time) + 0.1)
			_vis(u).shield = E.guard.shield_time
			Sfx.play("brace" if e.get("brace", false) else "guard")
		"brace_catch":
			_text(u.pos + Vector2(0, -70), "PERFECT BRACE!", Color("#7ff0ff"), true, 0.9)
			Sfx.play("charge")
			var bp: Vector2 = u.pos + Vector2(0, -24)   # golden parry: the shield flashes, gold and cyan rings, a spray of sparks
			if vfx.has_shield(int(_vis(u).get("shield_id", -1))):
				vfx.pulse_shield_hit(int(_vis(u).shield_id))
			vfx._spawn_shockwave(bp, 105.0, Color("#ffe066"), 0.34)
			vfx._spawn_shockwave(bp, 140.0, Color("#38e8ff"), 0.42)
			vfx.spawn_sparks(bp, Color("#ffe066"), 20, 380.0)
		"guard_hit":
			_vis(u).shield = E.guard.shield_time
			_burst(u.pos + Vector2(u.face * 14, -18), Color(E.guard.color), E.guard.particles)
			_text(u.pos + Vector2(0, -60), E.guard.text, Color(E.guard.text_color))
			Sfx.play("guard_hit")
		"guard_break":
			_burst(u.pos + Vector2(0, -18), Color(E.guard_break.color), E.guard_break.particles)
			_text(u.pos + Vector2(0, -60), E.guard_break.text, Color(E.guard_break.text_color))
			_shake(E.guard_break.shake)
			Sfx.play("guard_break")
		"beam_clash":
			var mid: Vector2 = (e.a.pos + e.b.pos) / 2.0 + Vector2(0, -20)
			_text(mid + Vector2(0, -30), "BEAM CLASH!", Color(E.clash.text_color), true, 1.5)
			_shake(E.clash.shake)
			flash_screen = 0.4
			Sfx.play("clash")
			Sfx.play("beam_clash", -4.0, 0.0)
		"beam_clash_end":
			var wp: Vector2 = e.loser.pos + Vector2(0, -20)
			var wc := Data.type_color(e.move.type)
			vfx.spawn_beam(str(e.winner.uid), e.winner.pos + Vector2(0, -20), wp, 100.0, wc.darkened(0.15), wc.lightened(0.35), 30.0, 0.55)
			vfx.stamp_crater(e.loser.pos + Vector2(0, 4), 40.0, 8)
			_burst(wp, Color.WHITE, E.clash.particles)
			_shake(E.clash.shake * 1.5)
			flash_screen = 0.6
		"capped":
			_text(u.pos + Vector2(0, -70), e.text, Color("#ffb3b3"), true, 0.9)
		"clash":
			var p: Vector2 = e.pos
			_burst(p, Color(E.clash.color), E.clash.particles)
			_burst(p, Color(E.clash.core), {"count": 10, "speed": 90, "life": 0.3, "size": 4, "gravity": 0})
			rings.append({"pos": p, "r0": 4.0, "r1": E.clash.ring, "life": 0.3, "dur": 0.3, "col": Color(E.clash.core), "thick": 4.0})
			_text(p + Vector2(0, -24), E.clash.text, Color(E.clash.text_color), true)
			_shake(E.clash.shake)
			flash_screen = 0.5
			Sfx.play("clash")
		"block":
			_burst(u.pos + Vector2(0, -16), Color(E.block.color), E.block.particles)
			rings.append({"pos": u.pos + Vector2(0, -16), "r0": 20.0, "r1": E.block.ring, "life": 0.35, "dur": 0.35, "col": Color(E.block.color), "thick": 3.0})
			_text(u.pos + Vector2(0, -44), E.block.text, Color(E.block.text_color))
			Sfx.play("block")
		"barrier":
			_text(u.pos + Vector2(0, -44), "Barrier!", Color("#fff4a3"))
			Sfx.play("buff")
		"buff":
			if e.atk != 0 or e.hp != 0:
				_text(u.pos + Vector2(0, -44), "+%d/+%d" % [e.atk, e.hp], Color("#7dffb0"))
				Sfx.play("buff")
		"heal":
			_text(u.pos + Vector2(0, -44), "+%d" % e.amount, Color("#7dffb0"), true)
			_text(u.pos + Vector2(0, -62), e.text, Color.WHITE)
		"immune":
			_text(u.pos + Vector2(0, -44), "Immune", Color("#cfd3ff"))
		"status":
			var sd: Dictionary = DB.COMBAT.statuses[e.id]
			_text(u.pos + Vector2(0, -62), "IS %s!" % {"burn": "BURNED", "shock": "SHOCKED", "sleep": "ASLEEP", "poison": "POISONED", "root": "ROOTED", "daze": "DAZED", "fear": "AFRAID"}.get(String(e.id), String(sd.name).to_upper()), Color("#ffd23f"), true, 1.1)
			_burst(u.pos + Vector2(0, -18), Color(sd.color), {"count": 8, "speed": 60, "life": 0.5, "size": 2, "gravity": -60})
			Sfx.play("status")
		"stage":
			var up: bool = e.amount > 0
			var word: String = {"atk": "Attack", "def": "Defense", "spd": "Speed"}[e.stat]
			_text(u.pos + Vector2(0, -52), "%s %s%s" % [word, "up" if up else "down", "!" if absi(e.amount) > 1 else ""], Color(E.stage_up.text_color if up else E.stage_down.text_color))
			Sfx.play("stat_up" if up else "stat_down")
		"stall":
			_text(u.pos + Vector2(0, -52), "Stalled!", Color(DB.COMBAT.statuses.shock.color))
		"ability":
			var ab_txt := String(e.text)
			var ab_low := ab_txt.to_lower()
			var ab_col := Color("#ffe680")
			var upos := u.pos + Vector2(0, -18)
			var ab_sheet := "buff"
			if String(e.get("ab_kind", "")) == "weather" or ab_low in ["drizzle", "primordial sea", "drought", "desolate land", "delta stream", "sand stream", "snow warning", "air lock", "amber sky", "ozone reign", "dust bringer", "tide bringer", "snowfall", "glacial heart", "extinction event", "storm bringer", "storm crown", "sunrise", "undertow", "overcast", "bulwark", "vigil", "kiln heart", "stratosphere"]:
				var wkey := String(e.get("weather", sim.weather))
				ab_col = {"rain": Color("#5ac8ff"), "primordial_sea": Color("#2a8cff"), "sun": Color("#ffba3b"), "desolate_land": Color("#ff6a1a"), "delta_stream": Color("#56f2a8"), "sandstorm": Color("#e0b25c"), "snow": Color("#a8ebff"), "storm": Color("#ffe04a"), "fog": Color("#a48cff")}.get(wkey, Color("#ffe680"))
				ab_sheet = String({"rain": "rain", "primordial_sea": "rain", "sun": "sun", "desolate_land": "sun", "delta_stream": "wind", "sandstorm": "sand", "snow": "ice", "storm": "lightning", "fog": "ghost"}.get(wkey, "buff"))
				rings.append({"pos": upos, "r0": 12.0, "r1": 165.0, "life": 0.55, "dur": 0.55, "col": ab_col, "thick": 4.5})
				rings.append({"pos": upos, "r0": 6.0, "r1": 110.0, "life": 0.42, "dur": 0.42, "col": Color.WHITE, "thick": 2.5})
				_burst(upos, ab_col, {"count": 20, "speed": 140, "life": 0.65, "size": 3, "gravity": -40})
				if vfx:
					vfx.add_shake(6.0 if wkey in ["primordial_sea", "desolate_land", "delta_stream"] else 3.5)
			elif ab_low in ["intimidate", "pressure", "menace", "unnerve", "tyrant crown"]:
				ab_col = Color("#ff5c7a")
				ab_sheet = "dark"
				rings.append({"pos": upos, "r0": 8.0, "r1": 115.0, "life": 0.45, "dur": 0.45, "col": ab_col, "thick": 3.5})
				_burst(upos, ab_col, {"count": 14, "speed": 110, "life": 0.5, "size": 3, "gravity": 20})
			elif ab_low in ["multiscale", "sturdy", "thick fat", "wonder guard", "levitate", "bulwark", "stonewill", "shell armor", "battle armor", "solid rock", "amber eternity", "amber oracle", "living memory", "clear body", "hover", "grounded", "sky sovereign", "soundproof", "rock head"]:
				ab_col = Color("#6be8ff")
				ab_sheet = "shield"
				if vfx:
					vfx.spawn_hex_shield(upos, 0.0 if u.face > 0 else PI, 38.0, ab_col, 0.55)
				rings.append({"pos": upos, "r0": 10.0, "r1": 74.0, "life": 0.4, "dur": 0.4, "col": ab_col, "thick": 3.0})
			elif ab_low in ["rough skin", "iron barbs", "static", "flame body", "poison point", "effect spore", "cursed body", "bramble coat", "ember hide", "static fur", "toxic spines", "chill hide", "fluff spores"]:
				ab_col = Color("#ff9248")
				ab_sheet = "impact"
				_burst(upos, ab_col, {"count": 14, "speed": 130, "life": 0.4, "size": 3, "gravity": 60})
			elif ab_low in ["regenerator", "rain dish", "harvest", "regrowth", "water absorb", "volt absorb", "flash fire", "sap sipper", "storm drain", "lightning rod", "soak skin", "ember eater", "leaf eater", "primordial soup", "living grove"]:
				ab_col = Color("#6bff9e")
				ab_sheet = "heal"
				_burst(upos, ab_col, {"count": 12, "speed": 70, "life": 0.55, "size": 3, "gravity": -90})
			else:
				# Offensive / Stat / Signature ability aura burst (Moxie, Blaze, Speed Boost, Guts, Tough Claws, Swift Swim, etc.)
				ab_col = Color("#ffd54f")
				ab_sheet = "buff"
				rings.append({"pos": upos, "r0": 8.0, "r1": 85.0, "life": 0.4, "dur": 0.4, "col": ab_col, "thick": 3.0})
				_burst(upos, ab_col, {"count": 14, "speed": 95, "life": 0.48, "size": 3, "gravity": -80})
			vfx_anims.append({"pos": upos, "sheet": ab_sheet, "t": 0.0, "dur": 0.46, "size": 128.0, "face": u.face})
			# Authentic B2W2 slide-in side Ability Callout plaque!
			if u.s == 0 or u.s == 1:
				ability_banner[u.s] = {"owner": _nm(u).to_upper() + "'S", "name": ab_txt.to_upper() + "!", "col": ab_col, "life": 2.35, "max": 2.35, "age": 0.0}
			_text(u.pos + Vector2(0, -64), ab_txt, ab_col, true, 0.95)
			Sfx.play("ability_pop", -6.0, 0.0)
		"summon":
			_vis(u)
			rings.append({"pos": u.pos + Vector2(0, -14), "r0": 4.0, "r1": E.summon.ring, "life": 0.4, "dur": 0.4, "col": Color.WHITE, "thick": 3.0})
			_burst(u.pos + Vector2(0, -14), Data.type_color(u.type), E.summon.particles)
			Sfx.play("summon")
		"faint":
			var IMP: Dictionary = FX.get("impact_frame", {})
			if IMP.get("enabled", true):
				var killer: BattleUnit = null
				for s2 in 2:
					for o in sim.side[s2]:
						if u.killed_by != null and o.src == u.killed_by:
							killer = o
				impact = {"u": u, "killer": killer, "t": 0.0, "dur": float(IMP.get("time", 0.4)), "seed": randi()}
				Sfx.play("hit_super")
				Sfx.play("impact_frame", -2.0, 0.0)   # sub-bass drop under the knockout frame
			if adventure_hud:
				banner = {"text": "%s FAINTED!" % _nm(u).to_upper(), "life": 1.6}
			ko_stamps.append({"pos": u.pos + Vector2(0, -48), "life": 1.25, "max": 1.25})
			corpses.append({"u": u, "life": E.faint.time})
			_burst(u.pos + Vector2(0, -14), Color(E.faint.color), E.faint.particles)
			_shake(E.faint.shake)
			Sfx.play("faint")
			Sfx.play_pitched("cry_" + u.id, 0.72, -3.0)
		"shrink":
			banner = {"text": "THE FIELD IS CLOSING IN!", "life": 2.0}
			_shake(6)
			Sfx.play("hit_super")
		"weather":
			weather_name = String(DB.COMBAT.weather.get(e.weather, {"name": String(e.weather).capitalize()}).name)
			vfx.set_weather(WEATHER_VFX.get(e.weather, ""), 1e9)
		"ascend":     # Mega Evolution / Ascension: PB Ranked rainbow title card, spotlight dim + rainbow orb
			banner = {"text": e.text, "life": 2.6, "rainbow": true, "sub": "MEGA EVOLUTION!" if e.get("mega", false) else "ASCENSION!"}
			mega_spot = {"pos": u.pos + Vector2(0, -28), "life": 1.25, "max": 1.25}
			flash_screen = 1.0
			var acol := Data.type_color(u.type)
			_vis(u).flash = 0.4   # new form flashes gold as it appears
			Sfx.play("primal_rise", -3.0, 0.0)
			Sfx.duck(-12.0, 1.8)
			_vis(u).flash_col = Color("ffbe3b")
			vfx.start_primal_awakening(Vector2(sim.edge_x(u.s), u.pos.y - 30), u.pos + Vector2(0, -24), acol)
			for i in 3:
				rings.append({"pos": u.pos + Vector2(0, -20), "r0": 10.0, "r1": 140.0 + i * 70.0, "life": 0.6 + i * 0.15, "dur": 0.6 + i * 0.15, "col": acol, "thick": 6.0})
			_burst(u.pos + Vector2(0, -20), acol, {"count": 40, "speed": 260, "life": 0.8, "size": 4, "gravity": 0})
			_shake(14)
			Sfx.play("evolve")
			Sfx.play("cry_" + u.id)
			var asc_m := "music_legend_" + String(u.id)
			if ResourceLoader.exists("res://audio/%s.ogg" % asc_m):
				Sfx.music(asc_m)
		"projectile":
			pass
		"mark_warn":
			Sfx.play("pulse_charge")
		"mark_strike":
			strikes.append({"pos": e.pos, "life": E.mark.strike_life, "r": e.radius})
			vfx.stamp_crater(e.pos + Vector2(0, 4), minf(44.0, float(e.radius) * 0.5), 7)
			_burst(e.pos, Color(E.mark.color), {"count": 14, "speed": 160, "life": 0.4, "size": 3, "gravity": 100})
			_shake(E.mark.shake)
			Sfx.play("zap")
		"line":
			var n := 14
			var lvf := _vfx_of(e.get("move", {}))
			for i in n:
				var pp: Vector2 = e.a.lerp(e.b, float(i) / n)
				if lvf.is_empty():
					_burst(pp, Color(E.trail.color), {"count": 3, "speed": 90, "life": 0.5, "size": 3, "gravity": -80})
				else:
					_vparts(pp, lvf, 2, 90, 0.6, true)
			_shake(6)
			Sfx.play("nova")
		"wall":
			_text(Vector2(e.x, 80), "Dynasty Gate!", Color(E.wall.color), true)
			Sfx.play("slam")
		"wall_block":
			_burst(e.pos, Color(E.wall.color), {"count": 8, "speed": 90, "life": 0.3, "size": 3, "gravity": 200})
			Sfx.play("block")
		"wave":
			waves.append({"side": e.side, "life": E.wave.life, "col": Data.type_color(String(e.get("type", "Water")))})
			_shake(E.wave.shake)
			Sfx.play("shoot_jet")
		"time_up":   # Battle Tower clock ran out: more team HP wins
			banner = {"text": "TIME UP!  %d%% vs %d%%" % [int(e.mine * 100), int(e.theirs * 100)], "life": 2.4}
			flash_screen = 0.5
			Sfx.play("impact_frame", 0.0, 0.0)
		"phase":
			if e.text != "":
				banner = {"text": e.text, "life": E.phase.life}
				Sfx.play("guard_break")
		"last_pokemon":
			var tn := String(names[int(e.side)]).to_upper()
			if tn == "":
				tn = "PLAYER" if int(e.side) == 0 else "RIVAL"
			last_banner = {"text": "%s'S LAST POKEMON!" % tn, "life": 2.1, "max": 2.1}
			Sfx.play("guard_break")
		"drain":
			var fr: BattleUnit = e.from
			var to_u: BattleUnit = e.to
			if fr and to_u:
				drain_tethers.append({"a": fr.pos + Vector2(0, -28), "b": to_u.pos + Vector2(0, -28), "life": 0.55, "max": 0.55})
				_text(to_u.pos + Vector2(0, -56), "+%d" % int(e.amount), Color("#58f08a"), true)
				_burst(to_u.pos + Vector2(0, -26), Color("#58f08a"), {"count": 10, "speed": 90, "life": 0.4, "size": 3, "gravity": -60})
		"hazard_set":
			var hs := int(e.side)
			var hx := sim.W * (0.28 if hs == 0 else 0.72)
			var hcol := Color("#b866ff") if String(e.kind) == "toxic_spikes" else (Color("#d4a86a") if String(e.kind) == "stealth_rock" else Color("#c8c8d8"))
			_burst(Vector2(hx, sim.H * 0.52), hcol, {"count": 18, "speed": 180, "life": 0.55, "size": 4, "gravity": 160})
			_text(Vector2(hx, sim.H * 0.42), String(e.kind).replace("_", " ").to_upper() + "!", hcol, true)
		"hazard_hit":
			if u:
				var hc := Color("#c77dff") if String(e.kind) == "toxic_spikes" else Color("#ffab5c")
				_text(u.pos + Vector2(0, -64), String(e.text), hc, true)
				if e.has("amount"):
					_text(u.pos + Vector2(0, -40), "-%d" % int(e.amount), Color("#ff6b6b"), true)
				_burst(u.pos + Vector2(0, -16), hc, {"count": 12, "speed": 130, "life": 0.4, "size": 3, "gravity": 100})
		"weight_clash":
			if u:
				_text(u.pos + Vector2(0, -76), String(e.text), Color("#80f0ff"), false)
		"charm_throw":
			Sfx.play("charm_throw")
			charm_trail = PackedVector2Array()
		"charm_miss":
			_text(e.pos + Vector2(0, -10), "Missed!", Color("#cfd3ff"), true)
			Sfx.play("dodge")
		"tether_start":
			var c_look := CharmArt.look(String(sim.tether.get("charm", "tether_charm")))
			var c_col := Color(String(c_look.get("shell", "#ffe066")))
			catch_fx = {"unit": u, "charm": String(sim.tether.get("charm", "tether_charm")), "hit": u.pos + Vector2(0, -34), "ground": u.pos + Vector2(0, -8),
				"t": 0.0, "shake_t": -9.0, "shake_n": 0, "result": "", "rt": 0.0, "landed": false}
			sig_dim = maxf(sig_dim, 0.28)
			cam_punch = maxf(cam_punch, 0.06)
			hit_flashes.append({"pos": u.pos + Vector2(0, -30), "col": c_col, "life": 0.35, "max": 0.35, "r": 58.0, "cross": true})
			rings.append({"pos": u.pos + Vector2(0, -28), "r0": 6.0, "r1": 78.0, "life": 0.4, "dur": 0.4, "col": Color.WHITE, "thick": 4.5})
			rings.append({"pos": u.pos + Vector2(0, -28), "r0": 10.0, "r1": 96.0, "life": 0.5, "dur": 0.5, "col": c_col, "thick": 3.5})
			_burst(u.pos + Vector2(0, -18), Color("#ffe680"), {"count": 22, "speed": 170, "life": 0.55, "size": 3.5, "gravity": 0})
			if vfx:
				vfx.spawn_sparks(u.pos + Vector2(0, -28), c_col.lightened(0.3), 18, 260.0)
			if env:
				env.pulse_arena(c_col, 0.65)
			if e.shiny:
				_burst(u.pos + Vector2(0, -18), Color.WHITE, {"count": 28, "speed": 220, "life": 0.85, "size": 2.5, "gravity": -40})
			Sfx.play("block")
		"tether_shake":
			var sh_col := Color("#7ff0ff") if int(e.i) <= 1 else (Color("#ffe066") if int(e.i) == 2 else Color("#ff9e2c"))
			if not catch_fx.is_empty():
				catch_fx.shake_t = catch_fx.t
				catch_fx.shake_n = int(e.i)
				var gp: Vector2 = catch_fx.ground
				rings.append({"pos": gp, "r0": 8.0, "r1": 42.0 + float(e.i) * 14.0, "life": 0.42, "dur": 0.42, "col": sh_col, "thick": 3.2, "flat": true})
				if int(e.i) >= 3:
					rings.append({"pos": gp, "r0": 4.0, "r1": 68.0, "life": 0.5, "dur": 0.5, "col": Color.WHITE, "thick": 2.5, "flat": true})
				hit_flashes.append({"pos": gp + Vector2(0, -6), "col": sh_col, "life": 0.24, "max": 0.24, "r": 26.0 + float(e.i) * 8.0, "cross": int(e.i) >= 2})
				if vfx:
					vfx.spawn_sparks(gp + Vector2(0, -6), sh_col, 8 + int(e.i) * 4, 180.0 + float(e.i) * 35.0)
			cam_punch = maxf(cam_punch, 0.025 + 0.02 * float(e.i))
			if env:
				env.pulse_arena(sh_col, 0.35 + 0.15 * float(e.i))
			_text(u.pos + Vector2(0, -70), "Shake %d..." % e.i, sh_col, true, 0.85)
			_shake(2.5 + float(e.i) * 0.8)
			Sfx.play("guard")
		"break_free":
			if not catch_fx.is_empty():
				catch_fx.result = "free"
				catch_fx.rt = catch_fx.t
				rings.append({"pos": catch_fx.ground, "r0": 6.0, "r1": 85.0, "life": 0.42, "dur": 0.42, "col": Color.WHITE, "thick": 5.0})
				rings.append({"pos": catch_fx.ground, "r0": 10.0, "r1": 110.0, "life": 0.48, "dur": 0.48, "col": Color("#ff6b4a"), "thick": 3.5})
				hit_flashes.append({"pos": catch_fx.ground, "col": Color("#ff6b4a"), "life": 0.3, "max": 0.3, "r": 54.0, "cross": true})
				if vfx:
					vfx.spawn_sparks(catch_fx.ground, Color("#ff8a5c"), 22, 310.0)
			_text(u.pos + Vector2(0, -60), "Broke free!", Color("#ff8a5c"), true)
			_burst(u.pos + Vector2(0, -18), Color("#ffe680"), {"count": 24, "speed": 220, "life": 0.55, "size": 3.5, "gravity": 150})
			_shake(8)
			Sfx.play("charm_break")
		"caught":
			if not catch_fx.is_empty():
				catch_fx.result = "caught"
				catch_fx.rt = catch_fx.t
				var gp2: Vector2 = catch_fx.ground
				rings.append({"pos": gp2, "r0": 4.0, "r1": 74.0, "life": 0.48, "dur": 0.48, "col": Color("#fff4c0"), "thick": 4.5})
				rings.append({"pos": gp2, "r0": 8.0, "r1": 118.0, "life": 0.62, "dur": 0.62, "col": Color("#ffd84d"), "thick": 3.5})
				hit_flashes.append({"pos": gp2 + Vector2(0, -8), "col": Color("#ffe066"), "life": 0.48, "max": 0.48, "r": 72.0, "cross": true})
				if vfx:
					vfx.spawn_sparks(gp2 + Vector2(0, -8), Color("#ffe680"), 28, 320.0)
					vfx._spawn_shockwave(gp2, 110.0, Color("#ffe066"), 0.42)
			flash_screen = maxf(flash_screen, 0.42)
			cam_punch = maxf(cam_punch, 0.09)
			if env:
				env.pulse_arena(Color("#ffe066"), 0.9)
			Sfx.play("click")
			if catch_fx.is_empty():
				banner = {"text": "CAUGHT IT!  %s" % u.name.to_upper(), "life": 3.0}
			else:
				catch_fx.shiny = e.shiny
			_burst(u.pos + Vector2(0, -18), Color("#ffe680"), {"count": 36, "speed": 210, "life": 0.85, "size": 3.5, "gravity": -35})
			Sfx.jingle("catch_jingle")   # the music pauses for the catch fanfare, then the new friend's cry
			var cry_id := u.id
			get_tree().create_timer(2.2).timeout.connect(func(): Sfx.play("cry_" + cry_id, 0.0, 0.0))
			if e.shiny:
				get_tree().create_timer(2.2).timeout.connect(func(): Sfx.play("champion"))
		"timing":
			grades.append({"text": e.grade + "!", "life": 0.9})
			Sfx.play("stat_up" if e.grade != "Miss" else "stat_down")
		"flee_start":
			_text(u.pos + Vector2(0, -60), "Trying to flee!", Color("#ff8a5c"), true)
		"fled":
			banner = {"text": "%s got away..." % u.name, "life": 3.0}
		"held":
			_text(u.pos + Vector2(0, -60), "Held back", Color("#9fd0ff"))
		"call":
			banner = {"text": e.name + "!", "life": 1.0}
			Sfx.play("toast")
		"switch_in":
			var from := Vector2(sim.edge_x(u.s), sim.H / 2.0 - 20)
			sendins.append({"from": from, "to": u.pos + Vector2(0, -16), "t": 0.0, "dur": maxf(0.2, u.spawn * 0.8)})
			if sim.wild and u.s == 1 and u.src != null and u.src.shiny:   # a shiny glitters as it appears
				for k in 3:
					_burst(u.pos + Vector2(0, -20), [Color.WHITE, Color("#fff4a0"), Color("#a0f0ff")][k], {"count": 14, "speed": 90 + k * 40, "life": 0.9, "size": 3, "gravity": -30})
				rings.append({"pos": u.pos + Vector2(0, -20), "r0": 6.0, "r1": 50.0, "life": 0.6, "dur": 0.6, "col": Color("#fff4a0"), "thick": 3.0})
			if adventure_hud and not e.get("first", false):
				banner = {"text": "%s IS UP!" % _nm(u).to_upper(), "life": 1.4}
			rings.append({"pos": u.pos + Vector2(0, -14), "r0": 4.0, "r1": 34.0, "life": 0.4, "dur": 0.4, "col": Color.WHITE, "thick": 3.0})
			if u.src and u.src.shiny:
				_burst(u.pos + Vector2(0, -18), Color.WHITE, {"count": 20, "speed": 160, "life": 0.7, "size": 2, "gravity": -40})
				Sfx.play("evolve")
			Sfx.play("summon")
			Sfx.play("cry_" + u.id, 0.0, 0.0)
		"style":
			_text(u.pos + Vector2(0, -60), e.name.to_upper() + "!", Color(DB.COMBAT.styles[e.style].color), true, 0.9)
			_vis(u).style_pose = 0.3
		"switch_out":
			recalls.append({"from": u.pos + Vector2(0, -16), "to": Vector2(sim.edge_x(u.s), sim.H / 2.0 - 20), "life": 0.35})
			_burst(u.pos + Vector2(0, -14), Color.WHITE, {"count": 10, "speed": 100, "life": 0.4, "size": 3, "gravity": 0})
		"misfire":
			_text(u.pos + Vector2(0, -60), E.misfire.text, Color(E.misfire.text_color))
		"over":
			Sfx.play("victory" if e.winner == 0 else ("defeat" if e.winner == 1 else "draw"))


# ------------------------------------------------------------------ drawing

## Additive layer (the glow child): light adds up, so beams, the clash orb and shields bloom over the arena.
func _draw_glow() -> void:
	if sim == null or (not impact.is_empty() and float(impact.t) < float(impact.dur)):
		return
	glow.draw_set_transform_matrix(glow_xf)
	if not sim.charm.is_empty():   # thrown Poké Ball: vibrant comet trail & radiant flare
		var clook := CharmArt.look(String(sim.charm.get("id", "tether_charm")))
		var ccol := Color(String(clook.get("shell", "#ff5252")))
		charm_trail.append(sim.charm.pos)
		if charm_trail.size() > 14:
			charm_trail.remove_at(0)
		if charm_trail.size() > 1:
			glow.draw_polyline(charm_trail, Color(ccol, 0.45), 9.0, true)
			glow.draw_polyline(charm_trail, Color(1.0, 0.94, 0.72, 0.85), 3.5, true)
		glow.draw_circle(sim.charm.pos, 24.0, Color(ccol, 0.34))
		glow.draw_circle(sim.charm.pos, 13.0, Color(1.0, 0.96, 0.8, 0.65))
	elif charm_trail.size() > 0:
		charm_trail.clear()
	# Epic Poké Ball capture glow (absorption beam, shake tension glow, and caught starburst!)
	if not catch_fx.is_empty():
		var ct: float = float(catch_fx.t)
		var clook2 := CharmArt.look(String(catch_fx.charm))
		var ccol2 := Color(String(clook2.get("shell", "#ff5252")))
		if ct < ABSORB:
			var ak := clampf(ct / ABSORB, 0.0, 1.0)
			var u0: BattleUnit = catch_fx.unit
			var bpos: Vector2 = catch_fx.hit
			var cone := PackedVector2Array([bpos, u0.pos + Vector2(-34.0 * (1.0 - ak * 0.5), 4.0), u0.pos + Vector2(34.0 * (1.0 - ak * 0.5), 4.0)])
			glow.draw_colored_polygon(cone, Color(ccol2.lightened(0.25), 0.38 * (1.0 - ak * 0.3)))
			glow.draw_circle(bpos, 32.0 + 10.0 * sin(ct * 35.0), Color(ccol2, 0.45))
			glow.draw_circle(bpos, 18.0, Color(1, 1, 1, 0.85))
		elif catch_fx.result == "caught":
			var ck2: float = ct - float(catch_fx.rt)
			var gp_g: Vector2 = catch_fx.ground
			var pulse_c := 0.7 + 0.3 * sin(ct * 8.0)
			glow.draw_circle(gp_g, 36.0 * pulse_c, Color(1.0, 0.88, 0.35, 0.38))
			glow.draw_circle(gp_g, 18.0, Color(1, 1, 1, 0.65 * clampf(1.2 - ck2, 0.25, 1.0)))
		elif catch_fx.result == "":
			var since_g: float = ct - float(catch_fx.shake_t)
			if since_g >= 0.0 and since_g < 0.75:
				var sa := (1.0 - since_g / 0.75)
				glow.draw_circle(catch_fx.ground, 24.0 + (1.0 - sa) * 18.0, Color(ccol2.lightened(0.3), 0.35 * sa))
	if not sim.clash.is_empty():
		var pa: Vector2 = sim.clash.a.pos + Vector2(0, -20)
		var pb: Vector2 = sim.clash.b.pos + Vector2(0, -20)
		var node := pa.lerp(pb, float(sim.clash.x))
		var pulse := 0.75 + 0.25 * sin(sim.t * 40.0)
		for pr in [[pa, Data.type_color(sim.clash.ma.type)], [pb, Data.type_color(sim.clash.mb.type)]]:
			glow.draw_line(pr[0], node, Color(pr[1], 0.3), 56.0 * pulse)
			glow.draw_line(pr[0], node, Color(pr[1].lightened(0.4), 0.5), 24.0 * pulse)
		for i in 4:
			glow.draw_circle(node, (60.0 - i * 13.0) * pulse, Color(1, 0.95, 0.8, 0.12 + i * 0.08))
	# PB Ranked additive elemental auras (windup charge & full ultimate energy)
	for u in sim.all_units():
		if u.hp <= 0 or u.hidden:
			continue
		var up: Vector2 = u.pos + Vector2(0, -22)
		var uc := Data.type_color(u.type)
		if u.state == "windup":
			var vv := _vis(u)
			if vv.has("mv"):
				uc = Data.type_color(String(vv.mv.get("type", u.type)))
			var wp := 0.7 + 0.3 * sin(sim.t * 28.0)
			glow.draw_circle(up, 34.0 * wp, Color(uc, 0.22))
			glow.draw_circle(up, 18.0 * wp, Color(uc.lightened(0.45), 0.35))
			glow.draw_arc(up, 28.0 * wp, 0, TAU, 24, Color(1, 1, 1, 0.45), 2.5)
		elif u.energy >= DB.COMBAT.energy.max * 0.99:
			var ep := 0.65 + 0.35 * sin(sim.t * 8.0 + u.bob)
			glow.draw_circle(up, 28.0 * ep, Color(uc, 0.14))
			glow.draw_arc(up, 24.0 + 4.0 * ep, 0, TAU, 24, Color(uc.lightened(0.35), 0.28), 2.0)
	# Additive bloom halos & comet trails behind flying projectiles
	for p in sim.projectiles:
		var spec: Dictionary = FX.projectiles.get(p.fx, FX.projectiles.fireball)
		var pc := Color(spec.color)
		if p.move is Dictionary and p.move.has("type"):
			pc = Data.type_color(String(p.move.type))
		var pr: float = float(spec.radius) * (1.4 if p.big else 1.0)
		var dir: Vector2 = p.dest - p.pos
		if dir.length_squared() > 1.0:
			var back := -dir.normalized()
			glow.draw_line(p.pos, p.pos + back * (pr * 4.2), Color(pc, 0.28), pr * 1.9)
			glow.draw_line(p.pos, p.pos + back * (pr * 2.6), Color(1, 1, 1, 0.45), pr * 0.85)
		glow.draw_circle(p.pos, pr * 2.1, Color(pc, 0.22))
		glow.draw_circle(p.pos, pr * 1.15, Color(1, 1, 1, 0.35))
	# Additive impact cross-flares & shock halos
	for hf in hit_flashes:
		var k: float = clampf(float(hf.life) / maxf(0.01, float(hf.max)), 0.0, 1.0)
		var r: float = float(hf.r) * (1.35 - 0.5 * k)
		var c: Color = hf.col
		glow.draw_circle(hf.pos, r, Color(c, 0.34 * k))
		glow.draw_circle(hf.pos, r * 0.48, Color(1, 1, 1, 0.65 * k))
		if hf.get("cross", false):
			var arm := r * (1.65 - 0.35 * k)
			glow.draw_line(hf.pos - Vector2(arm, 0), hf.pos + Vector2(arm, 0), Color(c.lightened(0.4), 0.7 * k), 5.0 * k)
			glow.draw_line(hf.pos - Vector2(0, arm * 0.85), hf.pos + Vector2(0, arm * 0.85), Color(c.lightened(0.4), 0.7 * k), 5.0 * k)
			glow.draw_line(hf.pos - Vector2(arm * 0.7, 0), hf.pos + Vector2(arm * 0.7, 0), Color(1, 1, 1, 0.9 * k), 2.2 * k)
			glow.draw_line(hf.pos - Vector2(0, arm * 0.6), hf.pos + Vector2(0, arm * 0.6), Color(1, 1, 1, 0.9 * k), 2.2 * k)
	# Additive glow on curved melee slash arcs
	for sa in slash_arcs:
		var k: float = clampf(float(sa.life) / maxf(0.01, float(sa.max)), 0.0, 1.0)
		var a0: float = float(sa.ang) - 1.05 * float(sa.face)
		var a1: float = float(sa.ang) + 1.05 * float(sa.face)
		glow.draw_arc(sa.pos, float(sa.r), minf(a0, a1), maxf(a0, a1), 20, Color(sa.col, 0.55 * k), 13.0 * k)
		glow.draw_arc(sa.pos, float(sa.r), minf(a0, a1), maxf(a0, a1), 20, Color(1, 1, 1, 0.85 * k), 4.0 * k)
	# Additive lightning bloom
	for b in bolts:
		var ba := clampf(float(b.life) / 0.14, 0.0, 1.0)
		glow.draw_line(b.a, b.b, Color(b.col, 0.25 * ba), 16.0)
		glow.draw_circle(b.b, 24.0 * ba, Color(b.col, 0.38 * ba))

func _draw() -> void:
	if sim == null:
		return
	var W := sim.W
	var H := sim.H
	cam_on = true
	var off := Vector2.ZERO
	if shake > 0:
		off = Vector2(randf_range(-0.5, 0.5), randf_range(-0.5, 0.5)) * shake
	_xf(off)
	draw_off = off
	glow_xf = cam_xf if cam_on else Transform2D.IDENTITY
	if vfx:
		vfx.transform = glow_xf
	_draw_bg(W, H)
	if sig_dim > 0.01:
		draw_rect(Rect2(-W, -H, W * 3.0, H * 3.0), Color(0.03, 0.03, 0.08, minf(0.36, sig_dim)))
	for d in decals:
		var r := RandomNumberGenerator.new()
		r.seed = d.seed
		var c: Color = d.col
		c.a = minf(0.55, d.life * 0.3)
		for i in 7:
			var a := r.randf() * TAU
			var rr: float = r.randf() * d.r
			var p: Vector2 = d.pos + Vector2(cos(a) * rr, sin(a) * rr * 0.5)
			draw_rect(Rect2((p / 4.0).round() * 4.0, Vector2(4 + (r.randi() % 2) * 4, 4)), c)
	_draw_shrink(W, H)
	_draw_trainers(W, H)
	for r in rings:
		var k: float = 1.0 - r.life / r.dur
		var rad: float = lerpf(r.r0, r.r1, k)
		var c: Color = r.col
		c.a = clampf(r.life * 4.0, 0.0, 1.0)
		if r.get("flat", false):
			_xf(off + r.pos, 0, Vector2(1, 0.4))
			draw_arc(Vector2.ZERO, rad, 0, TAU, 32, c, r.thick)
			_xf(off)
		else:
			draw_arc(r.pos, rad, 0, TAU, 40, c, r.thick)
	if vfx and vfx.decal_texture():
		draw_texture(vfx.decal_texture(), Vector2.ZERO)
	for k in cracks:
		_draw_crack(k)
	for k in scars:
		var sa := clampf(k.life / 2.0, 0.0, 0.5)
		if k.kind == "line":
			draw_line(k.a, k.b, Color(k.col, sa), 7.0)
			draw_line(k.a, k.b, Color(k.col.darkened(0.3), sa), 3.0)
		else:
			_xf(k.pos, 0, Vector2(1, 0.45))
			_draw_star(Vector2.ZERO, k.r, int(k.points), k.rot, Color(k.col, sa))
			_xf(Vector2.ZERO)
	_draw_story_ground()
	for k in corpses:
		var f: float = k.life / FX.events.faint.time
		_draw_unit(k.u, {"corpse": f})
	var all := sim.all_units()
	all.sort_custom(func(a, b): return a.pos.y < b.pos.y)
	var intro_off := intro * intro * 320.0 if intro > 0 else 0.0
	for u in all:
		if not catch_fx.is_empty() and catch_fx.unit == u and catch_fx.result != "free":
			_draw_absorb(u)
			continue
		_draw_unit(u, {"intro": -intro_off if u.s == 0 else intro_off})
	_draw_catch()
	if env:
		env.draw_front(off, W, H, tint, not ground)
		_xf(off)
	for k in slashes:
		var c: Color = k.col
		c.a = k.life / FX.events.slash.life
		for i in range(-1, 2):
			draw_line(k.pos + Vector2(-12 * k.face, -14 + i * 7), k.pos + Vector2(12 * k.face, 6 + i * 7), c, 3)
	for sa in slash_arcs:
		var sk: float = clampf(float(sa.life) / maxf(0.01, float(sa.max)), 0.0, 1.0)
		var a0: float = float(sa.ang) - 1.05 * float(sa.face)
		var a1: float = float(sa.ang) + 1.05 * float(sa.face)
		draw_arc(sa.pos, float(sa.r), minf(a0, a1), maxf(a0, a1), 22, Color(sa.col, 0.85 * sk), 7.5 * sk)
		draw_arc(sa.pos, float(sa.r) * 0.96, minf(a0, a1), maxf(a0, a1), 22, Color(1, 1, 1, 0.95 * sk), 2.5 * sk)
	_draw_story_air()
	for p in sim.projectiles:
		_draw_proj(p)
	for bm in beams:
		var k: float = clampf(bm.life / 0.45, 0, 1)
		draw_line(bm.a, bm.b, Color(bm.col, 0.35 * k), 34.0 * k)
		draw_line(bm.a, bm.b, Color(bm.col, 0.8 * k), 18.0 * k)
		draw_line(bm.a, bm.b, Color(1, 1, 1, k), 7.0 * k)
		if randf() < 0.8:
			var pp: Vector2 = bm.a.lerp(bm.b, randf())
			parts.append({"pos": pp, "vel": Vector2(randf_range(-80, 80), randf_range(-80, 80)), "life": 0.3, "max": 0.3, "col": bm.col, "size": 3, "grav": 0})
	if not sim.clash.is_empty():   # beam clash: two layered beams meeting at a pulsing node
		var ca: BattleUnit = sim.clash.a
		var cb: BattleUnit = sim.clash.b
		var pa := ca.pos + Vector2(0, -20)
		var pb := cb.pos + Vector2(0, -20)
		var node := pa.lerp(pb, float(sim.clash.x))
		var pulse := 0.75 + 0.25 * sin(sim.t * 40.0)
		for pr in [[pa, Data.type_color(sim.clash.ma.type)], [pb, Data.type_color(sim.clash.mb.type)]]:
			draw_line(pr[0], node, Color(pr[1], 0.35), 30.0 * pulse)
			draw_line(pr[0], node, Color(pr[1], 0.85), 16.0 * pulse)
			draw_line(pr[0], node, Color(1, 1, 1, 0.95), 6.0 * pulse)
		draw_circle(node, 22.0 * pulse, Color(1, 1, 1, 0.35))
		draw_circle(node, 12.0 * pulse, Color.WHITE)
		if randf() < 0.9:
			parts.append({"pos": node, "vel": Vector2(randf_range(-160, 160), randf_range(-160, 160)), "life": 0.35, "max": 0.35, "col": Color.WHITE, "size": 3, "grav": 0})
	for si in sendins:
		var kk: float = clampf(si.t / si.dur, 0, 1)
		var cp: Vector2 = si.from.lerp(si.to, kk) + Vector2(0, -sin(kk * PI) * 60.0)
		CharmArt.draw(self, "tether_charm", cp, 8.0, kk * TAU * 2.0, sim.t)
	for rc in recalls:
		draw_line(rc.from, rc.to, Color(1, 0.3, 0.3, rc.life / 0.35), 6.0)
	if not sim.charm.is_empty():
		var cp: Vector2 = sim.charm.pos
		var cid0 := String(sim.charm.get("id", "tether_charm"))
		draw_arc(cp, 14, sim.t * 10.0, sim.t * 10.0 + 4.0, 12, Color(CharmArt.look(cid0).shell).lightened(0.4), 2.0)
		CharmArt.draw(self, cid0, cp, 10.0, sim.t * 14.0, sim.t)
	if not sim.tether.is_empty():
		var tu: BattleUnit = sim.tether.unit
		var c0 := tu.pos + Vector2(0, -20)
		var rr := 30.0
		if catch_fx.is_empty():
			draw_arc(c0, rr, 0, TAU, 40, Color("#ffe680"), 4.0)
		for k in 3:
			var col := Color("#53d98b") if k < int(sim.tether.i) else Color(1, 1, 1, 0.35)
			draw_circle(c0 + Vector2(-12 + k * 12, rr + 10), 4, col)
	for b in bolts:
		_draw_bolt(b)
	for p in parts:
		var c: Color = p.col
		c.a = clampf(p.life / p.max, 0.0, 1.0)
		if p.has("shape"):
			var sz: float = p.size * (1.0 + (1.0 - p.life / p.max) * 1.5 if p.shape == "smoke" else 1.0)
			_draw_shape(p.shape, p.pos, sz, p.rot, c)
		else:
			draw_rect(Rect2(p.pos - Vector2(p.size, p.size) / 2.0, Vector2(p.size, p.size)), c)
	for k in jaws:
		_draw_jaws(k)
	for k in clouds:
		var ca := clampf(minf(k.life, k.dur - k.life) * 6.0, 0.0, 0.95)
		for i in 6:
			var o := Vector2((i - 2.5) * 13.0, sin(i * 1.7) * 6.0)
			draw_circle(k.pos + o, 16.0 + (i % 2) * 5.0, Color(0.32, 0.33, 0.4, ca))
		for i in 4:
			draw_circle(k.pos + Vector2((i - 1.5) * 15.0, -8), 13.0, Color(0.5, 0.5, 0.58, ca))
		if randf() < 0.25:
			draw_line(k.pos + Vector2(randf_range(-30, 30), 10), k.pos + Vector2(randf_range(-30, 30), 24), Color(1, 0.95, 0.5, ca), 2.0)
	for k in stars:
		var sk: float = 1.0 - k.life / k.dur
		if k.get("glyph", false):
			var gr: float = k.r * (0.55 + 0.6 * minf(1.0, sk * 2.5))
			var ga := 1.0 - sk
			_draw_star(k.pos, gr, int(k.points), sk, Color(k.col, ga))
			_draw_star(k.pos, gr * 0.62, int(k.points), -sk, Color(k.col2, ga))
			draw_circle(k.pos, gr * 0.22, Color(1, 1, 1, ga))
			continue
		_draw_shape("star", k.pos, k.r * (0.5 + sk), sk * 0.6, Color(k.col, 1.0 - sk))
		_draw_shape("star", k.pos, k.r * (0.3 + sk * 0.6), -sk * 0.6, Color(1, 1, 1, 1.0 - sk))
	# PB Ranked visible entry hazards on each side's half of the arena floor
	for hs in 2:
		if sim.entry_hazards[hs].is_empty():
			continue
		var bx0 := W * (0.16 if hs == 0 else 0.58)
		var bw0 := W * 0.26
		for hi in sim.entry_hazards[hs].size():
			var hk := String(sim.entry_hazards[hs][hi])
			for k in 7:
				var hx := bx0 + fmod(float(k * 79 + hi * 43 + hs * 31), bw0)
				var hy := H * 0.28 + fmod(float(k * 97 + hi * 59), H * 0.50)
				if hk == "toxic_spikes":
					draw_circle(Vector2(hx, hy + 2), 6.5, Color(0.55, 0.16, 0.78, 0.55))
					draw_colored_polygon(PackedVector2Array([Vector2(hx - 6, hy + 3), Vector2(hx, hy - 10), Vector2(hx + 6, hy + 3)]), Color("#9d4edd"))
					draw_colored_polygon(PackedVector2Array([Vector2(hx - 3, hy + 2), Vector2(hx, hy - 8), Vector2(hx + 2, hy + 2)]), Color("#e0aaff"))
				elif hk == "stealth_rock":
					draw_colored_polygon(PackedVector2Array([Vector2(hx - 8, hy + 4), Vector2(hx - 4, hy - 9), Vector2(hx + 5, hy - 7), Vector2(hx + 8, hy + 4)]), Color("#8c7356"))
					draw_colored_polygon(PackedVector2Array([Vector2(hx - 4, hy - 8), Vector2(hx + 4, hy - 6), Vector2(hx + 2, hy + 1), Vector2(hx - 3, hy)]), Color("#d4b48c"))
				else:
					draw_colored_polygon(PackedVector2Array([Vector2(hx - 6, hy + 3), Vector2(hx, hy - 9), Vector2(hx + 6, hy + 3)]), Color("#8c92a4"))
					draw_colored_polygon(PackedVector2Array([Vector2(hx - 2, hy + 2), Vector2(hx, hy - 7), Vector2(hx + 2, hy + 2)]), Color("#e2e6f0"))
	# PB Ranked emerald drain-heal streams (Drain Punch / Giga Drain)
	for dr in drain_tethers:
		var prog := 1.0 - clampf(float(dr.life) / maxf(0.01, float(dr.max)), 0.0, 1.0)
		var p0: Vector2 = dr.a
		var p2: Vector2 = dr.b
		var mid := (p0 + p2) * 0.5 + Vector2(0, -48.0)
		var pts := PackedVector2Array()
		for si in 13:
			var t0 := float(si) / 12.0
			var q := p0.lerp(mid, t0).lerp(mid.lerp(p2, t0), t0)
			pts.append(q)
		draw_polyline(pts, Color(0.28, 0.94, 0.52, (1.0 - prog) * 0.85), 5.0)
		draw_polyline(pts, Color(0.85, 1.0, 0.90, (1.0 - prog) * 0.95), 2.0)
		for oi in 3:
			var ot := clampf(prog * 1.4 - float(oi) * 0.16, 0.0, 1.0)
			var op := p0.lerp(mid, ot).lerp(mid.lerp(p2, ot), ot)
			draw_circle(op, 6.0 - float(oi), Color(0.45, 1.0, 0.65, 1.0 - prog * 0.7))
	# PB Ranked Mega Evolution spotlight dim + radiant ring + rainbow Keystone orb
	if not mega_spot.is_empty():
		var mp := 1.0 - clampf(float(mega_spot.life) / maxf(0.01, float(mega_spot.max)), 0.0, 1.0)
		var ma := sin(mp * PI)
		draw_rect(Rect2(-W, -H, W * 3.0, H * 3.0), Color(0.04, 0.03, 0.09, 0.52 * ma))
		var sp: Vector2 = mega_spot.pos
		var sr := 42.0 + mp * 44.0
		draw_arc(sp, sr, 0, TAU, 48, Color(1.0, 1.0, 1.0, 0.95 * ma), 6.0)
		draw_arc(sp, sr * 0.72, 0, TAU, 40, Color.from_hsv(fmod(sim.t * 1.5, 1.0), 0.75, 1.0, 0.9 * ma), 4.0)
		# Hovering rainbow Mega Keystone orb above the evolving Pokemon
		var orb := sp + Vector2(0, -sr - 28.0)
		draw_circle(orb, 19.0, Color(1.0, 1.0, 1.0, 0.9 * ma))
		draw_circle(orb, 15.0, Color.from_hsv(fmod(sim.t * 1.2, 1.0), 0.8, 1.0, 0.95 * ma))
		draw_arc(orb, 19.0, 0, TAU, 32, Color(0.1, 0.1, 0.18, 0.9 * ma), 2.5)
	# PB Ranked comic "K.O.!" stamp over fainted fighter
	for ks in ko_stamps:
		var kp := 1.0 - clampf(float(ks.life) / maxf(0.01, float(ks.max)), 0.0, 1.0)
		var ka := clampf(float(ks.life) * 3.0, 0.0, 1.0)
		var pop := 1.35 if kp < 0.14 else lerpf(1.35, 1.0, clampf((kp - 0.14) / 0.16, 0.0, 1.0))
		_xf(ks.pos, -0.09, Vector2(pop, pop))
		_outlined(Vector2.ZERO, "K.O.!", 46, Color(1.0, 0.28, 0.18, ka), true)
		_xf(Vector2.ZERO)
	# PB Ranked multi-frame animated move VFX bursts (2-3x fighter scale)
	for va in vfx_anims:
		var tex := Data.vfx_tex(String(va.sheet))
		if tex == null:
			continue
		var cell := float(tex.get_height())
		var nf := Data.frames(tex)
		var prog := clampf(float(va.t) / maxf(0.01, float(va.dur)), 0.0, 0.999)
		var fi := clampi(int(prog * nf), 0, nf - 1)
		var pop := 0.85 + 0.3 * sin(minf(1.0, prog * 2.2) * PI * 0.5)
		var sz := float(va.size) * pop
		var al := clampf(1.0 - maxf(0.0, (prog - 0.72) / 0.28), 0.0, 1.0)
		var face := float(va.get("face", 1))
		_xf(va.pos, 0.0, Vector2(face, 1.0))
		draw_texture_rect_region(tex, Rect2(-sz / 2.0, -sz / 2.0, sz, sz), Rect2(fi * cell, 0.0, cell, cell), Color(1, 1, 1, al))
		_xf(Vector2.ZERO)
	_draw_ambient()
	for t in texts:
		var a := clampf(t.life * 2.5, 0.0, 1.0)
		var sz := 22 if t.big else 15
		if t.get("dmg", false):
			# damage numbers pop in large, then settle (like the reference tournament video)
			var age: float = float(t.max) - float(t.life)
			var big_d := bool(t.get("big_dmg", false))
			sz = int(lerpf(54.0 if big_d else 42.0, 34.0 if big_d else 29.0, clampf(age / 0.18, 0.0, 1.0)))
		_outlined(t.pos, t.text, sz, Color(t.col, a), true)
	if not impact.is_empty() and float(impact.t) < float(impact.dur):
		_draw_impact()
	cam_on = false   # everything below is HUD: fixed on screen, not moved by the camera
	_xf(Vector2.ZERO)
	for s in 2:
		var mb = move_banner[s]
		if mb:
			var f := Data.font_display
			var is_sig := bool(mb.get("sig", false))
			var w := f.get_string_size(mb.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16 if is_sig else 15).x + 32
			var al := clampf(float(mb.life) * 3.0, 0.0, 1.0)
			var slide := 1.0 - pow(1.0 - clampf(float(mb.get("age", 0.2)) / 0.16, 0.0, 1.0), 3.0)
			var sx_off := (1.0 - slide) * (-70.0 if s == 0 else 70.0)
			var x := (10.0 if s == 0 else sim.W - 10.0 - w) + sx_off
			var y := 92.0
			var h_mb := 27.0 if is_sig else 24.0
			var pts := PackedVector2Array([Vector2(x + 9, y), Vector2(x + w, y), Vector2(x + w - 9, y + h_mb), Vector2(x, y + h_mb)])
			draw_colored_polygon(pts, Color(0.05, 0.06, 0.13, 0.90 * al))
			# Leading neon type stripe
			var st_pts := PackedVector2Array([Vector2(x + 9, y), Vector2(x + 15, y), Vector2(x + 6, y + h_mb), Vector2(x, y + h_mb)]) if s == 0 else PackedVector2Array([Vector2(x + w - 6, y), Vector2(x + w, y), Vector2(x + w - 9, y + h_mb), Vector2(x + w - 15, y + h_mb)])
			draw_colored_polygon(st_pts, Color(mb.col, al))
			draw_line(Vector2(x + 10, y + 1.5), Vector2(x + w - 2, y + 1.5), Color(1, 1, 1, 0.28 * al), 1.5)
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(mb.col.lightened(0.25) if is_sig else mb.col, al), 2.2)
			draw_string_outline(f, Vector2(x + 18, y + (19 if is_sig else 18)), mb.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16 if is_sig else 15, 4, Color(0, 0, 0, al))
			draw_string(f, Vector2(x + 18, y + (19 if is_sig else 18)), mb.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16 if is_sig else 15, Color("#fff4c2") if is_sig else Color(1, 1, 1, al))
		# Authentic B2W2 slide-in side Ability Callout plaque (cleanly positioned beneath move banner)
		var ab = ability_banner[s]
		if ab:
			var fa := Data.font_display
			var own_s := String(ab.owner)
			var nm_s := String(ab.name)
			var ab_c: Color = ab.col
			var pw := maxf(164.0, maxf(fa.get_string_size(own_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x, fa.get_string_size(nm_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x) + 34.0)
			var ph := 40.0
			var age_ab := float(ab.get("age", 0.2))
			var life_ab := float(ab.life)
			var slide_in := 1.0 - pow(1.0 - clampf(age_ab / 0.16, 0.0, 1.0), 3.0)
			var slide_out := clampf(life_ab / 0.22, 0.0, 1.0)
			var slide_k := minf(slide_in, slide_out)
			var ax := lerpf(-pw - 12.0, 6.0, slide_k) if s == 0 else lerpf(sim.W + 12.0, sim.W - 6.0 - pw, slide_k)
			var ay := 124.0
			var bevel := 11.0
			var bpts := PackedVector2Array([Vector2(ax, ay), Vector2(ax + pw - bevel, ay), Vector2(ax + pw, ay + ph), Vector2(ax, ay + ph)]) if s == 0 else PackedVector2Array([Vector2(ax + bevel, ay), Vector2(ax + pw, ay), Vector2(ax + pw, ay + ph), Vector2(ax, ay + ph)])
			draw_colored_polygon(bpts, Color(0.06, 0.08, 0.16, 0.94))
			# Top B2W2 accent header bar
			var hpts := PackedVector2Array([Vector2(ax, ay), Vector2(ax + pw - bevel, ay), Vector2(ax + pw - bevel * 0.6, ay + 15.0), Vector2(ax, ay + 15.0)]) if s == 0 else PackedVector2Array([Vector2(ax + bevel, ay), Vector2(ax + pw, ay), Vector2(ax + pw, ay + 15.0), Vector2(ax + bevel * 0.6, ay + 15.0)])
			draw_colored_polygon(hpts, Color(ab_c.darkened(0.18), 0.96))
			# Crisp B2W2 pixel border + side indicator tab
			var tab := Rect2(ax, ay, 5.0, ph) if s == 0 else Rect2(ax + pw - 5.0, ay, 5.0, ph)
			draw_rect(tab, ab_c.lightened(0.25))
			draw_polyline(PackedVector2Array([bpts[0], bpts[1], bpts[2], bpts[3], bpts[0]]), Color(ab_c.lightened(0.2), 0.95), 2.0)
			var tx0 := ax + (12.0 if s == 0 else 16.0)
			draw_string_outline(fa, Vector2(tx0, ay + 12), own_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color(0.03, 0.04, 0.08, 0.95))
			draw_string(fa, Vector2(tx0, ay + 12), own_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#fff8dc"))
			draw_string_outline(fa, Vector2(tx0, ay + 32), nm_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0.02, 0.03, 0.07, 0.98))
			draw_string(fa, Vector2(tx0, ay + 32), nm_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
		# PB Ranked Combo Counter badge (appears cleanly under move/ability banner at 2+ rapid hits)
		var cb: Dictionary = combo[s]
		if int(cb.n) >= 2:
			var cal := clampf(float(cb.t) * 1.8, 0.0, 1.0)
			var ccol := Color("#ff6b35") if int(cb.n) >= 5 else (Color("#ffd84d") if int(cb.n) >= 3 else Color("#6be8ff"))
			var csz := int(18.0 + float(cb.pop) * 7.0)
			var ctxt := "%d HIT COMBO!" % int(cb.n)
			var cx := 16.0 if s == 0 else sim.W - 16.0 - Data.font_display.get_string_size(ctxt, HORIZONTAL_ALIGNMENT_LEFT, -1, csz).x
			_outlined(Vector2(cx, 184.0 if ability_banner[s] != null else 138.0), ctxt, csz, Color(ccol, cal), false)
	_draw_hud(W, H)
	var obj := sim.objective()
	if obj != "":
		var ow := Data.font_display.get_string_size(obj, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 20
		draw_rect(Rect2(W / 2 - ow / 2, 52, ow, 22), Color(0, 0, 0, 0.6))
		_outlined(Vector2(W / 2, 68), obj, 15, Color("#ffe680"), true)
	for i in grades.size():
		var g: Dictionary = grades[i]
		g.life -= 0.016
		_outlined(Vector2(W / 2, H / 2 - 60 - i * 26), g.text, 26, Color(Color("#ffe680"), clampf(g.life * 2.0, 0, 1)), true)
	grades = grades.filter(func(g): return g.life > 0)
	if not banner.is_empty():
		var a := clampf(banner.life, 0.0, 1.0)
		if banner.get("rainbow", false):
			# PB Ranked Mega Evolution full-screen rainbow title card
			var bw := W + 80.0
			var skew := 28.0
			var by := H / 2.0 - 44.0
			var bh := 76.0
			var ribbon := PackedVector2Array([Vector2(-40 + skew, by), Vector2(bw, by), Vector2(bw - skew, by + bh), Vector2(-40, by + bh)])
			draw_colored_polygon(ribbon, Color(0.05, 0.04, 0.12, 0.86 * a))
			var hue0 := fmod(Time.get_ticks_msec() / 700.0, 1.0)
			draw_line(Vector2(-40 + skew, by), Vector2(bw, by), Color.from_hsv(hue0, 0.85, 1.0, a), 5.0)
			draw_line(Vector2(-40, by + bh), Vector2(bw - skew, by + bh), Color.from_hsv(fmod(hue0 + 0.5, 1.0), 0.85, 1.0, a), 5.0)
			if String(banner.get("sub", "")) != "":
				_outlined(Vector2(W / 2, by + 20), String(banner.sub), 14, Color.from_hsv(fmod(hue0 + 0.25, 1.0), 0.7, 1.0, a), true)
			var txt := String(banner.text)
			var fd: Font = Data.font_display
			var fsz := 32
			var tot_w := fd.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
			var cx := W / 2.0 - tot_w / 2.0
			for ci in txt.length():
				var ch := txt.substr(ci, 1)
				var cw := fd.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
				var rcol := Color.from_hsv(fmod(hue0 + float(ci) * 0.06, 1.0), 0.85, 1.0, a)
				draw_string_outline(fd, Vector2(cx, by + 58), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, 7, Color(0, 0, 0, a))
				draw_string(fd, Vector2(cx, by + 58), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, rcol)
				cx += cw
		else:
			draw_rect(Rect2(0, H / 2 - 34, W, 52), Color(0, 0, 0, 0.45 * a))
			_outlined(Vector2(W / 2, H / 2), banner.text, 26, Color(Color(FX.events.phase.color), a), true)
	# PB Ranked "[TRAINER]'S LAST POKEMON!" dramatic golden banner
	if not last_banner.is_empty():
		var la := clampf(float(last_banner.life) * 2.2, 0.0, 1.0)
		draw_rect(Rect2(0, H * 0.29, W, 56), Color(0.04, 0.04, 0.08, 0.55 * la))
		_outlined(Vector2(W / 2.0, H * 0.29 + 38), String(last_banner.text), 32, Color(1.0, 0.90, 0.36, la), true)
	# PB Ranked slanted "X WINS!" victory ribbon during match outro
	if sim.over and outro > 0.0 and not sim.caught and not sim.fled:
		var prog := clampf(1.0 - outro / 1.4, 0.0, 1.0)
		var slide := 1.0 - pow(1.0 - clampf(prog * 3.0, 0.0, 1.0), 3.0)
		var w_idx := 0 if sim.winner == 0 else 1
		var w_name := String(names[w_idx]).to_upper()
		if w_name == "":
			w_name = "YOU" if w_idx == 0 else "FOE"
		var w_col := Color("#c8f03c") if w_idx == 0 else Color("#ff4f5e")
		var rx := lerpf(-W, 0.0, slide)
		var ry := H * 0.44
		var rh := 72.0
		var sk := 34.0
		var poly := PackedVector2Array([Vector2(rx + sk, ry), Vector2(rx + W + sk, ry), Vector2(rx + W - sk, ry + rh), Vector2(rx - sk, ry + rh)])
		draw_colored_polygon(poly, Color(0.06, 0.07, 0.14, 0.92))
		draw_line(poly[0], poly[1], w_col, 6.0)
		draw_line(poly[3], poly[2], w_col, 6.0)
		_outlined(Vector2(rx + W / 2.0, ry + 50), "%s WINS!" % w_name, 38, w_col if w_idx == 0 else Color("#ff8a96"), true)
	if not epic.is_empty():
		_draw_epic_air(W, H)
	_draw_caught_card(W, H)
	if flash_screen > 0:
		draw_rect(Rect2(0, 0, W, H), Color(1, 1, 1, flash_screen * (0.08 if calm else 0.25)))
	if paused:
		queue_redraw()
		if glow:
			glow.queue_redraw()
		return
	if intro > 0:
		draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, minf(0.5, intro * 0.5)))
		var txt: String = (intro_text if intro_text != "" else sim.arena.name) if intro > 0.45 else "FIGHT!"
		var fsz := 30 if txt.length() > 38 else (34 if txt.length() > 26 else 40)
		_outlined(Vector2(W / 2, H / 2 + 12), txt, fsz, Color.WHITE if intro > 0.45 else Color("#ffcf3f"), true)
		if intro > 0.45:
			_outlined(Vector2(W / 2, H / 2 + 40), weather_name, 16, Color("#cfd3ff"), true)
	_xf(Vector2.ZERO)


func _draw_bg(W: float, H: float) -> void:
	if ground:
		pass
	elif env:
		env.draw_back(draw_off, W, H, tint)
	elif bg:
		var ts := bg.get_size()
		var k := maxf(W / ts.x, H / ts.y)
		var sz := ts * k
		draw_texture_rect(bg, Rect2((Vector2(W, H) - sz) / 2.0, sz), false, tint)
	elif not ground:
		var a := Color(sim.arena.get("tint", "#3f8f4a"))
		for y in range(0, int(H), 20):
			for x in range(0, int(W), 20):
				draw_rect(Rect2(x, y, 20, 20), a if ((x / 20 + y / 20) % 2) else a.darkened(0.08))
	if not epic.is_empty():
		_draw_epic_floor(W, H)
	if ring:
		_xf(Vector2(W / 2, H / 2 + 20), 0, Vector2(1, 0.48))
		var rp: float = 0.32 + (0.28 * float(env.arena_pulse) if env else 0.0)
		var rcol: Color = env.arena_pulse_col if (env and env.arena_pulse > 0.08) else Color("#ffe066")
		draw_circle(Vector2.ZERO, 260, Color(0.08, 0.10, 0.18, 0.16))
		draw_arc(Vector2.ZERO, 260, 0, TAU, 64, Color(rcol, rp), 4.0)
		draw_arc(Vector2.ZERO, 248, 0, TAU, 64, Color(1, 1, 1, 0.16), 1.5)
		# Center Poké Ball Emblem on trainer ring floor
		draw_arc(Vector2.ZERO, 76, 0, TAU, 44, Color(1, 1, 1, 0.26), 3.0)
		draw_line(Vector2(-76, 0), Vector2(-24, 0), Color(1, 1, 1, 0.24), 3.0)
		draw_line(Vector2(24, 0), Vector2(76, 0), Color(1, 1, 1, 0.24), 3.0)
		draw_arc(Vector2.ZERO, 24, 0, TAU, 28, Color(rcol, 0.38), 2.5)
		_xf(Vector2.ZERO)
	# Subtle grounded stadium field markings (exact playable bounds from sim.play_rect())
	var pr := sim.play_rect()
	var br := Rect2(pr.position.x - 18.0, pr.position.y - 36.0, pr.size.x + 36.0, pr.size.y + 48.0)
	var mid_x := br.get_center().x
	# Soft side-split ground chalk lines: cool blue left half, crimson right half
	draw_line(br.position, Vector2(mid_x, br.position.y), Color(0.45, 0.78, 1.0, 0.22), 2.0)
	draw_line(Vector2(br.position.x, br.end.y), Vector2(mid_x, br.end.y), Color(0.45, 0.78, 1.0, 0.26), 2.0)
	draw_line(br.position, Vector2(br.position.x, br.end.y), Color(0.45, 0.78, 1.0, 0.20), 2.0)
	draw_line(Vector2(mid_x, br.position.y), Vector2(br.end.x, br.position.y), Color(1.0, 0.45, 0.55, 0.22), 2.0)
	draw_line(Vector2(mid_x, br.end.y), br.end, Color(1.0, 0.45, 0.55, 0.26), 2.0)
	draw_line(Vector2(br.end.x, br.position.y), br.end, Color(1.0, 0.45, 0.55, 0.20), 2.0)
	# Subtle golden corner markers
	var cl := 22.0
	var bcol := Color(1.0, 0.90, 0.52, 0.45)
	if env and env.arena_pulse > 0.12:
		bcol = bcol.lerp(env.arena_pulse_col.lightened(0.25), env.arena_pulse * 0.75)
	for corner in [
		[br.position, Vector2(cl, 0), Vector2(0, cl)],
		[Vector2(br.end.x, br.position.y), Vector2(-cl, 0), Vector2(0, cl)],
		[Vector2(br.position.x, br.end.y), Vector2(cl, 0), Vector2(0, -cl)],
		[br.end, Vector2(-cl, 0), Vector2(0, -cl)],
	]:
		draw_line(corner[0], corner[0] + corner[1], bcol, 2.8)
		draw_line(corner[0], corner[0] + corner[2], bcol, 2.8)
	draw_line(Vector2(mid_x, br.position.y + 6.0), Vector2(mid_x, br.end.y - 6.0), Color(1, 1, 1, 0.14), 1.5)
	if not ring and String(sim.arena.get("markings", "")) != "coliseum":
		_xf(br.get_center(), 0, Vector2(1, 0.52))
		draw_arc(Vector2.ZERO, 64, 0, TAU, 40, Color(1, 1, 1, 0.18), 2.5)
		draw_arc(Vector2.ZERO, 20, 0, TAU, 24, Color(bcol, 0.24), 2.0)
		_xf(Vector2.ZERO)
	# Smooth cinematic top & bottom framing vignette
	for i in 6:
		var va := 0.055 * (1.0 - float(i) / 6.0)
		var c := Color(0.02, 0.02, 0.06, va)
		draw_rect(Rect2(0, 0, W, 10 + i * 7), c)
		draw_rect(Rect2(0, H - 10 - i * 7, W, 10 + i * 7), c)


func _draw_trainers(W: float, H: float) -> void:
	for s in 2:
		var x := sim.edge_x(s)
		var tex: Texture2D = edge_tex[s] if edge_tex[s] != null else trainer_tex[s]
		var y := H / 2.0 + 30
		_xf(Vector2(x, y), 0, Vector2(0.9, 0.35))
		draw_circle(Vector2.ZERO, 26, Color(0, 0, 0, 0.35))
		_xf(Vector2.ZERO)
		if tex:
			var sc_t := (96.0 / float(tex.get_height())) if tex.get_height() >= 96 else (PX if tex.get_height() >= 60 else (2.0 if adventure_hud else PX))
			var sz := tex.get_size() * sc_t
			var flip := -1.0 if s == 1 else 1.0
			_xf(Vector2(x, y), 0, Vector2(flip, 1))
			draw_texture_rect(tex, Rect2(Vector2(-sz.x / 2, -sz.y), sz), false)
			_xf(Vector2.ZERO)

		var c = callout[s]
		if c and c.life > 0:
			_bubble(Vector2(x - 20 if s == 0 else x + 20, y - 96), c.text, s == 1, c.sig)


func _bubble(p: Vector2, text: String, right: bool, sig: bool) -> void:
	var f := Data.font_display
	var fs := 14
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 16
	var h := 24.0
	var x := p.x - w if right else p.x
	var box := Rect2(x, p.y - h / 2, w, h)
	draw_rect(box.grow(2), Color("#1b1e3d"))
	draw_rect(box, Color("#fff1a8") if sig else Color("#fffdf2"))
	var tx := p.x - 14 if right else p.x + 14
	draw_colored_polygon(PackedVector2Array([Vector2(tx - 5, p.y + h / 2), Vector2(tx, p.y + h / 2 + 8), Vector2(tx + 5, p.y + h / 2)]), Color("#fffdf2"))
	draw_string(f, Vector2(x + 8, p.y + 5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#1b1e3d"))


func _anim_for(u: BattleUnit, v: Dictionary) -> Array:
	# returns [state, frame_index] — plays ALL multi-frame PB Ranked animations dynamically!
	var sid := Data.sprite_key(u)
	var atk := Data.sheet(sid, "attack")
	var na := Data.frames(atk)
	var tt := sim.t + u.bob
	match u.state:
		"dodge":
			var dg := Data.sheet(sid, "dodge")
			return ["dodge", int(tt * 14.0) % Data.frames(dg)]
		"guard":
			var gd := Data.sheet(sid, "guard")
			return ["guard", int(tt * 8.0) % Data.frames(gd)]
		"stun":
			var ht := Data.sheet(sid, "hit")
			return ["hit", int(tt * 12.0) % Data.frames(ht)]
		"windup":
			return ["attack", mini(na - 1, int(tt * 12.0) % mini(2, na))]
	if u.has_status("sleep") and u.hurt <= 0:
		var fn := Data.sheet(sid, "faint")
		return ["faint", Data.frames(fn) - 1]
	match u.state:
		"lunge", "dash", "clash":
			return ["attack", mini(na - 1, 2 + (int(tt * 16.0) % maxi(1, mini(2, na - 2))))]
	if u.hurt > 0:
		var ht2 := Data.sheet(sid, "hit")
		return ["hit", int(tt * 14.0) % Data.frames(ht2)]
	if v.release_t < 0.08:
		return ["attack", mini(na - 1, 2)]
	if v.release_t < 0.22:
		return ["attack", mini(na - 1, 3)]   # PB Ranked held contact impact frame
	if v.release_t < 0.36:
		return ["attack", mini(na - 1, 4)]
	if v.release_t < 0.46:
		return ["attack", na - 1]
	if u.moving and ("." in sid or _has_walk(u.id)):   # lively 6-frame PB Ranked walk cycle
		var wk := Data.sheet(sid, "walk")
		return ["walk", int(tt * maxf(10.0, Data.anim_fps(u.id, "walk"))) % Data.frames(wk)]
	var idle := Data.sheet(sid, "idle")
	var fi := int(tt * maxf(8.0, Data.anim_fps(u.id, "idle"))) % Data.frames(idle)
	return ["idle", fi]


var _walk_cache := {}
func _has_walk(id: String) -> bool:
	if not _walk_cache.has(id):
		_walk_cache[id] = ResourceLoader.exists("res://art/critters/%s_walk.png" % id)
	return _walk_cache[id]


func _nm(u: BattleUnit) -> String:
	var base_nm := u.src.display_name() if u.src else u.name
	return ("★ " + base_nm) if (u.src and u.src.shiny) else base_nm


func _draw_status_fx(u: BattleUnit, feet: Vector2, cell: float) -> void:
	var head := feet + Vector2(0, -cell * 0.85)
	var tt := sim.t
	if u.has_status("burn"):
		for i in 3:
			var fx := feet + Vector2(sin(tt * 7.0 + i * 2.0) * cell * 0.25, -cell * (0.2 + fposmod(tt * 1.5 + i * 0.33, 1.0) * 0.6))
			draw_circle(fx, 3.0, Color(1.0, 0.55, 0.15, 0.85))
			draw_circle(fx + Vector2(0, -2), 1.5, Color(1, 0.95, 0.5))
	if u.has_status("shock") and int(tt * 10.0) % 3 == 0:
		for i in 2:
			var a := feet + Vector2(randf_range(-cell * 0.3, cell * 0.3), -randf() * cell * 0.8)
			draw_line(a, a + Vector2(randf_range(-6, 6), randf_range(-6, 6)), Color("#fff36a"), 2.0)
	if u.has_status("freeze"):
		# PB Ranked crystalline ice block encasing the frozen fighter
		var rx := cell * 0.44
		var ry := cell * 0.88
		var ice_poly := PackedVector2Array([
			feet + Vector2(-rx * 0.82, 2),
			feet + Vector2(-rx, -ry * 0.45),
			feet + Vector2(-rx * 0.55, -ry),
			feet + Vector2(rx * 0.55, -ry * 0.96),
			feet + Vector2(rx, -ry * 0.42),
			feet + Vector2(rx * 0.82, 2),
		])
		draw_colored_polygon(ice_poly, Color(0.55, 0.90, 1.0, 0.44))
		draw_polyline(ice_poly + PackedVector2Array([ice_poly[0]]), Color(0.86, 0.98, 1.0, 0.92), 2.5)
		# Shimmering diagonal ice specular glints
		var sh_x := sin(tt * 3.2) * rx * 0.25
		draw_line(feet + Vector2(-rx * 0.35 + sh_x, -ry * 0.82), feet + Vector2(rx * 0.15 + sh_x, -ry * 0.30), Color(1, 1, 1, 0.78), 2.5)
		draw_line(feet + Vector2(-rx * 0.10 + sh_x, -ry * 0.76), feet + Vector2(rx * 0.30 + sh_x, -ry * 0.42), Color(1, 1, 1, 0.55), 1.8)
	if u.has_status("sleep"):
		for zi in 3:
			var z := fposmod(tt * 0.65 + float(zi) * 0.33, 1.0)
			var zx := 10.0 + z * 16.0 + sin(tt * 3.0 + float(zi) * 2.0) * 4.0
			var zy := -z * 28.0
			_outlined(head + Vector2(zx, zy), "Z" if zi % 2 == 0 else "z", 14 if z > 0.45 else 11, Color(0.82, 0.90, 1.0, sin(z * PI)), false)
	if u.state == "stun" or u.has_status("daze"):
		for i in 3:
			var ang := tt * 5.2 + i * TAU / 3.0
			var sp := head + Vector2(cos(ang) * (cell * 0.32), sin(ang) * 5.5 - 8.0)
			var sr := 5.5
			draw_line(sp - Vector2(sr, 0), sp + Vector2(sr, 0), Color("#ffe45e"), 2.2)
			draw_line(sp - Vector2(0, sr), sp + Vector2(0, sr), Color("#ffe45e"), 2.2)
			draw_circle(sp, 2.0, Color.WHITE)
	if u.has_status("poison"):
		for i in 2:
			var b := fposmod(tt * 1.2 + i * 0.5, 1.0)
			draw_circle(feet + Vector2(-8 + i * 16, -cell * 0.3 + b * cell * 0.3), 2.5, Color(0.7, 0.35, 0.9, 1.0 - b))
	if u.has_status("root"):
		for i in 4:
			var x := -cell * 0.3 + i * cell * 0.2
			draw_line(feet + Vector2(x, 2), feet + Vector2(x + sin(tt * 3.0 + i) * 3.0, -8), Color("#4e9a2e"), 2.5)
	if u.has_status("daze"):
		for i in 3:
			var ang := tt * 4.0 + i * TAU / 3.0
			draw_circle(head + Vector2(cos(ang) * 12.0, sin(ang) * 4.0 - 6), 2.5, Color("#ffe680"))
	if u.has_status("fear"):
		draw_circle(head + Vector2(10, 4 + fposmod(tt * 2.0, 1.0) * 6), 2.0, Color("#9fd8ff"))
	for stn in ["atk", "def", "spd"]:
		var lv: int = u.stages[stn]
		if lv != 0:
			var col := Color(0.5, 1.0, 0.6, 0.25) if lv > 0 else Color(1.0, 0.45, 0.45, 0.25)
			draw_circle(feet + Vector2(0, -cell * 0.45), cell * 0.5, col)
			break


## On-screen size of a species in battle (effects.json unit_anim size_mult / size_spread).
## draw_set_transform through the battle camera (world drawing) or straight (HUD).
func _xf(pos: Vector2, rot := 0.0, scl := Vector2.ONE) -> void:
	var m := Transform2D(rot, scl, 0.0, pos)
	draw_set_transform_matrix(cam_xf * m if cam_on else m)


## Closing field: darkens everything outside the playable box and draws a pulsing edge.
func _draw_shrink(W: float, H: float) -> void:
	if not sim.shrink_on:
		return
	var r := sim.field_rect()
	var dark := Color(0.04, 0.03, 0.08, 0.62)
	var big := Rect2(-W, -H, W * 3.0, H * 3.0)
	draw_rect(Rect2(big.position, Vector2(big.size.x, r.position.y - big.position.y)), dark)
	draw_rect(Rect2(Vector2(big.position.x, r.end.y), Vector2(big.size.x, big.end.y - r.end.y)), dark)
	draw_rect(Rect2(Vector2(big.position.x, r.position.y), Vector2(r.position.x - big.position.x, r.size.y)), dark)
	draw_rect(Rect2(Vector2(r.end.x, r.position.y), Vector2(big.end.x - r.end.x, r.size.y)), dark)
	var pulse := 0.55 + 0.45 * sin(Time.get_ticks_msec() / 160.0)
	draw_rect(r, Color(1.0, 0.35, 0.25, 0.9 * pulse), false, 4.0)
	draw_rect(r.grow(5), Color(1.0, 0.35, 0.25, 0.3 * pulse), false, 3.0)


func _draw_impact() -> void:
	var u: BattleUnit = impact.u
	var W := sim.W
	var H := sim.H
	_xf(Vector2.ZERO)
	draw_rect(Rect2(-W, -H, W * 3.0, H * 3.0), Color(1, 1, 1, 0.96))
	var r := RandomNumberGenerator.new()
	r.seed = int(impact.seed) + int(float(impact.t) / 0.06)   # the lines flicker
	var c := u.pos + Vector2(0, -20)
	for i in 46:
		var a := r.randf() * TAU
		var w := r.randf_range(0.01, 0.045)
		var r0 := r.randf_range(70.0, 150.0)
		var far := W * 1.5
		var pts := PackedVector2Array([c + Vector2.from_angle(a - w) * r0, c + Vector2.from_angle(a + w) * r0,
			c + Vector2.from_angle(a + w * 3.0) * far, c + Vector2.from_angle(a - w * 3.0) * far])
		draw_colored_polygon(pts, Color.BLACK)
	for x in [impact.get("killer"), u]:
		if x != null:
			_draw_frame(Data.sprite_key(x), "attack" if x != u else "hit", 1 if x != u else 0, "", x.pos, Vector2(x.face, 1) * _size_k_u(x) * 1.1, 1.0, 0.0, Color.BLACK)


func _update_cam(delta: float) -> void:
	if not cam_enabled or sim == null:
		cam_xf = Transform2D.IDENTITY
		return
	var CAM: Dictionary = FX.get("camera", {})
	var W := sim.W
	var H := sim.H
	var box := Rect2()
	var first := true
	for s in 2:
		for u in sim.side[s]:
			if u.hp <= 0:
				continue
			var tall := float(Data.sheet(Data.sprite_key(u), "idle").get_height()) * PX * _size_k_u(u)
			var r := Rect2(u.pos - Vector2(tall * 0.6, tall), Vector2(tall * 1.2, tall + 10.0))
			box = r if first else box.merge(r)
			first = false
	var max_z := float(CAM.get("max_zoom", 1.3))
	if not epic.is_empty():
		max_z = float(CAM.get("max_zoom_epic", 1.12))   # big legends and bosses: keep the whole beast in view
	var z := 1.0
	var focus := Vector2(W, H) / 2.0
	if not first and intro <= 0.0 and catch_fx.is_empty() and max_z > 1.0:
		box = box.grow(float(CAM.get("margin", 90)))
		z = clampf(minf(W / box.size.x, H / box.size.y), 1.0, max_z)
		focus = box.get_center()
	var punch := float(CAM.get("ko_zoom", 1.0))
	if not impact.is_empty() and float(impact.t) < float(impact.dur) + float(CAM.get("ko_hold", 0.5)) and punch > 1.0:
		z = punch    # knockout: punch in on the fallen critter, then ease back out
		focus = (impact.u as BattleUnit).pos + Vector2(0, -20)
	var hw := W / (2.0 * z)
	var hh := H / (2.0 * z)
	focus = Vector2(clampf(focus.x, hw, W - hw), clampf(focus.y, hh, H - hh))
	var k := 1.0 - exp(-float(CAM.get("follow", 3.0)) * delta)
	cam_zoom = lerpf(cam_zoom, z, k)
	cam_focus = focus if cam_focus == Vector2.ZERO else cam_focus.lerp(focus, k)
	var z_eff := cam_zoom * (1.0 + cam_punch * (0.35 if calm else 1.0))
	hw = W / (2.0 * z_eff)
	hh = H / (2.0 * z_eff)
	var f := Vector2(clampf(cam_focus.x, hw, W - hw), clampf(cam_focus.y, hh, H - hh))
	cam_xf = Transform2D(0.0, Vector2(z_eff, z_eff), 0.0, Vector2(W, H) / 2.0 - f * z_eff)


## Movement style of a species: its own "gait" in critters.json, else small critters hop and bigger ones walk.
func _gait(id: String) -> String:
	var d: Dictionary = DB.DEFS[id]
	if d.has("gait"):
		return String(d.gait)
	return "hop" if float(d.get("size", 1.0)) < 0.7 else "walk"


func _size_k(id: String) -> float:
	var sz := float(DB.DEFS[id].get("size", 1.0))
	var spread := float(FX.unit_anim.get("size_spread", 0.92))
	return lerpf(1.0, sz, spread) * float(FX.unit_anim.get("adventure_size_mult" if adventure_hud else "size_mult", 1.0))


func _size_k_u(u: BattleUnit) -> float:
	var sz := u.size if u.size > 0.0 else float(DB.DEFS[u.id].get("size", 1.0))
	var spread := float(FX.unit_anim.get("size_spread", 0.92))
	var base := lerpf(1.0, sz, spread) * float(FX.unit_anim.get("adventure_size_mult" if adventure_hud else "size_mult", 1.0))
	return maxf(0.88, base * (1.38 if adventure_hud else 1.15))


func _draw_frame(id: String, state: String, idx: int, variant: String, feet: Vector2, scale: Vector2, alpha := 1.0, rot := 0.0, tintc := Color.WHITE) -> void:
	var tex := Data.sheet(id, state, variant)
	var cell := float(tex.get_height())
	var n := Data.frames(tex)
	idx = clampi(idx, 0, n - 1)
	_xf(feet, rot, scale * PX)
	draw_texture_rect_region(tex, Rect2(-cell / 2.0, -cell, cell, cell), Rect2(idx * cell, 0, cell, cell), Color(tintc, alpha))
	_xf(Vector2.ZERO)


func _draw_unit(u: BattleUnit, o: Dictionary) -> void:
	var v := _vis(u)
	var off := Vector2(o.get("intro", 0.0), 0)
	var p := u.pos + off
	var UA: Dictionary = FX.unit_anim
	var tex_idle := Data.sheet(Data.sprite_key(u), "idle")
	var cell := float(tex_idle.get_height()) * PX
	if o.has("corpse"):
		var f: float = o.corpse
		var ftex := Data.sheet(Data.sprite_key(u), "faint")
		var fn := Data.frames(ftex)
		var ffi := clampi(int((1.0 - f) * float(fn)), 0, fn - 1)
		_draw_frame(Data.sprite_key(u), "faint", ffi, Data.variant_of(u), p, Vector2(u.face, 1) * _size_k_u(u), f)
		return
	var spawn_k: float = clampf(1.0 - u.spawn / DB.COMBAT.unit.spawn_time, 0.0, 1.0)
	# each species is drawn at its own PB Ranked proportional size (critters.json "size", blended for Fusions)
	var size_k := _size_k_u(u)
	if DB.DEFS[u.id].get("primal", false) and not u.boss:
		size_k *= float(DB.COMBAT.primal.team_scale) / 0.62 * 0.8
	cell *= size_k
	var alpha := 0.18 if u.hidden else 1.0
	# how this species moves (critters.json "gait", effects.json "gaits"): hop, walk, stomp, slither, float, fly
	var gait := _gait(u.id)
	var GA: Dictionary = FX.get("gaits", {}).get(gait, {})
	var gpx := cell / 48.0
	var hover := 0.0
	if GA.has("hover"):
		hover = float(GA.hover) * gpx + sin(sim.t * float(GA.get("hover_speed", 2.4)) + u.bob) * float(GA.get("hover_amp", 3.0)) * gpx
	# shadow (smaller while the critter hovers)
	var sh := cell * 0.32 * maxf(0.05, spawn_k) * (1.0 - clampf(hover / (cell * 1.4), 0.0, 0.45))
	if u.forced:
		var fe: Dictionary = FX.events.forced
		var fp := PackedVector2Array()
		var spikes := int(fe.spikes)
		for i in spikes * 2 + 1:
			var ang := float(i) / (spikes * 2) * TAU + sim.t * 2.0
			var rr := cell * (0.55 if i % 2 == 0 else 0.42) + sin(sim.t * 20.0 + i) * 2.0
			fp.append(p + Vector2(0, -cell * 0.45) + Vector2(cos(ang), sin(ang)) * rr)
		draw_polyline(fp, Color(Color(fe.color) if int(sim.t * 8) % 2 == 0 else Color(fe.alt), 0.8), 2.0)
	_xf(p + Vector2(0, 2), 0, Vector2(1, 0.32))
	draw_circle(Vector2.ZERO, sh, Color(0, 0, 0, 0.35))
	if u.state == "windup" and v.has("mv"):
		var wk := clampf(v.atk_t / maxf(0.05, float(v.mv.get("windup", 0.3))), 0.0, 1.0)
		var ac := Data.type_color(String(v.mv.get("type", "Normal")))
		draw_arc(Vector2.ZERO, cell * (0.75 - wk * 0.3), 0, TAU, 32, Color(ac, 0.9 * wk), 4.0)
	_xf(Vector2.ZERO)
	# after-images
	for a in v.after:
		_draw_frame(Data.sprite_key(u), a.anim, 0, "white", a.pos + off, Vector2(a.face, 1) * size_k, a.life * 1.6 * 0.5, 0.0, Color("66e0ff"))
	var an := _anim_for(u, v)
	var bob := -hover
	var sc := Vector2(u.face, 1)
	var sway := 0.0
	var ph := sim.t + u.bob
	var is_single_frame: bool = Data.frames(tex_idle) <= 1
	var live_mult: float = 1.6 if is_single_frame else 1.15
	if u.moving:
		var hs := float(GA.get("move_speed", UA.hop_speed))
		var hh := float(GA.get("move_height", UA.hop_height)) * live_mult
		var st := absf(sin(ph * hs))
		bob -= st * hh
		if GA.get("land_squash", 0.0) > 0.0 and st < 0.25:
			sc = Vector2(u.face * (1.0 + float(GA.land_squash)), 1.0 - float(GA.land_squash))   # heavy footfall
		elif is_single_frame:
			sc = Vector2(u.face * (1.0 + (0.5 - st) * 0.10), 1.0 + (st - 0.5) * 0.10)
		sway = sin(ph * hs) * maxf(0.055, float(GA.get("move_sway", 0.0))) + float(GA.get("move_lean", 0.04)) * u.face
		if GA.get("wave", 0.0) > 0.0:     # slithering: the body ripples instead of bouncing
			sc.x *= 1.0 + sin(ph * hs) * float(GA.wave)
	elif an[0] == "idle":
		var br: float = sin(ph * float(GA.get("breath_speed", UA.breath_speed))) * maxf(0.038, float(GA.get("breath_amount", UA.breath_amount))) * live_mult
		sc = Vector2(u.face * (1.0 - br * 0.55), 1.0 + br)
		bob -= maxf(0.0, br) * 24.0
		sway = sin(ph * float(GA.get("idle_sway_speed", 2.1))) * maxf(0.028, float(GA.get("idle_sway", 0.0)))
	if GA.get("wingbeat", 0.0) > 0.0 and an[0] in ["idle", "attack"]:
		sc.y *= 1.0 + sin(ph * float(GA.get("wing_speed", 14.0))) * float(GA.wingbeat)
	if u.state == "windup":
		sc = Vector2(u.face * 1.12, 0.88)  # anticipation squash
		sway -= 0.10 * u.face
	if u.state in ["lunge", "dash"]:
		if u.state == "lunge":
			var k: float = sin((1.0 - u.state_t / maxf(0.01, u.lunge_len)) * PI)
			p += (u.lunge_to - u.pos) * UA.lunge_reach * clampf(k, 0, 1)
		sc = Vector2(u.face * 1.14, 0.90)
		sway += 0.14 * u.face
	if u.state == "guard":
		sc = Vector2(u.face * 1.06, 0.92)
		bob += 1.5
	if u.has_status("sleep"):
		sc.y *= 0.92
	if v.flash > 0 and u.hp > 0:   # hit recoil: squash wide and tilt back, easing with the flash
		var hk := clampf(v.flash / 0.16, 0.0, 1.0)
		sc *= Vector2(lerpf(1.0, 1.24, hk), lerpf(1.0, 0.78, hk))
		sway -= 0.16 * u.face * hk
	if u.src and u.src.shiny:
		for si in 4:
			var sph := fmod(sim.t * 1.45 + float(si) * 0.25 + u.bob, 1.0)
			var ang := sim.t * 1.8 + float(si) * TAU / 4.0
			var sp := p + Vector2(cos(ang) * cell * 0.42, -cell * (0.18 + sph * 0.72))
			var sr := 6.5 * sin(sph * PI)
			var sc_col := Color(1.0, 0.94, 0.45, sin(sph * PI))
			draw_line(sp - Vector2(sr, 0), sp + Vector2(sr, 0), sc_col, 2.0)
			draw_line(sp - Vector2(0, sr), sp + Vector2(0, sr), sc_col, 2.0)
			draw_circle(sp, sr * 0.28, Color(1, 1, 1, sin(sph * PI)))
	var pz: Array = _pose(u, v, cell)
	p += pz[0]
	sc *= pz[1]
	sc *= maxf(0.05, spawn_k) * size_k
	var feet := p + Vector2(0, bob)
	if u.gold:
		draw_circle(feet + Vector2(0, -cell * 0.45), cell * 0.42, Color(Color(UA.gold_glow), 0.18))
	var rot := sin(sim.t * 30.0) * 0.08 if u.state == "stun" else 0.0
	rot += float(pz[2]) + sway
	if u.state == "dash":
		sc = Vector2(u.face * 1.25, 0.85) * size_k
		# PB Ranked neon type-colored dash speed-lines behind the charging fighter
		var dcol := Data.type_color(u.type)
		for si in 5:
			var sy := feet.y - cell * (0.16 + float(si) * 0.17)
			var sx := feet.x - u.face * (12.0 + float(si) * 6.5)
			var ln := 30.0 + float(si % 2) * 18.0
			draw_line(Vector2(sx, sy), Vector2(sx - u.face * ln, sy), Color(dcol, 0.72), 4.5)
			draw_line(Vector2(sx, sy), Vector2(sx - u.face * (ln * 0.75), sy), Color(1, 1, 1, 0.88), 2.0)
	if v.get("style_pose", 0.0) > 0:
		sc *= Vector2(1.0 + v.style_pose * 0.4, 1.0 - v.style_pose * 0.3)
	if u.has_status("fear"):
		feet.x += sin(sim.t * 50.0) * 1.5
	if u.has_status("daze"):
		rot += sin(sim.t * 4.0) * 0.12
	var tintc := Color.WHITE
	if u.has_status("freeze"):
		tintc = Color(0.72, 0.93, 1.0)
	elif u.has_status("burn"):
		tintc = Color(1.0, 0.75, 0.6)
	elif u.has_status("poison"):
		tintc = Color(0.85, 0.7, 1.0)
	_draw_frame(Data.sprite_key(u), an[0], an[1], Data.variant_of(u), feet, sc, alpha, rot, tintc)
	_draw_status_fx(u, feet, cell)
	if u.braced and vfx:   # brace: the hex shield (arena_vfx.gd) follows the critter
		vfx.move_shield(int(v.get("shield_id", -1)), feet + Vector2(u.face * 6.0, -cell * 0.45), 0.0 if u.face > 0 else PI)
	if u.hidden:
		return
	if v.flash > 0:
		_draw_frame(Data.sprite_key(u), an[0], an[1], "white", feet, sc, clampf(v.flash / 0.16, 0, 1) * 0.85, rot, v.get("flash_col", Color.WHITE))
	var top := feet.y - cell * 0.98
	# guard shield
	if u.state == "guard" or v.shield > 0:
		var sa: float = 0.7 if u.state == "guard" else v.shield / 0.3 * 0.7
		var sp := feet + Vector2(u.face * cell * 0.38, -cell * 0.4)
		var gk: float = u.guard_meter / DB.COMBAT.guard.meter
		var gc := Color("#8fd8ff").lerp(Color("#ff9a52"), 1.0 - gk)
		draw_arc(sp, cell * 0.42, -PI / 2 - 1.0 if u.face > 0 else PI / 2 - 1.0, -PI / 2 + 1.0 + PI if u.face > 0 else PI / 2 + 1.0 + PI, 16, Color(gc, sa), 3.0)
		draw_arc(sp, cell * 0.42, -1.1 if u.face > 0 else PI - 1.1, 1.1 if u.face > 0 else PI + 1.1, 16, Color(gc, sa * 0.6), 6.0)
	if u.barrier:
		draw_circle(feet + Vector2(0, -cell * 0.45), cell * 0.55, Color(1, 0.96, 0.64, 0.12))
		draw_arc(feet + Vector2(0, -cell * 0.45), cell * 0.55, 0, TAU, 32, Color(1, 0.96, 0.64, 0.85), 2.0)
	if o.get("intro", 0.0) != 0.0 or spawn_k < 0.85:
		return
	# bars: HP, energy, guard
	var bw := 40.0
	var by := top - 10
	var bx := p.x - bw / 2
	var f := clampf(float(maxi(0, u.hp)) / maxf(1, maxi(u.max_hp, u.hp)), 0, 1)
	draw_rect(Rect2(bx - 1, by - 1, bw + 2, 9), Color("#0c0e20"))
	draw_rect(Rect2(bx, by, ceilf(bw * f), 4), Color("#53d98b") if f > 0.5 else (Color("#ffcf3f") if f > 0.25 else Color("#ff4f6d")))
	var ef: float = u.energy / DB.COMBAT.energy.max
	draw_rect(Rect2(bx, by + 5, bw * ef, 2), Color("#ffe680") if ef >= 1.0 else Color("#7fb6ff"))
	draw_rect(Rect2(bx, by + 7, bw, 1), Color("#53d98b") if u.ally else (Color("#5ab0ff") if u.s == 0 else Color("#ff6b6b")))
	if u.protected:
		var hp2 := Vector2(p.x, by - 14)
		draw_circle(hp2 + Vector2(-3, 0), 4, Color("#ff7ab0"))
		draw_circle(hp2 + Vector2(3, 0), 4, Color("#ff7ab0"))
		draw_colored_polygon(PackedVector2Array([hp2 + Vector2(-7, 1), hp2 + Vector2(7, 1), hp2 + Vector2(0, 9)]), Color("#ff7ab0"))
	if u.boss:
		var bw2 := 120.0
		var bf := clampf(float(maxi(0, u.hp)) / float(u.max_hp), 0, 1)
		draw_rect(Rect2(p.x - bw2 / 2 - 1, by - 22, bw2 + 2, 8), Color("#0c0e20"))
		draw_rect(Rect2(p.x - bw2 / 2, by - 21, bw2 * bf, 6), Color("#ffb020"))
		_outlined(Vector2(p.x, by - 26), u.name, 13, Color("#ffe680"), true)
	if u.src and u.src.level > 0:
		_outlined(Vector2(bx, by - 3), "Lv%d%s" % [u.src.level, " *" if u.src.shiny else ""], 10, Color("#ffe680") if u.src.shiny else Color.WHITE, false)
		if odds_charm != "" and u.s == 1 and sim.wild and sim.tether.is_empty():
			var ch := Rpg.catch_chance(u, odds_charm, sim.lead, {"t": sim.t, "night_or_cave": sim.night_or_cave, "already_caught": sim.already_caught})
			var lab := Rpg.odds_label(ch)
			_outlined(Vector2(p.x, by - 14), "Catch: " + String(lab[0]), 11, Color(lab[1]), true)
	_badge(Vector2(bx - 8, by + 3), Color("#ffb020"), u.atk)
	_badge(Vector2(bx + bw + 8, by + 3), Color("#ff4f6d"), maxi(0, u.hp))
	if u.taunt:
		draw_rect(Rect2(p.x - 4, by - 10, 8, 7), Color("#cfe3ff"))
		draw_rect(Rect2(p.x - 2, by - 3, 4, 2), Color("#cfe3ff"))
	# status pips
	var sx := bx
	for sid in u.statuses:
		draw_rect(Rect2(sx, by - 8, 6, 6), Color(DB.COMBAT.statuses[sid].color))
		draw_rect(Rect2(sx, by - 8, 6, 6), Color(0, 0, 0, 0.5), false, 1.0)
		sx += 8
	for st in ["atk", "def", "spd"]:
		var lv: int = u.stages[st]
		if lv != 0:
			var c := Color("#7dffb0") if lv > 0 else Color("#ff8a8a")
			_outlined(Vector2(sx, by - 1), ("+" if lv > 0 else "-") + st[0].to_upper(), 9, c, false)
			sx += 20


func _badge(p: Vector2, col: Color, n: int) -> void:
	draw_circle(p, 8, col)
	draw_arc(p, 8, 0, TAU, 20, Color(0, 0, 0, 0.5), 1.5)
	var f := Data.font_display
	var s := str(n)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_string(f, p + Vector2(-w / 2, 4), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)


func _outlined(p: Vector2, s: String, size: int, col: Color, center: bool) -> void:
	var f := Data.font_display
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := p - Vector2(w / 2 if center else 0.0, 0)
	draw_string_outline(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, col.a))
	draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _draw_proj(p: Dictionary) -> void:
	var spec: Dictionary = FX.projectiles.get(p.fx, FX.projectiles.fireball)
	var col := Color(spec.color)
	var core := Color(spec.core)
	var r: float = spec.radius * (1.4 if p.big else 1.0)
	var pos: Vector2 = p.pos
	# trail
	if randf() < 0.9:
		var tr: Dictionary = spec.trail
		parts.append({"pos": pos + Vector2(randf_range(-3, 3), randf_range(-3, 3)), "vel": Vector2(0, -10), "life": tr.life, "max": tr.life, "col": col, "size": tr.size, "grav": 0})
	var pvf: Dictionary = _vfx_of(p.move) if p.move is Dictionary else {}
	if not pvf.is_empty() and p.move.get("vfx", "") != "water_jet":
		var shp := String(pvf.get("shape", "star"))
		var ang: float = (p.dest - p.pos).angle()
		draw_circle(pos, r + 5, Color(Color(String(pvf.get("c1", "#ffe082"))), 0.25))
		var sr: float = r * (1.5 if shp in ["rock", "bubble", "face", "heart", "star"] else 1.3)
		var rr: float = ang if shp in ["thorn", "shard", "feather", "leaf", "spark"] else p.spin * 3.0
		if shp == "flame":
			rr = 0.0
		_draw_shape(shp, pos, sr, rr, Color(String(pvf.get("c1", "#ffe082"))))
		if shp in ["flame", "bubble", "drop"]:
			draw_circle(pos, sr * 0.35, Color(String(pvf.get("c2", "#ffffff"))))
		if randf() < 0.7:
			parts.append({"pos": pos, "vel": Vector2(randf_range(-15, 15), randf_range(-15, 15)), "life": 0.3, "max": 0.3, "col": Color(String(pvf.get("c2", "#ffffff"))), "size": 3.0, "grav": 0, "shape": shp, "rot": randf() * TAU, "spin": 4.0})
		return
	match p.fx:
		"jet":
			var a: float = (p.dest - p.pos).angle()
			_xf(pos, a)
			draw_rect(Rect2(-14, -3, 22, 6), core)
			draw_rect(Rect2(-22, -2, 10, 4), col)
			_xf(Vector2.ZERO)
		"leaf":
			for i in 3:
				var ang: float = p.spin + i * 2.1
				var lp := pos + Vector2(cos(ang), sin(ang)) * 7.0
				_xf(lp, p.spin * 2.0)
				draw_rect(Rect2(-4, -2, 8, 4), col)
				draw_rect(Rect2(-1, -1, 3, 2), core)
				_xf(Vector2.ZERO)
		"shade":
			var w := sin(p.spin) * 2.0
			draw_circle(pos + Vector2(0, w), r + 3, Color(col, 0.35))
			draw_circle(pos + Vector2(0, w), r, core)
			draw_circle(pos + Vector2(-2, w - 2), r * 0.4, col)
		_:
			draw_circle(pos, r + 4, Color(col, 0.3))
			draw_circle(pos, r, col)
			draw_circle(pos, r * 0.45, core)


func _draw_bolt(b: Dictionary) -> void:
	var E: Dictionary = FX.events.bolt
	var r := RandomNumberGenerator.new()
	r.seed = b.seed + int(b.life * 60)
	var pts := PackedVector2Array([b.a])
	var n := int(E.segments)
	for i in range(1, n):
		var k := float(i) / n
		pts.append(b.a.lerp(b.b, k) + Vector2(r.randf_range(-E.jitter, E.jitter), r.randf_range(-E.jitter, E.jitter)))
	pts.append(b.b)
	var a := clampf(b.life / 0.14, 0, 1)
	draw_polyline(pts, Color(b.col, a * 0.45), E.width + 8)
	draw_polyline(pts, Color(b.col.lightened(0.25), a * 0.8), E.width + 3)
	draw_polyline(pts, Color(Color(E.core), a), E.width)
	# Forked anime lightning sub-branches off main arc
	for bi in range(1, pts.size() - 1):
		if r.randf() < 0.42:
			var bp0 := pts[bi]
			var bp1 := bp0 + Vector2(r.randf_range(-24.0, 24.0), r.randf_range(-18.0, 22.0))
			var bp2 := bp1 + Vector2(r.randf_range(-16.0, 16.0), r.randf_range(-14.0, 16.0))
			draw_polyline(PackedVector2Array([bp0, bp1, bp2]), Color(b.col, a * 0.65), 3.0)
			draw_polyline(PackedVector2Array([bp0, bp1, bp2]), Color(1, 1, 1, a * 0.85), 1.3)


func _draw_ambient() -> void:
	var amb: Dictionary = FX.ambient.get(sim.arena.get("ambient", ""), {})
	if amb.is_empty():
		return
	var c1 := Color(amb.color)
	var c2 := Color(amb.alt)
	var sz: float = amb.size
	for a in ambient:
		var c := c2 if a.alt else c1
		c.a = 0.55
		if amb.has("streak"):
			draw_line(a.pos, a.pos + Vector2(amb.drift, amb.fall).normalized() * amb.streak, c, 1.0)
		else:
			draw_rect(Rect2(a.pos, Vector2(sz, sz)), c)


func _draw_hud(W: float, H: float) -> void:
	if adventure_hud:
		return
	var sec := int(sim.t)
	var ts := "%d:%02d" % [sec / 60, sec % 60]
	draw_rect(Rect2(W / 2 - 30, 6, 60, 22), Color(0, 0, 0, 0.55))
	_outlined(Vector2(W / 2, 23), ts, 16, Color.WHITE, true)
	_outlined(Vector2(W / 2, 44), weather_name + (" · %ds" % int(ceil(sim.weather_left)) if sim.weather_left > 0 else ""), 11, Color("#cfd3ff"), true)
	if sim.match_time > 0.0:   # Battle Tower clock; red with a pulse during Sudden Death
		if sim.t > sim.match_time * (1.0 - float(DB.COMBAT.match_timer.sudden_death_frac)):   # (the clock itself is the battle screen's timer label)
			_outlined(Vector2(W / 2, 64), "SUDDEN DEATH  x%.1f" % sim.stall_mult(), int(13 + 2 * absf(sin(sim.t * 6.0))), Color("#ff5252"), true)
	for s in 2:
		var n: int = sim.side[s].size()
		var x := 30.0 if s == 0 else W - 30.0
		for i in n:
			var cx := x + (i * 12 if s == 0 else -i * 12)
			draw_circle(Vector2(cx, 17), 4, Color("#9fd0ff") if s == 0 else Color("#ffb3b3"))


func _draw_story_ground() -> void:
	var E: Dictionary = FX.events
	for hz in sim.hazards:
		var a := clampf(hz.t, 0.0, 1.0)
		var flick := 0.7 + 0.3 * sin(sim.t * 25.0)
		draw_line(hz.a, hz.b, Color(Color(E.trail.color), 0.55 * a * flick), float(hz.width) * 1.4)
		draw_line(hz.a, hz.b, Color(Color(E.trail.core), 0.6 * a), float(E.trail.width) * 0.5)
	for m in sim.marks:
		var k := clampf(1.0 - m.t / 1.0, 0.0, 1.0)
		_xf(m.pos, 0, Vector2(1, 0.5))
		draw_circle(Vector2.ZERO, m.radius * (0.4 + 0.6 * k), Color(0, 0, 0, 0.35 + 0.25 * k))
		draw_arc(Vector2.ZERO, m.radius, 0, TAU, 32, Color(Color(E.mark.color), 0.5 + 0.5 * sin(sim.t * 30.0)), 2.0)
		_xf(Vector2.ZERO)


func _draw_story_air() -> void:
	var E: Dictionary = FX.events
	for s in 2:
		var wl = sim.walls[s]
		if wl != null:
			var a := clampf(wl.t, 0.0, 1.0)
			var x: float = wl.x
			draw_rect(Rect2(x - 6, 70, 12, sim.H - 100), Color(Color(E.wall.color), 0.85 * a))
			for yy in range(70, int(sim.H) - 30, 16):
				draw_line(Vector2(x - 6, yy), Vector2(x + 6, yy), Color(Color(E.wall.edge), a), 2.0)
	for w in waves:
		var k: float = 1.0 - w.life / FX.events.wave.life
		var x := sim.W * k if w.side == 0 else sim.W * (1.0 - k)
		var wcol: Color = w.get("col", Color(E.wave.color))
		draw_rect(Rect2(x - 32, 40, 64, sim.H - 60), Color(wcol.darkened(0.2), 0.35 * (1.0 - k)))
		draw_rect(Rect2(x - 16, 40, 32, sim.H - 60), Color(wcol, 0.55 * (1.0 - k)))
		draw_rect(Rect2(x - 5, 40, 10, sim.H - 60), Color(1, 1, 1, 0.72 * (1.0 - k)))
	for k2 in strikes:
		var a2 := clampf(k2.life / FX.events.mark.strike_life, 0, 1)
		var pts := PackedVector2Array([Vector2(k2.pos.x + randf_range(-6, 6), 0)])
		for i in range(1, 6):
			pts.append(Vector2(k2.pos.x + randf_range(-14, 14), k2.pos.y * i / 6.0))
		pts.append(k2.pos)
		draw_polyline(pts, Color(Color(E.mark.color), a2), 4.0)
		draw_polyline(pts, Color(1, 1, 1, a2), 2.0)


# ------------------------------------------------------------------ move visuals (effects.json "vfx", move "pose")

func _vfx_of(mv: Dictionary) -> Dictionary:
	var k: String = String(mv.get("vfx", ""))
	return FX.vfx.get(k, {}) if k != "" and FX.has("vfx") else {}


func _vparts(pos: Vector2, vf: Dictionary, n: int, speed: float, life: float, up := false) -> void:
	for i in n:
		var a := randf() * TAU
		var vel := Vector2(cos(a), sin(a) * 0.7) * randf_range(speed * 0.35, speed)
		if up:
			vel = Vector2(randf_range(-30, 30), -randf_range(speed * 0.8, speed * 1.4))
		parts.append({"pos": pos + Vector2(randf_range(-5, 5), randf_range(-5, 5)), "vel": vel, "life": life * randf_range(0.7, 1.1), "max": life,
			"col": Color(String(vf.get("c1", "#ffe082"))) if randf() < 0.65 else Color(String(vf.get("c2", "#ffffff"))), "size": randf_range(5.0, 10.0), "grav": float(vf.get("grav", 0.0)),
			"shape": String(vf.get("shape", "star")), "rot": randf() * TAU, "spin": randf_range(-9, 9)})


## Where a move lands: flames rise, rocks fall, water splashes, the ground cracks...
func _vimpact(vf: Dictionary, pos: Vector2, face: int, big := false) -> void:
	var n := int(vf.get("n", 6)) * (3 if big else 2)
	var sheet_key := String(vf.get("sheet", "impact"))
	if sheet_key != "":
		vfx_anims.append({"pos": pos + Vector2(0, -18), "sheet": sheet_key, "t": 0.0, "dur": 0.48 if big else 0.38, "size": 175.0 if big else 132.0, "face": face})
	var sh := String(vf.get("shape", "star"))
	var c1 := Color(String(vf.get("c1", "#ffe082")))
	var c2 := Color(String(vf.get("c2", "#ffffff")))
	var glyph: int = {"flame": 5, "spark": 8, "shard": 6, "rock": 7, "smoke": 9, "star": 8, "leaf": 6, "petal": 6, "drop": 7}.get(sh, 6)
	stars.append({"pos": pos + Vector2(0, -18), "life": 0.42, "dur": 0.42, "col": c1, "col2": c2, "r": 58.0 if big else 44.0, "points": glyph, "glyph": true})
	scars.append({"kind": "star", "pos": pos + Vector2(0, 4), "life": 7.5, "col": c1.darkened(0.6), "r": 32.0 if big else 22.0, "rot": randf() * TAU, "points": glyph})
	match String(vf.get("impact", "burst")):
		"rise":
			for i in n:
				_vparts(pos + Vector2(randf_range(-20, 20), 6), vf, 1, 150, 0.55, true)
		"fall":
			for i in n:
				parts.append({"pos": pos + Vector2(randf_range(-26, 26), -randf_range(90, 150)), "vel": Vector2(randf_range(-20, 20), 240), "life": 0.55, "max": 0.55,
					"col": c1 if randf() < 0.65 else c2, "size": randf_range(5, 9), "grav": float(vf.get("grav", 0.0)),
					"shape": String(vf.shape), "rot": randf() * TAU, "spin": randf_range(-6, 6)})
			_vparts(pos, vf, n / 2, 120, 0.4)
		"crack":
			cracks.append({"pos": pos + Vector2(0, 6), "life": 0.9, "seed": randi(), "col": Color(vf.c1).darkened(0.4), "r": 40.0})
			_vparts(pos, vf, n, 130, 0.5, true)
		"splash":
			for i in n:
				var a := randf_range(-PI * 0.9, -PI * 0.1)
				parts.append({"pos": pos + Vector2(0, -12), "vel": Vector2(cos(a), sin(a)) * randf_range(90, 200), "life": 0.55, "max": 0.55,
					"col": Color(vf.c1) if randf() < 0.65 else Color(vf.c2), "size": randf_range(3.5, 6), "grav": float(vf.grav),
					"shape": String(vf.shape), "rot": randf() * TAU, "spin": randf_range(-9, 9)})
		_:
			_vparts(pos + Vector2(0, -16), vf, n, 160, 0.45)


## Contact moves: jaws snap shut, claws rake, fists and horns leave a star.
func _vcontact(vf: Dictionary, pos: Vector2, face: int) -> void:
	match String(vf.get("contact", "none")):
		"jaws":
			jaws.append({"pos": pos + Vector2(0, -18), "life": 0.34, "dur": 0.34, "col": Color(String(vf.get("c2", "#ffffff"))), "face": face})
		"slash":
			slashes.append({"pos": pos + Vector2(0, -16), "life": FX.events.slash.life, "face": face, "col": Color(String(vf.get("c2", "#ffffff")))})
		"fist":
			stars.append({"pos": pos + Vector2(-face * 6, -18), "life": 0.26, "dur": 0.26, "col": Color(String(vf.get("c1", "#ffd06a"))), "r": 20.0})
		"horn":
			stars.append({"pos": pos + Vector2(-face * 8, -14), "life": 0.3, "dur": 0.3, "col": Color(String(vf.get("c1", "#d8c49a"))), "r": 24.0})
			rings.append({"pos": pos, "r0": 6.0, "r1": 46.0, "life": 0.3, "dur": 0.3, "col": Color(String(vf.get("c1", "#d8c49a"))), "thick": 3.0, "flat": true})


## Body language of each move, layered on the sprite: [offset, scale, rotation].
func _pose(u: BattleUnit, v: Dictionary, cell: float) -> Array:
	var mv: Dictionary = v.get("mv", {})
	var pose := String(mv.get("pose", ""))
	if pose == "" or u.hp <= 0:
		return [Vector2.ZERO, Vector2.ONE, 0.0]
	var f := float(u.face)
	var k := cell / 48.0
	var wk := 0.0
	if u.state == "windup":
		wk = clampf(v.atk_t / maxf(0.05, float(mv.get("windup", 0.3))), 0.0, 1.0)
	var rk := clampf(1.0 - float(v.release_t) / 0.25, 0.0, 1.0)
	var active := u.state == "lunge" or u.state == "dash"
	var off := Vector2.ZERO
	var scl := Vector2.ONE
	var rot := 0.0
	match pose:
		"bite":     # rear the head back, then snap forward
			rot = -0.22 * f * wk + 0.28 * f * rk
			off.x = (-4.0 * wk + 9.0 * rk) * f * k
		"roar":     # rise tall, then shake with the roar
			scl.y = 1.0 + 0.16 * wk + 0.1 * rk
			rot = -0.16 * f * (wk + rk)
			off.x = sin(sim.t * 70.0) * 2.5 * rk * k
		"stomp":    # lift up, then slam down
			off.y = -20.0 * k * sin(wk * PI * 0.5)
			scl = Vector2(1.0 + 0.28 * rk, 1.0 - 0.22 * rk)
		"spin":
			if u.state == "windup" or active:
				rot = v.atk_t * 22.0 * f
		"charge":   # head down, horns forward
			rot = 0.24 * f * (wk + (1.0 if active else 0.0))
			off.x = -7.0 * f * wk * k
		"cast":     # float up while the energy gathers
			off.y = -7.0 * k * wk - 6.0 * k * rk
			scl = Vector2(1.0, 1.0 + 0.06 * sin(sim.t * 20.0) * wk)
		"spit":     # recoil as the shot leaves
			off.x = -7.0 * f * rk * k
			scl = Vector2(1.0 - 0.12 * rk, 1.0 + 0.12 * rk)
		"flick":
			rot = 0.45 * f * rk - 0.2 * f * wk
		"swipe":    # wind up the claw/tail, then swing through
			rot = -0.32 * f * wk + 0.38 * f * rk
		"dive":     # crouch, then leap in an arc
			if u.state == "windup":
				scl = Vector2(1.12, 1.0 - 0.18 * wk)
			if u.state == "lunge":
				off.y = -30.0 * k * sin(clampf(1.0 - u.state_t / maxf(0.01, u.lunge_len), 0.0, 1.0) * PI)
			elif u.state == "dash":
				off.y = -24.0 * k
		"puff":     # swell up
			scl *= 1.0 + 0.26 * wk + 0.12 * rk
		"rear":     # lean back, then thrust forward
			rot = -0.26 * f * wk + 0.22 * f * rk
		"coil":     # wind up like a spring
			scl.x = 1.0 - 0.22 * absf(sin(v.atk_t * 28.0)) * wk
			off.y = -5.0 * k * rk
		"flap":     # hover and beat the wings
			off.y = -11.0 * k * wk + sin(v.atk_t * 36.0) * 4.0 * k * wk
			scl.y = 1.0 + 0.08 * sin(v.atk_t * 36.0) * wk
		"punch":
			off.x = (-7.0 * wk + 15.0 * rk) * f * k
			scl = Vector2(1.0 + 0.1 * rk, 1.0)
	return [off, scl, rot]


func _pose_release(u: BattleUnit, mv: Dictionary) -> void:
	var col := Data.type_color(String(mv.get("type", "Normal")))
	match String(mv.get("pose", "")):
		"roar":     # sound waves rolling forward
			for i in 3:
				rings.append({"pos": u.pos + Vector2(u.face * (20 + i * 10), -26), "r0": 8.0 + i * 8.0, "r1": 70.0 + i * 20.0, "life": 0.45 + i * 0.08, "dur": 0.45 + i * 0.08, "col": Color(1, 1, 1, 0.9), "thick": 3.0})
			_shake(5)
		"stomp":
			cracks.append({"pos": u.pos + Vector2(0, 4), "life": 0.8, "seed": randi(), "col": Color(0.2, 0.15, 0.1), "r": 34.0})
			_burst(u.pos + Vector2(0, 2), Color("#c8b48a"), {"count": 10, "speed": 110, "life": 0.4, "size": 3, "gravity": 200})
			_shake(5)
		"cast":     # a glowing circle on the ground
			rings.append({"pos": u.pos + Vector2(0, 2), "r0": 34.0, "r1": 20.0, "life": 0.4, "dur": 0.4, "col": col, "thick": 3.0, "flat": true})
		"flap":
			_burst(u.pos + Vector2(0, -10), Color("#e8f4ff"), {"count": 8, "speed": 140, "life": 0.35, "size": 2, "gravity": 0})


## B2W2 dark-ink-outlined shapes used by particles and projectiles.
func _draw_shape(shape: String, pos: Vector2, s: float, rot: float, c: Color) -> void:
	var ink := Color(c.r * 0.22, c.g * 0.18, c.b * 0.28, c.a * 0.92)
	match shape:
		"flame":
			var w := sin(sim.t * 30.0 + pos.x) * 0.25
			var fpts := PackedVector2Array([pos + Vector2(w * s, -s * 1.7), pos + Vector2(s * 0.8, 0), pos + Vector2(0, s * 0.7), pos + Vector2(-s * 0.8, 0)])
			draw_colored_polygon(fpts, c)
			draw_polyline(fpts + PackedVector2Array([fpts[0]]), ink, 1.5)
			draw_circle(pos + Vector2(0, -s * 0.05), s * 0.38, Color(1, 0.95, 0.7, c.a))
		"drop":
			var dpts := PackedVector2Array([pos + Vector2(0, -s * 1.3), pos + Vector2(s * 0.65, 0), pos + Vector2(0, s * 0.7), pos + Vector2(-s * 0.65, 0)])
			draw_colored_polygon(dpts, c)
			draw_polyline(dpts + PackedVector2Array([dpts[0]]), ink, 1.4)
			draw_circle(pos + Vector2(-s * 0.15, -s * 0.1), s * 0.22, Color(1, 1, 1, c.a * 0.75))
		"bubble":
			draw_arc(pos, s + 0.8, 0, TAU, 16, ink, 1.6)
			draw_arc(pos, s, 0, TAU, 16, c, 1.8)
			draw_circle(pos + Vector2(-s * 0.35, -s * 0.35), s * 0.25, Color(1, 1, 1, c.a))
		"leaf", "scale", "feather":
			var d := Vector2(cos(rot), sin(rot))
			var n := Vector2(-d.y, d.x)
			var ln := s * (1.6 if shape == "feather" else 1.2)
			var lpts := PackedVector2Array([pos + d * ln, pos + n * s * 0.55, pos - d * ln, pos - n * s * 0.55])
			draw_colored_polygon(lpts, c)
			draw_polyline(lpts + PackedVector2Array([lpts[0]]), ink, 1.4)
			if shape != "scale":
				draw_line(pos - d * ln, pos + d * ln, Color(1, 1, 1, c.a * 0.65), 1.0)
		"petal":
			draw_circle(pos + Vector2(cos(rot), sin(rot)) * s * 0.4, s * 0.65, ink)
			draw_circle(pos - Vector2(cos(rot), sin(rot)) * s * 0.4, s * 0.55, ink)
			draw_circle(pos + Vector2(cos(rot), sin(rot)) * s * 0.4, s * 0.52, c)
			draw_circle(pos - Vector2(cos(rot), sin(rot)) * s * 0.4, s * 0.42, c)
		"thorn", "shard":
			var d2 := Vector2(cos(rot), sin(rot))
			var n2 := Vector2(-d2.y, d2.x)
			var tpts := PackedVector2Array([pos + d2 * s * 1.6, pos + n2 * s * 0.45 - d2 * s * 0.6, pos - n2 * s * 0.45 - d2 * s * 0.6]) if shape == "thorn" else PackedVector2Array([pos + d2 * s * 1.5, pos + n2 * s * 0.5, pos - d2 * s * 1.5, pos - n2 * s * 0.5])
			draw_colored_polygon(tpts, c)
			draw_polyline(tpts + PackedVector2Array([tpts[0]]), ink, 1.4)
			if shape == "shard":
				draw_line(pos - d2 * s, pos + d2 * s, Color(1, 1, 1, c.a * 0.85), 1.2)
		"rock":
			var pts := PackedVector2Array()
			for i in 6:
				var a := rot + i * TAU / 6.0
				pts.append(pos + Vector2(cos(a), sin(a)) * s * (0.8 + 0.25 * ((i * 7) % 3)))
			draw_colored_polygon(pts, c)
			draw_polyline(pts + PackedVector2Array([pts[0]]), ink, 1.6)
			draw_circle(pos + Vector2(-s * 0.3, -s * 0.3), s * 0.25, Color(1, 1, 1, c.a * 0.4))
		"star":
			var sp := PackedVector2Array()
			for i in 8:
				var a2 := rot + i * TAU / 8.0
				sp.append(pos + Vector2(cos(a2), sin(a2)) * s * (1.0 if i % 2 == 0 else 0.4))
			draw_colored_polygon(sp, c)
			draw_polyline(sp + PackedVector2Array([sp[0]]), ink, 1.3)
		"spark":
			var d3 := Vector2(cos(rot), sin(rot)) * s
			draw_line(pos - d3, pos + d3, ink, 3.6)
			draw_line(pos - Vector2(-d3.y, d3.x) * 0.6, pos + Vector2(-d3.y, d3.x) * 0.6, ink, 3.6)
			draw_line(pos - d3, pos + d3, c, 2.0)
			draw_line(pos - Vector2(-d3.y, d3.x) * 0.6, pos + Vector2(-d3.y, d3.x) * 0.6, c, 2.0)
		"smoke":
			draw_circle(pos, s, Color(c, c.a * 0.55))
			draw_arc(pos, s, 0, TAU, 12, Color(ink, c.a * 0.45), 1.2)
		"heart":
			draw_circle(pos + Vector2(-s * 0.4, 0), s * 0.5, c)
			draw_circle(pos + Vector2(s * 0.4, 0), s * 0.5, c)
			draw_colored_polygon(PackedVector2Array([pos + Vector2(-s * 0.9, s * 0.15), pos + Vector2(s * 0.9, s * 0.15), pos + Vector2(0, s * 1.1)]), c)
		"bone":
			var d4 := Vector2(cos(rot), sin(rot)) * s
			draw_line(pos - d4, pos + d4, ink, 4.2)
			draw_line(pos - d4, pos + d4, c, 2.5)
			for e in [pos - d4, pos + d4]:
				draw_circle(e, s * 0.42, ink)
				draw_circle(e, s * 0.32, c)
		"crescent", "ring":
			if shape == "ring":
				draw_arc(pos, s, 0, TAU, 16, ink, 3.2)
				draw_arc(pos, s, 0, TAU, 16, c, 1.8)
			else:
				draw_arc(pos, s, rot, rot + PI * 1.1, 12, ink, 4.6)
				draw_arc(pos, s, rot, rot + PI * 1.1, 12, c, 2.8)
		"rune":
			_xf(pos, rot)
			draw_rect(Rect2(-s * 0.7, -s * 0.7, s * 1.4, s * 1.4), ink, false, 3.0)
			draw_rect(Rect2(-s * 0.7, -s * 0.7, s * 1.4, s * 1.4), c, false, 1.6)
			_xf(Vector2.ZERO)
		"face":
			draw_circle(pos, s, Color(c, c.a * 0.75))
			draw_arc(pos, s, 0, TAU, 14, ink, 1.6)
			draw_circle(pos + Vector2(-s * 0.35, -s * 0.15), s * 0.18, Color(0.1, 0, 0.2, c.a))
			draw_circle(pos + Vector2(s * 0.35, -s * 0.15), s * 0.18, Color(0.1, 0, 0.2, c.a))
		"vine":
			var d5 := Vector2(cos(rot) * 0.3, -1.0).normalized() * s * 1.8
			draw_line(pos, pos + d5, ink, 4.6)
			draw_line(pos, pos + d5, c, 2.8)
			draw_circle(pos + d5, s * 0.42, Color(0.6, 0.85, 0.35, c.a))
		_:
			draw_rect(Rect2(pos - Vector2(s, s) / 2.0, Vector2(s, s)), c)
			draw_rect(Rect2(pos - Vector2(s, s) / 2.0, Vector2(s, s)), ink, false, 1.2)


func _draw_jaws(j: Dictionary) -> void:
	var k: float = 1.0 - j.life / j.dur
	var gap := 22.0 * (1.0 - minf(1.0, k * 2.2))
	var a := clampf(j.life / j.dur * 2.0, 0.0, 1.0)
	var c := Color(j.col, a)
	for side in [-1, 1]:
		var y: float = j.pos.y + side * gap
		var pts := PackedVector2Array()
		for i in 9:
			var x := -20.0 + i * 5.0
			var cy: float = y + side * (-0.012 * x * x)
			pts.append(Vector2(j.pos.x + x, cy))
		draw_polyline(pts, c, 3.0)
		for i in 4:
			var x2 := -15.0 + i * 10.0
			var by2: float = y + side * (-0.012 * x2 * x2)
			draw_colored_polygon(PackedVector2Array([Vector2(j.pos.x + x2 - 3, by2), Vector2(j.pos.x + x2 + 3, by2), Vector2(j.pos.x + x2, by2 - side * 8)]), c)


func _draw_crack(k: Dictionary) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = k.seed
	var c: Color = k.col
	c.a = clampf(k.life * 1.5, 0.0, 0.8)
	for i in 6:
		var a := r.randf() * TAU
		var p: Vector2 = k.pos
		for seg in 3:
			var q := p + Vector2(cos(a), sin(a) * 0.45) * float(k.r) / 3.0
			draw_line(p, q, c, 2.0)
			p = q
			a += r.randf_range(-0.6, 0.6)


func _draw_star(c: Vector2, r: float, n: int, rot: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in n * 2:
		var a := rot + i * PI / n - PI / 2
		pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	draw_colored_polygon(pts, col)


# ------------------------------------------------------------------ catch sequence (view only; the sim decides)

const ABSORB := 0.4
const DROP := 0.55


## The critter turns to radiant energy and is pulled into the Poké Ball in a swirling capture beam!
func _draw_absorb(u: BattleUnit) -> void:
	var k: float = clampf(catch_fx.t / ABSORB, 0, 1)
	if k >= 1.0:
		return
	var sid := Data.sprite_key(u)
	var size_k := _size_k_u(u)
	var ucol := Data.type_color(u.type)
	var p: Vector2 = u.pos.lerp(catch_fx.hit + Vector2(0, 10), k * k)
	# Swirling crimson/gold capture beam cone + glowing energy ribbons
	var cone := PackedVector2Array([catch_fx.hit, u.pos + Vector2(-30.0 * (1.0 - k * 0.6), 4.0), u.pos + Vector2(30.0 * (1.0 - k * 0.6), 4.0)])
	draw_colored_polygon(cone, Color(1.0, 0.35, 0.35, 0.22 * (1.0 - k * 0.3)))
	_draw_frame(sid, "idle", 0, "white", p, Vector2(u.face, 1) * size_k * (1.0 - k * 0.94), 1.0 - k * 0.15, k * 0.6 * u.face, Color(1.0, 0.92, 0.95).lerp(ucol.lightened(0.5), 0.35))
	for i in 12:   # spiraling ribbons of light flowing into the Poké Ball
		var a: float = TAU * float(i) / 12.0 + float(catch_fx.t) * 11.0
		var rad := (42.0 if i % 2 == 0 else 28.0) * (1.0 - k)
		var from: Vector2 = u.pos + Vector2(0, -18) + Vector2(cos(a) * rad, sin(a) * rad * 0.65)
		var rc := Color(1.0, 0.95, 0.78, 0.85 * (1.0 - k)) if i % 2 == 0 else Color(ucol.lightened(0.45), 0.8 * (1.0 - k))
		draw_line(from, from.lerp(catch_fx.hit, 0.65 + 0.35 * k), rc, 3.2)


## Poké Ball position, tilt, tension shakes, and epic caught starburst!
func _draw_catch() -> void:
	if catch_fx.is_empty():
		return
	var t: float = catch_fx.t
	var cid: String = catch_fx.charm
	var L := CharmArt.look(cid)
	var hit: Vector2 = catch_fx.hit
	var ground: Vector2 = catch_fx.ground
	var pos := hit
	var rot := 0.0
	var r := 13.5
	if t < ABSORB:
		rot = t * 20.0
		draw_circle(hit, 22.0 + 7.0 * sin(t * 34.0), Color(1, 0.95, 0.85, 0.42))
	elif t < ABSORB + DROP:
		# fall to the ground with two crisp shrinking bounces
		var k := (t - ABSORB) / DROP
		var y := 0.0
		if k < 0.5:
			y = lerpf(hit.y, ground.y, (k / 0.5) * (k / 0.5))
		elif k < 0.8:
			if not catch_fx.get("landed", false):
				catch_fx.landed = true
				rings.append({"pos": ground + Vector2(0, r * 0.6), "r0": 6.0, "r1": 34.0, "life": 0.28, "dur": 0.28, "col": Color(1, 1, 1, 0.7), "thick": 2.2, "flat": true})
			y = ground.y - sin((k - 0.5) / 0.3 * PI) * 16.0
		else:
			y = ground.y - sin((k - 0.8) / 0.2 * PI) * 5.0
		pos = Vector2(hit.x, y)
		rot = (1.0 - k) * 2.4
	else:
		pos = ground
	var on_ground := t >= ABSORB + DROP
	if on_ground:
		_xf(ground + Vector2(0, r * 0.95), 0, Vector2(1, 0.32))
		draw_circle(Vector2.ZERO, r * 1.25, Color(0, 0, 0, 0.42))
		_xf(Vector2.ZERO)
	# rocking + tension button glow on each shake
	var since: float = t - float(catch_fx.shake_t)
	if since >= 0.0 and since < 0.9 and catch_fx.result == "":
		rot = sin(since * 16.0) * 0.62 * exp(-since * 3.0)
	if catch_fx.result == "free":
		_draw_charm_burst(cid, L, t - float(catch_fx.rt), pos, r)
		return
	CharmArt.draw(self, cid, pos, r, rot, sim.t)
	if on_ground and catch_fx.result == "":
		var btn_a := 0.45 + 0.45 * absf(sin(t * 7.0))
		var b_col := Color(1.0, 0.32, 0.32, btn_a) if int(catch_fx.get("shake_n", 0)) < 2 else Color(1.0, 0.84, 0.25, btn_a)
		draw_circle(pos, r * 0.32, b_col)
		if since >= 0.0 and since < 0.45:
			var sa := 1.0 - since / 0.45
			for si in 6:
				var ang := TAU * float(si) / 6.0 + since * 3.0
				var p0 := pos + Vector2.from_angle(ang) * (r + 3.0 + since * 28.0)
				var p1 := pos + Vector2.from_angle(ang) * (r + 10.0 + since * 36.0)
				draw_line(p0, p1, Color(1.0, 0.94, 0.62, sa), 2.2)
	if catch_fx.result == "caught":
		var ck: float = t - float(catch_fx.rt)
		if ck < 1.4:   # epic click: 10 golden/rainbow stars burst out in a fountain!
			for i in 10:
				var a := -PI / 2.0 + (float(i) - 4.5) * 0.34
				var spd := 75.0 + float(i % 3) * 26.0
				var sp := Vector2.from_angle(a) * (16.0 + ck * spd)
				var scol := Color.from_hsv(fmod(float(i) * 0.12 + ck, 1.0), 0.75, 1.0, 1.0 - ck / 1.4) if catch_fx.get("shiny", false) else Color(1.0, 0.92, 0.45, 1.0 - ck / 1.4)
				_draw_star(pos + sp + Vector2(0, ck * ck * 44.0), 7.5 * (1.0 - ck / 1.4) + 2.5, 5, ck * 5.0 + float(i), scol)
		draw_arc(pos, r * 1.65 + sin(t * 5.0) * 2.5, 0, TAU, 28, Color(Color("#ffe066"), 0.75), 2.5)
		draw_arc(pos, r * 2.15 + cos(t * 4.0) * 2.0, 0, TAU, 28, Color(Color(L.shell).lightened(0.45), 0.45), 1.8)


## The shell splits into two halves that fly apart while the critter bursts back out.
func _draw_charm_burst(cid: String, L: Dictionary, k: float, pos: Vector2, r: float) -> void:
	if k > 0.7:
		return
	var a := clampf(1.0 - k / 0.7, 0, 1)
	for side in [-1.0, 1.0]:
		var off := Vector2(side * (8.0 + k * 105.0), -k * 68.0 + k * k * 175.0)
		var half := PackedVector2Array()
		for i in 13:
			var ang: float = -PI / 2.0 + float(side) * PI * float(i) / 12.0
			half.append(pos + off + Vector2.from_angle(ang) * r)
		draw_colored_polygon(half, Color(Color(L.shell), a))
		draw_polyline(half, Color(Color(L.ridge).darkened(0.4), a), 2.0)
	draw_circle(pos, r * (1.2 + k * 7.5), Color(1, 0.92, 0.85, 0.65 * a))


## After the click: an epic collector-grade card pops in with turning sunburst rays, live animated Pokémon, and sparkles!
func _draw_caught_card(W: float, H: float) -> void:
	if catch_fx.is_empty() or catch_fx.result != "caught":
		return
	var k: float = float(catch_fx.t) - float(catch_fx.rt) - 0.65
	if k < 0.0:
		return
	var u: BattleUnit = catch_fx.unit
	var is_sh := bool(catch_fx.get("shiny", false))
	var L := CharmArt.look(String(catch_fx.charm))
	var ucol := Data.type_color(u.type)
	var accent := Color("#ffcf3f") if is_sh else Color(L.shell).lightened(0.2)
	var pop := 1.0 + sin(minf(k / 0.32, 1.0) * PI) * 0.14 if k < 0.32 else 1.0
	var grow := minf(k / 0.20, 1.0) * pop
	var c := Vector2(W / 2.0, H / 2.0 - 8.0)
	draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.02, 0.07, 0.56 * minf(k / 0.28, 1.0)))
	# Turning golden / rainbow sunburst rays behind the card
	var r1 := 320.0 * grow
	if r1 > 2.0:
		for i in 20:
			var a: float = TAU * float(i) / 20.0 + k * 0.55
			var ray_c := Color.from_hsv(fmod(float(i) * 0.05 + k * 0.35, 1.0), 0.7, 1.0, 0.22) if is_sh else Color(1.0, 0.92, 0.58, 0.18 if i % 2 == 0 else 0.10)
			draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(a - 0.07) * r1, c + Vector2.from_angle(a + 0.07) * r1]), ray_c)
	# Sleek Collector-Grade Card
	var sz := Vector2(340, 244) * grow
	var r := Rect2(c - sz / 2.0, sz)
	draw_rect(r.grow(6), Color(accent, 0.35))
	draw_rect(r.grow(4), Color("#141229"))
	draw_rect(r, Color("#1a1d36"))
	draw_rect(Rect2(r.position + Vector2(8, 42 * grow), Vector2(sz.x - 16, sz.y - 50 * grow)), Color("#fdf7e6"))
	draw_rect(Rect2(r.position, Vector2(sz.x, 40 * grow)), accent)
	draw_rect(r.grow(4), Color("#ffe066") if is_sh else Color("#ffcf3f"), false, 3.5)
	if grow < 0.9:
		return
	var title_txt := "★ SHINY CATCH! ★" if is_sh else "GOTCHA! CAUGHT!"
	_outlined(Vector2(c.x, r.position.y + 28), title_txt, 22, Color("#fff8d6") if is_sh else Color.WHITE, true)
	# Glowing type-colored aura behind the live-animated captured Pokémon
	draw_circle(c + Vector2(0, 14), 56.0, Color(ucol, 0.22))
	draw_arc(c + Vector2(0, 14), 56.0, 0, TAU, 36, Color(ucol, 0.55), 2.5)
	var csid := Data.sprite_key(u)
	var ctex := Data.sheet(csid, "idle")
	var cell := float(ctex.get_height()) * PX   # fit the card whatever the sprite's size
	var bob := sin(k * 3.5) * 3.5
	_draw_frame(csid, "idle", int(k * 7.0) % Data.frames(ctex), Data.variant_of(u), c + Vector2(0, 68 + bob), Vector2(1, 1) * clampf(114.0 / cell, 0.55, 2.2))
	var lv_s := "  Lv%d" % u.src.level if (u.src and u.src.level > 0) else ""
	_outlined(Vector2(c.x, r.end.y - 16), "%s%s" % [u.name.to_upper(), lv_s], 19, Color("#241b3d"), true)
	CharmArt.draw(self, String(catch_fx.charm), Vector2(r.end.x - 26, r.position.y + 20), 11.5, sin(k * 2.4) * 0.35, sim.t)
	CharmArt.draw(self, String(catch_fx.charm), Vector2(r.position.x + 26, r.position.y + 20), 11.5, -sin(k * 2.4) * 0.35, sim.t)
	for i in 10:   # twinkling starfield around the card
		var ph := k * 2.8 + float(i) * 0.9
		var tw := absf(sin(ph))
		var p := c + Vector2.from_angle(float(i) * TAU / 10.0 + k * 0.25) * Vector2(205, 134)
		var tc := Color.from_hsv(fmod(float(i) * 0.1 + k * 0.5, 1.0), 0.75, 1.0, tw) if is_sh else Color(1, 0.95, 0.58, tw)
		_draw_star(p, 3.5 + tw * 7.0, 4, ph * 0.35, tc)


# ------------------------------------------------------------------ grand arenas (legends and bosses)

## Under the critters: a turning seal of light under the foe and a slow pulse on the floor.
func _draw_epic_floor(W: float, H: float) -> void:
	var col := Color(epic.get("color", "#ffd84a"))
	var t := sim.t
	var pulse := 0.5 + 0.5 * sin(t * 1.6)
	draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.0, 0.06, 0.28))   # darker, moodier backdrop
	var foe: BattleUnit = null
	for u in sim.all_units():
		if u.s == 1 and u.hp > 0:
			foe = u
			break
	var c := foe.pos + Vector2(0, 4) if foe else Vector2(W * 0.7, H / 2.0)
	_xf(c, 0, Vector2(1, 0.42))
	draw_circle(Vector2.ZERO, 96, Color(col, 0.10 + 0.06 * pulse))
	for ring_i in 3:
		var r := 58.0 + ring_i * 22.0
		draw_arc(Vector2.ZERO, r, 0, TAU, 64, Color(col, 0.55 - ring_i * 0.14), 2.5 - ring_i * 0.5)
	for i in 12:   # runes turning around the seal
		var a: float = TAU * i / 12.0 + t * 0.35
		var p := Vector2.from_angle(a) * 69.0
		draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), Color(col.lightened(0.4), 0.8))
	for i in 3:    # a triangle star inside
		var a0: float = TAU * i / 3.0 - t * 0.5
		draw_line(Vector2.from_angle(a0) * 58.0, Vector2.from_angle(a0 + TAU / 3.0) * 58.0, Color(col, 0.45), 2.0)
		var a1: float = a0 + PI / 3.0
		draw_line(Vector2.from_angle(a1) * 58.0, Vector2.from_angle(a1 + TAU / 3.0) * 58.0, Color(col, 0.45), 2.0)
	_xf(Vector2.ZERO)


## Over everything: slanted light shafts, rising motes in the arena's colour and a breathing vignette.
func _draw_epic_air(W: float, H: float) -> void:
	var col := Color(epic.get("color", "#ffd84a"))
	var t := sim.t
	for i in 5:   # light shafts from above
		var x := W * (0.1 + 0.2 * i) + sin(t * 0.3 + i * 1.7) * 30.0
		var a := 0.05 + 0.04 * sin(t * 0.8 + i * 2.1)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 30, 0), Vector2(x + 30, 0), Vector2(x + 150, H), Vector2(x + 40, H)]), Color(col.lightened(0.5), a))
	if epic_motes.is_empty():
		for i in 46:
			epic_motes.append({"x": randf() * W, "y": randf() * H, "s": randf_range(14, 40), "r": randf_range(1.5, 3.5), "ph": randf() * TAU})
	for m in epic_motes:
		var y: float = fposmod(float(m.y) - t * float(m.s), H)
		var x: float = float(m.x) + sin(t * 0.9 + float(m.ph)) * 10.0
		var tw := 0.4 + 0.6 * absf(sin(t * 2.0 + float(m.ph)))
		draw_circle(Vector2(x, y), float(m.r) * 2.2, Color(col, 0.12 * tw))
		draw_circle(Vector2(x, y), float(m.r), Color(col.lightened(0.6), 0.8 * tw))
	var v := 0.30 + 0.06 * sin(t * 1.2)   # breathing vignette
	for i in 10:
		var c := Color(0, 0, 0, v / 10.0)
		var e := 10.0 + i * 9.0
		draw_rect(Rect2(0, 0, W, e), c)
		draw_rect(Rect2(0, H - e, W, e), c)
		draw_rect(Rect2(0, 0, e * 1.4, H), c)
		draw_rect(Rect2(W - e * 1.4, 0, e * 1.4, H), c)
