extends Node
## Global game state, registered as the `GameState` autoload.
##
## Gameplay and UI never reference each other directly: they change state here
## and listen to the signals. That keeps scenes swappable (world 1 -> 2 -> 3)
## and gives save/load a single place to read from.

signal coins_changed(new_total: int)

const BALANCE_PATH := "res://data/balance.tres"

var balance: Balance = preload(BALANCE_PATH)
var coins: int = 0


func _ready() -> void:
	coins = balance.starting_coins


func add_coins(amount: int) -> void:
	coins += amount
	coins_changed.emit(coins)


## Returns false (and changes nothing) when the player can't afford it.
func spend_coins(amount: int) -> bool:
	if amount > coins:
		return false
	coins -= amount
	coins_changed.emit(coins)
	return true
