class_name ArenaVFX
extends Node2D
## Real-time 2D VFX layers for the battle arena (from the user's VFX-manager design, adapted).
## Persistent craters / scorch / claw decals (SubViewport), multi-pass additive beams,
## hexagonal guard shields, crescent slashes, Primal Awakening ribbons, weather particles,
## shockwaves and sparks. ArenaView owns it: it sets `host`, copies its camera transform onto
## this node every frame, draws decal_texture() under the critters, and forwards battle events.
## Camera shake, impact frames and callouts go back to ArenaView (one camera, one text system).
## Beam clashes are decided by BattleSim, so automatic clash detection is off (auto_clash).

signal clash_resolved(winner_owner_id: String, loser_owner_id: String, hit_pos: Vector2)
signal primal_sprite_swap
signal primal_complete
signal telegraph_detonated(telegraph_id: int, pos: Vector2)
signal capture_orb_absorbed(orb_id: int)
signal capture_orb_resolved(orb_id: int, caught: bool)

var arena_size: Vector2i = Vector2i(1280, 720)
var calm_camera: bool = false
var auto_clash: bool = false     # BattleSim runs real clashes; true only for stand-alone demos
var host: Node = null            # ArenaView: receives shake, impact frames and callouts

# ---- Internal Child Layers ----
var _decal_viewport: SubViewport
var _decal_stamper: _DrawProxy
var _telegraph_layer: _DrawProxy
var _additive_layer: _DrawProxy
var _primal_layer: _DrawProxy
var _weather_layer: _DrawProxy

# ---- Active VFX Pools ----
var _pending_decals: Array[Dictionary] = []
var _beams: Array[Dictionary] = []
var _clashes: Array[Dictionary] = []
var _shields: Array[Dictionary] = []
var _slashes: Array[Dictionary] = []
var _telegraphs: Array[Dictionary] = []
var _particles: Array[Dictionary] = []
var _shockwaves: Array[Dictionary] = []
var _capture_orbs: Array[Dictionary] = []
var _primal_seq: Dictionary = {}

# ---- Weather State ----
var _weather_type: String = "" # "sun" | "rain" | "ash" | "hail" | ""
var _weather_remaining: float = 0.0
var _weather_particles: Array[Dictionary] = []

var _id_counter: int = 1
var _time: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_layers()


func _build_layers() -> void:
	# 1. Persistent decal buffer: cleared once, then every stamp accumulates. ArenaView draws its texture under the critters.
	_decal_viewport = SubViewport.new()
	_decal_viewport.size = arena_size
	_decal_viewport.transparent_bg = true
	_decal_viewport.disable_3d = true
	_decal_viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	_decal_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_decal_viewport)
	_decal_stamper = _DrawProxy.new(_draw_pending_decals)
	_decal_stamper.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_decal_viewport.add_child(_decal_stamper)

	# 2. Ground telegraphs
	_telegraph_layer = _DrawProxy.new(_draw_telegraphs)
	_telegraph_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_telegraph_layer)

	# 3. Additive VFX (beams, slashes, shields, sparks, orbs)
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_additive_layer = _DrawProxy.new(_draw_additive_vfx)
	_additive_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_additive_layer.material = add_mat
	add_child(_additive_layer)

	# 4. Weather (world space, over the critters)
	_weather_layer = _DrawProxy.new(_draw_weather)
	_weather_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_weather_layer)

	# 5. Primal Awakening vignette and ribbons
	_primal_layer = _DrawProxy.new(_draw_primal_overlay)
	_primal_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_primal_layer)


func decal_texture() -> Texture2D:
	return _decal_viewport.get_texture() if _decal_viewport else null


# ==============================================================================
# PUBLIC API: PERSISTENT TERRAIN DECALS
# ==============================================================================

func clear_decals() -> void:
	_pending_decals.clear()
	_decal_viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	_decal_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_decal_stamper.queue_redraw()


func stamp_crater(pos: Vector2, radius: float = 34.0, cracks: int = 7) -> void:
	var poly := PackedVector2Array()
	for i in range(14):
		var a := (float(i) / 14.0) * TAU
		var r := radius * randf_range(0.74, 1.0)
		poly.append(pos + Vector2(cos(a) * r, sin(a) * r * 0.78))
	var crack_lines: Array[PackedVector2Array] = []
	for i in range(cracks):
		var line := PackedVector2Array()
		var a := (float(i) / float(max(1, cracks))) * TAU + randf_range(-0.3, 0.3)
		var pt := pos + Vector2(cos(a) * radius * 0.55, sin(a) * radius * 0.45)
		line.append(pt)
		for _s in range(randi_range(2, 4)):
			a += randf_range(-0.55, 0.55)
			var step := radius * randf_range(0.28, 0.5)
			pt += Vector2(cos(a) * step, sin(a) * step * 0.8)
			line.append(pt)
		crack_lines.append(line)
	_queue_decal({"type": "crater", "pos": pos, "radius": radius, "poly": poly, "cracks": crack_lines})


func stamp_scorch_line(from_pos: Vector2, to_pos: Vector2, width: float = 16.0, alpha: float = 0.08) -> void:
	_queue_decal({"type": "scorch", "a": from_pos, "b": to_pos, "width": width, "alpha": alpha})


