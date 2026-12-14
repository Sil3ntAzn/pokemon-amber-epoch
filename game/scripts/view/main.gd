extends Control
## Title screen, shop phase UI and the round loop (8 trainers). Rules live in core/shop.gd.

const Cinematic := preload("res://scripts/view/cinematic.gd")
const Card := preload("res://scripts/view/card.gd")
const BattleScreen := preload("res://scripts/view/battle_screen.gd")
const DEMO := preload("res://scripts/view/demo.gd")
const DISCLAIMER := "Kindlewild is a free, non-commercial fan project inspired by monster-battling games. It is not affiliated with or endorsed by Nintendo, Game Freak, Creatures Inc. or The Pokémon Company."


class DropRow:
	extends HBoxContainer
	var main: Node
	var zone := ""
	func _can_drop_data(_p, d) -> bool:
		return main.can_drop(d, zone, -1)
	func _drop_data(_p, d) -> void:
		main.drop(d, zone, -1)


var players: Array = []
var me: Shop.PlayerState
var turn := 0
var phase := "title"
var sel := {}
var pairs: Array = []
var next_opp: Shop.PlayerState
var last_opp: Shop.PlayerState
var seen := {}

var game_root: Control
var shop_row: DropRow
var board_row: DropRow
var hand_row: DropRow
var lb_box: VBoxContainer
var info_txt: RichTextLabel
var info_acts: HBoxContainer
var stat_labels := {}
var up_btn: Button
var roll_btn: Button
var frz_btn: Button
var end_btn: Button
var shop_note: Label
var board_ct: Label
var hand_ct: Label
var toasts: VBoxContainer
var modal: Control
var overlay: Control
static var start_mode := "circuit"   # set by the Adventure title screen: circuit | demo
var mode := "circuit"         # "circuit" (Circuit Exhibition) or "story"
var story: Story
var story_shopped := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = _make_theme()
	Data.toast.connect(toast)
	var bg := ColorRect.new()
	bg.color = Color("#12142a")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	toasts = VBoxContainer.new()
	toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toasts.alignment = BoxContainer.ALIGNMENT_END
	toasts.position = Vector2(340, 560)
	toasts.size = Vector2(600, 140)
	toasts.z_index = 50
	add_child(toasts)
	if start_mode == "demo":
		_demo()
	else:
		new_game()


# ------------------------------------------------------------------ theme

func _make_theme() -> Theme:
	var th := Theme.new()
	th.default_font = Data.font_body
	th.default_font_size = 15
	var mk := func(col: Color) -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = col
		s.set_corner_radius_all(9)
		s.content_margin_left = 12
		s.content_margin_right = 12
		s.content_margin_top = 5
		s.content_margin_bottom = 7
		s.border_width_bottom = 3
		s.border_color = col.darkened(0.45)
		return s
	th.set_stylebox("normal", "Button", mk.call(Color("#2c3166")))
	th.set_stylebox("hover", "Button", mk.call(Color("#3a4080")))
	th.set_stylebox("pressed", "Button", mk.call(Color("#232856")))
	th.set_stylebox("disabled", "Button", mk.call(Color("#1e2146")))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_color("font_color", "Button", Color("#eef0ff"))
	th.set_color("font_disabled_color", "Button", Color("#6a6f9f"))
	th.set_font("font", "Button", Data.font_display)
	th.set_color("font_color", "Label", Color("#eef0ff"))
	var tt := StyleBoxFlat.new()
	tt.bg_color = Color("#0c0e20")
	tt.set_content_margin_all(8)
	th.set_stylebox("panel", "TooltipPanel", tt)
	return th


func _btn(text: String, parent: Node, cb: Callable, col := Color()) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	if col != Color():
		for st in ["normal", "hover", "pressed"]:
			var s: StyleBoxFlat = theme.get_stylebox(st, "Button").duplicate()
			s.bg_color = col if st == "normal" else (col.lightened(0.12) if st == "hover" else col.darkened(0.1))
			s.border_color = col.darkened(0.45)
			b.add_theme_stylebox_override(st, s)
		b.add_theme_color_override("font_color", Color("#2a1d00") if col.get_luminance() > 0.5 else Color.WHITE)
	b.pressed.connect(func():
		Sfx.play("click")
		cb.call())
	parent.add_child(b)
	return b


