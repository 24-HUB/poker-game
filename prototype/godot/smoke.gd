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


func check_live_cosmetics():
	var live = preload("res://live_table.tscn").instantiate()
	root.add_child(live)
	check(live.textures.size() == 12, "Stage the twelve catalogue textures before import")
	var avatar := {"id": "star-scout-avatar", "slot": "avatar"}
	var back := {"id": "comet-mage-cardBack", "slot": "cardBack"}
	var players := []
	for i in 6:
		players.append({"accountId": str(i), "seat": i, "displayName": "Seat", "stack": 500,
			"connected": true, "folded": false, "allIn": false, "streetContribution": 0, "totalContribution": 0,
			"equipment": {"avatar": avatar, "cardBack": back}})
	live.recipient = "0"
	live.game = {"handId": "first", "participants": players, "smallBlindSeat": 1, "bigBlindSeat": 2,
		"buttonSeat": 0, "actorAccountId": "3", "revealedCards": [], "board": [], "pots": [],
		"holeCards": [0, 51], "handNumber": 1, "smallBlind": 10, "bigBlind": 20,
		"handPhase": "preflop", "sessionPhase": "playing", "currentBet": 20}
	live.refresh_table()
	var seats = live.get_node("Seats")
	var opponent = seats.get_child(0)
	var hero = seats.get_child(5)
	check(hero.marker == "D" and opponent.marker == "SB" and seats.get_child(1).marker == "BB",
		"Multiway seats show three distinct roles")
	live.game.participants = players.slice(0, 2)
	live.game.actorAccountId = "0"
	live.game.smallBlindSeat = 0
	live.game.bigBlindSeat = 1
	live.refresh_table()
	check(hero.marker == "D/SB" and seats.get_child(1).marker == "BB", "Heads-up dealer posts small blind")
	live.game.participants = players
	live.game.actorAccountId = "3"
	live.game.smallBlindSeat = 1
	live.game.bigBlindSeat = 2
	live.refresh_table()
	check(hero.marker == "D", "Reused seat clears combined marker")
	check(hero.get_node("Portrait").avatar != null and not hero.hidden_cards, "Local avatar with private faces")
	check(opponent.hidden_cards and opponent.card_back != null, "Equipped opponent back")
	players[1].stack = 0
	players[1].allIn = true
	players[1].totalContribution = 10
	live.refresh_table()
	check(opponent.hidden_cards and opponent.status == "All-in", "A short blind stays in the hand")
	players[1].allIn = false
	players[1].totalContribution = 0
	live.refresh_table()
	check(opponent.status == "Out" and not opponent.hidden_cards and opponent.card_back == null,
		"Eliminated seats have no card backs")
	players[1].stack = 500
	players[0].stack = 0
	live.game.holeCards = null
	live.game.participants = players.slice(0, 3)
	live.game.actorAccountId = "2"
	live.game.buttonSeat = 1
	live.refresh_table()
	check(hero.marker.is_empty() and seats.get_child(1).marker == "D/SB",
		"Eliminated spectator sees the opponent's combined marker")
	check(live.recipient_out and hero.status == "Out" and not live.get_node("Cards").get_child(5).visible,
		"Eliminated recipient watches without private cards")
	check(live.bet_text(live.game) == "Current bet  20", "Spectators see the street bet")
	players[0].stack = 500
	live.game.participants = players
	live.game.actorAccountId = "3"
	live.game.buttonSeat = 0
	live.game.holeCards = [0, 51]
	live.refresh_table()
	check(not live.recipient_out and opponent.hidden_cards, "Reused seats clear elimination state")
	check(live.get_node("Cards").get_child(5).rank == "2", "Equipment must preserve private faces")
	players[1].folded = true
	live.game.revealedCards = [{"accountId": "2", "cards": [1, 2]}]
	live.refresh_table()
	check(not opponent.hidden_cards and not seats.get_child(1).hidden_cards, "Fold and reveal remove backs")
	live.game.handId = "second"
	live.game.revealedCards = []
	players[1].folded = false
	players[1].erase("equipment")
	players[0].equipment = {"avatar": null, "cardBack": null}
	players[2].equipment = {"avatar": back, "cardBack": {"id": "unknown-cardBack", "slot": "cardBack"}}
	live.layout()
	check(hero.get_node("Portrait").avatar == null, "Next hand restores default avatar")
	for i in 2:
		var seat = seats.get_child(i)
		check(seat.hidden_cards and seat.card_back == null and seat.get_node("Portrait").avatar == null,
			"Absent, unknown or mismatched cosmetics fall back on reused seats")
	check_live_clocks(live)
	check_hand_finish(live)
	live.queue_free()


