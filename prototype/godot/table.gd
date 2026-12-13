extends Node2D

const PLAYERS = preload("res://players.png")
const GOLD = Color("b99452")
const INK = Color("102a56")
const BLUE = Color("1765d1")
const IVORY = Color.WHITE
const LINE = Color("cbdcef")
const NAMES = ["Lily", "Sora", "Len", "Miu", "Claire", "You"]
const STACKS = [1840, 2560, 980, 3120, 1420, 2080]
const STATUS = ["Check", "Check", "Bet 80", "Fold", "Fold", "Acting"]
const BOARD = ["A", "7", "Q", "4", "9"]
const SUITS = [0, 1, 2, 3, 0]
const DESKTOP = [Vector2(164,310), Vector2(432,122), Vector2(848,122),
	Vector2(1116,310), Vector2(918,521), Vector2(362,521)]
const MOBILE = [Vector2(45,161), Vector2(180,95), Vector2(315,161),
	Vector2(306,382), Vector2(54,382), Vector2(96,497)]
var elapsed := 0.0
var action := -1
var amount := 240
var phone := false
var center := Vector2.ZERO
var font: Font = ThemeDB.fallback_font


func _ready():
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	get_viewport().size_changed.connect(layout)
	layout()
	if "--capture" in OS.get_cmdline_user_args():
		elapsed = 2
		await RenderingServer.frame_post_draw
		var file := "portrait" if phone else "table"
		var error := get_viewport().get_texture().get_image().save_png("res://../looking-glass-%s.png" % file)
		get_tree().quit(error)


func layout():
	var viewport := get_viewport_rect().size
	phone = viewport.x < viewport.y
	var canvas := Vector2(360,640) if phone else Vector2(1280,720)
	center = Vector2(180,299) if phone else Vector2(640,349)
	scale = Vector2.ONE * minf(viewport.x / canvas.x, viewport.y / canvas.y)
	position = (viewport - canvas * scale) / 2


func _process(delta):
	elapsed += delta
	if action == -1 and elapsed >= 31.3:
		choose(0)
	queue_redraw()


func button_box(i: int) -> Rect2:
	if phone:
		return Rect2(8 + 116 * i, 579, 112, 50)
	return Rect2(231 + 278 * i, 642, 262, 58)


func step_box(direction: int) -> Rect2:
	var p := Vector2(266,542) if phone else Vector2(1150,671)
	return Rect2(p + Vector2(direction * 57 - 22, -22), Vector2(44,44))


func _unhandled_input(event):
	if event.is_action_pressed("ui_accept") and action != -1:
		replay()
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var point := make_canvas_position_local(event.position)
		if action != -1:
			if button_box(1).has_point(point):
				replay()
			return
		if elapsed < 1.3:
			return
		for direction in [-1,1]:
			if step_box(direction).has_point(point):
				amount = clampi(amount + direction * 20, 160, 2080)
		for i in 3:
			if button_box(i).has_point(point):
				choose(i)


func choose(i: int):
	action = i
	elapsed = 0


func replay():
	action = -1
	elapsed = 0
	amount = 240