func _label(text: String, size: int, col := Color("#eef0ff"), display := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if display:
		l.add_theme_font_override("font", Data.font_display)
	return l


func _panel(col: Color, border: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(12)
	s.set_content_margin_all(8)
	p.add_theme_stylebox_override("panel", s)
	return p


# ------------------------------------------------------------------ title

func _clear() -> void:
	for ch in get_children():
		if ch is ColorRect or ch == toasts:
			continue
		ch.queue_free()


func _title() -> void:
	get_tree().change_scene_to_file.call_deferred("res://scenes/adventure.tscn")


func _old_title() -> void:
	_clear()
	phase = "title"
	Sfx.music("music_shop")
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	# parade of critters
	var parade := Control.new()
	parade.set_script(preload("res://scripts/view/parade.gd"))
	parade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(parade)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 14)
	root.add_child(v)
	var logo := _label("Kindlewild", 84, Color("#ffcf3f"))
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_theme_constant_override("outline_size", 14)
	logo.add_theme_color_override("font_outline_color", Color("#7a3a00"))
	v.add_child(logo)
	var sub := _label("REAL-TIME AUTO-BATTLE ARENA", 16, Color("#9aa0cf"), false)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var bx := HBoxContainer.new()
	bx.alignment = BoxContainer.ALIGNMENT_CENTER
	bx.add_theme_constant_override("separation", 12)
	v.add_child(bx)
	var sb := _btn("Story", bx, _story_menu, Color("#f5b414"))
	sb.custom_minimum_size = Vector2(150, 52)
	sb.add_theme_font_size_override("font_size", 24)
	var pb := _btn("Circuit Exhibition", bx, new_game)
	pb.custom_minimum_size = Vector2(190, 52)
	var db := _btn("Battle demo", bx, _demo)
	db.custom_minimum_size = Vector2(170, 52)
	var hb := _btn("How to play", bx, func(): show_help(false))
	hb.custom_minimum_size = Vector2(170, 52)
	var mute := _btn("Sound: on", bx, func(): pass)
	mute.custom_minimum_size = Vector2(140, 52)
	mute.pressed.connect(func():
		Sfx.set_muted(not Sfx.muted)
		mute.text = "Sound: off" if Sfx.muted else "Sound: on")
	var disc := Label.new()
	disc.text = DISCLAIMER + "\nFree to play. All creatures, names and art are original."
	disc.autowrap_mode = TextServer.AUTOWRAP_WORD
	disc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	disc.add_theme_font_size_override("font_size", 12)
	disc.add_theme_color_override("font_color", Color("#7d82b3"))
	disc.position = Vector2(140, 660)
	disc.size = Vector2(1000, 50)
	root.add_child(disc)


func _demo() -> void:
	_clear()
	phase = "demo"
	var d := Control.new()
	d.set_script(DEMO)
	add_child(d)
	var back := Button.new()
	back.text = "Menu"
	back.position = Vector2(1180, 690)
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(_title)
	add_child(back)


# ------------------------------------------------------------------ game

func new_game() -> void:
	mode = "circuit"
	DB.reset_uid()
	me = Shop.new_player("You", true)
	players = [me]
	for b in DB.BOTS:
		players.append(Shop.new_player(b.name, false))
	turn = 0
	last_opp = null
	seen = {}
	_build_game_ui()
	next_turn()


func _build_game_ui() -> void:
	_clear()
	Sfx.music("music_shop")
	game_root = Control.new()
	game_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(game_root)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 10)
	game_root.add_child(m)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	m.add_child(col)
	# header
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	col.add_child(head)
	var logo := _label("Kindlewild", 28, Color("#ffcf3f"))
	logo.add_theme_constant_override("outline_size", 6)
	logo.add_theme_color_override("font_outline_color", Color("#7a3a00"))
	logo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(logo)
	for k in ["Round", "HP", "Gold", "Tier"]:
		var p := _panel(Color("#1b1e3d"), Color("#363b6e"))
		var l := _label(k, 17)
		p.add_child(l)
		head.add_child(p)
		stat_labels[k] = l
	_btn("How to play", head, func(): show_help(false))
	_btn("Menu", head, _title)
	# body
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)
	var lbp := _panel(Color("#1b1e3d"), Color("#363b6e"))
	lbp.custom_minimum_size = Vector2(200, 0)
	body.add_child(lbp)
	lb_box = VBoxContainer.new()
	lb_box.add_theme_constant_override("separation", 5)
	lbp.add_child(lb_box)
	var play := VBoxContainer.new()
	play.add_theme_constant_override("separation", 6)
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(play)
	# shop zone
	var z1 := _zone(play, "Tall grass", Color("#1b1e3d"), Color("#363b6e"))
	shop_note = z1[1]
	up_btn = _btn("Upgrade", z1[2], _upgrade, Color("#e8622a"))
	roll_btn = _btn("Reroll", z1[2], _reroll)
	frz_btn = _btn("Freeze", z1[2], _freeze)
	shop_row = z1[3]
	shop_row.zone = "shop"
	var z2 := _zone(play, "Your team", Color("#1d4535"), Color("#2f6b52"))
	board_ct = z2[1]
	board_row = z2[3]
	board_row.zone = "board"
	var z3 := _zone(play, "Bench", Color("#1b1e3d"), Color("#363b6e"))
	hand_ct = z3[1]
	hand_row = z3[3]
	hand_row.zone = "hand"
	# info + battle button
	var ib := HBoxContainer.new()
	ib.add_theme_constant_override("separation", 8)
	play.add_child(ib)
	var ip := _panel(Color("#1b1e3d"), Color("#363b6e"))
	ip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ip.custom_minimum_size = Vector2(0, 74)
	ib.add_child(ip)
	var ih := HBoxContainer.new()
	ip.add_child(ih)
	info_txt = RichTextLabel.new()
	info_txt.bbcode_enabled = true
	info_txt.fit_content = true
	info_txt.scroll_active = false
	info_txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_txt.add_theme_font_size_override("normal_font_size", 13)
	info_txt.add_theme_font_size_override("bold_font_size", 15)
	info_txt.add_theme_font_override("bold_font", Data.font_display)
	ih.add_child(info_txt)
	info_acts = HBoxContainer.new()
	info_acts.alignment = BoxContainer.ALIGNMENT_END
	ih.add_child(info_acts)
	end_btn = _btn("Battle!", ib, end_turn, Color("#f5b414"))
	end_btn.custom_minimum_size = Vector2(150, 74)
	end_btn.add_theme_font_size_override("font_size", 26)


func _zone(parent: Node, title: String, col: Color, border: Color) -> Array:
	var p := _panel(col, border)
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	h.add_child(_label(title, 18))
	var note := _label("", 12, Color("#9aa0cf"), false)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(note)
	var acts := HBoxContainer.new()
	h.add_child(acts)
	var row := DropRow.new()
	row.main = self
	row.custom_minimum_size = Vector2(0, 128)
	row.add_theme_constant_override("separation", 6)
	v.add_child(row)
	return [p, note, acts, row]


func next_turn() -> void:
	turn += 1
	phase = "shop"
	sel = {}
	for p in players:
		if p.alive:
			Shop.start_turn(p, turn)
	_pair_up()
	Sfx.music("music_shop")
	render()


