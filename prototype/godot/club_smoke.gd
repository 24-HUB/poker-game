extends SceneTree

var failures := 0
var club


func _initialize():
	run.call_deferred()


func check(ok: bool, description: String):
	if not ok:
		failures += 1
		push_error(description)


func press(title: String):
	for child in club.content.get_children():
		if child is Button and child.text == title and not child.disabled:
			child.pressed.emit()
			return
	check(false, "Missing action " + title)


func capture(name: String):
	if "--capture" not in OS.get_cmdline_user_args():
		return
	await create_timer(0.9).timeout
	await RenderingServer.frame_post_draw
	var suffix := "-mobile" if club.compact else ""
	var path := "res://../looking-glass-" + name + suffix + ".png"
	check(root.get_texture().get_image().save_png(path) == OK, "Save preview")


class FixtureSession extends "res://session.gd":
	signal released
	var hold := ""
	var paths := []
	var writes := []
	var conflict := false
	var replies := {}

	func request(path: String, body := "", method := HTTPClient.METHOD_GET) -> Dictionary:
		if method == HTTPClient.METHOD_PUT:
			writes.append([path, JSON.parse_string(body)])
			if conflict:
				return {"status": 409, "body": {"error": {"code": "REVISION_CONFLICT"}}}
		paths.append([path, body])
		var data = replies.get(path)
		if hold == path:
			await released
		if data == null:
			return {"status": 503}
		return {"status": 200, "body": {"data": data, "error": null}}


func shows(fragment: String) -> bool:
	for child in club.content.get_children():
		if child is Label and child.text.contains(fragment):
			return true
	return false


func check_equipment(fixture: FixtureSession, slots: Dictionary):
	var avatar := "/api/equipment/avatar"
	var back := "/api/equipment/cardBack"
	var visit = club.collection
	check(not visit.apply_equipment({"avatar": {"itemId": null}, "cardBack": slots.cardBack}), "Missing revision fails closed")
	club.equip(visit, "avatar", "sky")
	club.equip(visit, "avatar", "unowned")
	club.equip(visit, "avatar", "nova")
	check(fixture.writes.is_empty(), "Reject wrong slot, unowned and current items")

	fixture.hold = avatar
	fixture.replies[avatar] = {"avatar": {"itemId": "sun", "revision": 4}, "cardBack": slots.cardBack}
	press("Equip")
	club.equip(visit, "avatar", "sun")
	check(shows("Saving") and fixture.writes == [[avatar, {"itemId": "sun", "expectedRevision": 3.0}]], "One pending PUT")
	fixture.hold = ""
	fixture.released.emit()
	check(shows("Avatar   ·   sun") and shows("Saved"), "Show confirmed selection")

	fixture.replies[avatar] = {"avatar": {"itemId": null, "revision": 5}, "cardBack": slots.cardBack}
	press("Default")
	check(fixture.writes.back() == [avatar, {"itemId": null, "expectedRevision": 4.0}] and shows("Alice"), "Restore avatar")
	slots.avatar = fixture.replies[avatar].avatar
	slots.cardBack = {"itemId": null, "revision": 8}
	fixture.conflict = true
	press("Default")
	check(fixture.writes.size() == 3 and fixture.writes.back()[1].expectedRevision == 7, "Independent slot revision")
	check(shows("Equipment changed") and shows("Club default") and not shows("Saved"), "Refresh conflict without replay")
	fixture.conflict = false
	press("Next")
	press("Equip")
	check(shows("unconfirmed") and not shows("Saved") and fixture.writes.size() == 4, "No false success on 503")
	press("Next")
	fixture.replies[back] = {"avatar": slots.avatar, "cardBack": {"itemId": "sky", "revision": 9}}
	press("Equip")
	check(shows("Saved") and shows("Sky") and fixture.writes.back() == [back, {"itemId": "sky", "expectedRevision": 8.0}], "Manual retry uses fresh revision")

	fixture.replies["/api/me"] = {"accountId": "B"}
	press("Default")
	check(shows("unavailable") and fixture.writes.size() == 5, "Changed cookie prevents write")
	fixture.replies["/api/me"] = {"accountId": "A"}
	press("Retry")
	fixture.hold = avatar
	fixture.replies[avatar] = {"avatar": {"itemId": "nova", "revision": 6}, "cardBack": slots.cardBack}
	press("Equip")
	check(shows("Saving"), "Pending save before sign-out")
	fixture.replies["/api/auth/sign-out"] = {}
	press("Sign out")
	fixture.account_id = "B"
	fixture.display_name = "B"
	fixture.replies["/api/me"] = {"accountId": "B"}
	fixture.hold = ""
	club.open_lobby()
	press("Collection")
	fixture.released.emit()
	check(shows("Avatar   ·   Alice") and not shows("Saved"), "Late A save cannot update B")
	fixture.hold = "/api/me"
	var before := fixture.writes.size()
	press("Equip")
	press("Sign out")
	fixture.hold = ""
	fixture.released.emit()
	check(fixture.writes.size() == before and club.screen == "login", "Sign-out cancels preflight")
	fixture.account_id = "A"
	fixture.display_name = "A"
	fixture.replies["/api/me"] = {"accountId": "A"}
	club.open_lobby()


