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
	var replies := {}

	func request(path: String, body := "") -> Dictionary:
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


func check_collection():
	var fixture := FixtureSession.new()
	club.add_child(fixture)
	club.session = fixture
	fixture.connected = true
	fixture.account_id = "A"
	fixture.display_name = "A"
	club.open_lobby()
	press("Collection")
	check(shows("unavailable") and not shows("tickets"), "No fabricated balance")
	fixture.replies["/api/wallet"] = {"balance": 33}
	press("Retry")
	check(shows("unavailable") and not shows("Alice"), "Inventory failure is not a default")
	var slots := {"avatar": {"itemId": "nova"}, "cardBack": {"itemId": "sky"}}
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
	check(shows("33 tickets") and shows("Equipped avatar   ·   nova") and shows("Equipped card back   ·   Sky"), "Resolve equipped IDs across pages")
	check(shows("Avatar   ·   R   ·   nova"), "Owned avatar")
	press("Next")
	check(shows("Card back   ·   SR   ·   Sky"), "Owned card back")
	press("Previous")
	press("Back to lobby")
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
		"equipment": {"avatar": {"itemId": null}, "cardBack": {"itemId": null}}}
	club.open_lobby()
	press("Collection")
	check(shows("unavailable"), "Mismatched cookie")
	fixture.replies["/api/me"] = {"accountId": "B"}
	press("Retry")
	var before := fixture.paths.size()
	fixture.released.emit()
	await process_frame
	check(fixture.paths.size() == before and shows("0 tickets") and shows("No cosmetics") and shows("Alice") and shows("Club default") and not shows("Sky"), "Late A response cannot replace B")
	press("Sign out")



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
	press("Cosmetic pulls")
	press("Sample: 25")
	press("Sign out")
	check(club.screen == "login" and club.session.display_name.is_empty(), "Sign out")
	await check_collection()
	print("Login and lobby failures: ", failures)
	quit(failures)
