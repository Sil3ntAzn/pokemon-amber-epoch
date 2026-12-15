class_name CharmArt
extends RefCounted
## Draws authentic Poke Balls (look data in capture.json charms.<id>.look).
## Used for throws, tethering shakes, send-ins, and bag/shop icons.


static func look(id: String) -> Dictionary:
	var raw: Dictionary = Rpg.CAP.get("charms", {}).get(id, {}).get("look", {
		"top": "#e03838", "bot": "#f4f6fa", "band": "#20242c",
		"accent": "#ffffff", "gem": "#ff6464", "style": "poke"
	})
	if not raw.has("shell") or not raw.has("ridge"):
		raw = raw.duplicate()
		if not raw.has("shell"):
			raw["shell"] = String(raw.get("top", "#e03838"))
		if not raw.has("ridge"):
			raw["ridge"] = String(raw.get("band", "#1f222a"))
	return raw


static func _semi_poly(r: float, start_a: float, end_a: float, steps := 24) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(steps + 1):
		var a := lerpf(start_a, end_a, float(i) / float(steps))
		pts.append(Vector2(cos(a), sin(a)) * r)
	return pts


static var _ball_cache := {}

static func _ball_tex(id: String) -> Texture2D:
	if _ball_cache.has(id):
		return _ball_cache[id]
	var p := "res://art/items/%s.png" % id
	var t: Texture2D = load(p) if ResourceLoader.exists(p) else null
	_ball_cache[id] = t
	return t


