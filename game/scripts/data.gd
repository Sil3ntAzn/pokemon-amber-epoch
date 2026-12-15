extends Node
## Autoload "Data": presentation-side lookups (art, fonts, effects.json). Game rules live in core/db.gd.

signal toast(msg: String)

var FX: Dictionary = {}
var MANIFEST: Dictionary = {}
var font_display: Font
var font_body: Font
var _tex := {}
var OUTFITS: Dictionary = {}
var outfit_look := ""        # the player's look key ("player_a"); its textures get the dye
var outfit := {}             # current outfit def ({} = classic)
var outfit_id := "classic"
var _dyed := {}


func _ready() -> void:
	DB.ensure()
	FX = DB._read("res://data/effects.json")
	if FileAccess.file_exists("res://art/critters/manifest.json"):
		MANIFEST = DB._read("res://art/critters/manifest.json").get("critters", {})
	Shop.on_message = func(m): toast.emit(m)
	var fd := SystemFont.new()
	fd.font_names = PackedStringArray(["Lilita One", "Segoe UI Black", "Arial Black", "Impact"])
	fd.font_weight = 900
	font_display = fd
	var fb := SystemFont.new()
	fb.font_names = PackedStringArray(["Nunito", "Segoe UI", "Arial"])
	fb.font_weight = 700
	font_body = fb


func type_color(t: String) -> Color:
	return Color(DB.TYPES[t].color)


func fx_color(key: String) -> Color:
	return Color(FX.projectiles.get(key, {}).get("color", "#ffffff"))


func _load_png(path: String) -> Texture2D:
	if _tex.has(path):
		return _tex[path]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path)
	_tex[path] = t
	return t


## Sprite lookup key for any Critter, BattleUnit, or id String ("head.body" when fused).
func sprite_key(c) -> String:
	if c == null:
		return ""
	if c is String:
		return c
	if c is Critter:
		return c.fusion_key()
	if c is BattleUnit:
		if c.fusion_head != "" and c.fusion_body != "":
			var alt: int = c.src.sprite_alt if c.src else 0
			return "%s.%s#%d" % [c.fusion_head, c.fusion_body, alt] if alt > 0 else "%s.%s" % [c.fusion_head, c.fusion_body]
		return c.id
	return String(c.get("id")) if c is Dictionary else ""


func _load_user_png(path: String) -> Texture2D:
	if _tex.has(path):
		return _tex[path]
	var t: Texture2D = null
	if FileAccess.file_exists(path):
		var im := Image.new()
		if im.load(path) == OK:
			t = ImageTexture.create_from_image(im)
	_tex[path] = t
	return t


func _dominant_hue(im: Image) -> Dictionary:
	var bins := PackedFloat32Array()
	bins.resize(24)
	var sat_sum := 0.0
	var n_col := 0
	for y in range(0, im.get_height(), 2):
		for x in range(0, im.get_width(), 2):
			var c := im.get_pixel(x, y)
			if c.a > 0.5 and c.s > 0.22 and c.v > 0.16:
				bins[int(c.h * 24.0) % 24] += c.s
				sat_sum += c.s
				n_col += 1
	var best := 0
	for i in 24:
		if bins[i] > bins[best]:
			best = i
	return {"hue": (best + 0.5) / 24.0, "sat": sat_sum / maxf(1.0, float(n_col)), "has": n_col > 8}


func _opaque_bbox(im: Image, x0: int, cell: int) -> Rect2i:
	var minx := cell
	var miny := cell
	var maxx := -1
	var maxy := -1
	for y in cell:
		for x in cell:
			if im.get_pixel(x0 + x, y).a > 0.2:
				if x < minx: minx = x
				if x > maxx: maxx = x
				if y < miny: miny = y
				if y > maxy: maxy = y
	if maxx < minx:
		return Rect2i(0, 0, cell, cell)
	return Rect2i(minx, miny, maxx - minx + 1, maxy - miny + 1)


## Counts available custom sprite variants for a fusion pair (0 = base/custom, 1..N = reference alts + auto-splice).
func fusion_alt_count(head_id: String, body_id: String) -> int:
	var n := 1
	for i in range(1, 5):
		if ResourceLoader.exists("res://art/fusions/%s.%s_alt%d.png" % [head_id, body_id, i]) \
		or ResourceLoader.exists("res://art/fusions/%s.%s_alt%d_idle.png" % [head_id, body_id, i]) \
		or FileAccess.file_exists("user://custom_sprites/%s.%s_alt%d.png" % [head_id, body_id, i]):
			n = i + 1
	# Always include one extra Auto-Splice variant slot at the end so players can pick between Custom, Alts, and Auto-Splice!
	return n + 1


