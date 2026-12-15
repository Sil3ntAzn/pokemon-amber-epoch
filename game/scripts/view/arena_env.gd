extends RefCounted
## Battle arena depth stack and living ground for ArenaView (all numbers in world/arenas.json "layers").
##   back  (drawn first):  far scenery ring with a slow drift against the camera, then the open floor, floor zones and markings
##   front (over critters): props nearest the camera with a faster drift, vent plumes, wind, climax ember streaks, spotlights
## Also: footstep and dash particles matched to the ground, a 0.6 s weather tint fade, and hazard warnings/eruptions.
## The layers come from tools/split-arenas.py; an arena without them falls back to the single painted backdrop.

var view            # ArenaView
var sim: BattleSim
var L: Dictionary = {}
var far: Texture2D
var floor_tex: Texture2D
var front: Texture2D
var ground := "dust"
var gcol := Color("#c9a27a")
var wtint := Color.WHITE          # current weather tint (fades toward the target)
var wtarget := Color.WHITE
var steps := {}                   # uid -> {"last": Vector2, "acc": float, "state": String}
var warns: Array = []             # vent warnings {pos, r, t, dur, col}
var plumes: Array = []            # eruptions {pos, r, t, col}
var streaks: Array = []           # wind / climax ember streaks {pos, vel, len, col}
var motes: Array = []             # biome-matched floating atmosphere (embers, leaves, mist, stadium dust)
var arena_pulse := 0.0            # reactive stadium floor/light pulse on big hits & signatures
var arena_pulse_col := Color("#ffe066")
var clock := 0.0
var omen := {}


func setup(v, s: BattleSim) -> void:
	view = v
	sim = s
	L = _arenas().get("layers", {})
	var key: String = String(sim.arena.get("key", sim.arena.get("img", "")))
	far = Data._load_png("res://art/arenas/layers/%s_far.png" % key)
	floor_tex = Data._load_png("res://art/arenas/layers/%s_floor.png" % key)
	front = Data._load_png("res://art/arenas/layers/%s_front.png" % key)
	ground = String(sim.arena.get("ground", L.get("ground_by_img", {}).get(key, "dust")))
	gcol = Color(L.get("ground_colors", {}).get(ground, "#c9a27a"))
	wtarget = _wcol(sim.weather)
	wtint = wtarget
	omen = sim.arena.get("omen", {}) if sim.arena.get("omen", {}) is Dictionary else {}
	var n := 0
	if bool(sim.arena.get("wind", false)):
		n = 14
	if not omen.is_empty():
		n += int(omen.get("streaks", 10))
	for i in n:
		streaks.append(_new_streak(true))
	motes.clear()
	for i in 24:
		motes.append(_new_mote(true))


func pulse_arena(col: Color, strength := 0.7) -> void:
	arena_pulse = maxf(arena_pulse, clampf(strength, 0.0, 1.0))
	arena_pulse_col = col


func _new_mote(anywhere: bool) -> Dictionary:
	var W := sim.W
	var H := sim.H
	var col := Color("#fff3c4")
	var vel := Vector2(randf_range(-14, 18), randf_range(-18, -6))
	var sz := randf_range(2.0, 4.2)
	match ground:
		"ash":
			col = Color("#ff8a3d").lerp(Color("#ffe066"), randf())
			vel = Vector2(randf_range(-28, 28), randf_range(-52, -22))
			sz = randf_range(2.0, 4.0)
		"leaf":
			col = Color("#9be564").lerp(Color("#ffe57f"), randf() * 0.65)
			vel = Vector2(randf_range(-24, 16), randf_range(12, 28))
			sz = randf_range(2.6, 4.8)
		"snow":
			col = Color("#e3f6ff").lerp(Color.WHITE, randf())
			vel = Vector2(randf_range(-20, 12), randf_range(18, 40))
			sz = randf_range(2.0, 3.8)
		"splash":
			col = Color("#8fe8ff").lerp(Color.WHITE, randf() * 0.5)
			vel = Vector2(randf_range(-16, 16), randf_range(-22, -8))
			sz = randf_range(2.2, 4.2)
		"stone":
			col = Color("#ffe599").lerp(Color("#80e8ff"), randf() * 0.4)
			vel = Vector2(randf_range(-12, 12), randf_range(-14, -5))
			sz = randf_range(1.8, 3.4)
		_:
			col = Color("#ffe6a8").lerp(Color.WHITE, randf() * 0.45)
			vel = Vector2(randf_range(-16, 16), randf_range(-14, -4))
	var p := Vector2(randf() * W, randf() * H) if anywhere else Vector2(randf() * W, H + 8.0 if vel.y < 0.0 else -8.0)
	return {"pos": p, "vel": vel, "sz": sz, "col": col, "ph": randf() * TAU}


