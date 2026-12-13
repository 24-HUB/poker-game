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
	panel(Rect2(plate - size/2, size), IVORY, BLUE if local else LINE, 10)
	var title := player
	var suffix := "   " + str(stack)
	var points := 13 if compact else 18
	while title.length() > 1 and font.get_string_size(title + suffix, 0, -1, points).x > size.x - 6:
		title = title.left(-2) + "…"
	label(plate - Vector2(0, 8 if compact else 12), title + suffix, points, INK)
	label(plate + Vector2(0, 8 if compact else 11), message, 12 if compact else 16, BLUE if local else Palette.MUTED)
	if not compact and chip_side:
		var pile := Vector2(chip_side * 68, 22)
		chips(pile, 4, BLUE)
		chips(pile + Vector2(chip_side * 16, 4), 3, Color("ce3451"))
	if marker:
		var badge := Vector2(-28 if compact else -50, -9)
		draw_circle(badge, 11 if compact else 16, IVORY, true, -1, true)
		label(badge, marker, 11 if compact else 14, INK)
