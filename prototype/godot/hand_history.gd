extends RefCounted

# A visit belongs to one participant and session. Drop it on navigation.
var owner: String
var room_id: String
var session_id: String
var hands := []
var index := 0
var pot_index := -1
var showing_cards := false
var winner_index := -1
var before := 0
var loading := false
var failed := false
var refresh_failed := false
var latest_result := 0
var highlight := {}


func _init(account: String, room: Dictionary):
	owner = account
	room_id = room.roomId
	session_id = room.sessionId


func matches(account: String, room) -> bool:
	return owner == account and room != null and room.roomId == room_id and room.sessionId == session_id


func path(refresh := false) -> String:
	var url := "/api/rooms/%s/hands?sessionId=%s" % [room_id.uri_encode(), session_id.uri_encode()]
	if highlight:
		# The history cursor is exclusive. Start at the highlighted hand.
		return url + "&beforeHandNumber=%d" % (highlight.number + 1)
	return url if refresh or before == 0 else url + "&beforeHandNumber=%d" % before


func append_page(data: Dictionary, refresh := false) -> bool:
	var rows = data.get("hands")
	if not rows is Array or rows.size() > 20 or not data.has("nextBeforeHandNumber"):
		return false
	var last := 0 if refresh else before
	for hand in rows:
		if not hand is Dictionary or hand.get("sessionId") != session_id or not hand.get("handId") is String:
			return false
		if not hand.get("completedAt") is String:
			return false
		var number = hand.get("handNumber")
		if not (number is float or number is int) or number < 1 or number != floor(number) or (last and number >= last):
			return false
		last = int(number)
		for key in ["payouts", "contributions", "finalStacks", "winners"]:
			if not hand.get(key) is Array or hand[key].is_empty() or hand[key].size() > 6:
				return false
		for key in ["payouts", "contributions", "finalStacks"]:
			var ids := {}
			for entry in hand[key]:
				if not valid_entry(entry) or ids.has(entry.accountId):
					return false
				ids[entry.accountId] = true
			for stack in hand.finalStacks:
				if not stack is Dictionary or not ids.has(stack.get("accountId")):
					return false
	var cursor = data.nextBeforeHandNumber
	if cursor != null and (rows.is_empty() or cursor != last):
		return false
	if highlight and (rows.is_empty() or rows[0].handNumber != highlight.number or rows[0].handId != highlight.id):
		return false
	# Validate the entire replacement before dropping the selected hand and cursor.
	if refresh:
		var expected := maxi(latest_result, int(hands[0].handNumber) if hands else 0)
		if expected > 0 and (rows.is_empty() or rows[0].handNumber < expected):
			return false
		hands.clear()
	highlight = {}
	before = 0 if cursor == null else last
	if not rows.is_empty():
		index = hands.size()
		hands.append_array(rows)
	return true


func session_recap(practice: bool) -> Dictionary:
	if before:
		return {}
	if hands.is_empty():
		return {"summary":"No completed hands"}
	var seen := {}
	var wins := 0
	var shared := 0
	var participation := 0
	var bonus := 0
	var gain := 0
	var loss := 0
	var gain_hand := {}
	var loss_hand := {}
	var confirmed := true
	for hand in hands:
		if seen.has(hand.handId):
			return {}
		seen[hand.handId] = true
		if owner in hand.winners:
			wins += 1
			if hand.winners.size() > 1:
				shared += 1
		var net := 0
		for entry in hand.payouts:
			if entry.accountId == owner:
				net += int(entry.amount)
		for entry in hand.contributions:
			if entry.accountId == owner:
				net -= int(entry.amount)
		# Pages are newest first. Keep the latest hand when amounts tie.
		if net > gain:
			gain = net
			gain_hand = {"number":int(hand.handNumber), "id":hand.handId, "net":net}
		if net < loss:
			loss = net
			loss_hand = {"number":int(hand.handNumber), "id":hand.handId, "net":net}
		if not practice:
			var grant := ticket_grant(hand)
			if grant.is_empty():
				confirmed = false
			else:
				participation += int(grant.grantedParticipation)
				bonus += int(grant.grantedBonus)
	var reward := "Tickets unconfirmed"
	if practice:
		reward = "No tickets"
	elif confirmed:
		var tickets := participation + bonus
		reward = "%d ticket%s" % [tickets, "" if tickets == 1 else "s"]
	var recap := {
		"summary":"%d hand%s · You won %d · %s" % [hands.size(), "" if hands.size() == 1 else "s", wins, reward],
		"solo":wins - shared, "shared":shared,
		"gain":gain_hand, "loss":loss_hand,
		"reward":reward,
	}
	if confirmed and not practice:
		recap.participation = participation
		recap.bonus = bonus
	return recap


func ticket_grant(hand: Dictionary) -> Dictionary:
	var receipts = hand.get("rewardReceipts")
	if not receipts is Array or receipts.size() != 1 or not receipts[0] is Dictionary:
		return {}
	var receipt: Dictionary = receipts[0]
	if receipt.get("accountId") != owner or receipt.get("handId") != hand.handId:
		return {}
	for field in ["grantedParticipation", "grantedBonus"]:
		var amount = receipt.get(field)
		if not (amount is float or amount is int) or amount < 0 or amount != floor(amount):
			return {}
	return receipt


func valid_entry(entry) -> bool:
	if not entry is Dictionary or not entry.get("accountId") is String:
		return false
	var amount = entry.get("amount")
	return (amount is float or amount is int) and amount >= 0 and amount == floor(amount)