func stamp_claw_gouge(pos: Vector2, angle: float, length: float = 40.0, claws: int = 3) -> void:
	_queue_decal({"type": "claw", "pos": pos, "angle": angle, "length": length, "claws": claws})


func _queue_decal(data: Dictionary) -> void:
	if _decal_viewport == null:
		return
	_pending_decals.append(data)
	_decal_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_decal_stamper.queue_redraw()


# ==============================================================================
# PUBLIC API: BEAMS, SHIELDS, SLASHES, PRIMAL, TELEGRAPHS, WEATHER, ORBS
# ==============================================================================

func spawn_beam(owner_id: String, from_pos: Vector2, to_pos: Vector2, power: float = 90.0,
		color_outer: Color = Color("ff4500"), color_mid: Color = Color("ffae00"),
		width: float = 28.0, duration: float = 1.0, scorch_ground: bool = true) -> int:
	var id := _next_id()
	_beams.append({"id": id, "owner_id": owner_id, "a": from_pos, "b": to_pos, "render_b": to_pos, "power": power,
		"color_outer": color_outer, "color_mid": color_mid, "color_core": Color.WHITE, "width": width,
		"duration": duration, "elapsed": 0.0, "scorch": scorch_ground, "scorch_timer": 0.0, "clash_id": -1})
	add_shake(5.0)
	_spawn_shockwave(from_pos, width * 1.6, color_mid, 0.22)
	return id


func update_beam_endpoints(beam_id: int, from_pos: Vector2, to_pos: Vector2) -> void:
	for b in _beams:
		if b["id"] == beam_id:
			b["a"] = from_pos
			b["b"] = to_pos
			return


func spawn_hex_shield(pos: Vector2, angle: float, radius: float = 42.0, color: Color = Color("38e8ff"), duration: float = 0.55) -> int:
	var id := _next_id()
	_shields.append({"id": id, "pos": pos, "angle": angle, "radius": radius, "color": color,
		"duration": duration, "elapsed": 0.0, "hit_flash": 0.0})
	return id


## Moves a live shield (ArenaView keeps a brace shield on its critter while it steps).
func move_shield(shield_id: int, pos: Vector2, angle: float) -> void:
	for s in _shields:
		if s["id"] == shield_id:
			s["pos"] = pos
			s["angle"] = angle
			return


func has_shield(shield_id: int) -> bool:
	for s in _shields:
		if s["id"] == shield_id:
			return true
	return false


func pulse_shield_hit(shield_id: int, extend_sec: float = 0.25) -> void:
	for s in _shields:
		if s["id"] == shield_id:
			s["hit_flash"] = 1.0
			s["duration"] = maxf(s["duration"], s["elapsed"] + extend_sec)
			var rim: Vector2 = s["pos"] + Vector2.RIGHT.rotated(s["angle"]) * s["radius"]
			spawn_sparks(rim, s["color"], 14, 210.0)
			_spawn_shockwave(rim, s["radius"] * 1.1, Color.WHITE, 0.2)
			add_shake(6.0)
			return


func spawn_slash(pos: Vector2, angle: float, radius: float = 54.0, color_outer: Color = Color("ff5522"),
		duration: float = 0.22, reverse: bool = false, leave_gouge: bool = true) -> void:
	_slashes.append({"pos": pos, "angle": angle, "radius": radius, "arc_span": 2.1, "color_outer": color_outer,
		"color_core": Color.WHITE, "duration": duration, "elapsed": 0.0, "reverse": reverse})
	add_shake(4.0)
	var tip := pos + Vector2.RIGHT.rotated(angle) * radius
	spawn_sparks(tip, color_outer, 9, 190.0)
	if leave_gouge:
		stamp_claw_gouge(tip + Vector2(0, 16), angle + PI * 0.5, radius * 0.78, 3)


func trigger_melee_clash(pos: Vector2) -> void:
	_spawn_shockwave(pos, 86.0, Color.WHITE, 0.26)
	_spawn_shockwave(pos, 58.0, Color("ffd94a"), 0.2)
	spawn_sparks(pos, Color.WHITE, 18, 290.0)
	spawn_sparks(pos, Color("ffae00"), 14, 230.0)
	add_shake(10.0)


func start_primal_awakening(trainer_pos: Vector2, fighter_pos: Vector2, color: Color = Color("ff9e1b"),
		label: String = "", duration: float = 1.65) -> void:
	var ribbons: Array[Dictionary] = []
	for i in range(6):
		ribbons.append({"offset": Vector2(randf_range(-40, 40), (i - 2.5) * 52.0 - 65.0), "phase": i * 0.55, "width": 3.0 + float(i % 3) * 1.6})
	_primal_seq = {"trainer_pos": trainer_pos, "fighter_pos": fighter_pos, "color": color, "duration": duration,
		"elapsed": 0.0, "ribbons": ribbons, "swapped": false, "burst": false}
	if label != "":
		spawn_callout(label, fighter_pos + Vector2(0, -68), "trainer", color, 1.5)


func spawn_telegraph(pos: Vector2, radius: float = 68.0, delay: float = 0.85, color: Color = Color("ff5500"), kind: String = "meteor") -> int:
	var id := _next_id()
	_telegraphs.append({"id": id, "pos": pos, "radius": radius, "delay": delay, "elapsed": 0.0, "color": color,
		"kind": kind, "erupting": false, "erupt_elapsed": 0.0, "erupt_duration": 0.35})
	return id


