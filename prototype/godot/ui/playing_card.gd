extends "res://ui/club_canvas.gd"

enum Suit { HEARTS, CLUBS, SPADES, DIAMONDS }

@export var rank := ""
@export var suit: Suit = Suit.HEARTS
@export var winning := false


func set_face(value: String, symbol: Suit, selected := false):
	rank = value
	suit = symbol
	winning = selected
	queue_redraw()


func show_back():
	set_face("", Suit.HEARTS)


func deal(origin: Vector2, target: Vector2, angle: float, progress: float, zoom: float):
	visible = progress > 0
	var t := 1.0 - pow(1.0 - clampf(progress, 0, 1), 3)
	position = origin.lerp(target, t)
	rotation = angle + (1 - t) * 0.5
	scale = Vector2.ONE * zoom * (0.4 + t * 0.6)


func _draw():
	var bounds := Rect2(-49, -69, 98, 138)
	if rank.is_empty():
		panel(bounds, Palette.FELT, GOLD, 10)
		draw_rect(bounds.grow(-8), GOLD, false, 2)
		pip(Vector2.ZERO, Suit.CLUBS, IVORY)
		return
	panel(bounds, IVORY, GOLD if winning else Color("d2e4fa"), 10)
	if winning:
		draw_rect(bounds.grow(-6), BLUE, false, 2)
	var color := Color("cb2645") if suit in [Suit.HEARTS, Suit.DIAMONDS] else INK
	label(Vector2(-30, -46), rank, 31, color)
	pip(Vector2.ZERO, suit, color)
	label(Vector2(30, 45), rank, 28, color)