func check_wallet(fixture: FixtureSession):
	press("Tickets")
	check(shows("Wallet unavailable"), "Failed wallet reads do not show zero")
	var data := {"balance": 37, "revision": 1, "dailyCap": 20, "earnedToday": 6,
		"remainingToday": 14, "utcDate": "2026-12-16"}
	fixture.replies["/api/wallet"] = data
	fixture.replies["/api/me"] = {"accountId": "B"}
	press("Retry")
	check(shows("Wallet unavailable") and not shows("37 tickets"), "Reject changed identity")
	fixture.replies["/api/me"] = {"accountId": "A"}
	press("Retry")
	check(shows("37 tickets") and shows("14 more") and shows("2026-12-16 UTC"), "Display verified wallet")
	data.remainingToday = 0
	press("Refresh")
	check(shows("Wallet unavailable"), "Inconsistent allowance fails closed")
	data.earnedToday = 20
	data.balance = 0
	press("Retry")
	check(shows("0 tickets") and shows("Daily limit reached"), "Spending does not restore the cap")
	fixture.hold = "/api/me"
	press("Refresh")
	press("Back to lobby")
	fixture.hold = ""
	fixture.replies["/api/wallet"] = {}
	press("Tickets")
	fixture.released.emit()
	check(shows("Wallet unavailable") and not shows("Daily limit reached"), "Discard late wallet reads")
	press("Back to lobby")
	fixture.replies.clear()


func check_collection():
	var fixture := FixtureSession.new()
	club.add_child(fixture)
	club.session = fixture
	fixture.connected = true
	fixture.account_id = "A"
	fixture.display_name = "A"
	club.open_lobby()
	check_wallet(fixture)
	press("Collection")
	check(shows("unavailable") and not shows("tickets"), "No fabricated balance")
	fixture.replies["/api/wallet"] = {"balance": 33}
	press("Retry")
	check(shows("unavailable") and not shows("Alice"), "Inventory failure is not a default")
	var slots := {"avatar": {"itemId": "nova", "revision": 3}, "cardBack": {"itemId": "sky", "revision": 7}}
	var entries := []
	for id in ["nova", "sun", "moon", "star"]:
		entries.append({"item": {"id": id, "slot": "avatar", "name": id, "rarity": "R"}})
	fixture.replies["/api/collection"] = {"equipment": slots, "items": entries, "nextCursor": "star"}
	var after := "/api/collection?after=star"
	fixture.replies[after] = {"equipment": slots, "items": [
		{"item": {"id": "sky", "slot": "cardBack", "name": "Sky", "rarity": "SR"}}
	], "nextCursor": null}
	fixture.replies["/api/me"] = {"accountId": "A"}
	press("Retry")
	check(shows("33 tickets") and shows("Avatar   ·   nova") and shows("Card back   ·   Sky"), "Resolve equipped IDs across pages")
	check(shows("Avatar   ·   R   ·   nova"), "Owned avatar")
	press("Next")
	check(shows("Card back   ·   SR   ·   Sky"), "Owned card back")
	press("Previous")
	check_equipment(fixture, slots)
	fixture.hold = after
	press("Collection")
	check(shows("Loading"), "Loading later page")
	fixture.replies["/api/auth/sign-out"] = {}
	press("Sign out")
	fixture.hold = ""
	fixture.account_id = "B"
	fixture.display_name = "B"
	fixture.replies["/api/wallet"] = {"balance": 0}
	fixture.replies["/api/collection"] = {"items": [], "nextCursor": null,
		"equipment": {"avatar": {"itemId": null, "revision": 0}, "cardBack": {"itemId": null, "revision": 0}}}
	club.open_lobby()
	press("Collection")
	check(shows("unavailable"), "Mismatched cookie")
	fixture.replies["/api/me"] = {"accountId": "B"}
	press("Retry")
	var before := fixture.paths.size()
	fixture.released.emit()
	await process_frame
	check(fixture.paths.size() == before and shows("0 tickets") and shows("No cosmetics") and shows("Alice") and shows("Club default") and not shows("Sky"), "Late A response cannot replace B")
	check_receipt()
	check_history(fixture)
	press("Sign out")


