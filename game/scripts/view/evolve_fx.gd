extends Control
## Classic evolution sequence, drawn in code:
##   1) the critter on a dark stage, light orbs stream in and it fades to a white silhouette
##   2) the silhouette pulses between the old and the new shape, faster and faster, rays turning behind it
##   3) a white flash, then the new form in full colour with twinkling stars
## Esc / Backspace during 1-2 stops it. Emits finished(cancelled) when the reveal has played.

signal finished(cancelled: bool)

var old_tex: Texture2D
var new_tex: Texture2D
var accent := Color.WHITE
var t := 0.0
var phase := 0            # 0 gather, 1 morph, 2 reveal, 3 stopped
var reveal_t := 0.0
var orbs: Array = []
var sparks: Array = []
var stars: Array = []
const GATHER := 1.6
const MORPH := 4.6
const C := Vector2(640, 300)
const SIZE := 300.0
const WHITE_SHADER := "shader_type canvas_item;\nuniform float white = 0.0;\nvoid fragment() {\n\tvec4 c = texture(TEXTURE, UV) * COLOR;\n\tCOLOR = vec4(mix(c.rgb, vec3(1.0), white), c.a);\n}\n"
var old_n: TextureRect
var new_n: TextureRect
var overlay: Control
var mat: ShaderMaterial


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var sh := Shader.new()
	sh.code = WHITE_SHADER
	mat = ShaderMaterial.new()
	mat.shader = sh
	for which in [0, 1]:
		var n := TextureRect.new()
		n.texture = old_tex if which == 0 else new_tex
		n.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		n.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		n.material = mat
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(n)
		if which == 0:
			old_n = n
		else:
			new_n = n
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_draw_overlay)
	add_child(overlay)
	_place()
	for i in 26:
		orbs.append({"a": randf() * TAU, "r": randf_range(520, 900), "d": randf_range(0.0, GATHER * 0.8), "s": randf_range(4, 9)})


func _process(delta: float) -> void:
	t += delta
	if phase < 2 and (Input.is_key_pressed(KEY_ESCAPE) or Input.is_key_pressed(KEY_BACKSPACE)) and t > 0.4:
		phase = 3
		set_process(false)
		queue_redraw()
		finished.emit(true)
		return
	if phase == 0 and t >= GATHER:
		phase = 1
	elif phase == 1 and t >= GATHER + MORPH:
		phase = 2
		reveal_t = 0.0
		for i in 40:
			var a := randf() * TAU
			sparks.append({"p": C, "v": Vector2.from_angle(a) * randf_range(180, 520), "life": randf_range(0.6, 1.3)})
		for i in 9:
			stars.append({"p": C + Vector2(randf_range(-190, 190), randf_range(-170, 150)), "d": randf_range(0.2, 1.4)})
	if phase == 1 and randf() < 0.5:
		sparks.append({"p": C + Vector2(randf_range(-260, 260), 220), "v": Vector2(randf_range(-20, 20), randf_range(-160, -80)), "life": randf_range(0.8, 1.6)})
	if phase == 2:
		reveal_t += delta
		if reveal_t >= 1.6 and reveal_t - delta < 1.6:
			finished.emit(false)
	for s in sparks:
		s.p += s.v * delta
		s.life -= delta
	sparks = sparks.filter(func(s): return s.life > 0)
	_place()
	queue_redraw()
	overlay.queue_redraw()


func _put(n: TextureRect, k: float, a: float) -> void:
	var r := _tex_rect(n.texture, k)
	n.position = r.position
	n.size = r.size
	n.modulate.a = a
	n.visible = a > 0.01


## Positions, sizes and whiteness of the two sprites for the current moment.
func _place() -> void:
	match phase:
		0:
			mat.set_shader_parameter("white", clampf((t - 0.5) / (GATHER - 0.5), 0, 1))
			_put(old_n, 1.0, 1.0)
			_put(new_n, 1.0, 0.0)
		1:
			mat.set_shader_parameter("white", 1.0)
			var m := t - GATHER
			var freq := 1.0 + pow(m / MORPH, 1.6) * 6.0   # the beat speeds up from about 1 to 7 swaps a second
			var k_old := clampf(0.5 + sin(m * TAU * freq * 0.5) * 0.5, 0, 1)
			_put(old_n, lerpf(0.55, 1.0, k_old), k_old)
			_put(new_n, lerpf(0.55, 1.15, 1.0 - k_old), 1.0 - k_old)
		2:
			mat.set_shader_parameter("white", clampf(1.0 - reveal_t / 0.9, 0, 1))
			_put(old_n, 1.0, 0.0)
			_put(new_n, 1.15, 1.0)
		3:
			mat.set_shader_parameter("white", 0.0)
			_put(old_n, 1.0, 1.0)
			_put(new_n, 1.0, 0.0)


func _tex_rect(tex: Texture2D, k: float) -> Rect2:
	var sz := Vector2(SIZE, SIZE) * k
	return Rect2(C - Vector2(sz.x / 2, sz.y * 0.55), sz)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("#05060f"))
	var glow := 0.0
	if phase == 0:
		glow = clampf((t - 0.5) / (GATHER - 0.5), 0, 1)
	elif phase == 1:
		glow = 1.0
	# turning light rays and a soft floor glow
	if phase in [0, 1]:
		var ra := clampf(t / GATHER, 0, 1) * (0.35 if phase == 0 else 0.55)
		for i in 12:
			var a := t * 0.5 + TAU * i / 12.0
			draw_colored_polygon(PackedVector2Array([C, C + Vector2.from_angle(a - 0.07) * 900, C + Vector2.from_angle(a + 0.07) * 900]), Color(accent.r, accent.g, accent.b, ra * 0.25))
	draw_set_transform(C + Vector2(0, 150), 0, Vector2(1, 0.25))
	draw_circle(Vector2.ZERO, 200, Color(accent.r, accent.g, accent.b, 0.18 + glow * 0.2))
	draw_set_transform(Vector2.ZERO)
	# gathering orbs
	if phase == 0:
		for o in orbs:
			var k := clampf((t - o.d) / 0.7, 0, 1)
			if k <= 0 or k >= 1:
				continue
			var p: Vector2 = C + Vector2.from_angle(o.a + k * 1.2) * o.r * (1.0 - k)
			draw_circle(p, o.s * (1.0 - k * 0.5) + 3, Color(accent.r, accent.g, accent.b, 0.35))
			draw_circle(p, o.s * (1.0 - k * 0.5), Color(1, 1, 1, 0.9))


func _draw_overlay() -> void:
	# rising sparkles and the burst
	for s in sparks:
		overlay.draw_circle(s.p, 2.5, Color(1, 1, 1, clampf(s.life, 0, 1)))
	# white flash and twinkling stars on reveal
	if phase == 2:
		var fa := clampf(1.0 - reveal_t / 0.7, 0, 1)
		if fa > 0:
			overlay.draw_rect(Rect2(0, 0, 1280, 720), Color(1, 1, 1, fa))
		for st in stars:
			var k2: float = clampf((reveal_t - st.d) / 0.6, 0, 1)
			if k2 > 0 and k2 < 1:
				var r := sin(k2 * PI) * 14.0
				overlay.draw_line(st.p - Vector2(r, 0), st.p + Vector2(r, 0), Color.WHITE, 3.0)
				overlay.draw_line(st.p - Vector2(0, r), st.p + Vector2(0, r), Color.WHITE, 3.0)
