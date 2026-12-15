extends Control
## Short pre-battle cinematics:
##   legend(): a wild legendary or mythical appears (darkness, rumble, light rays, silhouette, flash, name card).
##   trainer(): a titled trainer (Strata Tower floors and the like) - PB-style VS card with a 3-2-1 countdown.
##   showdown(): an important person (Warden, rival, Team Talon, Circuit Council, Champion, tower boss) - the classic
##     handheld intro: the overworld freezes, two slanted bands slide in, you bottom-left, them top-right, then a white flash.
##   villain(): Team Talon - the gold Talon emblem spins like a coin over the frozen overworld, black shards burst out
##     from the centre, a white snap with radial speed lines, then the battle.
## Space / Enter / click skips once the first second has played.

signal done

var mode := ""
var t := 0.0
var dur := 3.0
var cid := ""
var col := Color.WHITE
var title := ""
var name_text := ""
var foe_tex: Texture2D
var me_tex: Texture2D
var flashed := false
var my_team: Array = []         # critter ids shown as round icons under the player
var foe_count := 0
var me_name := ""
var shake := 0.0


static func legend(parent: Node, critter_id: String) -> Signal:
	var c = load("res://scripts/view/cinematic.gd").new()
	c.mode = "legend"
	c.cid = critter_id
	c.dur = 4.2
	var d: Dictionary = DB.DEFS[critter_id]
	c.col = Data.type_color(d.types[0])
	c.title = ("MYTHICAL" if d.get("mythical", false) else "LEGENDARY") + "  ·  " + String(d.get("category", "")).to_upper()
	c.name_text = String(d.name).to_upper()
	parent.add_child(c)
	return c.done


static func trainer(parent: Node, trainer_name: String, trainer_title: String, foe: Texture2D, me: Texture2D, colour: Color, team := [], foes := 0, player := "") -> Signal:
	var c = load("res://scripts/view/cinematic.gd").new()
	c.mode = "trainer"
	c.dur = 4.6
	c.my_team = team
	c.foe_count = foes
	c.me_name = player.to_upper()
	c.name_text = trainer_name.to_upper()
	c.title = trainer_title.to_upper()
	c.foe_tex = foe
	c.me_tex = me
	c.col = colour
	parent.add_child(c)
	return c.done


static func showdown(parent: Node, trainer_name: String, trainer_title: String, foe: Texture2D, me: Texture2D, colour: Color, player := "") -> Signal:
	var c = load("res://scripts/view/cinematic.gd").new()
	c.mode = "showdown"
	c.dur = 3.1
	c.me_name = player.to_upper()
	c.name_text = trainer_name.to_upper()
	c.title = trainer_title.to_upper()
	c.foe_tex = foe
	c.me_tex = me
	c.col = colour
	parent.add_child(c)
	return c.done


static func villain(parent: Node) -> Signal:
	var c = load("res://scripts/view/cinematic.gd").new()
	c.mode = "villain"
	c.dur = 3.0
	parent.add_child(c)
	return c.done


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if mode == "legend":
		Sfx.music("")
		Sfx.play_pitched("cry_" + cid, 0.55, 0.0)
	else:
		Sfx.play("charge")


