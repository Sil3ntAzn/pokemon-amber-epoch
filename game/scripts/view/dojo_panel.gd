extends PanelContainer
## Training Dojo controls and readouts, drawn over the battle screen (adv_battle.gd adds it when info.dojo is set).
## The Dojo fights with copies of your team, so nothing here touches the save. Keys: F1 Still, F2 Repeat, F3 Fight,
## F5 reset HP and cooldowns, F6 zero cooldowns. Timing numbers come from combat.json "dojo".

var sim: BattleSim
var adv: Node
var D: Dictionary
var moves: Array = []        # the dummy's move dicts (for Repeat)
var move_i := 0
var interval_i := 1
var auto_heal := true

var log: Array = []          # [time, damage] for the rolling DPS
var combo := 0
var combo_hits := 0
var last_hit := 0
var peak := 0.0
var idle := 0.0

var streak := 0
var brace_on := false
var brace_ms := 0.0
var catch_ms := -1.0
var last_whiff := -10.0
var last_open_hit := -10.0

var mode_btns := {}
var rep_box: HBoxContainer
var move_btn: Button
var int_btn: Button
var zcd_btn: Button
var heal_btn: Button
var dps_lbl: Label
var combo_lbl: Label
var guard_lbl: Label
var streak_lbl: Label
var meter: Control
var body_box: VBoxContainer
var fold_btn: Button
var folded := false
var dragging := false
var drag_offset := Vector2.ZERO


func setup(s: BattleSim, a: Node) -> void:
	sim = s
	adv = a
	D = DB.COMBAT.dojo
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.055, 0.068, 0.105, 0.88)
	st.border_color = Color("#e8ad44")
	st.set_border_width_all(2)
	st.set_corner_radius_all(11)
	st.set_content_margin_all(9)
	add_theme_stylebox_override("panel", st)
	position = Vector2(478, 86)   # Top-center: never blocks your Pokémon or the target dummy!
	custom_minimum_size = Vector2(324, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)
	var hdr := HBoxContainer.new()
	hdr.mouse_default_cursor_shape = Control.CURSOR_MOVE
	hdr.gui_input.connect(_on_hdr_input)
	v.add_child(hdr)
	var t := _lbl("⣿ TRAINING DOJO  (drag)", 14, Color("ffd54f"))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.mouse_filter = Control.MOUSE_FILTER_PASS
	hdr.add_child(t)
	fold_btn = _btn("▾ Hide", Color(0.14, 0.18, 0.28), _toggle_fold)
	hdr.add_child(fold_btn)
	hdr.add_child(_btn("Leave", Color(0.32, 0.12, 0.14), func(): sim.fled = true))
	body_box = VBoxContainer.new()
	body_box.add_theme_constant_override("separation", 6)
	v.add_child(body_box)
	var row := HBoxContainer.new()
	body_box.add_child(row)
	for m in [["still", "Still [F1]"], ["repeat", "Repeat [F2]"], ["fight", "Fight [F3]"]]:
		var b := _btn(m[1], Color(0.14, 0.16, 0.22), func(): set_mode(m[0]))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
		mode_btns[m[0]] = b
	rep_box = HBoxContainer.new()
	body_box.add_child(rep_box)
	move_btn = _btn("", Color(0.14, 0.2, 0.26), _next_move)
	move_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rep_box.add_child(move_btn)
	int_btn = _btn("", Color(0.14, 0.2, 0.26), _next_interval)
	rep_box.add_child(int_btn)
	body_box.add_child(_btn("Reset HP and cooldowns [F5]", Color("244a34"), reset))
	var tr := HBoxContainer.new()
	body_box.add_child(tr)
	zcd_btn = _btn("", Color(0.14, 0.16, 0.22), func():
		sim.dojo_zero_cd = not sim.dojo_zero_cd
		_labels())
	zcd_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tr.add_child(zcd_btn)
	heal_btn = _btn("", Color(0.14, 0.16, 0.22), func():
		auto_heal = not auto_heal
		_labels())
	heal_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tr.add_child(heal_btn)
	body_box.add_child(HSeparator.new())
	dps_lbl = _lbl("", 14, Color("ffe082"))
	body_box.add_child(dps_lbl)
	combo_lbl = _lbl("", 12, Color(0.84, 0.87, 0.92))
	body_box.add_child(combo_lbl)
	body_box.add_child(HSeparator.new())
	var gh := HBoxContainer.new()
	body_box.add_child(gh)
	var gt := _lbl("BRACE TIMING (%d ms)" % _window_ms(), 11, Color(0.65, 0.7, 0.78))
	gt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gh.add_child(gt)
	streak_lbl = _lbl("", 11, Color("69f0ae"))
	gh.add_child(streak_lbl)
	meter = Control.new()
	meter.custom_minimum_size = Vector2(0, 18)
	meter.draw.connect(_draw_meter)
	body_box.add_child(meter)
	guard_lbl = _lbl("Brace with G (or E) just before a hit lands.", 12, Color("80deea"))
	guard_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guard_lbl.custom_minimum_size = Vector2(300, 0)
	body_box.add_child(guard_lbl)
	var dm := _dummy()
	if dm:
		for k in ["basic", "coverage", "signature"]:
			var mv: Dictionary = dm.get(k)
			if not mv.is_empty() and not mv in moves:
				moves.append(mv)
	set_mode("still")


