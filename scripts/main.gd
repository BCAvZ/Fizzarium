extends Node2D
## Root scene: the current world plus the HUD on top.

@onready var coin_label: Label = %CoinLabel


func _ready() -> void:
	GameState.coins_changed.connect(_on_coins_changed)
	_on_coins_changed(GameState.coins)


func _on_coins_changed(total: int) -> void:
	coin_label.text = "Coins: %d" % total
