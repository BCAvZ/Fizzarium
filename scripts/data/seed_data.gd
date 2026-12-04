class_name SeedData
extends Resource
## One kind of seed. Lives in data/seeds/*.tres.

## Stable key used in saves. Never rename after release.
@export var id: StringName
@export var display_name: String
@export var cost: int = 5
## Multiplies grow and fruit time (0.5 = twice as fast).
@export var time_mult: float = 1.0
## Multiplies the coins a fruit pays.
@export var value_mult: float = 1.0
@export var fruit_color: Color = Color("ff5d73")
@export var leaf_color: Color = Color("2e8b57")
## Kenney Fish Pack seaweed (CC0), stretched taller as the plant grows.
@export var plant_texture: Texture2D
@export var fruit_radius: float = 13.0
## Upgrade id that unlocks this seed; empty = available from the start.
@export var unlocked_by: StringName
