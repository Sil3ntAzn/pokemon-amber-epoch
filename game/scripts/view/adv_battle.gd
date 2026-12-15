extends Control
## Adventure battle screen (docs/ART_AND_MECHANICS.md "Battle presentation"): the fight happens on the real
## overworld map, with a HUD per side (portrait, NAME, type/status pills, HP bar, 6 party charms, trainer),
## a timer pill, battle styles (1-5) and Trainer Calls along the bottom.
## Keys: 1-5 styles · G Guard up · B Fall back · I item · S switch · H Hold Back · T/Space throw/timing · C charm · R run

signal finished(result: Dictionary)
const DojoPanelScript := preload("res://scripts/view/dojo_panel.gd")
var dojo_panel: PanelContainer = null

const ArenaView := preload("res://scripts/view/arena_view.gd")
const WorldView := preload("res://scripts/view/world.gd")
const SCALE := 1.6
var view: Node2D
var ground: Node2D
var ground_base := Transform2D.IDENTITY   # the map floor before the battle camera
var sim: BattleSim
var gs: GameState
var info := {}
var btns := {}
var style_btns := {}
var hud: Array = []
var timer_lbl: Label
var tip_label: Label
var tips: Array = []
var charm_ids: Array = []
var charm_i := 0
var done := false
var switch_menu: Control
var picker_mode := ""          # "", "faint", "switch"
var picker_t := 0.0
var reveal_t := 0.0
var swap_idx := 0
var dock: Control
var pause_panel: Control
var battle_paused := false
var no_catch_reason := ""
var no_catch_banner_shown := false


