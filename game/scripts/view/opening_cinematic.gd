extends Control
## B2W2-style Opening Attract Cinematic for Pokémon: Amber Epoch (~13.8s, skippable anytime).
## Synchronized with music_title.ogg and seamlessly hands off into the overhauled Title Screen.

signal done

const W := 1280.0
const H := 720.0
const DUR := 13.8

var t := 0.0
var shake := 0.0
var _cue_talon := false
var _cue_guardians := false
var _cue_reveal := false
var _finishing := false

var _tex_monolith: Texture2D
var _tex_backdrop: Texture2D
var _tex_crest: Texture2D
var _tex_talon: Texture2D
var _tex_hale: Texture2D
var _tex_vesper: Texture2D
var _tex_solaryx: Texture2D
var _tex_sylveris: Texture2D
var _tex_starters: Array[Texture2D] = []
var _spores: Array[Dictionary] = []


static func play_in(parent: Node) -> Signal:
	var c = load("res://scripts/view/opening_cinematic.gd").new()
	parent.add_child(c)
	return c.done


func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_tex_monolith = _load_tex("res://art/ui/opening_monolith.png")
	_tex_backdrop = _load_tex("res://art/ui/title_backdrop.png")
	_tex_crest = _load_tex("res://art/ui/title_crest.png")
	_tex_talon = Data.world_tex("talon_emblem")
	_tex_hale = Data.showdown_tex("hale")
	_tex_vesper = Data.showdown_tex("marla")
	_tex_solaryx = Data.sheet("amberquaza", "idle")
	_tex_sylveris = Data.sheet("ambervoir", "idle")
	for sid in ["rexlet", "finnip", "trikelet"]:
		_tex_starters.append(Data.sheet(sid, "idle"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 202604
	for i in 44:
		_spores.append({
			"x": rng.randf_range(0.0, W),
			"y": rng.randf_range(0.0, H),
			"vy": rng.randf_range(22.0, 68.0),
			"r": rng.randf_range(1.6, 4.2),
			"ph": rng.randf_range(0.0, TAU),
			"em": i % 3 == 0,
		})
	Sfx.music("music_title")


func _input(e: InputEvent) -> void:
	if _finishing or t < 0.35:
		return
	var skip := false
	if e is InputEventKey and e.pressed and not e.echo:
		var kc: int = e.keycode
		if kc in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE, KEY_Z, KEY_X]:
			skip = true
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		skip = true
	elif e is InputEventJoypadButton and e.pressed:
		skip = true
	if skip:
		get_viewport().set_input_as_handled()
		_finish(true)


func _finish(skipped: bool) -> void:
	if _finishing:
		return
	_finishing = true
	set_process(false)
	if skipped:
		Sfx.play("click", -4.0)
	# Brief crisp flash handoff into the live Title Screen (music_title keeps playing seamlessly!)
	var fl := ColorRect.new()
	fl.color = Color(1.0, 0.96, 0.84, 0.92 if not skipped else 0.65)
	fl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fl.z_index = 60
	if get_parent():
		get_parent().add_child(fl)
		fl.create_tween().tween_property(fl, "modulate:a", 0.0, 0.42).finished.connect(fl.queue_free)
	done.emit()
	queue_free()


func _process(delta: float) -> void:
	t += delta
	shake = maxf(0.0, shake - delta * 26.0)
	if not _cue_talon and t >= 4.2:
		_cue_talon = true
		shake = 10.0
		Sfx.play("charge", -6.0)
	if not _cue_guardians and t >= 7.8:
		_cue_guardians = true
		shake = 11.0
		Sfx.play("slam", -6.0)
		Sfx.play("shiny_sparkle", -4.0)
	if not _cue_reveal and t >= 11.4:
		_cue_reveal = true
		shake = 8.0
		Sfx.play("evolve", -5.0)
	if t >= DUR:
		_finish(false)
		return
	queue_redraw()


func _ease_out_cubic(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - c, 3.0)


func _ease_out_back(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	var c1 := 1.70158
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(c - 1.0, 3.0) + c1 * pow(c - 1.0, 2.0)


func _draw_sheet(tex: Texture2D, dst: Rect2, fps: float, mod: Color = Color.WHITE, flip_h: bool = false) -> void:
	if tex == null:
		return
	var cell := float(tex.get_height())
	if cell <= 0.0:
		return
	var nf := maxi(1, int(tex.get_width() / int(cell)))
	var fr := int(t * fps) % nf
	var src := Rect2(float(fr) * cell, 0.0, cell, cell)
	if flip_h:
		draw_set_transform(Vector2(dst.position.x * 2.0 + dst.size.x, 0.0), 0.0, Vector2(-1.0, 1.0))
		draw_texture_rect_region(tex, dst, src, mod)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_texture_rect_region(tex, dst, src, mod)


func _draw_soft_glow(cen: Vector2, rad: float, col: Color) -> void:
	for gi in [1.0, 0.78, 0.56, 0.34]:
		draw_circle(cen, rad * float(gi), Color(col.r, col.g, col.b, col.a * 0.28))


func _draw_spores(alpha: float, crimson: bool = false) -> void:
	for sp in _spores:
		var y: float = fposmod(float(sp.y) - t * float(sp.vy), H + 40.0) - 20.0
		var x: float = float(sp.x) + sin(t * 1.4 + float(sp.ph)) * 18.0
		var r: float = float(sp.r)
		var pulse := 0.55 + 0.45 * sin(t * 3.8 + float(sp.ph))
		var col: Color
		if crimson:
			col = Color(1.0, 0.28, 0.34, alpha * pulse) if bool(sp.em) else Color(1.0, 0.72, 0.28, alpha * pulse)
		else:
			col = Color(0.42, 0.98, 0.74, alpha * pulse) if bool(sp.em) else Color(1.0, 0.84, 0.38, alpha * pulse)
		draw_circle(Vector2(x, y), r * 2.2, Color(col.r, col.g, col.b, col.a * 0.25))
		draw_circle(Vector2(x, y), r, col)


func _draw_caption(eyebrow: String, headline: String, alpha: float, accent: Color) -> void:
	if alpha <= 0.01:
		return
	var fd: Font = Data.font_display
	var fb: Font = Data.font_body
	var y_base := H - 108.0
	draw_rect(Rect2(0.0, y_base - 30.0, W, 68.0), Color(0.02, 0.025, 0.055, 0.68 * alpha))
	draw_line(Vector2(W * 0.5 - 240.0, y_base - 30.0), Vector2(W * 0.5 + 240.0, y_base - 30.0), Color(accent, 0.65 * alpha), 1.5)
	_center_text(fb, Vector2(W * 0.5, y_base - 8.0), eyebrow, 13, Color(accent, alpha))
	_center_text(fd, Vector2(W * 0.5, y_base + 24.0), headline, 25, Color(1.0, 0.98, 0.92, alpha))


func _center_text(f: Font, p: Vector2, s: String, sz: int, c: Color) -> void:
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	draw_string_outline(f, p - Vector2(w * 0.5, 0.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, maxi(3, sz / 6), Color(0.0, 0.0, 0.0, c.a * 0.9))
	draw_string(f, p - Vector2(w * 0.5, 0.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)


func _draw() -> void:
	var off := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake
	draw_set_transform(off)
	draw_rect(Rect2(-24, -24, W + 48, H + 48), Color("#05060e"))

	if t < 4.2:
		_draw_act1_monolith()
	elif t < 7.8:
		_draw_act2_talon()
	elif t < 11.4:
		_draw_act3_guardians()
	else:
		_draw_act4_title_reveal()

	# Letterbox cinema bars (retract smoothly during Act 4 reveal)
	var bar_h := 54.0
	if t >= 11.4:
		bar_h = lerpf(54.0, 0.0, _ease_out_cubic((t - 11.4) / 1.1))
	if bar_h > 0.5:
		draw_rect(Rect2(-24, -24, W + 48, bar_h + 24.0), Color(0.02, 0.02, 0.04, 0.98))
		draw_rect(Rect2(-24, H - bar_h, W + 48, bar_h + 24.0), Color(0.02, 0.02, 0.04, 0.98))
		var line_a := clampf(bar_h / 54.0, 0.0, 1.0) * 0.55
		draw_line(Vector2(0, bar_h), Vector2(W, bar_h), Color(1.0, 0.82, 0.36, line_a), 1.5)
		draw_line(Vector2(0, H - bar_h), Vector2(W, H - bar_h), Color(1.0, 0.82, 0.36, line_a), 1.5)

	# Subtle pulsing Skip Hint
	if t > 0.45 and t < DUR - 0.6:
		var sa := (0.48 + 0.32 * sin(t * 3.5)) * clampf((t - 0.45) / 0.4, 0.0, 1.0)
		var fb: Font = Data.font_body
		var hint := "SPACE / CLICK TO SKIP ▸"
		var hw := fb.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string(fb, Vector2(W - hw - 26.0, H - 18.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.92, 0.86, 0.70, sa))

	draw_set_transform(Vector2.ZERO)


func _draw_act1_monolith() -> void:
	var k := clampf(t / 4.2, 0.0, 1.0)
	var fade_in := clampf(t / 0.85, 0.0, 1.0)
	var zoom := lerpf(1.02, 1.16, k)
	var pan_y := lerpf(24.0, -28.0, k)
	if _tex_monolith:
		var sz := Vector2(W, H) * zoom
		var pos := (Vector2(W, H) - sz) * 0.5 + Vector2(0.0, pan_y)
		draw_texture_rect(_tex_monolith, Rect2(pos, sz), false, Color(1.0, 1.0, 1.0, fade_in))
	# Sweeping emerald-amber aurora light beams
	for i in 3:
		var bx := 300.0 + float(i) * 280.0 + sin(t * 0.9 + float(i)) * 45.0
		var col := Color(0.32, 0.96, 0.68, 0.08 * fade_in) if i == 1 else Color(1.0, 0.82, 0.36, 0.09 * fade_in)
		draw_colored_polygon(PackedVector2Array([Vector2(bx, 0), Vector2(bx + 110, 0), Vector2(bx + 260, H), Vector2(bx + 90, H)]), col)
	_draw_spores(0.85 * fade_in, false)
	var cap_a := clampf((t - 0.65) / 0.55, 0.0, 1.0) * clampf((4.05 - t) / 0.35, 0.0, 1.0)
	_draw_caption("✦  P R I M O V A   R E G I O N", "Beneath modern towers and ancient roots, the First Age awakens...", cap_a, Color("#ffd86b"))


func _draw_act2_talon() -> void:
	var lt := t - 4.2
	# Deep crimson-obsidian radial atmosphere + kinetic diagonal bands
	draw_rect(Rect2(-24, -24, W + 48, H + 48), Color("#13060a"))
	var c := Vector2(W * 0.5, H * 0.48)
	for i in 12:
		var a := lt * 0.45 + float(i) * TAU / 12.0
		var w := 0.10
		draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(a - w) * 980.0, c + Vector2.from_angle(a + w) * 980.0]), Color(0.82, 0.14, 0.22, 0.14))
	draw_circle(c, 220.0 + sin(lt * 8.0) * 12.0, Color(0.95, 0.22, 0.28, 0.18))
	draw_arc(c, 235.0, 0.0, TAU, 56, Color(1.0, 0.72, 0.24, 0.50), 3.0)

	# Remodeled Team Talon Crest rotating heroically at center
	if _tex_talon:
		var sc := _ease_out_back(lt / 0.55) * 1.15
		var spin_x := cos(lt * 1.8) * 0.22 + 0.78
		draw_set_transform(c, 0.0, Vector2(spin_x * sc, sc))
		draw_texture_rect(_tex_talon, Rect2(-128, -128, 256, 256), false)
		draw_set_transform(Vector2.ZERO)

	# Left & Right Dramatic Villain Showdown Panels (Director Hale & Commander Vesper)
	var ek := _ease_out_cubic((lt - 0.25) / 0.55)
	var slide := (1.0 - ek) * 460.0
	# Left crimson-gold slash backing + Director Hale (1:1 aspect ratio)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-40 - slide, 110), Vector2(430 - slide, 110), Vector2(360 - slide, 560), Vector2(-40 - slide, 560)
	]), Color(0.24, 0.05, 0.09, 0.86))
	draw_line(Vector2(430 - slide, 110), Vector2(360 - slide, 560), Color("#ffd86b"), 4.0)
	if _tex_hale:
		draw_texture_rect(_tex_hale, Rect2(26.0 - slide, 152.0, 370.0, 370.0), false)
	# Right crimson-gold slash backing + Admin Marla (1:1 aspect ratio, mirrored facing center)
	draw_colored_polygon(PackedVector2Array([
		Vector2(W - 360 + slide, 110), Vector2(W + 40 + slide, 110), Vector2(W + 40 + slide, 560), Vector2(W - 430 + slide, 560)
	]), Color(0.24, 0.05, 0.09, 0.86))
	draw_line(Vector2(W - 360 + slide, 110), Vector2(W - 430 + slide, 560), Color("#ff4c5e"), 4.0)
	if _tex_vesper:
		var vr := Rect2(W - 396.0 + slide, 152.0, 370.0, 370.0)
		draw_set_transform(Vector2(vr.position.x * 2.0 + vr.size.x, 0.0), 0.0, Vector2(-1.0, 1.0))
		draw_texture_rect(_tex_vesper, vr, false)
		draw_set_transform(Vector2.ZERO)

	_draw_spores(0.9, true)
	# Opening white-crimson flash snap
	if lt < 0.35:
		draw_rect(Rect2(-24, -24, W + 48, H + 48), Color(1.0, 0.35, 0.35, (1.0 - lt / 0.35) * 0.72))
	var cap_a := clampf((lt - 0.35) / 0.4, 0.0, 1.0) * clampf((3.4 - lt) / 0.3, 0.0, 1.0)
	_draw_caption("▲  T E A M   T A L O N", "An ambitious syndicate reaches for the Primal Amber...", cap_a, Color("#ff5b6c"))


