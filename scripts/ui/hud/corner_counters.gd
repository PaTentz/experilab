class_name CornerCounters
extends HudWidget
## Your kills and your coins at the top left. Each shows once there's something to count, comes up when it changes and fades again.

@export_group("Corner counters")
@export_range(0.0, 1.0, 0.05) var corner_opacity := 1.0    ## how solid the kills, coins, the weapon list when you switch and your conditions' boxes are. 0 = gone
@export var kill_counter := true:   ## shows your kills in the top-left once you've killed something
	set(v):
		kill_counter = v
		if is_node_ready():
			show_kills()
@export var coin_counter := true:   ## shows your coins (gold) in the top-left, under the kill counter; it pops when you earn
	set(v):
		coin_counter = v
		if is_node_ready():
			show_coins()

const POP := 1.3          ## how big the coins get as you earn some
const POP_TIME := 0.25

@onready var kills_label: Label = $Kills
@onready var coins_label: Label = $Coins
@onready var _row := coins_label.position.y - kills_label.position.y   # how far apart they are, as placed in the scene

var kills := 0

var _pop: Tween


func setup() -> void:
	player.hit_confirmed.connect(func(result: HitResult) -> void:
		if result.killed and not result.player:   # (a player taken out online isn't counted)
			kills += 1
			show_kills())
	Wallet.changed.connect(_on_coins)
	show_kills()
	show_coins()


func _process(_delta: float) -> void:
	coins_label.position.y = kills_label.position.y + (_row if kills_label.visible and kills_label.modulate.a > 0.0 else 0.0)   # (no kills to see: no gap)
	hud.note_value("kills", kills)
	hud.note_value("coins", Wallet.coins)
	kills_label.modulate.a = hud.shown("kills") * corner_opacity
	coins_label.modulate.a = hud.shown("coins") * corner_opacity


func show_kills() -> void:
	kills_label.text = "kills: %d" % kills
	kills_label.visible = kill_counter and kills > 0


func show_coins() -> void:
	coins_label.text = "coins: %d" % Wallet.coins
	coins_label.visible = coin_counter and Wallet.coins > 0


func _on_coins(_total: int, earned: int) -> void:
	show_coins()
	if earned <= 0:
		return
	if _pop != null:
		_pop.kill()
	coins_label.pivot_offset = coins_label.size * Vector2(0.0, 0.5)
	coins_label.scale = Vector2.ONE * POP
	_pop = create_tween()
	_pop.tween_property(coins_label, "scale", Vector2.ONE, POP_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