## Synthesizes crisp, foot-anchored multi-frame PB Ranked animation strips from a single-frame
## custom fusion sprite (matching tools/fix_sprites_and_animations.py for all 7 battle states).
func _animate_fusion_strip(tex: Texture2D, state: String, gait := "walk") -> Texture2D:
	if tex == null or frames(tex) > 1:
		return tex
	var im: Image = tex.get_image().duplicate()
	if im.is_compressed():
		im.decompress()
	im.convert(Image.FORMAT_RGBA8)
	var cell := im.get_height()
	if cell <= 0 or im.get_width() <= 0:
		return tex
	var specs: Array
	match state:
		"walk":
			specs = [
				[1.00, 1.00,  0,  0,  0.0],
				[0.93, 1.08,  3, -5, -6.0],
				[0.96, 1.04,  4, -3, -4.0],
				[1.08, 0.91,  1,  1,  0.0],
				[0.93, 1.08, -2, -5,  6.0],
				[1.06, 0.93,  0,  1,  2.0],
			]
		"attack":
			specs = [
				[0.90, 1.10, -6,  0,  10.0],
				[0.86, 1.14, -8,  1,  14.0],
				[1.22, 0.85,  9, -3, -12.0],
				[1.16, 0.90, 11, -2,  -8.0],
				[1.08, 0.95,  6,  0,  -4.0],
				[1.02, 0.99,  2,  0,  -1.0],
			]
		"hit":
			specs = [
				[1.14, 0.84, -7,  0, 16.0],
				[1.08, 0.90, -9,  1, 20.0],
				[0.98, 1.02, -4,  0,  8.0],
			]
		"dodge":
			specs = [
				[1.12, 0.82, -4,  3,  8.0],
				[0.88, 0.86, -9,  2, 16.0],
				[0.96, 1.04, -3, -2,  4.0],
			]
		"guard":
			specs = [
				[1.10, 0.88, -2, 2, 2.0],
				[1.14, 0.85, -3, 2, 4.0],
			]
		"faint":
			specs = [
				[1.05, 0.94, -3, 1, 14.0],
				[1.10, 0.85, -5, 3, 30.0],
				[1.14, 0.76, -4, 5, 55.0],
				[1.16, 0.68, -2, 7, 78.0],
			]
		_:
			if gait in ["fly", "float"]:
				specs = [
					[1.00, 1.00,  0, -2,  0.0],
					[1.04, 0.95,  1, -5, -3.0],
					[1.02, 0.98,  2, -7, -4.0],
					[0.98, 1.03,  1, -5, -1.0],
					[0.96, 1.05,  0, -2,  2.0],
					[0.99, 1.02, -1, -1,  1.0],
				]
			else:
				specs = [
					[1.00, 1.00,  0,  0,  0.0],
					[1.06, 0.93,  1,  1, -3.0],
					[1.09, 0.90,  2,  1, -4.0],
					[1.03, 0.97,  1,  0, -1.0],
					[0.96, 1.05, -1, -2,  3.0],
					[0.98, 1.02,  0, -1,  1.5],
				]
	var bbox := _opaque_bbox(im, 0, cell)
	var bx := float(bbox.position.x)
	var by := float(bbox.position.y)
	var bw := float(bbox.size.x)
	var bh := float(bbox.size.y)
	var src_cx := bx + bw * 0.5
	var src_foot_y := by + bh
	var n := specs.size()
	var out := Image.create(n * cell, cell, false, Image.FORMAT_RGBA8)
	for fi in n:
		var sp: Array = specs[fi]
		var sx := float(sp[0])
		var sy := float(sp[1])
		var dx := float(sp[2])
		var dy := float(sp[3])
		var rot_deg := float(sp[4])
		var nw := maxf(4.0, bw * sx)
		var nh := maxf(4.0, bh * sy)
		var rad := deg_to_rad(-rot_deg)
		var ca := cos(rad)
		var sa := sin(rad)
		var rw := absf(nw * ca) + absf(nh * sa)
		var rh := absf(nw * sa) + absf(nh * ca)
		var dst_cx := src_cx + dx
		var dst_cy := src_foot_y + dy - rh * 0.5
		var x0 := clampi(int(floor(dst_cx - rw * 0.5)) - 1, 0, cell - 1)
		var x1 := clampi(int(ceil(dst_cx + rw * 0.5)) + 1, 0, cell - 1)
		var y0 := clampi(int(floor(dst_cy - rh * 0.5)) - 1, 0, cell - 1)
		var y1 := clampi(int(ceil(dst_cy + rh * 0.5)) + 1, 0, cell - 1)
		var dst_off := fi * cell
		for py in range(y0, y1 + 1):
			var ry := float(py) + 0.5 - dst_cy
			for px in range(x0, x1 + 1):
				var rx := float(px) + 0.5 - dst_cx
				var ux := rx * ca + ry * sa
				var uy := -rx * sa + ry * ca
				var sx_p := ux / sx + bw * 0.5
				var sy_p := uy / sy + bh * 0.5
				if sx_p >= 0.0 and sx_p < bw and sy_p >= 0.0 and sy_p < bh:
					var c := im.get_pixel(int(bx) + int(sx_p), int(by) + int(sy_p))
					if c.a >= 0.05:
						out.set_pixel(dst_off + px, py, c)
	return ImageTexture.create_from_image(out)