func set_weather(type: String, duration: float = 18.0) -> void:
	_weather_type = type
	_weather_remaining = duration if type != "" else 0.0
	_weather_particles.clear()
	if type == "":
		return
	var count := 95 if type == "rain" else (42 if type == "sun" else (24 if type == "fog" else (55 if type == "wind" else (85 if type == "sand" else 70))))
	for _i in range(count):
		_weather_particles.append(_make_weather_particle(type, true))


func spawn_capture_orb(from_pos: Vector2, to_pos: Vector2, caught: bool) -> int:
	var id := _next_id()
	_capture_orbs.append({"id": id, "a": from_pos, "b": to_pos, "pos": from_pos, "caught": caught, "phase": "flight",
		"elapsed": 0.0, "flight_dur": 0.48, "wobble_dur": 1.8, "trail": PackedVector2Array()})
	return id


## Impact frames belong to ArenaView (its knockout frame); here they only add a jolt.
func trigger_impact_frame(_world_origin: Vector2, _duration: float = 0.068, _ray_count: int = 44) -> void:
	add_shake(12.0)


func spawn_callout(text: String, world_pos: Vector2, _style: String = "damage", color: Color = Color.WHITE, _duration: float = -1.0) -> void:
	if host and host.has_method("_text"):
		host._text(world_pos, text, color, true)


func spawn_sparks(pos: Vector2, color: Color = Color("ffd966"), count: int = 10, speed: float = 200.0) -> void:
	for _i in range(count):
		var a := randf() * TAU
		var v := speed * randf_range(0.35, 1.2)
		var life := randf_range(0.16, 0.4)
		_particles.append({"pos": pos, "vel": Vector2(cos(a), sin(a)) * v, "size": randf_range(2.0, 4.0), "color": color, "life": life, "max_life": life})


func add_shake(amount: float) -> void:
	if host and host.has_method("_shake"):
		host._shake(amount * 0.6)   # ArenaView's shake (it applies Calm camera itself)


# ==============================================================================
# FRAME STEP
# ==============================================================================

func _process(delta: float) -> void:
	_time += delta
	_update_beams(delta)
	if auto_clash:
		_detect_beam_clashes()
	_update_clashes(delta)
	_update_shields(delta)
	_update_slashes(delta)
	_update_telegraphs(delta)
	_update_primal(delta)
	_update_weather(delta)
	_update_capture_orbs(delta)
	_update_particles_and_waves(delta)
	_telegraph_layer.queue_redraw()
	_additive_layer.queue_redraw()
	_primal_layer.queue_redraw()
	_weather_layer.queue_redraw()


func _update_beams(dt: float) -> void:
	for i in range(_beams.size() - 1, -1, -1):
		var b: Dictionary = _beams[i]
		b["elapsed"] += dt
		if b["elapsed"] >= b["duration"]:
			_beams.remove_at(i)
			continue
		if b["clash_id"] == -1:
			b["render_b"] = b["b"]
			if randf() < 0.45:
				spawn_sparks(b["render_b"], b["color_mid"], 2, 130.0)
		if b["scorch"]:
			b["scorch_timer"] += dt
			if b["scorch_timer"] >= 0.08:
				b["scorch_timer"] = 0.0
				stamp_scorch_line(b["a"] + Vector2(0, 24), b["render_b"] + Vector2(0, 24), b["width"] * 0.55, 0.06)


func _detect_beam_clashes() -> void:
	for i in range(_beams.size()):
		var a: Dictionary = _beams[i]
		if a["clash_id"] != -1:
			continue
		for j in range(i + 1, _beams.size()):
			var b: Dictionary = _beams[j]
			if b["clash_id"] != -1 or a["owner_id"] == b["owner_id"]:
				continue
			var hit := _find_beam_collision_point(a, b)
			if hit != Vector2.INF:
				var cid := _next_id()
				a["clash_id"] = cid
				b["clash_id"] = cid
				var total := maxf(1.0, (a["a"] as Vector2).distance_to(b["a"]))
				var t := clampf((a["a"] as Vector2).distance_to(hit) / total, 0.2, 0.8)
				_clashes.append({"id": cid, "beam_a_id": a["id"], "beam_b_id": b["id"], "pos": hit, "t": t})
				_spawn_shockwave(hit, 78.0, Color.WHITE, 0.28)
				add_shake(9.0)
				break


func _find_beam_collision_point(a: Dictionary, b: Dictionary) -> Vector2:
	var a1: Vector2 = a["a"]
	var a2: Vector2 = a["b"]
	var b1: Vector2 = b["a"]
	var b2: Vector2 = b["b"]
	var inter = Geometry2D.segment_intersects_segment(a1, a2, b1, b2)
	if inter != null:
		return inter as Vector2
	var dir_a := (a2 - a1).normalized()
	var dir_b := (b2 - b1).normalized()
	if dir_a.dot(dir_b) < -0.55:
		var closest := Geometry2D.get_closest_point_to_segment(b1, a1, a2)
		var threshold: float = (a["width"] + b["width"]) * 0.65
		if closest.distance_to(b1) <= threshold:
			return (a1 + b1) * 0.5
	return Vector2.INF


