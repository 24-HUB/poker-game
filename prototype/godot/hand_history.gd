extends RefCounted

# A visit belongs to one participant and session. Drop it on navigation.
var owner: String
var room_id: String
var session_id: String
var hands := []
var index := 0
var pot_index := -1
var showing_cards := false
var before := 0
var loading := false
var failed := false


func _init(account: String, room: Dictionary):
	owner = account
	room_id = room.roomId
	session_id = room.sessionId


func matches(account: String, room) -> bool:
	return owner == account and room != null and room.roomId == room_id and room.sessionId == session_id


func path() -> String:
	var url := "/api/rooms/%s/hands?sessionId=%s" % [room_id.uri_encode(), session_id.uri_encode()]
	return url if before == 0 else url + "&beforeHandNumber=%d" % before


func append_page(data: Dictionary) -> bool:
	var rows = data.get("hands")
	if not rows is Array or rows.size() > 20 or not data.has("nextBeforeHandNumber"):
		return false
	var last := before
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
	before = 0 if cursor == null else last
	if not rows.is_empty():
		index = hands.size()
		hands.append_array(rows)
	return true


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