## Live Infinite Fusion sprite splicer: checks custom overrides first (user://custom_sprites/ or res://art/fusions/),
## supports alt sprite indices ("head.body#1"), otherwise splices Head onto Body with palette harmonization.
func _fusion_base(head_id: String, body_id: String, state: String, alt := 0) -> Texture2D:
	var pair := "%s.%s" % [head_id, body_id]
	var suf := "_alt%d" % alt if alt > 0 else ""
	var gait := String(DB.DEFS.get(body_id, {}).get("gait", DB.DEFS.get(head_id, {}).get("gait", "walk")))
	for p in [
		"user://custom_sprites/%s%s_%s.png" % [pair, suf, state],
		"user://custom_sprites/%s%s.png" % [pair, suf],
	]:
		var ut := _load_user_png(p)
		if ut != null:
			return _animate_fusion_strip(ut, state, gait)
	for p in [
		"res://art/fusions/%s%s_%s.png" % [pair, suf, state],
		"res://art/fusions/%s%s.png" % [pair, suf],
	]:
		var rt := _load_png(p)
		if rt != null:
			return _animate_fusion_strip(rt, state, gait)
	if alt > 0:
		# Fallback to auto-spliced sprite when alt == 1 and custom base exists, giving a distinct second look!
		pass
	else:
		for p in [
			"res://art/fusions/%s_%s.png" % [pair, state],
			"res://art/fusions/%s.png" % pair,
		]:
			var rt2 := _load_png(p)
			if rt2 != null:
				return _animate_fusion_strip(rt2, state, gait)
	var htex := _load_png("res://art/critters/%s_%s.png" % [head_id, state])
	if htex == null:
		htex = _load_png("res://art/critters/%s_idle.png" % head_id)
	if htex == null:
		htex = _placeholder(head_id)
	var btex := _load_png("res://art/critters/%s_%s.png" % [body_id, state])
	if btex == null:
		btex = _load_png("res://art/critters/%s_idle.png" % body_id)
	if btex == null:
		btex = _placeholder(body_id)
	var him: Image = htex.get_image().duplicate()
	var bim: Image = btex.get_image().duplicate()
	if him.is_compressed(): him.decompress()
	if bim.is_compressed(): bim.decompress()
	him.convert(Image.FORMAT_RGBA8)
	bim.convert(Image.FORMAT_RGBA8)
	var cell := bim.get_height()
	var b_frames := maxi(1, bim.get_width() / maxi(1, cell))
	var h_cell := him.get_height()
	var h_frames := maxi(1, him.get_width() / maxi(1, h_cell))
	var out := Image.create(b_frames * cell, cell, false, Image.FORMAT_RGBA8)
	var h_dom := _dominant_hue(him)
	var b_dom := _dominant_hue(bim)
	var blend: float = float(Fusion.CFG.get("palette_blend", 0.42)) if not Fusion.CFG.is_empty() else 0.42
	var head_ratio: float = float(Fusion.CFG.get("sprite_head_ratio", 0.48)) if not Fusion.CFG.is_empty() else 0.48
	var dh := 0.0
	if h_dom.has and b_dom.has:
		dh = float(h_dom.hue) - float(b_dom.hue)
		if dh > 0.5: dh -= 1.0
		if dh < -0.5: dh += 1.0
	for fi in b_frames:
		var bx0 := fi * cell
		var hx0 := (fi % h_frames) * h_cell
		var bbox := _opaque_bbox(bim, bx0, cell)
		var hbox := _opaque_bbox(him, hx0, h_cell)
		var neck_y := bbox.position.y + int(round(bbox.size.y * 0.42))
		# 1. Draw lower/full body silhouette with palette harmonized toward Head's hue
		for y in cell:
			for x in cell:
				var c := bim.get_pixel(bx0 + x, y)
				if c.a < 0.05:
					continue
				if y < neck_y - 2:
					continue   # leave clean room for the spliced Head
				var o := c
				if h_dom.has and c.s > 0.16 and c.v > 0.16:
					var nh := fposmod(c.h + dh * blend, 1.0)
					var ns := clampf(lerpf(c.s, float(h_dom.sat), blend * 0.4), 0.0, 1.0)
					o = Color.from_hsv(nh, ns, c.v, c.a)
				out.set_pixel(bx0 + x, y, o)
		# 2. Extract upper Head region and scale onto the Body's shoulder/neck anchor
		var h_crop_h := maxi(4, int(round(hbox.size.y * head_ratio)))
		var h_crop := Image.create(hbox.size.x, h_crop_h, false, Image.FORMAT_RGBA8)
		h_crop.blit_rect(him, Rect2i(hx0 + hbox.position.x, hbox.position.y, hbox.size.x, h_crop_h), Vector2i.ZERO)
		var target_h := maxi(6, int(round(bbox.size.y * 0.50)))
		var target_w := maxi(6, int(round(float(hbox.size.x) * float(target_h) / maxf(1.0, float(h_crop_h)))))
		target_w = mini(cell - 2, target_w)
		h_crop.resize(target_w, target_h, Image.INTERPOLATE_NEAREST)
		var cx := bbox.position.x + bbox.size.x / 2
		var dest_x := clampi(cx - target_w / 2, 0, cell - target_w)
		var dest_y := clampi(neck_y - target_h + 4, 0, cell - target_h)
		for hy in target_h:
			for hx in target_w:
				var hc := h_crop.get_pixel(hx, hy)
				if hc.a < 0.08:
					continue
				out.set_pixel(bx0 + dest_x + hx, dest_y + hy, hc)
	return _animate_fusion_strip(ImageTexture.create_from_image(out), state, gait)