func _pair_up() -> void:
	var alive := players.filter(func(p): return p.alive)
	var bots := alive.filter(func(p): return not p.human)
	var opts := bots.filter(func(p): return p != last_opp)
	if opts.is_empty():
		opts = bots
	var opp: Shop.PlayerState = DB.pick(opts)
	var rest := DB.shuffled(bots.filter(func(p): return p != opp))
	pairs = [[me, opp]]
	while rest.size() >= 2:
		pairs.append([rest.pop_back(), rest.pop_back()])
	if rest.size() > 0:
		pairs.append([rest.pop_back(), null])
	next_opp = opp


# ------------------------------------------------------------------ render

func render() -> void:
	if phase != "shop":
		return
	stat_labels.Round.text = "Round %d" % turn
	stat_labels.HP.text = "HP %d" % me.hp
	stat_labels.Gold.text = "Gold %d/%d" % [me.gold, me.max_gold]
	stat_labels.Tier.text = "Tier %d" % me.tier
	up_btn.text = "Max tier" if me.tier >= 6 else "Tier %d  (%d)" % [me.tier + 1, me.up_cost]
	up_btn.disabled = me.tier >= 6 or me.gold < me.up_cost
	up_btn.visible = mode == "circuit"
	if mode == "story":
		stat_labels.Round.text = story.current_chapter().island
		stat_labels.HP.text = "Badges %d" % story.badges.size()
		end_btn.text = _story_battle_label()
	roll_btn.text = "Reroll  (%d)" % int(DB.RULES.reroll_cost)
	roll_btn.disabled = me.gold < int(DB.RULES.reroll_cost)
	frz_btn.text = "Frozen" if me.frozen else "Freeze"
	shop_note.text = "  tier %d  ·  %d critters  ·  catch for %d gold" % [me.tier, int(DB.RULES.shop_size[me.tier]), int(DB.RULES.buy_cost)]
	board_ct.text = "  %d/%d  ·  left side lines up at the front" % [me.board.size(), int(DB.RULES.board_max)]
	hand_ct.text = "  %d/%d" % [me.hand.size(), int(DB.RULES.hand_max)]
	_fill(shop_row, me.shop, "shop", int(DB.RULES.buy_cost))
	_fill(board_row, me.board, "board", 0)
	_fill(hand_row, me.hand, "hand", 0)
	_render_lb()
	_render_info()


func _fill(row: HBoxContainer, list: Array, zone: String, price: int) -> void:
	for ch in row.get_children():
		ch.queue_free()
	for i in list.size():
		var cd := Card.new()
		cd.setup(list[i], zone, i, self, price)
		cd.selected = not sel.is_empty() and sel.zone == zone and sel.idx == i
		cd.clicked.connect(_on_card)
		cd.double_clicked.connect(_on_card_double)
		row.add_child(cd)
		if not seen.has(list[i].uid):
			seen[list[i].uid] = true
			cd.scale = Vector2(0.4, 0.4)
			cd.modulate.a = 0.0
			var tw := cd.create_tween().set_parallel()
			tw.tween_property(cd, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(i * 0.04)
			tw.tween_property(cd, "modulate:a", 1.0, 0.2).set_delay(i * 0.04)
	if zone == "board":
		for i in int(DB.RULES.board_max) - list.size():
			var slot := Panel.new()
			slot.custom_minimum_size = Card.SIZE
			var s := StyleBoxFlat.new()
			s.bg_color = Color(1, 0.81, 0.25, 0.06) if (not sel.is_empty() and sel.zone == "hand" and i == 0) else Color(0, 0, 0, 0)
			s.border_color = Color(1, 1, 1, 0.14)
			s.set_border_width_all(2)
			s.set_corner_radius_all(10)
			slot.add_theme_stylebox_override("panel", s)
			slot.mouse_filter = Control.MOUSE_FILTER_PASS
			slot.gui_input.connect(func(e):
				if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not sel.is_empty() and sel.zone == "hand":
					_play_sel(me.board.size()))
			row.add_child(slot)
	if zone == "hand" and list.is_empty():
		row.add_child(_label("Caught critters wait here until you put them on your team.", 13, Color("#9aa0cf"), false))


func _render_lb() -> void:
	for ch in lb_box.get_children():
		ch.queue_free()
	if mode == "story":
		_render_story_panel()
		return
	lb_box.add_child(_label("TRAINERS", 15, Color("#9aa0cf")))
	var ps := players.duplicate()
	ps.sort_custom(func(a, b):
		if a.alive != b.alive:
			return a.alive
		if a.hp != b.hp:
			return a.hp > b.hp
		return a.place < b.place)
	for p in ps:
		var row := _panel(Color("#22264c"), Color("#ffcf3f") if p.human else (Color("#ff8a3d") if p == next_opp else Color("#22264c")))
		if not p.alive:
			row.modulate = Color(1, 1, 1, 0.35)
		lb_box.add_child(row)
		var h := HBoxContainer.new()
		row.add_child(h)
		var tex := Data.trainer_tex(p.name)
		var av := TextureRect.new()
		av.custom_minimum_size = Vector2(34, 40)
		av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		av.texture = tex
		h.add_child(av)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 1)
		h.add_child(v)
		var top := HBoxContainer.new()
		v.add_child(top)
		var nm := _label(p.name + ("  NEXT" if p == next_opp else ""), 12, Color("#ffb36b") if p == next_opp else Color.WHITE, false)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.clip_text = true
		top.add_child(nm)
		top.add_child(_label(str(p.hp) if p.alive else "#%d" % p.place, 13, Color("#ff8fa0")))
		v.add_child(_label("Tier %d" % p.tier, 11, Color("#ffcf3f"), false))
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 5)
		bar.max_value = DB.RULES.start_hp
		bar.value = maxi(0, p.hp)
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color("#ff4f6d")
		bar.add_theme_stylebox_override("fill", fill)
		var bgs := StyleBoxFlat.new()
		bgs.bg_color = Color("#0c0e20")
		bar.add_theme_stylebox_override("background", bgs)
		v.add_child(bar)


