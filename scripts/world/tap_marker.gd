extends Node2D
## A ripple ring shown where the player tapped. world.gd animates it.


func _ready() -> void:
	modulate.a = 0.0


func _draw() -> void:
	draw_arc(Vector2.ZERO, 26, 0, TAU, 32, Color(1, 1, 1, 0.9), 4, true)