## A critter's animation strip. state: idle / attack / hit / dodge / guard / faint.
## id may be a fused pair "head.body". variant: "" normal, "gold" (golden palette), "white" (hit flash silhouette).
func sheet(id: String, state: String, variant := "") -> Texture2D:
	var key := "%s|%s|%s" % [id, state, variant]
	if _tex.has(key):
		return _tex[key]
	var base: Texture2D = null
	if "." in id:
		var alt := 0
		var clean := id
		if "#" in id:
			alt = int(id.get_slice("#", 1))
			clean = id.get_slice("#", 0)
		var parts := clean.split(".")
		base = _fusion_base(parts[0], parts[1], state, alt)
	else:
		base = _load_png("res://art/critters/%s_%s.png" % [id, state])
		if base == null and state != "idle":
			base = _load_png("res://art/critters/%s_idle.png" % id)
		if base == null:
			base = _placeholder(id)
	var out := base
	if variant != "":
		var base_id := id.get_slice(".", 0) if "." in id else id
		var sh := _shiny_setup(base_id) if variant == "shiny" else {}
		var img: Image = base.get_image().duplicate()
		img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a < 0.05:
					continue
				if variant == "white":
					img.set_pixel(x, y, Color(1, 1, 1, c.a))
				elif variant == "shiny":
					img.set_pixel(x, y, _shiny_px(c, sh))
				else:
					var l := c.r * 0.3 + c.g * 0.55 + c.b * 0.15
					var g: Color
					if l < 0.5:
						g = Color("#5a3206").lerp(Color("#f3c234"), l * 2.0)
					else:
						g = Color("#f3c234").lerp(Color("#fff8d6"), (l - 0.5) * 2.0)
					var o := g.lerp(c, 0.22)
					o.a = c.a
					img.set_pixel(x, y, o)
		out = ImageTexture.create_from_image(img)
	_tex[key] = out
	return out