class Hud:
	extends Control
	var b                       # the adv_battle screen
	var s := 0
	var lag := {}               # uid -> HP share still shown by the draining trail (like the reference video)
	var dt := 0.016
	func _process(d: float) -> void:
		dt = d
		queue_redraw()
	func _hp_bar(u: BattleUnit, r: Rect2) -> void:
		# HP drops at once; a white trail holds for 0.35 s, then eases down over 0.45 s. Heals pull the trail up with it.
		var f := clampf(float(maxi(0, u.hp)) / maxf(1, u.max_hp), 0, 1)
		var L: Dictionary = lag.get(u.uid, {"shown": f, "from": f, "target": f, "t": 9.0})
		if f < float(L.target) - 0.0001:
			L.from = L.shown
			L.target = f
			L.t = 0.0
		elif f > float(L.shown):
			L.shown = f
			L.from = f
			L.target = f
		L.t = float(L.t) + dt
		var k := clampf((float(L.t) - 0.35) / 0.45, 0.0, 1.0)
		L.shown = lerpf(float(L.from), float(L.target), 1.0 - pow(1.0 - k, 3.0))
		lag[u.uid] = L
		var lf: float = L.shown
		draw_rect(r.grow(1), Color(0.08, 0.09, 0.12, 0.95))
		draw_rect(Rect2(r.position, Vector2(r.size.x * lf, r.size.y)), Color(0.98, 0.95, 0.88, 0.95))
		var hc := Color("#2ecc71") if f > 0.5 else (Color("#f1c40f") if f > 0.22 else Color("#e74c3c"))
		var danger := f > 0.0 and f <= 0.22
		if danger:   # low HP: the bar beats like a heart
			hc = hc.lerp(Color("#ff8a80"), 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 7.0))
		draw_rect(Rect2(r.position, Vector2(r.size.x * f, r.size.y)), hc)
		draw_rect(Rect2(r.position, Vector2(r.size.x * f, r.size.y * 0.35)), Color(1, 1, 1, 0.25))
		if r.size.y >= 9:
			var ht := "%d / %d" % [maxi(0, u.hp), u.max_hp]
			var hf: Font = Data.font_body
			var hs := int(clampf(r.size.y + 2, 10, 13))
			var hx := r.position.x + (r.size.x - hf.get_string_size(ht, HORIZONTAL_ALIGNMENT_LEFT, -1, hs).x) / 2.0
			draw_string_outline(hf, Vector2(hx, r.position.y + r.size.y - 1), ht, HORIZONTAL_ALIGNMENT_LEFT, -1, hs, 3, Color(0.03, 0.03, 0.05))
			draw_string(hf, Vector2(hx, r.position.y + r.size.y - 1), ht, HORIZONTAL_ALIGNMENT_LEFT, -1, hs, Color.WHITE)
		if danger:
			draw_rect(r.grow(2), Color(1, 0.3, 0.25, 0.35 + 0.35 * sin(Time.get_ticks_msec() / 1000.0 * 7.0)), false, 2.0)
	func _draw_status_badge(center: Vector2, sid: String) -> void:
		var sd: Dictionary = DB.COMBAT.statuses.get(sid, {})
		var scol := Color(String(sd.get("color", "#ffd54f")))
		var pulse := 0.85 + 0.15 * sin(Time.get_ticks_msec() / 1000.0 * 6.0)
		draw_circle(center, 12.5, Color(0.05, 0.06, 0.11, 0.95))
		draw_circle(center, 10.5, scol.darkened(0.18))
		draw_arc(center, 11.2, 0, TAU, 24, Color(1, 1, 1, 0.85 * pulse), 1.6)
		match sid:
			"burn":
				var fl := PackedVector2Array([
					center + Vector2(0, -7), center + Vector2(5, 0), center + Vector2(3, 6),
					center + Vector2(0, 4), center + Vector2(-3, 6), center + Vector2(-5, 0)
				])
				draw_colored_polygon(fl, Color("#fff3a0"))
			"shock":
				var bolt := PackedVector2Array([
					center + Vector2(2, -7), center + Vector2(-4, 0), center + Vector2(0, 0),
					center + Vector2(-2, 7), center + Vector2(4, 0), center + Vector2(0, 0)
				])
				draw_colored_polygon(bolt, Color("#fffde0"))
			"sleep":
				draw_string(Data.font_display, center + Vector2(-5, 4), "Z", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
			"poison":
				draw_circle(center + Vector2(-3, -2), 3.0, Color("#f4d0ff"))
				draw_circle(center + Vector2(3.5, 0), 2.5, Color("#f4d0ff"))
				draw_circle(center + Vector2(-0.5, 4), 2.2, Color("#f4d0ff"))
			"root":
				draw_line(center + Vector2(0, 6), center + Vector2(0, -5), Color("#eaffd0"), 2.0)
				draw_line(center + Vector2(0, 1), center + Vector2(-5, -3), Color("#eaffd0"), 1.8)
				draw_line(center + Vector2(0, 1), center + Vector2(5, -3), Color("#eaffd0"), 1.8)
			"freeze":
				for a in [0.0, PI / 3.0, 2.0 * PI / 3.0]:
					var dv := Vector2(cos(a), sin(a)) * 6.5
					draw_line(center - dv, center + dv, Color("#ffffff"), 1.8)
			"daze":
				var star := PackedVector2Array()
				for i in 10:
					var ang := -PI / 2.0 + float(i) * PI / 5.0
					var rr := 6.5 if i % 2 == 0 else 2.8
					star.append(center + Vector2(cos(ang), sin(ang)) * rr)
				draw_colored_polygon(star, Color("#fff2fa"))
			_:
				draw_line(center + Vector2(0, -5.5), center + Vector2(0, 1.5), Color.WHITE, 2.2)
				draw_circle(center + Vector2(0, 5), 1.5, Color.WHITE)
	func _portrait(u: BattleUnit, r: Rect2, col: Color) -> void:
		draw_rect(r, Color(0, 0, 0, 0.5))
		var tex := Data.sheet(Data.sprite_key(u), "idle", Data.variant_of(u))
		var cell := float(tex.get_height())
		draw_texture_rect_region(tex, r.grow(-3), Rect2(0, 0, cell, cell), Color(1, 0.55, 0.55) if u.hurt > 0 else Color.WHITE)
		if u.hp <= 0:
			draw_rect(r, Color(0, 0, 0, 0.55))
		draw_rect(r, Color.WHITE if u.hurt > 0 else col, false, 2.0)
	func _draw() -> void:
		# slanted top panel like the reference arena HUD: round portrait, NAME, type tags, big HP %, HP + energy bars
		var sim: BattleSim = b.sim
		var right := s == 1
		var w := 560.0
		var col := Color("#3f8cff") if s == 0 else Color("#ff4f5e")
		var us := sim.alive_units(s)
		var u: BattleUnit = us[0] if us.size() > 0 else null
		var X := func(x: float) -> float: return w - x if right else x
		var poly := PackedVector2Array([Vector2(X.call(0), 0), Vector2(X.call(w), 0), Vector2(X.call(w - 34), 70), Vector2(X.call(0), 70)])
		draw_colored_polygon(poly, Color(0.07, 0.08, 0.16, 0.92))
		draw_polyline(PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[0]]), Color(1, 1, 1, 0.08), 2.0)
		draw_rect(Rect2(X.call(0) - (5 if right else 0), 0, 5, 70), col)
		var pc := Vector2(X.call(42), 36)
		draw_circle(pc, 31, col.darkened(0.35))
		draw_circle(pc, 28, Color("#f3efe0"))
		if u:
			var tex := Data.sheet(Data.sprite_key(u), "idle", Data.variant_of(u))
			var cell := float(tex.get_height())
			draw_texture_rect_region(tex, Rect2(pc - Vector2(24, 26), Vector2(48, 48)), Rect2(0, 0, cell, cell), Color(1, 0.5, 0.5) if u.hurt > 0 else Color.WHITE)
		draw_arc(pc, 30, 0, TAU, 40, Color.WHITE if (u and u.hurt > 0) else col, 3.0)
		if u and not u.statuses.is_empty():
			var si := 0
			for sid in u.statuses:
				var sx := (23.0 if not right else -23.0)
				var sy := 18.0 - float(si) * 24.0
				_draw_status_badge(pc + Vector2(sx, sy), String(sid))
				si += 1
				if si >= 2:
					break
		var fd: Font = Data.font_display
		var fb: Font = Data.font_body
		var ab_hits := []
		if u:
			var nm: String = (u.src.display_name() if u.src else u.name).to_upper()
			var lv := ("  Lv%d" % u.src.level) if u.src and u.src.level > 0 else ""
			_str(fd, nm + lv, X.call(84), 30, 24, Color("#ffe680") if (u.src and u.src.shiny) else Color.WHITE, right)
			var pills := []
			for t in u.types:
				pills.append([t.to_upper(), Color(DB.TYPES[t].color), null])
			for sid in u.statuses:
				var sym: String = {"burn": "🔥", "shock": "⚡", "sleep": "💤", "poison": "☠", "root": "🌿", "daze": "★", "fear": "!", "freeze": "❄"}.get(String(sid), "◈")
				pills.append(["%s %s" % [sym, DB.COMBAT.statuses[sid].name.to_upper()], Color(DB.COMBAT.statuses[sid].color).darkened(0.2), null])
			for st in ["atk", "def", "spd"]:
				var lvl: int = u.stages[st]
				if lvl != 0:
					pills.append(["%s%+d" % [st.to_upper(), lvl], Color("#2e8a4e") if lvl > 0 else Color("#a83a3a"), null])
			var ab_d: Dictionary = u.trait_data()
			if not ab_d.is_empty():
				var is_ha: bool = (u.src != null and u.src.hidden and not u.src.is_fused())
				var ab_lbl: String = ("★ " if is_ha else "") + String(ab_d.get("name", u.trait_id)).to_upper()
				pills.append([ab_lbl, Color("#8a6818") if is_ha else Color("#2a3a5e"), {"name": String(ab_d.get("name", u.trait_id)), "desc": String(ab_d.get("text", ab_d.get("desc", "Passive battle ability."))), "ha": is_ha}])
			var x := 84.0
			for p in pills:
				var tw := fb.get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 12
				var rx: float = w - x - tw if right else x
				draw_colored_polygon(PackedVector2Array([Vector2(rx + 4, 36), Vector2(rx + tw + 4, 36), Vector2(rx + tw, 51), Vector2(rx, 51)]), p[1])
				draw_string(fb, Vector2(rx + 7, 48), p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
				if p[2] != null:
					var hr := Rect2(rx - 2, 34, tw + 8, 20)
					if hr.has_point(get_local_mouse_position()):
						draw_rect(Rect2(rx, 36, tw + 4, 15), Color("#ffe082"), false, 1.5)
					ab_hits.append({"rect": hr, "data": p[2]})
				x += tw + 5
			var pct := "%d%%" % int(ceil(100.0 * maxi(0, u.hp) / maxf(1, u.max_hp)))
			_str(fd, pct, X.call(w - 50), 31, 22, Color("#ffe082") if (float(u.hp) / maxf(1, u.max_hp) <= 0.25) else Color.WHITE, not right)
			var bar_x := (w - 246.0) if not right else 46.0
			_hp_bar(u, Rect2(bar_x, 44, 200, 14))
			var ef: float = clampf(u.energy / maxf(1.0, float(DB.COMBAT.energy.max)), 0.0, 1.0)
			var er := Rect2(bar_x, 61, 200, 5)
			draw_rect(er.grow(1), Color(0.04, 0.05, 0.09, 0.9))
			draw_rect(er, Color(0.08, 0.11, 0.18, 0.9))
			var ecol := Color("#ffe14a") if ef >= 1.0 else Color("#5cc8ff")
			draw_rect(Rect2(er.position, Vector2(er.size.x * ef, er.size.y)), ecol)
			draw_rect(Rect2(er.position, Vector2(er.size.x * ef, er.size.y * 0.4)), Color(1, 1, 1, 0.35))
		# party balls + trainer name under the panel
		var party: Array = b.party_of(s)
		for i in 6:
			var cx: float = X.call(14 + i * 20.0)
			var cy := 84.0
			if i < party.size():
				var alive: bool = party[i]
				draw_circle(Vector2(cx, cy), 7, Color.BLACK)
				draw_circle(Vector2(cx, cy), 6, Color("#ff4f4f") if alive else Color(0.3, 0.3, 0.35))
				draw_rect(Rect2(cx - 6, cy - 1, 12, 2), Color(0, 0, 0, 0.7))
				draw_circle(Vector2(cx, cy + 3), 3.5, Color.WHITE if alive else Color(0.5, 0.5, 0.55))
				draw_circle(Vector2(cx, cy), 2.0, Color.WHITE if alive else Color(0.5, 0.5, 0.55))
		var tn: String = b.gs.player_name if s == 0 else String(b.info.get("enemy_name", ""))
		_str(fd, tn.to_upper(), X.call(14 + mini(6, party.size()) * 20.0 + 6), 90, 15, col.lightened(0.2), right)
		# doubles: the second active critter gets its own small portrait and bar
		if us.size() > 1:
			var u2: BattleUnit = us[1]
			var mw := 300.0
			var mx := w - mw if right else 0.0
			draw_colored_polygon(PackedVector2Array([Vector2(mx, 98), Vector2(mx + mw, 98), Vector2(mx + mw - (0 if right else 18), 138), Vector2(mx + (18 if right else 0), 138)]), Color(0.07, 0.08, 0.16, 0.9))
			var ppx := mx + mw - 42.0 if right else mx + 4.0
			_portrait(u2, Rect2(ppx, 100, 36, 36), col)
			var nx := mx + 22.0 if right else mx + 46.0
			var ab2_d: Dictionary = u2.trait_data()
			var ab2_txt: String = (" · " + String(ab2_d.get("name", ""))) if not ab2_d.is_empty() else ""
			_str(fd, (u2.src.display_name() if u2.src else u2.name).to_upper() + ab2_txt.to_upper(), nx, 116, 13, Color.WHITE, false)
			_hp_bar(u2, Rect2(nx, 122, 230, 8))
			if not ab2_d.is_empty():
				var is_ha2: bool = (u2.src != null and u2.src.hidden and not u2.src.is_fused())
				ab_hits.append({"rect": Rect2(nx, 100, 235, 22), "data": {"name": String(ab2_d.get("name", u2.trait_id)), "desc": String(ab2_d.get("text", ab2_d.get("desc", "Passive battle ability."))), "ha": is_ha2}})
		# Hover tooltip for hovered Ability pill
		var mp := get_local_mouse_position()
		for h in ab_hits:
			if (h.rect as Rect2).has_point(mp):
				_draw_ability_tooltip(fb, h.rect, h.data, w)
				break
	func _draw_ability_tooltip(fb: Font, anchor: Rect2, data: Dictionary, panel_w: float) -> void:
		var title: String = ("★ " if data.ha else "") + String(data.name) + ("  (Hidden Ability)" if data.ha else "  (Ability)")
		var desc: String = String(data.desc)
		if desc == "":
			desc = "Passive Pokémon ability."
		var max_w := 300.0
		var words := desc.split(" ")
		var lines := []
		var cur := ""
		for wd in words:
			var cand := wd if cur == "" else (cur + " " + wd)
			if fb.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x > max_w - 20.0 and cur != "":
				lines.append(cur)
				cur = wd
			else:
				cur = cand
		if cur != "":
			lines.append(cur)
		var tw_title := fb.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 22.0
		var box_w := clampf(maxf(tw_title, max_w), 210.0, 340.0)
		var box_h := 30.0 + float(lines.size()) * 16.0 + 10.0
		var tx := clampf(anchor.position.x, 8.0, panel_w - box_w - 8.0)
		var ty := anchor.position.y + anchor.size.y + 6.0
		var tr := Rect2(tx, ty, box_w, box_h)
		draw_rect(tr.grow(2), Color(0.0, 0.0, 0.0, 0.55))
		draw_rect(tr, Color(0.06, 0.08, 0.15, 0.97))
		draw_rect(tr, Color("#ffd54f") if data.ha else Color("#78b4ff"), false, 2.0)
		draw_string(fb, Vector2(tx + 10, ty + 20), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#ffd54f") if data.ha else Color("#9cd8ff"))
		for i in lines.size():
			draw_string(fb, Vector2(tx + 10, ty + 38 + i * 16), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#f2f4fa"))
	func _str(f: Font, t: String, x: float, y: float, size: int, c: Color, align_right: bool) -> void:
		var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var px := x - tw if align_right else x
		draw_string_outline(f, Vector2(px, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color.BLACK)
		draw_string(f, Vector2(px, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


## Bottom dock like the reference arena: a card per move (type, name, effectiveness vs the foe, power;
## the signature card fills with energy) and a party strip with each critter's portrait and HP.
class Dock:
	extends Control
	var b
	var was_cd := {}            # move name -> it was cooling down last frame
	var ready_t := {}           # move name -> msec it came off cooldown (the card's border flashes)
	func _process(_d: float) -> void:
		queue_redraw()
	## How far a move reaches, for the card: CLOSE, MID, FAR or SELF.
	func range_tag(mv: Dictionary) -> String:
		match String(mv.get("kind", "")):
			"melee", "dash":
				return "CLOSE"
			"spray", "nova", "wave":
				return "MID"
			"self", "wall", "bloom":
				return "SELF"
		return "FAR"
	func _moves(u: BattleUnit) -> Array:
		var out: Array = []
		var seen := {}
		for mv in [u.basic, u.coverage, u.signature]:
			if mv is Dictionary and not mv.is_empty() and not seen.has(mv.name):
				seen[mv.name] = true
				out.append(mv)
		if u.src:
			for mid in u.src.moves:
				if out.size() >= 4:
					break
				if DB.MOVES.has(mid) and not seen.has(DB.MOVES[mid].name):
					seen[DB.MOVES[mid].name] = true
					out.append(DB.MOVES[mid])
		return out.slice(0, 4)
	func _draw() -> void:
		var sim: BattleSim = b.sim
		var mine := sim.alive_units(0)
		var foes := sim.alive_units(1)
		var fd: Font = Data.font_display
		var fb: Font = Data.font_body
		var mp := get_local_mouse_position()
		if mine.size() > 0:
			var u: BattleUnit = mine[0]
			var x := 0.0
			var mlist := _moves(u)
			for mi in mlist.size():
				var mv: Dictionary = mlist[mi]
				var tcol := Color(DB.TYPES.get(String(mv.get("type", "Normal")), DB.TYPES.Normal).color)
				var cw := 214.0
				var hovered := Rect2(x, 0, cw, 50).has_point(mp)
				var y_off := -2.0 if hovered else 0.0
				var poly := PackedVector2Array([Vector2(x + 10, y_off), Vector2(x + cw, y_off), Vector2(x + cw - 10, 50 + y_off), Vector2(x, 50 + y_off)])
				var cdl: float = float(u.call_cd.get(mv.name, 0.0))
				var called: bool = not u.called.is_empty() and u.called.name == mv.name
				var base_c := Color("#c8f03c") if called else (tcol.darkened(0.22) if hovered else tcol.darkened(0.36))
				draw_colored_polygon(poly, base_c)
				# Top specular bevel sheen
				var sheen := PackedVector2Array([Vector2(x + 10, y_off), Vector2(x + cw, y_off), Vector2(x + cw - 3, 14 + y_off), Vector2(x + 7, 14 + y_off)])
				draw_colored_polygon(sheen, Color(1, 1, 1, 0.14 if hovered else 0.09))
				var sig: bool = mv == u.signature
				var ef: float = clampf(u.energy / maxf(1.0, float(DB.COMBAT.energy.max)), 0.0, 1.0)
				if sig:
					draw_colored_polygon(PackedVector2Array([Vector2(x + 10, y_off), Vector2(x + 10 + (cw - 10) * ef, y_off), Vector2(x + (cw - 10) * ef, 50 + y_off), Vector2(x, 50 + y_off)]), Color(tcol, 0.45))
				if cdl > 0 and not called:
					var cf: float = clampf(1.0 - cdl / maxf(0.1, b.sim.call_cooldown(mv)), 0.0, 1.0)
					draw_colored_polygon(poly, Color(0, 0, 0, 0.48))
					draw_colored_polygon(PackedVector2Array([Vector2(x + 10, y_off), Vector2(x + 10 + (cw - 10) * cf, y_off), Vector2(x + (cw - 10) * cf, 50 + y_off), Vector2(x, 50 + y_off)]), Color(tcol, 0.35))
				var locked: bool = sim.move_locked(u, mv)
				if locked:
					draw_colored_polygon(poly, Color(0, 0, 0, 0.58))
				if was_cd.get(mv.name, false) and cdl <= 0:
					ready_t[mv.name] = Time.get_ticks_msec()
				was_cd[mv.name] = cdl > 0
				var rf := 1.0 - (Time.get_ticks_msec() - int(ready_t.get(mv.name, -100000))) / 280.0
				if rf > 0.0:   # just came off cooldown: a bright pop in the move's colour
					draw_colored_polygon(poly, Color(tcol.lightened(0.5), rf * 0.3))
					draw_polyline(PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[0]]), Color(tcol.lerp(Color.WHITE, rf * 0.65), rf), 4.0)
				# Crisp dark outer frame
				draw_polyline(PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[0]]), Color(0.05, 0.06, 0.11, 0.92), 2.0)
				if cdl <= 0 and not called and not locked and sim.in_range(u, mv) and (not mv.has("energy") or u.energy >= float(mv.energy)):
					var glow := 0.65 + 0.35 * sin(Time.get_ticks_msec() / 160.0)
					draw_polyline(PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[0]]), Color(1, 0.96, 0.62, glow), 2.8)
				elif hovered:
					draw_polyline(PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[0]]), Color(1, 1, 1, 0.7), 2.0)
				# Type emblem circle + keycap badge [1]-[4]
				draw_circle(Vector2(x + 25, 26 + y_off), 15, Color(0.06, 0.07, 0.12, 0.55))
				draw_arc(Vector2(x + 25, 26 + y_off), 15, 0, TAU, 24, tcol.lightened(0.25), 1.6)
				var ab := String(mv.get("type", "Normal")).substr(0, 3).to_upper()
				draw_string(fb, Vector2(x + 25 - fb.get_string_size(ab, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x / 2, 30 + y_off), ab, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)
				var kr := Rect2(x + 7, 2 + y_off, 14, 13)
				draw_rect(kr, Color(0.05, 0.06, 0.11, 0.92))
				draw_rect(kr, Color(1, 1, 1, 0.45), false, 1.0)
				draw_string(fb, Vector2(x + 11, 12 + y_off), str(mi + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#ffe680"))
				# Move name
				var nm := String(mv.name).to_upper()
				draw_string_outline(fd, Vector2(x + 46, 21 + y_off), nm, HORIZONTAL_ALIGNMENT_LEFT, 108, 14, 4, Color.BLACK)
				draw_string(fd, Vector2(x + 46, 21 + y_off), nm, HORIZONTAL_ALIGNMENT_LEFT, 108, 14, Color.WHITE)
				# Compact, non-overlapping effectiveness / status pill + range tag
				var tag := ""
				var tagc := Color(0, 0, 0, 0.45)
				if foes.size() > 0 and mv.has("type"):
					var e := DB.effect(String(mv.type), foes[0].types)
					if e == 0.0:
						tag = "0x IMMUNE"
						tagc = Color("#464a58")
					elif e >= 2.0:
						tag = "2x SUPER"
						tagc = Color("#20944c")
					elif e > 1.0:
						tag = "SUPER"
						tagc = Color("#20944c")
					elif e < 1.0:
						tag = "½x RESIST"
						tagc = Color("#8f432b")
				if sig:
					tag = "★ READY!" if ef >= 1.0 else "⚡ %d%%" % int(round(ef * 100.0))
					tagc = Color("#c49218") if ef >= 1.0 else Color("#28466e")
				if cdl > 0 and not called:
					tag = "%.1fs" % cdl
					tagc = Color(0.08, 0.09, 0.14, 0.78)
				if locked:
					tag = "LOCKED"
					tagc = Color("#7a2c2c")
				var tw := 0.0
				if tag != "":
					tw = fb.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 9
					draw_rect(Rect2(x + 46, 29 + y_off, tw, 14), tagc)
					draw_rect(Rect2(x + 46, 29 + y_off, tw, 14), Color(1, 1, 1, 0.22), false, 1.0)
					draw_string(fb, Vector2(x + 50, 39 + y_off), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#ffe082") if cdl > 0 and not called else Color.WHITE)
				var rt := range_tag(mv)
				var ul: int = sim.uses_left(u, mv)
				if ul >= 0:
					rt += "·%d" % ul
				var rt_x := x + 49 + tw
				if rt_x + fb.get_string_size(rt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x < x + cw - 55:
					draw_string_outline(fb, Vector2(rt_x, 39 + y_off), rt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, 3, Color(0, 0, 0, 0.85))
					draw_string(fb, Vector2(rt_x, 39 + y_off), rt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.92, 0.94, 1.0))
				# Power badge (cleanly right-aligned inside angled box)
				var pw := str(int(round(float(mv.get("power", 0)) * 80))) if float(mv.get("power", 0)) > 0 else "—"
				draw_colored_polygon(PackedVector2Array([Vector2(x + cw - 48, 7 + y_off), Vector2(x + cw - 9, 7 + y_off), Vector2(x + cw - 15, 43 + y_off), Vector2(x + cw - 54, 43 + y_off)]), Color(0.04, 0.05, 0.09, 0.55))
				var ptw := fd.get_string_size(pw, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
				var ptx := x + cw - 31.5 - ptw * 0.5
				draw_string_outline(fd, Vector2(ptx, 33 + y_off), pw, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 4, Color.BLACK)
				draw_string(fd, Vector2(ptx, 33 + y_off), pw, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("#ffe680"))
				x += cw + 4
		# Ascend button (rainbow border, key M) while a critter holding its ascension item is out
		var asc: BattleUnit = null
		for m in mine:
			if m.can_ascend:
				asc = m
		var px := 880.0
		if asc:
			var ar := Rect2(880, -58, 250, 50)
			draw_rect(ar, Color(0.07, 0.08, 0.16, 0.95))
			var hue := fmod(Time.get_ticks_msec() / 1500.0, 1.0)
			for i in 4:
				draw_rect(ar.grow(-i), Color.from_hsv(fmod(hue + i * 0.08, 1.0), 0.8, 1.0), false, 1.0)
			var at := "MEGA EVOLVE %s  [M]" % String(asc.name).to_upper()
			draw_string_outline(fd, Vector2(ar.position.x + 10, ar.position.y + 32), at, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color.BLACK)
			draw_string(fd, Vector2(ar.position.x + 10, ar.position.y + 32), at, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
		for c in b.gs.team:
			var active: bool = mine.any(func(m): return m.src == c)
			var r := Rect2(px, 0, 64, 50)
			draw_rect(r, Color(0.07, 0.08, 0.16, 0.92))
			draw_rect(r, Color("#ffe14a") if active else Color(1, 1, 1, 0.12), false, 2.0)
			var tex := Data.sheet(Data.sprite_key(c), "idle", "shiny" if c.shiny else "")
			var cell := float(tex.get_height())
			var hp: int = b._live_hp(c)
			draw_texture_rect_region(tex, Rect2(px + 14, 2, 36, 36), Rect2(0, 0, cell, cell), Color(0.35, 0.35, 0.4) if hp <= 0 else Color.WHITE)
			var f := clampf(float(hp) / maxf(1, c.hp), 0, 1)
			draw_rect(Rect2(px + 6, 41, 52, 5), Color(0, 0, 0, 0.7))
			draw_rect(Rect2(px + 6, 41, 52 * f, 5), Color("#53d98b") if f > 0.5 else (Color("#ffcf3f") if f > 0.25 else Color("#ff4f6d")))
			if active:
				draw_string(fb, Vector2(px + 3, 12), "IN", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#ffe14a"))
			var pct := "K.O." if hp <= 0 else "%d%%" % int(round(f * 100.0))
			var pw2 := fb.get_string_size(pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
			draw_string_outline(fb, Vector2(px + 61 - pw2, 12), pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, 3, Color.BLACK)
			draw_string(fb, Vector2(px + 61 - pw2, 12), pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#ff6b6b") if hp <= 0 else Color.WHITE)
			px += 66


func start(s: BattleSim, game: GameState, inf: Dictionary) -> void:
	sim = s
	# Strict PB Ranked 1v1 or 2v2 battle format
	if sim.active_max > 2:
		sim.active_max = 2
	gs = game
	info = inf
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bgc := ColorRect.new()
	bgc.color = Color("#0b0c1c")
	bgc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bgc)
	var holder := Control.new()
	holder.position = Vector2(0, 8)
	holder.size = Vector2(1280, 704)
	holder.clip_contents = true
	add_child(holder)
	# Pick a dedicated PB Ranked environmental arena matching the current map & encounter
	var map_id := String(info.get("map", ""))
	var kind := String(info.get("kind", "wild"))
	var arena_key := _pick_arena_key(map_id, kind, info.get("epic", {}))
	if arena_key != "" and Data.arena_tex(arena_key) != null:
		sim.arena = sim.arena.duplicate()
		sim.arena.key = arena_key
	elif info.has("map"):
		ground = WorldView.new()
		ground.battle_mode = true
		holder.add_child(ground)
		ground.load_map(info.map, gs)
		ground.tint = Color(info.get("tint", "#ffffff"))
		var k := SCALE * 2.0
		ground.scale = Vector2(k, k)
		var c: Vector2 = (Vector2(info.center) + Vector2(0.5, 0.5)) * 16.0
		var mw := float(ground.M.w) * 16.0 * k
		var mh := float(ground.M.h) * 16.0 * k
		var gx := 640.0 - c.x * k
		var gy := 352.0 - c.y * k
		ground.position = Vector2(clampf(gx, 1280.0 - mw, 0.0) if mw > 1280 else (1280.0 - mw) / 2.0, clampf(gy, 704.0 - mh, 0.0) if mh > 704 else (704.0 - mh) / 2.0)
		var m_rect := Rect2(ground.position + Vector2(16, 32) * k, Vector2(mw, mh) - Vector2(32, 48) * k)
		var a_rect := Rect2(m_rect.position / SCALE, m_rect.size / SCALE)
		if a_rect.size.x < 790 or a_rect.size.y < 430:
			sim.fit_bounds(a_rect)
	if ground:
		ground_base = ground.transform
	view = ArenaView.new()
	var k_view := 1280.0 / sim.W     # the field always fills the screen; a bigger field draws everything smaller
	view.scale = Vector2(k_view, k_view)
	holder.add_child(view)
	view.setup(sim, gs.player_name, info.get("enemy_name", ""))
	view.ground = ground != null
	view.adventure_hud = true
	view.cam_enabled = true
	view.calm = bool(gs.options.get("calm_camera", false))
	if gs.options.get("bloom", true):   # soft anime-style halo on beams and flashes (Options: Bloom)
		var we := WorldEnvironment.new()
		var env := Environment.new()
		env.background_mode = Environment.BG_CANVAS
		env.glow_enabled = true
		env.glow_bloom = 0.0
		env.glow_intensity = 0.6
		env.glow_hdr_threshold = 0.9
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
		we.environment = env
		add_child(we)
	view.tint = Color(info.get("tint", "#ffffff"))
	view.ring = info.get("ring", false)
	view.epic = info.get("epic", {})
	var p_edge := Data.trainer_tex(gs.look)
	if p_edge == null:
		p_edge = Data.world_tex(gs.look + "_side")
	var e_key := String(info.get("enemy_sprite", ""))
	var e_edge: Texture2D = Data.trainer_tex(e_key) if e_key != "" else null
	if e_edge == null and e_key != "":
		e_edge = Data.world_tex(e_key + "_side")
	view.edge_tex = [p_edge, e_edge]
	view.intro = 1.6 if info.get("kind", "wild") in ["warden", "primal"] else 1.1
	view.intro_text = info.get("intro_text", "")
	view.finished.connect(_on_view_finished)
	view.sim_event.connect(_on_sim_event)
	sim.manual_replace = [true, false]
	sim.switch_iq = float(info.get("switch_iq", 0.3))
	for side in 2:
		var h := Hud.new()
		h.b = self
		h.s = side
		h.position = Vector2(8 if side == 0 else 712, 6)
		h.size = Vector2(560, 142)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(h)
		hud.append(h)
	dock = Dock.new()
	dock.b = self
	dock.position = Vector2(10, 626)
	dock.size = Vector2(1260, 52)
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dock)
	# Compact top-center utility strip (Pause, Turbo Speed, Auto/Manual) — no battle timer!
	var util_bar := HBoxContainer.new()
	util_bar.position = Vector2(516, 12)
	util_bar.size = Vector2(248, 26)
	util_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	util_bar.add_theme_constant_override("separation", 5)
	add_child(util_bar)
	btns.pause = _btn(util_bar, _toggle_pause, Color("#e8b648"), true)
	btns.speed = _btn(util_bar, _speed, Color("#48c6d8"), true)
	btns.mode = _btn(util_bar, _toggle_mode, Color("#9a8cff"), true)

	# Sleek frosted-obsidian bottom action tray (only essential combat & capture actions!)
	var bar_bg := PanelContainer.new()
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.045, 0.058, 0.105, 0.88)
	bsb.border_color = Color(0.85, 0.68, 0.30, 0.45)
	bsb.set_border_width_all(1)
	bsb.border_width_top = 2
	bsb.set_corner_radius_all(11)
	bsb.content_margin_left = 12
	bsb.content_margin_right = 12
	bsb.content_margin_top = 4
	bsb.content_margin_bottom = 4
	bar_bg.add_theme_stylebox_override("panel", bsb)
	bar_bg.position = Vector2(10, 676)
	bar_bg.size = Vector2(1260, 40)
	add_child(bar_bg)

	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 10)
	bar_bg.add_child(bar)
	btns.style = _btn(bar, _cycle_style, Color("#7c94c4"))
	btns.dodge = _btn(bar, func(): sim.player_dash(_steer()), Color("#48c6d8"))
	btns.guard = _btn(bar, func(): _call("guard"), Color("#4aa8ff"))
	btns.item = _btn(bar, func(): _call("item"), Color("#52d68a"))
	btns["switch"] = _btn(bar, func(): _call("switch"), Color("#f0be4a"))
	if sim.wild:
		var div := ColorRect.new()
		div.custom_minimum_size = Vector2(2, 22)
		div.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		div.color = Color(1, 1, 1, 0.18)
		bar.add_child(div)
		btns.throw = _btn(bar, _throw, Color("#ff6b6b"))
		btns.charm = _btn(bar, _cycle_charm, Color("#d896ff"))
		btns.hold = _btn(bar, _toggle_hold, Color("#69f0ae"))
		btns.run = _btn(bar, _run, Color("#e06c75"))
	tip_label = Label.new()
	tip_label.add_theme_font_override("font", Data.font_display)
	tip_label.add_theme_font_size_override("font_size", 18)
	tip_label.add_theme_color_override("font_color", Color("#fff6c0"))
	tip_label.add_theme_constant_override("outline_size", 6)
	tip_label.add_theme_color_override("font_outline_color", Color.BLACK)
	tip_label.position = Vector2(100, 556)
	tip_label.size = Vector2(1080, 60)
	tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(tip_label)
	for id in Rpg.CAP.charms:
		if int(gs.bag.get(id, 0)) > 0:
			charm_ids.append(id)
	if info.get("no_catch", false):   # One-Life Run or Rare Starter lock
		charm_ids.clear()
		no_catch_reason = String(info.get("no_catch_reason", "This Pokémon cannot be caught right now."))
		no_catch_banner_shown = false
	tips = info.get("tips", [])
	sim.hold_back = sim.wild and (info.get("catch_tutorial", false) or (gs.options.get("auto_hold_back", true) and gs.dex.get(info.get("wild_id", ""), "") != "caught"))
	if charm_ids.is_empty():
		sim.hold_back = false
	sim.no_time_limit = true   # Adventure battles go on until one side is out (the stall breaker ends standoffs)
	sim.manual = bool(gs.options.get("manual", false))
	Sfx.music(info.get("music", "music_battle"))
	if info.get("dojo", false):   # Training Dojo panel (controls + DPS / brace-timing readouts)
		dojo_panel = DojoPanelScript.new()
		add_child(dojo_panel)
		dojo_panel.setup(sim, self)
	_refresh()


## Pick a dedicated PB Ranked environmental arena matching the current overworld map & battle type.
func _pick_arena_key(map_id: String, kind: String, epic_d: Dictionary) -> String:
	if not epic_d.is_empty() or kind == "primal" or map_id in ["accord_roof", "crown_summit", "relic_hall", "summit_hall", "summit_path"]:
		return "amber_pillar"
	if map_id == "champion_room":
		return "champion_hall"
	if map_id == "council_hall":
		return "council_hall"
	if map_id in ["glacier", "rimeholt"]:
		return "ice_rink"
	if map_id in ["rime_bay", "cinder_pier", "tide_hall", "rime_landing", "dune_landing", "mire_landing", "crown_landing", "wyrm_landing"]:
		return "island_beach"
	if map_id in ["turbine_hall_in", "turbine_roof", "voltspire", "lab", "accord_archive", "accord_warehouse", "talon_hideout"]:
		return "tech_gym"
	if map_id in ["ember_ring", "cinderreach", "basalt_caverns", "wyrm_cave", "wyrmrest"]:
		return "ember"
	if map_id in ["sandhollow", "desert_palace", "route8"]:
		return "desert"
	if map_id in ["lanternmire", "lantern_ruins", "lantern_hall", "spiral_cave", "tunnel6_1", "tunnel6_2"]:
		return "swamp"
	if map_id in ["lightning_grove", "route9"]:
		return "storm"
	if kind == "warden":
		return "turf_stadium"
	if map_id in ["hearthmoor", "crown_village"] or kind == "trainer":
		return "stadium_dirt" if hash(map_id) % 2 == 0 else "turf_stadium"
	if map_id in ["route2", "route4", "route6", "route10"]:
		return "route_forest"
	if map_id != "":
		return "meadow"
	return ""


## Party charm row for a side: true = can still fight.
func party_of(s: int) -> Array:
	if s == 0:
		return gs.team.map(func(c): return _live_hp(c) > 0)
	var out := []
	for u in sim.made:
		if u.s == 1:
			out.append(u.alive and u.hp > 0)
	for c in sim.bench[1]:
		out.append(c.cur_hp > 0)
	return out


func _live_hp(c: Critter) -> int:
	for u in sim.made:
		if u.src == c and u.alive:
			return maxi(0, u.hp)
	return maxi(0, c.cur_hp)


func _btn(parent: Node, cb: Callable, accent := Color("#6b82a8"), compact := false) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 24 if compact else 30)
	b.add_theme_font_size_override("font_size", 11 if compact else 13)
	b.add_theme_color_override("font_color", Color("#f2f6ff"))
	b.add_theme_color_override("font_disabled_color", Color(0.55, 0.6, 0.7, 0.6))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.085, 0.105, 0.175, 0.94)
	sb.border_color = Color(accent.r, accent.g, accent.b, 0.75)
	sb.set_border_width_all(1)
	sb.border_width_bottom = 2
	sb.set_corner_radius_all(7)
	sb.content_margin_left = 8 if compact else 12
	sb.content_margin_right = 8 if compact else 12
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	var sh := sb.duplicate()
	sh.bg_color = Color(accent.r * 0.28 + 0.08, accent.g * 0.28 + 0.10, accent.b * 0.28 + 0.16, 0.98)
	sh.border_color = accent.lightened(0.25)
	var sd := sb.duplicate()
	sd.bg_color = Color(0.055, 0.065, 0.105, 0.7)
	sd.border_color = Color(0.25, 0.3, 0.4, 0.45)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sh)
	b.add_theme_stylebox_override("pressed", sh)
	b.add_theme_stylebox_override("disabled", sd)
	b.pressed.connect(func():
		Sfx.play("click")
		cb.call())
	parent.add_child(b)
	return b


func _cycle_style() -> void:
	var order: Array = DB.COMBAT.styles.order
	var idx := order.find(sim.side_style[0])
	_style(String(order[(idx + 1) % order.size()]))


func _process(_delta: float) -> void:
	if sim == null:
		return
	_refresh()
	sim.steer = _steer() if sim.manual and not sim.over and picker_mode == "" else Vector2.ZERO
	if ground and view:   # the map floor moves with the battle camera
		var vx := Transform2D(0.0, view.scale, 0.0, view.position)
		ground.transform = vx * view.cam_xf * vx.affine_inverse() * ground_base
	reveal_t = maxf(0.0, reveal_t - _delta)
	if info.get("no_catch", false) and not no_catch_banner_shown and view.intro <= 0.0:
		no_catch_banner_shown = true
		view.banner = {"text": "CAN'T CATCH — %s" % no_catch_reason, "life": 4.5}
	if tips.size() > 0 and view.intro <= 0:
		tip_label.text = tips[mini(tips.size() - 1, int(sim.t / 6.0))]
	else:
		tip_label.text = ""


func _refresh() -> void:
	var cur_st := String(sim.side_style[0])
	var st_d: Dictionary = DB.COMBAT.styles.get(cur_st, {"name": "Balanced", "color": "#8aa4d0"})
	btns.style.visible = not sim.manual
	btns.style.text = "◈ %s" % String(st_d.name)
	btns.style.disabled = sim.style_cd > 0 or sim.over
	btns.style.modulate = Color(String(st_d.color)).lightened(0.15)
	var names := {"guard": "🛡 Guard [G]", "item": "🧪 Potion x%d [I]" % int(gs.bag.get("berry_tonic", 0)), "switch": "⇄ Switch [S]"}
	for k in names:
		var left := sim.call_left(k)
		btns[k].text = names[k] if left <= 0 else "%s %ds" % [names[k].get_slice(" [", 0), int(ceil(left))]
		btns[k].disabled = left > 0 or sim.over
	btns.item.disabled = btns.item.disabled or int(gs.bag.get("berry_tonic", 0)) <= 0
	btns["switch"].disabled = btns["switch"].disabled or sim._bench_healthy(0) == 0
	if sim.wild:
		btns.hold.text = "♥ Hold Back %s [H]" % ("ON" if sim.hold_back else "OFF")
		btns.hold.modulate = Color("#69f0ae") if sim.hold_back else Color(0.75, 0.8, 0.88)
		var cid: String = charm_ids[charm_i] if charm_ids.size() > 0 else ""
		var n := int(gs.bag.get(cid, 0)) if cid != "" else 0
		var is_no_catch := bool(info.get("no_catch", false))
		var bshort := (String(Rpg.CAP.charms[cid].name).get_slice(" ", 0) + " Ball") if cid != "" else "Ball"
		btns.throw.text = "✕ Can't Catch" if is_no_catch else (("● Catching..." if not sim.tether.is_empty() else "● %s x%d [T]" % [bshort, n]) if cid != "" else "● No Balls")
		btns.throw.disabled = sim.over or (not is_no_catch and (not sim.tether.is_empty() or n <= 0 or not sim.charm.is_empty()))
		btns.charm.visible = charm_ids.size() >= 2 and not is_no_catch
		btns.charm.text = "⇄ Ball [C]"
		btns.run.text = "Run [R]"
		btns.run.disabled = sim.over or info.get("catch_tutorial", false)
		view.odds_charm = cid if n > 0 else ""
		if n <= 0 and sim.hold_back and sim.tether.is_empty() and sim.charm.is_empty() and charm_ids.all(func(x): return int(gs.bag.get(x, 0)) <= 0):
			sim.hold_back = false
			view.banner = {"text": "OUT OF POKE BALLS: HOLD BACK OFF", "life": 2.0}
	var ts_i := maxi(1, int(round(Engine.time_scale)))
	btns.pause.text = "▶ [P]" if battle_paused else "⏸ [P]"
	btns.pause.modulate = Color("#69f0ae") if battle_paused else Color("#ffe082")
	btns.pause.disabled = sim.over
	btns.speed.text = ("%dx [F]" % ts_i)
	btns.speed.modulate = Color("#ffd166") if ts_i > 1 else Color.WHITE
	btns.mode.text = ("MANUAL [Tab]" if sim.manual else "AUTO [Tab]")
	var gn := "🛡 Brace [G]" if sim.manual else "🛡 Guard [G]"
	if sim.manual:
		var lead := sim.alive_units(0)
		var bcd: float = lead[0].brace_cd if lead.size() > 0 else 0.0
		btns.guard.text = gn if bcd <= 0 else "🛡 Brace %ds" % int(ceil(bcd))
		btns.guard.disabled = bcd > 0 or sim.over
		btns["switch"].text = btns["switch"].text.replace("[S]", "[Q]")
		var dcd: float = lead[0].dodge_cd if lead.size() > 0 else 0.0
		btns.dodge.text = "💨 Dodge [Space]" if dcd <= 0 else "💨 Dodge %.1fs" % dcd
		btns.dodge.disabled = dcd > 0 or sim.over
	btns.dodge.visible = sim.manual


func _style(st: String) -> void:
	sim.set_side_style(0, st)


func _call(k: String) -> void:
	match k:
		"item":
			if gs.take("berry_tonic"):
				if not sim.trainer_call("item", int(Rpg.ITEMS.berry_tonic.hp)):
					gs.give("berry_tonic")
		"switch":
			_open_switch()
		_:
			sim.trainer_call(k)


func _open_switch() -> void:
	open_picker("switch")


func _on_sim_event(e: Dictionary) -> void:
	if dojo_panel:
		dojo_panel.on_event(e)
	match e.e:
		"need_pick":
			if e.side == 0:
				open_picker("faint")
		"enemy_next":
			reveal_t = float(Rpg.CAP.party.get("reveal_time", 2.5))
			view.banner = {"text": "%s IS ABOUT TO SEND OUT %s!  [S] SWITCH?" % [String(info.get("enemy_name", "")).to_upper(), e.critter.name.to_upper()], "life": reveal_t}


func _sync_pause() -> void:
	if view:
		view.paused = battle_paused or (switch_menu != null)
		view.time_scale = 1.0


func _close_picker() -> void:
	if switch_menu:
		switch_menu.queue_free()
	switch_menu = null
	picker_mode = ""
	_sync_pause()


## The party picker (faint replacement or voluntary switch), styled like the battle HUD. Pauses the battle while open!
func open_picker(mode: String) -> void:
	if battle_paused:
		_set_battle_pause(false)
	if switch_menu:
		switch_menu.queue_free()
	picker_mode = mode
	picker_t = 0.0
	var actives := sim.alive_units(0).filter(func(u): return not u.ally)
	var out_unit: BattleUnit = actives[mini(swap_idx, actives.size() - 1)] if actives.size() > 0 else null
	var block := sim.switch_block(out_unit) if mode == "switch" else ""
	var root := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.055, 0.11, 0.96)
	sb.border_color = Color("#5ab0ff")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(12)
	root.add_theme_stylebox_override("panel", sb)
	root.position = Vector2(190, 150)
	add_child(root)
	switch_menu = root
	_sync_pause()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	root.add_child(v)
	var title := Label.new()
	title.text = "⏸ PAUSED  ·  Choose who comes out!" if mode == "faint" else "⏸ PAUSED  ·  Switch: who comes in?"
	title.add_theme_font_override("font", Data.font_display)
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color("#ffe680"))
	v.add_child(title)
	if mode == "switch" and actives.size() > 1:
		var hb := HBoxContainer.new()
		v.add_child(hb)
		for i in actives.size():
			var bt := Button.new()
			bt.text = "Swap out: %s" % actives[i].src.display_name()
			bt.disabled = i == swap_idx
			bt.pressed.connect(func():
				swap_idx = i
				open_picker("switch"))
			hb.add_child(bt)
	if block != "":
		var bl := Label.new()
		bl.text = block
		bl.add_theme_color_override("font_color", Color("#ff8a8a"))
		v.add_child(bl)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	for c in gs.team:
		grid.add_child(_slot(c, mode, block, out_unit))
	var row := HBoxContainer.new()
	v.add_child(row)
	if mode == "switch":
		var cb := Button.new()
		cb.text = "Cancel"
		cb.pressed.connect(_close_picker)
		row.add_child(cb)
	if mode == "faint" and sim.wild:
		var rb := Button.new()
		rb.text = "Run away"
		rb.pressed.connect(func():
			_close_picker()
			_run())
		row.add_child(rb)
	var hint := Label.new()
	hint.name = "timer"
	hint.add_theme_color_override("font_color", Color("#9aa0cf"))
	row.add_child(hint)


