extends "res://table.gd"

signal room_requested
signal history_requested
signal action_requested(kind: String, total: int)

const RANKS := "23456789TJQKA"
const Face = preload("res://ui/playing_card.gd")
const CATALOGUE := "res://cosmetics/catalogue.gd"
const SUITS_BY_ID := [Face.Suit.CLUBS, Face.Suit.DIAMONDS, Face.Suit.HEARTS, Face.Suit.SPADES]
# Place the recipient at the bottom, then distribute opponents clockwise.
const POSITIONS := {2:[5,1], 3:[5,1,2], 4:[5,0,1,3], 5:[5,0,1,2,3], 6:[5,0,1,2,3,4]}
var textures := {}
var game := {}
var recipient := ""
var message := ""
var deadline_ms := -1
var transition_ms := -1
var transition_seconds := -1
var actor
var controlled := false
var pending := false
var recipient_out := false


func _ready():
	if ResourceLoader.exists(CATALOGUE):
		textures = load(CATALOGUE).TEXTURES
	show_lobby_link = true
	for i in 6:
		$Seats.add_child(Seat.instantiate())
	for i in 7:
		$Cards.add_child(Card.instantiate())
	$Room.pressed.connect(room_requested.emit)
	$History.pressed.connect(history_requested.emit)
	dock.enable_presets()
	dock.selected.connect(choose)
	get_viewport().size_changed.connect(layout)
	layout()


func layout():
	layout_canvas()
	if phone:
		$Seats.get_child(5).position = Vector2(104,461)
	$Room.position = Vector2(10,8) if phone else Vector2(584,16)
	$Room.size = Vector2(84,44) if phone else Vector2(112,46)
	$History.position = $Room.position + Vector2($Room.size.x + 10, 0)
	$History.size = $Room.size
	if game:
		refresh_table()


static func has_control(state: Dictionary) -> bool:
	var room_control: Dictionary = state.room.control
	var game_control: Dictionary = state.game.control
	return room_control.isController and game_control.isController and room_control.epoch == game_control.epoch


static func betting_active(view: Dictionary) -> bool:
	return (view.handId != null
		and view.sessionPhase in ["playing","ending"] and not view.get("presencePaused", false)
		and view.handPhase in ["preflop","flop","turn","river"])


static func is_turn(view: Dictionary, account_id: String) -> bool:
	return view.actorAccountId == account_id and betting_active(view)


static func bet_text(view: Dictionary) -> String:
	if not betting_active(view) or view.currentBet == 0:
		return ""
	return "Current bet  %d" % view.currentBet


func present(state: Dictionary, account_id: String):
	recipient = account_id
	var same_turn: bool = not game.is_empty() and game.handId == state.game.handId and game.gameVersion == state.game.gameVersion
	game = state.game
	pending = state.status != "ready"
	controlled = has_control(state)
	message = state.message
	deadline_ms = state.turn_at
	transition_ms = state.transition_at
	$Room.disabled = pending
	$History.disabled = pending
	refresh_table()
	var legal: Dictionary = game.legalActions
	var limits = legal.raise
	var high := int(limits.maxRaiseTo) if limits else 0
	var low := int(limits.minRaiseTo) if limits and not limits.shortAllInOnly else high
	var step := int(limits.amountStep) if limits else 1
	var initial := int(dock.get_node("Stepper").value) if same_turn else low
	dock.visible = controlled and is_turn(game, recipient)
	dock.begin(int(legal.callAmount), low, high, step, initial, legal.canFold, legal.canCheck or legal.callAmount > 0,
		int(game.currentBet), int($Pot.amount))
	dock.set_locked(pending, pending)
	_process(0)


func _process(_delta):
	var now := Time.get_ticks_msec()
	var seconds := -1 if transition_ms < 0 else maxi(0, ceili((transition_ms - now) / 1000.0))
	if seconds != transition_seconds:
		transition_seconds = seconds
		queue_redraw()
	if not actor or deadline_ms < 0:
		return
	# Only the server expires turns. The local clock is a display and input guard.
	actor.seconds_left = maxf(0, (deadline_ms - now) / 1000.0)
	actor.queue_redraw()
	if actor.seconds_left == 0 and not dock.locked:
		dock.set_locked(true)


func choose(index: int, total: int):
	if not dock.visible or dock.locked or not dock.available[index]:
		return
	var legal: Dictionary = game.legalActions
	if index == 2 and (total - int(legal.raise.minRaiseTo)) % int(legal.raise.amountStep) != 0:
		message = "Raise in steps of %d" % legal.raise.amountStep
		queue_redraw()
		return
	action_requested.emit(["fold", "check" if legal.canCheck else "call", "raise"][index], total)


func cosmetic(equipment: Dictionary, slot: String) -> Texture2D:
	var item = equipment.get(slot)
	if not item is Dictionary or item.get("slot") != slot:
		return null
	var id = item.get("id")
	if not id is String or not id.ends_with("-" + slot):
		return null
	return textures.get(id)


