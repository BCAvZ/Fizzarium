class_name Balance
extends Resource
## Every tunable number in the game lives here, so playtesting means editing
## data/balance.tres in the Inspector instead of hunting through scripts.
## Values are rough Session 2 starting points, not tuned yet.

@export_group("Day cycle")
## Real seconds in one daytime. Night (shop) lasts until the player continues.
@export var day_length_sec: float = 180.0

@export_group("Economy")
@export var starting_coins: int = 25
@export var seed_cost: int = 5
@export var coins_per_feed: int = 12
## Feed coins are multiplied by this when a flicked fruit bounced off the
## glass before the fish ate it.
@export var trick_shot_multiplier: int = 2

@export_group("Plants")
@export var plant_grow_time_sec: float = 25.0
## After the first fruit, how long until the plant grows the next one.
@export var fruit_regrow_time_sec: float = 20.0
@export var starting_plant_slots: int = 4

@export_group("Fish")
## Seconds a fish needs between meals before it gets hungry again.
@export var feed_cooldown_sec: float = 6.0
