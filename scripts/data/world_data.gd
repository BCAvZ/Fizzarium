class_name WorldData
extends Resource
## Everything that makes one world different from another. The world scene
## reads this, so world 2 and 3 are new .tres files, not new code.

@export var display_name: String = "Beach fishbowl"

@export_group("Container")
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

@export_group("Plants")
## All possible plant spots along the bowl floor, as fractions of the floor
## width (0..1), left to right.
@export var plant_spots: PackedFloat32Array = PackedFloat32Array([0.1, 0.24, 0.37, 0.5, 0.63, 0.76, 0.9])
## Which spot (index into plant_spots) unlocks 1st, 2nd, ... The starting
## spots come first; "More plant spots" unlocks the rest in this order.
@export var spot_unlock_order: PackedInt32Array = PackedInt32Array([2, 4, 1, 5, 3, 0, 6])