func refresh_table():
	actor = null
	recipient_out = false
	var result := current_result(game)
	for seat in $Seats.get_children():
		seat.hide()
	var players: Array = game.participants.duplicate()
	players.sort_custom(func(a,b): return a.seat < b.seat)
	var first := 0
	for i in players.size():
		if players[i].accountId == recipient:
			first = i
	for i in players.size():
		var player = players[(first+i) % players.size()]
		var slot: int = POSITIONS[players.size()][i]
		var seat = $Seats.get_child(slot)
		var badge := ""
		if player.seat == game.buttonSeat:
			badge = "D/SB" if player.seat == game.smallBlindSeat else "D"
		elif player.seat == game.smallBlindSeat:
			badge = "SB"
		elif player.seat == game.bigBlindSeat:
			badge = "BB"
		seat.show()
		seat.configure(int(player.seat), player.displayName, player.accountId == recipient, badge, phone, 1 if seat.position.x < center.x else -1)
		var status := "Bet %d" % player.streetContribution if player.streetContribution else "In hand"
		if not player.connected:
			status = "Away"
		if player.allIn:
			status = "All-in"
		if player.folded:
			status = "Fold"
		if player.accountId == game.actorAccountId:
			actor = seat
			status = "Acting"
		# The server retains eliminated participants but deals only to funded seats.
		var out: bool = (game.handId != null and player.stack == 0 and not player.allIn
			and not player.folded and player.totalContribution == 0)
		if out:
			status = "Out"
			if player.accountId == recipient:
				recipient_out = true
		var concealed: bool = game.handId != null and player.accountId != recipient and not player.folded and not out
		for reveal in game.revealedCards:
			if reveal.accountId == player.accountId:
				concealed = false
				status = card_label(reveal.cards[0]) + "  " + card_label(reveal.cards[1])
		seat.winner = not result.is_empty() and player.accountId in result.winners
		if result and concealed:
			concealed = false
			status = "Finished"
		if result and player.folded:
			status = "Folded"
		if seat.winner and not game.revealedCards:
			status = "Won"
		# Equipment belongs to this hand, even if the account has since changed it.
		var equipment: Dictionary = player.get("equipment", {})
		seat.set_cosmetics(cosmetic(equipment, "avatar"), cosmetic(equipment, "cardBack"), concealed)
		seat.update_state(int(player.stack), status)
	$Pot.amount = 0
	for pot in game.pots:
		$Pot.amount += int(pot.amount)
	$Pot.queue_redraw()
	update_cards()
	queue_redraw()


static func card_label(code: int) -> String:
	return RANKS[code % 13] + "cdhs"[floori(code / 13.0)]


func update_cards():
	for i in 7:
		var card = $Cards.get_child(i)
		var board := i < 5
		if (board and i >= game.board.size()) or (not board and not game.holeCards):
			card.show_back()
			card.hide()
			continue
		var code := int(game.board[i] if board else game.holeCards[i-5])
		card.set_face(RANKS[code % 13], SUITS_BY_ID[floori(code / 13.0)])
		if board:
			var x: float = (i - (game.board.size()-1) * 0.5) * (52 if phone else 98)
			card.deal(center, center + Vector2(x,-20), 0, 1, 0.48 if phone else 0.9)
		else:
			var hand := Vector2(206,468) if phone else Vector2(640,527)
			var side := -1 if i == 5 else 1
			card.deal(center, hand + Vector2(side * (25 if phone else 46),0), side * 0.07, 1, 0.51 if phone else 0.94)


static func current_result(view: Dictionary) -> Dictionary:
	var result = view.get("handResult")
	if view.handPhase not in ["result", "paused"] or not result or result.handId != view.handId or result.sessionId != view.sessionId:
		return {}
	return result


static func reward_text(view: Dictionary, account_id: String) -> String:
	var result := current_result(view)
	return committed_reward_text(result, account_id, view.get("mode")) if result else ""


static func committed_reward_text(result: Dictionary, account_id: String, mode = null) -> String:
	if result.get("mode", mode) == "practice":
		return "Practice hand · No tickets"
	# A winner can still earn nothing. Only report a committed grant for this seat.
	for receipt in result.get("rewardReceipts", []):
		if receipt.accountId != account_id or receipt.handId != result.handId:
			continue
		match receipt.reason:
			"NOT_DEALT_IN": return "No tickets · Not dealt in"
			"NO_MANUAL_ACTION": return "No tickets · No manual action"
			"DAILY_CAP": return "No tickets · Daily limit reached"
			"AWARDED":
				var earned := int(receipt.grantedParticipation + receipt.grantedBonus)
				var text := "+%d ticket%s" % [earned, "" if earned == 1 else "s"]
				if receipt.requestedBonus > receipt.grantedBonus:
					return text + " · Daily limit capped bonus"
				if receipt.grantedBonus:
					return text + " · Includes chip gain bonus"
				return text + " · Participation"
	return "Ticket reward unconfirmed"


