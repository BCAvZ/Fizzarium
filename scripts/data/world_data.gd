class_name WorldData
extends Resource
## Everything that makes one world different from another. The world scene
## reads this, so world 2 and 3 are new .tres files, not new code.

@export var display_name: String = "Beach fishbowl"

@export_group("Container")
## Height / width of the container: 1 = round bowl, < 1 = wide flat pond.
@export var height_ratio: float = 1.0
## Glass walls with an opening on top (bowl), or open water in the ground (pond).
@export var has_glass: bool = true
## A rectangular glass tank instead of a round bowl: bowl_radius is then half
## its width and height_ratio its height / width. The whole top is open.
@export var is_tank: bool = false
## Vertical centre of the container, as a fraction of screen height.
@export var center_y: float = 0.52
## Where the ground starts, in container radii below the centre (negative = above).
@export var horizon: float = 0.6
## Radius of the round bowl in pixels. Ponds/ocean will reuse it as a size hint.
@export var bowl_radius: float = 300.0
## Water surface height, as a fraction of the bowl from the top (0 = full).
@export_range(0.0, 0.5) var water_line: float = 0.16
## Width of the open top of the bowl in pixels.
@export var opening_width: float = 200.0
## Keeps the avatar this far from the glass so it never clips through.
@export var swim_margin: float = 34.0

@export_group("Colours")
@export var sky_color: Color = Color("8fd3f4")
@export var ground_color: Color = Color("f1d9a0")
@export var water_color: Color = Color(0.36, 0.72, 0.86, 0.75)
@export var floor_color: Color = Color("e6c88a")
@export var glass_color: Color = Color(1, 1, 1, 0.55)

@export var bank_color: Color = Color("8a6a45")

@export_group("Motion")
## Height (px) of the moving waves on the water surface.
@export var wave_height: float = 4.0
## Rows of rolling waves out toward the horizon (the open ocean).
@export var back_waves: bool = false

@export_group("Progress")
## Meals (weighted by fruit value) Zzz needs before it can leave this world.
@export var meals_to_leave: float = 250.0
## Zzz's draw size when arriving here; grows up to +60% before leaving.
@export var zzz_size: float = 2.6
## Fruit coin multiplier and seed price multiplier for this world.
@export var value_mult: float = 1.0
@export var cost_mult: float = 1.0
## Name of the next world, shown on the leap button. Empty = last world.
@export var next_name: String = "the pond"

@export_group("Plants")
## Spots on top of the shop's count, for bigger worlds.
@export var extra_spots: int = 0
## All possible plant spots along the bowl floor, as fractions of the floor
## width (0..1), left to right.
@export var plant_spots: PackedFloat32Array = PackedFloat32Array([0.1, 0.24, 0.37, 0.5, 0.63, 0.76, 0.9])
## Which spot (index into plant_spots) unlocks 1st, 2nd, ... The starting
## spots come first; "More plant spots" unlocks the rest in this order.
@export var spot_unlock_order: PackedInt32Array = PackedInt32Array([2, 4, 1, 5, 3, 0, 6])