func _slot(c: Critter, mode: String, block: String, out_unit: BattleUnit) -> Control:
	var live := _live_hp(c)
	var active := false
	for u in sim.alive_units(0):
		if u.src == c:
			active = true
	var can: bool = live > 0 and not active and (c in sim.bench[0]) and block == ""
	var b := Button.new()
	b.custom_minimum_size = Vector2(290, 92)
	b.disabled = not can
	b.focus_mode = Control.FOCUS_NONE
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.position = Vector2(6, 6)
	b.add_child(h)
	var tr := TextureRect.new()
	var tex := Data.sheet(Data.sprite_key(c), "idle", Data.variant_of(c))
	var at := AtlasTexture.new()
	at.atlas = tex
	at.region = Rect2(0, 0, tex.get_height(), tex.get_height())
	tr.texture = at
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.custom_minimum_size = Vector2(72, 72)
	tr.modulate = Color.WHITE if live > 0 else Color(0.3, 0.3, 0.35)
	h.add_child(tr)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	h.add_child(v)
	var nm := Label.new()
	nm.text = "%s  Lv%d%s" % [c.display_name().to_upper(), c.level, "  (IN BATTLE)" if active else ("  FAINTED" if live <= 0 else "")]
	nm.add_theme_font_override("font", Data.font_display)
	nm.add_theme_font_size_override("font_size", 15)
	v.add_child(nm)
	var pills := HBoxContainer.new()
	v.add_child(pills)
	for t in c.types:
		pills.add_child(_pill(t.to_upper(), Color(DB.TYPES[t].color)))
	for sid in c.bstatus:
		var sym: String = {"burn": "🔥", "shock": "⚡", "sleep": "💤", "poison": "☠", "root": "🌿", "daze": "★", "fear": "!", "freeze": "❄"}.get(String(sid), "◈")
		pills.add_child(_pill("%s %s" % [sym, DB.COMBAT.statuses[sid].name.to_upper()], Color(DB.COMBAT.statuses[sid].color).darkened(0.2)))
	if live > 0 and not active:
		var m := sim.matchup(c, 0)
		if m >= 1.0:
			pills.add_child(_pill("STRONG", Color("#2e8a4e")))
		elif m <= -1.0:
			pills.add_child(_pill("WEAK", Color("#a83a3a")))
		else:
			pills.add_child(_pill("EVEN", Color("#55597a")))
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(190, 10)
	bar.max_value = c.hp
	bar.value = live
	bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	var f := float(live) / maxf(1, c.hp)
	fill.bg_color = Color("#53d98b") if f > 0.5 else (Color("#ffcf3f") if f > 0.25 else Color("#ff4f6d"))
	bar.add_theme_stylebox_override("fill", fill)
	v.add_child(bar)
	var hpl := Label.new()
	hpl.text = "%d / %d HP" % [live, c.hp]
	hpl.add_theme_font_size_override("font_size", 11)
	v.add_child(hpl)
	b.pressed.connect(func(): _choose(c, mode, out_unit))
	return b


