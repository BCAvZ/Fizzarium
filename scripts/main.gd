extends Node2D
## Root scene: the current world plus the HUD on top.

@onready var coin_label: Label = %CoinLabel
@onready var day_label: Label = %DayLabel


func _ready() -> void:
	GameState.coins_changed.connect(_on_coins_changed)
	_on_coins_changed(GameState.coins)
	GameState.phase_changed.connect(func(_d): _update_day_label())
	_update_day_label()


func _update_day_label() -> void:
	day_label.text = ("Day %d" if GameState.is_day() else "Night %d") % GameState.day_number


func _on_coins_changed(total: int) -> void:
	coin_label.text = "Coins: %d" % total