func _cur() -> Critter:
	if sel.is_empty():
		return null
	var list: Array = me.shop if sel.zone == "shop" else (me.hand if sel.zone == "hand" else me.board)
	return list[sel.idx] if sel.idx < list.size() else null


func _render_info() -> void:
	for ch in info_acts.get_children():
		ch.queue_free()
	var u := _cur()
	if u == null:
		sel = {}
		var foe := "%s · tier %d · %d HP" % [next_opp.name, next_opp.tier, next_opp.hp] if next_opp else "-"
		if mode == "story":
			info_txt.text = "[b]%s[/b]\n[color=#9aa0cf]%s Drag critters between rows, or click to select. %s stays on your team all game.[/color]" % [story.current_chapter().title, _story_goal(), story.pip_name]
			return
		info_txt.text = "[b]Round %d: build your team[/b]\n[color=#9aa0cf]Next foe: %s. Drag critters between rows, or click to select. Winners deal damage equal to their tier plus the tiers of their surviving critters.[/color]" % [turn, foe]
		return
	var d: Dictionary = DB.DEFS[u.id]
	var kws := ""
	for k in u.keywords():
		kws += " [b]%s[/b] %s" % [DB.KW[k].name, DB.KW[k].help]
	var ty: Dictionary = DB.TYPES[u.type]
	var sig := ""
	if d.has("signature"):
		var mv: Dictionary = DB.MOVES[d.signature]
		sig = "  Signature: [color=#ffe680]%s[/color]." % mv.name
	var tr := ""
	if d.has("trait"):
		tr = "  Trait: [color=#9fd0ff]%s[/color] %s" % [DB.TRAITS[d.trait].name, DB.TRAITS[d.trait].text]
	info_txt.text = "[b]%s%s[/b] [color=#9aa0cf]· [color=%s]%s[/color] · tier %d · %d/%d[/color]\n%s%s%s%s\n[color=#9aa0cf]%s. Dodge %d%%. Super effective against %s.%s[/color]" % [
		"Golden " if u.gold else "", u.name, ty.color, u.type, u.tier, u.atk, u.hp,
		d.text, " (doubled)" if u.gold and d.text != "" else "", kws, sig + tr,
		ty.style, int(ty.dodge * 100), ", ".join(DB.strong_against(u.type)), " Play it to get a bonus critter from the next tier." if u.reward else ""]
	match sel.zone:
		"shop":
			var b := _btn("Catch · %d" % int(DB.RULES.buy_cost), info_acts, func(): _buy(sel.idx), Color("#f5b414"))
			b.disabled = me.gold < int(DB.RULES.buy_cost) or me.hand.size() >= int(DB.RULES.hand_max)
		"hand":
			var b := _btn("Send to team", info_acts, func(): _play_sel(me.board.size()), Color("#f5b414"))
			b.disabled = me.board.size() >= int(DB.RULES.board_max)
		"board":
			var l := _btn("<", info_acts, func(): _swap(sel.idx, sel.idx - 1))
			l.disabled = sel.idx == 0
			var r := _btn(">", info_acts, func(): _swap(sel.idx, sel.idx + 1))
			r.disabled = sel.idx >= me.board.size() - 1
			_btn("Release · +%d" % int(DB.RULES.sell_gold), info_acts, func(): _sell(sel.idx), Color("#e8622a"))


# ------------------------------------------------------------------ actions

func _on_card(cd) -> void:
	if phase != "shop":
		return
	Sfx.play("click")
	if not sel.is_empty() and sel.zone == "hand" and cd.zone == "board":
		_play_sel(cd.idx)
		return
	if not sel.is_empty() and sel.zone == "board" and cd.zone == "board" and sel.idx != cd.idx:
		_swap(sel.idx, cd.idx)
		sel = {}
		render()
		return
	if not sel.is_empty() and sel.zone == cd.zone and sel.idx == cd.idx:
		sel = {}
	else:
		sel = {"zone": cd.zone, "idx": cd.idx}
	render()


func _on_card_double(cd) -> void:
	if phase != "shop":
		return
	if cd.zone == "shop":
		_buy(cd.idx)
	elif cd.zone == "hand":
		sel = {"zone": "hand", "idx": cd.idx}
		_play_sel(me.board.size())


func _buy(i: int) -> void:
	if Shop.buy(me, i):
		Sfx.play("buy")
		sel = {}
	else:
		toast("Not enough gold." if me.gold < int(DB.RULES.buy_cost) else "Your bench is full.")
	render()


func _play_sel(pos: int) -> void:
	if sel.is_empty() or sel.zone != "hand":
		return
	if Shop.play(me, sel.idx, pos):
		Sfx.play("play")
		sel = {}
	else:
		toast("Your team is full (%d). Release a critter first." % int(DB.RULES.board_max))
	render()


func _sell(i: int) -> void:
	Shop.sell(me, i)
	Sfx.play("sell")
	sel = {}
	render()


func _swap(a: int, b: int) -> void:
	if b < 0 or b >= me.board.size():
		return
	var tmp = me.board[a]
	me.board[a] = me.board[b]
	me.board[b] = tmp
	if not sel.is_empty():
		sel.idx = b
	Sfx.play("click")
	render()


func _upgrade() -> void:
	if Shop.upgrade(me):
		Sfx.play("upgrade")
		toast("Tier %d! Stronger critters appear in the grass." % me.tier)
	render()