func check_history(fixture: FixtureSession):
	fixture.live_rooms = true
	var path := "/api/rooms/r/hands?sessionId=s"
	var players := [{"accountId":"A", "displayName":"Alice"}, {"accountId":"B", "displayName":"Ben"}]
	var room := {"roomId":"r", "sessionId":"s", "title":"Tea", "phase":"playing", "control":{"isController":true, "epoch":1},
		"members":[], "hostAccountId":"A"}
	club.live = {"status":"ready", "room":room, "message":"", "turn_at":-1,
		"game":{"actorAccountId":"B", "participants":players, "control":room.control,
			"handId":"current", "sessionPhase":"playing", "handPhase":"flop"}}
	club.page("live", false)
	fixture.replies[path] = {"hands":[], "nextBeforeHandNumber":null}
	press("Hand history")
	check(shows("No completed hands"), "Empty session")
	club.live.game.merge({"handPhase":"result", "sessionId":"s", "handResult":{
		"handId":"current", "sessionId":"s", "handNumber":2}}, true)
	club.page("history", false)
	check(shows("New result available"), "Notify empty history of the first result")
	var amounts := [{"accountId":"A", "amount":20}, {"accountId":"B", "amount":20}]
	var hand := {"sessionId":"s", "handId":"h", "handNumber":2, "completedAt":"2026-12-22T10:30:00Z",
		"contributions":amounts, "finalStacks":amounts, "winners":["A"], "mode":"practice",
		"payouts":[{"accountId":"A", "amount":40}, {"accountId":"B", "amount":0}]}
	fixture.replies[path] = {"hands":[hand], "nextBeforeHandNumber":2}
	fixture.replies["/api/me"] = {"accountId":"A"}
	press("New hand")
	check(shows("unavailable") and not shows("Alice"), "Reject account switch")
	fixture.replies["/api/me"] = {"accountId":"B"}
	press("Retry")
	check(shows("Won · Alice") and shows("+20") and shows("-20") and shows("No tickets"), "Practice summary and net")
	check_cards(hand, players)
	check_pots(hand, players)
	var earlier := path + "&beforeHandNumber=2"
	fixture.replies[earlier] = {"hands":[hand], "nextBeforeHandNumber":null}
	press("Older")
	check(shows("Older hands unavailable") and shows("Hand 2 "), "Keep summary after rejected duplicate")
	var old := hand.duplicate()
	old.handNumber = 1
	old.handId = "old"
	old.sessionId = "elsewhere"
	fixture.replies[earlier].hands = [old]
	press("Retry")
	check(shows("Older hands unavailable") and shows("Hand 2 "), "Reject another session without replacing summary")
	old.sessionId = "s"
	press("Retry")
	check(shows("Hand 1 ") and not shows("unavailable"), "Retry uses older cursor and clears error")
	fixture.replies[path] = {"hands":[old], "nextBeforeHandNumber":null}
	press("Refresh")
	check(shows("Couldn't refresh") and shows("Hand 1 "), "Reject stale refresh without losing selection")
	press("Newer")
	check(shows("Hand 2 "), "Return to newer hand")
	fixture.replies[path] = {"hands":[hand], "nextBeforeHandNumber":2}
	press("Retry")
	check(club.history.before == 2 and not shows("Couldn't refresh"), "Refresh restores the latest cursor")
	club.live.game.merge({"handPhase":"result", "sessionId":"s", "handResult":{
		"handId":"current", "sessionId":"s", "handNumber":3}}, true)
	club.page("history", false)
	club.live.game.handPhase = "flop"
	club.live.game.handResult = null
	club.page("history", false)
	press("New hand")
	check(shows("Couldn't refresh") and club.history.before == 2, "Prompt survives next deal and failed refresh keeps cursor")
	fixture.replies["/api/me"] = {"accountId":"A"}
	press("Older")
	check(shows("History unavailable") and club.history.hands.is_empty() and not shows("Alice"),
		"Discard cached hands if the account changes during pagination")
	fixture.replies["/api/me"] = {"accountId":"B"}
	fixture.replies[path] = {"hands":[hand], "nextBeforeHandNumber":2}
	press("Retry")
	check(shows("Hand 2 "), "Reverify identity and restart from latest after account change")
	fixture.hold = path
	press("Refresh")
	press("Room")
	fixture.hold = ""
	fixture.released.emit()
	check(club.history == null and club.screen == "live", "Dismissed history ignores late response")

	room.phase = "waiting"
	room.sessionId = null
	club.live.game = null
	club.live.results = {"roomId":"r", "sessionId":"s", "mode":"practice", "reason":"HOST_ENDED",
		"participants":[{"accountId":"A", "displayName":"Alice", "stack":1500, "leader":true},
			{"accountId":"B", "displayName":"Ben", "stack":1500, "leader":true},
			{"accountId":"C", "displayName":"Bot 1", "stack":0, "leader":false}]}
	club.page("live", false)
	press("Standings")
	check(shows("Final standings") and shows("You") and shows("Bot 1") and shows("No tickets"), "Practice standings")
	check(shows("#1") and not shows("#2") and shows("#3"), "Tied leaders share first place")
	check(shows("Net chips") and shows("+500") and shows("-1000"), "Include tied and eliminated players in session net")
	check(club.session_start_stack([{"stack":125}, {"stack":375}]) == 250, "Derive the start from all stacks")
	check(club.session_start_stack([{"stack":124}, {"stack":375}]) == -1, "Never round an inconsistent total")
	club.live.results.participants[0].stack = 1501
	club.page("results", false)
	check(shows("—") and not shows("+500"), "Keep standings without inventing net chips")
	club.live.results.participants[0].stack = 1500
	club.page("results", false)
	fixture.replies[earlier] = {}
	press("Session recap")
	check(shows("recap unavailable") and not shows("You won"), "Never show a partial recap")
	fixture.replies[earlier] = {"hands":[old], "nextBeforeHandNumber":null}
	press("Retry recap")
	check(shows("2 hands · You won 0 · No tickets"), "Practice recap follows the older cursor")
	press("Details")
	check(shows("None") and club.recap.gain.is_empty(), "No invented gain")
	check(not shows("Bonus tickets"), "No ticket breakdown in practice")
	var loss_path := path + "&beforeHandNumber=3"
	fixture.replies[loss_path] = {"hands":[old], "nextBeforeHandNumber":null}
	press("Hand 2 · -20")
	check(shows("History unavailable") and not shows("Hand 1 "), "Do not substitute the next older hand")
	var wrong := hand.duplicate()
	wrong.handId = "different"
	fixture.replies[loss_path].hands = [wrong]
	press("Retry")
	check(shows("History unavailable"), "Reject the wrong hand ID at the same number")
	fixture.replies[loss_path] = fixture.replies[path]
	press("Retry")
	check(shows("Hand 2 ") and fixture.paths[-2][0] == loss_path, "Retry the most recent tied loss")
	press("Older")
	check(shows("Hand 1 "), "Continue paging after a highlight")
	press("Standings")
	press("Room")
	press("Standings")
	club.live.results.mode = "standard"
	hand.mode = "standard"
	old.mode = "standard"
	old.winners = ["A", "B"]
	old.payouts = [{"accountId":"A", "amount":10}, {"accountId":"B", "amount":30}]
	hand.rewardReceipts = [{"handId":"h", "accountId":"B", "reason":"AWARDED",
		"requestedBonus":0, "grantedParticipation":1, "grantedBonus":0}]
	old.rewardReceipts = [{"handId":"old", "accountId":"B", "reason":"AWARDED",
		"requestedBonus":1, "grantedParticipation":1, "grantedBonus":1}]
	fixture.replies["/api/me"] = {"accountId":"A"}
	press("Session recap")
	check(shows("recap unavailable") and not shows("You won"), "Account switch hides recap")
	fixture.replies["/api/me"] = {"accountId":"B"}
	press("Retry recap")
	check(shows("2 hands · You won 1 · 3 tickets"), "Count shared wins and committed grants")
	check(club.recap_visit.hands.is_empty(), "Discard hand details after recap")
	var reads := fixture.paths.size()
	press("Details")
	check(club.recap.solo == 0 and club.recap.shared == 1, "Separate wins with other players")
	check(club.recap.gain.net == 10 and club.recap.loss.net == -20, "Use payouts minus contributions across pages")
	check(club.recap.participation == 2 and club.recap.bonus == 1, "Sum granted participation and bonuses")
	press("Standings")
	check(fixture.paths.size() == reads and shows("You won 1"), "Return without fetching history again")
	press("Details")
	press("Hand 1 · +10")
	check(shows("Hand 1 ") and fixture.paths[-2][0] == earlier, "Open a gain on an earlier page")
	check(club.recap.is_empty(), "Leaving standings drops personal totals")
	press("Refresh")
	check(shows("Hand 2 ") and fixture.paths[-2][0] == path, "Refresh goes back to the latest hand")
	press("Standings")
	old.rewardReceipts[0].accountId = "A"
	press("Session recap")
	check(shows("Tickets unconfirmed"), "Do not count another player's receipt or show a partial total")
	press("Details")
	check(not shows("Participation tickets") and not club.recap.has("bonus"), "Never expose partial grants")
	press("Hand history")
	check(club.recap.is_empty() and not club.recap_details, "Opening history clears recap details")
	press("Standings")
	fixture.hold = earlier
	press("Session recap")
	press("Room")
	fixture.hold = ""
	fixture.released.emit()
	check(club.screen == "live" and club.recap_visit == null, "Ignore late recap after navigation")
	press("Standings")
	press("Hand history")
	check(shows("Hand 2 ") and shows("Alice"), "Use the completed session for history")
	press("Standings")
	press("Room")
	check(club.screen == "live" and club.history == null, "Return to waiting room")


