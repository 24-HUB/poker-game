extends "res://ui/club_canvas.gd"

@export var player := "Player"
@export var stack := 0
@export var status := "Waiting"
@export var marker := ""
@export var local := false
@export var compact := false
@export_range(-1, 1) var chip_side := 0
var seconds_left := -1.0
var duration := 30.0
var winner := false
var hidden_cards := false
var card_back: Texture2D


func set_cosmetics(avatar: Texture2D, back: Texture2D, concealed: bool):
	$Portrait.avatar = avatar
	$Portrait.queue_redraw()
	hidden_cards = concealed
	card_back = back if concealed else null
	queue_redraw()


func draw_hidden_cards():
	var size := Vector2(21, 30) if compact else Vector2(36, 50)
	var center := Vector2(chip_side * (56 if compact else 88), -9 if compact else -24)
	for side in [-1, 1]:
		draw_set_transform(center + Vector2(side * size.x * 0.32, 0), side * 0.13)
		var bounds := Rect2(-size / 2, size)
		panel(bounds, Palette.FELT, IVORY, 4)
		if card_back:
			draw_texture_rect(card_back, bounds.grow(-2), false)
		else:
			draw_rect(bounds.grow(-4), GOLD, false, 1)
			draw_circle(Vector2.ZERO, size.x * 0.13, GOLD)
	draw_set_transform(Vector2.ZERO)


func configure(index: int, display_name: String, is_local: bool, badge: String, small: bool, side: int):
	player = display_name
	local = is_local
	marker = badge
	compact = small
	chip_side = side
	$Portrait.index = index
	$Portrait.highlighted = local
	$Portrait.radius = 24 if compact else 44
	$Portrait.queue_redraw()
	queue_redraw()


func update_state(balance: int, message: String, seconds := -1.0, limit := 30.0):
	stack = balance
	status = message
	seconds_left = seconds
	duration = maxf(limit, 1.0)
	queue_redraw()


func _draw():
	var message := status
	if seconds_left >= 0:
		var radius := 32 if compact else 54
		var fraction := clampf(seconds_left / duration, 0, 1)
		draw_arc(Vector2.ZERO, radius, -PI/2, -PI/2 + TAU * fraction, 96, Color("ffbb43"), 4, true)
		message = "Acting %ds" % ceili(seconds_left)
	var plate := Vector2(0, 39 if compact else 63)
	var size := Vector2(84, 36) if compact else Vector2(144, 50)
	var edge := BLUE if local else LINE
	if winner:
		draw_arc(Vector2.ZERO, 28 if compact else 49, 0, TAU, 96, Color("ffcd68"), 4, true)
	panel(Rect2(plate - size/2, size), Color("fff6df") if winner else IVORY, GOLD if winner else edge, 10)
	var title := player
	var suffix := "   " + str(stack)
	var points := 13 if compact else 18
	while title.length() > 1 and font.get_string_size(title + suffix, 0, -1, points).x > size.x - 6:
		title = title.left(-2) + "…"
	label(plate - Vector2(0, 8 if compact else 12), title + suffix, points, INK)
	label(plate + Vector2(0, 8 if compact else 11), message, 12 if compact else 16, BLUE if local else Palette.MUTED)
	if not compact and chip_side and stack > 0:
		var pile := Vector2(chip_side * 68, 22)
		chips(pile, 4, BLUE)
		chips(pile + Vector2(chip_side * 16, 4), 3, Color("ce3451"))
	if hidden_cards:
		draw_hidden_cards()
	if marker:
		var badge := Vector2(-28 if compact else -50, -9)
		if hidden_cards and chip_side < 0:
			badge.x *= -1
		if marker == "D/SB":
			var bounds := Vector2(32, 22) if compact else Vector2(48, 32)
			panel(Rect2(badge - bounds / 2, bounds), IVORY, IVORY, int(bounds.y / 2))
		else:
			draw_circle(badge, 11 if compact else 16, IVORY, true, -1, true)
		label(badge, marker, 11 if compact else 14, INK)
