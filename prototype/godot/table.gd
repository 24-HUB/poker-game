extends "res://ui/club_canvas.gd"

const Seat = preload("res://ui/player_seat.tscn")
const Card = preload("res://ui/playing_card.tscn")
const DEAL_TIME := 1.3
const TURN_TIME := 30.0
const CALL_COST := 80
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
var show_lobby_link := false
var center := Vector2.ZERO

@onready var dock = $Dock


func _ready():
	for i in NAMES.size():
		$Seats.add_child(Seat.instantiate())
	for i in 7:
		var card = Card.instantiate()
		$Cards.add_child(card)
		if i < BOARD.size():
			card.set_face(BOARD[i], SUITS[i])
		else:
			card.set_face("A" if i == 5 else "Q", 2 if i == 5 else 0)
	dock.selected.connect(choose)
	dock.replay_requested.connect(replay)
	replay()
	get_viewport().size_changed.connect(layout)
	layout()
	if "--capture" in OS.get_cmdline_user_args():
		_process(2)
		await RenderingServer.frame_post_draw
		var file := "portrait" if phone else "table"
		var error := get_viewport().get_texture().get_image().save_png("res://../looking-glass-%s.png" % file)
		get_tree().quit(error)


func layout():
	layout_canvas()
	for i in NAMES.size():
		var seat = $Seats.get_child(i)
		seat.configure(i, NAMES[i], i == 5, ["", "D", "SB", "BB", "", ""][i], phone,
			1 if seat.position.x < center.x else -1)
	refresh_table()


func layout_canvas():
	var viewport := get_viewport_rect().size
	phone = viewport.x < viewport.y
	var canvas := Vector2(360,640) if phone else Vector2(1280,720)
	center = Vector2(180,299) if phone else Vector2(640,349)
	scale = Vector2.ONE * minf(viewport.x / canvas.x, viewport.y / canvas.y)
	position = (viewport - canvas * scale) / 2
	dock.position = Vector2(8, 579) if phone else Vector2(231, 642)
	dock.layout(phone)
	for i in NAMES.size():
		var seat = $Seats.get_child(i)
		seat.position = MOBILE[i] if phone else DESKTOP[i]
	$Pot.position = center + Vector2(0, 48 if phone else 75)
	$Pot.compact = phone


func _process(delta):
	elapsed += delta
	if action == -1:
		if elapsed >= DEAL_TIME + TURN_TIME:
			choose(0, 0)
			return
		if elapsed >= DEAL_TIME and dock.locked:
			dock.set_locked(false)
		update_player()
	if elapsed - delta <= DEAL_TIME:
		update_cards()


func choose(i: int, total: int):
	action = i
	# The demo assumes one caller. Return any unmatched chips to the player.
	amount = mini(total, STACKS[2] + CALL_COST)
	elapsed = 0
	dock.finish()
	refresh_table()


func replay():
	action = -1
	elapsed = 0
	amount = 240
	dock.begin(CALL_COST, 160, STACKS[5], 20, amount)
	dock.set_locked(true)
	refresh_table()


func update_player():
	var seat = $Seats.get_child(5)
	if action == -1:
		seat.update_state(STACKS[5], STATUS[5], minf(TURN_TIME, DEAL_TIME + TURN_TIME - elapsed))
	else:
		seat.update_state(STACKS[5] - [0, CALL_COST, amount][action], ["Fold", "Call", "Raise"][action])


func refresh_table():
	for i in 5:
		var seat = $Seats.get_child(i)
		if i == 2 and action == 2:
			var remaining: int = STACKS[i] - amount + CALL_COST
			seat.update_state(remaining, "All-in" if remaining == 0 else "Call")
		else:
			seat.update_state(STACKS[i], STATUS[i])
	update_player()
	$Pot.amount = [480, 480, 560, 400 + amount * 2][action + 1]
	$Pot.queue_redraw()
	update_cards()
	queue_redraw()


func update_cards():
	var dealing := action == -1
	for i in 5:
		var card = $Cards.get_child(i)
		if i == 4 and action <= 0:
			card.hide()
			continue
		var x := (i - (2.0 if action > 0 else 1.5)) * (52 if phone else 98)
		var progress := (elapsed - 0.45 - i * 0.16) * 3 if dealing else 1.0
		if i == 4:
			progress = elapsed * 3
		card.deal(center, center + Vector2(x, -20), 0, progress, 0.48 if phone else 0.9)
	var hand := Vector2(213, 470) if phone else Vector2(640, 527)
	var offset := Vector2(28 if phone else 46, 0)
	$Cards.get_child(5).deal(center, hand - offset, -0.07, elapsed * 3 if dealing else 1, 0.59 if phone else 0.94)
	$Cards.get_child(6).deal(center, hand + offset, 0.07, (elapsed - 0.14) * 3 if dealing else 1, 0.59 if phone else 0.94)


func compass(p: Vector2, r: float):
	var tint := Color("e8cb914d")
	draw_circle(p, r * 0.7, tint, false, 1, true)
	for i in 8:
		var axis := Vector2.from_angle(i * PI / 4)
		var tip := p + axis * r * (1.0 if i % 2 == 0 else 0.64)
		var edge := axis.orthogonal() * r * 0.14
		draw_colored_polygon([p, tip, p + edge], tint)
		draw_polyline([p, tip, p - edge], tint, 1, true)


func backdrop(hand_info := ""):
	draw_rect(Rect2(-2000,-2000,6000,6000), Palette.CANVAS)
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
	if not (phone and show_lobby_link):
		label(header + Vector2(98 if phone else 164,0), "Looking Glass Club", 17 if phone else 29, INK)
	var demo := hand_info.is_empty()
	if demo:
		hand_info = "08   /   10 · 20" if phone else "HAND  08     /     BLINDS  10 · 20"
	label(Vector2(285 if demo else 270,29) if phone else Vector2(1094,40), hand_info, 14 if phone else 19, INK)
	var radii := Vector2(163,223) if phone else Vector2(524,258)
	for i in 4:
		draw_set_transform(center,0,(radii - Vector2.ONE * [0,3,6,8][i]) / 200)
		draw_circle(Vector2.ZERO, 200, [GOLD,IVORY,Color("2962a4"),Palette.FELT][i], true,-1,true)
	draw_set_transform(Vector2.ZERO)
	if not phone:
		compass(Vector2(640,160),53)
		for side in [-1,1]:
			draw_set_transform(Vector2(640 + side*325,341),0,Vector2.ONE * 0.75)
			pip(Vector2.ZERO, 2 if side < 0 else 0, Color("b8ab8e"))
		draw_set_transform(Vector2.ZERO)


func _draw():
	backdrop()
	var street := "TURN" if action == -1 else ("FOLDED" if action == 0 else "RIVER")
	label(Vector2(180,220) if phone else Vector2(640,232),street,13 if phone else 17,Color("d6eaff"))
	if action != 0:
		label(Vector2(180,391) if phone else Vector2(640,620),"Two pair" if phone else "Two pair, aces and queens",15 if phone else 19,IVORY if phone else INK)