func _update_clashes(dt: float) -> void:
	for i in range(_clashes.size() - 1, -1, -1):
		var c: Dictionary = _clashes[i]
		var beam_a := _find_beam(c["beam_a_id"])
		var beam_b := _find_beam(c["beam_b_id"])
		if beam_a.is_empty() or beam_b.is_empty():
			if not beam_a.is_empty():
				beam_a["clash_id"] = -1
			if not beam_b.is_empty():
				beam_b["clash_id"] = -1
			_clashes.remove_at(i)
			continue
		var power_diff: float = beam_a["power"] - beam_b["power"]
		var push_rate := (power_diff / 140.0) * 0.45
		c["t"] = clampf(c["t"] + push_rate * dt, 0.08, 0.92)
		var jitter := Vector2(randf_range(-4, 4), randf_range(-4, 4))
		var pos: Vector2 = (beam_a["a"] as Vector2).lerp(beam_b["a"], c["t"]) + jitter
		c["pos"] = pos
		beam_a["render_b"] = pos
		beam_b["render_b"] = pos
		add_shake(3.5)
		if randf() < 0.7:
			var col: Color = beam_a["color_mid"] if randf() < 0.5 else beam_b["color_mid"]
			spawn_sparks(pos, col, 3, 240.0)
		if randf() < 0.14:
			stamp_crater(pos + Vector2(0, 24), randf_range(16.0, 28.0), 4)
		if c["t"] <= 0.1 or c["t"] >= 0.9:
			var winner := beam_a if c["t"] >= 0.9 else beam_b
			var loser := beam_b if c["t"] >= 0.9 else beam_a
			stamp_crater(pos + Vector2(0, 24), 46.0, 8)
			trigger_impact_frame(pos, 0.068)
			_spawn_shockwave(pos, 115.0, Color.WHITE, 0.3)
			spawn_sparks(pos, winner["color_mid"], 26, 330.0)
			loser["elapsed"] = loser["duration"]
			winner["clash_id"] = -1
			_clashes.remove_at(i)
			clash_resolved.emit(winner["owner_id"], loser["owner_id"], pos)


func _update_shields(dt: float) -> void:
	for i in range(_shields.size() - 1, -1, -1):
		var s: Dictionary = _shields[i]
		s["elapsed"] += dt
		s["hit_flash"] = maxf(0.0, s["hit_flash"] - dt * 5.0)
		if s["elapsed"] >= s["duration"]:
			_shields.remove_at(i)


func _update_slashes(dt: float) -> void:
	for i in range(_slashes.size() - 1, -1, -1):
		_slashes[i]["elapsed"] += dt
		if _slashes[i]["elapsed"] >= _slashes[i]["duration"]:
			_slashes.remove_at(i)


func _update_telegraphs(dt: float) -> void:
	for i in range(_telegraphs.size() - 1, -1, -1):
		var t: Dictionary = _telegraphs[i]
		if not t["erupting"]:
			t["elapsed"] += dt
			if t["elapsed"] >= t["delay"]:
				t["erupting"] = true
				stamp_crater(t["pos"], t["radius"] * 0.72, 7)
				_spawn_shockwave(t["pos"], t["radius"] * 1.5, t["color"], 0.3)
				spawn_sparks(t["pos"], t["color"], 22, 260.0)
				add_shake(11.0)
				telegraph_detonated.emit(t["id"], t["pos"])
		else:
			t["erupt_elapsed"] += dt
			if t["erupt_elapsed"] >= t["erupt_duration"]:
				_telegraphs.remove_at(i)


func _update_primal(dt: float) -> void:
	if _primal_seq.is_empty():
		return
	var p := _primal_seq
	p["elapsed"] += dt
	var ratio: float = p["elapsed"] / p["duration"]
	if ratio < 0.45 and randf() < 0.65:
		spawn_sparks(p["fighter_pos"], p["color"], 2, 150.0)
	if not p["swapped"] and ratio >= 0.58:
		p["swapped"] = true
		primal_sprite_swap.emit()
	if not p["burst"] and ratio >= 0.72:
		p["burst"] = true
		trigger_impact_frame(p["fighter_pos"], 0.068)
		_spawn_shockwave(p["fighter_pos"], 165.0, p["color"], 0.35)
		_spawn_shockwave(p["fighter_pos"], 110.0, Color.WHITE, 0.25)
		spawn_sparks(p["fighter_pos"], p["color"], 30, 350.0)
		stamp_crater(p["fighter_pos"] + Vector2(0, 24), 40.0, 8)
	if p["elapsed"] >= p["duration"]:
		_primal_seq.clear()
		primal_complete.emit()


func _update_weather(dt: float) -> void:
	if _weather_type == "":
		return
	_weather_remaining -= dt
	if _weather_remaining <= 0.0:
		set_weather("")
		return
	for i in range(_weather_particles.size()):
		var pt: Dictionary = _weather_particles[i]
		var p: Vector2 = pt["pos"] + pt["vel"] * dt
		if _weather_type == "sun":
			p.x += sin(_time * 3.0 + pt["phase"]) * 22.0 * dt
		pt["pos"] = p
		if p.x < -90 or p.x > arena_size.x + 90 or p.y < -50 or p.y > arena_size.y + 50:
			_weather_particles[i] = _make_weather_particle(_weather_type, false)