func _pill(t: String, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 10)
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 5
	sb.content_margin_right = 5
	l.add_theme_stylebox_override("normal", sb)
	return l


func _choose(c: Critter, mode: String, out_unit: BattleUnit) -> void:
	Sfx.play("click")
	if mode == "faint":
		sim.pick_replacement(0, c)
		_close_picker()
		if sim.need_pick[0] > 0:
			open_picker("faint")
	else:
		if reveal_t > 0:
			sim.calls_cd["switch"] = 0.0
		if sim.trainer_call("switch", [out_unit, c]):
			_close_picker()


func _toggle_hold() -> void:
	sim.hold_back = not sim.hold_back


func _cycle_charm() -> void:
	if charm_ids.size() > 0:
		charm_i = (charm_i + 1) % charm_ids.size()


func _throw() -> void:
	if info.get("no_catch", false):
		view.banner = {"text": "CAN'T CATCH — %s" % (no_catch_reason if no_catch_reason != "" else "This Pokémon cannot be caught!"), "life": 4.0}
		Sfx.play("block")
		return
	if not sim.tether.is_empty():
		return
	if charm_ids.is_empty():
		view.banner = {"text": "OUT OF POKé BALLS!", "life": 2.6}
		Sfx.play("block")
		return
	var cid: String = charm_ids[charm_i]
	if int(gs.bag.get(cid, 0)) > 0 and sim.throw_charm(cid):
		gs.take(cid)