static var _cache := {}


static func _arenas() -> Dictionary:
	if _cache.is_empty():
		var f := FileAccess.open("res://world/arenas.json", FileAccess.READ)
		_cache = JSON.parse_string(f.get_as_text()) if f else {}
	return _cache


func layered() -> bool:
	return far != null and floor_tex != null


func _wcol(w: String) -> Color:
	return Color(L.get("weather_tint", {}).get(w, "#ffffff"))


## Camera drift for a layer: the far ring lags the camera, the front props lead it. Calm camera: none.
func _drift(k: float) -> Vector2:
	if view.calm or not view.cam_enabled or view.cam_focus == Vector2.ZERO:
		return Vector2.ZERO
	var d: Vector2 = (view.cam_focus - Vector2(sim.W, sim.H) / 2.0) * k
	var m := float(L.get("max_shift", 12.0))
	return Vector2(clampf(d.x, -m, m), clampf(d.y, -m, m))


func _cover(tex: Texture2D, W: float, H: float, scale := 1.0) -> Rect2:
	var ts := tex.get_size()
	var k := maxf(W / ts.x, H / ts.y) * scale
	var sz := ts * k
	return Rect2((Vector2(W, H) - sz) / 2.0, sz)


# ------------------------------------------------------------------ update

func step(dt: float) -> void:
	clock += dt
	wtarget = _wcol(sim.weather)
	var fade := maxf(0.05, float(L.get("weather_fade", 0.6)))
	wtint = wtint.lerp(wtarget, clampf(dt * 4.0 / fade, 0.0, 1.0))   # ~95 % of the way in the fade time
	for w in warns:
		w.t += dt
	warns = warns.filter(func(w): return w.t < w.dur)
	for p in plumes:
		p.t += dt
	plumes = plumes.filter(func(p): return p.t < 0.45)
	for s in streaks:
		s.pos += s.vel * dt
		if s.pos.x < -60 or s.pos.x > sim.W + 60 or s.pos.y > sim.H + 40:
			var ns := _new_streak(false)
			s.pos = ns.pos
			s.vel = ns.vel
	arena_pulse = maxf(0.0, arena_pulse - dt * 2.2)
	for m in motes:
		m.ph = float(m.ph) + dt * 2.2
		m.pos += (m.vel + Vector2(sin(float(m.ph)) * 10.0, 0.0)) * dt
		if m.pos.x < -16 or m.pos.x > sim.W + 16 or m.pos.y < -16 or m.pos.y > sim.H + 16:
			var nm := _new_mote(false)
			m.pos = nm.pos
			m.vel = nm.vel
			m.col = nm.col
	_footsteps()


func _new_streak(anywhere: bool) -> Dictionary:
	var ember := not omen.is_empty() and (not bool(sim.arena.get("wind", false)) or randf() < 0.5)
	if ember:   # climax: embers raining diagonally
		var p := Vector2(randf() * sim.W * 1.2, randf() * sim.H if anywhere else -20.0)
		return {"pos": p, "vel": Vector2(-120, 260) * randf_range(0.8, 1.3), "len": randf_range(10, 22), "col": Color(omen.get("sky", "#c0283a")).lightened(0.35)}
	var y := randf() * sim.H
	return {"pos": Vector2(randf() * sim.W if anywhere else sim.W + 40.0, y), "vel": Vector2(-randf_range(380, 560), 0), "len": randf_range(26, 60), "col": Color(1, 0.92, 0.78, 0.22)}


