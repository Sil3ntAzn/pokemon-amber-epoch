extends Control
## A critter card in the shop, team or bench. Click to select, double-click for the quick action,
## drag to buy / play / reorder / release.

signal clicked(card)
signal double_clicked(card)

var c: Critter
var zone := ""
var idx := 0
var selected := false
var cost := 0
var main: Node
var t := 0.0
const SIZE := Vector2(96, 124)


func setup(critter: Critter, z: String, i: int, m: Node, price := 0) -> void:
	c = critter
	zone = z
	idx = i
	main = m
	cost = price
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = ""
	t = randf() * 6.0
	pivot_offset = SIZE / 2


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
		if e.double_click:
			double_clicked.emit(self)
		else:
			clicked.emit(self)
		accept_event()


func _get_drag_data(_p: Vector2):
	var prev := Control.new()
	var tex := Data.sheet(Data.sprite_key(c), "idle", Data.variant_of(c))
	var tr := TextureRect.new()
	tr.texture = AtlasTexture.new()
	tr.texture.atlas = tex
	tr.texture.region = Rect2(0, 0, tex.get_height(), tex.get_height())
	tr.size = Vector2(tex.get_height(), tex.get_height()) * 2
	tr.position = -tr.size / 2
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	prev.add_child(tr)
	set_drag_preview(prev)
	return {"card": true, "zone": zone, "idx": idx}


func _can_drop_data(_p: Vector2, d) -> bool:
	return main.can_drop(d, zone, idx)


func _drop_data(_p: Vector2, d) -> void:
	main.drop(d, zone, idx)


func _draw() -> void:
	var tc := Data.type_color(c.type)
	var r := Rect2(Vector2.ZERO, SIZE)
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(10)
	if c.guard:
		sb.corner_radius_bottom_left = 20
		sb.corner_radius_bottom_right = 20
	sb.bg_color = Color("#7a5a10") if c.gold else tc.darkened(0.55).lerp(Color("#262a55"), 0.4)
	sb.border_color = Color("#ffd54a") if c.gold else tc.darkened(0.25)
	sb.set_border_width_all(3 if c.guard else 2)
	sb.shadow_color = Color(1, 0.81, 0.25, 0.5) if selected else Color(0, 0, 0, 0.35)
	sb.shadow_size = 8 if selected else 3
	sb.shadow_offset = Vector2(0, 0 if selected else 3)
	draw_style_box(sb, r)
	if selected:
		draw_rect(r.grow(3), Color("#ffcf3f"), false, 3.0)
	var fd := Data.font_display
	var fb := Data.font_body
	# tier stars + type chip
	for i in c.tier:
		_star(Vector2(9 + i * 9, 10), 4.5)
	draw_circle(Vector2(SIZE.x - 12, 11), 7, tc)
	draw_string(fd, Vector2(SIZE.x - 16, 15), c.type[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0, 0, 0, 0.7))
	# art
	var center := Vector2(SIZE.x / 2, 50)
	draw_circle(center + Vector2(0, 4), 30, Color(tc, 0.28))
	draw_set_transform(center + Vector2(0, 30), 0, Vector2(1, 0.3))
	draw_circle(Vector2.ZERO, 18, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2.ZERO)
	var tex := Data.sheet(Data.sprite_key(c), "idle", Data.variant_of(c))
	var cell := float(tex.get_height())
	var k := minf(2.0, 70.0 / cell)
	var n := Data.frames(tex)
	var fi := int(t * 3.0) % n
	var br := sin(t * 2.6) * 0.04
	var feet := center + Vector2(0, 32)
	draw_set_transform(feet, 0, Vector2(k * (1.0 - br * 0.5), k * (1.0 + br)))
	draw_texture_rect_region(tex, Rect2(-cell / 2, -cell, cell, cell), Rect2(fi * cell, 0, cell, cell))
	draw_set_transform(Vector2.ZERO)
	if c.barrier:
		draw_arc(center, 32, 0, TAU, 32, Color(1, 0.96, 0.64, 0.9), 2.0)
	# name + keywords
	var nm := c.name
	var w := fb.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_string(fb, Vector2((SIZE.x - w) / 2, 96), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
	var kw_names: Array = c.keywords().map(func(k): return DB.KW[k].name)
	var kws := " ".join(kw_names)
	if fb.get_string_size(kws, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x > SIZE.x - 8:
		kws = " ".join(kw_names.map(func(s): return s.substr(0, 4)))
	if kws != "":
		var kw_w := fb.get_string_size(kws.strip_edges(), HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(fb, Vector2((SIZE.x - kw_w) / 2, 108), kws.strip_edges(), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#cfe3ff"))
	# stat badges
	_badge(Vector2(12, SIZE.y - 6), Color("#ffb020"), c.atk)
	_badge(Vector2(SIZE.x - 12, SIZE.y - 6), Color("#ff4f6d"), c.hp)
	if cost > 0:
		var cr := Rect2(SIZE.x / 2 - 16, -7, 32, 15)
		draw_rect(cr, Color("#ffcf3f"))
		draw_string(fb, Vector2(SIZE.x / 2 - 11, 5), "%d g" % cost, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#2a1d00"))
	if c.level > 0:
		draw_string(fd, Vector2(6, 30), "Lv%d" % c.level, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	if c.shiny:
		_star(Vector2(SIZE.x - 12, 28), 5.0)
	if c.reward:
		draw_string(fd, Vector2(6, 30), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#ffd54a"))


func _star(p: Vector2, r: float) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2 + i * PI / 5
		pts.append(p + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	draw_colored_polygon(pts, Color("#ffcf3f"))


func _badge(p: Vector2, col: Color, v: int) -> void:
	draw_circle(p, 13, Color(0, 0, 0, 0.45))
	draw_circle(p, 11.5, col)
	var s := str(v)
	var fd := Data.font_display
	var w := fd.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	draw_string_outline(fd, p + Vector2(-w / 2, 5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 3, Color(0, 0, 0, 0.6))
	draw_string(fd, p + Vector2(-w / 2, 5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