func _reroll() -> void:
	if Shop.refresh(me):
		Sfx.play("roll")
	sel = {}
	render()


func _freeze() -> void:
	me.frozen = not me.frozen
	Sfx.play("freeze")
	render()


func can_drop(d, zone: String, _idx: int) -> bool:
	if phase != "shop" or typeof(d) != TYPE_DICTIONARY or not d.has("card"):
		return false
	match [d.zone, zone]:
		["shop", "hand"], ["shop", "board"]:
			return true
		["hand", "board"], ["board", "board"], ["board", "shop"]:
			return true
	return false


func drop(d, zone: String, idx: int) -> void:
	match [d.zone, zone]:
		["shop", "hand"], ["shop", "board"]:
			_buy(d.idx)
		["hand", "board"]:
			sel = {"zone": "hand", "idx": d.idx}
			_play_sel(idx if idx >= 0 else me.board.size())
		["board", "board"]:
			var u = me.board[d.idx]
			me.board.remove_at(d.idx)
			var to := idx if idx >= 0 else me.board.size()
			me.board.insert(mini(to, me.board.size()), u)
			sel = {}
			Sfx.play("click")
			render()
		["board", "shop"]:
			_sell(d.idx)


func toast(m: String) -> void:
	var p := _panel(Color(0, 0, 0, 0.8), Color("#ffcf3f"))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := _label(m, 14, Color.WHITE, false)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	toasts.add_child(p)
	Sfx.play("toast")
	var tw := p.create_tween()
	tw.tween_interval(2.2)
	tw.tween_property(p, "modulate:a", 0.0, 0.4)
	tw.tween_callback(p.queue_free)


# ------------------------------------------------------------------ battle round

func end_turn() -> void:
	if phase != "shop":
		return
	if mode == "story":
		_story_battle()
		return
	phase = "battle"
	sel = {}
	Shop.end_turn_hooks(me)
	for p in players:
		if p.alive and not p.human:
			Shop.bot_turn(p, turn)
			Shop.end_turn_hooks(p)
	var results := []
	for pr in pairs.slice(1):
		var a: Shop.PlayerState = pr[0]
		var b = pr[1]
		var foe: Shop.PlayerState = b
		if b == null:
			var ghost: Shop.PlayerState = DB.pick(players.filter(func(p): return p.alive and p != a))
			foe = Shop.PlayerState.new()
			foe.name = ghost.name + " (echo)"
			foe.tier = ghost.tier
			foe.board = ghost.board
		var sim := BattleSim.new(a, foe)
		sim.setup_party(2, 2)
		sim.auto_ascend = true
		sim.run_to_end()
		results.append([a, b, sim.winner, sim.damage_to_loser()])
	var opp := next_opp
	last_opp = opp
	Sfx.music("music_battle")
	overlay = BattleScreen.new()
	add_child(overlay)
	var bsim := BattleSim.new(me, opp)
	bsim.setup_party(2, 2)   # battles are 1v1 or 2v2; the rest wait on the bench
	overlay.start(bsim, me, opp)
	overlay.closed.connect(func(w, dmg):
		results.append([me, opp, w, dmg])
		_after_battle(results))


func _after_battle(results: Array) -> void:
	overlay.queue_free()
	for r in results:
		if r[2] == 0 and r[1] != null:
			r[1].hp -= r[3]
		elif r[2] == 1:
			r[0].hp -= r[3]
	var elim := players.filter(func(p): return p.alive and p.hp <= 0)
	var alive_after := players.filter(func(p): return p.alive and p.hp > 0).size()
	for p in elim:
		p.alive = false
		p.place = alive_after + 1
	if not me.alive:
		show_end(false)
		return
	if players.filter(func(p): return p.alive).size() == 1:
		show_end(true)
		return
	next_turn()


# ------------------------------------------------------------------ modals

func _modal(build: Callable) -> void:
	if modal:
		modal.queue_free()
	modal = ColorRect.new()
	modal.color = Color(0.02, 0.03, 0.07, 0.8)
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.z_index = 40
	add_child(modal)
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(c)
	var p := _panel(Color("#1b1e3d"), Color("#363b6e"))
	p.custom_minimum_size = Vector2(640, 0)
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	build.call(v)


func _close_modal() -> void:
	if modal:
		modal.queue_free()
		modal = null


func show_help(_first: bool) -> void:
	_modal(func(v: VBoxContainer):
		v.add_child(_label("How to play", 34, Color("#ffcf3f")))
		var t := RichTextLabel.new()
		t.bbcode_enabled = true
		t.fit_content = true
		t.custom_minimum_size = Vector2(620, 0)
		t.add_theme_font_size_override("normal_font_size", 14)
		var chart := ""
		for ty in DB.TYPES:
			chart += "[color=%s]%s[/color] beats %s   " % [DB.TYPES[ty].color, ty, ", ".join(DB.strong_against(ty))]
		var kw := ""
		for k in DB.KW:
			kw += "[b]%s[/b]: %s\n" % [DB.KW[k].name, DB.KW[k].help]
		t.text = ("Eight trainers, one arena. Each round you shop for critters, then your team fights another trainer in a real-time battle. Last trainer standing wins.\n\n" +
			"• [b]Catch[/b] critters for %d gold, [b]release[/b] one for %d. Reroll for %d or freeze the grass to keep it.\n" % [int(DB.RULES.buy_cost), int(DB.RULES.sell_gold), int(DB.RULES.reroll_cost)] +
			"• You get 3 gold on round 1 and one more each round, up to %d. [b]Upgrade your tier[/b] for stronger critters; the price drops each round.\n" % int(DB.RULES.max_gold) +
			"• Battles are live: critters move, keep their range, [b]dodge[/b] (a quick sidestep), raise a [b]guard[/b] (a shield that wears down) and [b]clash[/b] when attacks meet. Energy fills over time and unleashes each critter's [b]signature move[/b].\n" +
			"• Moves can cause Burn, Shock, Sleep, Poison, Root, Daze or Fear, and raise or lower Attack, Defense and Speed. Each arena has its own weather.\n" +
			"• Three copies of a critter evolve into a golden one with double stats and effects; playing it gives a bonus critter from the next tier.\n" +
			"• The loser takes damage equal to the winner's tier plus the tiers of their surviving critters. Everyone starts at %d.\n\n" % int(DB.RULES.start_hp) +
			"[b]Type advantage[/b] (x1.5): " + chart + "\n\n" + kw)
		v.add_child(t)
		var dl := _label(DISCLAIMER, 11, Color("#7d82b3"), false)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD
		dl.custom_minimum_size = Vector2(620, 0)
		v.add_child(dl)
		_btn("Got it", v, _close_modal, Color("#f5b414")))