func _update_capture_orbs(dt: float) -> void:
	for i in range(_capture_orbs.size() - 1, -1, -1):
		var orb: Dictionary = _capture_orbs[i]
		orb["elapsed"] += dt
		if orb["phase"] == "flight":
			var u := minf(1.0, orb["elapsed"] / orb["flight_dur"])
			var arc := sin(u * PI) * 110.0
			var p: Vector2 = (orb["a"] as Vector2).lerp(orb["b"], u) - Vector2(0, arc)
			orb["pos"] = p
			var trail: PackedVector2Array = orb["trail"]
			trail.append(p)
			if trail.size() > 10:
				trail.remove_at(0)
			orb["trail"] = trail
			if u >= 1.0:
				orb["phase"] = "wobble"
				orb["elapsed"] = 0.0
				_spawn_shockwave(orb["b"], 62.0, Color("ffbe3b"), 0.25)
				spawn_sparks(orb["b"], Color("ffe066"), 16, 200.0)
				capture_orb_absorbed.emit(orb["id"])
		elif orb["elapsed"] >= orb["wobble_dur"]:
			if orb["caught"]:
				_spawn_shockwave(orb["b"], 75.0, Color("ffe866"), 0.35)
				spawn_sparks(orb["b"], Color("ffe866"), 24, 230.0)
			else:
				_spawn_shockwave(orb["b"], 68.0, Color("ff4d4d"), 0.25)
				spawn_sparks(orb["b"], Color.WHITE, 18, 240.0)
			capture_orb_resolved.emit(orb["id"], orb["caught"])
			_capture_orbs.remove_at(i)


func _update_particles_and_waves(dt: float) -> void:
	for i in range(_particles.size() - 1, -1, -1):
		var p: Dictionary = _particles[i]
		p["pos"] += p["vel"] * dt
		p["vel"] *= pow(0.08, dt)
		p["life"] -= dt
		if p["life"] <= 0.0:
			_particles.remove_at(i)
	for i in range(_shockwaves.size() - 1, -1, -1):
		_shockwaves[i]["elapsed"] += dt
		if _shockwaves[i]["elapsed"] >= _shockwaves[i]["duration"]:
			_shockwaves.remove_at(i)


# ==============================================================================
# DRAW CALLBACKS
# ==============================================================================

func _draw_pending_decals(c: CanvasItem) -> void:
	for d in _pending_decals:
		match d["type"]:
			"crater":
				var pos: Vector2 = d["pos"]
				var r: float = d["radius"]
				c.draw_circle(pos, r * 1.25, Color(0.07, 0.05, 0.04, 0.32))
				c.draw_colored_polygon(d["poly"], Color(0.05, 0.04, 0.03, 0.65))
				var rim: PackedVector2Array = d["poly"]
				rim.append(rim[0])
				c.draw_polyline(rim, Color(0.36, 0.29, 0.22, 0.55), maxf(1.5, r * 0.08), true)
				for line in d["cracks"]:
					c.draw_polyline(line, Color(0.06, 0.04, 0.03, 0.78), maxf(1.2, r * 0.055), true)
			"scorch":
				c.draw_line(d["a"], d["b"], Color(0.06, 0.04, 0.03, d["alpha"]), d["width"], true)
			"claw":
				var pos: Vector2 = d["pos"]
				var dir := Vector2.RIGHT.rotated(d["angle"])
				var perp := dir.orthogonal()
				var claws: int = d["claws"]
				var half_len: float = d["length"] * 0.5
				for i in range(claws):
					var off := (float(i) - float(claws - 1) * 0.5) * 7.0
					c.draw_line(pos + perp * off - dir * half_len, pos + perp * off + dir * half_len, Color(0.07, 0.05, 0.03, 0.65), 2.4, true)
	_pending_decals.clear()


func _draw_telegraphs(c: CanvasItem) -> void:
	for t in _telegraphs:
		if t["erupting"]:
			continue
		var p := clampf(t["elapsed"] / t["delay"], 0.0, 1.0)
		var col: Color = t["color"]
		c.draw_set_transform(t["pos"], 0.0, Vector2(1.0, 0.78))
		c.draw_circle(Vector2.ZERO, t["radius"] * p, Color(col.r, col.g, col.b, 0.16 + p * 0.28))
		c.draw_arc(Vector2.ZERO, t["radius"], 0.0, TAU, 36, Color(col.r, col.g, col.b, 0.8), 2.8, true)
	c.draw_set_transform(Vector2.ZERO)