func _toggle_fold() -> void:
	folded = not folded
	body_box.visible = not folded
	fold_btn.text = "▸ Show" if folded else "▾ Hide"
	reset_size()


func _on_hdr_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			dragging = true
			drag_offset = get_global_mouse_position() - global_position
		else:
			dragging = false
		accept_event()


func _input(e: InputEvent) -> void:
	if not dragging:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
		dragging = false
		return
	if e is InputEventMouseMotion:
		var target := get_global_mouse_position() - drag_offset
		var max_x := maxf(8.0, 1272.0 - size.x)
		var max_y := maxf(8.0, 640.0 - size.y)
		position = Vector2(clampf(target.x, 8.0, max_x), clampf(target.y, 8.0, max_y))


func _window_ms() -> int:
	return int(float(DB.COMBAT.manual.brace_time) * 1000.0)


func _dummy() -> BattleUnit:
	return sim.side[1][0] if sim.side[1].size() > 0 else null


func _lead() -> BattleUnit:
	var us := sim.alive_units(0)
	return us[0] if us.size() > 0 else null


func set_mode(m: String) -> void:
	sim.dojo = m
	if m == "repeat":
		sim._dojo_timer = 0.6
	rep_box.visible = m == "repeat"
	for k in mode_btns:
		mode_btns[k].modulate = Color("ffd54f") if k == m else Color(0.76, 0.8, 0.88)
	_labels()


func _next_move() -> void:
	if moves.is_empty():
		return
	move_i = (move_i + 1) % moves.size()
	sim._dojo_timer = 0.5
	_labels()


func _next_interval() -> void:
	interval_i = (interval_i + 1) % D.intervals.size()
	_labels()


func _labels() -> void:
	if not moves.is_empty():
		sim.dojo_move = moves[move_i]
		move_btn.text = "Move: %s" % String(moves[move_i].name)
	sim.dojo_interval = float(D.intervals[interval_i])
	int_btn.text = "Every %.1f s" % sim.dojo_interval
	zcd_btn.text = "Zero cooldowns [F6]: %s" % ("ON" if sim.dojo_zero_cd else "off")
	zcd_btn.modulate = Color("69f0ae") if sim.dojo_zero_cd else Color.WHITE
	heal_btn.text = "Auto-heal dummy: %s" % ("ON" if auto_heal else "off")
	heal_btn.modulate = Color("69f0ae") if auto_heal else Color(0.75, 0.78, 0.85)
	streak_lbl.text = "Streak %d" % streak


## F5: everyone back to full HP, no cooldowns, no statuses or stat changes; readouts cleared.
func reset() -> void:
	for s in 2:
		for u in sim.side[s]:
			u.hp = u.max_hp
			u.statuses = {}
			u.stages = {"atk": 0, "def": 0, "spd": 0}
			u.dodge_cd = 0.0
			u.brace_cd = 0.0
			u.cd = 0.0
			u.boost_uses = 0
	log.clear()
	combo = 0
	combo_hits = 0
	last_hit = 0
	peak = 0.0
	streak = 0
	catch_ms = -1.0
	brace_on = false
	guard_lbl.text = "Reset. Brace with G (or E) just before a hit lands."
	guard_lbl.add_theme_color_override("font_color", Color("80deea"))
	_labels()
	Sfx.play("buff")


func _process(dt: float) -> void:
	if sim == null:
		return
	while not log.is_empty() and sim.t - float(log[0][0]) > float(D.dps_window):
		log.pop_front()
	var sum := 0.0
	for l in log:
		sum += float(l[1])
	var dps := 0.0
	if not log.is_empty():
		dps = sum / clampf(sim.t - float(log[0][0]), 0.6, float(D.dps_window))
		peak = maxf(peak, dps)
	idle += dt
	if idle >= float(D.combo_timeout):
		combo = 0
		combo_hits = 0
		var dm := _dummy()
		if auto_heal and dm and dm.hp < dm.max_hp:
			dm.hp = dm.max_hp
	dps_lbl.text = "DPS (%ds): %.1f   ·   best %.1f" % [int(D.dps_window), dps, peak]
	combo_lbl.text = "Combo: %d (%d hits)   ·   last hit %d" % [combo, combo_hits, last_hit]
	if brace_on:
		brace_ms = minf(float(_window_ms()), brace_ms + dt * 1000.0 * (adv.view.speed if adv and adv.view else 1.0))
	meter.queue_redraw()