func _process(delta: float) -> void:
	var before := t
	t += delta
	shake = maxf(0.0, shake - delta * 25.0)
	if mode == "legend":
		if t < 0.9:
			shake = maxf(shake, 4.0)
		if before < 2.3 and t >= 2.3:
			flashed = true
			shake = 12.0
			Sfx.play("slam")
			Sfx.play("cry_" + cid)
	elif mode == "villain":
		if before < 1.3 and t >= 1.3:
			shake = 8.0
			Sfx.play("slam")
		if before < 1.95 and t >= 1.95:
			Sfx.play("charge")
	elif mode == "showdown":
		for k in [0.42, 0.66]:
			if before < k and t >= k:
				shake = 6.0
				Sfx.play("slam")
	else:
		if before < 0.75 and t >= 0.75:
			shake = 10.0
			Sfx.play("slam")
		for k in [2.0, 2.8, 3.6]:
			if before < k and t >= k:
				Sfx.play("click")
		if before < 4.3 and t >= 4.3:
			Sfx.play("fight")
	var skip := t > 1.0 and (Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	if t >= dur or skip:
		set_process(false)
		if mode in ["showdown", "villain"]:   # white flash that fades over the battle screen
			var fl := ColorRect.new()
			fl.color = Color.WHITE
			fl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			fl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			fl.z_index = 50
			get_parent().add_child(fl)
			fl.create_tween().tween_property(fl, "modulate:a", 0.0, 0.45).set_delay(0.08).finished.connect(fl.queue_free)
		done.emit()
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var off := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake
	draw_set_transform(off)
	if mode == "legend":
		_draw_legend()
	elif mode == "showdown":
		_draw_showdown()
	elif mode == "villain":
		_draw_villain()
	else:
		_draw_trainer()
	draw_set_transform(Vector2.ZERO)


func _draw_legend() -> void:
	var W := 1280.0
	var H := 720.0
	var c := Vector2(W / 2, H * 0.46)
	draw_rect(Rect2(-20, -20, W + 40, H + 40), Color(0, 0, 0, clampf(t / 0.6, 0, 1)))
	# light rays in the legend's type colour, turning slowly
	var ray_a := clampf((t - 0.7) / 0.8, 0, 1)
	if ray_a > 0:
		for i in 14:
			var a := t * 0.35 + i * TAU / 14.0
			var w := 0.09
			draw_colored_polygon(PackedVector2Array([c, c + Vector2(cos(a - w), sin(a - w)) * 1100, c + Vector2(cos(a + w), sin(a + w)) * 1100]), Color(col, 0.22 * ray_a))
		draw_circle(c, 120 + sin(t * 6) * 6, Color(col, 0.18 * ray_a))
	# the critter: a black silhouette growing out of the dark, revealed in a flash
	var tex := Data.sheet(cid, "idle")
	var cell := float(tex.get_height())
	var grow := clampf((t - 0.8) / 1.4, 0, 1)
	var size := lerpf(120.0, 380.0, 1.0 - pow(1.0 - grow, 3)) * float(DB.DEFS[cid].get("size", 1.0)) / 1.3
	if grow > 0:
		var bob := sin(t * 3.0) * 6.0
		var r := Rect2(c - Vector2(size / 2, size / 2) + Vector2(0, bob), Vector2(size, size))
		var fr := int(t * Data.anim_fps(cid, "idle")) % maxi(1, Data.frames(tex))
		draw_texture_rect_region(tex, r, Rect2(fr * cell, 0, cell, cell), Color(1, 1, 1) if flashed else Color(0, 0, 0, grow))
		if not flashed:
			draw_texture_rect_region(tex, r.grow(4), Rect2(fr * cell, 0, cell, cell), Color(col, 0.25 * grow))
	if flashed:
		var fk := clampf(1.0 - (t - 2.3) / 0.5, 0, 1)
		draw_rect(Rect2(-20, -20, W + 40, H + 40), Color(1, 1, 1, fk))
		var rk := clampf((t - 2.3) / 0.7, 0, 1)
		draw_arc(c, 60 + rk * 600, 0, TAU, 64, Color(col, 1.0 - rk), 10.0)
	# name card
	var nk := clampf((t - 2.5) / 0.35, 0, 1)
	if nk > 0:
		var y := H * 0.8
		var x := lerpf(-900.0, 0.0, 1.0 - pow(1.0 - nk, 3))
		draw_rect(Rect2(x, y - 50, W, 96), Color(0, 0, 0, 0.75))
		draw_rect(Rect2(x, y - 50, W, 4), col)
		draw_rect(Rect2(x, y + 42, W, 4), col)
		var fd: Font = Data.font_display
		_text(fd, Vector2(x + W / 2, y - 14), title, 18, col.lightened(0.4))
		_text(fd, Vector2(x + W / 2, y + 30), name_text + " APPEARED!", 40, Color.WHITE)


func _draw_trainer() -> void:
	# VS card: red half (you) and blue half (the trainer) split by a lime slash, framed portraits, teams, then 3-2-1
	var W := 1280.0
	var H := 720.0
	var k := 1.0 - pow(1.0 - clampf(t / 0.5, 0, 1), 3)
	var slash := 640.0
	var red := PackedVector2Array([Vector2(-1000, -20), Vector2(slash + 70 - (1 - k) * 900, -20), Vector2(slash - 70 - (1 - k) * 900, H + 20), Vector2(-1000, H + 20)])
	var blue := PackedVector2Array([Vector2(slash + 70 + (1 - k) * 900, -20), Vector2(W + 1000, -20), Vector2(W + 1000, H + 20), Vector2(slash - 70 + (1 - k) * 900, H + 20)])
	draw_colored_polygon(red, Color("#8e1d1d"))
	draw_colored_polygon(blue, col.darkened(0.25) if col != Color("#c8402c") else Color("#1d3e9e"))
	for i in 8:
		var sx := -200.0 + i * 220.0 + fmod(t * 60.0, 220.0)
		draw_line(Vector2(sx, -20), Vector2(sx - 300, H + 20), Color(1, 1, 1, 0.04), 40.0)
	if k >= 1.0:
		draw_line(Vector2(slash + 72, -20), Vector2(slash - 68, H + 20), Color("#c8f03c"), 10.0)
	var fd: Font = Data.font_display
	# player
	var mr := Rect2(Vector2(230 - (1 - k) * 600, 170), Vector2(170, 170))
	draw_rect(mr.grow(6), Color("#c8f03c"))
	draw_rect(mr, Color(0.08, 0.08, 0.12))
	if me_tex:
		draw_texture_rect(me_tex, mr.grow(-10), false)
	draw_colored_polygon(PackedVector2Array([mr.position + Vector2(50, -14), mr.position + Vector2(118, -14), mr.position + Vector2(110, 8), mr.position + Vector2(42, 8)]), Color("#c8f03c"))
	_text(fd, mr.position + Vector2(80, 3), "YOU", 14, Color.BLACK)
	_text(fd, mr.position + Vector2(85, 214), me_name, 30, Color.WHITE)
	for i in my_team.size():
		var cp := mr.position + Vector2(85 + (i - (my_team.size() - 1) / 2.0) * 46, 252)
		draw_circle(cp, 20, Color("#e8e4f0"))
		var tex := Data.sheet(String(my_team[i]), "idle")
		var cell := float(tex.get_height())
		draw_texture_rect_region(tex, Rect2(cp - Vector2(18, 20), Vector2(36, 36)), Rect2(0, 0, cell, cell))
	# trainer
	var fr := Rect2(Vector2(W - 400 + (1 - k) * 600, 170), Vector2(170, 170))
	draw_rect(fr.grow(6), Color("#3f6cff"))
	draw_rect(fr, Color(0.08, 0.08, 0.12))
	if foe_tex:
		draw_texture_rect(foe_tex, fr.grow(-10), false, Color.BLACK if t < 0.75 else Color.WHITE)
	_text(fd, fr.position + Vector2(85, 214), name_text, 30, Color.WHITE)
	_text(fd, fr.position + Vector2(85, -18), title, 16, Color(1, 1, 1, 0.85))
	for i in foe_count:
		var bp := fr.position + Vector2(85 + (i - (foe_count - 1) / 2.0) * 34, 252)
		draw_circle(bp, 12, Color.BLACK)
		draw_circle(bp, 11, Color("#ff4f4f"))
		draw_rect(Rect2(bp.x - 11, bp.y - 1.5, 22, 3), Color.BLACK)
		draw_circle(bp + Vector2(0, 5), 6, Color.WHITE)
		draw_circle(bp, 4, Color.WHITE)
		draw_arc(bp, 4, 0, TAU, 12, Color.BLACK, 1.5)
	var vk := clampf((t - 0.75) / 0.2, 0, 1)
	if vk > 0:
		var vs := lerpf(240.0, 120.0, vk)
		_text(fd, Vector2(W / 2, H * 0.42 + vs * 0.35), "VS", int(vs), Color.WHITE)
	# countdown
	if t >= 2.0 and t < 4.3:
		var n := 3 - int((t - 2.0) / 0.8)
		var pk := fmod(t - 2.0, 0.8) / 0.8
		_text(fd, Vector2(W / 2 + 6, H * 0.82), str(maxi(1, n)), int(lerpf(150, 100, minf(1.0, pk * 4))), Color("#c8f03c"))
	elif t >= 4.3:
		_text(fd, Vector2(W / 2, H * 0.82), "FIGHT!", 90, Color("#c8f03c"))


func _ease_in(a: float, b: float) -> float:
	# 0..1 slide progress between times a and b, with a small overshoot at the end
	var x := clampf((t - a) / (b - a), 0.0, 1.0)
	return 1.0 + 1.7 * pow(x - 1.0, 3) + 0.7 * pow(x - 1.0, 2) * (1.0 if x < 1.0 else 0.0) if x > 0.0 else 0.0


func _band(x0: float, x1: float, y0: float, y1: float, dx: float, c: Color) -> void:
	# slanted band (parallelogram) with a light top stripe and moving speed lines
	var sl := (y1 - y0) * 0.45
	draw_colored_polygon(PackedVector2Array([Vector2(x0 + sl + dx, y0), Vector2(x1 + sl + dx, y0), Vector2(x1 + dx, y1), Vector2(x0 + dx, y1)]), c)
	draw_colored_polygon(PackedVector2Array([Vector2(x0 + sl + dx, y0), Vector2(x1 + sl + dx, y0), Vector2(x1 + sl * 0.9 + dx, y0 + 14), Vector2(x0 + sl * 0.9 + dx, y0 + 14)]), c.lightened(0.35))
	draw_line(Vector2(x0 + dx, y1), Vector2(x1 + dx, y1), c.darkened(0.45), 5.0)
	for i in 7:
		var ly := y0 + 26 + i * (y1 - y0 - 34) / 7.0
		var lx := x0 + dx + fmod(t * 900.0 + i * 173.0, x1 - x0)
		draw_line(Vector2(lx, ly), Vector2(lx + 90 + (i % 3) * 40, ly), Color(1, 1, 1, 0.16), 3.0)


func _draw_showdown() -> void:
	var W := 1280.0
	var H := 720.0
	var fd: Font = Data.font_display
	draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.32 * clampf(t / 0.25, 0, 1)))
	# your band, bottom-left, slides in from the left
	var pk := _ease_in(0.12, 0.42)
	var pdx := (pk - 1.0) * 1000.0
	_band(-80, 760, 478, 650, pdx, Color("#2a9d8f"))
	if me_tex:
		var sz := me_tex.get_size() * (430.0 / me_tex.get_height())
		draw_texture_rect(me_tex, Rect2(Vector2(250 - sz.x / 2 + pdx * 1.1, 712 - sz.y), sz), false)
	_text(fd, Vector2(620 + pdx, 600), me_name, 34, Color.WHITE)
	# their band, top-right, slides in from the right
	var fk := _ease_in(0.36, 0.66)
	var fdx := (1.0 - fk) * 1000.0
	_band(560, 1380, 128, 300, fdx, col)
	if foe_tex:
		var sz2 := foe_tex.get_size() * (360.0 / foe_tex.get_height())
		var r := Rect2(Vector2(1060 - sz2.x / 2 + fdx * 1.1, 384 - sz2.y), sz2)
		draw_set_transform(Vector2(r.position.x * 2 + r.size.x, 0) + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake, 0.0, Vector2(-1, 1))   # mirror: face left
		draw_texture_rect(foe_tex, r, false)
		draw_set_transform(Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake)
	_text(fd, Vector2(740 + fdx, 196), title, 18, Color(1, 1, 1, 0.9))
	_text(fd, Vector2(740 + fdx, 250), name_text, 46, Color.WHITE)
	# white flash out
	var wk := clampf((t - 2.55) / 0.5, 0, 1)
	if wk > 0:
		draw_rect(Rect2(0, 0, W, H), Color(1, 1, 1, wk))


