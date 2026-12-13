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
		click.position = table.get_canvas_transform() * table.button_box(i).get_center()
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
		click.position = table.get_canvas_transform() * table.button_box(1).get_center()
		table._unhandled_input(click)
		if table.action != -1 or table.elapsed != 0:
			quit(3)
			return
	print("All three actions, deal lock and replay passed")
	quit()