func on_event(e: Dictionary) -> void:
	var u: BattleUnit = e.get("unit")
	match e.e:
		"hit":
			if u == null:
				return
			if u.s == 1:
				var a := int(e.amount)
				log.append([sim.t, a])
				combo += a
				combo_hits += 1
				last_hit = a
				idle = 0.0
			elif u == _lead() and not e.get("guarded", false) and e.get("cause", "move") == "move":
				last_open_hit = sim.t
				var early := (sim.t - last_whiff) * 1000.0
				if early > 0.0 and early <= float(D.early_ms):
					_say("Too early: the brace ended %d ms before the hit." % int(early), Color("ff8a65"))
		"guard_up":
			if u and u.s == 0 and e.get("brace", false):
				brace_on = true
				brace_ms = 0.0
				catch_ms = -1.0
				var late := (sim.t - last_open_hit) * 1000.0
				if late > 0.0 and late <= float(D.late_ms):
					_say("Too late: braced %d ms after the hit." % int(late), Color("ffab40"))
				else:
					_say("Bracing...", Color("38e8ff"))
		"brace_timing":
			if u and u.s == 0:
				var ms := float(e.ms)
				catch_ms = ms
				streak += 1
				var grade := "PERFECT" if ms <= float(D.perfect_ms) else ("GOOD" if ms <= float(D.good_ms) else "LATE")
				var col := Color("69f0ae") if grade == "PERFECT" else (Color("38e8ff") if grade == "GOOD" else Color("ffd54f"))
				_say("%s brace: hit caught %d ms in%s" % [grade, int(ms), " (cooldown refunded)" if sim.manual else ""], col)
				_labels()
		"brace_end":
			if u and u.s == 0:
				brace_on = false
				if not e.caught:
					streak = 0
					last_whiff = sim.t
					_say("Brace missed: nothing hit it (%.1f s cooldown)." % float(DB.COMBAT.manual.brace_miss_cooldown if sim.manual else DB.COMBAT.manual.brace_auto_cooldown), Color("ff6b6b"))
					_labels()
		"dojo_reset":
			if u:
				_say("Dummy reset." if u.s == 1 else "%s got back up." % u.name, Color("80deea"))


func _say(t: String, col: Color) -> void:
	guard_lbl.text = t
	guard_lbl.add_theme_color_override("font_color", col)


## Brace window bar: green = perfect, blue = good, amber = late; gold notch where the hit was caught.
func _draw_meter() -> void:
	var w := meter.size.x
	var h := meter.size.y
	var win := float(_window_ms())
	var pw := w * float(D.perfect_ms) / win
	var gw := w * (float(D.good_ms) - float(D.perfect_ms)) / win
	meter.draw_rect(Rect2(0, 0, pw, h), Color(0.18, 0.55, 0.34, 0.45))
	meter.draw_rect(Rect2(pw, 0, gw, h), Color(0.15, 0.42, 0.55, 0.38))
	meter.draw_rect(Rect2(pw + gw, 0, w - pw - gw, h), Color(0.55, 0.4, 0.14, 0.38))
	meter.draw_rect(Rect2(0, 3, w * clampf(brace_ms / win, 0.0, 1.0), h - 6), Color("38e8ff") if brace_on else Color(0.7, 0.75, 0.82, 0.45))
	if catch_ms >= 0.0:
		var x := w * clampf(catch_ms / win, 0.0, 1.0)
		meter.draw_line(Vector2(x, 0), Vector2(x, h), Color("ffe033"), 3.0)
	meter.draw_rect(Rect2(0, 0, w, h), Color(0.35, 0.4, 0.48), false, 1.5)


func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	match e.keycode:
		KEY_F1: set_mode("still")
		KEY_F2: set_mode("repeat")
		KEY_F3: set_mode("fight")
		KEY_F5: reset()
		KEY_F6:
			sim.dojo_zero_cd = not sim.dojo_zero_cd
			_labels()
		_: return
	get_viewport().set_input_as_handled()


func _lbl(t: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l


func _btn(t: String, bg: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 28)
	b.add_theme_font_size_override("font_size", 11)
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = bg.lightened(0.3)
	st.set_border_width_all(1)
	st.set_corner_radius_all(5)
	b.add_theme_stylebox_override("normal", st)
	b.pressed.connect(cb)
	return b