func _footsteps() -> void:
	var stride := float(L.get("footstep_stride", 34.0))
	for u in sim.all_units():
		if u.hp <= 0:
			steps.erase(u.uid)
			continue
		var st: Dictionary = steps.get(u.uid, {"last": u.pos, "acc": 0.0, "state": u.state})
		var moved: float = u.pos.distance_to(st.last)
		var dashing: bool = u.state in ["dash", "dodge", "lunge"]
		if dashing and not (String(st.state) in ["dash", "dodge", "lunge"]):
			_puff(u.pos, u.pos - st.last, true)   # take-off burst
		if moved < 40.0:   # (a bigger jump is a teleport or a swap, not a step)
			st.acc += moved
		if st.acc >= (stride * 0.6 if dashing else stride):
			st.acc = 0.0
			_puff(u.pos, u.pos - st.last, dashing)
		st.last = u.pos
		st.state = u.state
		steps[u.uid] = st


## Ground particles at a critter's feet, flung back from its motion. Splash and stone leave a flat ring too.
func _puff(pos: Vector2, motion: Vector2, dash: bool) -> void:
	var back := -motion.normalized() if motion.length() > 0.1 else Vector2(randf_range(-1, 1), 0).normalized()
	var n := int(L.get("dash_burst", 8)) if dash else 2
	var spd := 140.0 if dash else 70.0
	for i in n:
		var dir := back.rotated(randf_range(-0.8, 0.8))
		var col := gcol
		var grav := 220.0
		var size := randf_range(3.0, 5.0)
		match ground:
			"leaf":
				col = gcol.darkened(randf() * 0.35)
				grav = 60.0
			"ash":
				col = gcol.lerp(Color("#fff176"), randf() * 0.6)
				grav = -40.0
				size = randf_range(2.0, 3.5)
			"snow":
				col = Color.WHITE.lerp(gcol, randf())
				grav = 40.0
			"splash":
				grav = 420.0
				size = randf_range(2.0, 3.4)
			"stone":
				col = gcol.darkened(randf() * 0.4)
				size = randf_range(2.0, 3.0)
		view.parts.append({"pos": pos + Vector2(randf_range(-5, 5), -2), "vel": dir * randf_range(0.5, 1.0) * spd + Vector2(0, -randf_range(30, 90 if ground == "splash" else 50)),
			"life": randf_range(0.22, 0.42), "max": 0.42, "col": col, "size": size, "grav": grav})
	if ground == "splash" or (dash and ground in ["stone", "ash"]):
		var rc := gcol
		rc.a = 0.7
		view.rings.append({"pos": pos, "r0": 6.0 if not dash else 10.0, "r1": 26.0 if not dash else 44.0, "life": 0.36, "dur": 0.36, "col": rc, "thick": 2.0, "flat": true})


func on_event(e: Dictionary) -> void:
	match String(e.e):
		"hazard_warn":
			warns.append({"pos": e.pos, "r": float(e.r), "t": 0.0, "dur": float(e.time), "col": Color(e.color)})
		"hazard_burst":
			var c := Color(e.color)
			plumes.append({"pos": e.pos, "r": float(e.r), "t": 0.0, "col": c})
			view._burst(e.pos + Vector2(0, -10), c, {"count": 22, "speed": 260, "life": 0.6, "size": 4, "gravity": 320})
			view._burst(e.pos + Vector2(0, -10), Color.WHITE, {"count": 8, "speed": 160, "life": 0.35, "size": 3, "gravity": 200})
			view.rings.append({"pos": e.pos, "r0": 12.0, "r1": float(e.r) * 1.5, "life": 0.36, "dur": 0.36, "col": c, "thick": 4.0, "flat": true})
			view.scars.append({"kind": "star", "pos": e.pos, "r": float(e.r) * 0.7, "points": 7, "rot": randf() * TAU, "col": c.darkened(0.55), "life": 3.0})
			view._shake(6.0)
			Sfx.play("hit_super", -6.0)


