extends "res://ui/club_canvas.gd"

const ALICE = preload("res://alice.png")
var compact := false
var login := true
var reveal := 1.0:
	set(value):
		reveal = value
		queue_redraw()


func star(p: Vector2, radius: float):
	var points := PackedVector2Array()
	for i in 16:
		var distance := radius * (0.23 if i % 2 else (0.52 if i % 4 else 1.0))
		points.append(p + Vector2.from_angle(i * PI / 8) * distance)
	draw_colored_polygon(points, GOLD)
	draw_circle(p, radius * 0.12, IVORY, true, -1, true)


func watch(anchor: Vector2):
	draw_set_transform(anchor, -0.28 * sin(reveal * TAU) * (1 - reveal))
	draw_line(Vector2.ZERO, Vector2(0, 86), GOLD, 2, true)
	for i in 7:
		draw_circle(Vector2(0, 6 + i * 11), 2, GOLD, true, -1, true)
	draw_circle(Vector2(0, 86), 6, GOLD, false, 2, true)
	var p := Vector2(0, 118)
	draw_circle(p, 28, GOLD, true, -1, true)
	draw_circle(p, 24, IVORY, true, -1, true)
	for i in 12:
		var axis := Vector2.from_angle(i * PI / 6)
		draw_line(p + axis * 18, p + axis * 22, GOLD, 2, true)
	draw_line(p, p + Vector2(-10, -6), INK, 2, true)
	draw_line(p, p + Vector2.from_angle(-PI/2 + reveal * PI/3) * 15, INK, 2, true)
	draw_set_transform(Vector2.ZERO)


func rabbit(p: Vector2, tint: Color):
	for side in [-1, 1]:
		draw_set_transform(p + Vector2(7 * side, -18), 0.26 * side, Vector2(0.32, 1))
		draw_circle(Vector2.ZERO, 17, tint, true, -1, true)
	draw_set_transform(Vector2.ZERO)
	draw_circle(p, 15, tint, true, -1, true)
	for x in [-6, 6]:
		draw_circle(p + Vector2(x, 1), 2, IVORY, true, -1, true)


func mirror(x: float):
	var rect := Rect2(x - 163, 146, 326, 474)
	var frame := Palette.box(Color("e1efff"), GOLD)
	frame.corner_radius_top_left = 163
	frame.corner_radius_top_right = 163
	draw_style_box(frame, rect)
	draw_arc(Vector2(x, 309), 151, PI, TAU, 90, IVORY, 3, true)
	draw_texture_rect(ALICE, Rect2(x - 155, 155 + (1-reveal)*12, 310, 465), false)
	star(Vector2(x, 146), 33)
	star(Vector2(x-141, 255), 12)
	watch(Vector2(x+130, 190))
	draw_line(Vector2(x-152, 620), Vector2(x+152, 620), GOLD, 2, true)
	star(Vector2(x, 650), 14)


func _draw():
	var w := 360 if compact else 1280
	var h := 640 if compact else 720
	draw_rect(Rect2(-2000,-2000,6000,6000), Palette.CANVAS)
	draw_colored_polygon([Vector2(w,0),Vector2(w,h),Vector2(0,h)], Palette.SOFT)
	var unit := 18 if compact else 36
	for i in 8:
		for j in 6:
			if (i+j) % 2 == 0 and i+j < 8:
				draw_rect(Rect2(w-(i+1)*unit, j*unit, unit, unit), Color("d5eaff"))
				draw_rect(Rect2(i*unit, h-(j+1)*unit, unit, unit), Color("d5eaff"))
	var bar := 72 if compact else 90
	draw_rect(Rect2(0,0,w,bar), IVORY)
	draw_line(Vector2(0,bar),Vector2(w,bar), LINE, 1)
	draw_set_transform(Vector2(25,35) if compact else Vector2(58,44), 0, Vector2.ONE * (0.6 if compact else 0.9))
	pip(Vector2.ZERO, 1, INK)
	draw_set_transform(Vector2.ZERO)
	label(Vector2(131,35) if compact else Vector2(249,44), "Looking Glass Club", 18 if compact else 33, INK)
	if compact:
		if login:
			panel(Rect2(12,100,336,493), IVORY, LINE)
			rabbit(Vector2(180,110), BLUE)
		else:
			draw_rect(Rect2(0,562,360,78), IVORY)
		return
	draw_line(Vector2(463,45), Vector2(875,45), Color("e1d4ba"), 1)
	star(Vector2(669,45), 17)
	if login:
		mirror(338)
		panel(Rect2(602,130,486,536), IVORY, LINE, 22)
		rabbit(Vector2(845,146), BLUE)
	else:
		mirror(1006)
		draw_line(Vector2(212,128),Vector2(212,596),LINE,1)
		rabbit(Vector2(110,555), Color("94bbea"))
		draw_line(Vector2(280,493), Vector2(756,493), Color("dfcaa3"),1)
		star(Vector2(518,493), 15)