func _run() -> void:
	if sim.over:
		return
	sim.fled = true
	view.banner = {"text": "GOT AWAY SAFELY!", "life": 2.0}


func _toggle_pause() -> void:
	if sim == null or sim.over:
		return
	if switch_menu != null:
		if picker_mode == "switch":
			_close_picker()
		return
	_set_battle_pause(not battle_paused)
	Sfx.play("click")


func _set_battle_pause(on: bool) -> void:
	battle_paused = on
	if pause_panel and is_instance_valid(pause_panel):
		pause_panel.queue_free()
	pause_panel = null
	_sync_pause()
	if not on:
		return
	var root := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.045, 0.058, 0.105, 0.96)
	sb.border_color = Color("#e8b648")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(16)
	sb.shadow_color = Color(0, 0, 0, 0.65)
	sb.shadow_size = 24
	root.add_theme_stylebox_override("panel", sb)
	root.position = Vector2(150, 108)
	root.size = Vector2(980, 444)
	add_child(root)
	pause_panel = root

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	root.add_child(v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	v.add_child(hdr)
	var ttl := Label.new()
	ttl.text = "⏸  BATTLE PAUSED  ·  TACTICAL SCOUT & ABILITIES"
	ttl.add_theme_font_override("font", Data.font_display)
	ttl.add_theme_font_size_override("font_size", 21)
	ttl.add_theme_color_override("font_color", Color("#ffd86b"))
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(ttl)
	var res_btn := Button.new()
	res_btn.text = "▶ Resume Battle [P / Esc]"
	res_btn.focus_mode = Control.FOCUS_NONE
	res_btn.custom_minimum_size = Vector2(200, 34)
	res_btn.add_theme_font_size_override("font_size", 13)
	res_btn.add_theme_color_override("font_color", Color("#121a14"))
	var rbs := StyleBoxFlat.new()
	rbs.bg_color = Color("#69f0ae")
	rbs.set_corner_radius_all(8)
	res_btn.add_theme_stylebox_override("normal", rbs)
	res_btn.pressed.connect(func():
		_set_battle_pause(false)
		Sfx.play("click"))
	hdr.add_child(res_btn)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	v.add_child(cols)

	for side_i in [0, 1]:
		var us := sim.alive_units(side_i)
		var u: BattleUnit = us[0] if us.size() > 0 else null
		var col_col := Color("#4aa8ff") if side_i == 0 else Color("#ff6870")
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var csb := StyleBoxFlat.new()
		csb.bg_color = Color(0.075, 0.095, 0.155, 0.96)
		csb.border_color = col_col
		csb.set_border_width_all(2)
		csb.set_corner_radius_all(11)
		csb.set_content_margin_all(12)
		card.add_theme_stylebox_override("panel", csb)
		cols.add_child(card)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 7)
		card.add_child(cv)
		var tag_l := Label.new()
		tag_l.text = "YOUR ACTIVE POKéMON" if side_i == 0 else "OPPONENT'S ACTIVE POKéMON"
		tag_l.add_theme_font_size_override("font_size", 11)
		tag_l.add_theme_color_override("font_color", col_col)
		cv.add_child(tag_l)
		if u == null:
			var emp := Label.new()
			emp.text = "No active Pokémon."
			cv.add_child(emp)
			continue
		var top_r := HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 10)
		cv.add_child(top_r)
		var tex := Data.sheet(Data.sprite_key(u), "idle", Data.variant_of(u))
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(0, 0, tex.get_height(), tex.get_height())
		var tr := TextureRect.new()
		tr.texture = at
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(68, 68)
		top_r.add_child(tr)
		var nv := VBoxContainer.new()
		nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nv.add_theme_constant_override("separation", 3)
		top_r.add_child(nv)
		var nm_l := Label.new()
		var dname: String = u.src.display_name() if u.src else u.name
		var lv_s := ("  Lv.%d" % u.src.level) if (u.src and u.src.level > 0) else ""
		nm_l.text = "%s%s" % [dname, lv_s]
		nm_l.add_theme_font_override("font", Data.font_display)
		nm_l.add_theme_font_size_override("font_size", 19)
		nm_l.add_theme_color_override("font_color", Color("#ffe082") if (u.src and u.src.shiny) else Color.WHITE)
		nv.add_child(nm_l)
		var pr := HBoxContainer.new()
		pr.add_theme_constant_override("separation", 5)
		nv.add_child(pr)
		for t in u.types:
			pr.add_child(_pill(String(t).to_upper(), Color(DB.TYPES[t].color)))
		for sid in u.statuses:
			var sym: String = {"burn": "🔥", "shock": "⚡", "sleep": "💤", "poison": "☠", "root": "🌿", "daze": "★", "fear": "!", "freeze": "❄"}.get(String(sid), "◈")
			pr.add_child(_pill("%s %s" % [sym, DB.COMBAT.statuses[sid].name.to_upper()], Color(DB.COMBAT.statuses[sid].color).darkened(0.2)))
		var hp_l := Label.new()
		hp_l.text = "HP: %d / %d (%d%%)" % [maxi(0, u.hp), u.max_hp, int(ceil(100.0 * maxi(0, u.hp) / maxf(1, u.max_hp)))]
		hp_l.add_theme_font_size_override("font_size", 12)
		hp_l.add_theme_color_override("font_color", Color("#cfe0f5"))
		nv.add_child(hp_l)

		# Ability Card
		var ab_d: Dictionary = u.trait_data()
		var ab_p := PanelContainer.new()
		var absb := StyleBoxFlat.new()
		absb.bg_color = Color(0.11, 0.13, 0.21, 0.95)
		absb.border_color = Color("#e8b648")
		absb.set_border_width_all(1)
		absb.border_width_left = 4
		absb.set_corner_radius_all(8)
		absb.set_content_margin_all(8)
		ab_p.add_theme_stylebox_override("panel", absb)
		cv.add_child(ab_p)
		var ab_v := VBoxContainer.new()
		ab_v.add_theme_constant_override("separation", 2)
		ab_p.add_child(ab_v)
		var ab_name := Label.new()
		ab_name.text = "ABILITY: %s" % String(ab_d.get("name", "None")).to_upper()
		ab_name.add_theme_font_size_override("font_size", 12)
		ab_name.add_theme_color_override("font_color", Color("#ffd86b"))
		ab_v.add_child(ab_name)
		var ab_desc := Label.new()
		ab_desc.text = String(ab_d.get("text", ab_d.get("desc", "No passive battle ability.")))
		ab_desc.add_theme_font_size_override("font_size", 12)
		ab_desc.add_theme_color_override("font_color", Color("#dbe6f6"))
		ab_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ab_v.add_child(ab_desc)

		# 6-Stat Readout + Stat Stages
		var st_str := "HP %d  ·  ATK %d  ·  DEF %d  ·  SpA %d  ·  SpD %d  ·  SPE %d" % [u.max_hp, u.atk, u.def_stat, u.spa, u.spd, u.spe]
		var st_l := Label.new()
		st_l.text = st_str
		st_l.add_theme_font_size_override("font_size", 12)
		st_l.add_theme_color_override("font_color", Color("#9ad4f5"))
		cv.add_child(st_l)
		var stage_parts := []
		for sk in ["atk", "def", "spd"]:
			var sv_i: int = int(u.stages.get(sk, 0))
			if sv_i != 0:
				stage_parts.append("%s %+d" % [sk.to_upper(), sv_i])
		if not stage_parts.is_empty():
			var stg_l := Label.new()
			stg_l.text = "Active Stat Stages: %s" % "  ·  ".join(stage_parts)
			stg_l.add_theme_font_size_override("font_size", 11)
			stg_l.add_theme_color_override("font_color", Color("#69f0ae"))
			cv.add_child(stg_l)

		# Move List
		var mv_hdr := Label.new()
		mv_hdr.text = "MOVES"
		mv_hdr.add_theme_font_size_override("font_size", 11)
		mv_hdr.add_theme_color_override("font_color", Color("#9ab0cc"))
		cv.add_child(mv_hdr)
		var mg := GridContainer.new()
		mg.columns = 2
		mg.add_theme_constant_override("h_separation", 6)
		mg.add_theme_constant_override("v_separation", 5)
		cv.add_child(mg)
		var mvs: Array = dock.call("_moves", u) if dock else []
		for mv in mvs:
			if mv == null or mv.is_empty():
				continue
			var mcat := String(mv.get("category", "physical"))
			var c_ico := "✦" if mcat == "special" else ("◈" if mcat == "status" else "⚔")
			var ml := Label.new()
			ml.text = " %s %s " % [c_ico, String(mv.get("name", "?"))]
			ml.add_theme_font_size_override("font_size", 12)
			ml.add_theme_color_override("font_color", Color.WHITE)
			ml.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var ms := StyleBoxFlat.new()
			ms.bg_color = Color(0.11, 0.14, 0.22, 0.95)
			ms.border_color = Color(DB.TYPES.get(String(mv.get("type", u.type)), {}).get("color", "#88aacc"))
			ms.set_border_width_all(1)
			ms.border_width_left = 4
			ms.set_corner_radius_all(5)
			ms.content_margin_left = 6
			ms.content_margin_top = 3
			ms.content_margin_bottom = 3
			ml.add_theme_stylebox_override("normal", ms)
			mg.add_child(ml)