# ------------------------------------------------------------------ drawing

## Far ring, floor, floor zones and markings. Called from ArenaView._draw_bg with the camera transform set.
func draw_back(off: Vector2, W: float, H: float, tint: Color) -> void:
	var t := tint * wtint
	if layered():
		var fd := _drift(float(L.get("far_drift", 0.05)))
		var ft := t
		if not omen.is_empty():
			ft = ft.lerp(Color(omen.get("sky", "#c0283a")), float(omen.get("strength", 0.22)) * (0.85 + 0.15 * sin(clock * 1.7)))
		view._xf(off + fd)
		view.draw_texture_rect(far, _cover(far, W, H, float(L.get("far_scale", 1.03))), false, ft)
		view._xf(off)
		var dim := float(L.get("floor_dim", 0.94))
		var fl := Color(t.r * dim, t.g * dim, t.b * dim, 1.0)
		if not omen.is_empty():
			fl = fl.lerp(Color(omen.get("sky", "#c0283a")), float(omen.get("floor_strength", 0.14)))
		view.draw_texture_rect(floor_tex, _cover(floor_tex, W, H), false, fl)
	elif view.bg:
		view.draw_texture_rect(view.bg, _cover(view.bg, W, H), false, t)
	# Atmospheric depth haze separating horizon from battle floor + subtle reactive energy glow
	var haze_col := Color(0.95, 0.78, 0.55, 0.07) if ground in ["dust", "ash"] else (Color(0.55, 0.85, 1.0, 0.07) if ground in ["splash", "snow"] else Color(0.75, 0.92, 0.72, 0.06))
	if not omen.is_empty():
		haze_col = Color(Color(omen.get("sky", "#c0283a")), 0.14)
	view._xf(off)
	view.draw_rect(Rect2(0, 0, W, H * 0.28), haze_col)
	if arena_pulse > 0.01:
		var pc := arena_pulse_col
		view.draw_rect(Rect2(0, 0, W, H), Color(pc, 0.10 * arena_pulse))
	_draw_pokemon_stage(off, W, H)
	_draw_zones(off)
	if String(sim.arena.get("markings", "")) == "coliseum":
		_draw_coliseum(off, W, H)
	if sim.dojo != "":
		_draw_dojo_ranges(off)