func show_end(won: bool) -> void:
	phase = "over"
	Sfx.music("")
	Sfx.play("champion" if won else "gameover")
	_modal(func(v: VBoxContainer):
		v.add_child(_label("Champion!" if won else "Knocked out", 40, Color("#ffcf3f")))
		var msg := "Every rival trainer has fallen. Your team is the best in the arena." if won else "You finished in place #%d of 8 on round %d." % [me.place, turn]
		v.add_child(_label(msg, 16, Color.WHITE, false))
		var team := ", ".join(me.board.map(func(c): return c.name + (" (gold)" if c.gold else "")))
		var tl := _label("Final team: " + (team if team != "" else "none"), 14, Color("#9aa0cf"), false)
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD
		tl.custom_minimum_size = Vector2(620, 0)
		v.add_child(tl)
		var h := HBoxContainer.new()
		v.add_child(h)
		_btn("Play again", h, func():
			_close_modal()
			new_game(), Color("#f5b414"))
		_btn("Menu", h, func():
			_close_modal()
			_title()))


# ================================================================== STORY MODE

func _story_menu() -> void:
	Story.load_data()
	var saved := Story.has_save()
	_modal(func(v: VBoxContainer):
		v.add_child(_label("The Resonance Circuit", 34, Color("#ffcf3f")))
		var t := _label("A newcomer arrives in the Kindle Isles with one critter and no badge. Six islands, six Wardens, and something old waking under every arena.", 15, Color.WHITE, false)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD
		t.custom_minimum_size = Vector2(620, 0)
		v.add_child(t)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		v.add_child(h)
		if saved:
			var s2 := Story.load_save()
			var where: String = "the end" if s2 == null or s2.is_finished() else s2.current_chapter().title
			_btn("Continue: " + where, h, func():
				_close_modal()
				_story_start(Story.load_save()), Color("#f5b414"))
		_btn("New story" if not saved else "Start over", h, func():
			_close_modal()
			Story.delete_save()
			_story_start(Story.start_new()))
		_btn("Back", h, _close_modal))


func _story_start(s: Story) -> void:
	if s == null:
		s = Story.start_new()
	story = s
	mode = "story"
	me = story.player
	players = [me]
	seen = {}
	story_shopped = false
	_story_go()


## Runs whatever the current story step asks for.
func _story_go() -> void:
	var st := story.current_step()
	match st.do:
		"scene":
			_dialogue(story.scene_lines(st.id), func():
				story.advance()
				_story_go())
		"starter":
			_starter_pick()
		"rounds":
			if story.round_i >= int(st.count):
				story.advance()
				_story_go()
			else:
				_story_shop()
		"battle":
			if st.get("shop", true) and not story_shopped:
				_story_shop()
			else:
				_story_battle()
		"reward":
			var msg := story.apply_reward(st)
			Sfx.play("evolve")
			story.advance()
			_modal(func(v: VBoxContainer):
				v.add_child(_label("Reward", 34, Color("#ffcf3f")))
				var l := _label(msg, 16, Color.WHITE, false)
				l.autowrap_mode = TextServer.AUTOWRAP_WORD
				l.custom_minimum_size = Vector2(620, 0)
				v.add_child(l)
				if st.has("primal"):
					var cd := Card.new()
					cd.setup(Critter.make(st.primal), "reward", 0, self)
					v.add_child(cd)
				_btn("Continue", v, func():
					_close_modal()
					_story_go(), Color("#f5b414")))
		"finished":
			Sfx.music("music_shop")
			Sfx.play("champion")
			_clear()
			_modal(func(v: VBoxContainer):
				v.add_child(_label("The End", 40, Color("#ffcf3f")))
				var l := _label("You calmed every Primal in the Kindle Isles. Badges: %s.\nPrimals with you: %s.\n\n%s" % [", ".join(story.badges), ", ".join(story.primals.map(func(x): return DB.DEFS[x].name)), DISCLAIMER], 14, Color.WHITE, false)
				l.autowrap_mode = TextServer.AUTOWRAP_WORD
				l.custom_minimum_size = Vector2(620, 0)
				v.add_child(l)
				_btn("Title screen", v, func():
					_close_modal()
					_title(), Color("#f5b414")))


func _story_goal() -> String:
	var st := story.current_step()
	match st.do:
		"rounds":
			return "Circuit match %d of %d on %s." % [story.round_i + 1, int(st.count), story.current_chapter().island]
		"battle":
			var e: Dictionary = Story.ENC[st.encounter]
			var extra := ""
			match e.get("rule", ""):
				"survive":
					extra = " Hold out for %d seconds." % int(e.timer)
				"protect":
					extra = " Keep the three lost ghosts safe."
				"hazard":
					extra = " Lightning marks will strike the arena: critters step out of them."
				"duo":
					extra = " Rowan fights beside you. Break its Guard to hurt it."
				"all_alive":
					extra = " Every one of your critters must survive."
				"aurelith":
					extra = " Hold on until the Resonance takes hold."
			return "Next: %s.%s" % [String(e.name).replace("{rival}", story.rival_name), extra]
	return ""


