extends Control
## Title screen background: critters hop across a dark stage.

var walkers: Array = []
var t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ids := DB.POOL.map(func(c): return c.id)
	ids.shuffle()
	for i in 14:
		var dir := 1 if i % 2 == 0 else -1
		walkers.append({"id": ids[i % ids.size()], "x": randf() * 1400 - 60, "y": 470 + (i % 4) * 52 if i < 8 else 70 + (i % 3) * 50,
			"dir": dir, "spd": 30 + randf() * 40, "ph": randf() * 6, "gold": randf() < 0.1})


func _process(delta: float) -> void:
	t += delta
	for w in walkers:
		w.x += w.dir * w.spd * delta
		if w.x > 1360:
			w.x = -80
		if w.x < -80:
			w.x = 1360
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("#12142a"))
	for i in 12:
		draw_circle(Vector2(640, 320), 520 - i * 38, Color(0.17, 0.18, 0.42, 0.06))
	var sorted := walkers.duplicate()
	sorted.sort_custom(func(a, b): return a.y < b.y)
	for w in sorted:
		var tex := Data.sheet(w.id, "idle", "gold" if w.gold else "")
		var cell := float(tex.get_height())
		var hop := -absf(sin(t * 8.0 + w.ph)) * 5.0
		var feet := Vector2(w.x, w.y)
		draw_set_transform(feet, 0, Vector2(1, 0.3))
		draw_circle(Vector2.ZERO, cell * 0.6, Color(0, 0, 0, 0.3))
		draw_set_transform(feet + Vector2(0, hop), 0, Vector2(2 * w.dir, 2))
		draw_texture_rect_region(tex, Rect2(-cell / 2, -cell, cell, cell), Rect2(0, 0, cell, cell), Color(1, 1, 1, 0.55))
		draw_set_transform(Vector2.ZERO)