func _draw_additive_vfx(c: CanvasItem) -> void:
	# 1. Beams
	for b in _beams:
		var life: float = b["elapsed"] / b["duration"]
		var sc := life / 0.12 if life < 0.12 else ((1.0 - life) / 0.22 if life > 0.78 else 1.0)
		var flutter := 1.0 + sin(_time * 58.0 + float(b["id"])) * 0.11
		var w: float = maxf(1.0, b["width"] * sc * flutter)
		var p1: Vector2 = b["a"]
		var p2: Vector2 = b["render_b"]
		var col_o: Color = b["color_outer"]
		var col_m: Color = b["color_mid"]
		c.draw_line(p1, p2, Color(col_o.r, col_o.g, col_o.b, 0.45 * sc), w * 1.95, true)
		c.draw_line(p1, p2, Color(col_m.r, col_m.g, col_m.b, 0.85 * sc), w * 1.1, true)
		c.draw_line(p1, p2, Color(1, 1, 1, sc), w * 0.45, true)
		_draw_flare_orb(c, p1, w * 1.0, col_m, sc)
		if b["clash_id"] == -1:
			_draw_flare_orb(c, p2, w * 1.2, col_o, sc)

	# 2. Beam clashes (demo mode only; real clashes are drawn by ArenaView from BattleSim)
	for cl in _clashes:
		var ba := _find_beam(cl["beam_a_id"])
		var bb := _find_beam(cl["beam_b_id"])
		if ba.is_empty() or bb.is_empty():
			continue
		var pulse := 1.0 + sin(_time * 48.0) * 0.16
		var r: float = (ba["width"] + bb["width"]) * 0.75 * pulse
		_draw_flare_orb(c, cl["pos"], r * 1.75, ba["color_outer"], 0.95)
		_draw_flare_orb(c, cl["pos"], r * 1.25, bb["color_mid"], 0.95)
		var ang := ((bb["a"] as Vector2) - (ba["a"] as Vector2)).angle()
		c.draw_set_transform(cl["pos"], ang, Vector2(0.35, 1.45))
		c.draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, Color(1, 1, 1, 0.85), 3.0, true)
		c.draw_set_transform(Vector2.ZERO)

	# 3. Crescent melee slashes
	for s in _slashes:
		var t: float = s["elapsed"] / s["duration"]
		var alpha := 1.0 - pow(t, 1.8)
		var dir := -1.0 if s["reverse"] else 1.0
		var half: float = s["arc_span"] * 0.5
		var start_a: float = s["angle"] - half * dir
		var end_a: float = s["angle"] + half * dir
		var sweep_end := lerpf(start_a, end_a, minf(1.0, t * 2.4))
		_draw_crescent(c, s["pos"], s["radius"], s["radius"] * 0.44, start_a, sweep_end, s["color_outer"], 0.72 * alpha)
		_draw_crescent(c, s["pos"], s["radius"], s["radius"] * 0.2, start_a, sweep_end, Color.WHITE, alpha)

	# 4. Hexagonal guard shields
	for sh in _shields:
		var life: float = sh["elapsed"] / sh["duration"]
		var alpha := (1.0 - life) / 0.25 if life > 0.75 else minf(1.0, life / 0.12)
		var col: Color = sh["color"]
		var flash: float = sh["hit_flash"]
		var r: float = sh["radius"]
		c.draw_set_transform(sh["pos"], sh["angle"])
		c.draw_arc(Vector2.ZERO, r, -PI * 0.42, PI * 0.42, 24, Color(1, 1, 1, (0.85 + flash * 0.15) * alpha), 3.0 + flash * 2.5, true)
		var hex_col := Color.WHITE if flash > 0.2 else col
		hex_col.a = (0.65 + flash * 0.35) * alpha
		for row in range(-3, 4):
			var cy := float(row) * 12.0
			var cx := sqrt(maxf(0.0, r * r - cy * cy)) - 9.0
			if cx > 4.0:
				_draw_hex(c, Vector2(cx, cy), 6.5, hex_col, 1.3)
				if cx > 18.0:
					_draw_hex(c, Vector2(cx - 11.0, cy + 6.0), 6.5, Color(hex_col.r, hex_col.g, hex_col.b, hex_col.a * 0.55), 1.1)
		c.draw_set_transform(Vector2.ZERO)

	# 5. Telegraph eruption pillars
	for t in _telegraphs:
		if not t["erupting"]:
			continue
		var p: float = t["erupt_elapsed"] / t["erupt_duration"]
		var alpha := 1.0 - p
		var w: float = t["radius"] * (1.05 - p * 0.4)
		var h: float = t["radius"] * (0.8 if t["kind"] == "quake" else 3.0)
		var col: Color = t["color"]
		c.draw_set_transform(t["pos"] + Vector2(0, -h * 0.45), 0.0, Vector2(w * 0.011, h * 0.011))
		c.draw_circle(Vector2.ZERO, 50.0, Color(col.r, col.g, col.b, alpha * 0.75))
		c.draw_circle(Vector2.ZERO, 26.0, Color(1, 1, 1, alpha * 0.9))
		c.draw_set_transform(Vector2.ZERO)

	# 6. Capture orbs
	for orb in _capture_orbs:
		if orb["phase"] == "flight" and (orb["trail"] as PackedVector2Array).size() > 1:
			c.draw_polyline(orb["trail"], Color(1.0, 0.75, 0.23, 0.65), 4.5, true)
		var p: Vector2 = orb["pos"] if orb["phase"] == "flight" else orb["b"]
		if orb["phase"] == "wobble":
			p.x += sin(orb["elapsed"] * PI * 3.3) * 5.0
		_draw_flare_orb(c, p, 18.0, Color("ff9900"), 0.95)
		c.draw_circle(p, 8.5, Color("fff0b8"))

	# 7. Shockwaves and sparks
	for w in _shockwaves:
		var t: float = w["elapsed"] / w["duration"]
		var rad: float = w["max_r"] * (1.0 - pow(1.0 - t, 3.0))
		var col: Color = w["color"]
		c.draw_arc(w["pos"], rad, 0.0, TAU, 32, Color(col.r, col.g, col.b, 1.0 - t), maxf(1.2, (1.0 - t) * 5.0), true)
	for pt in _particles:
		var col: Color = pt["color"]
		var a := clampf(pt["life"] / pt["max_life"], 0.0, 1.0)
		col.a = a
		var sz: float = maxf(2.0, roundf(float(pt["size"]) * 1.4))
		var pp := Vector2(roundf(pt["pos"].x), roundf(pt["pos"].y))
		c.draw_rect(Rect2(pp - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), col)
		c.draw_rect(Rect2(pp - Vector2(sz, sz) * 0.25, Vector2(sz * 0.5, sz * 0.5)), Color(1, 1, 1, a * 0.85))


