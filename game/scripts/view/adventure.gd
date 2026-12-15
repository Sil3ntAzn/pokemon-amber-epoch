extends Control
## The Adventure: title, classic intro, overworld, event scripts, battles, XP / evolution, menus, saving.
## Data: world/*.json (maps, scripts, trainers, encounters, arenas), story/dialogue/*.json, data/*.json.

const World := preload("res://scripts/view/world.gd")
const AdvBattle := preload("res://scripts/view/adv_battle.gd")
const Card := preload("res://scripts/view/card.gd")
const Parade := preload("res://scripts/view/parade.gd")
const DISCLAIMER := "Pokémon: Amber Epoch is a free, non-commercial fan project. Not affiliated with or endorsed by Nintendo, Game Freak, Creatures Inc., or The Pokémon Company."
const Cinematic := preload("res://scripts/view/cinematic.gd")
const STARTERS := ["rexlet", "finnip", "trikelet"]
const COUNTER := {"rexlet": "finnip", "finnip": "trikelet", "trikelet": "rexlet"}

signal dialog_done
signal choice_done(value)

var gs: GameState
var world: Node2D
var layer: Control          # UI above the world
var dlg: Control
var autosave_due := false   # a trainer was beaten: save once the player has control again (Options: Autosave)
var busy := false           # a script, battle or menu is running
var SCRIPTS := {}
var TRAINERS := {}
var ARENAS := {}
var QUESTS := {}
var STORY_ENC := {}   # story/encounters.json: special battles (Primals, bosses) reused on the overworld
var clock_acc := 0.0
var world_root: Node2D


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = _theme()
	Rpg.ensure()
	Story.load_data()
	SCRIPTS = DB._read("res://world/scripts.json")
	TRAINERS = DB._read("res://world/trainers.json")
	ARENAS = DB._read("res://world/arenas.json")
	QUESTS = DB._read("res://world/quests.json")
	STORY_ENC = DB._read("res://story/encounters.json")
	var bg := ColorRect.new()
	bg.color = Color("#0b0c1c")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	world_root = Node2D.new()
	add_child(world_root)
	layer = Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	_boot_sequence()


func _boot_sequence() -> void:
	if DisplayServer.get_name() == "headless" or _title_calm():
		title_screen()
		return
	_clear_layer()
	var OpeningSc = load("res://scripts/view/opening_cinematic.gd")
	if OpeningSc != null:
		await OpeningSc.play_in(layer)
	title_screen()


func _replay_opening() -> void:
	_clear_layer()
	var OpeningSc = load("res://scripts/view/opening_cinematic.gd")
	if OpeningSc != null:
		await OpeningSc.play_in(layer)
	title_screen()


func _theme() -> Theme:
	var th := Theme.new()
	th.default_font = Data.font_body
	th.default_font_size = 16
	for st in ["normal", "hover", "pressed", "disabled"]:
		var s := StyleBoxFlat.new()
		s.bg_color = {"normal": Color("#2c3166"), "hover": Color("#3a4080"), "pressed": Color("#232856"), "disabled": Color("#1e2146")}[st]
		s.set_corner_radius_all(8)
		s.content_margin_left = 12
		s.content_margin_right = 12
		s.content_margin_top = 4
		s.content_margin_bottom = 6
		s.border_width_bottom = 3
		s.border_color = s.bg_color.darkened(0.45)
		th.set_stylebox(st, "Button", s)
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_font("font", "Button", Data.font_display)
	th.set_color("font_color", "Button", Color("#eef0ff"))
	th.set_color("font_disabled_color", "Button", Color("#6a6f9f"))
	var le := StyleBoxFlat.new()
	le.bg_color = Color("#0c0e20")
	le.set_content_margin_all(8)
	le.set_corner_radius_all(6)
	th.set_stylebox("normal", "LineEdit", le)
	th.set_font_size("font_size", "LineEdit", 22)
	return th


# ================================================================== small UI helpers

func _clear_layer() -> void:
	for c in layer.get_children():
		c.queue_free()
	dlg = null


func _label(t: String, size: int, col := Color("#eef0ff"), display := true) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if display:
		l.add_theme_font_override("font", Data.font_display)
	return l


func _button(t: String, parent: Node, cb: Callable, gold := false) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_ALL
	if gold:
		var s := StyleBoxFlat.new()
		s.bg_color = Color("#f5b414")
		s.set_corner_radius_all(8)
		s.content_margin_left = 14
		s.content_margin_right = 14
		s.content_margin_top = 4
		s.content_margin_bottom = 6
		s.border_width_bottom = 3
		s.border_color = Color("#8a5a00")
		b.add_theme_stylebox_override("normal", s)
		var h := s.duplicate()
		h.bg_color = Color("#ffcf3f")
		b.add_theme_stylebox_override("hover", h)
		b.add_theme_color_override("font_color", Color("#2a1d00"))
	b.pressed.connect(func():
		Sfx.play("click")
		cb.call())
	parent.add_child(b)
	return b


func _panel(col := Color(0.04, 0.05, 0.12, 0.94), border := Color("#363b6e")) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(12)
	s.set_content_margin_all(14)
	p.add_theme_stylebox_override("panel", s)
	return p


func _modal(build: Callable) -> Control:
	var m := ColorRect.new()
	m.set_meta("box", true)
	m.color = Color(0.02, 0.03, 0.07, 0.75)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(m)
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.add_child(c)
	var p := _panel()
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	build.call(v, m)
	return m


func toast(msg: String) -> void:
	var stack := layer.get_node_or_null("toast_stack") as VBoxContainer
	if stack == null:
		stack = VBoxContainer.new()
		stack.name = "toast_stack"
		stack.position = Vector2(360, 62)   # cleanly centered below top-left hud_pill & top-right hud_quick bar!
		stack.custom_minimum_size = Vector2(560, 0)
		stack.add_theme_constant_override("separation", 8)
		stack.z_index = 100
		stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(stack)
	# Deduplicate rapid identical or double-save toasts ("Saved." / "Game saved.")
	var low := msg.to_lower()
	for ch in stack.get_children():
		var prev := String(ch.get_meta("msg", "")).to_lower()
		if prev == low or (low.contains("saved") and prev.contains("saved")):
			stack.remove_child(ch)
			ch.queue_free()
	while stack.get_child_count() >= 5:
		var old := stack.get_child(0)
		stack.remove_child(old)
		old.queue_free()
	var is_important := low.begins_with("got ") or low.begins_with("trophy:") or low.contains("badge") or low.contains("quest") or low.contains("joined") or low.contains("new game+")
	var border_col := Color("#ffd86b") if low.begins_with("trophy:") else (Color("#69f0ae") if low.begins_with("got ") else Color("#e8b648"))
	var p := _panel(Color(0.05, 0.065, 0.115, 0.94), border_col)
	p.set_meta("msg", msg)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.custom_minimum_size = Vector2(560, 0)
	var lbl := _label(msg, 15, Color("#fff8e0") if is_important else Color.WHITE, false)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(520, 0)
	p.add_child(lbl)
	stack.add_child(p)
	# Real wall-clock duration (unaffected by 2x/3x Turbo speed!) so players always have time to read
	var hold_sec := 4.6 if is_important else 3.2
	get_tree().create_timer(hold_sec, true, false, true).timeout.connect(func():
		if not is_instance_valid(p):
			return
		var tw := p.create_tween()
		tw.tween_property(p, "modulate:a", 0.0, 0.5)
		tw.tween_callback(p.queue_free))


func _tok(s: String) -> String:
	var pip := ""
	var rp := ""
	if gs:
		for c in gs.team:
			if c.keep:
				pip = c.display_name()
		if gs.rival_starter != "":
			rp = DB.DEFS[gs.rival_starter].name
		s = s.replace("{player}", gs.player_name).replace("{rival}", gs.rival_name)
	return s.replace("{pip}", pip if pip != "" else "your Pokémon").replace("{rival_pip}", rp)


# ================================================================== dialogue

## A route campfire: rest (heal the whole team, set your respawn point here, save) or open the Box.
func campfire(place: String) -> void:
	var pick := await _choice("A warm campfire crackles beside the road.", ["Rest and save", "Open the Box", "Leave"])
	if pick == 1:
		busy = true
		_box_menu()
		while get_tree() and layer.get_children().any(func(ch): return ch.has_meta("box") and not ch.is_queued_for_deletion()):
			await get_tree().process_frame
		return
	if pick != 0:
		return
	var tw := create_tween()
	world.camp_pulse = 1.0
	tw.tween_property(world, "camp_pulse", 0.0, 0.8)
	Sfx.play("buff")
	gs.heal_all()
	gs.heal_point = [String(world.M.id), world.player.x, world.player.y]
	gs.save()
	await say([{"s": "narrator", "t": "You rest by the fire at %s. Your team is fully healed!" % place}, {"s": "narrator", "t": "Game saved. If your team is ever defeated, you'll wake up here."}])


## The partner that walks behind you: the first critter that can still fight (else the first in the team).
func _partner() -> Critter:
	if gs == null or gs.team.is_empty():
		return null
	var h := gs.healthy()
	return h[0] if h.size() > 0 else gs.team[0]


## Talk to the partner: a mood bubble, a hop and a line about how it is doing.
func partner_talk() -> void:
	var c := _partner()
	if c == null:
		return
	var nm := c.display_name()
	var f := float(c.cur_hp) / float(maxi(1, c.hp))
	var sym := "♥"
	var col := Color("ffbe3b")
	var lines: Array = []
	var near_evo := false
	for ev in DB.DEFS[c.id].get("evolutions", []):
		if ev.method == "level" and c.level == int(ev.value) - 1:
			near_evo = true
	var home := false
	if not world.enc.is_empty():   # its species lives wild on this map
		home = JSON.stringify(world.enc).contains("\"%s\"" % c.id)
	if c.cur_hp <= 0:
		sym = "..."
		col = Color("ff6b6b")
		lines = ["%s is curled up, out of strength. A rest at a Waystation would bring it round." % nm]
	elif f <= 0.25:
		sym = "..."
		col = Color("ff6b6b")
		lines = ["%s leans against your leg, breathing hard." % nm, "It's worn out. A Berry Tonic or a rest at a Waystation would help before the next fight."]
	elif near_evo:
		sym = "✦"
		col = Color("ffd54f")
		lines = ["%s gives a ringing call, and sparks flicker over it!" % nm, "One more level and something might change..."]
	elif home and f >= 0.75:
		lines = ["%s sniffs the air and bounces on the spot." % nm, "It seems right at home around here!"]
		col = Color("ff80ab")
	elif f <= 0.6:
		sym = "!"
		col = Color("ffe082")
		lines = ["%s still has a few scrapes, but its eyes stay on the road ahead." % nm]
	else:
		sym = "♪"
		match String(c.types[0]):
			"Fire":
				col = Color("ff7043")
				lines = ["%s puffs a little ring of embers and nudges your hand." % nm]
			"Water":
				col = Color("4fc3f7")
				lines = ["%s shakes off a spray of droplets and looks ready to go." % nm]
			"Grass":
				col = Color("81c784")
				lines = ["%s turns its face to the light, leaves rustling happily." % nm]
			"Electric":
				col = Color("ffd54f")
				lines = ["%s crackles with static. Your hair stands on end!" % nm]
			"Ghost", "Dark":
				col = Color("b39ddb")
				lines = ["%s drifts close to your shadow and stays there." % nm]
			_:
				sym = "♥"
				lines = ["%s keeps right at your side, ready for the next battle." % nm]
		if Rpg.bond_level(c) >= 3:
			sym = "♥"
			col = Color("ff80ab")
			lines.append("You can tell %s trusts you completely." % nm)
	world.follower_emote(sym, col)
	Sfx.play("cry_" + c.id)
	await get_tree().create_timer(0.35).timeout
	await say(lines.map(func(x): return {"s": "", "t": x}))


## Returns a character-unique dialogue theme: {bg, border, por_bg, role, glyph, pitch}.
func _speaker_theme(sid: String, who: Dictionary) -> Dictionary:
	var k := sid.to_lower()
	var wcol := Color(String(who.get("color", "#ffd55c")))
	match k:
		"rowan":
			return {"bg": Color(0.11, 0.06, 0.09, 0.95), "border": Color("#ff5e6c"), "por_bg": Color(0.20, 0.09, 0.13, 0.96), "role": "RIVAL", "glyph": "⚡", "pitch": 1.15}
		"professor":
			return {"bg": Color(0.05, 0.11, 0.09, 0.95), "border": Color("#6ee098"), "por_bg": Color(0.09, 0.19, 0.15, 0.96), "role": "POKéMON PROFESSOR", "glyph": "✦", "pitch": 0.94}
		"wren":
			return {"bg": Color(0.12, 0.08, 0.06, 0.95), "border": Color("#ffb078"), "por_bg": Color(0.22, 0.14, 0.10, 0.96), "role": "FAMILY", "glyph": "♥", "pitch": 1.08}
		"hale":
			return {"bg": Color(0.10, 0.09, 0.06, 0.96), "border": Color("#ffd36b"), "por_bg": Color(0.18, 0.15, 0.09, 0.96), "role": "DIRECTOR", "glyph": "♛", "pitch": 0.88}
		"flint", "marla", "vesper", "talon_grunt":
			return {"bg": Color(0.11, 0.05, 0.08, 0.96), "border": Color("#e63956"), "por_bg": Color(0.20, 0.07, 0.11, 0.96), "role": "TEAM TALON", "glyph": "❖", "pitch": 0.82 if k != "marla" else 1.04}
		"aurora":
			return {"bg": Color(0.07, 0.07, 0.16, 0.96), "border": Color("#ffe066"), "por_bg": Color(0.13, 0.12, 0.28, 0.96), "role": "CHAMPION", "glyph": "♛", "pitch": 1.05}
		"council_ash", "council_nerei", "council_sylvan", "council_vex":
			return {"bg": Color(0.08, 0.07, 0.15, 0.96), "border": wcol.lerp(Color("#ffd866"), 0.35), "por_bg": wcol.darkened(0.76), "role": "ELITE COUNCIL", "glyph": "★", "pitch": 0.92}
		"ezra", "bram", "lys", "tobi", "mika", "juno", "odessa":
			var gl: String = String({"ezra": "✿", "bram": "▲", "lys": "✧", "tobi": "≋", "mika": "☀", "juno": "❄", "odessa": "◆"}.get(k, "★"))
			var pt: float = float({"ezra": 1.12, "bram": 0.80, "lys": 1.06, "tobi": 1.04, "mika": 1.14, "juno": 0.96, "odessa": 0.90}.get(k, 1.0))
			return {"bg": wcol.darkened(0.84).lerp(Color(0.05, 0.06, 0.11), 0.35), "border": wcol, "por_bg": wcol.darkened(0.74), "role": "GYM WARDEN", "glyph": gl, "pitch": pt}
		"steven":
			return {"bg": Color(0.06, 0.09, 0.15, 0.96), "border": Color("#88d4ff"), "por_bg": Color(0.11, 0.16, 0.26, 0.96), "role": "HOENN CHAMPION", "glyph": "◆", "pitch": 0.92}
		"brendan":
			return {"bg": Color(0.06, 0.11, 0.09, 0.95), "border": Color("#5ce69a"), "por_bg": Color(0.10, 0.20, 0.16, 0.96), "role": "HOENN ACE", "glyph": "⚡", "pitch": 1.12}
		"you":
			return {"bg": Color(0.06, 0.09, 0.15, 0.95), "border": Color("#7ec8ff"), "por_bg": Color(0.10, 0.16, 0.26, 0.96), "role": "TRAINER", "glyph": "✦", "pitch": 1.06}
	if k == "" or k == "narrator":
		return {"bg": Color(0.05, 0.06, 0.11, 0.92), "border": Color("#8e98b8"), "por_bg": Color(0.08, 0.10, 0.16, 0.95), "role": "", "glyph": "", "pitch": 0.98}
	return {"bg": wcol.darkened(0.85).lerp(Color(0.05, 0.07, 0.12), 0.45), "border": wcol.lerp(Color("#d8a84a"), 0.35), "por_bg": wcol.darkened(0.76), "role": "", "glyph": "·", "pitch": 1.02}


## Shows dialogue lines; awaitable. lines: [{s, t}] (story/dialogue format).
## Immersive character-themed dialogue box: soft bottom scrim, unique palette/role/voice per character,
## framed portrait pedestal with expressions, typewriter text with speech blips, and page pips.
func say(lines: Array) -> void:
	if lines.is_empty():
		return
	var scrim := ColorRect.new()
	scrim.color = Color(0.02, 0.03, 0.06, 0.0)
	scrim.position = Vector2(0, 448)
	scrim.size = Vector2(1280, 272)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(scrim)
	scrim.create_tween().tween_property(scrim, "color:a", 0.38, 0.18)

	var box := PanelContainer.new()
	var box_sb := StyleBoxFlat.new()
	box_sb.bg_color = Color(0.06, 0.08, 0.14, 0.95)
	box_sb.border_color = Color("#d8a84a")
	box_sb.set_border_width_all(2)
	box_sb.border_width_top = 4
	box_sb.set_corner_radius_all(16)
	box_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	box_sb.shadow_size = 14
	box_sb.shadow_offset = Vector2(0, 6)
	box_sb.content_margin_left = 20
	box_sb.content_margin_right = 26
	box_sb.content_margin_top = 16
	box_sb.content_margin_bottom = 16
	box.add_theme_stylebox_override("panel", box_sb)
	box.position = Vector2(68, 514)
	box.size = Vector2(1144, 198)
	box.custom_minimum_size = Vector2(1144, 198)
	box.modulate.a = 0.0
	layer.add_child(box)
	dlg = box
	var box_in := box.create_tween().set_parallel(true)
	box_in.tween_property(box, "position:y", 500.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	box_in.tween_property(box, "modulate:a", 1.0, 0.14)

	var plate := PanelContainer.new()
	var plate_sb := StyleBoxFlat.new()
	plate_sb.bg_color = Color(0.10, 0.13, 0.22, 0.98)
	plate_sb.border_color = Color("#e8be63")
	plate_sb.set_border_width_all(2)
	plate_sb.border_width_bottom = 0
	plate_sb.corner_radius_top_left = 12
	plate_sb.corner_radius_top_right = 12
	plate_sb.content_margin_left = 16
	plate_sb.content_margin_right = 16
	plate_sb.content_margin_top = 5
	plate_sb.content_margin_bottom = 5
	plate.add_theme_stylebox_override("panel", plate_sb)
	plate.position = Vector2(266, 460)
	plate.custom_minimum_size = Vector2(180, 40)
	layer.add_child(plate)
	var plate_h := HBoxContainer.new()
	plate_h.add_theme_constant_override("separation", 10)
	plate_h.alignment = BoxContainer.ALIGNMENT_CENTER
	plate.add_child(plate_h)
	var nm := _label("", 20)
	plate_h.add_child(nm)
	var role_lbl := _label("", 12, Color("#cfd6f0"), false)
	plate_h.add_child(role_lbl)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 22)
	box.add_child(h)

	# Framed character portrait INSIDE the left side of the dialogue box (zoomed bust, clipped cleanly inside)
	var por_frame := PanelContainer.new()
	var pf_sb := StyleBoxFlat.new()
	pf_sb.bg_color = Color(0.10, 0.13, 0.22, 0.96)
	pf_sb.border_color = Color("#d8a84a")
	pf_sb.set_border_width_all(2)
	pf_sb.set_corner_radius_all(12)
	pf_sb.set_content_margin_all(0)
	por_frame.add_theme_stylebox_override("panel", pf_sb)
	por_frame.custom_minimum_size = Vector2(166, 166)
	por_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	por_frame.clip_contents = true
	por_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(por_frame)

	var vn_wrap := Control.new()
	vn_wrap.custom_minimum_size = Vector2(166, 166)
	vn_wrap.size = Vector2(166, 166)
	vn_wrap.pivot_offset = Vector2(83, 166)
	vn_wrap.clip_contents = true
	vn_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	por_frame.add_child(vn_wrap)

	var vn_shadow := TextureRect.new()
	vn_shadow.position = Vector2(4, 8)
	vn_shadow.size = Vector2(166, 162)
	vn_shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vn_shadow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vn_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vn_shadow.modulate = Color(0.02, 0.03, 0.06, 0.45)
	vn_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vn_wrap.add_child(vn_shadow)

	var por := TextureRect.new()
	por.position = Vector2(0, 4)
	por.size = Vector2(166, 162)
	por.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	por.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	por.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	por.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vn_wrap.add_child(por)

	# Expression emote badge tucked neatly inside the top-right corner of vn_wrap
	var expr_box := PanelContainer.new()
	var ex_sb := StyleBoxFlat.new()
	ex_sb.bg_color = Color(0.98, 0.97, 0.92, 0.96)
	ex_sb.border_color = Color("#283044")
	ex_sb.set_border_width_all(2)
	ex_sb.set_corner_radius_all(12)
	ex_sb.content_margin_left = 8
	ex_sb.content_margin_right = 8
	ex_sb.content_margin_top = 2
	ex_sb.content_margin_bottom = 2
	expr_box.add_theme_stylebox_override("panel", ex_sb)
	expr_box.position = Vector2(122, 6)
	expr_box.size = Vector2(36, 28)
	expr_box.visible = false
	expr_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vn_wrap.add_child(expr_box)
	var expr_lbl := _label("", 17, Color("#d83838"))
	expr_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	expr_box.add_child(expr_lbl)

	var tx := RichTextLabel.new()
	tx.bbcode_enabled = false
	tx.fit_content = true
	tx.scroll_active = false
	tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tx.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tx.add_theme_font_size_override("normal_font_size", 23)
	tx.add_theme_color_override("default_color", Color("#f6f4ec"))
	tx.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.65))
	tx.add_theme_constant_override("shadow_offset_x", 1)
	tx.add_theme_constant_override("shadow_offset_y", 2)
	tx.add_theme_constant_override("line_separation", 8)
	h.add_child(tx)

	var page_lbl := _label("", 12, Color("#9aa4c8"), false)
	page_lbl.position = Vector2(1018, 668)
	layer.add_child(page_lbl)

	var arrow := _label("▼  Space", 15, Color("#ffd55c"))
	arrow.position = Vector2(1108, 666)
	layer.add_child(arrow)
	arrow.visible = false
	var blink := arrow.create_tween().set_loops()
	blink.tween_property(arrow, "position:y", 672.0, 0.32)
	blink.tween_property(arrow, "position:y", 666.0, 0.32)

	var cps: int = {"slow": 1, "normal": 2, "fast": 5, "instant": 9999}.get(String(gs.options.get("text_speed", "normal")) if gs else "normal", 2)
	var last_speaker := ""
	for ln in lines:
		var sid_s := String(ln.s)
		var who: Dictionary = Story.CAST.get(sid_s, Story.CAST.narrator)
		var th := _speaker_theme(sid_s, who)
		var nmt := _tok(who.get("name", ""))
		var wcol := Color(who.get("color", "#ffd55c"))
		var bcol: Color = th.border
		var gl := String(th.glyph)
		nm.text = ("%s %s" % [gl, nmt]) if (gl != "" and nmt != "") else nmt
		nm.add_theme_color_override("font_color", bcol.lightened(0.25))
		var rtxt := String(th.role)
		role_lbl.text = ("·  " + rtxt) if rtxt != "" else ""
		role_lbl.visible = rtxt != ""
		role_lbl.add_theme_color_override("font_color", Color(bcol.lightened(0.45), 0.82))
		plate.visible = nmt != ""
		plate.size = Vector2(maxf(190.0, float(nm.text.length()) * 12.2 + float(role_lbl.text.length()) * 7.8 + 44.0), 40.0)
		box_sb.bg_color = th.bg
		box_sb.border_color = bcol
		plate_sb.bg_color = Color(th.bg).lightened(0.06)
		plate_sb.border_color = bcol.lightened(0.15)
		pf_sb.bg_color = th.por_bg
		pf_sb.border_color = bcol
		arrow.add_theme_color_override("font_color", bcol.lightened(0.25))
		var voice_pitch := float(th.pitch)
		var pkey := String(who.get("portrait", ""))
		var tex: Texture2D = Data.showdown_tex(pkey, nmt) if pkey != "" else null
		if tex == null:
			tex = Data.portrait_tex(pkey)
		if tex == null and who.has("sprite"):
			tex = Data.world_tex(who.sprite + "_down")
		por.texture = tex
		vn_shadow.texture = tex
		var has_por := tex != null
		por_frame.visible = has_por
		plate.position.x = 266.0 if has_por else 92.0
		tx.add_theme_color_override("default_color", Color("#f6f4ec") if nmt != "" else Color("#dce4ff"))

		# Infer visual novel expression from explicit ln.expr or dialogue tone
		var raw_t := _tok(ln.t)
		var expr := String(ln.get("expr", ""))
		if expr == "" and has_por:
			var low := raw_t.to_lower()
			if raw_t.contains("!!") or low.contains("enough") or low.contains("stand down") or low.contains("fool") or low.contains("crush") or ln.s in ["hale", "flint", "marla"]:
				expr = "angry"
			elif low.contains("wait!") or low.contains("stop!") or low.contains("whoa") or low.contains("what?!") or (raw_t.contains("!") and (low.contains("watch out") or low.contains("careful") or low.contains("hold on"))):
				expr = "surprised"
			elif raw_t.ends_with("?") or raw_t.contains("? "):
				expr = "curious"
			elif low.contains("sorry") or low.contains("...") or low.contains("quiet") or low.contains("lost"):
				expr = "somber"
			elif raw_t.contains("!") or low.contains("welcome") or low.contains("great") or low.contains("wonderful") or low.contains("congrat") or low.contains("good luck") or low.contains("thank"):
				expr = "happy"

		if has_por:
			vn_wrap.rotation = 0.0
			vn_wrap.scale = Vector2.ONE
			por.modulate = Color.WHITE
			var base_pos := Vector2(0.0, 6.0)
			if last_speaker != sid_s:
				por.position = Vector2(-14.0, 12.0)
				por.modulate.a = 0.0
				var tin := por.create_tween().set_parallel(true)
				tin.tween_property(por, "position", base_pos, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				tin.tween_property(por, "modulate:a", 1.0, 0.14)
			else:
				por.position = base_pos
				por.modulate.a = 1.0
			last_speaker = sid_s

			# Apply expression emote & motion reaction inside the portrait frame
			expr_box.visible = expr != ""
			match expr:
				"surprised":
					expr_lbl.text = "!"
					expr_lbl.add_theme_color_override("font_color", Color("#e63946"))
					var tw_s := por.create_tween()
					tw_s.tween_property(por, "position:y", -4.0, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
					tw_s.tween_property(por, "position:y", 6.0, 0.14).set_trans(Tween.TRANS_BOUNCE)
				"angry":
					expr_lbl.text = "!!"
					expr_lbl.add_theme_color_override("font_color", Color("#d62828"))
					por.modulate = Color(1.06, 0.92, 0.90)
					var tw_a := por.create_tween()
					tw_a.tween_property(por, "position:x", 6.0, 0.04)
					tw_a.tween_property(por, "position:x", -6.0, 0.04)
					tw_a.tween_property(por, "position:x", 5.0, 0.04)
					tw_a.tween_property(por, "position:x", 0.0, 0.05)
				"happy":
					expr_lbl.text = "✦"
					expr_lbl.add_theme_color_override("font_color", Color("#e89a1c"))
					var tw_h := por.create_tween()
					tw_h.tween_property(por, "position:y", -1.0, 0.10).set_trans(Tween.TRANS_SINE)
					tw_h.tween_property(por, "position:y", 6.0, 0.12).set_trans(Tween.TRANS_SINE)
				"curious":
					expr_lbl.text = "?"
					expr_lbl.add_theme_color_override("font_color", Color("#2a78d8"))
					var tw_q := vn_wrap.create_tween()
					tw_q.tween_property(vn_wrap, "rotation", -0.035, 0.14).set_trans(Tween.TRANS_SINE)
				"somber":
					expr_lbl.text = "..."
					expr_lbl.add_theme_color_override("font_color", Color("#586888"))
					por.modulate = Color(0.86, 0.90, 0.98)
					var tw_m := por.create_tween()
					tw_m.tween_property(por, "position:y", 12.0, 0.20).set_trans(Tween.TRANS_SINE)
		else:
			expr_box.visible = false
			last_speaker = ""

		var pg_list := _pages(raw_t)
		for pi in pg_list.size():
			var page: String = pg_list[pi]
			page_lbl.text = "%d / %d" % [pi + 1, pg_list.size()] if pg_list.size() > 1 else ""
			tx.text = page
			tx.visible_characters = 0
			arrow.visible = false
			var total := tx.get_total_character_count()
			var plain := tx.get_parsed_text()
			var skip := false
			var talk_step := 0
			while is_instance_valid(tx) and tx.visible_characters < total and not skip:
				tx.visible_characters = mini(total, tx.visible_characters + cps)
				talk_step += 1
				if has_por and is_instance_valid(por):
					por.position.y = 3.5 if (talk_step % 4 < 2) else 6.0
				var ch := plain[tx.visible_characters - 1] if tx.visible_characters > 0 and tx.visible_characters <= plain.length() else ""
				if cps < 9999 and talk_step % 3 == 1 and ch != " " and ch != "\n" and ch != "":
					Sfx.play_pitched("click", voice_pitch + randf_range(-0.04, 0.04), -24.0)
				var wait := 0.018
				if cps < 9999 and ch in [".", "!", "?"]:
					wait = 0.16
				elif cps < 9999 and ch in [",", ";", ":"]:
					wait = 0.07
				if await _wait_or_press(wait):
					skip = true
			if not is_instance_valid(tx):
				for n_cl in [scrim, page_lbl, arrow, plate, box]:
					if is_instance_valid(n_cl):
						n_cl.queue_free()
				dlg = null
				return
			if is_instance_valid(por):
				por.position.y = 6.0
			tx.visible_characters = -1
			arrow.visible = true
			await _press()
			Sfx.play("click", -12.0)
	for n_cl2 in [scrim, page_lbl, arrow, plate, box]:
		if is_instance_valid(n_cl2):
			n_cl2.queue_free()
	dlg = null


## Splits long text into box-sized pages at sentence breaks (about three lines each).
func _pages(text: String) -> Array:
	const LIMIT := 170
	if text.length() <= LIMIT:
		return [text]
	var out: Array = []
	var cur := ""
	var parts := text.replace(". ", ".\u0001").replace("! ", "!\u0001").replace("? ", "?\u0001").split("\u0001")
	for part in parts:
		if cur != "" and cur.length() + part.length() + 1 > LIMIT:
			out.append(cur)
			cur = part
		else:
			cur = part if cur == "" else cur + " " + part
	if cur != "":
		out.append(cur)
	return out


var _pressed := false


func _wait_or_press(sec: float) -> bool:
	_pressed = false
	await get_tree().create_timer(sec).timeout
	return _pressed


func _press() -> void:
	_pressed = false
	while not _pressed:
		await get_tree().process_frame
	_pressed = false


func _input(e: InputEvent) -> void:
	# quality of life seen in fan games: Tab = turbo (1x/2x/3x), F5 = quick save on the overworld
	if e is InputEventKey and e.pressed and not e.echo and gs != null:
		if e.keycode == KEY_TAB:
			var in_battle := false
			for ch in layer.get_children():
				if ch is AdvBattle and not ch.is_queued_for_deletion():
					in_battle = true
					break
			if not in_battle:
				var sp: float = {1.0: 2.0, 2.0: 3.0}.get(roundf(Engine.time_scale), 1.0)
				Engine.time_scale = sp
				toast("Turbo %dx" % int(sp))
				get_viewport().set_input_as_handled()
				return
		if e.keycode in [KEY_P, KEY_ESCAPE] and world != null and dlg == null:
			var top_modal: Node = null
			var children := layer.get_children()
			for idx in range(children.size() - 1, -1, -1):
				var ch: Node = children[idx]
				if ch.is_queued_for_deletion():
					continue
				if e.keycode == KEY_ESCAPE and (ch.has_meta("no_esc") or ch.has_meta("esc_close") or ch.has_meta("box") or ch.has_meta("team")):
					top_modal = ch
					break
				if e.keycode == KEY_P and ch.has_meta("team"):
					top_modal = ch
					break
			if top_modal != null:
				if e.keycode == KEY_ESCAPE and top_modal.has_meta("no_esc"):
					get_viewport().set_input_as_handled()
					return
				if e.keycode == KEY_ESCAPE and top_modal.has_meta("esc_close"):
					var cb = top_modal.get_meta("esc_close")
					if cb is Callable:
						cb.call()
					get_viewport().set_input_as_handled()
					return
				var save_after := top_modal.has_meta("save_on_esc")
				top_modal.queue_free()
				if save_after:
					gs.save()
					toast("Saved.")
				var still_open := false
				for ch2 in layer.get_children():
					if ch2 != top_modal and not ch2.is_queued_for_deletion() and (ch2.has_meta("team") or ch2.has_meta("box") or ch2.has_meta("esc_close") or ch2.has_meta("no_esc")):
						still_open = true
						break
				if not still_open:
					busy = false
				get_viewport().set_input_as_handled()
				return
			if e.keycode == KEY_P and not busy and not world.locked and world.p_t >= 1.0:
				busy = true
				_team_menu()
				get_viewport().set_input_as_handled()
				return
		if e.keycode == KEY_F5 and world != null and dlg == null and not busy:
			gs.save()
			toast("Quick saved.")
			get_viewport().set_input_as_handled()
			return
		if e.keycode == KEY_F9 and world != null and dlg == null and not busy:
			busy = true
			_slots_menu(false)
			get_viewport().set_input_as_handled()
			return
		if e.keycode == KEY_F1 and world != null and dlg == null and not busy:
			busy = true
			_open_help_guide()
			get_viewport().set_input_as_handled()
			return
		if e.keycode == KEY_M and world != null and dlg == null and not busy:
			_region_map_menu(false)
			get_viewport().set_input_as_handled()
			return
		if e.keycode == KEY_J and world != null and dlg == null and not busy:
			_guarded(func(): await _quest_log())
			get_viewport().set_input_as_handled()
			return
	if dlg == null:
		return
	if (e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_Z, KEY_E]) or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		_pressed = true
		get_viewport().set_input_as_handled()


func scene(id: String) -> void:
	await say(Story.SCENES.get(id, []))


# ================================================================== title & intro

## Title hub: living backdrop (the critter parade under a dusk glow), a showcased critter (your lead, or the starters
## in turn), the Continue card with the save's details, save-slot / new-game buttons, mode cards with live stats,
## and a utility bar (Options, music on/off, Quit). Keyboard and gamepad move between everything.
const TITLE_STARTERS := ["rexlet", "finnip", "trikelet", "tyrannoblaze", "megalomaw", "triceragrove"]


func title_screen() -> void:
	_clear_layer()
	for c in world_root.get_children():
		c.queue_free()
	world = null
	Sfx.music("music_title")
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	# --- Bespoke Primova Key-Art Backdrop with slow cinematic Ken-Burns breathe
	var bg := TextureRect.new()
	var title_bg_path := "res://art/ui/title_backdrop.png" if ResourceLoader.exists("res://art/ui/title_backdrop.png") else "res://art/arenas/crown.png"
	bg.texture = load(title_bg_path)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bg.position = Vector2(-24, -14)
	bg.size = Vector2(1328, 748)
	bg.pivot_offset = bg.size * 0.5
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	if not _title_calm():
		var bg_tw := bg.create_tween().set_loops()
		bg_tw.tween_property(bg, "scale", Vector2(1.045, 1.045), 11.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		bg_tw.tween_property(bg, "scale", Vector2.ONE, 11.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Balanced obsidian-indigo left scrim keeping Primova skyline, amber sanctum & aurora luminous on the right
	var shade := TextureRect.new()
	var gt := GradientTexture2D.new()
	gt.fill_from = Vector2(0, 0.5)
	gt.fill_to = Vector2(1, 0.5)
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.36, 0.64, 1.0])
	gr.colors = PackedColorArray([Color(0.03, 0.032, 0.068, 0.88), Color(0.035, 0.036, 0.072, 0.66), Color(0.04, 0.032, 0.055, 0.14), Color(0.025, 0.025, 0.05, 0.36)])
	gt.gradient = gr
	shade.texture = gt
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	# Atmospheric emerald-amber aurora rays + subtle cinema framing + crest divider
	var atmo := Control.new()
	atmo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	atmo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var atmo_t := [0.0]
	atmo.draw.connect(func():
		var tt: float = atmo_t[0]
		# Slanted volumetric amber & emerald aurora beams over the showcase vista
		for bi in 4:
			var bx := 610.0 + float(bi) * 175.0 + sin(tt * 0.42 + float(bi) * 1.5) * 26.0
			var ba := 0.048 + 0.024 * sin(tt * 0.85 + float(bi) * 1.9)
			var beam_col := Color(0.36, 0.96, 0.72, ba * 0.85) if bi == 1 else Color(1.0, 0.84, 0.44, ba)
			atmo.draw_colored_polygon(PackedVector2Array([Vector2(bx, 0), Vector2(bx + 76.0, 0), Vector2(bx + 204.0, 720), Vector2(bx + 88.0, 720)]), beam_col)
		# Soft top & bottom framing gradients
		for vi in 6:
			var va := 0.06 * (1.0 - float(vi) / 6.0)
			atmo.draw_rect(Rect2(0, 0, 1280, 10 + vi * 9), Color(0.015, 0.018, 0.045, va))
			atmo.draw_rect(Rect2(0, 720 - (10 + vi * 9), 1280, 10 + vi * 9), Color(0.015, 0.018, 0.045, va)))
	root.add_child(atmo)
	if not _title_calm():
		var atm_tm := Timer.new()
		atm_tm.wait_time = 0.05
		atm_tm.autostart = true
		atm_tm.timeout.connect(func():
			atmo_t[0] += 0.05
			atmo.queue_redraw())
		atmo.add_child(atm_tm)
	_title_embers(root)
	# --- Luxury Frosted Obsidian-Glass Left Command Dock
	var dock_frame := PanelContainer.new()
	var df_sb := StyleBoxFlat.new()
	df_sb.bg_color = Color(0.036, 0.044, 0.082, 0.84)
	df_sb.border_color = Color(0.96, 0.78, 0.34, 0.58)
	df_sb.set_border_width_all(2)
	df_sb.border_width_left = 4
	df_sb.set_corner_radius_all(20)
	df_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.68)
	df_sb.shadow_size = 28
	dock_frame.add_theme_stylebox_override("panel", df_sb)
	dock_frame.position = Vector2(44, 22)
	dock_frame.size = Vector2(512, 636)
	dock_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dock_frame)

	# --- Bespoke Crest-Anchored Pokémon: Amber Epoch Title Lockup
	var crest_rect := TextureRect.new()
	if ResourceLoader.exists("res://art/ui/title_crest.png"):
		crest_rect.texture = load("res://art/ui/title_crest.png")
	elif ResourceLoader.exists("res://icon.png"):
		crest_rect.texture = load("res://icon.png")
	crest_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crest_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	crest_rect.position = Vector2(58, 36)
	crest_rect.size = Vector2(118, 86)
	crest_rect.pivot_offset = Vector2(59, 43)
	crest_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(crest_rect)
	if not _title_calm():
		var ctw := crest_rect.create_tween().set_loops()
		ctw.tween_property(crest_rect, "position:y", 32.0, 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		ctw.tween_property(crest_rect, "position:y", 38.0, 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	var eye_pill := PanelContainer.new()
	var ep_sb := StyleBoxFlat.new()
	ep_sb.bg_color = Color(0.32, 0.90, 0.66, 0.14)
	ep_sb.border_color = Color(0.45, 0.94, 0.72, 0.62)
	ep_sb.set_border_width_all(1)
	ep_sb.set_corner_radius_all(9)
	ep_sb.content_margin_left = 10
	ep_sb.content_margin_right = 10
	ep_sb.content_margin_top = 3
	ep_sb.content_margin_bottom = 3
	eye_pill.add_theme_stylebox_override("panel", ep_sb)
	eye_pill.position = Vector2(182, 40)
	eye_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(eye_pill)
	eye_pill.add_child(_label("✦  P O K É M O N  ·  P R I M A L  E D I T I O N", 11, Color("#7cf4c0"), false))

	var logo := _label("AMBER EPOCH", 50, Color("#ffecaa"))
	logo.add_theme_constant_override("outline_size", 11)
	logo.add_theme_color_override("font_outline_color", Color("#2a1306"))
	logo.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.82))
	logo.add_theme_constant_override("shadow_offset_x", 0)
	logo.add_theme_constant_override("shadow_offset_y", 4)
	logo.position = Vector2(180, 72)
	logo.size = Vector2(362, 66)
	root.add_child(logo)
	var glow := logo.create_tween().set_loops()
	glow.tween_property(logo, "self_modulate", Color(1.12, 1.06, 0.94, 1.0), 2.2).set_trans(Tween.TRANS_SINE)
	glow.tween_property(logo, "self_modulate", Color.WHITE, 2.2).set_trans(Tween.TRANS_SINE)

	var sub := _label("PRIMOVA  ·  8 GYMS  ·  SEPARATE HOENN  ·  DNA FUSION", 11, Color("#dfd0ab"), false)
	sub.position = Vector2(68, 158)
	sub.size = Vector2(468, 22)
	root.add_child(sub)
	# Crisp ornate Amber-Emerald divider rule sitting cleanly on top of the dock panel
	var div_rule := Control.new()
	div_rule.position = Vector2(68, 182)
	div_rule.size = Vector2(464, 14)
	div_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	div_rule.draw.connect(func():
		div_rule.draw_line(Vector2(12, 6), Vector2(452, 6), Color(0.98, 0.80, 0.36, 0.75), 2.0)
		div_rule.draw_line(Vector2(12, 9), Vector2(310, 9), Color(0.38, 0.95, 0.72, 0.36), 1.2)
		div_rule.draw_colored_polygon(PackedVector2Array([Vector2(4, 0), Vector2(10, 6), Vector2(4, 12), Vector2(-2, 6)]), Color("#62f0b4"))
		div_rule.draw_colored_polygon(PackedVector2Array([Vector2(456, 2), Vector2(460, 6), Vector2(456, 10), Vector2(452, 6)]), Color("#ffd86b")))
	root.add_child(div_rule)

	# --- Sleek floating top-right glass utility bar (with Opening Movie replay!)
	var bar_p := PanelContainer.new()
	var bar_sb := StyleBoxFlat.new()
	bar_sb.bg_color = Color(0.042, 0.052, 0.095, 0.86)
	bar_sb.border_color = Color(0.95, 0.78, 0.36, 0.45)
	bar_sb.set_border_width_all(1)
	bar_sb.set_corner_radius_all(12)
	bar_sb.set_content_margin_all(5)
	bar_p.add_theme_stylebox_override("panel", bar_sb)
	bar_p.anchor_left = 1.0
	bar_p.anchor_right = 1.0
	bar_p.offset_right = -24.0
	bar_p.offset_top = 18.0
	bar_p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	root.add_child(bar_p)
	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_END
	bar.add_theme_constant_override("separation", 6)
	bar_p.add_child(bar)
	_button("▶ Opening", bar, _replay_opening)
	var mb := _button("♪ Music: %s" % ("ON" if Sfx.music_vol > 0.001 and not Sfx.muted else "OFF"), bar, func(): pass)
	mb.pressed.connect(func():
		if Sfx.music_vol > 0.001:
			Sfx.set_meta("music_before_mute", Sfx.music_vol)
			Sfx.set_volumes(0.0, Sfx.sfx_vol)
		else:
			Sfx.set_volumes(float(Sfx.get_meta("music_before_mute", 0.8)), Sfx.sfx_vol)
		mb.text = "♪ Music: %s" % ("ON" if Sfx.music_vol > 0.001 else "OFF"))
	_button("❓ Guide", bar, func(): _beginner_guide(true))
	if not OS.has_feature("web"):
		_button("✕ Quit", bar, func(): get_tree().quit())

	# --- Save info
	var has := GameState.has_save()
	var sm := {}
	if has:
		GameState.slot = GameState.latest_slot()
		sm = GameState.slot_summary(GameState.slot)

	# --- Museum-quality rotating & browsable showcase stage (right side: your Lead + iconic Primova Legends & Fusions!)
	var title_pool := ["amberquaza", "ambervoir", "amberquaza.rayquaza", "ambrix", "tyrannoblaze.megalomaw", "rexlet", "finnip", "trikelet", "primal_triolith", "mega_charizard_x"]
	var valid_pool: Array = title_pool.filter(func(k): return "." in k or DB.DEFS.has(k))
	var show_entries: Array = []
	if has and String(sm.get("lead_id", "")) != "" and ("." in String(sm.lead_id) or DB.DEFS.has(String(sm.lead_id))):
		show_entries.append({
			"id": String(sm.lead_id),
			"shiny": bool(sm.get("lead_shiny", false)),
			"label": "%s  ·  Lv%d" % [String(sm.get("lead", "")), int(sm.get("lead_lv", 1))],
			"is_lead": true,
		})
	for k in valid_pool:
		if not show_entries.is_empty() and String(show_entries[0].id) == String(k):
			continue
		show_entries.append({"id": String(k), "shiny": false, "label": "", "is_lead": false})
	_title_showcase(root, show_entries)

	# --- Streamlined left-hand frosted-glass menu column
	var hero: Button
	if has:
		var place := ""
		if String(sm.map) != "" and FileAccess.file_exists("res://world/maps/%s.json" % sm.map):
			place = String(DB._read("res://world/maps/%s.json" % sm.map).get("name", ""))
		var secs := int(sm.play_seconds)
		var lead_tag := ("★ " if bool(sm.get("lead_shiny", false)) else "") + ("Lead: %s Lv%d" % [sm.lead, sm.lead_lv] if int(sm.lead_lv) > 0 else "No partner yet")
		var lines := ["%s  ·  Badges %d/8  ·  %d:%02d" % [sm.name, int(sm.badges), secs / 3600, (secs / 60) % 60],
			(place + "  ·  " if place != "" else "") + lead_tag]
		var tag := ""
		var ngp := int(sm.get("ng_plus", 0))
		if ngp > 0:
			tag = "★ NEW GAME+" if ngp == 1 else "★ NG+%d" % ngp
		if sm.get("one_life", false):
			var ext_t := ("✝ Extinction Mode over · %d lost" if sm.run_over else "✝ Extinction Mode · %d lost") % int(sm.lost)
			tag = (tag + "  ·  " + ext_t) if tag != "" else ext_t
		hero = _title_card(root, Rect2(68, 208, 464, 136), "CONTINUE STORY", lines, Color("#ffcf3f"), _continue, tag, String(sm.lead_id))
		# Visual 8-Badge Progress Pips right on the Hero Continue card!
		var bpips := HBoxContainer.new()
		bpips.position = Vector2(142, 110)
		bpips.add_theme_constant_override("separation", 5)
		bpips.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hero.add_child(bpips)
		var nb_got := int(sm.badges)
		for bi in 8:
			var pip := ColorRect.new()
			pip.custom_minimum_size = Vector2(22, 6)
			pip.color = Color("#62f0b4") if bi < nb_got else Color(1, 1, 1, 0.16)
			pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bpips.add_child(pip)
	else:
		hero = _title_card(root, Rect2(68, 208, 464, 136), "NEW ADVENTURE", ["Explore Primova's 8 Gyms & Hoenn, hunt Rare Shinies, fuse 168 species & stop Team Talon."], Color("#ffcf3f"), _new_game_confirm, "✦ PRIMOVA REGION", "amberquaza")
	var open_battle_modes := func():
		_modal(func(mv: VBoxContainer, mm: Control):
			mv.add_child(_label("BATTLE MODES", 28, Color("#ffcf3f")))
			mv.add_child(_label("Jump straight into real-time PB Ranked 1v1 / 2v2 arena action.", 14, Color("#c8cee8"), false))
			for bm in [
				["PB RANKED TOWER", "Real-time 1v1 / 2v2 climb · Best floor %d" % _tower_best(), strata_tower],
				["CATCH & EVOLVE", "Draft, battle & evolve · Cups won %d" % int(_ce_stats().get_value("cup", "won", 0)), catch_evolve],
				["TRAINING DOJO", "Test all 319 moves, combos, Megas & brace timing", training_dojo],
			]:
				var bb := _button("%s   —   %s" % [bm[0], bm[1]], mv, func():
					mm.queue_free()
					bm[2].call())
				bb.custom_minimum_size = Vector2(560, 48)
			_button("Back", mv, func(): mm.queue_free(), true))
	var open_extras_opts := func():
		var gcf := ConfigFile.new()
		gcf.load("user://critter_grid.cfg")
		var today := Time.get_date_string_from_system(true)
		var streak := int(gcf.get_value("stats", "streak", 0))
		_modal(func(mv: VBoxContainer, mm: Control):
			mv.add_child(_label("EXTRAS & OPTIONS", 28, Color("#b58ae8")))
			for ex in [
				["GAME OPTIONS", "Controls, camera, battle speed & volume sliders", _options],
				["DAILY POKEDEX GRID", "3x3 quiz (%s) · Streak %d" % [today, streak], critter_grid],
				["EXTRAS, DEMO & SHINY DEX", "Battle demo, Circuit Exhibition & Shiny Dex", _extras],
			]:
				var bb := _button("%s   —   %s" % [ex[0], ex[1]], mv, func():
					mm.queue_free()
					ex[2].call())
				bb.custom_minimum_size = Vector2(560, 48)
			_button("Back", mv, func(): mm.queue_free(), true))
	var cards: Array = []
	cards.append(_title_card(root, Rect2(68, 362, 464, 76), "⚔  BATTLE MODES", ["PB Ranked Tower  ·  Catch & Evolve  ·  Training Dojo"], Color("#48c6d8"), open_battle_modes))
	cards.append(_title_card(root, Rect2(68, 452, 464, 76), "◈  SAVE SLOTS & NEW GAME+", ["Switch saves, Extinction Mode, or New Game+"], Color("#69f0ae"), _slots_menu))
	cards.append(_title_card(root, Rect2(68, 542, 464, 76), "⚙  OPTIONS & EXTRAS", ["Settings  ·  Daily Poké Grid  ·  Circuit & Shiny Dex"], Color("#c898f0"), open_extras_opts))
	# --- Clean footer bar
	var disc := _label(DISCLAIMER, 11, Color("#a6acd0"), false)
	disc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	disc.position = Vector2(40, 686)
	disc.size = Vector2(1200, 22)
	root.add_child(disc)
	# --- Crisp vertical keyboard / gamepad navigation
	var all_btns: Array = [hero] + cards
	for i in all_btns.size():
		if i > 0:
			all_btns[i].focus_neighbor_top = all_btns[i].get_path_to(all_btns[i - 1])
		if i < all_btns.size() - 1:
			all_btns[i].focus_neighbor_bottom = all_btns[i].get_path_to(all_btns[i + 1])
	hero.grab_focus.call_deferred()
	# --- Smooth staggered entrance animation
	if _title_calm():
		return
	logo.position.y -= 36
	logo.modulate.a = 0.0
	crest_rect.scale = Vector2(0.75, 0.75)
	crest_rect.modulate.a = 0.0
	var tw := logo.create_tween().set_parallel()
	tw.tween_property(logo, "position:y", 72.0, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(logo, "modulate:a", 1.0, 0.28)
	tw.tween_property(crest_rect, "scale", Vector2.ONE, 0.48).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(crest_rect, "modulate:a", 1.0, 0.30)
	var k := 0
	for n in all_btns:
		var x0: float = n.position.x
		n.position.x -= 28
		n.modulate.a = 0.0
		var t2: Tween = n.create_tween().set_parallel()
		t2.tween_property(n, "position:x", x0, 0.34).set_delay(0.08 + k * 0.06).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t2.tween_property(n, "modulate:a", 1.0, 0.26).set_delay(0.08 + k * 0.06)
		k += 1


## A frosted-glass hub card with accent rim, sliding hover bar, and gliding chevron.
func _title_calm() -> bool:
	if gs:
		return bool(gs.options.get("calm_camera", false))
	var ls := GameState.latest_slot()
	return ls > 0 and bool(GameState.slot_summary(ls).get("calm", false))


func _title_card(parent: Control, r: Rect2, title: String, lines: Array, accent: Color, cb: Callable, tag := "", thumb_id := "") -> Button:
	var b := Button.new()
	b.position = r.position
	b.size = r.size
	b.custom_minimum_size = r.size
	b.pivot_offset = r.size / 2.0
	b.focus_mode = Control.FOCUS_ALL
	var base := StyleBoxFlat.new()
	base.bg_color = Color(0.055, 0.055, 0.09, 0.88)
	base.border_color = Color(accent.darkened(0.45), 0.72)
	base.set_border_width_all(2)
	base.border_width_top = 2
	base.set_corner_radius_all(14)
	base.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	base.shadow_size = 8
	base.shadow_offset = Vector2(0, 4)
	var hot := base.duplicate() as StyleBoxFlat
	hot.border_color = accent.lightened(0.18)
	hot.bg_color = Color(0.095, 0.088, 0.145, 0.96)
	hot.shadow_color = Color(accent, 0.38)
	hot.shadow_size = 14
	b.add_theme_stylebox_override("normal", base)
	b.add_theme_stylebox_override("hover", hot)
	b.add_theme_stylebox_override("focus", hot)
	b.add_theme_stylebox_override("pressed", hot)
	parent.add_child(b)
	var stripe := ColorRect.new()
	stripe.color = accent
	stripe.position = Vector2(0, 10)
	stripe.size = Vector2(3.0, r.size.y - 20)
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(stripe)
	var chev := _label("›", 24, Color(accent, 0.55))
	chev.position = Vector2(r.size.x - 28, r.size.y * 0.5 - 16)
	chev.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(chev)
	var x0 := 20.0
	if thumb_id != "" and ("." in thumb_id or DB.DEFS.has(thumb_id)):
		var frame := PanelContainer.new()
		var fsb := StyleBoxFlat.new()
		fsb.bg_color = Color(accent, 0.12)
		fsb.border_color = Color(accent, 0.50)
		fsb.set_border_width_all(1)
		fsb.set_corner_radius_all(12)
		fsb.set_content_margin_all(4)
		frame.add_theme_stylebox_override("panel", fsb)
		var fsz := r.size.y - 30.0
		frame.position = Vector2(16, 15)
		frame.size = Vector2(fsz, fsz)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(frame)
		var th := _title_anim(thumb_id, "", Vector2(fsz - 8, fsz - 8))
		frame.add_child(th)
		x0 = fsz + 30.0
	var v := VBoxContainer.new()
	v.position = Vector2(x0, 12 if r.size.y > 100 else 10)
	v.size = Vector2(r.size.x - x0 - 34, r.size.y - 20)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 3)
	b.add_child(v)
	var is_hero := r.size.y > 100
	var tl := _label(title, 22 if is_hero else 17, accent.lightened(0.1))
	tl.add_theme_constant_override("outline_size", 5)
	tl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	v.add_child(tl)
	for l in lines:
		var ll := _label(String(l), 13, Color("#ebeef8") if is_hero else Color("#bfc6e4"), false)
		ll.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(ll)
	if tag != "":
		v.add_child(_label(tag, 12, Color("#ff6b6b") if tag.contains("over") else Color("#ffd86b"), false))
	for n in v.get_children():
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var on := func(yes: bool):
		var t := b.create_tween().set_parallel()
		t.tween_property(b, "scale", Vector2.ONE * (1.025 if yes and not _title_calm() else 1.0), 0.12)
		t.tween_property(stripe, "size:x", 7.0 if yes else 3.0, 0.12)
		t.tween_property(chev, "position:x", r.size.x - (22.0 if yes else 28.0), 0.12)
		t.tween_property(chev, "modulate", Color(1.2, 1.2, 1.2, 1.0) if yes else Color(1, 1, 1, 0.65), 0.12)
		if yes:
			Sfx.play("draw", -16.0)
	b.mouse_entered.connect(func(): on.call(true))
	b.mouse_exited.connect(func(): on.call(b.has_focus()))
	b.focus_entered.connect(func(): on.call(true))
	b.focus_exited.connect(func(): on.call(false))
	b.pressed.connect(func():
		Sfx.play("click")
		cb.call())
	return b


## An animated idle loop of a critter's sheet in a TextureRect of the given size.
func _title_anim(cid: String, variant: String, sz: Vector2) -> TextureRect:
	var tr := TextureRect.new()
	tr.size = sz
	tr.custom_minimum_size = sz
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := Data.sheet(cid, "idle", variant)
	if tex == null:
		return tr
	var h := tex.get_height()
	var n := maxi(1, tex.get_width() / h)
	var at := AtlasTexture.new()
	at.atlas = tex
	at.region = Rect2(0, 0, h, h)
	tr.texture = at
	var tm := Timer.new()
	tm.wait_time = 0.16
	tm.autostart = true
	var f := [0]
	tm.timeout.connect(func():
		f[0] = (f[0] + 1) % n
		at.region = Rect2(f[0] * h, 0, h, h))
	tr.add_child(tm)
	return tr


## Museum-grade right-hand showcase stage: type-tinted spotlight, rotating ancient amber runic pedestal,
## live Let's Go Shiny sparkles, interactive prev/next browsing, & glass nameplate.
func _title_showcase(root: Control, entries: Array) -> void:
	if entries.is_empty():
		return
	var stage := Control.new()
	stage.position = Vector2(690, 146)
	stage.size = Vector2(520, 460)
	stage.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(stage)
	var cur_col := [Color("#ffd86b")]
	var cur_shiny := [false]
	var spot := TextureRect.new()
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.50)
	gt.fill_to = Vector2(0.5, 0.0)
	var gr := Gradient.new()
	gr.colors = PackedColorArray([Color(1.0, 0.84, 0.42, 0.34), Color(1.0, 0.62, 0.24, 0.10), Color(1.0, 0.5, 0.2, 0.0)])
	gr.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	gt.gradient = gr
	spot.texture = gt
	spot.size = Vector2(520, 380)
	spot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(spot)
	# Rotating Ancient Amber Runic Pedestal under the showcased Pokémon
	var ped := Control.new()
	ped.size = stage.size
	ped.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ped_t := [0.0]
	ped.draw.connect(func():
		var tt: float = ped_t[0]
		var ac: Color = cur_col[0]
		ped.draw_set_transform(Vector2(260, 318), 0.0, Vector2(1.0, 0.30))
		ped.draw_circle(Vector2.ZERO, 152.0, Color(0.02, 0.018, 0.045, 0.58))
		ped.draw_circle(Vector2.ZERO, 136.0, Color(ac.r, ac.g, ac.b, 0.16 + 0.06 * sin(tt * 2.2)))
		ped.draw_arc(Vector2.ZERO, 142.0, 0, TAU, 56, Color(ac.r, ac.g, ac.b, 0.68), 3.0)
		ped.draw_arc(Vector2.ZERO, 114.0, 0, TAU, 48, Color(1.0, 0.94, 0.72, 0.35), 1.8)
		for ri in 12:
			var a: float = TAU * float(ri) / 12.0 + tt * 0.38
			var rp := Vector2.from_angle(a) * 128.0
			ped.draw_circle(rp, 3.4, Color(ac.lightened(0.25), 0.78))
		ped.draw_set_transform(Vector2.ZERO))
	stage.add_child(ped)
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(holder)
	# Live Let's Go Shiny orbiting diamond-star overlay above the showcased Pokémon
	var fx := Control.new()
	fx.size = stage.size
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.draw.connect(func():
		if not bool(cur_shiny[0]):
			return
		var tt: float = ped_t[0]
		var cen := Vector2(260.0, 178.0)
		for si in 6:
			var ang := tt * 1.45 + float(si) * TAU / 6.0
			var sp := cen + Vector2(cos(ang) * 116.0, sin(ang) * 84.0)
			var sr := (5.0 + 4.5 * sin(tt * 4.5 + float(si) * 1.3))
			if sr > 1.0:
				var pts := PackedVector2Array([
					sp + Vector2(0, -sr * 1.6), sp + Vector2(sr * 0.42, -sr * 0.42),
					sp + Vector2(sr * 1.6, 0), sp + Vector2(sr * 0.42, sr * 0.42),
					sp + Vector2(0, sr * 1.6), sp + Vector2(-sr * 0.42, sr * 0.42),
					sp + Vector2(-sr * 1.6, 0), sp + Vector2(-sr * 0.42, -sr * 0.42),
				])
				fx.draw_colored_polygon(pts, Color(1.0, 0.95, 0.52, 0.92))
				fx.draw_circle(sp, sr * 0.35, Color.WHITE))
	stage.add_child(fx)
	if not _title_calm():
		var ptm := Timer.new()
		ptm.wait_time = 0.05
		ptm.autostart = true
		ptm.timeout.connect(func():
			ped_t[0] += 0.05
			ped.queue_redraw()
			if bool(cur_shiny[0]):
				fx.queue_redraw())
		ped.add_child(ptm)
	# Sleek frosted-glass nameplate pill below the pedestal with interactive ◀ / ▶ browse buttons
	var pill := PanelContainer.new()
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.048, 0.048, 0.092, 0.86)
	psb.border_color = Color(0.95, 0.78, 0.36, 0.58)
	psb.set_border_width_all(1)
	psb.set_corner_radius_all(14)
	psb.content_margin_left = 14
	psb.content_margin_right = 14
	psb.content_margin_top = 8
	psb.content_margin_bottom = 8
	pill.add_theme_stylebox_override("panel", psb)
	pill.position = Vector2(46, 356)
	pill.size = Vector2(428, 82)
	stage.add_child(pill)
	var ph := HBoxContainer.new()
	ph.alignment = BoxContainer.ALIGNMENT_CENTER
	ph.add_theme_constant_override("separation", 8)
	pill.add_child(ph)
	var prev_btn := Button.new()
	prev_btn.text = "◀"
	prev_btn.custom_minimum_size = Vector2(32, 46)
	prev_btn.focus_mode = Control.FOCUS_NONE
	ph.add_child(prev_btn)
	var pv := VBoxContainer.new()
	pv.alignment = BoxContainer.ALIGNMENT_CENTER
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pv.add_theme_constant_override("separation", 4)
	pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ph.add_child(pv)
	var next_btn := Button.new()
	next_btn.text = "▶"
	next_btn.custom_minimum_size = Vector2(32, 46)
	next_btn.focus_mode = Control.FOCUS_NONE
	ph.add_child(next_btn)
	prev_btn.visible = entries.size() > 1
	next_btn.visible = entries.size() > 1
	var name_l := _label("", 18, Color("#ffe59e"))
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(name_l)
	var fuse_row := HBoxContainer.new()
	fuse_row.alignment = BoxContainer.ALIGNMENT_CENTER
	fuse_row.add_theme_constant_override("separation", 8)
	fuse_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv.add_child(fuse_row)
	var idx := [0]
	var show_next := func():
		for c in holder.get_children():
			c.queue_free()
		for c2 in fuse_row.get_children():
			c2.queue_free()
		var ent: Dictionary = entries[posmod(idx[0], entries.size())]
		var cid: String = String(ent.id)
		var is_sh: bool = bool(ent.get("shiny", false))
		var variant := "shiny" if is_sh else ""
		cur_shiny[0] = is_sh
		# Dynamic primary-type accent color
		var base_key := cid.split("#")[0].split(".")[0]
		var ac := Color("#ffd86b")
		if DB.DEFS.has(base_key):
			var tps0: Array = DB.DEFS[base_key].get("types", [])
			if not tps0.is_empty():
				ac = Data.type_color(String(tps0[0])).lightened(0.18)
		cur_col[0] = ac
		psb.border_color = Color(ac.r, ac.g, ac.b, 0.65)
		gr.colors = PackedColorArray([Color(ac.r, ac.g, ac.b, 0.34), Color(ac.r, ac.g, ac.b, 0.10), Color(ac.r, ac.g, ac.b, 0.0)])
		ped.queue_redraw()
		fx.queue_redraw()
		var a := _title_anim(cid, variant, Vector2(296, 296))
		a.position = Vector2(112, 22)
		a.pivot_offset = Vector2(148, 260)
		a.modulate.a = 0.0
		a.scale = Vector2(0.88, 0.88)
		holder.add_child(a)
		var atw := a.create_tween().set_parallel(true)
		atw.tween_property(a, "modulate:a", 1.0, 0.34)
		atw.tween_property(a, "scale", Vector2.ONE, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var star_pfx := "★ " if is_sh else ""
		if "." in cid:
			var base_cid := cid.split("#")[0]
			var ps := base_cid.split(".")
			var h_name := String(DB.DEFS[ps[0]].name) if DB.DEFS.has(ps[0]) else ps[0].capitalize()
			var b_name := String(DB.DEFS[ps[1]].name) if ps.size() > 1 and DB.DEFS.has(ps[1]) else (ps[1].capitalize() if ps.size() > 1 else "")
			var lead_lbl := String(ent.get("label", ""))
			name_l.text = (star_pfx + lead_lbl.to_upper() + "  ·  FUSION") if bool(ent.get("is_lead", false)) and lead_lbl != "" else (star_pfx + "✦ %s  ·  DNA FUSION" % Fusion.fuse_name(h_name, b_name).to_upper())
			fuse_row.add_child(_title_anim(ps[0], "", Vector2(32, 32)))
			fuse_row.add_child(_label("+", 16, Color("#ffd86b")))
			fuse_row.add_child(_title_anim(ps[1] if ps.size() > 1 else ps[0], "", Vector2(32, 32)))
		else:
			var sp_name := String(DB.DEFS[cid].name) if DB.DEFS.has(cid) else cid.capitalize()
			var lead_lbl := String(ent.get("label", ""))
			name_l.text = (star_pfx + "YOUR LEAD: " + lead_lbl.to_upper()) if bool(ent.get("is_lead", false)) and lead_lbl != "" else (star_pfx + sp_name.to_upper())
			var cat := String(DB.DEFS[cid].get("category", "")) if DB.DEFS.has(cid) else ""
			var tps: Array = DB.DEFS[cid].get("types", []) if DB.DEFS.has(cid) else []
			var sub_s := (cat + "  ·  " if cat != "" else "") + "/".join(tps)
			if sub_s != "":
				fuse_row.add_child(_label(sub_s, 13, Color("#d4c8a8"), false))
	show_next.call()
	var tm: Timer = null
	if entries.size() > 1:
		tm = Timer.new()
		tm.wait_time = 4.8
		tm.autostart = true
		tm.timeout.connect(func():
			idx[0] += 1
			show_next.call())
		stage.add_child(tm)
		prev_btn.pressed.connect(func():
			Sfx.play("draw", -12.0)
			idx[0] -= 1
			show_next.call()
			if tm:
				tm.start())
		next_btn.pressed.connect(func():
			Sfx.play("draw", -12.0)
			idx[0] += 1
			show_next.call()
			if tm:
				tm.start())


## Slow amber embers rising over the title backdrop.
func _title_embers(root: Control) -> void:
	var p := CPUParticles2D.new()
	p.position = Vector2(640, 740)
	p.amount = 40
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(660, 10)
	p.direction = Vector2(0, -1)
	p.spread = 12.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 40.0
	p.initial_velocity_max = 90.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 3.5
	var cr := Gradient.new()
	cr.colors = PackedColorArray([Color(1.0, 0.75, 0.3, 0.0), Color(1.0, 0.6, 0.2, 0.8), Color(1.0, 0.4, 0.1, 0.0)])
	cr.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	p.color_ramp = cr
	root.add_child(p)


func _options() -> void:
	var g := gs if gs else (GameState.load_save() if GameState.has_save() else GameState.new())
	_modal(func(v: VBoxContainer, m: Control):
		v.add_child(_label("Options", 30, Color("#ffcf3f")))
		var ah := CheckButton.new()
		ah.text = "Auto Hold Back vs uncaught Pokémon"
		ah.button_pressed = g.options.get("auto_hold_back", true)
		ah.toggled.connect(func(on): g.options.auto_hold_back = on)
		v.add_child(ah)
		var pt := CheckButton.new()
		pt.text = "Party picker auto-picks after 30 s"
		pt.button_pressed = float(g.options.get("pick_timeout", 0)) > 0
		pt.toggled.connect(func(on): g.options.pick_timeout = 30.0 if on else 0.0)
		v.add_child(pt)
		var ar := CheckButton.new()
		ar.text = "Auto-run with the Running Boots (hold Shift to walk)"
		ar.button_pressed = g.options.get("auto_run", false)
		ar.toggled.connect(func(on): g.options.auto_run = on)
		v.add_child(ar)
		var es := CheckButton.new()
		es.text = "Exp. Share (benched party Pokémon also gain XP)"
		es.button_pressed = g.options.get("exp_share", true)
		es.toggled.connect(func(on): g.options.exp_share = on)
		v.add_child(es)
		var cc := CheckButton.new()
		cc.text = "Calm camera (smaller screen shake and flashes)"
		cc.button_pressed = g.options.get("calm_camera", false)
		cc.toggled.connect(func(on): g.options.calm_camera = on)
		var mn := CheckButton.new()
		mn.text = "Start battles in Manual (you steer; Tab switches)"
		mn.button_pressed = g.options.get("manual", false)
		mn.toggled.connect(func(on): g.options.manual = on)
		v.add_child(mn)
		v.add_child(cc)
		var fol := CheckButton.new()
		fol.text = "Partner follows you on the map"
		fol.button_pressed = g.options.get("follower", true)
		fol.toggled.connect(func(on): g.options.follower = on)
		v.add_child(fol)
		var asv := CheckButton.new()
		asv.text = "Autosave after trainer battles"
		asv.button_pressed = g.options.get("autosave", true)
		asv.toggled.connect(func(on): g.options.autosave = on)
		v.add_child(asv)
		var bl := CheckButton.new()
		bl.text = "Bloom (soft glow on beams and flashes)"
		bl.button_pressed = g.options.get("bloom", true)
		bl.toggled.connect(func(on): g.options.bloom = on)
		v.add_child(bl)
		var ts := OptionButton.new()
		for k in ["slow", "normal", "fast", "instant"]:
			ts.add_item("Text speed: " + k)
		ts.selected = ["slow", "normal", "fast", "instant"].find(String(g.options.get("text_speed", "normal")))
		ts.item_selected.connect(func(i): g.options.text_speed = ["slow", "normal", "fast", "instant"][i])
		v.add_child(ts)
		v.add_child(_label("Tab: turbo speed 1x/2x/3x  ·  F5: quick save", 13, Color("#9aa0cf"), false))
		var snd := CheckButton.new()
		snd.text = "Sound and music"
		snd.button_pressed = not Sfx.muted
		snd.toggled.connect(func(on): Sfx.set_muted(not on))
		v.add_child(snd)
		for row in [["Music volume", "music"], ["Sound effects and cries", "sfx"]]:
			var h := HBoxContainer.new()
			v.add_child(h)
			var l := _label(row[0], 14, Color.WHITE, false)
			l.custom_minimum_size = Vector2(220, 0)
			h.add_child(l)
			var sl := HSlider.new()
			sl.min_value = 0
			sl.max_value = 100
			sl.step = 5
			sl.custom_minimum_size = Vector2(260, 24)
			sl.value = (Sfx.music_vol if row[1] == "music" else Sfx.sfx_vol) * 100.0
			var vl := _label("%d%%" % int(sl.value), 13, Color("#80deea"), false)
			sl.value_changed.connect(func(x):
				vl.text = "%d%%" % int(x)
				if row[1] == "music":
					Sfx.set_volumes(x / 100.0, Sfx.sfx_vol)
				else:
					Sfx.set_volumes(Sfx.music_vol, x / 100.0)
					Sfx.play("click"))
			h.add_child(sl)
			h.add_child(vl)
		var close_opt := func():
			if GameState.has_save() and g != null and gs == null:
				g.save()
			m.queue_free()
		m.set_meta("esc_close", close_opt)
		_button("Done", v, close_opt, true))


func _extras() -> void:
	_modal(func(v: VBoxContainer, m: Control):
		v.add_child(_label("Extras", 30, Color("#ffcf3f")))
		_button("Strata Tower (solo runs) - best floor %d" % int(_tower_best()), v, func():
			m.queue_free()
			strata_tower())
		_button("Training Dojo (practise against a dummy)", v, func():
			m.queue_free()
			training_dojo())
		_button("Catch & Evolve Cup (bracket: win, catch, evolve) - %d cups won" % int(_ce_stats().get_value("cup", "won", 0)), v, func():
			m.queue_free()
			catch_evolve())
		_button("Poké Grid (daily 3x3 quiz)", v, func():
			m.queue_free()
			critter_grid())
		_button("Circuit Exhibition (8-trainer auto-battle)", v, func(): _go_main("circuit"))
		_button("Battle demo", v, func(): _go_main("demo"))
		_button("Shiny dex", v, func():
			m.queue_free()
			_shiny_dex())
		var close_slots := func():
			if is_instance_valid(m):
				m.queue_free()
			if world != null:
				busy = false
		m.set_meta("esc_close", close_slots)
		_button("← Back  [Esc]" if world != null else "← Back to Title  [Esc]", v, close_slots))


func _go_main(mode: String) -> void:
	var mm = load("res://scripts/view/main.gd")
	mm.start_mode = mode
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _shiny_dex() -> void:
	var g := gs if gs else GameState.load_save()
	var found: Dictionary = g.shiny_dex if g else {}
	_modal(func(v: VBoxContainer, m: Control):
		v.add_child(_label("Shiny dex  (%d found)" % found.size(), 28, Color("#ffcf3f")))
		v.add_child(_label("Shiny Pokémon are rare palette variants: about 1 in %d wild Pokémon, 1 in %d Primals." % [int(DB.RPG.shiny_odds), int(DB.RPG.primal_shiny_odds)], 13, Color("#9aa0cf"), false))
		var grid := GridContainer.new()
		grid.columns = 10
		v.add_child(grid)
		for c in DB.DEFS.values():
			var tr := TextureRect.new()
			tr.custom_minimum_size = Vector2(56, 56)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			var tex := Data.sheet(c.id, "idle", "shiny")
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(0, 0, tex.get_height(), tex.get_height())
			tr.texture = at
			tr.modulate = Color.WHITE if found.has(c.id) else Color(0, 0, 0, 0.6)
			tr.tooltip_text = c.name if found.has(c.id) else "???"
			grid.add_child(tr)
		var close_slots := func():
			if is_instance_valid(m):
				m.queue_free()
			if world != null:
				busy = false
		m.set_meta("esc_close", close_slots)
		_button("← Back  [Esc]" if world != null else "← Back to Title  [Esc]", v, close_slots))


## Three save slots: load one, start a new game in one, or delete one (asks twice).
func _slots_menu(pick_for_new := false) -> void:
	_modal(func(v: VBoxContainer, m: Control):
		v.add_child(_label("Choose a slot for your new game" if pick_for_new else "Save Slots", 26, Color("#ffcf3f")))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		v.add_child(row)
		var latest := GameState.latest_slot() if GameState.has_save() else -1
		for sl in range(1, GameState.SLOTS + 1):
			var sm := GameState.slot_summary(sl)
			var card := _panel(Color(0.07, 0.08, 0.13, 0.96), Color("#ff9e1b") if sl == latest else Color("#363b6e"))
			card.custom_minimum_size = Vector2(300, 250)
			row.add_child(card)
			var cv := VBoxContainer.new()
			cv.add_theme_constant_override("separation", 6)
			card.add_child(cv)
			cv.add_child(_label("SLOT %d%s" % [sl, "   · latest" if sl == latest else ""], 14, Color("#ffbe3b") if sm.exists else Color("#7d82b3"), false))
			if sm.exists:
				cv.add_child(_label(String(sm.name), 24, Color.WHITE))
				var place := String(DB._read("res://world/maps/%s.json" % sm.map).get("name", "")) if sm.map != "" and FileAccess.file_exists("res://world/maps/%s.json" % sm.map) else ""
				cv.add_child(_label("Badges %d   ·   Team %d" % [sm.badges, sm.team], 14, Color("#ffe082"), false))
				if int(sm.get("ng_plus", 0)) > 0:
					var ng_n := int(sm.get("ng_plus", 1))
					cv.add_child(_label("★ NEW GAME+" if ng_n == 1 else "★ NEW GAME+ (%d)" % ng_n, 13, Color("#ffd54f"), false))
				if sm.get("one_life", false):
					cv.add_child(_label(("Extinction Mode over · %d lost" if sm.run_over else "Extinction Mode · %d lost") % int(sm.lost), 13, Color("#ff5252") if sm.run_over else Color("#ffab40"), false))
				cv.add_child(_label("Lead: %s Lv%d" % [sm.lead, sm.lead_lv] if sm.lead_lv > 0 else "No Pokémon yet", 14, Color("#80deea"), false))
				if place != "":
					cv.add_child(_label(place, 13, Color("#c3c8e8"), false))
				var secs := int(sm.play_seconds)
				var when := "Saved " + Time.get_datetime_string_from_unix_time(int(sm.saved_at) + int(Time.get_time_zone_from_system().bias) * 60, true).substr(0, 16) if sm.saved_at > 0 else ""
				cv.add_child(_label("Play time %d:%02d   %s" % [secs / 3600, (secs / 60) % 60, when], 12, Color("#9aa0cf"), false))
				var sp := Control.new()
				sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
				cv.add_child(sp)
				if not pick_for_new:
					_button("Load", cv, func():
						m.queue_free()
						busy = false
						gs = GameState.load_save(sl)
						if gs == null:
							toast("Slot %d couldn't be read." % sl)
							return
						if not gs.quests.has("amber_chain"):
							gs.quests["amber_chain"] = 0
						if not gs.quests.has("legendary_fossils"):
							gs.quests["legendary_fossils"] = 0
						if gs.flags.get("run_over", false):
							await _memorial_menu(true)
							gs = null
							title_screen()
							return
						enter_map(gs.map, gs.pos, gs.facing)
						toast("Loaded Slot %d!" % sl), true)
				var h := HBoxContainer.new()
				cv.add_child(h)
				if int(sm.get("total_caught", 0)) > 0:
					var src_sl := sl
					_button("New Game+", h, func():
						m.queue_free()
						_modal(func(v2: VBoxContainer, m2: Control):
							v2.add_child(_label("Start New Game+ from Slot %d (%s · %d Pokémon)?" % [src_sl, sm.name, int(sm.get("total_caught", 0))], 18, Color("#ffd54f")))
							v2.add_child(_label("All Pokémon from this save transfer to your PC Box at Lv5 (first-stage form, keeping shinies, held items, outfits & Dex). Choose a slot:", 13, Color("#c8cee8"), false))
							var h2 := HBoxContainer.new()
							v2.add_child(h2)
							for dst in range(1, GameState.SLOTS + 1):
								var dsm := GameState.slot_summary(dst)
								var dlbl := "Slot %d (%s)" % [dst, String(dsm.name) if dsm.exists else "Empty"]
								var dst_cap := dst
								_button(dlbl, h2, func():
									m2.queue_free()
									GameState.slot = dst_cap
									new_game(src_sl), not dsm.exists)
							_button("Cancel", v2, func(): m2.queue_free())))
				_button("New game here", h, func():
					m.queue_free()
					_modal(func(v2: VBoxContainer, m2: Control):
						v2.add_child(_label("Start a new game in slot %d? %s's save there will be replaced." % [sl, sm.name], 18))
						var h2 := HBoxContainer.new()
						v2.add_child(h2)
						_button("Start new", h2, func():
							m2.queue_free()
							GameState.slot = sl
							new_game(), true)
						_button("Back", h2, func(): m2.queue_free())))
				_button("Delete", h, func():
					_modal(func(v2: VBoxContainer, m2: Control):
						v2.add_child(_label("Delete slot %d (%s, %d badges)? This can't be undone." % [sl, sm.name, sm.badges], 18, Color("#ff8a8a")))
						var h2 := HBoxContainer.new()
						v2.add_child(h2)
						_button("Delete forever", h2, func():
							GameState.delete_slot(sl)
							m2.queue_free()
							m.queue_free()
							title_screen()
							toast("Slot %d deleted." % sl))
						_button("Keep it", h2, func(): m2.queue_free(), true)))
			else:
				var sp2 := Control.new()
				sp2.size_flags_vertical = Control.SIZE_EXPAND_FILL
				cv.add_child(sp2)
				var el := _label("— empty —", 16, Color("#7d82b3"), false)
				el.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				cv.add_child(el)
				var sp3 := Control.new()
				sp3.size_flags_vertical = Control.SIZE_EXPAND_FILL
				cv.add_child(sp3)
				_button("Start a new game", cv, func():
					m.queue_free()
					GameState.slot = sl
					new_game(), true)
		var close_slots := func():
			if is_instance_valid(m):
				m.queue_free()
			if world != null:
				busy = false
		m.set_meta("esc_close", close_slots)
		_button("← Back  [Esc]" if world != null else "← Back to Title  [Esc]", v, close_slots))


func _continue() -> void:
	gs = GameState.load_save()
	if gs == null:
		toast("The save file couldn't be read.")
		return
	if not gs.quests.has("amber_chain"):
		gs.quests["amber_chain"] = 0
	if not gs.quests.has("legendary_fossils"):
		gs.quests["legendary_fossils"] = 0
	if gs.flags.get("run_over", false):   # a finished One-Life Run: show the Memorial, no playing on
		await _memorial_menu(true)
		gs = null
		title_screen()
		return
	enter_map(gs.map, gs.pos, gs.facing)


func _new_game_confirm() -> void:
	if GameState.has_save():
		_slots_menu(true)   # pick an empty slot, or replace one (it asks first)
	else:
		GameState.slot = 1
		new_game()


## Sleek side-by-side glass card selector for New Game / Extinction Mode / New Game+.
## Each card dict: {title, tag, icon, accent, bullets: Array[String], cta}. Returns index, or -1 for Back.
func _pick_mode_cards(heading: String, subheading: String, cards: Array) -> int:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.035, 0.045, 0.085, 0.96)
	root.add_child(bg)

	# Subtle warm amber radial header glow
	var top_glow := ColorRect.new()
	top_glow.position = Vector2(0, 0)
	top_glow.size = Vector2(1280, 170)
	top_glow.color = Color(0.14, 0.11, 0.06, 0.28)
	top_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_glow)

	var v := VBoxContainer.new()
	v.position = Vector2(60, 44)
	v.size = Vector2(1160, 632)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 18)
	root.add_child(v)

	var hdr := _label(heading, 34, Color("#ffcf3f"))
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hdr)
	var sub := _label(subheading, 15, Color("#b6c0e4"), false)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	v.add_child(row)

	var picked := {"idx": -2}
	var card_w := 340 if cards.size() >= 3 else 390
	var first_btn: Button = null

	for i in cards.size():
		var cd: Dictionary = cards[i]
		var accent: Color = cd.get("accent", Color("#ffcf3f"))
		var b := Button.new()
		b.custom_minimum_size = Vector2(card_w, 376)
		b.focus_mode = Control.FOCUS_ALL
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.095, 0.16, 0.94)
		sb.border_color = Color(accent.r, accent.g, accent.b, 0.45)
		sb.set_border_width_all(2)
		sb.border_width_top = 6
		sb.set_corner_radius_all(16)
		sb.set_content_margin_all(22)
		sb.shadow_color = Color(0, 0, 0, 0.42)
		sb.shadow_size = 14
		var sh := sb.duplicate()
		sh.bg_color = Color(0.11, 0.13, 0.22, 0.98)
		sh.border_color = accent
		sh.set_border_width_all(3)
		sh.border_width_top = 7
		sh.shadow_color = Color(accent.r, accent.g, accent.b, 0.30)
		sh.shadow_size = 20
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sh)
		b.add_theme_stylebox_override("focus", sh)
		b.add_theme_stylebox_override("pressed", sh)

		var cv := VBoxContainer.new()
		cv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cv.add_theme_constant_override("separation", 10)
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(cv)

		# Tag pill
		var tag_p := PanelContainer.new()
		tag_p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		tag_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tsb := StyleBoxFlat.new()
		tsb.bg_color = Color(accent.r, accent.g, accent.b, 0.18)
		tsb.border_color = Color(accent.r, accent.g, accent.b, 0.55)
		tsb.set_border_width_all(1)
		tsb.set_corner_radius_all(8)
		tsb.content_margin_left = 12
		tsb.content_margin_right = 12
		tsb.content_margin_top = 4
		tsb.content_margin_bottom = 4
		tag_p.add_theme_stylebox_override("panel", tsb)
		var tag_l := _label(String(cd.get("tag", "")), 11, accent.lightened(0.2), false)
		tag_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag_p.add_child(tag_l)
		cv.add_child(tag_p)

		# Icon glyph
		var ico := _label(String(cd.get("icon", "✦")), 42, accent)
		ico.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(ico)

		# Card Title
		var ttl := _label(String(cd.get("title", "")), 22, Color.WHITE)
		ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ttl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(ttl)

		# Subtle divider
		var div := ColorRect.new()
		div.custom_minimum_size = Vector2(0, 2)
		div.color = Color(accent.r, accent.g, accent.b, 0.25)
		div.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(div)

		# Crisp short bullet list
		var bv := VBoxContainer.new()
		bv.add_theme_constant_override("separation", 8)
		bv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(bv)
		for line in cd.get("bullets", []):
			var bl := _label("•  " + String(line), 14, Color("#dce2f7"), false)
			bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bv.add_child(bl)

		var sp := Control.new()
		sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(sp)

		# Bottom CTA pill
		var cta_p := PanelContainer.new()
		cta_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var csb := StyleBoxFlat.new()
		csb.bg_color = Color(accent.r, accent.g, accent.b, 0.22)
		csb.border_color = accent
		csb.set_border_width_all(1)
		csb.set_corner_radius_all(10)
		csb.content_margin_top = 8
		csb.content_margin_bottom = 8
		cta_p.add_theme_stylebox_override("panel", csb)
		var cta_l := _label(String(cd.get("cta", "SELECT")), 14, Color.WHITE)
		cta_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cta_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cta_p.add_child(cta_l)
		cv.add_child(cta_p)

		var idx_cap := i
		b.pressed.connect(func():
			Sfx.play("click")
			picked.idx = idx_cap)
		row.add_child(b)
		if first_btn == null:
			first_btn = b

	var back_row := HBoxContainer.new()
	back_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(back_row)
	var cancel_fn := func():
		Sfx.play("click")
		picked.idx = -1
	_button("← Back to Title  [Esc]", back_row, cancel_fn)
	root.set_meta("esc_close", cancel_fn)

	if first_btn != null:
		first_btn.grab_focus()
	while picked.idx == -2:
		await get_tree().process_frame
		if Input.is_action_just_pressed("ui_cancel"):
			picked.idx = -1
	if is_instance_valid(root):
		root.queue_free()
	return int(picked.idx)


func new_game(ng_src_slot := 0) -> void:
	gs = GameState.new()
	gs.quests["amber_chain"] = 0
	gs.quests["legendary_fossils"] = 0
	DB.reset_uid()
	_clear_layer()
	var ng_sources: Array = []
	for s_i in range(1, GameState.SLOTS + 1):
		var s_sum := GameState.slot_summary(s_i)
		if s_sum.exists and int(s_sum.get("total_caught", 0)) > 0:
			ng_sources.append({"slot": s_i, "name": String(s_sum.name), "count": int(s_sum.get("total_caught", 0))})
	var carried_count := 0
	var normal_card := {
		"title": "Normal Adventure",
		"tag": "CLASSIC CAMPAIGN",
		"icon": "✦",
		"accent": Color("#60d884"),
		"bullets": [
			"Explore Primova & separate Hoenn",
			"Catch & fuse freely in every area",
			"Heal & retry after any defeat"
		],
		"cta": "BEGIN ADVENTURE"
	}
	var extinct_card := {
		"title": "Extinction Mode",
		"tag": "HARDCORE CHALLENGE",
		"icon": "✝",
		"accent": Color("#ff5e6c"),
		"bullets": [
			"Fainted Pokémon are lost forever",
			"1st wild encounter per area only",
			"Shinies bypass the catch limit"
		],
		"cta": "ENTER EXTINCTION"
	}
	if ng_src_slot > 0:
		var ng_normal := normal_card.duplicate(true)
		ng_normal.bullets = [
			"All previous Pokémon in your PC Box",
			"Reset to Lv.5 base forms",
			"Keep Shinies, Items, Outfits & Dex"
		]
		var ng_rule := await _pick_mode_cards("NEW GAME+", "Choose your ruleset for this New Game+ run", [ng_normal, extinct_card])
		if ng_rule < 0:
			gs = null
			title_screen()
			return
		gs.options.one_life = ng_rule == 1
		carried_count = GameState.ng_plus_import(ng_src_slot, gs)
	else:
		var mode_cards: Array = [normal_card, extinct_card]
		if not ng_sources.is_empty():
			mode_cards.append({
				"title": "New Game+",
				"tag": "INFINITE FUSION NG+",
				"icon": "★",
				"accent": Color("#ffcf3f"),
				"bullets": [
					"Import all caught Pokémon to PC Box",
					"De-evolved to Lv.5 first-stage forms",
					"Keep Shinies, Held Items & Dex"
				],
				"cta": "START NEW GAME+"
			})
		var mode := await _pick_mode_cards("CHOOSE YOUR MODE", "Select how you want to experience Pokémon: Amber Epoch", mode_cards)
		if mode < 0:
			gs = null
			title_screen()
			return
		if not ng_sources.is_empty() and mode == 2:
			var pick_slot: int = int(ng_sources[0].slot)
			if ng_sources.size() > 1:
				var sl_opts: Array = []
				for src in ng_sources:
					sl_opts.append("Slot %d — %s (%d Pokémon)" % [int(src.slot), String(src.name), int(src.count)])
				sl_opts.append("← Back to Title")
				var spick := await _choice("Import previously caught Pokémon from which save?", sl_opts)
				if spick == sl_opts.size() - 1:
					gs = null
					title_screen()
					return
				pick_slot = int(ng_sources[spick].slot)
			var ng_normal2 := normal_card.duplicate(true)
			ng_normal2.bullets = [
				"All previous Pokémon in your PC Box",
				"Reset to Lv.5 base forms",
				"Keep Shinies, Items, Outfits & Dex"
			]
			var ng_rule2 := await _pick_mode_cards("NEW GAME+ RULES", "Choose Standard or Extinction rules for your New Game+", [ng_normal2, extinct_card])
			if ng_rule2 < 0:
				gs = null
				title_screen()
				return
			gs.options.one_life = ng_rule2 == 1
			carried_count = GameState.ng_plus_import(pick_slot, gs)
		else:
			gs.options.one_life = mode == 1
	_clear_layer()
	Sfx.music("music_intro")
	# 2. B2W2-style Professor Von Valencius Introduction Stage
	var stage_root := Control.new()
	stage_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(stage_root)

	var stage_bg := TextureRect.new()
	if ResourceLoader.exists("res://art/ui/intro_stage_bg.png"):
		stage_bg.texture = load("res://art/ui/intro_stage_bg.png")
	stage_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stage_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	stage_bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	stage_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_root.add_child(stage_bg)

	# Dynamic spotlight & rotating runic dais halo + floating golden amber motes
	var spot_col := [Color("#ffd86b")]
	var stage_t := [0.0]
	var motes: Array[Dictionary] = []
	var mrng := RandomNumberGenerator.new()
	mrng.seed = 4421
	for mi in 28:
		motes.append({"x": mrng.randf_range(80.0, 1200.0), "y": mrng.randf_range(20.0, 680.0), "vy": mrng.randf_range(14.0, 36.0), "r": mrng.randf_range(1.8, 3.8), "ph": mrng.randf_range(0.0, TAU)})
	var stage_fx := Control.new()
	stage_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_fx.draw.connect(func():
		var tt: float = stage_t[0]
		var ac: Color = spot_col[0]
		# Top volumetric spotlight cone hugging the dais
		var pulse := 0.85 + 0.15 * sin(tt * 2.2)
		stage_fx.draw_colored_polygon(PackedVector2Array([
			Vector2(500.0, 0.0), Vector2(780.0, 0.0), Vector2(960.0, 560.0), Vector2(320.0, 560.0)
		]), Color(ac.r, ac.g, ac.b, 0.11 * pulse))
		# Rotating subtle golden-accent ring hugging the studio floor dais
		stage_fx.draw_set_transform(Vector2(640.0, 512.0), 0.0, Vector2(1.0, 0.27))
		stage_fx.draw_arc(Vector2.ZERO, 248.0, 0.0, TAU, 64, Color(ac.r, ac.g, ac.b, 0.55 * pulse), 3.0)
		stage_fx.draw_arc(Vector2.ZERO, 212.0, 0.0, TAU, 56, Color(1.0, 0.96, 0.82, 0.28), 1.8)
		for ri in 12:
			var ang := tt * 0.35 + float(ri) * TAU / 12.0
			stage_fx.draw_circle(Vector2.from_angle(ang) * 230.0, 4.0, Color(ac.lightened(0.25), 0.75))
		stage_fx.draw_set_transform(Vector2.ZERO)
		# Floating luminous amber/emerald dust motes
		for m_i in motes:
			var my: float = fposmod(float(m_i.y) - tt * float(m_i.vy), 700.0)
			var mx: float = float(m_i.x) + sin(tt * 1.2 + float(m_i.ph)) * 16.0
			var ma := (0.35 + 0.35 * sin(tt * 3.0 + float(m_i.ph)))
			stage_fx.draw_circle(Vector2(mx, my), float(m_i.r), Color(ac.lightened(0.2), ma)))
	stage_root.add_child(stage_fx)
	var fx_tm := Timer.new()
	fx_tm.wait_time = 0.05
	fx_tm.autostart = true
	fx_tm.timeout.connect(func():
		stage_t[0] += 0.05
		stage_fx.queue_redraw())
	stage_fx.add_child(fx_tm)

	# Act 1: Brief Primova Crest Prologue Card
	var intro_banner := VBoxContainer.new()
	intro_banner.alignment = BoxContainer.ALIGNMENT_CENTER
	intro_banner.add_theme_constant_override("separation", 10)
	intro_banner.position = Vector2(340, 175)
	intro_banner.size = Vector2(600, 260)
	intro_banner.modulate.a = 0.0
	intro_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_root.add_child(intro_banner)
	if ResourceLoader.exists("res://art/ui/title_crest.png"):
		var ic := TextureRect.new()
		ic.texture = load("res://art/ui/title_crest.png")
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(180, 130)
		intro_banner.add_child(ic)
	var ib_eye := _label("✦   T H E   P R I M O V A   R E G I O N   ✦", 14, Color("#7cf4c0"), false)
	ib_eye.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intro_banner.add_child(ib_eye)
	var ib_ttl := _label("POKÉMON: AMBER EPOCH", 38, Color("#ffecaa"))
	ib_ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intro_banner.add_child(ib_ttl)
	var ib_tw := intro_banner.create_tween()
	ib_tw.tween_property(intro_banner, "modulate:a", 1.0, 0.55)
	ib_tw.tween_interval(1.1)
	ib_tw.tween_property(intro_banner, "modulate:a", 0.0, 0.5)
	await ib_tw.finished
	intro_banner.queue_free()

	# Act 2: Full-Body Professor Von Valencius on the Spotlight Dais
	var actor := TextureRect.new()
	var prof_tex := Data.showdown_tex("professor")
	actor.texture = prof_tex if prof_tex != null else Data.portrait_tex("professor")
	actor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	actor.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	actor.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	actor.size = Vector2(320, 340)
	actor.position = Vector2(480, 185)
	actor.pivot_offset = Vector2(160, 320)
	actor.modulate.a = 0.0
	actor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_root.add_child(actor)
	var a_in := actor.create_tween().set_parallel(true)
	a_in.tween_property(actor, "modulate:a", 1.0, 0.75)
	a_in.tween_property(actor, "position:y", 174.0, 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await a_in.finished
	# Subtle living idle breath on full-body character
	var breath := actor.create_tween().set_loops()
	breath.tween_property(actor, "scale", Vector2(1.015, 0.99), 1.8).set_trans(Tween.TRANS_SINE)
	breath.tween_property(actor, "scale", Vector2.ONE, 1.8).set_trans(Tween.TRANS_SINE)

	var lines: Array = Story.SCENES.intro_welcome
	await say(lines.slice(0, 3))

	# Act 3: Animated Spinning Poké Ball Toss -> Live Animated Ambrix bounces onto the dais!
	var slide_p := actor.create_tween()
	slide_p.tween_property(actor, "position:x", 392.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await slide_p.finished

	var ball_fx := Control.new()
	ball_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ball_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ball_prog := [0.0]
	var ball_burst := [0.0]
	ball_fx.draw.connect(func():
		var p: float = ball_prog[0]
		if p > 0.0 and p < 1.0:
			var bx := lerpf(565.0, 760.0, p)
			var by := lerpf(315.0, 448.0, p) - sin(p * PI) * 140.0
			var rot := p * TAU * 3.0
			ball_fx.draw_set_transform(Vector2(bx, by), rot)
			ball_fx.draw_circle(Vector2.ZERO, 16.0, Color("#1b1a24"))
			ball_fx.draw_arc(Vector2.ZERO, 14.0, PI, TAU, 24, Color("#f09b28"), 8.0)
			ball_fx.draw_arc(Vector2.ZERO, 14.0, 0.0, PI, 24, Color("#f4f2ec"), 8.0)
			ball_fx.draw_rect(Rect2(-15, -2.5, 30, 5), Color("#1b1a24"))
			ball_fx.draw_circle(Vector2.ZERO, 5.5, Color("#ffd86b"))
			ball_fx.draw_set_transform(Vector2.ZERO)
		var b: float = ball_burst[0]
		if b > 0.0 and b < 1.0:
			var cen := Vector2(760.0, 412.0)
			var alpha := 1.0 - b
			ball_fx.draw_circle(cen, 20.0 + b * 130.0, Color(1.0, 0.90, 0.48, alpha * 0.65))
			ball_fx.draw_arc(cen, 24.0 + b * 175.0, 0.0, TAU, 48, Color(0.42, 0.98, 0.74, alpha * 0.95), 5.0)
			for si in 8:
				var ang := float(si) * TAU / 8.0 + b * 1.4
				var sp := cen + Vector2.from_angle(ang) * (32.0 + b * 135.0)
				ball_fx.draw_circle(sp, 5.5 * alpha, Color("#fff2aa", alpha)))
	stage_root.add_child(ball_fx)
	Sfx.play("draw")
	var bt := 0.0
	while bt < 0.52:
		bt += get_process_delta_time()
		ball_prog[0] = clampf(bt / 0.52, 0.0, 1.0)
		ball_fx.queue_redraw()
		await get_tree().process_frame
	ball_prog[0] = 1.0
	spot_col[0] = Color("#62f0b4")
	Sfx.play("summon")
	Sfx.play("cry_ambrix", -2.0)
	var partner_id := "ambrix" if DB.DEFS.has("ambrix") else "rexlet"
	var partner_anim := _title_anim(partner_id, "", Vector2(188, 188))
	partner_anim.position = Vector2(666, 304)
	partner_anim.pivot_offset = Vector2(94, 170)
	partner_anim.scale = Vector2(0.12, 0.12)
	stage_root.add_child(partner_anim)
	var ptw := partner_anim.create_tween()
	ptw.tween_property(partner_anim, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var ft := 0.0
	while ft < 0.48:
		ft += get_process_delta_time()
		ball_burst[0] = clampf(ft / 0.48, 0.0, 1.0)
		ball_fx.queue_redraw()
		await get_tree().process_frame
	ball_fx.queue_free()
	var hop := partner_anim.create_tween().set_loops()
	hop.tween_property(partner_anim, "position:y", 294.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	hop.tween_property(partner_anim, "position:y", 304.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await say(lines.slice(3))

	# Act 4: Full-Stage Stylized B2W2 Character Creation
	spot_col[0] = Color("#72c8ff")
	actor.create_tween().tween_property(actor, "modulate:a", 0.15, 0.3)
	partner_anim.create_tween().tween_property(partner_anim, "modulate:a", 0.15, 0.3)
	await _character_creation()
	# Show your newly chosen Trainer standing proudly in the spotlight!
	actor.texture = Data.showdown_tex(gs.look, "you")
	actor.position = Vector2(480, 174)
	actor.modulate.a = 0.0
	partner_anim.visible = false
	spot_col[0] = Color("#ffd86b")
	actor.create_tween().tween_property(actor, "modulate:a", 1.0, 0.45)
	await scene("intro_confirm")

	# Act 5: Full-Body Rival Rowan Spotlight Showcase + Inline Name Card
	var out_me := actor.create_tween().set_parallel(true)
	out_me.tween_property(actor, "position:x", 360.0, 0.32)
	out_me.tween_property(actor, "modulate:a", 0.0, 0.32)
	await out_me.finished
	spot_col[0] = Color("#ff5b6c")
	var rowan_tex := Data.showdown_tex("rowan")
	actor.texture = rowan_tex if rowan_tex != null else Data.portrait_tex("rowan")
	actor.position = Vector2(580, 174)
	Sfx.play("draw", -6.0)
	var in_r := actor.create_tween().set_parallel(true)
	in_r.tween_property(actor, "position:x", 480.0, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	in_r.tween_property(actor, "modulate:a", 1.0, 0.42)
	await in_r.finished
	await scene("intro_rival")
	gs.rival_name = await _intro_ask_name("What is your rival's name?", "Rowan", ["Rowan", "Hugh", "Silver", "Blue", "Axel"], Color("#ff6b7a"))
	await scene("intro_rival_confirm")

	# Act 6: B2W2 Heroic Send-Off into Ambercrest City
	spot_col[0] = Color("#ffd86b")
	actor.texture = prof_tex if prof_tex != null else Data.portrait_tex("professor")
	actor.position = Vector2(480, 174)
	await scene("intro_sendoff")

	# Trainer steps into center spotlight -> morphs into live animated overworld walker -> radiant golden portal!
	var out_p := actor.create_tween()
	out_p.tween_property(actor, "modulate:a", 0.0, 0.38)
	await out_p.finished
	actor.texture = Data.showdown_tex(gs.look, "you")
	actor.scale = Vector2(0.92, 0.92)
	var in_hero := actor.create_tween().set_parallel(true)
	in_hero.tween_property(actor, "modulate:a", 1.0, 0.4)
	in_hero.tween_property(actor, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await in_hero.finished
	await get_tree().create_timer(0.32).timeout

	var walker := _intro_walk_preview(gs.look, Vector2(148, 148))
	walker.position = Vector2(566, 310)
	walker.pivot_offset = Vector2(74, 128)
	walker.modulate.a = 0.0
	stage_root.add_child(walker)
	var portal_flash := ColorRect.new()
	portal_flash.color = Color(1.0, 0.96, 0.84, 0.0)
	portal_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_root.add_child(portal_flash)
	Sfx.play("evolve")
	var tw := create_tween().set_parallel(true)
	tw.tween_property(actor, "modulate:a", 0.0, 0.45)
	tw.tween_property(actor, "scale", Vector2(0.45, 0.45), 0.45)
	tw.tween_property(walker, "modulate:a", 1.0, 0.35).set_delay(0.18)
	tw.tween_property(walker, "scale", Vector2(0.28, 0.28), 1.25).set_delay(0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(portal_flash, "color:a", 1.0, 1.35).set_delay(0.35)
	await tw.finished
	_clear_layer()
	var st: Dictionary = DB._read("res://world/world.json").start
	enter_map(st.map, Vector2i(int(st.pos[0]), int(st.pos[1])), st.facing)
	if carried_count > 0:
		gs.save()
		toast("★ New Game+! %d Pokémon (reset to Lv5 base form) are waiting in your PC Box!" % carried_count)


## Live 4-frame animated down-facing overworld walking sprite preview (from *_walk.png 4x4 sheet).
func _intro_walk_preview(sprite_id: String, sz: Vector2) -> TextureRect:
	var tr := TextureRect.new()
	tr.size = sz
	tr.custom_minimum_size = sz
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wtex := Data.world_tex(sprite_id + "_walk")
	if wtex != null:
		var cw := float(wtex.get_width()) / 4.0
		var ch := float(wtex.get_height()) / 4.0
		var at := AtlasTexture.new()
		at.atlas = wtex
		at.region = Rect2(0.0, 0.0, cw, ch)
		tr.texture = at
		var fr := [0]
		var tm := Timer.new()
		tm.wait_time = 0.18
		tm.autostart = true
		tm.timeout.connect(func():
			fr[0] = (fr[0] + 1) % 4
			at.region = Rect2(float(fr[0]) * cw, 0.0, cw, ch))
		tr.add_child(tm)
	else:
		tr.texture = Data.world_tex(sprite_id + "_down")
	return tr


## Sleek inline B2W2 name-entry card anchored at lower third so full-body character stays visible on stage.
func _intro_ask_name(prompt: String, default_name: String, presets: Array, accent := Color("#ffd86b")) -> String:
	var out := {"name": default_name}
	var wrap := Control.new()
	wrap.set_meta("box", true)
	wrap.set_meta("no_esc", true)
	wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(wrap)
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.042, 0.048, 0.092, 0.94)
	sb.border_color = accent
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(18)
	sb.set_content_margin_all(20)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	sb.shadow_size = 24
	card.add_theme_stylebox_override("panel", sb)
	card.position = Vector2(320, 494)
	card.size = Vector2(640, 198)
	wrap.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(v)
	var pl := _label(prompt, 21, accent)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(pl)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var le := LineEdit.new()
	le.text = default_name
	le.max_length = 12
	le.custom_minimum_size = Vector2(280, 42)
	le.alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(le)
	var ok := func():
		var nm := le.text.strip_edges()
		out.name = nm if nm != "" else default_name
		Sfx.play("click")
		wrap.queue_free()
		choice_done.emit(true)
	le.text_submitted.connect(func(_t): ok.call())
	var confirm_b := _button("Confirm ▸", row, ok, true)
	confirm_b.custom_minimum_size = Vector2(140, 42)
	var chips := HBoxContainer.new()
	chips.alignment = BoxContainer.ALIGNMENT_CENTER
	chips.add_theme_constant_override("separation", 8)
	v.add_child(chips)
	chips.add_child(_label("Quick pick:", 12, Color("#9ca6cc"), false))
	for pn in presets:
		var cb := _button(String(pn), chips, func():
			le.text = String(pn)
			Sfx.play("draw", -12.0))
		cb.custom_minimum_size = Vector2(72, 28)
	le.grab_focus.call_deferred()
	le.select_all.call_deferred()
	await choice_done
	return String(out.name)


func _character_creation() -> void:
	var result := {"look": "player_a"}
	var wrap := Control.new()
	wrap.set_meta("box", true)
	wrap.set_meta("no_esc", true)
	wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(wrap)

	var frame := PanelContainer.new()
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = Color(0.04, 0.048, 0.092, 0.92)
	fsb.border_color = Color("#ffd86b")
	fsb.set_border_width_all(2)
	fsb.set_corner_radius_all(22)
	fsb.set_content_margin_all(24)
	fsb.shadow_color = Color(0.0, 0.0, 0.0, 0.70)
	fsb.shadow_size = 30
	frame.add_theme_stylebox_override("panel", fsb)
	frame.position = Vector2(210, 44)
	frame.size = Vector2(860, 632)
	wrap.add_child(frame)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	frame.add_child(v)

	var eye := _label("✦   P R I M O V A   T R A I N E R   R E G I S T R A T I O N   ✦", 12, Color("#7cf4c0"), false)
	eye.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(eye)
	var ttl := _label("WHO ARE YOU?", 34, Color("#ffecaa"))
	ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(ttl)

	var cards_row := HBoxContainer.new()
	cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cards_row.add_theme_constant_override("separation", 28)
	v.add_child(cards_row)

	var card_styles := {}
	var card_tags := {}
	var card_sprites := {}
	var le := LineEdit.new()

	var refresh_cards := func():
		for k in card_styles:
			var sel: bool = (k == result.look)
			var ac := Color("#6ecbff") if k == "player_a" else Color("#ff98c8")
			var csb: StyleBoxFlat = card_styles[k]
			csb.border_color = ac if sel else Color(ac.darkened(0.55), 0.55)
			csb.set_border_width_all(3 if sel else 1)
			csb.bg_color = Color(0.09, 0.10, 0.18, 0.96) if sel else Color(0.055, 0.06, 0.105, 0.85)
			csb.shadow_color = Color(ac, 0.35 if sel else 0.0)
			csb.shadow_size = 16 if sel else 0
			card_tags[k].text = "★ SELECTED" if sel else "Click to Select"
			card_tags[k].add_theme_color_override("font_color", Color("#ffd86b") if sel else Color("#9aa4c8"))

	for lk: String in ["player_a", "player_b"]:
		var is_boy: bool = (lk == "player_a")
		var ac := Color("#6ecbff") if is_boy else Color("#ff98c8")
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(346, 336)
		btn.focus_mode = Control.FOCUS_ALL
		var csb := StyleBoxFlat.new()
		csb.set_corner_radius_all(16)
		btn.add_theme_stylebox_override("normal", csb)
		btn.add_theme_stylebox_override("hover", csb)
		btn.add_theme_stylebox_override("focus", csb)
		btn.add_theme_stylebox_override("pressed", csb)
		card_styles[lk] = csb
		cards_row.add_child(btn)

		var cv := VBoxContainer.new()
		cv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cv.offset_left = 14
		cv.offset_right = -14
		cv.offset_top = 12
		cv.offset_bottom = -12
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.add_theme_constant_override("separation", 6)
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(cv)

		var hdr := _label("BOY  ·  EXPLORER" if is_boy else "GIRL  ·  EXPLORER", 18, ac)
		hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(hdr)

		var art_row := HBoxContainer.new()
		art_row.alignment = BoxContainer.ALIGNMENT_CENTER
		art_row.add_theme_constant_override("separation", 10)
		art_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(art_row)

		var show_tr := TextureRect.new()
		show_tr.texture = Data.showdown_tex(lk, "you")
		show_tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		show_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		show_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		show_tr.custom_minimum_size = Vector2(188, 232)
		show_tr.pivot_offset = Vector2(94, 220)
		show_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art_row.add_child(show_tr)
		card_sprites[lk] = show_tr

		var walk_col := VBoxContainer.new()
		walk_col.alignment = BoxContainer.ALIGNMENT_CENTER
		walk_col.add_theme_constant_override("separation", 4)
		walk_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art_row.add_child(walk_col)
		walk_col.add_child(_intro_walk_preview(lk, Vector2(90, 90)))
		var wlbl := _label("Overworld", 11, Color("#9ca6cc"), false)
		wlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		wlbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		walk_col.add_child(wlbl)

		var tag_l := _label("", 13, Color("#ffd86b"), false)
		tag_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(tag_l)
		card_tags[lk] = tag_l

		btn.pressed.connect(func():
			result.look = lk
			Sfx.play("draw", -10.0)
			if le.text in ["Kai", "Amber", ""]:
				le.text = "Kai" if lk == "player_a" else "Amber"
			refresh_cards.call()
			var sp: TextureRect = card_sprites[lk]
			var htw := sp.create_tween()
			htw.tween_property(sp, "scale", Vector2(1.07, 1.07), 0.11).set_trans(Tween.TRANS_BACK)
			htw.tween_property(sp, "scale", Vector2.ONE, 0.14))

	refresh_cards.call()

	# Name entry + Quick-pick chips + Confirm
	var nrow := HBoxContainer.new()
	nrow.alignment = BoxContainer.ALIGNMENT_CENTER
	nrow.add_theme_constant_override("separation", 12)
	v.add_child(nrow)
	nrow.add_child(_label("Trainer Name:", 17, Color("#e8e4d8")))
	le.text = "Kai"
	le.max_length = 12
	le.custom_minimum_size = Vector2(260, 42)
	le.alignment = HORIZONTAL_ALIGNMENT_CENTER
	nrow.add_child(le)
	var ok := func():
		gs.look = result.look
		gs.player_name = le.text.strip_edges() if le.text.strip_edges() != "" else ("Kai" if result.look == "player_a" else "Amber")
		Sfx.play("click")
		wrap.queue_free()
		choice_done.emit(true)
	le.text_submitted.connect(func(_t): ok.call())
	var ok_b := _button("Confirm Trainer ▸", nrow, ok, true)
	ok_b.custom_minimum_size = Vector2(190, 42)

	var chips := HBoxContainer.new()
	chips.alignment = BoxContainer.ALIGNMENT_CENTER
	chips.add_theme_constant_override("separation", 8)
	v.add_child(chips)
	chips.add_child(_label("Quick names:", 12, Color("#9ca6cc"), false))
	for nm in ["Kai", "Amber", "Leo", "Maya", "Lyra", "Red"]:
		var nb := _button(String(nm), chips, func():
			le.text = String(nm)
			Sfx.play("draw", -12.0))
		nb.custom_minimum_size = Vector2(72, 28)

	le.grab_focus.call_deferred()
	await choice_done


## Reopen the 3-page Quick-Start Help & Controls Guide anytime (from Pause Menu or F1).
func _open_help_guide() -> void:
	await _beginner_guide(true)
	if not _has_open_modal():
		busy = false


## New-player-friendly 3-page Quick-Start Handbook (waits for the player to read and click Next/Start — never auto-skips).
func _beginner_guide(allow_esc := false) -> void:
	var pages := [
		{
			"tag": "PAGE 1 OF 3  ·  EXPLORING PRIMOVA",
			"title": "Welcome to Pokémon: Amber Epoch!",
			"accent": Color("#ffd86b"),
			"rows": [
				["WASD / Arrows", "Walk around town, routes, caves, and tall grass."],
				["Space / Enter / E", "Talk to people, read signs, pick up items, and fish by water."],
				["Shift (hold)", "Sprint once Aunt Wren gives you your Running Boots."],
				["Esc", "Open the Pause Menu (Party, Bag, Pokédex, Save, Achievements)."],
				["Tab / F", "Toggle Turbo Speed (1x / 2x / 3x) on the overworld (F or Shift+Tab in battle)."],
			],
			"tip": "Your first goal: head downstairs (right side) for your Running Boots from Aunt Wren, then climb the stone stairs northwest to Ambercrest Lookout to pick your first starter Pokémon!",
		},
		{
			"tag": "PAGE 2 OF 3  ·  REAL-TIME BATTLES & CATCHING",
			"title": "How Battles & Catching Work",
			"accent": Color("#48c6d8"),
			"rows": [
				["AUTO Mode (Default)", "Your Pokémon fights automatically! Pick Styles (1-5), Guard (G), Potion (I), or Switch (S)."],
				["MANUAL Mode (Tab)", "Take direct control! Move with WASD, Dash (Space), Brace (G), and fire Moves (1-4)."],
				["Hold Back (H)", "Keeps wild Pokémon at 1 HP so you won't accidentally knock out one you want to catch!"],
				["Throw Poké Ball (T)", "Weaken or inflict status on a wild Pokémon, then press T to throw a Poké Ball for a classic catch!"],
				["Cycle Ball (C)", "Switch between Poké Ball, Great Ball, Quick Ball, Dusk Ball, Repeat Ball, and more."],
			],
			"tip": "You can switch between AUTO and MANUAL anytime mid-battle by pressing Tab!",
		},
		{
			"tag": "PAGE 3 OF 3  ·  DNA FUSION, SHINIES & TIPS",
			"title": "DNA Splicing, Rare Shinies & Healing",
			"accent": Color("#69f0ae"),
			"rows": [
				["DNA Splicers", "Open your Bag (Esc → Bag → Key/Splicers) and use a DNA Splicer to fuse ANY two Pokémon!"],
				["Overworld Shinies", "Watch tall grass & Hidden Grottos — wild Shinies sparkle with golden stars and chime aloud!"],
				["Fishing (Old Rod)", "Stand facing any pond, river, or ocean and press Space/E — press again fast when '!' appears!"],
				["Free Healing", "Rest anytime at Aunt Wren's house, the Lab Recovery Station, or any Campfire / Healing Center."],
				["Save & Help Anytime", "Press Esc → Save (F5), Load (F9), or open this Help Guide anytime with F1 or Esc → Help!"],
			],
			"tip": "Take your time exploring Ambercrest City — talk to neighbors, check your Trainer Card, and enjoy the Amber Epoch!",
		},
	]
	var idx := 0
	var closed := {"v": false}
	var root := Control.new()
	root.set_meta("box", true)
	if allow_esc:
		root.set_meta("esc_close", func():
			closed.v = true
			if is_instance_valid(root):
				root.queue_free()
			choice_done.emit(99))
	else:
		root.set_meta("no_esc", true)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.025, 0.032, 0.058, 0.88)
	root.add_child(bg)

	var host := Control.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)

	while idx < pages.size() and not closed.v:
		for ch in host.get_children():
			ch.queue_free()
		var p: Dictionary = pages[idx]
		var accent: Color = p.accent
		var card := PanelContainer.new()
		var csb := StyleBoxFlat.new()
		csb.bg_color = Color(0.06, 0.075, 0.12, 0.98)
		csb.border_color = accent
		csb.set_border_width_all(3)
		csb.set_corner_radius_all(18)
		csb.set_content_margin_all(24)
		csb.shadow_color = Color(0, 0, 0, 0.65)
		csb.shadow_size = 28
		card.add_theme_stylebox_override("panel", csb)
		card.position = Vector2(210, 82)
		card.size = Vector2(860, 556)
		host.add_child(card)

		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 12)
		card.add_child(v)
		v.add_child(_label(String(p.tag), 12, accent, false))
		v.add_child(_label(String(p.title), 26, Color("#fff8e0")))

		var list_v := VBoxContainer.new()
		list_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
		list_v.add_theme_constant_override("separation", 8)
		v.add_child(list_v)
		for row in p.rows:
			var rp := PanelContainer.new()
			var rsb := StyleBoxFlat.new()
			rsb.bg_color = Color(0.095, 0.115, 0.185, 0.96)
			rsb.border_color = Color(accent.r, accent.g, accent.b, 0.45)
			rsb.set_border_width_all(1)
			rsb.border_width_left = 4
			rsb.set_corner_radius_all(9)
			rsb.content_margin_left = 14
			rsb.content_margin_right = 14
			rsb.content_margin_top = 8
			rsb.content_margin_bottom = 8
			rp.add_theme_stylebox_override("panel", rsb)
			list_v.add_child(rp)
			var rh := HBoxContainer.new()
			rh.add_theme_constant_override("separation", 14)
			rp.add_child(rh)
			var kl := _label(String(row[0]), 14, accent)
			kl.custom_minimum_size = Vector2(185, 0)
			rh.add_child(kl)
			var dl := _label(String(row[1]), 14, Color("#e4eefc"), false)
			dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rh.add_child(dl)

		var tip_p := PanelContainer.new()
		var tsb := StyleBoxFlat.new()
		tsb.bg_color = Color(0.14, 0.11, 0.05, 0.92)
		tsb.border_color = Color("#e0ad48")
		tsb.set_border_width_all(1)
		tsb.set_corner_radius_all(10)
		tsb.set_content_margin_all(12)
		tip_p.add_theme_stylebox_override("panel", tsb)
		v.add_child(tip_p)
		var tip_l := _label("★  %s" % String(p.tip), 13, Color("#ffe8a0"), false)
		tip_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tip_p.add_child(tip_l)

		var nav := HBoxContainer.new()
		nav.add_theme_constant_override("separation", 12)
		v.add_child(nav)
		var step := {"delta": 1, "done": false}
		if idx > 0:
			_button("← Back", nav, func():
				if step.done:
					return
				step.done = true
				step.delta = -1
				choice_done.emit(-1))
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nav.add_child(spacer)
		var is_last: bool = idx >= pages.size() - 1
		var end_lbl := "Close [Esc]" if (is_last and allow_esc) else ("Start Adventure! ★" if is_last else "Next Page →")
		var nxt := _button(end_lbl, nav, func():
			if step.done:
				return
			step.done = true
			step.delta = 1
			choice_done.emit(1), true)
		nxt.grab_focus.call_deferred()
		await choice_done
		if closed.v:
			break
		idx = maxi(0, idx + int(step.delta))

	if is_instance_valid(root):
		root.queue_free()


## Modern Pokémon / IF2 prompt when catching a Pokémon with a full party (6/6):
## lets you swap it directly into a party slot or send it to the PC Box.
func _prompt_party_swap_if_full(c: Critter) -> String:
	var act := await _choice("Party is full (6/6)! What would you like to do with %s (Lv.%d)?" % [c.display_name(), c.level], ["⇄ Swap into Party", "▦ Send to PC Box"])
	if act != 0:
		toast("%s was sent to the PC Box." % c.display_name())
		return "box"
	var out := {"idx": -1}
	_modal(func(v: VBoxContainer, mm: Control):
		var cancel_cb := func():
			mm.queue_free()
			choice_done.emit(-1)
		mm.set_meta("esc_close", cancel_cb)
		v.add_child(_label("SWAP INTO PARTY  ·  Choose who goes to the PC Box", 20, Color("#ffd86b")))
		v.add_child(_label("Incoming: %s%s  Lv.%d  (%s)" % ["✦ " if c.shiny else "", c.display_name(), c.level, "/".join(c.types)], 13, Color("#80d8ff"), false))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 8)
		v.add_child(grid)
		for i in gs.team.size():
			var p: Critter = gs.team[i]
			var card := _critter_card(p, "  ★" if i == 0 else "", false, Color("#ffd86b"), Vector2(264, 66))
			var slot_i := i
			card.pressed.connect(func():
				Sfx.play("click")
				out.idx = slot_i
				mm.queue_free()
				choice_done.emit(slot_i))
			grid.add_child(card)
		_button("Cancel — Send %s to PC Box" % c.display_name(), v, cancel_cb))
	await choice_done
	var pick: int = int(out.idx)
	if pick < 0 or pick >= gs.team.size():
		toast("%s was sent to the PC Box." % c.display_name())
		return "box"
	var old_p: Critter = gs.team[pick]
	gs.box.erase(c)
	gs.team[pick] = c
	gs.box.append(old_p)
	Sfx.play("buy")
	toast("%s joined your party! %s was sent to the PC Box." % [c.display_name(), old_p.display_name()])
	return "team"


## Classic Pokémon prompt when a Pokémon levels up and wants to learn a new move while already knowing 4 moves.
func _prompt_learn_move(c: Critter, mv_id: String) -> void:
	if mv_id in c.moves or not DB.MOVES.has(mv_id):
		return
	var mvd: Dictionary = DB.MOVES[mv_id]
	var mname := String(mvd.get("name", mv_id))
	var mtype := String(mvd.get("type", c.type))
	var mcat := String(mvd.get("category", "physical"))
	var c_ico := "✦ Special" if mcat == "special" else ("◈ Status" if mcat == "status" else "⚔ Physical")
	var mpwr := float(mvd.get("power", 0.0))
	var ptxt := "Status" if mpwr <= 0.0 else "Power %d" % int(round(mpwr * 60.0))
	var out := {"idx": -1}
	_modal(func(v: VBoxContainer, mm: Control):
		var skip_cb := func():
			mm.queue_free()
			choice_done.emit(-1)
		mm.set_meta("esc_close", skip_cb)
		v.add_child(_label("%s wants to learn %s!" % [c.display_name(), mname], 22, Color("#ffd86b")))
		v.add_child(_label("%s already knows 4 moves. Choose a move to replace, or keep current moves:" % c.display_name(), 13, Color("#c8d8ee"), false))
		var np := PanelContainer.new()
		var nsb := StyleBoxFlat.new()
		nsb.bg_color = Color(0.09, 0.14, 0.12, 0.96)
		nsb.border_color = Color("#69f0ae")
		nsb.set_border_width_all(2)
		nsb.border_width_left = 5
		nsb.set_corner_radius_all(9)
		nsb.set_content_margin_all(10)
		np.add_theme_stylebox_override("panel", nsb)
		v.add_child(np)
		var nv := VBoxContainer.new()
		nv.add_theme_constant_override("separation", 2)
		np.add_child(nv)
		nv.add_child(_label("NEW MOVE:  %s   ·   %s   ·   %s   ·   %s" % [mname, mtype.to_upper(), c_ico, ptxt], 14, Color("#69f0ae")))
		var ndesc := String(mvd.get("desc", mvd.get("text", "")))
		if ndesc != "":
			var ndl := _label(ndesc, 12, Color("#dceee4"), false)
			ndl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			nv.add_child(ndl)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		v.add_child(grid)
		for i in c.moves.size():
			var old_id := String(c.moves[i])
			var od: Dictionary = DB.MOVES.get(old_id, {"name": old_id, "type": c.type, "power": 0.0})
			var ocat := String(od.get("category", "physical"))
			var oico := "✦" if ocat == "special" else ("◈" if ocat == "status" else "⚔")
			var opwr := float(od.get("power", 0.0))
			var optxt := "Status" if opwr <= 0.0 else "Pow %d" % int(round(opwr * 60.0))
			var slot_i := i
			var b := _button("Replace: %s %s\n[%s · %s]" % [oico, String(od.get("name", old_id)), String(od.get("type", c.type)).to_upper(), optxt], grid, func():
				out.idx = slot_i
				mm.queue_free()
				choice_done.emit(slot_i))
			b.custom_minimum_size = Vector2(268, 56)
			b.tooltip_text = String(od.get("desc", od.get("text", "")))
		_button("Keep Current Moves (Don't Learn %s)" % mname, v, skip_cb))
	await choice_done
	var pick: int = int(out.idx)
	if pick >= 0 and pick < c.moves.size():
		var old_name := String(DB.MOVES.get(String(c.moves[pick]), {}).get("name", c.moves[pick]))
		c.moves[pick] = mv_id
		Sfx.play("buff")
		await say([{"s": "narrator", "t": "1, 2, and... Poof! %s forgot %s and learned %s!" % [c.display_name(), old_name, mname]}])
	else:
		await say([{"s": "narrator", "t": "%s did not learn %s." % [c.display_name(), mname]}])


func _yes_no(prompt: String) -> bool:
	var out := {"v": false}
	_modal(func(v: VBoxContainer, mm: Control):
		var no_cb := func():
			mm.queue_free()
			choice_done.emit(false)
		mm.set_meta("esc_close", no_cb)
		v.add_child(_label(prompt, 22, Color("#ffcf3f")))
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(row)
		_button("Yes", row, func():
			out.v = true
			mm.queue_free()
			choice_done.emit(true), true)
		_button("No", row, no_cb))
	await choice_done
	return out.v


## A prompt with several buttons; returns the index picked.
func _choice(prompt: String, opts: Array) -> int:
	var out := {"v": opts.size() - 1}
	_modal(func(v: VBoxContainer, mm: Control):
		mm.set_meta("esc_close", func():
			mm.queue_free()
			choice_done.emit(true))
		v.add_child(_label(prompt, 22, Color("#ffcf3f")))
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(row)
		for i in opts.size():
			var b := _button(String(opts[i]), row, func():
				out.v = i
				mm.queue_free()
				choice_done.emit(true), i == 0)
			if i == 0:
				b.grab_focus.call_deferred())
	await choice_done
	return out.v


func _ask_name(prompt: String, default: String) -> String:
	var out := {"v": default, "closed": false}
	_modal(func(v: VBoxContainer, mm: Control):
		mm.set_meta("no_esc", true)
		v.add_child(_label(prompt, 24, Color("#ffcf3f")))
		var le := LineEdit.new()
		le.text = default
		le.max_length = 12
		le.custom_minimum_size = Vector2(300, 0)
		v.add_child(le)
		le.grab_focus.call_deferred()
		le.select_all.call_deferred()
		var ok := func():
			if out.closed:
				return
			out.closed = true
			if is_instance_valid(le):
				var txt := le.text.strip_edges()
				out.v = txt if txt != "" else default
			if is_instance_valid(mm):
				mm.queue_free()
			choice_done.emit(out.v)
		le.text_submitted.connect(func(_t): ok.call())
		_button("OK", v, ok, true))
	await choice_done
	return out.v


# ================================================================== world

func enter_map(mid: String, pos: Vector2i, facing: String) -> void:
	_clear_layer()
	for c in world_root.get_children():
		c.queue_free()
	gs.map = mid
	gs.pos = pos
	gs.facing = facing
	if gs.flags.get("has_starter", false):
		if not gs.flags.get("got_starter_splicers", false):
			gs.give("dna_splicers", 3)
			gs.give("dna_reverser", 1)
			gs.flags["got_starter_splicers"] = true
	Data.set_outfit(gs.look, gs.outfit)
	world = World.new()
	world_root.add_child(world)
	world.load_map(mid, gs)
	gs.region = String(world.M.get("region", "kindle"))
	if gs.region == "hoenn":
		gs.flags["hoenn_visited"] = true
		_sync_story_quests()
	if mid in ["sanctum_solaryx", "sanctum_sylveris", "hoenn_hub"] and not gs.travel_points.has(mid):
		gs.travel_points[mid] = [pos.x, pos.y]
	world.place_player(pos, facing)
	world.warp.connect(_on_warp)
	world.trigger.connect(func(sid): _run_script_id(sid))
	world.interact.connect(_on_interact)
	world.wild_bump.connect(_on_wild)
	world.grass_encounter.connect(_on_grass)
	world.fish.connect(_on_fish)
	world.shiny_seen.connect(func(ent):
		if Vector2(ent.pos).distance_to(Vector2(world.player)) <= 12.0:
			Sfx.play("shiny_sparkle", 2.0, 0.0)
			var sid := String(ent.get("sprite", ent.get("id", "")))
			var sname := String(DB.DEFS.get(sid, {}).get("name", ent.get("name", "Pokémon")))
			toast("★ A Shiny %s is sparkling nearby!" % sname))
	world.trainer_spotted.connect(_on_trainer_spotted)
	world.menu_requested.connect(_menu)
	world.step_done.connect(func(_p): _on_step())
	_apply_tint()
	Sfx.music(world.M.get("music", "music_town"))
	_hud()
	for a in world.M.get("auto", []):
		if (not a.has("unless") or not gs.flags.get(a.unless, false)) and (not a.has("if") or gs.flags.get(a["if"], false)):
			await get_tree().process_frame
			_run_script_id(a.script)
			break


func _hud() -> void:
	# Sleek dark-glass & burnished-gold Location Pill (top-left)
	var lp := _panel(Color(0.05, 0.055, 0.095, 0.84), Color("#c8983e"))
	lp.name = "hud_pill"
	(lp.get_theme_stylebox("panel") as StyleBoxFlat).set_corner_radius_all(12)
	(lp.get_theme_stylebox("panel") as StyleBoxFlat).set_content_margin_all(6)
	lp.position = Vector2(12, 10)
	layer.add_child(lp)
	var h := _label("", 14, Color("#f5e6c4"), true)
	h.name = "hud"
	h.add_theme_constant_override("outline_size", 4)
	h.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	lp.add_child(h)
	# Quick clickable Overworld Action Pill (top-right: Party / Save / Menu)
	var qb := HBoxContainer.new()
	qb.name = "hud_quick"
	qb.position = Vector2(936, 10)
	qb.size = Vector2(332, 34)
	qb.alignment = BoxContainer.ALIGNMENT_END
	qb.add_theme_constant_override("separation", 6)
	layer.add_child(qb)
	var _qbtn := func(txt: String, col: Color, cb: Callable):
		var b := Button.new()
		b.text = txt
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(92, 30)
		b.add_theme_font_override("font", Data.font_display)
		b.add_theme_font_size_override("font_size", 12)
		b.add_theme_color_override("font_color", Color("#f5f5fa"))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.065, 0.11, 0.86)
		sb.border_color = col.darkened(0.25)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(10)
		var sh := sb.duplicate() as StyleBoxFlat
		sh.bg_color = Color(0.11, 0.12, 0.20, 0.95)
		sh.border_color = col
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sh)
		b.add_theme_stylebox_override("pressed", sh)
		b.pressed.connect(func():
			if not busy:
				Sfx.play("click")
				cb.call())
		qb.add_child(b)
	_qbtn.call("PARTY [P]", Color("#52c97a"), func():
		busy = true
		_team_menu())
	_qbtn.call("SAVE [F5]", Color("#5bc8d8"), func():
		autosave_due = false
		gs.save()
		toast("Game saved."))
	_qbtn.call("MENU [Esc]", Color("#ffcf3f"), _menu)
	# Sleek Live Story Objective Pill tucked cleanly under the location bar (B2W2 / Uranium style!)
	var op := _panel(Color(0.05, 0.06, 0.11, 0.78), Color("#48c6d8"))
	op.name = "obj_pill"
	(op.get_theme_stylebox("panel") as StyleBoxFlat).set_corner_radius_all(10)
	(op.get_theme_stylebox("panel") as StyleBoxFlat).set_content_margin_all(5)
	op.position = Vector2(12, 48)
	layer.add_child(op)
	var ol := _label("", 12, Color("#cdeeff"), false)
	ol.name = "obj_lbl"
	op.add_child(ol)
	# Subtle bottom-left control legend pill
	var tp := _panel(Color(0.05, 0.055, 0.095, 0.72), Color(0.78, 0.62, 0.30, 0.45))
	tp.name = "tip_pill"
	(tp.get_theme_stylebox("panel") as StyleBoxFlat).set_corner_radius_all(10)
	(tp.get_theme_stylebox("panel") as StyleBoxFlat).set_content_margin_all(4)
	tp.position = Vector2(12, 686)
	layer.add_child(tp)
	var tip := _label("  WASD: Move · Space: Interact · M: Region Map · J: Quests · P: Party · Esc: Menu · F5: Save  ", 12, Color(0.92, 0.90, 0.84, 0.88), false)
	tip.name = "tip"
	tp.add_child(tip)


func _next_objective() -> String:
	if gs == null:
		return ""
	if gs.region == "hoenn":
		return "Hoenn (IF2): Challenge Rayquaza, Groudon & Kyogre or sail back to Primova"
	if not gs.flags.get("got_bag", false) and not gs.flags.get("has_starter", false):
		return "Head downstairs in Ambercrest Home to get your Running Boots from Aunt Wren"
	if not gs.flags.get("has_starter", false):
		return "Climb the stone stairs northwest to Ambercrest Lookout for your first Pokémon"
	if gs.flags.get("lookout_intro", false) and not gs.flags.get("rival_intro_done", false):
		return "Step down the Ambercrest Lookout stairs for your first battle with Rowan!"
	var nb := gs.badges.size()
	if nb == 0:
		return "Head north up Route 19 · Cycad Trail & challenge Ambercrest Lookout Gym"
	if nb == 1:
		return "Follow Rowan to Cinderport City's Amber Refinery & challenge Cinderport Gym (Badge 2)"
	if nb == 2:
		return "Cross Strataholm Bay, stop Team Talon in Strataholm Undervaults & earn Badge 3"
	if nb == 3:
		return "Cross Fossil Basin to Solflare City & challenge Neon Stadium (Badge 4)"
	if nb == 4:
		return "Cross Quarrymaw Drawbridge, expose Talon's Ambervein Vault & earn Badge 5"
	if nb == 5:
		return "Ascend to Wyrmspine Citadel — survive the Amber Frigate Siege (Badge 6)"
	if nb == 6:
		return "Track the Amber Frigate east to Coralspire Lagoon & Tideglass Bay (Badge 7)"
	if nb == 7:
		return "Reach Wallstone Village, clear Wyrmspire Hall (Badge 8) & climb Victory Summit"
	if not gs.flags.get("champion_beaten", false):
		return "Stop Hale & Primal Aurelith at Victory Summit, then conquer the Primova League!"
	return "Post-Game: Awaken Solaryx, Sylveris & 7 Mythical Shrines — or sail to Hoenn!"


func _process(delta: float) -> void:
	if gs == null or world == null:
		return
	gs.play_seconds += delta
	var lead: Critter = _partner()
	world.follow_id = Data.sprite_key(lead) if lead and gs.options.get("follower", true) else ""
	world.follow_shiny = lead != null and lead.shiny
	if autosave_due and not busy and dlg == null and world.p_t >= 1.0 and not world.locked:
		autosave_due = false
		gs.save()
		toast("Saved.")
	clock_acc += delta
	if clock_acc >= 1.0:
		clock_acc -= 1.0
		gs.minutes = (gs.minutes + 1) % (24 * 60)
		_apply_tint()
	var hud_pill := layer.get_node_or_null("hud_pill")
	var hud := hud_pill.get_node_or_null("hud") if hud_pill else layer.get_node_or_null("hud")
	if hud:
		var tod: String = {"day": "Day", "evening": "Evening", "night": "Night"}[gs.time_of_day()]
		var egg_tag := ("   ·   🥚 %d" % gs.eggs.size()) if not gs.eggs.is_empty() else ""
		hud.text = "  %s   ·   %02d:%02d %s   ·   Badges %d/8   ·   ₽%d%s  " % [world.M.name, int(gs.minutes / 60), gs.minutes % 60, tod, gs.badges.size(), gs.money, egg_tag]
	var obj_pill := layer.get_node_or_null("obj_pill")
	if obj_pill:
		obj_pill.visible = (dlg == null and not busy)
		var ol := obj_pill.get_node_or_null("obj_lbl")
		if ol:
			ol.text = "  ★ Next [J]: " + _next_objective() + "  "
	var tip_pill := layer.get_node_or_null("tip_pill")
	if tip_pill:
		tip_pill.visible = (dlg == null and not busy)
	world.locked = busy


func _apply_tint() -> void:
	if world == null:
		return
	if not world.M.get("outdoor", false):
		world.tint = Color.WHITE
		return
	var tt: Dictionary = ARENAS.time_tint
	world.tint = Color(tt[gs.time_of_day()])


func _on_step() -> void:
	if gs.repel_steps > 0:
		gs.repel_steps -= 1
		if gs.repel_steps == 0:
			toast("The musk wore off.")
	if not gs.eggs.is_empty():
		var hatched := gs.step_eggs()
		if not hatched.is_empty():
			_hatch_queue(hatched)


func _on_warp(w: Dictionary) -> void:
	if w.has("script"):
		_run_script_id(w.script)
		return
	var was_indoor: bool = world != null and not world.M.is_empty() and not bool(world.M.get("outdoor", true))
	if bool(w.get("return_exit", false)) or String(w.get("to", "")) == "__return__":
		Sfx.play("door_exit")
		var rmap := String(gs.flags.get("_ret_map", String(w.get("to", "hearthmoor"))))
		var rx := int(gs.flags.get("_ret_x", int(w.pos[0]) if w.has("pos") else 14))
		var ry := int(gs.flags.get("_ret_y", int(w.pos[1]) if w.has("pos") else 14))
		gs.flags.erase("_ret_map")
		gs.flags.erase("_ret_x")
		gs.flags.erase("_ret_y")
		enter_map(rmap, Vector2i(rx, ry), "down")
		return
	var to_id := String(w.get("to", ""))
	if was_indoor:
		Sfx.play("door_exit")
	elif to_id in ["pokecenter_in", "pokemart_in", "cottage", "farmhouse_ground", "farmhouse_loft", "lab", "meadow_ring", "ember_ring", "lantern_hall", "turbine_hall_in", "desert_palace", "relic_hall", "tide_hall", "summit_hall"]:
		Sfx.play("door")
	else:
		Sfx.play("click")
	if bool(w.get("save_return", false)) and world and not world.M.is_empty():
		gs.flags["_ret_map"] = String(world.M.id)
		gs.flags["_ret_x"] = int(w.at[0])
		gs.flags["_ret_y"] = int(w.at[1]) + 1
	else:
		gs.flags.erase("_ret_map")
		gs.flags.erase("_ret_x")
		gs.flags.erase("_ret_y")
	enter_map(w.to, Vector2i(int(w.pos[0]), int(w.pos[1])), w.get("facing", "down"))


func _on_interact(kind: String, data) -> void:
	if busy:
		return
	if kind == "follower":
		await _guarded(func(): await partner_talk())
		return
	if kind == "npc":
		if data.get("trainer", false):
			if data.defeated:
				await _guarded(func(): await scene(data.defeat))
				busy = true
				var again := await _yes_no("%s: \"Rematch? My team's been training!\"" % data.name)
				busy = false
				if again:
					_on_trainer_spotted(data, true)
			else:
				_on_trainer_spotted(data)
			return
		if data.has("script"):
			_run_script_id(data.script)
	elif kind == "object":
		if data.has("campfire"):
			await _guarded(func(): await campfire(String(data.campfire)))
		elif data.has("script"):
			_run_script_id(data.script)
		elif data.has("scene"):
			await _guarded(func(): await scene(data.scene))
		elif data.has("item"):
			await _guarded(func():
				var iid := String(data.item)
				var qty := int(data.get("n", 1))
				var flg := String(data.get("flag", ""))
				if flg != "" and gs.flags.get(flg, false):
					return
				if flg != "":
					gs.flags[flg] = true
				gs.give(iid, qty)
				Sfx.play("item_get")
				var iname := String(Rpg.ITEMS.get(iid, {}).get("name", iid))
				var lbl := ("%dx %s" % [qty, iname]) if qty > 1 else iname
				toast("Found %s!" % lbl)
				await say([{"s": "narrator", "t": "You found %s! You tucked it safely into your Bag." % lbl}])
				# Remove solid footprint so the cleared ball tile becomes walkable immediately
				if world and not world.M.is_empty():
					for o in world.M.objects:
						if String(o.get("hide_flag", "")) == flg and flg != "":
							for yy in range(int(o.at[1]), int(o.at[1]) + int(o.h)):
								for xx in range(int(o.at[0]), int(o.at[0]) + int(o.w)):
									if world._in(Vector2i(xx, yy)):
										world.solid[yy][xx] = false
					world.queue_redraw())
		elif data.has("text"):
			await _guarded(func(): await say([{"s": "narrator", "t": data.text}]))


func _guarded(f: Callable) -> void:
	busy = true
	await f.call()
	busy = false


func _on_trainer_spotted(n: Dictionary, rematch := false) -> void:
	if busy or (n.defeated and not rematch):
		return
	busy = true
	world.bubble = {"pos": n.pos, "t": 0.8}
	Sfx.play("alert")
	await get_tree().create_timer(0.7).timeout
	if not rematch:
		await world.walk_npc_to_player(n)
		await scene(n.intro)
	# rematches (Infinite Fusion style): the team levels toward your level cap and evolves; no prize money
	var times: int = int(gs.rematches.get(n.id, 0)) + 1 if rematch else 0
	var team := []
	for t in n.team:
		var lv := int(t[1])
		var cid := String(t[0])
		if rematch:
			lv = mini(gs.level_cap(), lv + 3 * times)
			cid = Rpg.evolved_for_level(cid, lv)
		team.append([cid, lv])
	var tdef := {"name": n.name, "sprite": n.sprite, "team": team, "arena_kind": "trainer", "money": 0 if rematch else n.get("money", 100), "doubles": n.get("doubles", false)}
	if n.has("partner"):
		tdef.partner = n.partner
	var res := await battle_trainer(tdef, false)
	if res.winner == 0:
		n.defeated = true
		gs.defeated_trainers[n.id] = true
		if rematch:
			gs.rematches[n.id] = times
		await scene(n.defeat)
	busy = false


func _on_wild(w: Dictionary) -> void:
	if busy or gs == null or gs.healthy().is_empty():   # no partner yet (or none awake): no wild battles
		return
	var lead := gs.healthy()
	if gs.repel_steps > 0 and lead.size() > 0 and int(w.level) < int(lead[0].level):
		return
	busy = true
	if world:
		world.locked = true
		world.walking = false
		w.face = 1 if world.player.x > w.pos.x else (-1 if world.player.x < w.pos.x else w.face)
		w.emote = {"ch": "!", "t": 0.50}
		w["hop_t"] = 0.28
		world.queue_redraw()
	Sfx.play("cry_" + String(w.id))
	if w.critter.shiny:
		Sfx.play("shiny_sparkle")
	await get_tree().create_timer(0.36).timeout
	var res := await battle_wild(w.critter)
	if world:
		world.remove_wild(w)
		world.grace()
		world.locked = false
	busy = false


## A hidden encounter in tall grass (or B2W2 Shaking Tall Grass): crisp "!" over the player + cry, then battle.
func _on_grass(e: Dictionary) -> void:
	if busy or gs == null or gs.healthy().is_empty():   # no partner yet (or none awake): no wild battles
		if world:
			world.locked = false
		return
	var lv: int = int(e.lv[0]) + randi() % (int(e.lv[1]) - int(e.lv[0]) + 1)
	var is_shaking := bool(e.get("shaking", false))
	var lead := gs.healthy()
	if not is_shaking and gs.repel_steps > 0 and lead.size() > 0 and lv < int(lead[0].level):
		if world:
			world.locked = false
		return
	busy = true
	world.locked = true
	world.bubble = {"pos": world.player, "t": 0.6, "ch": "!"}
	Sfx.play("alert" if is_shaking else "guard")
	await get_tree().create_timer(0.42).timeout
	var c := Rpg.make(String(e.id), lv + (2 if is_shaking else 0), not is_shaking)
	var opts := {}
	if is_shaking:
		# B2W2 Shaking Grass phenomenon: either boosted Rare Shiny OR guaranteed Hidden Ability (strictly one or the other!)
		var has_ha := String(DB.DEFS.get(c.id, {}).get("hidden_trait", "")) != ""
		if (DB.rng.randi() % 12 == 0) or not has_ha:
			c.shiny = true
			c.hidden = false
		else:
			c.hidden = true
			c.shiny = false
		var ha_tag := ""
		if c.hidden:
			var ht_id := String(DB.DEFS[c.id].get("hidden_trait", ""))
			var ht_name := String(DB.TRAITS.get(ht_id, {}).get("name", ht_id.capitalize().replace("_", " ")))
			ha_tag = "  ✦ Hidden Ability (%s)!" % ht_name
		opts["intro_text"] = "The shaking grass burst open! A wild %s appeared!%s%s" % [c.name, "  ★ RARE SHINY!" if c.shiny else "", ha_tag]
	Sfx.play("cry_" + c.id)
	if c.shiny:
		Sfx.play("shiny_sparkle")
	await battle_wild(c, opts)
	if world:
		world.grace()
		world.locked = false
	busy = false


## Fishing: face water and press the action key with a rod. Wait for the bite ("!"), then press in time.
func _on_fish(at: Vector2i) -> void:
	if busy:
		return
	var rod := ""
	for r in ["super_rod", "good_rod", "old_rod"]:
		if int(gs.bag.get(r, 0)) > 0:
			rod = r
			break
	if rod == "":
		await _guarded(func(): await say([{"s": "narrator", "t": "The water is clear. Something is moving down there... If only you had a fishing rod."}]))
		return
	if gs.healthy().is_empty():
		await _guarded(func(): await say([{"s": "narrator", "t": "You need a healthy Pokémon in your party before you can fish!"}]))
		return
	var table: Array = world.enc.get("water", [])
	var tier := int(Rpg.ITEMS[rod].get("rod", 1))
	var pool := table.filter(func(e): return int(e.get("rod", 1)) <= tier)
	busy = true
	world.locked = true
	Sfx.play("whoosh")
	toast("You cast the %s..." % Rpg.ITEMS[rod].name)
	var wait := randf_range(1.2, 3.5)
	world.bubble = {}
	await get_tree().create_timer(wait).timeout
	if pool.is_empty() or randf() < float(world.enc.get("fish_miss", 0.15)):
		toast("Not even a nibble...")
		world.locked = false
		busy = false
		return
	# the bite: "!" and a short window to press the action key
	world.bubble = {"pos": world.player, "t": 0.9}
	Sfx.play("guard")
	var window := float(Rpg.ITEMS[rod].get("window", 0.7))
	var t0 := Time.get_ticks_msec()
	var hooked := false
	while Time.get_ticks_msec() - t0 < int(window * 1000.0):
		await get_tree().process_frame
		if Input.is_action_just_pressed("ui_accept"):
			hooked = true
			break
	world.bubble = {}
	if not hooked:
		toast("It got away...")
		world.locked = false
		busy = false
		return
	var e: Dictionary = world.pick_entry(pool)
	if e.is_empty():   # nothing bites at this time of day
		toast("It got away...")
		world.locked = false
		busy = false
		return
	toast("Landed one!")
	var lv: int = int(e.lv[0]) + randi() % (int(e.lv[1]) - int(e.lv[0]) + 1)
	await battle_wild(Rpg.make(String(e.id), lv), {"fished": true})
	world.locked = false
	busy = false


# ================================================================== scripts

func _has_open_modal() -> bool:
	for ch in layer.get_children():
		if not ch.is_queued_for_deletion() and (ch.has_meta("team") or ch.has_meta("box") or ch.has_meta("esc_close") or ch.has_meta("no_esc")):
			return true
	return false


func _run_script_id(sid: String) -> void:
	if busy or not SCRIPTS.has(sid):
		return
	busy = true
	await run_cmds(SCRIPTS[sid])
	if not _has_open_modal():
		busy = false


func run_cmds(cmds: Array) -> void:
	for c in cmds:
		var stop: bool = await run_cmd(c)
		if stop:
			return


## Pick a natural Pokemon-style entrance/exit point for an NPC:
## indoors -> nearest room exit/door mat; outdoors -> nearest building door (<= 10 tiles), else just off-screen.
func _npc_entry_point(target: Vector2i) -> Dictionary:
	var best_pos := Vector2(target)
	var best_d := 9999.0
	var is_door := false
	if not world.M.get("outdoor", true):
		for w in world.M.get("warps", []):
			var wp := Vector2(int(w.at[0]), int(w.at[1]))
			var dd := wp.distance_to(Vector2(target))
			if dd < best_d:
				best_d = dd
				best_pos = wp
				is_door = true
		if is_door:
			return {"pos": best_pos, "is_door": true}
	else:
		for o in world.M.get("objects", []):
			if o.has("door"):
				var sp := String(o.get("sprite", ""))
				# Don't have gym leaders/villains pop out of random villager houses or shops outdoors
				if sp in ["house", "stilt_house", "city_house", "farmhouse", "heal_lodge", "outfitter"]:
					continue
				var dp := Vector2(int(o.door[0]), int(o.door[1]))
				var dd := dp.distance_to(Vector2(target))
				if dd <= 10.0 and dd < best_d:
					best_d = dd
					best_pos = dp
					is_door = true
		if is_door:
			return {"pos": best_pos, "is_door": true}
	# Fallback: walk in from just outside the visible camera edge (classic Pokemon off-screen approach)
	var mw := int(world.M.get("w", 20))
	var mh := int(world.M.get("h", 20))
	var p := Vector2(world.player)
	var cands: Array[Vector2] = [
		Vector2(clampf(float(target.x), 1.0, float(mw - 2)), clampf(p.y + 8.5, 1.0, float(mh - 1))),
		Vector2(clampf(float(target.x), 1.0, float(mw - 2)), clampf(p.y - 8.5, 0.0, float(mh - 2))),
		Vector2(clampf(p.x - 13.0, 0.0, float(mw - 2)), clampf(float(target.y), 1.0, float(mh - 2))),
		Vector2(clampf(p.x + 13.0, 1.0, float(mw - 1)), clampf(float(target.y), 1.0, float(mh - 2))),
	]
	best_pos = cands[0]
	best_d = 9999.0
	for cp in cands:
		var dd := cp.distance_to(Vector2(target))
		if dd >= 3.5 and dd < best_d:
			best_d = dd
			best_pos = cp
	return {"pos": best_pos, "is_door": false}


func _face_toward(n: Dictionary, to_tile: Vector2i) -> void:
	var d := Vector2(to_tile) - Vector2(n.pos)
	if absf(d.y) >= absf(d.x):
		n.facing = "up" if d.y < 0 else "down"
	else:
		n.facing = "left" if d.x < 0 else "right"


## Smooth classic Pokemon tile-by-tile walk (BFS around walls/buildings, zero teleporting/jitter).
func _walk_npc_smooth(n: Dictionary, from_p: Vector2, dest_tile: Vector2i, step_per_tick := 0.14) -> void:
	var start_tile := Vector2i(from_p.round())
	n["script_walk"] = true
	n.draw_pos = Vector2(start_tile)
	n.pos = start_tile
	var fol_tile := Vector2i(world.follower_pos().round()) if (world and world.follower_visible()) else Vector2i(-999, -999)
	# Never walk on top of the player or their follower Pokémon: pick closest free adjacent tile instead
	if world and (dest_tile == world.player or dest_tile == fol_tile):
		var best := start_tile
		var best_d := 999999.0
		for d_adj in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
			var cand: Vector2i = dest_tile + d_adj
			if not world._in(cand) or cand == world.player or cand == fol_tile:
				continue
			if cand != start_tile and world.blocked(cand, n):
				continue
			var dd := Vector2(cand).distance_to(Vector2(start_tile))
			if dd < best_d:
				best_d = dd
				best = cand
		dest_tile = best
	# BFS over walkable tiles (max 1200 nodes) so NPCs walk cleanly around trees, fences, player, and follower
	var path: Array = []
	if world and start_tile != dest_tile:
		var q: Array = [start_tile]
		var prev := {start_tile: start_tile}
		var found := false
		var explored := 0
		var dirs: Array = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]
		while not q.is_empty() and explored < 1200:
			var cur_t: Vector2i = q.pop_front()
			explored += 1
			if cur_t == dest_tile:
				found = true
				break
			for d_raw in dirs:
				var d: Vector2i = d_raw
				var nxt: Vector2i = cur_t + d
				if prev.has(nxt) or not world._in(nxt):
					continue
				if nxt != dest_tile and (world.blocked(nxt, n) or nxt == world.player or nxt == fol_tile):
					continue
				prev[nxt] = cur_t
				q.append(nxt)
		if found:
			var p_cur := dest_tile
			while p_cur != start_tile:
				path.push_front(p_cur)
				p_cur = prev[p_cur]
	if path.is_empty() and start_tile != dest_tile:
		var mid := Vector2i(dest_tile.x, start_tile.y)
		if mid != start_tile and mid != dest_tile:
			path.append(mid)
		path.append(dest_tile)
	var cur := Vector2(start_tile)
	for wp_raw in path:
		var wp_i: Vector2i = wp_raw
		var wp := Vector2(wp_i)
		var safety := 0
		while cur.distance_to(wp) > 0.02 and safety < 80:
			safety += 1
			var dir := (wp - cur).normalized()
			if absf(dir.y) >= absf(dir.x):
				n.facing = "up" if dir.y < 0 else "down"
			else:
				n.facing = "left" if dir.x < 0 else "right"
			cur += dir * minf(cur.distance_to(wp), step_per_tick)
			n.draw_pos = cur
			if world:
				world.queue_redraw()
			await get_tree().create_timer(0.024).timeout
		cur = wp
		n.pos = wp_i
		n.draw_pos = wp
	n["script_walk"] = false
	n.pos = dest_tile
	n.draw_pos = Vector2(dest_tile)
	if world:
		world.queue_redraw()


## Smoothly step the player along a BFS tile path (used for classic Pokemon cutscenes & entering a room through its door).
func _walk_player_smooth(dest_tile: Vector2i, step_per_tick := 0.14) -> void:
	if not world:
		return
	var start_tile: Vector2i = world.player
	if start_tile == dest_tile:
		return
	var path := _bfs_path(start_tile, dest_tile, null, true)
	var cur := Vector2(start_tile)
	for wp_raw in path:
		var wp_i: Vector2i = wp_raw
		var wp := Vector2(wp_i)
		var dir := (wp - cur).normalized()
		world.facing = ("up" if dir.y < 0 else "down") if absf(dir.y) >= absf(dir.x) else ("left" if dir.x < 0 else "right")
		world.p_from = cur
		world.p_to = wp
		world.step_parity = 1 - world.step_parity
		var t_step := 0.0
		while t_step < 1.0:
			t_step = minf(1.0, t_step + step_per_tick)
			world.p_t = t_step
			world.queue_redraw()
			await get_tree().create_timer(0.024).timeout
		cur = wp
		world.player = wp_i
		world.p_from = wp
		world.p_to = wp
		world.p_t = 1.0
	world.queue_redraw()


## Classic Pokemon escort: NPC leads the way along a BFS path to dest_tile while the player follows 1 tile behind!
func _escort_player(n: Dictionary, dest_tile: Vector2i, enter_door := true, step_per_tick := 0.14) -> void:
	if not world or n.is_empty():
		return
	var npc_start := Vector2i(n.pos)
	var path := _bfs_path(npc_start, dest_tile, n, false)
	if path.is_empty():
		return
	n["script_walk"] = true
	var npc_cur := npc_start
	var p_cur: Vector2i = world.player
	for wp_raw in path:
		var npc_next: Vector2i = wp_raw
		var p_next: Vector2i = npc_cur   # player steps into the tile the NPC just vacated!
		var ndir := Vector2(npc_next - npc_cur)
		n.facing = ("up" if ndir.y < 0 else "down") if absf(ndir.y) >= absf(ndir.x) else ("left" if ndir.x < 0 else "right")
		var pdir := Vector2(p_next - p_cur)
		if pdir.length() > 0.1:
			world.facing = ("up" if pdir.y < 0 else "down") if absf(pdir.y) >= absf(pdir.x) else ("left" if pdir.x < 0 else "right")
		world.p_from = Vector2(p_cur)
		world.p_to = Vector2(p_next)
		world.step_parity = 1 - world.step_parity
		var t_step := 0.0
		while t_step < 1.0:
			t_step = minf(1.0, t_step + step_per_tick)
			n.draw_pos = Vector2(npc_cur).lerp(Vector2(npc_next), t_step)
			world.p_t = t_step
			world.queue_redraw()
			await get_tree().create_timer(0.024).timeout
		npc_cur = npc_next
		n.pos = npc_cur
		n.draw_pos = Vector2(npc_cur)
		p_cur = p_next
		world.player = p_cur
		world.p_from = Vector2(p_cur)
		world.p_to = Vector2(p_cur)
		world.p_t = 1.0
	n["script_walk"] = false
	if enter_door:
		Sfx.play("door")
		n.hidden = true
		n.pos = n.get("home", npc_start)
		n.draw_pos = Vector2(n.pos)
		world.queue_redraw()
		await get_tree().create_timer(0.15).timeout
		# Player takes the final step into the doorway behind the NPC!
		await _walk_player_smooth(dest_tile, step_per_tick)
		Sfx.play("door")


func _bfs_path(start_tile: Vector2i, dest_tile: Vector2i, ignore_npc = null, allow_player := false) -> Array:
	var path: Array = []
	if not world or start_tile == dest_tile:
		return path
	var q: Array = [start_tile]
	var prev := {start_tile: start_tile}
	var found := false
	var explored := 0
	var dirs: Array = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]
	while not q.is_empty() and explored < 1200:
		var cur_t: Vector2i = q.pop_front()
		explored += 1
		if cur_t == dest_tile:
			found = true
			break
		for d_raw in dirs:
			var d: Vector2i = d_raw
			var nxt: Vector2i = cur_t + d
			if prev.has(nxt) or not world._in(nxt):
				continue
			if nxt != dest_tile and (world.blocked(nxt, ignore_npc) or (not allow_player and nxt == world.player)):
				continue
			prev[nxt] = cur_t
			q.append(nxt)
	if found:
		var p_cur := dest_tile
		while p_cur != start_tile:
			path.push_front(p_cur)
			p_cur = prev[p_cur]
	else:
		var mid := Vector2i(dest_tile.x, start_tile.y)
		if mid != start_tile and mid != dest_tile:
			path.append(mid)
		path.append(dest_tile)
	return path


## B2W2 Aspertia Overlook-style panoramic vista cutscene looking out over the Primova Region!
func _lookout_vista(caption: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var wrap := Control.new()
	wrap.set_meta("box", true)
	wrap.set_meta("no_esc", true)
	wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wrap.modulate.a = 0.0
	layer.add_child(wrap)
	var bg := TextureRect.new()
	if ResourceLoader.exists("res://art/ui/title_backdrop.png"):
		bg.texture = load("res://art/ui/title_backdrop.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bg.position = Vector2(-120, -24)
	bg.size = Vector2(1460, 780)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(bg)
	# Cinema letterbox bars + golden amber dust motes + crisp Primova Overlook plaque
	var ov := Control.new()
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t_box := [0.0]
	ov.draw.connect(func():
		var tt: float = t_box[0]
		ov.draw_rect(Rect2(0, 0, 1280, 58), Color(0.02, 0.024, 0.05, 0.96))
		ov.draw_rect(Rect2(0, 622, 1280, 98), Color(0.02, 0.024, 0.05, 0.94))
		ov.draw_line(Vector2(0, 58), Vector2(1280, 58), Color(0.98, 0.80, 0.36, 0.72), 2.0)
		ov.draw_line(Vector2(0, 622), Vector2(1280, 622), Color(0.38, 0.96, 0.72, 0.65), 2.0)
		# Floating golden motes drifting organically across the skyline
		for i in 22:
			var seed_a := fposmod(sin(float(i) * 12.9898) * 43758.5453, 1.0)
			var seed_b := fposmod(sin(float(i) * 78.233 + 1.7) * 28461.123, 1.0)
			var mx := fposmod(seed_a * 1280.0 + sin(tt * 0.9 + float(i)) * 18.0 + tt * (10.0 + seed_b * 12.0), 1280.0)
			var my := fposmod(seed_b * 540.0 - tt * (18.0 + seed_a * 22.0), 540.0) + 64.0
			var r_m := 2.0 + float(i % 3) * 1.1
			var ma := 0.35 + 0.35 * sin(tt * 2.8 + float(i) * 1.4)
			ov.draw_circle(Vector2(mx, my), r_m * 1.9, Color(1.0, 0.88, 0.45, ma * 0.25))
			ov.draw_circle(Vector2(mx, my), r_m, Color(1.0, 0.92, 0.55, ma)))
	wrap.add_child(ov)
	var plaque := PanelContainer.new()
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.04, 0.048, 0.092, 0.86)
	psb.border_color = Color("#ffd86b")
	psb.set_border_width_all(1)
	psb.set_corner_radius_all(10)
	psb.content_margin_left = 14
	psb.content_margin_right = 14
	psb.content_margin_top = 6
	psb.content_margin_bottom = 6
	plaque.add_theme_stylebox_override("panel", psb)
	plaque.position = Vector2(36, 78)
	wrap.add_child(plaque)
	plaque.add_child(_label("✦  AMBERCREST LOOKOUT  ·  PRIMOVA REGION", 14, Color("#ffecaa"), false))
	var cap := _label(caption, 19, Color("#f4f2e8"), false)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cap.position = Vector2(90, 636)
	cap.size = Vector2(1100, 64)
	wrap.add_child(cap)
	var skip_l := _label("Press Space / Click to continue ▸", 12, Color("#a8b2d4"), false)
	skip_l.position = Vector2(1010, 694)
	wrap.add_child(skip_l)
	Sfx.play("shiny_sparkle", -5.0)
	var fade_in := wrap.create_tween().set_parallel(true)
	fade_in.tween_property(wrap, "modulate:a", 1.0, 0.55)
	fade_in.tween_property(bg, "position:x", -10.0, 4.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var elapsed := 0.0
	while elapsed < 4.2:
		var dt := get_process_delta_time()
		elapsed += dt
		t_box[0] = elapsed
		ov.queue_redraw()
		if elapsed > 0.9 and (Input.is_action_just_pressed("ui_accept") or Input.is_key_pressed(KEY_SPACE) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
			break
		await get_tree().process_frame
	var fade_out := wrap.create_tween()
	fade_out.tween_property(wrap, "modulate:a", 0.0, 0.45)
	await fade_out.finished
	wrap.queue_free()


func run_cmd(c: Dictionary) -> bool:
	match c.cmd:
		"scene":
			await scene(c.id)
		"beginner_guide":
			await _beginner_guide()
		"lookout_vista":
			await _lookout_vista(String(c.get("caption", "Across the bay rise Strataholm's towers, the Fossil Arches, and the distant Amber Peaks...")))
		"say":
			await say([{"s": c.get("who", "narrator"), "t": c.text}])
		"flag":
			gs.flags[c.set] = true
		"unflag":
			gs.flags.erase(c.set)
		"toggle_flag":
			gs.flags[c.set] = not bool(gs.flags.get(c.set, false))
		"refresh_gym":
			if world:
				world.apply_flag_tiles(true)
			if c.has("sfx"):
				Sfx.play(String(c.sfx))
			if c.has("toast"):
				toast(String(c.toast))
		"toast":
			toast(String(c.text))
		"alert":
			if world:
				var apos: Vector2i = world.player
				if c.has("npc"):
					var an: Dictionary = world.npc(String(c.npc))
					if not an.is_empty():
						apos = an.pos
				world.bubble = {"pos": apos, "t": 0.65}
				Sfx.play(String(c.get("sfx", "alert")))
				world.queue_redraw()
				await get_tree().create_timer(float(c.get("sec", 0.45))).timeout
				world.bubble = {}
				world.queue_redraw()
		"start_trainer":
			var tr_id := String(c.get("id", ""))
			if world and tr_id != "":
				var tn: Dictionary = world.npc(tr_id)
				if not tn.is_empty() and not bool(tn.get("defeated", false)):
					var tdef := {"name": tn.name, "sprite": tn.sprite, "team": tn.team, "arena_kind": "trainer", "money": tn.get("money", 150), "doubles": tn.get("doubles", false)}
					var res_t := await battle_trainer(tdef, false)
					gs.flags.last_battle_won = res_t.get("winner", -1) == 0
					if res_t.get("winner", -1) == 0:
						tn.defeated = true
						gs.defeated_trainers[tn.id] = true
					if res_t.get("whiteout", false):
						return true
				else:
					gs.flags.last_battle_won = true
		"if":
			if _cond(c):
				await run_cmds(c.get("then", []))
			else:
				await run_cmds(c.get("else", []))
		"choice":
			var opts: Array = c.get("options", [])
			var branches: Array = c.get("branches", [])
			if opts.size() > 0:
				var picked := await _choice(String(c.get("prompt", "Choose:")), opts)
				if picked >= 0 and picked < branches.size():
					await run_cmds(branches[picked])
		"give":
			var give_n := int(c.get("n", 1))
			gs.give(c.item, give_n)
			Sfx.play("item_get")
			var iname := String(Rpg.ITEMS.get(c.item, {}).get("name", c.item))
			toast("Got %dx %s!" % [give_n, iname] if give_n > 1 else "Got %s!" % iname)
		"money":
			gs.money += int(c.n)
			Sfx.play("buy")
			toast("Got $%d!" % int(c.n))
		"quest":      # move a side quest to a step (world/quests.json)
			var was: int = int(gs.quests.get(c.id, -1))
			gs.quests[c.id] = int(c.step)
			if was < 0:
				toast("New quest: %s" % QUESTS[c.id].name)
			else:
				toast("Quest updated: %s" % QUESTS[c.id].name)
		"give_critter":
			var gc := Rpg.make(String(c.id), int(c.get("level", 5)), false)
			gc.shiny = bool(c.get("shiny", false))
			if c.has("hidden"):
				gc.hidden = bool(c.get("hidden", false))
			var where := gs.add_critter(gc)
			Sfx.jingle("catch_jingle")
			if gc.shiny:
				Sfx.play("shiny_sparkle")
			toast("%s%s joined your %s!" % ["Shiny " if gc.shiny else "", gc.name, "team" if where == "team" else "box"])
		"hide_self":   # the object that ran this script vanishes (its hide_flag is already set)
			if world:
				for o in world.M.objects:
					if gs.flags.get(String(o.get("hide_flag", "-")), false):
						world.unblock(o)
				world.queue_redraw()
		"take":
			gs.take(c.item, int(c.get("n", 1)))
		"revive_fossils":   # the Fossil Museum machine: wakes every small fossil in the bag (not the three legends)
			var any := false
			for iid in gs.bag.keys():
				var it: Dictionary = Rpg.ITEMS.get(iid, {})
				if it.get("kind", "") != "fossil" or int(it.get("level", 99)) > 30:
					continue
				while gs.bag.get(iid, 0) > 0:
					gs.take(iid)
					any = true
					var fos_id := String(it.revives)
					var was_caught := (String(gs.dex.get(fos_id, "")) == "caught")
					var fos_odds := maxi(6, int(DB.RPG.get("shiny_odds", 128)) / 8)
					var fos_shiny := (DB.rng.randi() % fos_odds == 0)
					var fos_ha := (String(DB.DEFS.get(fos_id, {}).get("hidden_trait", "")) != "" and DB.rng.randf() < 0.25)
					await say([{"s": "narrator", "t": "The machine hums. The %s glows%s, cracks open..." % [it.name, " with a dazzling golden shimmer" if fos_shiny else ""]}])
					var fc := Rpg.make(fos_id, int(it.get("level", 15)), false)
					fc.shiny = fos_shiny
					fc.hidden = fos_ha
					var where := gs.add_critter(fc)
					Sfx.jingle("catch_jingle")
					if fc.shiny:
						Sfx.play("shiny_sparkle")
					if not was_caught:
						await _new_entry(fc, where)
					if await _yes_no("Give a nickname to your revived %s?" % fc.name):
						var nick := (await _ask_name("Nickname for %s:" % fc.name, fc.name)).strip_edges()
						if nick != "" and nick.to_lower() != fc.name.to_lower():
							fc.nickname = nick
					toast("%s%s joined your %s!" % ["Shiny " if fc.shiny else "", fc.display_name(), "party" if where == "team" else "PC Box"])
					gs.flags["fossils_revived"] = int(gs.flags.get("fossils_revived", 0)) + 1
					_trophy_check()
			if not any:
				await say([{"s": "local", "t": "No fossils today? Come back if you find one. They turn up in caves and old digs."}])
		"heal":
			gs.heal_all()
			if world and String(world.M.id) != "lab":
				if String(world.M.id) == "pokecenter_in":
					var hmap := String(gs.flags.get("_ret_map", "hearthmoor"))
					var hx := int(gs.flags.get("_ret_x", 14))
					var hy := int(gs.flags.get("_ret_y", 14))
					gs.heal_point = [hmap, hx, hy]
					gs.travel_points[hmap] = [hx, hy]
					Sfx.duck(-14.0, 1.55)
					Sfx.play("pokecenter_heal")
				else:
					gs.heal_point = [String(world.M.id), world.player.x, world.player.y]
					gs.travel_points[String(world.M.id)] = [world.player.x, world.player.y]
					Sfx.play("buff")
			else:
				Sfx.play("buff")
		"pc":
			await _box_menu()
		"strata_tower":   # the Battle Tower desk in Strataholm
			await strata_tower()
		"save":
			gs.save()
			Sfx.play("save_ok")
			toast("Game saved!")
			toast("Game saved.")
		"warp":
			busy = false
			enter_map(c.map, Vector2i(int(c.pos[0]), int(c.pos[1])), c.get("facing", "down"))
			await get_tree().process_frame
			busy = true
		"escort":   # NPC leads the player smoothly along a path to a door/spot instead of teleporting!
			if world:
				var n: Dictionary = world.npc(c.npc)
				if not n.is_empty():
					var dst: Vector2i
					if c.has("to"):
						dst = Vector2i(int(c.to[0]), int(c.to[1]))
					else:
						var ep := _npc_entry_point(n.pos)
						dst = Vector2i(ep.pos.round())
					await _escort_player(n, dst, bool(c.get("enter_door", true)), 0.14)
		"walk_player":
			if world and c.has("to"):
				await _walk_player_smooth(Vector2i(int(c.to[0]), int(c.to[1])), 0.14)
				if c.has("facing"):
					world.facing = String(c.facing)
					world.queue_redraw()
		"show", "hide":
			if world:
				var n: Dictionary = world.npc(c.npc)
				if not n.is_empty():
					var want_hide: bool = (c.cmd == "hide")
					var is_human: bool = not DB.DEFS.has(String(n.get("sprite", "")))
					var near_cam: bool = Vector2(n.pos).distance_to(Vector2(world.player)) <= 15.0
					if not is_human or c.get("instant", false) or not near_cam or n.hidden == want_hide:
						n.hidden = want_hide
						n.draw_pos = Vector2(n.pos)
						world.queue_redraw()
					elif not want_hide:
						# Classic Pokemon entrance: emerge from nearest door/exit mat or walk in from off-screen
						var dest_pos: Vector2i = n.pos
						var entry := _npc_entry_point(dest_pos)
						if entry.is_door:
							Sfx.play("door")
						n.draw_pos = entry.pos
						n.hidden = false
						await _walk_npc_smooth(n, entry.pos, dest_pos, 0.14)
						_face_toward(n, world.player)
						world.queue_redraw()
					else:
						# Classic Pokemon exit: walk smoothly out the door or off-screen before disappearing
						var exit_pt := _npc_entry_point(n.pos)
						await _walk_npc_smooth(n, Vector2(n.pos), Vector2i(exit_pt.pos.round()), 0.15)
						if exit_pt.is_door:
							Sfx.play("door_exit")
						n.hidden = true
						n.pos = n.get("home", n.pos)
						n.draw_pos = Vector2(n.pos)
						world.queue_redraw()
		"approach":   # NPC runs from their current spot (if visible), explicit door/tile, or nearest building door right up to the player with "!" alert
			if world:
				var n: Dictionary = world.npc(c.npc)
				if not n.is_empty():
					var dest := Vector2i(world.player.x, world.player.y + 1)
					if world.blocked(dest, n):
						dest = Vector2i(world.player.x, world.player.y - 1)
					var start_pos: Vector2
					var is_door := false
					if c.has("from"):
						start_pos = Vector2(int(c.from[0]), int(c.from[1]))
						is_door = bool(c.get("door", false))
					elif not n.hidden:
						# Already on the map: walk smoothly from where they actually are (no teleporting!)
						start_pos = Vector2(n.pos)
					else:
						var entry := _npc_entry_point(dest)
						start_pos = entry.pos
						is_door = bool(entry.is_door)
					n["script_walk"] = true
					n.draw_pos = start_pos
					n.pos = Vector2i(start_pos.round())
					n.hidden = false
					if is_door:
						Sfx.play("door")
					world.bubble = {"pos": world.player, "t": 0.65}
					Sfx.play("alert")
					await get_tree().create_timer(0.38).timeout
					world.bubble = {}
					var walk_spd := 0.24 if start_pos.distance_to(Vector2(dest)) > 8.0 else 0.16
					await _walk_npc_smooth(n, start_pos, dest, walk_spd)
					n.pos = dest
					n.draw_pos = Vector2(dest)
					_face_toward(n, world.player)
					world.facing = "down" if dest.y > world.player.y else ("up" if dest.y < world.player.y else ("right" if dest.x > world.player.x else "left"))
					world.queue_redraw()
		"move":
			if world and c.has("to"):
				var n: Dictionary = world.npc(c.npc)
				if not n.is_empty():
					var dest := Vector2i(int(c.to[0]), int(c.to[1]))
					var walk_spd := 0.24 if Vector2(n.pos).distance_to(Vector2(dest)) > 8.0 else 0.15
					await _walk_npc_smooth(n, Vector2(n.pos), dest, walk_spd)
					n.draw_pos = Vector2(n.pos)
					n.erase("script_walk")
					world.queue_redraw()
		"face":
			if world:
				var n: Dictionary = world.npc(c.npc)
				if not n.is_empty():
					n.facing = String(c.get("dir", c.get("facing", "down")))
					world.queue_redraw()
		"push":
			if world:
				var p: Vector2i = world.player + Vector2i(0, 1)
				if not world.blocked(p):
					world.place_player(p, "down")
		"sound":
			Sfx.play(c.id)
		"music":
			Sfx.music(c.id)
		"wait":
			await get_tree().create_timer(float(c.get("sec", 0.5))).timeout
		"badge":
			gs.badges.append(c.name)
			Sfx.duck(-14.0, 2.0)
			Sfx.play("badge_get")
			toast("%s! Level cap is now %d." % [c.name, gs.level_cap()])
			await say([{"s": "narrator", "t": "%s received the %s! Pokémon up to Lv%d will now obey!" % [gs.player_name, c.name, gs.level_cap()]}])
		"starter":
			await _starter_choice()
		"rival_pick":
			var mine := ""
			for cc in gs.team:
				if cc.keep:
					mine = cc.id
			gs.rival_starter = COUNTER.get(mine, "finnip")
		"battle":
			var res := {}
			if c.has("wild"):
				var wc := Rpg.make(String(c.wild), int(c.get("level", 3)), false)
				# Rare interactables are cleanly either a Rare Shiny OR a Hidden Ability Rare Pokémon
				if bool(c.get("shiny", false)):
					wc.shiny = true
					wc.hidden = false
				elif bool(c.get("hidden", false)):
					wc.hidden = true
					wc.shiny = false
				if String(c.get("held", "")) != "":
					wc.held = String(c.held)
				Sfx.play("cry_" + wc.id)
				if wc.shiny:
					Sfx.play("shiny_sparkle")
				res = await battle_wild(wc, c)
			else:
				if String(c.get("kind", "")) == "rival":
					var hurt := false
					for pc in gs.team:
						if pc.cur_hp < pc.hp:
							hurt = true
							break
					if hurt:
						await say([{"s": "rowan", "t": "Hold on — your Pokémon look worn out! I want to beat you at full strength. Let me heal your team first!"}])
						gs.heal_all()
						Sfx.play("buff")
						toast("Your team was restored to full HP before the Rival battle!")
				var tr: Dictionary = TRAINERS[c.trainer].duplicate(true)
				tr.name = _tok(tr.name)
				res = await battle_trainer(tr, c.get("lose_ok", false), c)
			gs.flags.last_battle_won = (res.get("winner", -1) == 0 and not bool(res.get("fled", false))) or bool(res.get("caught", false))
			gs.flags["last_battle_caught"] = bool(res.get("caught", false))
			gs.flags["last_battle_fled"] = bool(res.get("fled", false))
			if c.has("wild") and bool(res.get("caught", false)):
				gs.flags["caught_" + String(c.wild)] = true
				_sync_story_quests()
			if res.get("whiteout", false):
				return true
		"shop":
			await _shop()
		"pokenav":
			_pokenav_menu()
		"fusion_lab":
			_fusion_lab_menu(false, "fuse")
		"boutique":
			await _wardrobe(true)
		"end_slice":
			await scene("slice_end")
		"hall_of_fame":   # the Champion is beaten: record the team that did it
			Sfx.play("champion")
			var names: Array = gs.team.map(func(t): return "%s Lv%d" % [t.name, t.level])
			gs.flags["champion"] = true
			gs.flags["champion_beaten"] = true
			gs.flags["champion_done"] = true
			gs.flags["postgame"] = true
			_sync_story_quests()
			var hof: Array = gs.flags.get("hall_of_fame_teams", [])
			hof.append(names)
			gs.flags["hall_of_fame_teams"] = hof
			await say([{"s": "narrator", "t": "HALL OF FAME. %s, Champion of Primova, with %s." % [gs.player_name, ", ".join(PackedStringArray(names))]}])
	return false


## Outfits (data/outfits.json): the tailor sells dyes (shop=true); the Wardrobe swaps owned ones.
func _wardrobe(shop: bool) -> void:
	var defs: Dictionary = Data.OUTFITS.get("outfits", {}) if not Data.OUTFITS.is_empty() else {}
	if defs.is_empty():
		Data.set_outfit(gs.look, gs.outfit)
		defs = Data.OUTFITS.outfits
	_modal(func(v: VBoxContainer, m: Control):
		v.add_child(_label(("Stitch & Fossil  ·  $%d" % gs.money) if shop else "Wardrobe", 26, Color("#ffcf3f")))
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(row)
		for view in ["down", "side", "up"]:
			var tr := TextureRect.new()
			tr.texture = Data.world_tex("%s_%s" % [gs.look, view])
			tr.custom_minimum_size = Vector2(72, 96)
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			row.add_child(tr)
		for id in defs:
			var d: Dictionary = defs[id]
			var owned: bool = id in gs.outfits_owned
			if not owned and (not shop or int(d.get("price", 0)) <= 0):
				continue
			var h := HBoxContainer.new()
			v.add_child(h)
			var sw := ColorRect.new()
			sw.custom_minimum_size = Vector2(22, 22)
			sw.color = Color.from_hsv(float(d.get("hue", 0.6)), float(d.get("sat", 0.3)), clampf(0.8 * float(d.get("val", 1.0)), 0.1, 1.0)) if d.has("hue") else Color("#3a4a8a")
			h.add_child(sw)
			var tag := "  (wearing)" if gs.outfit == id else ("" if owned else "  $%d" % int(d.price))
			var l := _label(String(d.name) + tag, 17, Color.WHITE, false)
			l.custom_minimum_size = Vector2(300, 0)
			h.add_child(l)
			_button("Wear" if owned else "Buy", h, func():
				if not owned:
					if gs.money < int(d.price):
						toast("Not enough money.")
						return
					gs.money -= int(d.price)
					gs.outfits_owned.append(id)
					Sfx.play("buy")
				gs.outfit = id
				Data.set_outfit(gs.look, id)
				Sfx.play("evolve")
				m.queue_free()
				choice_done.emit(true))
		var close_ward := func():
			m.queue_free()
			choice_done.emit(false)
		m.set_meta("esc_close", close_ward)
		_button("Done", v, close_ward, true))
	if await choice_done:
		await _wardrobe(shop)


## Skyreed Whistle (Infinite Fusion's Teleport idea): opens the Pokémon-style Region Map in Fly mode!
func _fast_travel() -> void:
	if world == null or not world.M.get("outdoor", true):
		toast("You need open sky to call the glider.")
		return
	if gs.travel_points.is_empty():
		toast("Rest at a heal spot first, and the glider will know the way.")
		return
	_region_map_menu(true)


func _do_fly_to(mid: String) -> void:
	if not gs.travel_points.has(mid):
		toast("Visit and rest at that town's heal spot first to Fly there!")
		return
	busy = true
	Sfx.play("whoosh")
	toast("A glider swoops down and lifts you into the sky!")
	var fade := ColorRect.new()
	fade.color = Color(0.85, 0.93, 1.0, 0.0)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.z_index = 60
	add_child(fade)
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.55)
	await tw.finished
	var p: Array = gs.travel_points[mid]
	enter_map(mid, Vector2i(int(p[0]), int(p[1])), "down")
	Sfx.play("whoosh")
	var tw2 := create_tween()
	tw2.tween_property(fade, "color:a", 0.0, 0.55)
	await tw2.finished
	fade.queue_free()
	busy = false


## Authentic Pokémon B2W2-style Interactive Region Map of Primova (accessible via [M], Poké Gear, or Fly).
func _region_map_menu(fly_mode := false) -> void:
	busy = true
	var root := Control.new()
	root.set_meta("box", true)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	var close_fn := func():
		if is_instance_valid(root):
			root.queue_free()
		busy = false
	root.set_meta("esc_close", close_fn)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.045, 0.08, 0.96)
	root.add_child(bg)

	var frame := PanelContainer.new()
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = Color(0.055, 0.072, 0.12, 0.98)
	fsb.border_color = Color("#e8b648")
	fsb.set_border_width_all(2)
	fsb.set_corner_radius_all(16)
	fsb.set_content_margin_all(14)
	frame.add_theme_stylebox_override("panel", fsb)
	frame.position = Vector2(46, 26)
	frame.size = Vector2(1188, 668)
	root.add_child(frame)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	frame.add_child(v)

	var cur_map := String(world.M.id) if (world and not world.M.is_empty()) else String(gs.map)
	var start_tab := "hoenn" if (cur_map == "hoenn_hub" or gs.region == "hoenn") else "unova"

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	v.add_child(hdr)
	var ttl := _label("🗺  PRIMOVA REGION MAP" + ("  ·  SELECT DESTINATION TO FLY" if fly_mode else "  ·  TOWN MAP [M]"), 21, Color("#ffd86b"))
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(ttl)
	var tab_unova: Button
	var tab_hoenn: Button
	tab_unova = _button("🗺 Primova", hdr, func(): pass, true)
	tab_hoenn = _button("🌊 Hoenn (IF2 · Separate)", hdr, func(): pass, true)
	hdr.add_child(_label("Badges: %d / 8" % gs.badges.size(), 14, Color("#69f0ae"), false))
	_button("Close [Esc]", hdr, close_fn, true)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	v.add_child(body)

	# Full B2W2 Primova interactive landmark nodes (exact normalized coordinates onto 812x542 borderless unova_primal_map.png)
	var unova_nodes := [
		{"id": "hearthmoor", "name": "Ambercrest City · Amber Lookout", "kind": "town", "pos": Vector2(46, 464), "badge": "", "desc": "B2W2 southwest starter hillside town crowned by the glowing Amber Lookout Monolith, Aunt Wren's Home & Prof. Valencius's Amber Field Lab."},
		{"id": "route1", "name": "Route 19 · Cycad Trail", "kind": "gym", "pos": Vector2(96, 382), "badge": "Sprout Badge", "leader": "Camper Ezra (Grass)", "legends": ["elderbough"], "desc": "Autumn-gold trails, jumpable ledges, Fernstead Ranch, Resin Grove's Elder Bough shrine, and the Ambercrest Lookout Gym."},
		{"id": "cinderreach", "name": "Cinderport City · Amber Refinery", "kind": "gym", "pos": Vector2(182, 392), "badge": "Ember Badge", "leader": "Hiker Bram (Fire)", "desc": "Industrial brick harbor & amber-steam refinery with ferries across Strataholm Bay and the fiery Cinderport Gym."},
		{"id": "tunnel6_2", "name": "Strataholm Undervaults · Magma Passage", "kind": "legend", "pos": Vector2(372, 488), "badge": "", "legends": ["pyrrhosk"], "desc": "Ancient volcanic magma fissure deep below Strataholm's amber bedrock where Primal Pyrrhosk slumbers."},
		{"id": "lanternmire", "name": "Strataholm City · Amber Quarter", "kind": "gym", "pos": Vector2(406, 470), "badge": "Lantern Badge", "leader": "Mystic Lys (Ghost)", "desc": "Towering five-pier harbor metropolis rising on amber-veined stone, home to the Amberwisp Hall Gym & Skycrest Bridge."},
		{"id": "lantern_ruins", "name": "Sunbone Ruins · Fossil Basin", "kind": "legend", "pos": Vector2(358, 394), "badge": "", "legends": ["morrowisp", "nyxaurel"], "desc": "Half-buried sandstone pyramids & colossal dinosaur rib-cage fossils in the Fossil Basin — shrine of Primal Morrowisp & Mythical Nyxaurel."},
		{"id": "voltspire", "name": "Solflare City · Amber Stadium", "kind": "gym", "pos": Vector2(402, 336), "badge": "Turbine Badge", "leader": "Ranger Tobi (Electric)", "legends": ["echo"], "desc": "Vibrant metropolis with its glowing Ferris wheel, twin amber battle stadiums, Fusion Connoisseur & Solflare Resonance Vault (home of Mythical Echo)."},
		{"id": "lightning_grove", "name": "Dawnfern Amber Woods", "kind": "legend", "pos": Vector2(452, 294), "badge": "", "legends": ["fulgaron", "voltaptera"], "desc": "Bioluminescent prehistoric fern woods northeast of Solflare — domain of Fulgaron & Fossil Legend Voltaptera."},
		{"id": "sandhollow", "name": "Quarrymaw City · Amber Quarry", "kind": "gym", "pos": Vector2(178, 224), "badge": "Dynasty Badge", "leader": "Breeder Mika (Rock)", "desc": "Terraced mining port & PWT colosseum peninsula guarding Ambervein Quarry, Sunbone Citadel & Sarcolith's seal.", "legends": ["sarcolith"]},
		{"id": "wyrm_cave", "name": "Voltstone Amber Cavern", "kind": "legend", "pos": Vector2(82, 154), "badge": "", "legends": ["aeonyx"], "desc": "Glowing magnetic blue-and-amber crystal caverns beside Galewing Airfield — domain of Apex Fossil Aeonyx."},
		{"id": "wyrmrest", "name": "Wyrmspine Citadel · Dragon Plaza", "kind": "gym", "pos": Vector2(406, 142), "badge": "Wyrm Badge", "leader": "Warden Odessa (Dragon)", "desc": "Iconic Dragon Citadel framed by colossal fossilized dragon-rib arches & amber obelisks — site of the Amber Frigate siege & Hall of First Bones."},
		{"id": "basalt_caverns", "name": "Caldera Maw · Magma Rift", "kind": "legend", "pos": Vector2(618, 196), "badge": "", "legends": ["origenix"], "desc": "Smoking volcanic caldera veined with fossil ribs and molten First-Age amber — deep sanctuary of Mythical Origenix."},
		{"id": "rimeholt", "name": "Coralspire City · Amber Lagoon", "kind": "gym", "pos": Vector2(742, 102), "badge": "Tide Badge", "leader": "Swimmer Juno (Water)", "desc": "Tropical stilt-house boardwalk city built over glowing coral-amber reefs, linked southward by the glass Reef Tube."},
		{"id": "rime_bay", "name": "Tideglass Bay · Abyssal Trench", "kind": "legend", "pos": Vector2(748, 206), "badge": "", "legends": ["thalassyr", "nacrelle"], "desc": "Sunken ancient seafloor ruins offshore from Tideglass Bay — domain of Primal Thalassyr & Pearl Oracle Nacrelle."},
		{"id": "glacier", "name": "Rimecrater Chasm · Frozen Core", "kind": "legend", "pos": Vector2(638, 66), "badge": "", "legends": ["cryodon", "meteorath"], "desc": "Ringed frost crater lined with amber-locked ice monoliths — frozen lair of Fossil Titan Cryodon & Astral Comet Meteorath."},
		{"id": "summit_hall", "name": "Mirefrost · Wyrmspire Hall", "kind": "gym", "pos": Vector2(174, 46), "badge": "Summit Badge", "leader": "Warden Rook (Fighting)", "desc": "Ancient mossy fossil-rib spire rising above the northwest marshes — final 8th Gym before Victory Summit."},
		{"id": "crown_village", "name": "Wallstone Village · Amber Bastion", "kind": "town", "pos": Vector2(634, 120), "badge": "", "desc": "Historic circular stone-walled bastion nestled below Rimecrater Chasm & the mountain trail climbing Victory Road."},
		{"id": "crown_summit", "name": "Primova League · Victory Summit", "kind": "league", "pos": Vector2(406, 38), "badge": "", "leader": "Primova League Council", "legends": ["aurelith", "zenithar"], "desc": "Dark-stone-and-gold castle crowning Victory Road: Elite Four, Champion Aurora, Primal Aurelith & Victory Peak's Celestial Zenithar."},
		{"id": "sanctum_solaryx", "name": "Heartgrove · Solaryx World-Tree", "kind": "legend", "pos": Vector2(406, 218), "badge": "", "legends": ["amberquaza"], "desc": "Post-game mystical primeval World-Tree ringed by 4 amber monoliths at Primova's heart — sacred throne of Solaryx!"},
		{"id": "sanctum_sylveris", "name": "Canopy Atoll · Sylveris Islet", "kind": "legend", "pos": Vector2(780, 34), "badge": "", "legends": ["ambervoir"], "desc": "Remote northeastern emerald sanctuary islet crowned by a glowing amber spire — hidden sanctuary of Mythical Sylveris!"},
	]
	# Completely separate Hoenn (Infinite Fusion 2) region map nodes!
	var hoenn_nodes := [
		{"id": "hoenn_hub", "name": "Slateport Harbor · Hoenn (IF2)", "kind": "legend", "pos": Vector2(406, 316), "badge": "", "legends": ["rayquaza", "groudon", "kyogre"], "desc": "Separate Infinite Fusion 2 Post-Game Region! Sail from Primova after becoming Champion to explore Slateport Harbor and challenge Hoenn's Weather Trio (Rayquaza, Groudon & Kyogre)!"},
	]

	var unova_by_id := {}
	for nd in unova_nodes:
		unova_by_id[nd.id] = nd
	var hoenn_by_id := {}
	for nd in hoenn_nodes:
		hoenn_by_id[nd.id] = nd

	var alias_map := {
		"farmhouse_loft": "hearthmoor", "farmhouse_ground": "hearthmoor", "lab": "hearthmoor", "cottage": "hearthmoor",
		"route2": "cinderreach", "route3": "cinderreach", "cinder_pier": "cinderreach", "ember_ring": "cinderreach", "tunnel6_1": "tunnel6_2", "spiral_cave": "route1",
		"mire_landing": "lanternmire", "route4": "lanternmire", "lantern_hall": "lanternmire", "accord_warehouse": "lantern_ruins",
		"route5": "voltspire", "route6": "voltspire", "turbine_hall_in": "voltspire", "turbine_roof": "voltspire", "accord_archive": "voltspire",
		"dune_landing": "sandhollow", "route7": "sandhollow", "desert_palace": "sandhollow", "talon_hideout": "sandhollow",
		"wyrm_landing": "wyrmrest", "route8": "wyrmrest", "relic_hall": "wyrmrest",
		"rime_landing": "rimeholt", "route9": "rimeholt", "tide_hall": "rimeholt", "accord_roof": "glacier",
		"crown_landing": "crown_village", "route10": "crown_village",
		"route11": "crown_summit", "summit_path": "crown_summit", "council_hall": "crown_summit", "champion_room": "crown_summit",
	}
	var player_node_id := String(alias_map.get(cur_map, cur_map))
	if start_tab == "unova" and not unova_by_id.has(player_node_id):
		player_node_id = "hearthmoor"
	elif start_tab == "hoenn":
		player_node_id = "hoenn_hub"

	var state := {"tab": start_tab, "sel": player_node_id}
	var unova_tex: Texture2D = Data.world_tex("unova_primal_map")

	# Left: High-Detail Borderless Map Canvas (exact 3:2 aspect for Primova art!)
	var map_frame := PanelContainer.new()
	var mfsb := StyleBoxFlat.new()
	mfsb.bg_color = Color("#0c2440")
	mfsb.border_color = Color("#e8b648")
	mfsb.set_border_width_all(2)
	mfsb.set_corner_radius_all(12)
	mfsb.set_content_margin_all(4)
	map_frame.add_theme_stylebox_override("panel", mfsb)
	map_frame.custom_minimum_size = Vector2(820, 550)
	body.add_child(map_frame)

	var canvas := Control.new()
	canvas.custom_minimum_size = Vector2(812, 542)
	canvas.clip_contents = true
	map_frame.add_child(canvas)

	# Right: Sleek Location Inspector Card
	var info_p := PanelContainer.new()
	var ipsb := StyleBoxFlat.new()
	ipsb.bg_color = Color(0.075, 0.095, 0.155, 0.96)
	ipsb.border_color = Color("#3a4e72")
	ipsb.set_border_width_all(2)
	ipsb.set_corner_radius_all(12)
	ipsb.set_content_margin_all(14)
	info_p.add_theme_stylebox_override("panel", ipsb)
	info_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(info_p)

	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 10)
	info_p.add_child(iv)
	var loc_name := _label("", 21, Color("#ffd86b"))
	loc_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	iv.add_child(loc_name)
	var loc_tag := _label("", 12, Color("#48c6d8"), false)
	iv.add_child(loc_tag)
	var loc_desc := _label("", 13, Color("#dce6f6"), false)
	loc_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	iv.add_child(loc_desc)
	var loc_gym := _label("", 13, Color("#69f0ae"), false)
	loc_gym.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	iv.add_child(loc_gym)
	var loc_sp := Control.new()
	loc_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	iv.add_child(loc_sp)
	var fly_btn := _button("✈ Fly Here!", iv, func():
		var target_id: String = state.sel
		if is_instance_valid(root):
			root.queue_free()
		_do_fly_to(target_id), true)
	var legend_l := _label("● Red/Green = Gym   ◆ Purple = Primal Shrine\n● Gold = League   ◎ White Ring = You Are Here\nClick any pin on the map to inspect" + (" or Fly!" if fly_mode else "."), 11, Color("#8aa4c4"), false)
	iv.add_child(legend_l)

	var hit_holder := Control.new()
	hit_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(hit_holder)

	var api := {}
	api["refresh"] = func():
		var is_hoenn: bool = (state.tab == "hoenn")
		var active_nodes: Array = hoenn_nodes if is_hoenn else unova_nodes
		var active_by_id: Dictionary = hoenn_by_id if is_hoenn else unova_by_id
		if not active_by_id.has(state.sel):
			state.sel = active_nodes[0].id
		ttl.text = ("🌊  HOENN REGION (INFINITE FUSION 2 · SEPARATE)" if is_hoenn else "🗺  PRIMOVA REGION MAP") + ("  ·  FLY" if fly_mode else "  ·  TOWN MAP [M]")
		tab_unova.modulate = Color("#ffd86b") if not is_hoenn else Color(0.68, 0.74, 0.84)
		tab_hoenn.modulate = Color("#6ee7ff") if is_hoenn else Color(0.68, 0.74, 0.84)

		for ch in hit_holder.get_children():
			ch.queue_free()
		for nd in active_nodes:
			var hb := Button.new()
			hb.flat = true
			hb.focus_mode = Control.FOCUS_NONE
			hb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			hb.position = nd.pos - Vector2(18, 18)
			hb.size = Vector2(36, 36)
			var nid: String = nd.id
			hb.pressed.connect(func():
				Sfx.play("click")
				state.sel = nid
				api["refresh"].call())
			hit_holder.add_child(hb)

		var nd: Dictionary = active_by_id[state.sel]
		loc_name.text = String(nd.name)
		var is_here: bool = (state.sel == player_node_id and ((is_hoenn and start_tab == "hoenn") or (not is_hoenn and start_tab == "unova")))
		var visited: bool = gs.travel_points.has(state.sel)
		loc_tag.text = ("◎ CURRENT LOCATION" if is_here else ("👑 PRIMAL LEGENDARY SANCTUM" if nd.kind == "legend" else ("✈ FLY POINT UNLOCKED" if visited else "◈ EXPLORE TO UNLOCK FLY")))
		loc_desc.text = String(nd.desc)
		var extra_lines := []
		var bname := String(nd.get("badge", ""))
		if bname != "":
			var got_b: bool = bname in gs.badges
			extra_lines.append("GYM: %s\nBadge: %s (%s)" % [String(nd.get("leader", "")), bname, "★ EARNED" if got_b else "Not yet earned"])
		elif nd.kind == "league":
			extra_lines.append("FINAL CHALLENGE: Primova League Council & Champion Aurora")
		var legs: Array = nd.get("legends", [])
		if not legs.is_empty():
			var lp := []
			for lid in legs:
				var lname := String(DB.DEFS.get(String(lid), {}).get("name", String(lid)))
				var caught_l := String(gs.dex.get(String(lid), "")) == "caught"
				lp.append("%s (%s)" % [lname, "★ CAUGHT" if caught_l else "Uncaught"])
			extra_lines.append("👑 LEGENDARY: " + " · ".join(lp))
		loc_gym.text = "\n\n".join(extra_lines)
		loc_gym.add_theme_color_override("font_color", Color("#e2b4ff") if nd.kind == "legend" else Color("#69f0ae"))
		var can_fly: bool = (not is_hoenn) and visited and (fly_mode or gs.bag.get("skyreed_whistle", 0) > 0) and world != null and world.M.get("outdoor", true)
		fly_btn.visible = (not is_hoenn) and (fly_mode or gs.bag.get("skyreed_whistle", 0) > 0)
		fly_btn.disabled = not can_fly
		fly_btn.text = "✈ Fly to %s!" % String(nd.name).get_slice(" ·", 0) if can_fly else ("Visit %s to Unlock Fly" % String(nd.name).get_slice(" ·", 0))
		canvas.queue_redraw()

	tab_unova.pressed.connect(func():
		Sfx.play("click")
		state.tab = "unova"
		state.sel = player_node_id if unova_by_id.has(player_node_id) else "hearthmoor"
		api["refresh"].call())
	tab_hoenn.pressed.connect(func():
		Sfx.play("click")
		state.tab = "hoenn"
		state.sel = "hoenn_hub"
		api["refresh"].call())

	canvas.draw.connect(func():
		var W := canvas.size.x
		var H := canvas.size.y
		var is_hoenn: bool = (state.tab == "hoenn")
		if not is_hoenn and unova_tex != null:
			# Crisp, zero-text B2W2 Primova pixel-art regional map!
			canvas.draw_texture_rect(unova_tex, Rect2(0, 0, W, H), false)
		else:
			# Completely separate Hoenn (Infinite Fusion 2) Ocean & Archipelago view
			canvas.draw_rect(Rect2(0, 0, W, H), Color("#114a7a"))
			for gx in range(0, int(W), 32):
				canvas.draw_line(Vector2(gx, 0), Vector2(gx, H), Color(1, 1, 1, 0.05), 1.0)
			for gy in range(0, int(H), 32):
				canvas.draw_line(Vector2(0, gy), Vector2(W, gy), Color(1, 1, 1, 0.05), 1.0)
			var h_land := PackedVector2Array([Vector2(180, 140), Vector2(460, 110), Vector2(640, 190), Vector2(590, 355), Vector2(430, 390), Vector2(230, 350), Vector2(150, 240)])
			var h_cen := Vector2(406, 260)
			var h_shoal := PackedVector2Array()
			for pt in h_land:
				h_shoal.append(h_cen + (pt - h_cen) * 1.12)
			canvas.draw_colored_polygon(h_shoal, Color("#2488b0"))
			canvas.draw_colored_polygon(h_land, Color("#4ea854"))
			var h_loop := h_land.duplicate()
			h_loop.append(h_land[0])
			canvas.draw_polyline(h_loop, Color("#8ee27a"), 3.0)
			# Sky Pillar eastern islet
			canvas.draw_circle(Vector2(692, 270), 34.0, Color("#2488b0"))
			canvas.draw_circle(Vector2(692, 270), 22.0, Color("#569668"))

		var active_nodes: Array = hoenn_nodes if is_hoenn else unova_nodes
		for nd in active_nodes:
			var p: Vector2 = nd.pos
			var is_sel: bool = (nd.id == state.sel)
			var is_here: bool = (nd.id == player_node_id and ((is_hoenn and start_tab == "hoenn") or (not is_hoenn and start_tab == "unova")))
			var visited: bool = gs.travel_points.has(nd.id)
			var bname := String(nd.get("badge", ""))
			var earned := bname != "" and (bname in gs.badges)
			var n_col := Color("#ffd86b") if nd.kind == "league" else (Color("#c470ff") if nd.kind == "legend" else (Color("#ff5252") if nd.kind == "gym" else Color("#38d6f0")))
			if earned:
				n_col = Color("#69f0ae")
			if is_sel:
				canvas.draw_circle(p, 16.0, Color(1.0, 0.88, 0.42, 0.42))
				canvas.draw_arc(p, 15.0, 0, TAU, 24, Color("#ffe878"), 2.6)
			var r := 7.5 if nd.kind in ["gym", "league"] else 6.2
			if nd.kind == "legend":
				var dia_out := PackedVector2Array([p + Vector2(0, -r - 2.5), p + Vector2(r + 2.5, 0), p + Vector2(0, r + 2.5), p + Vector2(-r - 2.5, 0)])
				var dia_in := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
				canvas.draw_colored_polygon(dia_out, Color("#ffe878"))
				canvas.draw_colored_polygon(dia_in, n_col)
			else:
				canvas.draw_circle(p, r + 2.2, Color(0.05, 0.07, 0.12, 0.94))
				canvas.draw_circle(p, r, n_col)
			if visited:
				canvas.draw_circle(p, 2.5, Color.WHITE)
			if is_here:
				canvas.draw_arc(p, 11.5, 0, TAU, 24, Color.WHITE, 2.5))

	api["refresh"].call()


## Script conditions: flag, quest step (at least), Ambrix-style family forms registered.
func _cond(c: Dictionary) -> bool:
	if c.has("all_flags"):
		for fl in c.all_flags:
			if not bool(gs.flags.get(String(fl), false)):
				return false
		return true
	if c.has("not_flag"):
		return not bool(gs.flags.get(String(c.not_flag), false))
	if c.has("defeated"):
		return bool(gs.defeated_trainers.get(String(c.defeated), false))
	if c.has("has_fusion"):
		return gs.team.any(func(x): return x.fused) or gs.box.any(func(x): return x.fused)
	if c.has("badges_min"):
		return gs.badges.size() >= int(c.badges_min)
	if c.has("flag"):
		return gs.flags.get(c.flag, false)
	if c.has("quest"):
		return int(gs.quests.get(c.quest, -1)) >= int(c.get("step", 0))
	if c.has("forms"):
		return forms_registered(String(c.forms)) >= int(c.get("min", 1))
	return false


## How many evolved forms of a family (critters.json "from") are caught in the dex.
func forms_registered(base: String) -> int:
	var n := 0
	for cid in DB.DEFS:
		if String(DB.DEFS[cid].get("from", "")) == base and gs.dex.get(cid, "") == "caught":
			n += 1
	return n


func _sync_story_quests() -> void:
	if gs == null:
		return
	var nb := gs.badges.size()
	var m_id := String(world.M.id) if world and world.M else String(gs.map)
	# 1. Main Villain Plot: The Amber Chain — Genesis Reset
	if not gs.quests.has("amber_chain"):
		gs.quests["amber_chain"] = 0
	var ac := int(gs.quests["amber_chain"])
	if ac < 1 and (nb >= 3 or m_id in ["desert_palace", "sandhollow", "accord_archive"]):
		gs.quests["amber_chain"] = 1
	if int(gs.quests["amber_chain"]) < 2 and (nb >= 6 or gs.flags.get("c4_hale", false) or m_id in ["crown_summit", "accord_roof"]):
		gs.quests["amber_chain"] = 2
	if int(gs.quests["amber_chain"]) < 3 and (nb >= 8 or gs.flags.get("hale_done", false) or gs.flags.get("champion_done", false)):
		gs.quests["amber_chain"] = 3
	# 2. The Three Legendary Fossils (Aeonyx, Cryodon, Voltaptera)
	if not gs.quests.has("legendary_fossils"):
		gs.quests["legendary_fossils"] = 0
	var fos_caught := 0
	for fid in ["aeonyx", "cryodon", "voltaptera"]:
		if gs.dex.get(fid, "") == "caught":
			fos_caught += 1
	var has_fos_item := int(gs.bag.get("amber_heart", 0)) + int(gs.bag.get("glacier_skull", 0)) + int(gs.bag.get("storm_wing", 0)) > 0
	if int(gs.quests["legendary_fossils"]) < 1 and (fos_caught >= 1 or has_fos_item or nb >= 4):
		gs.quests["legendary_fossils"] = 1
	if fos_caught >= 3:
		gs.quests["legendary_fossils"] = 2
	# 3. Myths of the First Age
	if nb >= 5 and not gs.quests.has("first_age_myths"):
		gs.quests["first_age_myths"] = 0
	if gs.quests.has("first_age_myths"):
		var has_aq: bool = String(gs.dex.get("amberquaza", "")) == "caught"
		var has_av: bool = String(gs.dex.get("ambervoir", "")) == "caught"
		if has_aq and has_av:
			gs.quests["first_age_myths"] = 2
		elif has_aq or has_av or fos_caught >= 1:
			gs.quests["first_age_myths"] = maxi(int(gs.quests["first_age_myths"]), 1)
	# 4. Epoch Legend Plots: Solaryx & Sylveris
	if int(gs.quests.get("amber_chain", 0)) >= 2 or nb >= 6:
		if not gs.quests.has("amberquaza_plot"):
			gs.quests["amberquaza_plot"] = 0
		if not gs.quests.has("ambervoir_plot"):
			gs.quests["ambervoir_plot"] = 0
	if gs.quests.has("amberquaza_plot"):
		if gs.dex.get("amberquaza", "") == "caught":
			gs.quests["amberquaza_plot"] = 2
		elif fos_caught >= 1 or nb >= 7:
			gs.quests["amberquaza_plot"] = maxi(int(gs.quests["amberquaza_plot"]), 1)
	if gs.quests.has("ambervoir_plot"):
		if gs.dex.get("ambervoir", "") == "caught":
			gs.quests["ambervoir_plot"] = 2
		elif gs.fusion_dex.size() >= 1 or gs.dex.values().count("caught") >= 6:
			gs.quests["ambervoir_plot"] = maxi(int(gs.quests["ambervoir_plot"]), 1)
	# 5. Post-Game Hoenn Expedition (Infinite Fusion)
	if nb >= 7 or gs.flags.get("champion_done", false):
		if not gs.quests.has("hoenn_voyage"):
			gs.quests["hoenn_voyage"] = 0
		if gs.flags.get("hoenn_visited", false):
			gs.quests["hoenn_voyage"] = 2
		elif gs.flags.get("champion_done", false) or nb >= 8:
			gs.quests["hoenn_voyage"] = maxi(int(gs.quests["hoenn_voyage"]), 1)


func _quest_log() -> bool:
	_sync_story_quests()
	var opened_sub := {"v": false}
	_modal(func(v: VBoxContainer, m: Control):
		var close_q := func():
			m.queue_free()
			choice_done.emit(false)
		m.set_meta("esc_close", close_q)
		v.add_child(_label("Story & Quests", 26, Color("#ffcf3f")))
		if gs.quests.is_empty():
			v.add_child(_label("No quests yet. Talk to people in town!", 16, Color("#9aa0cf"), false))
		var sc := ScrollContainer.new()
		sc.custom_minimum_size = Vector2(620, 410)
		v.add_child(sc)
		var qv := VBoxContainer.new()
		qv.add_theme_constant_override("separation", 8)
		sc.add_child(qv)
		for qid in gs.quests:
			var q: Dictionary = QUESTS.get(qid, {})
			if q.is_empty():
				continue
			var st: int = int(gs.quests[qid])
			var done: bool = st >= q.steps.size() - 1
			qv.add_child(_label(("✔ " if done else "• ") + String(q.name) + "  (" + String(q.giver) + ")", 18, Color("#7dffa0") if done else Color("#ffe082"), false))
			var tx := String(q.steps[mini(st, q.steps.size() - 1)]).replace("{forms}", str(forms_registered("ambrix")))
			var l := _label(tx, 14, Color("#cfd3ff"), false)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size = Vector2(580, 0)
			qv.add_child(l)
			# Playable Story Climax Sanctum Biomes for Solaryx & Sylveris once unlocked (always revisitable!)
			if qid == "amberquaza_plot" and st >= 1:
				_button("Travel to Heartgrove · Solaryx World-Tree (Lv68)", qv, func():
					m.queue_free()
					choice_done.emit(false)
					enter_map("sanctum_solaryx", Vector2i(7, 18), "up"), true)
			elif qid == "ambervoir_plot" and st >= 1:
				_button("Travel to Canopy Atoll · Sylveris Sanctuary (Lv66)", qv, func():
					m.queue_free()
					choice_done.emit(false)
					enter_map("sanctum_sylveris", Vector2i(7, 18), "up"), true)
			elif qid == "hoenn_voyage" and st >= 1:
				_button("Open Hoenn Expedition Hub", qv, func():
					opened_sub.v = true
					m.queue_free()
					choice_done.emit(false)
					_pokenav_menu(), true)
		_button("Close", v, close_q, true))
	await choice_done
	return opened_sub.v


var _shop_tab := 0


func _shop() -> void:
	# Classic Pokémon Mart / Trading Post with category tabs + smooth ScrollContainer
	var tabs := ["Poké Balls", "Medicine & Items", "DNA Splicers", "TM Mart"]
	while true:
		_shop_tab = clampi(_shop_tab, 0, tabs.size() - 1)
		var stock := []
		for id in Rpg.ITEMS:
			var d = Rpg.ITEMS[id]
			if not (d is Dictionary) or int(d.get("price", 0)) <= 0 or gs.badges.size() < int(d.get("badges", 99)):
				continue
			var kd := String(d.get("kind", ""))
			var match_tab := false
			match _shop_tab:
				0: match_tab = kd == "charm"
				1: match_tab = kd in ["heal", "revive", "repel", "escape", "evo", "hold"]
				2: match_tab = kd in ["fusion", "reverse"]
				3: match_tab = kd == "tm"
			if match_tab:
				stock.append(id)
		_modal(func(v: VBoxContainer, m: Control):
			var close_shop := func():
				m.queue_free()
				choice_done.emit(false)
			m.set_meta("esc_close", close_shop)
			var hdr := HBoxContainer.new()
			v.add_child(hdr)
			var ttl := _label("POKé MART  ·  ₽%d" % gs.money, 24, Color("#ffcf3f"))
			ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hdr.add_child(ttl)
			_button("Close [Esc]", hdr, close_shop)
			var tb := HBoxContainer.new()
			tb.add_theme_constant_override("separation", 8)
			v.add_child(tb)
			for ti in tabs.size():
				var ti_cap: int = ti
				var tbtn := _button(tabs[ti], tb, func():
					_shop_tab = ti_cap
					m.queue_free()
					choice_done.emit(true), ti == _shop_tab)
				tbtn.modulate = Color("#ffe066") if ti == _shop_tab else Color.WHITE
			var sc := ScrollContainer.new()
			sc.custom_minimum_size = Vector2(760, 420)
			sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			v.add_child(sc)
			var lv := VBoxContainer.new()
			lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lv.add_theme_constant_override("separation", 6)
			sc.add_child(lv)
			if stock.is_empty():
				lv.add_child(_label("Earn more Gym Badges to unlock more items in this category!", 14, Color("#b8c4dc"), false))
			for it in stock:
				var d: Dictionary = Rpg.ITEMS[it]
				var is_tm := String(d.get("kind", "")) == "tm"
				var have := int(gs.bag.get(it, 0))
				var h := HBoxContainer.new()
				h.add_theme_constant_override("separation", 8)
				lv.add_child(h)
				h.add_child(_charm_icon(it))
				var sub_txt := " (OWNED)" if (is_tm and have > 0) else (" (have %d)" % have)
				var l := _label("%s  ·  ₽%d%s" % [d.name, int(d.price), sub_txt], 15, Color("#98e8b0") if (is_tm and have > 0) else Color.WHITE, false)
				l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				l.tooltip_text = String(d.get("text", ""))
				h.add_child(l)
				var it_cap: String = it
				var pr_cap: int = int(d.price)
				if is_tm:
					var bb := _button("OWNED" if have > 0 else "Buy TM", h, func():
						if gs.money >= pr_cap:
							gs.money -= pr_cap
							gs.give(it_cap, 1)
							Sfx.play("buy")
							m.queue_free()
							choice_done.emit(true)
						else:
							toast("Not enough money."))
					bb.disabled = have > 0
				else:
					for n in [1, 5]:
						var n_cap: int = n
						_button("Buy %d" % n, h, func():
							if gs.money >= pr_cap * n_cap:
								gs.money -= pr_cap * n_cap
								gs.give(it_cap, n_cap)
								Sfx.play("buy")
								m.queue_free()
								choice_done.emit(true)
							else:
								toast("Not enough money.")))
		if not await choice_done:
			break


func _starter_choice() -> void:
	var picked := {"id": ""}
	_modal(func(v: VBoxContainer, m: Control):
		m.set_meta("no_esc", true)
		v.add_child(_label("Choose your first Pokémon", 30, Color("#ffcf3f")))
		v.add_child(_label("It stays with you for the whole adventure.", 14, Color("#9aa0cf"), false))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 26)
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(h)
		for cid in STARTERS:
			var col := VBoxContainer.new()
			h.add_child(col)
			var cd := Card.new()
			cd.setup(Rpg.make(cid, 5, false), "starter", 0, self)
			col.add_child(cd)
			var d: Dictionary = DB.DEFS[cid]
			col.add_child(_label("%s type" % d.type, 13, Data.type_color(d.type), false))
			_button("Choose %s" % d.name, col, func():
				picked.id = cid
				m.queue_free()
				choice_done.emit(cid), true))
	await choice_done
	var c := Rpg.make(picked.id, 5, false)
	c.keep = true
	if await _yes_no("Would you like to give a nickname to %s?" % c.name):
		var nick := (await _ask_name("Nickname for %s:" % c.name, c.name)).strip_edges()
		if nick != "" and nick.to_lower() != c.name.to_lower():
			c.nickname = nick
	gs.add_critter(c)
	Sfx.play("evolve")


func can_drop(_d, _z, _i) -> bool:
	return false


func drop(_d, _z, _i) -> void:
	pass


# ================================================================== battles

func _arena_for(kind: String, override := "") -> Dictionary:
	var key := override
	if key == "":
		var bgm: Dictionary = world.M.get("battle_bg", {}) if world else {}
		# the arena matches the ground the player stands on (tile name, e.g. tallgrass0 / path / floor)
		var ter: String = ""
		if world and world._in(world.player):
			var lg: Array = world.legend.get(world.M.tiles[world.player.y][world.player.x], ["grass"])
			ter = String(lg[0]).rstrip("0123456789")
		key = bgm.get(ter, bgm.get("default", "route_grass"))
		if kind == "rival" and key.begins_with("route") and ARENAS.has("rival_trail"):
			key = "rival_trail"   # rival showdowns out on the routes: a narrow cliffside trail
	var a: Dictionary = ARENAS.get(key, ARENAS.route_grass).duplicate()
	var om: Dictionary = ARENAS.get("omen", {})   # story climax: the sky turns red over outdoor arenas
	if gs and not om.is_empty() and gs.flags.get(String(om.from), false) and not gs.flags.get(String(om.until), false) \
			and not (String(a.img) in ["barn_lab", "farmhouse_room", "council_hall", "champion_hall"]):
		a.omen = om
	a.key = a.img
	var epic := a.has("epic")
	if epic and not FileAccess.file_exists("res://art/arenas/%s.png" % a.img):
		a.key = "crown"   # art not made yet: the effects still make it grand
	a.name = world.M.name if world and kind in ["wild", "trainer"] and not epic else a.get("name", key.capitalize())
	a.weather = world.M.get("weather", a.get("weather", "clear")) if world and kind in ["wild", "trainer"] and not epic else a.get("weather", "clear")
	var kd: Dictionary = ARENAS.kinds.get(kind, {})
	a.ring = kd.get("ring", false)
	return a


## An arena's own field size (arenas.json "bounds" = [x, y, w, h] fractions): tighter sanctums, the narrow rival trail.
func _arena_bounds(sim: BattleSim) -> void:
	var b: Array = sim.arena.get("bounds", [])
	if b.size() == 4:
		sim.fit_bounds(Rect2(float(b[0]) * sim.W, float(b[1]) * sim.H, float(b[2]) * sim.W, float(b[3]) * sim.H))


func _my_side() -> Shop.PlayerState:
	var p := Shop.PlayerState.new()
	p.name = gs.player_name
	p.board = gs.team
	p.tier = maxi(1, gs.badges.size() + 1)
	return p


const LEGEND_CINEMATICS := {
	"amberquaza": {"name": "SOLARYX", "title": "SOVEREIGN OF THE PRIMORDIAL SKY", "style": "solar", "c1": "#ffbe30", "c2": "#fff088"},
	"ambervoir": {"name": "SYLVERIS", "title": "ORACLE OF THE PRIMEVAL CANOPY", "style": "astral", "c1": "#5cf0a8", "c2": "#d88cff"},
	"aurelith": {"name": "AURELITH", "title": "CROWN SOVEREIGN OF THE AMBER EPOCH", "style": "primal", "c1": "#ffd040", "c2": "#ff6e30"},
	"pyrrhosk": {"name": "PYRRHOSK", "title": "MOLTEN HEART OF STRATAHOLM BEDROCK", "style": "magma", "c1": "#ff5824", "c2": "#ffcf4a"},
	"morrowisp": {"name": "MORROWISP", "title": "SPECTRAL WARDEN OF SUNBONE RUINS", "style": "spectral", "c1": "#6e7bff", "c2": "#62f0ff"},
	"fulgaron": {"name": "FULGARON", "title": "STORM SOVEREIGN OF DAWNFERN", "style": "storm", "c1": "#ffde38", "c2": "#76d8ff"},
	"sarcolith": {"name": "SARCOLITH", "title": "COLOSSAL TITAN OF THE FOSSIL DUNES", "style": "tectonic", "c1": "#e2a048", "c2": "#ffe28a"},
	"thalassyr": {"name": "THALASSYR", "title": "ABYSSAL LEVIATHAN OF TIDEGLASS", "style": "abyss", "c1": "#2ec4ff", "c2": "#78ffe6"},
	"aeonyx": {"name": "AEONYX", "title": "APEX FOSSIL OF THE DRAGON RIDGE", "style": "tectonic", "c1": "#ff8438", "c2": "#ffd264"},
	"cryodon": {"name": "CRYODON", "title": "GLACIAL FOSSIL TITAN OF RIMECRATER CHASM", "style": "glacial", "c1": "#7be4ff", "c2": "#e6faff"},
	"voltaptera": {"name": "VOLTAPTERA", "title": "THUNDER-WING FOSSIL LEGEND", "style": "storm", "c1": "#ffe44a", "c2": "#4cc9ff"},
	"elderbough": {"name": "ELDER BOUGH", "title": "PRIMEVAL WORLD-TREE GUARDIAN", "style": "astral", "c1": "#5be870", "c2": "#ffd452"},
	"echo": {"name": "ECHO", "title": "PHANTOM OF THE RESONANCE VAULT", "style": "spectral", "c1": "#b482ff", "c2": "#76f6ff"},
	"nyxaurel": {"name": "NYXAUREL", "title": "WEAVER OF THE GOLDEN ECLIPSE", "style": "astral", "c1": "#c06cff", "c2": "#ffd24c"},
	"zenithar": {"name": "ZENITHAR", "title": "CELESTIAL CROWN OF VICTORY PEAK", "style": "solar", "c1": "#ffe26a", "c2": "#8ce6ff"},
	"meteorath": {"name": "METEORATH", "title": "ASTRAL COMET OF RIMECRATER CHASM", "style": "glacial", "c1": "#a092ff", "c2": "#ff9c54"},
	"origenix": {"name": "ORIGENIX", "title": "PROGENITOR OF THE FIRST AMBER", "style": "magma", "c1": "#ff9a2e", "c2": "#fff078"},
	"nacrelle": {"name": "NACRELLE", "title": "SUNKEN PEARL ORACLE OF THE DEEP", "style": "abyss", "c1": "#ff9ed2", "c2": "#6cf0ff"},
	"rayquaza": {"name": "RAYQUAZA", "title": "EMPEROR OF THE OZONE SKY", "style": "solar", "c1": "#38e27c", "c2": "#ffe04c"},
	"groudon": {"name": "GROUDON", "title": "CONTINENT SHAPER OF MAGMA", "style": "magma", "c1": "#ff3e24", "c2": "#ffbb38"},
	"kyogre": {"name": "KYOGRE", "title": "LORD OF THE PRIMORDIAL SEA", "style": "abyss", "c1": "#2a7cff", "c2": "#6ce8ff"},
}


## Full-screen Pokémon B2W2 / Emerald / Uranium style Legendary Awakening Entrance Cinematic!
func _play_legendary_entrance(cid: String) -> void:
	if not LEGEND_CINEMATICS.has(cid):
		return
	var meta: Dictionary = LEGEND_CINEMATICS[cid]
	var col1 := Color(String(meta.c1))
	var col2 := Color(String(meta.c2))
	var style := String(meta.style)
	var sp_tex: Texture2D = Data.sprite_tex(cid, "idle")
	if sp_tex == null:
		sp_tex = Data.sprite_tex(cid, "")

	var cut := Control.new()
	cut.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cut.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cut.z_index = 240
	layer.add_child(cut)

	var st := {"t": 0.0, "cry_done": false, "rumble_done": false, "skip": false}
	cut.gui_input.connect(func(ev: InputEvent):
		if st.t > 1.5 and ((ev is InputEventMouseButton and ev.pressed) or (ev is InputEventKey and ev.pressed)):
			st.skip = true)

	cut.draw.connect(func():
		var W := 1280.0
		var H := 720.0
		var t: float = st.t
		var cen := Vector2(W * 0.5, H * 0.44)
		var shake := Vector2.ZERO
		if t < 1.55:
			var mag := 8.0 * (1.0 - absf(t - 1.20) / 0.45) if absf(t - 1.20) < 0.45 else 2.5
			shake = Vector2(sin(t * 78.0) * mag, cos(t * 63.0) * mag)
		var bg_a := clampf(t / 0.35, 0.0, 0.94)
		cut.draw_rect(Rect2(0, 0, W, H), Color(0.025, 0.032, 0.06, bg_a))
		var aura_r := lerpf(40.0, 440.0, clampf(t / 1.3, 0.0, 1.0))
		cut.draw_circle(cen + shake, aura_r, Color(col1, 0.16 * bg_a))
		cut.draw_circle(cen + shake, aura_r * 0.58, Color(col2, 0.18 * bg_a))

		if style in ["solar", "primal"]:
			for i in 16:
				var ang := float(i) * TAU / 16.0 + t * 0.55
				var p1 := cen + shake + Vector2(cos(ang), sin(ang)) * 60.0
				var p2 := cen + shake + Vector2(cos(ang), sin(ang)) * 780.0
				cut.draw_line(p1, p2, Color(col2, 0.22 * bg_a), 14.0 if i % 2 == 0 else 6.0)
		elif style == "storm":
			for b in 6:
				if fposmod(t * 5.0 + float(b) * 0.7, 1.0) < 0.42:
					var bx := 140.0 + float(b) * 200.0 + sin(t * 17.0 + b) * 35.0
					var pts := PackedVector2Array([Vector2(bx, 0), Vector2(bx - 28, 170), Vector2(bx + 24, 340), Vector2(bx - 16, 520), Vector2(bx + 10, 720)])
					cut.draw_polyline(pts, Color(col1, 0.85), 5.0)
					cut.draw_polyline(pts, Color.WHITE, 2.0)
		elif style == "magma":
			for i in 10:
				var ang := float(i) * TAU / 10.0 + 0.2
				var dist := lerpf(30.0, 620.0, clampf(t / 1.1, 0.0, 1.0))
				cut.draw_line(cen + shake, cen + shake + Vector2(cos(ang) * dist, sin(ang) * dist * 0.65), Color(col1, 0.55), 5.0)
				cut.draw_line(cen + shake, cen + shake + Vector2(cos(ang) * dist * 0.85, sin(ang) * dist * 0.55), Color(col2, 0.75), 2.0)
		elif style in ["astral", "spectral", "abyss", "glacial", "tectonic"]:
			for r_i in 5:
				var ph := fposmod(t * 0.85 + float(r_i) * 0.2, 1.0)
				var rr := 50.0 + ph * 520.0
				cut.draw_arc(cen + shake, rr, 0.0, TAU, 56, Color(col1 if r_i % 2 == 0 else col2, (1.0 - ph) * 0.65), 4.0)

		for i in 36:
			var ph := fposmod(t * 0.75 + float(i) * 0.09, 1.0)
			var ang := float(i) * 2.399 + t * 0.9
			var rad := 70.0 + (1.0 - ph) * 460.0 if t < 1.2 else 70.0 + ph * 520.0
			var sp := cen + shake + Vector2(cos(ang) * rad, sin(ang) * rad * 0.68)
			cut.draw_circle(sp, 2.2 + float(i % 3) * 1.4, Color(col2 if i % 2 == 0 else col1, (1.0 - ph) * 0.9))

		if sp_tex != null and t >= 0.45:
			var reveal := clampf((t - 0.45) / 0.75, 0.0, 1.0)
			var ease_k := 1.0 - pow(1.0 - reveal, 3.0)
			var draw_pos := cen + shake + Vector2(0, lerpf(-220.0, 0.0, ease_k))
			var sc := lerpf(2.2, 3.85, ease_k)
			if t >= 1.20:
				sc += sin((t - 1.20) * 6.0) * 0.08
			var fw := float(sp_tex.get_width())
			var fh := float(sp_tex.get_height())
			var src := Rect2(0, 0, fw, fh)
			if fw > fh * 1.5:
				var nf := maxi(1, int(round(fw / fh)))
				var fi := int(t * 6.0) % nf
				src = Rect2(float(fi) * (fw / float(nf)), 0, fw / float(nf), fh)
			var dw := src.size.x * sc
			var dh := src.size.y * sc
			var dst := Rect2(draw_pos.x - dw * 0.5, draw_pos.y - dh * 0.5, dw, dh)
			cut.draw_texture_rect_region(sp_tex, dst.grow(6.0), src, Color(col1, 0.55 if t >= 1.20 else 0.75))
			var tint_sp := Color(0.04, 0.04, 0.08, 0.98) if t < 1.20 else Color.WHITE
			cut.draw_texture_rect_region(sp_tex, dst, src, tint_sp)

		if t >= 1.18 and t < 1.75:
			var fk := clampf(1.0 - (t - 1.18) / 0.48, 0.0, 1.0)
			cut.draw_rect(Rect2(0, 0, W, H), Color(1, 1, 1, fk * fk * 0.92))
			var sw_r := (t - 1.18) * 1150.0
			cut.draw_arc(cen, sw_r, 0.0, TAU, 64, Color(col2, fk * 0.9), 8.0)

		var bar_h := lerpf(0.0, 72.0, clampf(t / 0.30, 0.0, 1.0))
		cut.draw_rect(Rect2(0, 0, W, bar_h), Color(0.02, 0.025, 0.04, 0.98))
		cut.draw_rect(Rect2(0, H - bar_h, W, bar_h), Color(0.02, 0.025, 0.04, 0.98))
		cut.draw_line(Vector2(0, bar_h), Vector2(W, bar_h), Color(col1, 0.65), 2.0)
		cut.draw_line(Vector2(0, H - bar_h), Vector2(W, H - bar_h), Color(col1, 0.65), 2.0)

		if t >= 1.35:
			var tk := clampf((t - 1.35) / 0.22, 0.0, 1.0)
			var slide := (1.0 - pow(1.0 - tk, 3.0))
			var bx := lerpf(-420.0, 0.0, slide)
			var by := 534.0
			cut.draw_rect(Rect2(bx, by, W, 94.0), Color(0.04, 0.055, 0.10, 0.90 * slide))
			cut.draw_line(Vector2(bx, by), Vector2(bx + W, by), col1, 3.0)
			cut.draw_line(Vector2(bx, by + 94.0), Vector2(bx + W, by + 94.0), col2, 2.0)
			var nm := "★  %s  ★" % String(meta.name)
			var ep := String(meta.title)
			cut.draw_string(Data.font_display, Vector2(bx, by + 44.0), nm, HORIZONTAL_ALIGNMENT_CENTER, W, 38, col2)
			cut.draw_string(Data.font_body, Vector2(bx, by + 76.0), ep, HORIZONTAL_ALIGNMENT_CENTER, W, 16, col1.lightened(0.25)))

	var prev_ms := Time.get_ticks_msec()
	while st.t < 2.85 and not st.skip and is_instance_valid(cut):
		await get_tree().process_frame
		var now_ms := Time.get_ticks_msec()
		var dt := clampf(float(now_ms - prev_ms) / 1000.0, 0.005, 0.05)
		prev_ms = now_ms
		st.t += dt
		if not st.rumble_done and st.t >= 0.08:
			st.rumble_done = true
			Sfx.play("guard", -4.0)
		if not st.cry_done and st.t >= 1.20:
			st.cry_done = true
			Sfx.play("cry_" + cid, 2.0, 0.0)
			Sfx.play("champion", -5.0)
		cut.queue_redraw()
	if is_instance_valid(cut):
		cut.queue_free()


func battle_wild(c: Critter, opts := {}) -> Dictionary:
	if gs.healthy().is_empty():
		return {"winner": 1}
	gs.see(c.id)
	var enemy := Shop.PlayerState.new()
	enemy.name = "Wild " + c.name
	enemy.board = [c]
	var dw: Dictionary = DB.DEFS[c.id]
	var ar := _arena_for("wild")
	if dw.get("legendary", false) or dw.get("mythical", false) or dw.get("primal", false) or LEGEND_CINEMATICS.has(c.id):
		await _play_legendary_entrance(c.id)
		# legends fight in a grand sanctum that matches them
		ar = _arena_for("legend", String(ARENAS.epic_by_id.get(c.id, ARENAS.epic_by_type.get(String(dw.types[0]), ARENAS.epic_by_type.default))))
	var sim := BattleSim.new(_my_side(), enemy, ar)
	sim.wild = true
	sim.resize_arena(float(DB.COMBAT.adventure_arena.width), float(DB.COMBAT.adventure_arena.height))
	_arena_bounds(sim)
	sim.night_or_cave = gs.is_night()
	sim.already_caught = String(gs.dex.get(c.id, "")) == "caught"
	sim.setup_party(1, 1)
	var tips: Array = []
	if opts.get("catch_tutorial", false):
		tips = ["Hold Back is ON: your Pokémon won't knock it out.", "Let your team wear it down...", "When its HP is low, press T (Throw Poké Ball).", "Press C to cycle Poké Ball types — status conditions boost your catch rate!", "Catch odds show above the wild Pokémon's HP bar."]
	if c.shiny:
		get_tree().create_timer(0.4).timeout.connect(func(): Sfx.play("shiny_sparkle"))
	var zone: String = String(world.M.id) if world else ""
	var is_postgame := bool(gs.flags.get("champion_beaten", false) or gs.flags.get("champion_done", false) or gs.flags.get("champion", false) or gs.flags.get("postgame", false))
	var starter_locked := false
	if not is_postgame and c.id in ["rexlet", "blazejaw", "tyrannoblaze", "finnip", "razorjaw", "megalomaw", "trikelet", "thornhorn", "triceragrove"]:
		var my_starter_ids := []
		for p in gs.team + gs.box:
			if p.keep:
				my_starter_ids.append(p.id)
		if not (c.id in my_starter_ids):
			starter_locked = true
	var no_catch: bool = starter_locked or (gs.options.get("one_life", false) and zone != "" and gs.life_zones.has(zone) and not c.shiny and not opts.get("catch_tutorial", false))
	var no_catch_reason := "Rare Starter — catchable in Post-Game sanctuaries!" if starter_locked else ("Extinction Mode: already met this area's Pokémon" if no_catch else "")
	var ha_label := ""
	if c.hidden and not c.shiny:
		var ht_id := String(dw.get("hidden_trait", ""))
		var ht_name := String(DB.TRAITS.get(ht_id, {}).get("name", ht_id.capitalize().replace("_", " "))) if ht_id != "" else ""
		ha_label = "  ✦ Hidden Ability (%s)!" % ht_name if ht_name != "" else "  ✦ Hidden Ability!"
	var intro_msg := String(opts.get("intro_text", "A wild %s appeared!%s%s" % [c.name, "  ★ RARE SHINY!" if c.shiny else "", ha_label]))
	var res := await _run_battle(sim, {"kind": "wild", "no_catch": no_catch, "no_catch_reason": no_catch_reason, "enemy_name": "Wild %s Lv%d" % [c.name, c.level], "intro_text": intro_msg,
		"wild_id": c.id, "tint": _tint_for(ar) if not ar.has("epic") else "#ffffff", "epic": ar.get("epic", {}), "music": _legend_music(c.id, ar, true), "ring": ar.ring, "tips": tips, "catch_tutorial": opts.get("catch_tutorial", false)})
	if gs.options.get("one_life", false) and zone != "" and not gs.life_zones.has(zone):
		gs.life_zones[zone] = {"species": c.id, "outcome": "caught" if res.caught else ("fled" if res.get("fled", false) else ("defeated" if res.winner == 0 else "lost"))}
	if res.caught:
		c.cur_hp = maxi(1, c.cur_hp)
		var ball_def: Dictionary = Rpg.CAP.charms.get(sim.caught_ball, {})
		if ball_def.has("bond_bonus"):
			c.bond = mini(255, c.bond + int(ball_def.bond_bonus))
		var where := gs.add_critter(c)
		await _new_entry(c, where)
		if await _yes_no("Give a nickname to the captured %s?" % c.name):
			var nick := (await _ask_name("Nickname for %s:" % c.name, c.name)).strip_edges()
			if nick != "" and nick.to_lower() != c.name.to_lower():
				c.nickname = nick
		if where == "box":
			where = await _prompt_party_swap_if_full(c)
	await _after_battle(sim, res, [c] if (res.winner == 0) else [], false, opts.get("lose_ok", false))
	return res


func battle_trainer(tr: Dictionary, lose_ok: bool, opts := {}) -> Dictionary:
	if gs.healthy().is_empty():
		return {"winner": 1}
	tr = Rpg.league_answer(tr, gs.team)   # the Council and the Champion answer a legend with a stronger team
	var enemy := Shop.PlayerState.new()
	enemy.name = tr.name
	var has_fused := false
	for t in tr.team:
		var cid: String = String(t[0])
		var gold := cid.ends_with("*")
		cid = cid.trim_suffix("*")
		if cid == "rival_starter":
			cid = Rpg.evolved_for_level(gs.rival_starter if gs.rival_starter != "" else "finnip", int(t[1]))
		var lv := int(t[1])
		var c: Critter = null
		if "." in cid:
			var alt_i := 0
			var base_cid := cid
			if "#" in cid:
				var hp := cid.split("#")
				base_cid = hp[0]
				alt_i = int(hp[1])
			var ps := base_cid.split(".")
			if ps.size() >= 2 and DB.DEFS.has(ps[0]) and DB.DEFS.has(ps[1]):
				var p1 := Rpg.make(ps[0], lv, false)
				var p2 := Rpg.make(ps[1], lv, false)
				c = Fusion.fuse(p1, p2, 0, true)
				if c != null:
					c.sprite_alt = alt_i
					has_fused = true
					gs.see(ps[0])
					gs.see(ps[1])
		if c == null:
			c = Rpg.make(cid, lv, false)
			gs.see(cid)
		if gold:
			c.gold = true
			c.atk += 2
			c.hp = int(c.hp * 1.4)
			c.cur_hp = c.hp
		enemy.board.append(c)
	# Every trainer with >3 Pokemon fields at least one combined newly-made Amber Epoch Pokemon!
	if enemy.board.size() > 3 and not has_fused:
		var slot := maxi(0, enemy.board.size() - 2)
		var orig: Critter = enemy.board[slot]
		var tname := String(tr.get("name", "")).to_lower()
		var pair := ""
		if "ash" in tname or "flint" in tname:
			pair = "tyrannoblaze.charizard"
		elif "nerei" in tname or "juno" in tname:
			pair = "megalomaw.blastoise"
		elif "sylvan" in tname or "rook" in tname:
			pair = "triceragrove.tyranitar"
		elif "aurora" in tname:
			pair = "ambervoir.charizard"
		elif "hale" in tname:
			pair = "amberquaza.rayquaza"
		elif "vesper" in tname or "vex" in tname:
			pair = "aeonyx.cryodon"
		elif "tobi" in tname or "fulgaron" in tname or "accord" in tname:
			pair = "voltaptera.pikachu"
		elif "odessa" in tname or "poacher" in tname:
			pair = "tyrannoblaze.megalomaw"
		elif "mika" in tname:
			pair = "aeonyx.tyranitar"
		elif "lys" in tname or "lantern" in tname:
			pair = "cryodon.lapras"
		else:
			var pool := [
				"tyrannoblaze.megalomaw", "megalomaw.tyrannoblaze", "tyrannoblaze.triceragrove",
				"triceragrove.tyrannoblaze", "megalomaw.triceragrove", "triceragrove.megalomaw",
				"tyrannoblaze.charizard", "megalomaw.blastoise", "tyrannoblaze.pikachu",
				"megalomaw.garchomp", "triceragrove.tyranitar", "aeonyx.rayquaza",
				"cryodon.lapras", "voltaptera.pikachu", "ambervoir.charizard",
				"aeonyx.cryodon", "cryodon.voltaptera", "voltaptera.aeonyx",
			]
			pair = pool[abs(tname.hash()) % pool.size()]
		var pp := pair.split(".")
		if pp.size() == 2 and DB.DEFS.has(pp[0]) and DB.DEFS.has(pp[1]):
			var fh := Rpg.make(pp[0], orig.level, false)
			var fb := Rpg.make(pp[1], orig.level, false)
			var fc := Fusion.fuse(fh, fb, 0, true)
			if fc != null:
				fc.sprite_alt = abs(tname.hash()) % 2
				if orig.gold:
					fc.gold = true
					fc.atk += 2
					fc.hp = int(fc.hp * 1.4)
					fc.cur_hp = fc.hp
				enemy.board[slot] = fc
				gs.see(pp[0])
				gs.see(pp[1])
	var kind: String = tr.get("arena_kind", "trainer")
	var ek := ""   # boss fights get a grand arena (arenas.json epic_kinds)
	if tr.get("arena", "") == "":
		if kind in ["champion", "elite"]:
			ek = kind
		elif kind == "talon" and (tr.get("boss", false) or String(tr.name).contains("Commander") or String(tr.name).contains("Hale")):
			ek = "talon_boss"
		elif tr.get("boss", false):
			ek = "tower_boss"
	var ar := _arena_for(kind, String(ARENAS.epic_kinds.get(ek, "")) if ek != "" else tr.get("arena", ""))
	if (kind == "primal" or tr.get("legend_intro", false)) and enemy.board.size() > 0:
		var lead_id := String(enemy.board[0].id)
		if LEGEND_CINEMATICS.has(lead_id):
			await _play_legendary_entrance(lead_id)
	if tr.get("arena_final", false):
		ar.final = true   # Cup Grand Final: spotlights
	var sim := BattleSim.new(_my_side(), enemy, ar)
	sim.trainer_battle = true
	sim.match_time = 0.0   # No battle timers (classic Pokémon pacing)
	if tr.has("ace_phase") and enemy.board.size() > 0:   # Warden aces: one mid-fight phase (trainers.json)
		sim.ace_phases[enemy.board[enemy.board.size() - 1]] = [tr.ace_phase]
	if tr.has("ace_held") and enemy.board.size() > 0:
		enemy.board[enemy.board.size() - 1].held = String(tr.ace_held)
	sim.resize_arena(float(DB.COMBAT.adventure_arena.width), float(DB.COMBAT.adventure_arena.height))
	_arena_bounds(sim)
	var ex := {}   # trainer-level battle rules (no story encounter needed): forced field, weather that changes on a timer
	if tr.get("forced", false):
		ex.forced = true
	if tr.has("weather_cycle"):
		ex.weather_cycle = tr.weather_cycle
		ex.cycle_every = tr.get("cycle_every", 15)
	if not ex.is_empty():
		sim.apply_encounter(ex)
	var n_act: int = int(Rpg.PROG.active.double if tr.get("doubles", false) else Rpg.PROG.active.single)
	sim.enemy_style_points = tr.get("styles", [])
	if tr.has("encounter"):
		# a Story mode special battle (story/encounters.json): the whole enemy side takes the field at once
		sim.setup_party(mini(2, gs.healthy().size()) if enemy.board.size() > 1 else 1, enemy.board.size())
		_apply_story_encounter(sim, tr, enemy)
	else:
		# tag battle: you and your partner each send one critter against the other side's two
		sim.setup_party(1 if tr.has("partner") else n_act, mini(2 if tr.has("partner") else n_act, enemy.board.size()))
	if tr.has("partner"):   # tag battle: a partner's critters fight beside yours
		var pc := []
		for t in tr.partner.team:
			var pid := String(t[0])
			if pid == "rival_starter":
				pid = Rpg.evolved_for_level(gs.rival_starter if gs.rival_starter != "" else "finnip", int(t[1]))
			pc.append(Rpg.make(pid, int(t[1]), false))
		sim.add_allies(pc.slice(0, 1))
	# No timed arena shrinking (classic Pokémon pacing)
	var tips: Array = []
	if opts.get("tutorial", false):
		tips = ["Pokémon move, dodge, guard and clash on their own.", "Use Trainer Calls: G = Guard up, S = Switch Pokémon.", "B = Fall back to dodge a big attack. I = use a Berry Tonic.", "Each Pokémon fills its energy bar, then unleashes its signature move!", "Press 1-4 to call a move. Cards glow when the move is ready and in range.", "Tab = Manual mode: WASD to move, Space to dash, G to brace, Q to switch."]
	var intro := ("%s want to battle!" if tr.get("doubles", false) and (" & " in String(tr.name)) else "%s wants to battle!") % tr.name
	if tr.has("partner"):
		intro = "%s fights at your side! %s" % [String(tr.partner.name).replace("{rival}", gs.rival_name), intro]
	if kind == "warden":
		intro = "Warden battle! %s" % tr.name
	if tr.has("intro"):
		intro = _tok(String(tr.intro))
	var primal_lid := String(tr.team[0][0]).trim_suffix("*") if tr.get("team", []).size() > 0 else ""
	var b_music := _legend_music(primal_lid, ar, false) if kind == "primal" else _boss_music(String(tr.name), ar, kind)
	var res := await _run_battle(sim, {"switch_iq": float(tr.get("switch_iq", 0.6 if kind == "warden" else 0.25)), "kind": kind, "enemy_name": tr.name, "enemy_sprite": tr.get("sprite", ""), "intro_text": intro, "tint": _tint_for(ar) if kind != "warden" and not ar.has("epic") else "#ffffff", "epic": ar.get("epic", {}),
		"unique": kind != "trainer" or tr.has("title"), "showdown": tr.get("boss", false), "enemy_title": tr.get("title", {"warden": "Warden", "rival": "Your rival", "talon": "Team Talon", "champion": "Champion", "elite": "Circuit Council"}.get(kind, "Trainer")),
		"ring": ar.ring, "tips": tips + tr.get("tips", []), "music": b_music, "wild_id": primal_lid if kind == "primal" else ""})
	if res.winner == 0:
		gs.money += int(tr.get("money", 0))
		autosave_due = bool(gs.options.get("autosave", true))
	if not opts.get("no_after", false):
		await _after_battle(sim, res, enemy.board if res.winner == 0 else [], true, lose_ok)
	return res


## Applies a Story mode encounter's rules to an overworld battle. The boss keeps its rules (survive, protect,
## hazard, duo, all alive...) but its HP and Attack come from its level: boss_hp / boss_atk multiply them.
## allies / protect are [id, level] lists like a team.
func _apply_story_encounter(sim: BattleSim, tr: Dictionary, enemy: Shop.PlayerState) -> void:
	var e: Dictionary = STORY_ENC.get(String(tr.encounter), {}).duplicate(true)
	e.erase("team")
	e.erase("bonus")
	if e.has("boss"):
		for c in enemy.board:
			if c.id == String(e.boss.id):
				e.boss.hp = int(c.hp * float(tr.get("boss_hp", 3.0)))
				e.boss.atk = maxi(1, int(c.atk * float(tr.get("boss_atk", 1.0))))
				break
	var mk := func(list: Array) -> Array:
		var out := []
		for t in list:
			var c := Rpg.make(String(t[0]).trim_suffix("*"), int(t[1]), false)
			c.gold = String(t[0]).ends_with("*")
			out.append(c)
		return out
	sim.apply_encounter(e, mk.call(tr.get("allies", [])), mk.call(tr.get("protect", [])))


func _run_battle(sim: BattleSim, info: Dictionary) -> Dictionary:
	# battles use a dedicated arena screen (art/arenas), not the overworld map
	if world:
		world.visible = false
	for c in layer.get_children():
		c.visible = false
	# Start battle music immediately as the encounter begins (legend reveal handles its own dramatic silence + cry).
	var d_wild: Dictionary = DB.DEFS.get(String(info.get("wild_id", "")), {})
	var is_legend_intro: bool = info.get("kind", "") in ["wild", "primal"] and (d_wild.get("legendary", false) or d_wild.get("mythical", false) or d_wild.get("primal", false))
	if not is_legend_intro:
		Sfx.music(String(info.get("music", "music_battle")))
	# cinematic intros: wild legends get a reveal, unique trainers a VS card (like the classic games)
	if is_legend_intro:
		await Cinematic.legend(layer, String(info.wild_id))
	elif String(info.get("kind", "")) == "talon":
		# villains: the spinning Team Talon emblem, then black shards and a white snap
		await Cinematic.villain(layer)
	elif info.get("showdown", false) or String(info.get("kind", "")) in ["warden", "rival", "elite", "champion"]:
		# important people get the classic handheld intro with their full-body showdown art
		var scol: Color = {"warden": Color("#3f9e4e"), "rival": Color("#d88a2c"), "talon": Color("#8e2c3c"), "elite": Color("#5a4ab8"), "champion": Color("#d8b02c")}.get(String(info.get("kind", "")), Color("#5a4ab8"))
		await Cinematic.showdown(layer, String(info.get("enemy_name", "")), String(info.get("enemy_title", "")),
			Data.showdown_tex(String(info.get("enemy_sprite", "")), String(info.get("enemy_name", ""))), Data.showdown_tex(gs.look, "you"), scol, gs.player_name)
	elif sim.trainer_battle or info.get("unique", false):
		var tcol := Color("#c8402c")
		match String(info.get("kind", "")):
			"warden": tcol = Color("#2c8a4e")
			"rival": tcol = Color("#c88a2c")
			"talon": tcol = Color("#7a2cc8")
			"champion", "elite": tcol = Color("#c8a82c")
		var ft: Texture2D = Data.world_tex(String(info.get("enemy_sprite", "")) + "_side") if info.get("enemy_sprite", "") != "" else null
		await Cinematic.trainer(layer, String(info.get("enemy_name", "")), String(info.get("enemy_title", "")), ft, Data.world_tex(gs.look + "_side"), tcol,
			gs.team.map(func(c): return c.id), sim.side[1].size() + sim.bench[1].size(), gs.player_name)
	var b := AdvBattle.new()
	layer.add_child(b)
	b.start(sim, gs, info)
	var res: Dictionary = await b.finished
	await get_tree().create_timer(0.4).timeout
	b.queue_free()
	for c in layer.get_children():
		c.visible = true
	if world:
		world.visible = true
		Sfx.music(world.M.get("music", "music_town"))
	return res


## Career feats for every critter of yours that fought (battles, wins, knockouts, beam clashes won, perfect braces),
## the species' battle record in the Pokédex, then any trophies that just unlocked.
func _record_career(sim: BattleSim, res: Dictionary) -> void:
	var won := int(res.get("winner", 1)) == 0
	var counted := {}
	for u in sim.made:
		if u.s != 0 or u.src == null or not (u.src in gs.team or u.src in gs.box):
			continue
		var c: Critter = u.src
		if not counted.has(c):
			counted[c] = true
			_feat(c, "battles", 1)
			if won:
				_feat(c, "wins", 1)
		_feat(c, "beam_wins", u.beam_wins)
		_feat(c, "parries", u.parries)
	for u in sim.made:
		if u.s == 1 and u.killed_by is Critter and counted.has(u.killed_by):
			_feat(u.killed_by, "kos", 1)
	_trophy_check()


func _feat(c: Critter, key: String, n: int) -> void:
	if n <= 0:
		return
	c.feats[key] = int(c.feats.get(key, 0)) + n
	gs.log_species(c.id, {"beam_wins": "clashes"}.get(key, key), n)


func _trophy_check() -> void:
	for t in gs.check_trophies(_tower_best()):
		Sfx.play("champion")
		toast("Trophy: %s! %s" % [t.title, t.desc])


## Animated Amber Epoch Pokédex registration screen shown when capturing a Pokémon!
func _new_entry(c: Critter, where: String) -> void:
	var dd: Dictionary = DB.DEFS.get(c.id, {})
	var dex_num := 1
	var all_ids := DB.DEFS.keys()
	var idx := all_ids.find(c.id)
	if idx >= 0:
		dex_num = idx + 1

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.04, 0.08, 0.80)
	root.add_child(bg)

	# Crimson & Amber-Gold Pokédex Chassis
	var dex := PanelContainer.new()
	var dsb := StyleBoxFlat.new()
	dsb.bg_color = Color("#a8242c")
	dsb.border_color = Color("#f0c458")
	dsb.set_border_width_all(4)
	dsb.set_corner_radius_all(18)
	dsb.shadow_color = Color(0.0, 0.0, 0.0, 0.72)
	dsb.shadow_size = 24
	dsb.content_margin_left = 18
	dsb.content_margin_right = 18
	dsb.content_margin_top = 14
	dsb.content_margin_bottom = 16
	dex.add_theme_stylebox_override("panel", dsb)
	dex.position = Vector2(230, 128)
	dex.size = Vector2(820, 464)
	dex.pivot_offset = Vector2(410, 232)
	dex.scale = Vector2(0.82, 0.82)
	dex.modulate.a = 0.0
	root.add_child(dex)

	var main_v := VBoxContainer.new()
	main_v.add_theme_constant_override("separation", 12)
	dex.add_child(main_v)

	# Top Pokédex Hardware Strip: Glowing Cyan Lens + 3 Status LEDs + Title
	var top_h := HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 10)
	main_v.add_child(top_h)

	var lens := PanelContainer.new()
	var lsb := StyleBoxFlat.new()
	lsb.bg_color = Color("#48dcff")
	lsb.border_color = Color("#f4f8ff")
	lsb.set_border_width_all(3)
	lsb.set_corner_radius_all(16)
	lens.add_theme_stylebox_override("panel", lsb)
	lens.custom_minimum_size = Vector2(30, 30)
	top_h.add_child(lens)

	for led_col in [Color("#ff5252"), Color("#ffd54f"), Color("#69f0ae")]:
		var led := PanelContainer.new()
		var esb := StyleBoxFlat.new()
		esb.bg_color = led_col
		esb.border_color = Color("#2a1618")
		esb.set_border_width_all(2)
		esb.set_corner_radius_all(8)
		led.add_theme_stylebox_override("panel", esb)
		led.custom_minimum_size = Vector2(14, 14)
		led.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top_h.add_child(led)

	var hdr_lbl := _label("  AMBER EPOCH POKÉDEX  ·  ENTRY REGISTERED!", 19, Color("#fff3c4"))
	hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_h.add_child(hdr_lbl)
	top_h.add_child(_label("No. %03d" % dex_num, 18, Color("#ffe082")))

	# Inner Obsidian-Glass Pokédex Screen
	var scr := PanelContainer.new()
	var ssb := StyleBoxFlat.new()
	ssb.bg_color = Color(0.06, 0.08, 0.14, 0.98)
	ssb.border_color = Color("#d8a84a")
	ssb.set_border_width_all(2)
	ssb.set_corner_radius_all(12)
	ssb.content_margin_left = 18
	ssb.content_margin_right = 18
	ssb.content_margin_top = 16
	ssb.content_margin_bottom = 16
	scr.add_theme_stylebox_override("panel", ssb)
	scr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_v.add_child(scr)

	var body_h := HBoxContainer.new()
	body_h.add_theme_constant_override("separation", 20)
	scr.add_child(body_h)

	# Left Scanner Viewport with Animated Sprite & Amber Scanline
	var view_p := PanelContainer.new()
	var vsb := StyleBoxFlat.new()
	vsb.bg_color = Color(0.10, 0.13, 0.22, 1.0)
	vsb.border_color = Color("#f0c458") if c.shiny else Color("#4a6898")
	vsb.set_border_width_all(2)
	vsb.set_corner_radius_all(10)
	view_p.add_theme_stylebox_override("panel", vsb)
	view_p.custom_minimum_size = Vector2(210, 260)
	view_p.clip_contents = true
	body_h.add_child(view_p)

	var vp := Control.new()
	vp.custom_minimum_size = Vector2(204, 254)
	view_p.add_child(vp)

	# Subtle golden aura behind sprite
	var aura := ColorRect.new()
	aura.position = Vector2(18, 22)
	aura.size = Vector2(168, 168)
	aura.color = Color(1.0, 0.82, 0.28, 0.14) if c.shiny else Color(0.35, 0.65, 1.0, 0.12)
	vp.add_child(aura)

	var spr := TextureRect.new()
	spr.texture = _frame_tex(Data.sprite_key(c), Data.variant_of(c))
	spr.position = Vector2(22, 24)
	spr.size = Vector2(160, 160)
	spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.modulate = Color(2.5, 2.2, 1.4, 0.0)
	vp.add_child(spr)

	# Sweeping Amber Scanner Beam
	var scan := ColorRect.new()
	scan.position = Vector2(0, 0)
	scan.size = Vector2(204, 8)
	scan.color = Color(1.0, 0.85, 0.35, 0.85)
	vp.add_child(scan)

	var cat_lbl := _label(String(dd.get("category", "Amber Epoch Pokémon")), 12, Color("#ffd54f"), false)
	cat_lbl.position = Vector2(6, 204)
	cat_lbl.size = Vector2(192, 42)
	cat_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cat_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	vp.add_child(cat_lbl)

	# Right Pokédex Data Column
	var info_v := VBoxContainer.new()
	info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_v.add_theme_constant_override("separation", 8)
	body_h.add_child(info_v)

	var name_txt := "%s  Lv%d%s" % [c.name.to_upper(), c.level, "   ✦ SHINY!" if c.shiny else ""]
	info_v.add_child(_label(name_txt, 26, Color("#ffd54f") if c.shiny else Color("#ffffff")))

	# Colored Type Badges
	var tp_row := HBoxContainer.new()
	tp_row.add_theme_constant_override("separation", 8)
	info_v.add_child(tp_row)
	for tp in c.types:
		var badge := PanelContainer.new()
		var bsb := StyleBoxFlat.new()
		bsb.bg_color = Color(DB.TYPES.get(tp, {}).get("color", "#556688"))
		bsb.set_corner_radius_all(6)
		bsb.content_margin_left = 10
		bsb.content_margin_right = 10
		bsb.content_margin_top = 3
		bsb.content_margin_bottom = 3
		badge.add_theme_stylebox_override("panel", bsb)
		badge.add_child(_label(String(tp).to_upper(), 12, Color.WHITE))
		tp_row.add_child(badge)

	var h_m := float(dd.get("height_m", 0.8))
	var w_kg := float(dd.get("weight_kg", 15.0))
	var tr_id := String(dd.get("hidden_trait", dd.get("trait", ""))) if c.hidden else String(dd.get("trait", ""))
	var tr_name := String(DB.TRAITS.get(tr_id, {}).get("name", tr_id))
	info_v.add_child(_label("HT: %.1f m   ·   WT: %.1f kg   ·   Ability: %s" % [h_m, w_kg, tr_name if tr_name != "" else "None"], 14, Color("#9cd8ff"), false))
	var s6_c := Fusion.stats6(c.fusion_head, c.fusion_body, maxi(1, c.level)) if c.is_fused() else Rpg.stats6(c.id, maxi(1, c.level))
	info_v.add_child(_label("HP %d  ·  ATK %d  ·  DEF %d  ·  SpA %d  ·  SpD %d  ·  SPE %d" % [c.hp, int(s6_c.atk), int(s6_c.def), int(s6_c.spa), int(s6_c.spd), int(s6_c.spe)], 13, Color("#b8e6b8"), false))

	var dex_txt := String(dd.get("dex", "A newly catalogued Pokémon of Primova."))
	var dl := _label(dex_txt, 15, Color("#f2f0e6"), false)
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD
	dl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_v.add_child(dl)

	var dest_txt := "★ Added to your Party!" if where == "team" else "★ Party full — transferred to your PC Box!"
	info_v.add_child(_label(dest_txt, 14, Color("#69f0ae") if where == "team" else Color("#80d8ff"), false))

	# Bottom Continue Bar
	var done := {"ok": false}
	var bot_h := HBoxContainer.new()
	bot_h.alignment = BoxContainer.ALIGNMENT_END
	main_v.add_child(bot_h)
	var btn := _button("Continue  [Space / Enter]", bot_h, func(): done.ok = true, true)
	btn.grab_focus()

	# Play Registration Animation + Cry!
	Sfx.play("evolve", -4.0, 0.0)
	var tin := dex.create_tween().set_parallel(true)
	tin.tween_property(dex, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tin.tween_property(dex, "modulate:a", 1.0, 0.18)
	var tscan := scan.create_tween()
	tscan.tween_property(scan, "position:y", 190.0, 0.45).set_trans(Tween.TRANS_SINE)
	tscan.tween_property(scan, "modulate:a", 0.0, 0.18)
	var tspr := spr.create_tween()
	tspr.tween_property(spr, "modulate", Color.WHITE, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var tbob := spr.create_tween().set_loops()
	tbob.tween_property(spr, "position:y", 18.0, 0.55).set_trans(Tween.TRANS_SINE)
	tbob.tween_property(spr, "position:y", 26.0, 0.55).set_trans(Tween.TRANS_SINE)
	var tlens := lens.create_tween().set_loops()
	tlens.tween_property(lens, "modulate", Color(1.25, 1.25, 1.35), 0.45)
	tlens.tween_property(lens, "modulate", Color.WHITE, 0.45)
	var root_ref: WeakRef = weakref(root)
	var cid_cry := c.id
	get_tree().create_timer(0.28).timeout.connect(func():
		if root_ref.get_ref() != null:
			Sfx.play("cry_" + cid_cry, -3.0, 0.0))

	while not done.ok and is_instance_valid(root):
		if Input.is_action_just_pressed("ui_accept") or Input.is_action_just_pressed("ui_cancel"):
			done.ok = true
			break
		await get_tree().process_frame
	if is_instance_valid(root):
		root.queue_free()
	_trophy_check()


func _wait_modal(build: Callable) -> void:
	_modal(func(v: VBoxContainer, m: Control):
		var ok_cb := func():
			m.queue_free()
			choice_done.emit(true)
		m.set_meta("esc_close", ok_cb)
		build.call(v)
		var b := _button("OK", v, ok_cb, true)
		b.grab_focus.call_deferred())
	await choice_done


## XP for everyone who fought, level-ups, moves, evolutions; whiteout on a loss that isn't allowed.
func _after_battle(sim: BattleSim, res: Dictionary, defeated: Array, trainer: bool, lose_ok: bool) -> void:
	_record_career(sim, res)
	var parts: Array = sim.participants.values().filter(func(c): return c in gs.team)
	var shares: Dictionary = Rpg.PROG.xp_share
	for u in sim.made:
		if u.src and u.src in gs.team and u.style_time > 10.0:
			u.src.bond = mini(int(DB.RPG.bond_max), u.src.bond + int(DB.COMBAT.styles.bond_bonus))
	if not defeated.is_empty():
		# who knocked out each defeated enemy (that critter gets the full share, the rest of the team half)
		var killer := {}
		for u in sim.made:
			if u.s == 1 and u.src != null and u.killed_by != null:
				killer[u.src] = u.killed_by
		var lines := []
		var to_evolve := []
		var to_learn := []
		var exp_share_on := bool(gs.options.get("exp_share", true))
		for c in gs.team:
			var fainted_part: bool = (c.cur_hp <= 0 and (c in parts))
			if c.cur_hp <= 0 and not fainted_part:
				continue
			if not exp_share_on and not (c in parts):
				continue
			var gain := 0
			for e in defeated:
				var k: float = 0.25 if fainted_part else (float(shares.knockout) if killer.get(e) == c else float(shares.party))
				gain += maxi(1, int(round(Rpg.xp_reward(e, trainer, c.level) * k)))
			if c in parts:
				c.bond = mini(int(DB.RPG.bond_max), c.bond + int(DB.RPG.bond_per_battle))
			var msgs := Rpg.gain_xp(c, gain, gs.level_cap())
			lines.append("%s gained %d XP." % [c.display_name(), gain])
			var leveled := false
			for m in msgs:
				if m.kind == "level":
					lines.append("%s grew to Lv%d!" % [c.display_name(), m.level])
					leveled = true
				elif m.kind == "move":
					lines.append("%s learned %s!" % [c.display_name(), m.move])
				elif m.kind == "move_offer":
					to_learn.append([c, String(m.move_id)])
			var ev := Rpg.evolution_ready(c, {"leveled": leveled or c.level >= gs.level_cap(), "time": "night" if gs.is_night() else "day", "weather": sim.weather})
			if not ev.is_empty():
				to_evolve.append([c, ev])
		if not lines.is_empty():
			Sfx.play("stat_up")
			await say(lines.map(func(l): return {"s": "narrator", "t": l}))
		for lp in to_learn:
			await _prompt_learn_move(lp[0], lp[1])
		for pair in to_evolve:
			await evolve_scene(pair[0], pair[1].to)
	if gs.options.get("one_life", false) and not lose_ok and sim.dojo == "":
		if not await _one_life_losses(sim):
			res.whiteout = true
			return
	if res.get("winner", -1) == 1 and not lose_ok and not res.get("fled", false):
		res.whiteout = true
		if gs.heal_point.size() > 0 and String(gs.heal_point[0]) == "lab":
			gs.heal_point = ["farmhouse_ground", 4, 5]
		var is_home := gs.heal_point.size() > 0 and String(gs.heal_point[0]) == "farmhouse_ground"
		await say([{"s": "narrator", "t": "Your team is exhausted... You hurry back to Aunt Wren's house." if is_home else "Your team is exhausted... You hurry back to the nearest healing spot."}])
		gs.heal_all()
		gs.money = int(gs.money / 2)
		busy = false
		enter_map(String(gs.heal_point[0]), Vector2i(int(gs.heal_point[1]), int(gs.heal_point[2])), "down")
		await get_tree().process_frame
		busy = true
		if is_home:
			await scene("wren_heal")
	elif lose_ok and res.get("winner", -1) != 0:
		gs.heal_all()


## One-Life Run: fainted critters leave the team for the Memorial (held items go back to the bag). If no conscious
## critter is left on the team, the first healthy one in the Box steps in; with none at all the run ends (returns false).
func _one_life_losses(sim: BattleSim) -> bool:
	var place: String = String(world.M.get("name", world.M.id)) if world else ""
	var lost: Array = gs.team.filter(func(c): return c.cur_hp <= 0)
	var foe_name: String = String(sim.players[1].name) if sim.players.size() > 1 else ""
	for c in lost:
		if c.held != "":
			gs.give(c.held, 1)
			c.held = ""
		var cause := "Fell in battle"
		for u in sim.made:   # name the critter that landed the last blow
			if u.src == c and u.killed_by != null:
				var k: Critter = u.killed_by
				cause = ("Fell to %s's %s (Lv%d)" % [foe_name, k.name, k.level]) if sim.trainer_battle and foe_name != "" else "Fell to a wild %s (Lv%d)" % [k.name, k.level]
		gs.memorial.append({"name": c.display_name(), "species": Data.sprite_key(c), "level": c.level, "types": c.types, "place": place, "moves": c.moves.duplicate(),
			"cause": cause, "feats": c.feats.duplicate(), "at": int(Time.get_unix_time_from_system()), "offerings": 0})
		gs.team.erase(c)
	if not lost.is_empty():
		Sfx.play("faint")
		await say(lost.map(func(c): return {"s": "narrator", "t": "%s is gone. Its name goes on the Memorial." % c.display_name()}))
	if gs.healthy().is_empty():
		for i in gs.box.size():
			if gs.box[i].cur_hp > 0:
				var b: Critter = gs.box[i]
				gs.box.remove_at(i)
				gs.team.append(b)
				await say([{"s": "narrator", "t": "%s comes out of the Box to carry on." % b.display_name()}])
				return true
		gs.flags.run_over = true
		gs.save()
		await _memorial_menu(true)
		gs = null
		title_screen()
		return false
	return true


## One-Life Run memorial: a stone tablet per lost critter (greyed portrait), its epitaph, career and last moves,
## and an offering counter. run_over = the run just ended (only "Back to the title").
func _memorial_menu(run_over: bool, sel := 0) -> void:
	var done := [false]
	var stone := ShaderMaterial.new()   # the portrait turned to sandstone: dark stone in the shadows, amber in the light
	stone.shader = Shader.new()
	stone.shader.code = "shader_type canvas_item;\nvoid fragment() {\n\tvec4 c = texture(TEXTURE, UV) * COLOR;\n\tfloat l = dot(c.rgb, vec3(0.299, 0.587, 0.114));\n\tCOLOR = vec4(mix(vec3(0.18, 0.16, 0.14), vec3(0.86, 0.72, 0.50), l), c.a);\n}"
	_modal(func(v: VBoxContainer, m: Control):
		v.add_child(_label("Extinction Mode Over — Memorial" if run_over else "Extinction Mode Memorial", 28, Color("#ff8a80") if run_over else Color("#ffd54f")))
		v.add_child(_label("Badges %d  ·  %d lost  ·  %d areas used for catching" % [gs.badges.size(), gs.memorial.size(), gs.life_zones.size()], 14, Color("#ffab40"), false))
		var body := HBoxContainer.new()
		body.add_theme_constant_override("separation", 14)
		v.add_child(body)
		var sc := ScrollContainer.new()
		sc.custom_minimum_size = Vector2(560, 380)
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		body.add_child(sc)
		var g := GridContainer.new()
		g.columns = 4
		sc.add_child(g)
		if gs.memorial.is_empty():
			g.add_child(_label("No one rests here yet.", 15, Color("#9aa0cf"), false))
		for i in gs.memorial.size():
			var e: Dictionary = gs.memorial[i]
			var b := Button.new()
			b.custom_minimum_size = Vector2(130, 120)
			b.focus_mode = Control.FOCUS_NONE
			b.text = "\n\n\n\n\n%s  Lv%d" % [String(e.name).left(12), int(e.level)]
			b.add_theme_font_size_override("font_size", 12)
			b.modulate = Color("#ffe0b2") if i == sel else Color(0.78, 0.76, 0.74)
			var ic := TextureRect.new()
			ic.texture = _frame_tex(String(e.species), "")
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ic.position = Vector2(37, 4)
			ic.size = Vector2(56, 56)
			ic.material = stone
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(ic)
			b.pressed.connect(func():
				m.queue_free()
				done[0] = true
				_memorial_menu(run_over, i))
			g.add_child(b)
		var dp := _panel(Color(0.1, 0.095, 0.11, 0.96), Color(0.4, 0.34, 0.28))
		dp.custom_minimum_size = Vector2(420, 380)
		body.add_child(dp)
		var dv := VBoxContainer.new()
		dp.add_child(dv)
		if sel < gs.memorial.size():
			var e: Dictionary = gs.memorial[sel]
			var big := TextureRect.new()
			big.texture = _frame_tex(String(e.species), "")
			big.custom_minimum_size = Vector2(110, 110)
			big.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			big.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			big.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			big.material = stone
			dv.add_child(big)
			dv.add_child(_label("%s  Lv%d" % [e.name, int(e.level)], 22, Color("#ffe0b2")))
			dv.add_child(_label("%s  ·  %s" % [DB.DEFS.get(e.species, {"name": e.species}).name, "/".join(e.get("types", []))], 13, Color(0.75, 0.72, 0.68), false))
			var ep := _label("%s\nat %s, %s" % [e.cause, e.place, Time.get_datetime_string_from_unix_time(int(e.at) + int(Time.get_time_zone_from_system().bias) * 60, true).substr(0, 10)], 14, Color("#ff8a80"), false)
			ep.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ep.custom_minimum_size = Vector2(390, 0)
			dv.add_child(ep)
			var fe: Dictionary = e.get("feats", {})
			dv.add_child(_label("%d battles · %d wins · %d K.O.s · %d clashes won · %d perfect braces" % [int(fe.get("battles", 0)), int(fe.get("wins", 0)), int(fe.get("kos", 0)), int(fe.get("beam_wins", 0)), int(fe.get("parries", 0))], 12, Color("#80deea"), false))
			var mv: Array = e.get("moves", []).map(func(x): return DB.MOVES.get(x, {"name": x}).name)
			dv.add_child(_label("Last moves: " + (", ".join(mv) if not mv.is_empty() else "-"), 12, Color(0.74, 0.74, 0.78), false))
			dv.add_child(_label("✦ Offerings: %d" % int(e.get("offerings", 0)), 13, Color("#ffd54f"), false))
			if not run_over:
				_button("Leave an offering", dv, func():
					e.offerings = int(e.get("offerings", 0)) + 1
					Sfx.play("parry")
					m.queue_free()
					done[0] = true
					_memorial_menu(false, sel))
		_button("Back to the title" if run_over else "Back", v, func():
			m.queue_free()
			done[0] = true
			if not run_over:
				busy = false, true))
	while not done[0]:
		await get_tree().process_frame


## The evolution scene: glow, flickering silhouette, element burst, reveal. Back/Esc cancels.
func evolve_scene(c: Critter, to: String) -> bool:
	if not DB.DEFS.has(to):
		return false
	var root := ColorRect.new()
	root.color = Color("#05060f")
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	var old_tex := _frame_tex(c.id, Data.variant_of(c))
	var new_tex := _frame_tex(to, "shiny" if c.shiny else "")
	var fx = load("res://scripts/view/evolve_fx.gd").new()
	fx.old_tex = old_tex
	fx.new_tex = new_tex
	fx.accent = Data.type_color(DB.DEFS[to].types[0]).lightened(0.3)
	root.add_child(fx)
	var msg := _label("What? %s is evolving!" % c.display_name(), 28, Color.WHITE)
	msg.position = Vector2(0, 560)
	msg.size = Vector2(1280, 40)
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(msg)
	var hint := _label("Press Esc / Backspace to stop it", 14, Color("#7d82b3"), false)
	hint.position = Vector2(0, 610)
	hint.size = Vector2(1280, 20)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(hint)
	Sfx.play_pitched("cry_" + c.id, 1.0, 0.0)
	Sfx.play("charge")
	var cancelled: bool = await fx.finished
	if cancelled:
		msg.text = "Huh? %s stopped evolving." % c.display_name()
		Sfx.play("stat_down")
	else:
		var old_name := c.display_name()
		var old_hp := c.hp
		var old_atk := c.atk
		Rpg.evolve(c, to)
		gs.dex[to] = "caught"
		msg.text = "Congratulations! %s evolved into %s!" % [old_name, DB.DEFS[to].name]
		var gains := _label("%s   ·   HP %d → %d (+%d)   ·   Atk %d → %d (+%d)" % ["/".join(c.types), old_hp, c.hp, c.hp - old_hp, old_atk, c.atk, c.atk - old_atk], 18, Color("#69f0ae"), false)
		gains.position = Vector2(0, 645)
		gains.size = Vector2(1280, 24)
		gains.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		root.add_child(gains)
		hint.position.y = 680
		Sfx.play("evolve")
		Sfx.play("cry_" + to)
		Sfx.play("champion")
	hint.text = "Press Space"
	await get_tree().create_timer(0.6).timeout
	dlg = root
	await _press()
	dlg = null
	root.queue_free()
	if not cancelled:
		_trophy_check()
	return not cancelled


func _frame_tex(cid: String, variant: String) -> Texture2D:
	var tex := Data.sheet(cid, "idle", variant)
	var at := AtlasTexture.new()
	at.atlas = tex
	at.region = Rect2(0, 0, tex.get_height(), tex.get_height())
	return at


# ================================================================== pause menu

func _menu() -> void:
	if busy:
		return
	busy = true
	Sfx.play("click")
	var root := Control.new()
	root.set_meta("box", true)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	var close := func():
		if is_instance_valid(root):
			root.queue_free()
		busy = false
	# Clicking the lightly dimmed overworld on the left closes the menu cleanly
	var scrim := Button.new()
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.focus_mode = Control.FOCUS_NONE
	var sc_sb := StyleBoxFlat.new()
	sc_sb.bg_color = Color(0.02, 0.025, 0.05, 0.34)
	scrim.add_theme_stylebox_override("normal", sc_sb)
	scrim.add_theme_stylebox_override("hover", sc_sb)
	scrim.add_theme_stylebox_override("pressed", sc_sb)
	scrim.pressed.connect(close)
	root.add_child(scrim)

	# --- Left Top Stylized Trainer Banner Card (Frosted Obsidian Glass + Amber-Gold Trim)
	var info_box := PanelContainer.new()
	var isb := StyleBoxFlat.new()
	isb.bg_color = Color(0.06, 0.08, 0.14, 0.94)
	isb.border_color = Color("#ffcf3f")
	isb.set_border_width_all(2)
	isb.border_width_top = 4
	isb.set_corner_radius_all(14)
	isb.set_content_margin_all(12)
	isb.shadow_color = Color(0, 0, 0, 0.55)
	isb.shadow_size = 16
	info_box.add_theme_stylebox_override("panel", isb)
	info_box.position = Vector2(20, 20)
	info_box.size = Vector2(400, 108)
	root.add_child(info_box)
	var ih := HBoxContainer.new()
	ih.add_theme_constant_override("separation", 12)
	info_box.add_child(ih)
	var pframe := PanelContainer.new()
	var pfsb := StyleBoxFlat.new()
	pfsb.bg_color = Color(0.11, 0.15, 0.25, 0.98)
	pfsb.border_color = Color("#ffcf3f")
	pfsb.set_border_width_all(2)
	pfsb.set_corner_radius_all(10)
	pfsb.set_content_margin_all(3)
	pframe.add_theme_stylebox_override("panel", pfsb)
	pframe.custom_minimum_size = Vector2(74, 74)
	ih.add_child(pframe)
	var pt := TextureRect.new()
	pt.texture = Data.portrait_tex(gs.look)
	pt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pt.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pframe.add_child(pt)
	var iv := VBoxContainer.new()
	iv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	iv.alignment = BoxContainer.ALIGNMENT_CENTER
	iv.add_theme_constant_override("separation", 4)
	ih.add_child(iv)
	var secs := int(gs.play_seconds)
	var loc := String(world.M.name) if world else "Primova"
	var top_r := HBoxContainer.new()
	iv.add_child(top_r)
	var nm_lbl := _label(gs.player_name.to_upper(), 17, Color.WHITE)
	nm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_r.add_child(nm_lbl)
	top_r.add_child(_label("₽%d" % gs.money, 15, Color("#ffcf3f")))
	# Visual 8-Badge Case Row
	var b_row := HBoxContainer.new()
	b_row.add_theme_constant_override("separation", 4)
	iv.add_child(b_row)
	for bi in 8:
		var earned := bi < gs.badges.size()
		b_row.add_child(_label("◆" if earned else "◇", 13, Color("#ffcf3f") if earned else Color("#465274"), false))
	var b_sp := Control.new()
	b_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_row.add_child(b_sp)
	b_row.add_child(_label("Dex %d  ·  %d:%02d" % [gs.dex.values().count("caught"), secs / 3600, (secs / 60) % 60], 11, Color("#9ad4f5"), false))
	iv.add_child(_label("%s  ·  %s  ·  Cap Lv.%d" % [loc, "☾ Night" if gs.is_night() else "☀ Day", gs.level_cap()], 11, Color("#b8c4e4"), false))

	# --- Left Bottom Stylized 6-Slot Live Party Dock (click any slot to open Party UI)
	if not gs.team.is_empty():
		var pbar := PanelContainer.new()
		var pbsb := isb.duplicate() as StyleBoxFlat
		pbsb.border_color = Color("#4ee0c0")
		pbsb.border_width_top = 3
		pbar.add_theme_stylebox_override("panel", pbsb)
		pbar.position = Vector2(20, 598)
		pbar.size = Vector2(492, 102)
		root.add_child(pbar)
		var pstrip := HBoxContainer.new()
		pstrip.add_theme_constant_override("separation", 7)
		pstrip.alignment = BoxContainer.ALIGNMENT_CENTER
		pbar.add_child(pstrip)
		for i in 6:
			var slot := Button.new()
			slot.custom_minimum_size = Vector2(73, 74)
			slot.focus_mode = Control.FOCUS_NONE
			var ssb := StyleBoxFlat.new()
			ssb.bg_color = Color(0.11, 0.15, 0.24, 0.96) if i < gs.team.size() else Color(0.06, 0.08, 0.13, 0.72)
			ssb.border_color = (Color("#ffcf3f") if i == 0 else Color("#4a78a8")) if i < gs.team.size() else Color("#28324a")
			ssb.set_border_width_all(2)
			ssb.set_corner_radius_all(10)
			var sbh := ssb.duplicate() as StyleBoxFlat
			sbh.border_color = Color("#ffe066")
			sbh.bg_color = Color(0.16, 0.22, 0.35, 0.98)
			slot.add_theme_stylebox_override("normal", ssb)
			slot.add_theme_stylebox_override("hover", sbh)
			slot.add_theme_stylebox_override("pressed", sbh)
			pstrip.add_child(slot)
			if i < gs.team.size():
				var tc: Critter = gs.team[i]
				var sv := VBoxContainer.new()
				sv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				sv.mouse_filter = Control.MOUSE_FILTER_IGNORE
				sv.add_theme_constant_override("separation", 1)
				slot.add_child(sv)
				var ti := TextureRect.new()
				ti.texture = _frame_tex(Data.sprite_key(tc), Data.variant_of(tc))
				ti.custom_minimum_size = Vector2(40, 38)
				ti.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				ti.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				ti.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				ti.mouse_filter = Control.MOUSE_FILTER_IGNORE
				ti.modulate = Color.WHITE if tc.cur_hp > 0 else Color(0.5, 0.5, 0.55, 0.65)
				sv.add_child(ti)
				var lvb := _label("Lv%d" % tc.level, 10, Color("#243044"), false)
				lvb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				lvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
				sv.add_child(lvb)
				var hp_bg := ColorRect.new()
				hp_bg.custom_minimum_size = Vector2(54, 5)
				hp_bg.color = Color("#485060")
				hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
				var hp_pad := CenterContainer.new()
				hp_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
				hp_pad.add_child(hp_bg)
				sv.add_child(hp_pad)
				var frac := clampf(float(maxi(0, tc.cur_hp)) / maxf(1.0, float(tc.hp)), 0.0, 1.0)
				var hp_fill := ColorRect.new()
				hp_fill.size = Vector2(54.0 * frac, 5.0)
				hp_fill.color = Color("#34c46a") if frac > 0.5 else (Color("#e8b828") if frac > 0.22 else Color("#e04444"))
				hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
				hp_bg.add_child(hp_fill)
				var idx_cap := i
				slot.tooltip_text = "%s Lv%d (%d/%d HP)" % [tc.display_name(), tc.level, tc.cur_hp, tc.hp]
				slot.pressed.connect(func():
					Sfx.play("click")
					team_sel = idx_cap
					root.queue_free()
					_team_menu())

	# --- Right-Docked Stylized Amber Epoch Pause Drawer (Frosted Obsidian Glass + Gold Accent)
	var outer := PanelContainer.new()
	var osb := StyleBoxFlat.new()
	osb.bg_color = Color(0.055, 0.072, 0.13, 0.96)
	osb.border_color = Color("#ffcf3f")
	osb.set_border_width_all(2)
	osb.border_width_left = 4
	osb.set_corner_radius_all(16)
	osb.set_content_margin_all(10)
	osb.shadow_color = Color(0, 0, 0, 0.65)
	osb.shadow_size = 24
	outer.add_theme_stylebox_override("panel", osb)
	outer.position = Vector2(1290, 22)
	outer.size = Vector2(316, 668)
	root.add_child(outer)
	outer.create_tween().tween_property(outer, "position:x", 944.0, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	outer.add_child(v)

	# Glowing Amber-Teal Header Banner
	var hdr := PanelContainer.new()
	var hsb := StyleBoxFlat.new()
	hsb.bg_color = Color(0.11, 0.15, 0.26, 0.98)
	hsb.border_color = Color(1.0, 0.81, 0.25, 0.65)
	hsb.set_border_width_all(1)
	hsb.border_width_bottom = 3
	hsb.set_corner_radius_all(10)
	hsb.content_margin_left = 12
	hsb.content_margin_right = 12
	hsb.content_margin_top = 8
	hsb.content_margin_bottom = 8
	hdr.add_theme_stylebox_override("panel", hsb)
	v.add_child(hdr)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 2)
	hdr.add_child(hv)
	var htop := HBoxContainer.new()
	hv.add_child(htop)
	var t_lbl := _label("✦  AMBER EPOCH MENU", 14, Color("#ffcf3f"))
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	htop.add_child(t_lbl)
	htop.add_child(_label("₽%d" % gs.money, 13, Color("#98f5c8"), false))
	hv.add_child(_label("Badges %d/8  ·  Cap Lv.%d  ·  %s" % [gs.badges.size(), gs.level_cap(), "☾ Night" if gs.is_night() else "☀ Day"], 11, Color("#b8c8e8"), false))

	var menu_rows: Array = [
		["POKéDEX", "%d caught" % gs.dex.values().count("caught"), Color("#d04444"), "📖", func():
			root.queue_free()
			_dex_menu()],
		["POKéMON", "%d/6  [P]" % gs.team.size(), Color("#3ca468"), "◉", func():
			root.queue_free()
			_team_menu()],
		["BAG", "%d items" % gs.bag.size(), Color("#d88a32"), "🎒", func():
			root.queue_free()
			_bag_menu()],
		["PC BOX", "%d stored" % gs.box.size(), Color("#4288c4"), "▦", func():
			root.queue_free()
			_box_menu()],
		[gs.player_name.to_upper(), "Trainer Card · %d/8" % gs.badges.size(), Color("#386898"), "🪪", func():
			root.queue_free()
			_trainer_card_menu()],
		["QUESTS", "Story & Goals", Color("#b88832"), "★", func():
			root.queue_free()
			var opened_sub := await _quest_log()
			if not opened_sub and not _has_open_modal():
				busy = false],
		["ACHIEVEMENTS", "%d/%d" % [gs.trophies.size(), DB._read("res://data/trophies.json").list.size()], Color("#c89428"), "🏆", func():
			root.queue_free()
			_achievements_menu()],
		["POKé GEAR", "Eggs · DexNav · Records", Color("#3c8e88"), "✦", func():
			root.queue_free()
			_poke_gear_menu()],
		["SAVE", "[F5]", Color("#3c9460"), "💾", func():
			gs.save()
			toast("Game saved!")],
		["LOAD", "Save Slots [F9]", Color("#4a7cc4"), "📂", func():
			root.queue_free()
			_slots_menu(false)],
		["OPTIONS", "Rules & Audio", Color("#5c6c84"), "⚙", _options],
		["HELP / GUIDE", "Controls & Tips [F1]", Color("#48b8d0"), "❓", func():
			root.queue_free()
			_open_help_guide()],
	]

	var first_btn: Button = null
	for row in menu_rows:
		var title: String = row[0]
		var sub: String = row[1]
		var accent: Color = row[2]
		var ico_txt: String = row[3]
		var cb: Callable = row[4]
		var b := Button.new()
		b.custom_minimum_size = Vector2(288, 38)
		b.focus_mode = Control.FOCUS_ALL
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.095, 0.125, 0.21, 0.92)
		sb.border_color = Color(accent.r, accent.g, accent.b, 0.35)
		sb.set_border_width_all(1)
		sb.border_width_left = 4
		sb.set_corner_radius_all(9)
		var sh := StyleBoxFlat.new()
		sh.bg_color = Color(accent.r * 0.26 + 0.08, accent.g * 0.26 + 0.10, accent.b * 0.26 + 0.16, 0.98)
		sh.border_color = accent.lightened(0.25)
		sh.set_border_width_all(2)
		sh.border_width_left = 5
		sh.set_corner_radius_all(9)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sh)
		b.add_theme_stylebox_override("focus", sh)
		b.add_theme_stylebox_override("pressed", sh)
		var rh := HBoxContainer.new()
		rh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		rh.add_theme_constant_override("separation", 8)
		rh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(rh)
		var pad_l := Control.new()
		pad_l.custom_minimum_size = Vector2(6, 0)
		pad_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_child(pad_l)
		var arrow := _label("▶", 12, Color("#ffcf3f"), false)
		arrow.custom_minimum_size = Vector2(12, 0)
		arrow.modulate.a = 0.0
		arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_child(arrow)
		var badge_p := PanelContainer.new()
		var bsb := StyleBoxFlat.new()
		bsb.bg_color = accent
		bsb.set_corner_radius_all(7)
		badge_p.add_theme_stylebox_override("panel", bsb)
		badge_p.custom_minimum_size = Vector2(28, 28)
		badge_p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		badge_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bico := _label(ico_txt, 14, Color.WHITE, false)
		bico.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_p.add_child(bico)
		rh.add_child(badge_p)
		var lbl := _label(title, 15, Color("#f4f6ff"), false)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_child(lbl)
		var slbl := _label(sub, 11, Color("#a6b8dc"), false)
		slbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_child(slbl)
		var pad_r := Control.new()
		pad_r.custom_minimum_size = Vector2(8, 0)
		pad_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_child(pad_r)
		var show_arr := func(on: bool): arrow.modulate.a = 1.0 if on else 0.0
		b.mouse_entered.connect(func(): show_arr.call(true))
		b.mouse_exited.connect(func(): show_arr.call(b.has_focus()))
		b.focus_entered.connect(func(): show_arr.call(true))
		b.focus_exited.connect(func(): show_arr.call(false))
		b.pressed.connect(func():
			Sfx.play("click")
			cb.call())
		v.add_child(b)
		if first_btn == null:
			first_btn = b

	# Bottom Exit / Title compact bar
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	v.add_child(foot)
	var b_title := _button("Title", foot, func():
		gs.save()
		root.queue_free()
		busy = false
		title_screen())
	b_title.custom_minimum_size = Vector2(110, 32)
	var b_close := _button("Close  [Esc]", foot, close, true)
	b_close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_close.custom_minimum_size = Vector2(150, 32)
	if first_btn:
		first_btn.grab_focus.call_deferred()


var team_sel := 0   # which critter the Team screen shows in detail


## Collect every move this Pokemon can freely remember & equip (Legends: Arceus / Scarlet & Violet style).
func _move_pool_for(c: Critter) -> Array:
	var pool: Array = []
	var seen := {}
	var add_mv := func(mid: String):
		if mid != "" and DB.MOVES.has(mid) and not seen.has(mid):
			seen[mid] = true
			pool.append(mid)
	# 1. Currently equipped moves
	for mid in c.moves:
		add_mv.call(String(mid))
	# 2. Pre-evolutions + own species learnsets up to current level (plus fusion partner if fused!)
	var sp_ids: Array = [c.id]
	if c.is_fused() and c.fusion_body != "":
		sp_ids.append(c.fusion_body)
	# Walk backwards to include pre-evolution learnsets so evolved Pokemon can always remember earlier moves
	for k in DB.DEFS:
		var evs: Array = DB.DEFS[k].get("evolutions", [])
		for ev in evs:
			if String(ev.get("to", "")) in sp_ids and not (String(k) in sp_ids):
				sp_ids.append(String(k))
	for sid in sp_ids:
		var sd: Dictionary = DB.DEFS.get(sid, {})
		for row in sd.get("learnset", []):
			if int(row[0]) <= c.level:
				add_mv.call(String(row[1]))
		if sd.has("signature") and c.level >= 7:
			add_mv.call(String(sd.signature))
	# 3. Species type basic moves (always available to remember)
	for tp in c.types:
		if DB.TYPES.has(tp) and DB.TYPES[tp].has("basic"):
			add_mv.call(String(DB.TYPES[tp].basic))
	return pool


## Steps through any eggs that just reached 0 steps, playing the animated hatch sequence for each.
func _hatch_queue(hatched: Array) -> void:
	while busy:
		await get_tree().process_frame
	busy = true
	for egg in hatched:
		await _hatch_egg(egg)
	busy = false


## Classic Pokémon animated "Oh? Your Egg is hatching!" reveal sequence.
func _hatch_egg(egg: Dictionary) -> void:
	var cid := String(egg.get("id", "sparkit"))
	if not DB.DEFS.has(cid):
		return
	var c := Rpg.make(cid, 5, false)
	c.shiny = bool(egg.get("shiny", false))
	c.hidden = bool(egg.get("hidden", false))
	c.bond = mini(255, c.bond + 40)
	var was_caught := (String(gs.dex.get(cid, "")) == "caught")

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.05, 0.11, 0.90)
	root.add_child(bg)

	var card := PanelContainer.new()
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(0.08, 0.10, 0.18, 0.98)
	csb.border_color = Color("#f0c458")
	csb.set_border_width_all(3)
	csb.set_corner_radius_all(18)
	csb.content_margin_left = 28
	csb.content_margin_right = 28
	csb.content_margin_top = 22
	csb.content_margin_bottom = 22
	card.add_theme_stylebox_override("panel", csb)
	card.position = Vector2(310, 140)
	card.size = Vector2(660, 440)
	root.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(v)

	var hdr := _label("Oh? Your Amber Egg is hatching!", 26, Color("#ffe082"))
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hdr)

	var stage := Control.new()
	stage.custom_minimum_size = Vector2(600, 230)
	v.add_child(stage)

	# Spotted Amber Egg visual (rocks & cracks before bursting open)
	var egg_box := PanelContainer.new()
	var esb := StyleBoxFlat.new()
	esb.bg_color = Color("#f7e7b8")
	esb.border_color = Color("#d89428")
	esb.set_border_width_all(4)
	esb.corner_radius_top_left = 60
	esb.corner_radius_top_right = 60
	esb.corner_radius_bottom_left = 52
	esb.corner_radius_bottom_right = 52
	egg_box.add_theme_stylebox_override("panel", esb)
	egg_box.position = Vector2(246, 36)
	egg_box.size = Vector2(108, 138)
	egg_box.pivot_offset = Vector2(54, 132)
	stage.add_child(egg_box)

	var spot := _label("✦  ◉\n  ✦", 24, Color("#d48a20"), false)
	spot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	spot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	egg_box.add_child(spot)

	var spr := TextureRect.new()
	spr.texture = _frame_tex(Data.sprite_key(c), Data.variant_of(c))
	spr.position = Vector2(215, 22)
	spr.size = Vector2(170, 170)
	spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.visible = false
	spr.modulate = Color(2.5, 2.2, 1.4, 0.0)
	stage.add_child(spr)

	var flash := ColorRect.new()
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.color = Color(1.0, 0.94, 0.72, 0.0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(flash)

	var sub := _label("Cracks are spreading across the warm amber shell...", 16, Color("#cfd8e8"), false)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)

	var btn_h := HBoxContainer.new()
	btn_h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(btn_h)
	var done := {"ok": false}
	var cont_b := _button("Awesome!  [Space / Enter]", btn_h, func(): done.ok = true, true)
	cont_b.visible = false

	# Animate egg rocking -> cracking -> golden flash -> Pokémon reveal!
	Sfx.play("click", -4.0)
	var rock := egg_box.create_tween()
	rock.tween_property(egg_box, "rotation", 0.16, 0.14)
	rock.tween_property(egg_box, "rotation", -0.16, 0.16)
	rock.tween_property(egg_box, "rotation", 0.0, 0.12)
	rock.tween_interval(0.22)
	rock.tween_property(egg_box, "rotation", 0.24, 0.10)
	rock.tween_property(egg_box, "rotation", -0.24, 0.10)
	rock.tween_property(egg_box, "rotation", 0.20, 0.09)
	rock.tween_property(egg_box, "rotation", -0.20, 0.09)
	rock.tween_property(egg_box, "rotation", 0.0, 0.08)
	await rock.finished
	if not is_instance_valid(root):
		return

	# Golden burst!
	Sfx.play("evolve", -3.0, 0.0)
	var tf := flash.create_tween()
	tf.tween_property(flash, "color:a", 0.95, 0.16)
	await tf.finished
	if not is_instance_valid(root):
		return

	egg_box.visible = false
	spr.visible = true
	var ts := spr.create_tween()
	ts.tween_property(spr, "modulate", Color.WHITE, 0.35)
	var tf2 := flash.create_tween()
	tf2.tween_property(flash, "color:a", 0.0, 0.35)
	var tbob := spr.create_tween().set_loops()
	tbob.tween_property(spr, "position:y", 16.0, 0.5).set_trans(Tween.TRANS_SINE)
	tbob.tween_property(spr, "position:y", 26.0, 0.5).set_trans(Tween.TRANS_SINE)

	Sfx.play("cry_" + c.id, -2.0, 0.0)
	var tags := ""
	if c.shiny:
		tags += "  ✦ SHINY!"
	if c.hidden:
		tags += "  ★ Hidden Ability!"
	hdr.text = "%s hatched from the Egg!%s" % [c.name, tags]
	var where := gs.add_critter(c)
	sub.text = "Lv5 · %s · %s" % ["/".join(c.types), "Added to your Party!" if where == "team" else "Sent to your PC Box!"]
	cont_b.visible = true
	cont_b.grab_focus()

	while not done.ok and is_instance_valid(root):
		if Input.is_action_just_pressed("ui_accept") or Input.is_action_just_pressed("ui_cancel"):
			done.ok = true
			break
		await get_tree().process_frame
	if is_instance_valid(root):
		root.queue_free()

	if not was_caught:
		await _new_entry(c, where)
	if await _yes_no("Give a nickname to your newly hatched %s?" % c.name):
		var nick := (await _ask_name("Nickname for %s:" % c.name, c.name)).strip_edges()
		if nick != "" and nick.to_lower() != c.name.to_lower():
			c.nickname = nick
	gs.flags["eggs_hatched"] = int(gs.flags.get("eggs_hatched", 0)) + 1
	_trophy_check()
	gs.save()


var _breed_p1 := -1


## Egg Incubator & Primova Breeding Nursery menu (carry up to 6 Eggs, breed pairs, or adopt Mystery Amber Eggs).
func _eggs_menu(note := "", note_col := Color("#ffe082")) -> void:
	var roster: Array = []
	for c in gs.team + gs.box:
		if not c.is_fused() and not Rpg.is_legend(c.id):
			roster.append(c)
	_breed_p1 = clampi(_breed_p1, -1, roster.size() - 1)
	var warm := gs.has_hatch_boost()
	_modal(func(v: VBoxContainer, m: Control):
		var head := HBoxContainer.new()
		v.add_child(head)
		var title := _label("EGG INCUBATOR & NURSERY  (%d/%d)" % [gs.eggs.size(), GameState.MAX_EGGS], 22, Color("#ffd54f"))
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(title)
		_button("Close", head, func():
			m.queue_free()
			busy = false, true)
		var boost_txt := "🔥 Warmth Boost ACTIVE (2× Hatch Speed!)" if warm else "Tip: Put a Fire/Flame Body Pokémon in your party for 2× hatch speed!"
		v.add_child(_label("%s  ·  ₽%d" % [boost_txt, gs.money], 13, Color("#ffab40") if warm else Color("#b8c8dc"), false))
		if note != "":
			v.add_child(_label(note, 14, note_col, false))

		# Current Incubating Eggs
		var egg_lbl := _label("Incubating Eggs (walk in the overworld to hatch):", 15, Color("#9fe07a"), false)
		v.add_child(egg_lbl)
		if gs.eggs.is_empty():
			v.add_child(_label("  No eggs incubating right now. Breed a pair below or adopt a Mystery Amber Egg!", 13, Color("#cfd8e3"), false))
		else:
			for e in gs.eggs:
				var st := int(e.get("steps", 1))
				var mx := maxi(1, int(e.get("max_steps", 45)))
				var frac := 1.0 - float(st) / float(mx)
				var stage_txt := "Sounds can be heard inside! Almost ready!" if frac >= 0.75 else ("It appears to move occasionally..." if frac >= 0.40 else "It looks like it will take some time.")
				var src := String(e.get("source", "Nursery"))
				var ep := PanelContainer.new()
				var esb := StyleBoxFlat.new()
				esb.bg_color = Color(0.11, 0.14, 0.22, 0.95)
				esb.border_color = Color("#e6b84c")
				esb.set_border_width_all(1)
				esb.set_corner_radius_all(8)
				esb.content_margin_left = 10
				esb.content_margin_right = 10
				esb.content_margin_top = 6
				esb.content_margin_bottom = 6
				ep.add_theme_stylebox_override("panel", esb)
				v.add_child(ep)
				var eh := HBoxContainer.new()
				eh.add_theme_constant_override("separation", 10)
				ep.add_child(eh)
				var el := _label("🥚 Amber Egg (%s)  —  %s" % [src, stage_txt], 13, Color("#f6f4ec"), false)
				el.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				eh.add_child(el)
				eh.add_child(_label("%d steps" % st, 13, Color("#ffd54f"), false))

		# Breeding & Mystery Egg Actions
		var act_h := HBoxContainer.new()
		act_h.add_theme_constant_override("separation", 10)
		v.add_child(act_h)
		var can_add := gs.eggs.size() < GameState.MAX_EGGS
		var mb := _button("Adopt Mystery Amber Egg (₽1500)", act_h, func():
			if gs.eggs.size() >= GameState.MAX_EGGS:
				m.queue_free()
				_eggs_menu("Your Egg Incubator is full (6/6)!", Color("#ff6b6b"))
				return
			if gs.money < 1500:
				m.queue_free()
				_eggs_menu("Need ₽1500 to adopt a Mystery Amber Egg.", Color("#ff6b6b"))
				return
			var pool := ["sparkit", "pebblit", "mosslet", "gloomoth", "wisplet", "ambrix", "cinderpup", "drakeling", "raptling", "omanyte", "kabuto", "anorith", "lileep", "tyrunt", "amaura", "pikachu"]
			if bool(gs.flags.get("champion_beaten", false) or gs.flags.get("champion_done", false) or gs.flags.get("champion", false) or gs.flags.get("postgame", false)):
				pool.append_array(["rexlet", "finnip", "trikelet"])
			pool = pool.filter(func(id): return DB.DEFS.has(id))
			var pick: String = pool[DB.rng.randi() % pool.size()]
			gs.money -= 1500
			gs.add_egg(pick, 55, "Mystery", 10)
			Sfx.play("stat_up")
			m.queue_free()
			_eggs_menu("Adopted a warm Mystery Amber Egg (10× Shiny Odds)! Walk 55 steps to hatch it!", Color("#69f0ae")))
		mb.disabled = (not can_add) or gs.money < 1500

		v.add_child(_label("Breed a Pair (₽500 · 8× Masuda Shiny Odds · 25% Hidden Ability · Inherits Parent 1's species):", 14, Color("#80d8ff"), false))
		if roster.size() < 2:
			v.add_child(_label("  Catch at least 2 non-Legendary Pokémon to breed an Egg!", 13, Color("#cfd8e3"), false))
		else:
			var sc := ScrollContainer.new()
			sc.custom_minimum_size = Vector2(580, 175)
			v.add_child(sc)
			var gv := GridContainer.new()
			gv.columns = 3
			gv.add_theme_constant_override("h_separation", 6)
			gv.add_theme_constant_override("v_separation", 6)
			sc.add_child(gv)
			for idx in roster.size():
				var pc: Critter = roster[idx]
				var sel := (idx == _breed_p1)
				var lbl := ("%s %s Lv%d" % ["★" if sel else "·", pc.display_name(), pc.level])
				var idx_cap := idx
				var pb := _button(lbl, gv, func():
					if _breed_p1 < 0:
						_breed_p1 = idx_cap
						m.queue_free()
						_eggs_menu("Parent 1: %s — now pick a 2nd Pokémon to breed with!" % pc.display_name(), Color("#80d8ff"))
					elif _breed_p1 == idx_cap:
						_breed_p1 = -1
						m.queue_free()
						_eggs_menu("Selection cleared.")
					else:
						if gs.eggs.size() >= GameState.MAX_EGGS:
							m.queue_free()
							_eggs_menu("Your Egg Incubator is full (6/6)!", Color("#ff6b6b"))
							return
						if gs.money < 500:
							m.queue_free()
							_eggs_menu("Need ₽500 for the Nursery care fee.", Color("#ff6b6b"))
							return
						var p1: Critter = roster[_breed_p1]
						gs.money -= 500
						gs.add_egg(p1.id, 45, "%s × %s" % [p1.name, pc.name], 8)
						_breed_p1 = -1
						Sfx.play("stat_up")
						m.queue_free()
						_eggs_menu("The Nursery found an Egg from %s & %s! Walk 45 steps to hatch it!" % [p1.display_name(), pc.display_name()], Color("#69f0ae")))
				pb.disabled = not can_add)


## Clean 2-column Poké Gear hub for secondary trainer tools (keeps the main Pause Menu clutter-free!).
func _poke_gear_menu() -> void:
	_modal(func(v: VBoxContainer, m: Control):
		var head := HBoxContainer.new()
		v.add_child(head)
		var title := _label("POKé GEAR  ·  TRAINER TOOLS", 22, Color("#f2d588"))
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(title)
		_button("Close", head, func():
			m.queue_free()
			busy = false, true)
		var g := GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 10)
		g.add_theme_constant_override("v_separation", 10)
		v.add_child(g)
		_button("🗺 Region Map [M]", g, func():
			m.queue_free()
			_region_map_menu(false))
		_button("🥚 Eggs & Nursery (%d/%d)" % [gs.eggs.size(), GameState.MAX_EGGS], g, func():
			m.queue_free()
			_eggs_menu())
		_button("◎ Area DexNav", g, func():
			m.queue_free()
			_area_radar_menu())
		_button("✦ Hoenn / IF2 Hub", g, func():
			m.queue_free()
			_if2_hub_menu())
		if gs.bag.get("skyreed_whistle", 0) > 0:
			_button("✈ Fast Travel (Whistle)", g, func():
				m.queue_free()
				busy = false
				_fast_travel())
		_button("❖ Wardrobe (Outfits)", g, func():
			m.queue_free()
			await _wardrobe(false)
			busy = false)
		_button("⚔ Training Dojo", g, func():
			m.queue_free()
			await training_dojo()
			busy = false)
		_button("♦ Trainer Records", g, func():
			m.queue_free()
			_records_menu()))


## Dedicated Achievements Showcase screen (accessible from the Pause Menu) with filter tabs, progress bars, and Legendary Titles.
func _achievements_menu(tab := "all") -> void:
	_trophy_check()
	busy = true
	var tlist: Array = DB._read("res://data/trophies.json").list
	var tb := _tower_best()
	var unlocked := 0
	var leg_total := 0
	var leg_unlocked := 0
	for t in tlist:
		var is_leg := String(t.get("category", "")) == "legendary"
		if is_leg:
			leg_total += 1
		if gs.trophies.has(t.id):
			unlocked += 1
			if is_leg:
				leg_unlocked += 1
	var pct := int(round(100.0 * float(unlocked) / maxf(1.0, float(tlist.size()))))

	var root := Control.new()
	root.set_meta("box", true)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	var close_fn := func():
		if is_instance_valid(root):
			root.queue_free()
		busy = false
	root.set_meta("esc_close", close_fn)
	var reopen := func(new_tab: String):
		if is_instance_valid(root):
			root.queue_free()
		_achievements_menu(new_tab)

	# Deep obsidian-amber backdrop
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.035, 0.042, 0.072, 0.96)
	root.add_child(bg)
	var glow_top := ColorRect.new()
	glow_top.position = Vector2(0, 0)
	glow_top.size = Vector2(1280, 140)
	glow_top.color = Color(0.88, 0.62, 0.16, 0.08)
	glow_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(glow_top)

	# Main frosted-glass frame
	var frame := PanelContainer.new()
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = Color(0.06, 0.072, 0.115, 0.96)
	fsb.border_color = Color("#e0ad48")
	fsb.set_border_width_all(2)
	fsb.set_corner_radius_all(16)
	fsb.set_content_margin_all(18)
	fsb.shadow_color = Color(0, 0, 0, 0.55)
	fsb.shadow_size = 22
	frame.add_theme_stylebox_override("panel", fsb)
	frame.position = Vector2(70, 32)
	frame.size = Vector2(1140, 656)
	root.add_child(frame)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	frame.add_child(v)

	# Top Header Bar
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	v.add_child(head)
	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 2)
	head.add_child(title_box)
	title_box.add_child(_label("🏆  HALL OF ACHIEVEMENTS", 24, Color("#ffd86b")))
	title_box.add_child(_label("Unlocked %d / %d (%d%%)   ·   Legendary Titles: %d / %d" % [unlocked, tlist.size(), pct, leg_unlocked, leg_total], 13, Color("#a8bcd8"), false))
	_button("Close [Esc]", head, close_fn, true)

	# Overall Amber-Gold Progress Bar
	var pbar_bg := ColorRect.new()
	pbar_bg.custom_minimum_size = Vector2(0, 10)
	pbar_bg.color = Color(0.12, 0.14, 0.22, 1.0)
	v.add_child(pbar_bg)
	var pbar_fill := ColorRect.new()
	pbar_fill.color = Color("#f0be4a")
	pbar_fill.anchor_left = 0.0
	pbar_fill.anchor_top = 0.0
	pbar_fill.anchor_bottom = 1.0
	pbar_fill.anchor_right = clampf(float(unlocked) / maxf(1.0, float(tlist.size())), 0.0, 1.0)
	pbar_bg.add_child(pbar_fill)

	# Filter Tabs Row
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	v.add_child(tabs)
	for td in [["all", "★ All (%d)" % tlist.size()], ["milestone", "◈ Milestones (%d)" % (tlist.size() - leg_total)], ["legendary", "👑 Legendary Titles (%d)" % leg_total]]:
		var is_on: bool = (tab == td[0])
		var tb_btn := Button.new()
		tb_btn.text = td[1]
		tb_btn.focus_mode = Control.FOCUS_NONE
		tb_btn.custom_minimum_size = Vector2(180, 34)
		tb_btn.add_theme_font_size_override("font_size", 13)
		tb_btn.add_theme_color_override("font_color", Color("#14120c") if is_on else Color("#d2deee"))
		var bsb := StyleBoxFlat.new()
		bsb.bg_color = Color("#f0be4a") if is_on else Color(0.11, 0.13, 0.21, 0.95)
		bsb.border_color = Color("#fff0a8") if is_on else Color("#384868")
		bsb.set_border_width_all(2 if is_on else 1)
		bsb.set_corner_radius_all(8)
		tb_btn.add_theme_stylebox_override("normal", bsb)
		var bsb_h := bsb.duplicate()
		bsb_h.bg_color = bsb.bg_color.lightened(0.1)
		tb_btn.add_theme_stylebox_override("hover", bsb_h)
		var target_tab: String = td[0]
		tb_btn.pressed.connect(func():
			Sfx.play("click")
			reopen.call(target_tab))
		tabs.add_child(tb_btn)

	# Filtered 2-Column Achievement Grid
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(grid)

	for t in tlist:
		var is_leg := String(t.get("category", "")) == "legendary"
		if tab == "milestone" and is_leg:
			continue
		if tab == "legendary" and not is_leg:
			continue
		var got := gs.trophies.has(t.id)
		var cur := gs.trophy_stat(String(t.stat), tb)
		var need := maxi(1, int(t.need))
		var shown_cur := mini(cur, need)
		var rp := PanelContainer.new()
		rp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var rsb := StyleBoxFlat.new()
		if got:
			rsb.bg_color = Color(0.16, 0.13, 0.07, 0.96) if is_leg else Color(0.11, 0.15, 0.13, 0.96)
			rsb.border_color = Color("#ffd54f") if is_leg else Color("#69f0ae")
			rsb.set_border_width_all(2)
		else:
			rsb.bg_color = Color(0.085, 0.10, 0.155, 0.94)
			rsb.border_color = Color("#3a3248") if is_leg else Color("#28344c")
			rsb.set_border_width_all(1)
		rsb.set_corner_radius_all(10)
		rsb.content_margin_left = 12
		rsb.content_margin_right = 12
		rsb.content_margin_top = 8
		rsb.content_margin_bottom = 8
		rp.add_theme_stylebox_override("panel", rsb)
		grid.add_child(rp)

		var rh := HBoxContainer.new()
		rh.add_theme_constant_override("separation", 12)
		rp.add_child(rh)

		# Left Badge / Legendary Species Sprite
		var icon_box := PanelContainer.new()
		var isb := StyleBoxFlat.new()
		isb.bg_color = Color(0.22, 0.17, 0.07, 0.9) if (got and is_leg) else (Color(0.09, 0.18, 0.14, 0.9) if got else Color(0.06, 0.075, 0.12, 0.9))
		isb.border_color = Color("#ffd54f") if (got and is_leg) else (Color("#69f0ae") if got else Color("#2c3852"))
		isb.set_border_width_all(1)
		isb.set_corner_radius_all(8)
		icon_box.add_theme_stylebox_override("panel", isb)
		icon_box.custom_minimum_size = Vector2(54, 54)
		rh.add_child(icon_box)
		var sp_id := String(t.get("species", ""))
		if sp_id != "" and DB.DEFS.has(sp_id):
			var sp_tr := TextureRect.new()
			sp_tr.texture = _frame_tex(sp_id, "")
			sp_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			sp_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			sp_tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp_tr.modulate = Color.WHITE if got else Color(0.18, 0.2, 0.28, 0.85)
			icon_box.add_child(sp_tr)
		else:
			var ic := _label("🏆" if got else "🔒", 22, Color("#ffd54f") if got else Color("#5c6b86"), false)
			ic.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			ic.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			icon_box.add_child(ic)

		# Middle: Title + Tag + Desc + Mini Progress Bar
		var col_v := VBoxContainer.new()
		col_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col_v.add_theme_constant_override("separation", 3)
		rh.add_child(col_v)
		var top_r := HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 8)
		col_v.add_child(top_r)
		var ttl_lbl := _label(String(t.title), 15, Color("#ffe082") if got else Color("#d2dceb"))
		ttl_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_r.add_child(ttl_lbl)
		if is_leg:
			top_r.add_child(_label("LEGENDARY TITLE" if got else "LEGENDARY", 10, Color("#ffcf56") if got else Color("#8a74a8"), false))
		var desc_l := _label(String(t.desc), 11, Color("#d4dfee") if got else Color("#8898b2"), false)
		desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col_v.add_child(desc_l)

		var bot_r := HBoxContainer.new()
		bot_r.add_theme_constant_override("separation", 8)
		col_v.add_child(bot_r)
		var bar_bg := ColorRect.new()
		bar_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar_bg.custom_minimum_size = Vector2(0, 6)
		bar_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar_bg.color = Color(0.14, 0.17, 0.26, 1.0)
		bot_r.add_child(bar_bg)
		var bar_f := ColorRect.new()
		bar_f.color = Color("#ffd54f") if (got and is_leg) else (Color("#69f0ae") if got else Color("#5294e2"))
		bar_f.anchor_left = 0.0
		bar_f.anchor_top = 0.0
		bar_f.anchor_bottom = 1.0
		bar_f.anchor_right = 1.0 if got else clampf(float(shown_cur) / float(need), 0.0, 1.0)
		bar_bg.add_child(bar_f)
		bot_r.add_child(_label("★ UNLOCKED" if got else "%d / %d" % [shown_cur, need], 11, Color("#ffd54f") if (got and is_leg) else (Color("#69f0ae") if got else Color("#9ab0cc")), false))


## Pokemon Unbound / Infinite Fusion style Area DexNav — shows wild species native to the current route/map!
func _area_radar_menu() -> void:
	var mname := String(world.M.get("name", "Current Area")) if world and not world.M.is_empty() else "Current Area"
	var enc_d: Dictionary = world.enc if world else {}
	var seen_ids := {}
	var entries := []
	var is_postgame := bool(gs.flags.get("champion_beaten", false) or gs.flags.get("champion_done", false) or gs.flags.get("champion", false) or gs.flags.get("postgame", false))
	for bucket in [["grass", "Tall Grass"], ["roam", "Overworld"], ["cave", "Cave"], ["fish", "Fishing"]]:
		var bkey: String = bucket[0]
		var blbl: String = bucket[1]
		for e in enc_d.get(bkey, []):
			if e.get("postgame", false) and not is_postgame:
				continue
			var cid := String(e.get("id", ""))
			if cid == "" or not DB.DEFS.has(cid):
				continue
			if not seen_ids.has(cid):
				seen_ids[cid] = {
					"id": cid,
					"lv0": int(e.lv[0]),
					"lv1": int(e.lv[1]),
					"habitats": [blbl],
					"time": String(e.get("time", "any")),
				}
				entries.append(seen_ids[cid])
			else:
				var rec: Dictionary = seen_ids[cid]
				rec.lv0 = mini(int(rec.lv0), int(e.lv[0]))
				rec.lv1 = maxi(int(rec.lv1), int(e.lv[1]))
				if not (blbl in rec.habitats):
					rec.habitats.append(blbl)
	var caught_n := 0
	for rec in entries:
		if String(gs.dex.get(rec.id, "")) == "caught":
			caught_n += 1
	_modal(func(v: VBoxContainer, m: Control):
		var head := HBoxContainer.new()
		v.add_child(head)
		var title := _label("DEXNAV  ·  %s" % mname, 22, Color("#69f0ae"))
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(title)
		_button("Close", head, func():
			m.queue_free()
			busy = false, true)
		var tod := "Night" if gs.is_night() else "Day"
		var status_txt := "Time: %s  ·  Level Cap: Lv%d  ·  Repel: %s" % [tod, gs.level_cap(), ("%d steps" % gs.repel_steps) if gs.repel_steps > 0 else "Off"]
		v.add_child(_label(status_txt, 14, Color("#cfd8e3"), false))
		if entries.is_empty():
			v.add_child(_label("Safe Zone — No wild Pokémon inhabit %s." % mname, 16, Color("#ffd54f"), false))
			v.add_child(_label("Step into a Route, Forest, or Cave and open DexNav to scan local wild Pokémon!", 14, Color("#b8c8dc"), false))
		else:
			var pct_txt := "Caught %d / %d native species%s" % [caught_n, entries.size(), "   ★ ROUTE COMPLETE!" if caught_n >= entries.size() else ""]
			v.add_child(_label(pct_txt, 15, Color("#ffd54f") if caught_n >= entries.size() else Color("#9fe07a"), false))
			var sc := ScrollContainer.new()
			sc.custom_minimum_size = Vector2(560, 310)
			v.add_child(sc)
			var lv := VBoxContainer.new()
			lv.add_theme_constant_override("separation", 6)
			lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sc.add_child(lv)
			for rec in entries:
				var cid: String = rec.id
				var d: Dictionary = DB.DEFS[cid]
				var st := String(gs.dex.get(cid, ""))
				var badge := "★ CAUGHT" if st == "caught" else ("● SEEN" if st == "seen" else "○ UNSEEN")
				var bcol := Color("#ffd54f") if st == "caught" else (Color("#80d8ff") if st == "seen" else Color("#9aa8ba"))
				var nm_txt := String(d.name) if st != "" else "??? (Unseen)"
				var tp_txt := "/".join(d.types) if st != "" else "???"
				var tm_txt := "" if rec.time == "any" else (" · " + String(rec.time).capitalize())
				var row_p := PanelContainer.new()
				var rsb := StyleBoxFlat.new()
				rsb.bg_color = Color(0.11, 0.14, 0.21, 0.94)
				rsb.border_color = bcol.lerp(Color("#2a3448"), 0.5)
				rsb.set_border_width_all(1)
				rsb.set_corner_radius_all(6)
				rsb.content_margin_left = 10
				rsb.content_margin_right = 10
				rsb.content_margin_top = 6
				rsb.content_margin_bottom = 6
				row_p.add_theme_stylebox_override("panel", rsb)
				lv.add_child(row_p)
				var rh := HBoxContainer.new()
				rh.add_theme_constant_override("separation", 10)
				row_p.add_child(rh)
				var l1 := _label("%s  (%s)" % [nm_txt, tp_txt], 16, Color("#f6f4ec"), false)
				l1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				rh.add_child(l1)
				rh.add_child(_label("Lv%d–%d · %s%s" % [rec.lv0, rec.lv1, ", ".join(rec.habitats), tm_txt], 13, Color("#b8c8dc"), false))
				rh.add_child(_label(badge, 13, bcol, false)))


## Legends: Arceus / Scarlet & Violet Move Swapper — freely customize active moveset (up to 4) anytime!
func _change_moves_menu(c: Critter, note := "") -> void:
	var pool := _move_pool_for(c)
	_modal(func(v: VBoxContainer, m: Control):
		var head := HBoxContainer.new()
		v.add_child(head)
		var title := _label("CHANGE MOVES  ·  %s Lv%d" % [c.display_name(), c.level], 22, Color("#ffcf3f"))
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(title)
		_button("Done", head, func():
			m.queue_free()
			_team_menu("Moveset updated for %s!" % c.display_name(), Color("#7fe68f")), true)
		v.add_child(_label("Click any active move to remove it, or click any remembered move to equip it (up to 4 moves).", 13, Color("#b8c2e0"), false))
		if note != "":
			v.add_child(_label(note, 13, Color("#ffd54f"), false))
		var cols := HBoxContainer.new()
		cols.add_theme_constant_override("separation", 16)
		v.add_child(cols)
		# Left: Active Moveset (up to 4)
		var left := VBoxContainer.new()
		left.custom_minimum_size = Vector2(360, 0)
		left.add_theme_constant_override("separation", 6)
		cols.add_child(left)
		left.add_child(_label("ACTIVE MOVESET (%d / 4)" % c.moves.size(), 15, Color("#7fe68f")))
		for idx in c.moves.size():
			var mid := String(c.moves[idx])
			var md: Dictionary = DB.MOVES.get(mid, {"name": mid, "type": "Normal", "power": 0, "desc": ""})
			var tp := String(md.get("type", "Normal"))
			var pwr := float(md.get("power", 0.0))
			var ptxt := "Status" if pwr <= 0.0 else "Pow %d" % int(round(pwr * 60.0))
			var b := _button("[%s]  %s  ·  %s   ✕" % [tp, String(md.get("name", mid)), ptxt], left, func():
				if c.moves.size() <= 1:
					m.queue_free()
					_change_moves_menu(c, "A Pokémon must keep at least 1 active move!")
					return
				c.moves.remove_at(idx)
				Sfx.play("click")
				m.queue_free()
				_change_moves_menu(c, "Unequipped %s." % String(md.get("name", mid))))
			b.custom_minimum_size = Vector2(350, 44)
			b.tooltip_text = String(md.get("desc", ""))
		# Right: Remembered Move Pool (scrollable)
		var right := VBoxContainer.new()
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right.add_theme_constant_override("separation", 6)
		cols.add_child(right)
		right.add_child(_label("REMEMBERED MOVES (%d available)" % pool.size(), 15, Color("#80deea")))
		var sc := ScrollContainer.new()
		sc.custom_minimum_size = Vector2(460, 320)
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		right.add_child(sc)
		var pv := VBoxContainer.new()
		pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pv.add_theme_constant_override("separation", 5)
		sc.add_child(pv)
		for mid in pool:
			var md: Dictionary = DB.MOVES.get(mid, {"name": mid, "type": "Normal", "power": 0, "desc": ""})
			var equipped: bool = mid in c.moves
			var tp := String(md.get("type", "Normal"))
			var pwr := float(md.get("power", 0.0))
			var ptxt := "Status" if pwr <= 0.0 else "Pow %d" % int(round(pwr * 60.0))
			var lbl := ("%s  [%s · %s]  %s" % [String(md.get("name", mid)), tp, ptxt, "✓ EQUIPPED" if equipped else "+ EQUIP"])
			var b := _button(lbl, pv, func():
				if mid in c.moves:
					return
				if c.moves.size() >= 4:
					c.moves.pop_front()
				c.moves.append(mid)
				Sfx.play("click")
				m.queue_free()
				_change_moves_menu(c, "Equipped %s!" % String(md.get("name", mid))))
			b.disabled = equipped
			b.custom_minimum_size = Vector2(440, 40)
			b.tooltip_text = String(md.get("desc", "")))


## Team screen: cards on the left (click to select), details on the right with HP and XP bars,
## stats, move pills, and actions (Lead, ▲ ▼, Berry Tonic, evolution items). P opens it on the map.
func _team_menu(note := "", note_col := Color("#69f0ae")) -> void:
	team_sel = clampi(team_sel, 0, maxi(0, gs.team.size() - 1))
	busy = true
	var root := Control.new()
	root.set_meta("team", true)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	var reopen := func(msg := "", col := Color("#69f0ae")):
		if is_instance_valid(root):
			root.queue_free()
		_team_menu(msg, col)

	# Sleek Infinite Fusion 2 x Amber Epoch Dark Obsidian-Teal Party Screen Backdrop
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("#0c1522")
	root.add_child(bg)
	for sy in range(0, 720, 32):
		var stripe := ColorRect.new()
		stripe.position = Vector2(0, sy)
		stripe.size = Vector2(1280, 14)
		stripe.color = Color(0.24, 0.72, 0.68, 0.045)
		stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(stripe)

	# Glowing Obsidian-Gold Top Header Bar with Quick PC Box shortcut
	var topbar := PanelContainer.new()
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color(0.06, 0.09, 0.16, 0.98)
	tsb.border_color = Color("#ffcf3f")
	tsb.border_width_bottom = 3
	tsb.content_margin_left = 22
	tsb.content_margin_right = 22
	tsb.content_margin_top = 8
	tsb.content_margin_bottom = 8
	topbar.add_theme_stylebox_override("panel", tsb)
	topbar.position = Vector2(0, 0)
	topbar.size = Vector2(1280, 58)
	root.add_child(topbar)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	topbar.add_child(head)
	var title := _label("◉  POKéMON PARTY", 22, Color("#ffcf3f"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_label("Lead walks with you  ·  First 3 start battles", 13, Color("#9ad4e0"), false))
	_button("▦ PC Box (%d)" % gs.box.size(), head, func():
		root.queue_free()
		_box_menu())
	_button("Close [P / Esc]", head, func():
		root.queue_free()
		busy = false)

	var body := HBoxContainer.new()
	body.position = Vector2(22, 72)
	body.size = Vector2(1236, 628)
	body.add_theme_constant_override("separation", 18)
	root.add_child(body)

	# --- Left Column: Infinite Fusion 2-Style 6-Slot Party Roster (Featured Lead + 5 Team Cards)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(416, 0)
	left.add_theme_constant_override("separation", 9)
	body.add_child(left)
	for i in 6:
		var card := Button.new()
		card.custom_minimum_size = Vector2(416, 98 if i == 0 else 88)
		card.focus_mode = Control.FOCUS_ALL
		var has_mon := i < gs.team.size()
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(12)
		sb.set_border_width_all(2)
		sb.content_margin_left = 10
		sb.content_margin_right = 12
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		if not has_mon:
			sb.bg_color = Color(0.07, 0.10, 0.16, 0.72)
			sb.border_color = Color("#1e2e44")
			card.disabled = true
			card.add_theme_stylebox_override("disabled", sb)
			card.add_theme_stylebox_override("normal", sb)
			var el := _label("—  Empty Party Slot  —", 12, Color("#4b627c"), false)
			el.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			el.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			el.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			card.add_child(el)
			left.add_child(card)
			continue
		var pc: Critter = gs.team[i]
		var is_sel := i == team_sel
		var ko := pc.cur_hp <= 0
		var ptc := Data.type_color(pc.types[0])
		sb.bg_color = Color(0.28, 0.09, 0.12, 0.95) if ko else (Color(0.11, 0.21, 0.24, 0.96) if i == 0 else Color(0.09, 0.13, 0.21, 0.94))
		if is_sel:
			sb.bg_color = sb.bg_color.lightened(0.10)
		sb.border_color = Color("#ffcf3f") if is_sel else (Color("#ff6b6b") if ko else Color(ptc.r, ptc.g, ptc.b, 0.55))
		sb.border_width_left = 6
		if is_sel:
			sb.set_border_width_all(3)
			sb.border_width_left = 7
		var sh := sb.duplicate() as StyleBoxFlat
		sh.border_color = Color("#ffe680")
		sh.bg_color = sb.bg_color.lightened(0.06)
		card.add_theme_stylebox_override("normal", sb)
		card.add_theme_stylebox_override("hover", sh)
		card.add_theme_stylebox_override("focus", sh)
		card.add_theme_stylebox_override("pressed", sh)
		var ch := HBoxContainer.new()
		ch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ch.add_theme_constant_override("separation", 10)
		ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(ch)
		var ic := TextureRect.new()
		ic.texture = _frame_tex(Data.sprite_key(pc), Data.variant_of(pc))
		ic.custom_minimum_size = Vector2(66, 66)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.modulate = Color.WHITE if not ko else Color(0.6, 0.55, 0.55, 0.72)
		ch.add_child(ic)
		var cv := VBoxContainer.new()
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.add_theme_constant_override("separation", 4)
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ch.add_child(cv)
		var r1 := HBoxContainer.new()
		r1.add_theme_constant_override("separation", 6)
		r1.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(r1)
		var tag := " ★ LEAD" if i == 0 else (" · BENCH" if i >= 3 else "")
		var ftag := " ⟐" if pc.is_fused() else ""
		var htag := " ◆" if pc.held != "" else ""
		var nm := _label("%s%s%s%s%s" % [pc.display_name(), " ✦" if pc.shiny else "", ftag, htag, tag], 15, Color("#ffefaa") if i == 0 else Color.WHITE, false)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r1.add_child(nm)
		var lv_l := _label("Lv.%d" % pc.level, 14, Color("#ffcf3f"), false)
		lv_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r1.add_child(lv_l)
		var frac := clampf(float(maxi(0, pc.cur_hp)) / maxf(1.0, float(pc.hp)), 0.0, 1.0)
		var hp_row := HBoxContainer.new()
		hp_row.add_theme_constant_override("separation", 6)
		hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(hp_row)
		var hp_tag := _label("HP", 11, Color("#ffd54f"), false)
		hp_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hp_row.add_child(hp_tag)
		var hpb := _bar(frac, Color("#3ce074") if frac > 0.5 else (Color("#f6c436") if frac > 0.22 else Color("#f04848")), 10)
		hpb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hpb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hp_row.add_child(hpb)
		var hp_num := _label("K.O." if ko else "%d/%d" % [pc.cur_hp, pc.hp], 12, Color("#ff9e9e") if ko else Color("#e6f6ff"), false)
		hp_num.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hp_row.add_child(hp_num)
		# Compact EXP micro-bar
		var xneed := Rpg.xp_to_next(pc.level, pc.id)
		var xpb := _bar(clampf(float(pc.xp) / maxf(1.0, float(xneed)), 0.0, 1.0), Color("#38a8e8"), 4)
		xpb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(xpb)
		var idx_cap := i
		card.pressed.connect(func():
			Sfx.play("click")
			team_sel = idx_cap
			reopen.call())
		left.add_child(card)
		if is_sel:
			card.grab_focus.call_deferred()

	if gs.team.is_empty():
		return

	# --- Right Column: Dark-Glass Infinite Fusion 2 Summary Panel + Visual 6-Stat Bars + QoL Dock
	var c: Critter = gs.team[team_sel]
	var d: Dictionary = DB.DEFS[c.id]
	var type_col := Data.type_color(c.types[0])
	var det := PanelContainer.new()
	var dsb := StyleBoxFlat.new()
	dsb.bg_color = Color(0.065, 0.09, 0.155, 0.96)
	dsb.border_color = Color(type_col.r, type_col.g, type_col.b, 0.72)
	dsb.set_border_width_all(2)
	dsb.border_width_top = 4
	dsb.set_corner_radius_all(16)
	dsb.set_content_margin_all(16)
	dsb.shadow_color = Color(0, 0, 0, 0.50)
	dsb.shadow_size = 18
	det.add_theme_stylebox_override("panel", dsb)
	det.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(det)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 8)
	det.add_child(dv)

	# Type-Tinted Hero Header with Live Animated Sprite
	var sum_hdr := PanelContainer.new()
	var shsb := StyleBoxFlat.new()
	shsb.bg_color = Color(type_col.r * 0.34 + 0.06, type_col.g * 0.34 + 0.07, type_col.b * 0.34 + 0.12, 0.96)
	shsb.border_color = Color(type_col.r, type_col.g, type_col.b, 0.75)
	shsb.set_border_width_all(2)
	shsb.set_corner_radius_all(12)
	shsb.set_content_margin_all(10)
	sum_hdr.add_theme_stylebox_override("panel", shsb)
	dv.add_child(sum_hdr)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	sum_hdr.add_child(top)
	var spr_box := PanelContainer.new()
	var spsb := StyleBoxFlat.new()
	spsb.bg_color = Color(0.05, 0.07, 0.12, 0.85)
	spsb.border_color = Color("#ffcf3f") if c.shiny else Color(1, 1, 1, 0.35)
	spsb.set_border_width_all(2)
	spsb.set_corner_radius_all(12)
	spr_box.add_theme_stylebox_override("panel", spsb)
	spr_box.custom_minimum_size = Vector2(96, 96)
	top.add_child(spr_box)
	var anim_spr := _title_anim(Data.sprite_key(c), Data.variant_of(c), Vector2(88, 88))
	spr_box.add_child(anim_spr)
	var nv := VBoxContainer.new()
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nv.alignment = BoxContainer.ALIGNMENT_CENTER
	nv.add_theme_constant_override("separation", 4)
	top.add_child(nv)
	var nm_row := HBoxContainer.new()
	nv.add_child(nm_row)
	var dn_l := _label("%s%s" % [c.display_name(), " ✦" if c.shiny else ""], 24, Color("#ffe680") if c.shiny else Color.WHITE)
	dn_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm_row.add_child(dn_l)
	nm_row.add_child(_label("Lv.%d" % c.level, 22, Color("#ffcf3f")))
	var meta := "⟐ %s + %s Fusion" % [DB.DEFS[c.fusion_head].name, DB.DEFS[c.fusion_body].name] if c.is_fused() else ("%s" % d.name)
	if c.held != "":
		meta += "   ·   ◆ %s" % Rpg.ITEMS.get(c.held, {"name": c.held}).name
	nv.add_child(_label(meta, 13, Color("#d4e6ff"), false))
	var tl := HBoxContainer.new()
	tl.add_theme_constant_override("separation", 6)
	nv.add_child(tl)
	for ty in c.types:
		var pill := _label("  %s  " % String(ty).to_upper(), 11, Color.WHITE, false)
		var ps := StyleBoxFlat.new()
		ps.bg_color = Data.type_color(ty)
		ps.border_color = Color(1, 1, 1, 0.75)
		ps.set_border_width_all(1)
		ps.set_corner_radius_all(6)
		pill.add_theme_stylebox_override("normal", ps)
		tl.add_child(pill)
	var b_sp2 := Control.new()
	b_sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.add_child(b_sp2)
	tl.add_child(_label("♥ Bond %d%s" % [c.bond, " (Max Trust)" if Rpg.bond_level(c) >= 3 else ""], 12, Color("#ff9ebc"), false))

	# HP & EXP Side-by-Side Bars
	var bars_row := HBoxContainer.new()
	bars_row.add_theme_constant_override("separation", 14)
	dv.add_child(bars_row)
	var hp_col := VBoxContainer.new()
	hp_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_col.add_theme_constant_override("separation", 3)
	bars_row.add_child(hp_col)
	var f := float(c.cur_hp) / float(maxi(1, c.hp))
	hp_col.add_child(_label("HP  %d / %d" % [c.cur_hp, c.hp], 13, Color("#e8f8f0"), false))
	hp_col.add_child(_bar(f, Color("#34e07a") if f > 0.5 else (Color("#f6c436") if f > 0.22 else Color("#f04848")), 12))
	var xp_col := VBoxContainer.new()
	xp_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp_col.add_theme_constant_override("separation", 3)
	bars_row.add_child(xp_col)
	var need := Rpg.xp_to_next(c.level, c.id)
	var capped := c.level >= gs.level_cap()
	xp_col.add_child(_label("EXP  %d / %d%s" % [c.xp, need, " (Cap)" if capped else ""], 13, Color("#98d8ff"), false))
	xp_col.add_child(_bar(float(c.xp) / float(maxi(1, need)), Color("#38a8e8"), 12))

	# Visual 6-Stat Infinite Fusion 2 Bar Grid (2 columns x 3 rows)
	var s6_t := Fusion.stats6(c.fusion_head, c.fusion_body, maxi(1, c.level)) if c.is_fused() else Rpg.stats6(c.id, maxi(1, c.level))
	var stat_box := PanelContainer.new()
	var stsb := StyleBoxFlat.new()
	stsb.bg_color = Color(0.045, 0.065, 0.115, 0.92)
	stsb.border_color = Color(0.25, 0.36, 0.52, 0.55)
	stsb.set_border_width_all(1)
	stsb.set_corner_radius_all(10)
	stsb.set_content_margin_all(8)
	stat_box.add_theme_stylebox_override("panel", stsb)
	dv.add_child(stat_box)
	var st_grid := GridContainer.new()
	st_grid.columns = 2
	st_grid.add_theme_constant_override("h_separation", 18)
	st_grid.add_theme_constant_override("v_separation", 4)
	stat_box.add_child(st_grid)
	var max_s := maxf(30.0, float(maxi(c.hp, maxi(int(s6_t.atk), maxi(int(s6_t.def), maxi(int(s6_t.spa), maxi(int(s6_t.spd), int(s6_t.spe))))))))
	for srow in [
		["HP", c.hp, Color("#46e088")],
		["ATK", int(s6_t.atk), Color("#ff8a50")],
		["DEF", int(s6_t.def), Color("#ffd166")],
		["SpA", int(s6_t.spa), Color("#56d4e8")],
		["SpD", int(s6_t.spd), Color("#9d8df1")],
		["SPE", int(s6_t.spe), Color("#ff70a6")],
	]:
		var shb := HBoxContainer.new()
		shb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		shb.add_theme_constant_override("separation", 6)
		var sl := _label(String(srow[0]), 12, srow[2], false)
		sl.custom_minimum_size = Vector2(34, 0)
		shb.add_child(sl)
		var sv_bar := _bar(clampf(float(srow[1]) / max_s, 0.08, 1.0), srow[2], 8)
		sv_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		shb.add_child(sv_bar)
		var sn := _label("%d" % int(srow[1]), 12, Color("#eef4ff"), false)
		sn.custom_minimum_size = Vector2(34, 0)
		sn.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		shb.add_child(sn)
		st_grid.add_child(shb)

	var sp_def: Dictionary = DB.DEFS.get(c.id, {})
	var act_tid: String = c.fusion_trait if (c.is_fused() and c.fusion_trait != "") else (String(sp_def.get("hidden_trait", "")) if (c.hidden and String(sp_def.get("hidden_trait", "")) != "") else String(sp_def.get("trait", "")))
	var act_tr: Dictionary = DB.TRAITS.get(act_tid, {})
	if not act_tr.is_empty():
		var ab_p := PanelContainer.new()
		var absb := stsb.duplicate() as StyleBoxFlat
		absb.border_color = Color("#ffcf3f") if (c.hidden and not c.is_fused()) else Color(0.32, 0.56, 0.78, 0.55)
		ab_p.add_theme_stylebox_override("panel", absb)
		dv.add_child(ab_p)
		var ab_prefix: String = "★ Hidden Ability: " if (c.hidden and not c.is_fused()) else "Ability: "
		var ab_desc: String = String(act_tr.get("text", act_tr.get("desc", "")))
		var ab_l := _label("%s%s%s" % [ab_prefix, String(act_tr.get("name", act_tid)), " — " + ab_desc if ab_desc != "" else ""], 12, Color("#cde8ff"), false)
		ab_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ab_p.add_child(ab_l)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	dv.add_child(grid)
	for mid in [DB.TYPES[c.type].basic] + c.moves:
		var mvd: Dictionary = DB.MOVES[mid]
		var mtype := String(mvd.get("type", c.type))
		var mpwr := float(mvd.get("power", 0.0))
		var mcat := "◈" if mpwr <= 0.0 else ("⚔" if String(mvd.get("kind", "")) in ["melee", "dash"] else "✦")
		var pc := PanelContainer.new()
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ms := StyleBoxFlat.new()
		ms.bg_color = Color(0.095, 0.13, 0.215, 0.96)
		ms.border_color = Data.type_color(mtype)
		ms.set_border_width_all(1)
		ms.border_width_left = 5
		ms.set_corner_radius_all(7)
		ms.content_margin_left = 10
		ms.content_margin_right = 8
		ms.content_margin_top = 5
		ms.content_margin_bottom = 5
		pc.add_theme_stylebox_override("panel", ms)
		var mh := HBoxContainer.new()
		pc.add_child(mh)
		var mnl := _label("%s %s" % [mcat, mvd.name], 13, Color.WHITE, false)
		mnl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mh.add_child(mnl)
		mh.add_child(_label("%s%s" % [mtype, "" if mpwr <= 0.0 else " · %d" % int(round(mpwr * 60.0))], 11, Data.type_color(mtype).lightened(0.32), false))
		grid.add_child(pc)

	var fe: Dictionary = c.feats
	dv.add_child(_label("Battle Record: %d battles · %d wins · %d K.O.s · %d clashes · %d braces" % [int(fe.get("battles", 0)), int(fe.get("wins", 0)), int(fe.get("kos", 0)), int(fe.get("beam_wins", 0)), int(fe.get("parries", 0))], 11, Color("#96acc8"), false))
	if note != "":
		dv.add_child(_label(note, 14, note_col, false))

	var acts := HBoxContainer.new()
	acts.add_theme_constant_override("separation", 6)
	dv.add_child(acts)
	_button("Change Moves", acts, func():
		root.queue_free()
		_change_moves_menu(c), true)
	_button("Rename", acts, func():
		root.queue_free()
		var nick := (await _ask_name("Rename %s:" % c.name, c.display_name())).strip_edges()
		if nick == "" or nick.to_lower() == c.name.to_lower():
			c.nickname = ""
		else:
			c.nickname = nick
		_team_menu("Renamed to %s!" % c.display_name(), Color("#1c6e58")), false)
	var i := team_sel
	var lead_b := _button("Make Lead", acts, func():
		if c.cur_hp <= 0:
			reopen.call("%s has fainted and can't lead. Heal it first." % c.display_name(), Color("#c63434"))
			return
		gs.team.remove_at(i)
		gs.team.insert(0, c)
		team_sel = 0
		reopen.call("%s now leads your team!" % c.display_name(), Color("#1c6e58")))
	lead_b.disabled = i == 0
	var up := _button("▲", acts, func():
		gs.team.remove_at(i)
		gs.team.insert(i - 1, c)
		team_sel = i - 1
		reopen.call("Party order updated."))
	up.disabled = i == 0
	var dn := _button("▼", acts, func():
		gs.team.remove_at(i)
		gs.team.insert(i + 1, c)
		team_sel = i + 1
		reopen.call("Party order updated."))
	dn.disabled = i >= gs.team.size() - 1
	if c.is_fused():
		var alt_n := Data.fusion_alt_count(c.fusion_head, c.fusion_body)
		if alt_n > 1:
			_button("⇄ Sprite (%d/%d)" % [c.sprite_alt + 1, alt_n], acts, func():
				c.sprite_alt = (c.sprite_alt + 1) % alt_n
				Sfx.play("click")
				reopen.call("Switched %s's fusion sprite!" % c.display_name(), Color("#ffcf3f")))
	if gs.team.size() > 1:
		_button("▦ To Box", acts, func():
			gs.team.remove_at(i)
			gs.box.append(c)
			team_sel = clampi(team_sel, 0, gs.team.size() - 1)
			reopen.call("Sent %s to the PC Box." % c.display_name(), Color("#80d8ff")))
	var acts2 := HBoxContainer.new()
	acts2.add_theme_constant_override("separation", 6)
	dv.add_child(acts2)
	var tonics := int(gs.bag.get("berry_tonic", 0))
	var tb := _button("Berry Tonic (%d)" % tonics, acts2, func():
		var old := c.cur_hp
		gs.take("berry_tonic")
		c.cur_hp = mini(c.hp, c.cur_hp + int(Rpg.ITEMS.berry_tonic.hp))
		reopen.call("%s recovered %d HP!" % [c.display_name(), c.cur_hp - old], Color("#1c6e58")))
	var need_heal := gs.team.any(func(p): return p.cur_hp > 0 and p.cur_hp < p.hp)
	var qh := _button("Quick Heal Party", acts2, func():
		var used := 0
		var hp_gain := int(Rpg.ITEMS.berry_tonic.hp)
		for p in gs.team:
			while p.cur_hp > 0 and p.cur_hp < p.hp and int(gs.bag.get("berry_tonic", 0)) > 0:
				gs.take("berry_tonic")
				p.cur_hp = mini(p.hp, p.cur_hp + hp_gain)
				used += 1
		if used > 0:
			Sfx.play("heal")
			reopen.call("Quick Heal used %d Berry Tonic%s!" % [used, "" if used == 1 else "s"], Color("#1c6e58"))
		else:
			reopen.call("No injured Pokémon or no Berry Tonics left.", Color("#5c6c80")))
	qh.disabled = (not need_heal) or tonics <= 0
	tb.disabled = tonics <= 0 or c.cur_hp <= 0 or c.cur_hp >= c.hp
	var relics: Array = [""]
	for rid in Rpg.ITEMS:
		if Rpg.ITEMS[rid] is Dictionary and Rpg.ITEMS[rid].has("relic") and (int(gs.bag.get(rid, 0)) > 0 or c.held == rid):
			relics.append(rid)
	if relics.size() > 1 and (c.held == "" or c.held in relics):
		_button("Relic ▸", acts2, func():
			var nxt: String = relics[(relics.find(c.held) + 1) % relics.size()]
			if c.held != "":
				gs.give(c.held, 1)
			c.held = nxt
			if nxt != "":
				gs.take(nxt)
			reopen.call(("%s now holds %s." % [c.display_name(), Rpg.ITEMS[nxt].name]) if nxt != "" else "%s holds nothing now." % c.display_name(), Color("#285888")))
	for ev in d.get("evolutions", []):
		if ev.method == "item" and int(gs.bag.get(ev.value, 0)) > 0 and Rpg.ITEMS.has(ev.value) \
				and not Rpg.evolution_ready(c, {"item": ev.value, "time": "night" if gs.is_night() else "day"}).is_empty():
			_button("Use %s" % Rpg.ITEMS[ev.value].name, acts2, func():
				root.queue_free()
				if gs.take(ev.value):
					if not await evolve_scene(c, ev.to):
						gs.give(ev.value, 1)
				_team_menu(), true)


var box_sel := {"src": "team", "i": 0}   # Box screen selection
var box_swap := -1                        # box index waiting to swap with a team slot (team full)
var box_query := ""
var box_type := "All"
var box_release := -1                     # uid asked to release once (asks twice)


## The Box: Infinite Fusion 2 / Obsidian-Teal Storage System — team on the left, stored critters in the middle (search + type filter), live animated inspector and actions on the right.
## Open it from the pause menu, Party screen, or a campfire. Saves when you close it.
func _box_menu(note := "", note_col := Color("#69f0ae")) -> void:
	var tmax := int(Rpg.CAP.party.team_max)
	var lst: Array = gs.team if box_sel.src == "team" else gs.box
	if lst.is_empty():
		box_sel = {"src": "team" if not gs.team.is_empty() else "box", "i": 0}
		lst = gs.team if box_sel.src == "team" else gs.box
	box_sel.i = clampi(int(box_sel.i), 0, maxi(0, lst.size() - 1))
	var sel: Critter = lst[box_sel.i] if not lst.is_empty() else null
	var conscious := gs.healthy().size()
	busy = true
	var root := Control.new()
	root.set_meta("box", true)
	root.set_meta("save_on_esc", true)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	var reopen := func(msg := "", col := Color("#69f0ae")):
		if is_instance_valid(root):
			root.queue_free()
		_box_menu(msg, col)

	# Deep Obsidian-Teal Backdrop
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.035, 0.052, 0.082, 0.98)
	root.add_child(bg)
	for sy in range(0, 720, 28):
		var stripe := ColorRect.new()
		stripe.position = Vector2(0, sy)
		stripe.size = Vector2(1280, 10)
		stripe.color = Color(0.28, 0.72, 0.85, 0.025)
		stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(stripe)

	# Top PC Storage System Bar
	var topbar := PanelContainer.new()
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color(0.055, 0.078, 0.125, 0.98)
	tsb.border_color = Color("#48c6d8")
	tsb.border_width_bottom = 2
	tsb.content_margin_left = 20
	tsb.content_margin_right = 20
	tsb.content_margin_top = 8
	tsb.content_margin_bottom = 8
	topbar.add_theme_stylebox_override("panel", tsb)
	topbar.position = Vector2(0, 0)
	topbar.size = Vector2(1280, 56)
	root.add_child(topbar)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	topbar.add_child(head)
	var t := _label("▦  AMBER STORAGE SYSTEM  ·  PC BOX", 20, Color("#ffd86b"))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(_label("Party %d/%d   ·   Stored %d" % [gs.team.size(), tmax, gs.box.size()], 13, Color("#9ad8e8"), false))
	_button("⚡ Party UI", head, func():
		root.queue_free()
		gs.save()
		_team_menu())
	_button("Save & Close [Esc]", head, func():
		root.queue_free()
		gs.save()
		toast("Saved.")
		busy = false, true)

	var cols := HBoxContainer.new()
	cols.position = Vector2(20, 70)
	cols.size = Vector2(1240, 632)
	cols.add_theme_constant_override("separation", 14)
	root.add_child(cols)

	# --- Left Panel: Obsidian-Teal Party Dock
	var pt_panel := PanelContainer.new()
	var ptsb := StyleBoxFlat.new()
	ptsb.bg_color = Color(0.055, 0.088, 0.115, 0.96)
	ptsb.border_color = Color("#48c6d8")
	ptsb.set_border_width_all(2)
	ptsb.set_corner_radius_all(12)
	ptsb.set_content_margin_all(10)
	pt_panel.add_theme_stylebox_override("panel", ptsb)
	pt_panel.custom_minimum_size = Vector2(284, 0)
	cols.add_child(pt_panel)
	var ct := VBoxContainer.new()
	ct.add_theme_constant_override("separation", 6)
	pt_panel.add_child(ct)
	ct.add_child(_label("ACTIVE PARTY  %d / %d%s" % [gs.team.size(), tmax, "  · click to swap" if box_swap >= 0 else ""], 13, Color("#ffd86b"), false))
	for i in gs.team.size():
		var c: Critter = gs.team[i]
		var on: bool = box_sel.src == "team" and box_sel.i == i
		var b := _critter_card(c, "%s%s" % ["  ★" if i == 0 else "", "  ⇄" if box_swap >= 0 else ""], on, Color("#ffd54f") if (box_swap >= 0 or i == 0) else Color("#48c6d8"), Vector2(258, 66))
		b.pressed.connect(func():
			Sfx.play("click")
			if box_swap >= 0:
				var inc: Critter = gs.box[box_swap]
				if c.cur_hp > 0 and inc.cur_hp <= 0 and conscious <= 1:
					box_swap = -1
					reopen.call("You need at least one Pokémon that can still fight on your team.", Color("#ff7b7b"))
					return
				gs.team[i] = inc
				gs.box[box_swap] = c
				box_swap = -1
				box_sel = {"src": "team", "i": i}
				reopen.call("%s joined the party; %s went to the Box." % [inc.display_name(), c.display_name()], Color("#69f0ae"))
				return
			box_sel = {"src": "team", "i": i}
			box_release = -1
			reopen.call())
		ct.add_child(b)

	# --- Middle Panel: Frosted Obsidian Box Grid
	var bx_panel := PanelContainer.new()
	var bxsb := StyleBoxFlat.new()
	bxsb.bg_color = Color(0.055, 0.068, 0.105, 0.96)
	bxsb.border_color = Color("#344868")
	bxsb.set_border_width_all(2)
	bxsb.set_corner_radius_all(12)
	bxsb.set_content_margin_all(12)
	bx_panel.add_theme_stylebox_override("panel", bxsb)
	bx_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(bx_panel)
	var cb := VBoxContainer.new()
	cb.add_theme_constant_override("separation", 8)
	bx_panel.add_child(cb)
	var box_hdr := PanelContainer.new()
	var bhsb := StyleBoxFlat.new()
	bhsb.bg_color = Color(0.09, 0.13, 0.19, 0.96)
	bhsb.border_color = Color("#d8a642")
	bhsb.set_border_width_all(1)
	bhsb.set_corner_radius_all(8)
	bhsb.set_content_margin_all(7)
	box_hdr.add_theme_stylebox_override("panel", bhsb)
	cb.add_child(box_hdr)
	var bh_lbl := _label("◈   BOX 1  ·  AMBER SANCTUARY   ◈", 14, Color("#ffe082"))
	bh_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box_hdr.add_child(bh_lbl)
	var fr := HBoxContainer.new()
	fr.add_theme_constant_override("separation", 6)
	cb.add_child(fr)
	var q := LineEdit.new()
	q.placeholder_text = "Search Pokémon name or species..."
	q.text = box_query
	q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	q.text_submitted.connect(func(x):
		box_query = x
		reopen.call())
	fr.add_child(q)
	var types := ["All"]
	for c in gs.box:
		for ty in c.types:
			if not ty in types:
				types.append(ty)
	var tf := OptionButton.new()
	for ty in types:
		tf.add_item(ty)
	tf.selected = maxi(0, types.find(box_type))
	tf.item_selected.connect(func(k):
		box_type = types[k]
		reopen.call())
	fr.add_child(tf)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cb.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	sc.add_child(grid)
	var shown := 0
	var ql := box_query.strip_edges().to_lower()
	for i in gs.box.size():
		var c: Critter = gs.box[i]
		if box_type != "All" and not box_type in c.types:
			continue
		if ql != "" and not (c.display_name().to_lower().contains(ql) or String(DB.DEFS[c.id].name).to_lower().contains(ql)):
			continue
		shown += 1
		var on: bool = box_sel.src == "box" and box_sel.i == i
		var b := _critter_card(c, "", on or box_swap == i, Color("#ffd54f") if box_swap == i else Color("#48c6d8"), Vector2(132, 62))
		b.pressed.connect(func():
			Sfx.play("click")
			box_swap = -1
			box_release = -1
			box_sel = {"src": "box", "i": i}
			reopen.call())
		grid.add_child(b)
	cb.add_child(_label("Showing %d of %d stored Pokémon" % [shown, gs.box.size()] if gs.box.size() > 0 else "This PC Box is empty. Pokémon caught with a full party are stored here.", 12, Color("#8aa4c4"), false))

	# --- Right Panel: Dark-Glass Live Pokémon Inspector
	var det := PanelContainer.new()
	var dsb := StyleBoxFlat.new()
	dsb.bg_color = Color(0.06, 0.075, 0.118, 0.97)
	dsb.border_color = Color("#e0ad48")
	dsb.set_border_width_all(2)
	dsb.set_corner_radius_all(12)
	dsb.set_content_margin_all(14)
	det.add_theme_stylebox_override("panel", dsb)
	det.custom_minimum_size = Vector2(354, 0)
	cols.add_child(det)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 7)
	det.add_child(dv)
	if sel == null:
		dv.add_child(_label("Select a Pokémon to inspect.", 15, Color("#8aa4c4"), false))
		return
	var type_col := Data.type_color(sel.types[0])
	var hdr_p := PanelContainer.new()
	var hpsb := StyleBoxFlat.new()
	hpsb.bg_color = type_col.darkened(0.55)
	hpsb.border_color = type_col.lightened(0.15)
	hpsb.set_border_width_all(1)
	hpsb.set_corner_radius_all(10)
	hpsb.set_content_margin_all(8)
	hdr_p.add_theme_stylebox_override("panel", hpsb)
	dv.add_child(hdr_p)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	hdr_p.add_child(top)
	var spr_bg := PanelContainer.new()
	var sbsb := StyleBoxFlat.new()
	sbsb.bg_color = Color(0.06, 0.075, 0.12, 0.85)
	sbsb.border_color = Color("#ffd86b") if sel.shiny else type_col
	sbsb.set_border_width_all(1)
	sbsb.set_corner_radius_all(8)
	spr_bg.add_theme_stylebox_override("panel", sbsb)
	spr_bg.custom_minimum_size = Vector2(78, 78)
	top.add_child(spr_bg)
	var tr := _title_anim(Data.sprite_key(sel), Data.variant_of(sel), Vector2(70, 70))
	spr_bg.add_child(tr)
	var nv := VBoxContainer.new()
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nv.alignment = BoxContainer.ALIGNMENT_CENTER
	nv.add_theme_constant_override("separation", 2)
	top.add_child(nv)
	nv.add_child(_label("%s%s  Lv.%d" % ["✦ " if sel.shiny else "", sel.display_name(), sel.level], 17, Color("#ffe082") if sel.shiny else Color.WHITE))
	nv.add_child(_label("[%s] %s" % ["PARTY" if box_sel.src == "team" else "BOX", DB.DEFS[sel.id].name], 11, Color("#c8ddf4"), false))
	var type_row := HBoxContainer.new()
	type_row.add_theme_constant_override("separation", 5)
	nv.add_child(type_row)
	for ty in sel.types:
		var pill := _label(" %s " % String(ty).to_upper(), 10, Color.WHITE, false)
		var psb := StyleBoxFlat.new()
		psb.bg_color = Data.type_color(String(ty)).darkened(0.12)
		psb.set_corner_radius_all(4)
		psb.content_margin_left = 5
		psb.content_margin_right = 5
		pill.add_theme_stylebox_override("normal", psb)
		type_row.add_child(pill)
	var f := float(sel.cur_hp) / float(maxi(1, sel.hp))
	dv.add_child(_label("HP  %d / %d" % [sel.cur_hp, sel.hp], 12, Color("#d8e6f8"), false))
	dv.add_child(_bar(f, Color("#4ce088") if f > 0.5 else (Color("#f0c038") if f > 0.22 else Color("#ff5c5c")), 10))
	var need := Rpg.xp_to_next(sel.level, sel.id)
	dv.add_child(_label("EXP  %d / %d   ·   Bond %d" % [sel.xp, need, sel.bond], 11, Color("#7ec8f4"), false))
	dv.add_child(_bar(float(sel.xp) / float(maxi(1, need)), Color("#38a8e8"), 7))
	# Compact 6-Stat Readout Grid
	var st6: Dictionary = sel.stats6()
	var sg := GridContainer.new()
	sg.columns = 3
	sg.add_theme_constant_override("h_separation", 6)
	sg.add_theme_constant_override("v_separation", 4)
	dv.add_child(sg)
	for sd in [["HP", st6.hp, Color("#56e088")], ["ATK", st6.atk, Color("#ff8a65")], ["DEF", st6.def, Color("#ffd54f")], ["SpA", st6.spa, Color("#64b5f6")], ["SpD", st6.spd, Color("#ba68c8")], ["SPE", st6.spe, Color("#4dd0e1")]]:
		var sl := _label(" %s %d " % [sd[0], int(sd[1])], 11, sd[2], false)
		var ssb := StyleBoxFlat.new()
		ssb.bg_color = Color(0.09, 0.11, 0.17, 0.95)
		ssb.border_color = Color(0.2, 0.25, 0.36, 0.8)
		ssb.set_border_width_all(1)
		ssb.set_corner_radius_all(5)
		ssb.content_margin_top = 2
		ssb.content_margin_bottom = 2
		sl.add_theme_stylebox_override("normal", ssb)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sg.add_child(sl)
	var mg := GridContainer.new()
	mg.columns = 2
	mg.add_theme_constant_override("h_separation", 6)
	mg.add_theme_constant_override("v_separation", 5)
	dv.add_child(mg)
	for mid in [DB.TYPES[sel.type].basic] + sel.moves:
		var ml := _label(" %s " % DB.MOVES[mid].name, 11, Color("#e8f0fc"), false)
		var ms := StyleBoxFlat.new()
		ms.bg_color = Color(0.10, 0.125, 0.19, 0.96)
		ms.border_color = Data.type_color(String(DB.MOVES[mid].get("type", sel.type)))
		ms.set_border_width_all(1)
		ms.border_width_left = 4
		ms.set_corner_radius_all(5)
		ms.content_margin_left = 6
		ms.content_margin_top = 3
		ms.content_margin_bottom = 3
		ml.add_theme_stylebox_override("normal", ms)
		ml.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mg.add_child(ml)
	if note != "":
		var nl := _label(note, 12, note_col, false)
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nl.custom_minimum_size = Vector2(316, 0)
		dv.add_child(nl)
	var i: int = box_sel.i
	if box_sel.src == "team":
		var dep := _button("Deposit to Box", dv, func():
			gs.team.remove_at(i)
			gs.box.append(sel)
			box_sel = {"src": "box", "i": gs.box.size() - 1}
			reopen.call("%s is resting in the Box." % sel.display_name()))
		dep.disabled = gs.team.size() <= 1 or (sel.cur_hp > 0 and conscious <= 1)
		var ld := _button("Make Party Lead", dv, func():
			gs.team.remove_at(i)
			gs.team.insert(0, sel)
			box_sel = {"src": "team", "i": 0}
			reopen.call("%s now walks with you!" % sel.display_name(), Color("#69f0ae")))
		ld.disabled = i == 0 or sel.cur_hp <= 0
	else:
		var full := gs.team.size() >= tmax
		_button("Swap with a Party Pokémon..." if full else "Withdraw to Party", dv, func():
			if full:
				box_swap = i
				reopen.call("Party full: click a party Pokémon on the left to swap with %s." % sel.display_name(), Color("#ffd54f"))
				return
			gs.box.remove_at(i)
			gs.team.append(sel)
			box_sel = {"src": "team", "i": gs.team.size() - 1}
			reopen.call("%s joined your party!" % sel.display_name(), Color("#69f0ae")), true)
	var asking: bool = box_release == sel.uid
	var rel := _button("Confirm Release" if asking else "Release Pokémon", dv, func():
		if box_release != sel.uid:
			box_release = sel.uid
			reopen.call("Release %s into the wild? It can't be undone. Press Confirm Release." % sel.display_name(), Color("#ff7b7b"))
			return
		box_release = -1
		(gs.team if box_sel.src == "team" else gs.box).remove_at(i)
		box_sel.i = maxi(0, i - 1)
		reopen.call("%s went back to the wild. Bye!" % sel.display_name(), Color("#80d8ff")))
	rel.disabled = sel.keep or (box_sel.src == "team" and (gs.team.size() <= 1 or (sel.cur_hp > 0 and conscious <= 1)))
	if sel.keep:
		rel.tooltip_text = "%s will never leave you." % sel.display_name()
	if asking:
		rel.add_theme_color_override("font_color", Color("#ff6b6b"))


## A critter button for the Box: icon, name, level and HP.
func _critter_card(c: Critter, tag: String, on: bool, on_col: Color, sz: Vector2) -> Button:
	var b := Button.new()
	b.custom_minimum_size = sz
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.icon = _frame_tex(Data.sprite_key(c), Data.variant_of(c))
	b.add_theme_constant_override("icon_max_width", 40)
	b.text = "%s Lv%d%s\n%s" % [c.display_name().left(11), c.level, tag, "K.O." if c.cur_hp <= 0 else "%d/%d HP" % [c.cur_hp, c.hp]]
	b.add_theme_font_size_override("font_size", 12)
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(8)
	sb.set_border_width_all(2)
	sb.content_margin_left = 4
	sb.bg_color = Color(0.18, 0.16, 0.12, 0.96) if on else Color(0.1, 0.11, 0.15, 0.92)
	sb.border_color = on_col if on else (Color("#e74c3c") if c.cur_hp <= 0 else Color(0.28, 0.31, 0.38))
	for st in ["normal", "hover", "focus", "pressed"]:
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_color_override("font_color", Color.WHITE if c.cur_hp > 0 else Color("#ff8a8a"))
	return b


## A rounded progress bar (0..1).
func _bar(frac: float, col: Color, h: int) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(0, h)
	b.show_percentage = false
	b.max_value = 1.0
	b.value = clampf(frac, 0.0, 1.0)
	var fs := StyleBoxFlat.new()
	fs.bg_color = col
	fs.set_corner_radius_all(4)
	b.add_theme_stylebox_override("fill", fs)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.45)
	bg.set_corner_radius_all(4)
	b.add_theme_stylebox_override("background", bg)
	return b


var bag_pocket := 0   # remembers last opened Infinite Fusion Bag pocket (0..5)

func _bag_pocket_for(it: Dictionary) -> int:
	var kd := String(it.get("kind", ""))
	if kd in ["heal", "revive"]:
		return 1   # Medicine
	if kd == "charm":
		return 2   # Poke Balls
	if kd in ["fusion", "reverse"]:
		return 3   # DNA & Fusion
	if kd == "hold":
		return 4   # Held Items
	if kd in ["key", "bike", "dive", "radar"]:
		return 5   # Key Items
	return 0       # Items (repels, escape rope, evo stones, fossils)


func _bag_menu(pocket_override := -1) -> void:
	busy = true
	if pocket_override >= 0:
		bag_pocket = pocket_override
	else:
		# If the active pocket is empty on open, jump to the first pocket that actually holds items (e.g. Poké Balls / Medicine)
		var has_cur := false
		for k in gs.bag.keys():
			if int(gs.bag[k]) > 0 and Rpg.ITEMS.has(k) and _bag_pocket_for(Rpg.ITEMS[k]) == bag_pocket:
				has_cur = true
				break
		if not has_cur:
			for pi in [2, 1, 0, 3, 4, 5]:
				var found := false
				for k in gs.bag.keys():
					if int(gs.bag[k]) > 0 and Rpg.ITEMS.has(k) and _bag_pocket_for(Rpg.ITEMS[k]) == pi:
						found = true
						break
				if found:
					bag_pocket = pi
					break
	var pockets: Array = [
		{"name": "ITEMS",       "bg": Color("#d07498"), "bar": Color("#a84e72"), "bag": "res://art/ui/bag/bag_1.png", "tag": "ITM"},
		{"name": "MEDICINE",    "bg": Color("#54b090"), "bar": Color("#38886c"), "bag": "res://art/ui/bag/bag_2.png", "tag": "MED"},
		{"name": "POKé BALLS",  "bg": Color("#5492d2"), "bar": Color("#386ea8"), "bag": "res://art/ui/bag/bag_3.png", "tag": "BAL"},
		{"name": "DNA & FUSION","bg": Color("#8c6cc4"), "bar": Color("#64469a"), "bag": "res://art/ui/bag/bag_4.png", "tag": "DNA"},
		{"name": "HELD ITEMS",  "bg": Color("#d48e44"), "bar": Color("#a66828"), "bag": "res://art/ui/bag/bag_5.png", "tag": "HLD"},
		{"name": "KEY ITEMS",   "bg": Color("#6076b4"), "bar": Color("#425488"), "bag": "res://art/ui/bag/bag_8.png", "tag": "KEY"},
	]
	bag_pocket = posmod(bag_pocket, pockets.size())
	var pk: Dictionary = pockets[bag_pocket]

	var root := Control.new()
	root.set_meta("box", true)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	var close := func():
		if is_instance_valid(root):
			root.queue_free()
		busy = false

	# Soft dimmed backdrop
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.04, 0.07, 0.65)
	root.add_child(dim)

	# Outer Infinite Fusion classic Bag frame (980x616 centered in 1280x720)
	var frame := PanelContainer.new()
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = pk.bg
	fsb.border_color = Color("#242a38")
	fsb.set_border_width_all(4)
	fsb.set_corner_radius_all(14)
	fsb.set_content_margin_all(0)
	fsb.shadow_color = Color(0, 0, 0, 0.6)
	fsb.shadow_size = 18
	frame.add_theme_stylebox_override("panel", fsb)
	frame.position = Vector2(150, 52)
	frame.size = Vector2(980, 616)
	root.add_child(frame)

	var main_v := VBoxContainer.new()
	main_v.add_theme_constant_override("separation", 0)
	frame.add_child(main_v)

	# --- Top Area: Left Backpack + Pocket Switcher | Right Classic Cream Item List
	var top_pad := MarginContainer.new()
	top_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top_pad.add_theme_constant_override("margin_left", 16)
	top_pad.add_theme_constant_override("margin_right", 16)
	top_pad.add_theme_constant_override("margin_top", 14)
	top_pad.add_theme_constant_override("margin_bottom", 12)
	main_v.add_child(top_pad)

	var top_h := HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 16)
	top_pad.add_child(top_h)

	# LEFT COLUMN (316px): Bag art + Pocket Header + 6 Pocket Tabs + Money
	var left_v := VBoxContainer.new()
	left_v.custom_minimum_size = Vector2(316, 0)
	left_v.add_theme_constant_override("separation", 10)
	top_h.add_child(left_v)

	# Pocket title ribbon with ◀ ▶ arrows
	var ribbon := PanelContainer.new()
	var rsb := StyleBoxFlat.new()
	rsb.bg_color = Color("#f8f7ef")
	rsb.border_color = Color("#2e3646")
	rsb.set_border_width_all(3)
	rsb.set_corner_radius_all(8)
	rsb.content_margin_left = 6
	rsb.content_margin_right = 6
	rsb.content_margin_top = 4
	rsb.content_margin_bottom = 4
	ribbon.add_theme_stylebox_override("panel", rsb)
	left_v.add_child(ribbon)
	var rib_h := HBoxContainer.new()
	rib_h.alignment = BoxContainer.ALIGNMENT_CENTER
	ribbon.add_child(rib_h)
	var prev_b := _button("◀", rib_h, func():
		root.queue_free()
		_bag_menu(posmod(bag_pocket - 1, pockets.size())))
	prev_b.custom_minimum_size = Vector2(34, 30)
	var pk_lbl := _label(pk.name, 17, Color("#242c3c"), false)
	pk_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pk_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rib_h.add_child(pk_lbl)
	var next_b := _button("▶", rib_h, func():
		root.queue_free()
		_bag_menu(posmod(bag_pocket + 1, pockets.size())))
	next_b.custom_minimum_size = Vector2(34, 30)

	# Authentic Infinite Fusion 2 Backpack sprite showcase
	var bag_card := PanelContainer.new()
	var bcsb := StyleBoxFlat.new()
	bcsb.bg_color = Color(1, 1, 1, 0.22)
	bcsb.border_color = Color(1, 1, 1, 0.45)
	bcsb.set_border_width_all(2)
	bcsb.set_corner_radius_all(12)
	bcsb.set_content_margin_all(12)
	bag_card.add_theme_stylebox_override("panel", bcsb)
	bag_card.custom_minimum_size = Vector2(316, 232)
	left_v.add_child(bag_card)
	var bag_center := CenterContainer.new()
	bag_card.add_child(bag_center)
	var bag_tex := TextureRect.new()
	if ResourceLoader.exists(pk.bag):
		bag_tex.texture = load(pk.bag)
	bag_tex.custom_minimum_size = Vector2(180, 180)
	bag_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bag_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bag_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bag_center.add_child(bag_tex)

	# 6-Pocket Strip (clickable classic icon tabs just like IF2 bg_1.png!)
	var ptab_panel := PanelContainer.new()
	var ptsb := StyleBoxFlat.new()
	ptsb.bg_color = Color("#eef0f4")
	ptsb.border_color = Color("#2e3646")
	ptsb.set_border_width_all(3)
	ptsb.set_corner_radius_all(8)
	ptsb.set_content_margin_all(5)
	ptab_panel.add_theme_stylebox_override("panel", ptsb)
	left_v.add_child(ptab_panel)
	var ptab_h := HBoxContainer.new()
	ptab_h.add_theme_constant_override("separation", 4)
	ptab_h.alignment = BoxContainer.ALIGNMENT_CENTER
	ptab_panel.add_child(ptab_h)
	for pi in pockets.size():
		var pinfo: Dictionary = pockets[pi]
		var tb := Button.new()
		tb.text = pinfo.tag
		tb.custom_minimum_size = Vector2(46, 32)
		tb.focus_mode = Control.FOCUS_NONE
		tb.add_theme_font_override("font", Data.font_display)
		tb.add_theme_font_size_override("font_size", 11)
		var active := pi == bag_pocket
		var tsb := StyleBoxFlat.new()
		tsb.bg_color = pinfo.bar if active else Color("#d4d8e0")
		tsb.border_color = Color("#ffcf3f") if active else Color("#8a94a6")
		tsb.set_border_width_all(2)
		tsb.set_corner_radius_all(5)
		tb.add_theme_stylebox_override("normal", tsb)
		tb.add_theme_stylebox_override("hover", tsb)
		tb.add_theme_stylebox_override("pressed", tsb)
		tb.add_theme_color_override("font_color", Color.WHITE if active else Color("#364054"))
		var pi_cap := pi
		tb.tooltip_text = pinfo.name
		tb.pressed.connect(func():
			Sfx.play("click")
			root.queue_free()
			_bag_menu(pi_cap))
		ptab_h.add_child(tb)

	# Money & Pocket summary box
	var money_panel := PanelContainer.new()
	money_panel.add_theme_stylebox_override("panel", rsb.duplicate())
	left_v.add_child(money_panel)
	var mlbl := _label("MONEY:  $%d" % gs.money, 14, Color("#243044"), false)
	mlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	money_panel.add_child(mlbl)

	# RIGHT COLUMN: Classic Cream-White Rounded Item List Box (matching IF2 bg_1.png)
	var list_panel := PanelContainer.new()
	list_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var lsb := StyleBoxFlat.new()
	lsb.bg_color = Color("#faf9f2")
	lsb.border_color = Color("#2e3646")
	lsb.set_border_width_all(4)
	lsb.set_corner_radius_all(12)
	lsb.set_content_margin_all(10)
	list_panel.add_theme_stylebox_override("panel", lsb)
	top_h.add_child(list_panel)

	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_panel.add_child(sc)
	var list_v := VBoxContainer.new()
	list_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_v.add_theme_constant_override("separation", 4)
	sc.add_child(list_v)

	# --- Bottom Classic Slate-Grey Description Bar (matching IF2 bg_1.png)
	var desc_bar := PanelContainer.new()
	var dbsb := StyleBoxFlat.new()
	dbsb.bg_color = Color("#6e727c")
	dbsb.border_color = Color("#242a38")
	dbsb.border_width_top = 4
	dbsb.corner_radius_bottom_left = 10
	dbsb.corner_radius_bottom_right = 10
	dbsb.content_margin_left = 18
	dbsb.content_margin_right = 18
	dbsb.content_margin_top = 12
	dbsb.content_margin_bottom = 12
	desc_bar.add_theme_stylebox_override("panel", dbsb)
	desc_bar.custom_minimum_size = Vector2(0, 124)
	main_v.add_child(desc_bar)

	var dh := HBoxContainer.new()
	dh.add_theme_constant_override("separation", 14)
	desc_bar.add_child(dh)

	# White Square Item Icon Box (bottom-left like IF2)
	var icon_box := PanelContainer.new()
	var ibsb := StyleBoxFlat.new()
	ibsb.bg_color = Color("#faf9f4")
	ibsb.border_color = Color("#2c3240")
	ibsb.set_border_width_all(3)
	ibsb.set_corner_radius_all(8)
	icon_box.add_theme_stylebox_override("panel", ibsb)
	icon_box.custom_minimum_size = Vector2(84, 84)
	dh.add_child(icon_box)
	var icon_holder := CenterContainer.new()
	icon_box.add_child(icon_holder)

	# Description text
	var desc_v := VBoxContainer.new()
	desc_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc_v.add_theme_constant_override("separation", 4)
	dh.add_child(desc_v)
	var desc_title := _label(pk.name, 18, Color("#fff4c4"))
	var desc_body := _label("Select an item to inspect or use it.", 14, Color.WHITE, false)
	desc_body.autowrap_mode = TextServer.AUTOWRAP_WORD
	desc_v.add_child(desc_title)
	desc_v.add_child(desc_body)

	# Action buttons on bottom-right (USE + CLOSE)
	var act_v := VBoxContainer.new()
	act_v.add_theme_constant_override("separation", 6)
	act_v.alignment = BoxContainer.ALIGNMENT_CENTER
	dh.add_child(act_v)
	var use_btn := _button("USE", act_v, func(): pass, true)
	use_btn.custom_minimum_size = Vector2(126, 38)
	use_btn.visible = false
	var back_btn := _button("CLOSE  [Esc]", act_v, close)
	back_btn.custom_minimum_size = Vector2(126, 36)

	# Gather items belonging to this pocket
	var pocket_items: Array = []
	for k in gs.bag:
		if int(gs.bag[k]) <= 0:
			continue
		var it: Dictionary = Rpg.ITEMS.get(k, {"name": k, "text": "", "kind": "item"})
		if _bag_pocket_for(it) == bag_pocket:
			pocket_items.append({"id": String(k), "it": it, "qty": int(gs.bag[k])})
	pocket_items.sort_custom(func(a, b): return String(a.it.get("name", a.id)) < String(b.it.get("name", b.id)))

	var sel_id := [""]
	var select_item := func(item_id: String, it: Dictionary, qty: int):
		sel_id[0] = item_id
		desc_title.text = "%s   (x%d)" % [String(it.get("name", item_id)), qty]
		desc_body.text = String(it.get("text", ""))
		for ch in icon_holder.get_children():
			ch.queue_free()
		var itex := Data.item_tex(item_id)
		if Rpg.CAP.charms.has(item_id):
			var c := Control.new()
			c.custom_minimum_size = Vector2(56, 56)
			c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			c.draw.connect(func(): CharmArt.draw(c, item_id, Vector2(28, 28), 22.0, 0.0, 0.0))
			icon_holder.add_child(c)
		elif itex != null:
			var tr := TextureRect.new()
			tr.texture = itex
			tr.custom_minimum_size = Vector2(56, 56)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			icon_holder.add_child(tr)
		else:
			var badge := _label(pk.tag, 20, pk.bar)
			icon_holder.add_child(badge)
		var kd := String(it.get("kind", ""))
		var can_use := kd in ["heal", "revive", "candy", "repel", "escape", "evo", "hold", "fusion", "reverse", "tm", "bike", "dive", "radar"] or item_id in ["old_rod", "good_rod", "super_rod", "skyreed_whistle", "critterdex"]
		use_btn.visible = can_use
		if can_use:
			use_btn.text = "GIVE" if kd == "hold" else ("REVERSE" if kd == "reverse" else ("FUSE" if kd == "fusion" else ("TEACH" if kd == "tm" else ("CAST" if item_id in ["old_rod", "good_rod", "super_rod"] else "USE"))))

	use_btn.pressed.connect(func():
		var k := String(sel_id[0])
		if k == "":
			return
		var it: Dictionary = Rpg.ITEMS.get(k, {})
		var kd := String(it.get("kind", ""))
		root.queue_free()
		if kd == "fusion":
			_fusion_lab_menu(bool(it.get("super", false)), "fuse")
		elif kd == "reverse":
			_fusion_lab_menu(false, "reverse")
		elif kd == "tm":
			_use_tm(k)
		else:
			busy = false
			_use_item(k))

	if pocket_items.is_empty():
		var empty_lbl := _label("This pocket is empty.", 15, Color("#788296"), false)
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		list_v.add_child(empty_lbl)
	else:
		var first_row: Button = null
		for entry in pocket_items:
			var eid: String = entry.id
			var eit: Dictionary = entry.it
			var eqty: int = entry.qty
			var rb := Button.new()
			rb.custom_minimum_size = Vector2(560, 42)
			rb.focus_mode = Control.FOCUS_ALL
			var r_norm := StyleBoxFlat.new()
			r_norm.bg_color = Color(0, 0, 0, 0)
			r_norm.border_color = Color("#e2e4dc")
			r_norm.border_width_bottom = 1
			var r_hov := StyleBoxFlat.new()
			r_hov.bg_color = Color("#dcecff")
			r_hov.border_color = pk.bar
			r_hov.set_border_width_all(2)
			r_hov.set_corner_radius_all(6)
			rb.add_theme_stylebox_override("normal", r_norm)
			rb.add_theme_stylebox_override("hover", r_hov)
			rb.add_theme_stylebox_override("focus", r_hov)
			rb.add_theme_stylebox_override("pressed", r_hov)
			var rh := HBoxContainer.new()
			rh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			rh.add_theme_constant_override("separation", 8)
			rh.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rb.add_child(rh)
			var arr := _label("▶", 13, Color("#d83838"), false)
			arr.custom_minimum_size = Vector2(18, 0)
			arr.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			arr.modulate.a = 0.0
			arr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rh.add_child(arr)
			if Rpg.CAP.charms.has(eid):
				var ci := _charm_icon(eid)
				ci.mouse_filter = Control.MOUSE_FILTER_IGNORE
				rh.add_child(ci)
			else:
				var ic_dot := ColorRect.new()
				ic_dot.custom_minimum_size = Vector2(10, 10)
				ic_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				ic_dot.color = pk.bar
				ic_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
				rh.add_child(ic_dot)
			var nlbl := _label(String(eit.get("name", eid)), 15, Color("#202634"), false)
			nlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nlbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rh.add_child(nlbl)
			var qlbl := _label("x%d  " % eqty, 14, Color("#4a566c"), false)
			qlbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rh.add_child(qlbl)
			var on_sel := func():
				arr.modulate.a = 1.0
				select_item.call(eid, eit, eqty)
			rb.mouse_entered.connect(on_sel)
			rb.mouse_exited.connect(func(): arr.modulate.a = 1.0 if rb.has_focus() else 0.0)
			rb.focus_entered.connect(on_sel)
			rb.focus_exited.connect(func(): arr.modulate.a = 0.0)
			rb.pressed.connect(func():
				Sfx.play("click")
				select_item.call(eid, eit, eqty))
			list_v.add_child(rb)
			if first_row == null:
				first_row = rb
		select_item.call(pocket_items[0].id, pocket_items[0].it, pocket_items[0].qty)
		if first_row:
			first_row.grab_focus.call_deferred()


## Stylized Luxury Obsidian & Metallic-Tier Trainer Card with Legendary Title, Party Strip, and 8-Slot Badge Case.
func _trainer_card_menu() -> void:
	_trophy_check()
	busy = true
	var root := Control.new()
	root.set_meta("box", true)
	root.set_meta("save_on_esc", true)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)

	var nb := gs.badges.size()
	var is_champ := bool(gs.flags.get("champion_beaten", false) or gs.flags.get("champion", false) or gs.flags.get("postgame", false))
	var tier_name := "MASTER CARD ★" if is_champ else ("GOLD CARD" if nb >= 8 else ("SILVER CARD" if nb >= 4 else "AMBER TRAINER CARD"))
	var card_border := Color("#ffd86b") if is_champ else (Color("#f0be4a") if nb >= 8 else (Color("#c8d8ec") if nb >= 4 else Color("#d69a4a")))
	var card_rim := Color(0.18, 0.14, 0.06, 0.98) if is_champ else (Color(0.15, 0.12, 0.06, 0.98) if nb >= 8 else (Color(0.09, 0.12, 0.17, 0.98) if nb >= 4 else Color(0.08, 0.09, 0.14, 0.98)))

	# Determine highest earned Legendary Title (if any)
	var earned_title := "Primova Champion" if is_champ else "Amber Epoch Trainer"
	var tlist: Array = DB._read("res://data/trophies.json").list
	for t in tlist:
		if String(t.get("category", "")) == "legendary" and gs.trophies.has(t.id):
			earned_title = String(t.title)

	# Deep Obsidian Backdrop with subtle metallic sheen
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.032, 0.04, 0.068, 0.97)
	root.add_child(bg)
	for sy in range(0, 720, 26):
		var st := ColorRect.new()
		st.position = Vector2(0, sy)
		st.size = Vector2(1280, 10)
		st.color = Color(card_border.r, card_border.g, card_border.b, 0.03)
		st.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(st)

	# Outer Metallic Card Frame
	var card := PanelContainer.new()
	var csb := StyleBoxFlat.new()
	csb.bg_color = card_rim
	csb.border_color = card_border
	csb.set_border_width_all(3)
	csb.set_corner_radius_all(20)
	csb.set_content_margin_all(12)
	csb.shadow_color = Color(0, 0, 0, 0.65)
	csb.shadow_size = 28
	card.add_theme_stylebox_override("panel", csb)
	card.position = Vector2(110, 34)
	card.size = Vector2(1060, 652)
	root.add_child(card)

	# Inner Frosted Glass Surface
	var inner := PanelContainer.new()
	var isb := StyleBoxFlat.new()
	isb.bg_color = Color(0.058, 0.07, 0.112, 0.97)
	isb.border_color = Color(card_border.r, card_border.g, card_border.b, 0.45)
	isb.set_border_width_all(1)
	isb.set_corner_radius_all(14)
	isb.set_content_margin_all(18)
	inner.add_theme_stylebox_override("panel", isb)
	card.add_child(inner)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	inner.add_child(v)

	# Header Row
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	v.add_child(hdr)
	var id_no := posmod(String(gs.player_name + "_" + gs.look).hash(), 65535)
	var hdr_v := VBoxContainer.new()
	hdr_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_v.add_theme_constant_override("separation", 2)
	hdr.add_child(hdr_v)
	hdr_v.add_child(_label("◈  %s   ·   IDNo. %05d" % [tier_name, id_no], 22, card_border))
	hdr_v.add_child(_label("★  TITLE: %s" % earned_title.to_upper(), 12, Color("#69f0ae") if earned_title != "Amber Epoch Trainer" else Color("#9ab4d4"), false))
	_button("🏆 Achievements", hdr, func():
		root.queue_free()
		_achievements_menu())
	_button("Close [Esc]", hdr, func():
		root.queue_free()
		busy = false, true)

	# Middle Row: Sleek Stat Cards on Left + Framed Portrait on Right
	var mid := HBoxContainer.new()
	mid.add_theme_constant_override("separation", 18)
	v.add_child(mid)
	var stats_v := VBoxContainer.new()
	stats_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_v.add_theme_constant_override("separation", 7)
	mid.add_child(stats_v)
	var secs := int(gs.play_seconds)
	var caught := gs.dex.values().filter(func(x): return x == "caught").size()
	var tot_trophies: int = tlist.size()
	var stat_rows := [
		["TRAINER", gs.player_name, Color("#ffe082")],
		["MONEY", "₽ %d" % gs.money, Color("#69f0ae")],
		["POKéDEX", "%d Caught  ·  %d Seen  ·  %d Fusions" % [caught, gs.dex.size(), gs.fusion_dex.size()], Color("#80d8ff")],
		["PLAY TIME", "%d:%02d  ·  Level Cap Lv.%d" % [secs / 3600, (secs / 60) % 60, gs.level_cap()], Color("#dce6f6")],
		["ACHIEVEMENTS", "%d / %d Unlocked  ·  Strata Tower Best: Floor %d" % [gs.trophies.size(), tot_trophies, _tower_best()], Color("#ffd54f")],
	]
	for sr in stat_rows:
		var rp := PanelContainer.new()
		var rsb := StyleBoxFlat.new()
		rsb.bg_color = Color(0.09, 0.11, 0.175, 0.96)
		rsb.border_color = Color("#2c3852")
		rsb.set_border_width_all(1)
		rsb.border_width_left = 4
		rsb.set_corner_radius_all(8)
		rsb.content_margin_left = 12
		rsb.content_margin_right = 12
		rsb.content_margin_top = 6
		rsb.content_margin_bottom = 6
		rp.add_theme_stylebox_override("panel", rsb)
		stats_v.add_child(rp)
		var rh := HBoxContainer.new()
		rp.add_child(rh)
		var kl := _label(sr[0], 12, Color("#8aa4c4"), false)
		kl.custom_minimum_size = Vector2(138, 0)
		rh.add_child(kl)
		var vl := _label(sr[1], 14, sr[2], false)
		vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rh.add_child(vl)

	var pframe := PanelContainer.new()
	var pfsb := StyleBoxFlat.new()
	pfsb.bg_color = Color(0.085, 0.105, 0.165, 0.98)
	pfsb.border_color = card_border
	pfsb.set_border_width_all(2)
	pfsb.set_corner_radius_all(14)
	pfsb.set_content_margin_all(10)
	pframe.add_theme_stylebox_override("panel", pfsb)
	pframe.custom_minimum_size = Vector2(196, 200)
	mid.add_child(pframe)
	var pt := TextureRect.new()
	pt.texture = Data.portrait_tex(gs.look)
	pt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pt.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pframe.add_child(pt)

	# Current Party Strip with HP Micro-Bars
	var pstrip := HBoxContainer.new()
	pstrip.add_theme_constant_override("separation", 8)
	v.add_child(pstrip)
	pstrip.add_child(_label("PARTY", 12, Color("#8aa4c4"), false))
	for i in 6:
		var slot := PanelContainer.new()
		var ssb := StyleBoxFlat.new()
		ssb.bg_color = Color(0.09, 0.11, 0.175, 0.96) if i < gs.team.size() else Color(0.055, 0.068, 0.105, 0.8)
		ssb.border_color = card_border if (i == 0 and i < gs.team.size()) else Color("#2e3c56")
		ssb.set_border_width_all(2 if (i == 0 and i < gs.team.size()) else 1)
		ssb.set_corner_radius_all(9)
		ssb.set_content_margin_all(5)
		slot.add_theme_stylebox_override("panel", ssb)
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.custom_minimum_size = Vector2(0, 62)
		pstrip.add_child(slot)
		if i < gs.team.size():
			var tc: Critter = gs.team[i]
			var sh := HBoxContainer.new()
			sh.add_theme_constant_override("separation", 5)
			slot.add_child(sh)
			var ti := TextureRect.new()
			ti.texture = _frame_tex(Data.sprite_key(tc), Data.variant_of(tc))
			ti.custom_minimum_size = Vector2(44, 44)
			ti.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ti.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ti.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sh.add_child(ti)
			var sv := VBoxContainer.new()
			sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sv.alignment = BoxContainer.ALIGNMENT_CENTER
			sv.add_theme_constant_override("separation", 2)
			sh.add_child(sv)
			sv.add_child(_label(tc.display_name().left(9), 11, Color("#ffe082") if tc.shiny else Color("#eef4ff"), false))
			sv.add_child(_label("Lv.%d" % tc.level, 10, Color("#8ec4e8"), false))
			var hf := float(tc.cur_hp) / float(maxi(1, tc.hp))
			sv.add_child(_bar(hf, Color("#4ce088") if hf > 0.5 else (Color("#f0c038") if hf > 0.22 else Color("#ff5c5c")), 4))
		else:
			var el := _label("—", 13, Color("#4c5a74"), false)
			el.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			el.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			slot.add_child(el)

	# 8-Slot Primova Badge Case
	v.add_child(_label("PRIMOVA BADGE CASE   (%d / 8)" % nb, 13, card_border, false))
	var bgrid := GridContainer.new()
	bgrid.columns = 4
	bgrid.add_theme_constant_override("h_separation", 10)
	bgrid.add_theme_constant_override("v_separation", 10)
	v.add_child(bgrid)
	var all_badges := [
		["Sprout Badge", "Ezra · Grass", Color("#44b45c"), "🌿"],
		["Ember Badge", "Bram · Fire", Color("#e05a32"), "🔥"],
		["Lantern Badge", "Lys · Ghost", Color("#8a54c8"), "🕯"],
		["Turbine Badge", "Tobi · Electric", Color("#e2b422"), "⚡"],
		["Dynasty Badge", "Mika · Rock", Color("#b48244"), "⛰"],
		["Wyrm Badge", "Odessa · Dragon", Color("#5c68d8"), "🐉"],
		["Tide Badge", "Juno · Water", Color("#2e92d4"), "🌊"],
		["Summit Badge", "Rook · Fighting", Color("#60b8c8"), "❄"],
	]
	for bdef in all_badges:
		var earned: bool = String(bdef[0]) in gs.badges
		var bcol: Color = bdef[2]
		var bp := PanelContainer.new()
		var bsb := StyleBoxFlat.new()
		bsb.bg_color = bcol.darkened(0.45) if earned else Color(0.075, 0.09, 0.14, 0.9)
		bsb.border_color = Color("#ffe878") if earned else Color("#28344c")
		bsb.set_border_width_all(2 if earned else 1)
		bsb.set_corner_radius_all(10)
		bsb.set_content_margin_all(8)
		bp.add_theme_stylebox_override("panel", bsb)
		bp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bp.custom_minimum_size = Vector2(210, 68)
		bgrid.add_child(bp)
		var bh := HBoxContainer.new()
		bh.add_theme_constant_override("separation", 10)
		bp.add_child(bh)
		var em := _label(bdef[3] if earned else "◇", 24, Color.WHITE if earned else Color("#4c5a74"), false)
		em.custom_minimum_size = Vector2(36, 0)
		em.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bh.add_child(em)
		var bv := VBoxContainer.new()
		bv.alignment = BoxContainer.ALIGNMENT_CENTER
		bh.add_child(bv)
		bv.add_child(_label(bdef[0] if earned else "Locked Badge", 13, Color("#fff6d6") if earned else Color("#7c8ca8"), false))
		bv.add_child(_label(bdef[1], 11, bcol.lightened(0.35) if earned else Color("#52607a"), false))


## Records: trophies (data/trophies.json) and every owned critter's career, sortable.
func _records_menu(sort_key := "kos") -> void:
	var T: Array = DB._read("res://data/trophies.json").list
	_modal(func(v: VBoxContainer, m: Control):
		var hdr := HBoxContainer.new()
		v.add_child(hdr)
		var ttl := _label("Trainer Records  ·  Trophies %d / %d" % [gs.trophies.size(), T.size()], 24, Color("#ffcf3f"))
		ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hdr.add_child(ttl)
		_button("Close [Esc]", hdr, func():
			m.queue_free()
			busy = false)
		var tsc := ScrollContainer.new()
		tsc.custom_minimum_size = Vector2(1040, 210)
		tsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		v.add_child(tsc)
		var g := GridContainer.new()
		g.columns = 4
		g.add_theme_constant_override("h_separation", 8)
		g.add_theme_constant_override("v_separation", 8)
		tsc.add_child(g)
		for t in T:
			var got: bool = gs.trophies.has(t.id)
			var pc := _panel(Color(0.14, 0.12, 0.08, 0.96) if got else Color(0.08, 0.09, 0.12, 0.85), Color("#ffd54f") if got else Color(0.24, 0.26, 0.32))
			pc.custom_minimum_size = Vector2(250, 64)
			g.add_child(pc)
			var cv := VBoxContainer.new()
			pc.add_child(cv)
			cv.add_child(_label(("★ " if got else "· ") + String(t.title), 14, Color("#ffd54f") if got else Color(0.55, 0.58, 0.65), false))
			var dl := _label("%s  (%d / %d)" % [t.desc, mini(gs.trophy_stat(t.stat, _tower_best()), int(t.need)), int(t.need)], 11, Color(0.84, 0.87, 0.92) if got else Color(0.5, 0.53, 0.6), false)
			dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			dl.custom_minimum_size = Vector2(230, 0)
			cv.add_child(dl)
		var sr := HBoxContainer.new()
		v.add_child(sr)
		sr.add_child(_label("Your Pokémon, by:", 14, Color("#80deea"), false))
		for k in [["kos", "K.O.s"], ["battles", "Battles"], ["ko_rate", "K.O.s per battle"], ["win_rate", "Win rate"]]:
			var b := _button(k[1], sr, func():
				m.queue_free()
				_records_menu(k[0]))
			b.modulate = Color("#ffd54f") if k[0] == sort_key else Color.WHITE
		var metric := func(c: Critter) -> float:
			var bt := float(maxi(1, int(c.feats.get("battles", 0))))
			match sort_key:
				"battles": return float(c.feats.get("battles", 0))
				"ko_rate": return float(c.feats.get("kos", 0)) / bt
				"win_rate": return float(c.feats.get("wins", 0)) / bt
			return float(c.feats.get("kos", 0))
		var owned: Array = (gs.team + gs.box).filter(func(c): return int(c.feats.get("battles", 0)) > 0)
		owned.sort_custom(func(a, b): return metric.call(a) > metric.call(b))
		var sc := ScrollContainer.new()
		sc.custom_minimum_size = Vector2(1040, 230)
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		v.add_child(sc)
		var rows := VBoxContainer.new()
		sc.add_child(rows)
		if owned.is_empty():
			rows.add_child(_label("No battles fought yet.", 14, Color("#9aa0cf"), false))
		for i in owned.size():
			var c: Critter = owned[i]
			var fe: Dictionary = c.feats
			var bt := maxi(1, int(fe.get("battles", 0)))
			rows.add_child(_label("#%d  %s Lv%d%s   ·   %d battles · %d K.O.s (%.2f each) · %d%% wins · %d clashes won · %d perfect braces" % [i + 1, c.display_name(), c.level,
				("  [%s]" % Rpg.ITEMS[c.held].name) if c.held != "" and Rpg.ITEMS.has(c.held) else "", int(fe.get("battles", 0)), int(fe.get("kos", 0)), float(fe.get("kos", 0)) / bt,
				int(round(100.0 * float(fe.get("wins", 0)) / bt)), int(fe.get("beam_wins", 0)), int(fe.get("parries", 0))], 13, Color.WHITE, false))
		var bh := HBoxContainer.new()
		v.add_child(bh)
		if gs.options.get("one_life", false):
			_button("Memorial (%d)" % gs.memorial.size(), bh, func():
				m.queue_free()
				_memorial_menu(false))
		_button("Back", bh, func():
			m.queue_free()
			busy = false, true))


func _dex_menu() -> void:
	var all_defs: Array = []
	for d in DB.DEFS.values():
		if not d.get("token", false):
			all_defs.append(d)
	var total := all_defs.size()
	var seen := gs.dex.size()
	var caught := gs.dex.values().filter(func(x): return x == "caught").size()
	busy = true
	var root := Control.new()
	root.set_meta("box", true)
	root.set_meta("save_on_esc", true)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)

	# Iconic Classic Crimson Red Pokédex Hardware Shell
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("#c82626")
	root.add_child(bg)

	# Top Pokédex Hardware Header with Glowing Blue Lens + R/Y/G LEDs
	var topbar := PanelContainer.new()
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color("#a01818")
	tsb.border_color = Color("#6e0e0e")
	tsb.border_width_bottom = 4
	tsb.content_margin_left = 20
	tsb.content_margin_right = 20
	tsb.content_margin_top = 8
	tsb.content_margin_bottom = 8
	topbar.add_theme_stylebox_override("panel", tsb)
	topbar.position = Vector2(0, 0)
	topbar.size = Vector2(1280, 68)
	root.add_child(topbar)
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	topbar.add_child(hdr)
	var lens := PanelContainer.new()
	var lsb := StyleBoxFlat.new()
	lsb.bg_color = Color("#38c4ff")
	lsb.border_color = Color("#ffffff")
	lsb.set_border_width_all(4)
	lsb.set_corner_radius_all(24)
	lens.add_theme_stylebox_override("panel", lsb)
	lens.custom_minimum_size = Vector2(46, 46)
	lens.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr.add_child(lens)
	for lc in [Color("#ff5252"), Color("#ffd740"), Color("#69f0ae")]:
		var led := PanelContainer.new()
		var ledsb := StyleBoxFlat.new()
		ledsb.bg_color = lc
		ledsb.border_color = Color("#4a1010")
		ledsb.set_border_width_all(2)
		ledsb.set_corner_radius_all(8)
		led.add_theme_stylebox_override("panel", ledsb)
		led.custom_minimum_size = Vector2(16, 16)
		led.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hdr.add_child(led)
	var ttl := _label("  POKéDEX  ·  Seen %d / %d  ·  Caught %d / %d" % [seen, total, caught, total], 22, Color.WHITE)
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(ttl)
	_button("Close [Esc]", hdr, func():
		root.queue_free()
		busy = false)

	# Recessed Pokédex LCD Frame
	var lcd := PanelContainer.new()
	var lcdsb := StyleBoxFlat.new()
	lcdsb.bg_color = Color("#f6f5ed")
	lcdsb.border_color = Color("#2c3442")
	lcdsb.set_border_width_all(5)
	lcdsb.set_corner_radius_all(14)
	lcdsb.set_content_margin_all(14)
	lcd.add_theme_stylebox_override("panel", lcdsb)
	lcd.position = Vector2(24, 82)
	lcd.size = Vector2(1232, 616)
	root.add_child(lcd)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	lcd.add_child(v)

	# Top LCD Entry Inspector
	var detail := PanelContainer.new()
	var detsb := StyleBoxFlat.new()
	detsb.bg_color = Color("#ffffff")
	detsb.border_color = Color("#c8d0dc")
	detsb.set_border_width_all(2)
	detsb.set_corner_radius_all(10)
	detsb.set_content_margin_all(12)
	detail.add_theme_stylebox_override("panel", detsb)
	detail.custom_minimum_size = Vector2(0, 148)
	v.add_child(detail)
	var dh := HBoxContainer.new()
	dh.add_theme_constant_override("separation", 16)
	detail.add_child(dh)
	var sbay := PanelContainer.new()
	var sbsb := StyleBoxFlat.new()
	sbsb.bg_color = Color("#dceef8")
	sbsb.border_color = Color("#7ca8cc")
	sbsb.set_border_width_all(2)
	sbsb.set_corner_radius_all(10)
	sbay.add_theme_stylebox_override("panel", sbsb)
	sbay.custom_minimum_size = Vector2(112, 112)
	dh.add_child(sbay)
	var dspr := TextureRect.new()
	dspr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dspr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dspr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sbay.add_child(dspr)
	var dv := VBoxContainer.new()
	dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dv.add_theme_constant_override("separation", 4)
	dh.add_child(dv)
	var dtitle := _label("Select or hover any discovered Pokémon to read its Pokédex entry.", 18, Color("#c02626"), false)
	var dmeta := _label("Height, Weight, Types, Ability, Signature Move & Habitat", 13, Color("#3a5270"), false)
	var ddesc := _label("", 13, Color("#243040"), false)
	ddesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(dtitle)
	dv.add_child(dmeta)
	dv.add_child(ddesc)
	var show_entry := func(num: int, d: Dictionary, st: String):
		if st == "":
			dspr.texture = null
			dtitle.text = "No.%03d   ?????" % num
			dmeta.text = "Not yet encountered."
			ddesc.text = ""
			return
		dspr.texture = _frame_tex(d.id, "")
		dspr.modulate = Color.WHITE if st == "caught" else Color(0.18, 0.22, 0.30, 1)
		var tstr := " / ".join(d.get("types", [d.type]))
		var h_m := float(d.get("height", 1.0))
		var w_kg := float(d.get("weight", 50.0))
		var total_in := int(round(h_m * 39.3701))
		var h_ft := total_in / 12
		var h_in := total_in % 12
		var w_lbs := w_kg * 2.20462
		var cat := String(d.get("category", ""))
		dtitle.text = "No.%03d   %s   —   %s   [%s]" % [num, d.name, cat, tstr]
		var tr_name := String(DB.COMBAT.get("traits", {}).get(String(d.get("trait", "")), {}).get("name", String(d.get("trait", ""))))
		var htr_id := String(d.get("hidden_trait", ""))
		var htr_name := String(DB.COMBAT.get("traits", {}).get(htr_id, {}).get("name", htr_id))
		var sig_name := String(DB.MOVES.get(String(d.get("signature", "")), {}).get("name", ""))
		var hab := String(d.get("habitat", "Primova"))
		var bs_d: Dictionary = d.get("base_stats", {})
		var bs_txt := "Base: HP %d / Atk %d / Def %d / SpA %d / SpD %d / Spe %d" % [int(bs_d.get("hp", 70)), int(bs_d.get("atk", 70)), int(bs_d.get("def", 70)), int(bs_d.get("spa", 70)), int(bs_d.get("spd", 70)), int(bs_d.get("spe", 70))] if not bs_d.is_empty() else ("ATK %d / HP %d" % [int(d.atk), int(d.hp)])
		dmeta.text = "HT: %.1f m (%d'%02d\")  ·  WT: %.1f kg (%.1f lbs)  ·  %s\nAbility: %s%s%s  ·  Habitat: %s" % [h_m, h_ft, h_in, w_kg, w_lbs, bs_txt, tr_name, " · ★ Hidden: " + htr_name if htr_name != "" else "", " · Sig: " + sig_name if sig_name != "" else "", hab]
		Sfx.play("cry_" + String(d.id), -4.0, 0.0)
		var body_txt := String(d.get("dex", "")) if st == "caught" else "Seen in battle. Catch to unlock full Pokédex research."
		for ev in d.get("evolutions", []):
			if ev.has("hint"):
				body_txt += "  |  " + String(ev.hint)
		var lg: Dictionary = gs.dex_log.get(d.id, {})
		if not lg.is_empty():
			body_txt += "  |  Record: %dW/%dB, %d KOs" % [int(lg.get("wins", 0)), int(lg.get("battles", 0)), int(lg.get("kos", 0))]
		ddesc.text = body_txt

	# Bottom LCD Species Grid
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = 12
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	sc.add_child(grid)
	var idx := 0
	for d in all_defs:
		idx += 1
		var st: String = gs.dex.get(d.id, "")
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(90, 78)
		btn.focus_mode = Control.FOCUS_NONE
		var bsb := StyleBoxFlat.new()
		bsb.bg_color = Color("#ffffff") if st == "caught" else (Color("#e8ecf2") if st == "seen" else Color("#dfe3ea"))
		bsb.border_color = Color("#d84848") if st == "caught" else Color("#b8c2d0")
		bsb.set_border_width_all(2 if st == "caught" else 1)
		bsb.set_corner_radius_all(8)
		var bsh := bsb.duplicate() as StyleBoxFlat
		bsh.bg_color = Color("#e0f2ff")
		bsh.border_color = Color("#2878c8")
		bsh.set_border_width_all(2)
		btn.add_theme_stylebox_override("normal", bsb)
		btn.add_theme_stylebox_override("hover", bsh)
		btn.add_theme_stylebox_override("pressed", bsh)
		var cv := VBoxContainer.new()
		cv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.add_theme_constant_override("separation", 1)
		btn.add_child(cv)
		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(54, 52)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.texture = _frame_tex(d.id, "")
		tr.modulate = Color.WHITE if st == "caught" else (Color(0.22, 0.26, 0.34, 0.85) if st == "seen" else Color(0.12, 0.14, 0.20, 0.22))
		cv.add_child(tr)
		var nl := _label(("#%03d ◉" % idx) if st == "caught" else "#%03d" % idx, 10, Color("#c02626") if st == "caught" else Color("#5c687a"), false)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(nl)
		var n_cap := idx
		var d_cap: Dictionary = d
		var st_cap := st
		btn.mouse_entered.connect(func(): show_entry.call(n_cap, d_cap, st_cap))
		btn.pressed.connect(func(): show_entry.call(n_cap, d_cap, st_cap))
		btn.tooltip_text = ("No.%03d %s · %.1fm · %.1fkg" % [n_cap, d.name, float(d.get("height", 1.0)), float(d.get("weight", 50.0))]) if st != "" else "No.%03d ???" % n_cap
		grid.add_child(btn)


## Time-of-day tint for an arena; indoor arenas are always lit.
func _tint_for(ar: Dictionary) -> String:
	if ar.get("indoor", false):
		return "#ffffff"
	return String(ARENAS.time_tint[gs.time_of_day()])



## Reusable TM teaching modal: pick a party Pokémon and teach the TM move (or replace one of its 4 moves).
func _use_tm(tm_id: String) -> void:
	var it: Dictionary = Rpg.ITEMS.get(tm_id, {})
	var mv_id := String(it.get("move", ""))
	if mv_id == "" or not DB.MOVES.has(mv_id):
		busy = false
		return
	var mvd: Dictionary = DB.MOVES[mv_id]
	busy = true
	_modal(func(v: VBoxContainer, m: Control):
		var hdr := HBoxContainer.new()
		v.add_child(hdr)
		var ttl := _label("%s  —  Teach %s (%s)" % [it.name, mvd.name, mvd.get("type", "Normal")], 20, Color("#ffcf3f"))
		ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hdr.add_child(ttl)
		_button("Back [Esc]", hdr, func():
			m.queue_free()
			busy = false)
		v.add_child(_label("Reusable TM! Choose a party Pokémon to learn %s:" % mvd.name, 13, Color("#c8d6ec"), false))
		for c in gs.team:
			var already: bool = mv_id in c.moves
			var b := _button("%s Lv.%d  (%s)%s" % [c.display_name(), c.level, "/".join(c.types), "  — Already knows it" if already else ""], v, func():
				if already:
					toast("%s already knows %s!" % [c.display_name(), mvd.name])
					return
				if c.moves.size() < 4:
					c.moves.append(mv_id)
					Sfx.play("buff")
					gs.save()
					m.queue_free()
					busy = false
					toast("%s learned %s!" % [c.display_name(), mvd.name])
				else:
					m.queue_free()
					_modal(func(v2: VBoxContainer, m2: Control):
						v2.add_child(_label("Replace which move on %s with %s?" % [c.display_name(), mvd.name], 18, Color("#ffcf3f")))
						for mi in c.moves.size():
							var old_id := String(c.moves[mi])
							var old_name := String(DB.MOVES.get(old_id, {}).get("name", old_id))
							var mi_cap: int = mi
							_button("Replace %s  →  %s" % [old_name, mvd.name], v2, func():
								c.moves[mi_cap] = mv_id
								Sfx.play("buff")
								gs.save()
								m2.queue_free()
								busy = false
								toast("%s forgot %s and learned %s!" % [c.display_name(), old_name, mvd.name]))
						_button("Cancel", v2, func():
							m2.queue_free()
							busy = false)))
			b.disabled = already)


## Use a bag item outside battle: tonics and revives pick a critter, musk starts a repel, the rope goes back to the last heal.
func _use_item(id: String) -> void:
	var it: Dictionary = Rpg.ITEMS[id]
	match String(it.kind):
		"tm":
			_use_tm(id)
		"fusion":
			_fusion_lab_menu(bool(it.get("super", false)))
		"reverse":
			_fusion_lab_menu(false, "reverse")
		"radar":
			_use_poke_radar()
		"bike":
			gs.bike_on = not gs.bike_on
			Sfx.play("click")
			toast("Acro Bike %s! (2.2x speed)" % ("ON" if gs.bike_on else "OFF"))
		"dive":
			_deep_sea_dive()
		"key":
			if id in ["old_rod", "good_rod", "super_rod"]:
				if world != null:
					var front: Vector2i = world.player + world._dir_vec(world.facing)
					if world.is_water(front):
						_on_fish(front)
					else:
						toast("Face a body of water to cast your %s!" % it.name)
				else:
					toast("Use the %s outdoors facing water!" % it.name)
			elif id == "skyreed_whistle":
				_fast_travel()
			elif id == "critterdex":
				_dex_menu()
		"repel":
			if gs.take(id):
				gs.repel_steps = int(it.steps)
				toast("%s: weaker wild Pokémon keep away for %d steps." % [it.name, int(it.steps)])
		"escape":
			if world and world.M.get("outdoor", true) == false and String(world.M.id) == String(gs.heal_point[0]):
				toast("You're already here.")
				return
			if gs.take(id):
				Sfx.play("toast")
				enter_map(String(gs.heal_point[0]), Vector2i(int(gs.heal_point[1]), int(gs.heal_point[2])), "down")
		"evo", "hold":
			# evolution items (incl. the Link Cord for trade evolutions) are used at once; hold items are given to a critter
			busy = true
			_modal(func(v: VBoxContainer, m: Control):
				v.add_child(_label(("Use %s on..." if it.kind == "evo" else "Give %s to...") % it.name, 22, Color("#ffcf3f")))
				for c in gs.team:
					var ev := Rpg.evolution_ready(c, {"item": id, "time": "night" if gs.is_night() else "day"}) if it.kind == "evo" else {}
					var note := ""
					if it.kind == "evo":
						note = "  - able!" if not ev.is_empty() else "  - no effect"
					elif c.held != "":
						note = "  (holding %s)" % Rpg.ITEMS.get(c.held, {"name": c.held}).name
					var b := _button("%s  Lv%d%s" % [c.display_name(), c.level, note], v, func():
						m.queue_free()
						if it.kind == "evo":
							if gs.take(id):
								if not await evolve_scene(c, String(ev.to)):
									gs.give(id, 1)   # cancelled: the item isn't wasted
							busy = false
						else:
							busy = false
							if gs.take(id):
								if c.held != "":
									gs.give(c.held, 1)
								c.held = id
								Sfx.play("toast")
								toast("%s is now holding the %s." % [c.display_name(), it.name]))
					b.disabled = it.kind == "evo" and ev.is_empty()
				_button("Back", v, func():
					m.queue_free()
					busy = false, true))
		"candy":
			busy = true
			_modal(func(v: VBoxContainer, m: Control):
				v.add_child(_label("Give %s to..." % it.name, 22, Color("#ffcf3f")))
				for c in gs.team:
					var ok: bool = c.level < 100
					var b := _button("%s  Lv%d" % [c.display_name(), c.level], v, func():
						if gs.take(id):
							var before_hp: int = c.hp
							c.level = mini(100, c.level + 1)
							Rpg.recompute(c)
							c.cur_hp = mini(c.hp, c.cur_hp + maxi(1, c.hp - before_hp))
							Sfx.play("buff")
							toast("%s grew to Lv%d!" % [c.display_name(), c.level])
						m.queue_free()
						busy = false)
					b.disabled = not ok
				_button("Back", v, func():
					m.queue_free()
					busy = false, true))
		"heal", "revive":
			busy = true
			_modal(func(v: VBoxContainer, m: Control):
				v.add_child(_label("Use %s on..." % it.name, 22, Color("#ffcf3f")))
				for c in gs.team:
					var fainted: bool = c.cur_hp <= 0
					var ok: bool = (it.kind == "revive" and fainted) or (it.kind == "heal" and not fainted and c.cur_hp < c.hp)
					var b := _button("%s  Lv%d  %d/%d HP" % [c.display_name(), c.level, maxi(0, c.cur_hp), c.hp], v, func():
						if gs.take(id):
							if it.kind == "revive":
								c.cur_hp = maxi(1, int(c.hp * float(it.share)))
							else:
								c.cur_hp = mini(c.hp, c.cur_hp + int(it.hp))
							Sfx.play("buff")
							toast("%s: %d/%d HP" % [c.display_name(), c.cur_hp, c.hp])
						m.queue_free()
						busy = false)
					b.disabled = not ok
				_button("Back", v, func():
					m.queue_free()
					busy = false, true))


# ------------------------------------------------------------------ Infinite Fusion Lab (DNA Splicers)

var _fuse_head: Critter = null
var _fuse_body: Critter = null
var _fuse_abil_i := 0


## Interactive Pokemon Infinite Fusion Lab: Fuse (Head + Body), DNA Reverser (swap Head/Body), or Unfuse.
func _fusion_lab_menu(super_splicer := false, mode := "fuse", note := "") -> void:
	Fusion.ensure()
	busy = true
	if not gs.flags.get("got_starter_splicers", false):
		gs.flags["got_starter_splicers"] = true
		gs.give("dna_splicers", 3)
		gs.give("dna_reverser", 1)
		note = "Received Starter DNA Splicer Kit (3x DNA Splicers, 1x DNA Reverser)!"
	var all_mons: Array = gs.team + gs.box
	var unfused := all_mons.filter(func(c): return not c.is_fused())
	var fused_list := all_mons.filter(func(c): return c.is_fused())
	if _fuse_head == null or not (_fuse_head in unfused):
		_fuse_head = unfused[0] if unfused.size() > 0 else null
	if _fuse_body == null or not (_fuse_body in unfused) or _fuse_body == _fuse_head:
		_fuse_body = null
		for c in unfused:
			if c != _fuse_head:
				_fuse_body = c
				break
	_modal(func(v: VBoxContainer, m: Control):
		var reopen := func(sup := super_splicer, md := mode, msg := ""):
			m.queue_free()
			_fusion_lab_menu(sup, md, msg)
		var hdr := HBoxContainer.new()
		v.add_child(hdr)
		var splicer_id := "super_splicers" if super_splicer else "dna_splicers"
		var n_spl := int(gs.bag.get(splicer_id, 0))
		var n_rev := int(gs.bag.get("dna_reverser", 0))
		var has_inf_hdr := int(gs.bag.get("infinite_splicers", 0)) > 0
		var spl_txt := "∞" if has_inf_hdr else str(int(gs.bag.get("dna_splicers", 0)) + int(gs.bag.get("super_splicers", 0)))
		var ttl := _label("DNA Fusion Lab · Splicers: %s · Reversers: %d · Fusions Logged: %d" % [
			spl_txt, n_rev, gs.fusion_dex.size()], 18, Color("#ffcf3f"))
		ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hdr.add_child(ttl)
		_button("Close", hdr, func():
			m.queue_free()
			busy = false)
		var tabs := HBoxContainer.new()
		tabs.add_theme_constant_override("separation", 8)
		v.add_child(tabs)
		_button("Fuse (DNA Splicers: %d)" % int(gs.bag.get("dna_splicers", 0)), tabs, func(): reopen.call(false, "fuse", ""))
		_button("Super/Inf (%d)" % (int(gs.bag.get("super_splicers", 0)) + int(gs.bag.get("infinite_splicers", 0))), tabs, func(): reopen.call(true, "fuse", ""))
		_button("Triple Fusion", tabs, func(): reopen.call(true, "triple", ""))
		_button("Reverse / Unfuse (%d)" % fused_list.size(), tabs, func(): reopen.call(false, "reverse", ""))
		if note != "":
			v.add_child(_label(note, 13, Color("#80deea"), false))
		if mode == "triple":
			var recs := Fusion.triple_recipes(all_mons)
			var sc_t := ScrollContainer.new()
			sc_t.custom_minimum_size = Vector2(760, 340)
			v.add_child(sc_t)
			var tl := VBoxContainer.new()
			tl.add_theme_constant_override("separation", 8)
			sc_t.add_child(tl)
			for rec in recs:
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 10)
				tl.add_child(row)
				var ic := TextureRect.new()
				ic.texture = _frame_tex(String(rec.id), "")
				ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				ic.custom_minimum_size = Vector2(60, 60)
				row.add_child(ic)
				var req_names: Array = []
				for sid in rec.need:
					req_names.append(String(DB.DEFS.get(String(sid), {"name": sid}).name))
				var inf := _label("%s  ·  Needs: %s" % [String(rec.name), " + ".join(req_names)], 13, Color("#ffe680") if rec.ready else Color("#b8bfe0"), false)
				inf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.add_child(inf)
				var tb := _button("TRIPLE FUSE!", row, func():
					var has_inf := int(gs.bag.get("infinite_splicers", 0)) > 0
					var used_item := ""
					if not has_inf:
						if gs.take("dna_splicers"):
							used_item = "dna_splicers"
						elif gs.take("super_splicers"):
							used_item = "super_splicers"
						else:
							reopen.call(true, "triple", "Need DNA Splicers or Infinite Splicers!")
							return
					var tf := Fusion.triple_fuse(String(rec.id), rec.matches)
					if tf == null:
						if used_item != "":
							gs.give(used_item, 1)
						return
					for pm in rec.matches:
						gs.team.erase(pm)
						gs.box.erase(pm)
					gs.add_critter(tf)
					gs.fusion_dex[tf.id] = true
					Sfx.play("evolve")
					gs.save()
					reopen.call(true, "triple", "TRIPLE FUSION COMPLETE: %s joined your party!" % tf.name))
				tb.disabled = not bool(rec.ready)
		elif mode == "reverse":
			if fused_list.is_empty():
				v.add_child(_label("You don't have any fused Pokémon yet. Fuse two in the Fuse tab!", 14, Color("#c0c6e8"), false))
			else:
				var sc := ScrollContainer.new()
				sc.custom_minimum_size = Vector2(760, 340)
				v.add_child(sc)
				var list := VBoxContainer.new()
				list.add_theme_constant_override("separation", 8)
				sc.add_child(list)
				for fc in fused_list:
					var row := HBoxContainer.new()
					row.add_theme_constant_override("separation", 10)
					list.add_child(row)
					var ic := TextureRect.new()
					ic.texture = _frame_tex(Data.sprite_key(fc), Data.variant_of(fc))
					ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
					ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					ic.custom_minimum_size = Vector2(56, 56)
					row.add_child(ic)
					var hnm := String(DB.DEFS[fc.fusion_head].name)
					var bnm := String(DB.DEFS[fc.fusion_body].name)
					var inf := _label("%s  Lv%d  (%s Head + %s Body) · %s · HP %d / ATK %d" % [
						fc.display_name(), fc.level, hnm, bnm, "/".join(fc.types), fc.hp, fc.atk], 13, Color.WHITE, false)
					inf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					row.add_child(inf)
					var rb := _button("Reverse [DNA Reverser]", row, func():
						if not gs.take("dna_reverser"):
							reopen.call(false, "reverse", "Need a DNA Reverser (sold at Trading Post).")
							return
						Fusion.reverse(fc)
						gs.fusion_dex[fc.fusion_key()] = true
						Sfx.play("buff")
						gs.save()
						reopen.call(false, "reverse", "Reversed into %s (%s)!" % [fc.name, "/".join(fc.types)]))
					rb.disabled = n_rev <= 0
					_button("Pick Sprite", row, func():
						var n_alts := maxi(2, Data.fusion_alt_count(fc.fusion_head, fc.fusion_body))
						_modal(func(sv: VBoxContainer, sm: Control):
							sm.set_meta("esc_close", func(): sm.queue_free())
							sv.add_child(_label("Choose Main Sprite for %s" % fc.display_name(), 22, Color("#ffcf3f")))
							sv.add_child(_label("Pick between custom art, themed reference alts, or live auto-splice (Infinite Fusion 2 style).", 13, Color("#c8cee8"), false))
							var sh := HBoxContainer.new()
							sh.alignment = BoxContainer.ALIGNMENT_CENTER
							sh.add_theme_constant_override("separation", 14)
							sv.add_child(sh)
							for ai in n_alts:
								var is_cur: bool = fc.sprite_alt == ai
								var card := _panel(Color(0.08, 0.085, 0.16, 0.96), Color("#ffd86b") if is_cur else Color("#4a527a"))
								card.custom_minimum_size = Vector2(150, 195)
								sh.add_child(card)
								var cv := VBoxContainer.new()
								cv.alignment = BoxContainer.ALIGNMENT_CENTER
								cv.add_theme_constant_override("separation", 6)
								card.add_child(cv)
								var key_ai := "%s.%s#%d" % [fc.fusion_head, fc.fusion_body, ai] if ai > 0 else "%s.%s" % [fc.fusion_head, fc.fusion_body]
								var tr := _title_anim(key_ai, "shiny" if fc.shiny else "", Vector2(104, 104))
								cv.add_child(tr)
								var lbl := "Main Custom" if ai == 0 else ("Auto-Splice" if ai == n_alts - 1 else "Reference Alt #%d" % ai)
								var l1 := _label(lbl, 13, Color("#ffe082") if is_cur else Color.WHITE, false)
								l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
								cv.add_child(l1)
								var ai_cap := ai
								_button("ACTIVE" if is_cur else "Use Sprite", cv, func():
									fc.sprite_alt = ai_cap
									Sfx.play("click")
									gs.save()
									sm.queue_free()
									reopen.call(false, "reverse", "Set %s to %s!" % [fc.display_name(), lbl]), is_cur)
							_button("Cancel", sv, func(): sm.queue_free())))
					_button("Unfuse", row, func():
						var parts := Fusion.unfuse(fc)
						if parts.size() != 2:
							return
						var in_team: bool = fc in gs.team
						if in_team:
							var idx := gs.team.find(fc)
							gs.team.remove_at(idx)
							gs.team.insert(idx, parts[0])
							if gs.team.size() < int(Rpg.CAP.party.team_max):
								gs.team.append(parts[1])
							else:
								gs.box.append(parts[1])
						else:
							gs.box.erase(fc)
							gs.box.append(parts[0])
							gs.box.append(parts[1])
						Sfx.play("toast")
						gs.save()
						reopen.call(false, "reverse", "Unfused into %s and %s!" % [parts[0].name, parts[1].name]))
		else:
			if unfused.size() < 2:
				v.add_child(_label("Catch at least 2 unfused creatures to use the DNA Splicers!", 14, Color("#c0c6e8"), false))
			else:
				var cols := HBoxContainer.new()
				cols.add_theme_constant_override("separation", 14)
				v.add_child(cols)
				# Left: HEAD picker
				var hcol := VBoxContainer.new()
				hcol.add_child(_label("HEAD (2/3 HP · Type 1 · Face)", 13, Color("#ffd54f")))
				var hsc := ScrollContainer.new()
				hsc.custom_minimum_size = Vector2(230, 300)
				hcol.add_child(hsc)
				var hlist := VBoxContainer.new()
				hsc.add_child(hlist)
				for c in unfused:
					var hb := _button("%s%s Lv%d (%s)" % ["> " if c == _fuse_head else "", c.display_name(), c.level, "/".join(c.types)], hlist, func():
						if c == _fuse_body:
							_fuse_body = _fuse_head
						_fuse_head = c
						_fuse_abil_i = 0
						reopen.call(super_splicer, "fuse", ""))
					hb.icon = _frame_tex(Data.sprite_key(c), Data.variant_of(c))
				cols.add_child(hcol)
				# Middle: LIVE PREVIEW
				var mid := VBoxContainer.new()
				mid.custom_minimum_size = Vector2(280, 320)
				mid.add_theme_constant_override("separation", 6)
				cols.add_child(mid)
				var prev := Fusion.preview(_fuse_head, _fuse_body, super_splicer)
				if prev.ok:
					var spr := _title_anim("%s.%s" % [prev.head_id, prev.body_id], "shiny" if prev.shiny else "", Vector2(128, 128))
					mid.add_child(spr)
					mid.add_child(_label("%s  Lv%d%s" % [String(prev.name).to_upper(), int(prev.level), " ★" if prev.shiny else ""], 20, Color("#ffe680") if prev.shiny else Color.WHITE))
					var p6 := Fusion.stats6(String(prev.head_id), String(prev.body_id), int(prev.level))
					mid.add_child(_label("Types: %s · HP %d · ATK %d" % ["/".join(prev.types), int(prev.hp), int(prev.atk)], 13, Color("#a8e6cf"), false))
					mid.add_child(_label("DEF %d · SpA %d · SpD %d · SPE %d" % [int(p6.def), int(p6.spa), int(p6.spd), int(p6.spe)], 12, Color("#b8d4ff"), false))
					_button("⇄ Swap Head / Body", mid, func():
						var tmp := _fuse_head
						_fuse_head = _fuse_body
						_fuse_body = tmp
						_fuse_abil_i = 0
						reopen.call(super_splicer, "fuse", ""))
					var abils: Array = prev.abilities
					_fuse_abil_i = clampi(_fuse_abil_i, 0, maxi(0, abils.size() - 1))
					mid.add_child(_label("Choose Ability:", 12, Color("#ffd54f"), false))
					for ai in abils.size():
						var ab: Dictionary = abils[ai]
						_button("%s%s (%s)" % ["● " if ai == _fuse_abil_i else "○ ", ab.name, ab.from], mid, func():
							_fuse_abil_i = ai
							reopen.call(super_splicer, "fuse", ""))
					var mv_names: Array = []
					for mid_id in prev.moves:
						mv_names.append(String(DB.MOVES.get(mid_id, {"name": mid_id}).name))
					mid.add_child(_label("Moves: " + ", ".join(mv_names.slice(0, 4)), 11, Color("#c0c6e8"), false))
					var has_inf := int(gs.bag.get("infinite_splicers", 0)) > 0
					var fb := _button("FUSE! (%s)" % ("Infinite Splicers" if has_inf else "%s: %d" % ["Super Splicers" if super_splicer else "DNA Splicers", n_spl]), mid, func():
						if not has_inf and not gs.take(splicer_id):
							reopen.call(super_splicer, "fuse", "Need %s (buy at Trading Post)." % Rpg.ITEMS[splicer_id].name)
							return
						var nf := Fusion.fuse(_fuse_head, _fuse_body, _fuse_abil_i, super_splicer or has_inf)
						if nf == null:
							if not has_inf:
								gs.give(splicer_id, 1)
							return
						var head_in_team: bool = _fuse_head in gs.team
						var h_idx := gs.team.find(_fuse_head)
						gs.team.erase(_fuse_head)
						gs.box.erase(_fuse_head)
						gs.team.erase(_fuse_body)
						gs.box.erase(_fuse_body)
						if head_in_team or gs.team.size() < int(Rpg.CAP.party.team_max):
							gs.team.insert(clampi(h_idx, 0, gs.team.size()), nf)
						else:
							gs.box.append(nf)
						gs.fusion_dex[nf.fusion_key()] = true
						_fuse_head = null
						_fuse_body = null
						Sfx.play("evolve")
						gs.save()
						reopen.call(super_splicer, "reverse", "Fused %s! (%s)" % [nf.name, "/".join(nf.types)]))
					fb.disabled = n_spl <= 0 and not has_inf
				# Right: BODY picker
				var bcol := VBoxContainer.new()
				bcol.add_child(_label("BODY (2/3 ATK · Type 2 · Stance)", 13, Color("#80deea")))
				var bsc := ScrollContainer.new()
				bsc.custom_minimum_size = Vector2(230, 300)
				bcol.add_child(bsc)
				var blist := VBoxContainer.new()
				bsc.add_child(blist)
				for c in unfused:
					var bb := _button("%s%s Lv%d (%s)" % ["> " if c == _fuse_body else "", c.display_name(), c.level, "/".join(c.types)], blist, func():
						if c == _fuse_head:
							_fuse_head = _fuse_body
						_fuse_body = c
						_fuse_abil_i = 0
						reopen.call(super_splicer, "fuse", ""))
					bb.icon = _frame_tex(Data.sprite_key(c), Data.variant_of(c))
				cols.add_child(bcol)
		)


# ------------------------------------------------------------------ Infinite Fusion 2 & Hoenn Mechanics Hub

func _if2_hub_menu() -> void:
	busy = true
	_modal(func(v: VBoxContainer, m: Control):
		v.add_child(_label("Hoenn & Infinite Fusion Hub", 22, Color("#f5d47a")))
		var close := func():
			m.queue_free()
			busy = false
		_button("Offline Wonder Trade (Trades: %d)" % gs.wonder_trades, v, func():
			m.queue_free()
			_wonder_trade_menu())
		_button("Poke Radar (Chain: %d %s)" % [gs.radar_chain, gs.radar_species], v, func():
			m.queue_free()
			busy = false
			_use_poke_radar())
		_button("Mesozoic Secret Base (%s)" % String(gs.secret_base.get("theme", "amber_cave")).capitalize(), v, func():
			m.queue_free()
			_secret_base_menu())
		_button("PokeNav & Hoenn Voyage", v, func():
			m.queue_free()
			_pokenav_menu())
		_button("Mesozoic Showcase Contests", v, func():
			m.queue_free()
			_contest_menu())
		_button("Acro Bike: %s (2.2x Speed)" % ("ON" if gs.bike_on else "OFF"), v, func():
			gs.bike_on = not gs.bike_on
			Sfx.play("click")
			m.queue_free()
			busy = false
			toast("Acro Bike %s!" % ("ON" if gs.bike_on else "OFF")))
		_button("Deep-Sea Dive (Prehistoric Fossils)", v, func():
			m.queue_free()
			busy = false
			_deep_sea_dive())
		_button("Close", v, close, true))


func _wonder_trade_menu(note := "") -> void:
	busy = true
	var pool: Array = (gs.team + gs.box).filter(func(c): return not c.keep)
	_modal(func(v: VBoxContainer, m: Control):
		v.add_child(_label("Offline Wonder Trade · Send any creature, receive a surprise Fusion or Mesozoic partner!", 18, Color("#5bc8d8")))
		if note != "":
			v.add_child(_label(note, 13, Color("#ffe680"), false))
		if pool.is_empty():
			v.add_child(_label("Catch a wild creature first (your starter cannot be Wonder Traded).", 14, Color("#c0c6e8"), false))
		else:
			var sc := ScrollContainer.new()
			sc.custom_minimum_size = Vector2(620, 300)
			v.add_child(sc)
			var list := VBoxContainer.new()
			sc.add_child(list)
			for c in pool:
				var btn := _button("Trade %s  Lv%d  (%s)" % [c.display_name(), c.level, "/".join(c.types)], list, func():
					var in_team: bool = c in gs.team
					var lv := maxi(5, c.level)
					gs.team.erase(c)
					gs.box.erase(c)
					# Build a surprise non-legendary creature or random DNA Fusion from the full 163-species pool!
					var cands: Array = []
					for cid in DB.DEFS:
						var dd: Dictionary = DB.DEFS[cid]
						if not dd.get("legendary", false) and not dd.get("mythical", false) and not dd.get("primal", false) and not dd.has("form_of"):
							cands.append(cid)
					var got: Critter
					if DB.rng.randf() < 0.45 and cands.size() >= 2:
						var h_id: String = cands[DB.rng.randi() % cands.size()]
						var b_id: String = cands[DB.rng.randi() % cands.size()]
						while b_id == h_id:
							b_id = cands[DB.rng.randi() % cands.size()]
						var p1 := Rpg.make(h_id, lv, true)
						var p2 := Rpg.make(b_id, lv, true)
						got = Fusion.fuse(p1, p2, 0, true)
						gs.fusion_dex[got.fusion_key()] = true
					else:
						var rid: String = cands[DB.rng.randi() % cands.size()]
						got = Rpg.make(rid, lv, true)
					if DB.rng.randf() < 0.08:
						got.shiny = true
					if in_team and gs.team.size() < int(Rpg.CAP.party.team_max):
						gs.team.append(got)
					else:
						gs.add_critter(got)
					gs.dex[got.id] = "caught"
					gs.wonder_trades += 1
					Sfx.play("evolve")
					gs.save()
					m.queue_free()
					_wonder_trade_menu("Wonder Trade complete! Received %s Lv%d (%s)%s!" % [got.display_name(), got.level, "/".join(got.types), " ★SHINY!" if got.shiny else ""]))
				btn.icon = _frame_tex(Data.sprite_key(c), Data.variant_of(c))
		_button("Close", v, func():
			m.queue_free()
			busy = false, true))


func _use_poke_radar() -> void:
	if world == null:
		toast("Use Poke Radar outdoors on a route!")
		return
	var mid := String(world.M.get("id", "route1"))
	var enc_tbl: Dictionary = DB._read("res://world/encounters.json")
	var enc_list: Array = enc_tbl.get(mid, {}).get("grass", [])
	if enc_list.is_empty():
		enc_list = enc_tbl.get("route1", {}).get("grass", [])
	if enc_list.is_empty():
		toast("No wild grass signals nearby.")
		return
	var chosen: Dictionary = enc_list[DB.rng.randi() % enc_list.size()]
	var cid := String(chosen.id)
	if gs.radar_species == cid:
		gs.radar_chain += 1
	else:
		gs.radar_species = cid
		gs.radar_chain = 1
	var lv := DB.rng.randi_range(int(chosen.lv[0]), int(chosen.lv[1]))
	var wild_c := Rpg.make(cid, lv, false)
	# Chain boosts shiny odds up to 4x and guarantees Hidden Ability at chain >= 5!
	var shiny_odds := maxi(16, int(DB.RPG.get("shiny_odds", 128)) / mini(4, 1 + gs.radar_chain / 2))
	wild_c.shiny = (DB.rng.randi() % shiny_odds == 0)
	if gs.radar_chain >= 5 and String(DB.DEFS[cid].get("hidden_trait", "")) != "":
		wild_c.hidden = true
	Sfx.play("toast")
	toast("Poke Radar Chain #%d: %s%s!" % [gs.radar_chain, wild_c.name, " (Hidden Ability!)" if wild_c.hidden else ""])
	if gs.healthy().is_empty():
		toast("Heal your Pokémon before using the Poké Radar!")
		busy = false
		return
	busy = true
	await battle_wild(wild_c)
	busy = false


func _deep_sea_dive() -> void:
	if gs.healthy().is_empty():
		toast("Your Pokémon need healing before diving!")
		busy = false
		return
	var sea_pool := [["omanyte", 22], ["kabuto", 22], ["anorith", 24], ["lileep", 24], ["lapras", 30], ["spirolith", 20]]
	if bool(gs.flags.get("champion_beaten", false) or gs.flags.get("champion_done", false) or gs.flags.get("champion", false) or gs.flags.get("postgame", false)):
		sea_pool.append(["finnip", 32])
	var pick: Array = sea_pool[DB.rng.randi() % sea_pool.size()]
	var lead_lv := int(gs.healthy()[0].level)
	var lv := clampi(mini(int(pick[1]), lead_lv + 2), 4, gs.level_cap())
	var wild_c := Rpg.make(String(pick[0]), lv, true)
	Sfx.play("toast")
	toast("Diving into the primordial trench... A wild %s appeared!" % wild_c.name)
	busy = true
	await battle_wild(wild_c)
	busy = false


func _secret_base_menu(note := "") -> void:
	busy = true
	var themes := ["amber_cave", "canopy_treehouse", "obsidian_crater", "glacier_vault"]
	var catalog := [
		["fossil_skull", "Fossil Skull Trophy", 400],
		["amber_lamp", "Glowing Amber Lamp", 300],
		["tyrantrum_plush", "Tyrantrum Plush", 500],
		["fusion_pod", "Miniature DNA Pod", 800],
		["hot_spring", "Healing Hot Spring", 1000],
		["rayquaza_banner", "Solaryx Banner", 1200],
	]
	var owned: Array = gs.secret_base.get("decor", [])
	_modal(func(v: VBoxContainer, m: Control):
		v.add_child(_label("Mesozoic Secret Base · Theme: %s · $%d" % [String(gs.secret_base.get("theme", "amber_cave")).replace("_", " ").capitalize(), gs.money], 18, Color("#e8b949")))
		if note != "":
			v.add_child(_label(note, 13, Color("#80deea"), false))
		v.add_child(_label("Placed Decor: " + (", ".join(owned) if owned.size() > 0 else "None yet"), 13, Color("#ffe0a0"), false))
		var th_row := HBoxContainer.new()
		v.add_child(th_row)
		for th in themes:
			_button(th.replace("_", " ").capitalize(), th_row, func():
				gs.secret_base["theme"] = th
				gs.save()
				m.queue_free()
				_secret_base_menu("Moved Secret Base to %s!" % th.replace("_", " ").capitalize()))
		_button("Rest at Base Hot Spring (Heal Full Party)", v, func():
			gs.heal_all()
			Sfx.play("buff")
			gs.save()
			m.queue_free()
			_secret_base_menu("Your entire party rested and recovered full HP!"))
		v.add_child(_label("Decor Shop:", 14, Color("#ffd54f"), false))
		for item in catalog:
			var did: String = item[0]
			var dnm: String = item[1]
			var price: int = item[2]
			var has_it: bool = did in owned
			var db := _button("%s  ($%d)%s" % [dnm, price, "  [PLACED]" if has_it else ""], v, func():
				if gs.money < price:
					m.queue_free()
					_secret_base_menu("Not enough money ($%d needed)." % price)
					return
				gs.money -= price
				owned.append(did)
				gs.secret_base["decor"] = owned
				Sfx.play("toast")
				gs.save()
				m.queue_free()
				_secret_base_menu("Placed %s in your Secret Base!" % dnm))
			db.disabled = has_it
		_button("Close", v, func():
			m.queue_free()
			busy = false, true))


func _pokenav_menu() -> void:
	busy = true
	var champ_done := bool(gs.flags.get("champion_beaten", false) or gs.flags.get("champion_done", false) or gs.flags.get("champion", false) or gs.flags.get("postgame", false)) or gs.badges.size() >= 8
	var in_hoenn := gs.region == "hoenn" or (world != null and String(world.M.get("region", "kindle")) == "hoenn")
	_modal(func(v: VBoxContainer, m: Control):
		var close_nav := func():
			m.queue_free()
			busy = false
		m.set_meta("esc_close", close_nav)
		v.add_child(_label("PokeNav · Mesozoic & Hoenn Navigator", 20, Color("#5ec47a")))
		v.add_child(_label("Region: %s  ·  Time: %s  ·  Badges: %d/8" % ["Hoenn Region (IF2)" if in_hoenn else "Primova", gs.time_of_day().capitalize(), gs.badges.size()], 14, Color.WHITE, false))
		v.add_child(_label("Pokedex Caught: %d  ·  Fusions Logged: %d  ·  Poke Radar Chain: %d" % [gs.dex.values().count("caught"), gs.fusion_dex.size(), gs.radar_chain], 13, Color("#a8e6cf"), false))
		v.add_child(_label("Hoenn Region (Post-Game): %s" % ("UNLOCKED — Ready to Explore!" if champ_done else "Defeat Champion Aurora to unlock!"), 14, Color("#ffe680") if champ_done else Color("#ffab91"), false))
		if champ_done:
			if in_hoenn:
				_button("⛵ Return to Primova (Ambercrest City)", v, func():
					m.queue_free()
					gs.region = "kindle"
					gs.save()
					enter_map("hearthmoor", Vector2i(14, 12), "down")
					busy = false
					toast("Returned safely to Ambercrest City in Primova!"), true)
			else:
				_button("⛵ Sail to Hoenn Region — Slateport Harbor!", v, func():
					m.queue_free()
					gs.region = "hoenn"
					gs.flags["hoenn_visited"] = true
					_sync_story_quests()
					gs.save()
					enter_map("hoenn_hub", Vector2i(12, 13), "up")
					busy = false
					toast("Welcome to Slateport Harbor in the Hoenn Region!"), true)
			v.add_child(_label("Hoenn Wild Expedition Zones:", 13, Color("#ffd54f"), false))
			var zgrid := GridContainer.new()
			zgrid.columns = 2
			zgrid.add_theme_constant_override("h_separation", 8)
			zgrid.add_theme_constant_override("v_separation", 6)
			v.add_child(zgrid)
			var zones := [
				["route_101", "Route 101 (Kanto/Hoenn Starters)"],
				["petalburg_woods", "Petalburg Woods (Fossils/Grass)"],
				["mt_chimney", "Mt. Chimney (Volcanic/Dino)"],
				["route_111_desert", "Route 111 Desert (Tyrantrum/Gible)"],
				["shoal_cave", "Shoal Cave (Ice/Water Fossils)"],
				["meteor_falls", "Meteor Falls (Salamence/Aerodactyl)"],
			]
			for zp in zones:
				var zid: String = zp[0]
				var zlbl: String = zp[1]
				_button(zlbl, zgrid, func():
					if gs.healthy().is_empty():
						toast("Heal your Pokémon before heading out on an expedition!")
						return
					m.queue_free()
					gs.flags["hoenn_visited"] = true
					_sync_story_quests()
					var h_enc: Dictionary = DB._read("res://world/hoenn_encounters.json")
					var list: Array = h_enc.get(zid, {}).get("grass", [])
					if list.is_empty():
						busy = false
						toast("No wild Pokémon found in %s." % zlbl)
						return
					var pick: Dictionary = list[DB.rng.randi() % list.size()]
					var lv := DB.rng.randi_range(int(pick.lv[0]), int(pick.lv[1]))
					toast("Hoenn Expedition (%s): A wild %s appeared!" % [zid.replace("_", " ").capitalize(), DB.DEFS[String(pick.id)].name])
					busy = true
					await battle_wild(Rpg.make(String(pick.id), lv, true))
					busy = false)
			v.add_child(_label("Hoenn Sky Pillar — Weather Trio Legendaries (Lv72):", 13, Color("#ff8a80"), false))
			var lrow := HBoxContainer.new()
			lrow.add_theme_constant_override("separation", 8)
			v.add_child(lrow)
			for lid in ["rayquaza", "groudon", "kyogre"]:
				var lid_cap: String = lid
				var caught_it := bool(gs.flags.get("caught_" + lid_cap, false))
				var lb := _button("%s%s" % [String(DB.DEFS.get(lid_cap, {"name": lid_cap.capitalize()}).name), " ✔" if caught_it else " (Lv72)"], lrow, func():
					if gs.healthy().is_empty():
						toast("Heal your Pokémon before challenging a Hoenn Legendary!")
						return
					m.queue_free()
					gs.flags["hoenn_visited"] = true
					_sync_story_quests()
					var lc := Rpg.make(lid_cap, 72, false)
					toast("Hoenn Sky Pillar: %s descends from the storm!" % lc.name)
					busy = true
					var res := await battle_wild(lc, {"legend": true})
					if bool(res.get("caught", false)):
						gs.flags["caught_" + lid_cap] = true
						gs.save()
					busy = false, not caught_it)
				lb.disabled = caught_it
		_button("Close [Esc]", v, close_nav, true))


func _contest_menu(note := "") -> void:
	busy = true
	var cats := ["Cool", "Beauty", "Cute", "Clever", "Tough"]
	_modal(func(v: VBoxContainer, m: Control):
		v.add_child(_label("Mesozoic Showcase Contests · Win Contest Ribbons & Super Splicers!", 18, Color("#f082c8")))
		if note != "":
			v.add_child(_label(note, 13, Color("#ffe680"), false))
		var lead: Critter = gs.team[0] if gs.team.size() > 0 else null
		if lead == null:
			v.add_child(_label("You need a partner in your party to enter a Contest!", 14, Color("#c0c6e8"), false))
		else:
			v.add_child(_label("Contestant: %s Lv%d · Moves: %d · Bond: %d" % [lead.display_name(), lead.level, lead.moves.size(), lead.bond], 14, Color.WHITE, false))
			for cat in cats:
				_button("Enter %s Showcase Contest" % cat, v, func():
					var score := lead.level + lead.moves.size() * 8 + lead.bond / 4 + (15 if lead.shiny else 0) + (12 if lead.is_fused() else 0) + DB.rng.randi_range(10, 35)
					var rival_score := lead.level + 26 + DB.rng.randi_range(8, 30)
					var won := score >= rival_score
					if won:
						var rlist: Array = gs.ribbons.get(lead.id, [])
						var rname := "%s Epoch Ribbon" % cat
						if not (rname in rlist):
							rlist.append(rname)
							gs.ribbons[lead.id] = rlist
						gs.money += 600
						gs.give("super_splicers", 1)
						Sfx.play("evolve")
						gs.save()
						m.queue_free()
						_contest_menu("VICTORY (%d vs %d)! %s won the %s + $600 + 1x Super Splicers!" % [score, rival_score, lead.display_name(), rname])
					else:
						Sfx.play("click")
						m.queue_free()
						_contest_menu("Close Contest (%d vs %d)! Teach more moves or raise Bond and try again!" % [score, rival_score]))
		_button("Close", v, func():
			m.queue_free()
			busy = false, true))


# ------------------------------------------------------------------ Strata Tower (data/tower.json)

## Strong moves a critter could learn from the tower's tutor: its own types, not a self move, power >= min,
## not known yet, and in some ordinary critter's learnset (so no legend signature moves).
func _tutor_moves(c: Critter, min_power: float) -> Array:
	var common := {}
	for k in DB.DEFS:
		if not Rpg.is_legend(k):
			for l in DB.DEFS[k].get("learnset", []):
				common[l[1]] = true
	var out: Array = []
	for mid in common:
		var mv: Dictionary = DB.MOVES.get(mid, {})
		if mv.is_empty() or mv.get("kind", "") == "self" or float(mv.get("power", 0)) < min_power:
			continue
		if String(mv.get("type", "")) in c.types and not (mid in c.moves) and mid != DB.TYPES[c.type].basic:
			out.append(mid)
	return out


## Training Dojo: practise against a dummy with copies of your team (nothing counts: no XP, no HP loss, no save).
## Pick the dummy's type, then use the panel (F1 Still / F2 Repeat a move / F3 Fight back, F5 reset, F6 zero cooldowns).
func training_dojo() -> void:
	var made_gs := gs == null
	if made_gs:
		gs = GameState.new()
		if GameState.has_save():   # from the title: borrow the latest save's team (read only)
			var sd := GameState._read(GameState.latest_slot())
			for x in sd.get("team", []):
				gs.team.append(GameState.d2c(x))
	var saved_team: Array = gs.team
	var copies: Array = []
	for c in saved_team:
		var k := GameState.d2c(GameState.c2d(c))
		k.cur_hp = k.hp
		copies.append(k)
	if copies.is_empty():
		copies.append(Rpg.make(Rpg.evolved_for_level("finnip", 20), 20, false))
	var types: Array = DB.TYPES.keys().filter(func(t): return not String(t).begins_with("_"))
	var pick := [""]
	_modal(func(v: VBoxContainer, m: Control):
		v.add_child(_label("Training Dojo", 28, Color("#ffcf3f")))
		v.add_child(_label("Practise with copies of your team. Nothing counts: no XP, no damage kept, nothing saved.", 14, Color("#cfd3ff"), false))
		v.add_child(_label("Pick the dummy's type:", 15, Color.WHITE, false))
		var g := GridContainer.new()
		g.columns = 6
		v.add_child(g)
		for t in types:
			var b := _button(String(t), g, func():
				pick[0] = String(t)
				m.queue_free())
			b.modulate = Data.type_color(String(t)).lightened(0.35)
		_button("Back", v, func():
			pick[0] = "-"
			m.queue_free()))
	while pick[0] == "":
		await get_tree().process_frame
	if pick[0] != "-":
		var lv: int = copies[0].level
		var pool: Array = DB.DEFS.keys().filter(func(k):
			var d: Dictionary = DB.DEFS[k]
			return String(d.get("type", "")) == pick[0] and not Rpg.is_legend(k) and not d.get("token", false) and not d.has("form_of"))
		if pool.is_empty():
			pool = ["pebblit"]
		var dummy := Rpg.make(Rpg.evolved_for_level(pool[randi() % pool.size()], lv), lv, false)
		dummy.nickname = "Training Dummy"
		dummy.hp = int(dummy.hp * float(DB.COMBAT.dojo.dummy_hp_mult))
		dummy.cur_hp = dummy.hp
		gs.team = copies
		var enemy := Shop.PlayerState.new()
		enemy.name = "Dojo"
		enemy.board = [dummy]
		var sim := BattleSim.new(_my_side(), enemy, _arena_for("trainer", ""))
		sim.trainer_battle = true
		sim.dojo = "still"
		sim.resize_arena(float(DB.COMBAT.adventure_arena.width), float(DB.COMBAT.adventure_arena.height))
		sim.setup_party(1, 1)
		await _run_battle(sim, {"kind": "trainer", "enemy_name": "Training Dummy", "dojo": true, "intro_text": "Training Dojo: F1 Still · F2 Repeat · F3 Fight · F5 Reset"})
		gs.team = saved_team
	if made_gs:
		gs = null
		title_screen()


func _tower_best() -> int:
	var cf := ConfigFile.new()
	cf.load("user://tower.cfg")
	return int(cf.get_value("tower", "best", 0))


## Battle Tower run: draft rentals, climb floors, a reward after each win, one loss ends it.
## Works from the title (Extras) and from the Strataholm Battle Tower (script command "strata_tower").
func strata_tower() -> void:
	var T: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tower.json"))
	var made_gs := gs == null
	if made_gs:
		gs = GameState.new()
	var saved_team: Array = gs.team.duplicate()
	var pool: Array = DB.DEFS.keys().filter(func(k):
		var d: Dictionary = DB.DEFS[k]
		return not d.get("token", false) and not d.get("legendary", false) and not d.get("mythical", false) and not d.get("primal", false) and not d.has("form_of") and int(d.tier) >= 2)
	var lv := int(T.level_start)
	var team: Array = []
	for r in int(T.draft_rounds):
		pool.shuffle()
		var choices: Array = pool.slice(0, int(T.draft_choices))
		var pick := [""]
		_modal(func(v: VBoxContainer, m: Control):
			v.add_child(_label("%s · Draft round %d of %d" % [T.name, r + 1, int(T.draft_rounds)], 26, Color("#ffcf3f")))
			v.add_child(_label("Pick a rental Pokémon. Every battle starts fully healed. One loss ends the run.", 14, Color("#cfd3ff"), false))
			var h := HBoxContainer.new()
			v.add_child(h)
			for cid in choices:
				var d: Dictionary = DB.DEFS[cid]
				var col := VBoxContainer.new()
				h.add_child(col)
				var cd := Card.new()
				cd.setup(Rpg.make(cid, lv, false), "new", 0, self)
				col.add_child(cd)
				_button("%s  (%s)" % [d.name, "/".join(d.types)], col, func():
					pick[0] = cid
					m.queue_free(), true))
		while pick[0] == "":
			await get_tree().process_frame
		team.append(Rpg.make(pick[0], lv, false))
		pool.erase(pick[0])
	gs.team = team
	for c in gs.team:
		c.cur_hp = c.hp
		c.bstatus = {}
	var MT: Dictionary = DB.COMBAT.match_timer
	var floor := 1
	var result_floor := 0
	while true:
		var boss: bool = floor % int(T.boss_every) == 0
		var flv: int = mini(int(T.level_max), int(T.level_start) + floor * int(T.level_per_floor) + (int(T.boss_level_bonus) if boss else 0))
		var stratum: String = T.strata[(floor - 1) % T.strata.size()]
		var foes: Array = []
		pool.shuffle()
		for i in int(T.boss_foes if boss else T.foe_count):
			foes.append([pool[i], flv])
		var tr := {"name": "", "team": foes, "money": 0, "arena_kind": "trainer", "shrink": true}
		if boss:
			var bd: Dictionary = T.bosses[mini(floor / int(T.boss_every) - 1, T.bosses.size() - 1)]
			tr.name = bd.name
			tr.title = "%s · Floor %d" % [bd.title, floor]
			tr.boss = true
			tr.sprite = String(bd.get("sprite", ""))
			foes[foes.size() - 1] = [foes[foes.size() - 1][0] + "*", flv + 1]   # the boss's ace is golden
		else:
			tr.name = DB.pick(T.trainers)
			tr.title = "Floor %d · %s" % [floor, stratum]
		var mt := float(MT.long if foes.size() >= int(MT.long_from_team) else MT.short)
		# --- briefing: who you're facing, your team's HP, the clock
		var go := [""]
		_modal(func(v: VBoxContainer, m: Control):
			v.add_child(_label(("BOSS FLOOR %d · %s" % [floor, tr.name]) if boss else ("Floor %d · %s" % [floor, stratum]), 26, Color("#ff8a80") if boss else Color("#ffcf3f")))
			v.add_child(_label("%s  ·  Timed match %d:%02d  ·  Sudden Death in the last %d s  ·  Time up: more team HP wins" % [tr.name, int(mt) / 60, int(mt) % 60, int(mt * float(MT.sudden_death_frac))], 13, Color("#cfd3ff"), false))
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			v.add_child(row)
			for f in foes:
				var fid: String = String(f[0]).trim_suffix("*")
				var col := VBoxContainer.new()
				row.add_child(col)
				var cd := Card.new()
				cd.setup(Rpg.make(fid, int(f[1]), false), "new", 0, self)
				col.add_child(cd)
				col.add_child(_label("%s Lv%d%s" % [DB.DEFS[fid].name, int(f[1]), "  ★ golden ace" if String(f[0]).ends_with("*") else ""], 13, Color("#ffd54f") if String(f[0]).ends_with("*") else Color.WHITE, false))
			v.add_child(_label("Your team (HP carries over between floors):  " + "   ".join(gs.team.map(func(c): return "%s %s" % [c.display_name(), "K.O." if c.cur_hp <= 0 else "%d/%d" % [c.cur_hp, c.hp]])), 13, Color("#80deea"), false))
			var h := HBoxContainer.new()
			v.add_child(h)
			_button("Fight!", h, func():
				go[0] = "fight"
				m.queue_free(), true)
			_button("Abandon run", h, func():
				go[0] = "quit"
				m.queue_free()))
		while go[0] == "":
			await get_tree().process_frame
		if go[0] == "quit":
			result_floor = floor - 1
			break
		for c in gs.team:
			c.bstatus = {}
			if not T.get("hp_persists", true):
				c.cur_hp = c.hp
		var res := await battle_trainer(tr, true, {"no_after": true, "match_time": mt})
		if res.get("winner", 1) != 0:
			result_floor = floor - 1
			break
		# --- three reward cards
		var R: Dictionary = T.rewards
		var cards: Array = []
		var fallen: Array = gs.team.filter(func(c): return c.cur_hp <= 0)
		if not fallen.is_empty():
			var fc: Critter = fallen[0]
			cards.append({"title": "Revival", "col": Color("#69f0ae"), "text": "Revive %s at %d%% HP, and heal the rest +%d%%." % [fc.display_name(), int(R.revive_frac * 100), int(R.revive_team_frac * 100)], "do": func():
				for c in gs.team:
					if c == fc:
						c.cur_hp = maxi(1, int(c.hp * float(R.revive_frac)))
					elif c.cur_hp > 0:
						c.cur_hp = mini(c.hp, c.cur_hp + int(c.hp * float(R.revive_team_frac)))})
		else:
			cards.append({"title": "Rest", "col": Color("#69f0ae"), "text": "Every Pokémon recovers %d%% of its HP." % int(R.heal_frac * 100), "do": func():
				for c in gs.team:
					if c.cur_hp > 0:
						c.cur_hp = mini(c.hp, c.cur_hp + int(c.hp * float(R.heal_frac)))})
		var awake: Array = gs.team.filter(func(c): return c.cur_hp > 0)
		var tutor := {}
		if not awake.is_empty():
			var tc: Critter = awake[randi() % awake.size()]
			var opts: Array = _tutor_moves(tc, float(R.tutor_min_power))
			if not opts.is_empty():
				var mid: String = opts[randi() % opts.size()]
				tutor = {"title": "Move Tutor", "col": Color("#38e8ff"), "text": "Teach %s %s (%s, power %.1f)." % [tc.display_name(), DB.MOVES[mid].name, DB.MOVES[mid].type, float(DB.MOVES[mid].power)], "do": func(): tc.moves.append(mid)}
		var train := {"title": "Training", "col": Color("#ffd54f"), "text": "The whole team gains %d levels." % int(T.reward_levels), "do": func():
			for c in gs.team:
				c.level = mini(100, c.level + int(T.reward_levels))
				Rpg.recompute(c)}
		cards.append(tutor if not tutor.is_empty() else train)
		var plain: Array = awake.filter(func(c): return not c.gold)
		if not plain.is_empty() and (floor >= 2 or randf() < 0.5):
			var kc: Critter = plain[randi() % plain.size()]
			cards.append({"title": "Amber Keystone", "col": Color("#ff9e1b"), "text": "%s turns golden for the run: +1 Atk, stronger clashes, and %d%% HP back." % [kc.display_name(), int(R.keystone_heal * 100)], "do": func():
				kc.gold = true
				Rpg.recompute(kc)
				kc.cur_hp = mini(kc.hp, kc.cur_hp + int(kc.hp * float(R.keystone_heal)))})
		elif cards[1] != train:
			cards.append(train)
		var picked := [-1]
		_modal(func(v: VBoxContainer, m: Control):
			v.add_child(_label("Floor %d cleared!  Pick a reward." % floor, 26, Color("#9fe07a")))
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 12)
			v.add_child(row)
			for k in cards.size():
				var cdd: Dictionary = cards[k]
				var pc := _panel(Color(0.09, 0.1, 0.15, 0.96), cdd.col)
				pc.custom_minimum_size = Vector2(280, 170)
				row.add_child(pc)
				var cv := VBoxContainer.new()
				pc.add_child(cv)
				cv.add_child(_label(cdd.title, 20, cdd.col))
				var tl := _label(cdd.text, 14, Color.WHITE, false)
				tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				tl.custom_minimum_size = Vector2(250, 0)
				tl.size_flags_vertical = Control.SIZE_EXPAND_FILL
				cv.add_child(tl)
				_button("Claim", cv, func():
					picked[0] = k
					m.queue_free(), k == 0)
			v.add_child(_label("Team:  " + "   ".join(gs.team.map(func(c): return "%s %s" % [c.display_name(), "K.O." if c.cur_hp <= 0 else "%d/%d" % [c.cur_hp, c.hp]])), 13, Color("#80deea"), false)))
		while picked[0] < 0:
			await get_tree().process_frame
		cards[picked[0]].do.call()
		floor += 1
	gs.team = saved_team
	var best := _tower_best()
	var cf := ConfigFile.new()
	cf.load("user://tower.cfg")
	if result_floor > best:
		cf.set_value("tower", "best", result_floor)
	cf.set_value("tower", "runs", int(cf.get_value("tower", "runs", 0)) + 1)
	cf.save("user://tower.cfg")
	await _wait_modal(func(v: VBoxContainer):
		v.add_child(_label("Run over", 28, Color("#ffcf3f")))
		v.add_child(_label("Floors cleared: %d%s" % [result_floor, "  NEW BEST!" if result_floor > best else "   (best %d)" % best], 18, Color.WHITE, false))
		v.add_child(_label("Runs: %d" % int(cf.get_value("tower", "runs", 1)), 13, Color("#9aa0cf"), false)))
	if made_gs:
		gs = null
		title_screen()


## A small slowly turning charm picture for charm items (empty spacer for other items).
func _charm_icon(item_id: String) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(34, 34)
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if Rpg.CAP.charms.has(item_id):
		c.draw.connect(func(): CharmArt.draw(c, item_id, Vector2(17, 17), 12.0, sin(Time.get_ticks_msec() / 700.0) * 0.25, Time.get_ticks_msec() / 1000.0))
		var tm := Timer.new()
		tm.wait_time = 0.05
		tm.autostart = true
		tm.timeout.connect(c.queue_redraw)
		c.add_child(tm)
	else:
		var itex := Data.item_tex(item_id)
		if itex != null:
			var tr := TextureRect.new()
			tr.texture = itex
			tr.custom_minimum_size = Vector2(34, 34)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			return tr
	return c


## A legend's own theme (music_legend_<id>, supporting fused legendaries too), else wild or arena music.
func _legend_music(cid: String, ar: Dictionary, wild_default := false) -> String:
	var clean := cid.get_slice("#", 0)
	var try_ids: Array[String] = [clean]
	if "." in clean:
		try_ids.append(clean.get_slice(".", 0))
		try_ids.append(clean.get_slice(".", 1))
	for tid in try_ids:
		var m := "music_legend_" + tid
		if ResourceLoader.exists("res://audio/%s.ogg" % m) or ResourceLoader.exists("res://audio/%s.wav" % m):
			return m
	var am := String(ar.get("music", "music_battle"))
	if wild_default and am == "music_battle" and ResourceLoader.exists("res://audio/music_wild.ogg"):
		return "music_wild"
	return am


## A named boss's own theme (arenas.json boss_music), else rival/talon/warden/trainer music.
func _boss_music(tname: String, ar: Dictionary, kind := "trainer") -> String:
	for k in ARENAS.get("boss_music", {}):
		if tname.contains(String(k)):
			return String(ARENAS.boss_music[k])
	if kind == "rival" or (gs != null and gs.rival_name != "" and tname.contains(gs.rival_name)):
		if ResourceLoader.exists("res://audio/music_rival.wav") or ResourceLoader.exists("res://audio/music_rival.ogg"):
			return "music_rival"
	if kind == "talon":
		if tname.contains("Hale"):
			return "music_hale"
		if tname.contains("Vesper") or tname.contains("Flint") or tname.contains("Marla") or tname.contains("Commander") or tname.contains("Admin"):
			return "music_talon_boss"
		if ResourceLoader.exists("res://audio/music_talon.wav") or ResourceLoader.exists("res://audio/music_talon.ogg"):
			return "music_talon"
		return "music_talon_boss"
	if kind == "warden":
		return "music_warden"
	if kind == "elite":
		return "music_council"
	if kind == "champion":
		return "music_champion"
	var am := String(ar.get("music", "music_battle"))
	return am


# ------------------------------------------------------------------ Catch & Evolve Cup (data/catch_evolve.json)
func _ce_stats() -> ConfigFile:
	var cf := ConfigFile.new()
	cf.load("user://catch_evolve.cfg")
	return cf


## Base-stage critters that can evolve (the draft and AI pool).
func _ce_pool() -> Array:
	var targets := {}
	for k in DB.DEFS:
		for ev in DB.DEFS[k].get("evolutions", []):
			targets[String(ev.to)] = true
	return DB.DEFS.keys().filter(func(k):
		var d: Dictionary = DB.DEFS[k]
		return not targets.has(k) and not Rpg.is_legend(k) and not d.get("token", false) and not d.has("form_of") \
			and d.get("evolutions", []).any(func(ev): return DB.DEFS.has(String(ev.to))))


## The next stage of a species (first evolution that exists), or "".
func _ce_next(cid: String) -> String:
	for ev in DB.DEFS.get(cid, {}).get("evolutions", []):
		if DB.DEFS.has(String(ev.to)):
			return String(ev.to)
	return ""


## A roster entry [id, level, gold] -> a fresh full-HP critter.
func _ce_make(e: Array) -> Critter:
	var c := Rpg.make(String(e[0]), int(e[1]), false)
	if e.size() > 2 and e[2]:
		c.gold = true
		Rpg.recompute(c)
	c.cur_hp = c.hp
	return c


## Win rule for AI winners and the player: evolve one critter; fully evolved -> golden; golden -> +levels.
func _ce_power_up(roster: Array, i: int, surge: int) -> String:
	var e: Array = roster[i]
	var nx := _ce_next(String(e[0]))
	var nm: String = DB.DEFS[e[0]].name
	if nx != "":
		e[0] = nx
		return "%s evolved into %s!" % [nm, DB.DEFS[nx].name]
	if e.size() < 3 or not e[2]:
		e.resize(3)
		e[2] = true
		return "%s turned golden: +1 Atk and stronger clashes!" % nm
	e[1] = mini(100, int(e[1]) + surge)
	return "%s surged to Lv%d!" % [nm, int(e[1])]


## A headless battle between two AI rosters; returns 0 if a wins, 1 if b wins.
func _ce_sim(a: Array, b: Array, secs: float) -> int:
	var pa := Shop.PlayerState.new()
	pa.board = a.map(_ce_make)
	var pb := Shop.PlayerState.new()
	pb.board = b.map(_ce_make)
	var sim := BattleSim.new(pa, pb, DB.COMBAT.arenas[0])
	sim.trainer_battle = true
	sim.setup_party(mini(2, a.size()), mini(2, b.size()))
	while not sim.over and sim.t < secs:
		sim.step()
	if sim.over:
		return sim.winner
	return 0 if sim.team_hp_frac(0) >= sim.team_hp_frac(1) else 1


func catch_evolve() -> void:
	var CE: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/catch_evolve.json"))
	var made_gs := gs == null
	if made_gs:
		gs = GameState.new()
	var saved_team: Array = gs.team.duplicate()
	var lv := int(CE.level)
	var pool := _ce_pool()
	# --- bracket size
	var sizes: Array = CE.sizes
	var si := await _choice("%s: how many trainers?" % CE.name, sizes.map(func(n): return "%d trainers  (%d rounds, %d-vs-%d final)" % [n, int(round(log(n) / log(2))), int(round(log(n) / log(2))), int(round(log(n) / log(2)))]))
	var size: int = int(sizes[maxi(0, si)])
	var rounds := int(round(log(size) / log(2)))
	# --- draft one unevolved critter
	var rerolls := int(CE.rerolls)
	var pick := [""]
	while pick[0] == "":
		pool.shuffle()
		var choices: Array = pool.slice(0, int(CE.draft_choices))
		var again := [false]
		_modal(func(v: VBoxContainer, m: Control):
			v.add_child(_label("%s · Draft" % CE.name, 26, Color("#ffcf3f")))
			v.add_child(_label("Pick one unevolved Pokémon (Lv%d). Win a round: catch one foe, evolve one partner, learn a move." % lv, 14, Color("#cfd3ff"), false))
			var h := HBoxContainer.new()
			v.add_child(h)
			for cid in choices:
				var col := VBoxContainer.new()
				h.add_child(col)
				var cd := Card.new()
				cd.setup(Rpg.make(cid, lv, false), "new", 0, self)
				col.add_child(cd)
				var nx := _ce_next(cid)
				col.add_child(_label("evolves into %s" % DB.DEFS[nx].name, 12, Color("#80deea"), false))
				_button("%s  (%s)" % [DB.DEFS[cid].name, "/".join(DB.DEFS[cid].types)], col, func():
					pick[0] = cid
					m.queue_free(), true)
			if rerolls > 0:
				_button("Reroll (%d left)" % rerolls, v, func():
					again[0] = true
					m.queue_free()))
		while pick[0] == "" and not again[0]:
			await get_tree().process_frame
		if again[0]:
			rerolls -= 1
	# --- seed the bracket: participant 0 is the player
	var names: Array = CE.trainers.duplicate()
	names.shuffle()
	var parts: Array = [{"name": gs.player_name if gs.player_name != "" else "You", "roster": [[pick[0], lv, false]]}]
	for i in range(1, size):
		parts.append({"name": names[(i - 1) % names.size()], "roster": [[pool[randi() % pool.size()], lv, false]]})
	var alive: Array = range(size)   # current round's entrants in bracket order
	var MT: Dictionary = DB.COMBAT.match_timer
	var place := ""
	var history: Array = []   # per round: [[a, b, winner], ...]
	for r in rounds:
		var me_i := alive.find(0)
		var opp: int = alive[me_i + 1] if me_i % 2 == 0 else alive[me_i - 1]
		var title := "Final" if r == rounds - 1 else ("Semifinal" if r == rounds - 2 else ("Quarterfinal" if r == rounds - 3 else "Round %d" % (r + 1)))
		# --- bracket view
		var go := [""]
		_modal(func(v: VBoxContainer, m: Control):
			v.add_child(_label("%s · %s" % [CE.name, title], 26, Color("#ffcf3f")))
			var cols := HBoxContainer.new()
			cols.add_theme_constant_override("separation", 18)
			v.add_child(cols)
			for hr in history.size() + 1:
				var cv := VBoxContainer.new()
				cols.add_child(cv)
				var ms: Array = history[hr] if hr < history.size() else []
				if hr == history.size():
					for k in range(0, alive.size(), 2):
						ms.append([alive[k], alive[k + 1], -1])
				for mt_ in ms:
					var txt := "%s%s  vs  %s%s" % [parts[mt_[0]].name, " ✓" if mt_[2] == mt_[0] else "", parts[mt_[1]].name, " ✓" if mt_[2] == mt_[1] else ""]
					cv.add_child(_label(txt, 12, Color("#ffd54f") if (0 in [mt_[0], mt_[1]]) else Color("#cfd3ff"), false))
			v.add_child(_label("Next: %s  ·  %d-vs-%d  ·  their team: %s" % [parts[opp].name, r + 1, r + 1, ", ".join(parts[opp].roster.map(func(e): return "%s Lv%d%s" % [DB.DEFS[e[0]].name, int(e[1]), " ★" if e.size() > 2 and e[2] else ""]))], 14, Color("#ffab40"), false))
			v.add_child(_label("Your team (healed before every round): " + ", ".join(parts[0].roster.map(func(e): return "%s Lv%d%s" % [DB.DEFS[e[0]].name, int(e[1]), " ★" if e.size() > 2 and e[2] else ""])), 13, Color("#80deea"), false))
			var h := HBoxContainer.new()
			v.add_child(h)
			_button("Fight!", h, func():
				go[0] = "fight"
				m.queue_free(), true)
			_button("Forfeit", h, func():
				go[0] = "quit"
				m.queue_free()))
		while go[0] == "":
			await get_tree().process_frame
		if go[0] == "quit":
			place = "Forfeited in the %s" % title.to_lower()
			break
		# keep caught/evolved critters' nicknames and moves: the player's team lives in gs.team
		if gs.team.is_empty() or r == 0:
			gs.team = parts[0].roster.map(_ce_make)
		for c in gs.team:
			c.cur_hp = c.hp
			c.bstatus = {}
		var mt := float(MT.long if parts[opp].roster.size() >= int(MT.long_from_team) else MT.short)
		var res := await battle_trainer({"name": parts[opp].name, "title": "%s · %s" % [CE.name, title], "team": parts[opp].roster.map(func(e): return [String(e[0]) + ("*" if e.size() > 2 and e[2] else ""), int(e[1])]), "money": 0, "arena_kind": "trainer", "arena": "coliseum", "arena_final": title == "Final"}, true, {"no_after": true, "match_time": mt})
		var won: bool = res.get("winner", 1) == 0
		# --- the other matches in this round
		var ms: Array = []
		var nxt: Array = []
		for k in range(0, alive.size(), 2):
			var a: int = alive[k]
			var b: int = alive[k + 1]
			var w: int
			if 0 in [a, b]:
				w = 0 if won else (b if a == 0 else a)
			else:
				w = a if _ce_sim(parts[a].roster, parts[b].roster, float(CE.ai_sim_seconds)) == 0 else b
				var l: int = b if w == a else a
				parts[w].roster.append(parts[l].roster[randi() % parts[l].roster.size()].duplicate())
				var evo_i := 0
				for q in parts[w].roster.size():
					if _ce_next(String(parts[w].roster[q][0])) != "":
						evo_i = q
						break
				_ce_power_up(parts[w].roster, evo_i, int(CE.surge_levels))
			ms.append([a, b, w])
			nxt.append(w)
		history.append(ms)
		alive = nxt
		if not won:
			var left := rounds - r
			place = CE.places.final if left == 1 else (CE.places.semi if left == 2 else (CE.places.quarter if left == 3 else String(CE.places.early) % (r + 1)))
			break
		if r == rounds - 1:
			place = CE.places.won
			break
		# --- 1. catch one critter from the beaten team
		var got := [-1]
		_modal(func(v: VBoxContainer, m: Control):
			v.add_child(_label("%s won!  Step 1 of 3: catch one of %s's Pokémon" % [title, parts[opp].name], 24, Color("#9fe07a")))
			var h := HBoxContainer.new()
			v.add_child(h)
			for q in parts[opp].roster.size():
				var col := VBoxContainer.new()
				h.add_child(col)
				var cd := Card.new()
				cd.setup(_ce_make(parts[opp].roster[q]), "new", 0, self)
				col.add_child(cd)
				_button("Catch %s" % DB.DEFS[parts[opp].roster[q][0]].name, col, func():
					got[0] = q
					m.queue_free(), q == 0))
		while got[0] < 0:
			await get_tree().process_frame
		var ce: Array = parts[opp].roster[got[0]].duplicate()
		parts[0].roster.append(ce)
		var newc := _ce_make(ce)
		gs.team.append(newc)
		Sfx.play("catch_jingle")
		# --- 2. evolve one partner (or golden / surge)
		var evo := [-1]
		_modal(func(v: VBoxContainer, m: Control):
			v.add_child(_label("Step 2 of 3: power up one partner", 24, Color("#38e8ff")))
			var h := HBoxContainer.new()
			v.add_child(h)
			for q in gs.team.size():
				var c: Critter = gs.team[q]
				var col := VBoxContainer.new()
				h.add_child(col)
				var cd := Card.new()
				cd.setup(c, "new", 0, self)
				col.add_child(cd)
				var nx := _ce_next(c.id)
				_button(("Evolve → %s" % DB.DEFS[nx].name) if nx != "" else ("Turn golden" if not c.gold else "Surge +%d levels" % int(CE.surge_levels)), col, func():
					evo[0] = q
					m.queue_free(), q == 0))
		while evo[0] < 0:
			await get_tree().process_frame
		var ec: Critter = gs.team[evo[0]]
		var er: Array = parts[0].roster[evo[0]]
		var msg := _ce_power_up(parts[0].roster, evo[0], int(CE.surge_levels))
		if String(er[0]) != ec.id:
			Rpg.evolve(ec, String(er[0]))
			Sfx.play("evolve")
		elif er[2] and not ec.gold:
			ec.gold = true
			Rpg.recompute(ec)
		else:
			ec.level = int(er[1])
			Rpg.recompute(ec)
		toast(msg)
		# --- 3. Move Workshop: one new move for one partner
		var offers: Array = []
		for c in gs.team:
			var ms2: Array = _tutor_moves(c, float(CE.workshop_min_power))
			ms2.shuffle()
			for mid in ms2.slice(0, int(CE.workshop_offers)):
				offers.append([c, mid])
		if not offers.is_empty():
			var taught := [false]
			_modal(func(v: VBoxContainer, m: Control):
				v.add_child(_label("Step 3 of 3: Move Workshop (teach one move)", 24, Color("#69f0ae")))
				var g := GridContainer.new()
				g.columns = 3
				v.add_child(g)
				for o in offers:
					var mv: Dictionary = DB.MOVES[o[1]]
					_button("%s: %s\n%s · power %.1f" % [o[0].display_name(), mv.name, mv.type, float(mv.get("power", 0))], g, func():
						o[0].moves.append(o[1])
						taught[0] = true
						m.queue_free())
				_button("Skip", v, func():
					taught[0] = true
					m.queue_free()))
			while not taught[0]:
				await get_tree().process_frame
	# --- result
	gs.team = saved_team
	var cf := _ce_stats()
	cf.set_value("cup", "entered", int(cf.get_value("cup", "entered", 0)) + 1)
	if place == CE.places.won:
		cf.set_value("cup", "won", int(cf.get_value("cup", "won", 0)) + 1)
		Sfx.play("champion")
	cf.save("user://catch_evolve.cfg")
	await _wait_modal(func(v: VBoxContainer):
		v.add_child(_label(place, 30, Color("#ffd54f") if place == CE.places.won else Color("#ff8a80")))
		v.add_child(_label("%d-trainer cup  ·  Cups won: %d of %d entered" % [size, int(cf.get_value("cup", "won", 0)), int(cf.get_value("cup", "entered", 0))], 15, Color.WHITE, false)))
	if made_gs:
		gs = null
		title_screen()


# ------------------------------------------------------------------ Critter Grid (data/grid.json, core/critter_grid.gd)
const CritterGridScript := preload("res://scripts/core/critter_grid.gd")


## A 3x3 quiz: fill each cell with a different critter that fits its row and column clue. Daily board (same seed for
## everyone that day, limited tries, streak) or practice (new board, unlimited tries). Lower rarity total = better.
func critter_grid(practice := false) -> void:
	var g = CritterGridScript.new(CritterGridScript.all_ids())
	var today := Time.get_date_string_from_system(true)
	var cf := ConfigFile.new()
	cf.load("user://critter_grid.cfg")
	var seed_v: int = hash("CRITTER_GRID_" + today) if not practice else randi()
	g.build(seed_v)
	var cells: Array = []
	for i in 9:
		cells.append({"id": "", "rarity": 0, "revealed": false})
	var st := {"tries": int(g.G.daily_tries) if not practice else -1, "finished": false}   # shared with the lambdas below
	if not practice and String(cf.get_value("daily", "date", "")) == today:
		cells = cf.get_value("daily", "cells", cells)
		st.tries = int(cf.get_value("daily", "tries", st.tries))
		st.finished = bool(cf.get_value("daily", "finished", false))
	var msg := ["Fill all 9 cells with different Pokémon that fit both clues." if not st.finished else "Today's grid is done. Come back tomorrow, or try Practice.", Color("#80deea")]
	var score := func() -> int:
		var t := 0
		for c in cells:
			t += int(c.rarity) if c.id != "" and not c.revealed else 100
		return t
	var filled := func() -> int:
		return cells.filter(func(c): return c.id != "" and not c.revealed).size()
	var finish := func():
		st.finished = true
		for i in 9:
			if cells[i].id == "":
				cells[i] = {"id": g.solution[i], "rarity": 100, "revealed": true}
		if not practice and filled.call() == 9 and String(cf.get_value("stats", "last_done", "")) != today:
			var yday := Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_system()) - 86400)
			cf.set_value("stats", "streak", (int(cf.get_value("stats", "streak", 0)) + 1) if String(cf.get_value("stats", "last_done", "")) == yday else 1)
			cf.set_value("stats", "solved", int(cf.get_value("stats", "solved", 0)) + 1)
			cf.set_value("stats", "last_done", today)
			cf.set_value("stats", "best", mini(int(cf.get_value("stats", "best", 999)), score.call()))
	var save := func():
		if not practice:
			cf.set_value("daily", "date", today)
			cf.set_value("daily", "cells", cells)
			cf.set_value("daily", "tries", st.tries)
			cf.set_value("daily", "finished", st.finished)
			cf.save("user://critter_grid.cfg")
	while true:
		var act := [""]
		_modal(func(v: VBoxContainer, m: Control):
			var top := HBoxContainer.new()
			v.add_child(top)
			var tl := _label("Poké Grid · %s" % ("Practice" if practice else today), 26, Color("#ffd54f"))
			tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			top.add_child(tl)
			var best := int(cf.get_value("stats", "best", 999))
			top.add_child(_label("Streak %d · Solved %d · Best %s" % [int(cf.get_value("stats", "streak", 0)), int(cf.get_value("stats", "solved", 0)), str(best) if best < 999 else "-"], 13, Color("#80deea"), false))
			v.add_child(_label("%s   ·   Solved %d/9   ·   Rarity %d (lower is better)" % ["Tries: unlimited" if st.tries < 0 else "Tries left: %d" % st.tries, filled.call(), score.call()], 14, Color("#ffe082"), false))
			var grid := GridContainer.new()
			grid.columns = 4
			grid.add_theme_constant_override("h_separation", 8)
			grid.add_theme_constant_override("v_separation", 8)
			v.add_child(grid)
			grid.add_child(Control.new())
			for c in 3:
				var hl := _label(String(g.cols[c].label), 15, Color(g.cols[c].color), false)
				hl.custom_minimum_size = Vector2(160, 30)
				hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				grid.add_child(hl)
			for r in 3:
				var rl := _label(String(g.rows[r].label), 15, Color(g.rows[r].color), false)
				rl.custom_minimum_size = Vector2(170, 104)
				rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				rl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				grid.add_child(rl)
				for c in 3:
					var i := r * 3 + c
					var cell: Dictionary = cells[i]
					var b := Button.new()
					b.custom_minimum_size = Vector2(160, 104)
					b.focus_mode = Control.FOCUS_NONE
					grid.add_child(b)
					if cell.id == "":
						b.text = "+"
						b.add_theme_font_size_override("font_size", 30)
						b.disabled = st.finished
						b.pressed.connect(func():
							act[0] = "pick:%d" % i
							m.queue_free())
					else:
						b.text = "\n\n\n\n%s\n%s" % [DB.DEFS[cell.id].name, "answer" if cell.revealed else "%d%% rarity" % int(cell.rarity)]
						b.add_theme_font_size_override("font_size", 12)
						b.modulate = Color("#80deea") if cell.revealed else (Color("#ffd54f") if int(cell.rarity) <= int(g.G.rare_pct) else Color("#b9f6ca"))
						var ic := TextureRect.new()
						ic.texture = _frame_tex(String(cell.id), "")
						ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
						ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
						ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
						ic.position = Vector2(52, 4)
						ic.size = Vector2(56, 56)
						ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
						b.add_child(ic)
			v.add_child(_label(String(msg[0]), 14, msg[1], false))
			var h := HBoxContainer.new()
			v.add_child(h)
			if st.finished:
				_button("Copy result", h, func():
					var lines := ["Poké Grid %s  %d/9  rarity %d" % ["practice" if practice else today, filled.call(), score.call()]]
					for r in 3:
						var row := ""
						for c in 3:
							var e: Dictionary = cells[r * 3 + c]
							row += "⬛" if e.revealed or e.id == "" else ("🟨" if int(e.rarity) <= int(g.G.rare_pct) else "🟩")
						lines.append(row)
					DisplayServer.clipboard_set("\n".join(lines))
					toast("Copied to the clipboard"))
			else:
				_button("Give up (show answers)", h, func():
					act[0] = "giveup"
					m.queue_free())
			_button("Daily grid" if practice else "Practice grid", h, func():
				act[0] = "switch"
				m.queue_free())
			if practice:
				_button("New practice grid", h, func():
					act[0] = "new"
					m.queue_free())
			_button("Back", h, func():
				act[0] = "back"
				m.queue_free(), true))
		while act[0] == "":
			await get_tree().process_frame
		if act[0] == "back":
			save.call()
			return
		if act[0] in ["switch", "new"]:
			save.call()
			critter_grid(not practice if act[0] == "switch" else true)
			return
		if act[0] == "giveup":
			finish.call()
			msg = ["Here are answers for the empty cells (in blue).", Color("#80deea")]
			save.call()
			continue
		# pick a critter for a cell
		var ci := int(String(act[0]).get_slice(":", 1))
		var r := ci / 3
		var c := ci % 3
		var chosen := [""]
		_modal(func(v: VBoxContainer, m: Control):
			v.add_child(_label("%s  ×  %s" % [g.rows[r].label, g.cols[c].label], 20, Color("#ffd54f")))
			var le := LineEdit.new()
			le.placeholder_text = "Type a Pokémon's name..."
			le.custom_minimum_size = Vector2(420, 0)
			v.add_child(le)
			var sc := ScrollContainer.new()
			sc.custom_minimum_size = Vector2(440, 360)
			sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			v.add_child(sc)
			var list := VBoxContainer.new()
			list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sc.add_child(list)
			var used := cells.map(func(e): return e.id)
			var names: Array = g.pool.duplicate()
			names.sort_custom(func(a, b): return String(DB.DEFS[a].name) < String(DB.DEFS[b].name))
			var fill := func(q: String):
				for ch in list.get_children():
					ch.queue_free()
				for k in names:
					if q != "" and not String(DB.DEFS[k].name).to_lower().contains(q.to_lower()):
						continue
					var nb := _button(String(DB.DEFS[k].name) + ("   (already on the grid)" if k in used else ""), list, func():
						chosen[0] = k
						m.queue_free())
					nb.disabled = k in used
					nb.alignment = HORIZONTAL_ALIGNMENT_LEFT
			fill.call("")
			le.text_changed.connect(fill)
			le.text_submitted.connect(func(_t):
				for ch in list.get_children():
					if ch is Button and not ch.disabled and not ch.is_queued_for_deletion():
						ch.pressed.emit()
						return)
			le.grab_focus.call_deferred()
			_button("Cancel", v, func():
				chosen[0] = "-"
				m.queue_free()))
		while chosen[0] == "":
			await get_tree().process_frame
		if chosen[0] == "-":
			continue
		var k: String = chosen[0]
		if st.tries > 0:
			st.tries -= 1
		if g.fits(k, g.rows[r]) and g.fits(k, g.cols[c]):
			cells[ci] = {"id": k, "rarity": g.rarity(k, r, c), "revealed": false}
			Sfx.play("catch_jingle")
			msg = ["%s fits! (%d%% rarity)" % [DB.DEFS[k].name, int(cells[ci].rarity)], Color("#69f0ae")]
		else:
			Sfx.play("charm_break")
			msg = ["%s doesn't fit %s × %s." % [DB.DEFS[k].name, g.rows[r].label, g.cols[c].label], Color("#ff6b6b")]
		if filled.call() == 9 or st.tries == 0:
			var won: bool = filled.call() == 9
			finish.call()
			msg = ["Grid complete! Rarity %d." % score.call(), Color("#ffd54f")] if won else ["Out of tries: %d/9. Answers for the rest are in blue." % filled.call(), Color("#ff8a80")]
		save.call()