## Classic Pokémon / Pokémon Studio (PSDK) battle stage: biome-matched elliptical battle pads + official Poké Ball court markings on Trainer/Gym battles.
func _draw_pokemon_stage(off: Vector2, W: float, H: float) -> void:
	var r: Rect2 = sim.field_rect()
	var mid: Vector2 = r.get_center()
	var pad_fill := Color("#6ec254")
	var pad_rim := Color("#3d7d2c")
	var pad_hi := Color("#a8eb7a")
	match ground:
		"leaf":
			pad_fill = Color("#5eb848")
			pad_rim = Color("#2e6924")
			pad_hi = Color("#9be86e")
		"ash":
			pad_fill = Color("#633b2e")
			pad_rim = Color("#ff702e")
			pad_hi = Color("#ffb35c")
		"snow":
			pad_fill = Color("#cce8f7")
			pad_rim = Color("#6ca8d4")
			pad_hi = Color("#ffffff")
		"splash":
			pad_fill = Color("#46a8d6")
			pad_rim = Color("#1e6291")
			pad_hi = Color("#9ef0ff")
		"stone":
			pad_fill = Color("#8f8b84")
			pad_rim = Color("#4c4945")
			pad_hi = Color("#ded7c8")
		"wood":
			pad_fill = Color("#a87a4a")
			pad_rim = Color("#5c3d1e")
			pad_hi = Color("#deb478")
		_:
			pad_fill = Color("#8bc263")
			pad_rim = Color("#537d35")
			pad_hi = Color("#c8e88e")
	# Subtle horizon vignette band separating sky/backdrop from battle floor (PSDK depth look)
	view._xf(off)
	view.draw_rect(Rect2(0, r.position.y - 24.0, W, 28.0), Color(pad_rim, 0.10))
	# Trainer / Rival / Gym / Champion official Pokémon court frame + center Poké Ball emblem
	if not sim.wild and String(sim.arena.get("markings", "")) != "coliseum":
		var line_c := Color(1.0, 0.96, 0.86, 0.28)
		view.draw_rect(r.grow(-10.0), line_c, false, 3.0)
		view.draw_line(Vector2(mid.x, r.position.y + 10.0), Vector2(mid.x, r.end.y - 10.0), line_c, 2.5)
		view._xf(off + mid, 0.0, Vector2(1.0, 0.52))
		view.draw_circle(Vector2.ZERO, 66.0, Color(pad_rim, 0.14))
		view.draw_arc(Vector2.ZERO, 66.0, 0.0, TAU, 48, Color(1.0, 0.92, 0.68, 0.34), 3.5)
		view.draw_line(Vector2(-64.0, 0.0), Vector2(-18.0, 0.0), Color(1.0, 0.92, 0.68, 0.32), 3.0)
		view.draw_line(Vector2(18.0, 0.0), Vector2(64.0, 0.0), Color(1.0, 0.92, 0.68, 0.32), 3.0)
		view.draw_arc(Vector2.ZERO, 18.0, 0.0, TAU, 28, Color(1.0, 0.92, 0.68, 0.42), 3.5)
		view.draw_circle(Vector2.ZERO, 7.0, Color(1.0, 0.85, 0.38, 0.38))
	# Iconic Pokémon elliptical home-base battle pads on Player (left) & Foe (right) sides
	var pad_spots := [
		Vector2(r.position.x + r.size.x * 0.24, mid.y + 18.0),
		Vector2(r.position.x + r.size.x * 0.76, mid.y - 14.0),
	]
	for pi in pad_spots.size():
		var pp: Vector2 = pad_spots[pi]
		var rad := 104.0 if pi == 0 else 96.0
		view._xf(off + pp, 0.0, Vector2(1.0, 0.42))
		view.draw_circle(Vector2(0, 7.0), rad + 5.0, Color(0.0, 0.0, 0.0, 0.22))
		view.draw_circle(Vector2.ZERO, rad, Color(pad_rim, 0.56))
		view.draw_circle(Vector2(0, -3.0), rad - 5.5, Color(pad_fill, 0.52))
		view.draw_arc(Vector2(0, -3.0), rad - 6.0, PI * 1.08, PI * 1.92, 32, Color(pad_hi, 0.42), 2.5)
		view.draw_arc(Vector2.ZERO, rad - 1.0, 0.0, TAU, 44, Color(pad_rim.darkened(0.25), 0.55), 2.5)
	view._xf(off)


## Training Dojo: chalk range rings around your lead (close = bites and claws, mid = bursts, long = beams and sprays).
func _draw_dojo_ranges(off: Vector2) -> void:
	var lead: BattleUnit = null
	for u in sim.side[0]:
		if u.hp > 0:
			lead = u
			break
	if lead == null:
		return
	view._xf(off)
	var font := ThemeDB.fallback_font
	for rg in L.get("dojo_ranges", []):
		var c := Color(rg.color)
		var r := float(rg.r)
		var segs := int(r / 6.0)
		for i in segs:   # dashed chalk ring
			if i % 2 == 0:
				view.draw_arc(lead.pos, r, TAU * i / segs, TAU * (i + 1) / segs, 3, Color(c, 0.85), 3.5)
		var lp: Vector2 = lead.pos + Vector2(r * 0.71 + 4, -r * 0.71)
		view.draw_string_outline(font, lp, String(rg.label), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color(0, 0, 0, 0.8))
		view.draw_string(font, lp, String(rg.label), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, c)


