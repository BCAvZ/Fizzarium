extends Node2D
## One world: draws the backdrop and container from WorldData, and turns taps
## inside the water into avatar movement.
##
## Placeholder art is drawn in code with _draw() so the layout can be tuned
## before any sprites exist. Step 12 swaps these shapes for Kenney art.

@export var data: WorldData

@onready var avatar: Avatar = $Avatar
@onready var tap_marker: Node2D = $TapMarker

## Centre of the bowl in local coordinates, recomputed when the screen resizes.
var bowl_center := Vector2.ZERO


func _ready() -> void:
	get_viewport().size_changed.connect(_layout)
	_layout()
	avatar.position = bowl_center + Vector2(0, data.bowl_radius * 0.45)


func _layout() -> void:
	# With stretch aspect "expand", a wide phone gets a wider viewport than
	# 1280. Re-centre so the bowl stays in the middle on every screen.
	var size := get_viewport_rect().size
	bowl_center = Vector2(size.x * 0.5, size.y * 0.52)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var target := clamp_to_water(make_input_local(event).position)
		avatar.swim_to(target)
		_show_tap_marker(target)


## Nearest point inside the water that the avatar may occupy.
func clamp_to_water(point: Vector2) -> Vector2:
	var r := data.bowl_radius - data.swim_margin
	var offset := point - bowl_center
	if offset.length() > r:
		offset = offset.limit_length(r)
	var surface_y := _water_surface_y() + data.swim_margin - bowl_center.y
	var floor_y := _floor_y() - data.swim_margin * 0.6 - bowl_center.y
	if offset.y < surface_y or offset.y > floor_y:
		offset.y = clampf(offset.y, surface_y, floor_y)
		# Below the surface the bowl is narrower, so clamp x again.
		var half_width := sqrt(maxf(r * r - offset.y * offset.y, 0.0))
		offset.x = clampf(offset.x, -half_width, half_width)
	return bowl_center + offset


## Positions of the plant spots on the bowl floor (used from step 3).
func plant_spot_positions() -> PackedVector2Array:
	var spots := PackedVector2Array()
	var floor_y := bowl_center.y + data.bowl_radius * 0.78
	var half := sqrt(data.bowl_radius ** 2 - (floor_y - bowl_center.y) ** 2)
	for f in data.plant_spots:
		spots.append(Vector2(bowl_center.x - half + 2.0 * half * f, floor_y))
	return spots


func _floor_y() -> float:
	return bowl_center.y + data.bowl_radius * 0.74


func _water_surface_y() -> float:
	return bowl_center.y - data.bowl_radius + 2.0 * data.bowl_radius * data.water_line


func _draw() -> void:
	var size := get_viewport_rect().size
	var horizon := bowl_center.y + data.bowl_radius * 0.6
	draw_rect(Rect2(0, 0, size.x, horizon), data.sky_color)
	draw_rect(Rect2(0, horizon, size.x, size.y - horizon), data.ground_color)
	# Sun placeholder (step 7 animates it across the sky).
	draw_circle(Vector2(size.x * 0.85, 90), 46, Color("ffe27a"))

	var r := data.bowl_radius
	# Shadow under the bowl.
	draw_set_transform(bowl_center + Vector2(0, r * 0.95), 0, Vector2(1, 0.18))
	draw_circle(Vector2.ZERO, r * 0.85, Color(0, 0, 0, 0.15))
	draw_set_transform(Vector2.ZERO)

	draw_colored_polygon(_water_polygon(), data.water_color)
	draw_colored_polygon(_floor_polygon(), data.floor_color)
	# Glass rim and a highlight streak.
	draw_arc(bowl_center, r, 0, TAU, 96, data.glass_color, 6, true)
	draw_arc(bowl_center, r - 22, deg_to_rad(200), deg_to_rad(245), 24, Color(1, 1, 1, 0.5), 10, true)
	for spot in plant_spot_positions():
		draw_circle(spot, 8, Color(0.55, 0.42, 0.25, 0.6))


## The part of the bowl circle below a horizontal line, as a polygon.
func _circle_below(y_line: float) -> PackedVector2Array:
	var r := data.bowl_radius
	var dy := y_line - bowl_center.y
	var start := asin(clampf(dy / r, -1.0, 1.0))  # angle where the line meets the circle
	var points := PackedVector2Array()
	var steps := 64
	for i in steps + 1:
		var a := lerpf(start, PI - start, float(i) / steps)
		points.append(bowl_center + Vector2(cos(a), sin(a)) * r)
	return points


func _water_polygon() -> PackedVector2Array:
	return _circle_below(_water_surface_y())


func _floor_polygon() -> PackedVector2Array:
	return _circle_below(_floor_y())


func _show_tap_marker(at: Vector2) -> void:
	tap_marker.position = at
	tap_marker.scale = Vector2.ONE * 0.3
	tap_marker.modulate.a = 1.0
	var tween := create_tween().set_parallel()
	tween.tween_property(tap_marker, "scale", Vector2.ONE, 0.4).set_ease(Tween.EASE_OUT)
	tween.tween_property(tap_marker, "modulate:a", 0.0, 0.4)
