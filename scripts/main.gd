extends Node2D
## Root scene: the current world plus the HUD on top.

@onready var coin_label: Label = %CoinLabel
@onready var day_label: Label = %DayLabel
@onready var growth_bar: ProgressBar = %GrowthBar


func _ready() -> void:
	GameState.coins_changed.connect(_on_coins_changed)
	_on_coins_changed(GameState.coins)
	GameState.phase_changed.connect(func(_d): _update_day_label())
	_update_day_label()
	GameState.growth_changed.connect(func(f): growth_bar.value = f)
	growth_bar.value = GameState.growth_fraction()
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("7ee0a0")
	fill.set_corner_radius_all(6)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.25)
	bg.set_corner_radius_all(6)
	growth_bar.add_theme_stylebox_override("fill", fill)
	growth_bar.add_theme_stylebox_override("background", bg)


func _update_day_label() -> void:
	day_label.text = ("Day %d" if GameState.is_day() else "Night %d") % GameState.day_number


func _on_coins_changed(total: int) -> void:
	coin_label.text = "Coins: %d" % total