func _speed() -> void:
	var sp: float = {1.0: 2.0, 2.0: 3.0}.get(roundf(Engine.time_scale), 1.0)
	Engine.time_scale = sp
	view.speed = 1.0
	view.banner = {"text": ("TURBO %dx" % int(sp)) if sp > 1.0 else "NORMAL SPEED 1x", "life": 1.2}
	Sfx.play("click")


func _input(e: InputEvent) -> void:
	# Intercept TAB before Godot's GUI focus navigation (ui_focus_next) consumes it!
	# Shift+Tab or F cycles Turbo speed (1x/2x/3x) at any time during battle.
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_P or (e.keycode == KEY_ESCAPE and not sim.over):
			_toggle_pause()
			get_viewport().set_input_as_handled()
			return
		if e.keycode == KEY_F or (e.keycode == KEY_TAB and e.shift_pressed):
			_speed()
			get_viewport().set_input_as_handled()
			return
		if e.keycode == KEY_TAB and not sim.over and not battle_paused:
			_toggle_mode()
			get_viewport().set_input_as_handled()


func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo) or sim.over or battle_paused:
		return
	match e.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4:
			# call a move from the move cards (the AI keeps fighting in between)
			var mine := sim.alive_units(0)
			if mine.size() > 0:
				var mvs: Array = dock.call("_moves", mine[0])
				var idx: int = e.keycode - KEY_1
				if idx < mvs.size():
					if sim.call_move(0, mvs[idx]):
						Sfx.play("click")
					else:
						Sfx.play("block")
		KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
			_style(DB.COMBAT.styles.order[e.keycode - KEY_5])
		KEY_M:
			if sim.request_ascend(0):
				Sfx.play("charge")
		KEY_TAB:
			_toggle_mode()
		KEY_G, KEY_E:
			if sim.manual:
				if sim.player_brace():
					Sfx.play("guard")
			else:
				_press("guard")
		KEY_B:
			if sim.call_left("fall_back") <= 0:
				_call("fall_back")
		KEY_I: _press("item")
		KEY_Q:
			if sim.manual:
				_press("switch")
		KEY_W, KEY_A, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT:
			pass   # steering (read every frame in _steer)
		KEY_SHIFT:
			if sim.manual:
				sim.player_dash(_steer())
		KEY_S:
			if sim.manual:
				pass   # steering down
			elif reveal_t > 0 and picker_mode == "":
				open_picker("switch")
			else:
				_press("switch")
		KEY_H:
			if sim.wild:
				_toggle_hold()
		KEY_T:
			if sim.wild:
				_throw()
		KEY_SPACE:
			if sim.wild and sim.tether.is_empty() and not sim.manual:
				_throw()
			elif sim.manual:
				sim.player_dash(_steer())
		KEY_Z, KEY_X:
			# PB Ranked quick-switch to bench slot 1 or 2
			var bidx := 0 if e.keycode == KEY_Z else 1
			var actives := sim.alive_units(0).filter(func(u): return not u.ally)
			var healthy_bench: Array = sim.bench[0].filter(func(c): return c.cur_hp > 0)
			if actives.size() > 0 and bidx < healthy_bench.size():
				sim.trainer_call("switch", [actives[0], healthy_bench[bidx]])
		KEY_C: _cycle_charm()
		KEY_R:
			if sim.wild and not btns.run.disabled:
				_run()
	get_viewport().set_input_as_handled()


func _press(k: String) -> void:
	if btns.has(k) and not btns[k].disabled:
		btns[k].pressed.emit()


func _on_view_finished(winner: int, _dmg: int) -> void:
	if done:
		return
	done = true
	Sfx.music_rush(0.0)
	finished.emit({"winner": winner, "caught": sim.caught, "fled": sim.fled, "sim": sim})


## Manual mode steering from WASD / arrow keys (S is steering in Manual; Switch moves to Q).
func _steer() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		v.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		v.x += 1
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		v.y -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		v.y += 1
	return v.normalized()


## Auto: the critter moves and fights by itself (you call moves). Manual: you steer, dash and brace.
func _toggle_mode() -> void:
	sim.manual = not sim.manual
	gs.options["manual"] = sim.manual
	view.banner = {"text": "MANUAL: WASD MOVE, SPACE DASH, G BRACE, 1-4 MOVES" if sim.manual else "AUTO MODE", "life": 2.0}
	Sfx.play("click")