func _story_battle_label() -> String:
	var st := story.current_step()
	if st.do == "battle":
		var e: Dictionary = Story.ENC[st.encounter]
		return "Face %s!" % e.name.get_slice(" ", e.name.get_slice_count(" ") - 1) if e.get("kind", "") == "warden" else "Go!"
	return "Battle!"


func _story_shop() -> void:
	story.shop_visit()
	if story.current_step().do == "battle":
		story_shopped = true
	phase = "shop"
	sel = {}
	_build_game_ui()
	Sfx.music("music_shop")
	render()


func _story_battle() -> void:
	phase = "battle"
	sel = {}
	Shop.end_turn_hooks(me)
	var st := story.current_step()
	var sim: BattleSim
	var foe: Shop.PlayerState
	if st.do == "rounds":
		foe = story.circuit_opponent(st)
		sim = story.make_sim(foe, story.arena_def(story.current_chapter().arena))
	else:
		var e := story.encounter(st.encounter)
		foe = e.enemy
		sim = story.make_sim(foe, e.arena, e.enc, e.allies, e.protect)
	if me.board.is_empty():
		toast("Put at least one critter on your team first.")
		phase = "shop"
		return
	var music := "music_battle"
	if st.do == "battle":
		var ed: Dictionary = Story.ENC[st.encounter]
		music = String(ed.get("music", "music_boss" if ed.get("kind", "") in ["talon", "boss", "primal"] else "music_battle"))
		await _story_intro(ed)
	Sfx.music(music)
	if overlay:
		overlay.queue_free()
	overlay = BattleScreen.new()
	add_child(overlay)
	overlay.start(sim, me, foe, "Continue", false)
	overlay.closed.connect(func(w, _d): _story_after(w))


func _story_after(w: int) -> void:
	overlay.queue_free()
	overlay = null
	var st := story.current_step()
	if w == 0:
		story.wins += 1
	else:
		story.losses += 1
	if st.do == "rounds":
		toast("Circuit match won!" if w == 0 else "Circuit match lost. Keep building your team.")
		story.round_i += 1
		story.save()
		_story_go()
		return
	var must: bool = Story.ENC[st.encounter].get("must_win", true)
	if w == 0 or not must:
		story_shopped = false
		story.advance()
		_story_go()
		return
	_modal(func(v: VBoxContainer):
		v.add_child(_label("Not this time", 34, Color("#ffcf3f")))
		var l := _label("Your team needs another try. Visit the tall grass to change your team, or go again right away.", 15, Color.WHITE, false)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.custom_minimum_size = Vector2(620, 0)
		v.add_child(l)
		var h := HBoxContainer.new()
		v.add_child(h)
		_btn("Back to the shop", h, func():
			_close_modal()
			_story_shop(), Color("#f5b414"))
		_btn("Try again now", h, func():
			_close_modal()
			_story_battle()))


func _render_story_panel() -> void:
	var ch := story.current_chapter()
	var t := _label(ch.title, 15, Color("#ffcf3f"))
	t.autowrap_mode = TextServer.AUTOWRAP_WORD
	t.custom_minimum_size = Vector2(180, 0)
	lb_box.add_child(t)
	var goal := _label(_story_goal(), 12, Color.WHITE, false)
	goal.autowrap_mode = TextServer.AUTOWRAP_WORD
	goal.custom_minimum_size = Vector2(180, 0)
	lb_box.add_child(goal)
	lb_box.add_child(_label("BADGES", 13, Color("#9aa0cf")))
	if story.badges.is_empty():
		lb_box.add_child(_label("none yet", 12, Color("#7d82b3"), false))
	for b in story.badges:
		lb_box.add_child(_label("• " + b, 12, Color("#ffe680"), false))
	lb_box.add_child(_label("PRIMALS", 13, Color("#9aa0cf")))
	if story.primals.is_empty():
		lb_box.add_child(_label("none yet", 12, Color("#7d82b3"), false))
	for pid in story.primals:
		lb_box.add_child(_label("• " + DB.DEFS[pid].name, 12, Color("#ffb06b"), false))
	lb_box.add_child(_label("Shop tier %d" % me.tier, 13, Color("#9aa0cf")))
	lb_box.add_child(_label("Record %d-%d" % [story.wins, story.losses], 12, Color("#9aa0cf"), false))


func _starter_pick() -> void:
	_clear()
	_modal(func(v: VBoxContainer):
		v.add_child(_label("Choose your first critter", 30, Color("#ffcf3f")))
		var l := _label("It stays on your team for the whole story.", 14, Color("#9aa0cf"), false)
		v.add_child(l)
		var h := HBoxContainer.new()
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_theme_constant_override("separation", 24)
		v.add_child(h)
		for cid in Story.CH.starters:
			var col := VBoxContainer.new()
			h.add_child(col)
			var cd := Card.new()
			cd.setup(Critter.make(cid), "starter", 0, self)
			col.add_child(cd)
			var d: Dictionary = DB.DEFS[cid]
			var tl := _label(DB.TYPES[d.type].style, 11, Color("#9aa0cf"), false)
			col.add_child(tl)
			_btn(d.name, col, func():
				_close_modal()
				Sfx.play("evolve")
				story.choose_starter(cid)
				_name_rival(), Color("#f5b414")))


