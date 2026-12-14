extends Control
## Battle demo: two random teams of critters fight in a random arena. "Next battle" rolls new ones.

const BattleScreen := preload("res://scripts/view/battle_screen.gd")
const DEMO := ["cinderkit", "sparkit", "pebblit", "drakeling", "puddlefin", "wisplet", "psypup", "thornbeast"]
var screen: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_new_battle()


func _new_battle() -> void:
	if screen:
		screen.queue_free()
	DB.reset_uid()
	var a := Shop.new_player("You", true)
	var b := Shop.new_player(DB.pick(DB.BOTS).name, false)
	for p in [a, b]:
		p.tier = 3
		var pool := DB.shuffled(DEMO)
		for i in 4:
			p.board.append(Critter.make(pool[i], DB.rng.randf() < 0.12))
	screen = BattleScreen.new()
	add_child(screen)
	var sim := BattleSim.new(a, b)
	sim.setup_party(2, 2)   # battles are 1v1 or 2v2; the rest wait on the bench
	screen.start(sim, a, b, "Next battle")
	Sfx.music("music_battle")
	screen.closed.connect(func(_w, _d): _new_battle())