func _draw_act3_guardians() -> void:
	var lt := t - 7.8
	# Primova sky & sanctuary vista with glowing DNA Helix & Twin Legendary Guardians!
	if _tex_backdrop:
		var z := lerpf(1.08, 1.0, clampf(lt / 3.6, 0.0, 1.0))
		var sz := Vector2(W, H) * z
		draw_texture_rect(_tex_backdrop, Rect2((Vector2(W, H) - sz) * 0.5, sz), false)
	draw_rect(Rect2(-24, -24, W + 48, H + 48), Color(0.03, 0.04, 0.09, 0.34))

	# Luminous DNA Fusion Double-Helix curving vertically across center
	var cx := W * 0.5
	for hi in 24:
		var fy := 88.0 + float(hi) * 23.0
		var ph := lt * 4.4 + float(hi) * 0.42
		var dx := sin(ph) * 58.0
		var a := 0.35 + 0.35 * absf(cos(ph))
		draw_line(Vector2(cx - dx, fy), Vector2(cx + dx, fy), Color(1.0, 0.92, 0.62, a * 0.5), 2.0)
		draw_circle(Vector2(cx - dx, fy), 5.0, Color(0.32, 0.96, 0.68, a))
		draw_circle(Vector2(cx + dx, fy), 5.0, Color(1.0, 0.78, 0.28, a))

	# Solaryx swooping in from left + feathered emerald-gold aura
	var gk := _ease_out_cubic(lt / 0.75)
	var sol_p := Vector2(lerpf(-280.0, 165.0, gk), 130.0 + sin(lt * 3.2) * 14.0)
	_draw_soft_glow(sol_p + Vector2(160, 155), 170.0, Color(0.32, 0.96, 0.68, 0.36 * gk))
	_draw_sheet(_tex_solaryx, Rect2(sol_p, Vector2(320, 320)), 7.0, Color(1, 1, 1, gk), false)

	# Sylveris gliding in from right + feathered rose-amber astral aura
	var syl_p := Vector2(lerpf(W + 40.0, W - 485.0, gk), 132.0 + cos(lt * 3.0) * 14.0)
	_draw_soft_glow(syl_p + Vector2(160, 155), 170.0, Color(1.0, 0.76, 0.44, 0.38 * gk))
	_draw_sheet(_tex_sylveris, Rect2(syl_p, Vector2(320, 320)), 7.0, Color(1, 1, 1, gk), true)

	# Three Primova Mesozoic Starters (Rexlet, Finnip, Trikelet) popping in center-lower foreground
	var xs := [cx - 175.0, cx - 55.0, cx + 65.0]
	for si in mini(3, _tex_starters.size()):
		var st_delay := 0.55 + float(si) * 0.28
		if lt >= st_delay:
			var sk := _ease_out_back((lt - st_delay) / 0.42)
			var bsz := 112.0 * sk
			var bx: float = xs[si] + 56.0 - bsz * 0.5
			var by: float = 478.0 - bsz * 0.5 + sin(lt * 5.0 + float(si)) * 4.0
			_draw_soft_glow(Vector2(xs[si] + 56.0, 504.0), 58.0 * sk, Color(1.0, 0.84, 0.42, 0.34))
			_draw_sheet(_tex_starters[si], Rect2(bx, by, bsz, bsz), 8.0)

	_draw_spores(0.95, false)
	if lt < 0.4:
		draw_rect(Rect2(-24, -24, W + 48, H + 48), Color(1.0, 0.96, 0.78, (1.0 - lt / 0.4) * 0.85))
	var cap_a := clampf((lt - 0.3) / 0.4, 0.0, 1.0) * clampf((3.3 - lt) / 0.3, 0.0, 1.0)
	_draw_caption("✦  S O L A R Y X   ·   S Y L V E R I S   ·   D N A   F U S I O N", "Unite eras, master 8 Gyms, and forge your own legend!", cap_a, Color("#62f0b4"))