func _draw_primal_overlay(c: CanvasItem) -> void:
	if _primal_seq.is_empty():
		return
	var p := _primal_seq
	var ratio: float = p["elapsed"] / p["duration"]
	var dim := (ratio / 0.15) * 0.62 if ratio < 0.15 else (0.62 if ratio < 0.72 else maxf(0.0, (1.0 - ratio) / 0.28) * 0.62)
	c.draw_rect(Rect2(Vector2(-300, -300), Vector2(arena_size) + Vector2(600, 600)), Color(0.02, 0.015, 0.05, dim))
	var col: Color = p["color"]
	var t_pos: Vector2 = p["trainer_pos"]
	var f_pos: Vector2 = p["fighter_pos"]
	if ratio < 0.72:
		var flow := minf(1.0, ratio / 0.45)
		var mid := (t_pos + f_pos) * 0.5
		for r in p["ribbons"]:
			var ctrl: Vector2 = mid + r["offset"] + Vector2(sin(_time * 8.0 + r["phase"]) * 22.0, cos(_time * 7.0 + r["phase"]) * 18.0)
			var pts := PackedVector2Array()
			for step in range(19):
				var u := (float(step) / 18.0) * flow
				pts.append(t_pos.bezier_interpolate(ctrl, ctrl, f_pos, u))
			if pts.size() > 1:
				c.draw_polyline(pts, Color(col.r, col.g, col.b, 0.55 * flow), r["width"] * 2.2, true)
				c.draw_polyline(pts, Color(1, 1, 1, 0.92 * flow), r["width"] * 0.75, true)
	if ratio >= 0.3 and ratio <= 0.85:
		var phase := (ratio - 0.3) / 0.42 if ratio < 0.72 else 1.0 - (ratio - 0.72) / 0.13
		var orb_r := 18.0 + phase * 58.0
		_draw_flare_orb(c, f_pos, orb_r * 1.5, col, phase)
		c.draw_set_transform(f_pos, _time * 4.5)
		_draw_hex(c, Vector2.ZERO, orb_r * 0.95, Color(1, 1, 1, phase * 0.9), 2.5)
		c.draw_set_transform(f_pos, -_time * 4.5)
		_draw_hex(c, Vector2.ZERO, orb_r * 1.2, Color(col.r, col.g, col.b, phase * 0.9), 2.5)
		c.draw_set_transform(Vector2.ZERO)


func _draw_weather(c: CanvasItem) -> void:
	if _weather_type == "":
		return
	var fade := minf(1.0, _weather_remaining / 1.5)
	var rect := Rect2(Vector2.ZERO, Vector2(arena_size))
	match _weather_type:
		"sun":
			c.draw_rect(rect, Color(1.0, 0.58, 0.12, 0.10 * fade))
			for pt in _weather_particles:
				var sz: float = roundf(float(pt["size"]) * 1.5)
				var p: Vector2 = pt["pos"].round()
				c.draw_rect(Rect2(p - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), Color(1.0, 0.78, 0.28, 0.72 * fade))
				c.draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), Color(1.0, 0.98, 0.82, 0.9 * fade))
		"rain":
			c.draw_rect(rect, Color(0.08, 0.19, 0.36, 0.14 * fade))
			for pt in _weather_particles:
				var p: Vector2 = pt["pos"].round()
				c.draw_line(p, p + Vector2(-5.0, pt["len"]), Color(0.58, 0.84, 1.0, 0.62 * fade), 2.0, false)
		"sand":
			c.draw_rect(rect, Color(0.62, 0.44, 0.18, 0.16 * fade))
			for pt in _weather_particles:
				var p: Vector2 = pt["pos"].round()
				var sz: float = roundf(float(pt["size"]))
				c.draw_rect(Rect2(p, Vector2(sz * 3.0, sz)), Color(0.92, 0.76, 0.44, 0.68 * fade))
				c.draw_rect(Rect2(p + Vector2(sz, 0), Vector2(sz, sz)), Color(1.0, 0.92, 0.72, 0.75 * fade))
		"wind":
			c.draw_rect(rect, Color(0.12, 0.42, 0.32, 0.09 * fade))
			for pt in _weather_particles:
				var p: Vector2 = pt["pos"].round()
				var ln: float = float(pt["len"])
				c.draw_line(p, p + Vector2(ln, -ln * 0.18), Color(0.45, 0.96, 0.74, 0.55 * fade), 2.5, false)
				c.draw_line(p + Vector2(4, -1), p + Vector2(ln * 0.7, -ln * 0.12), Color(0.92, 1.0, 0.96, 0.75 * fade), 1.5, false)
		"fog":
			c.draw_rect(rect, Color(0.14, 0.12, 0.24, 0.18 * fade))
			for pt in _weather_particles:
				var p: Vector2 = pt["pos"].round()
				var w: float = float(pt["len"])
				c.draw_rect(Rect2(p, Vector2(w, 12.0)), Color(0.76, 0.74, 0.92, 0.14 * fade))
		"ash":
			c.draw_rect(rect, Color(0.42, 0.3, 0.2, 0.15 * fade))
			for pt in _weather_particles:
				var p: Vector2 = pt["pos"].round()
				c.draw_rect(Rect2(p, Vector2(pt["size"] * 2.2, pt["size"])), Color(0.85, 0.72, 0.58, 0.55 * fade))
		"hail":
			c.draw_rect(rect, Color(0.68, 0.88, 1.0, 0.11 * fade))
			for pt in _weather_particles:
				var p: Vector2 = pt["pos"].round()
				var sz: float = roundf(float(pt["size"]) * 1.4)
				c.draw_rect(Rect2(p - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), Color(0.55, 0.85, 1.0, 0.88 * fade))
				c.draw_rect(Rect2(p - Vector2(sz, sz) * 0.25, Vector2(sz * 0.5, sz * 0.5)), Color(1.0, 1.0, 1.0, 0.95 * fade))