func label(at: Vector2, value: String, size: int, color := IVORY):
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(font, at + Vector2(-width / 2, size * 0.34), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func panel(rect: Rect2, fill: Color, edge: Color, radius := 16):
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	style.shadow_color = Color("0a31652a")
	style.shadow_size = 7
	style.shadow_offset = Vector2(0, 5)
	draw_style_box(style, rect)


func portrait(center: Vector2, index: int):
	var radius := 24 if phone else 44
	draw_circle(center, radius + 5, BLUE if index == 5 else INK, true, -1, true)
	draw_circle(center, radius + 3, IVORY, true, -1, true)
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var tile := Vector2(index % 3, floori(index / 3.0))
	for step in 80:
		var direction := Vector2.from_angle(TAU * step / 80)
		points.append(center + direction * radius)
		uv.append((tile + Vector2.ONE * 0.5 + direction * 0.49) / Vector2(3, 2))
	draw_colored_polygon(points, Color.WHITE, uv, PLAYERS)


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


func card(p: Vector2, rank: String, suit: int, angle: float, progress: float, zoom: float):
	if progress <= 0:
		return
	var t := 1.0 - pow(1.0 - minf(progress, 1), 3)
	draw_set_transform(center.lerp(p, t), angle + (1 - t) * 0.5, Vector2.ONE * zoom * (0.4 + t * 0.6))
	panel(Rect2(-49, -69, 98, 138), Color("ffffff"), Color("d2e4fa"), 10)
	var color := Color("cb2645") if suit == 0 or suit == 3 else INK
	label(Vector2(-30, -46), rank, 31, color)
	pip(Vector2.ZERO, suit, color)
	label(Vector2(30, 45), rank, 28, color)
	draw_set_transform(Vector2.ZERO)


func chips(p: Vector2, count: int, color: Color):
	for i in count:
		draw_set_transform(p - Vector2(0, i * 3), 0, Vector2(0.55, 0.36))
		draw_circle(Vector2.ZERO, 20, color.darkened(0.55))
		draw_circle(Vector2.UP * 3, 20, color)
		for n in 8:
			draw_arc(Vector2.UP * 3, 17, n * PI / 4, n * PI / 4 + 0.32, 6, IVORY, 5, true)
		draw_circle(Vector2.UP * 3, 12, IVORY, false, 1.5, true)
	draw_set_transform(Vector2.ZERO)



func compass(p: Vector2, r: float):
	var tint := Color("e8cb914d")
	draw_circle(p, r * 0.7, tint, false, 1, true)
	for i in 8:
		var axis := Vector2.from_angle(i * PI / 4)
		var tip := p + axis * r * (1.0 if i % 2 == 0 else 0.64)
		var edge := axis.orthogonal() * r * 0.14
		draw_colored_polygon([p, tip, p + edge], tint)
		draw_polyline([p, tip, p - edge], tint, 1, true)


func backdrop():
	draw_rect(Rect2(-2000,-2000,6000,6000), Color("f7fbff"))
	var width := 360 if phone else 1280
	var unit := 16 if phone else 32
	for i in 6:
		for j in 5:
			if (i+j) % 2 == 0 and i+j < 6:
				draw_rect(Rect2(width-(i+1)*unit, j*unit, unit, unit), Color("dceeff"))
				draw_rect(Rect2(i*unit, (640 if phone else 720)-(j+1)*unit, unit, unit), Color("e0efff"))
	var header := Vector2(25,29) if phone else Vector2(55,40)
	draw_set_transform(header, 0, Vector2.ONE * (0.56 if phone else 0.82))
	pip(Vector2.ZERO, 1, BLUE)
	draw_set_transform(Vector2.ZERO)
	label(header + Vector2(98 if phone else 164,0), "Looking Glass Club", 17 if phone else 29, INK)
	label(Vector2(285,29) if phone else Vector2(1094,40), "08   /   10 · 20" if phone else "HAND  08     /     BLINDS  10 · 20", 14 if phone else 19, INK)
	var radii := Vector2(163,223) if phone else Vector2(524,258)
	for i in 4:
		draw_set_transform(center,0,(radii - Vector2.ONE * [0,3,6,8][i]) / 200)
		draw_circle(Vector2.ZERO, 200, [GOLD,IVORY,Color("2962a4"),Color("173f76")][i], true,-1,true)
	draw_set_transform(Vector2.ZERO)
	if not phone:
		compass(Vector2(640,160),53)
		for side in [-1,1]:
			draw_set_transform(Vector2(640 + side*325,341),0,Vector2.ONE * 0.75)
			pip(Vector2.ZERO, 2 if side < 0 else 0, Color("b8ab8e"))
		draw_set_transform(Vector2.ZERO)


func seat(i: int):
	var p: Vector2 = MOBILE[i] if phone else DESKTOP[i]
	var local := i == 5
	var status: String = STATUS[i]
	var stack: int = STACKS[i]
	if action >= 0 and local:
		status = ["Fold","Call","Raise"][action]
		stack -= [0,80,amount][action]
	if i == 2 and action == 2:
		stack -= amount - 80
		status = "Call"
	if local and action == -1:
		var r := 32 if phone else 54
		draw_arc(p,r,-PI/2,-PI/2 + TAU * clampf((31.3-elapsed)/30,0,1),96,Color("ffbb43"),4,true)
		status = "Acting %ds" % ceili(minf(30,31.3-elapsed))
	portrait(p,i)
	var plate := p + Vector2(0,39 if phone else 63)
	var size := Vector2(84,36) if phone else Vector2(144,50)
	panel(Rect2(plate-size/2,size),IVORY,BLUE if local else LINE,10)
	label(plate - Vector2(0,8 if phone else 12), NAMES[i] + "   " + str(stack), 13 if phone else 18, INK)
	label(plate + Vector2(0,8 if phone else 11), status, 12 if phone else 16, BLUE if local else Color("526480"))
	if not phone:
		var side := 1 if p.x < center.x else -1
		var pile := p + Vector2(side*68,22)
		chips(pile,4,BLUE)
		chips(pile + Vector2(side*16,4),3,Color("ce3451"))
	if i in [1,2,3]:
		var badge := p + Vector2(-28 if phone else -50,-9)
		draw_circle(badge,11 if phone else 16,IVORY,true,-1,true)
		label(badge,["D","SB","BB"][i-1],11 if phone else 14,INK)


func controls():
	for i in 3:
		if action != -1 and i != 1:
			continue
		var box := button_box(i)
		var primary := i == 2 or action != -1
		var hover := box.has_point(get_local_mouse_position())
		var fill := BLUE if primary else IVORY
		if hover:
			fill = Color("104fa9") if primary else Color("eaf4ff")
		panel(box,fill,BLUE,9)
		var title: String = ["Fold","Call 80","Raise to %d" % amount][i] if action == -1 else "Replay hand"
		label(box.get_center(),title,14 if phone else 22,IVORY if primary else INK)
	if action == -1:
		for direction in [-1,1]:
			var box := step_box(direction)
			panel(box,IVORY,LINE,9)
			label(box.get_center(),"+" if direction == 1 else "−",23,BLUE)
		label(Vector2(266,542) if phone else Vector2(1150,671),str(amount),16 if phone else 20,INK)


func _draw():
	backdrop()
	for i in 6:
		seat(i)
	var pot := center + Vector2(0,48 if phone else 75)
	chips(pot - Vector2(66, -4),4,Color("ce3451"))
	chips(pot - Vector2(49, -4),6,BLUE)
	var total: int = [480,480,560,400+amount*2][action+1]
	label(pot + Vector2(26,0),"Pot  %d" % total,17 if phone else 25)
	var dealing := action == -1
	for i in 5:
		var pos := center + Vector2((i-(2.0 if action > 0 else 1.5))*(52 if phone else 98),-20)
		if i == 4 and action <= 0:
			continue
		var progress := (elapsed - 0.45 - i * 0.16) * 3 if dealing else 1.0
		if i == 4:
			progress = elapsed * 3
		card(pos, BOARD[i], SUITS[i],0,progress,0.48 if phone else 0.9)
	var hand := Vector2(213,470) if phone else Vector2(640,527)
	var offset := Vector2(28 if phone else 46,0)
	card(hand-offset,"A",2,-0.07,elapsed*3 if dealing else 1,0.59 if phone else 0.94)
	card(hand+offset,"Q",0,0.07,(elapsed-0.14)*3 if dealing else 1,0.59 if phone else 0.94)
	var street := "TURN" if dealing else ("FOLDED" if action == 0 else "RIVER")
	label(Vector2(180,220) if phone else Vector2(640,232),street,13 if phone else 17,Color("d6eaff"))
	if action != 0:
		label(Vector2(180,391) if phone else Vector2(640,620),"Two pair" if phone else "Two pair, aces and queens",15 if phone else 19,IVORY if phone else INK)
	controls()
