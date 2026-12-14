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
	_draw_zones(off)
	if String(sim.arena.get("markings", "")) == "coliseum":
		_draw_coliseum(off, W, H)
	if sim.dojo != "":
		_draw_dojo_ranges(off)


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
	var c := Color(1, 1, 1, 0.28)
	view._xf(off)
	view.draw_line(Vector2(r.get_center().x, r.position.y + 10), Vector2(r.get_center().x, r.end.y - 10), c, 4.0)
	for k in [0.25, 0.75]:   # side lanes
		var x: float = r.position.x + r.size.x * k
		var y: float = r.position.y + 14
		while y < r.end.y - 14:
			view.draw_line(Vector2(x, y), Vector2(x, y + 14), Color(1, 0.84, 0.31, 0.22), 3.0)
			y += 28
	view._xf(off + r.get_center(), 0, Vector2(1, 0.55))
	view.draw_arc(Vector2.ZERO, 90, 0, TAU, 48, Color(1, 0.84, 0.31, 0.45), 4.0)
	view.draw_arc(Vector2.ZERO, 36, 0, TAU, 32, Color(0.22, 0.91, 1.0, 0.4), 3.0)
	view._xf(off)


## Over the critters: vent plumes, the front prop layer, wind and climax streaks, Grand Final spotlights.
func draw_front(off: Vector2, W: float, H: float, tint: Color) -> void:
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
	if layered() and front:
		view._xf(off - _drift(float(L.get("front_drift", 0.09))))
		view.draw_texture_rect(front, _cover(front, W, H), false, tint * wtint)
	view._xf(off)
	for s in streaks:
		view.draw_line(s.pos, s.pos - s.vel.normalized() * s.len, s.col, 3.0)
		if s.col.a > 0.5:
			view.draw_circle(s.pos, 2.5, Color(1, 0.95, 0.75, 0.9))
	if bool(sim.arena.get("final", false)):   # Grand Final: two sweeping spotlights
		var sw := sin(clock * 0.6) * 60.0
		view.draw_colored_polygon(PackedVector2Array([Vector2(W * 0.12, 0), Vector2(W * 0.18, 0), Vector2(W * 0.40 + sw, H), Vector2(W * 0.24 + sw, H)]), Color(1.0, 0.94, 0.72, 0.07))
		view.draw_colored_polygon(PackedVector2Array([Vector2(W * 0.82, 0), Vector2(W * 0.88, 0), Vector2(W * 0.76 - sw, H), Vector2(W * 0.60 - sw, H)]), Color(0.22, 0.91, 1.0, 0.07))