static func draw(ci: CanvasItem, id: String, pos: Vector2, r: float, rot := 0.0, t := 0.0) -> void:
	if ci.has_method("_xf"):   # battle arena: go through its camera
		ci._xf(pos, rot)
	else:
		ci.draw_set_transform(pos, rot, Vector2.ONE)

	var btex := _ball_tex(id)
	if btex != null:
		var sz := r * 2.85
		ci.draw_texture_rect(btex, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false)
		if ci.has_method("_xf"):
			ci._xf(Vector2.ZERO)
		else:
			ci.draw_set_transform(Vector2.ZERO)
		return

	var L := look(id)
	var top_col := Color(String(L.get("top", L.get("shell", "#e03838"))))
	var bot_col := Color(String(L.get("bot", "#f4f6fa")))
	var band_col := Color(String(L.get("band", "#1e222a")))
	var acc_col := Color(String(L.get("accent", "#ffffff")))
	var gem_raw := String(L.get("gem", "#ffffff"))
	var gem: Color = Color.from_hsv(fmod(t * 0.6, 1.0), 0.72, 1.0) if gem_raw == "rainbow" else Color(gem_raw)
	var style := String(L.get("style", "poke"))
	var outline := Color("#161820")

	# Outer outline circle
	var ol := maxf(1.4, r * 0.11)
	ci.draw_circle(Vector2.ZERO, r + ol, outline)

	# Bottom hemisphere (0..PI in Godot Y-down) + subtle bottom shadow
	var bot_pts := _semi_poly(r, 0.0, PI, 20)
	ci.draw_colored_polygon(bot_pts, bot_col)
	ci.draw_arc(Vector2.ZERO, r * 0.86, PI * 0.14, PI * 0.86, 14, bot_col.darkened(0.16), maxf(1.2, r * 0.14))

	# Top hemisphere (PI..TAU in Godot Y-down)
	var top_pts := _semi_poly(r, PI, TAU, 20)
	ci.draw_colored_polygon(top_pts, top_col)

	# Iconic ball-specific markings on top/bottom hemispheres
	match style:
		"great":
			# Twin raised red diagonal ridges on upper-left & upper-right
			for sx in [-1.0, 1.0]:
				var ridge := PackedVector2Array([
					Vector2(sx * r * 0.24, -r * 0.86),
					Vector2(sx * r * 0.56, -r * 0.72),
					Vector2(sx * r * 0.74, -r * 0.22),
					Vector2(sx * r * 0.44, -r * 0.28),
				])
				ci.draw_colored_polygon(ridge, acc_col)
		"ultra":
			# Bold gold 'U'/'H' twin vertical bars + top crossbar
			var bw := maxf(1.8, r * 0.20)
			ci.draw_line(Vector2(-r * 0.46, -r * 0.82), Vector2(-r * 0.46, -r * 0.14), acc_col, bw)
			ci.draw_line(Vector2(r * 0.46, -r * 0.82), Vector2(r * 0.46, -r * 0.14), acc_col, bw)
			ci.draw_line(Vector2(-r * 0.50, -r * 0.78), Vector2(r * 0.50, -r * 0.78), acc_col, bw * 0.85)
		"repeat":
			# Canonical Repeat Ball: concentric yellow & dark rings on red top shell
			ci.draw_arc(Vector2(0, -r * 0.48), r * 0.42, PI * 1.08, PI * 1.92, 16, band_col, maxf(1.6, r * 0.14))
			ci.draw_arc(Vector2(0, -r * 0.48), r * 0.26, PI * 1.05, PI * 1.95, 14, acc_col, maxf(1.4, r * 0.12))
		"master":
			# Two raised magenta side domes + crisp white 'M' emblem
			for sx in [-1.0, 1.0]:
				ci.draw_circle(Vector2(sx * r * 0.56, -r * 0.48), r * 0.27, acc_col)
				ci.draw_circle(Vector2(sx * r * 0.54, -r * 0.52), r * 0.10, acc_col.lightened(0.35))
			var mw := maxf(1.3, r * 0.12)
			var m_pts := PackedVector2Array([
				Vector2(-r * 0.26, -r * 0.28),
				Vector2(-r * 0.22, -r * 0.72),
				Vector2(0.0, -r * 0.44),
				Vector2(r * 0.22, -r * 0.72),
				Vector2(r * 0.26, -r * 0.28),
			])
			ci.draw_polyline(m_pts, Color.WHITE, mw)
		"nest":
			# Twin golden chevron stripes across top shell
			var sw := maxf(1.4, r * 0.14)
			ci.draw_arc(Vector2(0, -r * 0.05), r * 0.72, PI * 1.12, PI * 1.88, 16, acc_col, sw)
			ci.draw_arc(Vector2(0, -r * 0.05), r * 0.46, PI * 1.15, PI * 1.85, 12, acc_col.darkened(0.15), sw * 0.8)
		"dream":
			# Soft lavender-violet crescent spots + rosy aura
			ci.draw_circle(Vector2(-r * 0.42, -r * 0.48), r * 0.24, acc_col)
			ci.draw_circle(Vector2(r * 0.42, -r * 0.48), r * 0.24, acc_col)
			ci.draw_circle(Vector2(0.0, -r * 0.68), r * 0.20, Color("#ff9ae0"))
		"quick":
			# Bold yellow X cross-bands across sky-blue shell
			var xw := maxf(1.8, r * 0.22)
			ci.draw_line(Vector2(-r * 0.68, -r * 0.68), Vector2(r * 0.68, r * 0.68), acc_col, xw)
			ci.draw_line(Vector2(r * 0.68, -r * 0.68), Vector2(-r * 0.68, r * 0.68), acc_col, xw)
		"dusk":
			# Dark concentric rings on forest green top
			ci.draw_circle(Vector2(-r * 0.44, -r * 0.46), r * 0.26, Color("#171c1e"))
			ci.draw_circle(Vector2(r * 0.44, -r * 0.46), r * 0.26, Color("#171c1e"))
			ci.draw_circle(Vector2(0.0, -r * 0.64), r * 0.16, acc_col)
		"net":
			# Black crisscross net mesh over teal top
			var nw := maxf(1.2, r * 0.11)
			ci.draw_line(Vector2(-r * 0.52, -r * 0.80), Vector2(r * 0.18, -r * 0.10), acc_col, nw)
			ci.draw_line(Vector2(-r * 0.14, -r * 0.92), Vector2(r * 0.58, -r * 0.18), acc_col, nw)
			ci.draw_line(Vector2(r * 0.52, -r * 0.80), Vector2(-r * 0.18, -r * 0.10), acc_col, nw)
			ci.draw_line(Vector2(r * 0.14, -r * 0.92), Vector2(-r * 0.58, -r * 0.18), acc_col, nw)
		"dive":
			# White wave crest along top-bottom transition
			var wpts := PackedVector2Array([
				Vector2(-r * 0.88, -r * 0.18),
				Vector2(-r * 0.42, -r * 0.42),
				Vector2(0.0, -r * 0.18),
				Vector2(r * 0.42, -r * 0.42),
				Vector2(r * 0.88, -r * 0.18),
			])
			ci.draw_polyline(wpts, acc_col, maxf(1.6, r * 0.16))
		"heavy":
			# 3 cobalt-blue metallic rivets on steel-gray top
			ci.draw_circle(Vector2(0.0, -r * 0.62), r * 0.20, acc_col)
			ci.draw_circle(Vector2(-r * 0.52, -r * 0.34), r * 0.16, acc_col)
			ci.draw_circle(Vector2(r * 0.52, -r * 0.34), r * 0.16, acc_col)
		"timer":
			# Red top fin crest + twin black clock wedges
			var fin := PackedVector2Array([
				Vector2(-r * 0.22, -r * 0.92),
				Vector2(0.0, -r * 1.24),
				Vector2(r * 0.22, -r * 0.92),
			])
			ci.draw_colored_polygon(fin, acc_col)
			ci.draw_line(Vector2(-r * 0.58, -r * 0.52), Vector2(-r * 0.28, -r * 0.24), Color("#1e222a"), maxf(1.6, r * 0.16))
			ci.draw_line(Vector2(r * 0.58, -r * 0.52), Vector2(r * 0.28, -r * 0.24), Color("#1e222a"), maxf(1.6, r * 0.16))
		"luxury":
			# Gold + crimson luxury trim ring around top & bottom
			ci.draw_arc(Vector2.ZERO, r * 0.84, PI * 1.08, PI * 1.92, 16, acc_col, maxf(1.4, r * 0.13))
			ci.draw_arc(Vector2.ZERO, r * 0.68, PI * 1.15, PI * 1.85, 14, Color("#d4363e"), maxf(1.1, r * 0.10))
		"amber":
			# Fossil/Amber Ball: subtle spiral fossil etching inside golden-amber dome
			var sp := PackedVector2Array()
			for i in range(18):
				var a := i * 0.36
				var rr := r * 0.34 * exp(-0.08 * a)
				sp.append(Vector2(0.0, -r * 0.52) + Vector2.from_angle(a) * rr)
			ci.draw_polyline(sp, acc_col, maxf(1.1, r * 0.09))

	# Glossy top-left specular highlight
	ci.draw_arc(Vector2.ZERO, r * 0.72, PI * 1.12, PI * 1.44, 10, Color(1, 1, 1, 0.48), maxf(1.1, r * 0.12))
	ci.draw_circle(Vector2(-r * 0.38, -r * 0.46), r * 0.10, Color(1, 1, 1, 0.55))

	# Equatorial center band
	var band_h := maxf(2.0, r * 0.22)
	ci.draw_line(Vector2(-r, 0.0), Vector2(r, 0.0), band_col, band_h)
	if style == "luxury":
		ci.draw_line(Vector2(-r, 0.0), Vector2(r, 0.0), Color("#d4363e"), maxf(1.0, band_h * 0.42))

	# Center release button (outer dark ring -> white button -> inner ring / glow)
	ci.draw_circle(Vector2.ZERO, r * 0.34, band_col)
	var btn_fill := Color("#ffd85c") if style == "luxury" else Color("#f8faff")
	ci.draw_circle(Vector2.ZERO, r * 0.23, btn_fill)
	ci.draw_arc(Vector2.ZERO, r * 0.15, 0.0, TAU, 14, band_col.lightened(0.25), maxf(0.9, r * 0.06))
	if style in ["master", "dusk", "amber"]:
		var pulse := 0.55 + 0.35 * sin(t * 5.0)
		ci.draw_circle(Vector2.ZERO, r * 0.13, Color(gem.r, gem.g, gem.b, pulse))

	# Crisp outer rim to tidy any pattern overhang
	ci.draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, outline, maxf(1.2, r * 0.09))

	if ci.has_method("_xf"):
		ci._xf(Vector2.ZERO)
	else:
		ci.draw_set_transform(Vector2.ZERO)