# ---------------------------------------------------------------- shiny schemes (data/shiny.json)
var SHINY: Dictionary = {}
var _shiny_cache := {}


## The scheme a critter's shiny uses: shiny_palette.scheme, else one of its type's by id.
func shiny_scheme(id: String) -> String:
	if SHINY.is_empty():
		SHINY = DB._read("res://data/shiny.json")
	var d: Dictionary = DB.DEFS.get(id, {})
	var sc := String(d.get("shiny_palette", {}).get("scheme", ""))
	if SHINY.schemes.has(sc):
		return sc
	var opts: Array = SHINY.by_type.get(String(d.get("type", "Normal")), ["moonlit"])
	return String(opts[hash(id) % opts.size()])


func _shiny_setup(id: String) -> Dictionary:
	if _shiny_cache.has(id):
		return _shiny_cache[id]
	var sc_id := shiny_scheme(id)
	var sc: Dictionary = SHINY.schemes[sc_id]
	# the critter's main hue: a saturation-weighted hue histogram of its idle strip
	var bins := PackedFloat32Array()
	bins.resize(24)
	var n_all := 0
	var n_col := 0
	var base := _load_png("res://art/critters/%s_idle.png" % id)
	if base:
		var im: Image = base.get_image().duplicate()
		im.decompress()
		im.convert(Image.FORMAT_RGBA8)
		for y in range(0, im.get_height(), 2):
			for x in range(0, im.get_width(), 2):
				var c := im.get_pixel(x, y)
				if c.a > 0.5:
					n_all += 1
				if c.a > 0.5 and c.s > 0.2 and c.v > 0.15:
					n_col += 1
					bins[int(c.h * 24.0) % 24] += c.s
	var best := 0
	for i in 24:
		if bins[i] > bins[best]:
			best = i
	var legend := String(DB.DEFS.get(id, {}).get("rarity", "")) in ["legendary", "mythical"] or int(DB.DEFS.get(id, {}).get("tier", 1)) >= 7
	var out := {"hue": (best + 0.5) / 24.0, "dark": Color(sc.dark), "mid": Color(sc.mid), "light": Color(sc.light).lightened(0.15 if legend else 0.0),
		"accent": Color(sc.accent), "win": float(SHINY.main_hue_window), "grey_sat": float(SHINY.grey_sat), "grey_tint": float(SHINY.grey_tint)}
	# mostly grey/black/white critters: tint their greys much harder, or the shiny would barely show
	var col_frac := float(n_col) / maxf(1.0, float(n_all))
	if col_frac < 0.45 and sc_id in ["obsidian", "ash"] and not DB.DEFS.get(id, {}).get("shiny_palette", {}).has("scheme"):
		var alt: Dictionary = SHINY.schemes["royal" if sc_id == "obsidian" else "candy"]   # a grey critter needs colour, not more grey
		out.dark = Color(alt.dark)
		out.mid = Color(alt.mid)
		out.light = Color(alt.light)
		out.accent = Color(alt.accent)
	if col_frac < 0.45:
		out.grey_tint = lerpf(0.75, float(SHINY.grey_tint), col_frac / 0.45)
	_shiny_cache[id] = out
	return out


func _ramp(v: float, dark: Color, mid: Color, light: Color) -> Color:
	return dark.lerp(mid, v / 0.55) if v < 0.55 else mid.lerp(light, (v - 0.55) / 0.45)


func _shiny_px(c: Color, sh: Dictionary) -> Color:
	var o: Color
	var v := c.v
	if c.s < float(sh.grey_sat) or v < 0.12:
		var g := Color(v, v, v)        # eyes, outlines, white fluff: keep their brightness, lightly tinted
		o = g.lerp(_ramp(v, sh.dark, sh.mid, sh.light), float(sh.grey_tint))
	else:
		var dh := absf(c.h - float(sh.hue))
		dh = minf(dh, 1.0 - dh)
		if dh <= float(sh.win):
			o = _ramp(v, sh.dark, sh.mid, sh.light)
		else:
			var a: Color = sh.accent
			o = _ramp(v, a.darkened(0.65), a, a.lightened(0.6))
	o.a = c.a
	return o


