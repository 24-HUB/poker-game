extends SceneTree

var failures := 0


func _initialize():
	run.call_deferred()


func check(ok: bool, description: String):
	if not ok:
		push_error(description)
		failures += 1


func click(button: Control):
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = button.get_global_transform_with_canvas() * (button.size / 2)
	for down in [true, false]:
		event.pressed = down
		root.push_input(event, true)


func accept():
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ENTER
		event.pressed = down
		root.push_input(event, true)


func check_rewards():
	const Live = preload("res://live_table.gd")
	var grant := {"handId": "h", "accountId": "A", "reason": "AWARDED",
		"grantedParticipation": 1, "requestedBonus": 1, "grantedBonus": 1}
	var result := {"sessionId": "s", "handId": "h", "rewardReceipts": [grant]}
	var view := {"sessionId": "s", "handId": "h", "handPhase": "result", "handResult": result}
	check(Live.reward_text(view, "A").begins_with("+2 tickets"), "Show committed bonus")
	check(Live.reward_text(view, "B").contains("unconfirmed"), "Never display another player's reward")
	grant.grantedBonus = 0
	check(Live.reward_text(view, "A").begins_with("+1 ticket · Daily limit"), "Partial cap")
	grant.requestedBonus = 0
	check(Live.reward_text(view, "A").contains("Participation"), "Participation only")
	for reason in ["DAILY_CAP", "NO_MANUAL_ACTION", "NOT_DEALT_IN"]:
		grant.reason = reason
		check(Live.reward_text(view, "A").begins_with("No tickets"), "Zero grant " + reason)
	result.mode = "practice"
	check(Live.reward_text(view, "A").contains("Practice"), "Practice hands do not pay")
	view.handId = "next"
	check(Live.reward_text(view, "A").is_empty(), "Ignore old hand results")
	view.handId = "h"
	view.handPhase = "settling"
	check(Live.reward_text(view, "A").is_empty(), "No optimistic rewards")


func run():
	check_rewards()
	var table = preload("res://table.tscn").instantiate()
	root.add_child(table)
	table.set_process(false)
	await process_frame
	var dock = table.dock
	var stepper = dock.get_node("Stepper")
	for i in 3:
		click(dock.buttons[i])
		check(table.action == -1, "Deal must lock actions")
		table._process(2)
		click(dock.buttons[i])
		check(table.action == i, "Wrong action %d" % i)
		check(table.get_node("Pot").amount == [480, 560, 880][i], "Pot mismatch")
		click(dock.get_node("Replay"))
		check(table.action == -1 and table.elapsed == 0, "Replay failed")

	table._process(2)
	click(stepper.get_node("Increase"))
	check(stepper.value == 260 and dock.buttons[2].text == "Raise to 260", "Raise step")
	for direction in [-1, 1]:
		for step in 110:
			stepper.adjust(direction)
		check(stepper.value == (160 if direction < 0 else 2080), "Raise bounds")
	dock.buttons[2].grab_focus()
	accept()
	check(table.action == 2 and table.get_node("Pot").amount == 2520, "Keyboard raise")
	check(table.get_node("Seats").get_child(2).stack == 0, "Caller stack")
	check(table.get_node("Seats").get_child(5).stack == 1020, "Uncalled chips")
	accept()
	check(table.action == -1, "Keyboard replay")
	table._process(2)
	stepper.get_node("Amount").text = "340"
	stepper.commit()
	check(stepper.value == 340, "Editable raise")
	stepper.get_node("Amount").text = "bad"
	stepper.commit()
	check(stepper.get_node("Amount").text == "340", "Invalid edit must revert")
	table._process(30)
	check(table.action == 0, "Timeout must fold")

	dock.begin(0, 100, 0, 20, 0, false)
	check(not dock.buttons[0].visible and not stepper.visible, "Unavailable actions")
	check(dock.buttons[1].text == "Check", "Zero cost action")
	dock.set_locked(true, true)
	check(dock.buttons[1].disabled and stepper.locked, "Pending lock")
	var card = table.get_node("Cards").get_child(0)
	card.set_face("K", 3, true)
	card.show_back()
	check(card.rank.is_empty() and not card.winning, "Hidden card must clear face")
	var field = preload("res://ui/field.tscn").instantiate()
	root.add_child(field)
	field.set_feedback("Invalid", true)
	check(not field.get_node("Input").editable and field.get_node("Hint").text == "Invalid", "Field error")
	field.set_feedback()
	check(field.get_node("Input").editable and field.get_node("Hint").text.is_empty(), "Field reset")
	print("Godot UI failures: ", failures)
	quit(failures)