func _draw_zones(off: Vector2) -> void:
	for h in sim.zones:
		if h.kind != "slow":
			continue
		var c := Color(h.color)
		view._xf(off + h.pos, 0, Vector2(1, 0.5))
		view.draw_circle(Vector2.ZERO, h.r, Color(c, 0.55))
		view.draw_arc(Vector2.ZERO, h.r, 0, TAU, 40, Color(c.lightened(0.35), 0.6), 3.0)
		for i in 3:   # slow bubbles
			var ph: float = clock * 1.3 + i * 2.1 + h.pos.x
			var bp := Vector2(cos(ph * 0.7) * h.r * 0.5, sin(ph * 0.9) * h.r * 0.5)
			view.draw_arc(bp, 4.0 + 3.0 * absf(sin(ph * 2.0)), 0, TAU, 12, Color(c.lightened(0.5), 0.5), 2.0)
	for w in warns:   # vent about to erupt: a glowing floor ring with cracks that widen
		var u: float = w.t / w.dur
		var c: Color = w.col
		view._xf(off + w.pos, 0, Vector2(1, 0.5))
		view.draw_circle(Vector2.ZERO, w.r, Color(c, 0.12 + 0.18 * u))
		view.draw_circle(Vector2.ZERO, w.r * u, Color(c, 0.25 + 0.3 * u))
		view.draw_arc(Vector2.ZERO, w.r, 0, TAU, 40, Color(c.lightened(0.3), 0.85), 3.0)
		for ang in [0.15, 1.35, 2.55, 3.9, 5.15]:
			view.draw_line(Vector2.ZERO, Vector2.RIGHT.rotated(ang) * w.r * (0.35 + u * 0.55), Color(c.lightened(0.4), 0.8), 3.0)
		view.draw_circle(Vector2.ZERO, w.r * (0.18 + u * 0.22), Color(1.0, 0.92, 0.6, 0.4 + u * 0.5))
	view._xf(off)


func _draw_coliseum(off: Vector2, W: float, H: float) -> void:
	var r: Rect2 = sim.field_rect()
	var c := Color(1, 1, 1, 0.32)
	var pulse_c := arena_pulse_col if arena_pulse > 0.05 else Color("#ffd84d")
	var pa := 0.45 + 0.35 * arena_pulse
	view._xf(off)
	# Left (Player Blue) & Right (Foe Crimson) stadium half glow strips
	view.draw_rect(Rect2(r.position.x + 6, r.position.y + 6, 6, r.size.y - 12), Color(0.28, 0.65, 1.0, 0.38))
	view.draw_rect(Rect2(r.end.x - 12, r.position.y + 6, 6, r.size.y - 12), Color(1.0, 0.32, 0.42, 0.38))
	view.draw_line(Vector2(r.get_center().x, r.position.y + 8), Vector2(r.get_center().x, r.end.y - 8), c, 4.0)
	for k in [0.25, 0.75]:   # side lanes
		var x: float = r.position.x + r.size.x * k
		var y: float = r.position.y + 14
		while y < r.end.y - 14:
			view.draw_line(Vector2(x, y), Vector2(x, y + 14), Color(1, 0.84, 0.31, 0.25), 3.0)
			y += 28
	# PB Ranked perspective Center Poké Ball Battlefield Seal
	view._xf(off + r.get_center(), 0, Vector2(1, 0.55))
	view.draw_circle(Vector2.ZERO, 94, Color(pulse_c, 0.08 + 0.12 * arena_pulse))
	view.draw_arc(Vector2.ZERO, 92, 0, TAU, 52, Color(pulse_c, pa), 4.5)
	view.draw_arc(Vector2.ZERO, 84, 0, TAU, 48, Color(1, 1, 1, 0.22), 1.5)
	view.draw_line(Vector2(-92, 0), Vector2(-34, 0), Color(1, 1, 1, 0.36), 4.0)
	view.draw_line(Vector2(34, 0), Vector2(92, 0), Color(1, 1, 1, 0.36), 4.0)
	view.draw_circle(Vector2.ZERO, 34, Color(0.08, 0.10, 0.20, 0.35))
	view.draw_arc(Vector2.ZERO, 34, 0, TAU, 36, Color(0.28, 0.92, 1.0, 0.55 + 0.3 * arena_pulse), 3.5)
	view.draw_circle(Vector2.ZERO, 14, Color(1, 1, 1, 0.25 + 0.35 * arena_pulse))
	view._xf(off)