func _draw_villain() -> void:
	var W := 1280.0
	var H := 720.0
	var c := Vector2(W / 2, H / 2)
	var dim_a := 0.42 * clampf(t / 0.28, 0, 1)
	draw_rect(Rect2(0, 0, W, H), Color(0.06, 0.02, 0.04, dim_a))
	# 1) Dramatic crimson-amber shock rings & remodeled Team Talon Crest spinning like a gleaming coin
	if t < 1.58:
		var grow := lerpf(0.45, 1.08, 1.0 - pow(1.0 - clampf(t / 0.55, 0, 1), 3))
		var sx := cos(t * 7.8)
		var fade := clampf((1.58 - t) / 0.25, 0, 1)
		# Pulsing molten-crimson energy halo behind emblem
		var pulse := 0.72 + 0.28 * sin(t * 14.0)
		draw_circle(c, 165.0 * grow * pulse, Color(0.86, 0.14, 0.22, 0.26 * fade))
		draw_arc(c, 185.0 * grow, 0, TAU, 48, Color(1.0, 0.74, 0.22, 0.78 * fade), 4.0)
		draw_arc(c, 210.0 * grow * (0.9 + 0.12 * pulse), 0, TAU, 48, Color(0.92, 0.18, 0.28, 0.55 * fade), 2.5)
		# Spinning metallic coin emblem (with subtle gold edge thickness when near 90 deg!)
		var jitter := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake
		if absf(sx) < 0.18:
			draw_rect(Rect2(c.x + jitter.x - 10.0 * grow, c.y + jitter.y - 135.0 * grow, 20.0 * grow, 270.0 * grow), Color(0.95, 0.76, 0.24, fade))
		draw_set_transform(c + jitter, 0.0, Vector2(sx, 1.0) * grow * 1.38)
		_talon_emblem(sx >= 0.0, fade)
		draw_set_transform(Vector2.ZERO)
		# Three dramatic diagonal claw-slash light streaks tearing across at t=0.62..1.25!
		if t >= 0.58 and t < 1.32:
			var sk := clampf((t - 0.58) / 0.28, 0, 1)
			var sf := clampf((1.32 - t) / 0.25, 0, 1)
			for ci in 3:
				var off := Vector2((ci - 1) * 58.0, (ci - 1) * -28.0)
				var p0 := c + off + Vector2(-210.0, -140.0)
				var p1 := p0.lerp(c + off + Vector2(210.0, 140.0), sk)
				draw_line(p0, p1, Color(1.0, 0.84, 0.34, 0.85 * sf), 9.0 - ci * 1.0)
				draw_line(p0, p1, Color(1.0, 0.98, 0.92, 0.95 * sf), 3.5)
	# 2) Obsidian & molten-amber shards burst out from the centre until the screen goes black
	var bk := clampf((t - 1.25) / 0.45, 0, 1)
	if bk > 0 and t < 2.0:
		var n := 14
		for i in n:
			var a0 := TAU * i / n + t * 0.65
			var half := (TAU / n) * 0.5 * (0.15 + 0.9 * bk)
			var r := 1600.0 * minf(1.0, bk * 1.6)
			var tri := PackedVector2Array([c, c + Vector2.from_angle(a0 - half) * r, c + Vector2.from_angle(a0 + half) * r])
			draw_colored_polygon(tri, Color("#12060a") if i % 2 == 0 else Color.BLACK)
			draw_line(c, c + Vector2.from_angle(a0) * r, Color(0.95, 0.32, 0.18, 0.55 * (1.0 - bk)), 3.0)
		if bk >= 1.0:
			draw_rect(Rect2(0, 0, W, H), Color.BLACK)
	# 3) Crimson-gold flash snap with sharp speed lines
	if t >= 2.0:
		draw_rect(Rect2(0, 0, W, H), Color.WHITE)
		var lk := t - 2.0
		for i in 40:
			var a := TAU * i / 40.0 + float(i % 3) * 0.05
			var r0 := 140.0 + fmod(lk * 1400.0 + i * 97.0, 700.0)
			var lcol := Color(0.86, 0.20, 0.28, 0.65) if i % 3 == 0 else Color(0.95, 0.72, 0.22, 0.50)
			draw_line(c + Vector2.from_angle(a) * r0, c + Vector2.from_angle(a) * (r0 + 165.0), lcol, 4.0 + (i % 4))


