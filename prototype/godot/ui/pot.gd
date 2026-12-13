extends "res://ui/club_canvas.gd"

@export var amount := 0
@export var compact := false


func _draw():
	chips(Vector2(-66, 4), 4, Color("ce3451"))
	chips(Vector2(-49, 4), 6, BLUE)
	label(Vector2(26, 0), "Pot  %d" % amount, 17 if compact else 25)