func check_live_clocks(live):
	var control := {"epoch":1, "isController":true}
	live.game.merge({"currentBet":0, "gameVersion":1, "handResult":null, "control":control, "actorAccountId":"0",
		"legalActions":{"raise":null, "callAmount":0, "canFold":true, "canCheck":true}}, true)
	var state := {"room":{"control":control}, "game":live.game, "message":"", "status":"ready",
		"turn_at":Time.get_ticks_msec()+3000, "transition_at":-1}
	live.present(state, "0")
	check(not live.dock.locked and live.actor.seconds_left > 0, "Active turn")
	check(live.bet_text(live.game).is_empty(), "No bet label on an unopened street")
	const Club = preload("res://club.gd")
	var deadline: int = state.turn_at
	check(Club.return_caption(state, "0", deadline - 1001) == "Your turn · 2s", "Round up on return button")
	check(Club.return_caption(state, "0", deadline - 1) == "Your turn · 1s", "Show last second")
	check(Club.return_caption(state, "0", deadline) == "Back to table", "Stop prompting at expiry")
	check(Club.return_caption(state, "1", deadline - 1) == "Back to table", "No opponent prompt")
	state.room.control = {"epoch":2, "isController":true}
	check(Club.return_caption(state, "0", deadline - 1) == "Back to table", "No stale control prompt")
	state.room.control = control
	state.game.presencePaused = true
	state.game.currentBet = 20
	check(live.bet_text(state.game).is_empty(), "Pause hides the street bet")
	check(Club.return_caption(state, "0", deadline - 1) == "Back to table", "No paused prompt")
	state.game.presencePaused = false
	state.turn_at = -1
	check(Club.return_caption(state, "0", deadline) == "Your turn", "No invented deadline")
	state.turn_at = deadline
	state.status = "syncing"
	check(Club.return_caption(state, "0", deadline - 1) == "Back to table", "No prompt during sync")
	live.present(state, "0")
	check(live.get_node("History").disabled, "History waits for synchronization")
	state.status = "ready"
	live.present(state, "0")
	check(not live.get_node("History").disabled, "History reopens after synchronization")
	check_presets(live, state)
	state.turn_at = 0
	live.present(state, "0")
	check(live.dock.locked and live.actor.seconds_left == 0, "Returning after expiry keeps controls locked")
	state.game.actorAccountId = null
	state.game.handPhase = "result"
	state.game.nextTransition = "next-hand"
	state.turn_at = -1
	state.transition_at = Time.get_ticks_msec()+4500
	live.present(state, "0")
	check(live.transition_seconds == 5 and not live.dock.visible, "Round up the result countdown without an actor")
	check(live.phase_text(live.game, 5) == "NEXT HAND IN 5s", "Next hand countdown")
	check(live.bet_text(live.game).is_empty(), "Result hides the previous bet")
	live.transition_ms = 0
	live._process(0)
	check(live.transition_seconds == 0 and live.game.handPhase == "result", "Wait at zero for server")
	live.game.nextTransition = "session-end"
	check(live.phase_text(live.game, 2) == "SESSION ENDS IN 2s", "Session countdown")
	check(live.phase_text(live.game, 0) == "ENDING SESSION", "Wait for standings")
	live.game.presencePaused = true
	check(live.phase_text(live.game, 2) == "PRACTICE PAUSED", "Pause takes priority over countdown")
	live.game.presencePaused = false
	live.game.handPhase = "paused"
	check(live.phase_text(live.game, -1) == "RESULT PAUSED", "Paused settlement")