func _talon_emblem(front: bool, alpha: float) -> void:
	# Remodeled AAA Team Talon Heraldic Crest (obsidian-crimson armor shield, fractured amber core, 3 raptor talons)
	var tex := Data.world_tex("talon_emblem")
	if tex != null:
		var mod := Color(1.0, 1.0, 1.0, alpha) if front else Color(0.55, 0.32, 0.36, alpha)
		draw_texture_rect(tex, Rect2(-128, -128, 256, 256), false, mod)
		return
	# Fallback procedural crest
	var gold := Color("#e8b830", alpha)
	var dark := Color("#3a1418", alpha)
	var shield := PackedVector2Array([Vector2(0, -110), Vector2(90, -72), Vector2(84, 20), Vector2(0, 112), Vector2(-84, 20), Vector2(-90, -72)])
	var rim := PackedVector2Array()
	for p in shield:
		rim.append(p * 1.14)
	draw_colored_polygon(rim, dark)
	draw_colored_polygon(PackedVector2Array(Array(rim).map(func(p): return p * 0.97)), gold)
	draw_colored_polygon(shield, Color("#8e1c2c", alpha) if front else Color("#5a1220", alpha))


func _text(f: Font, p: Vector2, s: String, size: int, c: Color) -> void:
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string_outline(f, p - Vector2(w / 2, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(4, size / 6), Color.BLACK)
	draw_string(f, p - Vector2(w / 2, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