# ==============================================================================
# PRIVATE HELPERS
# ==============================================================================

func _draw_flare_orb(c: CanvasItem, pos: Vector2, r: float, col: Color, alpha: float) -> void:
	c.draw_circle(pos, r, Color(col.r, col.g, col.b, 0.28 * alpha))
	c.draw_circle(pos, r * 0.62, Color(col.r, col.g, col.b, 0.65 * alpha))
	c.draw_circle(pos, r * 0.32, Color(1, 1, 1, alpha))


func _draw_crescent(c: CanvasItem, center: Vector2, radius: float, thickness: float, start_a: float, end_a: float, col: Color, alpha: float) -> void:
	var steps := 16
	var pts := PackedVector2Array()
	for i in range(steps + 1):
		var ang := lerpf(start_a, end_a, float(i) / float(steps))
		pts.append(center + Vector2(cos(ang), sin(ang)) * radius)
	for i in range(steps, -1, -1):
		var u := float(i) / float(steps)
		var ang := lerpf(start_a, end_a, u)
		var r := maxf(2.0, radius - thickness * sin(u * PI))
		pts.append(center + Vector2(cos(ang), sin(ang)) * r)
	if absf(end_a - start_a) < 0.02:
		return
	c.draw_colored_polygon(pts, Color(col.r, col.g, col.b, alpha))


func _draw_hex(c: CanvasItem, center: Vector2, size: float, col: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for i in range(7):
		var a := (PI / 3.0) * float(i % 6)
		pts.append(center + Vector2(cos(a), sin(a)) * size)
	c.draw_polyline(pts, col, width, true)


func _spawn_shockwave(pos: Vector2, max_r: float, col: Color, dur: float) -> void:
	_shockwaves.append({"pos": pos, "max_r": max_r, "color": col, "elapsed": 0.0, "duration": dur})


func _make_weather_particle(type: String, random_y: bool) -> Dictionary:
	var x := randf_range(-60.0, float(arena_size.x) + 60.0)
	var y := randf_range(0.0, float(arena_size.y)) if random_y else (float(arena_size.y) + 12.0 if type == "sun" else (randf_range(0.0, float(arena_size.y)) if type in ["sand", "wind", "fog"] else -24.0))
	if not random_y and type in ["sand", "ash"]:
		x = float(arena_size.x) + 40.0
	elif not random_y and type in ["wind", "fog"]:
		x = -60.0
	match type:
		"rain":
			return {"pos": Vector2(x, y), "vel": Vector2(-150.0, randf_range(580.0, 740.0)), "len": randf_range(14.0, 24.0)}
		"sun":
			return {"pos": Vector2(x, y), "vel": Vector2(randf_range(-20.0, 20.0), randf_range(-105.0, -50.0)), "size": randf_range(2.0, 3.8), "phase": randf() * TAU}
		"sand":
			return {"pos": Vector2(x, y), "vel": Vector2(randf_range(-560.0, -380.0), randf_range(35.0, 95.0)), "size": randf_range(2.0, 4.0)}
		"wind":
			return {"pos": Vector2(x, y), "vel": Vector2(randf_range(420.0, 620.0), randf_range(-90.0, -40.0)), "len": randf_range(28.0, 56.0)}
		"fog":
			return {"pos": Vector2(x, y), "vel": Vector2(randf_range(28.0, 55.0), 0.0), "len": randf_range(90.0, 180.0)}
		"ash":
			return {"pos": Vector2(x, y), "vel": Vector2(randf_range(-460.0, -320.0), randf_range(55.0, 100.0)), "size": randf_range(2.0, 4.0)}
		_:
			return {"pos": Vector2(x, y), "vel": Vector2(-95.0, randf_range(350.0, 480.0)), "size": randf_range(3.0, 5.5)}


func _find_beam(id: int) -> Dictionary:
	for b in _beams:
		if b["id"] == id:
			return b
	return {}


func _next_id() -> int:
	var v := _id_counter
	_id_counter += 1
	return v


## Each layer owns its own _draw() and material.
class _DrawProxy extends Node2D:
	var _cb: Callable

	func _init(callback: Callable) -> void:
		_cb = callback

	func _draw() -> void:
		_cb.call(self)