static func phase_text(view: Dictionary, seconds: int) -> String:
	if view.get("presencePaused", false):
		return "PRACTICE PAUSED"
	if view.handPhase == "paused":
		return "RESULT PAUSED"
	if view.handPhase == "settling":
		return "CONFIRMING RESULT"
	if view.sessionPhase == "ended":
		return "SESSION COMPLETE"
	if view.handPhase == "result" and seconds >= 0:
		match view.get("nextTransition"):
			"next-hand":
				return "NEXT HAND IN %ds" % seconds if seconds else "STARTING NEXT HAND"
			"session-end":
				return "SESSION ENDS IN %ds" % seconds if seconds else "ENDING SESSION"
	var street := str(view.handPhase).to_upper() if view.handPhase else "WAITING"
	return street + "   /   LAST HAND" if view.sessionPhase == "ending" else street


func result_summary(result: Dictionary, account_id: String) -> Dictionary:
	var winners: Array = result.winners
	var title := "%d winners" % winners.size()
	var detail: Dictionary = result.get("presentation", {})
	var pots: Array = detail.get("pots", [])
	var reason := "Hand complete"
	if winners.size() == 1:
		title = "You won" if account_id in winners else "Winner"
		for player in game.participants:
			if player.accountId in winners and player.accountId != account_id:
				title = player.displayName + " won"
		if detail.get("outcomeReason") == "fold":
			reason = "Everyone else folded"
		for ranking in detail.get("rankings", []):
			if ranking.accountId in winners:
				reason = ranking.handName
	elif pots.size() == 1 and pots[0].winners.size() > 1:
		title = "Split pot"
		reason = "%d players tied" % winners.size()
	elif pots.size() > 1:
		reason = "Main pot + %d side pot%s" % [pots.size()-1, "" if pots.size() == 2 else "s"]
	var net := "Not dealt in"
	for stake in result.contributions:
		if stake.accountId != account_id:
			continue
		for payout in result.payouts:
			if payout.accountId == account_id:
				var change := int(payout.amount) - int(stake.amount)
				net = "0 chips" if change == 0 else "%+d chips" % change
	return {"title":title, "detail":reason, "net":net}


func result_line(at: Vector2, value: String, width: int, points: int, color: Color):
	var text := value
	while text.length() > 1 and font.get_string_size(text, 0, -1, points).x > width:
		text = text.left(-2) + "…"
	label(at, text, points, color)


func draw_result(result: Dictionary):
	var summary := result_summary(result, recipient)
	var reward := reward_text(game, recipient)
	var bounds := Rect2(10,532,340,98) if phone else Rect2(226,619,828,86)
	panel(bounds, IVORY, LINE, 15)
	var left := 110 if phone else 430
	var right := 277 if phone else 850
	var top := 555 if phone else 647
	var middle := 582 if phone else 678
	var divider := 210 if phone else 640
	draw_line(Vector2(divider,top-12), Vector2(divider,middle+10), LINE, 2)
	result_line(Vector2(left,top), summary.title, 184 if phone else 372, 17 if phone else 23, INK)
	result_line(Vector2(left,middle), summary.detail, 188 if phone else 380, 13 if phone else 17, Palette.MUTED)
	if phone:
		label(Vector2(right,top), "Your net", 13, Palette.MUTED)
		result_line(Vector2(right,middle), summary.net, 120, 16, BLUE)
		result_line(Vector2(180,611), reward, 320, 13, BLUE)
	else:
		result_line(Vector2(right,top), "Your net · " + summary.net, 380, 22, BLUE)
		result_line(Vector2(right,middle), reward, 380, 17, Palette.MUTED)


func _draw():
	if not game:
		return
	backdrop("#%d    /    %d · %d" % [game.handNumber, game.smallBlind, game.bigBlind])
	label(Vector2(180,224) if phone else Vector2(640,232), phase_text(game, transition_seconds), 13 if phone else 17, IVORY)
	var bet := bet_text(game)
	if bet:
		label($Pot.position + Vector2(0, 23 if phone else 34), bet, 13 if phone else 18, IVORY)
	var note := message
	var result := current_result(game)
	if result and not dock.visible and note.is_empty():
		draw_result(result)
		return
	if note.is_empty() and not controlled:
		note = "Watching · Use Room to take control"
	if note.is_empty() and recipient_out:
		note = "Out of chips · Watching this session"
	if note.is_empty() and not dock.visible:
		note = "Waiting for the next action"
	if note and dock.visible:
		label(Vector2(180,389) if phone else Vector2(640,617), note.left(20), 13 if phone else 18, IVORY if phone else INK)
	elif note:
		label(Vector2(180,602) if phone else Vector2(640,670), note.left(38 if phone else 70), 14 if phone else 20, INK)
	var reward := reward_text(game, recipient)
	if not reward.is_empty() and not dock.visible:
		label(Vector2(180,575) if phone else Vector2(640,638), reward, 14 if phone else 18, BLUE)