func check_cards(hand: Dictionary, players: Array):
	check(club.history.outcome(hand).is_empty(), "Legacy summary has no public cards")
	var example := hand.duplicate(true)
	var seats := players.duplicate(true)
	for player in seats:
		player.folded = false
	example.presentation = {"version":1, "outcomeReason":"showdown", "participants":seats,
		"board":[0,14,28,42,6], "rankings":[{"accountId":"A", "handName":"Straight, six high"},
			{"accountId":"B", "handName":"Pair of kings"}]}
	example.revealedCards = [{"accountId":"A", "cards":[4,7]}, {"accountId":"B", "cards":[11,24]}]
	club.history.hands[0] = example
	club.page("history", false)
	press("Cards")
	check(shows("Showdown") and shows("2c  3d  4h  5s  8c") and shows("Kc  Kd") and shows("Straight, six high"), "Public showdown")
	club.page("history", false)
	check(shows("Pair of kings"), "Redraw keeps shown hands")
	press("Summary")
	check(shows("Net chips"), "Cards return to summary")
	check_winning_hands(example)
	seats[1].folded = true
	check(club.history.outcome(example).is_empty(), "Never show cards for a folded seat")
	example.presentation.outcomeReason = "fold"
	example.presentation.rankings = []
	example.presentation.board = []
	example.revealedCards = []
	club.page("history", false)
	press("Cards")
	check(shows("Won by fold") and shows("No board") and shows("Folded") and not shows("Kc"), "Preflop fold")
	press("Summary")
	example.presentation.board = [52, 0, 1]
	check(club.history.outcome(example).is_empty(), "Reject invalid cards")
	club.history.hands[0] = hand


