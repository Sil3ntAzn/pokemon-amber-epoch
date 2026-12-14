extends Control
## Full-screen battle: header (both trainers), the arena (scaled 1.5x), speed / skip / continue.

signal closed(winner: int, damage: int)

const ArenaView := preload("res://scripts/view/arena_view.gd")
const SCALE := 1.5
var view: Node2D
var mid: Label
var spd_btn: Button
var skip_btn: Button
var cont_btn: Button
var result := [-1, 0]


var show_hp := true


func start(sim: BattleSim, left: Shop.PlayerState, right: Shop.PlayerState, cont_text := "Continue", hp := true) -> void:
	show_hp = hp
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bgc := ColorRect.new()
	bgc.color = Color("#0b0c1c")
	bgc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bgc)
	var holder := Control.new()
	holder.position = Vector2((1280 - 800 * SCALE) / 2.0, 34)
	holder.clip_contents = true
	holder.size = Vector2(800, 440) * SCALE
	add_child(holder)
	view = ArenaView.new()
	view.scale = Vector2.ONE * (800.0 * SCALE / sim.W)   # the field fills the same screen area whatever its size
	view.cam_enabled = true
	holder.add_child(view)
	view.setup(sim, left.name, right.name)
	view.finished.connect(_on_finished)
	# header
	var head := HBoxContainer.new()
	head.position = Vector2(40, 2)
	head.size = Vector2(1200, 30)
	add_child(head)
	head.add_child(_who(left, Color("#5ab0ff")))
	mid = Label.new()
	mid.text = "VS"
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_theme_font_override("font", Data.font_display)
	mid.add_theme_font_size_override("font_size", 20)
	mid.add_theme_color_override("font_color", Color("#ffcf3f"))
	head.add_child(mid)
	head.add_child(_who(right, Color("#ff6b6b")))
	# controls
	var ctl := HBoxContainer.new()
	ctl.alignment = BoxContainer.ALIGNMENT_CENTER
	ctl.position = Vector2(0, 34 + 440 * SCALE - 2)
	ctl.size = Vector2(1280, 26)
	ctl.add_theme_constant_override("separation", 10)
	add_child(ctl)
	spd_btn = _btn("Speed 1x", ctl)
	spd_btn.pressed.connect(_speed)
	skip_btn = _btn("Skip", ctl)
	skip_btn.pressed.connect(func(): view.skip())
	cont_btn = _btn(cont_text, ctl)
	cont_btn.visible = false
	cont_btn.pressed.connect(func():
		Sfx.play("click")
		closed.emit(result[0], result[1]))


func _btn(t: String, parent: Node) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(110, 24)
	b.focus_mode = Control.FOCUS_NONE
	parent.add_child(b)
	return b


func _who(p: Shop.PlayerState, col: Color) -> Label:
	var l := Label.new()
	l.text = "%s   %d HP   Tier %d" % [p.name, p.hp, p.tier] if show_hp else p.name
	l.add_theme_font_override("font", Data.font_display)
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", col)
	return l


func _speed() -> void:
	Sfx.play("click")
	view.speed = 1.0 if view.speed >= 4.0 else view.speed * 2.0
	spd_btn.text = "Speed %dx" % int(view.speed)


func _on_finished(winner: int, dmg: int) -> void:
	result = [winner, dmg]
	var opp: String = view.names[1]
	if winner == 0:
		mid.text = "Victory! %s takes %d damage" % [opp, dmg] if show_hp else "Victory!"
		mid.add_theme_color_override("font_color", Color("#53d98b"))
	elif winner == 1:
		mid.text = "Defeat... you take %d damage" % dmg if show_hp else "Defeat..."
		mid.add_theme_color_override("font_color", Color("#ff5c6c"))
	else:
		mid.text = "Draw! No damage dealt"
	skip_btn.visible = false
	cont_btn.visible = true


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_accept") and cont_btn and cont_btn.visible:
		cont_btn.pressed.emit()
