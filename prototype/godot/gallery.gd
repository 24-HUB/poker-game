extends "res://ui/club_canvas.gd"

const Card = preload("res://ui/playing_card.tscn")
const Seat = preload("res://ui/player_seat.tscn")
const Field = preload("res://ui/field.tscn")
const ClubButton = preload("res://ui/club_button.tscn")
const Pot = preload("res://ui/pot.tscn")
const Dock = preload("res://ui/action_dock.tscn")


func place(item: Node, point: Vector2):
	item.position = point
	add_child(item)


func _ready():
	get_viewport().size_changed.connect(fit)
	fit()
	for i in 3:
		var button = ClubButton.instantiate()
		button.primary = i == 0
		place(button, Vector2(76 + 156 * i, 194))
		button.size = Vector2(144, 50)
		button.present(["Continue", "Cancel", "Submit"][i], false, i == 2)
	var field = Field.instantiate()
	field.caption = "Display name"
	field.hint = "Choose a name for your seat."
	field.placeholder = "Alice"
	field.size.x = 454
	place(field, Vector2(76, 280))
	var example = Field.instantiate()
	example.caption = "Room code"
	example.placeholder = "Enter your code"
	example.size.x = 454
	place(example, Vector2(76, 410))
	example.set_feedback("Enter all six characters.")
	example.edited.connect(func(value): example.set_feedback("" if value.length() == 6 else "Enter all six characters."))
	for i in 3:
		var seat = Seat.instantiate()
		place(seat, Vector2(730 + i * 187, 230))
		seat.configure(i, ["Lily", "Sora", "Len"][i], i == 1, "D" if i == 0 else "", false, 0)
		seat.update_state(0 if i == 2 else 1200, ["Folded", "Acting", "All-in"][i], 18 if i == 1 else -1)
		var card = Card.instantiate()
		place(card, Vector2(730 + i * 116, 424))
		if i < 2:
			card.set_face(["A", "Q"][i], i, i == 0)
	var pot = Pot.instantiate()
	pot.amount = 480
	place(pot, Vector2(1118, 424))
	var dock = Dock.instantiate()
	place(dock, Vector2(100, 604))
	dock.begin(0, 20, 500, 20, 80)
	dock.selected.connect(func(_action, _total): dock.finish())
	dock.replay_requested.connect(func(): dock.begin(0, 20, 500, 20, 80))
	if "--gallery" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		var result := get_viewport().get_texture().get_image().save_png("res://../looking-glass-ui.png")
		get_tree().quit(result)


func fit():
	var viewport := get_viewport_rect().size
	scale = Vector2.ONE * minf(viewport.x / 1280, viewport.y / 720)
	position = (viewport - Vector2(1280, 720) * scale) / 2


func _draw():
	draw_rect(Rect2(-2000, -2000, 6000, 6000), Palette.CANVAS)
	pip(Vector2(72, 60), 1, BLUE)
	label(Vector2(267, 60), "Looking Glass Club", 34, INK)
	label(Vector2(1110, 60), "UI COMPONENTS", 18, Palette.MUTED)
	panel(Rect2(42, 114, 524, 438), IVORY, LINE)
	panel(Rect2(600, 114, 636, 438), Palette.FELT, GOLD)
	label(Vector2(191, 154), "Buttons and fields", 24, INK)
	label(Vector2(918, 149), "Players, cards and chips", 22)