## Full-screen dialogue: portrait, name, typewriter text. Click / Enter / Space to continue.
func _dialogue(lines: Array, done: Callable) -> void:
	_clear()
	phase = "dialogue"
	if lines.is_empty():
		done.call()
		return
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var bg := TextureRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.texture = Data.arena_tex(story.current_chapter().arena)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.modulate = Color(0.55, 0.55, 0.7)
	root.add_child(bg)
	var chap := _label(story.current_chapter().title, 22, Color("#ffcf3f"))
	chap.position = Vector2(30, 20)
	root.add_child(chap)
	var box := _panel(Color(0.04, 0.05, 0.12, 0.92), Color("#363b6e"))
	box.position = Vector2(60, 470)
	box.custom_minimum_size = Vector2(1160, 210)
	box.size = Vector2(1160, 210)
	root.add_child(box)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	box.add_child(h)
	var por := TextureRect.new()
	por.custom_minimum_size = Vector2(192, 192)
	por.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	por.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	por.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	h.add_child(por)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var nm := _label("", 24)
	v.add_child(nm)
	var tx := RichTextLabel.new()
	tx.bbcode_enabled = false
	tx.fit_content = true
	tx.scroll_active = false
	tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tx.add_theme_font_size_override("normal_font_size", 20)
	v.add_child(tx)
	var hint := _label("click or press Space", 12, Color("#7d82b3"), false)
	v.add_child(hint)
	var skip := Button.new()
	skip.text = "Skip scene"
	skip.focus_mode = Control.FOCUS_NONE
	skip.position = Vector2(1130, 20)
	root.add_child(skip)
	var state := {"i": 0, "chars": 0.0}
	var show_line := func():
		var ln: Dictionary = lines[state.i]
		nm.text = ln.name
		nm.add_theme_color_override("font_color", Color(ln.color))
		var tex: Texture2D = Data._load_png("res://art/portraits/%s.png" % ln.portrait) if ln.portrait != "" else null
		if tex == null and ln.portrait != "":
			tex = Data.trainer_tex(Story.CAST.get(ln.speaker, {}).get("trainer", ""))
		if ln.speaker == "narrator" and story.pip_name != "":
			tex = null
		por.texture = tex
		por.visible = tex != null
		tx.text = ln.text
		tx.visible_characters = 0
		state.chars = 0.0
		Sfx.play("toast", -8.0)
	var next := func():
		if tx.visible_characters >= 0 and tx.visible_characters < tx.get_total_character_count():
			tx.visible_characters = -1
			return
		state.i += 1
		if state.i >= lines.size():
			root.queue_free()
			done.call()
		else:
			show_line.call()
	show_line.call()
	root.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			next.call())
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	skip.pressed.connect(func():
		root.queue_free()
		done.call())
	root.set_meta("next", next)
	var tw := root.create_tween().set_loops()
	tw.tween_callback(func():
		if tx.visible_characters >= 0:
			tx.visible_characters += 2
			if tx.visible_characters >= tx.get_total_character_count():
				tx.visible_characters = -1).set_delay(0.02)


func _unhandled_input(e: InputEvent) -> void:
	if phase != "dialogue":
		return
	if e.is_action_pressed("ui_accept"):
		for ch in get_children():
			if ch.has_meta("next"):
				ch.get_meta("next").call()
				get_viewport().set_input_as_handled()
				return


## Story battles open like the adventure's: the Team Talon emblem for villains (then the full-body showdown
## for their commanders), the showdown for Wardens, rivals and bosses (encounters.json kind / showdown / sprite).
func _story_intro(e: Dictionary) -> void:
	Data.set_outfit("player_a", "classic")   # Adventure outfits stay in Adventure
	var kind := String(e.get("kind", ""))
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	if kind == "talon":
		await Cinematic.villain(layer)
	if e.get("showdown", false) or kind in ["warden", "rival", "boss"]:
		var col: Color = {"warden": Color("#3f9e4e"), "rival": Color("#d88a2c"), "talon": Color("#8e2c3c"), "boss": Color("#8e2c3c")}.get(kind, Color("#5a4ab8"))
		var title := String(e.get("title", {"warden": "Warden", "rival": "Your rival", "boss": "Boss"}.get(kind, "Trainer")))
		var nm := String(e.get("name", "")).replace("{rival}", story.rival_name)
		await Cinematic.showdown(layer, nm, title, Data.showdown_tex(String(e.get("sprite", "")), nm), Data.showdown_tex("player_a", "you"), col, "You")
	layer.queue_free()


## After the starter: name your rival (like the classic games). Enter or OK keeps the default.
func _name_rival() -> void:
	_modal(func(v: VBoxContainer):
		v.add_child(_label("And what's your name?", 20, Color("#ffcf3f")))
		var me_le := LineEdit.new()
		me_le.text = story.player_name if story.player_name != "You" else ""
		me_le.placeholder_text = "Your name"
		me_le.max_length = 12
		me_le.custom_minimum_size = Vector2(300, 40)
		v.add_child(me_le)
		me_le.grab_focus.call_deferred()
		v.add_child(_label("Your rival, the professor's other student. His name is...", 20, Color("#ffcf3f")))
		var le := LineEdit.new()
		le.text = story.rival_name
		le.max_length = 12
		le.custom_minimum_size = Vector2(300, 40)
		v.add_child(le)
		var ok := func():
			if me_le.text.strip_edges() != "":
				story.player_name = me_le.text.strip_edges()
			if le.text.strip_edges() != "":
				story.rival_name = le.text.strip_edges()
			story.save()
			_close_modal()
			_story_go()
		me_le.text_submitted.connect(func(_t): le.grab_focus())
		le.text_submitted.connect(func(_t): ok.call())
		_btn("OK", v, ok, Color("#f5b414")))