## Over the critters: vent plumes, front prop layer, atmospheric motes, wind/ember streaks, and volumetric stadium spotlights.
func draw_front(off: Vector2, W: float, H: float, tint: Color, draw_props := true) -> void:
	for p in plumes:
		var u: float = p.t / 0.45
		var a := 1.0 - pow(u, 1.6)
		var w: float = p.r * (1.0 - u * 0.35) * (1.0 if u > 0.14 else u / 0.14)
		var h: float = p.r * 3.0 * minf(1.0, u / 0.22)
		var c: Color = p.col
		view._xf(off)
		view.draw_line(p.pos, p.pos - Vector2(0, h), Color(c, a * 0.4), w * 1.4)
		view.draw_line(p.pos, p.pos - Vector2(0, h), Color(c.lightened(0.3), a * 0.85), w * 0.8)
		view.draw_line(p.pos, p.pos - Vector2(0, h), Color(1, 0.97, 0.8, a * 0.95), w * 0.35)
	if draw_props and layered() and front:
		view._xf(off - _drift(float(L.get("front_drift", 0.09))))
		view.draw_texture_rect(front, _cover(front, W, H), false, tint * wtint)
	view._xf(off)
	# Biome-matched drifting atmospheric motes (embers, leaves, mist, stadium sparkles)
	for m in motes:
		var tw := 0.45 + 0.55 * absf(sin(float(m.ph)))
		var mc: Color = m.col
		mc.a = (0.55 if ground == "ash" else 0.38) * tw
		if ground == "ash":
			view.draw_circle(m.pos, float(m.sz) * 1.8, Color(mc, mc.a * 0.3))
			view.draw_circle(m.pos, float(m.sz) * 0.75, mc)
		else:
			view.draw_circle(m.pos, float(m.sz) * 0.85, mc)
	for s in streaks:
		view.draw_line(s.pos, s.pos - s.vel.normalized() * s.len, s.col, 3.0)
		if s.col.a > 0.5:
			view.draw_circle(s.pos, 2.5, Color(1, 0.95, 0.75, 0.9))
	# Volumetric PB Ranked Stadium Spotlights or Outdoor Sunbeams
	var is_stadium: bool = bool(sim.arena.get("final", false)) or String(sim.arena.get("markings", "")) == "coliseum" or bool(view.ring)
	var sw := sin(clock * 0.55) * 48.0
	if is_stadium:
		var boost := 0.075 + 0.045 * arena_pulse
		var c_left := Color(1.0, 0.92, 0.65, boost) if arena_pulse < 0.1 else Color(arena_pulse_col.lightened(0.3), boost)
		var c_right := Color(0.30, 0.88, 1.0, boost) if arena_pulse < 0.1 else Color(arena_pulse_col.lightened(0.3), boost)
		view.draw_colored_polygon(PackedVector2Array([Vector2(W * 0.08, 0), Vector2(W * 0.16, 0), Vector2(W * 0.42 + sw, H), Vector2(W * 0.22 + sw, H)]), c_left)
		view.draw_colored_polygon(PackedVector2Array([Vector2(W * 0.84, 0), Vector2(W * 0.92, 0), Vector2(W * 0.78 - sw, H), Vector2(W * 0.58 - sw, H)]), c_right)
	elif not view.ground:
		# Soft diagonal natural sunbeams across outdoor arenas
		var sbc := Color(1.0, 0.94, 0.72, 0.045) if ground != "ash" else Color(1.0, 0.52, 0.22, 0.055)
		for bi in 2:
			var bx := W * (0.18 + float(bi) * 0.42) + sin(clock * 0.3 + float(bi)) * 18.0
			view.draw_colored_polygon(PackedVector2Array([Vector2(bx, 0), Vector2(bx + 68.0, 0), Vector2(bx + 170.0, H), Vector2(bx + 75.0, H)]), sbc)