func _draw_act4_title_reveal() -> void:
	var lt := t - 11.4
	if _tex_backdrop:
		draw_texture_rect(_tex_backdrop, Rect2(0, 0, W, H), false)
	draw_rect(Rect2(0, 0, W, H), Color(0.03, 0.035, 0.075, 0.48))
	var c := Vector2(W * 0.5, H * 0.45)
	var k := _ease_out_back(lt / 0.68)

	# Radiant golden-emerald starburst rays behind crest
	for i in 16:
		var a := lt * 0.42 + float(i) * TAU / 16.0
		var col := Color(1.0, 0.84, 0.38, 0.16) if i % 2 == 0 else Color(0.36, 0.96, 0.72, 0.12)
		draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(a - 0.06) * 900.0, c + Vector2.from_angle(a + 0.06) * 900.0]), col)

	# Expanding resonance shockwave ring
	var rk := clampf(lt / 1.1, 0.0, 1.0)
	draw_arc(c, 80.0 + rk * 560.0, 0.0, TAU, 64, Color(1.0, 0.86, 0.42, (1.0 - rk) * 0.85), 6.0)

	# Bespoke Amber Epoch Crest emblem bursting forward
	if _tex_crest:
		var cw := 340.0 * k
		var ch := 244.0 * k
		draw_texture_rect(_tex_crest, Rect2(c.x - cw * 0.5, c.y - ch * 0.5 - 56.0, cw, ch), false)

	var fd: Font = Data.font_display
	var fb: Font = Data.font_body
	var ta := clampf((lt - 0.25) / 0.45, 0.0, 1.0)
	_center_text(fb, Vector2(W * 0.5, c.y + 104.0), "✦   P O K É M O N   ✦", 18, Color(0.55, 0.98, 0.78, ta))
	_center_text(fd, Vector2(W * 0.5, c.y + 168.0), "AMBER EPOCH", 74, Color(1.0, 0.92, 0.62, ta))
	_center_text(fb, Vector2(W * 0.5, c.y + 206.0), "PRIMOVA  ·  HOENN (IF2)  ·  INFINITE FUSION", 15, Color(0.92, 0.86, 0.74, ta))

	_draw_spores(0.9, false)
	# Entry & handoff light flashes
	if lt < 0.42:
		draw_rect(Rect2(-24, -24, W + 48, H + 48), Color(1.0, 0.97, 0.86, (1.0 - lt / 0.42) * 0.92))
	elif lt > 1.85:
		var out_a := clampf((lt - 1.85) / 0.55, 0.0, 1.0)
		draw_rect(Rect2(-24, -24, W + 48, H + 48), Color(1.0, 0.96, 0.86, out_a * 0.85))