func frames(tex: Texture2D) -> int:
	return maxi(1, tex.get_width() / maxi(1, tex.get_height()))


func anim_fps(id: String, state: String) -> float:
	return float(MANIFEST.get(id, {}).get("anims", {}).get(state, {}).get("fps", 8))


func _placeholder(id: String) -> Texture2D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var col := type_color(DB.DEFS[id].type)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 18).length()
			if d < 12:
				img.set_pixel(x, y, col.darkened(0.4) if d > 10.5 else col)
	return ImageTexture.create_from_image(img)


func world_tex(name: String) -> Texture2D:
	return _dye(name, _load_png("res://art/world/%s.png" % name))


## Wear an outfit (data/outfits.json). look = the player's sprite key.
func set_outfit(look: String, id: String) -> void:
	if OUTFITS.is_empty():
		var f := FileAccess.open("res://data/outfits.json", FileAccess.READ)
		OUTFITS = JSON.parse_string(f.get_as_text()) if f else {"outfits": {}}
	outfit_look = look
	outfit_id = id
	outfit = OUTFITS.outfits.get(id, {})
	if not outfit.has("hue"):
		outfit = {}


func _dye(name: String, t: Texture2D) -> Texture2D:
	if t == null or outfit.is_empty() or outfit_look == "" or not name.begins_with(outfit_look):
		return t
	var key := "%s|%s" % [name, outfit_id]
	if _dyed.has(key):
		return _dyed[key]
	var img: Image = t.get_image().duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var sk: Dictionary = OUTFITS.skin
	var smin := float(OUTFITS.cloth_sat_min)
	var hue := float(outfit.hue)
	var sat := float(outfit.sat)
	var val := float(outfit.val)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a < 0.05 or c.s < smin or c.v < float(OUTFITS.get("dark_val_max", 0.0)):
				continue
			if c.h >= float(sk.hue_min) and c.h < float(sk.hue_max) and c.s < float(sk.sat_max):
				continue   # skin and brown hair stay
			var n := Color.from_hsv(hue, clampf(lerpf(c.s, sat, 0.75), 0.0, 1.0), clampf(c.v * val, 0.0, 1.0), c.a)
			img.set_pixel(x, y, n)
	var out := ImageTexture.create_from_image(img)
	_dyed[key] = out
	return out


func portrait_tex(name: String) -> Texture2D:
	return _load_png("res://art/portraits/%s.png" % name) if name != "" else null


## Variant for a battle/card critter: shiny palette wins over gold (a golden made from a shiny keeps the shiny palette).
func variant_of(c) -> String:
	var sh := false
	if c is BattleUnit:
		sh = c.src != null and c.src.shiny
	elif c is Critter:
		sh = c.shiny
	if sh:
		return "shiny"
	return "gold" if c.gold else ""


## Big full-body art for the pre-battle showdown intro: art/showdown/<key>.png, else the battle sprite, else the overworld side view.
func showdown_tex(key: String, pname := "") -> Texture2D:
	var t: Texture2D = _dye(key, _load_png("res://art/showdown/%s.png" % key)) if key != "" else null
	if t == null and pname != "":
		t = trainer_tex(pname)
	if t == null and key != "":
		t = world_tex(key + "_side")
	return t


func trainer_tex(pname: String) -> Texture2D:
	var t := _load_png("res://art/trainers/%s.png" % pname.to_lower().replace(" ", "_"))
	if t == null and " " in pname:   # "Warden Ezra" -> trainers/ezra.png (made by tools/make-cast.py)
		t = _load_png("res://art/trainers/%s.png" % pname.get_slice(" ", pname.get_slice_count(" ") - 1).to_lower())
	return t


func arena_tex(key: String) -> Texture2D:
	return _load_png("res://art/arenas/%s.png" % key)


## Animated multi-frame move VFX strip (64x64 cells, game/art/vfx/<key>.png).
func vfx_tex(key: String) -> Texture2D:
	return _load_png("res://art/vfx/%s.png" % key) if key != "" else null


## Authentic B2W2 32x32 item icon (game/art/items/<id>.png).
func item_tex(id: String) -> Texture2D:
	return _load_png("res://art/items/%s.png" % id) if id != "" else null