func check_winning_hands(example: Dictionary):
	var hand := example.duplicate(true)
	var detail: Dictionary = hand.presentation
	detail.board = [0,14,28,42,6]
	hand.revealedCards = [{"accountId":"A", "cards":[11,24]}, {"accountId":"B", "cards":[37,50]}]
	var ranking := {"accountId":"A", "handName":"Pair of kings", "bestFive":[11,24,6,42,28],
		"combinationCards":[11,24], "kickers":[8,5,4]}
	var other := ranking.duplicate(true)
	other.merge({"accountId":"B", "bestFive":[37,50,6,42,28], "combinationCards":[37,50]}, true)
	detail.rankings = [ranking,other]
	hand.winners = ["A","B"]
	hand.payouts = [{"accountId":"A","amount":20},{"accountId":"B","amount":20}]
	detail.pots = [{"winners":["A","B"],"amount":40,"eligibleAccountIds":["A","B"],"payouts":hand.payouts}]
	detail.uncalledReturns = []
	# Web responses use JSON numbers, including for card IDs.
	club.history.hands[0] = JSON.parse_string(JSON.stringify(hand))
	club.page("history", false)
	press("Cards")
	press("Best five")
	check(shows("Alice") and shows("Split") and shows("20 chips") and shows("8, 5, 4"), "Tie shows share and kickers")
	var faces := 0
	var marked := 0
	var board_labels := 0
	for node in club.content.get_children():
		if node is Label and node.text == "Board":
			board_labels += 1
		if node.get_script() == preload("res://ui/playing_card.gd"):
			faces += 1
			if node.winning:
				marked += 1
	check(faces == 5 and marked == 2 and board_labels == 3, "Highlight the pair among five cards")
	press("Next")
	club.page("history", false)
	check(shows("You") and shows("2 of 2"), "Redraw retains the other tied player")
	press("Previous")
	press("Cards")
	press("Summary")
	var side := hand.duplicate(true)
	side.payouts = [{"accountId":"A","amount":20},{"accountId":"B","amount":40},{"accountId":"C","amount":0}]
	side.finalStacks = side.payouts
	side.presentation.participants.append({"accountId":"C","displayName":"Cam","folded":true})
	side.presentation.pots.append({"winners":["B"],"amount":20,"eligibleAccountIds":["B"],
		"payouts":[{"accountId":"B","amount":20}]})
	var pages: Array = club.history.winning_hands(side)
	check(pages.size() == 3 and pages[2].pot == 1 and not pages[2].split and pages[2].amount == 20,
		"Side pot has its own winner page and no false tie")
	ranking.bestFive[0] = 37
	check(club.history.winning_hands(hand).is_empty(), "Reject another player's hole card")
	ranking.bestFive[0] = 11
	ranking.kickers = [7,5,4]
	check(club.history.winning_hands(hand).is_empty(), "Reject inconsistent kicker ranks")
	club.history.hands[0] = example


