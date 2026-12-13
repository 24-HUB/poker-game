extends SceneTree


func _initialize():
	run.call_deferred()


func run():
	var table = preload("res://table.tscn").instantiate()
	root.add_child(table)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	for i in 3:
		click.position = table.get_global_transform_with_canvas() * table.button_box(i).get_center()
		table._unhandled_input(click)
		if table.action != -1:
			quit(1)
			return
		table.elapsed = 2
		table._unhandled_input(click)
		await process_frame
		if table.action != i:
			quit(2)
			return
		click.position = table.get_global_transform_with_canvas() * table.button_box(1).get_center()
		table._unhandled_input(click)
		if table.action != -1 or table.elapsed != 0:
			quit(3)
			return
	table.elapsed = 2
	for direction in [-1,1]:
		click.position = table.get_global_transform_with_canvas() * table.step_box(direction).get_center()
		for step in 110:
			table._unhandled_input(click)
		if table.amount != (160 if direction < 0 else 2080):
			quit(4)
			return
	table._process(30)
	if table.action != 0:
		quit(5)
		return
	print("Actions, deal lock, replay, raise bounds and timeout passed")
	quit()
