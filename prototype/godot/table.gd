extends Node2D

const LOUNGE = preload("res://lounge.png")
const PLAYERS = preload("res://players.png")
const GOLD = Color("ffda91")
const INK = Color("101328")
const IVORY = Color("fff7e6")
const SEATS = [
	Vector2(416, 174), Vector2(800, 174), Vector2(1184, 174),
	Vector2(1410, 483), Vector2(190, 483), Vector2(662, 715)
]
const NAMES = ["Ren", "Luna", "Akari", "Haru", "Yui", "You"]
const STACKS = ["1,840", "2,560", "980", "3,120", "1,420", "2,080"]
const ACTIONS = ["Fold", "Call   80", "Raise to   240"]
const BOARD = ["A", "7", "Q", "4", "9"]
const SUITS = [0, 1, 2, 3, 0]
var elapsed := 0.0
var action := -1
var font: Font = ThemeDB.fallback_font


func _ready():
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if "--capture" in OS.get_cmdline_user_args():
		elapsed = 2
		await RenderingServer.frame_post_draw
		var error := get_viewport().get_texture().get_image().save_png("res://../moonlit-table.png")
		get_tree().quit(error)


func _process(delta):
	elapsed += delta
	queue_redraw()


func button_box(i: int) -> Rect2:
	return Rect2(446 + 242 * i, 811, 224, 64)


func _unhandled_input(event):
	if event.is_action_pressed("ui_accept"):
		replay()
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in 3:
			if button_box(i).has_point(make_canvas_position_local(event.position)):
				if action == -1 and elapsed > 1.3:
					action = i
					elapsed = 0
				elif action != -1 and i == 1:
					replay()
				return


func replay():
	action = -1
	elapsed = 0


func label(at: Vector2, value: String, size: int, color := IVORY):
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(font, at + Vector2(-width / 2, size * 0.34), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func panel(rect: Rect2, fill: Color, edge: Color, radius := 16):
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	style.shadow_color = Color("00000060")
	style.shadow_size = 7
	style.shadow_offset = Vector2(0, 5)
	draw_style_box(style, rect)


func portrait(center: Vector2, index: int):
	var radius := 63 if index == 5 else 52
	draw_circle(center, radius + 5, INK, true, -1, true)
	draw_circle(center, radius + 3, GOLD, true, -1, true)
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var tile := Vector2(index % 3, floori(index / 3.0))
	for step in 80:
		var direction := Vector2.from_angle(TAU * step / 80)
		points.append(center + direction * radius)
		uv.append((tile + Vector2.ONE * 0.5 + direction * 0.49) / Vector2(3, 2))
	draw_colored_polygon(points, Color.WHITE, uv, PLAYERS)


func seat(i: int):
	var p: Vector2 = SEATS[i]
	var hero := i == 5
	if hero and action == -1:
		draw_circle(p, 75 + sin(elapsed * 4) * 3, Color("ffcb6855"), true, -1, true)
	portrait(p, i)
	var plate := p + Vector2(0, 48 if hero else 40)
	panel(Rect2(plate - Vector2(95, 20), Vector2(190, 40)), INK, GOLD, 20)
	label(plate + Vector2(-43, 0), NAMES[i], 20)
	label(plate + Vector2(40, 0), ["2,080", "2,080", "2,000", "1,840"][action + 1] if hero else STACKS[i], 20, GOLD)
	if i == 2:
		draw_circle(p + Vector2(-65, 0), 17, IVORY, true, -1, true)
		label(p + Vector2(-65, 0), "D", 20, INK)
	if not hero:
		for side in [-1, 1]:
			draw_set_transform(p + Vector2(65 + 12 * side, -6), 0.18 * side)
			panel(Rect2(-17, -24, 34, 48), Color("382452"), GOLD, 5)
			draw_rect(Rect2(-13, -20, 26, 40), Color("b48570"), false, 1)
			draw_set_transform(Vector2.ZERO, PI / 4)
			draw_rect(Rect2(-5, -5, 10, 10), GOLD)
		draw_set_transform(Vector2.ZERO)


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


func card(p: Vector2, rank: String, suit: int, angle: float, progress: float):
	if progress <= 0:
		return
	var t := 1.0 - pow(1.0 - minf(progress, 1), 3)
	draw_set_transform(Vector2(800, 315).lerp(p, t), angle + (1 - t) * 0.5, Vector2.ONE * (0.4 + t * 0.6))
	panel(Rect2(-49, -69, 98, 138), Color("fffdf4"), Color("e9dabe"), 10)
	var color := Color("cb2645") if suit == 0 or suit == 3 else INK
	label(Vector2(-30, -46), rank, 31, color)
	pip(Vector2.ZERO, suit, color)
	label(Vector2(30, 45), rank, 28, color)
	draw_set_transform(Vector2.ZERO)


func chips(p: Vector2, count: int, color: Color):
	for i in count:
		draw_set_transform(p - Vector2(0, i * 5), 0, Vector2(1, 0.62))
		draw_circle(Vector2.ZERO, 20, color.darkened(0.55))
		draw_circle(Vector2.UP * 3, 20, color)
		for n in 8:
			draw_arc(Vector2.UP * 3, 17, n * PI / 4, n * PI / 4 + 0.32, 6, IVORY, 5, true)
		draw_circle(Vector2.UP * 3, 12, IVORY, false, 1.5, true)
	draw_set_transform(Vector2.ZERO)


func _draw():
	draw_texture_rect(LOUNGE, Rect2(0, 0, 1600, 900), false)
	panel(Rect2(28, 24, 268, 78), Color("101328ed"), Color("b08b56"))
	label(Vector2(162, 49), "Moonlit Hold’em", 25, GOLD)
	label(Vector2(162, 80), "HAND  08     /     BLINDS  10 · 20", 15)
	for i in 6:
		seat(i)
	chips(Vector2(742, 352), 4, Color("ce3451"))
	chips(Vector2(772, 358), 7, Color("306bce"))
	chips(Vector2(797, 360), 3, Color("e39a24"))
	label(Vector2(880, 346), "Pot  %d" % [480, 480, 560, 880][action + 1], 27, GOLD)
	var dealing := action == -1
	for i in 5:
		var center := Vector2(800 + (i - 2) * 112, 460)
		if i == 4 and action <= 0:
			draw_rect(Rect2(center - Vector2(48, 68), Vector2(96, 136)), Color("ffffff55"), false, 2)
			label(center, "RIVER", 17, Color("ffffffaa"))
		else:
			var progress := (elapsed - 0.45 - i * 0.16) * 3 if dealing else 1.0
			if i == 4:
				progress = elapsed * 3
			card(center, BOARD[i], SUITS[i], 0, progress)
	card(Vector2(836, 696), "A", 2, -0.12, elapsed * 3 if dealing else 1)
	card(Vector2(922, 696), "Q", 0, 0.12, (elapsed - 0.14) * 3 if dealing else 1)
	label(Vector2(800, 582), "TURN     /     Two pair, aces and queens" if dealing else ["Folded", "Called 80   /   River", "Raised to 240   /   River"][action], 22)
	for i in 3:
		if not dealing and i != 1:
			continue
		var box := button_box(i)
		var hover := box.has_point(get_local_mouse_position())
		var fill: Color = [INK, Color("115856"), GOLD][i]
		panel(box, fill.lightened(0.17) if hover else fill, IVORY if hover else GOLD)
		label(box.get_center(), ACTIONS[i] if dealing else "Replay hand", 24, INK if i == 2 else IVORY)