func check_pots(hand: Dictionary, players: Array):
	check(not club.history.has_pots(hand), "Older records still show the summary")
	var example := hand.duplicate(true)
	var paid := [{"accountId":"A", "amount":15}, {"accountId":"B", "amount":45}, {"accountId":"C", "amount":0}]
	example.contributions = [{"accountId":"A", "amount":10}, {"accountId":"B", "amount":30}, {"accountId":"C", "amount":20}]
	example.winners = ["A","B"]
	example.payouts = paid
	example.finalStacks = paid
	example.presentation = {"version":1, "participants":players + [{"accountId":"C", "displayName":"Claire"}],
		"pots":[{"amount":30, "eligibleAccountIds":["A","B","C"], "payouts":[paid[0], {"accountId":"B", "amount":15}]},
			{"amount":20, "eligibleAccountIds":["B","C"], "payouts":[{"accountId":"B", "amount":20}]}],
		"uncalledReturns":[{"accountId":"B", "amount":10}]}
	club.history.hands[0] = example
	club.page("history", false)
	press("Pots")
	check(shows("Main pot") and shows("15") and shows("10 returned to You"), "Split pot excludes the refund")
	press("Next pot")
	check(shows("Side pot 1") and shows("No") and not shows("Uncalled"), "Side pot eligibility")
	club.page("history", false)
	check(shows("Side pot 1"), "Keep selected pot through redraw")
	press("Previous")
	press("Summary")
	check(shows("Net chips") and club.history.index == 0, "Back to the same hand")
	example.presentation.pots[0].amount = 31
	check(not club.history.has_pots(example), "Reject inconsistent totals")
	example.presentation.pots[0].amount = 30
	example.presentation.uncalledReturns = []
	check(not club.history.has_pots(example), "Reject missing returns")
	club.history.hands[0] = hand
	club.page("history", false)