func check_hand_finish(live):
	var view: Dictionary = live.game
	view.sessionId = "s"
	var result := {"sessionId":"s", "handId":view.handId, "winners":["0"],
		"contributions":[{"accountId":"0","amount":30},{"accountId":"1","amount":20}],
		"payouts":[{"accountId":"0","amount":50},{"accountId":"1","amount":0}],
		"presentation":{"outcomeReason":"fold","rankings":[],"pots":[{"winners":["0"]}]}}
	view.handResult = result
	var hero = live.get_node("Seats").get_child(5)
	live.refresh_table()
	var summary: Dictionary = live.result_summary(result, "0")
	check(hero.winner and summary.title == "You won" and summary.detail == "Everyone else folded", "Paused fold winner")
	check(summary.net == "+20 chips", "Returned stake is not profit")
	check(live.result_summary(result, "1").net == "-20 chips", "Losing player sees their own net")
	check(live.result_summary(result, "2").net == "Not dealt in", "No invented balance")
	view.handPhase = "result"
	result.presentation.outcomeReason = "showdown"
	result.presentation.rankings = [{"accountId":"0","handName":"Pair of aces"}]
	check(live.result_summary(result, "0").detail == "Pair of aces", "Show winning rank")
	result.winners.append("1")
	result.presentation.pots[0].winners.append("1")
	result.payouts = result.contributions
	live.refresh_table()
	check(live.result_summary(result, "0").net == "0 chips" and live.result_summary(result, "0").title == "Split pot", "Even split")
	check(live.get_node("Seats").get_child(0).winner, "Highlight every winner")
	result.presentation.pots = [{"winners":["0"]},{"winners":["1"]}]
	check(live.result_summary(result, "0").title == "2 winners", "Distinct side pots are not a tie")
	view.sessionId = "other"
	live.refresh_table()
	check(not hero.winner and not live.current_result(view), "Clear previous session")
	view.sessionId = "s"
	view.handPhase = "settling"
	live.refresh_table()
	check(not hero.winner and not live.current_result(view), "No premature winners")
	view.handPhase = "preflop"
	view.handId = "next"
	live.refresh_table()
	check(not hero.winner and not live.current_result(view), "Reset for next hand")


func check_presets(live, state: Dictionary):
	var dock = live.dock
	var stepper = dock.get_node("Stepper")
	var actions := []
	live.action_requested.connect(func(kind, total): actions.append([kind, total]))
	var legal: Dictionary = state.game.legalActions
	check(not dock.presets[0].visible, "No sizing without a legal raise")
	state.game.currentBet = 20
	state.game.pots = [{"amount":51}, {"amount":10}]
	legal.raise = {"minRaiseTo":40, "maxRaiseTo":200, "shortAllInOnly":false, "amountStep":10}
	live.present(state, "0")
	check(dock.buttons[2].text == "Raise to 40", "Checking a blind still allows a raise")
	check(live.bet_text(live.game) == "Current bet  20", "The table bet can be positive with nothing to call")
	legal.callAmount = 20
	legal.canCheck = false
	live.present(state, "0")
	for i in 4:
		dock.presets[i].pressed.emit()
		check(stepper.value == [40,60,100,200][i], "Legal stepped total for preset %d" % i)
	check(actions.is_empty(), "Selecting a size must not submit")
	dock.set_locked(true, true)
	dock.presets[0].pressed.emit()
	check(stepper.value == 200 and dock.presets[0].disabled, "Pending input is locked")
	legal.raise.shortAllInOnly = true
	legal.raise.maxRaiseTo = 30
	live.present(state, "0")
	check(not dock.presets[1].visible and stepper.value == 30, "Short all-in has one legal total")
	legal.raise = null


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
	check_live_cosmetics()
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