# Old results may lack a breakdown. Keep the summary usable in that case.
func has_pots(hand: Dictionary) -> bool:
	var detail = hand.get("presentation")
	if not detail is Dictionary or detail.get("version") != 1:
		return false
	var pots = detail.get("pots")
	var returns = detail.get("uncalledReturns")
	if not pots is Array or pots.is_empty() or pots.size() > 6 or not returns is Array or returns.size() > 1:
		return false
	var remaining := {}
	for entry in hand.payouts:
		remaining[entry.accountId] = int(entry.amount)
	for pot in pots:
		if not pot is Dictionary or not pot.get("eligibleAccountIds") is Array or not pot.get("payouts") is Array:
			return false
		var paid := 0
		for award in pot.payouts:
			if not valid_entry(award) or award.accountId not in pot.eligibleAccountIds or not remaining.has(award.accountId):
				return false
			paid += int(award.amount)
			remaining[award.accountId] -= int(award.amount)
		if paid != pot.get("amount"):
			return false
	for refund in returns:
		if not valid_entry(refund) or not remaining.has(refund.accountId):
			return false
		remaining[refund.accountId] -= int(refund.amount)
	return remaining.values().all(func(amount): return amount == 0)


func card_labels(cards: Array, seen: Dictionary) -> String:
	var labels := PackedStringArray()
	for code in cards:
		if not (code is int or code is float) or code != floor(code) or code < 0 or code > 51 or seen.has(int(code)):
			return ""
		seen[int(code)] = true
		labels.append(preload("res://live_table.gd").card_label(int(code)))
	return "  ".join(labels)


# Only committed public reveals belong here, never a live seat's private cards.
func outcome(hand: Dictionary) -> Dictionary:
	var detail = hand.get("presentation")
	var reveals = hand.get("revealedCards")
	if not detail is Dictionary or detail.get("version") != 1 or not reveals is Array:
		return {}
	var board = detail.get("board")
	var rankings = detail.get("rankings")
	var players = detail.get("participants")
	if not board is Array or board.size() not in [0,3,4,5] or not players is Array or not rankings is Array:
		return {}
	var showdown: bool = detail.get("outcomeReason") == "showdown"
	if showdown:
		if board.size() != 5 or reveals.size() < 2 or rankings.size() != reveals.size():
			return {}
	elif detail.get("outcomeReason") != "fold" or not reveals.is_empty() or not rankings.is_empty():
		return {}
	var seen := {}
	var community := "No board" if board.is_empty() else card_labels(board, seen)
	if community.is_empty():
		return {}
	var rows := {}
	for player in players:
		if not player is Dictionary or not player.get("folded") is bool or not player.get("accountId") is String or rows.has(player.accountId):
			return {}
		rows[player.accountId] = {"cards":"", "folded":player.folded, "result":""}
	if rows.size() != hand.finalStacks.size():
		return {}
	for stack in hand.finalStacks:
		if not rows.has(stack.accountId):
			return {}
	for winner in hand.winners:
		if not rows.has(winner) or rows[winner].folded:
			return {}
	for reveal in reveals:
		if not reveal is Dictionary or not reveal.get("cards") is Array or reveal.cards.size() != 2:
			return {}
		var row = rows.get(reveal.get("accountId"))
		if not row or row.folded or not row.cards.is_empty():
			return {}
		row.cards = card_labels(reveal.cards, seen)
		if row.cards.is_empty():
			return {}
	for ranking in rankings:
		if not ranking is Dictionary or not ranking.get("handName") is String or ranking.handName.is_empty():
			return {}
		var row = rows.get(ranking.get("accountId"))
		if not row or row.cards.is_empty() or not row.result.is_empty():
			return {}
		row.result = ranking.handName
	for id in rows:
		if rows[id].folded:
			rows[id].result = "Folded"
		elif rows[id].result == "":
			if showdown or hand.winners != [id]:
				return {}
			rows[id].result = "Won"
		if rows[id].cards.is_empty():
			rows[id].cards = "—"
	return {"title":"Showdown" if showdown else "Won by fold", "board":community, "rows":rows}


# Match the saved selection against the board and this player's public reveal.
# Never rank the hand again or infer a tie from the number of hand winners.
func valid_selection(ranking: Dictionary, available: Array) -> bool:
	var best = ranking.get("bestFive")
	var made = ranking.get("combinationCards")
	if not best is Array or best.size() != 5 or not made is Array or made.is_empty():
		return false
	if card_labels(best, {}).is_empty() or card_labels(made, {}).is_empty():
		return false
	var kickers := []
	for code in best:
		if code not in available:
			return false
		if code not in made:
			kickers.append(int(code) % 13 + 2)
	var saved = ranking.get("kickers")
	if not saved is Array or saved.size() != kickers.size() or made.size() + kickers.size() != 5:
		return false
	for i in kickers.size():
		if saved[i] != kickers[i]:
			return false
	return true


func winning_hands(hand: Dictionary) -> Array:
	if outcome(hand).is_empty() or hand.presentation.outcomeReason != "showdown" or not has_pots(hand):
		return []
	var detail: Dictionary = hand.presentation
	var available := {}
	for reveal in hand.revealedCards:
		available[reveal.accountId] = detail.board + reveal.cards
	var ranks := {}
	for ranking in detail.rankings:
		if valid_selection(ranking, available[ranking.accountId]):
			ranks[ranking.accountId] = ranking
	var pages := []
	for i in detail.pots.size():
		var pot: Dictionary = detail.pots[i]
		var winners = pot.get("winners")
		if not winners is Array or winners.is_empty() or winners.size() != pot.payouts.size():
			return []
		var paid := {}
		for award in pot.payouts:
			var id: String = award.accountId
			if paid.has(id) or id not in winners or id not in hand.winners or not ranks.has(id):
				return []
			paid[id] = true
			pages.append({"ranking":ranks[id], "pot":i, "split":winners.size() > 1, "amount":award.amount})
	return pages