func check_receipt():
	check(club.cosmetics.size() == 12, "Stage the cosmetic catalogue before running the lobby smoke")
	var results := []
	for i in 10:
		var item := {"id": "star-scout-avatar", "slot": "avatar", "name": "Star Scout"}
		if i == 9:
			item = {"id": "unknown-cardBack", "slot": "cardBack", "name": "Unknown Card Back"}
		results.append({"item": item, "rarity": "R", "duplicate": i > 0})
	club.pulls = {"status": "receipt", "cost": 50, "results": results}
	club.page("pulls", false)
	check(shows("1 of 10") and shows("New") and not shows("Art unavailable"), "First committed draw")
	club.content.get_node("Result9").pressed.emit()
	check(shows("10 of 10") and shows("Duplicate") and shows("Unknown Card Back") and shows("Art unavailable"),
		"Unknown art preserves receipt details")
	club.page("pulls", false)
	check(shows("10 of 10"), "Rebuilding the layout keeps the selected draw")
	club.content.get_node("Result0").pressed.emit()
	check(shows("Star Scout") and shows("New") and shows("50 tickets spent"), "Review earlier draw without spending")


func run():
	club = preload("res://club.tscn").instantiate()
	root.add_child(club)
	check(club.screen == "login" and club.password.get_node("Input").secret, "Masked sign-in")
	await capture("login")
	club.email.get_node("Input").text = "invalid"
	press("Sign in")
	check(club.screen == "login" and not club.email.get_node("Hint").text.is_empty(), "Invalid email")
	club.email.get_node("Input").text = club.session.DEMO_EMAIL
	club.password.get_node("Input").text = "wrong"
	press("Sign in")
	check(club.screen == "login" and club.password.get_node("Input").text.is_empty(), "Rejected sign-in")
	club.password.get_node("Input").text = club.session.DEMO_PASSWORD
	press("Sign in")
	check(club.screen == "lobby", "Demo sign-in")
	await capture("lobby")
	press("Join Room")
	press("Join demo room")
	check(club.screen == "join", "Missing code")
	club.room.get_node("Input").text = "club08"
	press("Join demo room")
	check(club.screen == "room", "Join preview")
	press("Back to lobby")
	press("+   Create Room")
	press("Create demo room")
	press("Start hand")
	check(club.table != null, "Start hand")
	await process_frame
	club.table.get_node("ClubButton").pressed.emit()
	check(club.screen == "lobby" and club.table == null, "Leave table")
	press("Collection")
	check(club.collection == null and shows("Sample collection"), "Offline demo has no editable visit")
	press("Cosmetic pulls")
	press("Sample: 25")
	press("Sign out")
	check(club.screen == "login" and club.session.display_name.is_empty(), "Sign out")
	await check_collection()
	print("Login and lobby failures: ", failures)
	quit(failures)
