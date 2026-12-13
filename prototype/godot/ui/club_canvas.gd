extends Node2D

const Palette = preload("res://ui/palette.gd")
const GOLD = Palette.GOLD
const INK = Palette.INK
const BLUE = Palette.BLUE
const IVORY = Palette.IVORY
const LINE = Palette.LINE
var font: Font = ThemeDB.fallback_font


func label(at: Vector2, value: String, size: int, color := IVORY):
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(font, at + Vector2(-width / 2, size * 0.34), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func panel(rect: Rect2, fill: Color, edge: Color, radius := 16):
	draw_style_box(Palette.box(fill, edge, radius), rect)


# Hearts, clubs, spades and diamonds drawn without platform-specific glyphs.
func pip(p: Vector2, suit: int, color: Color):
	if suit == 1 or suit == 2:
		draw_colored_polygon([p + Vector2(-9, 21), p + Vector2(0, -4), p + Vector2(9, 21)], color)
	if suit == 1:
		for offset in [Vector2(0,-10), Vector2(-11,4), Vector2(11,4)]:
			draw_circle(p + offset, 11, color, true, -1, true)
	elif suit == 3:
		draw_colored_polygon([p + Vector2.UP * 24, p + Vector2.RIGHT * 18, p + Vector2.DOWN * 24, p + Vector2.LEFT * 18], color)
	else:
		var sign_y := 1 if suit == 0 else -1
		for x in [-10, 10]:
			draw_circle(p + Vector2(x, -6 * sign_y), 12, color, true, -1, true)
		draw_colored_polygon([p + Vector2(-21, -sign_y), p + Vector2(21, -sign_y), p + Vector2(0, 22 * sign_y)], color)


func chips(p: Vector2, count: int, color: Color):
	for i in count:
		draw_set_transform(p - Vector2(0, i * 3), 0, Vector2(0.55, 0.36))
		draw_circle(Vector2.ZERO, 20, color.darkened(0.55))
		draw_circle(Vector2.UP * 3, 20, color)
		for n in 8:
			draw_arc(Vector2.UP * 3, 17, n * PI / 4, n * PI / 4 + 0.32, 6, IVORY, 5, true)
		draw_circle(Vector2.UP * 3, 12, IVORY, false, 1.5, true)
	draw_set_transform(Vector2.ZERO)
