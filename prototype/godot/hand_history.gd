extends RefCounted

# A visit belongs to one participant and session. Drop it on navigation.
var owner: String
var room_id: String
var session_id: String
var hands := []
var index := 0
var pot_index := -1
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
